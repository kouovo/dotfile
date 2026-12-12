-- gopls v0.22+ does not advertise semantic tokens unless initializationOptions
-- opts in. Fill the capability here if the server still omits it; Neovim applies
-- semantic tokens after on_attach.
-- https://github.com/golang/go/issues/54531#issuecomment-1464982242
local function enable_semantic_tokens(client)
	local init_options = client.config and client.config.init_options
	if not (init_options and init_options.semanticTokens) then
		return
	end
	if client.server_capabilities.semanticTokensProvider then
		return
	end

	local semantic = vim.tbl_get(client, "config", "capabilities", "textDocument", "semanticTokens")
	if not semantic then
		return
	end

	client.server_capabilities.semanticTokensProvider = {
		full = true,
		range = true,
		legend = {
			tokenTypes = semantic.tokenTypes,
			tokenModifiers = semantic.tokenModifiers,
		},
	}
end

return {
	init_options = {
		semanticTokens = true,
	},
	on_attach = function(client)
		enable_semantic_tokens(client)
	end,
	settings = {
		gopls = {
			semanticTokens = true,
			gofumpt = true,
			codelenses = {
				gc_details = false,
				generate = true,
				regenerate_cgo = true,
				run_govulncheck = true,
				test = true,
				tidy = true,
				upgrade_dependency = true,
				vendor = true,
			},
			hints = {
				assignVariableTypes = true,
				compositeLiteralFields = true,
				compositeLiteralTypes = true,
				constantValues = true,
				functionTypeParameters = true,
				parameterNames = true,
				rangeVariableTypes = true,
			},
			analyses = {
				nilness = true,
				unusedparams = true,
				unusedwrite = true,
				useany = true,
			},
			usePlaceholders = true,
			completeUnimported = true,
			staticcheck = true,
			directoryFilters = { "-.git", "-.vscode", "-.idea", "-.vscode-test", "-node_modules" },
		},
	},
}
