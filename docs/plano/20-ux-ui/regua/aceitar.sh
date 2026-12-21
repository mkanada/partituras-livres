#!/usr/bin/env bash
# Roda só os testes de aceitação cujo nome contém o texto dado. Na raiz:
#
#   bash docs/plano/20-ux-ui/regua/aceitar.sh R02
#
# Copia aceitacao_test.dart para app/test/ durante a rodada e apaga ao sair.
# Sai com o status do `flutter test`: 0 quando todos os escolhidos passam.
# Este arquivo é da régua: não o edite.
set -uo pipefail
[[ $# -eq 1 ]] || { echo "uso: aceitar.sh <parte do nome, ex.: R02>" >&2; exit 2; }
raiz="$(git rev-parse --show-toplevel)"
verovio="${VEROVIO_LIBRARY_PATH:-$HOME/rust_projects/verovio_flutter_bridge/verovio/bindings/dart/libverovio.so}"
copia="$raiz/app/test/regua_aceitacao_test.dart"
trap 'rm -f "$copia"' EXIT
cp "$raiz/docs/plano/20-ux-ui/regua/aceitacao_test.dart" "$copia"
cd "$raiz/app" && VEROVIO_LIBRARY_PATH="$verovio" flutter test test/regua_aceitacao_test.dart --name "$1"
