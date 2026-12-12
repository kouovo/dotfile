# fzf colors are set as a universal FZF_DEFAULT_OPTS by the dark/light mode
# switch scripts (~/.local/share/{dark,light}-mode.d/40-fzf.sh), which also
# write ~/.config/fzf/opts for tmux-fzf-url's bash script.
#
# Clear any inherited (env) copy of FZF_DEFAULT_OPTS so the live universal
# value set by the switch scripts is used; otherwise a stale inherited value
# would shadow it and drift out of sync on mode switch.
if set -qU FZF_DEFAULT_OPTS
    set -eg FZF_DEFAULT_OPTS
end

# A previous setup stored colors in a file + FZF_DEFAULT_OPTS_FILE universal.
# fish doesn't need that (it uses FZF_DEFAULT_OPTS above); drop it so it can't
# go stale. tmux sets its own FZF_DEFAULT_OPTS_FILE via set-environment.
set -eU FZF_DEFAULT_OPTS_FILE 2>/dev/null