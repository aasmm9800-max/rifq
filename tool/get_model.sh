#!/bin/sh
# FastConformer للقرآن، ترخيص NPL-1.1: استخدام مجاني غير تجاري فقط.
set -e
B=https://github.com/AbedKarmi/imamassistant-models/releases/download/model-fastconformer-v1
rm -f assets/models/quran-*
for f in model.int8.onnx tokens.txt LICENSE; do curl -fL --retry 3 -o assets/models/$f $B/$f; done
sha256sum -c tool/model.sha256
