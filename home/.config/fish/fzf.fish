# fzf colors follow the terminal's light/dark theme: fish keeps
# $fish_terminal_color_theme up to date (the terminal reports switches, also
# through tmux), and fzf reads its options from ~/.config/fzf/<theme>.opts.
# tmux points FZF_DEFAULT_OPTS_FILE at the same files for its own run-shell
# scripts (see tmux/conf/palette.conf).
function _fzf_follow_color_theme --on-variable fish_terminal_color_theme
    set -l theme dark # also for "unknown" (terminal did not report yet)
    test "$fish_terminal_color_theme" = light; and set theme light
    set -gx FZF_DEFAULT_OPTS_FILE $HOME/.config/fzf/$theme.opts
end
_fzf_follow_color_theme

# Colors used to be pushed as a universal FZF_DEFAULT_OPTS by a darkman hook.
# It would add stale colors on top of the file, so drop it (and any inherited
# copy).
set -qU FZF_DEFAULT_OPTS; and set -eU FZF_DEFAULT_OPTS
set -eg FZF_DEFAULT_OPTS 2>/dev/null
