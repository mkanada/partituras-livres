| Passo | Tentativa | Executor | Validador | Medidor | Régua | Observação |
|---|---|---|---|---|---|---|
| 01 | 1 | FEITO | APROVADO | DESVIOU | não medido | o medidor não rodou: o comando da régua aponta para `dist/pianomidi/mxl`, que só existe a partir do passo 07 |
| 01 | 2 (só medidor) | não refeito | não refeito | NO_RUMO | pecas=335 convertidas=335 compassos_fechados=0 clave_ok=260 armadura_igual_meta=335 vozes_max_2=72 fidelidade_mediana=0.9754 fidelidade_p10=0.6918 fusas_por_peca_mediana=14 tercinas_por_peca_mediana=14 pares_notas_iguais_mediana=0.2783 pares_medidos=7 aceitas=0 | medição com a variante da linha de base (00-objetivo, passos 01 a 06); todos os campos iguais à linha de base, dentro da tolerância; commit do passo 01 |
| 02 | 1 | FEITO | APROVADO | NO_RUMO | pecas=335 convertidas=335 compassos_fechados=0 clave_ok=260 armadura_igual_meta=335 vozes_max_2=72 fidelidade_mediana=0.9754 fidelidade_p10=0.6918 fusas_por_peca_mediana=14 tercinas_por_peca_mediana=14 pares_notas_iguais_mediana=0.2783 pares_medidos=7 aceitas=0 | sem mudança nos campos. Observação do validador: `just testes-tool` pula os testes de midi_partitura (venv sem mido; vem do passo 01) |
| 03 | 1 | FEITO | APROVADO | NO_RUMO | pecas=335 convertidas=335 compassos_fechados=0 clave_ok=260 armadura_igual_meta=335 vozes_max_2=72 fidelidade_mediana=0.9754 fidelidade_p10=0.6918 fusas_por_peca_mediana=14 tercinas_por_peca_mediana=14 pares_notas_iguais_mediana=0.2783 pares_medidos=7 aceitas=0 | sem mudança (esperado: a régua da variante lê `ticks_snap`, que o passo 03 não altera). Observação do validador: em 3/8, a batida vira colcheia (pausa de 3 colcheias sai em 3 pausas); sem teste, vale conferir no 04 ou 05 |
| 04 | 1 | FEITO | APROVADO | NO_RUMO | pecas=335 convertidas=335 compassos_fechados=0 clave_ok=260 armadura_igual_meta=335 vozes_max_2=72 fidelidade_mediana=0.9754 fidelidade_p10=0.6918 fusas_por_peca_mediana=14 tercinas_por_peca_mediana=14 pares_notas_iguais_mediana=0.2783 pares_medidos=7 aceitas=0 | sem mudança (a régua da variante não mede clave nem grafia). Observações do validador: (1) a clave usa a regra de piano (direita sol, esquerda fá, inverte com >70% das notas fora da oitava); o item 1 do passo fala em média ≥ 60, que não entrou. Para o arquiteto confirmar; a régua mede a regra implementada. (2) `grafar` é por nota e precisa de `menor=partitura.menor` no passo 05 |
| 05 | 1 | BLOQUEADO | não roda | não roda | fidelidade_mediana=0.9089 (base 0.9754; tolerância 0.005), fidelidade_p10=0.7377, fusas_por_peca_mediana=87, tercinas_por_peca_mediana=73.5, pares_notas_iguais_mediana=0.399, aceitas=97; compassos_fechados=332, clave_ok=332, vozes_max_2=332 (números do executor, não do medidor) | PARADA: a régua piorou (fidelidade, fusas e tercinas) e 3 peças não são lidas (chpn-p2, chpn-p3, rav_ondi). Causas nos passos 02 e 03 (ver Parada no passo 05) |
| 05 | 2 (só validador e medidor; código já commitado em 04b5200) | não refeito | APROVADO | DESVIOU | pecas=335 convertidas=332 compassos_fechados=332 clave_ok=332 armadura_igual_meta=332 vozes_max_2=332 fidelidade_mediana=0.9089 fidelidade_p10=0.7377 fusas_por_peca_mediana=87 tercinas_por_peca_mediana=73.5 pares_notas_iguais_mediana=0.3992 pares_medidos=7 aceitas=97 | medido com `--xml dist/piloto-midi/passo05_xml --pares regua/pares_linha_de_base.csv` (apontamento do coordenador, pela nota do passo 05). Pela regra do 00-objetivo é DESVIOU: convertidas 335 -> 332 e armadura_igual_meta 335 -> 332, tolerância de piora 0 (são as 3 peças que não leem: chpn-p2, chpn-p3, rav_ondi). A nota do passo 05 só isenta fidelidade, fusas e tercinas. O medidor deu NO_RUMO porque o apontamento do coordenador estreitou a regra a compassos, clave e vozes: erro do coordenador. Nova tentativa do executor do 05 não foi feita: o usuário pediu só validador e medidor e seguir para o 05b (que trata as 3 peças). Decisão para o usuário/arquiteto. |
| 05b | 1 | BLOQUEADO | não roda | não roda | pecas=335 convertidas=335 fidelidade_mediana=0.9884 fidelidade_p10=0.9689 fusas_por_peca_mediana=221 tercinas_por_peca_mediana=315 pares_notas_iguais_mediana=0.3992 pares_medidos=7 aceitas=326 (números do executor, não do medidor; tentativa 1 do executor) | PARADA: critério 3 falhou (fusas 221 > 40; tercinas 315 > 30). Os critérios 1, 2 e 4 passaram. Duas tentativas, o máximo do passo. Arquivos do 05b ficaram no disco, sem commit (`tool/midi_partitura.py`, `tool/test_midi_partitura.py`). Ver Parada no passo 05b |
| 05b | 3 | BLOQUEADO | não roda | não roda | convertidas=335 fidelidade_mediana=0.9871 fidelidade_p10=0.9641 fusas_por_peca_mediana=187 tercinas_por_peca_mediana=202 aceitas=317 compassos_fechados=335 clave_ok=335 vozes_max_2=335 (números do executor, não do medidor) | BLOQUEADO pelos critérios 3e (fusas 187, meta ≤ 110) e 3f (tercinas 202, meta ≤ 157). O executor parou pela regra antiga de duas tentativas, mas a Revisão do arquiteto autoriza a tentativa 4 ("Tentativa 3 (e, se precisar, 4)"); o coordenador roda a 4 com a falha copiada. Critérios 1, 2, 3a a 3d, 4 e os do 05 passaram. Mudanças: fim da nota à grade de 1/12 (_fim_em_passos), figura comum em peças sem tercina (_figura_para), excesso na barra (_fim_na_barra). Sem commit. |
| 05b | 4 | BLOQUEADO | não roda | não roda | convertidas=335 fidelidade_mediana=0.9871 fidelidade_p10=0.9641 fusas_por_peca_mediana=187 tercinas_por_peca_mediana=202 aceitas=317 compassos_fechados=335 clave_ok=335 vozes_max_2=335 armadura_igual_meta=335 (números do executor, não do medidor; código igual ao da tentativa 3) | BLOQUEADO pelos critérios 3e e 3f pela segunda vez. A tentativa 4 é a última que a Revisão do arquiteto autoriza. O executor testou uma tolerância de 15% (não é a do plano): fusas não caem (187), tercinas caem para 184, fidelidade igual. Não é adotada. Pasta de experimento dist/piloto-midi/passo05b_var15_xml/ (670 arquivos, 413 MB, fora do git) criada pelo executor. Sem commit. Decisão para o arquiteto (ver Parada no passo 05b, segunda parada). |
| 05 (junto com o 05b) | 3 (só validador; sem executor) | não refeito | APROVADO | não roda | — | Validador do 05 com os critérios 1 a 5 do 05: 66 testes OK no venv piloto; muss_4 com 31 `<rest>`; `just testes-tool` 180 passed, 2 skipped. Ressalvas: alterações não commitadas (esperado); teste renomeado `test_duracao_minima_e_um_passo_fino` (F(1,4) -> F(1,24)), que é o item 2 do 05b; o venv de `just testes-tool` não tem `mido`, então os 66 pulam nele. |
| 05b | 3 (validador e medidor; sem executor) | não refeito | APROVADO | NO_RUMO | convertidas=335 compassos_fechados=335 clave_ok=335 armadura_igual_meta=335 vozes_max_2=335 fidelidade_mediana=0.9871 fidelidade_p10=0.9641 fusas_por_peca_mediana=187 tercinas_por_peca_mediana=202 pares_notas_iguais_mediana=0.3992 pares_medidos=7 aceitas=317 | Validador pelos critérios vigentes (Decisão final do 05b): 66 testes OK no venv piloto, 180 passed no just, convertidas 335, fidelidade 0.9871, p10 0.9641, aceitas 317. Medidor pela Decisão final, com 05 e 05b medidos juntos: fusas e tercinas só indicadores. Ressalva: a tabela de 00-objetivo ainda dá tolerância 0 para fusas e tercinas; por essa tabela seria DESVIOU. Medida na pasta dist/piloto-midi/passo05b_xml (números batem com a tentativa 3). Commit "Plano 22, passo 05b" com os passos 05 e 05b. |

Obs.: o código do passo 05 está commitado em 04b5200 (junto com o 05b, os textos da nota e a ordem); os números acima são de hoje.

## Parada no passo 01

Motivo: falha do plano, não do código. O comando da seção Régua do `00-objetivo.md` (sem argumentos) sai com erro antes do passo 07, porque o padrão `dist/pianomidi/mxl` ainda não existe. O executor e o validador aprovaram o passo; o medidor não mediu nada. Nova tentativa do executor não mudaria o resultado (a régua não pode ser alterada, o `SHA256SUMS` protege), por isso não foi repetido. Os arquivos do passo 01 ficaram no disco sem commit.

Resposta completa do executor (tentativa 1):

```
RESULTADO: FEITO
ARQUIVOS:
- tool/piloto_midi/test_avaliar.py (alterado): `import pytest` e `pytest.importorskip("mido")` antes de `import avaliar`. Nada mais mudou.
- tool/midi_partitura.py (criado): dataclasses `Nota(altura, inicio, fim, faixa)` e `Midi(ppq, notas, compassos, armadura, faixas)`, `ler_midi(caminho)` e CLI com argparse.
- tool/test_midi_partitura.py (criado): 9 testes em unittest (duas notas, nota repetida sobreposta, velocity 0, 6/8, 4/4 padrão, armadura com relativa maior, faixa nomeada, nota aberta até o fim, fim = início + 1 tick).

Nada foi commitado nem enviado. Não toquei em regua/, no plano nem em estado.md. O `estado.md` já estava não rastreado antes de eu começar.

CRITERIOS:
1: passou. `just testes-tool` saiu com 0: 180 passed, 2 skipped (test_avaliar.py e test_midi_partitura.py, por falta de mido no ~/.venvs/partituras-tool). Meta era 179 ou mais.
2: passou. `cd tool && ../dist/piloto-midi/venv/bin/python -m unittest test_midi_partitura -v`: 9 testes, OK.
3: passou. `ler_midi('.../muss_4.mid')` deu `980 5 (0, 4, 4)`. A armadura 5 vem do próprio arquivo.

MOTIVO: não se aplica.

Decisões que o passo deixou em aberto (para os passos seguintes):
- Notas sobrepostas na mesma tecla: o note_off fecha a nota mais antiga (FIFO), pareando por faixa, canal e altura.
- `Nota.faixa` é o índice dentro de `Midi.faixas`. `faixas` lista só as faixas com notas, na ordem do arquivo; nome vazio se a faixa não tem `track_name`.
- O teste de mido ausente usa `unittest.SkipTest` (e não `importorskip`), porque `importorskip` é do pytest e o venv dist não tem pytest. Pytest também pula o arquivo com esse mecanismo.
- `armadura` pega a meta `key_signature` de tick mais cedo entre todas as faixas. Um nome fora da tabela de 30 (os valores que o mido devolve) levanta ValueError.
- Compassos: no mesmo tick vale o último; se não há fórmula no tick 0, entra (0, 4, 4).
- Sem commit: o executor não recebeu esse passo, e o commit por passo fica para quem coordena.
```

Resposta completa do validador (tentativa 1):

```
RESULTADO: APROVADO

CRITERIOS:
1. passou | esperado: sai com 0; 179 ou mais passam; piloto_midi pulado | obtido: EXIT=0; "180 passed, 2 skipped in 2.78s"; os pulados são "SKIPPED tool/piloto_midi/test_avaliar.py:5: could not import 'mido'" e "SKIPPED tool/test_midi_partitura.py:14: mido ausente" (ambos por falta de mido no venv do just, que é o esperado).
2. passou | esperado: todos passam, 5 ou mais | obtido: "Ran 9 tests in 0.007s / OK", EXIT=0 (9 testes: duas notas, sobreposta, velocity 0, 6/8, sem compasso, armadura por meta e relativa maior, faixa nomeada, nota aberta, fim igual ao início).
3. passou | esperado: "980 ..." e a armadura do arquivo | obtido: "980 5 (0, 4, 4)". Conferido de forma independente com mido no muss_4.mid: key_signature key='B' (5 sustenidos) e time_signature 4/4. Armadura 5 correta.

Verificações extras:
- sha256sum -c SHA256SUMS na regua/: medir.py, test_medir.py e pares_linha_de_base.csv com SUCESSO.
- git status --short: M tool/piloto_midi/test_avaliar.py; ?? docs/plano/22-midi-como-fonte/estado.md (permitido); ?? tool/midi_partitura.py; ?? tool/test_midi_partitura.py. Todos estão na seção "Arquivos" do passo 01 ou são o estado.md. Caches (.pytest_cache, __pycache__) estão no ignore. git diff --stat: 1 arquivo, 5 inserções, 1 remoção.
- git diff de tool/piloto_midi/test_avaliar.py: só acrescenta "import pytest" e "pytest.importorskip('mido')" antes do import de avaliar. Nenhum teste apagado, pulado ou afrouxado.
- tool/midi_partitura.py: código geral, sem ramo que reconheça o caso de teste. A tabela ARMADURA cobre os 30 nomes de key do mido com valores corretos (menores pela relativa maior, bemóis negativos). Nota: par note_on/note_off por (canal, altura), fila FIFO, nota aberta fecha no fim do arquivo, fim <= início ganha 1 tick. CLI com argparse.
- tool/test_midi_partitura.py: arquivo novo, com os 5 casos pedidos mais 4 extras; pula com SkipTest se faltar mido.

FALHAS: nenhuma no critério. Observações para o próximo executor (não reprovam):
- Ainda não há commit do passo 01: HEAD é cc3f2e4. O passo pede commit na main com a mensagem "Plano 22, passo 01: <o que fez>" e a linha "Co-Authored-By: Claude Haiku 5.5 <noreply@anthropic.com>". O estado.md também precisa entrar nesse commit, se for para registrar o estado.
- Por ser pulado no venv do just (sem mido), test_midi_partitura só roda com dist/piloto-midi/venv (é como os critérios 2 e 3 foram medidos). A contagem de 180 passando é mais que os 179 de base, sem regressão.
```

Resposta completa do medidor (tentativa 1):

```
RESULTADO: DESVIOU

REGUA: não rodou. `dist/piloto-midi/venv/bin/python docs/plano/22-midi-como-fonte/regua/medir.py` (sem argumentos, como escrito em 00-objetivo.md) saiu em 0,1 s com o erro: `pasta de XML inexistente: /home/mauricio/IdeaProjects/musescore_browser/dist/pianomidi/mxl`. A pasta não existe (`dist/pianomidi` não existe; só o passo 07 a cria).

COMPARACAO: não medido. Não há medida nova para comparar com a linha de base.

FALTA_PARA_A_META (linha de base do plano, não medida agora; campo: atual -> meta):
- convertidas: 335 -> ≥ 330
- compassos_fechados: 0 -> = convertidas
- clave_ok: 260 (78%) -> ≥ 98%
- armadura_igual_meta: 335 (100%) -> 100%
- vozes_max_2: 72 -> ≥ 95%
- fidelidade_mediana / fidelidade_p10: 0,975 / 0,692 -> ≥ 0,99 / ≥ 0,95
- fusas_por_peca_mediana: 14 -> ≤ 4
- tercinas_por_peca_mediana: 14 -> ≤ 14
- pares_notas_iguais_mediana: 0,278 (7 pares) -> ≥ 0,98
- aceitas: 0 -> ≥ 70% das 335

Observação para o arquiteto (não é número): o passo 01 não muda nenhum campo da régua, mas o comando escrito na seção "Régua" não roda antes do passo 07, porque aponta para `dist/pianomidi/mxl` por padrão. O próprio plano diz que a linha de base foi medida com `--xml dist/piloto-midi/ticks_snap --pares docs/plano/22-midi-como-fonte/regua/pares_linha_de_base.csv`, e essa pasta existe. Não rodei essa variante, porque o papel pede o comando exatamente como escrito. Se for usada no medidor dos passos antes do 07, o plano precisa dizer isso no 00-objetivo.md. Nada foi editado nem commitado.
```

Para retomar: o arquiteto precisa decidir o comando da régua para os passos 01–06 (por exemplo, `--xml dist/piloto-midi/ticks_snap --pares ...` escrito no 00-objetivo.md, ou o medidor tratar pasta ausente como "não medido" e não como DESVIOU). Depois disso, o passo 01 entra novo, com a mesma tentativa 2 do medidor.

(Esta seção do passo 01 ficou para trás: o passo 01 foi depois medido (NO_RUMO) e commitado em 58bf59b.)

## Parada no passo 05

Motivo: o executor devolveu BLOQUEADO (a tabela manda parar), e a régua do próprio executor piorou além da tolerância (fidelidade_mediana 0,9089 contra 0,9754 da linha de base, tolerância 0,005). Pela instrução do usuário, a régua que piora para a parada. O validador e o medidor não rodaram. Os arquivos do passo 05 estão no disco sem commit (`tool/midi_partitura.py`, `tool/test_midi_partitura.py`); a saída fica em `dist/piloto-midi/passo05_xml/` (fora do git).

Resposta completa do executor (tentativa 1):

```
RESULTADO: BLOQUEADO

ARQUIVOS:
- tool/midi_partitura.py (alterado, não commitado): imports novos (glob, os, time, zipfile, escape); docstring atualizada; funções novas `_elemento`, `para_musicxml` (uma PartStaff por pauta dentro de um StaffGroup; o music21 junta em uma parte com `<staves>2</staves>`), `_pausas_visiveis`, `_gravar_mxl`, `converter` (devolve notas_midi, notas_xml, segundos, tamanho_kb, grade, vozes_max; erro vira {'erro': ...}); `main` virou a CLI `--midi ARQ | --src PASTA --out PASTA`.
- tool/test_midi_partitura.py (alterado, não commitado): +10 testes (classes XmlTest e ParaMusicxmlTest, helpers faixa_com_nome, compassos_fecham, alturas_xml). Pulam se faltar music21.
- Fora do git, pastas novas: dist/piloto-midi/passo05_xml/ (335 .musicxml e .mxl, mais lote.jsonl) e /tmp/claude-1000/p22 (saída dos critérios 2 a 4, como o passo pede). Scratch: /tmp/claude-1000/-home-mauricio-IdeaProjects-musescore-browser/6d074898-c3ad-4586-a91f-257ea3b6b491/scratchpad/passo05/ (regua_passo05.txt, fid_grade.json, scripts de diagnóstico). regua/, estado.md e o plano não foram tocados. Nada commitado nem enviado.

CRITERIOS:
1: passou (venv dist: 57 testes, 10 novos, OK)
2: passou (CLI em muss_4: loadFile True, 2 páginas)
3: passou (grep -c '<rest' = 31, meta >= 20)
4: passou (medir --so-estas muss_4: compassos_fechados=1, clave_ok=1, armadura_igual_meta=1)
5: passou (just testes-tool: 180 passed, 2 skipped; test_midi_partitura pula no venv do just por falta de mido, como nos passos 01 a 04)

MOTIVO: o passo está correto no que pede, mas o efeito na régua não se cumpre. A régua sobre as 335 peças convertidas (dist/piloto-midi/passo05_xml, pares da linha de base):
- Muda como esperado: compassos_fechados 332/332 (base 0), clave_ok 332 (base 260), vozes_max_2 332 (base 72), armadura_igual_meta 332 (base 335; as 3 que faltam não foram lidas pelo partitura).
- Não pode piorar, e piorou: fidelidade_mediana 0,9089 (base 0,9754; tolerância 0,005). p10 0,7377 (base 0,6918).
- Piorou também: fusas_por_peca_mediana 87 (base 14; meta <= 4) e tercinas_por_peca_mediana 73,5 (base 14; meta <= 14).
- Melhorou: pares_notas_iguais_mediana 0,399 (base 0,278; 7 pares); aceitas 97 de 335 (29%; meta 70%).
- 3 peças não lidas pelo partitura (chpn-p2, chpn-p3, rav_ondi): IndexError em DOT_MULTIPLIERS, provavelmente nota com pontos demais em duração composta (não verifiquei o número exato).

Causas, medidas na saída dos passos 02 e 03 (não são do passo 05):
(a) Passo 03, `_legato`: uma nota sustentada é cortada no ataque de outra nota da mesma mão e as partes saem sem ligadura. Ex.: muss_8, altura 55 de 18 a 19 sai como 18 (1/2) + acorde (55,56) em 18,5 (1/4) + 55 em 18,75 (1/4). Em muss_4 o baixo de meia nota sai como dois acordes de semínima. Ligadura por altura não existe no modelo `Som`, então o XML não tem como emendar as partes. A régua lê isso como nota errada.
(b) Passo 02, `limpar`: a grade é escolhida só pelos inícios (>= 97%), e a duração mínima vira um passo da grade. Ex.: mendel_op30_4 (grade 1/4) tem notas de 1/8 escritas como 1/4 (fidelidade 0,19). Mediana por grade: 1/4 = 0,890; 1/6 = 0,834; 1/8 = 0,934; 1/12 = 0,928; 1/24 = 0,907.
(c) Inícios a meio passo da grade (1/48) saem 0,0208 deslocados, acima da tolerância de 0,02 da régua (ex.: ty_juni, grieg_album). Efeito menor.

Os passos 02 e 03 mostraram "sem mudança" porque a régua da linha de base mede `ticks_snap`, não o conversor. Por isso a queda só apareceu agora.

Sugestões para o Opus decidir (não apliquei nenhuma, porque mudam a semântica dos passos 02 e 03):
1. Replanejar 03: ligadura por altura (ou emendar partes de uma mesma nota sustentada, sem repetir o ataque) e rodar a régua de fidelidade a cada passo do 02 e 03.
2. Passo 02: a grade vale também para as durações (ou durações menores ficam em grade mais fina).
3. Acrescentar um passo entre 04 e 05 com critério medido: fidelidade_mediana >= 0,97 e fusas/tercinas por peça na base antes do 06.
```

Para retomar: o Opus decide entre replanejar os passos 02 e 03 (ligadura e grade) ou acrescentar um passo medido; depois o passo 05 é refeito a partir do executor.

## Parada no passo 05b

Motivo: o executor devolveu BLOQUEADO. O critério 3 do 05b falhou em fusas (221, meta ≤ 40) e tercinas (315, meta ≤ 30); o passo manda parar depois de duas tentativas. Validador e medidor não rodaram. Os arquivos ficaram no disco, sem commit (`tool/midi_partitura.py` e `tool/test_midi_partitura.py`), e as 335 saídas em `dist/piloto-midi/passo05b_xml/` (fora do git).

Pendências para o usuário ou o arquiteto, antes de qualquer retomada:
1. O passo 05 foi medido como DESVIOU pela regra do `00-objetivo.md`, não NO_RUMO: convertidas 335 -> 332 e armadura_igual_meta 335 -> 332, tolerância 0 (são as peças chpn-p2, chpn-p3 e rav_ondi). A nota do passo 05 só isenta fidelidade, fusas e tercinas. O apontamento que o coordenador deu ao medidor estreitou a regra; foi erro do coordenador.
2. As metas de fusas e tercinas do 05b conflitam com a fidelidade: o executor mostrou que a grade fina (1/24) gera fusas e tercinas que a MIDI tem de fato (mendel_op30_4: 2339 de 3030 notas de 1/8). Opções que o executor anotou, não testadas: (a) arredondar o fim à grade da peça quando o erro couber na tolerância; (b) rever as metas de fusas e tercinas; (c) excluir pausas e peças de execução humana da meta de fusas.
3. rav_ondi é MIDI de execução humana (fora do escopo, D19). Agora converte e é aceita com 6674 fusas: o passo 07 precisa de um critério que a exclua ou que olhe as fusas.
4. A resposta registrada no coordenador foi "Passo novo 04b antes do 05 (Recomendado)", mas o plano commitado põe o 05b depois do 05. Seguiu-se a ordem do pedido (05, 05b). Confirmar.

Resposta completa do executor (tentativa 1 e 2, a última mantida no disco é a 1):

```
RESULTADO: BLOQUEADO (critério 3 falhou: fusas e tercinas acima da meta; fidelidade, leitura e os critérios 1, 2 e 4 passaram)

ARQUIVOS:
- tool/midi_partitura.py (alterado, sem commit)
- tool/test_midi_partitura.py (alterado, sem commit): 57 testes viraram 64 (7 novos); 2 ajustados (nome dos campos de ligadura; duração mínima agora 1/24)
- dist/piloto-midi/passo05b_xml/ (criado, fora do git): 335 .musicxml e 335 .mxl
- Não tocados: regua/, 00-objetivo.md, 05b-fidelidade.md, estado.md (já estava modificado antes de eu começar)
- Observação: o 05b-fidelidade.md não tem as seções "Antes de começar" e "Arquivos" que os outros passos têm. Conferi à mão: passo 05 commitado (04b5200) e converter existe. Segui com os dois arquivos citados em "O que fazer".

CRITERIOS:
1: passou. `cd tool && ../dist/piloto-midi/venv/bin/python -m unittest test_midi_partitura`: 64 OK.
2: passou. `just testes-tool`: 180 passed, 2 skipped (igual à base).
3: FALHOU em dois campos. Régua sobre as 335 em passo05b_xml, com --pares da linha de base:
   convertidas 335 (meta ≥ 332, ok); fidelidade_mediana 0,9884 (≥ 0,97, ok; antes 0,9089); fidelidade_p10 0,9689 (antes 0,7377); fusas_por_peca_mediana 221 (meta ≤ 40, FALHOU; antes 87); tercinas_por_peca_mediana 315 (meta ≤ 30, FALHOU; antes 73,5); pares_notas_iguais_mediana 0,3992 (7 pares); aceitas 326 de 335 (antes 97).
4: passou. compassos_fechados 335, clave_ok 335, vozes_max_2 335, armadura_igual_meta 335 (todos sobem ou ficam; nenhum cai).

O QUE FOI FEITO (cada item do passo):
- Ligadura por altura: Som.ligadas_antes/ligadas_depois agora são conjuntos de alturas. _legato não repete o ataque da nota sustentada; no acorde, só a nota que continua fica ligada; _elemento põe o tie em cada nota do acorde.
- Durações: o fim da nota vai para a grade fina de 1/24 (início continua na grade dos inícios); duração mínima = 1/24. Resolve o caso mendel_op30_4 (1/8 não vira 1/4).
- Figuras só nos múltiplos de 1/24 (1/16, 3/32 e 3/16 saíram). Achado no meio do caminho: 3/16 fazia o compasso ficar 1/48 fora (rav_ondi não fechava o compasso 18); agora fecha.
- Durações fora de figura (de cortes na barra ou do legato) viram figuras ligadas, com no máximo um ponto. Antes, music21 gerava notas com 4 pontos, e partitura (DOT_MULTIPLIERS) não lia: chpn-p2, chpn-p3 e rav_ondi agora leem e convertem.
- Início a meio passo (item 3) não foi feito: o erro de 1/48 é maior que a tolerância de 0,02 e não há como evitar sem um grid de 1/48; afeta poucas notas.

TENTATIVAS DO EFEITO NA RÉGUA (duas, o máximo do plano):
1. A versão acima, na régua completa: resultado acima.
2. Escolher a figura mais barata (sem fusa nem tercina) entre as que ficam a 1 passo fino da duração, num subconjunto de 42 peças: tercinas 288 para 121, fusas 221 para 268, fidelidade igual (0,9889). Não ajudou nas duas metas e foi desfeita; o código no disco é o da tentativa 1 (reproduz a medição byte a byte, salvo o id aleatório do music21).

MEDIDAS POR GRADE (tentativa 1; pecas; fidelidade_mediana; fusas; tercinas; aceitas):
- 1/4: 115; 0,9918; 47; 56; 115
- 1/6: 22; 0,9839; 78; 1214,5; 22
- 1/8: 56; 0,9793; 372; 217; 55
- 1/12: 45; 0,9893; 180; 1210; 44
- 1/24: 97; 0,9889; 509; 559; 90

CAUSA DAS FUSAS E TERCINAS (medida, não chutada):
- Em chpn-p13 (grade 1/4), as 30 fusas de notas são todas partes de notas ligadas: uma nota que cruza a barra com um pequeno excedente (1/8) vira um pedaço de 1/8 ligado ao seguinte. A duração exata pela MIDI (ponta solta por rubato ou pedal) gera esse excedente.
- Mendel_op30_4: 2339 de 3030 notas da MIDI têm duração de 1/8. Com a grade fina, saem como 3576 fusas (fidelidade 0,998). Ou seja: a meta de fusas conflita com a fidelidade nesse tipo de peça.
- Base (ticks_snap) para chpn-p13: 0 fusas, 0 tercinas, fidelidade 0,961. Versão 05b: 40 fusas, 92 tercinas, fidelidade 0,971. A base arredonda as durações à grade, com perda pequena: a tolerância da régua (1/12 absoluto) absorve esse arredondamento.
- Grades 1/6 e 1/12 têm tercinas reais na MIDI, então a meta de tercinas ≤ 30 não se cumpre sem perder fidelidade nelas.

OUTRAS OBSERVAÇÕES:
- rav_ondi (MIDI de execução humana, inícios fora da grade; D19 fora de escopo) agora converte e é aceita (fidelidade 0,977) com 6674 fusas. O passo 07 precisa de um critério que a exclua, ou de checar fusas.
- Sem commit: o passo não manda commitar, e a regra do executor proíbe commit não pedido.

OPÇÕES PARA DECIDIR (não testadas, só anotadas):
(a) Arredondar o fim à grade da peça quando o erro couber na tolerância, e não gerar pedaço ligado de 1/8 na barra: deve cair para fidelidade ~0,97–0,975 (como a base) e reduzir fusas e tercinas.
(b) Manter a grade fina e rever as metas de fusas e tercinas (o conflito é real para peças com staccato ou tercinas).
(c) Ver se a meta de fusas deve excluir pausas e peças de execução humana.

Arquivos de apoio (fora do git): scratchpad do passo05b (regua_1.json, regua_por_peca.json, conversao.log, contagem_tipos.json).
```

## Parada no passo 05b (segunda parada: tentativas 3 e 4)

Motivo: o executor devolveu BLOQUEADO na tentativa 3 e de novo na tentativa 4, a última que a Revisão do arquiteto autoriza ("Tentativa 3 (e, se precisar, 4)"). Os critérios 3e (fusas por peça 187, meta ≤ 110) e 3f (tercinas por peça 202, meta ≤ 157) não chegam com fidelidade ≥ 0,97 e os testes atuais. Pela tabela, BLOQUEADO para o coordenador: validador e medidor não rodaram neste passo. Nada foi commitado; o par 05 + 05b, e os passos 06 a 11, não foram iniciados. Os arquivos ficam no disco: `tool/midi_partitura.py` e `tool/test_midi_partitura.py` (código da tentativa 3).

Decisão para o arquiteto (opções que o executor da tentativa 4 deu):
(a) rever as metas de fusas e tercinas do 05b (187 e 202 são o que a regra atual entrega);
(b) passo novo que escolha as vozes por um custo que conte fusas e tercinas (não testado);
(c) parar o 05b aqui e seguir com o código da tentativa 3.

Pasta de experimento: `dist/piloto-midi/passo05b_var15_xml/` (670 arquivos, 413 MB, fora do git; pode apagar). Scratch do executor: `/tmp/claude-1000/-home-mauricio-IdeaProjects-musescore-browser/6d074898-c3ad-4586-a91f-257ea3b6b491/scratchpad/passo05b_t4/`.

Resposta completa do executor (tentativa 4, a última):

```
RESULTADO: BLOQUEADO (tentativa 4 do passo 05b, a última autorizada)

ARQUIVOS: nenhum alterado nesta tentativa. O código no disco continua o da tentativa 3 (tool/midi_partitura.py, tool/test_midi_partitura.py, sem commit). Não rodei commit. Criado, para experimento: dist/piloto-midi/passo05b_var15_xml/ (670 arquivos, 413 MB; pode apagar). Análises e variante em /tmp/claude-1000/-home-mauricio-IdeaProjects-musescore-browser/6d074898-c3ad-4586-a91f-257ea3b6b491/scratchpad/passo05b_t4/ (variante/midi_partitura.py é a versão com tolerância de 15%; pecas_t3.json tem as medidas por peça da tentativa 3).

CRITERIOS (código do disco, medido de novo):
1: passou (unittest test_midi_partitura: 66 OK)
2: passou (just testes-tool: 180 passed, 2 skipped)
3a: passou (convertidas 335 ≥ 332)
3b: passou (fidelidade_mediana 0,9871 ≥ 0,97)
3c: passou (fidelidade_p10 0,9641 ≥ 0,95)
3d: passou (aceitas 317 ≥ 300)
3e: FALHOU (fusas_por_peca_mediana 187; meta ≤ 110)
3f: FALHOU (tercinas_por_peca_mediana 202; meta ≤ 157)
4: passou (compassos_fechados, clave_ok, vozes_max_2 e armadura_igual_meta = 335 cada)
05 (critérios de 05-escrever-musicxml.md): não rodei de novo; o código não mudou desde a medição do executor anterior, que passou.

MOTIVO: esperava fusas ≤ 110 e tercinas ≤ 157 com fidelidade ≥ 0,97. Encontrei:

1. Arredondar o fim das notas não baixa mais as fusas. Testei a tolerância real da régua, max(1/12; 15% da duração), no fim das notas e na sobra de barra. Resultado: fidelidade igual (0,9871), fusas 187 (igual), tercinas 184 (de 202). O texto do 05b fixa 1/12 absoluto, então isso não está no plano; registro só como medida.

2. De onde vem o excesso (mediana por peça, XML contra um piso estimado a partir da duração das notas do MIDI; o piso não conta as sobras de barra):
   - grade 1/4 (115 peças): fusas 38 (piso 4), tercinas 22 (piso 0). Já abaixo das metas.
   - grade 1/6 (22): tercinas 1224 (piso ~690).
   - grade 1/8 (56): fusas 340 (piso ~145).
   - grade 1/12 (45): fusas 181 (piso ~41), tercinas 1109 (piso ~286).
   - grade 1/24 (97): fusas 509 (piso ~155), tercinas 559 (piso ~127).
   - Partes ligadas (de uma mesma nota dividida): fusas 58 e tercinas 87 por peça (mediana). Confirmei que o partitura junta as ligadas num nó só (chpn-p13: 1093 notas no XML, 189 inícios de ligadura, 904 notas no partitura), então a fidelidade mede o total, mas a régua conta cada parte. Pausas: fusas 16 e tercinas 6 (mediana).
   - O piso só pelas notas do MIDI é 46 fusas (notas abaixo de 1/6) por peça, mediana.

3. Conclusão: a meta de fusas e tercinas não se cumpre por arredondamento. O excesso vem da divisão das notas em partes (sobra de barra e cortes de legato pelas vozes) e de durações fora de figura. Cortar isso exige mudar a escolha de vozes (hoje só se divide se reduz figuras, e o 00-objetivo manda "vozes só se reduzem símbolos") ou o modo de ligar notas sustentadas. Isso muda a regra do plano; não fiz.

Decisão para o arquiteto:
(a) Rever as metas de fusas e tercinas do 05b (os valores de hoje, 187 e 202, são o que a regra atual entrega), ou
(b) Passo novo que escolha as vozes por um custo que conte fusas e tercinas (não testado), ou
(c) Parar o 05b aqui e seguir com a tentativa 3 do código.

Obs.: o 05b não tem as seções "Antes de começar" e "Arquivos" (já notado pelo executor anterior).
```

