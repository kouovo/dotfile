-- embark-dwim: run the default action for the thing at point, no menu.
-- Priority: selection > URL > wiki link > path > LSP definition >
-- line diagnostic > :help (lua/vim/help) > grep word.
local ui = require("config.embark.ui")
local target = require("config.embark.target")

return function()
	if target.is_visual() then
		local one = target.visual_text():gsub("\n.*", "")
		vim.api.nvim_feedkeys(vim.keycode("<Esc>"), "nx", false)
		return Snacks.picker.grep({ search = one, regex = false })
	end

	local url = target.url()
	if url then
		return vim.ui.open(url)
	end
	local wikilink = target.wikilink()
	if wikilink then
		return target.follow_wikilink(wikilink)
	end
	local p, _, is_dir = target.path()
	if p then
		return target.open_path(p, is_dir)
	end

	local word = vim.fn.expand("<cword>")
	if word ~= "" and #vim.lsp.get_clients({ bufnr = 0, method = "textDocument/definition" }) > 0 then
		return Snacks.picker.lsp_definitions()
	end
	if #vim.diagnostic.get(0, { lnum = vim.fn.line(".") - 1 }) > 0 then
		return vim.diagnostic.open_float({ scope = "line" })
	end
	if word ~= "" and vim.tbl_contains({ "lua", "vim", "help" }, vim.bo.filetype) then
		if pcall(vim.cmd.help, word) then
			return
		end
	end
	if word ~= "" then
		return Snacks.picker.grep_word()
	end
	ui.notify("Nothing to do here")
end
