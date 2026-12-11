--!strict
-- The Split command module: the command a Split runs, built for each request
-- and shell, then read back the way Tern reports it in `tern ls`.
local t = require("./lib/test")
local stub = require("./lib/tern_stub")
local split_command = require("../plugin/split_command")

type Block = { program: string, args: { string }?, command: string? }

-- How Tern reports a block it opened, in `tern ls --json`
-- (docs/tern-plugin-findings.md):

-- POSIX: the command as one line, each word with more than plain characters
-- single-quoted, wrapped in the user's shell.
local function sh_join(argv: { string }): string
	local words = {}
	for _, a in argv do
		if string.match(a, "^[%w%-_./=:@,+]+$") then
			table.insert(words, a)
		else
			table.insert(words, "'" .. string.gsub(a, "'", "'\\''") .. "'")
		end
	end
	return table.concat(words, " ")
end

local function zsh_wrapped(line: string): Block
	return { program = "/bin/zsh", args = { "-l", "-c", line }, command = line }
end

-- `tern split` argv may come back as separate arguments.
local function separate(argv: { string }): Block
	return { program = argv[1], args = table.move(argv, 2, #argv, 1, {}) }
end

-- Windows: every word with more than plain characters single-quoted, `'`
-- doubled, `&` before a quoted first word, run by `powershell.exe -c`.
local function ps_join(argv: { string }): string
	local words = {}
	for i, a in argv do
		if string.match(a, "^[%w%-_.:\\/]+$") then
			table.insert(words, a)
		else
			table.insert(words, (if i == 1 then "& " else "") .. "'" .. string.gsub(a, "'", "''") .. "'")
		end
	end
	return table.concat(words, " ")
end

local function ps_wrapped(line: string): Block
	return { program = "powershell.exe", args = { "-c", line }, command = line }
end

t.test("hc_bin takes HC_BIN over any file found", function()
	local sc = split_command(stub({ env = { HOME = "/Users/me", HC_BIN = "/x/hc" }, files = { "/Users/me/.local/bin/hc" } }))
	t.eq(sc.hc_bin(), "/x/hc")
end)

t.test("hc_bin looks in ~/.local/bin before Homebrew", function()
	local sc = split_command(stub({ files = { "/Users/me/.local/bin/hc", "/opt/homebrew/bin/hc" } }))
	t.eq(sc.hc_bin(), "/Users/me/.local/bin/hc")
	t.eq(split_command(stub({ files = { "/opt/homebrew/bin/hc" } })).hc_bin(), "/opt/homebrew/bin/hc")
end)

t.test("hc_bin finds herdr-core's hc.exe on Windows, else a bare hc", function()
	local exe = "C:\\Users\\me\\AppData\\Local/Programs/herdr-core/hc.exe"
	t.eq(split_command(stub({ os = "windows", files = { exe } })).hc_bin(), exe)
	t.eq(split_command(stub({ os = "windows" })).hc_bin(), "hc")
end)

t.test("hc_bin is nil when no hc is found outside Windows", function()
	t.eq(split_command(stub({ os = "linux" })).hc_bin(), nil)
end)

t.test("shell follows the hc path: a drive path is PowerShell, an absolute POSIX path sh", function()
	local mac = split_command(stub())
	t.eq(mac.shell("C:\\Users\\me\\hc.exe"), "powershell")
	t.eq(mac.shell("D:/tools/hc.exe"), "powershell")
	t.eq(split_command(stub({ os = "windows" })).shell("/usr/local/bin/hc"), "sh")
end)

t.test("shell follows this machine's os for a bare hc", function()
	t.eq(split_command(stub()).shell("hc"), "sh")
	t.eq(split_command(stub({ os = "windows" })).shell("hc"), "powershell")
	t.eq(split_command(stub({ os = "windows" })).shell("\\\\server\\share\\hc.exe"), "powershell")
end)

local HC = "/Users/me/.local/bin/hc"
local mac = split_command(stub())

t.test("an sh attach argv reads back from each shape Tern reports it in", function()
	local argv = mac.argv({ kind = "attach", address = "t44" }, HC, "sh")
	t.eq(mac.attached(zsh_wrapped(sh_join(argv))), "t44", "one quoted line")
	t.eq(mac.attached(separate(argv)), "t44", "separate args")
end)

t.test("an sh attach reads back whatever the hc path is called, spaces included", function()
	for _, hc in { "/opt/herdr/bin/herdr-core", "/Users/me/my tools/hc" } do
		local argv = mac.argv({ kind = "attach", address = "t7" }, hc, "sh")
		t.eq(mac.attached(zsh_wrapped(sh_join(argv))), "t7", hc .. ", one quoted line")
		t.eq(mac.attached(separate(argv)), "t7", hc .. ", separate args")
		t.eq(mac.attached({ command = table.concat(argv, " ") }), "t7", hc .. ", joined unquoted")
	end
end)

t.test("an sh attach line, as the link route opens it, reads back", function()
	for _, hc in { HC, "/Users/me/my tools/hc", "/opt/it's/hc" } do
		local line = mac.line({ kind = "attach", address = "t2p" }, hc, "sh")
		t.eq(mac.attached(zsh_wrapped(line)), "t2p", hc)
	end
end)

t.test("a typed hc attach reads back; another command doesn't", function()
	t.eq(mac.attached(zsh_wrapped("/Users/me/.local/bin/hc attach t7")), "t7")
	t.eq(mac.attached(zsh_wrapped("hc attach 't7'")), "t7")
	t.eq(mac.attached(zsh_wrapped("nvim notes.md")), nil)
	t.eq(mac.attached({ program = "/bin/zsh", args = { "-l" } }), nil)
end)

local NAME = "hp-0123456789abcdef"
local SPACE = "sp" .. string.rep("a", 32)
local TAB = "tb" .. string.rep("b", 32)

local function start(cwd: string, run: string?): split_command.Request
	return { kind = "start", name = NAME, cwd = cwd, space = SPACE, tab = TAB, run = run }
end

t.test("an sh start hands the script hc, name, cwd, space, tab and the command", function()
	local argv = mac.argv(start("/Users/me/my 'src'", "claude"), HC, "sh")
	t.eq(table.move(argv, 4, #argv, 1, {}), { HC, NAME, "/Users/me/my 'src'", SPACE, TAB, "claude" })
	t.eq(mac.argv(start("/tmp"), HC, "sh")[9], "", "no command")
end)

t.test("an sh start reads back as the Terminal it names, from each shape", function()
	for _, run in { "claude", nil :: string? } do
		local req = start("/Users/me/my 'src'", run)
		local argv = mac.argv(req, HC, "sh")
		t.eq(mac.attached(zsh_wrapped(sh_join(argv))), NAME, "argv as one quoted line")
		t.eq(mac.attached(separate(argv)), NAME, "separate args")
		t.eq(mac.attached({ command = table.concat(argv, " ") }), NAME, "joined unquoted")
		t.eq(mac.attached(zsh_wrapped(mac.line(req, HC, "sh"))), NAME, "link route line")
	end
end)

local win = split_command(stub({ os = "windows" }))
local EXES = { "C:\\Users\\me\\AppData\\Local/Programs/herdr-core/hc.exe", "C:\\Program Files\\it's\\hc.exe", "D:\\tools\\herdr-core.exe", "D:\\it's\\herdr-core.exe" }

t.test("a PowerShell attach reads back from tern split's argv and from the link route's line", function()
	for _, hc in EXES do
		local req: split_command.Request = { kind = "attach", address = "t5" }
		t.eq(win.attached(ps_wrapped(ps_join(win.argv(req, hc, "powershell")))), "t5", hc .. ", argv")
		t.eq(win.attached(ps_wrapped(win.line(req, hc, "powershell"))), "t5", hc .. ", line")
	end
end)

t.test("a PowerShell start reads back as the Terminal it names", function()
	for _, hc in EXES do
		local req = start("C:\\Users\\me\\my 'src'", "codex")
		t.eq(win.attached(ps_wrapped(ps_join(win.argv(req, hc, "powershell")))), NAME, hc .. ", argv")
		t.eq(win.attached(ps_wrapped(win.line(req, hc, "powershell"))), NAME, hc .. ", line")
	end
end)

t.test("a PowerShell command marks the pane idle before it attaches", function()
	for _, req in { { kind = "attach", address = "t5" } :: split_command.Request, start("C:\\src") } do
		local line = win.line(req, EXES[1], "powershell")
		local mark = string.find(line, "[Console]::Write([char]27+']7501;state=idle'+[char]7)", 1, true)
		local attach = string.find(line, "attach ", 1, true)
		t.eq(mark ~= nil and attach ~= nil and mark < attach, true, req.kind)
	end
end)

t.test("tern split runs a PowerShell command in a second PowerShell, as one argument", function()
	local req: split_command.Request = { kind = "attach", address = "t5" }
	local argv = win.argv(req, EXES[1], "powershell")
	t.eq({ argv[1], argv[2], argv[3], #argv }, { "powershell.exe", "-NoProfile", "-Command", 4 })
	t.eq(argv[4], win.line(req, EXES[1], "powershell"))
end)

t.test("name makes an hp- name from 16 hex digits that is_name accepts", function()
	local n = mac.name("0123456789abcdef0123456789abcdef")
	t.eq(n, "hp-0123456789abcdef")
	t.eq(mac.is_name(n), true)
end)

t.test("is_name wants 8 or more hex digits and 32 characters at most", function()
	t.eq(mac.is_name("hp-0123abcd"), true)
	t.eq(mac.is_name("hp-0123abc"), false, "7 digits")
	t.eq(mac.is_name("hp-" .. string.rep("a", 29)), true, "32 characters")
	t.eq(mac.is_name("hp-" .. string.rep("a", 30)), false, "33 characters")
	t.eq(mac.is_name("hp-0123abcg"), false, "not hex")
	t.eq(mac.is_name("xhp-0123abcd"), false)
end)

t.done()
