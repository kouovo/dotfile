local settings = require("settings")
local colors = require("colors")

-- Equivalent to the --default domain
sbar.default({
	updates = "when_shown",
	icon = {
		font = {
			family = settings.font.text,
			style = settings.font.style_map["Bold"],
			size = 14.0,
		},
		color = colors.text,
	},
	label = {
		font = {
			family = settings.font.text,
			style = settings.font.style_map["Semibold"],
			size = 13.0,
		},
		color = colors.text,
	},
	background = {
		height = 35,
		corner_radius = 8,
	},
	popup = {
		background = {
			border_width = 2,
			corner_radius = 9,
			border_color = colors.overlay,
			color = colors.surface,
			shadow = { drawing = true },
		},
		blur_radius = 50,
	},
	scroll_texts = true,
})
