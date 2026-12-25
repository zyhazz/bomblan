#!/bin/sh
# HELP: Jogo de bombas em rede local para ate 8 jogadores
# ICON: bomblan
# GRID: BombLAN

. /opt/muos/script/var/func.sh

# The frontend passes the app folder as $1; otherwise use this script's folder.
APP_DIR="${1:-}"
[ -n "$APP_DIR" ] && [ -f "$APP_DIR/mux_launch.sh" ] || APP_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$APP_DIR" || exit 1

LOG="$APP_DIR/bomblan.log"
BIN="$APP_DIR/bin"

# Wi-Fi power saving adds 100+ ms of delay. Turn it off while playing and put
# it back afterwards, only if it was on.
WLAN="$(ls /sys/class/net 2>/dev/null | grep -m1 '^wlan')"
PS_WAS=""
if [ -n "$WLAN" ] && command -v iw >/dev/null 2>&1; then
    PS_WAS="$(iw dev "$WLAN" get power_save 2>/dev/null | awk '{print $NF}')"
    [ "$PS_WAS" = "on" ] && iw dev "$WLAN" set power_save off 2>/dev/null
fi

# The menu runs the CPU in "powersave". Respect the governor picked in the
# frontend for this app; otherwise use one that speeds up on demand.
GOV="$(GET_VAR "device" "cpu/governor")"
[ -w "$GOV" ] || GOV=/sys/devices/system/cpu/cpu0/cpufreq/scaling_governor
GOV_WAS="$(cat "$GOV" 2>/dev/null)"
if [ -s /tmp/gov_go ]; then
    cat /tmp/gov_go >"$GOV"
else
    for G in schedutil ondemand performance; do
        if grep -qw "$G" "${GOV%/*}/scaling_available_governors" 2>/dev/null; then echo "$G" >"$GOV"; break; fi
    done
fi

RESTORE() {
    [ "$PS_WAS" = "on" ] && iw dev "$WLAN" set power_save on 2>/dev/null
    [ -n "$GOV_WAS" ] && echo "$GOV_WAS" >"$GOV"
}
trap RESTORE EXIT
trap 'exit 1' INT TERM HUP

command -v STOP_MUSIC >/dev/null 2>&1 && STOP_MUSIC
echo app >/tmp/act_go
command -v SET_VAR >/dev/null 2>&1 && SET_VAR "system" "foreground_process" "love"

export HOME="$APP_DIR"
export XDG_DATA_HOME="$APP_DIR/save"
# "retro" names A and B by the label printed on the buttons.
SETUP_SDL_ENVIRONMENT retro
# The device's own libraries come first; bin/fallback only fills the gaps.
export LD_LIBRARY_PATH="$BIN/libs:${LD_LIBRARY_PATH:+$LD_LIBRARY_PATH:}/usr/lib:/lib:$BIN/fallback"
export BL_FULLSCREEN=1
# first run follows the language of the system
BL_LANG="$(GET_VAR "config" "settings/general/language" 2>/dev/null)"
export BL_LANG

chmod +x "$BIN/love" 2>/dev/null
{
    echo "BombLAN $(cat VERSION)  $(uname -mr)  wlan=$WLAN power_save=$PS_WAS governor=$GOV_WAS->$(cat "$GOV")"
    cat /opt/muos/config/system/version 2>/dev/null
    LD_TRACE_LOADED_OBJECTS=1 "$BIN/love" | grep 'not found'
} >"$LOG" 2>&1
"$BIN/love" "$APP_DIR/game" >>"$LOG" 2>&1
