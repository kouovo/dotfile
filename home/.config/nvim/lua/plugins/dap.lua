return {
	{
		"mfussenegger/nvim-dap",
		dependencies = {
			{ "igorlfs/nvim-dap-view", version = "1.*" },
			"leoluz/nvim-dap-go",
		},
		config = function()
			---@diagnostic disable-next-line: missing-parameter
			require("plugins.config.debugger")
			require("plugins.config.dapview")
		end,
	},
}
