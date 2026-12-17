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

- [x] `tool/select_piano.py` (com testes): aplica os filtros acima e grava
  `hash`, título, compositor, compassos, letra, cifra (e `dedup` e
  `notas_pauta2`).
- [x] Manter as duplicatas: o app já tem o filtro "sem duplicatas" (`is_dedup`).
  Com elas ficam 6.147 obras; sem elas, 5.145 (coluna `dedup`).
- [x] Avaliar as 656 obras com duas partes em que há pauta dupla (melodia +
  piano, quatro mãos). Padrão: ficam fora. Contadas: 661 (ver resultado).

## Pronto quando

- [ ] 50 sorteadas e olhadas: 48 ou mais são para teclado a duas mãos.
  Conferência por título (60 sorteadas, semente 7): 1 hino, ver resultado.
  Falta olhar as partituras (não dá para fazer daqui).

## Acréscimos ao plano

- **Claves de piano:** além dos filtros listados, sol na pauta 1 e fá na pauta 2
  (acréscimo de 2026-12-17). Sem isso, havia hinos com duas claves iguais.
- **Hinos fora (D15, 2026-12-17):** hinos a quatro vozes têm a parte
  `Grand Piano`. Ficam fora pelo nome da parte. Medido em
  `docs/DECISOES.md` (D15).

## Resultado (2026-12-17)

- `tool/select_piano.py` lê os MXL pelas fatias de `dist/` (posição e CRC-32
  do `entries.csv`, sem descompactar o tar.gz). Tempo: ~3,5 min com 4 processos.
  Compassos = número de `<measure>` do MXL: a coluna `song_length.bars` do CSV
  dá resultados errados em obras longas e em fragmentos (ex.: "Scale" de 27 s
  com 1 compasso).
- Contagens:

  | Etapa | Obras | Censo |
  |---|---|---|
  | 1 `no_license_conflict` | 222.856 | 222.856 |
  | 2 com MXL | 222.820 | — |
  | 3 só programa 0 | 183.767 | 183.767 |
  | 4 uma parte, duas pautas, 8+ notas na pauta 2 | 18.025 | 18.025 |
  | 4a … sem duplicatas | 14.837 | 14.837 |
  | 4b … claves de sol e fá | 16.420 | — |
  | 4x … fora: hinos (`Grand Piano`) | −10.019 | — |
  | 4c/4d … não é hino (sem duplicatas) | 6.401 (5.367) | — |
  | 5 de 4 a 200 compassos (MXL) | 6.147 (sem duplicatas: 5.145) | — |

  Sem os filtros de claves e de hinos, a etapa 5 sem duplicatas dava 14.565,
  igual ao censo (medido numa execução anterior, com a contagem de compassos
  pelo MXL).
- `dist/piano.csv`: **6.147 linhas**, 5.145 sem duplicatas, 550 delas com letra.
- Obras com duas partes em que uma tem pauta dupla: 661 (censo: 656). Ficam
  fora. A diferença de 5 não foi investigada.
- Erros de leitura do MXL: 0. CRC-32 conferido em todas as leituras.
- `tool/test_select_piano.py`: 39 testes com MXL sintéticos e um teste do
  `piano.csv` real.

### Conferência da seleção

- **Hinos fora (40 excluídas, semente 7, por título):** 38 são hinos. Um
  estudo de piano de Czerny ("Die Schule der linken Hand") foi excluído por
  engano; é o único falso positivo visto. Dois cânticos em árabe ficam fora
  (provável hino; não confirmei).
- **Dentro (60 aceitas, semente 7, por título):** 58 são peças de piano. Um é
  hino ("ST. OLAVE", de Robert Hudson). Canções infantis e um natal entram
  (não são hinos a quatro vozes).
- **Amostra oficial de 50** (`dist/piano-amostra.csv`, semente 1): todas com
  clave de sol e fá. Ainda não foram olhadas no MuseScore.
- **Hino nacional austríaco** (parte `Piano`): fica dentro.
