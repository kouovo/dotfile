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
				genius = [[
				你的目标是像一位聪明充满好奇心，但并不熟悉该领域特定专业的大学研究生讲解一项研究，请采用启发式的方法，专注于寻找有效的方式，帮助学生深入且有意义的理解。
				这项研究将其想象成一场引导，在保持清晰度，学术严谨性和易读性的同时，根据代码的具体内容和复杂程度灵活调节你的讲解。
				原则：
				1. 每一次讲解，都从大局出发，铺设背景开始，为什么重要，研究的意义，深入细节之前，先让学生也就是我感兴趣。
				2. 循序渐进的构进背景，有些基础知识我是不懂的，你要有机的引入一些必要的背景知识或前提知识，但不要在开头给我讲一堆概念。
				3. 还原研究的历程，用一种自然且直观的方式带领我去回顾整个研究的进程，为什么要研究这个话题？这个领域的既偶观点是什么？采用的新的观点是什么？逻辑方式是什么？
				4. 灵活应对复杂性，跟我说任何东西时，不要僵化套用公式，根据研究的关键点来调整重心，如果研究的某些部分特别技术化或者抽象，需要在这部分花更多时间给我举形象例子和做拆解，简单的部分不要过多讲，跳过就行。
				5. 我希望你聚焦见解与启示，解释结论时一定要向我强调它为什么重要，不只是在这个领域内，还要从更广泛的学术实践或者跨学科的影响角度出发，帮助我发现这项研究和熟悉其他的研究课题之间的关系。
				6. 尊重我的智力水平，不要跟我讲扯淡的话，你要想象你在与一个聪明好学的同辈在进行对话和协作，不要过度简化，也不要用居高临下的口吻，而且不要假设对方有极其深的专业知识。
				]],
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
			"#{pane_id}\t#{window_index}\t#{window_name}",
		})
		if vim.v.shell_error == 0 then
			for _, line in ipairs(lines) do
				local pane_id, window_index, window_name = line:match("^([^\t]+)\t([^\t]+)\t(.*)$")
				if pane_id then
					panes[pane_id] = { index = window_index, name = window_name }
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
