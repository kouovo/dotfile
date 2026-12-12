-- File explorer (Miller columns). Edit the buffer like text, then `=` to apply.
--   -        open at current file (in explorer: go to parent)
--   l / h    enter / leave directory;  <CR> open file and close
--   .        toggle hidden (dotfiles untracked by git + gitignored)
--   <C-p>    toggle preview      gy  copy path
--   `  ~     :cd / :tcd to the focused directory
--   <C-v>    open file in vsplit;  <C-s>  save (synchronize, same as `=`)
--   <C-.> <A-a>  embark: actions on entry / visual selection (config/embark/files.lua)
return {
	{
		"nvim-mini/mini.files",
		dependencies = { "nvim-mini/mini.icons" },
		config = function()
			local MiniFiles = require("mini.files")

			-- git-aware hidden files (same rules as the old oil setup)
			local function parse_output(proc)
				local result = proc:wait()
				local ret = {}
				if result.code == 0 then
					for line in vim.gsplit(result.stdout, "\n", { plain = true, trimempty = true }) do
						ret[(line:gsub("/$", ""))] = true
					end
				end
				return ret
			end
			local function new_git_status()
				return setmetatable({}, {
					__index = function(self, dir)
						local ignore_proc = vim.system(
							{ "git", "ls-files", "--ignored", "--exclude-standard", "--others", "--directory" },
							{ cwd = dir, text = true }
						)
						local tracked_proc =
							vim.system({ "git", "ls-tree", "HEAD", "--name-only" }, { cwd = dir, text = true })
						local ret = { ignored = parse_output(ignore_proc), tracked = parse_output(tracked_proc) }
						rawset(self, dir, ret)
						return ret
					end,
				})
			end
			local git_status = new_git_status()

			local show_hidden = false
			local function filter(entry)
				if show_hidden then
					return true
				end
				local status = git_status[vim.fs.dirname(entry.path)]
				if vim.startswith(entry.name, ".") then
					return status.tracked[entry.name] == true
				end
				return not status.ignored[entry.name]
			end

			local show_preview = false
			MiniFiles.setup({
				content = { filter = filter },
				mappings = {
					go_in = "l",
					go_in_plus = "<CR>",
					go_out = "h",
					go_out_plus = "-",
					close = "q",
					synchronize = "=",
					show_help = "g?",
				},
				options = { use_as_default_explorer = true, permanent_delete = false },
				windows = { preview = false, width_focus = 40, width_preview = 60 },
			})

			local function open_here()
				local name = vim.api.nvim_buf_get_name(0)
				if name ~= "" and vim.uv.fs_stat(name) then
					MiniFiles.open(name, false)
					MiniFiles.reveal_cwd()
				else
					MiniFiles.open(vim.fn.getcwd(), false)
				end
			end
			vim.keymap.set("n", "-", open_here, { desc = "Open file explorer" })

			-- directory currently focused in the explorer
			local function cur_dir()
				local state = MiniFiles.get_explorer_state()
				return state and state.branch[state.depth_focus]
			end

			vim.api.nvim_create_autocmd("User", {
				group = vim.api.nvim_create_augroup("mini_files_cfg", { clear = true }),
				pattern = "MiniFilesBufferCreate",
				callback = function(args)
					local buf = args.data.buf_id
					local function map(lhs, rhs, desc, mode)
						vim.keymap.set(mode or "n", lhs, rhs, { buffer = buf, desc = desc })
					end
					for _, lhs in ipairs({ "<C-.>", "<A-a>" }) do
						map(lhs, function()
							require("config.embark").files(function()
								git_status = new_git_status()
								MiniFiles.refresh({ content = { filter = filter } })
							end)
						end, "Embark: act on entry", { "n", "x" })
					end
					map(".", function()
						show_hidden = not show_hidden
						git_status = new_git_status()
						MiniFiles.refresh({ content = { filter = filter } })
					end, "Toggle hidden files")
					map("r", function()
						git_status = new_git_status()
						MiniFiles.refresh({ content = { filter = filter } })
					end, "Refresh")
					map("<C-p>", function()
						show_preview = not show_preview
						MiniFiles.refresh({ windows = { preview = show_preview } })
					end, "Toggle preview")
					map("gy", function()
						local entry = MiniFiles.get_fs_entry()
						if entry then
							vim.fn.setreg("+", entry.path)
							vim.notify("Copied: " .. entry.path)
						end
					end, "Copy cursor path")
					map("`", function()
						vim.fn.chdir(cur_dir())
						vim.notify("cd " .. vim.fn.getcwd())
					end, ":cd to current directory")
					map("~", function()
						vim.cmd.tcd(vim.fn.fnameescape(cur_dir()))
						vim.notify("tcd " .. vim.fn.getcwd())
					end, ":tcd to current directory")
					map("_", function()
						MiniFiles.open(vim.fn.getcwd(), false)
					end, "Open cwd")
					local function split(cmd)
						return function()
							local entry = MiniFiles.get_fs_entry()
							if not entry or entry.fs_type ~= "file" then
								return
							end
							local target = MiniFiles.get_explorer_state().target_window
							vim.api.nvim_win_call(target, function()
								vim.cmd(cmd .. " " .. vim.fn.fnameescape(entry.path))
							end)
							MiniFiles.close()
						end
					end
					map("<C-v>", split("vsplit"), "Open in vsplit")
					map("<C-s>", function()
						vim.cmd.stopinsert()
						MiniFiles.synchronize()
					end, "Save (synchronize)", { "n", "i", "x" })
				end,
			})

			-- winborder is "none": use a padding-only border (same bg) so columns stay
			-- apart and keep their path titles
			vim.api.nvim_create_autocmd("User", {
				group = "mini_files_cfg",
				pattern = "MiniFilesWindowOpen",
				callback = function(args)
					vim.api.nvim_win_set_config(args.data.win_id, { border = "solid" })
				end,
			})

			-- refresh git status every time the explorer opens
			vim.api.nvim_create_autocmd("User", {
				group = "mini_files_cfg",
				pattern = "MiniFilesExplorerOpen",
				callback = function()
					git_status = new_git_status()
				end,
			})
		end,
	},
}
