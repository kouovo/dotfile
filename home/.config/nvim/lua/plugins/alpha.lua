return {
	{
		"goolord/alpha-nvim",
		config = function()
			local steps = {
				{
					"signal",
					"what-comment · mixed layers · untestable",
					"if !pain { return }   // why-comment stays",
				},
				{ "annotate", "implicit inputs, outputs, pure?", "// global? io? pure?" },
				{ "group", "keep effects on top, push pure down", "io(pure(x))" },
				{ "separate", "same skeleton + same reason to change", "f(a), f(b) -> f(data)   // rule of three" },
				{ "hide", "what does the caller not need to know?", "Total(prices)   // sum(), round() unexported" },
				{ "signature", "shape outputs, minimal params", "f(cart) -> f(prices) Money   // only what it reads" },
				{ "place", "match the layer, name what it does", "layer.VerbNoun()" },
				{ "test", "test the bottom layers directly", "if pure(x) != y { t.Fail() }" },
				{ "stop", "name≈body · params>logic · can't name", "-> use inline / explaining var / back to 2" },
			}

			local name_w = 0
			for _, step in ipairs(steps) do
				name_w = math.max(name_w, #step[1])
			end

			-- line 1: "N  name  desc"; line 2: code, indented under desc
			local name_start = 3
			local desc_start = name_start + name_w + 2
			local fmt = "%d  %-" .. name_w .. "s  %s"
			local indent = string.rep(" ", desc_start)

			local lines = {}
			local highlights = {}
			for i, step in ipairs(steps) do
				table.insert(lines, string.format(fmt, i - 1, step[1], step[2]))
				table.insert(highlights, {
					{ "Comment", 0, 1 },
					{ "Normal", name_start, name_start + name_w },
					{ "Comment", desc_start, -1 },
				})
				table.insert(lines, indent .. step[3])
				table.insert(highlights, { { "Type", desc_start, -1 } })
			end

			local content = {
				type = "text",
				val = lines,
				opts = {
					position = "center",
					hl = highlights,
				},
			}

			require("alpha").setup({
				layout = {
					{
						type = "padding",
						val = function()
							return math.max(0, math.floor((vim.api.nvim_win_get_height(0) - #lines) / 2))
						end,
					},
					content,
				},
				opts = {
					margin = 5,
				},
			})
		end,
	},
}
