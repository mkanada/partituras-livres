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

- [ ] Script lê `PDMX.csv` (filtro D1) + `dist/entries.csv` e gera
  `dist/index.sqlite`.
- [ ] `VACUUM`, depois `gzip -9` → `dist/index.sqlite.gz`.
- [ ] Gerar `dist/manifest.json`:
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
- [ ] Testes: contagem de obras, consultas de exemplo ("bach", "dvorak",
  um título em cirílico), compositores com contagem correta.

## Pronto quando

- `index.sqlite.gz` < 30 MB.
- `SELECT count(*) FROM works` ≈ 222 mil.
- Busca "dvorak" encontra obras de Dvořák.
