#!/usr/bin/env bash

# called by the dark-mode-notify daemon.

set -e
SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)

# export PYENV_ROOT="$HOME/.pyenv"
# command -v pyenv >/dev/null || export PATH="$PYENV_ROOT/bin:$PATH:/usr/local/bin:/usr/bin:/opt/homebrew/bin"
# eval "$(pyenv init -)"
# pyenv shell 3.10.0
# if ! [ $? -eq 0 ]; then
#   echo "missing python 3.10.0"
#   exit 0
# fi

echo "mode is: $DARKMODE"
if [ "$DARKMODE" = "1" ]; then
  echo "true" >~/.config/.darkmode
else
  echo "false" >~/.config/.darkmode
fi

# Poke running nvim instances: their Signal autocmd reloads the colorscheme
# from ~/.config/.darkmode (same fallback as the Linux darkman hook).
pkill -USR1 -x nvim 2>/dev/null || true

python3 "$SCRIPT_DIR/color_mode.py"
