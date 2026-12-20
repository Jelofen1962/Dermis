#!/usr/bin/env bash
set -euo pipefail
archive=$1
shift
# Keep the signed package byte-identical inside a single downloadable archive.
7z a -t7z -m0=lzma2 -mx=9 -md=128m -mfb=273 -ms=on -mmt=2 "$archive" "$@"
7z t "$archive"
for file in "$@"; do
  7z x -so "$archive" "$file" | cmp - "$file"
done
sha256sum "$archive" >> "$GITHUB_STEP_SUMMARY"
