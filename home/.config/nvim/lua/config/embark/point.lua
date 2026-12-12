-- embark-act at point: actions for the selection / thing under the cursor.
local ui = require("config.embark.ui")
local target = require("config.embark.target")

local copy = ui.copy

local function number_acts(add, word)
	local n = tonumber(word)
	if not n or n ~= math.floor(n) or n < 0 then
		return
	end
	local function bin(x)
		local s = ""
		repeat
			s = (x % 2) .. s
			x = math.floor(x / 2)
		until x == 0
		return "0b" .. s
	end
	local forms = { tostring(n), ("0x%x"):format(n), ("0o%o"):format(n), bin(n) }
	add("#", ("Convert number (%s)"):format(table.concat(forms, " ")), function()
		local acts, sub = ui.builder()
		for i, f in ipairs(forms) do
			sub(tostring(i), "Replace with " .. f, function()
				vim.cmd("normal! ciw" .. f)
			end)
			sub("y" .. i, "Copy " .. f, function()
				copy(f)
			end)
		end
		ui.menu("Number " .. word, acts, ui.keep_view())
	end)
end

local function color_acts(add, hex)
	local h = hex:sub(2)
	if #h == 3 then
		h = h:gsub(".", "%0%0")
	end
	local r, g, b = tonumber(h:sub(1, 2), 16), tonumber(h:sub(3, 4), 16), tonumber(h:sub(5, 6), 16)
	local rgb = ("rgb(%d, %d, %d)"):format(r, g, b)
	add("#", "Copy color as " .. rgb, function()
		copy(rgb)
	end)
end

local function selection_acts(add)
	local text = target.visual_text()
	vim.api.nvim_feedkeys(vim.keycode("<Esc>"), "nx", false)
	local one = text:gsub("\n.*", "")
	add("g", "Grep project for selection", function()
		Snacks.picker.grep({ search = one, regex = false })
	end)
	add("o", "Occur selection in buffer", function()
		Snacks.picker.lines({ pattern = one, layout = { preset = "vertico" } })
	end)
	add("r", "Replace selection in buffer", function()
		local pat = vim.fn.escape(one, [[\/]])
		vim.api.nvim_feedkeys(":%s/\\V" .. pat .. "//g" .. vim.keycode("<Left><Left>"), "n", false)
	end)
	add("m", "Multicursor on all matches", function()
		vim.cmd("normal! gv")
		require("multicursor-nvim").matchAllAddCursors()
	end)
	add("w", "Copy selection", function()
		copy(text)
	end)
	add("a", "Send selection to AI (sidekick)", function()
		require("sidekick.cli").send({ msg = text })
	end)
	add("s", "Search the web", function()
		target.web_search(one)
	end)
end

return function()
	local acts, add = ui.builder()

	if target.is_visual() then
		selection_acts(add)
		return ui.menu("Act on selection", acts, ui.keep_view(true))
	end

	local word = vim.fn.expand("<cword>")
	local label = word
	local special = false -- cursor is on a URL / file path / link: skip symbol actions
	local lnum = vim.fn.line(".") - 1
	local is_file_buf = vim.bo.buftype == ""

	-- URL
	local url = target.url()
	if url then
		label, special = url, true
		add("x", "Open URL in browser", function()
			vim.ui.open(url)
		end)
		add("y", "Copy URL", function()
			copy(url)
		end)
	end

	-- obsidian [[wiki link]]
	local wikilink = target.wikilink()
	if wikilink then
		label, special = wikilink, true
		add("O", "Follow note link", function()
			target.follow_wikilink(wikilink)
		end)
		add("U", "Backlinks of linked note", function()
			target.wikilink_backlinks(wikilink)
		end)
		local note = target.resolve_wikilink(wikilink)
		if note and target.open_in_obsidian(note, true) then
			add("o", "Open linked note in Obsidian app", function()
				target.open_in_obsidian(note)
			end)
		end
	end

	-- file path (relative to cwd or to the current file)
	local p, cfile, is_dir
	if not url and not wikilink then
		p, cfile, is_dir = target.path()
	end
	if p then
		label, special = cfile, true
		add("f", is_dir and "Open directory in explorer" or "Open file", function()
			target.open_path(p, is_dir)
		end)
		if not is_dir then
			add("v", "Open file in vsplit", function()
				vim.cmd.vsplit(vim.fn.fnameescape(p))
			end)
		end
		add("O", is_dir and "Open directory in other window" or "Open file in other window", function()
			ui.other_window()
			target.open_path(p, is_dir)
		end)
		add("y", "Copy absolute path", function()
			copy(p)
		end)
	end

	-- diagnostics on this line
	local diags = vim.diagnostic.get(0, { lnum = lnum })
	if #diags > 0 then
		local msgs = table.concat(vim.tbl_map(function(d)
			return d.message
		end, diags), "\n")
		add("e", "Show diagnostic", function()
			vim.diagnostic.open_float({ scope = "line" })
		end)
		add("E", "Copy diagnostic message", function()
			copy(msgs)
		end)
		add("A", "Fix diagnostic with AI (sidekick)", function()
			require("sidekick.cli").send({ msg = "Can you fix this diagnostic at {position}?\n" .. msgs })
		end)
	end

	-- colour / number literals
	local hex = target.hex_color()
	if hex then
		color_acts(add, hex)
	elseif not special then
		number_acts(add, word)
	end

	-- LSP symbol
	local has_lsp = #vim.lsp.get_clients({ bufnr = 0 }) > 0
	if has_lsp and word ~= "" and not special then
		add("d", "Go to definition", function()
			Snacks.picker.lsp_definitions()
		end)
		add("R", "Find references", function()
			Snacks.picker.lsp_references()
		end)
		add("I", "Find implementations", function()
			Snacks.picker.lsp_implementations()
		end)
		add("t", "Go to type definition", function()
			Snacks.picker.lsp_type_definitions()
		end)
		add("n", "Rename symbol", function()
			vim.lsp.buf.rename()
		end)
		add("K", "Hover docs", function()
			vim.lsp.buf.hover()
		end)
	end
	if has_lsp then
		add("c", "Code action", function()
			vim.lsp.buf.code_action()
		end)
	end

	-- debugging / logging (real file buffers only)
	if is_file_buf then
		if word ~= "" and not special and pcall(require, "chainsaw") then
			add("l", "Insert variable log (chainsaw)", function()
				require("chainsaw").variableLog()
			end)
			add("L", "Insert object log (chainsaw)", function()
				require("chainsaw").objectLog()
			end)
		end
		local ok_dap, dap = pcall(require, "dap")
		if ok_dap then
			add("B", "Toggle breakpoint", dap.toggle_breakpoint)
			add("C", "Conditional breakpoint", function()
				vim.ui.input({ prompt = "Breakpoint condition: " }, function(cond)
					if cond and cond ~= "" then
						dap.set_breakpoint(cond)
					end
				end)
			end)
			if dap.session() and word ~= "" then
				add("?", "Evaluate in debugger", function()
					require("dap-view").hover(word, true)
				end)
			end
		end
	end

	-- git
	local ok_gs, gs = pcall(require, "gitsigns")
	local in_git = ok_gs and vim.b.gitsigns_head ~= nil
	local hunks = in_git and gs.get_hunks and gs.get_hunks() or {}
	for _, h in ipairs(hunks or {}) do
		local first = h.added.start
		local last = first + math.max(h.added.count, 1) - 1
		if lnum + 1 >= first and lnum + 1 <= last then
			add("hp", "Preview git hunk", gs.preview_hunk)
			add("hs", "Stage git hunk", gs.stage_hunk)
			add("hr", "Reset git hunk", gs.reset_hunk)
			break
		end
	end
	if in_git then
		add("b", "Git blame line", function()
			gs.blame_line({ full = true })
		end)
		add("G", "Open line on GitHub", function()
			Snacks.gitbrowse({ what = "permalink" })
		end)
		add("Y", "Copy GitHub permalink", function()
			Snacks.gitbrowse({ what = "permalink", open = copy, notify = false })
		end)
	end

	-- plain word
	if word ~= "" and not special then
		add("g", "Grep project for word", function()
			Snacks.picker.grep_word()
		end)
		add("o", "Occur word in buffer", function()
			Snacks.picker.lines({ pattern = word, layout = { preset = "vertico" } })
		end)
		add("r", "Replace word in buffer", function()
			vim.api.nvim_feedkeys(
				":%s/\\<" .. word .. "\\>/" .. word .. "/g" .. vim.keycode("<Left><Left>"),
				"n",
				false
			)
		end)
		add("m", "Multicursor on all matches", function()
			require("multicursor-nvim").matchAllAddCursors()
		end)
		add("S", "Select treesitter node (flash)", function()
			require("flash").treesitter()
		end)
		if vim.bo.filetype == "lua" or vim.bo.filetype == "vim" or vim.bo.filetype == "help" then
			add("H", "Vim :help for word", function()
				pcall(vim.cmd.help, word)
			end)
		end
		add("s", "Search the web", function()
			target.web_search(word)
		end)
		add("w", "Copy word", function()
			copy(word)
		end)
	end
	-- current note of the obsidian vault
	local bufpath = vim.api.nvim_buf_get_name(0)
	if is_file_buf and bufpath ~= "" and target.open_in_obsidian(bufpath, true) then
		add("N", "Open this note in Obsidian app", function()
			target.open_in_obsidian(bufpath)
		end)
	end
	add("a", "Ask AI about this (sidekick)", function()
		require("sidekick.cli").send({ msg = "{this}" })
	end)

	if #acts == 0 then
		return ui.notify("Nothing to act on")
	end
	ui.menu("Act on " .. label, acts, ui.keep_view())
end
