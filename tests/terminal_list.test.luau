--!strict
-- The Terminal list module: `hc ls`, herdr-core's terminal.list and `tern ls`
-- joined into the Terminals the picker lists and the blocks already attached
-- to them. Built on output recorded on the dev Mac (tests/fixtures/terminal_list.luau).
local t = require("./lib/test")
local stub = require("./lib/tern_stub")
local fixture = require("./fixtures/terminal_list")
local TerminalList = require("../plugin/terminal_list")
local terminal_list = TerminalList(stub())

local known_agent = require("../plugin/programs")(stub()).is_agent

local function join(): TerminalList.List
	local l = terminal_list.join({ ls = fixture.ls, list = fixture.list, tern_ls = fixture.tern_ls }, known_agent)
	assert(l, "hc ls should read")
	return l
end

local function by_address(l: TerminalList.List): { [string]: TerminalList.Terminal }
	local out: { [string]: TerminalList.Terminal } = {}
	for _, term in l.terminals do
		out[term.address] = term
	end
	return out
end

local SPACE_GAME = "sp" .. string.rep("4", 32)

t.test("a Terminal the Herdr app named, read whole", function()
	t.eq(by_address(join()).t2c, {
		address = "t2c",
		space_id = "spfc40c42eaf3c0dca36f252094fb039d5",
		tab_id = "tb60aaf8bd84a42645d04030f3df203c44",
		named = true,
		space = "web-app",
		tab = "1",
		where = "web-app / 1",
		program = "zsh",
		agent = false,
		cwd = "/Users/me/src/web-app",
		index = 1,
	})
end)

t.test("finished Terminals are left out; hc's order is kept as index", function()
	local order: { string } = {}
	for i, term in join().terminals do
		table.insert(order, term.address)
		t.eq(term.index, i, term.address)
	end
	t.eq(order, { "t2c", "t2q", "t51", "t53", "t5j", "t60", "t61", "t62", "t63" })
end)

t.test("a Space the Herdr app hasn't named takes its first Terminal's folder", function()
	local terms = by_address(join())
	for _, a in { "t60", "t61", "t62" } do
		t.eq(terms[a].space, "game", a)
		t.eq(terms[a].space_id, SPACE_GAME, a)
		t.eq(terms[a].named, false, a)
	end
	t.eq(terms.t60.where, "game / 1")
	t.eq(terms.t61.where, "game / 2")
	t.eq(terms.t62.where, "game / 1", "same herdr.tab, same number")
end)

t.test("an unnamed tab of a named Space is numbered after its highest", function()
	local terms = by_address(join())
	t.eq(terms.t53.where, "herdr-picker / 1")
	t.eq(terms.t5j.where, "herdr-picker / 2")
	t.eq(terms.t5j.space, "herdr-picker")
	t.eq(terms.t5j.tab, "2")
	t.eq(terms.t5j.named, false)
end)

t.test("tabs are numbered after the highest named one, not the count", function()
	local ls = [[{"terminals":[
		{"address":"a","agent":"zsh","cwd":"/x","state":"live","where":"x / 3"},
		{"address":"b","agent":"zsh","cwd":"/x","state":"live"},
		{"address":"c","agent":"zsh","cwd":"/x","state":"live"}]}]]
	local list = [[{"id":1,"jsonrpc":"2.0","result":{"terminals":[{"address":"a","labels":{"herdr.space":"s","herdr.tab":"t3"}},{"address":"b","labels":{"herdr.space":"s","herdr.tab":"tb"}},{"address":"c","labels":{"herdr.space":"s","herdr.tab":"tc"}}]}}]]
	local l = terminal_list.join({ ls = ls, list = list, tern_ls = "" }, known_agent)
	assert(l)
	t.eq({ l.terminals[2].where, l.terminals[3].where }, { "x / 4", "x / 5" })
end)

t.test("Agents: a status, or a Program that is a known Agent CLI", function()
	local terms = by_address(join())
	-- While an Agent reports a status, its Program is the name it reports.
	t.eq({ terms.t2q.program, terms.t2q.agent, terms.t2q.status }, { "claude-code", true, "idle" })
	t.eq({ terms.t51.program, terms.t51.agent, terms.t51.status }, { "antigravity", true, "done" })
	-- No status: the foreground program, path stripped.
	t.eq({ terms.t63.program, terms.t63.agent, terms.t63.status }, { "codex", true, nil })
	-- Terminals: a shell, an editor.
	t.eq({ terms.t60.program, terms.t60.agent }, { "zsh", false })
	t.eq({ terms.t61.program, terms.t61.agent }, { "nvim", false })
end)

t.test("Program names drop the path, .exe and a login shell's dash, lowercased", function()
	local ls = [[{"terminals":[
		{"address":"a","agent":"zsh","cwd":"/x","state":"live"},
		{"address":"b","agent":"pwsh","cwd":"C:\\x","state":"live"},
		{"address":"c","agent":"Codex.EXE","cwd":"/x","state":"live"}]}]]
	local list = [[{"id":1,"jsonrpc":"2.0","result":{"terminals":[{"address":"a","foreground":{"argv":["-zsh"]}},{"address":"b","foreground":{"argv":["C:\\Program Files\\PowerShell\\7\\PWSH.exe"]}}]}}]]
	local l = terminal_list.join({ ls = ls, list = list, tern_ls = "" }, known_agent)
	assert(l)
	t.eq({ l.terminals[1].program, l.terminals[2].program, l.terminals[3].program }, { "zsh", "pwsh", "codex" })
	t.eq(l.terminals[3].agent, true, "the program it started with, when terminal.list has none")
end)

t.test("blocks already attached, a Split's hp- name mapped back to its address", function()
	local l = join()
	t.eq(l.attached.t53, { block = 5312874545153, parked = false }, "a live Split, not the closed one before it")
	t.eq(l.attached.t51, { block = 5265629904941, parked = false })
	t.eq(l.attached.t63, { block = 5312874545999, parked = false }, "started by the Split, by name")
	t.eq(l.attached.t2q, nil, "no block on it")
	t.eq(by_address(l).t63.name, "hp-0123456789abcdef")
end)

t.test("attached alone, as a Split is about to open: names mapped by the listed Terminals", function()
	local l = join()
	local a = terminal_list.attached(fixture.tern_ls, l.terminals)
	t.eq({ a.t53, a.t63 }, { { block = 5312874545153, parked = false }, { block = 5312874545999, parked = false } })
	t.eq(terminal_list.attached("", l.terminals), {})
	t.eq(terminal_list.attached(fixture.tern_ls, {}).t63, nil, "no Terminals, no name to map")
end)

t.test("a parked block counts as attached, after any block in a tab", function()
	local function block(id: number, addr: string, live: boolean): string
		return string.format('{"id":%d,"live":%s,"exited":null,"command":"hc attach %s"}', id, tostring(live), addr)
	end
	local tern_ls = '{"sessions":[{"parked":['
		.. table.concat({ block(1, "t1", true), block(2, "t2", true), block(3, "t3", false) }, ",")
		.. ']},{"tabs":[{"blocks":[' .. block(4, "t2", true) .. "]}]}]}"
	t.eq(terminal_list.attached(tern_ls, {}), {
		t1 = { block = 1, parked = true },
		t2 = { block = 4, parked = false },
	})
	local l = terminal_list.join({ ls = fixture.ls, list = "", tern_ls = tern_ls }, known_agent)
	t.eq(l and l.blocks, { [4] = true }, "the blocks in a tab, not the parked ones")
end)

t.test("without terminal.list the list still works, outside any Space", function()
	local l = terminal_list.join({ ls = fixture.ls, list = "", tern_ls = fixture.tern_ls }, known_agent)
	assert(l)
	local terms = by_address(l)
	t.eq(#l.terminals, 9)
	t.eq({ terms.t2c.space_id, terms.t2c.where }, { nil, "web-app / 1" })
	-- No Space to name it by: its address.
	t.eq({ terms.t60.where, terms.t60.space, terms.t60.tab }, { "t60", "t60", "t60" })
	t.eq(terms.t63.program, "zsh", "the program it started with")
	t.eq(l.attached.t53, { block = 5312874545153, parked = false })
end)

t.test("terminal.list is read from its first line", function()
	local l = terminal_list.join({ ls = fixture.ls, list = fixture.list .. '{"id":2}\n', tern_ls = "" }, known_agent)
	assert(l)
	t.eq(by_address(l).t5j.where, "herdr-picker / 2")
end)

t.test("without tern ls nothing is attached", function()
	local l = terminal_list.join({ ls = fixture.ls, list = fixture.list, tern_ls = "" }, known_agent)
	assert(l)
	t.eq(l.attached, {})
end)

t.test("hc ls output that doesn't read is no list", function()
	t.eq(terminal_list.join({ ls = "hc: daemon not running", list = "", tern_ls = "" }, known_agent), nil)
	t.eq(terminal_list.join({ ls = '{"x":1}', list = "", tern_ls = "" }, known_agent), nil)
end)

t.done()
