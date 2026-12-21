return {
	{
		"folke/snacks.nvim",
		lazy = false,
		config = function()
			require("snacks").setup({
				terminal = {},
				scroll = {
					enabled = false,
				},
				words = {
					modes = { "n" }, -- no LSP highlight requests while typing
					filter = function(buf)
						return vim.g.snacks_words ~= false
							and vim.b[buf].snacks_words ~= false
							and not vim.tbl_contains({ "bigfile", "svelte", "vue" }, vim.bo[buf].filetype)
					end,
				},
				bigfile = {},
				indent = {
					animate = {
						duration = {
							step = 10,
							duration = 100,
						},
					},
					indent = {
						char = " ",
						only_scope = true,
						only_current = true,
						hl = {
							"SnacksIndent1",
							"SnacksIndent2",
							"SnacksIndent3",
							"SnacksIndent4",
							"SnacksIndent5",
							"SnacksIndent6",
							"SnacksIndent7",
							"SnacksIndent8",
						},
					},
					scope = {
						enabled = true, -- enable highlighting the current scope
						priority = 200,
						char = "┊",
						underline = false, -- underline the start of the scope
						only_current = true, -- only show scope in the current window
						hl = {
							"SnacksIndent1",
							"SnacksIndent2",
							"SnacksIndent3",
							"SnacksIndent4",
							"SnacksIndent5",
							"SnacksIndent6",
							"SnacksIndent7",
							"SnacksIndent8",
						},
					},
				},
				notifier = {
					timeout = 5000, -- default timeout in ms
					top_down = false, -- stack notifications from the bottom-right corner
					margin = { top = 0, right = 1, bottom = 1 }, -- keep clear of statusline/cmdline
				},
				bufdelete = {},
				statuscolumn = {
					folds = {
						open = true, -- show open fold icons
						git_hl = true, -- use Git Signs hl for fold icons
					},
				},
				image = {
					enabled = true,
					-- default list minus pdf: PDFs open in zathura (see config/autocmds.lua)
					-- (list is merged by index, so keep it at least as long as the default)
					formats = {
						"png", "jpg", "jpeg", "gif", "bmp", "webp", "tiff", "heic",
						"avif", "mp4", "mov", "avi", "mkv", "webm", "icns", "icns",
					},
					doc = {
						enabled = true,
						inline = false,
						float = true,
						max_width = 40,
						max_height = 30,
					},
				},
				picker = {
					hidden = true,
					prompt = "> ",
					-- Emacs Vertico + Consult style: docked at the bottom like the
					-- minibuffer, prompt line on top, no borders/separator, preview in the main window
					layouts = {
						vertico = {
							preview = "main",
							layout = {
								box = "vertical",
								backdrop = false,
								position = "bottom",
								width = 0,
								height = 11, -- vertico-count 10 + prompt
								border = "none",
								{ win = "input", height = 1, border = "none" },
								{ win = "list", border = "none" },
								{ win = "preview", width = 0, height = 0, border = "none" },
							},
						},
					},
					layout = { preset = "vertico" },
					sources = {
						files = {
							hidden = true,
							prompt = " Find file: ",
							-- Marginalia-style annotations: permissions, size, mtime (right-aligned)
							format = function(item, picker)
								local ret = Snacks.picker.format.file(item, picker)
								return require("config.file_details").append(ret, item, Snacks.picker.util.path(item))
							end,
						},
						grep = { prompt = " Grep: " },
						buffers = { prompt = " Switch to buffer: " },
						recent = { prompt = " Recent file: " },
						commands = { prompt = " M-x " },
						-- vim.ui.select (yanky ring, code actions, ...): same bottom minibuffer layout,
						-- caller's title becomes the prompt, height shrinks to fit (like vertico-resize)
						select = {
							layout = { preset = "vertico", preview = false }, -- items aren't files
							-- keep the caller's order (global matcher re-sorts by frecency)
							matcher = { sort_empty = false, frecency = false, history_bonus = false },
							config = function(opts)
								local title = vim.trim(((opts.title or ""):gsub("[>:]%s*$", "")))
								if title ~= "" then
									opts.prompt = " " .. title .. ": "
								end
								local fit = opts.layout.config -- select.lua sizes the list to the item count
								opts.layout.config = function(layout)
									if fit then
										fit(layout)
									end
									local h = 1 -- prompt line
									for _, box in ipairs(layout.layout) do
										if box.win == "list" then
											box.height = math.floor(math.min(box.height or 10, 10))
											h = h + box.height
										end
									end
									layout.layout.height = h
								end
								return opts
							end,
						},
						explorer = { hidden = true },
					},
					formatters = {
						file = {
							filename_first = true,
						},
					},
					matcher = {
						sort_empty = true, -- sort results when the search string is empty
						frecency = true, -- frecency bonus
						history_bonus = true, -- give more weight to chronological order
					},
					actions = {
						sidekick_send = function(...)
							return require("sidekick.cli.picker.snacks").send(...)
						end,
						-- Emacs embark-act (see config/embark.lua)
						embark = function(picker, item)
							require("config.embark").act(picker, item)
						end,
					},
					win = {

						input = {
							keys = {
								["<a-f>"] = {
									"sidekick_send",
									mode = { "n", "i" },
								},
								["<c-.>"] = { "embark", mode = { "n", "i" } },
								["<a-a>"] = { "embark", mode = { "n", "i" } }, -- fallback where <C-.> isn't sent
							},
						},
						list = {
							keys = {
								["<c-.>"] = "embark",
								["<a-a>"] = "embark",
							},
						},
					},
				},
				toggle = {},
			})

			-- Open .learn/ctx files with their real filetype instead of snacks' bigfile mode.
			-- snacks registers a `.*` pattern at priority 0; a higher priority wins and
			-- detects the extension fallback without recursing into this pattern.
			vim.filetype.add({
				pattern = {
					[".*/%.learn/ctx/.*"] = {
						function(path)
							return vim.filetype.match({ filename = vim.fs.basename(path) }) or "text"
						end,
						{ priority = 1 },
					},
				},
			})

			-- Top Pickers & Explorer
			vim.keymap.set("n", "<leader><space>", function()
				Snacks.picker.files()
			end, { desc = " Find Files" })
			vim.keymap.set("n", "<leader>,", function()
				Snacks.picker.buffers()
			end, { desc = "Buffers" })
			vim.keymap.set("n", "<leader>/", function()
				Snacks.picker.grep()
			end, { desc = "Grep" })
			-- embark-act at point (<A-a> is a fallback where <C-.> isn't sent)
			for _, lhs in ipairs({ "<C-.>", "<A-a>" }) do
				vim.keymap.set({ "n", "x" }, lhs, function()
					require("config.embark").act_at_point()
				end, { desc = "Embark: act on thing at point" })
			end
			vim.keymap.set({ "n", "x" }, "<M-.>", function()
				require("config.embark").dwim()
			end, { desc = "Embark: do what I mean at point" })
			vim.keymap.set("n", "<leader>sc", function()
				require("config.embark").collections()
			end, { desc = "Embark collections" })
			-- Doom `SPC .`: find-file from the current buffer's directory (see config/find_file.lua)
			vim.keymap.set("n", "<leader>.", function()
				require("config.find_file").open()
			end, { desc = "Find file (from buffer dir)" })
			-- Emacs occur / consult-line: search lines of the current buffer;
			-- <C-q> exports to quickfix, where quicker.nvim makes it editable (wgrep)
			vim.keymap.set("n", "<leader>so", function()
				Snacks.picker.lines({ prompt = " Occur: ", layout = { preset = "vertico" } })
			end, { desc = "Occur (buffer lines)" })
			vim.keymap.set("n", "<leader>sO", function()
				Snacks.picker.grep_buffers({ prompt = " Multi-occur: " })
			end, { desc = "Multi-occur (open buffers)" })
			vim.keymap.set("n", "<leader>sn", function()
				Snacks.picker.notifications()
			end, {
				desc = "Notification History",
			})
			-- Words (LSP references under cursor)
			vim.keymap.set({ "n", "t" }, "]]", function()
				Snacks.words.jump(vim.v.count1)
			end, { desc = "Next Reference" })
			vim.keymap.set({ "n", "t" }, "[[", function()
				Snacks.words.jump(-vim.v.count1)
			end, { desc = "Prev Reference" })
			-- Buffer
			vim.keymap.set("n", "<leader>bd", function()
				Snacks.bufdelete()
			end, { desc = "Delete Buffer" })
			vim.keymap.set("n", "<leader>bo", function()
				Snacks.bufdelete.other()
			end, { desc = "Delete Other Buffers" })
			-- find
			vim.keymap.set("n", "<leader>sp", function()
				Snacks.picker.projects()
			end, { desc = "Projects" })
			vim.keymap.set("n", "<leader>sR", function()
				Snacks.picker.recent()
			end, { desc = "Recent" })
			-- git
			vim.keymap.set("n", "<leader>gb", function()
				Snacks.picker.git_branches()
			end, { desc = "Git Branches" })
			vim.keymap.set("n", "<leader>gl", function()
				Snacks.picker.git_log()
			end, { desc = "Git Log" })
			vim.keymap.set("n", "<leader>gL", function()
				Snacks.picker.git_log_line()
			end, { desc = "Git Log Line" })
			vim.keymap.set("n", "<leader>gs", function()
				Snacks.picker.git_status()
			end, { desc = "Git Status" })
			vim.keymap.set("n", "<leader>gS", function()
				Snacks.picker.git_stash()
			end, { desc = "Git Stash" })
			vim.keymap.set("n", "<leader>gd", function()
				Snacks.picker.git_diff()
			end, { desc = "Git Diff (Hunks)" })
			vim.keymap.set("n", "<leader>gf", function()
				Snacks.picker.git_log_file()
			end, { desc = "Git Log File" })

			vim.keymap.set("n", "<leader>su", function()
				Snacks.picker.undo()
			end, { desc = "Undo History" })
			-- search
			vim.keymap.set("n", "<leader>sx", function()
				Snacks.picker.diagnostics()
			end, { desc = "Diagnostics" })
			vim.keymap.set("n", "<leader>sX", function()
				Snacks.picker.diagnostics_buffer()
			end, { desc = "Buffer Diagnostics" })
			vim.keymap.set("n", "<leader>sh", function()
				Snacks.picker.help()
			end, { desc = "Help Pages" })
			vim.keymap.set("n", "<leader>si", function()
				Snacks.picker.icons()
			end, { desc = "Icons" })
			vim.keymap.set("n", "<leader>sk", function()
				Snacks.picker.keymaps()
			end, { desc = "Keymaps" })
			vim.keymap.set("n", "<leader>sm", function()
				Snacks.picker.man()
			end, { desc = "Man Pages" })

			vim.keymap.set("n", "<leader>sq", function()
				Snacks.picker.qflist()
			end, { desc = "Quickfix List" })
			vim.keymap.set("n", "<leader>sR", function()
				Snacks.picker.resume()
			end, { desc = "Resume" })
			vim.keymap.set("n", "<leader>sl", function()
				require("config.stdlib").files()
			end, { desc = "Stdlib Files" })
			vim.keymap.set("n", "<leader>sL", function()
				require("config.stdlib").grep()
			end, { desc = "Stdlib Grep" })
			-- LSP
			vim.keymap.set("n", "gd", function()
				Snacks.picker.lsp_definitions()
			end, { desc = "Goto Definition" })
			vim.keymap.set("n", "gD", function()
				Snacks.picker.lsp_declarations()
			end, { desc = "Goto Declaration" })

			vim.keymap.set("n", "gr", function()
				Snacks.picker.lsp_references()
			end, { desc = "References", nowait = true })

			vim.keymap.set("n", "gy", function()
				Snacks.picker.lsp_type_definitions()
			end, { desc = "Goto T[y]pe Definition" })

			vim.keymap.set("n", "gI", function()
				Snacks.picker.lsp_implementations()
			end, { desc = "Goto Implementation" })

			vim.keymap.set("n", "<leader>sv", function()
				Snacks.picker.lsp_symbols()
			end, { desc = "LSP Symbols" })
			vim.keymap.set("n", "<leader>sV", function()
				Snacks.picker.lsp_workspace_symbols()
			end, { desc = "LSP Workspace Symbols" })
			vim.keymap.set("n", "<leader>;", function()
				Snacks.picker.lsp_symbols()
			end, { desc = "LSP Symbols" })

			vim.keymap.set("n", "<leader>'", function()
				Snacks.picker.lsp_workspace_symbols()
			end, { desc = "LSP Workspace Symbols" })
		end,
	},
}
