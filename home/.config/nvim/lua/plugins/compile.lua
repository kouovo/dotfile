-- Emacs M-x compile: run a command into a *compilation* buffer whose error
-- locations are jumpable (<CR> on a line, ]c / [c), `g` reruns.
return {
	{
		"ej-shafran/compile-mode.nvim",
		version = "^5.0.0",
		dependencies = { "nvim-lua/plenary.nvim" },
		cmd = { "Compile", "Recompile" },
		keys = {
			{ "<leader>cc", "<cmd>Compile<cr>", desc = "Compile" },
			{ "<leader>cC", "<cmd>Recompile<cr>", desc = "Recompile" },
			-- next-error / previous-error (matches ]q ]d ]e style); diff mode keeps native ]c/[c
			{
				"]c",
				function()
					return vim.wo.diff and "]c" or "<cmd>NextError<cr>"
				end,
				expr = true,
				desc = "Next compile error",
			},
			{
				"[c",
				function()
					return vim.wo.diff and "[c" or "<cmd>PrevError<cr>"
				end,
				expr = true,
				desc = "Prev compile error",
			},
		},
		init = function()
			---@type CompileModeOpts
			vim.g.compile_mode = {
				input_word_completion = true, -- tab completion in the prompt with blink.cmp
				bang_expansion = true, -- expand % / # like :!
				recompile_no_fail = true, -- :Recompile with no history falls back to :Compile
				default_command = "",
			}
			-- Emacs compilation-mode keys: g = recompile, q = quit window
			vim.api.nvim_create_autocmd("FileType", {
				pattern = "compilation",
				callback = function(ev)
					vim.keymap.set(
						"n",
						"r",
						"<cmd>Recompile<cr>",
						{ buffer = ev.buf, nowait = true, desc = "Recompile" }
					)
					vim.keymap.set("n", "q", "<cmd>close<cr>", { buffer = ev.buf, nowait = true, desc = "Close" })
				end,
			})
		end,
	},
}
