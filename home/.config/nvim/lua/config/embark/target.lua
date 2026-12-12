-- Detect what is under the cursor: selection, URL, path, wiki link, colour...
local M = {}

-- OBSIDIAN_VAULT comes from ~/.config/env/common.env
M.vault = vim.fs.normalize(vim.env.OBSIDIAN_VAULT or (vim.env.HOME .. "/dev/obsidian"))

function M.is_visual()
	return vim.fn.mode():match("^[vV\22]") ~= nil
end

-- text of the active visual selection
function M.visual_text()
	local lines = vim.fn.getregion(vim.fn.getpos("v"), vim.fn.getpos("."), { type = vim.fn.mode() })
	return table.concat(lines, "\n")
end

-- find `pattern` in the current line such that the cursor is inside the match
function M.match(pattern)
	local line, col = vim.api.nvim_get_current_line(), vim.fn.col(".")
	local init = 1
	while true do
		local s, e = line:find(pattern, init)
		if not s then
			return nil
		end
		if col >= s and col <= e then
			return line:sub(s, e)
		end
		init = e + 1
	end
end

function M.url()
	local url = M.match("https?://[%w%-%._~:/%?#%[%]@!%$&'%(%)%*%+,;=%%]+")
	return url and (url:gsub("[%.,;:%)%]]+$", ""))
end

-- obsidian [[wiki link]]
function M.wikilink()
	return vim.bo.filetype == "markdown" and M.match("%[%[[^%]]+%]%]") or nil
end

--- Note name of a wiki link: [[dir/Note#Heading|Alias]] -> "dir/Note"
---@param link string
function M.wikilink_name(link)
	return vim.trim((link:gsub("^!?%[%[", ""):gsub("%]%]$", ""):gsub("[|#].*$", "")))
end

--- Resolve a wiki link to an existing file (next to the current file, then the vault).
---@param link string
---@return string?
function M.resolve_wikilink(link)
	local name = M.wikilink_name(link)
	if name == "" then
		return nil
	end
	local names = name:match("%.%w+$") and { name } or { name .. ".md", name }
	for _, dir in ipairs({ vim.fn.expand("%:p:h"), M.vault }) do
		for _, n in ipairs(names) do
			local p = vim.fs.joinpath(dir, n)
			if vim.fn.filereadable(p) == 1 then
				return p
			end
		end
	end
	-- shortest-path style link: match by basename anywhere in the vault
	local base = vim.fs.basename(names[1])
	local found = vim.fs.find(function(n, dir)
		return n == base and not dir:find("/%.")
	end, { path = M.vault, type = "file", limit = 1 })
	return found[1]
end

function M.follow_wikilink(link)
	local p = M.resolve_wikilink(link)
	if p then
		vim.cmd.edit(vim.fn.fnameescape(p))
	else
		vim.notify("Note not found: " .. M.wikilink_name(link), vim.log.levels.WARN)
	end
end

--- Grep the vault for links pointing at the note named by `link`.
function M.wikilink_backlinks(link)
	local base = vim.fs.basename(M.wikilink_name(link)):gsub("%.md$", "")
	local esc = vim.fn.escape(base, "\\^$.*+?()[]{}|")
	Snacks.picker.grep({
		search = "\\[\\[([^\\]|#]*/)?" .. esc .. "(\\.md)?[\\]|#]",
		regex = true,
		dirs = { M.vault },
	})
end

--- Existing file/dir under the cursor (relative to cwd or the current file).
--- Requires a `/`, `.` or `~` so plain identifiers aren't mistaken for paths.
---@return string? abs, string? cfile, boolean? is_dir
function M.path()
	local cfile = vim.fn.expand("<cfile>")
	if cfile == "" or not cfile:find("[/.~]") then
		return nil
	end
	for _, p in ipairs({ cfile, vim.fs.joinpath(vim.fn.expand("%:p:h"), cfile) }) do
		p = vim.fn.fnamemodify(vim.fn.expand(p), ":p")
		if vim.uv.fs_stat(p) then
			return p, cfile, vim.fn.isdirectory(p) == 1
		end
	end
end

function M.hex_color()
	return M.match("#%x%x%x%x%x%x%f[^%x]") or M.match("#%x%x%x%f[^%x]")
end

function M.open_path(p, is_dir)
	if is_dir then
		require("mini.files").open(p, false)
	else
		vim.cmd.edit(vim.fn.fnameescape(p))
	end
end

--- Open a vault file in the Obsidian app (obsidian:// URI); returns false if
--- `path` isn't a file inside the vault (any type: md, excalidraw, pdf, images...).
---@param path string absolute path
---@param dry? boolean only check, don't open
function M.open_in_obsidian(path, dry)
	local root = M.vault
	path = vim.fs.normalize(path)
	if path:sub(1, #root + 1) ~= root .. "/" or vim.fn.isdirectory(path) == 1 then
		return false
	end
	local rel = path:sub(#root + 2)
	if rel:match("^%.") or rel:find("/%.") then -- .obsidian/, .git/, dotfiles
		return false
	end
	if not dry then
		vim.ui.open(
			("obsidian://open?vault=%s&file=%s"):format(vim.uri_encode(vim.fs.basename(root)), vim.uri_encode(rel))
		)
	end
	return true
end

function M.web_search(q)
	vim.ui.open("https://www.google.com/search?q=" .. vim.uri_encode(q))
end

return M
