-- zk LSP (zk-org/zk) for the Obsidian vault's Zettelkasten.
-- Server config comes from nvim-lspconfig (lsp/zk.lua: root_markers = { ".zk" }).
-- Built-in LSP maps already cover links: gd = follow [[link]], gr = backlinks,
-- K = hover preview, `[[` in insert mode = link completion (blink.cmp).
-- Buffer-local maps below are added only when the zk client attaches.

local M = {}

---@param client vim.lsp.Client
---@param bufnr integer
---@param opts table  zk.list options (see zk docs: hrefs, linkTo, orphan, match, ...)
---@param prompt string
local function pick(client, bufnr, opts, prompt)
	opts = vim.tbl_extend("keep", opts, { select = { "path", "title" }, sort = { "modified" } })
	client:exec_cmd(
		{ title = "zk.list", command = "zk.list", arguments = { vim.api.nvim_buf_get_name(bufnr), opts } },
		{ bufnr = bufnr },
		function(err, res)
			if err then
				vim.notify("zk.list: " .. vim.inspect(err), vim.log.levels.ERROR)
				return
			end
			if not res or #res == 0 then
				vim.notify(prompt .. ": none", vim.log.levels.INFO)
				return
			end
			vim.ui.select(res, {
				prompt = prompt,
				format_item = function(item)
					return item.title or item.path
				end,
			}, function(item)
				if item then
					vim.cmd.edit(vim.fs.joinpath(client.root_dir, item.path))
				end
			end)
		end
	)
end

---@param client vim.lsp.Client
---@param bufnr integer
local function new_card(client, bufnr)
	vim.ui.input({ prompt = "zk name: " }, function(title)
		if not title or vim.trim(title) == "" then
			return
		end
		client:exec_cmd({
			title = "zk.new",
			command = "zk.new",
			arguments = {
				vim.api.nvim_buf_get_name(bufnr),
				{ title = vim.trim(title), dir = "zettel", group = "zettel" },
			},
		}, { bufnr = bufnr }, function(err, res)
			if err then
				vim.notify("zk.new: " .. vim.inspect(err), vim.log.levels.ERROR)
			elseif res and res.path then
				vim.cmd.edit(res.path)
			end
		end)
	end)
end

vim.api.nvim_create_autocmd("LspAttach", {
	group = vim.api.nvim_create_augroup("zk-attach", { clear = true }),
	callback = function(ev)
		local client = vim.lsp.get_client_by_id(ev.data.client_id)
		if not client or client.name ~= "zk" then
			return
		end
		local buf = ev.buf
		local map = function(lhs, fn, desc)
			vim.keymap.set("n", lhs, fn, { buffer = buf, desc = "zk: " .. desc })
		end
		local here = function()
			return vim.api.nvim_buf_get_name(buf)
		end

		map("<leader>zn", function()
			new_card(client, buf)
		end, "New card (draft)")
		map("<leader>zf", function()
			pick(client, buf, { hrefs = { "zettel" } }, "Cards")
		end, "Find card")
		map("<leader>zb", function()
			pick(client, buf, { linkTo = { here() } }, "Backlinks")
		end, "Backlinks")
		map("<leader>zl", function()
			pick(client, buf, { linkedBy = { here() } }, "Outgoing links")
		end, "Outgoing links")
		map("<leader>zr", function()
			pick(client, buf, { related = { here() }, hrefs = { "zettel" } }, "Related cards")
		end, "Related cards")
		map("<leader>zo", function()
			pick(client, buf, { orphan = true, hrefs = { "zettel" } }, "Orphan cards")
		end, "Orphan cards")
		map("<leader>zi", function()
			client:exec_cmd({ title = "zk.index", command = "zk.index", arguments = { here() } }, { bufnr = buf })
		end, "Reindex")
		-- visual: turn the selection into a [[link]] to a new card titled by the selection
		vim.keymap.set("v", "<leader>zn", function()
			vim.cmd('normal! "zy')
			local title = vim.trim(vim.fn.getreg("z"))
			if title == "" then
				return
			end
			client:exec_cmd({
				title = "zk.new",
				command = "zk.new",
				arguments = {
					here(),
					{
						title = title,
						dir = "zettel",
						group = "zettel",
						insertLinkAtLocation = {
							uri = vim.uri_from_bufnr(buf),
							range = vim.lsp.util.make_given_range_params(nil, nil, buf, client.offset_encoding).range,
						},
					},
				},
			}, { bufnr = buf })
		end, { buffer = buf, desc = "zk: New card from selection (+link)" })
	end,
})

return M
