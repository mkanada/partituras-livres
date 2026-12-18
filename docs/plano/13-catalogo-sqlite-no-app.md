# Passo 13 — Catálogo SQLite no app

**Objetivo:** substituir `lib/catalog.dart` (CSV em memória) pelo índice
SQLite baixado (D5).

**Pré-requisitos:** passos 04 e 11 (ou o servidor local do passo 05), 12.

## Tarefas

- [x] `lib/remote/manifest.dart`: baixar `manifest.json` da URL fixa;
  modelo com `datasetVersion`, URL/sha256 do índice, listas de fatias,
  `minAppVersion`. Guardar em cache para funcionar sem internet.
- [x] `lib/catalog/index_store.dart`:
  - se não há índice local, ou `datasetVersion` mudou: baixar
    `index.sqlite.gz` para a pasta de suporte do app
    (`getApplicationSupportDirectory`), com progresso e retomada
    (`Range` a partir do tamanho já baixado);
  - conferir sha256; descompactar com `gzip.decoder` (dart:io) para
    `index.sqlite`; trocar o arquivo antigo de forma atômica (rename);
  - abrir com `sqflite` somente leitura.
- [x] `lib/catalog/catalog.dart` (nova API, mesma ideia da atual):
  - `composers({filter, sortByCount, limit, offset})` — tabela `composers`;
  - `worksOfComposer(name, {filter, limit, offset})` + contagem;
  - `search(query, {limit, offset, onlyDedup})` — `works_fts MATCH`,
    termos com prefixo (`"bach"*`), escapando aspas da entrada do usuário;
  - filtro por faixa de nível (`minLevel`, `maxLevel`) nas três consultas, e
    `worksByLevel`; obra sem nível só aparece sem filtro;
  - ordenações: nome, nível, popularidade (`n_views`), nota (`rating`).
- [x] Remover o código de localizar pasta/CSV (`candidateDirs`, `findCsv`,
  `detectLibDir`) e o parser de CSV.
- [x] Testes (`sqflite_common_ffi` para rodar no PC): índice pequeno de
  teste em `test/fixtures/`, cobrindo busca sem acento, cirílico e paginação.

## Pronto quando

- [x] Primeira abertura baixa o índice com barra de progresso. (Implementado;
  no emulador o download de 1,3 MB levou menos de 1 s, então a barra não foi
  fotografada com valor.)
- [ ] **As seguintes abrem em < 1 s sem internet: não atendido.** No emulador
  (API 29, 2 vCPUs), 1,1 a 1,4 s; ver Resultado.
- [x] Busca por "dvorak" funciona no celular, sem internet (2 resultados).
- [~] Título em cirílico: não testado no celular. O índice de piano não tem
  nenhum título em cirílico (conferido: 0 linhas). A regra está coberta por
  teste com um índice de teste (`test/fixtures/indice_teste.sqlite`).

## Resultado (2026-12-18)

**Feito:** `lib/remote/manifest.dart` (manifest da rede, com cópia guardada),
`lib/catalog/index_store.dart` (download com retomada por `Range`, sha256 do `.gz`,
descompactação e troca atômica), `lib/catalog/catalog.dart` (API do plano),
`lib/catalog/abrir_catalogo.dart` (ligação com a tela). Saíram `catalog.dart`
(CSV), `candidateDirs`, `findCsv`, `detectLibDir` e o parser de CSV, e as
pastas "Procurar" da tela. Testes: 44 passam (`flutter test`).

**Desvios do plano (decisões):**

1. **Sem FTS5 no app.** No emulator Android 10 (API 29), o SQLite não tem o
   módulo FTS5: `DatabaseException(no such module: fts5)`. A busca roda em
   memória sobre as 5.623 obras de piano, com a mesma regra (cada termo casa o
   início de uma palavra, sem acento e sem diferença de caixa, em qualquer
   alfabeto). O `works_fts` continua no índice, sem uso pelo app; pode sair na
   próxima geração de dados.
2. **Abertura sem esperar a rede.** Se há índice instalado e a cópia do
   manifest confere, abre na hora. A checagem de versão nova roda em segundo
   plano; se houver versão nova, baixa, instala e troca o catálogo.
3. **Leitura sob demanda.** Abrir lê só o `meta` e a tabela `composers`.
   Obras de um compositor vêm do índice `composer`. Busca global e faixa de
   nível leem todas as obras, uma vez, na primeira vez que são usadas.
4. **`shared_preferences` saiu** (guardava só a pasta da biblioteca).
5. **Tela:** os botões de extração e a seleção saíram (download é o passo 14;
   salvar e compartilhar, o 15). A tela ganhou um diálogo de detalhes e o nível
   na lista. A tela mobile é o passo 16.

**Não atendido: abertura em < 1 s sem internet.** Medido no emulator (release,
offline, com o cronômetro temporário, depois removido):

- `File.exists` do cache do manifest: ~1 s, no primeiro acesso a arquivo
  depois que o app inicia. A leitura do cache em si: ~10 ms.
- Abrir o banco e o `meta`: ~0,1 s.
- Lista de compositores (2.911 linhas da tabela `composers`, mais o grupo
  desconhecido, contado por SQL): ~0,2 a 0,5 s.
- Total: 1,1 a 1,4 s. Com a leitura de todas as obras, o total era de 2 s.

Não sei quanto disso é do emulator (2 vCPUs, sem GPU). Falta medir num celular
de verdade. Se ainda passar de 1 s, o próximo corte é a lista de compositores
(pré-calcular o `n` ou paginar).

**Dados:** o índice de piano tem 12 compositores (16 obras) e 18 obras com texto
em mojibake (ex.: "Anton DvoÅák", "Å½iga Mirai"). "Dvořák" escrito direito não
acha o autor de "DvoÅák". Vem dos dados (passos 02 a 04), não deste passo; corrigir
numa próxima geração do índice.

**Verificado:** `flutter analyze` sem erros (os 4 avisos de `extractor.dart`
já existiam); `flutter test` com 44 testes; APK release instalado no emulator,
com busca "dvorak" offline (2 resultados) e lista por compositor. Índice real
(`dist/index.sqlite`, o mesmo da release `dados-v1`) conferido: 5.623 obras, 2.912
compositores (2.911 + o grupo "desconhecido"), e a release baixada pelo app
bate no sha256 do manifest.

