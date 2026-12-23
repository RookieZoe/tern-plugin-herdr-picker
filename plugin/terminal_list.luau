--!strict
-- The Terminal list, in one place: `hc ls`, herdr-core's terminal.list and
-- `tern ls` joined into the Terminals the picker lists (Space, Tab, Program,
-- Agent or not) and the blocks already attached to them. Pure: host.luau runs
-- the three processes and hands their output over.
--
--   local terminal_list = require("./terminal_list")(tern)
--   local l = terminal_list.join({ ls = …, list = …, tern_ls = … }, known_agent)

local SplitCommand = require("./split_command")

export type Terminal = {
	address: string,
	name: string?, -- hc's name for it (`hp-<hex>` when a Split started it)
	space_id: string?, -- herdr.space label; nil outside any Space
	tab_id: string?, -- herdr.tab label
	named: boolean, -- `where` came from the Herdr app, not from name_unnamed
	space: string, -- the Space's name, from `where`
	tab: string,
	where: string,
	program: string,
	agent: boolean,
	status: string?,
	cwd: string,
	index: number, -- position in hc's order
}

-- The three processes' stdout; "" for one that failed.
export type Outputs = {
	ls: string, -- `hc ls --json`
	list: string, -- `hc connect --json` answering terminal.list (its first line is read)
	tern_ls: string, -- `tern ls --json`
}

-- A live Tern block running `hc attach`. A parked one is in no tab, so
-- `tern focus` refuses it: `tern unpark` or the window half brings it back.
export type Attached = { block: number, parked: boolean }

export type List = {
	terminals: { Terminal },
	attached: { [string]: Attached }, -- address (and a Split's hp- name) → the block on it
	blocks: { [number]: boolean }, -- every block in a tab, by `tern ls`'s ids
}

-- What terminal.list adds to hc ls, per address: the herdr.space and
-- herdr.tab labels and the foreground program (its argv[0]: `foreground.name`
-- can be a version, as Claude Code's `2.1.332`).
type Extra = { space: string?, tab: string?, foreground: string? }

type NameGroup = { name: string?, top: number, tabs: { [string]: string } }

-- What of `tern` this module uses (ADR 0002).
type Tern = { json: { decode: (text: string) -> any } }

return function(given: any)
	local tern: Tern = given
	local split_command = SplitCommand(given)

	local M = {}

	local function first_line(s: string): string
		return string.match(s, "[^\r\n]+") or s
	end

	local function decode(s: string): any
		local ok, doc = pcall(tern.json.decode, s)
		return if ok and type(doc) == "table" then doc else nil
	end

	-- "/usr/bin/Codex.exe" → "codex", a login shell's "-zsh" → "zsh".
	local function program_name(raw: string): string
		local base = string.match(raw, "([^/\\]+)$") or raw
		base = string.gsub(base, "%.[eE][xX][eE]$", "")
		base = string.gsub(base, "^%-", "")
		return string.lower(base)
	end

	-- The folder a path ends in ("/a/b/" → "b"), nil for a root or "".
	local function folder_name(path: string): string?
		local name = string.match((string.gsub(path, "[/\\]+$", "")), "([^/\\]+)$")
		return if name and not string.match(name, "^%a:$") then name else nil
	end

	local function parse_ls(stdout: string): { Terminal }?
		local doc = decode(stdout)
		if not doc or type(doc.terminals) ~= "table" then
			return nil
		end
		local out: { Terminal } = {}
		for _, r in doc.terminals do
			if type(r) == "table" and type(r.address) == "string" and r.state ~= "finished" then
				local status = r.status
				if type(status) == "table" then
					status = status.state
				end
				local named = type(r.where) == "string" and r.where ~= ""
				local where = if named then r.where else r.address
				local space, tab = string.match(where, "^(.*) / (.-)$")
				local term: Terminal = {
					address = r.address,
					name = if type(r.name) == "string" and r.name ~= "" then r.name else nil,
					space = space or where,
					tab = tab or where,
					where = where,
					named = named,
					program = program_name(if type(r.agent) == "string" then r.agent else ""),
					agent = false,
					status = if type(status) == "string" then status else nil,
					cwd = if type(r.cwd) == "string" then r.cwd else "",
					index = #out + 1,
				}
				table.insert(out, term)
			end
		end
		return out
	end

	local function parse_list(stdout: string): { [string]: Extra }
		local out: { [string]: Extra } = {}
		local doc = decode(first_line(stdout))
		if not doc or type(doc.result) ~= "table" or type(doc.result.terminals) ~= "table" then
			return out
		end
		for _, r in doc.result.terminals do
			if type(r) == "table" and type(r.address) == "string" then
				local e: Extra = {}
				local labels = if type(r.labels) == "table" then r.labels else {}
				if type(labels["herdr.space"]) == "string" and labels["herdr.space"] ~= "" then
					e.space = labels["herdr.space"]
				end
				if type(labels["herdr.tab"]) == "string" and labels["herdr.tab"] ~= "" then
					e.tab = labels["herdr.tab"]
				end
				local fg = r.foreground
				local argv0 = if type(fg) == "table" and type(fg.argv) == "table" then fg.argv[1] else nil
				if type(argv0) == "string" and argv0 ~= "" then
					e.foreground = program_name(argv0)
				end
				out[r.address] = e
			end
		end
		return out
	end

	-- address (or hp- name) → live block, from `tern ls --json`. A block in a
	-- tab wins over a parked one on the same Terminal. Tern lists a session's
	-- parked blocks in its `parked` since 1.0.2; before, they go unseen.
	local function parse_tern_ls(stdout: string): { [string]: Attached }
		local out: { [string]: Attached } = {}
		local doc = decode(stdout)
		if not doc or type(doc.sessions) ~= "table" then
			return out
		end
		local function add(blocks: any, parked: boolean)
			for _, b in (if type(blocks) == "table" then blocks else {}) do
				if type(b) == "table" and type(b.id) == "number" and b.live and b.exited == nil then
					local addr = split_command.attached(b)
					if addr and not out[addr] then
						out[addr] = { block = b.id, parked = parked }
					end
				end
			end
		end
		for _, session in doc.sessions do
			for _, tab in (if type(session) == "table" and type(session.tabs) == "table" then session.tabs else {}) do
				add(if type(tab) == "table" then tab.blocks else nil, false)
			end
		end
		for _, session in doc.sessions do
			add(if type(session) == "table" then session.parked else nil, true)
		end
		return out
	end

	-- The ids of the blocks in a tab, from `tern ls --json`.
	local function blocks_in_tabs(stdout: string): { [number]: boolean }
		local out: { [number]: boolean } = {}
		local doc = decode(stdout)
		for _, session in (if doc and type(doc.sessions) == "table" then doc.sessions else {}) do
			for _, tab in (if type(session) == "table" and type(session.tabs) == "table" then session.tabs else {}) do
				for _, b in (if type(tab) == "table" and type(tab.blocks) == "table" then tab.blocks else {}) do
					if type(b) == "table" and type(b.id) == "number" then
						out[b.id] = true
					end
				end
			end
		end
		return out
	end

	-- The Herdr app writes `where` ("my-app / 2") when it adopts a new Space or
	-- Tab, so a Terminal started while it is closed has none, and would show as
	-- its address. Such Terminals get a name in the app's manner, for the list
	-- only (the label stays the app's to write, ADR 0001): the Space's name from
	-- a named Terminal of the same Space, else its first Terminal's folder; tabs
	-- numbered after the Space's highest, in hc's order, one number per
	-- herdr.tab id. `terms` is in hc's order.
	local function name_unnamed(terms: { Terminal })
		local groups: { [string]: NameGroup } = {}
		for _, p in terms do
			if p.space_id then
				local g = groups[p.space_id]
				if not g then
					local fresh: NameGroup = { name = nil, top = 0, tabs = {} }
					g = fresh
					groups[p.space_id] = fresh
				end
				if p.named then
					g.name = g.name or p.space
					local n = tonumber(p.tab)
					if n and n > g.top then
						g.top = n
					end
					if p.tab_id then
						g.tabs[p.tab_id] = p.tab
					end
				end
			end
		end
		for _, p in terms do
			local g = if p.space_id then groups[p.space_id] else nil
			if g and not p.named then
				local name = g.name or folder_name(p.cwd) or p.address
				g.name = name
				local tab = if p.tab_id then g.tabs[p.tab_id] else nil
				if not tab then
					g.top += 1
					tab = tostring(g.top)
					if p.tab_id then
						g.tabs[p.tab_id] = tab
					end
				end
				p.space = name
				p.tab = tab :: string
				p.where = name .. " / " .. (tab :: string)
			end
		end
	end

	-- The live blocks already attached to Terminals, from `tern ls --json`
	-- (empty when it doesn't read), by address. A Split that started its
	-- Terminal names it, not its address: `terms` maps such names back.
	function M.attached(tern_ls: string, terms: { Terminal }): { [string]: Attached }
		local attached = parse_tern_ls(tern_ls)
		for _, p in terms do
			if p.name and attached[p.name] and not attached[p.address] then
				attached[p.address] = attached[p.name]
			end
		end
		return attached
	end

	-- The list, or nil when `ls` doesn't read as hc ls's JSON. `list` and
	-- `tern_ls` may be "" (or anything unreadable): without terminal.list
	-- every Terminal is outside a Space and shows the program it started
	-- with; without tern ls nothing is attached. `known_agent` tells whether a
	-- Program is a known AI coding CLI (GLOSSARY: Agent).
	function M.join(out: Outputs, known_agent: (program: string) -> boolean): List?
		local terms = parse_ls(out.ls)
		if not terms then
			return nil
		end
		local extra = parse_list(out.list)
		for _, p in terms do
			local e = extra[p.address]
			p.space_id = e and e.space
			p.tab_id = e and e.tab
			-- The Program: the name an Agent reports (hc ls gives it while
			-- there is a status), else the foreground program, else the one
			-- the Terminal started with.
			if p.status == nil and e and e.foreground then
				p.program = e.foreground
			end
			p.agent = p.status ~= nil or known_agent(p.program)
		end
		name_unnamed(terms)
		return { terminals = terms, attached = M.attached(out.tern_ls, terms), blocks = blocks_in_tabs(out.tern_ls) }
	end

	return M
end
