#!/bin/sh
# Builds the aarch64 LÖVE runtime (runtime/out) and the test image. Needs Docker.
cd "$(dirname "$0")/.." || exit 1
mkdir -p dist
# The two targets share their stages, so building them together costs one build.
docker build --platform linux/arm64 --target export -o runtime/out runtime >dist/runtime-export.log 2>&1 & A=$!
docker build --platform linux/arm64 --target test -t bomblan-test runtime >dist/runtime-test.log 2>&1 & B=$!
wait $A; a=$?; wait $B; b=$?
[ $a = 0 ] && [ $b = 0 ] || { tail -20 dist/runtime-*.log; exit 1; }
chmod +x runtime/out/love
echo "runtime OK"
