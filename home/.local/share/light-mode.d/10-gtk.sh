#!/bin/sh
# xdg-desktop-portal is not running (graphical-session.target inactive on Sway),
# so darkman can't provide color-scheme through the portal. Set it directly here.
# Kitty auto-switches via *.auto.conf files, no manual set-colors needed.
gsettings set org.gnome.desktop.interface gtk-theme 'adw-gtk3'
gsettings set org.gnome.desktop.interface color-scheme 'prefer-light'

# GTK 3.0
# mkdir -p ~/.config/gtk-3.0
# if grep -q "gtk-application-prefer-dark-theme" ~/.config/gtk-3.0/settings.ini 2>/dev/null; then
#   sed -i 's/gtk-application-prefer-dark-theme=.*/gtk-application-prefer-dark-theme=0/' ~/.config/gtk-3.0/settings.ini
# else
#   echo "gtk-application-prefer-dark-theme=0" >>~/.config/gtk-3.0/settings.ini
# fi
#
# # GTK 4.0
# mkdir -p ~/.config/gtk-4.0
# if grep -q "gtk-application-prefer-dark-theme" ~/.config/gtk-4.0/settings.ini 2>/dev/null; then
#   sed -i 's/gtk-application-prefer-dark-theme=.*/gtk-application-prefer-dark-theme=0/' ~/.config/gtk-4.0/settings.ini
# else
#   echo "gtk-application-prefer-dark-theme=0" >>~/.config/gtk-4.0/settings.ini
# fi

fish -c 'set -Ux FZF_DEFAULT_OPTS "
  --highlight-line \
  --info=inline-right \
  --ansi \
  --layout=reverse \
  --border=none \
  --color=bg+:#ebebeb \
  --color=bg:#faf9f5 \
  --color=border:#000000 \
  --color=fg:#3d3d3d \
  --color=fg+:#000000 \
  --color=gutter:#faf9f5 \
  --color=header:#000000 \
  --color=hl+:#b07700 \
  --color=hl:#b07700 \
  --color=info:#969ba5 \
  --color=marker:#ca0043 \
  --color=pointer:#000000 \
  --color=prompt:#000000 \
  --color=query:#101010:regular \
  --color=scrollbar:#000000 \
  --color=separator:#000000 \
  --color=spinner:#969ba5 \
"'
