# Passo 15 — Salvar, abrir e compartilhar

**Objetivo:** os arquivos baixados ficam onde o usuário encontra, e abrem
em outros apps.

**Pré-requisitos:** passo 14.

## Tarefas

- [x] Salvar em `Download/Partituras PDMX/` (ou `Music/`):
  - [x] Android 10+: MediaStore (sem permissão de armazenamento);
  - [~] Android ≤ 9: caminho público com `WRITE_EXTERNAL_STORAGE` (passo 12),
    com pedido de permissão em tempo de execução. Código feito; **não testado**
    (não há imagem de emulador ≤ 28 neste micro).
  - [x] Não usar `File()` em pasta escolhida pelo usuário: o app grava uma
    cópia privada e a copia para Download pelo canal nativo.
- [x] Tipos MIME: `.mxl` → `application/vnd.recordare.musicxml`,
  `.mid` → `audio/midi` (usados em "Abrir com", "Compartilhar" e na
  gravação). Ver Resultado: o MediaStore guarda o `.mxl` como
  `application/octet-stream`.
- [x] Tela/aba "Baixados": lista dos arquivos, com:
  - [x] **Abrir com…** (`open_filex`) — ex.: MuseScore, outros editores;
  - [x] **Compartilhar** (`share_plus`) — um ou vários de uma vez;
  - [x] apagar (tira a cópia do app e a de Download).
- [x] Evitar duplicatas: se a obra já foi baixada, marcar na lista e não
  baixar de novo (a menos que o usuário peça).

## Pronto quando

- [~] O arquivo aparece no app "Arquivos" do celular na pasta certa. Conferido
  pelo MediaStore no Android 10 e 16 (`Download/Partituras PDMX/`); o app
  "Arquivos" em si não foi aberto.
- [~] "Abrir com" oferece o MuseScore para o `.mxl` (se instalado) e um
  player para o `.mid`. Sem MuseScore no emulador: a intent sai com o MIME
  certo e o app avisa "Nenhum app instalado abre este arquivo". Falta testar
  com o MuseScore e com um player de MIDI instalados.
- [~] Testado em Android 9 ou menor (emulador) e em Android 13+. Android 13+
  (16, API 36): feito. Android 10 (API 29): feito. Android 9: pendente.

## Resultado (2026-12-18)

**Feito:**

- `lib/download/destino_publico.dart`: interface `DestinoPublico` (salvar,
  apagar), implementação `CanalDestinoPublico` pelo canal
  `io.github.mkanada.partituraslivres/downloads`, e `mimeDoTipo`.
- `android/.../MainActivity.kt`: no Android 10+, MediaStore
  (`Download/Partituras PDMX/`, troca cópia anterior com o mesmo nome). No
  Android 9 e antes, pasta pública com `WRITE_EXTERNAL_STORAGE` pedido em
  tempo de execução e `MediaScannerConnection`. Cópia em thread de fundo.
- `lib/download/queue.dart` (banco na versão 2, coluna `destino`): cada
  arquivo pronto é copiado para Download logo depois de baixar. Se a cópia
  falhar, a linha vai para erro e a próxima rodada baixa de novo.
  `remover(id)` apaga as duas cópias (se a de Download não puder ser apagada,
  nada é tirado da fila). `obrasBaixadas(ids)` alimenta as marcas.
- `lib/baixados/tela_baixados.dart`: a tela. Seleção com caixas, compartilhar
  os selecionados pelo ícone da barra, menu por item (Abrir com…,
  Compartilhar, Apagar com confirmação) e "Tentar de novo" para os erros.
- `lib/main.dart`: botão "Baixar" na ficha da obra (MXL e MIDI), "Já baixada"
  na ficha, marca "baixada" na lista e ícone "Baixados" na barra. Isso foi
  necessário para o passo ter como baixar algo; o passo 16 refaz a tela.
- `lib/download/abrir_fila.dart`: abre a fila (banco e cópias privadas em
  `Application Support`) e pega o manifest da cópia local.
- Testes: 78 passam (eram 72). Novos em `test/fila_test.dart`: cópia em
  Download com MIME, falha na cópia vira erro e `tentarDeNovo` recupera,
  `remover` tira as duas cópias, falha ao apagar não tira da fila,
  `obrasBaixadas`, `mimeDoTipo`. `flutter analyze` sem avisos.
  `flutter build apk --debug` compila.

**Testado no emulador (sem celular):**

- Android 10 (API 29) e Android 16 (API 36), com a mesma obra (`11 - G. B.
  Pescetti - Sonata per Cembalo VI.`): baixar pela ficha, MXL e MIDI em
  `Download/Partituras PDMX/` (conferido pelo MediaStore), marca "baixada" na
  lista, "Já baixada" na ficha.
- Android 10: tela Baixados (seleção, folha de compartilhar com os 2 arquivos),
  "Abrir com…" (aviso de nenhum app), "Apagar" (MIDI saiu de Download e do app).

**Desvios e pendências:**

1. **Android 9 não testado.** Não há imagem de sistema ≤ 28 instalada. O
   caminho com permissão em tempo de execução precisa de teste nesse aparelho.
2. **MIME do `.mxl` no MediaStore.** A linha no MediaStore sai como
   `application/octet-stream` (o MediaStore não mantém o MIME que passamos
   para esta extensão). "Abrir com" e "Compartilhar" passam o MIME certo, então
   o efeito é só em apps que lêem o MIME da linha.
3. **Sem MuseScore no emulador.** "Abrir com" só foi testado até o aviso de
   nenhum app.
4. **Sem celular.** Nada disto foi testado num aparelho de verdade.
5. **Sem segundo plano** (pendência do passo 14): a fila só anda com o app
   aberto.
6. **Texto vermelho sublinhado na ficha da obra.** Já existia antes deste
   passo: o `_kv` do `main.dart` usa um contexto fora do diálogo, sem o estilo
   de texto do Material. Fica para o passo 16.

