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
  Com elas ficam 16.163 obras; sem elas, 13.284 (coluna `dedup`).
- [x] Avaliar as 656 obras com duas partes em que há pauta dupla (melodia +
  piano, quatro mãos). Padrão: ficam fora. Contadas: 661 (ver resultado).

## Pronto quando

- [ ] 50 sorteadas e olhadas: 48 ou mais são para teclado a duas mãos.
  **Não atingido** (ver resultado): 31 das 50 são hinos a quatro vozes.

## Acréscimo ao plano: claves de piano

Além dos filtros listados, exigi **clave de sol na pauta 1 e de fá na pauta 2**.
Sem isso, a amostra tinha 5 de 50 hinos com duas claves de sol ou de fá; com
o filtro, a amostra tem só claves de piano. Custa 1.605 obras (de 18.025).

## Resultado (2026-12-17)

- `tool/select_piano.py` lê os MXL pelas fatias de `dist/` (posição e CRC-32
  do `entries.csv`, sem descompactar o tar.gz). Tempo: ~3,5 min com 4 processos.
  Compassos = número de `<measure>` do MXL: a coluna `song_length.bars` do CSV
  dá resultados errados em obras longas e em fragmentos (ex.: "Scale" de 27 s
  com 1 compasso).
- Contagens, conferidas com o censo:

  | Etapa | Obras | Censo |
  |---|---|---|
  | 1 `no_license_conflict` | 222.856 | 222.856 |
  | 2 com MXL | 222.820 | — |
  | 3 só programa 0 | 183.767 | 183.767 |
  | 4 uma parte, duas pautas, 8+ notas na pauta 2 | 18.025 | 18.025 |
  | 4a … sem duplicatas | 14.837 | 14.837 |
  | 4b … claves de sol e fá (acréscimo) | 16.420 (sem duplicatas: 13.509) | — |
  | 5 de 4 a 200 compassos (MXL) | 16.163 (sem duplicatas: 13.284) | — |

  Sem o filtro 4b, a etapa 5 sem duplicatas dava 14.565, igual ao censo (medido
  numa execução anterior, com a contagem de compassos pelo MXL).
- `dist/piano.csv`: 16.163 linhas; 3.399 com letra e sem duplicatas.
- Obras com duas partes em que uma tem pauta dupla: 661 (censo: 656). Ficam
  fora. A diferença de 5 não foi investigada.
- Erros de leitura do MXL: 0. CRC-32 conferido em todas as leituras.
- `tool/test_select_piano.py`: 37 testes com MXL sintéticos e um teste do
  `piano.csv` real. `pytest tool/`: 78 passam.

### Pronto não atingido: hinos

A amostra de 50 (`dist/piano-amostra.csv`, semente 1) foi conferida pelo título
e pelo CSV, sem abrir a partitura. Marquei 31 de 50 como hinos ou hinos nacionais a
quatro vozes (ex.: "… - Wm. J. Kirkpatrick", "… - J. H. Ruebush"). Eles têm
claves de sol e fá, então o filtro estrutural não os separa.

Testei outros sinais, com os mesmos 50 títulos:

- Compositor em branco no CSV: pega 30 dos 31 hinos, mas também 72% de todo o
  `piano.csv`. Não serve.
- Gênero "classical" e "tags": não separam (os hinos têm as mesmas etiquetas).
- Traços do MXL (vozes por pauta, acordes, pausas, notas por compasso,
  letra, cifra): sobreposição grande. Nenhum separa bem.

Decisão pendente: o plano diz que esses hinos são tocáveis, mas não são escrita
de piano (seção "Armadilha"). Pela amostra, seriam cerca de 60% do catálogo
(31 de 50, com margem de erro grande). Falta decidir o que fazer antes do
passo 07.
