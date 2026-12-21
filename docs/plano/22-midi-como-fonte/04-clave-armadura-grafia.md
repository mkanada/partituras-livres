# 04 - Clave, armadura e grafia

## Objetivo

Cada pauta ganha clave pela tessitura, a armadura vem do arquivo (ou dos semitons) e
as notas são escritas conforme a armadura (Mi bemol maior sem 189 sustenidos).

## Antes de começar

- Passo 03 pronto: `atribuir` com testes passando.

## Arquivos

- `tool/midi_partitura.py` (alterar): `escolher_claves`, `escolher_armadura`, `grafia`.
- `tool/test_midi_partitura.py` (alterar).

## O que fazer

1. **Clave** (por pauta, fixa na peça): média das alturas da pauta ≥ 60 → sol, senão
   fá. Exceção para a regra de piano: pauta direita sempre sol e esquerda sempre fá,
   **a não ser** que mais de 70% das notas daquela pauta fiquem a mais de uma oitava
   do lado errado do dó central (aí inverta). Troca de clave no meio da peça fica fora.
2. **Armadura:** `midi.armadura` se existir (340 de 340 têm). Senão, a que maximiza a
   soma das transições de semitom entre acordes vizinhos, como o MuseScore (as 12 somas
   dos 15 tons; empate vai para a de menos acidentes). Armadura em `Partitura.armadura`.
3. **Grafia:** função `grafar(altura, armadura, contexto) -> (nome_da_nota, alteração)`.
   Notas da escala do tom (maior; para menor, a relativa maior, com sensível
   artificialmente alterada permitida) usam o nome da escala. As demais (cromáticas):
   armadura de sustenidos (> 0) escreve com sustenido, de bemóis (< 0) escreve com
   bemol, C maior (0) escreve com sustenido subindo e com bemol descendo (pela nota
   anterior da mesma voz). Acorde: cada nota separada. Nunca escreva dobrado
   (sustenido duplo, bemol duplo) nem Mi#, Si#, Fá♭, Dó♭ fora da armadura.

## Armadilhas

- Mudança de armadura no meio da peça: ficar com a primeira; não tratar.
- Cuidado com a oitava: Dó♭ (59) é Si3. O music21 usa `octave` do nome da nota.

## Critérios

| # | Comando | Resultado esperado | Hoje |
|---|---|---|---|
| 1 | `cd tool && ../dist/piloto-midi/venv/bin/python -m unittest test_midi_partitura -v` | passam todos, ≥ 8 testes novos | falha |
| 2 | `dist/piloto-midi/venv/bin/python -I -c "import sys; sys.path.insert(0,'tool'); import midi_partitura as m; print(m.grafar(61, 3, None), m.grafar(61, -3, None), m.grafar(66, 0, None))"` | 61 com 3 sustenidos → `('C','#')`; com 3 bemóis → `('D','b')`; 66 em Dó maior sem contexto → `('F','#')` | falha |
| 3 | `just testes-tool` | passa | falha |

Testes a escrever: Sol maior (Fá# da escala sem alteração extra); Mi bemol maior
(Sol♭ cromático escrito com bemol); Ré menor (Dó# sensível); direita em sol e esquerda
em fá no caso comum; pauta direita grave mudando de clave; empate de semitons.

## Efeito na régua

- Nenhum campo muda (ainda sem XML).
- Não pode piorar: nada.
