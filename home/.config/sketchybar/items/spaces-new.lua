local colors = require("colors")

-- 10 different colors for the spaces
local space_colors = {
	0xff1abc9c, -- turquoise
	0xff2ecc71, -- emerald
	0xff3498db, -- blue
	0xff9b59b6, -- purple
	0xfff39c12, -- orange
	0xffe74c3c, -- red
	0xffe67e22, -- carrot
	0xffec87bf, -- pink
	0xff95a5a6, -- gray
	0xff34495e, -- dark gray
}

local function create_space_config(i)
	return {
		space = i,
		position = "left",
		background = {
			color = space_colors[i],
			border_color = 0x00000000,
			border_width = 0,
			height = 10,
		},
		padding_right = 0,
		padding_left = 0,
		icon = {
			drawing = false,
		},
		label = {
			drawing = false,
		},
		width = 151.2,
	}
end

local function handle_space_change(space, color)
	return function(env)
		local selected = env.SELECTED == "true"

		-- Query yabai to get window count for this space
		sbar.exec(
			"yabai -m query --windows --space " .. env.SID .. " | jq 'length'",
			function(window_count_str)
				local window_count = tonumber(window_count_str) or 0
				local has_windows = window_count > 0
				local display_color = color

				if not selected then
					if not has_windows then
						-- No windows and not selected: fully transparent
						display_color = (color & 0x00FFFFFF) | 0x00000000
					else
						-- Has windows but not selected: 0.5 opacity
						display_color = (color & 0x00FFFFFF) | 0xA0000000
					end
				end
				-- If selected, use full color regardless of window count

				space:set({
					background = {
						color = display_color,
					},
				})
			end
		)
	end
end

local function handle_mouse_click(space)
	return function(env)
		if env.BUTTON ~= "other" then
			local op = (env.BUTTON == "right") and "--destroy" or "--focus"
			sbar.exec("yabai -m space " .. op .. " " .. env.SID)
		end
	end
end

local spaces = {}

for i = 1, 10, 1 do
	local space = sbar.add("space", "space." .. i, create_space_config(i))
	spaces[i] = space

	space:subscribe("space_change", handle_space_change(space, space_colors[i]))
	space:subscribe("mouse.clicked", handle_mouse_click(space))
end
