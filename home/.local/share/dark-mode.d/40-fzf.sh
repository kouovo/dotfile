#!/bin/sh
# Dark mode fzf colors.
#
# Two sources, kept in sync by this script:
#   1. ~/.config/fzf/opts file  -> read by tmux-fzf-url's bash script via
#      FZF_DEFAULT_OPTS_FILE (tmux set-environment). bash can't see fish
#      universal vars, so it needs the file.
#   2. FZF_DEFAULT_OPTS universal -> read by fish. Universal vars broadcast
#      to all running fish sessions, so switching is live in fish.
# fzf re-reads both on every invocation, so the switch takes effect immediately.
opts='--highlight-line --info=inline-right --ansi --layout=reverse --border=none --color=bg+:#272727 --color=bg:#101010 --color=border:#ffffff --color=fg:#b0b0b0 --color=fg+:#ffffff --color=gutter:#101010 --color=header:#ffffff --color=hl+:#d9ba73 --color=hl:#d9ba73 --color=info:#50585d --color=marker:#ff7676 --color=pointer:#ffffff --color=prompt:#ffffff --color=query:#b0b0b0:regular --color=scrollbar:#b0b0b0 --color=separator:#ffffff --color=spinner:#50585d'

file="$HOME/.config/fzf/opts"
printf '%s\n' "$opts" > "$file.tmp" && mv "$file.tmp" "$file"

fish -c "set -Ux FZF_DEFAULT_OPTS -- $opts"