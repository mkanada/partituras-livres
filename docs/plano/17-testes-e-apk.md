# Passo 17 — Testes e APK

**Objetivo:** garantir que funciona fora da máquina de desenvolvimento.

**Pré-requisitos:** passos 12 a 16 (e 16b, se o visualizador entrar).

## Tarefas

- [ ] `flutter analyze` sem avisos; `flutter test` passando
  (atualizar/remover `test/widget_test.dart` antigo).
- [ ] Teste manual em pelo menos 2 aparelhos/emuladores (Android antigo e recente):
  - primeira abertura sem internet → mensagem clara;
  - internet caindo no meio do download do índice e de um lote;
  - modo avião depois de baixado → catálogo continua navegável;
  - lote de 100 obras.
- [ ] Medir: tempo da primeira abertura, uso de memória, tamanho do APK
  (com o 16b: `.so` do Verovio e do motor de áudio por ABI, fontes e SoundFont).
- [ ] `flutter build apk --release --split-per-abi` para testes no celular
  e `flutter build appbundle --release` para a Play Store (passo 18).
- [ ] Mandar o APK para o celular pelo Hermes (comando e destino no
  `~/.claude/CLAUDE.md` global; não copiar o destino para este repositório).
  Atualizações só instalam por cima se a assinatura for a mesma (passo 12).

## Pronto quando

- Checklist manual completo nos 2 aparelhos.
- APK release instalado e usado no celular do Maurício.
