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

- [ ] Separar `main.dart` em `lib/ui/` (uma tela por arquivo).
- [ ] Linha de obra: título, compositor, **nível**, nota,
  selo de licença; botão de download rápido.
- [ ] Seleção múltipla (toque longo) → barra de ação "Baixar N" com
  escolha **MXL**, **MIDI** ou ambos (lembrar a última escolha).
- [ ] Tela de detalhe da obra: nível e o porquê ("tercinas, saltos"), aviso
  quando a confiança é baixa, metadados, licença, botões MXL/MIDI.
- [ ] Filtros: faixa de nível, "sem duplicatas" (`is_dedup`), ordenação por popularidade.
- [ ] Primeira abertura: tela explicando o download do catálogo e
  sugerindo Wi-Fi.
- [ ] Explicação curta do nível: estimativa automática, de 1 a 100.
- [ ] Tela **Sobre**: crédito CC-BY 4.0 do PDMX + citação do artigo,
  origem MuseScore, versão do dataset, link do código.
- [ ] Remover da interface: escolha de pasta da biblioteca, PDF, estado
  "Lendo CSV".
- [ ] Tema claro/escuro seguindo o sistema.
- [ ] Textos em `lib/l10n/app_pt.arb` e `app_en.arb` (D8); idioma segue o
  celular, com inglês como padrão para outros idiomas. Nenhum texto fixo
  nos widgets.

## Pronto quando

- Fluxo completo no celular: abrir → buscar "Chopin nocturne" → selecionar
  3 → baixar MXL+MIDI → abrir um no MuseScore.
- Sem overflow de layout em tela de 360 dp de largura.
