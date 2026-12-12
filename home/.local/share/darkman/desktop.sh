#!/bin/sh
# darkman hook: $1 is "dark" or "light".
# Regenerates the palette files (sway/i3, rofi, dunst, tmux, eww) and reloads
# the programs that do not pick them up by themselves.
#
# Not reloaded here because they switch on their own:
#   - Eww follows darkman through (deflisten theme ...), see ~/.config/eww/eww.scss
#   - tmux follows the terminal's reported theme, see ~/.config/tmux/tmux.conf
case "$1" in
  dark) darkmode=true ;;
  light) darkmode=false ;;
  *) exit 1 ;;
esac

~/.config/theme/apply-theme.sh "$1"
echo "$darkmode" >~/.config/.darkmode

if command -v dunstctl >/dev/null 2>&1; then
  dunstctl reload >/dev/null 2>&1 || true
fi

# darkman runs as a systemd user service without SWAYSOCK/I3SOCK, so find the
# IPC socket of the running window manager ourselves.
runtime_dir="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
if command -v swaymsg >/dev/null 2>&1; then
  for sock in ${SWAYSOCK:-} $(ls -t "$runtime_dir"/sway-ipc.*.sock 2>/dev/null); do
    [ -S "$sock" ] || continue
    if swaymsg -s "$sock" reload >/dev/null 2>&1; then
      exit 0
    fi
  done
fi

# i3 is the X11 counterpart of Sway.
if command -v i3-msg >/dev/null 2>&1; then
  for sock in $(ls -t "$runtime_dir"/i3/ipc-socket.* 2>/dev/null); do
    [ -S "$sock" ] || continue
    if i3-msg -s "$sock" reload >/dev/null 2>&1; then
      exit 0
    fi
  done
fi
