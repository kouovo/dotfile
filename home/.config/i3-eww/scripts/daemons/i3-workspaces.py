#!/usr/bin/env python
import i3ipc
import os

# Use the i3-eww daemon for all `eww` CLI calls.
_eww_root = os.environ.get("I3_EWW_ROOT", os.path.expanduser("~/.config/i3-eww"))
os.environ["I3_EWW_ROOT"] = _eww_root
os.environ["PATH"] = os.path.join(_eww_root, "scripts") + os.pathsep + os.environ.get("PATH", "")
import sys

i3 = i3ipc.Connection()

def is_client(node):
    return node.type == "con" and any((
        node.window,
        getattr(node, "window_class", None),
        getattr(node, "window_instance", None),
        getattr(node, "window_role", None),
        getattr(node, "window_properties", None),
    ))

def on_workspace_init(i3, e):
    # when change is "init" the current obj shows which ws was initialized
    os.system("eww update ws%s=''" % (e.current.name))

def on_workspace_empty(i3, e):
    # when change is "empty" the current obj shows which ws became empty
    os.system("eww update ws%s='empty'" % (e.current.name))

def on_workspace_focus(i3, e):
    os.system("eww update ws%s='' ws%s='focused'" % (e.old.name, e.current.name))

# TODO: 'urgent' state
# When change is "urgent" the current obj shows which workspace became
# urgent/non-urgent. We can probably get the state from the event itself.

# https://i3wm.org/docs/ipc.html#_workspace_event
# i3.on("workspace", on_workspace)
i3.on("workspace::focus", on_workspace_focus)
i3.on("workspace::empty", on_workspace_empty)
i3.on("workspace::init", on_workspace_init)

# Initial update
workspaces = {i: "empty" for i in range(1, 11)}
focused_workspaces = {ws.num for ws in i3.get_workspaces() if ws.focused}

for ws in i3.get_tree().workspaces():
    has_windows = any(is_client(node) for node in ws.descendants())

    if ws.num not in workspaces:
        continue

    if ws.num in focused_workspaces:
        workspaces[ws.num] = "focused"
    elif has_windows:
        workspaces[ws.num] = ""

os.system("eww update " + " ".join("ws%s='%s'" % (i, state) for i, state in workspaces.items()))

if len(sys.argv) > 1 and sys.argv[1] == "oneshot":
    exit(0)

i3.main()
