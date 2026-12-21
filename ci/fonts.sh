#!/usr/bin/env bash
set -euo pipefail
base=https://raw.githubusercontent.com/google/fonts/ba5b6e57f9ba58c967fbe54dafb5eaa12fcc77c9/ofl
fetch() {
  curl -fsSL --retry 3 "$base/$1" -o "fonts/$2"
  echo "$3  fonts/$2" | sha256sum --check
}
fetch alexandria/Alexandria%5Bwght%5D.ttf Alexandria.ttf db8ae03b62d55a65aa4e04307878df8c00d6e5388e4800635cbe0e22b6411b64
fetch alexandria/OFL.txt Alexandria-OFL.txt 56372aed19c2701f50e6e784110af55bf8796ed51648805324ad1adb0a3860bb
fetch markazitext/MarkaziText%5Bwght%5D.ttf Markazi.ttf 424b7331681160ff2a4b209bfc356ea9564d429a7daea43ee4dc28de8ff4f9fe
fetch markazitext/OFL.txt Markazi-OFL.txt 6e7f259edf178c70b2ee36acfcc934b76d1cd56bb58d2c8f2ab8b5dded8bd430
