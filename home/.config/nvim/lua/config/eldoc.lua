-- ElDoc-style echo area (Emacs eglot + eldoc with
-- eldoc-echo-area-use-multiline-p = nil): always ONE line at the bottom.
--   normal mode: cursor rests on a symbol -> first meaningful line of its hover
--                (the type / signature), syntax highlighted
--   insert mode: typing a call -> its signature, active parameter highlighted
-- No docs, no popup; long lines are truncated with "…". Full docs: `K` (popup).
local M = {}

local ns = vim.api.nvim_create_namespace("eldoc")
local state = { win = nil, buf = nil, seq = 0 }

local function hide()
	state.seq = state.seq + 1
	if state.win and vim.api.nvim_win_is_valid(state.win) then
		vim.api.nvim_win_close(state.win, true)
	end
	state.win = nil
end

---@alias eldoc.Mark [integer, integer, string] byte range (0-based, end-exclusive) + hl group

---@param text string one line
---@param keep_visible [integer, integer]? range to keep on screen when truncating (active param)
---@param marks eldoc.Mark[]? highlights on `text`
---@param suffix string? e.g. " (1/3)", drawn as Comment
local function show(text, keep_visible, marks, suffix)
	marks = marks or {}
	suffix = suffix or ""
	local avail = vim.o.columns - 1 - #suffix
	-- truncate around `keep_visible`, Emacs-style "…"
	-- ("…" is 3 bytes but 1 column; widths are columns, assuming ASCII text)
	local shift, first, limit = 0, 0, #text -- new_col = old_col - shift; visible old cols [first, limit)
	if #text > avail then
		local start = 0 -- bytes dropped from the left
		if keep_visible and keep_visible[2] + 1 > avail then
			start = keep_visible[2] + 2 - avail -- room for the leading "…"
		end
		local prefix = start > 0 and "…" or ""
		local cut = text:sub(start + 1)
		local keep = #cut
		if (start > 0 and 1 or 0) + keep > avail then
			keep = avail - (start > 0 and 1 or 0) - 1
		end
		text = prefix .. cut:sub(1, keep) .. (keep < #cut and "…" or "")
		shift, first, limit = start - #prefix, start, start + keep
	end
	local line = text .. suffix

	if not (state.buf and vim.api.nvim_buf_is_valid(state.buf)) then
		state.buf = vim.api.nvim_create_buf(false, true)
		vim.bo[state.buf].bufhidden = "hide"
	end
	vim.api.nvim_buf_set_lines(state.buf, 0, -1, false, { line })
	vim.api.nvim_buf_clear_namespace(state.buf, ns, 0, -1)
	for _, m in ipairs(marks) do
		local s, e = math.max(m[1], first), math.min(m[2], limit)
		if e > s then
			pcall(vim.api.nvim_buf_set_extmark, state.buf, ns, 0, s - shift, {
				end_col = e - shift,
				hl_group = m[3],
				priority = m[3] == "LspSignatureActiveParameter" and 200 or 100,
			})
		end
	end
	if #suffix > 0 then
		vim.api.nvim_buf_set_extmark(state.buf, ns, 0, #text, { end_col = #line, hl_group = "Comment" })
	end

	local cfg = {
		relative = "editor",
		row = vim.o.lines - 1,
		col = 0,
		width = vim.o.columns,
		height = 1,
		style = "minimal",
		border = "none",
		focusable = false,
		-- floats below zindex 200 are clamped above the cmdline; 200 lets it
		-- sit on the cmdline row itself, like Emacs' echo area
		zindex = 200,
	}
	if state.win and vim.api.nvim_win_is_valid(state.win) then
		vim.api.nvim_win_set_config(state.win, cfg)
	else
		cfg.noautocmd = true
		state.win = vim.api.nvim_open_win(state.buf, false, cfg)
		vim.wo[state.win].winhighlight = "Normal:MsgArea"
		vim.wo[state.win].wrap = false
	end
end

-- treesitter highlights for a single line of code in `lang`
---@return eldoc.Mark[]
local function ts_marks(text, lang)
	local marks = {}
	lang = lang and (vim.treesitter.language.get_lang(lang) or lang)
	if not lang or lang == "" then
		return marks
	end
	local ok, parser = pcall(vim.treesitter.get_string_parser, text, lang)
	local query = ok and vim.treesitter.query.get(lang, "highlights")
	if not query then
		return marks
	end
	local tree = parser:parse()[1]
	for id, node in query:iter_captures(tree:root(), text) do
		local _, sc, _, ec = node:range()
		marks[#marks + 1] = { sc, ec, "@" .. query.captures[id] .. "." .. lang }
	end
	return marks
end

-- Requests `method` from all clients; calls `handle(result)` for each until it returns true
local function request(method, handle)
	local buf = vim.api.nvim_get_current_buf()
	if #vim.lsp.get_clients({ bufnr = buf, method = method }) == 0 then
		return hide()
	end
	state.seq = state.seq + 1
	local seq = state.seq
	local mode = vim.fn.mode()
	vim.lsp.buf_request_all(buf, method, function(client)
		return vim.lsp.util.make_position_params(0, client.offset_encoding)
	end, function(results)
		if seq ~= state.seq or vim.api.nvim_get_current_buf() ~= buf or vim.fn.mode() ~= mode then
			return -- stale: cursor moved / mode changed meanwhile
		end
		for _, res in pairs(results) do
			if res.result and handle(res.result) then
				return
			end
		end
		hide()
	end)
end

---------------------------------------------------------------------------
-- Hover (normal mode): one line
---------------------------------------------------------------------------

-- Pick the most useful line of a hover: the first line of code (type /
-- signature), skipping comments and bare module paths (rust-analyzer puts
-- `crate::module` first); otherwise the first line of prose.
local function hover_line(contents)
	local md = vim.lsp.util.convert_input_to_markdown_lines(contents)
	local code, prose = {}, {}
	local lang
	for _, l in ipairs(md) do
		local fence = l:match("^%s*```+%s*([%w_+-]*)")
		if fence then
			lang = not lang and (fence ~= "" and fence or "text") or nil
		else
			local t = vim.trim(l)
			if lang then
				if t ~= "" and not t:match("^//") and not t:match("^%-%-") then
					code[#code + 1] = { t, lang }
				end
			elseif t ~= "" and not t:match("^%-%-%-+$") then
				-- strip markdown decoration from prose
				t = t:gsub("^#+%s*", ""):gsub("`", ""):gsub("%*%*", "")
				prose[#prose + 1] = t
			end
		end
	end
	for i, c in ipairs(code) do
		if not (c[1]:match("^[%w_:.]+$") and code[i + 1]) then
			return c[1], c[2]
		end
	end
	return prose[1], nil
end

function M.hover()
	if vim.fn.expand("<cword>") == "" then
		return hide()
	end
	request("textDocument/hover", function(result)
		if not result.contents then
			return false
		end
		local text, lang = hover_line(result.contents)
		if not text or text == "" then
			return false
		end
		show(text, nil, lang and ts_marks(text, lang) or nil)
		return true
	end)
end

---------------------------------------------------------------------------
-- Signature help (insert mode)
---------------------------------------------------------------------------

-- LSP SignatureHelp -> one line + active-parameter byte range
local function render_signature(result)
	local sigs = result.signatures
	if not sigs or #sigs == 0 then
		return nil
	end
	local si = (result.activeSignature or 0) + 1
	local sig = sigs[si] or sigs[1]
	local raw = sig.label
	local text = raw:gsub("%s*\n%s*", " ") -- flatten multi-line labels
	local hl
	local ap = sig.activeParameter or result.activeParameter or 0
	local param = sig.parameters and sig.parameters[ap + 1]
	if param then
		local label = param.label
		if type(label) == "table" then
			-- offsets into the original label; map through the flattening
			local s = raw:sub(1, label[1]):gsub("%s*\n%s*", " ")
			local p = raw:sub(label[1] + 1, label[2]):gsub("%s*\n%s*", " ")
			hl = { #s, #s + #p }
		elseif type(label) == "string" and label ~= "" then
			local from = text:find("(", 1, true) or 1
			local s = text:find(label, from, true)
			if s then
				hl = { s - 1, s - 1 + #label }
			end
		end
	end
	local suffix = #sigs > 1 and (" (%d/%d)"):format(si, #sigs) or nil
	return text, hl, suffix
end

function M.signature()
	request("textDocument/signatureHelp", function(result)
		local text, hl, suffix = render_signature(result)
		if not text then
			return false
		end
		local ft = vim.bo.filetype
		local marks = ts_marks(text, ft)
		if hl then
			marks[#marks + 1] = { hl[1], hl[2], "LspSignatureActiveParameter" }
		end
		show(text, hl, marks, suffix)
		return true
	end)
end

function M.setup()
	local group = vim.api.nvim_create_augroup("eldoc", { clear = true })
	-- normal mode: hover line when the cursor rests (updatetime)
	vim.api.nvim_create_autocmd("CursorHold", { group = group, callback = M.hover })
	-- insert mode: signature when idle, and right away on ( , )
	vim.api.nvim_create_autocmd("CursorHoldI", { group = group, callback = M.signature })
	vim.api.nvim_create_autocmd("InsertCharPre", {
		group = group,
		callback = function()
			if vim.v.char:match("[(,)]") then
				vim.schedule(M.signature)
			end
		end,
	})
	vim.api.nvim_create_autocmd(
		{ "CursorMoved", "InsertEnter", "InsertLeave", "CmdlineEnter", "BufLeave", "VimResized" },
		{ group = group, callback = hide }
	)
end

return M
