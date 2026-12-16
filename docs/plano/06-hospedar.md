# Passo 06 — Hospedar os dados no GitHub Releases

**Objetivo:** publicar os arquivos de `dist/` como assets de uma release,
com download parcial (`Range`) funcionando (D4).

**Pré-requisitos:** passos 01 (repositório público no GitHub) e 05.

## Tarefas

- [ ] Conferir que nenhum asset passa de 2 GiB (os pacotes têm ~200 MB).
- [ ] Criar a release só de dados, separada das versões do app:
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
- [ ] Testar o `Range` (o GitHub redireciona para outro domínio; usar `-L`):
  ```bash
  curl -sL -r 0-99 -o /dev/null -w '%{http_code} %{size_download}\n' \
    https://github.com/mkanada/partituras-livres/releases/download/dados-v1/mxl-000.zip
  # esperado: 206 100
  ```
  Se vier `200`, o Range não funciona ali: voltar a D4 e usar o Hugging Face
  (mesmos arquivos, só muda `base_urls`).
- [ ] Rodar `tool/sample_fetch.py --base https://github.com/mkanada/partituras-livres/releases/download/dados-v1 --n 200`.
- [ ] Versionar `manifest.json` na raiz do repositório (branch `main`). O app
  lê de:
  `https://raw.githubusercontent.com/mkanada/partituras-livres/main/manifest.json`
- [ ] Não apagar releases de dados antigas: apps com o índice antigo
  continuam baixando delas até atualizarem.

## Pronto quando

- `206` no teste de Range e 200/200 amostras OK pela URL pública.
- `manifest.json` publicado no `main`.
