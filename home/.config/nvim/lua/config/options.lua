local opt = vim.opt
vim.g.mapleader = " "
vim.g.maplocalleader = "\\"
vim.g.c_syntax_for_h = 1 -- treat *.h as C, not C++

opt.cursorline = true
opt.number = true
opt.relativenumber = true
opt.signcolumn = "yes"
opt.termguicolors = true

-- No statusline: the header is drawn in the winbar (see plugins/lualine.lua).
-- laststatus=0 only hides the bottom window's statusline, so the statusline of
-- windows above a horizontal split can't be removed; draw it as a blank gap.
opt.laststatus = 0
opt.statusline = "%#Normal# "
opt.pumblend = 0
opt.pumheight = 14
opt.ruler = false
opt.showcmd = false -- pending-key display in the last line (was hidden by noice before)
opt.fillchars = {
	fold = " ",
	diff = "╱",
	eob = " ",
	stl = " ", -- explicit, otherwise nvim fills with "^" when StatusLine == StatusLineNC
	stlnc = " ",
	vert = " ", -- no vertical split line, just a blank column
}
opt.list = true
opt.listchars = { tab = "  ", trail = "·", nbsp = "␣" }
opt.showmode = false
opt.smoothscroll = false

opt.splitbelow = true
opt.splitright = true
opt.splitkeep = "screen" -- keep text above still when bottom splits (snacks etc.) open
opt.winminwidth = 5

opt.conceallevel = 2
vim.g.markdown_recommended_style = 0

vim.o.exrc = true
opt.autowrite = true

-- Use the terminal clipboard over SSH instead of silently disabling `+`.
if vim.env.SSH_TTY then
	local osc52 = require("vim.ui.clipboard.osc52")
	vim.g.clipboard = {
		name = "OSC 52",
		copy = {
			["+"] = osc52.copy("+"),
			["*"] = osc52.copy("*"),
		},
		paste = {
			["+"] = osc52.paste("+"),
			["*"] = osc52.paste("*"),
		},
	}
end
opt.clipboard = "unnamedplus"
opt.confirm = true
opt.expandtab = true
opt.formatoptions = "jcroqlnt"
opt.grepformat = "%f:%l:%c:%m"
opt.grepprg = "rg"
opt.ignorecase = true
opt.inccommand = "nosplit"
opt.jumpoptions = "view"
opt.linebreak = true
opt.mouse = "a"
opt.scrolloff = 4
opt.sessionoptions = { "buffers", "curdir", "tabpages", "winsize", "help", "globals", "skiprtp", "folds" }
opt.shiftround = true
opt.shiftwidth = 2
opt.shortmess:append({ W = true, I = true, c = true, C = true })
opt.sidescrolloff = 8
opt.smartcase = true
opt.smartindent = true
opt.spelllang = { "en" }
opt.tabstop = 2
opt.timeoutlen = 300
opt.undofile = true
opt.undolevels = 10000
opt.updatetime = 200
opt.virtualedit = "block"
opt.wrap = false
opt.swapfile = false

vim.opt.showtabline = 0

vim.g.ui_border = "none"
vim.o.winborder = "none"
