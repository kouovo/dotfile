#!/usr/bin/env python3
"""Feeds (deflisten current-window-json) in windows/bottom-bar.yuck.

Prints {"title": ..., "desc": ...} for the focused window ("Desktop" when no
window is focused), once at start and again whenever it changes.
"""
import json
import sys

import i3ipc


def window_info(con):
    if con is None:
        return {"title": "Desktop", "desc": ""}
    return {
        "title": con.name or "Untitled",
        "desc": con.app_id or con.window_class or "",
    }


def main():
    i3 = i3ipc.Connection()
    last = None

    def emit(con):
        nonlocal last
        line = json.dumps(window_info(con))
        if line != last:
            print(line, flush=True)
            last = line

    def emit_focused(*_):
        emit(i3.get_tree().find_focused())

    def on_focus(_, e):
        emit(e.container)

    def on_title(_, e):
        if e.container.focused:
            emit(e.container)

    def on_close(_, e):
        if e.container.focused:
            emit_focused()

    i3.on("window::focus", on_focus)
    i3.on("window::title", on_title)
    i3.on("window::close", on_close)
    i3.on("workspace::focus", emit_focused)

    emit_focused()
    i3.main()


if __name__ == "__main__":
    try:
        main()
    except BrokenPipeError:
        # Eww closed our stdout (daemon stopped); exit quietly.
        sys.exit(0)
