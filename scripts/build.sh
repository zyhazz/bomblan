#!/bin/sh
# Creates dist/BombLAN-<version>.muxapp (a zip with BombLAN/ at the root).
set -e
cd "$(dirname "$0")/.."
[ -f runtime/out/love ] || { echo "Run scripts/build_runtime.sh first"; exit 1; }
V=$(cat VERSION)
A=dist/pack/BombLAN
rm -rf dist/pack && mkdir -p "$A/game" "$A/bin" "$A/glyph"
cp muos/mux_launch.sh VERSION "$A/"
cp muos/bomblan.png "$A/glyph/"
cp main.lua conf.lua "$A/game/"
cp -R src "$A/game/"
cp -R runtime/out/. "$A/bin/"
find "$A" -name .DS_Store -delete
chmod +x "$A/mux_launch.sh" "$A/bin/love"
OUT="dist/BombLAN-$V.muxapp"
rm -f "$OUT"
(cd dist/pack && zip -qrX "../BombLAN-$V.muxapp" BombLAN)
echo "$OUT ($(du -h "$OUT" | cut -f1))"
