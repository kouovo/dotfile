#!/usr/bin/env bash
# Feeds (deflisten volume) in globals.yuck: prints the default sink's volume
# percentage once at start and again whenever it changes.  Eww owns this
# process, so every Eww (re)start gets a fresh value instead of the default.

last_sink=$(pactl get-default-sink)
last_volume=

notify_sink_change() {
    local sink="$1" device
    device=$(pactl list sinks | awk '/Name: '"$sink"'/{nr[NR+1]}; NR in nr {print substr($0, index($0, $2))}')
    notify-send.sh -R /tmp/audio-device-notification --urgency low "Audio device" "$device"
}

update() {
    local sink volume
    sink=$(pactl get-default-sink)
    volume=$(pactl get-sink-volume "$sink" | awk '{ str = substr($5, 1, length($5)-1); gsub("%", "", str); print str }')
    [[ "$volume" =~ ^[0-9]+$ ]] || volume=0

    if [[ "$sink" != "$last_sink" ]]; then
        notify_sink_change "$sink"
        last_sink=$sink
    fi

    if [[ "$volume" != "$last_volume" ]]; then
        echo "$volume"
        last_volume=$volume
    fi
}

# Eww does not restart a deflisten command that exits, so reconnect when the
# audio server goes away (e.g. a PipeWire restart).
while true; do
    update
    LANG=C pactl subscribe 2>/dev/null | grep --line-buffered "sink #" | while read -r _; do
        update
    done
    sleep 1
done
