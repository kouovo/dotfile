local IS_LIGHT = "true"
local function expand_path(path)
	if path:sub(1, 1) == "~" then
		local home = os.getenv("HOME") or os.getenv("USERPROFILE")
		return home .. path:sub(2)
	end
	return path
end
local function file_exists(path)
	local f = io.open(path, "r")
	if f then
		f:close()
		return true
	end
	return false
end

local function load_config()
	local config_path = expand_path("~/.config/.darkmode")

	if not file_exists(config_path) then
		print("Config not found, using defaults")
		return nil
	end

	local content = ""
	local f = io.open(config_path, "r")
	if f then
		content = f:read("*a")
		f:close()
	end

	return content
end
local config = load_config()

if config and config:find("false") then
	IS_LIGHT = "true"
else
	IS_LIGHT = "false"
end

return {
	base = IS_LIGHT == "true" and 0xfffafafa or 0xff101010,
	text = IS_LIGHT == "true" and 0xff101010 or 0xffffffff,
	love = IS_LIGHT == "true" and 0xff5a5a5a or 0xff767676,
	pine = IS_LIGHT == "true" and 0xff686868 or 0xff858585,
	foam = IS_LIGHT == "true" and 0xff767676 or 0xff949494,
	rose = IS_LIGHT == "true" and 0xff3d3d3d or 0xffa3a3a3,
	gold = IS_LIGHT == "true" and 0xff626262 or 0xff8f8f8f,
	iris = IS_LIGHT == "true" and 0xff707070 or 0xff707070,
	subtle = IS_LIGHT == "true" and 0xff6a6a6a or 0xffd0d0d0,
	t = IS_LIGHT == "true" and "0xff101010" or "0xffffffff",
	transparent = 0x00000000,

	bar = {
		bg = IS_LIGHT == "true" and 0xfffafafa or 0xff101010,
		border = IS_LIGHT == "true" and 0xff6a6a6a or 0xff777777,
	},

	popup = {
		bg = IS_LIGHT == "true" and 0xc0fafafa or 0xc0101010,
		border = IS_LIGHT == "true" and 0xff6a6a6a or 0xff777777,
	},
	surface = IS_LIGHT == "true" and 0xffe2e2e2 or 0xff272727,
	overlay = IS_LIGHT == "true" and 0xffebebeb or 0xff272727,

	with_alpha = function(color, alpha)
		if alpha > 1.0 or alpha < 0.0 then
			return color
		end
		return (color & 0x00ffffff) | (math.floor(alpha * 255.0) << 24)
	end,
}
