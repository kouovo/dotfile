-- Per-window header (winbar) in the style of N Λ N O Emacs (rougier/nano-modeline):
--   [ NORMAL ] filename (branch, state)                      line:col
-- Badge color: faded = saved, Constant = modified, DiagnosticError = read-only.
return {
	{
		"nvim-lualine/lualine.nvim",
		dependencies = { "folke/snacks.nvim" },
		config = function()
			local lualine = require("lualine")

			-- Colors are resolved lazily so they follow colorscheme / light-dark switches
			local function hl(group, attr)
				return Snacks.util.color(group, attr)
			end

			-- Header background: change the highlight group here to taste
			-- (e.g. "CursorLine", "ColorColumn", "Visual", "StatusLine").
			-- Return "NONE" for a transparent bar.
			local function bar_bg()
				return hl("CursorLine", "bg") or hl("StatusLine", "bg")
			end

			local function theme()
				local fg, faded, bg = hl("Normal"), hl("Comment"), bar_bg()
				-- same bar color for active and inactive windows (nano-emacs); inactive text is faded
				local nbg = bg
				local active = { a = { fg = fg, bg = bg }, b = { fg = fg, bg = bg }, c = { fg = fg, bg = bg } }
				local inactive = { a = { fg = faded, bg = nbg }, b = { fg = faded, bg = nbg }, c = { fg = faded, bg = nbg } }
				return {
					normal = active,
					insert = active,
					visual = active,
					replace = active,
					command = active,
					terminal = active,
					inactive = inactive,
				}
			end

			local function empty_buf()
				return vim.fn.empty(vim.fn.expand("%:t")) == 1
			end

			local function git()
				local head = vim.b.gitsigns_head
				if not head or head == "" then
					return ""
				end
				local d = vim.b.gitsigns_status_dict or {}
				local dirty = (d.added or 0) + (d.changed or 0) + (d.removed or 0) > 0
				return string.format("(%s, %s)", head, dirty and "edited" or "up-to-date")
			end

			-- Build the statusline; inactive windows get everything faded
			local function header(active)
				local function faded()
					return { fg = hl("Comment"), bg = bar_bg() }
				end
				return {
					lualine_a = {},
					lualine_b = {},
					lualine_y = {},
					lualine_z = {},
					lualine_c = {
						-- Inverted bold badge with the vim mode (nano-modeline-status)
						{
							"mode",
							padding = 1,
							cond = function()
								return active
							end,
							color = function()
								local bg = hl("Comment")
								if active and vim.bo.modified then
									bg = hl("Constant")
								end
								if active and vim.bo.readonly then
									bg = hl("DiagnosticError")
								end
								return { fg = hl("Normal", "bg"), bg = bg, gui = "bold" }
							end,
						},
						{
							"filename",
							path = 0,
							file_status = false,
							newfile_status = false,
							symbols = { unnamed = "[No Name]" },
							color = active and { gui = "bold" } or faded,
							padding = { left = active and 1 or 2, right = 0 },
						},
						{
							git,
							cond = function()
								return not empty_buf()
							end,
							padding = { left = 1, right = 0 },
						},
						{
							-- macro recording indicator (showmode is off)
							function()
								return "recording @" .. vim.fn.reg_recording()
							end,
							cond = function()
								return active and vim.fn.reg_recording() ~= ""
							end,
							color = function()
								return { fg = hl("Constant") }
							end,
						},
					},
					lualine_x = {
						{
							"diagnostics",
							sources = { "nvim_diagnostic" },
							symbols = { error = "E", warn = "W", info = "I", hint = "H" },
							cond = function()
								return active
							end,
						},
						-- line:col (nano-modeline-cursor-position, faded)
						{ "%l:%c", color = faded, padding = { left = 1, right = 1 } },
					},
				}
			end


			local function setup()
				-- Nvim blends bar groups with WinBar/WinBarNC; clear their bg
				-- so the transparent bar doesn't pick up the colorscheme's color.
				for _, g in ipairs({ "WinBar", "WinBarNC" }) do
					local def = vim.api.nvim_get_hl(0, { name = g, link = false })
					def.bg, def.ctermbg, def.reverse = nil, nil, nil
					vim.api.nvim_set_hl(0, g, def)
				end
				lualine.setup({
					options = {
						component_separators = "",
						section_separators = "",
						theme = theme(),
						globalstatus = false,
						-- windows that draw their own header / shouldn't get one
						disabled_filetypes = {
							winbar = { "alpha", "NeogitStatus", "NeogitPopup", "NeogitCommitMessage", "NeogitLogView", "NeogitCommitView", "NeogitDiffView" },
						},
					},
					-- Header lives in the winbar (top of each window, nano-emacs style);
					-- the statusline is hidden (see config/options.lua)
					sections = {},
					inactive_sections = {},
					winbar = header(true),
					inactive_winbar = header(false),
				})
			end

			-- Header only on normal file windows (buftype == ""); everything else
			-- (snacks, terminal, quickfix, help, plugin UIs, ...) gets none.
			-- disabled_filetypes only matches filetypes, so wrap lualine.winbar:
			-- an empty string makes the window draw no winbar at all.
			-- Plugins that draw their own winbar (dap-view's section tabs): hand back
			-- the current value, so lualine sees no change and leaves it alone.
			local own_winbar = { ["dap-view"] = true, ["dap-repl"] = true, ["dap-view-term"] = true }
			local winbar = lualine.winbar
			lualine.winbar = function(...)
				if own_winbar[vim.bo.filetype] then
					return vim.wo.winbar
				end
				if vim.w.snacks_win or vim.bo.buftype ~= "" then
					return ""
				end
				return winbar(...)
			end

			setup()
			vim.api.nvim_create_autocmd({ "RecordingEnter", "RecordingLeave" }, {
				group = vim.api.nvim_create_augroup("nano_lualine_rec", { clear = true }),
				callback = function()
					vim.schedule(function()
						lualine.refresh({ place = { "winbar" } })
					end)
				end,
			})
			vim.api.nvim_create_autocmd("ColorScheme", {
				group = vim.api.nvim_create_augroup("nano_lualine", { clear = true }),
				callback = function()
					vim.schedule(setup)
				end,
			})
		end,
	},
}
