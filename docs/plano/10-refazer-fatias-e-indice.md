# Passo 10 — Refazer as fatias e o índice: só piano, com nível

**Objetivo:** `dist/` só com as obras do passo 06 e o nível de cada uma no índice.

**Pré-requisitos:** passos 06 e 08; 09 antes de publicar.

## Tarefas

- [ ] `tool/build_shards.py` e `tool/build_index.py` recebem a lista do passo 06.
- [ ] Tirar as obras da revisão de direitos (D14).
- [ ] Colunas novas em `works`:
  ```sql
  level       INTEGER,  -- 1 a 100; NULL = não avaliada
  level_why   TEXT      -- códigos dos recursos que deram o nível ('triplet,leaps')
  ```
  Sem `level_conf`: a confiança não prevê o erro (D16).
  e `CREATE INDEX idx_works_level ON works(level, song)`. São códigos, não
  frases, porque o app traduz (D8).
- [ ] `n_tracks` deixa de ser útil (sempre 1): retirar.
- [ ] `meta`: versão da regra de nível, da escada do zywny e dos pesos, e o
  critério aceito (D16). `dataset_version` novo no manifest.
- [ ] Atualizar os testes e repetir a validação do passo 05.

## Pronto quando

- [ ] Cerca de 18 mil obras, 181 MB de MXL e 75 MB de MIDI (medido pelo censo).
- [ ] `sample_fetch.py` local: 200/200.
- [ ] Relatório de quantas obras há por faixa de nível.
