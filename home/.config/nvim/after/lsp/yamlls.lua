-- Port of LazyVim's `lang.yaml` extra
-- https://www.lazyvim.org/extras/lang/yaml
---@type vim.lsp.Config
return {
	-- Have to add this for yamlls to understand that we support line folding
	capabilities = {
		textDocument = {
			foldingRange = {
				dynamicRegistration = false,
				lineFoldingOnly = true,
			},
		},
	},
	-- lazy-load schemastore when needed
	before_init = function(_, config)
		config.settings = config.settings or {}
		config.settings.yaml = config.settings.yaml or {}
		config.settings.yaml.schemas = vim.tbl_deep_extend(
			"force",
			config.settings.yaml.schemas or {},
			require("schemastore").yaml.schemas()
		)
	end,
	settings = {
		redhat = { telemetry = { enabled = false } },
		yaml = {
			keyOrdering = false,
			format = { enable = true },
			validate = true,
			schemaStore = {
				-- Must disable built-in schemaStore support to use
				-- schemas from SchemaStore.nvim plugin
				enable = false,
				-- Avoid TypeError: Cannot read properties of undefined (reading 'length')
				url = "",
			},
		},
	},
}
