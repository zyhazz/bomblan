#!/bin/sh
# Usage: scripts/deploy.sh <ip> [<ip>...]   or list the addresses in devices.txt
# Asks for the SSH password unless a key is set up or SSHPASS is exported.
# Installs over the previous version and keeps the player's settings.
cd "$(dirname "$0")/.." || exit 1
scripts/build.sh || exit 1
[ $# -gt 0 ] || set -- $(cat devices.txt 2>/dev/null)
[ $# -gt 0 ] || { echo "Usage: $0 <ip> [<ip>...]"; exit 1; }
SSH="ssh -o ConnectTimeout=8"
[ -n "$SSHPASS" ] && export SSHPASS SSH_ASKPASS="$PWD/scripts/askpass.sh" SSH_ASKPASS_REQUIRE=force
one() {
  # COPYFILE_DISABLE keeps macOS from adding "._" files
  COPYFILE_DISABLE=1 tar -C dist/pack -cf - BombLAN | $SSH "root@$1" '
    pidof love >/dev/null && { echo "a game is open; close it first"; exit 1; }
    D=/run/muos/storage/application
    [ -d "$D" ] || D=/mnt/mmc/MUOS/application
    [ -d "$D" ] || { echo "application folder not found"; exit 1; }
    rm -rf "$D/BombLAN/game" "$D/BombLAN/bin"
    tar -C "$D" -xof - && sync && echo "installed in $D/BombLAN"' 2>&1
}
bad=0
if [ -n "$SSHPASS" ]; then # no prompts: all devices at once
  pids=""
  for ip in "$@"; do ( r=$(one "$ip"); c=$?; echo "$ip: $r"; exit $c ) & pids="$pids $!"; done
  for p in $pids; do wait "$p" || bad=1; done
else
  for ip in "$@"; do echo "== $ip"; one "$ip" || bad=1; done
fi
[ $bad = 0 ] || echo "FAILED on at least one device"
exit $bad
