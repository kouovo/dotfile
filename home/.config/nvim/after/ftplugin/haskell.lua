-- Haskell keymaps (haskell-tools.nvim). <leader>h* is taken by gitsigns, so the
-- Haskell-specific ones go under <localleader> (\). Generic LSP keys (gd, gr,
-- <leader>ca, <leader>cr, <leader>cf) come from config/lsp.lua.
local ht = require("haskell-tools")
local bufnr = vim.api.nvim_get_current_buf()

local function map(lhs, rhs, desc)
	vim.keymap.set("n", lhs, rhs, { silent = true, buffer = bufnr, desc = "Haskell: " .. desc })
end

-- Hover with actions (go to definition/docs, hoogle search, ...)
map("K", function()
	vim.cmd.Haskell({ "hover" })
end, "Hover actions")

map("<localleader>l", vim.lsp.codelens.run, "Run code lens")
map("<localleader>s", ht.hoogle.hoogle_signature, "Hoogle signature")
map("<localleader>e", ht.lsp.buf_eval_all, "Evaluate all >>> snippets")

-- GHCi REPL (cabal repl / stack ghci depending on the project)
map("<localleader>r", ht.repl.toggle, "Toggle package REPL")
map("<localleader>f", function()
	ht.repl.toggle(vim.api.nvim_buf_get_name(0))
end, "Toggle REPL for buffer")
map("<localleader>q", ht.repl.quit, "Quit REPL")
map("<localleader>R", ht.repl.reload, "Reload REPL")
