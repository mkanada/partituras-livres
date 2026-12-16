# Projeto: navegador de partituras PDMX → app Android

Objetivo: app Android para qualquer pessoa baixar partituras do PDMX no celular.

- Decisões vigentes: `docs/DECISOES.md` — só obras `no_license_conflict` (D1),
  **sem PDF, só MXL e MIDI** (D2), dados hospedados em fatias ZIP "store" lidas
  por HTTP Range (D3), hospedagem no GitHub Releases (D4), catálogo SQLite
  em vez do CSV (D5), app "Partituras Livres" /
  `io.github.mkanada.partituraslivres` (D6), Google Play com teste fechado de
  12 testadores por 14 dias (D7), pt e en (D8), código MIT (D9), só Android e
  sem modo offline (D10).
- Plano passo a passo: `docs/plano/00-visao-geral.md` (um arquivo por passo).
  Ao concluir um passo, marque as caixas no arquivo dele.
- Fluxo de trabalho: trabalhe só na `main`. Não crie branches (nem por passo,
  nem para PR); commit e push vão direto para `main`.
- O código atual em `app/lib/` ainda é a versão desktop (lê `PDMX.csv`, extrai
  com `tar`); será substituído pelos passos 08–11.
- Dados grandes (`PDMX.csv`, `*.tar.gz`, `dist/`) não vão para o git.
- Não colocar dados pessoais (ex.: destino do Hermes) nos arquivos do projeto.
