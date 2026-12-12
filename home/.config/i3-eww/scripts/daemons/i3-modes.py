#!/usr/bin/env python
import i3ipc
import os

# Use the i3-eww daemon for all `eww` CLI calls.
_eww_root = os.environ.get("I3_EWW_ROOT", os.path.expanduser("~/.config/i3-eww"))
os.environ["I3_EWW_ROOT"] = _eww_root
os.environ["PATH"] = os.path.join(_eww_root, "scripts") + os.pathsep + os.environ.get("PATH", "")

eww_manage=os.path.join(_eww_root, "scripts", "manage")

i3 = i3ipc.Connection()

def on_mode(i3, e):
    # 'default' means no mode is active
    # We also ignore modes that start with underscore
    if e.change == 'default' or e.change[:1] == '_':
        os.system(f"{eww_manage} hide mode-indicator")
    elif e.change[:1] != '_':
        os.system(f"eww update mode-current='{e.change}' && {eww_manage} show mode-indicator")

i3.on("mode", on_mode)

# For filtering per mode this could work too.
# def on_mode_apps(i3, e):
#     print('aaaaaaaaapps')
# i3.on("mode::apps", on_mode_apps)

i3.main()
