#!/usr/bin/env bash
export PATH="${I3_EWW_ROOT:-$HOME/.config/i3-eww}/scripts:$PATH"

org_files=("$HOME/notes/todo.org")

for file in "${org_files[@]}"; do
    if [ ! -f "$file" ]; then
        echo File "$file" does not exist
        exit 1
    fi
done

update() {
    "${I3_EWW_ROOT:-$HOME/.config/i3-eww}/scripts/agenda.py" "${org_files[@]}"
    "${I3_EWW_ROOT:-$HOME/.config/i3-eww}/scripts/cal.py"
}

if [ "$1" == "oneshot" ]; then
    update
    exit
fi

(while (true); do
    update
    sleep 1m
done) &

while true; do
    inotifywait -qq -e modify "${org_files[@]}"
    echo update
    update
done
