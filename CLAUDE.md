# Projeto: app Android de partituras de piano do PDMX

Objetivo: app Android para qualquer pessoa baixar partituras **de piano** do
PDMX no celular, com o nível de dificuldade de cada uma.

- Decisões vigentes: `docs/DECISOES.md` — só obras `no_license_conflict` (D1),
  **sem PDF** (D2), **o app só baixa MXL, sem MIDI** (D27), dados hospedados em fatias ZIP "store" lidas
  por HTTP Range (D3), hospedagem no GitHub Releases (D4), catálogo SQLite
  em vez do CSV (D5), app "Partituras Livres" /
  `io.github.mkanada.partituraslivres` (D6), Google Play com teste fechado de
  12 testadores por 14 dias (D7), pt e en (D8), código MIT (D9), só Android e
  sem modo offline (D10), só piano (D11), nível de 1 a 100 avaliado como a
  "Leitura à primeira vista" do zywny-aprendizado (D12 e D13); o app mostra o
  número exato, sem confiança, e o nível só precisa estar perto (D16).
- Projeto separado do zywny **quanto a contas**: o app não envia partituras
  para conta de aluno ou professor do zywny nem se comunica com os serviços
  deles. `../zywny-aprendizado` é só a referência do nível. A **infraestrutura
  de renderização e de som** (`../zywny-comum`) pode ser usada (D17, passo 16b).
- Plano passo a passo: `docs/plano/00-visao-geral.md` (um arquivo por passo).
  Ao concluir um passo, marque as caixas no arquivo dele.
- Fluxo de trabalho: trabalhe só na `main`. Não crie branches (nem por passo,
  nem para PR); commit e push vão direto para `main`.
- O código atual em `app/lib/` ainda é a versão desktop (lê `PDMX.csv`, extrai
  com `tar`); será substituído pelos passos 13–16.
- Renderizar partituras: é possível com o `verovio_flutter_bridge`, fork local
  do Verovio 6.4.1 (`~/rust_projects/verovio_flutter_bridge`, GitHub
  `mkanada/verovio_flutter_bridge`; não está no pub.dev). Os bindings Dart FFI
  ficam em `verovio/bindings/dart` (`VerovioToolkit`). A `libverovio.so` já
  existe para arm64-v8a, armeabi-v7a, x86 e x86_64 (13 a 21 MB cada, em
  `android-libs/`) e precisa das fontes `verovio/data` (14 MB); não há projeto
  Gradle, quem empacota é o app. **Não é preciso gerar o `.vsb`.** Opções
  (testadas com um MXL do PDMX, ~50 ms para carregar e desenhar):
  1. **SVG:** `setOptions(json)`, `loadZipDataBuffer(bytesDoMxl)` (aceita o MXL
     como baixado) e `renderToSVG(página)`; no CLI, `verovio -t svg`. Opções de
     layout para celular: `pageWidth`, `pageHeight`, `scale`,
     `adjustPageHeight` (uma página comprida), `header`/`footer` = `none`,
     `svgViewBox`. Para exibir, o fork só validou o SVG com `resvg` (Rust);
     `flutter_svg` não foi testado.
  2. **Cena em memória:** `setOutputTo('vsb-json')` antes de carregar,
     `renderToBridgeJson()` e, no `score_bridge`, `VsbDocument.fromJson`.
     É o mesmo desenho do `.vsb`, sem o zip, com cor e animação por nota (o
     zywny-aprendizado usa assim). O `score_bridge` fica em
     `~/IdeaProjects/zywny-comum/score_bridge` e desenha com `CustomPaint`.
     No mesmo MXL: 446 KB, 171 ms.
  3. **Só dados, sem desenho:** `renderToMusicJson` (estrutura sem layout),
     `renderToMIDI`, `renderToTimemap`, `renderToPAE`, `getMEI`, `getHumdrum`.
- Comandos do dia a dia no `justfile` da raiz (`just` lista): `just tudo`
  (análise + testes), `just apk`, `just telas` (capturas de todas as telas, em
  pé e deitado, pt e en, claro e escuro, em `dist/telas/`) etc. Prefira as receitas a montar o
  comando à mão. Tela nova entra em `app/screenshots/gerar_telas_test.dart`.
- Dados grandes (`PDMX.csv`, `*.tar.gz`, `dist/`) não vão para o git.
- Não colocar dados pessoais (ex.: destino do Hermes) nos arquivos do projeto.
