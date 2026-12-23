--!strict
-- The Split plan module: what the block does on Enter, decided as a pure
-- function of what was asked and what this host has. In a glimpse nothing
-- async may come before the link; in a block of its own `tern split` splits
-- it; a new Terminal always starts inside the Split's command.
local t = require("./lib/test")
local stub = require("./lib/tern_stub")
local SplitPlan = require("../plugin/split_plan")
local split_plan = SplitPlan(stub())
local split_command = require("../plugin/split_command")(stub())
local link = require("../plugin/link")(stub())

local HC = "/Users/me/.local/bin/hc"
local TERN = "/Applications/Tern.app/Contents/MacOS/tern"
local IDS = string.rep("ab", 16) .. string.rep("cd", 16)

-- A glimpse block with everything found; `over` changes fields.
local function glimpse(over: { [string]: any }?): SplitPlan.Env
	local e: { [string]: any } = {
		hc = HC,
		tern = TERN,
		ids = IDS,
		beside = 7,
		side = "right",
		win = "18c3f2a",
		target = "4",
		attached = {},
		blocks = {},
		fresh = false,
	}
	for k, v in over or {} do
		e[k] = v
	end
	return e :: any
end

-- A block in a pane of its own.
local function own(over: { [string]: any }?): SplitPlan.Env
	local e: { [string]: any } = glimpse(over) :: any
	if not (over and over.beside) then
		e.beside = nil
	end
	return e :: any
end

local ATTACH: SplitPlan.Intent = { kind = "attach", address = "w-12", cwd = "/Users/me/src" }
local START: SplitPlan.Intent = { kind = "start", dir = "/Users/me/src", command = "claude" }

local ON_31 = { block = 31, parked = false }

local START_REQ = {
	kind = "start",
	name = "hp-cdcdcdcdcdcdcdcd",
	cwd = "/Users/me/src",
	space = "sp" .. string.rep("ab", 16),
	tab = "tb" .. string.rep("cd", 16),
	run = "claude",
}

t.test("a glimpse attach sends the link at once, with this host's hc and the window's pane", function()
	t.eq(split_plan.plan(ATTACH, glimpse()), {
		kind = "link",
		url = link.encode({
			request = { kind = "attach", address = "w-12" },
			cwd = "/Users/me/src",
			hc = HC,
			beside = 7,
			side = "right",
			win = "18c3f2a",
		}),
	})
end)

t.test("a glimpse start sends a start link built from the block's ids", function()
	local p = split_plan.plan(START, glimpse({ side = "down" }))
	t.eq(p, {
		kind = "link",
		url = link.encode({ request = START_REQ :: any, hc = HC, beside = 7, side = "down", win = "18c3f2a" }),
	})
end)

t.test("a start into an existing space keeps that space's id", function()
	local p = split_plan.plan({ kind = "start", dir = "/x", space = "sp" .. string.rep("ef", 16) }, glimpse())
	local l = link.decode((p :: any).url) :: any
	t.eq(l.request.space, "sp" .. string.rep("ef", 16))
	t.eq(l.request.tab, "tb" .. string.rep("cd", 16))
	t.eq(l.request.run, nil)
end)

t.test("a glimpse never asks tern ls again: the list's own attached decides", function()
	t.eq(split_plan.plan(ATTACH, glimpse({ attached = { ["w-12"] = ON_31 } })), { kind = "focus", block = "31" })
	t.eq(split_plan.plan(ATTACH, glimpse()).kind, "link")
end)

t.test("an attached Terminal is focused even without hc; without tern it opens again", function()
	t.eq(split_plan.plan(ATTACH, glimpse({ hc = false, attached = { ["w-12"] = ON_31 } })), { kind = "focus", block = "31" })
	t.eq(split_plan.plan(ATTACH, glimpse({ tern = false, attached = { ["w-12"] = ON_31 } })).kind, "link")
end)

local PARKED = { ["w-12"] = { block = 31, parked = true } }

t.test("a glimpse has its window bring a parked block back beside the pane, on the side asked", function()
	for _, side in { "right", "down" } do
		-- Even without hc: nothing is attached again.
		local p = split_plan.plan(ATTACH, glimpse({ hc = false, side = side, attached = PARKED, blocks = { [7] = true } }))
		t.eq(p, {
			kind = "link",
			url = link.encode({
				request = { kind = "attach", address = "w-12" },
				cwd = "/Users/me/src",
				beside = 7,
				side = side :: any,
				win = "18c3f2a",
				parked = 31,
			}),
		})
	end
end)

t.test("a parked block comes back in a tab when the window numbers panes otherwise, or the block is its own", function()
	local unpark = { kind = "unpark", block = "31" }
	t.eq(split_plan.plan(ATTACH, glimpse({ attached = PARKED, blocks = { [8] = true } })), unpark)
	t.eq(split_plan.plan(ATTACH, own({ fresh = true, attached = PARKED, blocks = { [7] = true } })), unpark)
end)

t.test("no hc is a toast in either kind of block", function()
	local toast = { kind = "toast", message = "error.no_hc_toast", hint = "error.no_hc_hint" }
	t.eq(split_plan.plan(ATTACH, glimpse({ hc = false })), toast)
	t.eq(split_plan.plan(START, glimpse({ hc = false })), toast)
	t.eq(split_plan.plan(START, own({ hc = false })), toast)
end)

t.test("a start without ids is a toast, before anything else", function()
	t.eq(split_plan.plan(START, glimpse({ ids = false, hc = false })), { kind = "toast", message = "error.no_id" })
end)

t.test("a block of its own needs the tern CLI", function()
	t.eq(split_plan.plan(START, own({ tern = false })), { kind = "toast", message = "error.no_tern" })
	t.eq(split_plan.plan(ATTACH, own({ tern = false })), { kind = "toast", message = "error.no_tern" })
end)

t.test("a block of its own asks tern ls afresh before an attach, then decides", function()
	t.eq(split_plan.plan(ATTACH, own({ attached = { ["w-12"] = ON_31 } })), { kind = "refresh" })
	t.eq(split_plan.plan(ATTACH, own({ fresh = true, attached = { ["w-12"] = ON_31 } })), { kind = "focus", block = "31" })
end)

t.test("a block of its own splits its target with the attach command and its folder", function()
	local argv = { TERN, "split", "4", "right", "--json", "--cwd", "/Users/me/src", "--" }
	for _, a in split_command.argv({ kind = "attach", address = "w-12" }, HC, "sh") do
		table.insert(argv, a)
	end
	t.eq(split_plan.plan(ATTACH, own({ fresh = true })), { kind = "split", argv = argv })
end)

t.test("a block of its own starts the Terminal in the Split's command, no refresh", function()
	local argv = { TERN, "split", "4", "right", "--json", "--cwd", "/Users/me/src", "--" }
	for _, a in split_command.argv(START_REQ :: any, HC, "sh") do
		table.insert(argv, a)
	end
	t.eq(split_plan.plan(START, own()), { kind = "split", argv = argv })
end)

t.test("an attach with no folder splits without --cwd", function()
	local p = split_plan.plan({ kind = "attach", address = "w-12", cwd = "" }, own({ fresh = true })) :: any
	t.eq(table.find(p.argv, "--cwd"), nil)
end)

t.test("a Windows hc gets the PowerShell command", function()
	local hc = "C:\\Users\\me\\AppData\\Local\\Programs\\herdr-core\\hc.exe"
	local p = split_plan.plan(START, own({ hc = hc })) :: any
	t.eq(p.argv[9], "powershell.exe")
end)

t.done()
