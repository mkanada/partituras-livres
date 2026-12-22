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
| 06 | 1 | FEITO | APROVADO | DESVIOU | pecas=335 convertidas=335 compassos_fechados=0 clave_ok=260 armadura_igual_meta=335 vozes_max_2=72 fidelidade_mediana=0.9754 fidelidade_p10=0.6918 fusas_por_peca_mediana=14 tercinas_por_peca_mediana=14 pares_notas_iguais_mediana=0.2783 pares_medidos=7 aceitas=0 | PARADA: o medidor deu DESVIOU sem piora em nenhum campo. O campo que o 06 diz que muda (pares_notas_iguais_mediana, "passa a ter valor") fica em 0.2783 com a variante do 00-objetivo, que usa so os 7 pares da linha de base. O 00-objetivo diz que nos passos 01 a 06 os numeros nao mudam. Nova tentativa nao feita: a variante e fixa (regua/ protegida). Ver Parada no passo 06. |
| 07 | 1 | BLOQUEADO | não roda | não roda | — | PARADA: critério 3 do executor falhou (`dist/pianomidi.csv` tem 216 linhas; meta ≥ 236). Medidor não rodou. Ver Parada no passo 07 |
| 07 | 2 | FEITO | REPROVADO | não roda | pecas=335 convertidas=332 compassos_fechados=332 clave_ok=332 armadura_igual_meta=332 vozes_max_2=332 fidelidade_mediana=0.9872 fidelidade_p10=0.9641 fusas_por_peca_mediana=188.5 tercinas_por_peca_mediana=207.5 pares_notas_iguais_mediana=0.9588 pares_medidos=24 aceitas=314 (números do executor e do validador, não do medidor) | Executor aplicou a Decisão do arquiteto após a parada no 07: filtro `*_format*.mid` (saem bor_ps1_format4, _format5 e scn68_12_format; universo 332), sem limite de compassos, XML `<arquivo>.mxl` e `pm-<arquivo>.mxl`, critério 2 do 07 ajustado de 336 para 333. Admissão: 271 entram; saem 43 por mais de 1000 fusas e 18 por régua/fidelidade < 0,95. Mozart K.331: mz_331_1 sai (1493 fusas); mz_331_2 e mz_331_3 entram (limite de compassos saiu), para o arquiteto confirmar. Validador REPROVOU só no passo 4: `docs/plano/22-midi-como-fonte/07-lote-e-admissao.md` alterado e fora de "Arquivos" (a edição é a da Decisão do arquiteto). Critérios 1 a 5 do validador passaram (14 testes; lista 333; admitidas 271; `just testes-tool` 194 passed, 3 skipped). Fusas e tercinas só indicadores. |
| 07 | 3 (a última; executor, validador e medidor) | FEITO | APROVADO | DESVIOU | pecas=335 convertidas=332 compassos_fechados=332 clave_ok=332 armadura_igual_meta=332 vozes_max_2=332 fidelidade_mediana=0.9872 fidelidade_p10=0.9641 fusas_por_peca_mediana=188.5 tercinas_por_peca_mediana=207.5 pares_notas_iguais_mediana=0.9588 pares_medidos=24 aceitas=314 (números do medidor) | PARADA: DESVIOU por tolerância 0. Convertidas, clave_ok, armadura_igual_meta, vozes_max_2 e aceitas caem 3 cada: bor_ps1_format4, bor_ps1_format5 e scn68_12_format saem pelo filtro `*_format*.mid` da Decisão do arquiteto. Fidelidade, p10 e fusas/tercinas (indicadores) não pioram além do previsto. Tentativa 3 é a última: parada. Ver "Parada no passo 07 (segunda parada)" |
| 07 | aprovação do arquiteto (sem agente novo) | — | — | — | pecas=335 convertidas=332 compassos_fechados=332 clave_ok=332 armadura_igual_meta=332 vozes_max_2=332 fidelidade_mediana=0.9872 fidelidade_p10=0.9641 fusas_por_peca_mediana=188.5 tercinas_por_peca_mediana=207.5 pares_notas_iguais_mediana=0.9588 pares_medidos=24 aceitas=314 (números da tentativa 3 do medidor) | Passo 07 aprovado pelo arquiteto, pedido do usuário; commit 739bd0a. `dist/pianomidi.csv` tem 271 admitidas. A referência de convertidas, compassos_fechados, clave_ok, armadura_igual_meta, vozes_max_2 e aceitas passa a 332 (ver "Decisão para os passos 08 a 11"). |
| 08 | 1 | FEITO | APROVADO | NO_RUMO | pecas=335 convertidas=332 compassos_fechados=332 clave_ok=332 armadura_igual_meta=332 vozes_max_2=332 fidelidade_mediana=0.9872 fidelidade_p10=0.9641 fusas_por_peca_mediana=188.5 tercinas_por_peca_mediana=207.5 pares_notas_iguais_mediana=0.9588 pares_medidos=24 aceitas=314 | 271 medidas e níveis, 0 erros de medida; sem `erro-medida` em `_resultado.csv`. Níveis (faixas de 20): 1-20: 0; 21-40: 56; 41-60: 189; 61-80: 17; 81-100: 9; mediana 53. As 271 saem com `confianca` baixa: o MIDI não traz andamento escrito, então o medidor usa o padrão do Verovio (120). Não é erro de medição; o app mostra só o número (D16). Medição levou 583 s. Validador: 16 testes de `test_pianomidi` e `just testes-dart-tool` (9 + 34) passam. Medidor: nenhum campo piorou. |
| 09 | 1 | BLOQUEADO | não roda | não roda | — | PARADA: critérios 2 e 3 dão 2, o plano pede 1. `build_index.py --help` e `build_shards.py --help`, com `grep -c pianomidi`, mostram a opção na linha de uso e na lista de opções (argparse); o 1 só sai com `help=SUPPRESS`, que não foi feito. Código, testes (critérios 1 e 4 passam) e dados de rascunho estão prontos, sem commit. Decisão para o arquiteto: aceitar 2 nos critérios 2 e 3, ou esconder a opção. Ver "Parada no passo 09". |
| 09 | 2 (só validador e medidor; executor não refeito: código da tentativa 1, critérios 2 e 3 corrigidos pelo arquiteto em 53b469a) | não refeito | APROVADO | NO_RUMO | pecas=335 convertidas=332 compassos_fechados=332 clave_ok=332 armadura_igual_meta=332 vozes_max_2=332 fidelidade_mediana=0.9872 fidelidade_p10=0.9641 fusas_por_peca_mediana=188.5 tercinas_por_peca_mediana=207.5 pares_notas_iguais_mediana=0.9588 pares_medidos=24 aceitas=314 | Validador: `just testes-tool` 205 passaram, 3 skipped (já existiam); 9 testes novos; critérios 2 e 3 dão 2; `pytest -k "mutopia or pdmx"` 13 passam. Observações sem bloqueio: "medidas" do pianomidi.csv não entram em `works` (a tabela não tem coluna; schema_version segue 3); teste de índice usa 2 obras (o de fatias usa 3); sem `--niveis`, `niveis` fica só com as pm-* e a meta ganha level_version sem level_ladder. Medidor: nenhum campo mudou em relação ao passo 08. |
| 10 | 1 | BLOQUEADO | não roda | não roda | — | PARADA: a seção "Arquivos" do passo 10 não bate com o código: `app/lib/catalog/filtros.dart` não existe (o filtro está em `app/lib/ui/filtros.dart`); `app/lib/ui/chips_filtro.dart` precisa de uma terceira ramificação para a fonte piano-midi; `app/lib/l10n/gerado/` está no git e não está na lista. Nenhum arquivo alterado. Decisão para o arquiteto. Ver "Parada no passo 10". |
| 10 | 2 (executor novo; a lista de arquivos do passo foi corrigida pelo arquiteto em 3f0ba94) | FEITO | APROVADO | NO_RUMO | pecas=335 convertidas=332 compassos_fechados=332 clave_ok=332 armadura_igual_meta=332 vozes_max_2=332 fidelidade_mediana=0.9872 fidelidade_p10=0.9641 fusas_por_peca_mediana=188.5 tercinas_por_peca_mediana=207.5 pares_notas_iguais_mediana=0.9588 pares_medidos=24 aceitas=314 | Executor: `just analisar` sem avisos; `just testes` 146 passam (antes 141); 13 arquivos alterados ou novos, todos da seção "Arquivos". Validador: 146 passam, 0 falham; nada apagado ou afrouxado; log do `just testes` em scratchpad (gravado por engano na raiz e movido). Medidor: nenhum campo da régua mudou (o passo só mexe em `app/`). |
| 11 | 1 | FEITO | APROVADO | NO_RUMO | pecas=335 convertidas=332 compassos_fechados=332 clave_ok=332 armadura_igual_meta=332 vozes_max_2=332 fidelidade_mediana=0.9872 fidelidade_p10=0.9641 fusas_por_peca_mediana=188.5 tercinas_por_peca_mediana=207.5 pares_notas_iguais_mediana=0.9588 pares_medidos=24 aceitas=314 | Números finais de `dist/dados-v4` (6520 obras): PDMX 5623 (cc-zero 5185, publicdomain 438), Mutopia 626, piano-midi.de 271 (cc-by-sa-3.0-de; = aceitas no `pianomidi.csv`). Nível das 271 (faixas do executor, não medidas pelo validador): 21-40: 56; 41-60: 189; 61-80: 17; 81-100: 9; mín. 23, máx. 100, média 52. Fatias: `mxl-000.zip` 83.725.816 bytes (79,8 MiB); `mid-000.zip` 44.831.428 bytes (42,8 MiB); `entries.csv` 13040 linhas. Índice: `index.sqlite` 2.834.432 bytes; `index.sqlite.gz` 1.390.283 bytes (1,3 MiB, abaixo de 45 MiB, sem aviso). `conferir`: OK; cópia com CRC alterado reprovou (10 problemas). `just tudo`: analisar sem avisos, app 146, tool 205 (3 skipped). Aviso ao arquiteto: a régua conta 314 aceitas e o `pianomidi.csv` tem 271 (o medidor atribui a diferença às 43 peças do corte de mais de 1000 fusas, que a régua não aplica); o critério 3 foi aprovado com 271. `dist/dados-v4/manifest.json` ainda aponta para `dados-v3`: trocar no passo 12, antes de publicar. Medidor: nenhum campo da régua mudou. |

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


## Parada no passo 06

Motivo: o medidor deu DESVIOU na tentativa 1 do executor, com validador APROVADO. A tabela manda nova tentativa, mas o coordenador não a faz: ela não muda o número que causou o DESVIOU. A variante da régua do 00-objetivo (`--xml dist/piloto-midi/ticks_snap --pares regua/pares_linha_de_base.csv`) fixa `pares_notas_iguais_mediana` em 0,2783 (os 7 pares da linha de base), e `regua/` está protegida pelo SHA256SUMS. O 06 diz "Muda: pares_notas_iguais_mediana (passa a ter valor)", mas o 00-objetivo diz que nos passos 01 a 06 "os números não mudaram" e que "os campos novos só passam a ter valor no 07". Os dois textos se contradizem.

Estado dos arquivos: nada foi commitado. Os 3 arquivos do 06 (`tool/midi_partitura_comparar.py`, `tool/test_midi_partitura_comparar.py`, `tool/pianomidi_pares.csv`) ficam no disco, sem commit. Os passos 07 a 11 não foram iniciados.

Decisão para o arquiteto:
(a) aceitar o 06 pela regra do 00-objetivo (passos 01 a 06: números não mudam e nenhum piora), commitar "Plano 22, passo 06" e seguir;
(b) corrigir o "Efeito na régua" do 06 (o campo passa a ter valor só no 07) e rodar só o medidor de novo;
(c) mudar a variante para usar `tool/pianomidi_pares.csv` (24 pares). Medido pelo medidor fora do comando: pares_notas_iguais_mediana = 0,9588 (pares_medidos=24), abaixo da meta 0,98.

Também para o arquiteto, antes do 07 (que usa a meta 0,98): o comparador alinha pelo início do primeiro compasso, como a regra do passo pede. O `regua/medir.py` alinha pela primeira nota. Mesmos 24 pares: 0,9067 pelo comparador contra 0,9588 pela régua. Pares baixos nas duas medidas: chpn-p23, mz_545_1, appass_2, pathetique_2, chpn-p12, chpn-p7 (alinhamento), chpn-p19 (alinhamento). Mozart K.331 não entrou no CSV: o índice só tem o work 3145 ("Thème du 1er mouvement da sonate K.331"), e nenhuma linha explica a omissão.

Resposta completa do executor (tentativa 1 do 06, agente a0f278ed82f6bdcb4):

```
RESULTADO: FEITO

ARQUIVOS (criados, sem commit; o commit fica para quem coordena, como nos passos 01 a 05b):
- /home/mauricio/IdeaProjects/musescore_browser/tool/midi_partitura_comparar.py: `comparar(xml_gerado, xml_real) -> dict` (music21) com `notas_iguais`, `compassos_iguais`, `figuras_iguais`, `notas_reais`, `compassos_comparados`; CLI com --pares, --gerado, --real-pdmx, --real-mutopia e --index (padrão dist/index.sqlite). Ligadura por altura: num acorde, a nota que continua não conta como ataque.
- /home/mauricio/IdeaProjects/musescore_browser/tool/test_midi_partitura_comparar.py: 8 testes (iguais dão 1,0; nota que falta; nota deslocada 1 semínima; real com 2 compassos a mais; figura diferente; ornamento ignorado; arquivo faltando dá FileNotFoundError com o caminho; CLI com mediana). Pulam se music21 faltar.
- /home/mauricio/IdeaProjects/musescore_browser/tool/pianomidi_pares.csv: 24 linhas `certa` + 1 `provavel` (mond_1 ↔ 2967). Escolhas por título do índice: Chopin Op.28 No.n (18 pares, sem as versões "Transposed"), bach_846 ↔ 80, bach_847 ↔ 3747, mz_545_1 ↔ 999, mz_545_3 ↔ 1181, appass_2 ↔ 5745, pathetique_2 ↔ 5746. Não há no índice: chpn-p5, 9, 10, 14, 17, 22; bach_850; mz_545_2; mz_331/332/333/311/330/570 (3145 é só o tema do K.331, deixado de fora).
- Pasta de teste /tmp/claude-1000/p22 (caminho do critério 3): 25 MIDIs dos pares convertidos com tool/midi_partitura.py (chpn-p2 e chpn-p3 agora convertem sem erro). Havia um muss_4 de antes na mesma pasta; não mexi nele.

CRITERIOS:
1: passou. `cd tool && ../dist/piloto-midi/venv/bin/python -m unittest test_midi_partitura_comparar -v`: Ran 8 tests, OK.
2: passou. `grep -c certa tool/pianomidi_pares.csv` = 24 (meta >= 10).
3: passou. A CLI sai com 0 e imprime `notas_iguais_mediana=0.9067 pares_medidos=24`, uma linha por par.
4: passou. `just testes-tool`: 180 passed, 3 skipped, saída 0 (antes 180 passed, 2 skipped; o 3º skip é o novo módulo, que pula no venv do just porque lá não há music21). Os 179 da base continuam passando.

MOTIVO: não se aplica (FEITO). Observações para o coordenador/arquiteto (não bloqueiam o passo):
(a) Alinhamento: segui a regra escrita, "início do primeiro compasso". Ela piora pares com anacruse ou compasso inicial com pausa. Mesmos 24 pares, medidos com a função da régua (regua/medir.py `notas_iguais`, que alinha pela primeira nota; só importei, não alterei nada): mediana 0,9588 contra 0,9067 aqui. Exemplos: chpn-p7 0,22 aqui e 0,96 na régua; chpn-p19 0,24 e 0,88; mz_545_3 0,07 e 0,18. Decisão para o arquiteto: manter a regra ou alinhar pela primeira nota, como a régua.
(b) Pares baixos nas duas medidas, provavelmente por repetições escritas uma vez ou por outra edição: chpn-p23 (0,03 na régua), mz_545_1 (0,40), appass_2 (0,14), pathetique_2 (0,26), chpn-p12 (0,14). A meta de 0,98 de pares_notas_iguais_mediana não é alcançada por esses pares.
(c) A tabela do passo diz "compare até o menor número de compassos escritos"; segui isso, com o fim de cada compasso como limite.
(d) Estado não tocado: regua/ (SHA256SUMS confere: medir.py, test_medir.py e pares_linha_de_base.csv SUCESSO), estado.md e o plano.
```

Resposta completa do validador (tentativa 1 do 06, agente ab649268acf64d34b):

```
RESULTADO: APROVADO
CRITERIOS:
1. passou | esperado: passam, ≥ 5 | obtido: "Ran 8 tests in 0.388s ... OK" (8 testes, nenhum pulado)
2. passou | esperado: ≥ 10 | obtido: 24
3. passou | esperado: imprime notas_iguais mediana (número) | obtido: "notas_iguais_mediana=0.9067 pares_medidos=24" (nenhuma linha ERRO), exit=0
4. passou | esperado: passa | obtido: "180 passed, 3 skipped in 3.89s", exit=0

Verificações extras:
- `sha256sum -c SHA256SUMS` em `docs/plano/22-midi-como-fonte/regua/`: 3 de 3 SUCESSO.
- `git status --short`: só `?? tool/midi_partitura_comparar.py`, `?? tool/pianomidi_pares.csv`, `?? tool/test_midi_partitura_comparar.py`. `git diff --stat` vazio. Os três estão na seção "Arquivos" do passo; nada alterado fora dela.
- Leitura dos três arquivos: nenhum teste apagado, pulado ou afrouxado. O único `SkipTest` é o guarda de music21 ausente (`tool/test_midi_partitura_comparar.py:18`, mesmo padrão de `tool/test_midi_partitura.py:19`); com music21 presente os 8 testes rodaram. O código é genérico: não reconhece work_id nem arquivo do teste.
- Testes exigidos pelo passo presentes: XML iguais dá 1,0; nota faltando dá < 1; nota deslocada em 1 semínima não conta; real com 2 compassos a mais não derruba; arquivo faltando dá erro claro.

FALHAS (não reprovam, mas o próximo executor precisa saber):
1. O alinhamento pelo início do primeiro compasso, pedido no passo, erra quando a real começa com anacruse e o MIDI com silêncio inicial. Exemplo chpn-p7: o MIDI começa a primeira nota em 2,0 semínimas (lido com mido); a real tem um primeiro compasso de 1 tempo (fim 1,0) e o gerado tem 3 tempos com a nota em 2,0. Resultado: notas_iguais=0,2189 e compassos_iguais=0,8235, valores incoerentes entre si. Diagnóstico feito fora do projeto, sem gravar nada: alinhando pela primeira nota, chpn-p7 vai a 0,9586 e chpn-p19 de 0,2421 a 0,8755. Mas chpn-p23 piora (0,2998 para 0,0349, deslocamento de -3,75), então alinhar pela primeira nota também não basta. Com esse alinhamento a mediana seria 0,9588 (contra 0,9067 atual). Os demais pares baixos (chpn-p12 0,1421; appass_2 0,1421; mz_545_1 0,3992; mz_545_3 0,0664; pathetique_2 0,2555) não são deslocamento e não foram investigados aqui.
2. A mediana 0,9067 foi medida sobre os XML que já estão em /tmp/claude-1000/p22; não regerei nenhum.
3. CSV: as 12 obras "Op.28 No." do índice estão todas no CSV (24 certas no total). Mozart K.331 não entrou: o índice só tem o work 3145 ("Thème du 1er mouvement da sonate K.331") e nenhuma linha do CSV ou nota explica a omissão. BWV 848 não existe no índice. Sem palpite, mas vale registrar.
```

Resposta completa do medidor (tentativa 1 do 06, agente aa656411a74e47549):

```
Medidor, passo 06 (pares e comparador). Nada foi editado; só leituras e a régua.

Observações (antes do bloco final):
- Rodei o comando da variante (passos 01 a 06), exatamente como escrito no 00-objetivo.md: `dist/piloto-midi/venv/bin/python docs/plano/22-midi-como-fonte/regua/medir.py --xml dist/piloto-midi/ticks_snap --pares docs/plano/22-midi-como-fonte/regua/pares_linha_de_base.csv`. Saiu com 0. Os arquivos da régua conferem com o SHA256SUMS.
- Por que DESVIOU: não houve piora em nenhum campo. O único campo que o passo 06 diz que muda (pares_notas_iguais_mediana, "passa a ter valor") ficou em 0.2783, igual à linha de base. A variante fixa `--pares regua/pares_linha_de_base.csv` (7 pares). Os pares do passo 06 (`tool/pianomidi_pares.csv`: 24 certa, 1 provavel) não entram nessa medida.
- Medição extra, fora do comando escrito, só para o arquiteto: `--xml dist/piloto-midi/passo05b_xml --pares tool/pianomidi_pares.csv` dá pares_notas_iguais_mediana=0.9588 (pares_medidos=24), com fidelidade 0.9871, fusas 187, tercinas 202 e aceitas 317. Ou seja, com o CSV completo o campo ganha valor, mas fica abaixo da meta 0.98 (falta 0.022).
- medir.py tem a sua própria função notas_iguais e não importa tool/midi_partitura_comparar.py. São dois códigos para a mesma métrica. Não conferi se dão o mesmo número.
- A última linha NO_RUMO do estado.md (05b, tentativa 3) mede o XML do conversor, não a variante (ticks_snap). Por isso comparei com a linha de base, como o 00-objetivo manda para os passos 01 a 06. Comparar com aquela linha daria uma queda de fidelidade (0.9871 para 0.9754) que é efeito da variante, não do código.
- O 00-objetivo diz que "os campos novos só passam a ter valor no 07", o que contradiz o efeito declarado no passo 06. Cabe ao arquiteto escolher: usar o CSV completo na variante do passo 06, ou aceitar que o efeito só aparece no 07.
- Os arquivos do passo 06 (tool/midi_partitura_comparar.py, tool/pianomidi_pares.csv, tool/test_midi_partitura_comparar.py) ainda não estão commitados.

RESULTADO: DESVIOU
REGUA: pecas=335 convertidas=335 compassos_fechados=0 clave_ok=260 armadura_igual_meta=335 vozes_max_2=72 fidelidade_mediana=0.9754 fidelidade_p10=0.6918 fusas_por_peca_mediana=14 tercinas_por_peca_mediana=14 pares_notas_iguais_mediana=0.2783 pares_medidos=7 aceitas=0
COMPARACAO: pecas: 335 -> 335 | sem mudança | ok; convertidas: 335 -> 335 | sem mudança | ok; compassos_fechados: 0 -> 0 | sem mudança | ok; clave_ok: 260 -> 260 | sem mudança | ok; armadura_igual_meta: 335 -> 335 | sem mudança | ok; vozes_max_2: 72 -> 72 | sem mudança | ok; fidelidade_mediana: 0.9754 -> 0.9754 | sem mudança (tolerância 0.005) | ok; fidelidade_p10: 0.6918 -> 0.6918 | sem mudança | ok; fusas_por_peca_mediana: 14 -> 14 | sem mudança | ok; tercinas_por_peca_mediana: 14 -> 14 | sem mudança | ok; pares_notas_iguais_mediana: 0.2783 -> 0.2783 | passa a ter valor (já tinha na linha de base) | não atingiu; pares_medidos: 7 -> 7 | sem mudança | ok; aceitas: 0 -> 0 | sem mudança | ok
FALTA_PARA_A_META: convertidas: 335 -> ≥330 (atingida); compassos_fechados: 0 -> 335; clave_ok: 260 (78%) -> ≥98%; armadura_igual_meta: 335 -> 100% (atingida); vozes_max_2: 72 (21%) -> ≥95%; fidelidade_mediana: 0.9754 -> ≥0.99; fidelidade_p10: 0.6918 -> ≥0.95; fusas_por_peca_mediana: 14 -> ≤4; tercinas_por_peca_mediana: 14 -> ≤14 (atingida); pares_notas_iguais_mediana: 0.2783 -> ≥0.98; aceitas: 0 -> ≥235 (70% de 335)
```

Obs. do coordenador: os passos 07 a 11 não foram feitos. Os arquivos do 06 ficam como estão.

## Parada no passo 07

Motivo: o executor devolveu BLOQUEADO (critério 3). A tabela manda parar; o validador e o medidor não rodaram. Não houve commit. Os arquivos ficam no disco: `tool/pianomidi.py`, `tool/test_pianomidi.py`, `tool/pianomidi_compositores.csv` (não rastreados), e as saídas em `dist/pianomidi/` (`lista.csv`, `mxl/` com 335 .mxl e 335 .musicxml, `mid/`, `_resultado.csv`, `dist/pianomidi.csv` com 216 linhas). A seção Decisão do arquiteto do 07 foi passada ao executor de forma literal.

Decisão para o arquiteto (o executor não escolheu nada):
- Dos 335 convertidos entram 215 (`dist/pianomidi.csv` tem 216 linhas com o cabeçalho). Saem 59 por compassos fora de 4 a 200 (Armadilhas do 07), 43 por mais de 1000 fusas (decisão do arquiteto) e 18 por campos da régua ou fidelidade abaixo de 0,95.
- Critério 3 pede ≥ 236 (70% de 335 + cabeçalho). Opções:
  - A) tirar o limite de 200 compassos nesta fonte: admite 274 (82%), e o critério 3 passa;
  - B) tirar só o limite de fusas: admite 258, e o critério 3 passa;
  - C) manter tudo: admite 215 (64%); o critério 3 e a meta de 70% no CSV ficam sem cumprir. A medição do critério 4 dá aceitas 317 (95%), porque a régua não aplica esses dois filtros.

Achados que o arquiteto precisa ver:
1. Filtro da lista: o executor excluiu só `*_format0.mid` e `bk_xmas*`, e não `*_format*.mid` como o passo 07 manda (item 1 de O que fazer), porque o critério 2 pede 336 linhas. Consequência: `bor_ps1_format4`, `bor_ps1_format5` e `scn68_12_format` têm as mesmas notas que `bor_ps1` e `scn68_12` e foram admitidas como duplicatas. Se forem excluídas, a admissão cai para 212. O 00-objetivo fala em 335 peças, o que pede o filtro do passo.
2. Nomes: o conversor grava `<arquivo>.mxl`, e não `<id>.mxl`. `regua/medir.py` e o comparador só acham o XML pelo nome do MIDI. O id `pm-<arquivo>` fica só no CSV.
3. Tabela de compositores: o 00-objetivo citado no passo 07 não tem tabela de compositores. O executor montou `tool/pianomidi_compositores.csv` pelo prefixo do nome. Conferir sobretudo `god` (Godowsky), que cobre `god_alb_esp2` e `god_chpn_op10_e01` (transcrições de Albéniz e Chopin).
4. Mozart K.331: `mz_331_1` (1493 fusas), `mz_331_2` (249 compassos) e `mz_331_3` (224 compassos) já ficam de fora pelas outras regras, então a decisão do arquiteto não muda o resultado. Sugestão do executor para este arquivo: "Mozart K.331 (mz_331_1, _2, _3) fora da admissão: já fora pelas regras de fusas e de compassos; não está no índice (work 3145 só tem o tema)."
5. Pares (Decisão do arquiteto): `regua/medir.py` dá `pares_notas_iguais_mediana` 0,9588 (24 pares; piores chpn-p23 0,0346, appass_2 0,1421, chpn-p12 0,1421). O comparador dá `notas_iguais_mediana` 0,9067 (piores mz_545_3 0,0664, appass_2 0,1421, chpn-p12 0,1421). Nenhum dos dois está abaixo de 0,90.
6. Tempo: a conversão levou cerca de 10 min com 4 processos, e a admissão cerca de 4 min.

Resposta completa do executor (tentativa 1 do 07, agente a1254f6cc489dd6ad):

```
RESULTADO: BLOQUEADO

ARQUIVOS: criados tool/pianomidi.py, tool/test_pianomidi.py, tool/pianomidi_compositores.csv (nada commitado). Gerados fora do git: dist/pianomidi/lista.csv, dist/pianomidi/mxl/ (335 .mxl e 335 .musicxml), dist/pianomidi/mid/ (335 cópias), dist/pianomidi/_resultado.csv, dist/pianomidi.csv (215 peças admitidas + cabeçalho). regua/, estado.md e o plano não foram tocados.

CRITERIOS:
1: passou (14 testes, pedido ≥ 6)
2: passou (336 linhas)
3: falhou (dist/pianomidi.csv tem 216 linhas; pedido ≥ 236, ou seja 235 admitidas)
4: passou (convertidas 335 ≥ 330; aceitas 317 ≥ 235)
5: passou (just testes-tool: 194 passed, 3 skipped; antes 180 passed)

MOTIVO: o critério 3 não fecha com as regras do próprio passo. Dos 335, entram 215. Saem 59 por "compassos fora de 4 a 200" (Armadilhas), 43 por mais de 1000 fusas (decisão do arquiteto, implementada) e 18 por campos da régua ou fidelidade abaixo de 0,95. Parei e não mudei nenhuma regra. Escolhas para o arquiteto:
- A) tirar o limite de 200 compassos nesta fonte: admite 274 (82%), e o critério 3 passa;
- B) tirar só o limite de fusas: admite 258, e o critério 3 passa;
- C) manter tudo: admite 215 (64%); o critério 3 e a meta de 70% no CSV ficam sem cumprir. A medição (critério 4) dá aceitas 317 (95%), porque a régua não aplica esses dois filtros.

Pares (decisão do arquiteto; só bloqueia se a mediana for < 0,90, e não é o caso):
- regua/medir.py: pares_notas_iguais_mediana = 0,9588 (24 pares). Piores: chpn-p23 (0,0346), appass_2 (0,1421), chpn-p12 (0,1421).
- comparador (tool/midi_partitura_comparar.py): notas_iguais_mediana = 0,9067 (24 pares). Piores: mz_545_3 (0,0664), appass_2 (0,1421), chpn-p12 (0,1421).

Itens do arquiteto:
- Fusas acima de 1000: 43 peças saem (ex.: rav_ondi 6645, liz_donjuan 15180), com o motivo em _resultado.csv.
- Mozart K.331: mz_331_1 (1493 fusas), mz_331_2 (249 compassos) e mz_331_3 (224 compassos) já ficam de fora pelas outras regras, então a decisão não muda o resultado. Para estado.md, sugiro: "Mozart K.331 (mz_331_1, _2, _3) fora da admissão: já fora pelas regras de fusas e de compassos; não está no índice (work 3145 só tem o tema)." Não escrevi em estado.md.

Desvios e achados que o coordenador precisa ver:
1. Filtro: excluí só `*_format0.mid` e `bk_xmas*`, não `*_format*.mid`, porque o critério 2 pede 336 linhas e o 00-objetivo conta 335. Consequência: bor_ps1_format4, bor_ps1_format5 e scn68_12_format têm as mesmas notas que bor_ps1 (655) e scn68_12 (1378) (mesmos inícios e durações). Estão no lote e foram admitidas como duplicatas. Se o arquiteto excluí-las, a admissão cai para 212.
2. Nomes: o conversor grava <arquivo>.mxl, não <id>.mxl. O regua/medir.py e o comparador só acham o XML pelo nome do MIDI. O id pm-<arquivo> está só no CSV.
3. Tabela de compositores: o 00-objetivo citado não tem tabela de compositores. Montei tool/pianomidi_compositores.csv pelo prefixo do nome. Confira, sobretudo god (Godowsky), que cobre god_alb_esp2 e god_chpn_op10_e01, transcrições de Albéniz e Chopin.
4. Conversão: 335 de 335, sem erro; cerca de 10 min com 4 processos. admitir levou cerca de 4 min.
```

## Parada no passo 07 (segunda parada)

Motivo: o medidor deu DESVIOU na tentativa 3, que é a última. Antes disso: a tentativa 2 do executor fez o passo com a Decisão do arquiteto (após a parada no 07), e o validador reprovou só no passo 4 (o `07-lote-e-admissao.md` foi alterado fora de "Arquivos"). Na tentativa 3, o coordenador aceitou explicitamente a edição (ela é a da Decisão) e pediu que o próprio 07 entrasse em "Arquivos"; o executor não mudou código. O validador aprovou a tentativa 3 (critérios 1 a 5). O medidor deu DESVIOU com tolerância 0 nos campos da tabela do 00-objetivo: convertidas, clave_ok, armadura_igual_meta, vozes_max_2 e aceitas caem 3 cada, porque as 3 peças `bor_ps1_format4`, `bor_ps1_format5` e `scn68_12_format` saem pelo filtro `*_format*.mid`. A régua continua contando 335 no denominador. Nada foi commitado. Os arquivos ficam como estão. Passos 08 a 11 não foram iniciados.

Ressalva do medidor: o "Efeito na régua" do 07 só diz "não pode piorar: fidelidade_mediana". Com essa regra, o resultado seria NO_RUMO, porque nenhuma outra medida piora.

Decisão para o arquiteto (e o usuário):
(a) Aceitar que o 07 mede só o Efeito dele (fidelidade não piora) e tratar as 3 peças excluídas como decisão do plano, com o medidor em NO_RUMO. Depois, commit do passo 07 e seguir para o 08;
(b) Manter a tolerância 0 da tabela do 00-objetivo: então o passo não passa, e a saída é corrigir o plano (a régua é protegida e não se muda pelos agentes);
(c) Outra saída que o arquiteto ache melhor.

Outros pontos para confirmar (não bloqueiam a decisão acima):
- Mozart K.331: mz_331_1 sai (1493 fusas); mz_331_2 (249 compassos) e mz_331_3 (224 compassos) entram, porque o limite de compassos saiu. A Decisão após o passo 06 manda deixar K.331 fora, e o código não tem essa regra. O arquiteto confirma.
- A Decisão após a parada no 07 (item 2) diz "335 menos `bk_xmas*`", mas os 335 já não têm `bk_xmas`. O valor certo é 333 (332 peças mais o cabeçalho). Foi o que o executor aplicou.
- "Fusas e tercinas são só indicadores" (regra do usuário) e o corte de mais de 1000 fusas (43 peças fora da admissão): o executor manteve o corte por ser regra de admissão da Decisão. O usuário confirma.
- Edições no passo 07 feitas pela Decisão e pelas tentativas 2 e 3: critério 2 (336 para 333), limite de compassos (removido), menção a `<arquivo>.mxl` e `mid/<arquivo>.mid` no item 2 de "O que fazer", e a linha em "Arquivos" (acrescentada na tentativa 3).

Resposta completa do executor (tentativa 3):

```
RESULTADO: FEITO

ARQUIVOS: docs/plano/22-midi-como-fonte/07-lote-e-admissao.md (editado). Nenhum outro arquivo foi alterado por mim. Sem commit, push, nem toque em regua/, estado.md ou dist/. Não rodei a conversão.

O que mudou nesta tentativa:
- Passo 1: acrescentei na seção "Arquivos" a linha pedida, exatamente como foi escrita. Nenhum outro texto foi mexido.
- Obs.: o executor.md proíbe tocar no plano; fiz essa edição porque quem chamou a autorizou de forma explícita.
- estado.md não foi atualizado. A Decisão do arquiteto (item 2) manda anotar lá o novo valor do critério 2; isso fica pendente para quem tem permissão de editar o estado.

Passo 2 (git diff do 07 depois da edição, 4 inserções e 3 remoções):
- Arquivos: linha nova (a pedida).
- O que fazer, item 2: a linha trocou `mxl/<id>.mxl` por `mxl/<id>.mxl` e `mxl/<arquivo>.mxl` (ok, conforme a Decisão). Na mesma linha, `mid/<id>.mid` virou `mid/<arquivo>.mid`. Essa troca do `.mid` NÃO está na Decisão do arquiteto, que só fala do `.mxl`. Não corrigi; fica para decisão.
- Armadilha: "Sem limite de compassos nesta fonte (decisão do arquiteto após a parada no 07): só peça sem compasso sai." (ok, conforme a Decisão, item 1).
- Critério 2: `333` (332 + cabeçalho), conforme a Decisão.
Não há outras mudanças no arquivo.

Passo 3: critério 1 passou. Comando: cd tool && ../dist/piloto-midi/venv/bin/python -m unittest test_pianomidi -v. Saída: "Ran 14 tests", "OK", exit 0 (meta: ≥ 6).

CRITERIOS:
1: passou (14 testes, OK)
2: não rodado nesta tentativa (o pedido era só o critério 1)
3: não rodado nesta tentativa
4: não rodado nesta tentativa
5: não rodado nesta tentativa

MOTIVO: não se aplica (FEITO). Ponto para decisão: a troca `mid/<id>.mid` -> `mid/<arquivo>.mid` no item 2 do 07, citada acima.
```

Resposta completa do validador (tentativa 3):

```
RESULTADO: APROVADO

CRITERIOS:
1. passou | esperado: passam, ≥ 6 | obtido: "Ran 14 tests in 0.005s / OK" (exit 0; os 14 testes de test_pianomidi rodaram, nenhum pulado)
2. passou | esperado: 333 | obtido: "lista: 332 peças em dist/pianomidi/lista.csv" e "333 dist/pianomidi/lista.csv"
3. passou | esperado: ≥ 236 | obtido: "converter: 332 de 332 convertidas, 0 com erro" / "admitir: 271 de 332 admitidas em dist/pianomidi.csv" / "272 dist/pianomidi.csv"
4. passou | esperado: aceitas ≥ 235 (70% de 335) e convertidas ≥ 330 | obtido: aceitas=314, convertidas=332; também compassos_fechados=332, clave_ok=332, armadura_igual_meta=332, vozes_max_2=332, fidelidade_mediana=0.9872, fidelidade_p10=0.9641, fusas_por_peca_mediana=188.5, tercinas_por_peca_mediana=207.5, pares_notas_iguais_mediana=0.9588, pares_medidos=24
5. passou | esperado: passa | obtido: "194 passed, 3 skipped in 4.16s" (exit 0)

FALHAS: nenhuma nos critérios 1 a 5. Sha256 da regua/ conferido (3 SUCESSO). Observações para o coordenador, sem bloquear:
- Passo 4 (arquivos): alterados são 07-lote-e-admissao.md, tool/pianomidi.py, tool/test_pianomidi.py e tool/pianomidi_compositores.csv (todos na seção Arquivos da cópia de trabalho), e estado.md (isento). A versão commitada do passo não lista o próprio 07-lote-e-admissao.md em Arquivos: a linha foi acrescentada pela Decisão do arquiteto. Li isso como dentro da seção. Se a conferência for pela versão commitada, o passo 4 vira REPROVADO, que é o motivo da reprovação anterior citada em estado.md.
- Passo 5 (diff): nenhum arquivo de teste rastreado foi alterado. tool/test_pianomidi.py:66 tem skipTest, só ativo se ~/dados/piano-midi.de/midis faltar; aqui não disparou (unittest deu OK, sem skip). tool/pianomidi.py não reconhece casos por nome; os limiares batem com o plano (fidelidade ≥ 0,95 em :49, mais de 1000 fusas em :50 e :172, sem limite de 4 a 200 compassos).
- Contagem do 333: 669 .mid na pasta; sem _format0 e bk_xmas, 335; sem os 3 _format restantes (bor_ps1_format4, bor_ps1_format5, scn68_12_format), 332. A frase "335 menos bk_xmas*" da Decisão do arquiteto está errada, porque os 335 já não têm bk_xmas. O 333 está certo.
- aceitas=314 (medir.py) contra 271 no CSV: a diferença são as 43 peças com mais de 1000 fusas, que a tabela de critérios não conta. Está como o plano pede.
- Mozart K.331: a Decisão após o passo 06 manda deixar K.331 de fora, e o código não tem essa regra. mz_331_2 e mz_331_3 entram; mz_331_1 sai só por fusas (1493). estado.md já pede confirmação do arquiteto.
- estado.md: a linha 07 (tentativa 2) ainda diz REPROVADO. Pelo resultado desta conferência, o coordenador precisa registrar a nova conferência. Não editei nada.

Os comandos dos critérios regravaram dist/pianomidi/ e dist/pianomidi.csv (saídas do próprio critério). git status e git diff --stat ficaram iguais antes e depois da conferência.
```

Resposta completa do medidor (tentativa 3):

```
RESULTADO: DESVIOU

REGUA (comando da régua exatamente como escrito, sem argumentos; saiu com 0; nada editado): pecas=335 convertidas=332 compassos_fechados=332 clave_ok=332 armadura_igual_meta=332 vozes_max_2=332 fidelidade_mediana=0.9872 fidelidade_p10=0.9641 fusas_por_peca_mediana=188.5 tercinas_por_peca_mediana=207.5 pares_notas_iguais_mediana=0.9588 pares_medidos=24 aceitas=314

Referência "antes": última medida NO_RUMO do estado.md (passo 05b, tentativa 3).

COMPARACAO:
- convertidas: 335 -> 332 | >= 330 (tolerância de piora 0) | meta ok; piorou 3
- compassos_fechados: 335 -> 332 | = convertidas (332) | ok
- clave_ok: 335 -> 332 (99,1%) | >= 98% (tolerância 0) | meta ok; piorou 3
- armadura_igual_meta: 335 -> 332 (99,1%) | 100% (tolerância 0) | meta não atingida; piorou 3
- vozes_max_2: 335 -> 332 (99,1%) | >= 95% (tolerância 0) | meta ok; piorou 3
- fidelidade_mediana: 0,9871 -> 0,9872 | não piorar além de 0,005 | ok
- fidelidade_p10: 0,9641 -> 0,9641 | ok
- fusas_por_peca_mediana (indicador): 187 -> 188,5 | <= 4 | subiu 1,5; indicador, não conta para DESVIOU
- tercinas_por_peca_mediana (indicador): 202 -> 207,5 | <= 14 | subiu 5,5; indicador, não conta para DESVIOU
- pares_notas_iguais_mediana: 0,3992 (7 pares) -> 0,9588 (24 pares) | >= 0,98 | não comparável (o número de pares mudou). Indicador neste passo (decisão do 06, que está no arquivo do 07): régua 0,9588, comparador 0,9067 (rodado por mim com tool/midi_partitura_comparar.py). Só bloqueia abaixo de 0,90; não bloqueia.
- aceitas: 317 -> 314 | >= 235 (70% de 335) | meta ok; piorou 3 (tolerância 0)

MOTIVO DO DESVIOU: cinco campos com tolerância 0 caíram 3 cada (convertidas, clave_ok, armadura_igual_meta, vozes_max_2, aceitas). As 3 peças que faltam são bor_ps1_format4, bor_ps1_format5 e scn68_12_format, excluídas pelo filtro `*_format*.mid` deste passo. Verificado: não estão em dist/pianomidi/lista.csv (333 linhas, nenhuma com "format"), não têm linha em _resultado.csv e não têm MXL. A régua continua contando 335 peças no denominador (lista sem _format0 e bk_xmas). Não decido se isso é piora aceitável; quem decide é o arquiteto.

RESSALVA: o "Efeito na régua" do 07 só diz "não pode piorar: fidelidade_mediana". Apliquei a tolerância da tabela do 00-objetivo (0) aos demais campos, como manda o medidor. Se o arquiteto entender que vale o Efeito do 07, o resultado é NO_RUMO, porque não há outra piora.

PARES (indicador): piores pelo comparador: mz_545_3 (0,0664), appass_2 (0,1421), chpn-p12 (0,1421). A régua não imprime por par; o relatório do executor do 07 dá chpn-p23 (0,0346) como pior pela régua. Não verifiquei esse número aqui.

FALTA_PARA_A_META:
- convertidas: 332 -> >= 330 (atingida)
- compassos_fechados: 332 -> 332 (atingida)
- clave_ok: 332 (99,1%) -> >= 98% (atingida)
- armadura_igual_meta: 332 (99,1%) -> 100% (faltam 3 peças, as do filtro)
- vozes_max_2: 332 (99,1%) -> >= 95% (atingida)
- fidelidade_mediana: 0,9872 -> >= 0,99 (faltam 0,0028)
- fidelidade_p10: 0,9641 -> >= 0,95 (atingida)
- fusas_por_peca_mediana: 188,5 -> <= 4 (indicador; faltam 184,5)
- tercinas_por_peca_mediana: 207,5 -> <= 14 (indicador; faltam 193,5)
- pares_notas_iguais_mediana: 0,9588 -> >= 0,98 (faltam 0,0212; indicador; comparador 0,9067)
- aceitas: 314 -> >= 235 (atingida; 93,7%). Obs.: dist/pianomidi.csv tem 271 admitidas. A régua não aplica o corte de mais de 1000 fusas (43 peças).
```

O coordenador não commitou nada e não fez push.

## Decisão para os passos 08 a 11

Regras novas do usuário, válidas a partir do passo 08 (o passo 07 já está aprovado pelo arquiteto):

1. `fusas_por_peca_mediana` e `tercinas_por_peca_mediana` são só indicadores: não contam para DESVIOU nem para piora. Anote os valores no relatório.
2. A tolerância 0 da tabela do `00-objetivo.md` vale para os demais campos.
3. As peças que saíram de propósito pelo filtro do plano (`bor_ps1_format4`, `bor_ps1_format5` e `scn68_12_format`, pelo filtro `*_format*.mid`) não contam como piora. A referência é 332 convertidas, não 335. Por isso a referência ("antes") de `convertidas`, `compassos_fechados`, `clave_ok`, `armadura_igual_meta`, `vozes_max_2` e `aceitas` é a medida no passo 07: 332, 332, 332, 332, 332 e 314 (régua).
4. Outros "antes" do passo 07: `fidelidade_mediana` 0,9872 (tolerância 0,005), `fidelidade_p10` 0,9641, `pares_notas_iguais_mediana` 0,9588 (24 pares; tolerância 0).

Nenhum passo de 08 a 11 mexe na régua nem na lista de peças: os números de referência valem para todos eles.

## Parada no passo 09

Motivo: o executor devolveu BLOQUEADO (critérios 2 e 3). A tabela manda parar; o validador e o medidor não rodaram. Não houve commit. Os arquivos ficam como estão: `tool/build_shards.py`, `tool/build_index.py`, `tool/test_build_shards.py` e `tool/test_build_index.py` (modificados, sem commit). Os passos 10 e 11 não foram iniciados.

Resposta completa do executor (tentativa 1):

```
RESULTADO: BLOQUEADO (todo o código está pronto; só o critério 2/3 não passa como escrito, e a decisão é sua)

ARQUIVOS (alterados, sem commit; o commit de estado.md é do coordenador, por isso não toquei em estado.md):
- tool/build_shards.py: `--pianomidi DIR`, `ler_pianomidi` (lê DIR/pianomidi.csv e DIR/pianomidi/{mxl,mid}/<arquivo>.<kind>; falta de arquivo e id repetido são erro).
- tool/build_index.py: `--pianomidi DIR`, `ler_obras_pianomidi` (fonte 'piano-midi.de', licença do CSV conferida contra cc-by-sa-3.0-de, atribuição obrigatória, is_dedup=1, URL, nível de DIR/pianomidi-niveis.jsonl), crédito acrescentado em meta.credit, constantes PIANOMIDI / LICENCA_PIANOMIDI / CREDITO_PIANOMIDI.
- tool/test_build_shards.py: 4 testes novos.
- tool/test_build_index.py: 5 testes novos.

CRITERIOS:
1: passou. `just testes-tool` = 205 passaram, 3 skipped (antes 196); 9 testes novos.
2: falhou pelo número. `build_index.py --help | grep -c pianomidi` = 2, o critério pede 1. Motivo: o argparse sempre mostra a opção na linha de uso e na lista de opções, então 1 só seria possível escondendo a opção (help=SUPPRESS), o que não fiz. Já enxuguei o texto da ajuda para o mínimo possível.
3: falhou pelo número. `build_shards.py --help | grep -c pianomidi` = 2, mesmo motivo.
4: passou. `~/.venvs/partituras-tool/bin/python -m pytest tool/test_build_index.py -k "mutopia or pdmx" -q` = 13 passaram.

MOTIVO:
Decisão pedida: aceitar "≥ 1" (ou 2) para os critérios 2 e 3 e seguir com o commit, ou mudar a forma de mostrar a opção. Tudo o mais está pronto e verificado com dados reais, em um diretório de rascunho (dist/ intocado):
- Sem --pianomidi, build_shards gera entries.csv, mxl-000.zip e mid-000.zip idênticos aos de dist/ (cmp).
- Sem --pianomidi, build_index gera works (6249), composers (2411) e meta idênticos aos do dist/index.sqlite atual (só built_at muda).
- Com --pianomidi dist: 271 peças piano-midi.de (cc-by-sa-3.0-de, com atribuição, URL e nível); total 6520; obras antigas inalteradas; integrity_check ok; meta.credit ganha "piano-midi.de (Bernd Krueger), CC BY-SA 3.0 DE".
- Decisões: is_dedup=1 para as pm (o filtro "sem duplicatas" do app usa 1); nível vem de pianomidi-niveis.jsonl (medidas do passo 08 não entram na tabela, porque o schema não tem essa coluna e schema_version não muda); sem dedup por título.
- Como o `build_shards` real com --pianomidi gera 13040 entradas (12498 + 271×2), o passo 10 pode usar `--pianomidi dist` nos dois comandos.
```

## Parada no passo 10

Motivo: o executor devolveu BLOQUEADO na tentativa 1 (única). A tabela manda parar; o validador e o medidor não rodaram. Não houve nova tentativa: o bloqueio é do plano, não do código, e uma nova tentativa do executor não mudaria a seção "Arquivos". Nenhum arquivo foi alterado pelo executor e não houve commit do passo 10. Os arquivos ficam como estão. O passo 11 não foi iniciado.

Resposta completa do executor (tentativa 1):

```
RESULTADO: BLOQUEADO
ARQUIVOS: nenhum alterado. Parei antes de editar; `git status` continua vazio.
CRITERIOS:
1: passa na linha de base (`just analisar`: "No issues found"); não reexecutado, porque nada foi alterado
2: linha de base 141 passam (`just testes`); o critério pede >= 145, não medido
3: falha (grep -c licCcBySaDe: 0 em app_pt.arb e 0 em app_en.arb)
4: falha (grep -c "piano-midi.de" app_pt.arb: 0)

MOTIVO: "Antes de começar" bate: passo 09 commitado (7869231), analisar sem avisos, testes 141 passando. O bloqueio é na seção "Arquivos", que não bate com o código:

1. `app/lib/catalog/filtros.dart` não existe. O filtro de origem está em `app/lib/ui/filtros.dart`, com a lista `_origens` (linhas ~42-46: `(null, _todas)`, `(kOrigemPdmx, _pdmx)`, `(kOrigemMutopia, _mutopia)`). Esse arquivo precisa estar na lista, e o caminho no passo deve ser corrigido. Para incluir "piano-midi.de" ali também é preciso uma função de rótulo nova (`_pianoMidi`) e uma chave l10n nova, que o passo não nomeia.
2. `app/lib/ui/chips_filtro.dart:34-37` monta o rótulo da origem com um ternário (`kOrigemMutopia ? filtrosOrigemMutopia : filtrosOrigemPdmx`). Sem uma terceira ramificação, a fonte piano-midi aparece como "PDMX". O passo só nomeia `licCcBySaDe` e `sobrePianoMidi`; falta a chave do rótulo da fonte.
3. `app/lib/l10n/gerado/` (app_localizations.dart, app_localizations_en.dart, app_localizations_pt.dart) está versionado no git. O passo manda regenerar com `flutter gen-l10n`, mas esses arquivos não estão na lista de "Arquivos".

Conferido e certo: o valor da fonte é "piano-midi.de" (`PIANOMIDI` em tool/build_index.py, `FONTE` em tool/pianomidi.py) e a licença é "cc-by-sa-3.0-de" (`LICENCA` em tool/pianomidi.py). A constante em catalog.dart pode seguir esse valor.

Para destravar: corrigir a lista de "Arquivos" (caminho de ui/filtros.dart, incluir app/lib/l10n/gerado/), nomear as chaves novas dos rótulos de fonte e rodar de novo.
```
