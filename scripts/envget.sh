#!/bin/sh
# Print the value of KEY from home/.config/env/common.env, using the same rules
# as the shell loaders: optional surrounding double quotes, $HOME / ${HOME} expanded.
# Used by the dotter hooks, which run before any shell has loaded the env files.
#   scripts/envget.sh OBSIDIAN_VAULT
set -eu
key=$1
file="$(dirname "$0")/../home/.config/env/common.env"
sed -n "s/^$key=//p" "$file" | tail -n 1 \
    | sed -e 's/^"\(.*\)"$/\1/' -e "s#\${HOME}#$HOME#g" -e "s#\$HOME#$HOME#g"
