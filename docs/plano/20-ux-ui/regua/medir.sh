#!/usr/bin/env bash
# Régua do passo 20 (melhorias de UX/UI). Rode na raiz do projeto:
#
#   bash docs/plano/20-ux-ui/regua/medir.sh
#
# 1. Regera o índice numa pasta temporária, com o tool/build_index.py atual e
#    os mesmos dados da release dados-v2, e mede o catálogo (catalogo.py).
# 2. Roda os testes de aceitação do app (aceitacao_test.dart, copiado para
#    app/test/ só durante a medida) e conta os itens feitos (contar.py).
#
# Com o argumento `catalogo`, faz só a parte 1 (uns 20 s, sem o Flutter).
#
# Imprime `campo=valor`, um por linha, e sai com 0 quando conseguiu medir.
# Este arquivo é da régua: não o edite.
set -uo pipefail

raiz="$(git rev-parse --show-toplevel)"
regua="$raiz/docs/plano/20-ux-ui/regua"
verovio="${VEROVIO_LIBRARY_PATH:-$HOME/rust_projects/verovio_flutter_bridge/verovio/bindings/dart/libverovio.so}"
tmp="$(mktemp -d)"
copia="$raiz/app/test/regua_aceitacao_test.dart"
trap 'rm -rf "$tmp"; rm -f "$copia"' EXIT

cd "$raiz" || exit 2

# --- 1. Catálogo
mkdir -p "$tmp/dist"
cp dist/entries.csv "$tmp/dist/"
ln -s "$raiz/dist/mxl-000.zip" "$tmp/dist/mxl-000.zip"
ln -s "$raiz/dist/mid-000.zip" "$tmp/dist/mid-000.zip"
if ! python3 tool/build_index.py --src "$HOME/dados/pdmx" --out "$tmp/dist" \
    --lista dist/piano.csv --mutopia dist --niveis dist/niveis-todos.jsonl \
    --escada dist/nivelar/escada.json >"$tmp/build.log" 2>&1; then
    echo "erro: build_index.py falhou; fim do log:" >&2
    tail -20 "$tmp/build.log" >&2
    exit 1
fi
python3 -I "$regua/catalogo.py" "$tmp/dist/index.sqlite" || exit 1
[[ "${1:-}" == catalogo ]] && exit 0

# --- 2. App
if [[ ! -f "$verovio" ]]; then
    echo "erro: sem $verovio (o R01 precisa do Verovio)" >&2
    exit 1
fi
cp "$regua/aceitacao_test.dart" "$copia"
(cd app && VEROVIO_LIBRARY_PATH="$verovio" flutter test test/regua_aceitacao_test.dart \
    --reporter json >"$tmp/testes.json" 2>"$tmp/testes.err")
python3 -I "$regua/contar.py" "$tmp/testes.json" || exit 1
