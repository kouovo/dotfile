-- Editable quickfix (like Emacs wgrep):
--   Snacks grep -> <C-q> sends results to quickfix -> edit lines in the
--   quickfix buffer -> :w writes the changes back to the files.
return {
	{
		"stevearc/quicker.nvim",
		event = "FileType qf",
		opts = {
			keys = {
				-- expand / collapse surrounding context lines
				{
					">",
					function()
						require("quicker").expand({ before = 2, after = 2, add_to_existing = true })
					end,
					desc = "Expand quickfix context",
				},
				{
					"<",
					function()
						require("quicker").collapse()
					end,
					desc = "Collapse quickfix context",
				},
			},
		},
		keys = {
			{
				"<leader>q",
				function()
					require("quicker").toggle()
				end,
				desc = "Toggle quickfix",
			},
		},
	},
}
