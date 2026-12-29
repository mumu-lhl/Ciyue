#!/usr/bin/env bash
# Run from the repo root before connectedCommonDebugAndroidTest on a test device.
# The fixtures stay in androidTest and never enter the production APK.
set -euo pipefail
dest=android/app/src/androidTest/assets/offline
mkdir -p "$dest"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
curl -fsSL --retry 3 https://github.com/RezaRoustaei/khatkhan/releases/download/v1.0.0/khatkhan-k8.zip -o k.zip
for n in 0003 0007; do
    curl -fsSL --retry 3 "https://huggingface.co/datasets/RezaRoustaei/khatkhan-open-test/resolve/916bd70049ad8b6ec3d3f125af1a648d9a347e64/books/ahzab/$n.png" -o "$n.png"
done
curl -fsSL --retry 3 https://raw.githubusercontent.com/ggml-org/whisper.cpp/master/samples/jfk.wav -o speech.wav
sha256sum -c <<'SUMS'
16b9ded6dce81bab1cddeaad3a7e1ef5d237ffbf9c59daf416dd373f049c1a4e  k.zip
59244c45bb4fab31e50f89ae81c87d349343bf8f21dd17010840e1eead3baf7b  0003.png
49528700f8d79c1ea1639d5dd9ebaca57751eb802711138a2f2ec5b1e1105bcc  0007.png
59dfb9a4acb36fe2a2affc14bacbee2920ff435cb13cc314a08c13f66ba7860e  speech.wav
SUMS
unzip -p k.zip rec.onnx >rec.onnx
unzip -p k.zip det/inference.onnx >det.onnx
unzip -p k.zip rec.dict.txt >keys.txt
printf '\n \n' >>keys.txt
ffmpeg -loglevel error -f lavfi -i color=size=320x240 -i speech.wav -shortest -c:v libx264 -ar 44100 -ac 2 -c:a aac speech.mp4
cp 0003.png 0007.png rec.onnx det.onnx keys.txt speech.wav speech.mp4 "$OLDPWD/$dest/"
