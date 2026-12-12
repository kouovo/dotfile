return {
	{
		-- Only kept for :Tramp (oil-ssh adapter); mini.files is the file explorer.
		"stevearc/oil.nvim",
		cmd = "Tramp",
		config = function()
			-- Emacs TRAMP: browse/edit remote files over ssh with oil's ssh adapter.
			--   :Tramp user@host          -> home dir on host
			--   :Tramp host:2222/etc/nginx -> absolute path on host (optional port)
			--   :Tramp host~/projects      -> path relative to the remote home
			-- Files opened from there are edited remotely (read/written over scp).
			local function ssh_hosts()
				local hosts = {}
				local f = io.open(vim.fn.expand("~/.ssh/config"))
				if f then
					for line in f:lines() do
						for h in (line:match("^%s*[Hh]ost%s+(.+)") or ""):gmatch("%S+") do
							if not h:find("[*?!]") then
								hosts[#hosts + 1] = h
							end
						end
					end
					f:close()
				end
				return hosts
			end
			local function tramp(target)
				if not target or target == "" then
					return
				end
				-- oil-ssh paths are relative to the remote home; "//abs" is absolute (netrw style)
				local host, path = target:match("^([^/~]+)(.*)$")
				if not host then
					return vim.notify("Tramp: bad target " .. target, vim.log.levels.ERROR)
				end
				if path:sub(1, 2) == "~/" then
					path = path:sub(3)
				elseif path == "~" then
					path = ""
				end
				vim.cmd.edit("oil-ssh://" .. host .. "/" .. path)
			end
			vim.api.nvim_create_user_command("Tramp", function(o)
				if o.args ~= "" then
					return tramp(o.args)
				end
				vim.ui.input({ prompt = "Remote ([user@]host[:port][/path]): " }, tramp)
			end, {
				nargs = "?",
				complete = function(lead)
					return vim.tbl_filter(function(h)
						return vim.startswith(h, lead)
					end, ssh_hosts())
				end,
				desc = "Open a remote directory over ssh (TRAMP)",
			})
			require("oil").setup({
				default_file_explorer = false, -- mini.files is the explorer
				keymaps = { ["q"] = "actions.close" },
			})
		end,
	},
}
