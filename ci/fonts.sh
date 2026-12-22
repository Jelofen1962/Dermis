#!/usr/bin/env bash
set -euo pipefail
# Extract only the two bundled faces. Ignore web demos and other archive files.
unzip -p sf-arabic.zip 'sf-arabic/SFArabic-VF.ttf' > fonts/SFArabic.ttf
unzip -p Sepahbod-Font.zip 'Sepahbod-Font/Sepahbod.otf' > fonts/Sepahbod.otf
test -s fonts/SFArabic.ttf
test -s fonts/Sepahbod.otf
