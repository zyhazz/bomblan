#!/bin/sh
# Usage: SSHPASS=... scripts/device_test.sh <host-ip> <client-ip> [seconds]
# Plays an automatic match between two handhelds through the real launcher.
# Prints frame rates and network delay, and saves screenshots in shots/.
cd "$(dirname "$0")/.." || exit 1
export SSH_ASKPASS="$PWD/scripts/askpass.sh" SSH_ASKPASS_REQUIRE=force
T=${3:-28}; mkdir -p shots
run() { # ip name mode env
  ssh "root@$1" "sh -s" <<R
. /opt/muos/script/var/func.sh
A=\$(cat /tmp/act_go 2>/dev/null); F=\$(GET_VAR system foreground_process)
export BL_NAME=$2 BL_AUTO=$3 BL_OUT=/tmp BL_VOL=${VOL:-0.1} BL_QUIT=$T $4
D=/run/muos/storage/application/BombLAN
"\$D/mux_launch.sh" "\$D"
echo "\$A" >/tmp/act_go; SET_VAR system foreground_process "\$F"
echo "--- $2 ($1)"; cat "\$D/bomblan.log"; echo "governor after exit: \$(cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor)"
R
  scp -q "root@$1:/tmp/$2-*.png" shots/ 2>/dev/null
  ssh "root@$1" "rm -f /tmp/$2-*.png"
}
run "$1" rgA host "BL_MODE=${MODE:-dm} BL_BOTS=6 BL_PLAYERS=8 BL_BOMBS=1 BL_SHOT=1.8,15,24" >shots/a.log 2>&1 &
run "$2" rgB join "BL_BOMBS=1 BL_SHOT=15,24" >shots/b.log 2>&1 &
wait; cat shots/a.log shots/b.log
