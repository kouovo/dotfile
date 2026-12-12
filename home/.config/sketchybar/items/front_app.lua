local colors = require("colors")
local settings = require("settings")
local wm = require("helpers.wm")

local function printtable(t, indent)
	indent = indent or 0
	for k, v in pairs(t) do
		if type(v) == "table" then
			print(string.rep("  ", indent) .. tostring(k) .. ":")
			printtable(v, indent + 1)
		else
			print(string.rep("  ", indent) .. tostring(k) .. ": " .. tostring(v))
		end
	end
end

-- Events that get pushed by yabai
sbar.add("event", "window_focus")
sbar.add("event", "title_change")
-- Events that get pushed by rift (see ~/.config/rift/config.toml run_on_start)
sbar.add("event", "rift_workspace_changed")

-- local front_app_icons = sbar.add("item", "front_app_icons", {
-- 	position = "left",
-- 	display = "active",
-- 	-- label = {
-- 	-- 	font = "sketchybar-app-font:Regular:15.0",
-- 	-- 	size = 15,
-- 	-- 	color = colors.iris,
-- 	-- },
--
-- 	width = 28,
-- 	padding_left = 2,
-- 	y_offset = -1,
-- 	updates = true,
-- })

local front_app = sbar.add("item", "front_app", {
	position = "left",
	display = "active",
	icon = {
		background = {
			drawing = true,
			image = {
				border_color = colors.bg1,
			},
		},
	},

	label = {
		font = {
			family = "Maple Mono NF CN",
			style = "Bold",
			size = 12,
		},
		padding_right = settings.paddings,
		padding_left = settings.paddings,
	},
	updates = true,
})

sbar.add("bracket", { front_app.name }, {
	background = {
		color = colors.surface,
		border_color = colors.surface,
		border_width = 3,
		height = 35,
	},
})

local function query_focused_window(callback)
	if wm.is_rift then
		sbar.exec("rift-cli query windows", function(result)
			if type(result) == "table" then
				for _, w in ipairs(result) do
					if w.is_focused then
						return callback(w)
					end
				end
			end
			callback(nil)
		end)
	else
		sbar.exec("yabai -m query --windows --window", function(result)
			callback(type(result) == "table" and result or nil)
		end)
	end
end

local function set_window_title()
	query_focused_window(function(result)
		if result and result.title then
			local window_title = result.title
			if #window_title > 50 then
				window_title = window_title:sub(1, 80) .. "..."
			end
			front_app:set({ label = { string = window_title } })
		else
			-- Set title to Finder, as empty spaces will not return a window title
			front_app:set({ label = { string = "Not Focus" } })
		end
	end)
end

local function end_bounce_animation()
	sbar.animate("tanh", 15, function()
		front_app:set({
			icon = {
				background = {
					image = { scale = 1.0 },
				},
			},
		})
	end)
end

local function start_bounce_animation()
	sbar.animate("tanh", 15, function()
		front_app:set({
			icon = {
				background = {
					image = { scale = 1.2 },
				},
			},
		})
	end)
	-- Short delay so that full animation can occur
	sbar.exec("sleep 0.25 && echo 'finishing bounce'", end_bounce_animation)
end

front_app:subscribe("front_app_switched", function(env)
	-- front_app:set({
	-- 	icon = { background = { image = "app." .. env.INFO } },
	-- })
	-- print(env)
	set_window_title()
	-- start_bounce_animation()
	-- front_app:set({
	-- 	label = { string = env.INFO, color = colors.iris },
	-- 	icon = { background = { image = "app." .. env.INFO } },
	-- })
end)

front_app:subscribe({ "space_change", "window_focus", "rift_workspace_changed" }, function()
	set_window_title()
	start_bounce_animation()
end)

front_app:subscribe("title_change", function()
	set_window_title()
end)
