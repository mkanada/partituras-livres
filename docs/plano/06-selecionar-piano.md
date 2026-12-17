# Passo 06 — Selecionar piano de verdade

**Objetivo:** `dist/piano.csv`, com as obras que são para piano, duas mãos.

**Armadilha:** a coluna `tracks` do PDMX não serve sozinha. Piano é o
instrumento padrão do MuseScore, e a maioria das obras "de piano" é melodia de
uma pauta só (cantos, rabeca).

## Censo (2026-12-17, todos os MXL abertos)

| Filtro | Obras |
|---|---|
| `no_license_conflict` (D1) | 222.856 |
| só programa 0 (piano) em `tracks`, com MXL | 183.767 |
| uma parte, duas pautas, 8 notas ou mais na pauta 2 | 18.025 |
| e `subset:deduplicated` | 14.837 |
| e de 4 a 200 compassos | 14.565 |

Das 14.837, 3.664 têm letra. Muitas das outras também são hinos a quatro vozes
(SATB em duas pautas): são tocáveis, mas não são escrita de piano.

## Tarefas

- [ ] `tool/select_piano.py` (com testes): aplica os filtros acima e grava
  `hash`, título, compositor, compassos, letra, cifra.
- [ ] Manter as duplicatas: o app já tem o filtro "sem duplicatas" (`is_dedup`).
  São 18.025 obras com elas e 14.837 sem.
- [ ] Avaliar as 656 obras com duas partes em que há pauta dupla (melodia +
  piano, quatro mãos). Padrão: ficam fora.

## Pronto quando

- [ ] 50 sorteadas e olhadas: 48 ou mais são para teclado a duas mãos.
