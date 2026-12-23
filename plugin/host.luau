--!strict
-- Herdr Picker, host half: one block, `herdr-picker.herdr`, drawn with Tern's
-- picker sheet. It runs in the session daemon of the host its panes belong
-- to, so `hc` and the folders it browses are that host's (a remote host's
-- panes, a phone's view of the Mac).
--
-- Modes, chosen by the launch arg `mode=<…>` (none: home), each a table from
-- its module mode_<name>.luau (see mode.luau and the Modes section):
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

-- What the modes share: the block's state, a Mode's table, small helpers.
local Mode = require("./mode")
local mode = Mode(tern)
local trim, set_mode, skips_launch = mode.trim, mode.set_mode, mode.skips_launch
-- Folder paths for this host's os and home folder.
local paths = require("./paths")(tern)
local WINDOWS, HOME = paths.windows, paths.home
local short_path, join, is_dir = paths.short_path, paths.join, paths.is_dir

-- The command a Split runs, and reading it back from `tern ls`.
local split_command = require("./split_command")(tern)
-- What Enter does: a link, `tern split`, focus or a toast.
local SplitPlan = require("./split_plan")
local split_plan = SplitPlan(tern)
-- `hc ls`, terminal.list and `tern ls` joined into the Terminals listed.
local TerminalList = require("./terminal_list")
local terminal_list = TerminalList(tern)
-- The programs known (Agent or tool, and their icons) and the Agent CLI lookup.
local programs = require("./programs")(tern)
-- The plugin's own updates: when to look, what is newer, how to install it.
local Update = require("./update")
local update = Update(tern)

local t = mode.t

type State = Mode.State
type Row = Mode.Row

---------------------------------------------------------------------------
-- Small helpers

local function log(...: any)
	tern.log.warn("herdr-picker:", ...)
end

local function first_line(s: string): string
	return string.match(s, "[^\r\n]+") or s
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

---------------------------------------------------------------------------
-- Processes

-- Runs argv; `cb(ok, stdout, err)` gets the first line of stderr (or stdout)
-- as `err` on a failure, a spawn failure included.
-- `pane`, when given, is passed as TERN_PANE so the `tern` CLI works on the
-- window showing that pane.
local function run(argv: { string }, stdin: string?, cb: (ok: boolean, out: string, err: string) -> (), pane: string?)
	-- No NO_COLOR here. This same call can auto-start herdr's core, and the
	-- core keeps its own environment for every terminal it spawns: NO_COLOR
	-- would outlive the call and strip color from Codex, Claude Code, agy and
	-- every other agent that honours it. The JSON and CLI output parsed below
	-- carries no escapes anyway.
	local env: { [string]: string }? = nil
	if pane then
		env = { TERN_PANE = pane }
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
-- `s.clis_failed`), then renders. The lookup and reading its output are
-- programs.luau's.
local function detect_clis(s: State)
	local hc = split_command.hc_bin()
	if not hc then
		s.clis_failed = true
		return
	end
	run(programs.lookup_argv(hc, WINDOWS), nil, function(ok, out, err)
		if not ok then
			log("agent CLI detection failed", err)
			s.clis_failed = true
			s.cx:render()
			return
		end
		s.clis = programs.parse_lookup(out)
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
		local l = terminal_list.join({ ls = ls_out, list = list_out, tern_ls = tern_ls_out }, programs.is_agent)
		if not l then
			s.err = t("error.hc_ls_unreadable")
		else
			s.panes = l.terminals
			s.attached = l.attached
			s.blocks = l.blocks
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
		local list: { Mode.Drive } = {}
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

-- Brings block `block` to the front through the `tern` CLI: `focus`, or
-- `unpark` for a parked one.
local function show(tern_exe: string, how: "focus" | "unpark", block: string)
	run({ tern_exe, how, block }, nil, function(ok, _out, err)
		if not ok then
			log(how .. " failed", err)
		end
	end, block)
end

-- The block `tern split --json` or `tern new tab --json` says it made.
local function created_block(out: string): string?
	local ok, doc = pcall(tern.json.decode, out)
	return if ok and type(doc) == "table" and type(doc.block) == "number" then tostring(doc.block) else nil
end

-- Carries out the plan for `intent`, the block's last act unless it toasts.
-- `fresh`: the `tern ls` a `refresh` plan asked for, as attached blocks.
-- `s.ids` stay until the block closes: a Split that fails to open never ran
-- `hc run`.
local function act(s: State, intent: SplitPlan.Intent, fresh: { [string]: TerminalList.Attached }?)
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
		blocks = s.blocks,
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
	elseif p.kind == "focus" or p.kind == "unpark" then
		-- Close this block first, so its closing doesn't take the focus back;
		-- the process outlives the block.
		log("already open in", p.block)
		s.cx:exit(0)
		show(tern_exe :: string, p.kind, p.block)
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
			local block = created_block(out)
			-- Close this block first, so its closing doesn't move the focus.
			s.cx:exit(0)
			if block then
				show(tern_exe :: string, "focus", block)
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
-- Updating the plugin
--
-- update.luau decides; this reads the manifest and kv, asks GitHub, and opens
-- the tab that installs the Release.

local UPDATE_KEY = "update"

local function installed_version(): string?
	local ok, text = pcall(tern.fs.read, join(tern.plugin.dir, "plugin.toml"))
	return if ok then update.version(text) else nil
end

local function seen_release(): Update.Seen?
	local ok, stored = pcall(tern.kv.get, UPDATE_KEY)
	return if ok then update.seen(stored) else nil
end

-- Puts a newer Release into `s.update`: the one seen last at once, then, once
-- a day, what GitHub says now. A failed look says nothing and is tried again
-- the next time a block opens.
local function check_update(s: State)
	local current = installed_version()
	if not current or not update.enabled(tern.plugin.dir) then
		return
	end
	local function offer(latest: string)
		s.update = if update.newer(latest, current) then latest else nil
	end
	local seen = seen_release()
	if seen then
		offer(seen.latest)
	end
	if not update.due(seen, os.time()) then
		return
	end
	tern.fetch(update.latest_url, { timeout_ms = TIMEOUT_MS }, function(r: FetchResult)
		local latest = if r.status == 200 then update.parse_latest(r.body) else nil
		if not latest then
			log("update check failed", r.error or r.status)
			return
		end
		-- Not kept (a kv file that can't be written): the next open looks again.
		pcall(tern.kv.set, UPDATE_KEY, { at = os.time(), latest = latest })
		offer(latest)
		s.cx:render()
	end)
end

-- Installs `s.update` in a tab of its own, or opens its page where Tern can't
-- replace a running plugin. Installing reloads the plugin, so the block closes.
local function install_update(s: State)
	local version = s.update
	if not version then
		return
	end
	if not update.in_place() then
		s.cx:open(update.page(version))
		s.cx:exit(0)
		return
	end
	local tern_exe = tern_bin()
	if not tern_exe then
		s.cx:toast("error", t("error.no_tern"))
		return
	end
	s.busy = true
	run(update.argv(tern_exe, version, {
		doing = t("update.doing", { version = version }),
		done = t("update.done"),
		failed = t("update.failed"),
	}), nil, function(ok, out, err)
		s.busy = false
		if ok then
			-- Close this block first, so its closing doesn't move the focus.
			-- `tern new tab` opens the tab behind the one shown.
			local block = created_block(out)
			s.cx:exit(0)
			if block then
				show(tern_exe, "focus", block)
			end
		else
			log("tern new tab failed", err)
			s.cx:toast("error", t("error.update_failed"), err)
			s.cx:render()
		end
	end, s.target)
end

---------------------------------------------------------------------------
-- Modes
--
-- Each mode is one table, from its module mode_<name>.luau (see mode.luau):
-- its rows, what activating a row does, where Esc goes, its sheet's extras,
-- whether a row ends in a Split, and keys and actions of its own. The modes
-- decide; this file carries out what they ask through `host`.

local MODES: { [string]: Mode.Mode } = {}

local function mode_of(s: State): Mode.Mode
	return MODES[s.mode] or MODES.home
end

local function enter_mode(s: State, m: string)
	set_mode(s, m)
	local entered = MODES[m]
	if entered and entered.enter then
		entered.enter(s)
	end
end

local host: Mode.Host = {
	enter_mode = enter_mode,
	load_panes = load_panes,
	load_dir = load_dir,
	load_drives = load_drives,
	choose_launch = choose_launch,
	act = act,
	update = install_update,
	icon_of = programs.icon_of,
}

MODES.home = require("./mode_home")(tern, host)
MODES.pick = require("./mode_pick")(tern, host)
MODES.space = require("./mode_space")(tern, host)
MODES.tab = require("./mode_tab")(tern, host)
MODES.launch = require("./mode_launch")(tern, host)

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
			blocks = {},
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
		if mode == "home" then
			check_update(s)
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
