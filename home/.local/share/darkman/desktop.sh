#!/bin/sh
# darkman hook: $1 is "dark" or "light".
# Regenerates the palette files (sway/i3, rofi, dunst, tmux, eww) and reloads
# the programs that do not pick them up by themselves.
#
# Not reloaded here because they switch on their own:
#   - Eww follows darkman through (deflisten theme ...), see ~/.config/eww/eww.scss
#   - tmux follows the terminal's reported theme, see ~/.config/tmux/tmux.conf
#
# The reloads run in parallel and each one is bounded by a timeout: a program
# that hangs must not delay the others, and must not keep this hook alive,
# because darkman starts the next switch's hooks only after all of these exit.
case "$1" in
  dark) darkmode=true ;;
  light) darkmode=false ;;
  *) exit 1 ;;
esac

IPC_TIMEOUT=2

~/.config/theme/apply-theme.sh "$1"
echo "$darkmode" >~/.config/.darkmode

# darkman runs as a systemd user service without SWAYSOCK/I3SOCK, so find the
# IPC socket of the running window manager ourselves.
runtime_dir="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"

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
{ recolor_sway || reload_i3 || true; } &
wait
