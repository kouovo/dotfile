#!/bin/sh
# Usage: onchange.sh <name> <files...> -- <command...>
# Runs <command> only if the hash of <files...> differs from the last successful run.
# Force a rerun: rm ~/.local/state/dotfiles/<name>.sha256
set -eu
name=$1; shift
files=""
while [ "$1" != "--" ]; do files="$files $1"; shift; done
shift
state="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles"
mkdir -p "$state"
# shellcheck disable=SC2086
new=$(cat $files | { sha256sum 2>/dev/null || shasum -a 256; } | cut -d' ' -f1)
old=$(cat "$state/$name.sha256" 2>/dev/null || true)
if [ "$new" = "$old" ]; then
    echo "==> [$name] unchanged, skipping"
    exit 0
fi
echo "==> [$name] running: $*"
"$@"
echo "$new" > "$state/$name.sha256"
