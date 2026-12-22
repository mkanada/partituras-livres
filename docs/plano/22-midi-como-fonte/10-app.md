# 10 - Licença, fonte e Sobre no app

## Objetivo

O app mostra "CC BY-SA 3.0 DE" e a fonte "piano-midi.de" por obra, permite filtrar
por essa fonte e cita Bernd Krueger e o piano-midi.de na tela Sobre, avisando que a
partitura foi gerada automaticamente do MIDI.

## Antes de começar

- Passo 09 pronto. `just analisar` e `just testes` passam (141).

## Arquivos

- `app/lib/ui/licenca.dart`, `app/lib/l10n/app_pt.arb`, `app/lib/l10n/app_en.arb` (alterar): licença nova.
- `app/lib/catalog/catalog.dart` (constante da fonte), `app/lib/ui/filtros.dart` (lista `_origens`), `app/lib/ui/chips_filtro.dart` (rótulo do chip, hoje um ternário PDMX/Mutopia: troque por um `switch` com os três) (alterar): a fonte nova no filtro.
- `app/lib/l10n/gerado/` está no git: regenere com `flutter gen-l10n` e inclua no commit.
- `app/lib/ui/tela_sobre.dart` (alterar): texto da fonte. Testes em `app/test/`.

## O que fazer

1. `licenca.dart`: aceitar o sufixo `-de` (`cc-by-sa-3.0-de` → "CC BY-SA 3.0 DE"; texto
   longo "Creative Commons Atribuição-CompartilhaIgual 3.0 Alemanha"); chave
   `licCcBySaDe` nos dois `.arb`; regenerar `app/lib/l10n/gerado/` (`flutter gen-l10n`).
2. Filtro de fonte (`catalog.dart:6-7`, `ui/filtros.dart` `_origens`, `chips_filtro.dart:34-37`); chave nova `filtrosOrigemPianoMidi` nos dois `.arb` ("piano-midi.de"); o chip ativo mostra esse rótulo:
   acrescente `piano-midi.de` como terceira fonte, sem mudar a ordem das outras.
3. Sobre (`tela_sobre.dart:76`): novo parágrafo, `sobrePianoMidi`, em pt e en:
   "Partituras de piano geradas automaticamente a partir dos MIDIs de Bernd Krueger
   (piano-midi.de), licença CC BY-SA 3.0 DE. Podem ter erros de grafia ou de ritmo."
4. Testes de widget: a licença nova aparece na ficha; o chip de fonte existe; o Sobre
   cita "piano-midi.de" e "Bernd Krueger". Atualize os testes de captura se o gerador
   de telas (`just telas`) falhar por causa do texto novo.

## Armadilhas

- `just analisar` precisa de `app/assets/verovio_data.zip` (gerado, ignorado): se faltar, rode `tool/preparar_visualizador.sh` (já existe, sem rede).
- Não mude textos existentes de PDMX e Mutopia.

## Critérios

| # | Comando | Resultado esperado | Hoje |
|---|---|---|---|
| 1 | `just analisar` | sem avisos | passa |
| 2 | `just testes` | ≥ 145 passam (141 + novos), 0 falham | passa (141) |
| 3 | `grep -c licCcBySaDe app/lib/l10n/app_pt.arb app/lib/l10n/app_en.arb` | `1` em cada | falha |
| 4 | `grep -c "piano-midi.de" app/lib/l10n/app_pt.arb` | ≥ 1 | falha |

## Efeito na régua

- Nenhum campo muda.
- Não pode piorar: testes do app (141).
