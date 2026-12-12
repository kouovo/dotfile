#!/bin/sh
# 通知正在运行的 Emacs 切换 koda 主题（Emacs 没开就什么都不做）
command -v emacsclient >/dev/null 2>&1 || exit 0
emacsclient --no-wait --eval '(when (fboundp (quote +koda/set)) (+koda/set (quote light)))' >/dev/null 2>&1 || true
