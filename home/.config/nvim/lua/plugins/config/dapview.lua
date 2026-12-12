local dap, dv = require("dap"), require("dap-view")

-- Highlights: koda doesn't define any dap groups, and dap-view only sets
-- `default` links, so these explicit ones win.
local function dap_hl()
	local set = vim.api.nvim_set_hl
	set(0, "DapBreakpoint", { link = "DiagnosticError" })
	set(0, "DapBreakpointCondition", { link = "DiagnosticWarn" })
	set(0, "DapLogPoint", { link = "DiagnosticInfo" })
	set(0, "DapStopped", { link = "DiagnosticOk" })
	set(0, "DapStoppedLine", { link = "Visual" })
	-- control bar (Terminate/Disconnect already link to DapBreakpoint -> red)
	set(0, "NvimDapViewControlPlay", { link = "DiagnosticOk" })
	set(0, "NvimDapViewControlRunLast", { link = "DiagnosticOk" })
	set(0, "NvimDapViewControlPause", { link = "DiagnosticWarn" })
	-- watches: value changed since last stop
	set(0, "NvimDapViewWatchUpdated", { link = "DiagnosticWarn" })
	set(0, "NvimDapViewThreadStopped", { link = "DiagnosticWarn" })
	-- koda has no qfFileName; upstream links this to a non-existent `TabSelected`
	set(0, "NvimDapViewFileName", { link = "Directory" })
	set(0, "NvimDapViewTabSelectedSeparator", { link = "NvimDapViewTabSelected" })
end
dap_hl()
vim.api.nvim_create_autocmd("ColorScheme", { callback = dap_hl })

dv.setup({
	-- open on session start, close on end (keep the program's terminal visible)
	auto_toggle = "keep_terminal",
	-- built-in replacement for nvim-dap-virtual-text (values coloured by type)
	virtual_text = { enabled = true, position = "eol" },
	winbar = {
		-- no "console": program output gets its own window (windows.terminal) instead of a tab
		sections = { "scopes", "watches", "threads", "breakpoints", "exceptions", "repl" },
		default_section = "scopes",
		controls = { enabled = true },
	},
	windows = {
		position = "below",
		size = 0.3,
		terminal = {
			position = "right",
			size = 0.4,
			hide = { "go" }, -- delve (nvim-dap-go) never uses the terminal
		},
	},
})

-- Custom breakpoint icons
vim.fn.sign_define("DapBreakpoint", { text = "", texthl = "DapBreakpoint", linehl = "", numhl = "DapBreakpoint" })
vim.fn.sign_define("DapBreakpointCondition", {
	text = "",
	texthl = "DapBreakpointCondition",
	linehl = "DapBreakpointCondition",
	numhl = "DapBreakpointCondition",
})
vim.fn.sign_define("DapStopped", { text = "", texthl = "DapStopped", linehl = "DapStoppedLine", numhl = "DapStopped" })

-- keymaps
vim.keymap.set("n", "<leader>du", dv.toggle, { desc = "DAP: Toggle UI" })
vim.keymap.set("n", "<leader>dc", dap.continue, { desc = " Start/Continue" })
vim.keymap.set("n", "<F1>", dap.continue, { desc = " Start/Continue" })
vim.keymap.set("n", "<leader>di", dap.step_into, { desc = " Step into" })
vim.keymap.set("n", "<F2>", dap.step_into, { desc = " Step into" })
vim.keymap.set("n", "<leader>do", dap.step_over, { desc = " Step over" })
vim.keymap.set("n", "<F3>", dap.step_over, { desc = " Step over" })
vim.keymap.set("n", "<leader>dO", dap.step_out, { desc = " Step out" })
vim.keymap.set("n", "<F4>", dap.step_out, { desc = " Step out" })
vim.keymap.set("n", "<leader>dq", dap.close, { desc = "DAP: Close session" })
vim.keymap.set("n", "<leader>dQ", dap.terminate, { desc = " Terminate session" })
vim.keymap.set("n", "<leader>dr", dap.restart_frame, { desc = "DAP: Restart" })
vim.keymap.set("n", "<F5>", dap.restart_frame, { desc = "DAP: Restart" })
vim.keymap.set("n", "<leader>dR", function()
	dv.jump_to_view("repl")
end, { desc = "DAP: REPL" })
vim.keymap.set({ "n", "x" }, "<leader>dh", function()
	dv.hover()
end, { desc = "DAP: Hover" })
vim.keymap.set({ "n", "x" }, "<leader>de", function()
	dv.hover(nil, true)
end, { desc = "DAP: Eval (focus)" })
vim.keymap.set({ "n", "x" }, "<leader>dw", function()
	dv.add_expr()
end, { desc = "DAP: Add watch" })

vim.keymap.set("n", "<leader>db", dap.toggle_breakpoint, { desc = "DAP: Breakpoint" })
vim.keymap.set("n", "<leader>dB", function()
	local input = vim.fn.input("Condition for breakpoint:")
	dap.set_breakpoint(input)
end, { desc = "DAP: Conditional Breakpoint" })
vim.keymap.set("n", "<leader>dD", dap.clear_breakpoints, { desc = "DAP: Clear Breakpoints" })
