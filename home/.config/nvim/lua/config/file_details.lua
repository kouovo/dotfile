-- Marginalia-style file annotations (permissions, size, mtime) for snacks pickers,
-- appended right-aligned to a formatted item.
local M = {}

local units = { "B", "K", "M", "G", "T" }

local function perm_str(mode)
	local s = ""
	for i = 8, 0, -1 do
		s = s .. (bit.band(mode, bit.lshift(1, i)) ~= 0 and ("rwx"):sub(3 - i % 3, 3 - i % 3) or "-")
	end
	return s
end

local function size_str(size)
	local u = 1
	while size >= 1024 and u < #units do
		size, u = size / 1024, u + 1
	end
	return u == 1 and ("%dB"):format(size) or ("%.1f%s"):format(size, units[u])
end

-- Append the annotation to `ret` for `path`; the stat is cached on `item`.
function M.append(ret, item, path)
	if item._stat == nil then
		item._stat = path and vim.uv.fs_stat(path) or false
	end
	local st = item._stat
	if not st then
		return ret
	end
	ret[#ret + 1] = {
		col = 0,
		virt_text = {
			{ perm_str(st.mode), "Comment" },
			{ ("  %7s  "):format(size_str(st.size)), "Comment" },
			{ os.date("%Y-%m-%d %H:%M", st.mtime.sec) .. " ", "Comment" },
		},
		virt_text_pos = "right_align",
		hl_mode = "combine",
	}
	return ret
end

return M
