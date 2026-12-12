-- C and C++: clangd picks the language from the file extension
-- (.c -> C, .cc/.cpp/.cxx/.hpp -> C++). fallbackFlags apply only when the
-- project has no compile_commands.json / compile_flags.txt, and they are
-- shared by every file, so no -x / -std here (-std=gnu17 would break C++).
-- clang's defaults are already gnu17 / gnu++17.
--
-- `.h` is ambiguous (clangd treats it as C++ by default). In a pure C
-- project, drop a `.clangd` at the project root:
--
--   If:
--     PathMatch: .*\.h
--   CompileFlags:
--     Add: [-xc]

vim.g.c_syntax_for_h = 1

return {
	init_options = {
		fallbackFlags = { "-Wall", "-Wextra" },
	},
}
