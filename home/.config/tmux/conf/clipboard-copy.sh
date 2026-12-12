#!/usr/bin/env bash
set -u
set -o pipefail

# macOS: the system clipboard is always pbcopy.
if [[ "$(uname -s)" == Darwin ]]; then
	exec pbcopy
fi

wayland_ready=false
if [[ -n "${WAYLAND_DISPLAY:-}" ]]; then
	wayland_socket="$WAYLAND_DISPLAY"
	if [[ "$wayland_socket" != /* ]]; then
		wayland_socket="${XDG_RUNTIME_DIR:-}/$wayland_socket"
	fi
	if [[ -S "$wayland_socket" ]]; then
		wayland_ready=true
	fi
fi

# Prefer the compositor matching the current session. This avoids selecting a
# stale Wayland socket when running an X11 session with wl-copy installed.
if [[ "${XDG_SESSION_TYPE:-}" != "x11" && "$wayland_ready" == true ]] && command -v wl-copy >/dev/null 2>&1; then
	exec wl-copy
fi

if [[ -n "${DISPLAY:-}" ]] && command -v xclip >/dev/null 2>&1; then
	exec xclip -selection clipboard
fi

# Fall back to Wayland when the session type is unavailable but its socket is
# valid, then to xsel for X11 installations without xclip.
if [[ "$wayland_ready" == true ]] && command -v wl-copy >/dev/null 2>&1; then
	exec wl-copy
fi

if [[ -n "${DISPLAY:-}" ]] && command -v xsel >/dev/null 2>&1; then
	exec xsel --clipboard --input
fi

printf '%s\n' 'No usable clipboard backend found (need pbcopy, wl-copy, xclip, or xsel).' >&2
exit 1
