local function augroup(name)
	return vim.api.nvim_create_augroup("kickstart_" .. name, { clear = true })
end

vim.api.nvim_create_autocmd("TextYankPost", {
	desc = "Highlight when yanking (copying) text",
	group = augroup("kickstart-highlight-yank"),
	callback = function()
		vim.highlight.on_yank()
	end,
})

-- Fix conceallevel for json files
vim.api.nvim_create_autocmd({ "FileType" }, {
	group = augroup("json_conceal"),
	pattern = { "json", "jsonc", "json5" },
	callback = function()
		vim.opt_local.conceallevel = 0
	end,
})

-- darkman's desktop.sh pokes running nvim instances with SIGUSR1 after a
-- system theme switch: the terminal's DEC 2031 notification can be missed
-- (e.g. after suspend/resume). Setting 'background' reloads koda.
local function read_darkmode()
	local path = vim.fs.joinpath(vim.env.HOME or "", ".config", ".darkmode")
	local ok, lines = pcall(vim.fn.readfile, path)
	if not ok then
		return nil
	end
	local mode = vim.trim(lines[1] or "")
	if mode == "true" then
		return "dark"
	elseif mode == "false" then
		return "light"
	end
	return nil
end

vim.api.nvim_create_autocmd("Signal", {
	group = augroup("darkmode_signal"),
	pattern = "SIGUSR1",
	callback = function()
		-- Setting 'background' directly inside an autocmd does not emit
		-- ColorScheme, so plugins that only rebuild their highlight groups on
		-- ColorScheme (e.g. Neogit) lose their colors after koda's `hi clear`.
		-- Defer to the main loop so the ColorScheme autocmds run normally.
		vim.schedule(function()
			local background = read_darkmode()
			if background and vim.o.background ~= background then
				vim.o.background = background
			end
		end)
	end,
	desc = "Reload colorscheme after darkman theme switch",
})

-- Borderless floats (nano-emacs style): tell popups apart from the buffer by a
-- slightly shifted background instead of a border. Works for light and dark.
local function borderless_floats()
	local n = vim.api.nvim_get_hl(0, { name = "Normal", link = false })
	local bg, fg = n.bg or 0x101010, n.fg or 0xb0b0b0
	local function mix(a, b, t)
		local out = 0
		for shift = 16, 0, -8 do
			local ca, cb = bit.band(bit.rshift(a, shift), 0xff), bit.band(bit.rshift(b, shift), 0xff)
			out = out + bit.lshift(math.floor(ca + (cb - ca) * t + 0.5), shift)
		end
		return out
	end
	-- blink, LSP popups (hover, signature, diagnostics), mini.files and snacks get a background
	-- one popup bg for everything below: Normal bg shifted 5% toward fg
	local float_bg = mix(bg, fg, 0.05)
	vim.api.nvim_set_hl(0, "LspFloat", { fg = fg, bg = float_bg })
	vim.api.nvim_set_hl(0, "BlinkCmpMenu", { link = "LspFloat" })
	vim.api.nvim_set_hl(0, "BlinkCmpMenuSelection", { bg = mix(bg, fg, 0.2) })
	-- Generic base groups: every float (any plugin that doesn't define its own
	-- groups, :h popups, vim.lsp floats, ...) and the native popup menu default
	-- to these, so linking them covers all floats at once.
	for _, name in ipairs({ "NormalFloat", "FloatBorder", "FloatFooter", "Pmenu", "PmenuSbar", "PmenuBorder" }) do
		vim.api.nvim_set_hl(0, name, { link = "LspFloat" })
	end
	vim.api.nvim_set_hl(0, "FloatTitle", { fg = fg, bg = float_bg, bold = true })
	vim.api.nvim_set_hl(0, "PmenuSel", { link = "BlinkCmpMenuSelection" })
	vim.api.nvim_set_hl(0, "PmenuThumb", { bg = mix(bg, fg, 0.3) })
	-- blink links these to PmenuKind / PmenuExtra, which carry the Normal bg in
	-- the colorscheme and would paint over the menu bg; keep only their fg.
	local function fg_of(name)
		return vim.api.nvim_get_hl(0, { name = name, link = false }).fg
	end
	vim.api.nvim_set_hl(0, "BlinkCmpKind", { fg = fg_of("PmenuKind") or fg })
	vim.api.nvim_set_hl(0, "BlinkCmpLabelDescription", { fg = fg_of("PmenuExtra") or fg_of("Comment") })
	vim.api.nvim_set_hl(0, "BlinkCmpSource", { fg = fg_of("PmenuExtra") or fg_of("Comment") })
	-- mini.files: same look as the blink menu
	vim.api.nvim_set_hl(0, "MiniFilesNormal", { link = "LspFloat" })
	vim.api.nvim_set_hl(0, "MiniFilesBorder", { link = "LspFloat" })
	vim.api.nvim_set_hl(0, "MiniFilesBorderModified", { fg = fg_of("DiagnosticWarn"), bg = float_bg })
	vim.api.nvim_set_hl(0, "MiniFilesTitle", { fg = fg_of("Comment"), bg = float_bg })
	vim.api.nvim_set_hl(0, "MiniFilesTitleFocused", { fg = fg, bg = float_bg, bold = true })
	vim.api.nvim_set_hl(0, "MiniFilesCursorLine", { link = "BlinkCmpMenuSelection" })
	-- snacks: pickers (incl. vim.ui.select / embark menu), input, generic windows.
	-- SnacksPickerList/Input/Box... link to SnacksPicker by default; the preview
	-- in the main window (vertico layout) keeps Normal.
	for _, name in ipairs({
		"SnacksNormal",
		"SnacksNormalNC",
		"SnacksPicker",
		"SnacksPickerBorder",
		"SnacksInputNormal",
	}) do
		vim.api.nvim_set_hl(0, name, { link = "LspFloat" })
	end
	vim.api.nvim_set_hl(0, "SnacksPickerTitle", { fg = fg, bg = float_bg, bold = true })
	vim.api.nvim_set_hl(0, "SnacksInputBorder", { fg = fg_of("DiagnosticInfo"), bg = float_bg })
	vim.api.nvim_set_hl(0, "SnacksInputTitle", { fg = fg_of("DiagnosticInfo"), bg = float_bg })
	vim.api.nvim_set_hl(0, "SnacksPickerListCursorLine", { link = "BlinkCmpMenuSelection" })
end
borderless_floats()
vim.api.nvim_create_autocmd("ColorScheme", {
	callback = borderless_floats,
	desc = "Shifted background for blink / LSP popups",
})

-- Auxiliary split panes (help, quickfix, terminal, fugitive, ...) get the same
-- shifted background, so they read as "side panels" next to normal buffers.
local panel_buftypes = { help = true, quickfix = true, terminal = true }
local panel_filetypes = {
	qf = true,
	help = true,
	compilation = true, -- compile-mode.nvim (*compilation* buffer)
	man = true,
	checkhealth = true,
	fugitive = true,
	git = true,
	fugitiveblame = true,
	["dap-repl"] = true,
	["dap-view"] = true,
	["dap-view-term"] = true,
}
local panel_winhl = table.concat({
	"Normal:LspFloat",
	"NormalNC:LspFloat",
	"EndOfBuffer:LspFloat",
	"SignColumn:LspFloat",
	"FoldColumn:LspFloat",
	"LineNr:LspFloat",
	"WinBar:LspFloat",
	"WinBarNC:LspFloat",
}, ",")

local function style_panel(win)
	if not vim.api.nvim_win_is_valid(win) or vim.api.nvim_win_get_config(win).relative ~= "" then
		return -- floats are handled by the highlight groups above
	end
	local buf = vim.api.nvim_win_get_buf(win)
	local is_panel = panel_buftypes[vim.bo[buf].buftype] or panel_filetypes[vim.bo[buf].filetype]
	if is_panel then
		vim.wo[win].winhighlight = panel_winhl
		vim.w[win].panel_hl = true
	elseif vim.w[win].panel_hl then
		-- window was reused for a normal buffer: drop the panel look again
		vim.wo[win].winhighlight = ""
		vim.w[win].panel_hl = nil
	end
end

vim.api.nvim_create_autocmd({ "BufWinEnter", "FileType", "TermOpen" }, {
	group = augroup("panel_bg"),
	callback = function(ev)
		for _, win in ipairs(vim.fn.win_findbuf(ev.buf)) do
			style_panel(win)
		end
	end,
	desc = "Shifted background for auxiliary split panes",
})

-- Create missing parent directories on save (find-file "newdir/file.txt" then :w)
vim.api.nvim_create_autocmd("BufWritePre", {
	group = vim.api.nvim_create_augroup("auto_mkdir", { clear = true }),
	callback = function(ev)
		if ev.match:match("^%w[%w+.-]*://") then
			return -- oil-ssh://, fugitive://, ... aren't local paths
		end
		local dir = vim.fs.dirname(vim.fn.fnamemodify(ev.match, ":p"))
		if vim.fn.isdirectory(dir) == 0 then
			vim.fn.mkdir(dir, "p")
		end
	end,
})

-- removes trailing whitespace on save
vim.api.nvim_create_autocmd("BufWritePre", {
	callback = function()
		local save_cursor = vim.fn.getpos(".")
		vim.cmd([[%s/\s\+$//e]])
		vim.fn.setpos(".", save_cursor)
	end,
})

vim.api.nvim_create_autocmd("VimResized", {
	command = "wincmd =",
})

-- no auto continue comments on new line
vim.api.nvim_create_autocmd("FileType", {
	group = augroup("no_auto_comment"),
	callback = function()
		vim.opt_local.formatoptions:remove({ "c", "r", "o" })
	end,
})

-- syntax highlighting for dotenv file
vim.api.nvim_create_autocmd("FileType", {
	group = augroup("dotenv_ft"),
	pattern = { "*.env", "*.env.*" },
	callback = function()
		vim.bo.filetype = "dosini"
	end,
})

-- PDFs always open in zathura: `:e` / pickers / mini.files (BufReadCmd) and
-- vim.ui.open (gx, embark "open with system app") never load them in nvim.
-- Falls back to the system opener when zathura is not installed.
local ui_open = vim.ui.open
local function zathura(path)
	path = vim.fn.fnamemodify(path, ":p")
	if vim.fn.executable("zathura") == 1 then
		vim.system({ "zathura", path }, { detach = true })
	else
		ui_open(path)
	end
end

vim.api.nvim_create_autocmd("BufReadCmd", {
	group = augroup("pdf_zathura"),
	pattern = { "*.pdf", "*.PDF" },
	callback = function(ev)
		zathura(ev.match)
		vim.schedule(function()
			if not vim.api.nvim_buf_is_valid(ev.buf) then
				return
			end
			-- Snacks.bufdelete keeps windows open (switches them to the alternate buffer)
			if not pcall(Snacks.bufdelete, { buf = ev.buf, force = true, wipe = true }) then
				pcall(vim.api.nvim_buf_delete, ev.buf, { force = true })
			end
		end)
	end,
})

---@diagnostic disable-next-line: duplicate-set-field
vim.ui.open = function(path, opt)
	if type(path) == "string" and path:lower():match("%.pdf$") and not path:match("^%a+://") then
		zathura(vim.fn.expand(path))
		return nil
	end
	return ui_open(path, opt)
end
