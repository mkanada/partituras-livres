# Passo 05 — Validar localmente o download por posição

**Objetivo:** provar o modelo antes de subir 2 GB: um servidor HTTP local
com suporte a `Range`, e um cliente que baixa amostras como o app fará.

**Pré-requisitos:** passos 03 e 04.

## Tarefas

- [x] Servir `dist/` com um servidor que aceite `Range`. O
  `python -m http.server` **não** aceita; usar, por exemplo, `npx http-server`
  ou `caddy file-server`. Conferir com
  `curl -sI -r 0-99 http://localhost:8080/mxl-000.zip` → `206 Partial Content`.
- [x] `tool/sample_fetch.py --base http://localhost:8080 --n 200`:
  - ler `index.sqlite`, sortear 200 obras;
  - para cada uma, `GET` com `Range: bytes=off-(off+len-1)`;
  - conferir tamanho e CRC32;
  - conferir conteúdo: MXL começa com `PK\x03\x04` e contém
    `META-INF/container.xml`; MIDI começa com `MThd`.
- [ ] ~~Abrir 3 MXL baixados no MuseScore (desktop) para checagem visual.~~
  **Não se aplica (decisão do Maurício, 2026-12-18):** a checagem visual foi
  feita de outro jeito, pelo próprio app (ver e ouvir as partituras baixadas).

## Pronto quando

- [x] 200/200 amostras com CRC correto.
- [x] MIDI toca. ~~MXL abre no MuseScore~~ (não se aplica, ver acima; o MXL
  foi visto e ouvido no app, passo 16b).

## Resultado (2026-12-16)

- Servidor: `npx --yes http-server dist -p 8080 -a 127.0.0.1 -c-1`
  (http-server 14.1.1). `curl -sI -r 0-99 …/mxl-000.zip` → `206 Partial
  Content`, `Content-Range: bytes 0-99/209621947`.
- `tool/sample_fetch.py --base http://127.0.0.1:8080 --n 200` (semente 1):
  200 obras sorteadas, 200/200 MXL e 200/200 MIDI, com status 206,
  `Content-Range` correto, tamanho e CRC32 batendo com o índice. Semente 2:
  também 200/200.
- Controle negativo: servidor `python -m http.server` (sem `Range`) dá 0/5 e
  código de saída 1. O checador acusa o status 200 em vez de aceitar o arquivo
  inteiro.
- Conteúdo: os 200 MXL são ZIPs válidos com `META-INF/container.xml` apontando
  para um XML `score-partwise`/`score-timewise`. Os 200 MIDI começam com `MThd`,
  e o número de trilhas `MTrk` bate com o cabeçalho.
- `tool/test_sample_fetch.py`: 10 testes. `pytest tool/`: 41 passam (pytest
  não estava instalado no sistema; usado um venv fora do projeto).
- Pendente: abrir no MuseScore os 3 MXL e tocar os 3 MIDI de
  `/home/mauricio/.hermes/cache/scratch/claude-1000/s/667471961988/scratchpad/abrir-no-musescore/`
  (nomes: "If Im Being Honest", "The Brussels Waltz", "The Third Buffs March").
