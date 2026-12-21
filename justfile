# Receitas do dia a dia do projeto. `just` sozinho lista todas.
#
# Precisa de `just`, do Flutter e, para o Verovio no Linux, do libverovio.so do
# fork (README: "Como montar"). Os caminhos abaixo valem para a máquina do
# Maurício; troque por variável de ambiente, se preciso:
#   VEROVIO_LIBRARY_PATH   libverovio.so do Linux (testes do visualizador, telas)
#   PY_TOOL                python com pytest para os testes de tool/

set shell := ["bash", "-euo", "pipefail", "-c"]

app := justfile_directory() / "app"
verovio := env("VEROVIO_LIBRARY_PATH", home_directory() / "rust_projects/verovio_flutter_bridge/verovio/bindings/dart/libverovio.so")
py_tool := env("PY_TOOL", home_directory() / ".venvs/partituras-tool/bin/python")
dados_v2 := "https://github.com/mkanada/partituras-livres/releases/download/dados-v2"

# Lista as receitas.
default:
    @just --list --unsorted

# ---------------------------------------------------------------------------
# App (Flutter)
# ---------------------------------------------------------------------------

# Baixa as dependências do app.
deps:
    cd {{ app }} && flutter pub get

# Análise estática do app (tem de sair sem avisos).
analisar:
    cd {{ app }} && flutter analyze

# Formata o código do app. Com `--set-exit-if-changed`, só confere (útil em CI).
formatar *args:
    cd {{ app }} && dart format {{ args }} lib test screenshots

# Testes do app. Com o libverovio.so, roda também os do visualizador.
testes *args:
    #!/usr/bin/env bash
    set -euo pipefail
    cd {{ app }}
    if [[ -f "{{ verovio }}" ]]; then
        VEROVIO_LIBRARY_PATH="{{ verovio }}" flutter test {{ args }}
    else
        echo "aviso: sem {{ verovio }}; os testes do visualizador ficam pulados" >&2
        flutter test {{ args }}
    fi

# Regera os textos (lib/l10n/gerado) depois de mexer nos .arb.
l10n:
    cd {{ app }} && flutter gen-l10n

# Roda o app no aparelho ou emulador conectado.
rodar *args:
    cd {{ app }} && flutter run {{ args }}

# APK de release, um por arquitetura (arm64-v8a é o dos celulares atuais).
apk:
    cd {{ app }} && flutter build apk --release --split-per-abi
    @ls -lh {{ app }}/build/app/outputs/flutter-apk/*-release.apk

# App bundle de release, para a Google Play (passo 18).
bundle:
    cd {{ app }} && flutter build appbundle --release
    @ls -lh {{ app }}/build/app/outputs/bundle/release/*.aab

# Gera as capturas de TODAS as telas do app, em pé e deitado, nos temas
# claro e escuro.
#
# Celular em pé (360×800 dp) e deitado (800×360 dp), a 3 px por dp (1080×2400 e
# 2400×1080). Saem em dist/telas/<idioma>/<tema>/<vertical|horizontal>/NN-nome.png,
# fora do git. Parâmetros: idiomas ("pt,en", "pt" ou "en"), indice (index.sqlite;
# por padrão dist/index.sqlite, ou o índice de teste de 12 obras se não existir),
# saida e temas ("claro,escuro", "claro" ou "escuro"). Cada rodada apaga só as
# pastas dos idiomas e temas que gera.
# Exemplos:  just telas  |  just telas pt  |  just telas pt "" "" escuro

[doc('Gera as capturas de TODAS as telas, em pé e deitado, pt e en, claro e escuro (dist/telas)')]
telas idiomas="pt,en" indice="" saida="" temas="claro,escuro":
    #!/usr/bin/env bash
    set -euo pipefail
    cd {{ app }}
    export TELAS_IDIOMAS="{{ idiomas }}"
    export TELAS_TEMAS="{{ temas }}"
    [[ -n "{{ indice }}" ]] && export TELAS_INDICE="$(realpath "{{ indice }}")"
    [[ -n "{{ saida }}" ]] && export TELAS_SAIDA="$(realpath -m "{{ saida }}")"
    if [[ -f "{{ verovio }}" ]]; then
        export VEROVIO_LIBRARY_PATH="{{ verovio }}"
    else
        echo "aviso: sem {{ verovio }}; a tela da partitura fica de fora" >&2
    fi
    flutter test screenshots/gerar_telas_test.dart
    echo
    find "${TELAS_SAIDA:-{{ justfile_directory() }}/dist/telas}" -name '*.png' | sort | sed 's/^/  /'

# Apaga as capturas geradas por `just telas`.
limpar-telas:
    rm -rf {{ justfile_directory() }}/dist/telas

# ---------------------------------------------------------------------------
# Dados e ferramentas (tool/, passos 03 a 10 e 19)
# ---------------------------------------------------------------------------

# Testes em Python de tool/ (precisa de pytest; ver PY_TOOL).
testes-tool *args:
    {{ py_tool }} -m pytest -q {{ justfile_directory() }}/tool {{ args }}

# Testes em Dart das ferramentas de medida e de nível (tool/medir e tool/nivelar).
testes-dart-tool:
    cd {{ justfile_directory() }}/tool/medir && dart pub get && dart test
    cd {{ justfile_directory() }}/tool/nivelar && dart pub get && dart test

# Baixa amostras por Range de uma release e confere o CRC e o conteúdo (passo 05).
amostra base=dados_v2 n="200":
    python3 {{ justfile_directory() }}/tool/sample_fetch.py --base {{ base }} --n {{ n }}

# Prepara o que o visualizador precisa e fica fora do git (Verovio e som).
#
# Gera as fontes do Verovio e as .so do Verovio e do motor de som; precisa de
# cargo, cargo-ndk e do NDK (ver o README).

[doc('Prepara o que o visualizador precisa e fica fora do git (Verovio e som)')]
visualizador:
    {{ justfile_directory() }}/tool/preparar_visualizador.sh

# ---------------------------------------------------------------------------
# Tudo junto
# ---------------------------------------------------------------------------

# O que conferir antes de um commit: análise, testes do app e testes de tool/.
tudo: analisar testes testes-tool
