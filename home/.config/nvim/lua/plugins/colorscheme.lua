return {
	{
		"oskarnurm/koda.nvim",
		lazy = false,
		priority = 1000,
		config = function()
			local function remove_italic_only()
				for _, group in ipairs(vim.fn.getcompletion("", "highlight")) do
					local hl = vim.api.nvim_get_hl(0, { name = group })

					if hl.italic then
						hl.italic = false -- 仅移除 italic
						vim.api.nvim_set_hl(0, group, hl)
					end
				end
			end
			vim.api.nvim_create_autocmd({ "ColorScheme" }, {
				pattern = "*",
				callback = remove_italic_only,
			})
			require("koda").setup({
				theme = { dark = "dark", light = "light" },
			})

			vim.cmd("colorscheme koda") -- auto-switches between 'moss' and 'glade'
		end,
	},
}
