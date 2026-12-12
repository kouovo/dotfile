-- Haskell: haskell-tools.nvim starts and manages haskell-language-server itself,
-- so do NOT add "hls" to vim.lsp.enable() in config/lsp.lua (it would conflict).
-- Toolchain (ghc, cabal, hls) comes from ghcup, not mason: hls must match the
-- project's GHC version. Keymaps live in after/ftplugin/haskell.lua.
return {
	{
		"mrcjkb/haskell-tools.nvim",
		version = "^10",
		lazy = false, -- the plugin lazy-loads itself on the haskell/cabal filetypes
		init = function()
			vim.g.haskell_tools = {
				hls = {
					settings = {
						haskell = {
							-- ormolu is the hls default; use fourmolu if the project has fourmolu.yaml
							formattingProvider = "ormolu",
							cabalFormattingProvider = "cabal-gild",
							plugin = {
								-- unused-import lenses are noisy; keep the code action
								importLens = { codeLensOn = false },
							},
						},
					},
				},
			}
		end,
	},
}
