# Passo 16b — Ver e ouvir partituras (Verovio + zywny-comum)

**Objetivo:** ver a partitura **e ouvir a música** dentro do app, a partir do
MXL, **usando todos os widgets e classes de renderização e de áudio que já
existem no `zywny-comum`** (que por sua vez usa o `verovio_flutter_bridge`).
Ouvir é requisito deste passo, não opcional. Não escrevemos renderizador, cena,
paginação nem tela de partitura próprios neste repositório: só a ligação entre
o MXL baixado e esses widgets. O número 16b evita renumerar os passos 17 e 18,
que outros documentos citam.

**Pré-requisitos:** passos 14 e 15 (MXL baixado e guardado). Melhor depois do
16 (a tela de detalhe da obra é onde entra o botão "Ver partitura").

## Decisão que este passo muda

A independência do zywny vale para **contas e serviços**: o app não manda
partituras para conta de aluno ou de professor do zywny nem usa login ou nuvem
deles. A **infraestrutura de renderização e de som** pode ser usada, então o app
depende do **`zywny-comum`** (`../zywny-comum`, pacote `zywny_comum` e seus
pacotes). Isso já está registrado em `DECISOES.md` (D17), no `CLAUDE.md` e no
`00-visao-geral.md`. Ao começar o passo:

- [x] Garantir que nada do `zywny-comum` usado aqui envie dados a contas ou
  serviços do zywny (login, nuvem, pacotes recebidos); desligar ou não
  importar o que fizer isso (`auth`, `incoming`, `library`).
- [x] **Repositório público (D9).** Hoje o `zywny-comum` é um caminho local
  (`../zywny-comum`). Quem clonar só o `partituras-livres` não consegue
  compilar. Decidir: tornar o `zywny-comum` público e usar dependência por
  `git`, ou documentar que o build exige os dois repositórios lado a lado.
  Conferir a licença do `zywny-comum` (tem `LICENSE`) frente ao MIT do app.
- [x] **BLoC.** O `zywny-comum` exige o padrão BLoC (`zywny_bloc`, Cubit + estado
  imutável + `blocTest`, sem `setState`). A tela do visualizador e o que for
  novo para ela seguem isso; confirmar se o resto do app também vai.

## O que vem pronto no zywny-comum (a reutilizar)

Reutilizar tudo o que couber; só criar código novo quando faltar algo e, nesse
caso, avaliar propor a mudança no `zywny-comum` em vez de copiar.

- **`score_bridge/`** (parser do `.vsb` e desenho): `ScoreView`,
  `ScorePageView`, `ScenePainter`, `ScoreCursor`, camadas (`ghost_layer`,
  `stand_in_layer`, `page_layers`), `HighlightEngine`, `ScoreCubit` /
  `ScorePageCubit`, `ScoreTimeline` e `ScorePlayer` (para tocar com destaque).
- **`lib/render/`** (MXL → cena): `ScoreRenderer` (`NativeScoreRenderer` no
  Android), `BusyScoreRenderer`, `VerovioGate` (um Verovio por vez),
  `ScoreMusicReader`, `LayoutOptions`, `PageSize`, `verovio_resources` e
  `verovio_paths` (onde ficam as fontes e a `.so`), `ScoreSizeLog`.
- **`lib/ui/`**: `PagePager`, `score_paging`, `orientation`, `device_kind`,
  `phone_chrome`, `theme`, `widgets` (`ZBanner`, `ZEmptyState`, `ZCard`,
  `ZListRow`, `ZBadge`, `ZPill`, `ZStatTile`…), `transpose_widgets`.
- **Áudio (para ouvir):** `packages/zywny_audio` — `SoundEngine`
  (`NativeSoundEngine` no Android, motor em Rust em `native/zywny_audio`),
  `SoundFontStore` (SoundFont TimGM6mb embutida em `assets/soundfonts/`),
  `PerformanceTrack`, `ScoreAudioScheduler` (agenda as notas e segue a posição
  musical), `Metronome` e `AudioPlaybackClock`; no `score_bridge`,
  `ScorePlayer`, `ScoreTimeline` e `HighlightEngine` (nota acesa enquanto
  toca). `lib/midi/piano_keyboard.dart` para o teclado na tela, se couber.
- **`lib/about/`**: tela Sobre, para os créditos do passo 16.
- **`packages/zywny_diag`**: o app já tem diagnóstico próprio (`lib/diag/`);
  avaliar trocar pelo comum para não manter dois.

## Ponto de partida do Verovio

Fork local do Verovio 6.4.1 em `~/rust_projects/verovio_flutter_bridge`
(GitHub `mkanada/verovio_flutter_bridge`; não está no pub.dev), o mesmo que o
`zywny-comum` usa. `libverovio.so` para arm64-v8a, armeabi-v7a, x86 e x86_64
(13 a 21 MB cada) e fontes em `verovio/data` (14 MB). Não há projeto Gradle:
quem empacota é o app. A rota é a **cena em memória** (`vsb-json` +
`VsbDocument.fromJson`), que é o que o `score_bridge` desenha. Não é preciso
gerar o `.vsb`. No mesmo MXL de teste: 446 KB, 171 ms. A rota SVG do
`CLAUDE.md` deixa de ser usada aqui.

## Tarefas

- [x] Dependências no `pubspec.yaml`: `zywny_comum`, `score_bridge`,
  `zywny_bloc` e o `verovio_flutter_bridge`, no mesmo formato (caminho ou git)
  que o `zywny-aprendizado` usa; copiar `.so` (`jniLibs`) e `verovio/data`
  (assets) como ele faz. Conferir que `flutter analyze` e os testes atuais
  seguem passando e que os conflitos de versão (ex.: `sqflite`, `archive`)
  foram resolvidos.
- [x] Teste de viabilidade (descartável): MXL do PDMX → `ScoreRenderer` →
  `ScoreView` no emulador **e** num celular real. Medir tempo, memória e
  aparência em tela de 360 dp. (Feito num celular real em 2026-12-18, pelo
  Maurício: funcionou. Os números de tempo e memória não foram registrados.)
- [x] `lib/viewer/` só com a cola: pegar o MXL (cópia privada do passo 15, ou
  baixar só ele pelo passo 14 para ver sem salvar), montar o
  `ScoreRenderRequest` com as opções de celular do `LayoutOptions`/`PageSize`
  e entregar ao `ScoreView`/`ScorePageView`. Um Cubit para o estado da tela.
- [x] Tela da partitura montada com os widgets comuns (`ScorePageView`,
  `PagePager`, `phone_chrome`, `ZEmptyState`/`ZBanner` para erro e vazio). Sem
  `CustomPainter` próprio.
- [x] Botão **Ver partitura** na tela de detalhe da obra (passo 16) e no menu
  de cada `.mxl` em "Baixados" (passo 15). Para o MIDI nada muda.
- [x] **Ouvir a música:** barra de reprodução na tela da partitura (tocar,
  pausar, voltar ao início, posição, velocidade) com `ScorePlayer` +
  `ScoreAudioScheduler` + `SoundEngine`, com a nota destacada na partitura
  (`HighlightEngine`). O som sai do próprio MXL (a mesma fonte do desenho, o
  que mantém partitura e áudio em sincronia); o `.mid` baixado segue servindo
  para abrir em outros apps. Opcional dentro disso: metrônomo, loop A–B e
  contagem, que o `zywny-comum` já tem.
- [x] Empacotar o motor de áudio no Android: `libzywny_audio.so` (Rust) para
  as 4 ABIs, no mesmo esquema do `zywny-aprendizado`, e a SoundFont nos
  assets. Tratar o ciclo de vida: pausar ao ir para segundo plano, liberar o
  motor ao sair da tela, respeitar o foco de áudio do sistema (ligação
  telefônica).
- [x] Ouvir também **sem abrir a partitura**: botão de tocar na lista
  "Baixados" e na tela de detalhe (abre a tela do visualizador já tocando).
- [x] Créditos do Verovio e do `zywny-comum` na tela Sobre (passo 16).
- [x] Testes: o que for novo (a cola e o Cubit) com `blocTest`; MXL corrompido
  não trava a tela.

## Pendências a decidir antes de codar

- **Licença.** O Verovio é LGPL-3.0 (conferir a versão do fork), e o código do
  app é MIT (D9). `.so` carregada dinamicamente costuma bastar, mas confirmar,
  citar no Sobre e registrar (D17). Vale para a Play (passo 18).
- **Tamanho do APK.** Fontes do Verovio (14 MB) + `.so` do Verovio por ABI +
  `libzywny_audio.so` por ABI + SoundFont, e as dependências do `zywny-comum`.
  Medir com `--split-per-abi` e com o app bundle.
- **Licenças do áudio.** Conferir as licenças da SoundFont TimGM6mb e das
  bibliotecas do motor de áudio e citar no Sobre.
- **Latência e qualidade no Android.** Medir o atraso de início e o som em
  aparelho de entrada; o `zywny-comum` tem ferramentas de latência
  (`practice/latency_*`) que podem servir.

## Pronto quando

- Baixar uma obra e tocar em "Ver partitura" mostra a partitura legível, em
  tela de 360 dp, com os widgets do `zywny-comum`, em menos de 2 s para uma
  obra típica.
- Tocar na tela da partitura **toca a música**, com a nota acesa na partitura,
  pausa, volta e muda a velocidade; o som para ao sair da tela ou do app.
- O atraso entre tocar e ouvir fica abaixo de um valor aceito (medido no
  aparelho de entrada, ex.: < 300 ms).
- Nenhum renderizador, painter, paginação ou motor de áudio duplicado neste
  repositório.
- Uma obra grande abre sem travar a interface num aparelho de entrada.
- A decisão D17 (dependência do `zywny-comum` e licença do Verovio) está
  registrada, e o build de quem clonar o repositório está documentado.
- O tamanho do APK com o visualizador está medido e aceito.

## Estado (2026-12-18)

Feito e verificado no Linux (`flutter test` com o Verovio real, `flutter analyze`
limpo, suíte inteira de 106 testes passando):

- `lib/viewer/`: `VisualizadorCubit` (grava o MXL com `ScoreRenderer`, monta o
  `ScorePlayer` e o `ScoreAudioScheduler` sobre o `SoundEngine` do app; pausa ao
  sair para segundo plano; libera o motor ao fechar a tela) e `TelaPartitura`
  (`ScoreView` do `score_bridge`, barra: voltar ao início, tocar/pausar,
  velocidade de 0,5× a 1,25×, trocada pelo andamento em batidas por minuto na D30).
- Entradas: "Ver partitura" na ficha da obra (usa o MXL já baixado; avisa se não
  houver) e no menu de cada `.mxl` em "Baixados".
- Créditos (Verovio, zywny-comum, SoundFont) na tela Sobre, em pt e en.
- `tool/preparar_visualizador.sh` gera o zip de dados do Verovio e as `.so`
  (Verovio nos 4 ABIs; motor de som nos 4 ABIs, com alinhamento de 16 KB).
- Build: `flutter build apk --release --split-per-abi` passa. Tamanho: arm64
  51,4 MB, armeabi-v7a 42,2 MB, x86_64 54,1 MB. As duas `.so` nativas têm
  alinhamento de 16 KB.
- Ajuste de build: `android/build.gradle.kts` eleva o `compileSdk` das bibliotecas
  Android para 36 (o `media_store_plus`, do `zywny-comum`, compila contra o 33).

Ainda não feito (fica para as próximas rodadas ou para o celular):

- **Medição no aparelho:** atraso entre tocar e ouvir, tempo para abrir uma
  obra típica, memória, e a aparência em tela de 360 dp. Não há celular nesta
  sessão; só o build e os testes no Linux.
- **Rotação e paginação (feito depois do teste no celular):** a caixa da tela
  é medida no `build`; girar o aparelho regrava a partitura depois de 400 ms,
  com a música na mesma posição (como o zywny, mas sem a trava em paisagem). A
  página vira com setas `‹ ›` nas bordas (parado, com mais de uma página) e a
  barra mostra "Página x de y". As setas são próprias: o `PagePager` do
  zywny-comum usa o tema `zt`, que o app não tem.
- **Ouvir sem abrir a partitura** (botão de tocar na lista e na ficha).
- **Barra:** sem posição deslizante, metrônomo, loop A–B nem contagem.
- **Foco de áudio** (ligação telefônica): não é respeitado; a música só pausa ao
  sair do app.
- **Componentes:** a tela usa `Text`, `FilledButton` e `ScoreView`, e não os
  `ZEmptyState`/`ZBanner` nem `PagePager`/`phone_chrome` do zywny-comum.
- **Testes:** o Cubit é testado com `flutter test` comum (não `blocTest`), com a
  renderização real. O teste de fim de música não cobre a música inteira.
- **Pendências de licença e dependência:** ver D17 em `docs/DECISOES.md`
  (SoundFont GPL-2 num app MIT; plugins do Firebase trazidos pelo `zywny_auth`).
