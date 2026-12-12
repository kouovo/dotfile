#!/bin/bash

# Accept a boolean parameter and write it to .darkmode file
echo "$1" >~/.config/.darkmode

# tmux follows the terminal's reported theme by itself; no reload needed.
