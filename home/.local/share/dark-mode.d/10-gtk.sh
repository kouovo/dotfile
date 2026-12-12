#!/bin/sh
# xdg-desktop-portal is not running (graphical-session.target inactive on Sway),
# so darkman can't provide color-scheme through the portal. Set it directly here.
# Kitty auto-switches via *.auto.conf files, no manual set-colors needed.
gsettings set org.gnome.desktop.interface gtk-theme 'adw-gtk3-dark'
gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark'
# GTK 3.0
# mkdir -p ~/.config/gtk-3.0
# if grep -q "gtk-application-prefer-dark-theme" ~/.config/gtk-3.0/settings.ini 2>/dev/null; then
#   sed -i 's/gtk-application-prefer-dark-theme=.*/gtk-application-prefer-dark-theme=1/' ~/.config/gtk-3.0/settings.ini
#
# else
#   echo "gtk-application-prefer-dark-theme=1" >>~/.config/gtk-3.0/settings.ini
# fi
#
# # GTK 4.0
# mkdir -p ~/.config/gtk-4.0
# if grep -q "gtk-application-prefer-dark-theme" ~/.config/gtk-4.0/settings.ini 2>/dev/null; then
#   sed -i 's/gtk-application-prefer-dark-theme=.*/gtk-application-prefer-dark-theme=1/' ~/.config/gtk-4.0/settings.ini
# else
#   echo "gtk-application-prefer-dark-theme=1" >>~/.config/gtk-4.0/settings.ini
# fi

fish -c 'set -Ux FZF_DEFAULT_OPTS "
  --highlight-line \
  --info=inline-right \
  --ansi \
  --layout=reverse \
  --border=none \
  --color=bg+:#272727 \
  --color=bg:#101010 \
  --color=border:#ffffff \
  --color=fg:#b0b0b0 \
  --color=fg+:#ffffff \
  --color=gutter:#101010 \
  --color=header:#ffffff \
  --color=hl+:#d9ba73 \
  --color=hl:#d9ba73 \
  --color=info:#50585d \
  --color=marker:#ff7676 \
  --color=pointer:#ffffff \
  --color=prompt:#ffffff \
  --color=query:#b0b0b0:regular \
  --color=scrollbar:#b0b0b0 \
  --color=separator:#ffffff \
  --color=spinner:#50585d \
"'
