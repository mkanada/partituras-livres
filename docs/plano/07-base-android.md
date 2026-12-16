# Passo 07 — Base do app Android

**Objetivo:** deixar o projeto Flutter pronto para um app público.

**Pré-requisitos:** passo 01. Nome e pacote decididos em D6.

## Tarefas

- [ ] **Identidade** (D6):
  - `applicationId` e `namespace` = `io.github.mkanada.partituraslivres`
    em `app/android/app/build.gradle.kts` (hoje `com.example.musescore_browser`);
  - mover `MainActivity.kt` para o pacote novo;
  - `android:label` = "Partituras Livres" no `AndroidManifest.xml`;
  - `name`/`description` no `pubspec.yaml`;
  - ícone (`flutter_launcher_icons`).
- [ ] **Permissões** em `app/android/app/src/main/AndroidManifest.xml`:
  - `android.permission.INTERNET` (hoje só existe nos manifestos debug/profile);
  - `POST_NOTIFICATIONS` (Android 13+) se o passo 09 usar notificação de progresso;
  - `WRITE_EXTERNAL_STORAGE` com `maxSdkVersion="28"`, só para Android ≤ 9 (passo 10).
- [ ] **Assinatura de release:**
  - gerar keystore com `keytool` **fora do repositório** e com backup
    (perder a chave impede atualizar o app por cima);
  - `app/android/key.properties` (no `.gitignore`) e `signingConfigs.release`
    no Gradle, no lugar da chave de debug.
- [ ] **Dependências** (conferir versões atuais no pub.dev):
  - `sqflite` — abrir o índice;
  - `http` — `manifest.json`, índice e `Range`;
  - `crypto` — sha256 do índice;
  - `share_plus`, `open_filex` — compartilhar/abrir (passo 10);
  - `media_store_plus` (ou equivalente) — salvar em Downloads (passo 10);
  - `flutter_localizations` + `intl` — pt e en (D8);
  - remover `file_picker` (sem modo offline, D10).
- [ ] Definir `minSdk` (sugestão: 24 / Android 7) e o `targetSdk` exigido
  pela Play Store na data da publicação.

## Pronto quando

- `flutter build apk --release` gera APK assinado com a chave nova.
- O app abre no celular com o nome novo.
