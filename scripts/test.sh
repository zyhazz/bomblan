#!/bin/sh
# Runs every test in parallel, inside the same aarch64 runtime the game ships.
cd "$(dirname "$0")/.."
docker run --rm -v "$PWD":/game:ro bomblan-test sh -c '
  D=$(mktemp -d)
  run() { n=$1; shift; ( "$@" >$D/$n.log 2>&1; echo $? >$D/$n.rc ) & }
  run sim luajit tests/sim.lua unit
  run lang luajit tests/lang.lua
  for s in 1 2 3 4 5 6; do run bots$s luajit tests/sim.lua bots $s; done
  [ -f tests/net/main.lua ] && for k in protocol clean lossy lobby edit config; do run net_$k timeout 90 love tests/net $k; done
  wait
  bad=0
  for f in $D/*.log; do n=$(basename $f .log); rc=$(cat $D/$n.rc)
    echo "== $n (exit $rc)"; cat $f; [ "$rc" = 0 ] || bad=1; done
  [ $bad = 0 ] && echo "ALL PASSED" || echo "FAILURES"
  exit $bad'
