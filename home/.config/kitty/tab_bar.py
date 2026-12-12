"""Custom Kitty tab bar using Kitty's active theme colors.

The layout is based on the previous tab bar implementation, but it does not
set any foreground/background colors itself. Kitty supplies the colors through
DrawData and the active Kitty theme.
"""

from datetime import datetime, timezone

from kitty.boss import get_boss
from kitty.fast_data_types import Screen, add_timer
from kitty.tab_bar import (
    DrawData,
    ExtraData,
    Formatter,
    TabBarData,
    as_rgb,
    draw_attributed_string,
    draw_title,
)
from kitty.utils import color_as_int


RIGHT_MARGIN = 1
REFRESH_TIME = 15
_refresh_timer_id: int | None = None


def _refresh_tab_bar(_timer_id: int | None) -> None:
    """Refresh the clock without changing Kitty's tab colors."""
    global _refresh_timer_id
    _refresh_timer_id = add_timer(_refresh_tab_bar, REFRESH_TIME, False)

    boss = get_boss()
    for tab_manager in boss.os_window_map.values():
        tab_manager.mark_tab_bar_dirty()


def _ensure_refresh_timer() -> None:
    global _refresh_timer_id
    if _refresh_timer_id is None:
        _refresh_timer_id = add_timer(_refresh_tab_bar, REFRESH_TIME, False)


def _draw_left_status(
    draw_data: DrawData,
    screen: Screen,
    tab: TabBarData,
    before: int,
    max_title_length: int,
    index: int,
    is_last: bool,
) -> int:
    if draw_data.leading_spaces:
        screen.draw(" " * draw_data.leading_spaces)

    draw_title(draw_data, screen, tab, index)
    trailing_spaces = min(max_title_length - 1, draw_data.trailing_spaces)
    max_title_length -= trailing_spaces
    extra = screen.cursor.x - before - max_title_length
    if extra > 0:
        screen.cursor.x -= extra + 1
        screen.draw("…")
    if trailing_spaces:
        screen.draw(" " * trailing_spaces)

    end = screen.cursor.x
    screen.cursor.bold = screen.cursor.italic = False
    screen.cursor.fg = 0
    if not is_last:
        # Use Kitty's inactive tab background instead of a hard-coded color.
        screen.cursor.bg = as_rgb(color_as_int(draw_data.inactive_bg))
        screen.draw(draw_data.sep)
    screen.cursor.bg = 0
    return end


def _draw_right_status(screen: Screen) -> None:
    """Draw the clock with Kitty's default tab-bar foreground/background."""
    draw_attributed_string(Formatter.reset, screen)

    clock = datetime.now().strftime("%H:%M")
    utc = datetime.now(timezone.utc).strftime(" (UTC %H:%M)")
    status = f"{clock}{utc}"
    status_length = RIGHT_MARGIN + len(status)
    draw_spaces = screen.columns - screen.cursor.x - status_length

    # Do not overwrite tab titles when the tab bar is too narrow.
    if draw_spaces <= 0:
        return

    screen.draw(" " * draw_spaces)
    screen.cursor.fg = 0
    screen.cursor.bg = 0
    screen.draw(status)


def draw_tab(
    draw_data: DrawData,
    screen: Screen,
    tab: TabBarData,
    before: int,
    max_title_length: int,
    index: int,
    is_last: bool,
    extra_data: ExtraData,
) -> int:
    _ensure_refresh_timer()

    end = _draw_left_status(
        draw_data,
        screen,
        tab,
        before,
        max_title_length,
        index,
        is_last,
    )

    # The layout pass only measures tabs. Draw the clock during the real pass.
    if is_last and not extra_data.for_layout:
        _draw_right_status(screen)

    return end
