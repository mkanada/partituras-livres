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
  Olhadas em 2026-12-17: **47 de 50** (3 são peças vocais com letra). Falta 1
  para o critério; ver "Conferência visual".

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
  clave de sol e fá. Conferência visual abaixo.
- **Hino nacional austríaco** (parte `Piano`): fica dentro.

### Conferência visual (2026-12-17)

As 50 obras da amostra (semente 1) foram renderizadas e olhadas (primeiros
sistemas de cada uma). Como: MXL tirado da fatia, SVG pelo CLI do fork
(`verovio -t svg --page-width 1400 --adjust-page-height --scale 45 --header none
--footer none`) e foto com o Chromium headless. Não usei o MuseScore.

- **47 de 50 são escrita de teclado a duas mãos.** Critério: 48.
- **3 não são**: nº 6 ("Salmo 78B", melodia com três estrofes e cifras), nº 12
  ("What will you do when the Judge appears", hino a quatro vozes com quatro
  estrofes) e nº 26 ("la miséricorde du Seigneur", canto com letra e cifras).
  Têm a parte `Piano`, por isso o filtro do nome não os pega. Os três têm letra.
- **Duvidosos, contados como piano:** nº 13 (blocos de acordes em colcheias,
  parte "Grand Piano, Piano") e nº 36 (textura coral, 3/4).
- **Letra como filtro não serve:** 649 das 6.147 obras têm letra (10,6%), mas
  metade parece arranjo de piano de canções (Billie Eilish, Lady Gaga,
  "Spiderman") e há falsos positivos (Debussy, Scarlatti). Tirar tudo com letra
  perderia essas obras.
- Com 50 obras, 47 contra 48 está dentro da margem de erro (cerca de ±7 pontos).

