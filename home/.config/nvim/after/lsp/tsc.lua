-- nvim-lspconfig's native `tsc` config may not resolve `cmd` correctly
-- when the Mason executable is the intended server.
local tsc = vim.fn.stdpath("data") .. "/mason/bin/tsc"
return {
	cmd = { tsc, "--lsp", "--stdio" },
}
