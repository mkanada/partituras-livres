# Passo 05 — Validar localmente o download por posição

**Objetivo:** provar o modelo antes de subir 2 GB: um servidor HTTP local
com suporte a `Range`, e um cliente que baixa amostras como o app fará.

**Pré-requisitos:** passos 03 e 04.

## Tarefas

- [ ] Servir `dist/` com um servidor que aceite `Range`. O
  `python -m http.server` **não** aceita; usar, por exemplo, `npx http-server`
  ou `caddy file-server`. Conferir com
  `curl -sI -r 0-99 http://localhost:8080/mxl-000.zip` → `206 Partial Content`.
- [ ] `tool/sample_fetch.py --base http://localhost:8080 --n 200`:
  - ler `index.sqlite`, sortear 200 obras;
  - para cada uma, `GET` com `Range: bytes=off-(off+len-1)`;
  - conferir tamanho e CRC32;
  - conferir conteúdo: MXL começa com `PK\x03\x04` e contém
    `META-INF/container.xml`; MIDI começa com `MThd`.
- [ ] Abrir 3 MXL baixados no MuseScore (desktop) para checagem visual.

## Pronto quando

- 200/200 amostras com CRC correto.
- MXL abre no MuseScore e MIDI toca.
