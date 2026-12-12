-- embark-collect: snapshot picker items into a reopenable collection.
-- A collection reuses the original source's options (format, preview,
-- confirm, actions), so the embark menu keeps its source-specific actions.
local ui = require("config.embark.ui")

local M = {}

local collections = {} -- newest first
local MAX_COLLECTIONS = 20

local function open(c)
	Snacks.picker.pick(vim.tbl_extend("force", {}, c.opts, {
		finder = function()
			return c.items
		end,
		live = false,
		search = "",
		pattern = "",
		title = ("Collect: %s (%d)"):format(c.title, #c.items),
		embark_collection = c,
	}))
end

--- The collection a picker is showing, if any.
---@param picker snacks.Picker
function M.of(picker)
	return picker.opts.embark_collection
end

--- Collect `items` from `picker` and open the collection.
---@param picker snacks.Picker
---@param items snacks.picker.Item[]
function M.collect(picker, items)
	local f = picker:filter()
	local query = vim.trim(f.search) ~= "" and f.search or f.pattern
	local src = M.of(picker)
	local c = {
		title = src and src.title or ((picker.opts.source or "custom") .. (query ~= "" and (" " .. query) or "")),
		opts = src and src.opts or picker.init_opts or {},
		items = vim.tbl_map(function(it)
			return vim.tbl_extend("force", {}, it)
		end, items),
		time = os.time(),
	}
	if #c.items == 0 then
		return ui.notify("Nothing to collect", vim.log.levels.WARN)
	end
	table.insert(collections, 1, c)
	collections[MAX_COLLECTIONS + 1] = nil
	picker:close()
	vim.schedule(function()
		open(c)
	end)
end

--- Drop `items` from the collection shown in `picker` and refresh it.
---@param picker snacks.Picker
---@param items snacks.picker.Item[]
function M.remove(picker, items)
	local c = M.of(picker)
	local drop, keep = {}, {}
	for _, it in ipairs(items) do
		drop[it.idx] = true -- idx == position in c.items (set by the finder)
	end
	for i, it in ipairs(c.items) do
		if not drop[i] then
			keep[#keep + 1] = it
		end
	end
	c.items = keep
	picker.list:set_selected()
	picker:find()
end

--- Pick one of the recent collections and reopen it.
function M.list()
	if #collections == 0 then
		return ui.notify("No collections yet (press C in the embark menu of a picker)")
	end
	Snacks.picker.select(collections, {
		prompt = "Embark collections",
		format_item = function(c)
			return ("%s  %-30s %d items"):format(os.date("%H:%M", c.time), c.title, #c.items)
		end,
	}, function(c)
		if c then
			open(c)
		end
	end)
end

return M
