# Plano: app Android para baixar partituras do PDMX

Decisões que este plano segue: [`../DECISOES.md`](../DECISOES.md)
(D1 só `no_license_conflict`, D2 sem PDF, D3 fatias ZIP + `Range`,
D4 GitHub Releases, D5 índice SQLite, D6 "Partituras Livres" /
`io.github.mkanada.partituraslivres`, D7 Google Play, D8 pt+en, D9 MIT,
D10 só Android e sem modo offline).

## Arquitetura alvo

```
PC (uma vez por versão do dataset)            GitHub Releases              Celular
---------------------------------             ---------------------        -------
PDMX.csv + mxl.tar.gz + mid.tar.gz
   │  tool/build_shards.py  (passo 03)
   ├─► mxl-000.zip … mxl-00N.zip  ──────────►  mxl-*.zip   ◄── HTTP Range ── baixa 1 partitura
   ├─► mid-000.zip                ──────────►  mid-*.zip   ◄── HTTP Range ──      (alguns KB)
   │  tool/build_index.py   (passo 04)
   └─► index.sqlite.gz            ──────────►  index.sqlite.gz ◄── 1ª abertura (≈20 MB)
       manifest.json              ──────────►  manifest.json   ◄── toda abertura (versão, URLs, sha256)
```

## Passos

Cada passo é um arquivo. Siga em ordem; cada um tem critérios de "pronto".

| # | Arquivo | Onde | Resumo |
|---|---|---|---|
| 01 | [01-git-e-limpeza.md](01-git-e-limpeza.md) | repo | git, .gitignore, remover legado |
| 02 | [02-obter-dados.md](02-obter-dados.md) | PC | baixar CSV, MXL e MIDI do Zenodo e conferir md5 |
| 03 | [03-gerar-fatias-zip.md](03-gerar-fatias-zip.md) | PC | reempacotar em fatias ZIP "store" |
| 04 | [04-gerar-indice-sqlite.md](04-gerar-indice-sqlite.md) | PC | índice SQLite + FTS5 + manifest |
| 05 | [05-validar-localmente.md](05-validar-localmente.md) | PC | servidor local com Range, amostras |
| 06 | [06-hospedar.md](06-hospedar.md) | GitHub | release `dados-v1` e teste de Range |
| 07 | [07-base-android.md](07-base-android.md) | app | pacote, nome, permissões, assinatura, deps |
| 08 | [08-catalogo-sqlite-no-app.md](08-catalogo-sqlite-no-app.md) | app | baixar índice, consultas, busca |
| 09 | [09-download-por-range.md](09-download-por-range.md) | app | baixar partituras com Range, fila, CRC |
| 10 | [10-salvar-e-compartilhar.md](10-salvar-e-compartilhar.md) | app | Downloads/MediaStore, compartilhar, abrir com |
| 11 | [11-interface-mobile.md](11-interface-mobile.md) | app | telas para celular, seleção, Sobre/créditos |
| 12 | [12-testes-e-apk.md](12-testes-e-apk.md) | app | testes, APK release, envio pelo Hermes |
| 13 | [13-publicacao.md](13-publicacao.md) | Play | teste fechado (12 testadores, 14 dias) e produção |

## Decisões em aberto

Nenhuma: todas registradas em `../DECISOES.md` (2026-12-16).

**Comece cedo, em paralelo:** recrutar os 12 testadores do teste fechado da
Google Play (D7, passo 13). São 14 dias seguidos de espera depois que o
teste começa.

## Volumes (D1 + D2)

Medidos no passo 03 (`dist/`, fatias de até 200 MiB). O índice SQLite
continua estimado até o passo 04.

| Item | Estimativa | Medido |
|---|---|---|
| Obras | 222.856 | 222.856 no filtro; 222.820 com MXL e MIDI |
| MXL | ~1,7 GB, ~9 fatias de 200 MB | 1,62 GB, 8 fatias |
| MIDI | ~0,2 GB, 1 fatia | 1,11 GB, 6 fatias (o tar.gz comprimido era 214 MB) |
| Total hospedado | ~2 GB | 2,72 GB, 14 fatias |
| Índice SQLite comprimido | ~20 MB | ainda estimativa (passo 04) |
