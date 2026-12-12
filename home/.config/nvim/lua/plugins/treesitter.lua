return {
	{
		"nvim-treesitter/nvim-treesitter",
		lazy = false,
		build = ":TSUpdate",
		config = function()
			local languages = {
				"bash",
				"diff",
				"html",
				"javascript",
				"jsdoc",
				"json",
				"lua",
				"luadoc",
				"luap",
				"markdown",
				"markdown_inline",
				"printf",
				"query",
				"regex",
				"latex",
				"typst",
				"comment",
				"toml",
				"tsx",
				"typescript",
				"vim",
				"vimdoc",
				"xml",
				"yaml",
				"json5",
				"rust",
				"ron",
				"go",
				"gomod",
				"gowork",
				"gosum",
				"svelte",
				"prisma",
				"pug",
				"vue",
				"helm",
				"haskell",
			}

			require("nvim-treesitter").setup({})
			require("nvim-treesitter").install(languages)

			-- main branch does not enable highlighting; Neovim only auto-starts
			-- lua/markdown/help/query via ftplugin. Snacks grep preview also
			-- calls vim.treesitter.start itself once parsers are available.
			vim.api.nvim_create_autocmd("FileType", {
				group = vim.api.nvim_create_augroup("treesitter_highlight", { clear = true }),
				callback = function(ev)
					local lang = vim.treesitter.language.get_lang(ev.match)
					if not lang then
						return
					end
					pcall(vim.treesitter.start, ev.buf, lang)
				end,
			})
		end,
	},
}
