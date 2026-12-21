# Passo 05b: fidelidade das notas (ligadura e grade das durações)

Estado: pendente. Depende do 05 (commitado com a régua pior, de propósito: a régua só
mede o conversor a partir dele).

## Problema

Com o XML real (passo 05), a régua das 335 peças deu: fidelidade_mediana 0,909 (base 0,975),
fusas por peça 87 (base 14), tercinas 73,5 (base 14). Causas medidas:

a. `_legato` (passo 03): nota sustentada é cortada no ataque de outra nota da mesma mão e sai
   em pedaços sem ligadura. Ex.: muss_4, baixo de meia nota sai como dois acordes de semínima.
b. `limpar` (passo 02): a grade é escolhida só pelos inícios; durações curtas viram um passo
   da grade (mendel_op30_4: notas de 1/8 escritas como 1/4). Fidelidade por grade: 1/4 = 0,890.
c. Inícios a meio passo da grade (1/48) saem 0,0208 deslocados (tolerância 0,02).
d. 3 peças não são lidas (chpn-p2, chpn-p3, rav_ondi): IndexError em DOT_MULTIPLIERS.

## O que fazer (`tool/midi_partitura.py`, `tool/test_midi_partitura.py`)

1. Ligadura: quando uma nota é partida (por compasso ou por corte de legato), as partes
   levam `tie` do music21 (start, continue, stop). Não repita o ataque.
2. Durações: a duração final usa a grade mais fina que couber (a grade dos inícios não vale
   como mínimo das durações). Fim da nota cai no múltiplo mais próximo, nunca menor que 1 passo.
3. Início a meio passo da grade: escolha o passo da grade vizinho que preserve a ordem.
4. DOT_MULTIPLIERS: nunca devolva figura com pontos demais; parta a duração em ligadas.
5. Acrescente testes: nota de 2 tempos atravessando um ataque vira 1 nota com ligadura;
   colcheia numa peça de grade 1/4 continua colcheia; as 3 peças acima leem.

## Critérios

1. Testes do módulo no venv do piloto: `cd tool && ../dist/piloto-midi/venv/bin/python -m unittest test_midi_partitura` passa, com os novos.
2. `just testes-tool` continua passando (180 ou mais).
3. Converter as 335 para `dist/piloto-midi/passo05b_xml/` e rodar a régua: convertidas ≥ 332,
   fidelidade_mediana ≥ 0,97, fusas_por_peca_mediana ≤ 40, tercinas_por_peca_mediana ≤ 30.
4. Compassos fechados, clave_ok e vozes_max_2 não podem cair (332).

## Efeito na régua

Fidelidade sobe de 0,909 para ≥ 0,97; fusas e tercinas caem. Não precisa bater a meta final
neste passo: o objetivo é não perder terreno. Se não chegar, devolva as medidas por grade e
PARE, sem tentar mais de 2 vezes.

## Revisão do arquiteto (após a tentativa 1)

A tentativa 1 está no disco, sem commit: convertidas 335, fidelidade 0,9884, aceitas 326, mas
fusas 221 e tercinas 315. Fica valendo (substitui o critério 3 e o fim da seção Efeito):

- Tentativa 3 (e, se precisar, 4): o fim da nota vai para a grade da peça quando o erro cabe na
  tolerância da régua (1/12 absoluto), e nunca gera pedaço ligado de 1/8 na barra por excedente
  pequeno. Parta do código que está no disco.
- Critério 3 novo: convertidas ≥ 332; fidelidade_mediana ≥ 0,97; fidelidade_p10 ≥ 0,95;
  aceitas ≥ 300; fusas e tercinas por peça abaixo de 50% dos valores da tentativa 1 (221 e 315),
  ou seja ≤ 110 e ≤ 157. As metas finais de fusas e tercinas (≤ 4 e ≤ 14) são só indicadores:
  relate, não bloqueie.
- O medidor do 05b e do 05 trata convertidas e armadura como "conferir contra 335": o 05
  ficou DESVIOU só pelas 3 peças que o 05b corrige, então 05 e 05b são validados e medidos
  juntos e commitados num só commit "passo 05b".
- Passo 07: a admissão exclui peças de execução humana (rav_ondi: inícios fora da grade,
  6674 fusas), por exemplo as que passam de 1000 fusas.

## Decisão final do arquiteto (após as tentativas 3 e 4)

Arredondar o fim das notas não baixa fusas e tercinas (medido); o excesso vem da divisão das
notas em partes e de durações fora de figura, e custa fidelidade para reduzir. O código da
tentativa 3 (no disco) vale. O critério 3 passa a ser: convertidas ≥ 332; fidelidade_mediana
≥ 0,97; fidelidade_p10 ≥ 0,95; aceitas ≥ 300; compassos_fechados, clave_ok, vozes_max_2 e
armadura_igual_meta = convertidas. Fusas e tercinas por peça são só indicadores: relate, não
bloqueie (valores da tentativa 3: 187 e 202). Não rode o executor de novo: só validador e medidor,
e commit "passo 05b". Fusas e tercinas ficam como limitação conhecida para o relatório final.
