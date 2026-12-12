return {
	{
		"stevearc/conform.nvim",
		config = function()
			vim.api.nvim_create_user_command("ConformInfo", function()
				require("conform").info()
			end, {})
			vim.api.nvim_create_user_command("FormatEnable", function()
				vim.b.format_on_save = true
			end, {})
			vim.api.nvim_create_user_command("FormatDisable", function()
				vim.b.format_on_save = false
			end, {})

			vim.keymap.set("n", "<leader>cf", function()
				require("conform").format({ async = true, lsp_fallback = true })
			end, { desc = "Format buffer" })

			local js_files = {
				"css",
				"graphql",
				"handlebars",
				"html",
				"javascript",
				"javascriptreact",
				"json",
				"jsonc",
				"scss",
				"typescript",
				"typescriptreact",
				"vue",
				"yaml",
				"svelte",
			}

			local opts = {
				notify_on_error = true,
				formatters = {
					-- ["biome-check"] = {
					-- 	require_cwd = true,
					-- },
					-- oxfmt = {
					-- 	require_cwd = true,
					-- 	cwd = util.root_file({
					-- 		".oxfmtrc.json",
					-- 		".oxfmtrc.jsonc",
					-- 		"oxfmt.config.ts",
					-- 	}),
					-- },
					prettier = {
						require_cwd = true,
					},

					clang_format = {
						prepend_args = { "--style=file", "--fallback-style=LLVM" },
					},
					shfmt = {
						prepend_args = { "-i", "4" },
					},
					-- --silent: keep stdout pure formatted markdown (no leftover diagnostics)
					-- rumdl = {
					-- 	args = { "fmt", "--silent", "--stdin-filename", "$FILENAME", "-" },
					-- },
				},
				formatters_by_ft = {
					c = { "clang_format" },
					lua = { "stylua" },
					sh = { "shfmt" },
					go = { "goimports", "gofumpt" },
					-- markdown = { "rumdl" },
				},
			}

			opts.formatters_by_ft = opts.formatters_by_ft or {}
			for _, ft in ipairs(js_files) do
				opts.formatters_by_ft[ft] = { "prettier" }
			end
			opts.formatters = opts.formatters or {}
			opts.format_on_save = {
				-- These options will be passed to conform.format()
				timeout_ms = 500,
				lsp_format = "fallback",
			}

			require("conform").setup(opts)
		end,
	},
}
