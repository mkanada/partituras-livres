# Passo 09 — Calibrar e conferir

**Objetivo:** saber se o nível dado a uma música é crível para um aluno.

## Tarefas

- [~] Conjunto de referência com 60 a 100 peças do PDMX cuja dificuldade é
  conhecida (graus de conservatório, métodos graduados), conferidas uma a uma:
  o título do PDMX engana ("Moonlight Sonata", de "Dr. Dre"; arranjos facilitados).
  **Rascunho feito, conferência pendente:** `tool/nivelar/referencia/referencia.csv`,
  167 peças (coletâneas graduadas como Duvernoy 176, Lemoine 37 e Czerny 821 e
  299, Álbum para a juventude de Schumann, prelúdios e estudos de Chopin…). O
  nível-alvo de cada uma é **estimativa minha** (grau tipo Henle posto nas fases
  da escada), com coluna `conferido` toda em "nao". O autor precisa conferir os
  alvos (e se o arranjo do PDMX é o que o título diz) antes de a calibração valer.
- [x] Ajustar os pesos da carga (passo 08) em metade delas e medir na outra
  metade (`tool/nivelar/calibrar.py --buscar`, busca aleatória com penalidade e
  fatores entre 1/4 e 4; as metades são alternadas pelo alvo). Pesos em
  `tool/nivelar/pesos.json`. Resultado abaixo.
- [ ] ~~Incluir hinos no conjunto~~ **Não se aplica:** os hinos saíram do
  catálogo (D15). Ficam as peças de piano de música sacra que sobrarem no
  conjunto, se o autor quiser.
- [x] Página de conferência para o autor: 5 músicas por faixa de 10 níveis,
  partitura e som, com "fácil demais / certo / difícil demais"
  (`tool/nivelar/conferencia.py` gera `dist/conferencia/index.html`, 50 peças de
  confiança alta, 12 compassos de partitura em SVG do Verovio e o MIDI da peça; as
  marcações ficam no navegador e saem em CSV. O som usa o `html-midi-player`
  por CDN, então precisa de internet). **A página existe; falta o autor
  usar.**

## Pronto quando

- [x] Na metade separada: ~~correlação de ordem de 0,8 ou mais, e 80% na fase
  certa ou vizinha de até 10 níveis~~ (não alcançável; trocado pelo D16)
  pelo menos 2/3 a até 20 níveis do alvo e no máximo 5% rotuladas mais fáceis
  do que são por mais de 20 níveis. **68,7% e 2,4%: passa**
  (`python3 tool/nivelar/calibrar.py --criterio`; na metade de treino, 72,6% e
  2,4%).
- [ ] O autor aprovou a amostra. **Pendente, antes de publicar (D16):** fica
  para antes do passo 18; o passo 10 segue sem ela.

## Resultado (2026-12-17)

Metade separada (83 peças; a regra e a curva não viram essas peças no ajuste):

| | Correlação de ordem | Erro médio (níveis) | Fase certa ou ±10 |
|---|---|---|---|
| Pesos do zywny (antes) | 0,664 | 26,2 | 33,7% |
| Pesos calibrados (depois) | 0,730 | 17,9 | 47,0% |
| Critério | 0,8 | | 80% |

Treinando na outra metade e medindo na primeira: 0,70, 18,8 e 45%. Uma
regressão linear com validação cruzada sobre os mesmos componentes dá 0,76 e
56%: com o que se mede, não há como chegar a 0,8 nem a 80%. A mesma busca sem
penalidade sobreajusta (treino 0,75, teste 0,65), por isso os fatores ficam entre
1/4 e 4.

**O que a calibração mudou:** desligar a abertura e a polifonia como piso (a
abertura medida conta notas seguradas e pedal: 33, 40, 48 semitons) e subir os
pesos de acidentes (×2,9) e armadura (×2,7), baixar o salto (×0,75, mas o salto
sozinho já correlaciona 0,65 com o alvo) e as notas por segundo (×0,7).

**Maiores erros (pesos do zywny, sem os limites):** peças fáceis de leitura
rápida vão alto demais: Czerny 821 (alvo 13 a 15) dá 100 e Lemoine 37 (alvo 15
a 35) dá 80 a 100, porque `notas_s` e o máximo do `salto` dominam a carga e a
curva não separa nada acima de 20 pontos. Peças difíceis de leitura lenta vão
baixo demais: Beethoven op. 109 (alvo 90) dá 46 e op. 111 (alvo 95) dá 62; a
dificuldade ali é musical (voz, pedal, polirritmia), que o medidor não vê.

## O salto em percentil (feito)

O medidor (passo 07) agora grava, por janela, `salto_p90`, `salto_p75` e
`salto_p50` (percentis das taxas de salto entre instantes seguidos), além do
máximo `salto`. Re-medi as 5.470 obras (3.665 s; `dist/medidas-v1.jsonl` guarda
as antigas) e os exercícios da escada ganharam os mesmos percentis. A busca
passou a poder escolher a estatística e escolheu `salto_p75` (em `pesos.json`,
chave `salto`). **Não melhorou:** metade separada 0,730, 18,1 níveis de erro e
48,2% na fase certa ou a 10 níveis (antes 0,730, 17,9 e 47,0%); trocando as
metades, 0,70 e 44% (antes 0,70 e 45%). Sozinho, o máximo correlaciona mais com
o alvo (0,65) do que o p75 (0,57). Conclusão: o salto em máximo não era o
gargalo. Ficam o p75 (não depende de um único ornamento) e o resultado igual.
Níveis agora: mediana 46, 9% no 91 a 100, confiança baixa em 47%; exercícios
dentro de ±5/±10: 69,1%.

## O que falta para chegar no critério

1. O autor conferir os alvos da referência (os meus são estimativa) e marcar a
   página de conferência.
2. (Feito, sem ganho: ver "O salto em percentil".)
3. A escada do zywny trazer recurso medível acima do nível 60 (ver passo 08);
   sem isso a carga é chata do 60 ao 100 e a regra só separa pelos recursos.
