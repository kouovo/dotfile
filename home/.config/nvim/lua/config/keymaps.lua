local map = vim.keymap.set

map({ "n", "x" }, "j", "v:count == 0 ? 'gj' : 'j'", { desc = "Down", expr = true, silent = true })
map({ "n", "x" }, "k", "v:count == 0 ? 'gk' : 'k'", { desc = "Up", expr = true, silent = true })

-- windows
-- <C-h/j/k/l>: plugins/vim-tmux-navigator.lua
map("n", "<leader>wq", "<C-w>c", { desc = "Close window", remap = true })
map("n", "<leader>wo", "<cmd>only<cr>", { desc = "Close Other window", remap = true })
map("n", "<leader>wv", "<C-w>v", { desc = "Ver", remap = true })
map("n", "<leader>ws", "<C-w>s", { desc = "Hor", remap = true })
map("n", "<leader>wz", function()
	if vim.t.window_zoomed then
		vim.cmd("wincmd =")
		vim.t.window_zoomed = false
	else
		vim.cmd("wincmd |")
		vim.cmd("wincmd _")
		vim.t.window_zoomed = true
	end
end, { desc = "Zoom/Unzoom window" })

-- buffers
map("n", "<S-h>", "<cmd>bprevious<cr>", { desc = "Prev Buffer" })
map("n", "<S-l>", "<cmd>bnext<cr>", { desc = "Next Buffer" })
map("n", "<leader>bb", "<cmd>e #<cr>", { desc = "Switch to Other Buffer" })
map("n", "<leader>`", "<cmd>e #<cr>", { desc = "Switch to Other Buffer" })
map("n", "<leader>ba", function()
	vim.cmd([[%bd | :Alpha]])
end, { desc = "Close all buffers" })

map({ "i", "n" }, "<esc>", "<cmd>noh<cr><esc>", { desc = "Escape and Clear hlsearch" })
map(
	"n",
	"<leader>ur",
	"<Cmd>nohlsearch<Bar>diffupdate<Bar>normal! <C-L><CR>",
	{ desc = "Redraw / Clear hlsearch / Diff Update" }
)

-- https://github.com/mhinz/vim-galore#saner-behavior-of-n-and-n
map("n", "n", "'Nn'[v:searchforward].'zv'", { expr = true, desc = "Next Search Result" })
map("x", "n", "'Nn'[v:searchforward]", { expr = true, desc = "Next Search Result" })
map("o", "n", "'Nn'[v:searchforward]", { expr = true, desc = "Next Search Result" })

map("n", "N", "'nN'[v:searchforward].'zv'", { expr = true, desc = "Prev Search Result" })
map("x", "N", "'nN'[v:searchforward]", { expr = true, desc = "Prev Search Result" })
map("o", "N", "'nN'[v:searchforward]", { expr = true, desc = "Prev Search Result" })

map("i", ",", ",<c-g>u", { desc = "Undo break point after ," })
map("i", ".", ".<c-g>u", { desc = "Undo break point after ." })
map("i", ";", ";<c-g>u", { desc = "Undo break point after ;" })

map({ "i", "x", "n", "s" }, "<C-s>", "<cmd>w<cr><esc>", { desc = "Save File" })

map("v", "<", "<gv", { desc = "Indent left (keep selection)" })
map("v", ">", ">gv", { desc = "Indent right (keep selection)" })

map("n", "gco", "o<esc>Vcx<esc><cmd>normal gcc<cr>fxa<bs>", { desc = "Add Comment Below" })
map("n", "gcO", "O<esc>Vcx<esc><cmd>normal gcc<cr>fxa<bs>", { desc = "Add Comment Above" })

map("n", "[q", vim.cmd.cprev, { desc = "Previous Quickfix" })
map("n", "]q", vim.cmd.cnext, { desc = "Next Quickfix" })

local diagnostic_goto = function(next, severity)
	local count = next and 1 or -1
	severity = severity and vim.diagnostic.severity[severity] or nil
	return function()
		vim.diagnostic.jump({ count = count, severity = severity, float = { border = vim.g.ui_border } })
	end
end

map("n", "<leader>cd", vim.diagnostic.open_float, { desc = "Line Diagnostics" })
map("n", "]d", diagnostic_goto(true), { desc = "Next Diagnostic" })
map("n", "[d", diagnostic_goto(false), { desc = "Prev Diagnostic" })
map("n", "]e", diagnostic_goto(true, "ERROR"), { desc = "Next Error" })
map("n", "[e", diagnostic_goto(false, "ERROR"), { desc = "Prev Error" })
map("n", "]w", diagnostic_goto(true, "WARN"), { desc = "Next Warning" })
map("n", "[w", diagnostic_goto(false, "WARN"), { desc = "Prev Warning" })

-- Select all
map("n", "<C-a>", "gg<S-v>G", { desc = "Select all" })

-- Jumplist
map("n", "<C-m>", "<C-i>", { remap = true, silent = true, desc = "Jump forward (jumplist)" })

map("c", "<C-b>", "<Left>", { desc = "Cursor left" })
map("c", "<C-f>", "<Right>", { desc = "Cursor right" })
map("c", "<M-b>", "<S-Left>", { desc = "Word left" })
map("c", "<M-f>", "<S-Right>", { desc = "Word right" })
