| Passo | Tentativa | Executor | Validador | Medidor | Régua | Observação |
|---|---|---|---|---|---|---|
| 01 | 1 | FEITO | APROVADO | DESVIOU | não medido | o medidor não rodou: o comando da régua aponta para `dist/pianomidi/mxl`, que só existe a partir do passo 07 |
| 01 | 2 (só medidor) | não refeito | não refeito | NO_RUMO | pecas=335 convertidas=335 compassos_fechados=0 clave_ok=260 armadura_igual_meta=335 vozes_max_2=72 fidelidade_mediana=0.9754 fidelidade_p10=0.6918 fusas_por_peca_mediana=14 tercinas_por_peca_mediana=14 pares_notas_iguais_mediana=0.2783 pares_medidos=7 aceitas=0 | medição com a variante da linha de base (00-objetivo, passos 01 a 06); todos os campos iguais à linha de base, dentro da tolerância; commit do passo 01 |
| 02 | 1 | FEITO | APROVADO | NO_RUMO | pecas=335 convertidas=335 compassos_fechados=0 clave_ok=260 armadura_igual_meta=335 vozes_max_2=72 fidelidade_mediana=0.9754 fidelidade_p10=0.6918 fusas_por_peca_mediana=14 tercinas_por_peca_mediana=14 pares_notas_iguais_mediana=0.2783 pares_medidos=7 aceitas=0 | sem mudança nos campos. Observação do validador: `just testes-tool` pula os testes de midi_partitura (venv sem mido; vem do passo 01) |
| 03 | 1 | FEITO | APROVADO | NO_RUMO | pecas=335 convertidas=335 compassos_fechados=0 clave_ok=260 armadura_igual_meta=335 vozes_max_2=72 fidelidade_mediana=0.9754 fidelidade_p10=0.6918 fusas_por_peca_mediana=14 tercinas_por_peca_mediana=14 pares_notas_iguais_mediana=0.2783 pares_medidos=7 aceitas=0 | sem mudança (esperado: a régua da variante lê `ticks_snap`, que o passo 03 não altera). Observação do validador: em 3/8, a batida vira colcheia (pausa de 3 colcheias sai em 3 pausas); sem teste, vale conferir no 04 ou 05 |
| 04 | 1 | FEITO | APROVADO | NO_RUMO | pecas=335 convertidas=335 compassos_fechados=0 clave_ok=260 armadura_igual_meta=335 vozes_max_2=72 fidelidade_mediana=0.9754 fidelidade_p10=0.6918 fusas_por_peca_mediana=14 tercinas_por_peca_mediana=14 pares_notas_iguais_mediana=0.2783 pares_medidos=7 aceitas=0 | sem mudança (a régua da variante não mede clave nem grafia). Observações do validador: (1) a clave usa a regra de piano (direita sol, esquerda fá, inverte com >70% das notas fora da oitava); o item 1 do passo fala em média ≥ 60, que não entrou. Para o arquiteto confirmar; a régua mede a regra implementada. (2) `grafar` é por nota e precisa de `menor=partitura.menor` no passo 05 |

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
