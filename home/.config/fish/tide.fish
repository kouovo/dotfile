# tide configure --auto --style=Lean --prompt_colors='16 colors' --show_time=No --lean_prompt_height='One line' --prompt_spacing=Sparse --icons='Few icons' --transient=No
set -g tide_line_color 444444
set -g tide_line_bg_color normal

function _tide_item_line
    # _tide_print_item line "(و•̀_•́)و"
    _tide_print_item line " 一 "
end
# funcsave _tide_item_line # Save it to ~/.config/fish/functions

set -g tide_character_icon -
set -g tide_character_color 777777
set -g tide_character_color_failure 777777
set -g tide_character_vi_icon_default N
set -g tide_character_vi_icon_replace R
set -g tide_character_vi_icon_visual V

set -g tide_left_prompt_items line pwd character
