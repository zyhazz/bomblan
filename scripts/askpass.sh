#!/bin/sh
# Called by ssh when SSHPASS is set (see deploy.sh); more reliable than sshpass
# with several connections at once.
printf '%s\n' "$SSHPASS"
