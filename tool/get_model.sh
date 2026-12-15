#!/bin/sh
# FastConformer للقرآن، ترخيص NPL-1.1: استخدام مجاني غير تجاري فقط.
set -e
B=https://github.com/AbedKarmi/imamassistant-models/releases/download/model-fastconformer-v1
rm -f assets/models/quran-*
for f in model.int8.onnx tokens.txt LICENSE; do curl -fL --retry 3 -o assets/models/$f $B/$f; done
# نموذج التجويد HisnLabs Tajweed v2 (Apache-2.0)
curl -fL --retry 3 -o assets/tajweed/model-int8.onnx https://huggingface.co/Hisnlabs/tajweed-v2/resolve/main/onnx/model-int8.onnx
sha256sum -c tool/model.sha256
