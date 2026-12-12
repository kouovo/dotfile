return {
	{
		"esmuellert/codediff.nvim",
	},
	{
		"NeogitOrg/neogit",
		dependencies = {
			"nvim-lua/plenary.nvim",
			"esmuellert/codediff.nvim",
		},
		cmd = "Neogit",
		keys = {
			{
				"<leader>gg",
				function()
					require("neogit").open({ kind = "tab" }) -- fullscreen in its own tab
				end,
				desc = "Neogit",
			},
		},
		opts = {
			kind = "tab",
		},
	},
}
