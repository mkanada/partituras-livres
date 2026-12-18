# Passo 11 — Hospedar os dados no GitHub Releases

**Objetivo:** publicar os arquivos de `dist/` como assets de uma release,
com download parcial (`Range`) funcionando (D4).

**Pré-requisitos:** passos 01 (repositório público no GitHub) e 05.

## Tarefas

- [x] Conferir que nenhum asset passa de 2 GiB (os pacotes têm ~200 MB).
- [x] Criar a release só de dados, separada das versões do app:
  ```bash
  gh release create dados-v1 dist/mxl-*.zip dist/mid-*.zip dist/index.sqlite.gz \
    --repo mkanada/partituras-livres \
    --title "Dados v1 — PDMX v9, no_license_conflict, MXL + MIDI" \
    --notes-file docs/dados-v1.md
  ```
  `docs/dados-v1.md`: origem (PDMX v9 no Zenodo), filtro D1, só MXL e MIDI,
  licença **CC-BY 4.0** com a citação do artigo (ver `docs/DECISOES.md`),
  formato dos pacotes, e aviso de que é um reempacotamento sem relação
  oficial com os autores nem com o MuseScore.
- [x] Testar o `Range` (o GitHub redireciona para outro domínio; usar `-L`):
  ```bash
  curl -sL -r 0-99 -o /dev/null -w '%{http_code} %{size_download}\n' \
    https://github.com/mkanada/partituras-livres/releases/download/dados-v1/mxl-000.zip
  # esperado: 206 100
  ```
  Se vier `200`, o Range não funciona ali: voltar a D4 e usar o Hugging Face
  (mesmos arquivos, só muda `base_urls`).
- [x] Rodar `tool/sample_fetch.py --base https://github.com/mkanada/partituras-livres/releases/download/dados-v1 --n 200`.
- [x] Versionar `manifest.json` na raiz do repositório (branch `main`). O app
  lê de:
  `https://raw.githubusercontent.com/mkanada/partituras-livres/main/manifest.json`
- [x] Não apagar releases de dados antigas: apps com o índice antigo
  continuam baixando delas até atualizarem.

## Pronto quando

- `206` no teste de Range e 200/200 amostras OK pela URL pública.
- `manifest.json` publicado no `main`.

## Resultado (2026-12-18)

- Release `dados-v1` criada em `mkanada/partituras-livres` com os três assets
  (`mxl-000.zip` 71.258.485 bytes, `mid-000.zip` 35.084.730, `index.sqlite.gz`
  1.359.308). Texto em `docs/dados-v1.md`. Marcada como **não** a última
  (`--latest=false`): é uma release só de dados, e o badge de "latest" deve
  ficar para as versões do app.
- `Range` pelo GitHub (com `-L`): `206` e 100 bytes nos três assets. O
  download final responde `200` com `accept-ranges: bytes`.
- `sample_fetch.py --base https://github.com/mkanada/partituras-livres/releases/download/dados-v1 --n 200`
  (semente 1): MXL 200/200, MIDI 200/200.
- `manifest.json` na raiz do `main`, igual a `dist/manifest.json`; o sha256 do
  índice (`a22f78f7…36eb88`) bate com `dist/index.sqlite.gz`.
- Nenhuma release anterior de dados existia, então não há nada a preservar.
  A regra vale para as próximas.
