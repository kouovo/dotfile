#!/usr/bin/env bash
# Symlink chrome/ and user.js into the default LibreWolf profile,
# and librewolf.overrides.cfg into the LibreWolf config root (global).
set -euo pipefail

SRC="$(cd -- "$(dirname -- "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"

for base in "$HOME/.config/librewolf/librewolf" "$HOME/.librewolf"; do
    [[ -f "$base/profiles.ini" ]] || continue
    # Prefer Default= under [Install*] (the profile actually in use)
    rel="$(awk -F= '/^\[Install/{f=1;next} /^\[/{f=0} f&&$1=="Default"{print $2;exit}' "$base/profiles.ini")"
    [[ -n "$rel" ]] || rel="$(awk -F= '$1=="Path"{print $2;exit}' "$base/profiles.ini")"
    PROFILE="$base/$rel"
    BASE="$base"
    break
done

if [[ -z "${PROFILE:-}" || ! -d "$PROFILE" ]]; then
    echo "LibreWolf profile not found; launch LibreWolf once first" >&2
    exit 1
fi

link() {
    local src=$1 target=$2
    if [[ -e "$target" && ! -L "$target" ]]; then
        mv "$target" "$target.bak.$(date +%s)"
    fi
    ln -sfn "$src" "$target"
    echo "linked $target"
}

echo "profile: $PROFILE"
link "$SRC/librewolf.overrides.cfg" "$BASE/librewolf.overrides.cfg"
for f in chrome user.js; do
    link "$SRC/$f" "$PROFILE/$f"
done
echo "Restart LibreWolf to apply"
