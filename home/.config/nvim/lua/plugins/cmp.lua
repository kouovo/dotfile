return {
	{
		"Saghen/blink.cmp",
		version = "1.*",
		config = function()
			vim.api.nvim_create_autocmd({ "InsertEnter", "CmdlineEnter" }, {
				group = vim.api.nvim_create_augroup("SetupCompletion", { clear = true }),
				once = true,
				callback = function()
					require("blink.cmp").setup({
						keymap = {
							preset = "super-tab",
							["<C-j>"] = { "snippet_forward", "fallback" },
							["<C-k>"] = { "snippet_backward", "fallback" },
							["enter"] = { "accept", "fallback" },
							["<C-n>"] = { "show", "select_next", "fallback" },
						},
						sources = {
							default = { "lsp", "path", "snippets", "buffer" },
						},
						cmdline = {
							completion = {
								menu = {
									auto_show = true,
								},
							},
						},
						completion = {
							trigger = {
								show_on_backspace_in_keyword = true,
								show_on_insert = false,
								show_on_blocked_trigger_characters = { " ", "\n", "\t", "*" },
							},
							menu = {
								border = vim.g.ui_border,
								scrollbar = true,
								draw = {
									columns = {
										{ "label", "label_description", gap = 1 },
										{ "kind_icon", "kind" },
									},
								},
								winhighlight = "Normal:BlinkCmpMenu,FloatBorder:FloatBorder,CursorLine:BlinkCmpMenuSelection,Search:None",
							},
							documentation = {
								window = {
									border = vim.g.ui_border,
									scrollbar = false,
									winhighlight = "Normal:BlinkCmpMenu,FloatBorder:FloatBorder,CursorLine:BlinkCmpDocCursorLine,Search:None",
								},
							},
						},
						signature = { enabled = false },
						appearance = {
							nerd_font_variant = "normal",
						},
						fuzzy = {
							implementation = "rust",
						},
					})
				end,
			})
		end,
	},
}
