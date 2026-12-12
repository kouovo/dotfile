-- Soft wrap for long markdown lines (Obsidian vault).
-- linebreak and j/k -> gj/gk are already set globally (config/options.lua, config/keymaps.lua).
local o = vim.opt_local

o.wrap = true
o.breakindent = true
o.breakindentopt = "" -- recommended with render-markdown quote.repeat_linebreak
o.showbreak = "  "
o.smoothscroll = true
