-- embark-become: re-run the current query in a different picker.
local ui = require("config.embark.ui")

-- { key, source, live = query goes to `search` instead of `pattern` }
local BECOME = {
	{ "f", "files" },
	{ "g", "grep", live = true },
	{ "b", "buffers" },
	{ "r", "recent" },
	{ "G", "git_files" },
	{ "l", "lines" },
	{ "o", "grep_buffers", live = true },
	{ "s", "lsp_workspace_symbols", live = true },
	{ "h", "help" },
}

---@param picker snacks.Picker
return function(picker)
	local f = picker:filter()
	local query = vim.trim(f.search) ~= "" and f.search or f.pattern
	local cwd = picker:cwd()
	local acts, add = ui.builder()
	for _, b in ipairs(BECOME) do
		local key, source = b[1], b[2]
		if source ~= picker.opts.source then
			add(key, source, function()
				picker:close()
				vim.schedule(function()
					Snacks.picker[source]({ cwd = cwd, [b.live and "search" or "pattern"] = query })
				end)
			end)
		end
	end
	ui.menu(("Become (%s)"):format(query ~= "" and query or "empty query"), acts, ui.hold(picker))
end
