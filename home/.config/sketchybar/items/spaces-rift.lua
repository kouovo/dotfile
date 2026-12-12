-- rift 版本的 workspace 指示器（对应 items/spaces.lua 的 yabai 版本）
-- rift 的 workspace 是虚拟桌面（都在同一个 macOS Space 里），
-- 所以不能用 sketchybar 原生的 "space" 组件，改用普通 item + rift-cli 查询。
-- 事件来源: ~/.config/rift/config.toml 的 run_on_start
local colors = require("colors")
local settings = require("settings")
local app_icons = require("helpers.app_icons")

local ICONS = {
	CIRCLE_LEFT = "🧸",
	CIRCLE_RIGHT = "🥀",
	EMPTY = " N ",
}

-- 与 rift config 中 default_workspace_count 保持一致
local WORKSPACE_COUNT = 10

local FONT_CONFIG = {
	ICON = "JetBrainsMono Nerd Font:Regular:11.0",
	LABEL = "sketchybar-app-font:Regular:14.0",
}

local PADDING = {
	ICON = 8,
	LABEL = 6,
}

sbar.add("event", "rift_workspace_changed")
sbar.add("event", "rift_windows_changed")

local function generate_app_icon_line(windows)
	if not windows or #windows == 0 then
		return ICONS.EMPTY
	end

	local icon_line = ""
	local seen = {}
	for _, w in ipairs(windows) do
		-- rift 的 bundle_id 字段实际是应用名（如 "Ghostty"），兼容 app_name
		local app = w.app_name or w.bundle_id or "Default"
		if not seen[app] then
			seen[app] = true
			local icon = app_icons[app] or app_icons["Default"]
			icon_line = icon_line .. " " .. icon
		end
	end
	return icon_line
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
local names = { circle_icon_left.name }

for i = 1, WORKSPACE_COUNT, 1 do
	local space = sbar.add("item", "rift.space." .. i, {
		position = "left",
		drawing = false,
		background = {
			color = colors.transparent,
			border_color = colors.transparent,
			border_width = 2,
			height = 26,
		},
		label = {
			padding_left = PADDING.LABEL,
			padding_right = PADDING.ICON + PADDING.LABEL,
			color = colors.subtle,
			highlight_color = colors.text,
			font = FONT_CONFIG.LABEL,
			y_offset = -1,
		},
	})
	spaces[i] = space
	names[#names + 1] = space.name

	space:subscribe("mouse.clicked", function(env)
		if env.BUTTON == "right" then
			-- 右键：把当前窗口移到这个 workspace（yabai 版本是销毁 space，rift 不支持）
			sbar.exec("rift-cli execute workspace move-window " .. (i - 1))
		else
			sbar.exec("rift-cli execute workspace switch " .. (i - 1))
		end
	end)
end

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
names[#names + 1] = circle_icon_right.name

sbar.add("bracket", "rift.spaces", names, {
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

local function refresh()
	sbar.exec("rift-cli query workspaces", function(workspaces)
		if type(workspaces) ~= "table" then
			return
		end
		sbar.animate("tanh", 10, function()
			for _, ws in ipairs(workspaces) do
				local i = (ws.index or 0) + 1
				local space = spaces[i]
				if space then
					local selected = ws.is_active == true
					local count = ws.window_count or (ws.windows and #ws.windows) or 0
					space:set({
						-- 和 yabai 动态 space 一样：只显示当前的和有窗口的 workspace
						drawing = selected or count > 0,
						label = {
							string = generate_app_icon_line(ws.windows),
							highlight = selected,
						},
						background = {
							color = selected and colors.with_alpha(colors.iris, 0.7)
								or colors.with_alpha(colors.subtle, 0.15),
						},
					})
				end
			end
		end)
	end)
end

local observer = sbar.add("item", "rift.observer", {
	drawing = false,
	updates = true,
})

observer:subscribe({
	"rift_workspace_changed",
	"rift_windows_changed",
	"window_focus",
	"front_app_switched",
	"display_change",
	"system_woke",
	"forced",
}, refresh)

refresh()

return {
	generate_app_icon_line = generate_app_icon_line,
}
