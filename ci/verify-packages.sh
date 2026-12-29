#!/usr/bin/env bash
set -euo pipefail
for path in "$@"; do
  if unzip -Z1 "$path" | grep -Ei "\.onnx$|dermis-model-bundle\.zip$"; then exit 1; fi
  for file in LICENSE pack.json NOTICE-Spatial.txt manifest.json LICENSE-Skintelligent.txt; do
    unzip -p "$path" "*assets/flutter_assets/assets/$file" | cmp - "assets/$file"
  done
  if unzip -Z1 "$path" | grep -Ei '/flutter_assets/fonts/.*(emoji|SFArabic|Sepahbod|Alexandria|Markazi)' ; then
    echo "Unexpected legacy font in $path" >&2
    exit 1
  fi
  for asset in fonts/Vazirmatn.ttf fonts/OFL.txt art/portrait.png icon.png; do
    unzip -p "$path" "*assets/flutter_assets/$asset" | cmp - "$asset"
  done
  echo "$path $(stat -c%s "$path") $(sha256sum "$path" | cut -d' ' -f1)" | tee -a packages.txt
done
