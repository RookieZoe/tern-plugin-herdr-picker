--!strict
-- The modes of the Herdr block, each built with the tern stub and a fake
-- Host that records what the mode asks for: their rows, what activating a
-- row asks, where Esc goes, which rows end in a Split, and their own keys
-- and buttons. host.luau carries the asks out; these check the deciding.
local t = require("./lib/test")
local stub = require("./lib/tern_stub")
local Mode = require("../plugin/mode")

type State = Mode.State

-- A fake Host: each call lands in `calls` as { name, args... }.
local function fake(): (Mode.Host, { { any } })
	local calls: { { any } } = {}
	local function rec(name: string): (...any) -> ()
		return function(_s: any, ...: any)
			table.insert(calls, { name, ... })
		end
	end
	local host: Mode.Host = {
		enter_mode = rec("enter_mode"),
		load_panes = rec("load_panes"),
		load_dir = rec("load_dir"),
		load_drives = rec("load_drives"),
		choose_launch = rec("choose_launch"),
		act = rec("act"),
		update = rec("update"),
		icon_of = function(program: string): string?
			return if program == "claude" then "provider-anthropic" else nil
		end,
	}
	return host, calls
end

local function state(over: { [string]: any }?): State
	local s: { [string]: any } = {
		mode = "home",
		entry = "home",
		query = "",
		sel = 1,
		view = "all",
		loading = false,
		panes = {},
		dir = "/Users/me/code",
		subdirs = {},
		target = "4",
		side = "right",
		attached = {},
		collapsed = {},
		clis_failed = false,
		busy = false,
	}
	for k, v in over or {} do
		s[k] = v
	end
	return s :: any
end

local function pane(address: string, over: { [string]: any }?): Mode.Pane
	local p: { [string]: any } = {
		address = address,
		named = true,
		space = "web",
		tab = "1",
		where = "web / 1",
		program = "zsh",
		agent = false,
		cwd = "/Users/me/code/web",
		index = 1,
	}
	for k, v in over or {} do
		p[k] = v
	end
	return p :: any
end

local function ids(rows: { Mode.Row }): { string }
	local out: { string } = {}
	for _, r in rows do
		table.insert(out, r.id)
	end
	return out
end

local function key(name: string, over: { [string]: any }?): Mode.KeyPress
	local k: { [string]: any } = { name = name, ctrl = false, shift = false, meta = false }
	for n, v in over or {} do
		k[n] = v
	end
	return k :: any
end

-- The sheet's two shared buttons, as host.luau builds them.
local function props(): { [string]: any }
	return { actions = { { id = "close" }, { id = "activate" } } }
end

-- A mode's optional key handler and Split test, which these tests expect.
local function keys_of(m: Mode.Mode): (State, Mode.KeyPress) -> boolean
	return assert(m.key, "the mode handles keys")
end
local function opens_of(m: Mode.Mode): (State, Mode.Row) -> boolean
	return assert(m.opens_pane, "the mode opens Splits")
end

local FACTORIES: { [string]: (tern: any, host: Mode.Host) -> Mode.Mode } = {
	home = require("../plugin/mode_home"),
	pick = require("../plugin/mode_pick"),
	space = require("../plugin/mode_space"),
	tab = require("../plugin/mode_tab"),
	launch = require("../plugin/mode_launch"),
}

local function build(name: string, tern: any?): (Mode.Mode, { { any } })
	local host, calls = fake()
	return FACTORIES[name](tern or stub(), host), calls
end

---------------------------------------------------------------------------
-- home

t.test("home lists the three modes and filters them by the query", function()
	local m = build("home")
	t.eq(ids(m.rows(state())), { "pick", "space", "tab" })
	t.eq(ids(m.rows(state({ query = "home.space" }))), { "space" })
end)

t.test("home offers a newer Release last, and its row installs it", function()
	local host, calls = fake()
	local home = FACTORIES.home(stub(), host)
	local s = state({ update = "0.6.0" })
	t.eq(ids(home.rows(s)), { "pick", "space", "tab", "update" })
	t.eq(home.rows(s)[4].item.label, "home.update{version=0.6.0}")
	home.activate(s, "update")
	t.eq(calls, { { "update" } })
	local win = FACTORIES.home(stub({ os = "windows" }), host)
	t.eq(win.rows(s)[4].item.detail, "home.update_page_detail")
end)

t.test("home's row enters the mode it names", function()
	local m, calls = build("home")
	m.activate(state(), "tab")
	t.eq(calls, { { "enter_mode", "tab" } })
end)

---------------------------------------------------------------------------
-- pick

local SP = string.rep("a", 32)

local function two_tabs(): { Mode.Pane }
	return {
		pane("w1:1", { space_id = SP, tab = "2", index = 1, program = "claude", agent = true }),
		pane("w1:2", { space_id = SP, tab = "1", index = 2 }),
		pane("w1:3", { space = "api", where = "api / 1", space_id = string.rep("b", 32), index = 3 }),
	}
end

t.test("pick groups a space's panes under a row, in tab order", function()
	local m = build("pick")
	t.eq(ids(m.rows(state({ panes = two_tabs() }))), { "g:" .. SP, "w1:2", "w1:1", "w1:3" })
end)

t.test("pick's group row folds and unfolds without leaving the mode", function()
	local m, calls = build("pick")
	local s = state({ mode = "pick", panes = two_tabs() })
	m.activate(s, "g:" .. SP)
	t.eq(ids(m.rows(s)), { "g:" .. SP, "w1:3" })
	m.activate(s, "g:" .. SP)
	t.eq(#m.rows(s), 4)
	t.eq(calls, {})
end)

t.test("pick's views: Tab and → cycle, Shift+Tab and ← go back", function()
	local m = build("pick")
	local s = state({ panes = two_tabs() })
	local k = keys_of(m)
	t.eq(k(s, key("tab")), true)
	t.eq(s.view, "agents")
	t.eq(ids(m.rows(s)), { "w1:1" })
	k(s, key("right"))
	t.eq(s.view, "terminals")
	k(s, key("tab", { shift = true }))
	t.eq(s.view, "agents")
	t.eq(k(s, key("up")), false)
end)

t.test("pick's pane attaches; its group row opens no Split", function()
	local m, calls = build("pick")
	local s = state({ panes = two_tabs() })
	m.activate(s, "w1:3")
	t.eq(calls, { { "act", { kind = "attach", address = "w1:3", cwd = "/Users/me/code/web" } } })
	local rows = m.rows(s)
	t.eq(opens_of(m)(s, rows[1]), false)
	t.eq(opens_of(m)(s, rows[2]), true)
end)

t.test("pick shows a known program's icon and an agent's status", function()
	local m = build("pick")
	local s = state({ panes = { pane("w1:1", { program = "claude", agent = true, status = "working" }) } })
	local item = m.rows(s)[1].item
	t.eq(item.mark, { text = "claude", icon = "provider-anthropic" })
	t.eq(item.badges, { { text = "status.working", tone = "info" } })
end)

t.test("pick's sheet marks attached panes and says when there are none", function()
	local m = build("pick")
	local p = props()
	local s = state({ panes = two_tabs(), attached = { ["w1:2"] = { block = 9, parked = false } } })
	if m.sheet then
		m.sheet(s, p, m.rows(s))
	end
	t.eq(p.current, { "w1:2" })
	t.eq(p.tabs[2].count, 1)
	local empty = props()
	if m.sheet then
		m.sheet(state(), empty, {})
	end
	t.eq(empty.empty, "pane.none")
end)

---------------------------------------------------------------------------
-- space

local DIRS = {
	["/Users/me/code"] = { "web", "api" },
	["/Users/me/code/web"] = {},
	["/Users/me/code/api"] = {},
}

local function space_mode(os: string?): (Mode.Mode, { { any } })
	return build("space", stub({ os = os, dirs = DIRS }))
end

t.test("space lists Use this folder, .., then the folders", function()
	local m = space_mode()
	t.eq(ids(m.rows(state({ subdirs = { "api", "web" } }))), { "@use", "@up", "d:api", "d:web" })
end)

t.test("space reads a typed path as a place to go, disabled when it isn't a folder", function()
	local m = space_mode()
	local rows = m.rows(state({ query = "~/code" }))
	t.eq(ids(rows), { "@go" })
	t.eq(rows[1].item.disabled, nil)
	t.eq(m.rows(state({ query = "~/nope" }))[1].item.disabled, "space.not_folder_reason")
end)

t.test("space: Use goes on to the last step; .. and a folder browse", function()
	local m, calls = space_mode()
	local s = state()
	m.activate(s, "@use")
	m.activate(s, "@up")
	m.activate(s, "d:web")
	s.query = "~/code"
	m.activate(s, "@go")
	t.eq(calls, {
		{ "choose_launch", "/Users/me/code" },
		{ "load_dir", "/Users/me" },
		{ "load_dir", "/Users/me/code/web" },
		{ "load_dir", "/Users/me/code" },
	})
end)

t.test("space on Windows: .. at a drive root lists the drives, a drive opens", function()
	local m, calls = space_mode("windows")
	local s = state({ dir = "C:\\" })
	t.eq(ids(m.rows(s)), { "@use", "@drives" })
	m.activate(s, "@drives")
	s.drives = { { root = "C:\\", kind = "Fixed", ready = true, label = "" }, { root = "E:\\", kind = "Removable", ready = false, label = "" } }
	local rows = m.rows(s)
	t.eq(ids(rows), { "v:C:\\", "v:E:\\" })
	t.eq(rows[2].item.disabled, "space.drive_not_ready_reason")
	m.activate(s, "v:C:\\")
	t.eq(calls, { { "load_drives" }, { "load_dir", "C:\\" } })
end)

t.test("space's Esc steps back from the drive list, else leaves the mode", function()
	local m, calls = space_mode("windows")
	local back = m.back :: (State) -> boolean
	t.eq(back(state({ dir = "C:\\" })), false)
	t.eq(back(state({ dir = "C:\\", drives = {} })), true)
	t.eq(calls, { { "load_dir", "C:\\" } })
end)

t.test("space's Backspace in an empty query goes up; with a query it's left to edit", function()
	local m, calls = space_mode()
	t.eq(keys_of(m)(state(), key("backspace")), true)
	t.eq(keys_of(m)(state({ query = "w" }), key("backspace")), false)
	t.eq(calls, { { "load_dir", "/Users/me" } })
end)

t.test("space's ⌘↵ and Create here use the folder, but not from the drive list", function()
	local m, calls = space_mode()
	local s = state()
	t.eq(keys_of(m)(s, key("enter", { meta = true, shift = true })), true)
	t.eq(s.side, "down")
	if m.action then
		m.action(s, { act = "create" })
		m.action(state({ drives = {} }), { act = "create" })
	end
	keys_of(m)(state({ drives = {} }), key("enter", { ctrl = true }))
	t.eq(calls, { { "choose_launch", "/Users/me/code" }, { "choose_launch", "/Users/me/code" } })
end)

t.test("space's sheet puts Create here before the primary, off in the drive list", function()
	local m = space_mode()
	local p = props()
	if m.sheet then
		m.sheet(state({ drives = {} }), p, {})
	end
	t.eq(p.actions[2].id, "create")
	t.eq(p.actions[2].disabled, true)
	t.eq(p.actions[3].id, "activate")
	t.eq(p.title, "sheet.space_title")
end)

t.test("space's Use opens a Split only when the last step is skipped", function()
	local m = space_mode()
	local use: Mode.Row = { id = "@use", item = {} }
	local opens = opens_of(m)
	t.eq(opens(state(), use), false)
	t.eq(opens(state({ clis = {} }), use), true)
	t.eq(opens(state({ clis = {} }), { id = "@up", item = {} }), false)
end)

---------------------------------------------------------------------------
-- tab

t.test("tab lists each space once, with its tab count, in hc ls order", function()
	local m = build("tab")
	local rows = m.rows(state({ panes = two_tabs() }))
	t.eq(ids(rows), { SP, string.rep("b", 32) })
	t.eq(rows[1].item.detail, "space.tabs{count=2}  ·  ~/code/web")
end)

t.test("tab's space goes on to the last step in its folder", function()
	local m, calls = build("tab")
	m.activate(state({ panes = two_tabs() }), SP)
	t.eq(calls, { { "choose_launch", "/Users/me/code/web", SP, "web" } })
end)

t.test("tab says so when no terminal is in a space", function()
	local m = build("tab")
	local p = props()
	local s = state({ panes = { pane("w1:9") } })
	if m.sheet then
		m.sheet(s, p, m.rows(s))
	end
	t.eq(p.empty, "space.none")
end)

---------------------------------------------------------------------------
-- launch

local CLAUDE: Mode.Found = {
	cli = { name = "Claude Code", icon = "provider-anthropic", commands = { "claude" } },
	command = "claude",
	path = "/Users/me/.local/bin/claude",
}

local function launching(over: { [string]: any }?): State
	local s = state({ mode = "launch", launch = { dir = "/Users/me/code", from = "space" } })
	for k, v in over or {} do
		(s :: any)[k] = v
	end
	return s
end

t.test("launch lists the shell, then a disabled row while detection runs", function()
	local m = build("launch")
	local rows = m.rows(launching())
	t.eq(ids(rows), { "@shell", "@status" })
	t.eq(rows[2].item.label, "launch.detecting")
	t.eq(ids(m.rows(launching({ clis = { CLAUDE } }))), { "@shell", "cli:claude" })
	t.eq(ids(m.rows(launching({ clis = {}, clis_failed = true }))), { "@shell", "@status" })
end)

t.test("launch starts the shell or the Agent CLI where it was chosen", function()
	local m, calls = build("launch")
	local s = launching({ launch = { dir = "/Users/me/code/web", space = SP, from = "tab" } })
	m.activate(s, "@shell")
	m.activate(s, "cli:claude")
	m.activate(s, "@status")
	t.eq(calls, {
		{ "act", { kind = "start", dir = "/Users/me/code/web", space = SP } },
		{ "act", { kind = "start", dir = "/Users/me/code/web", space = SP, command = "claude" } },
	})
end)

t.test("launch's Esc goes back to the mode it came from", function()
	local m = build("launch")
	local s = launching({ query = "cl" })
	t.eq(m.back and m.back(s), true)
	t.eq(s.mode, "space")
	t.eq(s.query, "")
end)

t.test("launch is a step: never a mode= arg, every start opens a Split", function()
	local m = build("launch")
	t.eq(m.step, true)
	local opens = opens_of(m)
	t.eq(opens(launching(), { id = "cli:claude", item = {} }), true)
	t.eq(opens(launching(), { id = "@status", item = {} }), false)
end)

t.done()
