return {
	{
		"Saecki/crates.nvim",
		config = function()
			vim.api.nvim_create_autocmd({ "BufRead", "BufNewFile" }, {
				pattern = "Cargo.toml",
				once = true,
				callback = function()
					require("crates").setup({
						completion = {
							crates = {
								enabled = true,
							},
						},
						lsp = {
							enabled = true,
							actions = true,
							completion = true,
							hover = true,
						},
					})
				end,
			})
		end,
	},
	{
		"mrcjkb/rustaceanvim",
		version = "^9",
		config = function()
			-- rustaceanvim configuration
			local opts = {
				server = {
					default_settings = {
						-- rust-analyzer language server configuration
						["rust-analyzer"] = {
							cargo = {
								allFeatures = true,
								loadOutDirsFromCheck = true,
								buildScripts = {
									enable = true,
								},
							},
							checkOnSave = {
								enable = true,
							},
							diagnostics = {
								enable = true,
							},
							procMacro = {
								enable = true,
							},
							files = {
								exclude = {
									".direnv",
									".git",
									".jj",
									".github",
									".gitlab",
									"bin",
									"node_modules",
									"target",
									"venv",
									".venv",
								},
								-- Avoid Roots Scanned hanging, see https://github.com/rust-lang/rust-analyzer/issues/12613#issuecomment-2096386344
								watcher = "client",
							},
						},
					},
				},
			}

			local codelldb = vim.fn.exepath("codelldb")
			local codelldb_lib_ext = io.popen("uname"):read("*l") == "Linux" and ".so" or ".dylib"
			local library_path = vim.fn.expand("$MASON/opt/lldb/lib/liblldb" .. codelldb_lib_ext)
			opts.dap = {
				adapter = require("rustaceanvim.config").get_codelldb_adapter(codelldb, library_path),
			}

			vim.g.rustaceanvim = opts
		end,
	},
}
