# 01 - Testes da base e leitor de MIDI

## Objetivo

`just testes-tool` volta a passar e existe o módulo que lê um MIDI em notas, o
alicerce dos passos seguintes.

## Antes de começar

- `git status` limpo. `just testes-tool` falha hoje com `No module named 'mido'`
  em `tool/piloto_midi/test_avaliar.py`.

## Arquivos

- `tool/piloto_midi/test_avaliar.py` (alterar): `pytest.importorskip("mido")` no topo, para pular sem o `mido`.
- `tool/midi_partitura.py` (criar): módulo e CLI (só `argparse` por enquanto).
- `tool/test_midi_partitura.py` (criar): testes; pular com `importorskip` se faltar `mido`.

## O que fazer

1. Em `test_avaliar.py`, pular o arquivo quando o `mido` não existir. Nada mais muda lá.
2. Em `tool/midi_partitura.py`, a função `ler_midi(caminho) -> Midi`, com `Midi` uma
   `dataclass`: `ppq`, `notas` (lista de `Nota(altura, inicio, fim, faixa)`, ticks
   inteiros), `compassos` (lista de `(tick, numerador, denominador)`, a primeira em
   tick 0, 4/4 se não houver), `armadura` (`int|None`: nº de sustenidos, negativo
   para bemóis, da primeira meta `key_signature`; `None` se não houver), `faixas`
   (nome de cada faixa com notas, na ordem).
3. Uma nota é um par `note_on` (velocity > 0) → `note_off` (ou `note_on` vel. 0) da
   mesma altura e canal. Nota aberta no fim fecha no último tick. Nota com fim ≤ início
   ganha 1 tick.
4. Testes com MIDIs criados na hora com `mido` (em `tmp_path`): 2 notas simples, nota
   repetida sobreposta, `time_signature` 6/8, `key_signature` Eb (3 bemóis → -3),
   faixa nomeada.

## Armadilhas

- `key_signature` do `mido` vem como texto (`'Eb'`, `'Dm'`): converta para nº de
  sustenidos/bemóis com uma tabela; menor usa a relativa maior.
- Rode o Python do `dist/piloto-midi/venv`: `dist/piloto-midi/venv/bin/python -m pytest` não existe lá; use `-m unittest` ou escreva os testes em `unittest`.

## Critérios

| # | Comando (na raiz do projeto) | Resultado esperado | Hoje |
|---|---|---|---|
| 1 | `just testes-tool` | sai com 0; 179 ou mais passam, `piloto_midi` pulado | falha |
| 2 | `cd tool && ../dist/piloto-midi/venv/bin/python -m unittest test_midi_partitura -v` | todos passam, 5 ou mais | falha |
| 3 | `dist/piloto-midi/venv/bin/python -I -c "import sys; sys.path.insert(0,'tool'); import midi_partitura as m; r=m.ler_midi('/home/mauricio/dados/piano-midi.de/midis/muss_4.mid'); print(len(r.notas), r.armadura, r.compassos[0])"` | `980 ...` (980 notas) e a armadura do arquivo | falha |

## Efeito na régua

- Nenhum campo muda.
- Não pode piorar: nada.
