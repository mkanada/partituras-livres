# Passo 15 — Salvar, abrir e compartilhar

**Objetivo:** os arquivos baixados ficam onde o usuário encontra, e abrem
em outros apps.

**Pré-requisitos:** passo 14.

## Tarefas

- [ ] Salvar em `Download/Partituras PDMX/` (ou `Music/`):
  - Android 10+: MediaStore (sem permissão de armazenamento);
  - Android ≤ 9: caminho público com `WRITE_EXTERNAL_STORAGE` (passo 12).
  - Não usar `File()` em pasta escolhida pelo usuário: no Android 11+ o
    acesso direto a pastas externas é bloqueado.
- [ ] Tipos MIME: `.mxl` → `application/vnd.recordare.musicxml`,
  `.mid` → `audio/midi`.
- [ ] Tela/aba "Baixados": lista dos arquivos salvos, com:
  - **Abrir com…** (`open_filex`) — ex.: MuseScore, outros editores;
  - **Compartilhar** (`share_plus`) — um ou vários de uma vez;
  - apagar.
- [ ] Evitar duplicatas: se a obra já foi baixada, marcar na lista e não
  baixar de novo (a menos que o usuário peça).

## Pronto quando

- O arquivo aparece no app "Arquivos" do celular na pasta certa.
- "Abrir com" oferece o MuseScore para o `.mxl` (se instalado) e um
  player para o `.mid`.
- Testado em Android 9 ou menor (emulador) e em Android 13+.
