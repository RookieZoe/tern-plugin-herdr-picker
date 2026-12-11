--!strict
-- The Programs module: which programs the picker knows (Agent or tool, and
-- the icon its row shows), which Agent CLIs New space / New tab offers, the
-- command that looks them up on this host, and reading what it prints. The
-- rules are checked here, not the list itself.
local t = require("./lib/test")
local stub = require("./lib/tern_stub")
local programs = require("../plugin/programs")(stub())

local HC = "/Users/me/.local/bin/hc"

-- The found CLIs as "command=path" strings, in the order given.
local function found(out: string): { string }
	local r: { string } = {}
	for _, f in programs.parse_lookup(out) do
		table.insert(r, f.command .. "=" .. f.path)
	end
	return r
end

t.test("lookup output: each CLI found, with its path, in the catalog's order", function()
	t.eq(found("codex\t/opt/homebrew/bin/codex\nclaude\t/Users/me/.local/bin/claude\n"), {
		"claude=/Users/me/.local/bin/claude",
		"codex=/opt/homebrew/bin/codex",
	})
end)

t.test("lookup output with CRLF line ends (PowerShell) reads the same as LF", function()
	t.eq(found("claude\tC:\\Users\\me\\.local\\bin\\claude.exe\r\ncodex\tC:\\Users\\me\\AppData\\Roaming\\npm\\codex.cmd\r\n"), {
		"claude=C:\\Users\\me\\.local\\bin\\claude.exe",
		"codex=C:\\Users\\me\\AppData\\Roaming\\npm\\codex.cmd",
	})
end)

t.test("a CLI with several commands: the first in its list wins, wherever the output names it", function()
	t.eq(found("claude-code\t/usr/local/bin/claude-code\nclaude\t/Users/me/.local/bin/claude\n"), {
		"claude=/Users/me/.local/bin/claude",
	})
	t.eq(found("kimi-code\t/opt/bin/kimi-code\nkimi-cli\t/opt/bin/kimi-cli\n"), { "kimi-cli=/opt/bin/kimi-cli" })
end)

t.test("an alias in the output is not a CLI found: editors' launchers are never started", function()
	t.eq(found("cursor\t/usr/local/bin/cursor\nantigravity\t/usr/local/bin/antigravity\nqoder\t/usr/local/bin/qoder\n"), {})
end)

t.test("a line without a tab, or no output, finds nothing", function()
	t.eq(found(""), {})
	t.eq(found("claude /Users/me/.local/bin/claude\nsh: 1: command not found\n"), {})
end)

-- Whether `list` holds `v`.
local function has(list: { string }, v: string): boolean
	return table.find(list, v) ~= nil
end

t.test("the lookup on sh: through hc exec, every command passed as an argument, exit 0 at the end", function()
	local argv = programs.lookup_argv(HC, false)
	t.eq({ argv[1], argv[2], argv[3], argv[4] }, { HC, "exec", "/bin/sh", "-c" })
	t.eq(string.match(argv[5], "exit 0$") ~= nil, true)
	t.eq(argv[6], "sh") -- $0; the commands follow as $1…
	t.eq(argv[7], "omp")
	t.eq(has(argv, "claude") and has(argv, "claude-code") and has(argv, "cline"), true)
end)

t.test("the lookup on PowerShell: through hc exec, each command quoted in the script, exit 0 at the end", function()
	local argv = programs.lookup_argv(HC, true)
	t.eq({ argv[1], argv[2], argv[3], argv[4], argv[5] }, { HC, "exec", "powershell.exe", "-NoProfile", "-Command" })
	t.eq(#argv, 6)
	local script = argv[6]
	-- `-Command` exits 1 when its last statement failed (a name not found).
	t.eq(string.match(script, "; exit 0$") ~= nil, true)
	t.eq(string.find(script, "@('omp','claude','claude-code',", 1, true) ~= nil, true)
	t.eq(string.find(script, "'cline')", 1, true) ~= nil, true)
end)

t.test("the lookup never asks for an alias or an Agent that isn't offered", function()
	local sh = programs.lookup_argv(HC, false)
	local ps = programs.lookup_argv(HC, true)[6]
	for _, name in { "cursor", "antigravity", "qoder", "ollama", "goose", "kiro", "kiro-cli" } do
		t.eq(has(sh, name), false)
		t.eq(string.find(ps, "'" .. name .. "'", 1, true), nil)
	end
end)

t.test("omp, Tern's own agent, is the first Agent CLI offered", function()
	t.eq(programs.clis[1].name, "omp")
	t.eq(programs.clis[1].commands, { "omp" })
end)

t.test("an Agent CLI is an Agent by any of its commands and aliases, with its icon", function()
	for _, name in { "claude", "claude-code", "cursor-agent", "cursor", "agy", "antigravity", "qodercli", "qoder" } do
		t.eq(programs.is_agent(name), true)
	end
	t.eq(programs.icon_of("claude-code"), "provider-anthropic")
	t.eq(programs.icon_of("antigravity"), "provider-google-antigravity")
	t.eq(programs.icon_of("qoder"), nil) -- an Agent without an icon of its own: the plain sparkle
end)

t.test("ollama, goose, kiro and kiro-cli are Agents when they run but are never offered", function()
	local offered: { [string]: boolean } = {}
	for _, a in programs.clis do
		for _, c in a.commands do
			offered[c] = true
		end
	end
	for _, name in { "ollama", "goose", "kiro", "kiro-cli" } do
		t.eq(programs.is_agent(name), true)
		t.eq(offered[name], nil)
	end
	t.eq(programs.icon_of("ollama"), "provider-ollama")
end)

t.test("a tool has its icon but is not an Agent; an unknown program is neither", function()
	t.eq(programs.is_agent("nvim"), false)
	t.eq(programs.icon_of("nvim"), "app-vim")
	t.eq(programs.icon_of("lazygit"), "mi-git")
	t.eq(programs.is_agent("zsh"), false)
	t.eq(programs.icon_of("zsh"), nil)
end)

t.done()
