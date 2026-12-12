#!/usr/bin/env bash
export PATH="${I3_EWW_ROOT:-$HOME/.config/i3-eww}/scripts:$PATH"
# This script is started by the init script for each eww widget that can accepts
# input.
widget=$1 # Widget name, e.g. lockscreen
sink=$2 # Path to the input sink script

pipe=/tmp/i3-eww-widget-input-pipe-${widget}

[ ! -p $pipe ] && mkfifo $pipe

tail -f $pipe | while IFS= read -r cmd; do
    eval "$cmd"
done
