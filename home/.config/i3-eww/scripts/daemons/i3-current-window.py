#!/usr/bin/env python3
import os

# Use the i3-eww daemon for all `eww` CLI calls.
_eww_root = os.environ.get("I3_EWW_ROOT", os.path.expanduser("~/.config/i3-eww"))
os.environ["I3_EWW_ROOT"] = _eww_root
os.environ["PATH"] = os.path.join(_eww_root, "scripts") + os.pathsep + os.environ.get("PATH", "")

import json
import subprocess
import sys

import i3ipc

i3 = i3ipc.Connection()

current_title = "Desktop"
current_desc = ""


def set_current_window(con):
    global current_title, current_desc
    if con:
        current_title = con.name or "Untitled"
        current_desc = con.window_class or ""
    else:
        current_title = "Desktop"
        current_desc = ""


def update_eww():
    current_window = {
        "title": current_title,
        "desc": current_desc,
    }
    subprocess.run(["eww", "update", "current-window-json=%s" % json.dumps(current_window)], check=False)


def update_from_focused():
    set_current_window(i3.get_tree().find_focused())
    update_eww()


def on_focus(i3, e):
    set_current_window(e.container)
    update_eww()


def on_title(i3, e):
    if e.container.focused:
        set_current_window(e.container)
        update_eww()


def on_workspace_focus(i3, e):
    update_from_focused()


def on_close(i3, e):
    if e.container.focused:
        update_from_focused()


i3.on("window::focus", on_focus)
i3.on("window::title", on_title)
i3.on("window::close", on_close)
i3.on("workspace::focus", on_workspace_focus)

update_from_focused()

if len(sys.argv) > 1 and sys.argv[1] == "oneshot":
    exit(0)

i3.main()
