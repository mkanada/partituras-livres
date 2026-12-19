# Passo 16 — Interface para celular

**Objetivo:** adaptar `lib/main.dart` (desenhado para desktop, com painéis
lado a lado) ao celular, e quebrá-lo em telas menores.

**Pré-requisitos:** passos 13 a 15.

## Estrutura sugerida

Barra inferior com 4 abas:

1. **Compositores** — lista com busca e ordenação (A–Z / nº de obras) →
   toque abre a lista de obras daquele compositor (rolagem infinita).
2. **Níveis** — as 5 fases e as faixas de nível, com o número de obras → lista.
3. **Buscar** — busca geral (música, título, compositor, artista).
4. **Baixados** — fila de downloads em andamento + arquivos salvos (passo 15).

## Tarefas

- [x] Separar `main.dart` em `lib/ui/` (uma tela por arquivo). A aba Baixados segue em `lib/baixados/tela_baixados.dart` (passo 15), agora embutida na barra inferior.
- [x] Linha de obra: título, compositor, **nível**, nota,
  selo de licença; botão de download rápido.
- [x] Seleção múltipla (toque longo) → barra de ação "Baixar N" com
  escolha **MXL**, **MIDI** ou ambos (lembrar a última escolha).
- [x] Tela de detalhe da obra: nível (o número exato, D16) e o porquê
  ("tercinas, saltos"), metadados, licença, botões MXL/MIDI.
- [x] Filtros: faixa de nível, "sem duplicatas" (`is_dedup`, ligado por padrão), ordenação por popularidade.
- [x] Primeira abertura: tela explicando o download do catálogo e
  sugerindo Wi-Fi (aparece enquanto o catálogo é baixado ou aberto).
- [x] Explicação curta do nível: estimativa automática, de 1 a 100.
- [x] Tela **Sobre**: crédito CC-BY 4.0 do PDMX + citação do artigo,
  origem MuseScore, versão do dataset, link do código.
- [x] Remover da interface: escolha de pasta da biblioteca, PDF, estado
  "Lendo CSV".
- [x] Tema claro/escuro seguindo o sistema.
- [x] Textos em `lib/l10n/app_pt.arb` e `app_en.arb` (D8); idioma segue o
  celular, com inglês como padrão para outros idiomas. Nenhum texto fixo
  nos widgets. (As mensagens de erro do catálogo e do banco, em
  `lib/catalog` e `lib/download`, ainda saem em português cru.)

## Pronto quando

- [x] Fluxo completo no celular: abrir → buscar → selecionar → baixar MXL+MIDI →
  ver e ouvir a partitura no app. Feito pelo Maurício no celular real (2026-12-18),
  com várias partituras baixadas, vistas e ouvidas. ~~Abrir um no MuseScore~~ não
  se aplica (decisão do Maurício, 2026-12-18).
- [x] Sem overflow de layout em tela de 360 dp de largura (testes de widget em
  `app/test/interface_360_test.dart`: linha, ficha, casca com abas e busca).
