return {
	{
		"mason-org/mason.nvim",
		config = function()
			require("mason").setup({})
			local registry = require("mason-registry")
			for _, pkg_name in ipairs({
				-- lua
				"stylua",
				"lua-language-server",
				-- c (clang-format comes from the system)
				"clangd",
				-- css
				"css-lsp",
				-- ts
				"prettier",
				"eslint",

				"prisma-language-server",
				"vue-language-server",
				"svelte-language-server",
				"biome",
				"oxlint",
				"oxfmt",
				-- rust
				"rust-analyzer",
				"codelldb",
				"taplo",

				--golang
				"gopls",
				"goimports",
				"gofumpt",
				"gomodifytags",
				"impl",
				"golangci-lint",
				"delve",
				"helm-ls",
				-- json
				"json-lsp",
				-- yaml
				"yaml-language-server",

				-- others
				"neocmakelsp",
				"fish-lsp",
				"shfmt",

				"ols",
			}) do
				local ok, pkg = pcall(registry.get_package, pkg_name)
				if ok then
					if not pkg:is_installed() then
						pkg:install()
					end
				end
			end
		end,
	},
}
