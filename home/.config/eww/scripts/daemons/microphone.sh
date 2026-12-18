#!/usr/bin/env bash
# Feeds (deflisten microphone) in globals.yuck: prints "on" or "off" for the
# default source once at start and again whenever it changes.

last_source=$(pactl get-default-source)
last_status=

notify_source_change() {
    local source="$1" device
    device=$(pactl list sources | awk '/Name: '"$source"'/{nr[NR+1]}; NR in nr {print substr($0, index($0, $2))}')
    notify-send.sh -R /tmp/recording-device-notification --urgency low "Recording device" "$device"
}

update() {
    local source status
    source=$(pactl get-default-source)
    if [[ "$(pactl get-source-mute "$source")" == *"Mute: yes"* ]]; then
        status=off
    else
        status=on
    fi

    if [[ "$source" != "$last_source" ]]; then
        notify_source_change "$source"
        last_source=$source
    fi

    if [[ "$status" != "$last_status" ]]; then
        echo "$status"
        last_status=$status
    fi
}

# Eww does not restart a deflisten command that exits, so reconnect when the
# audio server goes away (e.g. a PipeWire restart).
while true; do
    update
    LANG=C pactl subscribe 2>/dev/null | grep --line-buffered "source #" | while read -r _; do
        update
    done
    sleep 1
done
