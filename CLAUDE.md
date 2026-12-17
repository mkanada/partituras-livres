# Projeto: app Android de partituras de piano do PDMX

Objetivo: app Android para qualquer pessoa baixar partituras **de piano** do
PDMX no celular, com o nível de dificuldade de cada uma.

- Decisões vigentes: `docs/DECISOES.md` — só obras `no_license_conflict` (D1),
  **sem PDF, só MXL e MIDI** (D2), dados hospedados em fatias ZIP "store" lidas
  por HTTP Range (D3), hospedagem no GitHub Releases (D4), catálogo SQLite
  em vez do CSV (D5), app "Partituras Livres" /
  `io.github.mkanada.partituraslivres` (D6), Google Play com teste fechado de
  12 testadores por 14 dias (D7), pt e en (D8), código MIT (D9), só Android e
  sem modo offline (D10), só piano (D11), nível de 1 a 100 avaliado como a
  "Leitura à primeira vista" do zywny-aprendizado (D12 e D13).
- Projeto separado do zywny: `../zywny-aprendizado` é só a referência do nível
  (não é o zywny-musicas). O app não depende dele.
- Plano passo a passo: `docs/plano/00-visao-geral.md` (um arquivo por passo).
  Ao concluir um passo, marque as caixas no arquivo dele.
- Fluxo de trabalho: trabalhe só na `main`. Não crie branches (nem por passo,
  nem para PR); commit e push vão direto para `main`.
- O código atual em `app/lib/` ainda é a versão desktop (lê `PDMX.csv`, extrai
  com `tar`); será substituído pelos passos 13–16.
- Renderizar partituras no app: é possível com o pacote Flutter
  `verovio_flutter` (pub.dev, 0.3.3; plugin FFI do Verovio para Android, iOS e
  web). O nome `verovio_flutter_bridge` não existe no pub.dev.
- Dados grandes (`PDMX.csv`, `*.tar.gz`, `dist/`) não vão para o git.
- Não colocar dados pessoais (ex.: destino do Hermes) nos arquivos do projeto.
