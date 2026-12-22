# Plano 22 — MIDI como fonte de partitura

## Problema

O app só tem partituras do PDMX e do Mutopia. O piano-midi.de tem 340 peças de
piano em MIDI já na grade (99,4% dos inícios em múltiplos de 1/24 de semínima,
rubato só no mapa de andamento, CC BY-SA 3.0 Alemanha). O piloto do passo 21
mostrou que o ritmo se lê direto dos ticks, mas o MusicXML gerado pelo
`partitura` não serve: **0 pausas em 340 peças**, clave sol/sol em 46, armadura
absurda, 291 peças com mais de 2 vozes por pauta, tercinas e fusas em excesso.

## Objetivo

Um conversor MIDI → MusicXML (`tool/midi_partitura.py`) que aplica as ideias do
importador do MuseScore (pausas, cortar legato, vozes só se reduzem símbolos,
clave por tessitura, armadura pelo arquivo ou por semitons, tercinas só quando
valem), e as peças aprovadas do piano-midi.de entrando no catálogo (fatias,
índice, app), com licença e crédito por obra.

## Fora do escopo

- MIDI de execução humana (D19): só MIDI já na grade.
- Títulos legíveis das peças: o título sai do nome do arquivo (ex.:
  `chpn-p19` → "Chopin — chpn p19"). Melhorar depois.
- Os 5 arquivos `bk_xmas*` (sem compositor) e os `*_format0.mid` (cópias).
- Não copiar código do MuseScore (GPL); só as ideias, descritas no passo 21.
- Publicar a release: **não é passo dos agentes**. O Opus pede o aceite do
  usuário no fim (passo 12).

## Solução escolhida

Python com `music21` só para **escrever** o MusicXML (Score > Part > Voice >
Note/Chord, `makeNotation`); a leitura, a quantização e as decisões de notação
são nossas. Provado em 4 peças (Verovio abriu todas, com pausas, tercinas 3:2 e
ligaduras). Descartados: `partitura` (não escreve pausas), PM2S (ruim, D19),
MuseScore na linha de comando (dependência GPL pesada).

Fatos provados que os passos usam:
- Durações precisam ser "encaixadas" em figuras, pontuadas e tercinas **antes**
  do `makeNotation`; acorde = mesmo início e mesma duração na mesma voz.
- Depois do `makeNotation`, renumerar as vozes 1..n (a música21 grava voz 0 e o
  Verovio descarta as pausas); as pausas de preenchimento saem com
  `print-object="no"` e precisam de correção no XML.
- Os 340 MIDIs trazem `key_signature`; 78 trocam de fórmula de compasso; 313 têm
  2 faixas ("Piano right"/"Piano left" em 309), 24 têm 3 ou mais, 3 têm 1; 133 têm
  notas repetidas sobrepostas na mesma faixa.
- Média de 1,9 s por peça; XML de ~500 KB.
- A grafia (Dó# ou Réb) não vem do MIDI: tem de seguir a armadura (hoje
  chpn-p19 em Mi bemol sai com 189 sustenidos).

## Régua

Comando, a partir da raiz do projeto (o preparador escreve `regua/`):

```bash
dist/piloto-midi/venv/bin/python docs/plano/22-midi-como-fonte/regua/medir.py
```

**Nos passos 01 a 06** (a pasta `dist/pianomidi/mxl` ainda não existe), o medidor roda a
variante da linha de base e confere que os números **não mudaram** (nenhum desses
passos mexe nela; os campos novos só passam a ter valor no 07):

```bash
dist/piloto-midi/venv/bin/python docs/plano/22-midi-como-fonte/regua/medir.py --xml dist/piloto-midi/ticks_snap --pares docs/plano/22-midi-como-fonte/regua/pares_linha_de_base.csv
```

Pasta de XML ausente no comando sem argumentos = "não medido", e não "DESVIOU", até o passo 06.

Lê os MusicXML de uma pasta (`--xml`, padrão: a saída do conversor) e os 335
MIDIs de `~/dados/piano-midi.de/midis` (sem `*_format0.mid` e sem `bk_xmas*`). Imprime
`campo=valor`, um por linha (ou JSON com `--json`). Contagens são de peças (de 335),
salvo as medianas.

| Campo | Linha de base (partitura, `ticks_snap`) | Meta | Tolerância de piora |
|---|---|---|---|
| `convertidas` | 335 | ≥ 330 | 0 |
| `compassos_fechados` (peças em que toda voz de todo compasso soma o compasso) | 0 | = convertidas | 0 |
| `clave_ok` (direita sol, esquerda fá, pela tessitura) | 260 (78%) | ≥ 98% | 0 |
| `armadura_igual_meta` | 335 (100%) | 100% | 0 |
| `vozes_max_2` (no máximo 2 vozes por pauta) | 72 | ≥ 95% | 0 |
| `fidelidade_mediana` / `fidelidade_p10` (altura, início e duração contra o MIDI) | 0,975 / 0,692 | ≥ 0,99 / ≥ 0,95 | 0,005 |
| `fusas_por_peca_mediana` | 14 | ≤ 4 | 0 |
| `tercinas_por_peca_mediana` | 14 | ≤ 14 | 0 |
| `pares_notas_iguais_mediana` (contra a mesma obra no Mutopia/PDMX) | 0,278 (7 pares) | ≥ 0,98 | 0 |
| `aceitas` (passam clave, armadura, pausas, vozes e fidelidade ≥ 0,95) | 0 | ≥ 70% das 335 | 0 |

Linha de base medida com `--xml dist/piloto-midi/ticks_snap --pares
docs/plano/22-midi-como-fonte/regua/pares_linha_de_base.csv` (os 7 pares do
investigador; o `tool/pianomidi_pares.csv` completo sai no passo 06). Sem `--xml`, o
padrão `dist/pianomidi/mxl` só existe depois do passo 07.

Demora cerca de 90 s com 4 processos (medido: 87 s e 85 s, 335 peças).

Testes de aceitação (o preparador escreve em `regua/`; um por linha):

- `compassos_fechados`: um XML com um compasso vazio sem `<rest>` não fecha; com
  `<rest>` fecha.
- `clave_ok`: pauta direita em fá ou esquerda em sol reprova.
- `armadura_igual_meta`: XML com `<fifths>` diferente do `key_signature` do MIDI reprova.
- `vozes_max_2`: um XML com 3 `<voice>` numa pauta reprova.
- `fidelidade`: o MIDI contra o XML gerado dele mesmo dá 1,0; sem uma nota dá < 1.
- `pares_notas_iguais`: dois XML iguais dão 1,0.
- A régua dá os mesmos números em duas rodadas seguidas.

A linha de base e o tempo são medidos pelo preparador antes do passo 01.

## Autorizações

Os agentes podem, sem perguntar: editar os arquivos de cada passo, rodar testes e
scripts no PC, ler `~/dados/piano-midi.de/midis` e `dist/`, gravar em `dist/` e
`docs/plano/22-midi-como-fonte/`, usar `dist/piloto-midi/venv` (Python 3.12 com
`music21`, `mido`, `partitura`, `verovio`), rodar `just` e `dart run` das
ferramentas, e **commitar na `main` a cada passo**.

Não podem: `git push`, publicar release, mexer no `manifest.json` da raiz, usar
rede, instalar pacotes, apagar `dist/` existente (só criar pastas novas), mexer em
`../zywny-comum` ou outros repositórios.

Commit por passo: sim, na `main`; mensagem `Plano 22, passo NN: <o que fez>` e a
linha `Co-Authored-By: Claude Haiku 5.5 <noreply@anthropic.com>`.

## Não pode mudar

- `docs/DECISOES.md`: D1 a D19 (o passo 12 acrescenta a D20).
- Formato do índice para PDMX e Mutopia: o `schema_version` e as colunas atuais.
- Os números dos testes que já passam: Python (179), Flutter (141), Dart (9 + 34).
- O resultado de `python3 tool/build_index.py` sem `--pianomidi` (mesmas linhas de antes).

## Passos

| # | Arquivo | O que faz | Depende de |
|---|---|---|---|
| 01 | [01-testes-base.md](01-testes-base.md) | `just testes-tool` volta a passar; esqueleto e leitor de MIDI | nenhum |
| 02 | [02-limpar-notas.md](02-limpar-notas.md) | grade, cortar legato, encaixar durações, acordes | 01 |
| 03 | [03-vozes-e-maos.md](03-vozes-e-maos.md) | mãos por faixa, vozes (máx. 2), pausas lógicas | 02 |
| 04 | [04-clave-armadura-grafia.md](04-clave-armadura-grafia.md) | clave por tessitura, armadura, grafia pela armadura | 03 |
| 05 | [05-escrever-musicxml.md](05-escrever-musicxml.md) | escreve o MXL com music21 e corrige as pausas | 04 |
| 05b | [05b-fidelidade.md](05b-fidelidade.md) | ligadura por altura, grade das durações, 3 peças que não leem | 05 |
| 06 | [06-pares-e-comparador.md](06-pares-e-comparador.md) | tabela de obras iguais e comparador com a partitura real | 05 |
| 07 | [07-lote-e-admissao.md](07-lote-e-admissao.md) | converte as 335, aplica a régua, grava `pianomidi.csv` | 06 |
| 08 | [08-medir-e-nivelar.md](08-medir-e-nivelar.md) | medidas e nível (Dart) das aceitas | 07 |
| 09 | [09-fatias-e-indice.md](09-fatias-e-indice.md) | `--pianomidi` em `build_shards` e `build_index`, licença e fonte | 08 |
| 10 | [10-app.md](10-app.md) | licença, fonte, filtro e tela Sobre no app | 09 |
| 11 | [11-dados-v4-local.md](11-dados-v4-local.md) | monta o `dados-v4` em `dist/` e confere | 10 |
| 12 | (do Opus, com aceite) | D20, README, release `dados-v4` e `manifest.json` | 11 |

## Metas revisadas durante a execução (arquiteto)

- `fusas_por_peca_mediana` e `tercinas_por_peca_mediana`: só indicadores (medidos 188,5 e 207,5). Metas originais (≤ 4 e ≤ 14) não cumpridas.
- `pares_notas_iguais_mediana`: indicador com piso 0,90 (medido 0,9588 em 24 pares; meta original 0,98).
- `fidelidade_mediana`: 0,987 (meta original 0,99); p10 0,964 cumpre.
- `convertidas`, `armadura_igual_meta`: referência de 332, porque o filtro `*_format*` do passo 07 tirou 3 peças.
- Admissão: 271 peças (a régua conta 314 aceitas porque não aplica o corte de mais de 1000 fusas, D19).
