# 02 - Limpar as notas: grade, legato, durações, acordes

## Objetivo

Das notas lidas sai uma lista **limpa**: início e fim em figuras escritas
(inclusive pontuadas e tercinas), sem sobreposição na mesma altura, acordes
agrupados. É o que evita as 279 notas em grupos 12:7 de 128avos que o
`makeNotation` gera com durações cruas.

## Antes de começar

- Passo 01 pronto: `just testes-tool` passa.

## Arquivos

- `tool/midi_partitura.py` (alterar): `limpar(midi) -> list[NotaLimpa]`.
- `tool/test_midi_partitura.py` (alterar): testes novos.

## O que fazer

1. **Escolha da grade** (por peça): a mais grossa, entre 1/4, 1/6, 1/8, 1/12 e 1/24
   de semínima, em que ≥ 97% dos inícios já caem exatamente. A ideia, e a tabela
   de resultados, estão em `docs/plano/21-piloto-midi-partitura.md`; há um
   protótipo em `tool/piloto_midi/snap.py` (pode ler; reescreva com a estrutura nova).
2. **Cortar legato:** na mesma altura, o fim de uma nota nunca passa do início da
   próxima; em alturas diferentes da mesma voz isso fica para o passo 03.
3. **Encaixar durações:** início e fim arredondados à grade; duração mínima = 1 passo
   da grade. Depois, a duração é levada à figura escrita mais próxima: potências de 2,
   pontuadas (3/2) e tercinas (2/3) das figuras, de 1/16 até a semibreve; o que for
   maior que a figura é dividido em ligaduras **no passo 05**, não aqui. A duração
   encaixada nunca passa do início da próxima nota **da mesma mão e altura**.
4. **Acordes:** notas da mesma mão com mesmo início e mesma duração encaixada formam
   um acorde (campo `alturas`).
5. `NotaLimpa(alturas: tuple[int], inicio: Fraction, duracao: Fraction, faixa: int)`,
   com `inicio` e `duracao` em semínimas, `fractions.Fraction`.

## Armadilhas

- Nota longa (pedal) que atravessa muitas notas da outra mão: **não** a corte; só
  corte contra a mesma altura.
- Tercinas de colcheia = 1/3 de semínima; de semicolcheia = 1/6. Quarto de semínima é a
  semicolcheia.
- Referência provada (pode ler): `/tmp/claude-1000/-home-mauricio-IdeaProjects-musescore-browser/6d074898-c3ad-4586-a91f-257ea3b6b491/scratchpad/prova1/gera3.py`, que faz o encaixe antes do `makeNotation`. Se a pasta não existir, ignore.

- **Grade e obras iguais:** a régua mostrou que a grade de ≥ 97% desloca notas de 1/24
  (ex.: `pathetique_2`, grade 1/12: a nota em 9,875 vira 9,833, mas 9,875 é colcheia
  certa). Se `pares_notas_iguais_mediana` ficar abaixo de 0,98 por isso, suba o limite de
  97% para 99,5% (e caia para 1/24 quando nenhuma grade mais grossa serve); anote o
  limite escolhido e o efeito nas tercinas e fusas.

## Critérios

| # | Comando | Resultado esperado | Hoje |
|---|---|---|---|
| 1 | `cd tool && ../dist/piloto-midi/venv/bin/python -m unittest test_midi_partitura -v` | passam todos, incluindo ≥ 8 testes de `limpar` | falha |
| 2 | `dist/piloto-midi/venv/bin/python -I -c "import sys; sys.path.insert(0,'tool'); import midi_partitura as m; r=m.limpar(m.ler_midi('/home/mauricio/dados/piano-midi.de/midis/mz_545_2.mid')); print(sum(len(n.alturas) for n in r))"` | número ≥ 1900 | falha |
| 3 | `just testes-tool` | passa | falha |

Testes de `limpar` a escrever: legato na mesma altura cortado; nota repetida
sobreposta; grade 1/4 escolhida para só semicolcheias; grade 1/6 para tercinas de
semicolcheia; durações 0,30 e 0,28 de semínima viram 0,25; acorde agrupado; pedal
longo não cortado; duração mínima.

## Efeito na régua

- Nenhum campo muda (o conversor ainda não escreve XML).
- Não pode piorar: nada.
