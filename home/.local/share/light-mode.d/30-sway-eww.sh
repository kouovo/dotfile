#!/bin/sh
~/.config/theme/apply-theme.sh light

pkill -HUP dunst
echo light >~/.cache/theme-mode
runtime_dir="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
sway_socket="${SWAYSOCK:-}"
if [ -z "$sway_socket" ] || [ ! -S "$sway_socket" ]; then
  sway_socket="$(ls -t "$runtime_dir"/sway-ipc.*.sock 2>/dev/null | head -n 1)"
fi
sway_reloaded=false
i3_reloaded=false
if [ -n "$sway_socket" ] && [ -S "$sway_socket" ] && command -v swaymsg >/dev/null 2>&1; then
  if swaymsg -s "$sway_socket" reload >/dev/null 2>&1; then
    sway_reloaded=true
  fi
fi

# i3 is the X11 counterpart of Sway. Its systemd service has no DISPLAY,
# so discover and address the IPC socket directly instead of relying on I3SOCK.
if [ "$sway_reloaded" = false ] && command -v i3-msg >/dev/null 2>&1; then
  i3_socket="$(ls -t "$runtime_dir"/i3/ipc-socket.* 2>/dev/null | head -n 1)"
  if [ -n "$i3_socket" ] && [ -S "$i3_socket" ] \
      && i3-msg -s "$i3_socket" -t get_version >/dev/null 2>&1; then
    if i3-msg -s "$i3_socket" reload >/dev/null 2>&1; then
      i3_reloaded=true
    fi
  fi
fi

echo false >~/.config/.darkmode
tmux source-file ~/.config/tmux/tmux.conf

# Refresh the Eww instance belonging to the active window manager.
if [ "$sway_reloaded" = true ] && [ -x ~/.config/eww/scripts/daemons-force-update ]; then
  sh ~/.config/eww/scripts/daemons-force-update
elif [ "$i3_reloaded" = true ] && [ -x ~/.config/i3-eww/scripts/daemons-force-update ]; then
  sh ~/.config/i3-eww/scripts/daemons-force-update
fi
