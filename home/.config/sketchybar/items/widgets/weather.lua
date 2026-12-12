local colors = require("colors")
local settings = require("settings")

-- WEATHERAPI_KEY lives in ~/.config/env/secrets.env (1Password). sketchybar is
-- started by launchd without our shell env, so fall back to reading the file.
local function secret(name)
	local v = os.getenv(name)
	if v and v ~= "" then
		return v
	end
	local f = io.open(os.getenv("HOME") .. "/.config/env/secrets.env")
	if not f then
		return ""
	end
	for line in f:lines() do
		local k, val = line:match("^([%w_]+)=(.*)$")
		if k == name then
			v = val:gsub('^"(.*)"$', "%1")
		end
	end
	f:close()
	return v or ""
end
local api = secret("WEATHERAPI_KEY")
local city = "Shanghai"

local weather_icons_day = {
	[1000] = "", -- Sunny/113
	[1003] = "", -- Partly cloudy/116
	[1006] = "", -- Cloudy/119
	[1009] = "", -- Overcast/122
	[1030] = "", -- Mist/143
	[1063] = "", -- Patchy rain possible/176
	[1066] = "", -- Patchy snow possible/179
	[1069] = "", -- Patchy sleet possible/182
	[1072] = "", -- Patchy freezing drizzle possible/185
	[1087] = "", -- Thundery outbreaks possible/200
	[1114] = "", -- Blowing snow/227
	[1117] = "", -- Blizzard/230
	[1135] = "", -- Fog/248
	[1147] = "", -- Freezing fog/260
	[1150] = "", -- Patchy light drizzle/263
	[1153] = "", -- Light drizzle/266
	[1168] = "", -- Freezing drizzle/281
	[1171] = "", -- Heavy freezing drizzle/284
	[1180] = "", -- Patchy light rain/293
	[1183] = "", -- Light rain/296
	[1186] = "", -- Moderate rain at times/299
	[1189] = "", -- Moderate rain/302
	[1192] = "", -- Heavy rain at times/305
	[1195] = "", -- Heavy rain/308
	[1198] = "", -- Light freezing rain/311
	[1201] = "", -- Moderate or heavy freezing rain/314
	[1204] = "", -- Light sleet/317
	[1207] = "", -- Moderate or heavy sleet/320
	[1210] = "", -- Patchy light snow/323
	[1213] = "", -- Light snow/326
	[1216] = "", -- Patchy moderate snow/329
	[1219] = "", -- Moderate snow/332
	[1222] = "", -- Patchy heavy snow/335
	[1225] = "", -- Heavy snow/338
	[1237] = "", -- Ice pellets/350
	[1240] = "", -- Light rain shower/353
	[1243] = "", -- Moderate or heavy rain shower/356
	[1246] = "", -- Torrential rain shower/359
	[1249] = "", -- Light sleet showers/362
	[1252] = "", -- Moderate or heavy sleet showers/365
	[1255] = "", -- Light snow showers/368
	[1258] = "", -- Moderate or heavy snow showers/371
	[1261] = "", -- Light showers of ice pellets/374
	[1264] = "", -- Moderate or heavy showers of ice pellets/377
	[1273] = "", -- Patchy light rain with thunder/386
	[1276] = "", -- Moderate or heavy rain with thunder/389
	[1279] = "", -- Patchy light snow with thunder/392
	[1282] = "", -- Moderate or heavy snow with thunder/395
}

local weather_icons_night = {
	[1000] = "", -- Clear/113
	[1003] = "", -- Partly cloudy/116
	[1006] = "", -- Cloudy/119
	[1009] = "", -- Overcast/122
	[1030] = "", -- Mist/143
	[1063] = "", -- Patchy rain possible/176
	[1066] = "", -- Patchy snow possible/179
	[1069] = "", -- Patchy sleet possible/182
	[1072] = "", -- Patchy freezing drizzle possible/185
	[1087] = "", -- Thundery outbreaks possible/200
	[1114] = "", -- Blowing snow/227
	[1117] = "", -- Blizzard/230
	[1135] = "", -- Fog/248
	[1147] = "", -- Freezing fog/260
	[1150] = "", -- Patchy light drizzle/263
	[1153] = "", -- Light drizzle/266
	[1168] = "", -- Freezing drizzle/281
	[1171] = "", -- Heavy freezing drizzle/284
	[1180] = "", -- Patchy light rain/293
	[1183] = "", -- Light rain/296
	[1186] = "", -- Moderate rain at times/299
	[1189] = "", -- Moderate rain/302
	[1192] = "", -- Heavy rain at times/305
	[1195] = "", -- Heavy rain/308
	[1198] = "", -- Light freezing rain/311
	[1201] = "", -- Moderate or heavy freezing rain/314
	[1204] = "", -- Light sleet/317
	[1207] = "", -- Moderate or heavy sleet/320
	[1210] = "", -- Patchy light snow/323
	[1213] = "", -- Light snow/326
	[1216] = "", -- Patchy moderate snow/329
	[1219] = "", -- Moderate snow/332
	[1222] = "", -- Patchy heavy snow/335
	[1225] = "", -- Heavy snow/338
	[1237] = "", -- Ice pellets/350
	[1240] = "", -- Light rain shower/353
	[1243] = "", -- Moderate or heavy rain shower/356
	[1246] = "", -- Torrential rain shower/359
	[1249] = "", -- Light sleet showers/362
	[1252] = "", -- Moderate or heavy sleet showers/365
	[1255] = "", -- Light snow showers/368
	[1258] = "", -- Moderate or heavy snow showers/371
	[1261] = "", -- Light showers of ice pellets/374
	[1264] = "", -- Moderate or heavy showers of ice pellets/377
	[1273] = "", -- Patchy light rain with thunder/386
	[1276] = "", -- Moderate or heavy rain with thunder/389
	[1279] = "", -- Patchy light snow with thunder/392
	[1282] = "", -- Moderate or heavy snow with thunder/395
}

local weather = sbar.add("item", "widgets.weather", {
	position = "right",
	padding_left = settings.paddings,
	padding_right = settings.paddings,
	icon = {
		font = { family = "Maple Mono NF CN", style = "Regular", size = 19 },
		padding_right = settings.paddings,
		color = colors.rose,
	},
	update_freq = 3600,
	label = {
		color = colors.rose,
		font = {
			family = settings.font.numbers,
			style = settings.font.style_map["Bold"],
			size = 12.0,
		},
		align = "right",
	},
})

sbar.add("bracket", "widgets.weather.bracket", { weather.name }, {
	background = { color = colors.surface, border_color = colors.overlay, border_width = 3 },
})

local function get_icon(condition, is_day)
	if is_day == 1 then
		return weather_icons_day[condition] or condition
	else
		return weather_icons_night[condition] or condition
	end
end

sbar.add("item", "widgets.weather.padding", {
	position = "right",
	width = settings.group_paddings,
})
weather:subscribe({ "forced", "routine", "system_woke" }, function(env)
	local url = string.format("curl -s 'http://api.weatherapi.com/v1/current.json?key=%s&q=%s'", api, city)
	sbar.exec(url, function(data)
		local icon = get_icon(data.current.condition.code, data.current.is_day)

		weather:set({
			icon = {
				string = icon,
			},
			label = {
				string = string.format("%s°C", data.current.temp_c),
			},
		})

		-- feelslike:set({
		-- 	label = {
		-- 		string = string.format("%s°C", data.current.feelslike_c),
		-- 	},
		-- })
		-- humidity:set({
		-- 	label = {
		-- 		string = string.format("%s%%", data.current.humidity),
		-- 	},
		-- })
	end)
end)
