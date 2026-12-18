#!/usr/bin/env bash
# Feeds (deflisten charger) in globals.yuck: prints "true" while AC power is
# online and "false" otherwise, once at start and again on every change.
# udev reports power_supply changes immediately and, unlike acpi_listen, does
# not depend on acpid running.

file=$(find /sys/class/power_supply/A*/online | head -n 1)
last=

update() {
    local online=false
    [[ "$(<"$file")" == 1 ]] && online=true
    if [[ "$online" != "$last" ]]; then
        echo "$online"
        last=$online
    fi
}

update
udevadm monitor --udev --subsystem-match=power_supply | while read -r _; do
    update
done
