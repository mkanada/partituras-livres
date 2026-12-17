# Passo 07 — Medir cada música

**Objetivo:** `dist/medidas.jsonl`, uma linha por música, com o que ela exige.

**Como:** o zywny-aprendizado já lê MusicXML com o Verovio
(`loadMusic`/`readMusic`, em `lib/music_reading/`) e já tem a fórmula da leitura
(`SightDifficulty`, em `lib/sight_reading/sight_difficulty.dart`). Reaproveitar
(D12) numa ferramenta que roda só no PC, ao gerar os dados. O app não depende
do zywny.

## Tarefas

- [ ] Ferramenta Dart de linha de comando que percorre `dist/piano.csv`.
  Os arquivos `.mxl` precisam ser descompactados antes do `loadMusic`.
  Não importar `sight_music_estimate.dart`: puxa o Flutter e não roda com `dart`.
- [ ] Para cada janela de 8 compassos: os 12 componentes do `SightDifficulty`.
  Os máximos (salto, abertura) da peça inteira não servem: um compasso raro
  dominaria uma peça longa.
- [ ] Para a música: os recursos que usa, com os nomes de `SightFeature`
  (`triplet`, `compoundMeter`, `twoAgainstThree`…), e em que compassos.
  `sightFeaturesOf` só aceita exercício gerado; falta a versão para `MusicPiece`.
- [ ] Figuras usadas, armadura, fórmulas de compasso, extensão de cada mão.
- [ ] Marcar o andamento como `escrito` ou `padrão`. Sem andamento, o Verovio
  usa 120 e a velocidade medida não vale.
- [ ] Erros registrados por arquivo; a passada continua e pode ser retomada.

## Pronto quando

- [ ] 97% ou mais das obras medidas. No piloto: 563 de 576 (97,7%), 0,43 s cada
  (cerca de 1h50 para todas, num processo só).
