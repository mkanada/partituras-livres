# Passo 08 — Das medidas ao nível

**Objetivo:** nível de 1 a 100 para cada música, com o motivo.

## O que o piloto ensinou (2026-12-17, 563 músicas)

Comparar direto a nota da música (`SightDifficulty.score`) com a nota média de
cada nível **não funciona**:

- A nota ordena bem os extremos (Minueto em sol 8,9; Estudos de Chopin
  25 a 50), mas hinos simples a quatro vozes deram 20 a 25 e caíram no nível 99.
  Os pesos de vozes, partes e densidade foram feitos para os exercícios gerados.
- 175 das 400 sorteadas caíram nos níveis 91 a 100, o que é falso.
- A escada não é uma régua crescente: em 42 das 99 passagens de nível, a nota
  média cai. O nível significa "que recurso novo aparece", não só "quão difícil".

## Regra proposta: o maior de dois pisos

1. **Piso dos recursos.** O primeiro nível em que tudo o que a música usa já foi
   liberado (`SightStep.unlocked`, figuras, armaduras, fórmulas e limites da mão).
   Tercina leva ao 33 ou mais; fusa, ao 53 ou mais.
   - Recurso raro não manda: se aparece em menos de cerca de 5% dos compassos,
     vira observação ("só no compasso 12"), não piso.
   - Articulação e dinâmica (35 e 36) não contam: quase toda partitura as traz,
     e não dificultam acertar as notas.
2. **Piso da carga.** Velocidade, saltos, densidade e independência das mãos,
   com pesos recalibrados no passo 09, contra uma curva crescente da escada.

Saída por música: `nivel`, `fase`, `motivo` ("tercinas; mãos independentes"),
`confianca` (`baixa` sem andamento escrito ou com os dois pisos muito distantes),
`trechos` (nível de cada janela).

## Tarefas

- [ ] Tabela recurso → nível **gerada** a partir da escada do zywny-aprendizado,
  não copiada à mão: a escada muda.
- [ ] Gravar a versão da escada e da regra em cada resultado.
- [ ] Nível da música inteira: a janela no percentil 75. Guardar também trechos
  fáceis de músicas difíceis, úteis para os níveis baixos.
- [ ] Testes com peças mínimas, uma por recurso.

## Pronto quando

- [ ] Todo exercício gerado pela escada para o nível N é nivelado em N ± 5.
