--!strict
-- What the modes of the Herdr block share: the block's state, a Mode's
-- table, the Host actions a mode calls, and small helpers. Each mode is its
-- own module, `mode_<name>.luau`, a factory that takes `tern` and the Host:
--
--   local mode_pick = require("./mode_pick")(tern, host)
--
-- A mode decides; the Host carries out what needs a process, the file
-- system's errors or the block's cx (host.luau). So a test builds a mode with
-- the tern stub and a fake Host, and checks what it asked for.

local TerminalList = require("./terminal_list")
local SplitPlan = require("./split_plan")

export type Pane = TerminalList.Terminal

-- A Windows drive, as the New space browser lists them above the drive roots.
export type Drive = { root: string, kind: string, ready: boolean, label: string }

-- An Agent CLI: `commands` are the names a new terminal can start it by,
-- tried in order; `aliases` only name it when it runs.
export type AgentCli = { name: string, icon: string?, commands: { string }, aliases: { string }? }

-- An Agent CLI found on this host: the command that starts it, and where.
export type Found = { cli: AgentCli, command: string, path: string }

-- The last step of New space / New tab: where the new terminal starts, and
-- the mode Esc goes back to.
export type Launch = { dir: string, space: string?, name: string?, from: string }

export type State = {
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
	cx: any, -- the block's BlockCx; only host.luau uses it
}

-- A row of the sheet: what the picker node draws, plus what activating it does.
export type Row = {
	id: string,
	item: { [string]: any },
}

-- The parts of Tern's Key and UiEvent a mode reads.
export type KeyPress = { name: string, text: string?, ctrl: boolean, shift: boolean, meta: boolean }
export type Event = { act: string?, value: any }

-- What a mode asks host.luau to do.
export type Host = {
	enter_mode: (s: State, mode: string) -> (), -- set the mode and load what it shows
	load_panes: (s: State) -> (), -- the Terminals, into `s.panes`
	load_dir: (s: State, dir: string) -> (), -- browse `dir` (a toast when it can't be listed)
	load_drives: (s: State) -> (), -- the drive list in place of `s.dir` (Windows)
	-- On to the last step for a new terminal in `dir` (in space `space`).
	choose_launch: (s: State, dir: string, space: string?, name: string?) -> (),
	act: (s: State, intent: SplitPlan.Intent) -> (), -- carry out what Enter asks for
	icon_of: (program: string) -> string?, -- a known program's Tern icon
}

-- One mode of the block. The shared key, selection and drawing code in
-- host.luau looks these up and never asks which mode it is in, but for home,
-- where Esc leads back to.
export type Mode = {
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
	key: ((s: State, key: KeyPress) -> boolean)?,
	-- Sheet actions of its own, beyond close, activate, clear and retry.
	action: ((s: State, ev: Event) -> ())?,
}

type Tern = { i18n: { t: (key: string, args: any) -> string } }

return function(given: any)
	local tern: Tern = given

	local M = {}

	-- A message from locales/<lang>.toml, in the host's language. Called while
	-- rendering, so a language change shows on the next render.
	function M.t(key: string, args: { [string]: any }?): string
		return tern.i18n.t(key, args)
	end

	function M.trim(s: string): string
		return string.match(s, "^%s*(.-)%s*$") or s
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

	function M.matches(query: string, ...: string): boolean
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
	function M.hits(label: string, query: string): { { number } }?
		if query == "" then
			return nil
		end
		local a, b = string.find(string.lower(label), string.lower(query), 1, true)
		if not a then
			return nil
		end
		return { { u16(label, a), u16(label, (b :: number) + 1) } }
	end

	-- Switches to `mode` with a fresh query and selection, loading nothing.
	function M.set_mode(s: State, mode: string)
		s.mode = mode
		s.query = ""
		s.sel = 1
		s.err = nil
	end

	-- A host known to have no Agent CLI skips the last step.
	function M.skips_launch(s: State): boolean
		return s.clis ~= nil and #s.clis == 0
	end

	return M
end
