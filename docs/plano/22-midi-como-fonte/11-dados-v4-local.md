# 11 - Dados v4 locais

## Objetivo

Montar em `dist/dados-v4/` as fatias e o índice com PDMX + Mutopia + piano-midi.de e
conferir tudo, **sem publicar**.

## Antes de começar

- Passos 08, 09 e 10 prontos.
- As entradas atuais: `dist/piano.csv`, `dist/niveis-todos.jsonl` (PDMX + Mutopia),
  `dist/mutopia*`, `dist/pianomidi*`.

## Arquivos

- `tool/pianomidi.py` (alterar): subcomando `conferir`, que verifica o `dados-v4/`.
- `docs/plano/22-midi-como-fonte/estado.md` (alterar): números finais.

## O que fazer

1. Concatenar `niveis` (PDMX, Mutopia, piano-midi.de) em `dist/niveis-v4.jsonl`.
2. Rodar `build_shards.py` e `build_index.py` com `--pianomidi dist/` e `--out dist/dados-v4`
   (as mesmas opções do passo 11 do plano 10 + `--mutopia dist/`).
3. `pianomidi.py conferir --out dist/dados-v4`: abre o `index.sqlite`; confere:
   contagem por fonte e licença; todas as obras `pm-*` têm entradas no `entries.csv`;
   CRC de 5 obras `pm-*` sorteadas bate com o MXL e o MID da fatia (leitura por Range,
   `tool/sample_fetch.py` como modelo); o `index.sqlite` com `PRAGMA integrity_check` = `ok`;
   as contagens de PDMX e Mutopia **iguais** às do `dist/index.sqlite` atual.
4. Registrar em `estado.md`: peças aceitas, nível (faixas), tamanho das fatias e do índice.

## Armadilhas

- Não escreva no `dist/manifest.json` nem no `manifest.json` da raiz: eles seguem
  apontando para `dados-v3`.
- Se o tamanho do índice passar de 45 MiB comprimido, avise no `estado.md`.

## Critérios

| # | Comando | Resultado esperado | Hoje |
|---|---|---|---|
| 1 | `ls dist/dados-v4` | `index.sqlite`, `index.sqlite.gz`, `entries.csv`, fatias `mxl-*.zip` e `mid-*.zip` | falha |
| 2 | `dist/piloto-midi/venv/bin/python tool/pianomidi.py conferir --out dist/dados-v4` | termina com `OK`; imprime contagem por fonte | falha |
| 3 | `sqlite3 dist/dados-v4/index.sqlite "select source,count(*) from works group by 1"` | PDMX e Mutopia iguais às de `dist/index.sqlite`; piano-midi.de = aceitas | falha |
| 4 | `just tudo` | passa | falha |

## Efeito na régua

- Nenhum campo muda.
- Não pode piorar: nada.
