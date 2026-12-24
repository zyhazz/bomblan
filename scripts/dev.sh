#!/bin/sh
# Opens several copies of the game on this computer (default 2).
# Needs LÖVE 11.5: set LOVE=/path/to/love if it is not on the PATH.
cd "$(dirname "$0")/.." || exit 1
LOVE=${LOVE:-$(command -v love)}
[ -x "$LOVE" ] || { echo "LÖVE not found. Set LOVE=/path/to/love, or use scripts/smoke.sh (Docker)."; exit 1; }
i=0
while [ $i -lt "${1:-2}" ]; do "$LOVE" . & i=$((i + 1)); done
wait
