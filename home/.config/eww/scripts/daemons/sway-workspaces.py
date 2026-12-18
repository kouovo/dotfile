#!/usr/bin/env python
"""Feeds (deflisten workspaces) in windows/workspaces.yuck.

Prints a JSON array of 10 strings, one per workspace 1..10: "focused", ""
(has windows) or "empty".  The whole state is re-read from Sway on every
relevant event, so a line is always complete and never depends on history.
"""
import json
import sys

import i3ipc

WORKSPACE_COUNT = 10


def is_client(node):
    return node.type == "con" and any((
        node.window,
        getattr(node, "app_id", None),
        getattr(node, "window_class", None),
        getattr(node, "window_instance", None),
        getattr(node, "window_role", None),
        getattr(node, "window_properties", None),
    ))


def workspace_states(tree, focused_nums):
    """Return the indicator class for workspaces 1..WORKSPACE_COUNT."""
    states = ["empty"] * WORKSPACE_COUNT
    for ws in tree.workspaces():
        if not 1 <= ws.num <= WORKSPACE_COUNT:
            continue
        if ws.num in focused_nums:
            states[ws.num - 1] = "focused"
        elif any(is_client(node) for node in ws.descendants()):
            states[ws.num - 1] = ""
    return states


def main():
    i3 = i3ipc.Connection()
    last = None

    def emit(*_):
        nonlocal last
        focused_nums = {ws.num for ws in i3.get_workspaces() if ws.focused}
        line = json.dumps(workspace_states(i3.get_tree(), focused_nums))
        if line != last:
            print(line, flush=True)
            last = line

    i3.on("workspace", emit)
    i3.on("window::new", emit)
    i3.on("window::close", emit)
    i3.on("window::move", emit)

    emit()
    i3.main()


if __name__ == "__main__":
    try:
        main()
    except BrokenPipeError:
        # Eww closed our stdout (daemon stopped); exit quietly.
        sys.exit(0)
