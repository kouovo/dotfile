-- Emacs embark for Neovim (keymaps live in plugins/snacks.lua).
--   * act(picker, item)  <C-.>/<A-a> inside a snacks picker (embark-act / act-all / become / collect)
--   * act_at_point()     <C-.>/<A-a> in a normal buffer or on a visual selection
--   * files(refresh)     <C-.>/<A-a> in mini.files (entry under cursor / visual selection)
--   * dwim()             <M-.> run the default action for the thing at point (embark-dwim)
--   * collections()      <leader>sc reopen a collection made with `C` in the menu (embark-collect)
--
-- Files:
--   ui.lua      menu, action builder, notify/copy/confirm/git helpers
--   target.lua  detect the thing at point (selection, URL, path, wiki link, colour)
--   picker.lua  picker actions (SOURCES table for per-source actions + generic ones)
--   point.lua   act at point
--   files.lua   act in mini.files
--   dwim.lua    default action at point
--   become.lua  embark-become
--   collect.lua embark-collect
local M = {}

function M.act(picker, item)
	require("config.embark.picker")(picker, item)
end

function M.act_at_point()
	require("config.embark.point")()
end

---@param refresh fun() re-read the file system into the explorer
function M.files(refresh)
	require("config.embark.files")(refresh)
end

function M.dwim()
	require("config.embark.dwim")()
end

function M.collections()
	require("config.embark.collect").list()
end

return M
