-- LSP, qi dong!
vim.lsp.enable({
	"lua_ls",
	"jsonls",
	"tsc",
	-- "vtsls",
	"astro",
	-- "tailwindcss",
	"prismals",
	-- "css_variables",
	"cssls",
	-- 'pug',
	"vue_ls",
	"clangd",
	"gopls",
	"fish_lsp",
	"neocmake",
	-- "rumdl",
	"biome",
	"eslint",
	"oxlint",
	"oxfmt",
	"svelte",
	"gh_actions_ls",
	"wasm_language_tools",

	"helm_ls",
	"yamlls",

	"ols",

	-- notes: $OBSIDIAN_VAULT (root = the directory containing .zk/; not started outside a notebook)
	"zk",
})

vim.api.nvim_create_autocmd("LspAttach", {
	group = vim.api.nvim_create_augroup("lsp-attach", { clear = true }),
	callback = function(event)
		-- [obtain LSP Client]
		local client = vim.lsp.get_client_by_id(event.data.client_id)

		local map = function(keys, func, desc)
			vim.keymap.set("n", keys, func, { buffer = event.buf, desc = "LSP: " .. desc })
		end

		-- [basic keymaps]
		map("gd", function()
			require("snacks").picker.lsp_definitions()
		end, "Goto Definition")
		vim.keymap.set("n", "gD", function()
			local win = vim.api.nvim_get_current_win()
			local width = vim.api.nvim_win_get_width(win)
			local height = vim.api.nvim_win_get_height(win)

			-- Mimic tmux formula: 8 * width - 20 * height
			local value = 8 * width - 20 * height
			if value < 0 then
				vim.cmd("split") -- vertical space is more: horizontal split
			else
				vim.cmd("vsplit") -- horizontal space is more: vertical split
			end

			vim.lsp.buf.definition()
		end, { buffer = event.buf, desc = "LSP: Goto Definition (split)" })
		map("gr", function()
			require("snacks").picker.lsp_references()
		end, "Goto References")
		map("<leader>cA", function()
			vim.lsp.buf.code_action({
				apply = true,
				context = {
					only = { "source", "refacotor", "quickfix" },
					diagnostics = {},
				},
			})
		end, "Source Code Action")
		map("<leader>ca", vim.lsp.buf.code_action, "Code Action")
		map("<leader>cr", vim.lsp.buf.rename, "Rename")

		-- [diagnostics]
		map("<leader>cx", function()
			vim.diagnostic.open_float({ source = true, border = vim.g.ui_border })
		end, "Open Diagnostic")
		vim.keymap.set(
			"n",
			"<leader>td",
			(function()
				local diag_status = 1 -- 1 is show; 0 is hide
				return function()
					if diag_status == 1 then
						diag_status = 0
						vim.diagnostic.config({
							underline = false,
							virtual_text = false,
							signs = false,
							update_in_insert = false,
						})
					else
						diag_status = 1
						vim.diagnostic.config({
							underline = true,
							virtual_text = true,
							signs = true,
							update_in_insert = false,
						})
					end
				end
			end)(),
			{ buffer = event.buf, desc = "LSP: Toggle diagnostics display" }
		)

		-- [Inlay hint]
		if client and client:supports_method(vim.lsp.protocol.Methods.textDocument_inlayHint) then
			-- vim.lsp.inlay_hint.enable()
			vim.keymap.set("n", "<leader>th", function()
				vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled({ bufnr = event.buf }))
			end, { buffer = event.buf, desc = "LSP: Toggle Inlay Hints" })
		end

		-- [folding] uses treesitter foldexpr (config/folding.lua); LSP foldexpr removed for perf
		-- [Highlight words under cursor] handled by Snacks.words (plugins/snacks.lua)
	end,
	-- end,
})

local icons = require("util.icons")

-- Native LSP floats (signature help, diagnostic float, ...) all go through
-- open_floating_preview; give them the LspFloat background.
do
	local orig = vim.lsp.util.open_floating_preview
	---@diagnostic disable-next-line: duplicate-set-field
	vim.lsp.util.open_floating_preview = function(...)
		local bufnr, winid = orig(...)
		if winid and vim.api.nvim_win_is_valid(winid) then
			vim.wo[winid].winhighlight = "Normal:LspFloat,NormalFloat:LspFloat,FloatBorder:LspFloat"
		end
		return bufnr, winid
	end
end

vim.diagnostic.config({
	virtual_text = {
		spacing = 4,
	},
	float = {
		severity_sort = true,
		source = "if_many",
		border = vim.g.ui_border,
	},
	severity_sort = true,
	signs = {
		text = {
			[vim.diagnostic.severity.ERROR] = icons.diagnostics.Error,
			[vim.diagnostic.severity.WARN] = icons.diagnostics.Warn,
			[vim.diagnostic.severity.INFO] = icons.diagnostics.Info,
			[vim.diagnostic.severity.HINT] = icons.diagnostics.Hint,
		},
	},
})

vim.api.nvim_create_user_command("LspInfo", "checkhealth vim.lsp", {
	desc = "Show LSP Info",
})

vim.api.nvim_create_user_command("LspLog", function(_)
	local state_path = vim.fn.stdpath("state")
	local log_path = vim.fs.joinpath(state_path, "lsp.log")

	vim.cmd(string.format("edit %s", log_path))
end, {
	desc = "Show LSP log",
})

vim.api.nvim_create_user_command("LspRestart", "lsp restart", {
	desc = "Restart LSP",
})

-- Echo area (Emacs eldoc): one-line hover in normal mode, signature in insert mode
require("config.eldoc").setup()

-- zk notebook keymaps (<leader>z…)
require("config.zk")
