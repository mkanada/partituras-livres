#!/usr/bin/env bash
# Prepara o que o visualizador (passo 16b) precisa e que NÃO vai para o git:
#   app/assets/verovio_data.zip                      fontes de gravação do Verovio
#   app/android/app/src/main/jniLibs/<abi>/libverovio.so       (Verovio, 4 ABIs)
#   app/android/app/src/main/jniLibs/<abi>/libzywny_audio.so   (motor de som, 4 ABIs)
#
# Pré-requisitos (D17): ../zywny-comum e ../verovio_flutter_bridge ao lado
# deste repositório (ou VEROVIO_BRIDGE / ZYWNY_COMUM); zip; cargo, cargo-ndk e os
# alvos Android do rustup (aarch64, armv7, i686, x86_64); NDK em
# ~/Android/Sdk/ndk (ou ANDROID_NDK_HOME).
#
# O SoundFont (app/assets/soundfonts/) e o libverovio por ABI já vêm do
# verovio_flutter_bridge; este script só copia e gera. Rode de novo quando o
# fork do Verovio ou o zywny-comum mudarem.
set -euo pipefail

raiz="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
app="$raiz/app"
verovio="${VEROVIO_BRIDGE:-$raiz/../verovio_flutter_bridge}"
zywny="${ZYWNY_COMUM:-$raiz/../zywny-comum}"
jni="$app/android/app/src/main/jniLibs"
abis=(arm64-v8a armeabi-v7a x86 x86_64)

[[ -d "$verovio/verovio/data" ]] || { echo "ERRO: não achei $verovio/verovio/data (VEROVIO_BRIDGE)" >&2; exit 1; }
[[ -d "$zywny/native/zywny_audio" ]] || { echo "ERRO: não achei $zywny/native/zywny_audio (ZYWNY_COMUM)" >&2; exit 1; }
command -v zip >/dev/null || { echo "ERRO: 'zip' não instalado" >&2; exit 1; }
command -v cargo >/dev/null && command -v cargo-ndk >/dev/null || { echo "ERRO: cargo e cargo-ndk são necessários" >&2; exit 1; }

if [[ -z "${ANDROID_NDK_HOME:-}" ]]; then
    ndk_dir="$HOME/Android/Sdk/ndk"
    [[ -d "$ndk_dir" ]] || { echo "ERRO: NDK não achado em $ndk_dir (defina ANDROID_NDK_HOME)" >&2; exit 1; }
    ANDROID_NDK_HOME="$ndk_dir/$(ls "$ndk_dir" | sort -V | tail -n 1)"
    export ANDROID_NDK_HOME
fi

# 1) Fontes do Verovio, num zip (o empacotador do Flutter não lista pasta aninhada).
rm -f "$app/assets/verovio_data.zip"
(cd "$verovio/verovio/data" && zip -rq -X "$app/assets/verovio_data.zip" .)
echo "gerado: app/assets/verovio_data.zip ($(du -h "$app/assets/verovio_data.zip" | cut -f1))"

# 2) libverovio.so por ABI (já compilada no fork: android-libs/).
for abi in "${abis[@]}"; do
    src="$verovio/verovio/bindings/dart/android-libs/$abi/libverovio.so"
    [[ -f "$src" ]] || { echo "ERRO: falta $src (rode build_android_so.sh do fork)" >&2; exit 1; }
    mkdir -p "$jni/$abi"
    cp "$src" "$jni/$abi/libverovio.so"
done
echo "copiado: libverovio.so para ${abis[*]}"

# 3) libzywny_audio.so por ABI, com alinhamento de 16 KB (exigência da Play).
export RUSTFLAGS="${RUSTFLAGS:-} -C link-arg=-Wl,-z,max-page-size=16384"
(
    cd "$zywny/native/zywny_audio"
    cargo ndk -P 26 -t arm64-v8a -t armeabi-v7a -t x86 -t x86_64 -o "$jni" build --release
)
for abi in "${abis[@]}"; do
    ls -lh "$jni/$abi/libzywny_audio.so"
done
