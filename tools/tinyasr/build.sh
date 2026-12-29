#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
rev=39021c5372df3d311c9968583c60331e03ab097b
[[ $(git -C "$TINYASR" rev-parse HEAD) == "$rev" ]]
git -C "$TINYASR" diff --exit-code HEAD -- src include models Cargo.toml
export PATH="$BUILD_TOOLS:$PATH"
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
abi=arm64-v8a
mkdir -p "$out"/{classes,assets,lib/$abi}
cp "$TINYASR"/models/{silero_vad.onnx,tinylid.bin}.gz "$out/assets/"
if [[ ${TINYASR_EXTERNAL_MODEL:-0} != 1 ]]; then
    cp "$TINYASR/models/en-fa.tzf.gz" "$out/assets/"
fi
cp "$TINYASR/LICENSE" "$out/assets/TinyASR-LICENSE.txt"
target=aarch64-linux-android
# Apply the Android-only cancellation hooks in a disposable source tree.
mkdir "$out/src-copy"
git -C "$TINYASR" archive HEAD | tar -x -C "$out/src-copy"
python3 cancel_hooks.py "$out/src-copy/src"
cargo build --manifest-path "$out/src-copy/Cargo.toml" --target-dir "$out/target" --target "$target" --release --lib --features c-api
"$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/bin/${target}31-clang" \
    -shared -fPIC -O2 -Wl,-z,max-page-size=16384 -Wl,--no-undefined -I"$TINYASR/include" speech.c \
    "$out/target/$target/release/libtinyasr.a" -lm -ldl -llog -o "$out/lib/$abi/libspeech.so"
javac --release 11 -cp "$ANDROID_JAR" -d "$out/classes" src/main/java/io/ciyue/tiny/*.java
d8 --lib "$ANDROID_JAR" --min-api 31 --output "$out" "$out"/classes/io/ciyue/tiny/*.class
aapt2 link -I "$ANDROID_JAR" --manifest AndroidManifest.xml -A "$out/assets" -o "$out/base.apk"
(cd "$out" && zip -q base.apk classes.dex lib/$abi/libspeech.so)
zipalign -f 4 "$out/base.apk" tiny-unsigned.apk
