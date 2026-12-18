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

- [x] Tabela recurso → nível **gerada** a partir da escada do zywny-aprendizado,
  não copiada à mão: `tool/nivelar/lib/escada_zywny.dart` lê `sightSteps` (o
  `unlocked` de cada passo), as figuras e armaduras das receitas, as fórmulas e
  os limites de `SightHandLimits`. Gera `dist/nivelar/escada.json`.
- [x] Gravar a versão da escada e da regra em cada resultado (`versao`: `escada
  7b79c68 · regra 1`, o hash do zywny-aprendizado no momento da geração).
- [x] Nível da música inteira: a janela no percentil 75. Os trechos (o nível de
  cada janela de 8 compassos) ficam no resultado, para os níveis baixos.
- [ ] Testes com peças mínimas, uma por recurso: **feitos para 9 dos 30 recursos**
  da escada (os que o medidor enxerga e que monto sem ambiguidade: `triplet`,
  `thirtySecond`, `tie`, `ledgerLines`, `doubleNotes`, `octaves`,
  `repeatedNote`, `accidental`, `compoundMeter`). Passam pelo medidor de
  verdade (`medirPeca`) e pela escada gerada. Faltam os outros 21, e há
  recursos que o medidor não vê (ver "Limites" do passo 07).

## Pronto quando

- [ ] Todo exercício gerado pela escada para o nível N é nivelado em N ± 5 até o
  nível 60 e em N ± 10 acima (critério trocado no passo 09: acima do 60 a
  escada não traz recurso medível novo, ver "Resultado").
  **Não atingido** (ver "Atualização do passo 09"): 69,6% dos 7.200 exercícios
  (eram 67,9% com ±5 em tudo).

## Resultado (2026-12-17)

Regra 1 (`tool/nivelar/lib/nivel_piano.dart`), escada do zywny-aprendizado no
commit `7b79c68`. Os 30 recursos da escada, do `repeatedNote` (nível 8) ao
`fastLeap` (90); armadura 0 a 7 (níveis 1 a 71); fórmulas 4/4 (1), 3/4 (6), 2/4
(27), 6/8 (28), 12/8 (62); limite de abertura 12 (nível 1), 14 (61), 16 (81);
polifonia numa mão, 4 (1) e 5 (61).

**Curva de carga:** o percentil 90 da pontuação de cada nível (30 exercícios
por subnível), em ordem crescente. Nível 1: 4,5; 20: 9,2; 40: 13,6; 60: 18,0;
80: 18,8; 100: 21,8.

**Exercícios (Pronto quando):** 4.891 de 7.200 dentro de ±5 (67,9%), com
sementes que não são as da curva. Por faixa:

| Níveis | Dentro de ±5 |
|---|---|
| 1 a 20 | 100% |
| 21 a 40 | 83% |
| 41 a 60 | 71% |
| 61 a 80 | 38% |
| 81 a 90 | 25% |
| 91 a 100 | 15% |

**Por que falha acima do 40.** A escada não tem recurso medível novo entre o 79
e o 89, nem entre o 91 e o 100 (a última feature é `cadenza`, no 78, e a
próxima é `fastLeap`, no 90). Esses níveis acrescentam harmonia e textura
(`SightRecipe.harmony`, `devices`, `rightTextures`) que a partitura real não
traz como recurso medido, e a pontuação quase não cresce neles (17 a 18). Com
o que se mede, nenhuma regra separa o 80 do 89. No teste, a parte do nível
atribuída pelos recursos chega ao nível do exercício em 0 de 60 nos 80, 85, 95
e 100. Corrigir isso pede a escada ter recurso medível em cada nível, ou o
medidor enxergar a harmonia e a textura; não é coisa da regra.

**Música real (5.470 obras de piano, `dist/niveis.jsonl`):** mediana 81; 45%
no 91 a 100; 52% no 81 a 100; confiança baixa em 3.485 (64%). É o problema do
piloto, de novo. Não é bug: as janelas reais passam do teto da curva (21,8) e
caem no 100, e o p75 das janelas leva a peça junto. Exemplos: Minueto em sol
(Anh. 116) → 33 (tercinas); Mozart, Minueto em lá bemol (K. 15ff) → 46; Chopin,
Estudo op. 10 nº 5 → 100.

**Termos da pontuação que mais inflam** (média por janela real): `notas_s`
(5,2), `salto` (4,4), `abertura` (1,7), `polifonia` (1,4). Nas janelas acima de
21,8, `salto` vai a 10,8 e `notas_s` a 8,1. O `salto` é o **máximo** de taxa
por janela: mediana 54 st/s na música real, e 268 janelas com exatamente 84,0.
É um máximo, sensível a ornamento. Isso é a entrada do **passo 09** (pesos e
estatística do salto); não mexi nos pesos nem no medidor aqui.

## Atualização do passo 09 (2026-12-17)

Três correções e uma troca de pesos, depois de olhar peças reais:

- **Fórmula de compasso fora da escada** herda da família (2/2 como 2/4, 3/8
  como 3/4, 6/4 e 9/8 como 6/8, irregulares como 12/8): 638 peças (12%) iam ao
  100 só por serem 2/2, 6/4, 3/8, 5/4 ou 9/8.
- **Andamento padrão** agora tira `notas_s` e `salto` da soma (antes só baixava
  a confiança); o passo 07 pedia isso.
- **Limite da mão** entra no `motivo` (antes um 100 por abertura dizia "sem
  recurso novo").
- **Pesos da carga calibrados** no passo 09 (`tool/nivelar/pesos.json`; ver
  `09-calibrar.md`), com a abertura e a polifonia deixando de ser piso. A curva
  passa a sair dos componentes e dos pesos (`pontosDosComponentes`), não do
  `SightDifficulty.score` do zywny. `gerar_escada --pesos zywny` volta aos pesos
  originais.

Resultado agora, com a regra e os pesos calibrados (`dist/niveis.jsonl`):
mediana 46; faixas 1–20: 5%, 21–40: 27%, 41–60: 50%, 61–80: 5%, 81–100: 13%
(no 91 a 100: 12%); confiança baixa em 2.680 de 5.470 (49%). Curva de carga:
nível 1: 4,4; 20: 10,8; 40: 15,0; 60: 26,4; 100: 26,7. **A curva fica chata do
60 em diante**: acima disso a carga não separa nível, só os recursos separam. Os
exercícios: 5.012 de 7.200 (69,6%) dentro de ±5 até o 60 e ±10 acima; do 80 ao
100 quase nenhum fica dentro (a escada não tem recurso medível ali).

## Escolhas deste passo (ver também `tool/nivelar/lib/`)

- **Carga = a pontuação inteira** do `SightDifficulty` (com os pesos da zywny),
  não só os quatro componentes que o plano cita. Os pesos saem no passo 09.
- **Curva no percentil 90**, não na mediana: o piso é "o menor nível que
  consegue exigir esta carga". Com a mediana, o exercício do topo de cada nível
  subia de nível (63,7% dentro de ±5); com o p90, 67,9%.
- **Recurso raro:** menos de 5% dos compassos da peça vira observação. Para
  figuras, a conta é em notas: o medidor não guarda o compasso de cada figura.
- **Figura que a escada não usa** herda o maior nível das figuras de até o
  dobro ou a metade do valor (a semicolcheia pontuada, 18, herda do 9). A fusa
  e as menores (6 tiques ou menos) são o recurso `thirtySecond`, no 53. Sem
  vizinha, o topo (100).
- **Constantes da peça inteira:** armadura, fórmula e figura com 5% das notas
  ou mais valem para a peça toda, e não entram nas janelas.
- **Limite acima do último da escada** (abertura acima de 16 semitons, polifonia
  acima de 5 numa mão) é o nível 100: a escada nunca pede isso.
- **Confiança baixa:** andamento padrão, ou os pisos de recursos e de carga (p75)
  a mais de 30 de distância.
- **Exercício medido como peça de uma janela:** o recurso conta em todos os
  compassos (o exercício não tem compasso a compasso). Por isso a verificação
  testa a regra contra o que o exercício é, não contra o medidor.

## Limites

- **Os níveis ainda não são para mostrar no app sem o autor aprovar a amostra
  do passo 09** (ver `09-calibrar.md`: a correlação com a referência é 0,73, e
  não 0,8).
- **O critério de ±5 não é alcançável só com o que se mede** nos níveis 79 a 89 e
  91 a 100 (ver "Resultado"). Isso é uma decisão a tomar: mudar a escada (um
  recurso medível em cada nível), mudar o medidor, ou aceitar faixas de nível
  mais largas nesses trechos.
- **21 recursos da escada sem peça mínima** (ver "Tarefas").
- **Figuras:** o medidor não tem o compasso de cada figura, então o corte de 5%
  das figuras é pela contagem de notas (proxy).
- **Versão:** o `escada.json` grava o hash do zywny. Se a escada mudar, gere de
  novo e nivele de novo; os resultados antigos dizem de que escada vieram.

## Como rodar

```
cd tool/nivelar && dart pub get                         # uma vez
cd tool/nivelar && dart run bin/gerar_escada.dart       # dist/nivelar/escada.json (~20 s)
cd tool/nivelar && dart run bin/nivelar.dart            # dist/niveis.jsonl (precisa do passo 07)
cd tool/nivelar && dart run bin/verificar_escada.dart   # o "pronto quando" (~1 min)
cd tool/nivelar && dart test                            # regras e peças mínimas
```

O zywny-aprendizado é preciso ao lado (`../../../zywny-aprendizado`), como no
passo 07. Cada linha de `dist/niveis.jsonl` tem `hash`, `ok`, `nivel`, `fase`,
`motivo`, `codigos` (o motivo sem idioma, para o `level_why` do índice; passo
10), `confianca`, `pisos` (`recursos`, `carga`, `constantes`), `trechos`
(`[de, ate, nivel]` por janela), `observacoes` e `versao`.
