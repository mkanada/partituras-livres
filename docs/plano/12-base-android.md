# Passo 12 — Base do app Android

**Objetivo:** deixar o projeto Flutter pronto para um app público.

**Pré-requisitos:** passo 01. Nome e pacote decididos em D6.

## Tarefas

- [x] **Identidade** (D6):
  - `applicationId` e `namespace` = `io.github.mkanada.partituraslivres`
    em `app/android/app/build.gradle.kts` (hoje `com.example.musescore_browser`);
  - mover `MainActivity.kt` para o pacote novo;
  - `android:label` = "Partituras Livres" no `AndroidManifest.xml`;
  - `name`/`description` no `pubspec.yaml`;
  - ícone (`flutter_launcher_icons`).
- [x] **Permissões** em `app/android/app/src/main/AndroidManifest.xml`:
  - `android.permission.INTERNET` (hoje só existe nos manifestos debug/profile);
  - `POST_NOTIFICATIONS` (Android 13+) se o passo 14 usar notificação de progresso; **não adicionada:** o passo 14 decide, e entra lá se precisar;
  - `WRITE_EXTERNAL_STORAGE` com `maxSdkVersion="28"`, só para Android ≤ 9 (passo 15).
- [x] **Assinatura de release:**
  - gerar keystore com `keytool` **fora do repositório** e com backup
    (perder a chave impede atualizar o app por cima). **Backup: pendente,
    a fazer pelo Maurício** (ver Resultado);
  - `app/android/key.properties` (no `.gitignore`) e `signingConfigs.release`
    no Gradle, no lugar da chave de debug.
- [x] **Dependências** (conferir versões atuais no pub.dev):
  - `sqflite` — abrir o índice;
  - `http` — `manifest.json`, índice e `Range`;
  - `crypto` — sha256 do índice;
  - `share_plus`, `open_filex` — compartilhar/abrir (passo 15);
  - `media_store_plus` (ou equivalente) — salvar em Downloads (passo 15); **não adicionado:** o pacote mira compileSdk 33 e o build falha com as bibliotecas androidx atuais. O passo 15 escolhe entre outro pacote e um canal nativo para MediaStore;
  - `flutter_localizations` + `intl` — pt e en (D8);
  - remover `file_picker` (sem modo offline, D10).
- [x] Definir `minSdk` (sugestão: 24 / Android 7) e o `targetSdk` exigido
  pela Play Store na data da publicação.

## Pronto quando

- `flutter build apk --release` gera APK assinado com a chave nova.
- O app abre no celular com o nome novo.

## Resultado (2026-12-18)

- **Nome mantido:** "Partituras Livres" e `io.github.mkanada.partituraslivres`,
  como nas decisões vigentes (CLAUDE.md). Continua em aberto a troca para
  "Partituras de Piano Livres"; o identificador não muda até a publicação.
- **Identidade:** `namespace` e `applicationId` novos; `MainActivity.kt` movido
  para `io/github/mkanada/partituraslivres/`; `android:label` e título da barra
  = "Partituras Livres"; `pubspec.yaml` com `name: partituras_livres` (o pacote
  Dart mudou, e o teste usa o nome novo) e descrição.
- **Ícone:** partitura aberta, escolhida em 2026-12-22 (antes era um teclado de
  piano provisório). A arte é `app/assets/icon/icon.svg`; `tool/gerar_icone.py` gera
  o `icon.png` e os `mipmap-*`, com o ícone adaptável e o monocromático. O `flutter_launcher_icons`
  0.9.3 não funcionou com o `build.gradle.kts` e foi removido. Trocar a arte é
  editar o SVG e rodar o script de novo.
- **Permissões:** `INTERNET` e `WRITE_EXTERNAL_STORAGE` (`maxSdkVersion="28"`).
  O `open_filex` trazia `READ_MEDIA_IMAGES/VIDEO/AUDIO`, que o app não usa; o
  manifesto remove essas com `tools:node="remove"`.
- **Assinatura:** keystore `~/.config/partituras-livres/upload-keystore.jks`
  (fora do repositório, `chmod 600`), alias `partituras-livres`, RSA 2048, 10.000
  dias. Senhas em `app/android/key.properties`, que está no `.gitignore`.
  `build.gradle.kts` usa a chave nova; sem `key.properties`, cai na de debug (só
  para quem clona). O APK release confere com `apksigner verify`.
  **Pendente (Maurício):** copiar a keystore e o `key.properties` para um lugar
  seguro fora do computador. Sem eles, não há como atualizar o app depois de
  publicado.
- **Dependências:** adicionadas `sqflite`, `http`, `crypto`, `share_plus`,
  `open_filex`, `intl`, `flutter_localizations`; removida `file_picker` (D10).
  O `main.dart` perdeu a escolha de pasta (`_pickLibDir` e `_pickOutDir` só
  mostram um aviso; o catálogo chega nos passos 13 e 15).
- **SDK:** `minSdk = 24`; `targetSdk` e `compileSdk` = `flutter.targetSdkVersion`
  e `compileSdkVersion` do Flutter 3.47 (36).
- **Verificação:** `flutter analyze` sem erros (7 avisos de nível `info` que já
  existiam em `catalog.dart`, `extractor.dart` e `main.dart`); `flutter test`
  passa (4 testes); `flutter build apk --release` gera
  `app/build/app/outputs/flutter-apk/app-release.apk` (50,7 MB), assinado com a
  chave nova. Em um emulador Android (Medium_Phone_2), o APK instala, abre como
  `io.github.mkanada.partituraslivres` com o título "Partituras Livres".
- **O que ainda é da versão desktop:** o catálogo continua lendo o `PDMX.csv` e
  os botões "Procurar" só avisam. Os passos 13 a 16 substituem isso.
