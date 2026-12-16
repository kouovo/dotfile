-- Locate standard library source directories per filetype and open
-- Snacks pickers (files / grep) scoped to them.
local M = {}

local function cmd(args)
	local res = vim.system(args, { text = true }):wait()
	if res.code ~= 0 then
		return nil
	end
	return res
end

-- Parse the system include search list printed by `clang -E -v`.
local function c_includes(lang)
	local res = cmd({ "clang", "-E", "-Wp,-v", "-x", lang, "-", "-o", "/dev/null" })
	if not res then
		return {}
	end
	local dirs, in_list = {}, false
	for line in (res.stderr or ""):gmatch("[^\n]+") do
		if line:match("^#include <%.%.%.> search starts here") then
			in_list = true
		elseif line:match("^End of search list") then
			break
		elseif in_list then
			table.insert(dirs, vim.trim(line))
		end
	end
	return dirs
end

local resolvers = {
	go = function()
		local res = cmd({ "go", "env", "GOROOT" })
		return res and { vim.trim(res.stdout) .. "/src" } or {}
	end,
	odin = function()
		local res = cmd({ "odin", "root" })
		if not res then
			return {}
		end
		local root = vim.trim(res.stdout):gsub("/+$", "")
		return { root .. "/base", root .. "/core", root .. "/vendor" }
	end,
	c = function()
		return c_includes("c")
	end,
	cpp = function()
		return c_includes("c++")
	end,
}

local cache = {}

function M.dirs(ft)
	ft = ft or vim.bo.filetype
	if cache[ft] == nil then
		local resolve = resolvers[ft]
		local dirs = resolve and resolve() or {}
		cache[ft] = vim.tbl_filter(function(d)
			return vim.fn.isdirectory(d) == 1
		end, dirs)
	end
	return cache[ft]
end

local function open(source)
	local ft = vim.bo.filetype
	local dirs = M.dirs(ft)
	if #dirs == 0 then
		vim.notify("No stdlib path known for filetype '" .. ft .. "'", vim.log.levels.WARN)
		return
	end
	Snacks.picker[source]({ dirs = dirs, title = "Stdlib " .. source .. " (" .. ft .. ")" })
end

function M.files()
	open("files")
end

function M.grep()
	open("grep")
end

return M
