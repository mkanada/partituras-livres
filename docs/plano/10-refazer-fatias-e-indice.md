# Passo 10 — Refazer as fatias e o índice: só piano, com nível

**Objetivo:** `dist/` só com as obras do passo 06 e o nível de cada uma no índice.

**Pré-requisitos:** passos 06 e 08; 09 antes de publicar.

## Tarefas

- [x] `tool/build_shards.py` e `tool/build_index.py` recebem a lista do passo 06
  (`--lista dist/piano.csv`).
- [x] ~~Tirar as obras da revisão de direitos (D14).~~ D14 decidida: nada sai.
  A triagem (`tool/direitos.py`) fica para um pedido de remoção.
- [x] Colunas novas em `works`:
  ```sql
  level       INTEGER,  -- 1 a 100; NULL = não avaliada
  level_why   TEXT      -- códigos dos recursos que deram o nível ('triplet,leaps')
  ```
  Sem `level_conf`: a confiança não prevê o erro (D16). Os códigos saem do
  `nivelar` (`codigos`): o nome do recurso (`triplet`), `key:N`, `meter:6/8`,
  `figure:<tiques>`, `span:N`, `chord:N`, `load:<componente>` (`speed`,
  `leaps`, `accidentals`…) ou `none`.
  e `CREATE INDEX idx_works_level ON works(level, song)`. São códigos, não
  frases, porque o app traduz (D8).
- [x] `n_tracks` deixa de ser útil (sempre 1): retirar.
- [x] `meta`: versão da regra de nível, da escada do zywny e dos pesos, e o
  critério aceito (D16). `dataset_version` novo no manifest
  (`pdmx-v9-piano-1`; `schema_version` 2).
- [x] Atualizar os testes e repetir a validação do passo 05.

## Pronto quando

- [x] ~~Cerca de 18 mil obras, 181 MB de MXL e 75 MB de MIDI (medido pelo
  censo).~~ O censo é de antes de tirar os hinos (D15) e de o detector de
  escrita de piano: **5.623 obras, 68,0 MiB de MXL e 33,5 MiB de MIDI**.
- [x] `sample_fetch.py` local: 200/200 (sementes 1 e 2).
- [x] Relatório de quantas obras há por faixa de nível (abaixo).

## Resultado (2026-12-18)

Comandos (fatias em 41 s, índice em segundos):

```
python3 tool/build_shards.py --src ~/dados/pdmx --out dist/ --shard-mb 200 \
    --lista dist/piano.csv
python3 tool/build_index.py --src ~/dados/pdmx --out dist/ \
    --lista dist/piano.csv --niveis dist/niveis.jsonl \
    --escada dist/nivelar/escada.json
```

- 5.623 obras, todas com MXL e MIDI; 2.911 compositores distintos.
- `mxl-000.zip` 68,0 MiB e `mid-000.zip` 33,5 MiB (uma fatia de cada);
  `entries.csv` com 11.246 entradas. `index.sqlite` 2,3 MiB, `.gz` 1,3 MiB.
- Nível em 5.470 obras; 153 com `level` NULL (o medidor do passo 07 não as leu).
- `meta`: `dataset_version` `pdmx-v9-piano-1`, `schema_version` 2,
  `level_version` "escada 7b79c68 · regra 1", `level_rule`, `level_ladder`,
  `level_params` (pesos, salto, percentil, limites), `level_criterion` (D16),
  `works_level`.
- Validação do passo 05: servidor local com `Range` (`npx http-server`),
  `sample_fetch.py --n 200`, sementes 1 e 2: 200/200 MXL e MIDI.
- Testes: `pytest tool/` 100 passam (venv fora do projeto, como no passo 05).

**Obras por faixa de nível:**

| Níveis | Obras |
|---|---|
| 1–10 | 78 |
| 11–20 | 220 |
| 21–30 | 1.251 |
| 31–40 | 306 |
| 41–50 | 1.144 |
| 51–60 | 1.416 |
| 61–70 | 294 |
| 71–80 | 23 |
| 81–90 | 245 |
| 91–100 | 493 |
| sem nível | 153 |

Há buracos (71–80 tem 23 obras): a carga não separa acima do 60 e a escada não
tem recurso medível entre o 79 e o 89 (passos 08 e 09). Pelo D16, não é preciso
ter obra em todo nível.

**Atenção:** as fatias antigas (todos os instrumentos) foram apagadas de
`dist/`. Se preciso, refazer com o comando do passo 03 (58 s).
