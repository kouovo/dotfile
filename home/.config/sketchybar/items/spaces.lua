local colors = require("colors")
local settings = require("settings")
local app_icons = require("helpers.app_icons")

local ICONS = {
	UNSELECTED = "",
	SELECTED = "",
	CIRCLE_LEFT = "🧸",
	CIRCLE_RIGHT = "🥀",
	EMPTY = " N ",
}

local ANIMATION_DURATION = {
	FAST = 10,
	MEDIUM = 15,
	SLOW = 30,
}

local SPACE_COUNT = 20

local FONT_CONFIG = {
	ICON = "JetBrainsMono Nerd Font:Regular:11.0",
	LABEL = "sketchybar-app-font:Regular:14.0",
}

local PADDING = {
	ICON = 8,
	LABEL = 6,
	BRACKET = 10,
}

local function generate_app_icon_line(apps)
	if not apps then
		return "EMPTY"
	end

	local icon_line = ""
	local no_app = true

	for app, count in pairs(apps) do
		no_app = false
		local lookup = app_icons[app]
		local icon = (lookup == nil) and app_icons["Default"] or lookup
		icon_line = icon_line .. " " .. icon
	end

	return no_app and ICONS.EMPTY or icon_line
end

local function create_space_config(i)
	return {
		space = i,
		position = "left",
		background = {
			color = colors.transparent,
			border_color = colors.transparent,

			-- color = colors.surface,
			-- border_color = colors.overlay,
			border_width = 2,
			height = 26,
		},
		-- padding_right = PADDING.LABEL,
		-- padding_left = PADDING.LABEL,
		icon = {
			-- string = ICONS.UNSELECTED,
			-- color = colors.subtle,
			-- font = FONT_CONFIG.ICON,
			-- padding_left = PADDING.ICON,
			-- padding_right = PADDING.LABEL,
			-- highlight_color = colors.surface,
		},
		label = {
			padding_left = PADDING.LABEL,
			padding_right = PADDING.ICON + PADDING.LABEL,
			color = colors.subtle,
			highlight_color = colors.text,
			font = FONT_CONFIG.LABEL,
			y_offset = -1,
		},
	}
end

local function create_space_bracket_config()
	return {
		padding_right = PADDING.BRACKET,
		padding_left = PADDING.BRACKET,
		background = {
			color = colors.iris,
			border_color = colors.transparent,
		},
	}
end

local function create_space_popup_config(space_name)
	return {
		position = "popup." .. space_name,
		background = {
			drawing = true,
			image = {
				corner_radius = 9,
				scale = 0.2,
			},
		},
	}
end

local function handle_space_change(space, space_bracket)
	return function(env)
		local selected = env.SELECTED == "true"

		space:set({
			label = { highlight = selected },

			background = {
				color = selected and colors.with_alpha(colors.iris, 0.7) or colors.with_alpha(colors.subtle, 0.15),
			},
			icon = {
				string = selected and ICONS.SELECTED or ICONS.UNSELECTED,
				highlight = selected,
			},
		})
	end
end

local function handle_mouse_click(space)
	return function(env)
		if env.BUTTON == "other" then
			-- space_popup:set({ background = { image = "space." .. env.SID } })
			space:set({ popup = { drawing = "toggle" } })
		else
			local op = (env.BUTTON == "right") and "--destroy" or "--focus"
			sbar.exec("yabai -m space " .. op .. " " .. env.SID)
		end
	end
end

local function handle_mouse_exit(space)
	return function(_)
		space:set({ popup = { drawing = false } })
	end
end

local circle_icon_left = sbar.add("item", {
	position = "left",
	icon = {
		string = ICONS.CIRCLE_LEFT,
		padding_left = PADDING.ICON,
		padding_right = PADDING.ICON,
		font = FONT_CONFIG.ICON,
		highlight_color = colors.gold,
	},
})

local spaces = {}

for i = 1, SPACE_COUNT, 1 do
	local space = sbar.add("space", "space." .. i, create_space_config(i))
	spaces[i] = space

	-- local space_bracket = sbar.add("bracket", "space.bracket", { space.name }, create_space_bracket_config())
	-- local space_popup = sbar.add("item", create_space_popup_config(space.name))

	space:subscribe("space_change", handle_space_change(space))
	space:subscribe("mouse.clicked", handle_mouse_click(space))
	space:subscribe("mouse.exited", handle_mouse_exit(space))
end

local space_window_observer = sbar.add("item", {
	drawing = false,
	updates = true,
})

space_window_observer:subscribe("space_windows_change", function(env)
	local icon_line = generate_app_icon_line(env.INFO.apps)
	sbar.animate("tanh", ANIMATION_DURATION.FAST, function()
		spaces[env.INFO.space]:set({ label = icon_line })
	end)
end)

local circle_icon_right = sbar.add("item", {
	position = "left",
	icon = {
		string = ICONS.CIRCLE_RIGHT,
		font = FONT_CONFIG.ICON,
		padding_right = PADDING.ICON,
		padding_left = PADDING.ICON,
		highlight_color = colors.gold,
	},
})

sbar.add("bracket", { circle_icon_left.name, spaces.name, circle_icon_right.name }, {
	background = {
		color = colors.surface,
		border_color = colors.overlay,
		border_width = 3,
		height = 35,
	},
})

sbar.add("item", "spaces.padding", {
	position = "left",
	width = settings.group_paddings,
})

local M = {}
M.generate_app_icon_line = generate_app_icon_line
return M
