#!/usr/bin/env python
import i3ipc
import os

eww_manage=os.environ['HOME']+"/.config/eww/scripts/manage"

i3 = i3ipc.Connection()

# icomoon (Feather) glyphs shown by the mode indicator; unknown modes fall back
# to the mode name.
mode_icons = {
    'resize': '\ue953',  # maximize-2 (diagonal arrows)
    'move': '\ue961',  # move (four-way arrows)
    'apps': '\ue941',  # grid
    'swap': '\ue975',  # repeat
    'brightness': '\ue983',  # sun
}

def on_mode(i3, e):
    # 'default' means no mode is active
    # We also ignore modes that start with underscore
    if e.change == 'default' or e.change[:1] == '_':
        os.system(f"{eww_manage} hide mode-indicator")
    elif e.change[:1] != '_':
        icon = mode_icons.get(e.change, '')
        os.system(f"eww update mode-current='{e.change}' mode-current-icon='{icon}' && {eww_manage} show mode-indicator")

i3.on("mode", on_mode)

# For filtering per mode this could work too.
# def on_mode_apps(i3, e):
#     print('aaaaaaaaapps')
# i3.on("mode::apps", on_mode_apps)

i3.main()
