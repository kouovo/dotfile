return {
	{
		"nvim-mini/mini.icons",
		dependencies = {
			"nvim-mini/mini.hipatterns",
			"nvim-mini/mini.ai",
			"nvim-mini/mini.move",
			"nvim-mini/mini.pairs",
			"nvim-mini/mini.splitjoin",
			"nvim-mini/mini.clue",
			"nvim-mini/mini.surround",
		},
		config = function()
	package.preload["nvim-web-devicons"] = function()
		require("mini.icons").mock_nvim_web_devicons()
		return package.loaded["nvim-web-devicons"]
	end

	local hipatterns = require("mini.hipatterns")
	hipatterns.setup({
		highlighters = {
			-- Highlight standalone 'FIXME', 'HACK', 'TODO', 'NOTE'
			fixme = { pattern = "%f[%w]()FIXME()%f[%W]", group = "MiniHipatternsFixme" },
			hack = { pattern = "%f[%w]()HACK()%f[%W]", group = "MiniHipatternsHack" },
			todo = { pattern = "%f[%w]()TODO()%f[%W]", group = "MiniHipatternsTodo" },
			note = { pattern = "%f[%w]()NOTE()%f[%W]", group = "MiniHipatternsNote" },

			-- Highlight hex color strings (`#rrggbb`) using that color
			hex_color = hipatterns.gen_highlighter.hex_color(),
		},
	})

	require("mini.ai").setup({ mappings = {
		goto_left = "[",
		goto_right = "]",
	} })

	require("mini.icons").setup({
		style = "glyph",
		file = {
			[".keep"] = { glyph = "󰊢", hl = "MiniIconsGrey" },
			["devcontainer.json"] = { glyph = "", hl = "MiniIconsAzure" },
			[".eslintrc.js"] = { glyph = "󰱺", hl = "MiniIconsYellow" },
			[".node-version"] = { glyph = "", hl = "MiniIconsGreen" },
			[".prettierrc"] = { glyph = "", hl = "MiniIconsPurple" },
			[".yarnrc.yml"] = { glyph = "", hl = "MiniIconsBlue" },
			["eslint.config.js"] = { glyph = "󰱺", hl = "MiniIconsYellow" },
			["package.json"] = { glyph = "", hl = "MiniIconsGreen" },
			["tsconfig.json"] = { glyph = "", hl = "MiniIconsAzure" },
			["tsconfig.build.json"] = { glyph = "", hl = "MiniIconsAzure" },
			["yarn.lock"] = { glyph = "", hl = "MiniIconsBlue" },
			README = { glyph = "󰆈", hl = "MiniIconsYellow" },
			["README.md"] = { glyph = "󰆈", hl = "MiniIconsYellow" },
			[".go-version"] = { glyph = "", hl = "MiniIconsBlue" },
		},
		filetype = {
			bash = { glyph = "󱆃", hl = "MiniIconsGreen" },
			sh = { glyph = "󱆃", hl = "MiniIconsGrey" },
			gotmpl = { glyph = "󰟓", hl = "MiniIconsGrey" },
			toml = { glyph = "󱄽", hl = "MiniIconsOrange" },
			dotenv = { glyph = "", hl = "MiniIconsYellow" },
		},
	})

	local MiniPairs = require("mini.pairs")

	MiniPairs.setup({
		modes = { insert = true, command = true, terminal = false },
		-- skip autopair when next character is one of these
		skip_next = [=[[%w%%%'%[%"%.%`%$]]=],
		-- skip autopair when the cursor is inside these treesitter nodes
		skip_ts = { "string" },
		-- skip autopair when next character is closing pair
		-- and there are more closing pairs than opening pairs
		skip_unbalanced = true,
		-- better deal with markdown code blocks
		markdown = true,
	})

	vim.api.nvim_create_autocmd("FileType", {
		pattern = "rust",
		group = vim.api.nvim_create_augroup("Rust_disable_single_quote", { clear = true }),
		callback = function()
			MiniPairs.unmap("i", "'", "''")
		end,
		desc = "Disable single quote Rust",
	})

	require("mini.surround").setup({
		mappings = {
			add = "gsa", -- Add surrounding in Normal and Visual modes
			delete = "gsd", -- Delete surrounding
			find = "gsf", -- Find surrounding (to the right)
			find_left = "gsF", -- Find surrounding (to the left)
			highlight = "gsh", -- Highlight surrounding
			replace = "gsr", -- Replace surrounding
			update_n_lines = "gsn", -- Update `n_lines`
			suffix_next = "gn", -- Suffix to search with "next" method
			suffix_last = "gl", -- Suffix to search with "prev" method
		},
	})

	require("mini.move").setup({
		-- Module mappings. Use `''` (empty string) to disable one.
		mappings = {
			-- Move visual selection in Visual mode. Defaults are Alt (Meta) + hjkl.
			left = "<M-h>",
			right = "<M-l>",
			down = "<M-j>",
			up = "<M-k>",

			-- Move current line in Normal mode
			line_left = "<M-h>",
			line_right = "<M-l>",
			line_down = "<M-j>",
			line_up = "<M-k>",
		},

		-- Options which control moving behavior
		options = {
			-- Automatically reindent selection during linewise vertical move
			reindent_linewise = true,
		},
	})

	local miniclue = require("mini.clue")
	miniclue.setup({
		triggers = {
			{ mode = { "n", "x" }, keys = "<Leader>" },
		},

		clues = {
			{ mode = "n", keys = "<Leader>g", desc = "Git" },
			{ mode = "n", keys = "<Leader>c", desc = "Code" },
			{ mode = "n", keys = "<Leader>a", desc = "Ai" },
			{ mode = "n", keys = "<Leader>t", desc = "Toggle" },
			{ mode = "n", keys = "<Leader>u", desc = "Ui" },
			{ mode = "n", keys = "<Leader>w", desc = "Window" },
			{ mode = "n", keys = "<Leader>s", desc = "Search" },
			{ mode = "n", keys = "<Leader>b", desc = "Buffer" },
		},
	})
	require("mini.splitjoin").setup()
		end,
	},
}
