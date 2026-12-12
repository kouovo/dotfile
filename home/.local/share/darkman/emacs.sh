#!/bin/sh
# darkman hook: $1 is "dark" or "light".
# Tell a running Emacs to switch the koda theme (no-op when Emacs is not running).
case "$1" in dark | light) ;; *) exit 1 ;; esac
command -v emacsclient >/dev/null 2>&1 || exit 0
emacsclient --no-wait --eval "(when (fboundp (quote +koda/set)) (+koda/set (quote $1)))" >/dev/null 2>&1 || true
