#!/usr/bin/env bash
# fzf picker over every window of every session, path first so a window can be
# found by its directory (replaces sesh on prefix+Space).
#   enter   switch to the window (or open a new session in the zoxide dir)
#   ctrl-x  list zoxide dirs instead; ctrl-w back to windows
#   ctrl-k  kill the selected window
# Each line is "<target>\t<display>"; target is "$session_id:@window_id" or "dir:<path>".

self=$(realpath "$0")

# AI agent process names to detect (matched against ps comm)
agents='pi agy claude codex gemini opencode'

# "<window_id>\t<agent,...>" for every window with an agent running in any of its panes
list_agents() {
    awk -v names="$agents" '
    BEGIN { n = split(names, a, " "); for (i = 1; i <= n; i++) want[a[i]] = 1 }
    FNR == NR { kids[$2] = kids[$2] " " $1; comm[$1] = $3; next }
    function walk(pid, win,    k, c, i) {
        if ((pid in comm) && (comm[pid] in want) && !seen[win, comm[pid]]++)
            found[win] = found[win] (found[win] == "" ? "" : ",") comm[pid]
        c = split(kids[pid], k, " ")
        for (i = 1; i <= c; i++) walk(k[i], win)
    }
    { walk($2, $1) }
    END { for (w in found) printf "%s\t%s\n", w, found[w] }
    ' <(ps -eo pid=,ppid=,comm=) <(tmux list-panes -a -F '#{window_id} #{pane_pid}')
}

list_windows() {
    local now cur
    now=$(date +%s)
    # window of the client that opened the popup
    cur=$(tmux display -p '#{session_id}:#{window_id}')
    tmux list-windows -a -F '#{session_id}:#{window_id}	#{session_name}	#{window_index}	#{window_name}	#{window_flags}	#{pane_current_path}	#{window_panes}	#{window_activity}	#{window_bell_flag}	#{window_activity_flag}' |
        awk -F '\t' -v now="$now" -v home="$HOME" -v cur="$cur" -v agentfile=<(list_agents) '
    BEGIN { while ((getline l < agentfile) > 0) { split(l, x, "\t"); ag[x[1]] = x[2] } }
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
            split(f[1], id, ":")
            if (id[2] in ag) name = name " \033[35m[" ag[id[2]] "]\033[0m"  # agents: magenta
            if (f[1] == cur) name = name " \033[1;32m(here)\033[0m"         # own window: green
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
    # drop the pane's own background colours so the preview section bg shows through
    *) tmux capture-pane -ep -t "$1" | perl -pe '
        s/\e\[([\d;]*)m/my @p = split ";", $1, -1; my @o;
            while (@p) { my $c = shift @p;
                if ($c eq "48") { my $m = shift @p; splice @p, 0, ($m eq "5" ? 1 : 3) }
                elsif ($c !~ m{^(4[0-7]|10[0-7])$}) { push @o, $c } }
            (@o || $1 eq "") ? "\e[" . join(";", @o) . "m" : ""/ge' ;;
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
# Borderless look: the popup has no frame (-B in keybind.conf) and each fzf
# section gets its own background instead of a line. "block" borders are drawn
# as solid cells in the border colour, so matching them to the section bg turns
# them into plain padding. Shades are derived from the terminal bg (@picker_bg).
base=$(tmux show -gqv @picker_bg)
# shade <#rrggbb> <percent>: move towards white on dark bgs, towards black on light ones
shade() {
    local h=${1#\#} r g b t
    r=$((16#${h:0:2})) g=$((16#${h:2:2})) b=$((16#${h:4:2}))
    if (((r * 299 + g * 587 + b * 114) / 1000 > 128)); then t=0; else t=255; fi
    printf '#%02x%02x%02x' $((r + (t - r) * $2 / 100)) $((g + (t - g) * $2 / 100)) $((b + (t - b) * $2 / 100))
}
colors=
if [[ $base =~ ^#[0-9a-fA-F]{6}$ ]]; then
    in_bg=$(shade "$base" 6) list_bg=$(shade "$base" 2) pv_bg=$(shade "$base" 3) cur_bg=$(shade "$base" 10)
    colors="input-bg:$in_bg,input-border:$in_bg,header-bg:$in_bg,header-border:$in_bg"
    colors+=",list-bg:$list_bg,list-border:$list_bg,gutter:$list_bg,bg+:$cur_bg"
    colors+=",preview-bg:$pv_bg,preview-border:$pv_bg"
fi

list_windows | fzf \
    ${hl:+--color "hl:$hl,hl+:$hl"} \
    ${colors:+--color "$colors"} \
    --input-border block --list-border block --header-border block --no-scrollbar \
    --ansi --cycle --scheme path --delimiter '\t' --with-nth 2.. \
    --prompt 'window> ' \
    --header 'C-z:zoxide  C-w:windows  C-x:kill  ?:preview' \
    --preview "$self --preview {1}" --preview-window 'right,50%,border-block' \
    --bind '?:toggle-preview' \
    --bind "ctrl-z:change-prompt(zoxide> )+reload($self --dirs)" \
    --bind "ctrl-w:change-prompt(window> )+reload($self --windows)" \
    --bind "ctrl-x:execute-silent(tmux kill-window -t {1})+reload($self --windows)" \
    --bind "enter:become($self --go {1})"
