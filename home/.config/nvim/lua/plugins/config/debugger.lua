local dap = require("dap")
local util = require("util")

-- Go (delve via nvim-dap-go)
require("dap-go").setup({
	delve = {
		path = vim.fn.stdpath("data") .. "/mason/bin/dlv",
		detached = vim.fn.has("win32") == 0,
	},
	dap_configurations = {
		{
			type = "go",
			name = "Debug main package (cwd)",
			request = "launch",
			program = "${workspaceFolder}",
		},
	},
})

vim.keymap.set("n", "<leader>dt", function()
	require("dap-go").debug_test()
end, { desc = "DAP: Debug Go test" })
vim.keymap.set("n", "<leader>dT", function()
	require("dap-go").debug_last_test()
end, { desc = "DAP: Debug last Go test" })

require("dap").adapters["pwa-node"] = {
	type = "server",
	host = "localhost",
	port = "${port}",
	executable = {
		command = "node",
		args = {
			util.get_pkg_path("js-debug-adapter", "/js-debug/src/dapDebugServer.js"),
			"${port}",
		},
	},
}

dap.adapters["node"] = function(cb, config)
	if config.type == "node" then
		config.type = "pwa-node"
	end
	local nativeAdapter = dap.adapters["pwa-node"]
	if type(nativeAdapter) == "function" then
		nativeAdapter(cb, config)
	else
		cb(nativeAdapter)
	end
end

local js_filetypes = { "typescript", "javascript", "typescriptreact", "javascriptreact" }

local vscode = require("dap.ext.vscode")
vscode.type_to_filetypes["node"] = js_filetypes
vscode.type_to_filetypes["pwa-node"] = js_filetypes

for _, language in ipairs(js_filetypes) do
	if not dap.configurations[language] then
		dap.configurations[language] = {
			{
				type = "pwa-node",
				request = "launch",
				name = "Launch file",
				program = "${file}",
				cwd = "${workspaceFolder}",
				args = { "${file}" },
				sourceMaps = true,
			},
			-- Debug nodejs processes (make sure to add --inspect when you run the process)
			{
				type = "pwa-node",
				request = "attach",
				name = "Attach to Node (Pick Process)",
				processId = require("dap.utils").pick_process,
				cwd = "${workspaceFolder}",
				sourceMaps = true,
			},

			-- ==========================================
			-- 新增：专门用于 Attach 已经运行的 Bun 进程
			-- ==========================================
			{
				type = "pwa-node",
				request = "attach",
				name = "Attach to Bun",
				websocketAddress = "ws://localhost:6499/",
				resolveSourceMapLocations = {
					"${workspaceFolder}/**",
					"!**/node_modules/**",
				},
				localRoot = "${workspaceFolder}",
				remoteRoot = "${workspaceFolder}",
			},
			-- ==========================================

			{
				name = "Debug Jest Tests",
				type = "pwa-node",
				request = "launch",
				runtimeExecutable = "node",
				runtimeArgs = { "${workspaceFolder}/node_modules/.bin/jest", "--runInBand" },
				rootPath = "${workspaceFolder}",
				cwd = "${workspaceFolder}",
				console = "integratedTerminal",
				internalConsoleOptions = "neverOpen",
			},
			{
				name = "Debug Vitest Tests",
				type = "pwa-node",
				request = "launch",
				cwd = vim.fn.getcwd(),
				program = "${workspaceFolder}/node_modules/vitest/vitest.mjs",
				args = { "run", "${file}" },
				autoAttachChildProcesses = true,
				smartStep = true,
				skipFiles = { "<node_internals>/**", "node_modules/**" },
			},
			-- Debug web applications (client side)
			{
				name = "Launch & Debug Chrome",
				type = "pwa-chrome",
				request = "launch",
				url = function()
					local co = coroutine.running()
					return coroutine.create(function()
						vim.ui.input({ prompt = "Enter URL: ", default = "http://localhost:3000" }, function(url)
							if url == nil or url == "" then
								return
							else
								coroutine.resume(co, url)
							end
						end)
					end)
				end,
				webRoot = vim.fn.getcwd(),
				protocol = "inspector",
				sourceMaps = true,
				userDataDir = false,
				resolveSourceMapLocations = {
					"${workspaceFolder}/**",
					"!**/node_modules/**",
				},
				rootPath = "${workspaceFolder}",
				cwd = "${workspaceFolder}",
				console = "integratedTerminal",
				internalConsoleOptions = "neverOpen",
				sourceMapPathOverrides = {
					["./*"] = "${workspaceFolder}/src/*",
				},
			},
			-- Divider for the launch.json derived configs
			{
				name = "----- ↓ launch.json configs ↓ -----",
				type = "",
				request = "launch",
			},
		}
	end
end

-- C / C++ (codelldb via Mason, or GDB >= 14 native DAP)
dap.adapters.codelldb = {
	type = "executable",
	command = vim.fn.stdpath("data") .. "/mason/bin/codelldb",
}
dap.adapters.gdb = {
	type = "executable",
	command = "gdb",
	args = { "--interpreter=dap", "--eval-command", "set print pretty on" },
}

local function pick_program()
	return vim.fn.input("Executable: ", vim.fn.getcwd() .. "/", "file")
end

-- Prompt for argv; supports quotes: foo "bar baz" -> { "foo", "bar baz" }
local function pick_args()
	return require("dap.utils").splitstr(vim.fn.input("Args: "))
end

local c_configs = {
	{
		name = "Launch (codelldb)",
		type = "codelldb",
		request = "launch",
		program = pick_program,
		args = pick_args,
		cwd = "${workspaceFolder}",
		stopOnEntry = false,
	},
	{
		name = "Launch (gdb)",
		type = "gdb",
		request = "launch",
		program = pick_program,
		args = pick_args,
		cwd = "${workspaceFolder}",
		stopAtBeginningOfMainSubprogram = false,
	},
	{
		name = "Attach (gdb)",
		type = "gdb",
		request = "attach",
		pid = require("dap.utils").pick_process,
	},
}
dap.configurations.c = c_configs
dap.configurations.cpp = c_configs
