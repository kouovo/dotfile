#!/usr/bin/env bash
# fzf picker over every window of every session, path first so a window can be
# found by its directory (replaces sesh on prefix+Space).
#   enter   switch to the window (or open a new session in the zoxide dir)
#   ctrl-x  list zoxide dirs instead; ctrl-w back to windows
#   ctrl-k  kill the selected window
# Each line is "<target>\t<display>"; target is "$session_id:@window_id" or "dir:<path>".

self=$(realpath "$0")

list_windows() {
    local now
    now=$(date +%s)
    tmux list-windows -a -F '#{session_id}:#{window_id}	#{session_name}	#{window_index}	#{window_name}	#{window_flags}	#{pane_current_path}	#{window_panes}	#{window_activity}	#{window_bell_flag}	#{window_activity_flag}' |
        awk -F '\t' -v now="$now" -v home="$HOME" '
    function idle(s) { s = now - s; if (s < 60) return ""; if (s < 3600) return int(s/60) "m"; if (s < 86400) return int(s/3600) "h"; return int(s/86400) "d" }
    {
        path = $6; if (index(path, home) == 1) path = "~" substr(path, length(home) + 1)
        p[NR] = path; line[NR] = $0
        if (length(path) > w) w = length(path)
    }
    END {
        if (w > 60) w = 60
        for (i = 1; i <= NR; i++) {
            split(line[i], f, "\t")
            flags = f[5]; gsub(/[-#!]/, "", flags)
            name = f[4]
            if (f[9] == "1") name = "\033[1;31m" name "\033[0m"        # bell: red bold
            else if (f[10] == "1") name = "\033[1m" name "\033[0m"     # activity: bold
            meta = f[2] ":" f[3]
            if (f[7] > 1) meta = meta "  " f[7] " panes"
            t = idle(f[8]); if (t != "") meta = meta "  " t
            printf "%s\t%-*s  %s\033[90m%s  %s\033[0m\n", f[1], w, p[i], name, flags, meta
        }
    }'
}

list_dirs() {
    zoxide query -l | awk -v home="$HOME" '{ p = $0; if (index(p, home) == 1) p = "~" substr(p, length(home) + 1); printf "dir:%s\t%s\n", $0, p }'
}

preview() {
    case $1 in
    dir:*) ls -A --color=always "${1#dir:}" ;;
    *) tmux capture-pane -ep -t "$1" ;;
    esac
}

go() {
    local target=$1
    case $target in
    dir:*)
        target=$(tmux new-session -d -P -F '#{session_id}' -c "${target#dir:}")
        ;;
    esac
    tmux switch-client -t "$target"
}

case $1 in
--windows)
    list_windows
    exit
    ;;
--dirs)
    list_dirs
    exit
    ;;
--preview)
    preview "$2"
    exit
    ;;
--go)
    go "$2"
    exit
    ;;
esac

# match colour = tmux active window colour (set as @picker_hl in skin.conf)
hl=$(tmux show -gqv @picker_hl)

list_windows | fzf \
    ${hl:+--color "hl:$hl,hl+:$hl"} \
    --ansi --cycle --scheme path --delimiter '\t' --with-nth 2.. \
    --prompt 'window> ' --border-label ' windows ' \
    --header 'C-z:zoxide  C-w:windows  C-x:kill  ?:preview' \
    --preview "$self --preview {1}" --preview-window 'right,50%,border-left' \
    --bind '?:toggle-preview' \
    --bind "ctrl-z:change-prompt(zoxide> )+reload($self --dirs)" \
    --bind "ctrl-w:change-prompt(window> )+reload($self --windows)" \
    --bind "ctrl-x:execute-silent(tmux kill-window -t {1})+reload($self --windows)" \
    --bind "enter:become($self --go {1})"
