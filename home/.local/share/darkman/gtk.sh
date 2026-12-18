#!/bin/sh
# darkman hook: $1 is "dark" or "light".
# GTK3 has no color-scheme setting, so it needs the dark/light theme name.
# color-scheme is also written for programs that read GSettings directly instead
# of the portal (where darkman provides it).
# Kitty auto-switches via *.auto.conf files, no manual set-colors needed.
case "$1" in
  dark) gtk_theme=adw-gtk3-dark scheme=prefer-dark ;;
  light) gtk_theme=adw-gtk3 scheme=prefer-light ;;
  *) exit 1 ;;
esac
gsettings set org.gnome.desktop.interface gtk-theme "$gtk_theme"
gsettings set org.gnome.desktop.interface color-scheme "$scheme"
