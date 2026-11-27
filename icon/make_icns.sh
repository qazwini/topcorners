#!/bin/zsh
# Regenerates icon/AppIcon.icns from icon/make_icon.swift.
set -euo pipefail
cd "$(dirname "$0")"
swift make_icon.swift icon_1024.png
SET=$(mktemp -d)/AppIcon.iconset
mkdir -p "$SET"
for s in 16 32 128 256 512; do
  sips -z $s $s icon_1024.png --out "$SET/icon_${s}x${s}.png" >/dev/null
  sips -z $((s*2)) $((s*2)) icon_1024.png --out "$SET/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$SET" -o AppIcon.icns
rm -rf "$(dirname "$SET")"
echo "wrote $(pwd)/AppIcon.icns"
