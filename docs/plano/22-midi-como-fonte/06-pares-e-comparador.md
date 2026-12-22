# 06 - Obras iguais e comparador com a partitura real

## Objetivo

Prova de que a notação gerada é a que um músico escreveria: para as obras do
piano-midi.de que também existem no Mutopia ou no PDMX, comparar as notas e as figuras.

## Antes de começar

- Passo 05 pronto: `converter` grava MXL.
- O investigador já achou pares certos, por exemplo: `chpn-p19` ↔ id 2208 "Op.28 No.19",
  `mz_545_1` ↔ 999, `mz_545_3` ↔ 1181, `appass_2` ↔ 5745, `bach_846` ↔ 80,
  `bach_847` ↔ 3747, `pathetique_2` ↔ 5746 (ids do `works` de `dist/index.sqlite`).

## Arquivos

- `tool/pianomidi_pares.csv` (criar): `arquivo,work_id,certeza` (`certa` ou `provavel`), revisado à mão; só as certas contam na régua.
- `tool/midi_partitura_comparar.py` (criar): `comparar(xml_gerado, xml_real) -> dict`.
- `tool/test_midi_partitura_comparar.py` (criar).

## O que fazer

1. Montar o CSV: Chopin `chpn-p01`…`p24` pela regra "Op.28 No.n" (as que existirem no
   índice), Bach `bach_846/847/848…` por "BWV n", Mozart `mz_545_*` e `mz_331_*`, e as
   demais **só com número ou movimento no título** do índice. Para cada linha, guardar
   o `work_id`. Sem palpite: a dúvida vai como `provavel` ou fica de fora.
2. `comparar`: ler os dois MusicXML (music21), juntar todas as notas (altura MIDI e início
   em semínimas contado do compasso 1), ignorar ornamentos e repetições (compare até o
   menor número de compassos escritos), alinhar pelo início do primeiro compasso, e devolver:
   `notas_iguais` (fração das notas reais achadas no gerado com mesma altura e início
   a ±0,02 semínima), `compassos_iguais` (fração dos compassos com o mesmo conjunto de
   notas) e `figuras_iguais` (fração das notas achadas com a mesma duração escrita).
3. CLI: `--pares tool/pianomidi_pares.csv --gerado <pasta> --real-pdmx <pasta> --real-mutopia <pasta>`
   (as pastas de XML do PDMX: `dist/medir/musicxml/<hash>.musicxml`; do Mutopia:
   `dist/mutopia/*.mxl`); imprime a mediana de cada medida e uma linha por par.

## Armadilhas

- A partitura real pode ter repetições escritas só uma vez, apojaturas e andamento
  diferente: por isso a comparação por conjunto de notas, não por sequência.
- Duas edições da mesma obra diferem em 1 ou 2 notas; `notas_iguais` ≥ 0,98 é a meta,
  não 1,0.

## Critérios

| # | Comando | Resultado esperado | Hoje |
|---|---|---|---|
| 1 | `cd tool && ../dist/piloto-midi/venv/bin/python -m unittest test_midi_partitura_comparar -v` | passam, ≥ 5 | falha |
| 2 | `grep -c certa tool/pianomidi_pares.csv` | ≥ 10 | falha |
| 3 | `dist/piloto-midi/venv/bin/python tool/midi_partitura_comparar.py --pares tool/pianomidi_pares.csv --gerado /tmp/claude-1000/p22 --real-pdmx dist/medir/musicxml --real-mutopia dist/mutopia` | imprime `notas_iguais` mediana (número) | falha |
| 4 | `just testes-tool` | passa | falha |

Testes: dois XML iguais dão 1,0; sem uma nota dá < 1; nota deslocada em 1 semínima
não conta; real com 2 compassos a mais não derruba; arquivo faltando vira erro claro.

## Efeito na régua

- Muda: `pares_notas_iguais_mediana` (passa a ter valor).
- Não pode piorar: o resto.

## Decisão do arquiteto (após a parada)

O campo `pares_notas_iguais_mediana` só tem valor a partir do passo 07 (a variante dos passos 01 a 06
usa os 7 pares da linha de base). Neste passo ele não muda, e isso vale como "sem mudança". Aceite o 06
pelos critérios 1 a 4 e pelo medidor "sem piora"; não rode o executor de novo.
