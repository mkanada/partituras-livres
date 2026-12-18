# Passo 14 — Baixar partituras por `Range`

**Objetivo:** substituir `lib/extractor.dart` (que usa `Process.start('tar')`,
inviável no Android) por download direto dos bytes de cada arquivo.

**Pré-requisitos:** passo 13.

## Tarefas

- [x] `lib/download/fetcher.dart`:
  - URL = base do manifest + `shards[kind][shard]`;
  - `GET` com `Range: bytes=off-(off+len-1)`; exigir resposta `206` e
    tamanho = `len` (um `200` significa que o host ignorou o Range: abortar
    para não baixar a fatia inteira);
  - conferir CRC32 (`getCrc32` do pacote `archive`, já no projeto);
  - gravar primeiro num arquivo temporário e só depois mover para o destino.
- [x] Nomes legíveis: `lib/download/nomes.dart` (`nomeLegivel`, o mesmo
  formato de `Extractor.baseName`/`friendlyName`, que saiu junto com o
  `extractor.dart`).
- [x] `lib/download/queue.dart`:
  - fila com 3–4 downloads em paralelo (padrão: 3);
  - até 3 tentativas com espera crescente; status por item
    (aguardando, baixando, ok, erro);
  - persistir a fila (banco próprio, `downloads.db`) para retomar
    depois de fechar o app;
  - [~] lotes grandes em segundo plano com notificação: não feito neste passo
    (ver Resultado).
- [x] Testes com servidor HTTP falso (servidor HTTP real em localhost): 206 ok,
  200 indevido, CRC errado, queda no meio, nova tentativa.

## Pronto quando

- [x] Baixar 50 obras (MXL + MIDI) termina sem erro e todos os CRC conferem
  (feito contra o release `dados-v1` de verdade; ver Resultado).
- [x] Fechar e reabrir o app no meio de um lote retoma o que faltava (teste
  com servidor falso; no celular, ainda não testado).

## Resultado (2026-12-18)

**Feito:**

- `lib/download/fetcher.dart`: um `Range` por arquivo. Aceita só `206`, com
  `Content-Range` do trecho pedido, tamanho exato e CRC32 conferido. `200` é
  recusado logo, sem ler o corpo. Grava em `.parte` e troca pelo nome final.
- `lib/download/queue.dart`: tabela `fila` (uma linha por arquivo, com URL,
  deslocamento, tamanho, CRC e nome legível). `adicionar` ignora o que já está
  na fila; `iniciar` baixa com 3 em paralelo; erro passageiro tem 3 tentativas
  (espera de 2 s e 4 s); erro definitivo (404, `200` indevido, `Content-Range`
  errado) vai para "erro" na primeira vez. Ao reabrir, o que estava "baixando"
  volta para "aguardando". `pausar` espera os downloads em andamento terminarem.
  `tentarDeNovo` recoloca os erros na fila.
- `lib/download/nomes.dart`: nome legível. Obras sem compositor ou sem música
  não geram mais `-__hash` (o `Extractor` antigo gerava).
- Removidos `lib/extractor.dart` e `test/widget_test.dart` (só testava o
  extractor; os testes de nome foram para `test/nomes_test.dart`).
- Testes novos: 15 (`test/nomes_test.dart`, `test/fetcher_test.dart` com
  servidor HTTP real em `test/support/servidor_falso.dart`, e
  `test/fila_test.dart`). `flutter test`: 72 passam (eram 57). `flutter analyze`
  sem avisos.

**Download real (host, não celular):** 50 obras com MXL e MIDI do release
`dados-v1` (manifest da rede, índice de `dist/index.sqlite`, que é o mesmo da
release): 100 de 100 arquivos ok em 3,8 s com 4 em paralelo, 909 KB no total.
Todos conferem CRC32 (pelo próprio download) e a assinatura: MXL é ZIP (`PK`),
MIDI começa com `MThd`. O `Range` passou pelo redirecionamento do GitHub e
voltou `206`. O teste temporário que fez isso foi apagado; não entrou no commit.

**Desvios e pendências:**

1. **Sem segundo plano.** A fila só anda com o app aberto. Notificação de
   progresso e download em segundo plano (`background_downloader` ou
   WorkManager) não foram avaliados: precisam de teste no celular e de nova
   dependência. Lotes de centenas de obras vão precisar disso; pendente para
   antes do passo 16 ou 17.
2. **Teste de "fechar e reabrir" só com servidor falso.** No celular ainda não
   foi feito.
3. **Destino provisório:** os arquivos ficam na pasta privada do app. Salvar na
   pasta pública (`Download/Partituras PDMX/`) é o passo 15.
4. **Sem tela.** O passo 14 é o motor; não há botão de baixar até o passo 15/16.
