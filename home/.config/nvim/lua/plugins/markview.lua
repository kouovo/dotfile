return {
	{
		"MeanderingProgrammer/render-markdown.nvim",
		config = function()
			require("render-markdown").setup({
				code = {
					conceal_delimiters = false,
					border = "thin",
					sign = false,
					width = "block",
					right_pad = 1,
				},
				heading = {
					sign = false,
					icons = {},
				},
				checkbox = {
					enabled = false,
				},
				-- keep the callout/quote bar on wrapped lines (needs breakindent/showbreak, see after/ftplugin/markdown.lua)
				quote = {
					repeat_linebreak = true,
				},
				-- wrap wide tables cell by cell instead of breaking the raw row
				pipe_table = {
					wrap = true,
				},
			})

			-- vim.api.nvim_create_autocmd("FileType", {
			-- 	pattern = "markdown",
			-- 	callback = function()
			-- 		vim.opt_local.wrap = true
			-- 		vim.opt_local.linebreak = true
			-- 		vim.opt_local.breakindent = true
			-- 	end,
			-- })
		end,
	},
	{
		"blackhat-7/vellum.nvim",
		ft = { "markdown", "mdx" },
		keys = {
			{ "<leader>mp", "<cmd>Vellum<cr>", ft = { "markdown", "mdx" }, desc = "Markdown preview (toggle)" },
			{
				"<leader>mz",
				function()
					require("vellum").zoom()
				end,
				ft = { "markdown", "mdx" },
				desc = "Markdown zoom diagram/image",
			},
		},
		opts = {
			size = nil, -- half of the window
			tab = true,
			auto_open = false,
			max_width = 90, -- comfortable reading column
			max_pixels = 5.5e6, -- avoid huge images being silently dropped (tmux passthrough)
		},
	},
}
