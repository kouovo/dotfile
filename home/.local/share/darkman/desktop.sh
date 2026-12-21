#!/bin/sh
# darkman hook: $1 is "dark" or "light".
# Regenerates the palette files (sway/i3, rofi, dunst, tmux, eww) and reloads
# the programs that do not pick them up by themselves.
#
# Not reloaded here because they switch on their own:
#   - tmux follows the terminal's reported theme, see ~/.config/tmux/tmux.conf
#   - kitty follows the OS color scheme through its *.auto.conf files
#
# Reloaded here:
#   - Eww: apply-theme.sh writes the active mode into the generated
#     colors.yuck, then Eww reloads its config. A bar restarted around a mode
#     switch (e.g. after suspend/resume) therefore always gets the new palette
#     and does not depend on darkman's control socket staying reachable.
#   - Neovim: every listening instance gets 'background' set over its RPC
#     socket, which triggers ColorScheme and reloads its colorscheme. This also
#     covers instances started before the Signal autocmd existed and does not
#     depend on the terminal forwarding DEC 2031. SIGUSR1 is still sent as a
#     fallback for instances without an RPC socket.
#
# The reloads run in parallel and each one is bounded by a timeout: a program
# that hangs must not delay the others, and must not keep this hook alive,
# because darkman starts the next switch's hooks only after all of these exit.
mode="$1"
case "$mode" in
  dark) darkmode=true ;;
  light) darkmode=false ;;
  *) exit 1 ;;
esac

IPC_TIMEOUT=2

~/.config/theme/apply-theme.sh "$mode"
echo "$darkmode" >~/.config/.darkmode

if command -v pkill >/dev/null 2>&1; then
  pkill -USR1 -x nvim 2>/dev/null || true
fi

# darkman runs as a systemd user service without SWAYSOCK/I3SOCK, so find the
# IPC socket of the running window manager ourselves.
runtime_dir="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"

reload_eww() {
  command -v eww >/dev/null 2>&1 || return 1
  timeout "$IPC_TIMEOUT" eww reload >/dev/null 2>&1 || true
  # i3-eww has its own daemon and config directory; only poke it when it runs
  # so machines on Sway do not pay the connect timeout or log an error.
  if command -v pgrep >/dev/null 2>&1 &&
    pgrep -f -- "--config $HOME/.config/i3-eww" >/dev/null 2>&1; then
    timeout "$IPC_TIMEOUT" "$HOME/.config/i3-eww/scripts/eww" reload >/dev/null 2>&1 || true
  fi
}

reload_nvim() {
  command -v nvim >/dev/null 2>&1 || return 1
  for sock in "$runtime_dir"/nvim.*.0; do
    [ -S "$sock" ] || continue
    timeout "$IPC_TIMEOUT" nvim --clean --headless --server "$sock" \
      --remote-expr "execute('set background=$mode')" >/dev/null 2>&1 &
  done
  wait
}

# Sway takes the new window colors as runtime commands; a full reload would
# re-run the whole config (outputs, inputs, exec_always) and stall the screen.
recolor_sway() {
  command -v swaymsg >/dev/null 2>&1 || return 1
  colors="$(grep '^client\.' ~/.config/sway/client-colors | paste -sd ';')"
  for sock in ${SWAYSOCK:-} $(ls -t "$runtime_dir"/sway-ipc.*.sock 2>/dev/null); do
    [ -S "$sock" ] || continue
    timeout "$IPC_TIMEOUT" swaymsg -s "$sock" "$colors" >/dev/null 2>&1 && return 0
  done
  return 1
}

# i3 is the X11 counterpart of Sway; its colors come from a reload.
reload_i3() {
  command -v i3-msg >/dev/null 2>&1 || return 1
  for sock in $(ls -t "$runtime_dir"/i3/ipc-socket.* 2>/dev/null); do
    [ -S "$sock" ] || continue
    timeout "$IPC_TIMEOUT" i3-msg -s "$sock" reload >/dev/null 2>&1 && return 0
  done
  return 1
}

if command -v dunstctl >/dev/null 2>&1; then
  timeout "$IPC_TIMEOUT" dunstctl reload >/dev/null 2>&1 &
fi
reload_eww &
reload_nvim &
{ recolor_sway || reload_i3 || true; } &
wait
