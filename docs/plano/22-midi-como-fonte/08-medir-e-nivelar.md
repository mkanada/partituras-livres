# 08 - Medir e nivelar as aceitas

## Objetivo

Cada peça aceita ganha as medidas e o nível de 1 a 100 (D12, D13), pelas mesmas
ferramentas do PDMX e do Mutopia.

## Antes de começar

- Passo 07 pronto: `dist/pianomidi.csv` e `dist/pianomidi/mxl/*.mxl`.

## Arquivos

- `tool/pianomidi.py` (alterar): subcomando `xml`, que descompacta os MXL em `dist/pianomidi/musicxml/<id>.musicxml`.
- `tool/test_pianomidi.py` (alterar).

## O que fazer

1. `pianomidi.py xml --out dist/pianomidi`: descompacta cada `.mxl` aceito para
   `dist/pianomidi/musicxml/<id>.musicxml` (mesmo formato de `tool/extrai_xml.py`).
2. Rodar as ferramentas Dart **como estão**, só trocando os caminhos:
   `cd tool/medir && dart run bin/medir_piano.dart --csv ../../dist/pianomidi.csv --xml ../../dist/pianomidi/musicxml --out ../../dist/pianomidi-medidas.jsonl`
   e `cd tool/nivelar && dart run bin/nivelar.dart --medidas ../../dist/pianomidi-medidas.jsonl --saida ../../dist/pianomidi-niveis.jsonl`.
   (o `medir_piano.dart` lê a primeira coluna do CSV como o `hash`: o `id` do `pianomidi.csv` precisa ser a primeira.)
3. Conferir: toda peça aceita tem linha ok; as com erro de medida saem de `pianomidi.csv`
   e o motivo vai em `_resultado.csv` (`erro-medida`).

## Armadilhas

- `export PATH=$PATH:/home/mauricio/development_tools/flutter/bin` para achar o `dart`.
- Sem `--limite` a medição leva ~2 min por 150 peças; deixe terminar.
- Não altere o código Dart.

## Critérios

| # | Comando | Resultado esperado | Hoje |
|---|---|---|---|
| 1 | `cd tool && ../dist/piloto-midi/venv/bin/python -m unittest test_pianomidi -v` | passam | falha |
| 2 | `wc -l dist/pianomidi-niveis.jsonl dist/pianomidi.csv` | linhas = aceitas (+ cabeçalho no CSV) | falha |
| 3 | `grep -c '"ok":true' dist/pianomidi-niveis.jsonl` | = número de aceitas | falha |
| 4 | `just testes-dart-tool` | 9 + 34 passam | passa |

## Efeito na régua

- Nenhum campo muda. Anote no relatório a distribuição dos níveis (faixas de 20).
- Não pode piorar: nada.
