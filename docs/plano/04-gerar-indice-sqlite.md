# Passo 04 — Gerar o índice SQLite (`tool/build_index.py`)

**Objetivo:** o catálogo que o app baixa uma vez (D5).

**Pré-requisitos:** passo 03 (`dist/entries.csv`).

## Esquema

```sql
CREATE TABLE works (
  id          INTEGER PRIMARY KEY,
  hash        TEXT NOT NULL UNIQUE,
  song        TEXT NOT NULL,      -- song_name, ou title, ou hash[:12]
  title       TEXT,
  composer    TEXT,               -- '' = desconhecido
  artist      TEXT,
  genres      TEXT,
  n_tracks    INTEGER,
  rating      REAL,
  n_ratings   INTEGER,
  n_views     INTEGER,
  is_dedup    INTEGER,            -- subset:deduplicated (filtro "sem duplicatas")
  license     TEXT,               -- coluna license (ex.: publicdomain, cc-by)
  mxl_shard   INTEGER, mxl_off INTEGER, mxl_len INTEGER, mxl_crc INTEGER,
  mid_shard   INTEGER, mid_off INTEGER, mid_len INTEGER, mid_crc INTEGER
);
CREATE INDEX idx_works_composer ON works(composer, song);

CREATE TABLE composers (name TEXT PRIMARY KEY, n INTEGER) WITHOUT ROWID;

CREATE VIRTUAL TABLE works_fts USING fts5(
  song, title, composer, artist,
  content='works', content_rowid='id',
  tokenize = 'unicode61 remove_diacritics 2'
);

CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT);  -- versão, data, contagens, crédito
```

- `unicode61 remove_diacritics 2` resolve "dvorak" → "Dvořák" e aceita
  qualquer alfabeto. Para chinês/japonês (sem espaços), avaliar também um
  `trigram` em uma segunda tabela FTS se a busca por palavra não bastar.
- Obras sem MXL **e** sem MIDI ficam de fora.

## Tarefas

- [x] Script lê `PDMX.csv` (filtro D1) + `dist/entries.csv` e gera
  `dist/index.sqlite`.
- [x] `VACUUM`, depois `gzip -9` → `dist/index.sqlite.gz`.
- [x] Gerar `dist/manifest.json`:
  ```json
  {
    "dataset_version": "pdmx-v9-nlc-1",
    "index": {"url": "index.sqlite.gz", "sha256": "...", "size": 0},
    "base_urls": ["https://github.com/mkanada/partituras-livres/releases/download/dados-v1/"],
    "shards": {"mxl": ["mxl-000.zip", "..."], "mid": ["mid-000.zip"]},
    "min_app_version": 1
  }
  ```
  Nomes de arquivo sem pastas (assets de release do GitHub não têm pastas).
  Para trocar de host, basta mudar `base_urls`; mais de uma URL = espelhos.
- [x] Testes: contagem de obras, consultas de exemplo ("bach", "dvorak",
  um título em cirílico), compositores com contagem correta.

## Pronto quando

- [ ] `index.sqlite.gz` < 30 MB. **Não atendido:** 37,5 MiB (39,3 MB).
  Ver "Tamanho" abaixo.
- [x] `SELECT count(*) FROM works` ≈ 222 mil: 222.820.
- [x] Busca "dvorak" encontra obras de Dvořák (42 obras, inclusive as de
  Antonín Dvořák).

## Resultado (2026-12-16)

- Filtro D1: 222.856 obras. 36 sem MXL nem MIDI ficam de fora; as 222.820
  restantes têm os dois arquivos.
- `works`: 222.820. `composers`: 25.904 nomes, cobrindo 60.914 obras; as
  outras 161.906 têm compositor desconhecido (`''`).
- `index.sqlite`: 71,9 MiB. `index.sqlite.gz`: 37,5 MiB (39.302.763 bytes).
  O script leva cerca de 23 s.
- `PRAGMA integrity_check` = ok; o FTS5 confere o próprio conteúdo
  (`integrity-check`, dentro do script).
- Buscas: "dvorak" e "dvořák" acham 42 obras; "bach", 1.500; "редберд"
  (artista cirílico), 2.
- `tool/test_build_index.py`: 16 testes com dados sintéticos e 5 sobre o
  índice real. Quatro passam; o de tamanho está como `xfail` até o critério
  ser decidido.

### Decisões tomadas

- **Texto do CSV mantido como veio.** Cerca de 1.700 linhas (0,8%) do filtro
  têm texto UTF-8 lido como latin-1 ("LulajÅ¼e" = "Lulajże", "Ø¹ÙÙÙÙ" em
  árabe). Algumas perderam bytes na origem ("Dvořák" virou "DvoÅák") e não
  têm reparo seguro. Corrigir isso é uma tarefa à parte.
- `NA` vira NULL. `composer` vira `''`, como o esquema pede. `song` é
  `song_name`, senão `title`, senão os 12 primeiros caracteres do hash.
- Espaços nas pontas são removidos: 25.911 nomes de compositor viram 25.904.
- Sem trigram. O filtro não tem kana nem ideogramas CJK, e hangul aparece só
  em poucos campos. O plano pedia só para avaliar.
- `base_urls` usa a URL do plano (release `dados-v1` de
  `mkanada/partituras-livres`, D4). A release ainda não existe: é o passo 06,
  que também versiona o `manifest.json` na raiz.

### Tamanho: acima do critério

O plano estimava ~20 MB, e o medido é quase o dobro. Variantes medidas no
índice real (gz):

| Variante | `index.sqlite.gz` |
|---|---|
| Esquema do plano (atual) | 37,5 MiB |
| Sem o índice UNIQUE de `hash` | 29,8 MiB |
| Sem `idx_works_composer` | 34,3 MiB |
| FTS5 com `detail=none` | 35,7 MiB |
| FTS5 com `detail=column` | 36,6 MiB |

Os hashes `Qm…` (base58) são quase incompressíveis e aparecem duas vezes: na
tabela e no índice UNIQUE. O esquema ficou como o plano pede. Falta decidir:
(a) tirar o UNIQUE de `hash` (a unicidade continua checada na geração; perde-se
só a busca por hash), e mesmo assim ficaria em 31 MB; ou (b) aceitar um limite
maior, de 40 MB.
