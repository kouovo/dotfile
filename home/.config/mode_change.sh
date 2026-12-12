#!/bin/bash

# Accept a boolean parameter and write it to .darkmode file
echo "$1" >~/.config/.darkmode

tmux source-file ~/.config/tmux/tmux.conf

# Reload tmux
