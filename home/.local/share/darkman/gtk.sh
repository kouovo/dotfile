#!/bin/sh
# darkman hook: $1 is "dark" or "light".
# xdg-desktop-portal is not running (graphical-session.target inactive on Sway),
# so darkman can't provide color-scheme through the portal. Set it directly here.
# Kitty auto-switches via *.auto.conf files, no manual set-colors needed.
case "$1" in
  dark) gtk_theme=adw-gtk3-dark scheme=prefer-dark ;;
  light) gtk_theme=adw-gtk3 scheme=prefer-light ;;
  *) exit 1 ;;
esac
gsettings set org.gnome.desktop.interface gtk-theme "$gtk_theme"
gsettings set org.gnome.desktop.interface color-scheme "$scheme"
