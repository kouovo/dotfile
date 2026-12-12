return {
	{
		"jake-stewart/multicursor.nvim",
		config = function()
			local mc = require("multicursor-nvim")
			mc.setup()

			local set = vim.keymap.set
			-- All multicursor mappings live under <leader>m (arrows and the
			-- multicursor-only layer excepted).

			-- Add cursor above/below the main cursor.
			set({ "n", "x" }, "<up>", function()
				mc.lineAddCursor(-1)
			end, { desc = "Add cursor above" })
			set({ "n", "x" }, "<down>", function()
				mc.lineAddCursor(1)
			end, { desc = "Add cursor below" })
			set({ "n", "x" }, "<leader>mk", function()
				mc.lineSkipCursor(-1)
			end, { desc = "Skip cursor above" })
			set({ "n", "x" }, "<leader>mj", function()
				mc.lineSkipCursor(1)
			end, { desc = "Skip cursor below" })

			-- Add or skip adding a new cursor by matching word/selection.
			set({ "n", "x" }, "<leader>n", function()
				mc.matchAddCursor(1)
			end, { desc = "Add cursor next match" })
			set({ "n", "x" }, "<leader>N", function()
				mc.matchAddCursor(-1)
			end, { desc = "Add cursor prev match" })
			set({ "n", "x" }, "<leader>ms", function()
				mc.matchSkipCursor(1)
			end, { desc = "Skip cursor next match" })
			set({ "n", "x" }, "<leader>mS", function()
				mc.matchSkipCursor(-1)
			end, { desc = "Skip cursor prev match" })
			-- Add a cursor for all matches of cursor word/selection in the document.
			set({ "n", "x" }, "<leader>ma", mc.matchAllAddCursors, { desc = "Add cursors at all matches" })

			-- Mappings defined in a keymap layer only apply when there are
			-- multiple cursors. This lets you have overlapping mappings.
			mc.addKeymapLayer(function(layerSet)
				-- Select a different cursor as the main one.
				layerSet({ "n", "x" }, "<left>", mc.prevCursor, { desc = "Prev cursor" })
				layerSet({ "n", "x" }, "<right>", mc.nextCursor, { desc = "Next cursor" })

				-- Delete the main cursor.
				layerSet({ "n", "x" }, "<leader>mx", mc.deleteCursor, { desc = "Delete cursor" })

				-- Enable and clear cursors using escape.
				layerSet("n", "<esc>", function()
					if not mc.cursorsEnabled() then
						mc.enableCursors()
					else
						mc.clearCursors()
					end
				end, { desc = "Enable/clear cursors" })
			end)

			-- `<leader>moip` adds a cursor on each line of a paragraph.
			set("n", "<leader>mo", mc.addCursorOperator, { desc = "Add cursors (operator)" })

			-- Split visual selections by regex / add cursors at regex matches in selection.
			set("x", "<leader>m/", mc.splitCursors, { desc = "Split selection by regex" })
			set("x", "<leader>mm", mc.matchCursors, { desc = "Match regex in selection" })

			-- Bring back cursors if you accidentally clear them.
			set("n", "<leader>mr", mc.restoreCursors, { desc = "Restore cursors" })

			-- Rotate the text contained in each visual selection between cursors.
			set("x", "<leader>mt", function()
				mc.transposeCursors(1)
			end, { desc = "Transpose selections forward" })
			set("x", "<leader>mT", function()
				mc.transposeCursors(-1)
			end, { desc = "Transpose selections backward" })

			-- Insert/append for each line of visual selections (like block I/A).
			set("x", "<leader>mI", mc.insertVisual, { desc = "Insert for each line" })
			set("x", "<leader>mA", mc.appendVisual, { desc = "Append for each line" })

			-- Increment/decrement sequences, treating all cursors as one sequence.
			set({ "n", "x" }, "<leader>m+", mc.sequenceIncrement, { desc = "Sequence increment" })
			set({ "n", "x" }, "<leader>m-", mc.sequenceDecrement, { desc = "Sequence decrement" })

			-- Add or skip adding a new cursor by matching diagnostics.
			set({ "n", "x" }, "<leader>md", function()
				mc.diagnosticAddCursor(1)
			end, { desc = "Add cursor next diagnostic" })
			set({ "n", "x" }, "<leader>mD", function()
				mc.diagnosticAddCursor(-1)
			end, { desc = "Add cursor prev diagnostic" })
			set({ "n", "x" }, "<leader>m]", function()
				mc.diagnosticSkipCursor(1)
			end, { desc = "Skip cursor next diagnostic" })
			set({ "n", "x" }, "<leader>m[", function()
				mc.diagnosticSkipCursor(-1)
			end, { desc = "Skip cursor prev diagnostic" })

			-- `<leader>meip` adds a cursor for every error diagnostic in `ip`.
			set({ "n", "x" }, "<leader>me", function()
				-- See `:h vim.diagnostic.GetOpts`.
				mc.diagnosticMatchCursors({ severity = vim.diagnostic.severity.ERROR })
			end, { desc = "Add cursors at errors (operator)" })

			-- Customize how cursors look.
			local hl = vim.api.nvim_set_hl
			hl(0, "MultiCursorCursor", { reverse = true })
			hl(0, "MultiCursorVisual", { link = "Visual" })
			hl(0, "MultiCursorSign", { link = "SignColumn" })
			hl(0, "MultiCursorMatchPreview", { link = "Search" })
			hl(0, "MultiCursorDisabledCursor", { reverse = true })
			hl(0, "MultiCursorDisabledVisual", { link = "Visual" })
			hl(0, "MultiCursorDisabledSign", { link = "SignColumn" })
		end,
	},
}
