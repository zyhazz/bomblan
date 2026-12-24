#!/bin/sh
# Real game, one container per "device" on a private network, virtual screens.
# Finds the room by broadcast, plays, and leaves screenshots in shots/.
cd "$(dirname "$0")/.." || exit 1
mkdir -p shots
NET=bomblan-smoke-$$
docker network create "$NET" >/dev/null || exit 1
trap 'docker network rm "$NET" >/dev/null' EXIT
play() { # name mode extra-env...
  n=$1; m=$2; shift 2
  docker run --rm --network "$NET" -v "$PWD":/game:ro -v "$PWD/shots":/shots -e HOME=/tmp -e BL_OUT=/shots \
    -e BL_NAME="$n" -e BL_AUTO="$m" "$@" bomblan-test \
    sh -c 'Xvfb :1 -noreset -screen 0 640x480x24 >/dev/null 2>&1 & while [ ! -S /tmp/.X11-unix/X1 ]; do sleep .1; done; DISPLAY=:1 timeout 100 love /game' 2>&1
}
if [ "$MODE" = last ]; then # whole match: closing arena, results, back to the room
  play lhost host -e BL_FAST=1 -e BL_ROUNDS=1 -e BL_MODE=last -e BL_BOTS=6 -e BL_PLAYERS=8 -e BL_SHOT=11 -e BL_EVENTS=1 -e BL_QUIT=48 &
  play lana join -e BL_FAST=1 -e BL_EVENTS=1 -e BL_QUIT=47 &
  wait; exit
fi
play host host -e BL_MODE=dm -e BL_BOTS=5 -e BL_PLAYERS=8 -e BL_BOMBS=1 -e BL_SHOT=1.5,7,16,24 -e BL_QUIT=26 &
play ana join -e BL_BOMBS=1 -e BL_SHOT=1.8,16,24 -e BL_QUIT=25 &
play beto join -e BL_WAIT=1.5 -e BL_SHOT=1.4,20 -e BL_QUIT=25 &
for s in menu options edit; do play "$s" "$s" -e BL_SHOT=1.5 -e BL_QUIT=2 & done
wait
