-- embark-act inside mini.files: actions for the entry under the cursor, or for
-- every entry of a visual selection (embark-act-all).
local ui = require("config.embark.ui")

local notify, copy, confirm = ui.notify, ui.copy, ui.confirm

-- entries under the cursor / in the visual selection
local function entries(MiniFiles)
	local buf = vim.api.nvim_get_current_buf()
	local first, last = vim.fn.line("."), vim.fn.line(".")
	if vim.fn.mode():match("^[vV\22]") then
		first, last = vim.fn.line("v"), vim.fn.line(".")
		if first > last then
			first, last = last, first
		end
		vim.api.nvim_feedkeys(vim.keycode("<Esc>"), "nx", false)
	end
	local ret = {}
	for l = first, last do
		local e = MiniFiles.get_fs_entry(buf, l)
		if e then
			ret[#ret + 1] = e
		end
	end
	return ret
end

---@param refresh fun() re-read the file system into the explorer
return function(refresh)
	local MiniFiles = require("mini.files")
	local sel = entries(MiniFiles)
	if #sel == 0 then
		return notify("Nothing to act on")
	end
	local state = MiniFiles.get_explorer_state()
	local explorer_win = vim.api.nvim_get_current_win()
	local target_win = state and state.target_window
	local entry, multi = sel[1], #sel > 1
	local is_dir = entry.fs_type == "directory"
	local dir = is_dir and entry.path or vim.fs.dirname(entry.path)
	local paths = vim.tbl_map(function(e)
		return e.path
	end, sel)
	local rels = vim.tbl_map(function(p)
		return vim.fn.fnamemodify(p, ":~:.")
	end, paths)
	local files = vim.tbl_filter(function(e)
		return e.fs_type == "file"
	end, sel)

	-- close the explorer, then run fn in the window it was opened from
	local function in_target(fn)
		return function()
			MiniFiles.close()
			if target_win and vim.api.nvim_win_is_valid(target_win) then
				vim.api.nvim_set_current_win(target_win)
			end
			fn()
		end
	end
	local function edit(cmd)
		return in_target(function()
			for _, e in ipairs(files) do
				vim.cmd[cmd](vim.fn.fnameescape(e.path))
			end
		end)
	end

	local acts, add = ui.builder()

	if not multi then
		add("o", is_dir and "Enter directory" or "Open", function()
			MiniFiles.go_in({ close_on_file = true })
		end)
	end
	if #files > 0 then
		local n = multi and (" (%d files)"):format(#files) or ""
		add("o", "Open" .. n, edit("edit"))
		add("s", "Open in split" .. n, edit("split"))
		add("v", "Open in vsplit" .. n, edit("vsplit"))
		add("t", "Open in tab" .. n, edit("tabedit"))
		if not multi then
			add("O", "Open in other window", in_target(function()
				ui.other_window()
				vim.cmd.edit(vim.fn.fnameescape(entry.path))
			end))
		end
		add("q", "Export to quickfix", in_target(function()
			vim.fn.setqflist(vim.tbl_map(function(e)
				return { filename = e.path, lnum = 1, text = e.name }
			end, files))
			vim.cmd.copen()
		end))
	end

	add("y", multi and "Copy absolute paths" or "Copy absolute path", function()
		copy(table.concat(paths, "\n"))
	end)
	add("Y", multi and "Copy relative paths" or "Copy relative path", function()
		copy(table.concat(rels, "\n"))
	end)
	add("n", multi and "Copy names" or "Copy name", function()
		copy(table.concat(vim.tbl_map(function(e)
			return e.name
		end, sel), "\n"))
	end)
	add("i", multi and "Insert relative paths" or "Insert relative path", in_target(function()
		vim.api.nvim_put({ table.concat(rels, " ") }, "c", true, true)
	end))

	if not multi then
		add("g", "Grep in " .. (is_dir and "directory" or "parent directory"), in_target(function()
			Snacks.picker.grep({ cwd = dir })
		end))
		add("f", "Find files in " .. (is_dir and "directory" or "parent directory"), in_target(function()
			Snacks.picker.files({ cwd = dir })
		end))
		add("c", ":tcd to " .. vim.fn.fnamemodify(dir, ":~"), function()
			vim.cmd.tcd(vim.fn.fnameescape(dir))
			notify("tcd " .. vim.fn.getcwd())
		end)
		add("r", "Rename / move (LSP aware)", function()
			local root = vim.fs.dirname(entry.path)
			vim.ui.input({ prompt = "Rename to: ", default = entry.name, completion = "file" }, function(to)
				if not to or to == "" or to == entry.name then
					return
				end
				to = to:sub(1, 1) == "/" and to or vim.fs.joinpath(root, to)
				vim.fn.mkdir(vim.fs.dirname(to), "p")
				Snacks.rename.rename_file({
					from = entry.path,
					to = to,
					on_rename = function(_, _, ok)
						if ok then
							notify("Renamed to " .. vim.fn.fnamemodify(to, ":~:."))
						end
						refresh()
					end,
				})
			end)
		end)
		add("x", "Open with system app", function()
			vim.ui.open(entry.path)
		end)
		local target = require("config.embark.target")
		if not is_dir and target.open_in_obsidian(entry.path, true) then
			add("N", "Open in Obsidian app", function()
				target.open_in_obsidian(entry.path)
			end)
		end
	end

	if #files > 0 then
		add("X", "Toggle executable", function()
			for _, e in ipairs(files) do
				local mode = vim.uv.fs_stat(e.path).mode
				local exec = bit.band(mode, 73) ~= 0 -- 0o111
				vim.uv.fs_chmod(e.path, exec and bit.band(mode, bit.bnot(73)) or bit.bor(mode, 73))
			end
			notify("Toggled +x on " .. (multi and (#files .. " files") or entry.name))
		end)
	end

	add("D", multi and ("Trash %d entries"):format(#sel) or "Trash", function()
		local what = multi and (#sel .. " entries") or rels[1]
		if not confirm("Move " .. what .. " to trash?") then
			return
		end
		-- macOS 15+ ships /usr/bin/trash; Linux uses GLib's gio
		local trash_cmd = vim.fn.executable("trash") == 1 and { "trash" } or { "gio", "trash", "--" }
		local r = vim.system(vim.list_extend(trash_cmd, vim.deepcopy(paths)), { text = true }):wait()
		if r.code ~= 0 then
			notify("Trash failed: " .. vim.trim(r.stderr), vim.log.levels.ERROR)
		else
			for _, p in ipairs(paths) do
				local b = vim.fn.bufnr(p)
				if b ~= -1 then
					Snacks.bufdelete({ buf = b, force = true })
				end
			end
			notify("Trashed " .. what)
		end
		refresh()
	end)

	add("a", "Send to AI (sidekick)", function()
		require("sidekick.cli").send({ msg = table.concat(vim.tbl_map(function(r)
			return "@" .. r
		end, rels), " ") })
	end)

	local label = multi and (#sel .. " entries") or (entry.name .. (is_dir and "/" or ""))
	ui.menu("Act on " .. label, acts, {
		-- mini.files closes itself when focus leaves it, except during
		-- vim.ui.select (it wraps it while open), so go through vim.ui.select
		select = vim.ui.select,
		before = function()
			if vim.api.nvim_win_is_valid(explorer_win) then
				pcall(vim.api.nvim_set_current_win, explorer_win)
			end
		end,
		after = function() end,
	})
end
