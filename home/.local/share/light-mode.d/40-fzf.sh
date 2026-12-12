#!/bin/sh
# Light mode fzf colors.
#
# Two sources, kept in sync by this script:
#   1. ~/.config/fzf/opts file  -> read by tmux-fzf-url's bash script via
#      FZF_DEFAULT_OPTS_FILE (tmux set-environment). bash can't see fish
#      universal vars, so it needs the file.
#   2. FZF_DEFAULT_OPTS universal -> read by fish. Universal vars broadcast
#      to all running fish sessions, so switching is live in fish.
# fzf re-reads both on every invocation, so the switch takes effect immediately.
opts='--highlight-line --info=inline-right --ansi --layout=reverse --border=none --color=bg+:#ebebeb --color=bg:#faf9f5 --color=border:#000000 --color=fg:#3d3d3d --color=fg+:#000000 --color=gutter:#faf9f5 --color=header:#000000 --color=hl+:#b07700 --color=hl:#b07700 --color=info:#969ba5 --color=marker:#ca0043 --color=pointer:#000000 --color=prompt:#000000 --color=query:#101010:regular --color=scrollbar:#000000 --color=separator:#000000 --color=spinner:#969ba5'

file="$HOME/.config/fzf/opts"
printf '%s\n' "$opts" > "$file.tmp" && mv "$file.tmp" "$file"

fish -c "set -Ux FZF_DEFAULT_OPTS -- $opts"