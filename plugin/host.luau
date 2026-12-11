--!strict
-- Herdr Picker, host half: one block, `herdr-picker.herdr`, drawn with Tern's
-- picker sheet. It runs in the session daemon of the host its panes belong
-- to, so `hc` and the folders it browses are that host's (a remote host's
-- panes, a phone's view of the Mac).
--
-- Modes, chosen by the launch arg `mode=<…>` (none: home), one table each
-- in MODES (see the Modes section):
--   home   pick one of the three below
--   pick   herdr-core terminals, All / Agents / Terminals, opened in a split
--   space  a folder browser; starts a shell there as a new herdr space
--   tab    the herdr spaces with a live terminal; adds a tab to one
-- New space and New tab end in a last step (`launch`, never a launch arg):
-- a plain shell, or an Agent CLI found on this host, typed into that shell.
--
-- Opened as a glimpse over the tab (`beside=<pane> `, see window.luau), the
-- block ends by closing and having the window split that pane: Enter opens
-- the new pane on its right, Shift+Enter below it. Opened in a pane of its
-- own (a tab, when there was no pane to open beside), the block splits
-- itself and closes, so the new pane takes its place; `target=<pane>` splits
-- that pane instead.
--
-- Either way the Split's own command (split_command) attaches to the
-- Terminal, or starts it and attaches: in a glimpse through the window half's
-- `tern-herdr-picker:` link route, else through the `tern` CLI
-- (`tern split <target> -- …`).

local TIMEOUT_MS = 8000
local WINDOWS = tern.runtime.os == "windows"
local HOME = tern.getenv("HOME") or tern.getenv("USERPROFILE") or ""

-- The command a Split runs, and reading it back from `tern ls`.
local split_command = require("./split_command")(tern)
-- What Enter does: a link, `tern split`, focus or a toast.
local SplitPlan = require("./split_plan")
local split_plan = SplitPlan(tern)
-- `hc ls`, terminal.list and `tern ls` joined into the Terminals listed.
local TerminalList = require("./terminal_list")
local terminal_list = TerminalList(tern)

-- Messages from locales/<lang>.toml, in the host's language. Called while
-- rendering, so a language change shows on the next render.
local function t(key: string, args: I18nArgs?): string
	return tern.i18n.t(key, args)
end

-- Known programs, by command name (and the name an agent reports for itself
-- in its status): whether it is an agent CLI, and the Tern icon its row shows
-- (none: the plain sparkle). Only Tern's own icon names: the picker can't
-- draw a plugin's images (docs/tern-plugin-findings.md). Aliases follow the
-- Herdr app's programs.json. Anything not listed is a plain terminal.
type Known = { agent: boolean, icon: string? }

local PROGRAMS: { [string]: Known } = {}

local function known(agent: boolean, icon: string?, names: { string })
	for _, n in names do
		PROGRAMS[n] = { agent = agent, icon = icon }
	end
end

-- Agent CLIs, in the order the last step of New space / New tab lists them.
-- `commands` are the names a new terminal can start it by, tried in order;
-- `aliases` only name it when it runs (`cursor`, `antigravity`, `kiro` and
-- `qoder` are also the editors' own launchers, so they are never started).
-- omp, Tern's own agent, comes first.
type AgentCli = { name: string, icon: string?, commands: { string }, aliases: { string }? }

local AGENT_CLIS: { AgentCli } = {
	{ name = "omp", icon = "app-omp", commands = { "omp" } },
	{ name = "Claude Code", icon = "provider-anthropic", commands = { "claude", "claude-code" } },
	{ name = "Codex", icon = "provider-openai-codex", commands = { "codex" } },
	{ name = "Gemini CLI", icon = "provider-gemini", commands = { "gemini", "gemini-cli" } },
	{ name = "GitHub Copilot CLI", icon = "provider-github-copilot", commands = { "copilot", "github-copilot" } },
	{ name = "Cursor CLI", icon = "provider-cursor", commands = { "cursor-agent" }, aliases = { "cursor" } },
	{ name = "OpenCode", icon = "provider-opencode", commands = { "opencode" } },
	{ name = "Kimi Code", icon = "provider-kimi-code", commands = { "kimi", "kimi-cli", "kimi-code" } },
	{ name = "Qwen Code", icon = "provider-qwen-portal", commands = { "qwen", "qwen-code" } },
	{ name = "Grok CLI", icon = "provider-xai", commands = { "grok", "grok-cli" } },
	{ name = "Antigravity", icon = "provider-google-antigravity", commands = { "agy" }, aliases = { "antigravity" } },
	{ name = "Devin", icon = "provider-devin", commands = { "devin" } },
	{ name = "Kilo Code", icon = "provider-kilo", commands = { "kilo", "kilocode", "kilo-code" } },
	{ name = "Hermes Agent", icon = "app-hermes", commands = { "hermes" } },
	{ name = "Pi", icon = "pi-mark", commands = { "pi" } },
	{ name = "Amp", commands = { "amp" } },
	{ name = "Crush", commands = { "crush" } },
	{ name = "Qoder CLI", commands = { "qodercli" }, aliases = { "qoder" } },
	{ name = "Droid", commands = { "droid" } },
	{ name = "Aider", commands = { "aider" } },
	{ name = "Auggie", commands = { "auggie" } },
	{ name = "Cline", commands = { "cline" } },
}

for _, a in AGENT_CLIS do
	known(true, a.icon, a.commands)
	known(true, a.icon, a.aliases or {})
end
-- Agents recognised when they run but never offered: `ollama` serves models
-- rather than coding, and bare `goose` and `kiro-cli` print their help
-- instead of starting a session.
known(true, "provider-ollama", { "ollama" })
known(true, nil, { "goose", "kiro", "kiro-cli" })
-- Tools
known(false, "app-vim", { "vim", "nvim", "vi" })
known(false, "app-helix", { "hx", "helix" })
known(false, "app-emacs", { "emacs" })
known(false, "app-docker", { "docker", "lazydocker" })
known(false, "mi-git", { "git", "lazygit", "tig", "gitui" })
known(false, "app-htop", { "htop", "top" })
known(false, "app-btop", { "btop" })
known(false, "app-node", { "node" })
known(false, "mi-npm", { "npm", "npx" })
known(false, "mi-pnpm", { "pnpm" })
known(false, "mi-yarn", { "yarn" })
known(false, "app-bun", { "bun", "bunx" })
known(false, "app-deno", { "deno" })
known(false, "app-python", { "python", "python3", "ipython", "uv", "uvx" })
known(false, "app-rust", { "cargo", "rustc" })
known(false, "app-go", { "go" })
known(false, "app-ruby", { "ruby", "irb" })
known(false, "app-java", { "java" })
known(false, "mi-lua", { "lua", "luajit" })
known(false, "mi-kubernetes", { "kubectl", "k9s" })
known(false, "mi-helm", { "helm" })
known(false, "mi-terraform", { "terraform", "tofu" })
known(false, "mi-makefile", { "make" })
known(false, "mi-database", { "psql", "mysql", "sqlite3", "redis-cli", "mongosh" })
known(false, "server", { "ssh", "mosh" })

local STATUS: { [string]: { text: string, tone: string } } = {
	working = { text = "status.working", tone = "info" },
	blocked = { text = "status.blocked", tone = "warning" },
	done = { text = "status.done", tone = "success" },
	idle = { text = "status.idle", tone = "muted" },
	error = { text = "status.error", tone = "error" },
}

type Pane = TerminalList.Terminal

type Space = { id: string, name: string, cwd: string, tabs: number }

-- A Windows drive, as the New space browser lists them above the drive roots.
type Drive = { root: string, kind: string, ready: boolean, label: string }

-- An Agent CLI found on this host: the command that starts it, and where.
type Found = { cli: AgentCli, command: string, path: string }

-- The last step of New space / New tab: where the new terminal starts, and
-- the mode Esc goes back to.
type Launch = { dir: string, space: string?, name: string?, from: string }

type State = {
	mode: string,
	entry: string, -- the mode the block opened in; Esc there closes it
	query: string,
	sel: number,
	view: string, -- pick: "all" | "agents" | "terminals"
	loading: boolean,
	err: string?,
	panes: { Pane },
	dir: string, -- space: the folder being browsed
	subdirs: { string },
	drives: { Drive }?, -- space, Windows: the drive list is showing instead of `dir`
	target: string,
	-- A window's own pane id (`beside=`): the window splits that pane, on side
	-- `side`, through the link route. Only the window can name its panes.
	beside: string?,
	side: string,
	-- The token of the window that opened the block (`win=`), handed back in
	-- the link so only that window opens the pane (window.luau `sent`).
	win: string?,
	-- Random hex for the next new space / tab's ids and name, fetched when
	-- the block opens, so the link can go out from the key handler.
	ids: string?,
	attached: { [string]: number }, -- address → the Tern block running `hc attach` on it
	collapsed: { [string]: boolean }, -- pick: space groups folded shut
	clis: { Found }?, -- the Agent CLIs installed here; nil until detected
	clis_failed: boolean, -- detection failed: only the plain terminal is offered
	launch: Launch?, -- launch: what the chosen row starts
	busy: boolean, -- a `tern ls` or `tern split` for Enter is running; keys and clicks wait
	cx: BlockCx,
}

-- A row of the sheet: what the picker node draws, plus what activating it does.
type Row = {
	id: string,
	item: { [string]: any },
}

---------------------------------------------------------------------------
-- Small helpers

local function log(...: any)
	tern.log.warn("herdr-picker:", ...)
end

local function first_line(s: string): string
	return string.match(s, "[^\r\n]+") or s
end

local function trim(s: string): string
	return string.match(s, "^%s*(.-)%s*$") or s
end

local function exists(path: string): boolean
	local ok, yes = pcall(tern.fs.exists, path)
	return ok and yes
end

local function first_existing(paths: { string }): string?
	for _, p in paths do
		if p ~= "" and exists(p) then
			return p
		end
	end
	return nil
end

local function tern_bin(): string?
	local override = tern.getenv("TERN_EXE")
	if override and override ~= "" then
		return override
	end
	local lad = tern.getenv("LOCALAPPDATA") or ""
	return first_existing({
		"/Applications/Tern.app/Contents/MacOS/tern",
		HOME .. "/Applications/Tern.app/Contents/MacOS/tern",
		HOME .. "/.local/bin/tern",
		"/usr/local/bin/tern",
		"/usr/bin/tern",
		if lad ~= "" then lad .. "/Programs/Tern/tern.exe" else "",
	})
end

-- "/Users/me/x" → "~/x".
local function short_path(p: string): string
	if HOME == "" then
		return p
	end
	local head = string.sub(p, 1, #HOME)
	local same = if WINDOWS then string.lower(head) == string.lower(HOME) else head == HOME
	if same then
		local rest = string.sub(p, #HOME + 1)
		if rest == "" or string.match(rest, "^[/\\]") then
			return "~" .. rest
		end
	end
	return p
end

local function expand_home(p: string): string
	if string.sub(p, 1, 1) ~= "~" then
		return p
	end
	local rest = string.sub(p, 2)
	if rest ~= "" and not string.match(rest, "^[/\\]") then
		return p
	end
	return if HOME ~= "" then HOME .. rest else p
end

local function is_dir(path: string): boolean
	return (pcall(tern.fs.list, path))
end

local function join(dir: string, name: string): string
	if string.match(dir, "[/\\]$") then
		return dir .. name
	end
	return dir .. "/" .. name
end

-- "/a/b" → "/a", "/a" → "/", "C:\a" → "C:\"; nil at a root.
local function parent(dir: string): string?
	local trimmed = string.gsub(dir, "[/\\]+$", "")
	local head = string.match(trimmed, "^(.*[/\\])[^/\\]+$")
	if not head then
		return nil
	end
	if head == "/" or string.match(head, "^%a:[/\\]$") then
		return head
	end
	return (string.gsub(head, "[/\\]+$", ""))
end

-- UTF-16 offset of byte position `i` in `s`, as the picker's hits count.
local function u16(s: string, i: number): number
	local n = 0
	local ok = pcall(function()
		for _, c in utf8.codes(string.sub(s, 1, i - 1)) do
			n += if c > 0xFFFF then 2 else 1
		end
	end)
	return if ok then n else i - 1
end

local function matches(query: string, ...: string): boolean
	if query == "" then
		return true
	end
	local q = string.lower(query)
	for i = 1, select("#", ...) do
		local s = select(i, ...)
		if string.find(string.lower(s), q, 1, true) then
			return true
		end
	end
	return false
end

-- Marks `query` in `label` for the picker (bold hits).
local function hits(label: string, query: string): { { number } }?
	if query == "" then
		return nil
	end
	local a, b = string.find(string.lower(label), string.lower(query), 1, true)
	if not a then
		return nil
	end
	return { { u16(label, a), u16(label, (b :: number) + 1) } }
end

---------------------------------------------------------------------------
-- Processes

-- Runs argv; `cb(ok, stdout, err)` gets the first line of stderr (or stdout)
-- as `err` on a failure, a spawn failure included.
-- `pane`, when given, is passed as TERN_PANE so the `tern` CLI works on the
-- window showing that pane.
local function run(argv: { string }, stdin: string?, cb: (ok: boolean, out: string, err: string) -> (), pane: string?)
	local env: { [string]: string } = { NO_COLOR = "1" }
	if pane then
		env.TERN_PANE = pane
	end
	local ok, spawn_err = pcall(tern.process.run, argv,
		{ timeout_ms = TIMEOUT_MS, env = env, stdin = stdin },
		function(r: ProcessResult)
			if r.timed_out then
				cb(false, "", t("error.timed_out"))
			elseif r.status ~= 0 then
				local msg = if r.stderr ~= "" then r.stderr else r.stdout
				cb(false, r.stdout, first_line(trim(msg)))
			else
				cb(true, r.stdout, "")
			end
		end)
	if not ok then
		cb(false, "", first_line(tostring(spawn_err)))
	end
end

-- 64 random hex digits (two ids' worth) from the OS, for herdr space and tab
-- ids. Luau's `math.random` can't be used: in Tern's VM it starts from the
-- same seed on every load, so two plugin loads made the same ids, and a new
-- space landed in an older one.
local function random_hex(cb: (hex: string?) -> ())
	local argv = if WINDOWS
		then { "powershell", "-NoProfile", "-Command", "[guid]::NewGuid().ToString('N') + [guid]::NewGuid().ToString('N')" }
		else { "/bin/sh", "-c", "od -An -N32 -tx1 /dev/urandom" }
	run(argv, nil, function(ok, out, err)
		local hex = string.lower((string.gsub(out, "[^%x]", "")))
		if not ok or #hex < 64 then
			log("no random bytes", err)
			cb(nil)
		else
			cb(string.sub(hex, 1, 64))
		end
	end)
end

-- Finds the Agent CLIs installed on this host, into `s.clis` (or sets
-- `s.clis_failed`), then renders. It asks through `hc exec`, so the lookup
-- uses herdr-core's PATH, the one the new terminal gets, not the daemon's
-- bare system PATH. One line per command found: name, tab, path.
local function detect_clis(s: State)
	local hc = split_command.hc_bin()
	if not hc then
		s.clis_failed = true
		return
	end
	local names: { string } = {}
	for _, a in AGENT_CLIS do
		for _, c in a.commands do
			table.insert(names, c)
		end
	end
	local argv: { string }
	if WINDOWS then
		-- `-Command` exits 1 when its last statement failed, and a name not
		-- found fails Get-Command, hence the closing `exit 0`.
		argv = {
			hc, "exec", "powershell.exe", "-NoProfile", "-Command",
			"foreach ($c in @('" .. table.concat(names, "','") .. "')) { "
				.. "$p = Get-Command $c -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1; "
				.. "if ($p) { $c + [char]9 + $p.Source } }; exit 0",
		}
	else
		argv = { hc, "exec", "/bin/sh", "-c",
			[[for c do p=$(command -v "$c") && printf '%s\t%s\n' "$c" "$p"; done; exit 0]], "sh" }
		for _, c in names do
			table.insert(argv, c)
		end
	end
	run(argv, nil, function(ok, out, err)
		if not ok then
			log("agent CLI detection failed", err)
			s.clis_failed = true
			s.cx:render()
			return
		end
		local where: { [string]: string } = {}
		for line in string.gmatch(out, "[^\r\n]+") do
			local c, p = string.match(line, "^(%S+)\t(.+)$")
			if c and p then
				where[c] = trim(p)
			end
		end
		local found: { Found } = {}
		for _, a in AGENT_CLIS do
			for _, c in a.commands do
				if where[c] then
					table.insert(found, { cli = a, command = c, path = where[c] })
					break
				end
			end
		end
		s.clis = found
		s.cx:render()
	end)
end

-- Calls `cb` with `tern ls --json`'s output ("" when the `tern` CLI can't
-- tell).
local function load_tern_ls(s: State, cb: (out: string) -> ())
	local tern_exe = tern_bin()
	if not tern_exe then
		cb("")
		return
	end
	run({ tern_exe, "ls", "--json" }, nil, function(ok, out, err)
		if not ok then
			log("tern ls failed", err)
		end
		cb(if ok then out else "")
	end, s.target)
end

---------------------------------------------------------------------------
-- State changes

local function set_mode(s: State, mode: string)
	s.mode = mode
	s.query = ""
	s.sel = 1
	s.err = nil
end

-- Loads the Terminals (`hc ls` joined with terminal.list and `tern ls`, by
-- the Terminal list module) into `s.panes` and `s.attached`, then renders.
local function load_panes(s: State)
	local hc = split_command.hc_bin()
	if not hc then
		s.loading = false
		s.err = t("error.no_hc")
		return
	end
	s.loading = true
	s.err = nil
	local ls_out: string? = nil
	local list_out: string? = nil
	local tern_ls_out: string? = nil
	local failed: string? = nil
	local function done()
		if failed then
			s.loading = false
			s.err = failed
			s.cx:render()
			return
		end
		if not ls_out or not list_out or not tern_ls_out then
			return
		end
		s.loading = false
		local l = terminal_list.join({ ls = ls_out, list = list_out, tern_ls = tern_ls_out }, function(program)
			local k = PROGRAMS[program]
			return k ~= nil and k.agent
		end)
		if not l then
			s.err = t("error.hc_ls_unreadable")
		else
			s.panes = l.terminals
			s.attached = l.attached
		end
		s.cx:render()
	end
	run({ hc, "ls", "--json" }, nil, function(ok, out, err)
		if ok then
			ls_out = out
		else
			failed = failed or t("error.hc_ls_failed", { err = err })
		end
		done()
	end)
	-- terminal.list carries the labels and foreground programs hc ls leaves
	-- out; without it every terminal is outside a space, which only empties
	-- "New tab", and shows the program it started with.
	run({ hc, "connect", "--json" }, '{"jsonrpc":"2.0","id":1,"method":"terminal.list","params":{}}\n',
		function(ok, out, _err)
			list_out = if ok then out else ""
			done()
		end)
	load_tern_ls(s, function(out)
		tern_ls_out = out
		done()
	end)
end

local function load_dir(s: State, dir: string)
	local ok, names = pcall(tern.fs.list, dir)
	if not ok then
		s.cx:toast("error", t("error.cant_list", { path = short_path(dir) }), first_line(tostring(names)))
		return
	end
	local subdirs: { string } = {}
	for _, name in names :: { string } do
		if string.sub(name, 1, 1) ~= "." and is_dir(join(dir, name)) then
			table.insert(subdirs, name)
		end
	end
	table.sort(subdirs, function(a, b)
		return string.lower(a) < string.lower(b)
	end)
	s.dir = dir
	s.subdirs = subdirs
	s.drives = nil
	s.query = ""
	s.sel = 1
end

-- Windows: "C:\" and the like, where ".." leads to the drive list.
local function is_drive_root(dir: string): boolean
	return WINDOWS and string.match(dir, "^%a:[/\\]?$") ~= nil
end

-- One line per drive: root, type, ready, label. From .NET in a process, so a
-- slow or disconnected network drive can't use up the host half's 2 s budget.
local DRIVES_PS = "[System.IO.DriveInfo]::GetDrives() | ForEach-Object { "
	.. "$r = $_.IsReady; $l = if ($r) { $_.VolumeLabel } else { '' }; "
	.. "'{0}{4}{1}{4}{2}{4}{3}' -f $_.Name, $_.DriveType, $r, $l, [char]9 }"

-- Shows the drive list in place of the folder being browsed (Windows).
local function load_drives(s: State)
	local from = string.upper(string.match(s.dir, "^(%a):") or "")
	s.drives = {}
	s.query = ""
	s.sel = 1
	s.loading = true
	s.err = nil
	run({ "powershell", "-NoProfile", "-Command", DRIVES_PS }, nil, function(ok, out, err)
		if not s.drives or s.mode ~= "space" then
			return -- left the drive list meanwhile
		end
		s.loading = false
		if not ok then
			s.err = t("error.drives_failed", { err = err })
			s.cx:render()
			return
		end
		local list: { Drive } = {}
		for line in string.gmatch(out, "[^\r\n]+") do
			local root, kind, ready, label = string.match(line, "^(%a:\\)\t([^\t]*)\t([^\t]*)\t?(.*)$")
			if root then
				table.insert(list, { root = root, kind = kind :: string, ready = ready == "True", label = trim(label or "") })
				if string.upper(string.sub(root, 1, 1)) == from then
					s.sel = #list
				end
			end
		end
		s.drives = list
		s.cx:render()
	end)
end

-- What a typed path means: "~" expanded, and on Windows "D:" as "D:\".
local function typed_path(q: string): string
	if WINDOWS and string.match(q, "^%a:$") then
		return q .. "\\"
	end
	return expand_home(q)
end

---------------------------------------------------------------------------
-- Modes
--
-- Each mode of the block is one table in MODES, filled in by its section
-- below: its rows, what activating a row does, where Esc goes, its sheet's
-- extras, whether a row ends in a Split, and keys and actions of its own.
-- The shared key, selection and drawing code (the last two sections) looks
-- the mode up; the one mode it names is home, where Esc leads back to.

type Mode = {
	icon: string, -- the sheet's icon
	primary: string, -- message key of the primary button
	-- The last step of another mode: never a `mode=` launch arg, and Esc
	-- always steps back, so its button says Back.
	step: boolean?,
	-- Can lead to the last step, so a block that opens in it finds the Agent
	-- CLIs and fetches ids at once.
	launches: boolean?,
	enter: ((s: State) -> ())?, -- on entering the mode, and on Retry
	rows: (s: State) -> { Row },
	activate: (s: State, id: string) -> (),
	-- Esc inside the mode (a list it shows in place of its own, the step it
	-- came from); false leaves the mode the shared way: home, or close.
	back: ((s: State) -> boolean)?,
	-- Whether activating `sel` ends in a Split, which turns a glimpse's
	-- primary button into Open right / Open below. None: never.
	opens_pane: ((s: State, sel: Row) -> boolean)?,
	-- Adds to the sheet's props: title, tabs, buttons, the empty state.
	sheet: ((s: State, props: { [string]: any }, rows: { Row }) -> ())?,
	-- Keys of its own, tried before the shared ones; true when handled.
	key: ((s: State, key: Key) -> boolean)?,
	-- Sheet actions of its own, beyond close, activate, clear and retry.
	action: ((s: State, ev: UiEvent) -> ())?,
}

local MODES: { [string]: Mode } = {}

local function mode_of(s: State): Mode
	return MODES[s.mode] or MODES.home
end

local function enter_mode(s: State, mode: string)
	set_mode(s, mode)
	local m = MODES[mode]
	if m and m.enter then
		m.enter(s)
	end
end

-- A host known to have no Agent CLI skips the last step.
local function skips_launch(s: State): boolean
	return s.clis ~= nil and #s.clis == 0
end

---------------------------------------------------------------------------
-- Opening a terminal in a split
--
-- split_plan decides what Enter does (see its header for why a glimpse never
-- waits); this section carries the plan out.

-- Fetches fresh random hex for the next new space / tab into `s.ids`.
local function refresh_ids(s: State)
	random_hex(function(hex)
		s.ids = hex
	end)
end

-- Focuses block `block` through the `tern` CLI.
local function focus(tern_exe: string, block: string)
	run({ tern_exe, "focus", block }, nil, function(ok, _out, err)
		if not ok then
			log("focus failed", err)
		end
	end, block)
end

-- Carries out the plan for `intent`, the block's last act unless it toasts.
-- `fresh`: the `tern ls` a `refresh` plan asked for, as attached blocks.
-- `s.ids` stay until the block closes: a Split that fails to open never ran
-- `hc run`.
local function act(s: State, intent: SplitPlan.Intent, fresh: { [string]: number }?)
	local tern_exe = tern_bin()
	local p = split_plan.plan(intent, {
		hc = split_command.hc_bin(),
		tern = tern_exe,
		ids = s.ids,
		beside = if s.beside then tonumber(s.beside) else nil,
		side = if s.side == "down" then "down" else "right",
		win = s.win,
		target = s.target,
		attached = fresh or s.attached,
		fresh = fresh ~= nil,
	})
	if p.kind == "toast" then
		s.cx:toast("error", t(p.message), if p.hint then t(p.hint) else nil)
		if not s.ids then
			refresh_ids(s)
		end
	elseif p.kind == "refresh" then
		s.busy = true
		load_tern_ls(s, function(out)
			s.busy = false
			act(s, intent, terminal_list.attached(out, s.panes))
		end)
	elseif p.kind == "focus" then
		-- Close this block first, so its closing doesn't take the focus back;
		-- the process outlives the block.
		log("already open in", p.block)
		s.cx:exit(0)
		focus(tern_exe :: string, p.block)
	elseif p.kind == "link" then
		log("open by link", p.url)
		s.cx:open(p.url)
		s.cx:exit(0)
	elseif p.kind == "split" then
		log("split", intent.kind, s.target)
		s.busy = true
		run(p.argv, nil, function(ok, out, err)
			s.busy = false
			if not ok then
				log("tern split failed", err)
				s.cx:toast("error", t("error.split_failed"), err)
				s.cx:render()
				return
			end
			local okj, doc = pcall(tern.json.decode, out)
			local block = if okj and type(doc) == "table" and type(doc.block) == "number" then tostring(doc.block) else nil
			-- Close this block first, so its closing doesn't move the focus.
			s.cx:exit(0)
			if block then
				focus(tern_exe :: string, block)
			end
		end, s.target)
	end
end

-- A folder for a new space, or a space to add a tab to, has been chosen: on
-- to the last step, which picks a plain terminal or an Agent CLI. A host
-- known to have no Agent CLI skips it and starts the shell at once.
local function choose_launch(s: State, dir: string, space: string?, name: string?)
	if skips_launch(s) then
		act(s, { kind = "start", dir = dir, space = space })
		return
	end
	s.launch = { dir = dir, space = space, name = name, from = s.mode }
	set_mode(s, "launch")
end

---------------------------------------------------------------------------
-- Mode home: pick one of the three below

-- Labels are message keys: home.<id> and home.<id>_detail. Each id names
-- the mode its row enters.
local HOME_ROWS = {
	{ id = "pick", icon = "terminal" },
	{ id = "space", icon = "folder" },
	{ id = "tab", icon = "list" },
}

local function home_rows(s: State): { Row }
	local out: { Row } = {}
	for _, r in HOME_ROWS do
		local label, detail = t("home." .. r.id), t("home." .. r.id .. "_detail")
		if matches(s.query, label, detail) then
			table.insert(out, {
				id = r.id,
				item = { id = r.id, label = label, detail = detail, icon = r.icon, hits = hits(label, s.query) },
			})
		end
	end
	return out
end

MODES.home = {
	icon = "terminal",
	primary = "action.choose",
	launches = true,
	rows = home_rows,
	activate = function(s: State, id: string)
		enter_mode(s, id)
	end,
}

---------------------------------------------------------------------------
-- Mode pick: herdr-core terminals, All / Agents / Terminals, opened in a split

local VIEWS = { "all", "agents", "terminals" }

local function set_view(s: State, view: string)
	s.view = view
	s.sel = 1
end

local function cycle_view(s: State, step: number)
	local i = table.find(VIEWS, s.view) or 1
	set_view(s, VIEWS[(i - 1 + step) % #VIEWS + 1])
end

local function in_view(s: State, p: Pane): boolean
	return s.view == "all" or (s.view == "agents") == p.agent
end

local function count_panes(s: State, agents: boolean?): number
	local n = 0
	for _, p in s.panes do
		if agents == nil or p.agent == agents then
			n += 1
		end
	end
	return n
end

local function find_pane(s: State, address: string): Pane?
	for _, p in s.panes do
		if p.address == address then
			return p
		end
	end
	return nil
end

local function pane_item(s: State, p: Pane, label: string, show_cwd: boolean): { [string]: any }
	local bits = { if p.program ~= "" then p.program else t("pane.terminal") }
	if show_cwd and p.cwd ~= "" then
		table.insert(bits, short_path(p.cwd))
	end
	local st = p.status and STATUS[p.status]
	local item: { [string]: any } = {
		id = p.address,
		label = label,
		detail = table.concat(bits, "  ·  "),
		badges = if st then { { text = t(st.text), tone = st.tone } } else nil,
		hits = hits(label, s.query),
	}
	-- A mark draws the program's initials if Tern lacks the icon.
	local k = PROGRAMS[p.program]
	if k and k.icon then
		item.mark = { text = p.program, icon = k.icon }
	else
		item.icon = if p.agent then "sparkle" else "terminal"
	end
	return item
end

local function tab_order(a: Pane, b: Pane): boolean
	local na, nb = tonumber(a.tab), tonumber(b.tab)
	if na and nb and na ~= nb then
		return na < nb
	end
	if a.tab ~= b.tab then
		return a.tab < b.tab
	end
	return a.index < b.index
end

-- The panes in view, as a tree: a space with more than one pane is a row
-- of its own with its panes under it; a space with one pane is a single row.
-- Spaces keep the order their first pane has in `hc ls`.
local function pane_rows(s: State): { Row }
	local groups: { { key: string, name: string, panes: { Pane } } } = {}
	local by_key: { [string]: { key: string, name: string, panes: { Pane } } } = {}
	for _, p in s.panes do
		if in_view(s, p) and matches(s.query, p.where, p.program, p.cwd) then
			local key = p.space_id or ("name:" .. p.space)
			local g = by_key[key]
			if not g then
				g = { key = key, name = p.space, panes = {} }
				by_key[key] = g
				table.insert(groups, g)
			end
			table.insert(g.panes, p)
		end
	end
	local out: { Row } = {}
	for _, g in groups do
		if #g.panes == 1 then
			local p = g.panes[1]
			local item = pane_item(s, p, p.where, true)
			item.depth = 0
			table.insert(out, { id = p.address, item = item })
		else
			table.sort(g.panes, tab_order)
			local id = "g:" .. g.key
			-- A search keeps every matching group open.
			local open = s.query ~= "" or not s.collapsed[g.key]
			local cwd = g.panes[1].cwd
			local same_cwd = true
			for _, p in g.panes do
				if p.cwd ~= cwd then
					same_cwd = false
				end
			end
			local bits = { t("pane.count", { count = #g.panes }) }
			if same_cwd and cwd ~= "" then
				table.insert(bits, short_path(cwd))
			end
			table.insert(out, {
				id = id,
				item = {
					id = id,
					label = g.name,
					detail = table.concat(bits, "  ·  "),
					icon = "folder",
					depth = 0,
					open = open,
					hits = hits(g.name, s.query),
				},
			})
			if open then
				for _, p in g.panes do
					local item = pane_item(s, p, t("pane.tab", { tab = p.tab }), not same_cwd)
					item.depth = 1
					table.insert(out, { id = p.address, item = item })
				end
			end
		end
	end
	return out
end

-- Folds or unfolds a space group row; false for any other row.
local function toggle_group(s: State, id: string, open: boolean?): boolean
	if string.sub(id, 1, 2) ~= "g:" then
		return false
	end
	local key = string.sub(id, 3)
	if open == nil then
		s.collapsed[key] = not s.collapsed[key] or nil
	else
		s.collapsed[key] = (not open) or nil
	end
	return true
end

MODES.pick = {
	icon = "terminal",
	primary = "action.open",
	enter = load_panes,
	rows = pane_rows,
	activate = function(s: State, id: string)
		if toggle_group(s, id) then
			return
		end
		local p = find_pane(s, id)
		if p then
			act(s, { kind = "attach", address = p.address, cwd = p.cwd })
		end
	end,
	-- A pane, not a space group.
	opens_pane = function(_s: State, sel: Row): boolean
		return sel.item.open == nil
	end,
	sheet = function(s: State, props: { [string]: any }, _rows: { Row })
		local current: { string } = {}
		for _, p in s.panes do
			if s.attached[p.address] then
				table.insert(current, p.address)
			end
		end
		props.current = current
		props.tabs = {
			{ id = "all", label = t("view.all"), count = count_panes(s, nil) },
			{ id = "agents", label = t("view.agents"), count = count_panes(s, true) },
			{ id = "terminals", label = t("view.terminals"), count = count_panes(s, false) },
		}
		props.tab = s.view
		props.layout = "tree"
		if not s.loading and not s.err and #s.panes == 0 then
			props.empty = t("pane.none")
		end
	end,
	-- ←/→ and Tab / Shift+Tab switch the view.
	key = function(s: State, key: Key): boolean
		local name = key.name
		if name == "right" or name == "left" or name == "tab" then
			cycle_view(s, if name == "left" or (name == "tab" and key.shift) then -1 else 1)
			return true
		end
		return false
	end,
	action = function(s: State, ev: UiEvent)
		if ev.act == "tab" and type(ev.value) == "string" then
			set_view(s, ev.value)
		end
	end,
}

---------------------------------------------------------------------------
-- Mode space: a folder browser; starts a shell there as a new herdr space

local function looks_like_path(q: string): boolean
	return string.match(q, "^[/~]") ~= nil or string.match(q, "^%a:[/\\]") ~= nil
		or (WINDOWS and string.match(q, "^%a:$") ~= nil)
end

local function space_rows(s: State): { Row }
	local out: { Row } = {}
	local q = trim(s.query)
	if s.drives and not looks_like_path(q) then
		for _, d in s.drives do
			if matches(q, d.root, d.label) then
				local bits = { d.kind }
				if d.label ~= "" then
					table.insert(bits, 1, d.label)
				end
				table.insert(out, {
					id = "v:" .. d.root,
					item = {
						id = "v:" .. d.root,
						label = d.root,
						detail = if d.ready then table.concat(bits, "  ·  ") else d.kind .. "  ·  " .. t("space.drive_not_ready"),
						icon = "folder",
						hits = hits(d.root, q),
						disabled = if d.ready then nil else t("space.drive_not_ready_reason"),
					},
				})
			end
		end
		return out
	end
	if looks_like_path(q) then
		local path = typed_path(q)
		local ok = is_dir(path)
		table.insert(out, {
			id = "@go",
			item = {
				id = "@go",
				label = t("space.go", { path = q }),
				detail = if ok then "" else t("space.not_folder"),
				icon = "folder",
				disabled = if ok then nil else t("space.not_folder_reason"),
			},
		})
		return out
	end
	if q == "" then
		table.insert(out, {
			id = "@use",
			item = { id = "@use", label = t("space.use", { path = short_path(s.dir) }), detail = t("space.use_detail"), icon = "terminal" },
		})
		local up = parent(s.dir)
		if up then
			table.insert(out, { id = "@up", item = { id = "@up", label = "..", detail = short_path(up), icon = "folder" } })
		elseif is_drive_root(s.dir) then
			table.insert(out, { id = "@drives", item = { id = "@drives", label = "..", detail = t("space.drives"), icon = "folder" } })
		end
	end
	for _, name in s.subdirs do
		if matches(q, name) then
			table.insert(out, {
				id = "d:" .. name,
				item = { id = "d:" .. name, label = name .. "/", icon = "folder", hits = hits(name, q) },
			})
		end
	end
	return out
end

-- One level up: from the drive list back to the folder, from a folder to
-- its parent, from a drive root (Windows) to the drive list.
local function go_up(s: State)
	local up = parent(s.dir)
	if s.drives then
		load_dir(s, s.dir)
	elseif up then
		load_dir(s, up)
	elseif is_drive_root(s.dir) then
		load_drives(s)
	end
end

-- Create here (⌘↵, the button): a new space in the folder shown, not from
-- the drive list.
local function create_here(s: State)
	if not s.drives then
		choose_launch(s, s.dir, nil, nil)
	end
end

MODES.space = {
	icon = "folder",
	primary = "action.choose",
	launches = true,
	enter = function(s: State)
		load_dir(s, s.dir)
	end,
	rows = space_rows,
	activate = function(s: State, id: string)
		if id == "@use" then
			choose_launch(s, s.dir, nil, nil)
		elseif id == "@up" or id == "@drives" then -- the ".." row
			go_up(s)
		elseif id == "@go" then
			local path = typed_path(trim(s.query))
			if is_dir(path) then
				load_dir(s, path)
			end
		elseif string.sub(id, 1, 2) == "v:" then
			load_dir(s, string.sub(id, 3))
		elseif string.sub(id, 1, 2) == "d:" then
			load_dir(s, join(s.dir, string.sub(id, 3)))
		end
	end,
	-- The drive list steps back to the folder it came from.
	back = function(s: State): boolean
		if s.drives then
			load_dir(s, s.dir)
			return true
		end
		return false
	end,
	-- Use this folder, when the last step is skipped.
	opens_pane = function(s: State, sel: Row): boolean
		return skips_launch(s) and sel.id == "@use"
	end,
	sheet = function(s: State, props: { [string]: any }, _rows: { Row })
		props.title = t("sheet.space_title")
		props.subtitle = if s.drives then t("space.drives") else short_path(s.dir)
		-- Before the primary button, the last.
		local before_primary = #props.actions
		table.insert(props.actions, before_primary,
			{ id = "create", label = t("action.create_here"), keys = { "cmd", "enter" }, disabled = (s.drives ~= nil) or nil })
	end,
	-- Backspace in an empty query goes up a folder; ⌘↵ / Ctrl+↵ uses this one.
	key = function(s: State, key: Key): boolean
		local name = key.name
		if name == "backspace" and s.query == "" then
			go_up(s)
			return true
		elseif name == "enter" and (key.meta or key.ctrl) then
			s.side = if key.shift then "down" else "right"
			create_here(s)
			return true
		end
		return false
	end,
	action = function(s: State, ev: UiEvent)
		if ev.act == "create" then
			s.side = "right"
			create_here(s)
		end
	end,
}

---------------------------------------------------------------------------
-- Mode tab: the herdr spaces with a live terminal; adds a tab to one

-- Spaces in the order their first terminal appears in `hc ls`.
local function spaces_of(panes: { Pane }): { Space }
	local ordered = table.clone(panes)
	table.sort(ordered, function(a, b)
		return a.index < b.index
	end)
	local out: { Space } = {}
	local by_id: { [string]: Space } = {}
	local seen: { [string]: { [string]: boolean } } = {}
	for _, p in ordered do
		local id = p.space_id
		if id then
			local sp = by_id[id]
			if not sp then
				sp = { id = id, name = p.space, cwd = p.cwd, tabs = 0 }
				by_id[id] = sp
				seen[id] = {}
				table.insert(out, sp)
			end
			if sp.cwd == "" then
				sp.cwd = p.cwd
			end
			if not seen[id][p.tab] then
				seen[id][p.tab] = true
				sp.tabs += 1
			end
		end
	end
	return out
end

local function tab_rows(s: State): { Row }
	local out: { Row } = {}
	for _, sp in spaces_of(s.panes) do
		if matches(s.query, sp.name, sp.cwd) then
			local bits = { t("space.tabs", { count = sp.tabs }) }
			if sp.cwd ~= "" then
				table.insert(bits, short_path(sp.cwd))
			end
			table.insert(out, {
				id = sp.id,
				item = {
					id = sp.id,
					label = sp.name,
					detail = table.concat(bits, "  ·  "),
					icon = "folder",
					hits = hits(sp.name, s.query),
				},
			})
		end
	end
	return out
end

MODES.tab = {
	icon = "folder",
	primary = "action.add_tab",
	launches = true,
	enter = load_panes,
	rows = tab_rows,
	activate = function(s: State, id: string)
		for _, sp in spaces_of(s.panes) do
			if sp.id == id then
				choose_launch(s, if sp.cwd ~= "" then sp.cwd else s.dir, sp.id, sp.name)
			end
		end
	end,
	-- Any space, when the last step is skipped.
	opens_pane = function(s: State, _sel: Row): boolean
		return skips_launch(s)
	end,
	-- Terminals, but none in a space.
	sheet = function(s: State, props: { [string]: any }, rows: { Row })
		if not s.loading and not s.err and #s.panes > 0 and #rows == 0 and s.query == "" then
			props.empty = t("space.none")
		end
	end,
}

---------------------------------------------------------------------------
-- Mode launch: the last step of New space / New tab, a plain shell or an
-- Agent CLI found on this host. Its state is `s.launch`, set by
-- choose_launch: where the new terminal starts, and the mode it came from.

-- The plain terminal, then the Agent CLIs found, then while detection runs
-- or after it failed, a disabled row saying so.
local function launch_rows(s: State): { Row }
	local out: { Row } = {}
	local shell = t("launch.terminal")
	if matches(s.query, shell) then
		table.insert(out, {
			id = "@shell",
			item = { id = "@shell", label = shell, detail = t("launch.terminal_detail"), icon = "terminal", hits = hits(shell, s.query) },
		})
	end
	for _, f in s.clis or {} do
		if matches(s.query, f.cli.name, f.command) then
			local id = "cli:" .. f.command
			local item: { [string]: any } = {
				id = id,
				label = f.cli.name,
				detail = f.command .. "  ·  " .. short_path(f.path),
				hits = hits(f.cli.name, s.query),
			}
			-- As a pane's row: the logo when Tern has one, else the sparkle.
			if f.cli.icon then
				item.mark = { text = f.command, icon = f.cli.icon }
			else
				item.icon = "sparkle"
			end
			table.insert(out, { id = id, item = item })
		end
	end
	if s.query == "" and (s.clis_failed or s.clis == nil) then
		local key = if s.clis_failed then "launch.failed" else "launch.detecting"
		table.insert(out, {
			id = "@status",
			item = { id = "@status", label = t(key), icon = "sparkle", disabled = t(key .. "_reason") },
		})
	end
	return out
end

local function starts(id: string): boolean
	return id == "@shell" or string.sub(id, 1, 4) == "cli:"
end

MODES.launch = {
	icon = "sparkle",
	primary = "action.open",
	step = true,
	rows = launch_rows,
	activate = function(s: State, id: string)
		local l = s.launch
		if l and starts(id) then
			local command = if id == "@shell" then nil else string.sub(id, 5)
			act(s, { kind = "start", dir = l.dir, space = l.space, command = command })
		end
	end,
	-- Back to the folder, or the space list, as it was.
	back = function(s: State): boolean
		if s.launch then
			set_mode(s, s.launch.from)
			return true
		end
		return false
	end,
	opens_pane = function(_s: State, sel: Row): boolean
		return starts(sel.id)
	end,
	sheet = function(s: State, props: { [string]: any }, _rows: { Row })
		local l = s.launch
		if l then
			props.title = t("sheet.launch_title_" .. (if l.from == "tab" then "tab" else "space"))
			props.subtitle = if l.name then l.name .. "  ·  " .. short_path(l.dir) else short_path(l.dir)
		end
	end,
}

---------------------------------------------------------------------------
-- Actions, for any mode

-- Esc and the sheet's Close/Back: inside the mode first, then back to home
-- when the block opened there, else close.
local function back(s: State)
	local m = mode_of(s)
	if m.back and m.back(s) then
		return
	end
	if s.mode ~= "home" and s.entry == "home" then
		set_mode(s, "home")
	else
		s.cx:exit(0)
	end
end

local function activate(s: State, id: string?)
	if not id or s.busy then
		return
	end
	mode_of(s).activate(s, id)
end

local function selected_id(s: State): string?
	local rows = mode_of(s).rows(s)
	local r = rows[s.sel]
	return if r then r.id else nil
end

---------------------------------------------------------------------------
-- View

-- Below this many rows the palette-sized sheet ("md": 72px down from the
-- top, chrome around a short list) leaves room for a row or two, so the
-- sheet fills the block instead ("screen").
local SMALL_ROWS = 28

-- The sheet: the mode's rows, Close/Back and the primary button, then what
-- the mode adds. Text is message keys (sheet.<mode>_placeholder,
-- sheet.<mode>_noun, the mode's `primary`), looked up when drawn.
local function sheet(s: State): Node
	local m = mode_of(s)
	local mode = s.mode
	local rows = m.rows(s)
	if s.sel > #rows then
		s.sel = math.max(1, #rows)
	end
	local items: { any } = {}
	local order: { any } = {}
	for _, r in rows do
		table.insert(items, r.item)
		table.insert(order, r.id)
	end

	local sel = rows[s.sel]
	local primary = t(m.primary)
	-- A tree row that folds (pick's space groups).
	if sel and sel.item.open ~= nil then
		primary = t(if sel.item.open then "action.fold" else "action.unfold")
	end
	local steps_back = m.step or (mode ~= "home" and s.entry == "home")
	local props: { [string]: any } = {
		key = "sheet-" .. mode,
		size = if s.cx.rows < SMALL_ROWS then "screen" else "md",
		-- "screen" defaults to a preview pane; there is nothing to preview.
		preview = "none",
		icon = m.icon,
		placeholder = t("sheet." .. mode .. "_placeholder"),
		noun = t("sheet." .. mode .. "_noun"),
		query = s.query,
		state = if s.err then "error" elseif s.loading then "loading" else "ready",
		message = s.err,
		items = items,
		order = order,
		selected = if sel then sel.id else nil,
		current = {},
		actions = {
			{ id = "close", label = t(if steps_back then "action.back" else "action.close"), keys = { "esc" } },
			{ id = "activate", label = primary, keys = { "enter" }, primary = true, disabled = (sel == nil or sel.item.disabled ~= nil) or nil },
		},
	}
	if s.err then
		table.insert(props.actions, 2, { id = "retry", label = t("action.retry") })
	end
	if m.sheet then
		m.sheet(s, props, rows)
	end
	-- In a glimpse, the row that opens a pane offers both sides: Enter for
	-- the right, Shift+Enter below (the last two, in place of the primary).
	-- The sheet draws no keys on its buttons, so the labels carry them.
	if s.beside and sel and m.opens_pane and m.opens_pane(s, sel) then
		local acts = props.actions
		acts[#acts] = { id = "activate_down", label = t("action.open_below") .. "  ⇧↵", keys = { "shift", "enter" } }
		table.insert(acts, { id = "activate", label = t("action.open_right") .. "  ↵", keys = { "enter" }, primary = true })
	end
	return tern.ui.node("picker", props)
end

---------------------------------------------------------------------------
-- The block

tern.block.define("herdr", {
	font = "sans",

	init = function(cx: BlockCx, args: { string }, _saved: any): State
		local s: State = {
			mode = "home",
			entry = "home",
			query = "",
			sel = 1,
			view = "all",
			loading = false,
			err = nil,
			panes = {},
			dir = cx.cwd or HOME,
			subdirs = {},
			target = tostring(cx.pane),
			side = "right",
			attached = {},
			collapsed = {},
			clis_failed = false,
			busy = false,
			cx = cx,
		}
		local mode = "home"
		for _, a in args do
			local k, v = string.match(a, "^(%w+)=(.*)$")
			if k == "mode" and v and MODES[v] and not MODES[v].step then
				mode = v
			elseif k == "target" and v and string.match(v, "^%d+$") then
				s.target = v
			elseif k == "beside" and v and string.match(v, "^%d+$") then
				s.beside = v
			elseif k == "side" and (v == "right" or v == "down") then
				s.side = v
			elseif k == "win" and v and string.match(v, "^%x+$") then
				s.win = v
			end
		end
		if s.dir == "" or not is_dir(s.dir) then
			s.dir = if HOME ~= "" then HOME else "/"
		end
		s.entry = mode
		enter_mode(s, mode)
		-- Early, so the last step of New space / New tab is ready by then.
		if MODES[mode].launches then
			detect_clis(s)
			refresh_ids(s)
		end
		return s
	end,

	title = function(_s: State): string?
		return "Herdr"
	end,

	view = function(s: State, _cx: BlockCx): BlockView
		return {
			main = tern.ui.col({}),
			layer = tern.ui.col({ sheet(s) }),
		}
	end,

	key = function(s: State, key: Key, _cx: BlockCx): boolean?
		local m = mode_of(s)
		if m.key and m.key(s, key) then
			return true
		end
		local name = key.name
		if name == "escape" then
			back(s)
		elseif name == "up" or name == "down" then
			-- Wraps around at either end.
			local n = #m.rows(s)
			if n > 0 then
				s.sel = (s.sel - 1 + (if name == "up" then -1 else 1)) % n + 1
			end
		elseif name == "pageup" or name == "home" then
			s.sel = 1
		elseif name == "pagedown" or name == "end" then
			s.sel = math.max(#m.rows(s), 1)
		elseif name == "backspace" then
			if s.query == "" then
				return false
			end
			s.query = string.sub(s.query, 1, (utf8.offset(s.query, -1) or 1) - 1)
			s.sel = 1
		elseif name == "enter" then
			-- The new pane's side, for a glimpse: Shift for below.
			s.side = if key.shift then "down" else "right"
			activate(s, selected_id(s))
		elseif key.text and key.text ~= "" and not key.ctrl and not key.meta then
			s.query ..= key.text
			s.sel = 1
		else
			return false
		end
		return true
	end,

	event = function(s: State, ev: UiEvent, _cx: BlockCx)
		if ev.ev == "select" and type(ev.item) == "string" then
			for i, r in mode_of(s).rows(s) do
				if r.id == ev.item then
					s.sel = i
				end
			end
		elseif ev.ev == "activate" and type(ev.item) == "string" then
			s.side = "right"
			activate(s, ev.item)
		elseif ev.ev == "action" then
			local act = ev.act
			if act == "close" then
				back(s)
			elseif act == "activate" or act == "activate_down" then
				s.side = if act == "activate_down" then "down" else "right"
				activate(s, selected_id(s))
			elseif act == "clear" then
				s.query = ""
				s.sel = 1
			elseif act == "retry" then
				enter_mode(s, s.mode)
			else
				local m = mode_of(s)
				if m.action then
					m.action(s, ev)
				end
			end
		end
		s.cx:render()
	end,
})
