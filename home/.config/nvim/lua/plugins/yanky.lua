return {
	{
		"gbprod/yanky.nvim",
		config = function()
			require("yanky").setup()

			vim.keymap.set({ "n", "x" }, "<leader>p", function()
				vim.cmd([[YankyRingHistory]])
			end, {
				desc = "Yank",
			})

			vim.keymap.set({ "n", "x" }, "y", "<Plug>(YankyYank)", { desc = "Yank Text", remap = true })
			vim.keymap.set({ "n", "x" }, "p", "<Plug>(YankyPutAfter)", { desc = "Put Text After Cursor", remap = true })
			vim.keymap.set({ "n", "x" }, "P", "<Plug>(YankyPutBefore)", { desc = "Put Text Before Cursor", remap = true })
			vim.keymap.set({ "n", "x" }, "gp", "<Plug>(YankyGPutAfter)", { desc = "Put Text After Selection", remap = true })
			vim.keymap.set({ "n", "x" }, "gP", "<Plug>(YankyGPutBefore)", { desc = "Put Text Before Selection", remap = true })
			vim.keymap.set("n", "[y", "<Plug>(YankyCycleForward)", { desc = "Cycle Forward Through Yank History", remap = true })
			vim.keymap.set("n", "]y", "<Plug>(YankyCycleBackward)", { desc = "Cycle Backward Through Yank History", remap = true })
			vim.keymap.set(
				"n",
				"]p",
				"<Plug>(YankyPutIndentAfterLinewise)",
				{ desc = "Put Indented After Cursor (Linewise)", remap = true }
			)
			vim.keymap.set(
				"n",
				"[p",
				"<Plug>(YankyPutIndentBeforeLinewise)",
				{ desc = "Put Indented Before Cursor (Linewise)", remap = true }
			)
			vim.keymap.set(
				"n",
				"]P",
				"<Plug>(YankyPutIndentAfterLinewise)",
				{ desc = "Put Indented After Cursor (Linewise)", remap = true }
			)
			vim.keymap.set(
				"n",
				"[P",
				"<Plug>(YankyPutIndentBeforeLinewise)",
				{ desc = "Put Indented Before Cursor (Linewise)", remap = true }
			)
			vim.keymap.set("n", "=p", "<Plug>(YankyPutAfterFilter)", { desc = "Put After Applying a Filter", remap = true })
			vim.keymap.set("n", "=P", "<Plug>(YankyPutBeforeFilter)", { desc = "Put Before Applying a Filter", remap = true })
		end,
	},
}
