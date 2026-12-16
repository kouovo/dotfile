-- Shared helpers: notifications, the action menu and its builder.
local M = {}

function M.notify(msg, level)
	vim.notify(msg, level or vim.log.levels.INFO, { title = "Embark" })
end

function M.copy(text)
	vim.fn.setreg("+", text)
	M.notify("Copied: " .. text)
end

function M.confirm(msg)
	return vim.fn.confirm(msg, "&Yes\n&No", 2) == 1
end

-- run `git args...` asynchronously and report the result
function M.git(args, cwd, ok_msg)
	vim.system(vim.list_extend({ "git" }, args), { cwd = cwd, text = true }, vim.schedule_wrap(function(r)
		if r.code == 0 then
			M.notify(ok_msg)
		else
			M.notify(vim.trim(r.stderr ~= "" and r.stderr or r.stdout), vim.log.levels.ERROR)
		end
	end))
end

--- Emacs other-window: focus another normal window in this tab (the previous
--- one if possible), splitting when the current window is the only one.
function M.other_window()
	local cur = vim.api.nvim_get_current_win()
	local function ok(w)
		return w ~= cur and vim.api.nvim_win_is_valid(w) and vim.api.nvim_win_get_config(w).relative == ""
			and vim.api.nvim_win_get_tabpage(w) == vim.api.nvim_get_current_tabpage()
	end
	local prev = vim.fn.win_getid(vim.fn.winnr("#"))
	if prev ~= 0 and ok(prev) then
		return vim.api.nvim_set_current_win(prev)
	end
	for _, w in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
		if ok(w) then
			return vim.api.nvim_set_current_win(w)
		end
	end
	vim.cmd.vsplit()
end

--- Action list builder; the first action registered for a key wins, so
--- register the most specific actions first.
---@return table acts, fun(key: string, label: string, fn: function) add
function M.builder()
	local acts, used = {}, {}
	local function add(key, label, fn)
		if not used[key] then
			used[key] = true
			acts[#acts + 1] = { key = key, label = label, fn = fn }
		end
	end
	return acts, add
end

-- The menu is a split (vertico layout), so focusing it would auto-close a
-- picker we act on. `hold` disables the picker's auto_close while the menu is
-- up; `before` refocuses the picker and brings back its main-window preview
-- (snacks hides it when focus leaves and doesn't restore it for float inputs),
-- `after` restores auto_close (nest-safe).
local holds = setmetatable({}, { __mode = "k" })

---@param picker snacks.Picker
function M.hold(picker)
	local win = vim.api.nvim_get_current_win()
	local h = holds[picker]
	if not h then
		h = { n = 0, auto = picker.opts.auto_close, preview = not picker.layout:is_hidden("preview") }
		holds[picker] = h
	end
	h.n = h.n + 1
	picker.opts.auto_close = false
	local released = false
	return {
		before = function()
			if picker.closed then
				return
			end
			if vim.api.nvim_win_is_valid(win) then
				pcall(vim.api.nvim_set_current_win, win)
			end
			if h.preview and picker.layout:is_hidden("preview") then
				-- layout:toggle, not picker:toggle: the latter refocuses the picker
				-- later and would steal focus from a follow-up menu (become)
				picker.layout:toggle("preview", true)
			end
		end,
		after = function()
			if released then
				return
			end
			released = true
			h.n = h.n - 1
			if h.n == 0 then
				picker.opts.auto_close = h.auto
				holds[picker] = nil
			end
		end,
	}
end

--- Menu hooks for acting on a normal buffer: the bottom menu split shrinks the
--- window (moving the cursor with splitkeep=screen, scrolling otherwise), so
--- restore the window and view before the action runs (actions like rename
--- use the cursor) or on cancel.
---@param reselect? boolean re-select the visual selection on cancel
function M.keep_view(reselect)
	local win, view = vim.api.nvim_get_current_win(), vim.fn.winsaveview()
	return {
		before = function(cancel)
			if not vim.api.nvim_win_is_valid(win) then
				return
			end
			vim.api.nvim_set_current_win(win)
			vim.fn.winrestview(view)
			if cancel and reselect then
				vim.cmd("normal! gv")
			end
		end,
		after = function() end,
	}
end

-- list-window keys of snacks we shadow so single-key actions fire without delay
local SHADOWED = { "gg", "zb", "zt", "zz" }

--- Show an action menu. It opens in search (insert mode in the input): type to
--- filter, <CR> runs the highlighted action. <Esc> leaves insert mode, where an
--- action's key runs it at once and `/` goes back to searching; <Esc> again cancels.
---@param acts { key: string, label: string, fn: function }[]
---@param hooks? table M.hold(picker) for pickers, M.keep_view() for buffers;
---  `hooks.select` overrides the select function (default Snacks.picker.select)
function M.menu(prompt, acts, hooks)
	local done = false
	local function run(fn)
		if done then
			return
		end
		done = true
		if hooks then
			hooks.before(fn == nil)
		end
		local ok, err = pcall(fn or function() end)
		if hooks then
			hooks.after()
		end
		if not ok then
			M.notify(tostring(err), vim.log.levels.ERROR)
		end
	end
	local actions, keys = {}, {}
	-- input window (normal mode): single-key actions too, `/` re-enters search
	actions.embark_search = function()
		vim.cmd("startinsert!")
	end
	local input_keys = { ["/"] = { "embark_search", mode = "n", desc = "Search actions" } }
	for _, k in ipairs(SHADOWED) do
		keys[k] = false
	end
	for i, a in ipairs(acts) do
		local name = "embark_" .. i
		actions[name] = function(p)
			p:close()
			vim.schedule(function()
				run(a.fn)
			end)
		end
		keys[a.key] = { name, mode = "n", desc = a.label }
		if a.key ~= "/" then
			input_keys[a.key] = { name, mode = "n", desc = a.label }
		end
	end
	local select = hooks and hooks.select or Snacks.picker.select
	select(acts, {
		prompt = prompt,
		format_item = function(a)
			return ("%-3s %s"):format(a.key, a.label)
		end,
		snacks = {
			focus = "input",
			actions = actions,
			win = { input = { keys = input_keys }, list = { keys = keys } },
		},
	}, function(choice)
		-- on close select schedules on_choice(nil) before our action runs; defer so the action wins
		vim.schedule(function()
			run(choice and choice.fn)
		end)
	end)
end

return M
