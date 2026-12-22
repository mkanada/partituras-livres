# 09 - Fatias e índice com a fonte piano-midi.de

## Objetivo

`build_shards.py` e `build_index.py` aceitam `--pianomidi dist/` e gravam as peças
com `source = piano-midi.de`, licença `cc-by-sa-3.0-de` e a atribuição, sem alterar
as linhas de PDMX e de Mutopia.

## Antes de começar

- Passo 08 pronto. `just testes-tool` passa (179+).
- O fluxo do Mutopia como modelo: `ler_obras_mutopia` em `tool/build_index.py:354`,
  `--mutopia` em `tool/build_shards.py:285-340`.

## Arquivos

- `tool/build_shards.py` (alterar): `--pianomidi` (pasta), lê `pianomidi.csv` e os arquivos
  em `pianomidi/mxl/` e `pianomidi/mid/`.
- `tool/build_index.py` (alterar): `--pianomidi`, constante da fonte e regex de licença
  (`cc-by-sa-3.0-de`, linhas 53-73 e 235-270), leitura de `pianomidi.csv` e do niveis.
- `tool/test_build_index.py` e `tool/test_build_shards.py` (alterar): casos novos.

## O que fazer

1. `build_shards`: com `--pianomidi`, acrescente as obras `pm-*` às fatias (mesmo ZIP
   "store", mesma tabela `entries.csv`, mesmos CRCs). Sem a opção, a saída é
   **idêntica** à de hoje (byte a byte, para as mesmas entradas).
2. `build_index`: com `--pianomidi`, uma linha em `works` por obra aceita:
   `source='piano-midi.de'`, `license='cc-by-sa-3.0-de'`, `source_url`,
   `attribution` (texto da coluna `atribuicao`), nível e medidas do JSONL.
   `meta.credit` ganha o crédito do piano-midi.de (continue legível para PDMX/Mutopia).
   Regra de duplicata (dedup) com as outras fontes: **não** deduplicar por título
   (as obras iguais com o PDMX são mantidas; o app mostra a fonte).
3. Testes: um CSV de 3 obras e o MXL/MID de cada, gerando fatias e índice no `tmp_path`;
   confere `source`, `license`, `attribution`, os CRCs e que sem `--pianomidi` o
   resultado é igual ao anterior.

## Armadilhas

- `schema_version` **não muda**: nenhuma coluna nova.
- O regex da licença `_CC_MUTOPIA` (linha 73) só aceita "Creative Commons Attribution-ShareAlike 3.0": o código `cc-by-sa-3.0-de` vem direto do CSV, não do regex.
- O app lê os dados por `manifest.json`: este passo não o altera.

## Critérios

| # | Comando | Resultado esperado | Hoje |
|---|---|---|---|
| 1 | `just testes-tool` | passa, ≥ 6 testes novos | falha (testes novos) |
| 2 | `python3 tool/build_index.py --help \| grep -c pianomidi` | `2` (a opção aparece na linha de uso e na lista) | falha |
| 3 | `python3 tool/build_shards.py --help \| grep -c pianomidi` | `2` (a opção aparece na linha de uso e na lista) | falha |
| 4 | `~/.venvs/partituras-tool/bin/python -m pytest tool/test_build_index.py -k "mutopia or pdmx" -q` | passam (nada quebrou) | passa |

## Efeito na régua

- Nenhum campo muda.
- Não pode piorar: nada.
