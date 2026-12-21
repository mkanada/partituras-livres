# 03 - Mãos, vozes e pausas lógicas

## Objetivo

Cada nota limpa recebe **mão** (direita/esquerda) e **voz** (1 ou 2), com no máximo 2
vozes por pauta, e os buracos viram pausas (ainda como dados, não como XML).

## Antes de começar

- Passo 02 pronto: `limpar` com testes passando.

## Arquivos

- `tool/midi_partitura.py` (alterar): `atribuir(notas, midi) -> Partitura`.
- `tool/test_midi_partitura.py` (alterar).

## O que fazer

1. **Mãos:** com 2 faixas cujos nomes contêm "right"/"left" (sem diferenciar
   maiúsculas, tolerando erros de digitação: `piaro right`), direita = a faixa "right".
   Com 2 faixas sem nome útil, a de média de altura maior é a direita. Com 3 ou mais
   faixas ou 1 faixa: juntar tudo e dividir por altura: nota ≥ 60 vai para a direita,
   senão para a esquerda, com uma zona de 5 semitons ao redor do 60 em que a nota
   fica na mão da nota anterior mais próxima no tempo. Resultado: `Partitura` com
   `compassos` e duas `Pauta` (`direita`, `esquerda`).
2. **Vozes** (em cada pauta, **por compasso**): se todas as notas daquele compasso
   formam uma única sequência sem sobreposição, é a voz 1. Senão, abra a voz 2 e
   distribua: as notas mais agudas ou mais longas ficam na voz 1 (acorde mantido
   inteiro) e o resto na 2, **mas só se a divisão diminuir o número de figuras
   escritas** (some as figuras de cada divisão e compare com deixar tudo em uma voz,
   usando ligaduras e acordes); senão corte a nota mais curta até a próxima (legato).
   Nunca passe de 2 vozes por pauta: a nota que sobrar é encurtada.
3. **Pausas:** para cada voz de cada compasso, o buraco antes, entre e depois das
   notas vira `Pausa(inicio, duracao)`; um compasso vazio vira uma pausa do compasso
   inteiro (marque `compasso_inteiro=True`). Pausa nunca cruza uma barra de compasso
   nem uma batida forte do compasso (divida nelas).
4. **Compassos:** a lista de fórmulas de compasso do MIDI dá os limites; troca de
   fórmula no meio vale a partir do seu tick (78 peças têm troca). Anacruse: se o
   primeiro início está depois do tick 0 e antes do fim do primeiro compasso, o
   primeiro compasso fica completo com pausa (não abreviar).

## Armadilhas

- 133 peças têm nota repetida sobreposta: o passo 02 já cortou; não corte duas vezes.
- Voz 2 fica abaixo (haste para baixo) só no XML (passo 05); aqui é apenas o número.
- Um compasso 10/4 (alb_esp3) é legítimo; não invente a fórmula.

## Critérios

| # | Comando | Resultado esperado | Hoje |
|---|---|---|---|
| 1 | `cd tool && ../dist/piloto-midi/venv/bin/python -m unittest test_midi_partitura -v` | todos passam, ≥ 8 testes novos | falha |
| 2 | `dist/piloto-midi/venv/bin/python -I -c "import sys; sys.path.insert(0,'tool'); import midi_partitura as m; p=m.atribuir(m.limpar(m.ler_midi('/home/mauricio/dados/piano-midi.de/midis/muss_4.mid')), m.ler_midi('/home/mauricio/dados/piano-midi.de/midis/muss_4.mid')); print(p.vozes_max())"` | `(1, 2)` ou menos por pauta (direita 1, esquerda 2 no provado) | falha |
| 3 | idem para `alb_esp3.mid` | a fórmula `10/4` aparece em `p.compassos` | falha |

Testes a escrever: duas faixas "Piano right/left"; faixa com erro de digitação; 1
faixa dividida em 60; compasso vazio vira pausa inteira; 3 notas sobrepostas nunca
dão 3 vozes; divisão de voz só quando reduz figuras; troca de fórmula no meio.

## Efeito na régua

- Nenhum campo muda.
- Não pode piorar: nada.
