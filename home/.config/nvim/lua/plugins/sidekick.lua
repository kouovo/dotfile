return {
	{
		"folke/sidekick.nvim",
		config = function()
			local toggle_key = "<M-,>"
			require("sidekick").setup({
				nes = {
					enabled = false,
				},
				cli = {
					prompts = {
						breakdown = "Break down this code for me, explaining each part in simple terms:\n{this}",
						walkthrough = "Walk me through the execution flow of this code, step by step:\n{this}",
						pointout = "Point out any potential bugs, pitfalls, or areas for improvement in this code:\n{this}",
						elaborate = "Elaborate on the key concepts and design decisions behind this code:\n{this}",
						clarify = "Clarify how this code works and explain any ambiguous parts:\n{this}",
						assume = "Assume I'm a complete beginner. Explain this code from the ground up:\n{this}",
					},
					tools = {
						pi = {
							cmd = { "pi" },
							is_proc = "\\<pi\\>",
							url = "https://github.com/badlogic/pi-mono",
							resume = { "--resume" },
							continue = { "--continue" },
							native_scroll = true,
						},
					},
					win = {
						layout = "float",
						-- float = {
						-- 	width = 0.95,
						-- 	height = 0.95,
						-- },
						keys = {
							prompt = { "<m-p>", "prompt" }, -- insert prompt or context
						},
					},
					mux = {
						enabled = true,
						create = "split", ---@type "terminal"|"window"|"split"
						-- backend = "tmux",
						split = {
							vertical = true, -- vertical or horizontal split
							size = 0.5, -- size of the split (0-1 for percentage)
						},
					},
				},
			})

			-- Sidekick only keeps tmux's pane id, so enrich the CLI picker with the
			-- corresponding window index and name.
			local cli_select = require("sidekick.cli.ui.select")
			local default_cli_format = cli_select.format
			local tmux_windows = { updated_at = 0, panes = {} }

			local function get_tmux_windows()
				local now = vim.uv.hrtime()
				if now - tmux_windows.updated_at < 1e9 then
					return tmux_windows.panes
				end

				local panes = {}
				local lines = vim.fn.systemlist({
					"tmux",
					"list-panes",
					"-a",
					"-F",
					"#{pane_id}\t#{window_id}\t#{window_index}\t#{window_name}",
				})
				if vim.v.shell_error == 0 then
					for _, line in ipairs(lines) do
						local pane_id, window_id, window_index, window_name =
							line:match("^([^\t]+)\t([^\t]+)\t([^\t]+)\t(.*)$")
						if pane_id then
							panes[pane_id] = { id = window_id, index = window_index, name = window_name }
						end
					end
				end

				tmux_windows = { updated_at = now, panes = panes }
				return panes
			end

			cli_select.format = function(state, picker)
				local ret = default_cli_format(state, picker)
				local pane_id = state.session and state.session.tmux_pane_id
				local window = pane_id and get_tmux_windows()[pane_id]
				if window then
					ret[#ret + 1] = { " " }
					ret[#ret + 1] = { ("[window:%s]"):format(window.index), "Special" }
					-- Mark sessions living in the same tmux window as this nvim.
					local own = vim.env.TMUX_PANE and get_tmux_windows()[vim.env.TMUX_PANE]
					if own and own.id == window.id then
						ret[#ret + 1] = { " " }
						ret[#ret + 1] = { "(current window)", "DiagnosticOk" }
					end
				end
				return ret
			end

			vim.keymap.set({ "x", "n", "i", "t" }, toggle_key, function()
				require("sidekick.cli").toggle()
			end, { desc = "Sidekick Toggle CLI" })

			vim.keymap.set({ "n", "x" }, "<leader>aa", function()
				require("sidekick.cli").focus()
			end, { desc = "Sidekick Switch Focus" })

			vim.keymap.set("n", "<leader>at", function()
				require("sidekick.cli").select()
			end, { desc = "Select CLI" })

			vim.keymap.set({ "x", "n" }, "<leader>as", function()
				require("sidekick.cli").send({ msg = "{this}" })
			end, { desc = "Send This" })

			vim.keymap.set("x", "<leader>av", function()
				require("sidekick.cli").send({ msg = "{selection}" })
			end, { desc = "Send Visual Selection" })

			vim.keymap.set({ "n", "x" }, "<leader>ap", function()
				require("sidekick.cli").prompt()
			end, { desc = "Sidekick Select Prompt" })

			vim.keymap.set("n", "<leader>af", function()
				require("sidekick.cli").send({ msg = "{file}" })
			end, { desc = "Send File" })
		end,
	},
}
