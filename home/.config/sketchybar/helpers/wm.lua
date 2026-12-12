-- 检测当前窗口管理器: "rift" 或 "yabai"
-- 可以用环境变量 SKETCHYBAR_WM=rift|yabai 强制指定
local function running(name)
	local ok = os.execute("pgrep -xq " .. name)
	return ok == true or ok == 0
end

local wm = os.getenv("SKETCHYBAR_WM")
if wm ~= "rift" and wm ~= "yabai" then
	if running("rift") then
		wm = "rift"
	else
		wm = "yabai"
	end
end

return {
	name = wm,
	is_rift = wm == "rift",
	is_yabai = wm == "yabai",
}
