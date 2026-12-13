#!/bin/sh
set -e
B=https://github.com/afhomsi/Quran/releases/download/speech-model-v1
for f in base-encoder.int8.onnx base-decoder.int8.onnx base-tokens.txt; do curl -fL --retry 3 -o assets/models/quran-$f $B/quran-$f; done
sha256sum -c tool/model.sha256
