# Passo 14 — Baixar partituras por `Range`

**Objetivo:** substituir `lib/extractor.dart` (que usa `Process.start('tar')`,
inviável no Android) por download direto dos bytes de cada arquivo.

**Pré-requisitos:** passo 13.

## Tarefas

- [ ] `lib/download/fetcher.dart`:
  - URL = base do manifest + `shards[kind][shard]`;
  - `GET` com `Range: bytes=off-(off+len-1)`; exigir resposta `206` e
    tamanho = `len` (um `200` significa que o host ignorou o Range: abortar
    para não baixar a fatia inteira);
  - conferir CRC32 (implementar em Dart ou usar `package:archive`);
  - gravar primeiro num arquivo temporário e só depois mover para o destino.
- [ ] Nomes legíveis: reaproveitar `Extractor.baseName` /
  `friendlyName` do código atual (`Compositor - Música__QmXXXXXX.mxl`).
- [ ] `lib/download/queue.dart`:
  - fila com 3–4 downloads em paralelo;
  - até 3 tentativas com espera crescente; status por item
    (aguardando, baixando, ok, erro);
  - persistir a fila (ex.: tabela própria em SQLite local) para retomar
    depois de fechar o app;
  - lotes grandes (centenas de obras): continuar em segundo plano com
    notificação de progresso (avaliar `background_downloader` ou WorkManager).
- [ ] Testes com servidor HTTP falso: 206 ok, 200 indevido, CRC errado,
  queda no meio, nova tentativa.

## Pronto quando

- Baixar 50 obras (MXL + MIDI) termina sem erro e todos os CRC conferem.
- Fechar e reabrir o app no meio de um lote retoma o que faltava.
