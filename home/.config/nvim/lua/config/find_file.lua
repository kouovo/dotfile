-- Emacs/Doom `SPC .` (find-file + vertico): browse the filesystem one directory
-- at a time from the current buffer's directory, in the bottom minibuffer.
--   <CR>   dir -> enter it, file -> open it, no match -> create file from input
--   <Tab>  enter directory under cursor
--   <BS>   on empty input -> parent directory (vertico-directory-delete-char)
--   ~ / /  on empty input -> home / root; "name/" enters ./name if it's a dir
--   <C-CR> / <A-CR> open the typed name exactly (vertico-exit-input)
local M = {}

local function slash(dir)
	return dir:sub(-1) == "/" and dir or dir .. "/"
end

local function start_dir()
	if vim.bo.filetype == "minifiles" then
		local state = MiniFiles.get_explorer_state()
		local d = state and state.branch[state.depth_focus]
		if d then
			MiniFiles.close()
			return d
		end
	end
	local name = vim.api.nvim_buf_get_name(0)
	if name ~= "" and vim.fn.filereadable(name) == 1 then
		return vim.fs.dirname(name)
	end
	return vim.fn.getcwd()
end

function M.open(dir)
	local state = { dir = slash(vim.fs.normalize(dir or start_dir())) }
	local function prompt()
		return " Find file: " .. slash(vim.fn.fnamemodify(state.dir, ":~"))
	end

	-- switch the picker to another directory, clearing the input
	local function cd(picker, d)
		state.dir = slash(vim.fs.normalize(d))
		picker.opts.prompt = prompt()
		picker.input:set("", "")
		picker:find({ refresh = true })
		picker.input:update()
	end
	local function up(picker)
		local parent = vim.fs.dirname(state.dir:gsub("/$", ""))
		cd(picker, parent ~= "" and parent or "/")
	end
	local function open_path(picker, path)
		picker:close()
		vim.schedule(function()
			vim.cmd.edit(vim.fn.fnameescape(path))
		end)
	end
	-- in insert mode: run `fn` when the input is empty, otherwise type the key
	local function on_empty(key, fn)
		return function(picker)
			if picker.input:get() == "" then
				return fn(picker)
			end
			vim.api.nvim_feedkeys(vim.keycode(key), "n", false)
		end
	end

	Snacks.picker.pick({
		source = "find_file",
		prompt = prompt(),
		layout = { preset = "vertico", preview = false },
		matcher = { sort_empty = false, frecency = false, history_bonus = false },
		finder = function()
			local dirs, files = {}, {}
			for name, type in vim.fs.dir(state.dir) do
				local path = state.dir .. name
				local is_dir = type == "directory" or (type == "link" and vim.fn.isdirectory(path) == 1)
				local item = { text = name .. (is_dir and "/" or ""), path = path, is_dir = is_dir, name = name }
				table.insert(is_dir and dirs or files, item)
			end
			-- dirs first, dotfiles last, alphabetical
			local function cmp(a, b)
				local ad, bd = a.name:sub(1, 1) == ".", b.name:sub(1, 1) == "."
				if ad ~= bd then
					return bd
				end
				return a.name:lower() < b.name:lower()
			end
			table.sort(dirs, cmp)
			table.sort(files, cmp)
			return vim.list_extend(dirs, files)
		end,
		format = function(item)
			local icon, hl = "", "Normal"
			local ok, icons = pcall(require, "mini.icons")
			if ok then
				icon, hl = icons.get(item.is_dir and "directory" or "file", item.name)
			end
			return require("config.file_details").append({
				{ icon .. " ", hl },
				{ item.text, item.is_dir and "Directory" or "Normal" },
			}, item, item.path)
		end,
		confirm = function(picker, item)
			local input = picker.input:get()
			if item and item.is_dir then
				cd(picker, item.path)
			elseif item then
				open_path(picker, item.path)
			elseif input ~= "" then
				open_path(picker, state.dir .. input) -- new file (or a path)
			end
		end,
		actions = {
			ff_tab = function(picker, item)
				if item and item.is_dir then
					cd(picker, item.path)
				end
			end,
			ff_bs = on_empty("<BS>", up),
			ff_home = on_empty("~", function(p)
				cd(p, vim.uv.os_homedir())
			end),
			ff_slash = function(picker)
				local input = picker.input:get()
				if input == "" then
					return cd(picker, "/")
				end
				if input == "~" then
					return cd(picker, vim.uv.os_homedir())
				end
				if vim.fn.isdirectory(state.dir .. input) == 1 then
					return cd(picker, state.dir .. input)
				end
				vim.api.nvim_feedkeys("/", "n", false)
			end,
			ff_exact = function(picker)
				local input = picker.input:get()
				if input ~= "" then
					open_path(picker, state.dir .. input)
				end
			end,
		},
		win = {
			input = {
				keys = {
					["<Tab>"] = { "ff_tab", mode = { "i", "n" } },
					["<BS>"] = { "ff_bs", mode = { "i" } },
					["~"] = { "ff_home", mode = { "i" } },
					["/"] = { "ff_slash", mode = { "i" } },
					["<C-CR>"] = { "ff_exact", mode = { "i", "n" } },
					["<A-CR>"] = { "ff_exact", mode = { "i", "n" } },
				},
			},
		},
	})
end

return M
