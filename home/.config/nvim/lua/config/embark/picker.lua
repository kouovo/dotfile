-- embark-act inside a snacks picker (also act-all on marked items).
local ui = require("config.embark.ui")
local collect = require("config.embark.collect")
local become = require("config.embark.become")

local notify, copy, confirm, git = ui.notify, ui.copy, ui.confirm, ui.git

-- jump to a picker item's location in the current window
local function goto_item(item)
	if item.buf and vim.api.nvim_buf_is_valid(item.buf) then
		vim.api.nvim_set_current_buf(item.buf)
	elseif item.file then
		vim.cmd.edit(vim.fn.fnameescape(Snacks.picker.util.path(item)))
	end
	if item.pos then
		pcall(vim.api.nvim_win_set_cursor, 0, item.pos)
	end
end

-- Emacs/Vim :DiffOrig — diff a buffer against its file on disk
local function diff_orig(buf)
	vim.api.nvim_set_current_buf(buf)
	local ft = vim.bo[buf].filetype
	vim.cmd("vertical new | setlocal buftype=nofile bufhidden=wipe noswapfile | read ++edit # | 0delete_ | diffthis")
	vim.bo.filetype = ft
	vim.cmd("wincmd p | diffthis")
end

local function codediff(args)
	local ok, err = pcall(vim.cmd, "CodeDiff " .. args)
	if not ok then
		notify(tostring(err), vim.log.levels.ERROR)
	end
end

---------------------------------------------------------------------------
-- Source-specific actions. Each entry: `match(source, item)` decides whether
-- it applies, `acts(ctx)` registers actions with ctx.add. They run before the
-- generic actions, so they win key conflicts. ctx = {
--   picker, item, sel (marked items or current), multi, add,
--   run(name)       -> fn running a snacks action on the open picker,
--   after_close(fn) -> fn closing the picker first, then calling fn,
-- }
---------------------------------------------------------------------------
local SOURCES = {
	{
		match = function(source, item)
			return source == "buffers" and item.buf
		end,
		acts = function(ctx)
			local buf = ctx.item.buf
			ctx.add("K", ctx.multi and "Kill buffers" or "Kill buffer", ctx.run("bufdelete"))
			ctx.add("W", "Save buffer", function()
				vim.api.nvim_buf_call(buf, function()
					vim.cmd("silent! write")
				end)
				notify("Saved " .. vim.fn.bufname(buf))
			end)
			ctx.add("=", "Diff buffer against file on disk", ctx.after_close(function()
				diff_orig(buf)
			end))
		end,
	},
	{
		match = function(source, item)
			return source and source:match("^git_log") and item.commit
		end,
		acts = function(ctx)
			local c, cwd = ctx.item.commit, ctx.picker:cwd()
			ctx.add("Y", "Copy commit hash", function()
				copy(c)
			end)
			ctx.add("=", "Show commit diff (CodeDiff)", ctx.after_close(function()
				codediff(c .. "^ " .. c)
			end))
			ctx.add("c", "Checkout commit", ctx.run("git_checkout"))
			ctx.add("R", "Revert commit", function()
				if confirm("Revert " .. c .. "?") then
					git({ "revert", "--no-edit", c }, cwd, "Reverted " .. c)
				end
			end)
			ctx.add("G", "Open commit on GitHub", function()
				Snacks.gitbrowse({ what = "commit", commit = c, cwd = cwd })
			end)
		end,
	},
	{
		match = function(source, item)
			return source == "git_branches" and item.branch
		end,
		acts = function(ctx)
			local b, cwd = ctx.item.branch, ctx.picker:cwd()
			ctx.add("c", "Checkout branch", ctx.run("git_checkout"))
			ctx.add("K", "Delete branch", ctx.run("git_branch_del"))
			ctx.add("m", "Merge into current branch", function()
				if confirm("Merge " .. b .. " into the current branch?") then
					git({ "merge", b }, cwd, "Merged " .. b)
				end
			end)
			ctx.add("=", "Diff against working tree (CodeDiff)", ctx.after_close(function()
				codediff(b)
			end))
			ctx.add("Y", "Copy branch name", function()
				copy(b)
			end)
		end,
	},
	{
		match = function(source)
			return source == "git_status"
		end,
		acts = function(ctx)
			ctx.add("S", "Stage / unstage", ctx.run("git_stage"))
			ctx.add("U", "Restore (discard changes)", ctx.run("git_restore"))
		end,
	},
	{
		match = function(source, item)
			return source and source:match("^diagnostics") and item.item
		end,
		acts = function(ctx)
			local item, d = ctx.item, ctx.item.item
			ctx.add("E", "Copy diagnostic message", function()
				copy(d.message)
			end)
			ctx.add("c", "Code action at diagnostic", ctx.after_close(function()
				goto_item(item)
				vim.lsp.buf.code_action()
			end))
			ctx.add("A", "Fix with AI (sidekick)", ctx.after_close(function()
				goto_item(item)
				require("sidekick.cli").send({ msg = "Can you fix this diagnostic at {position}?\n" .. d.message })
			end))
		end,
	},
	{
		match = function(source, item)
			return source and source:match("^lsp_.*symbols") and item.name
		end,
		acts = function(ctx)
			local item = ctx.item
			ctx.add("R", "Find references", ctx.after_close(function()
				goto_item(item)
				Snacks.picker.lsp_references()
			end))
			ctx.add("n", "Rename symbol", ctx.after_close(function()
				goto_item(item)
				vim.lsp.buf.rename()
			end))
			ctx.add("I", "Insert symbol name", ctx.after_close(function()
				vim.api.nvim_put({ item.name }, "c", true, true)
			end))
		end,
	},
	{
		match = function(source, item)
			return source == "help" and item.tag
		end,
		acts = function(ctx)
			local tag = ctx.item.tag
			ctx.add("Y", "Copy :help " .. tag, function()
				copy(":help " .. tag)
			end)
		end,
	},
	{
		match = function(source, item)
			return source == "keymaps" and item.item and item.item.lhs
		end,
		acts = function(ctx)
			local lhs = ctx.item.item.lhs
			ctx.add("Y", "Copy lhs", function()
				copy(lhs)
			end)
		end,
	},
	{
		match = function(source)
			return source == "grep" or source == "grep_word" or source == "grep_buffers" or source == "lines"
		end,
		acts = function(ctx)
			local picker = ctx.picker
			ctx.add("e", "Export all to quickfix & edit (wgrep)", ctx.run("qflist_all"))
			ctx.add("r", "Replace in all results (:cdo)", function()
				local f = picker:filter()
				local q = vim.trim(f.search) ~= "" and f.search or f.pattern
				picker:action("qflist_all")
				vim.schedule(function()
					local tail = "/ge | update"
					vim.api.nvim_feedkeys(
						":cdo s/\\V" .. vim.fn.escape(q, [[\/]]) .. "/" .. tail .. vim.keycode(("<Left>"):rep(#tail)),
						"n",
						false
					)
				end)
			end)
		end,
	},
}

local FILE_SOURCES = { files = true, recent = true, git_files = true, explorer = true }

-- actions every picker gets, after the source-specific ones
local function generic_acts(ctx)
	local picker, sel, multi, add = ctx.picker, ctx.sel, ctx.multi, ctx.add
	local source = picker.opts.source
	local paths = {}
	for _, it in ipairs(sel) do
		if it.file then
			paths[#paths + 1] = Snacks.picker.util.path(it)
		end
	end
	local path = ctx.item.file and Snacks.picker.util.path(ctx.item) or nil
	local dir = path and (vim.fn.isdirectory(path) == 1 and path or vim.fs.dirname(path)) or nil

	add("o", "Open", ctx.run("confirm"))
	-- early so it's visible in the 10-row menu
	local target = require("config.embark.target")
	if path and target.open_in_obsidian(path, true) then
		add("N", "Open in Obsidian app", function()
			target.open_in_obsidian(path)
		end)
	end
	if path then
		add("s", "Open in split", ctx.run("split"))
		add("v", "Open in vsplit", ctx.run("vsplit"))
		add("t", "Open in tab", ctx.run("tab"))
	end
	if path or ctx.item.buf then
		local item = ctx.item
		add("O", "Open in other window", ctx.after_close(function()
			ui.other_window()
			goto_item(item)
		end))
	end
	add("q", "Export selected to quickfix (embark-export)", ctx.run("qflist"))
	add("Q", "Export all to quickfix", ctx.run("qflist_all"))
	add("b", "Become another picker (embark-become)", function()
		become(picker)
	end)
	add("C", multi and ("Collect %d selected (embark-collect)"):format(#sel) or "Collect all results (embark-collect)", function()
		collect.collect(picker, multi and sel or picker:items())
	end)
	if collect.of(picker) then
		add("X", multi and "Remove selected from collection" or "Remove from collection", function()
			collect.remove(picker, sel)
		end)
	end
	add("a", "Send to AI (sidekick)", ctx.run("sidekick_send"))
	add("w", "Copy text", function()
		local texts = vim.tbl_map(function(it)
			return it.text or ""
		end, sel)
		copy(table.concat(texts, "\n"))
	end)
	if #paths > 0 then
		local rels = vim.tbl_map(function(p)
			return vim.fn.fnamemodify(p, ":~:.")
		end, paths)
		add("y", multi and "Copy paths" or "Copy path", function()
			copy(table.concat(paths, "\n"))
		end)
		add("i", multi and "Insert relative paths" or "Insert relative path", ctx.after_close(function()
			vim.api.nvim_put({ table.concat(rels, " ") }, "c", true, true)
		end))
	end
	if path then
		add("d", "Open directory in explorer (dired)", ctx.after_close(function()
			require("mini.files").open(dir, false)
		end))
		add("g", "Grep in directory", ctx.after_close(function()
			Snacks.picker.grep({ cwd = dir })
		end))
		add("f", "Find files in directory", ctx.after_close(function()
			Snacks.picker.files({ cwd = dir })
		end))
		add("x", "Open with system app", function()
			vim.ui.open(path)
		end)
	end
	local files = vim.tbl_filter(function(p)
		return vim.fn.isdirectory(p) == 0
	end, paths)
	if #files > 0 and FILE_SOURCES[source] then
		add("D", #files > 1 and ("Delete %d files"):format(#files) or "Delete file", function()
			local what = #files > 1 and (#files .. " files") or vim.fn.fnamemodify(files[1], ":~:.")
			if not confirm("Delete " .. what .. "?") then
				return
			end
			for _, p in ipairs(files) do
				local ok, err = os.remove(p)
				if ok then
					local b = vim.fn.bufnr(p)
					if b ~= -1 then
						Snacks.bufdelete({ buf = b, force = true })
					end
				else
					notify("Delete failed: " .. tostring(err), vim.log.levels.ERROR)
				end
			end
			notify("Deleted " .. what)
			picker.list:set_selected()
			picker:find() -- refresh results
		end)
	end
	return path
end

---@param picker snacks.Picker
---@param item snacks.picker.Item?
return function(picker, item)
	if not item then
		return
	end
	local acts, add = ui.builder()
	local sel = picker:selected({ fallback = true }) -- embark-act-all: marked items
	local ctx = {
		picker = picker,
		item = item,
		sel = sel,
		multi = #sel > 1,
		add = add,
		-- run a snacks picker action on the (still open) original picker
		run = function(name)
			return function()
				picker:action(name)
			end
		end,
		-- close the picker first, then do something in the editor
		after_close = function(fn)
			return function()
				picker:close()
				vim.schedule(fn)
			end
		end,
	}

	local source = picker.opts.source
	for _, s in ipairs(SOURCES) do
		if s.match(source, item) then
			s.acts(ctx)
		end
	end
	local path = generic_acts(ctx)

	local label = ctx.multi and (#sel .. " items")
		or (path and vim.fn.fnamemodify(path, ":t") or vim.trim(item.text or ""))
	ui.menu("Act on " .. label, acts, ui.hold(picker))
end
