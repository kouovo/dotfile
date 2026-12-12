#!/usr/bin/env bash
# Manage API keys in 1Password and the local ~/.config/env/secrets.env cache.
#
#   scripts/secrets.sh pull   1Password -> ~/.config/env/secrets.env (via secrets.env.tpl)
#   scripts/secrets.sh push   ~/.config/env/secrets.env -> 1Password item, and
#                             regenerate secrets.env.tpl from its keys
#
# All keys live as concealed fields of one item (default: "dotfiles-env" in
# vault "Private"); override with DOTFILES_OP_VAULT / DOTFILES_OP_ITEM.
set -euo pipefail
cd "$(dirname "$0")/.."

readonly VAULT="${DOTFILES_OP_VAULT:-Private}"
readonly ITEM="${DOTFILES_OP_ITEM:-dotfiles-env}"
readonly TPL=secrets.env.tpl
readonly OUT="$HOME/.config/env/secrets.env"

command -v op >/dev/null 2>&1 || { echo "Error: 1Password CLI (op) is not installed." >&2; exit 1; }

# KEY=VALUE lines of a file, skipping comments and blank lines.
entries() { grep -Ev '^[[:space:]]*(#|$)' "$1"; }

pull() {
    mkdir -p "$(dirname "$OUT")"
    umask 077
    op inject --force --in-file "$TPL" --out-file "$OUT"
    chmod 600 "$OUT"
    echo "==> Wrote $OUT"
}

push() {
    [[ -r $OUT ]] || { echo "Error: $OUT not found." >&2; exit 1; }
    local -a fields=()
    local line key
    while IFS= read -r line; do
        key=${line%%=*}
        fields+=("$key[concealed]=${line#*=}")
    done < <(entries "$OUT")

    if op item get "$ITEM" --vault "$VAULT" >/dev/null 2>&1; then
        op item edit "$ITEM" --vault "$VAULT" "${fields[@]}" >/dev/null
        echo "==> Updated 1Password item $VAULT/$ITEM (${#fields[@]} fields)"
    else
        op item create --vault "$VAULT" --category "Secure Note" --title "$ITEM" "${fields[@]}" >/dev/null
        echo "==> Created 1Password item $VAULT/$ITEM (${#fields[@]} fields)"
    fi

    {
        echo "# Template for 'op inject' (scripts/secrets.sh pull). Safe to commit:"
        echo "# it only contains 1Password references, not the secrets themselves."
        while IFS= read -r line; do
            key=${line%%=*}
            printf '%s={{ op://%s/%s/%s }}\n' "$key" "$VAULT" "$ITEM" "$key"
        done < <(entries "$OUT")
    } >"$TPL"
    echo "==> Regenerated $TPL"
}

case "${1:-}" in
    pull) pull ;;
    push) push ;;
    *) echo "Usage: $0 {pull|push}" >&2; exit 2 ;;
esac
