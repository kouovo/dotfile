local colors = require("colors")
local settings = require("settings")

local memory_command = [[
total=$(sysctl -n hw.memsize);
used=$(vm_stat | perl -ne '/page size of (\d+)/ and $size=$1; /Pages active:\s+(\d+)\./ and $active=$1; /Pages wired down:\s+(\d+)\./ and $wired=$1; /Pages occupied by compressor:\s+(\d+)\./ and $compressor=$1; END { $size ||= 4096; $active ||= 0; $wired ||= 0; $compressor ||= 0; print int(($active + $wired + $compressor) * $size), "\n" }');
printf "%s %s" "$used" "$total"
]]

local memory = sbar.add("item", "widgets.memory", {
	position = "right",
	update_freq = 10,

	padding_left = settings.paddings,
	padding_right = settings.paddings,
	icon = {
		color = colors.foam,
		string = "MEM",
		padding_right = settings.paddings,
		font = { family = "Maple Mono NF CN", style = "Medium", size = 12.0 },
	},
	label = {
		color = colors.foam,
		font = {
			family = settings.font.numbers,
			style = settings.font.style_map["Bold"],
			size = 12.0,
		},
		align = "right",
	},
})

local function update_memory()
	sbar.exec(memory_command, function(output)
		local used_bytes, total_bytes = output:match("(%d+)%s+(%d+)")
		if not used_bytes or not total_bytes then
			return
		end

		used_bytes = tonumber(used_bytes)
		total_bytes = tonumber(total_bytes)
		if not used_bytes or not total_bytes or total_bytes == 0 then
			return
		end

		local usage_percent = math.floor((used_bytes / total_bytes) * 100 + 0.5)
		local used_gib = used_bytes / (1024 ^ 3)
		local total_gib = total_bytes / (1024 ^ 3)

		memory:set({
			label = {
				string = string.format("%d%% %.1fG/%.1fG", usage_percent, used_gib, total_gib),
			},
		})
	end)
end

memory:subscribe({ "routine", "forced", "system_woke" }, update_memory)
update_memory()

sbar.add("item", "widgets.memory.padding", {
	position = "right",
	width = settings.group_paddings,
})

-- Background around the cpu item
sbar.add("bracket", "widgets.memory.bracket", { memory.name }, {
	background = { color = colors.surface, border_color = colors.overlay, border_width = 3 },
})
