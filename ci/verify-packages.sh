#!/usr/bin/env bash
set -euo pipefail
for path in "$@"; do
  for file in yunet.onnx segformer.onnx spots.onnx NOTICE-Spatial.txt manifest.json acne.onnx wrinkles.onnx LICENSE-Skintelligent.txt; do
    unzip -p "$path" "*assets/flutter_assets/assets/$file" | cmp - "assets/$file"
  done
  echo "$path $(stat -c%s "$path") $(sha256sum "$path" | cut -d' ' -f1)" | tee -a packages.txt
done
