# Passo 13 — Catálogo SQLite no app

**Objetivo:** substituir `lib/catalog.dart` (CSV em memória) pelo índice
SQLite baixado (D5).

**Pré-requisitos:** passos 04 e 11 (ou o servidor local do passo 05), 12.

## Tarefas

- [ ] `lib/remote/manifest.dart`: baixar `manifest.json` da URL fixa;
  modelo com `datasetVersion`, URL/sha256 do índice, listas de fatias,
  `minAppVersion`. Guardar em cache para funcionar sem internet.
- [ ] `lib/catalog/index_store.dart`:
  - se não há índice local, ou `datasetVersion` mudou: baixar
    `index.sqlite.gz` para a pasta de suporte do app
    (`getApplicationSupportDirectory`), com progresso e retomada
    (`Range` a partir do tamanho já baixado);
  - conferir sha256; descompactar com `gzip.decoder` (dart:io) para
    `index.sqlite`; trocar o arquivo antigo de forma atômica (rename);
  - abrir com `sqflite` somente leitura.
- [ ] `lib/catalog/catalog.dart` (nova API, mesma ideia da atual):
  - `composers({filter, sortByCount, limit, offset})` — tabela `composers`;
  - `worksOfComposer(name, {filter, limit, offset})` + contagem;
  - `search(query, {limit, offset, onlyDedup})` — `works_fts MATCH`,
    termos com prefixo (`"bach"*`), escapando aspas da entrada do usuário;
  - filtro por faixa de nível (`minLevel`, `maxLevel`) nas três consultas, e
    `worksByLevel`; obra sem nível só aparece sem filtro;
  - ordenações: nome, nível, popularidade (`n_views`), nota (`rating`).
- [ ] Remover o código de localizar pasta/CSV (`candidateDirs`, `findCsv`,
  `detectLibDir`) e o parser de CSV.
- [ ] Testes (`sqflite_common_ffi` para rodar no PC): índice pequeno de
  teste em `test/fixtures/`, cobrindo busca sem acento, cirílico e paginação.

## Pronto quando

- Primeira abertura baixa o índice com barra de progresso; as seguintes
  abrem em < 1 s sem internet.
- Busca por "dvorak" e por um título em cirílico funcionam no celular.
