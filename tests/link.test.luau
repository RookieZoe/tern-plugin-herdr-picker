--!strict
-- The link module: the `tern-herdr-picker:` link the host half sends and the
-- window half's route reads, encoded and decoded in one place. The route
-- builds a command line from what decode returns, so decode refuses every
-- parameter of the wrong shape.
local t = require("./lib/test")
local stub = require("./lib/tern_stub")
local Link = require("../plugin/link")
local link = Link(stub())

t.test("an attach link round-trips", function()
	local l: Link.Link = {
		request = { kind = "attach", address = "w-12_ab" },
		cwd = "/Users/me/src",
		hc = "/Users/me/.local/bin/hc",
		beside = 7,
		side = "down",
		win = "18c3f2a",
	}
	local url = link.encode(l)
	t.eq(url, "tern-herdr-picker:attach?addr=w-12_ab&cwd=%2FUsers%2Fme%2Fsrc"
		.. "&hc=%2FUsers%2Fme%2F.local%2Fbin%2Fhc&beside=7&side=down&win=18c3f2a")
	t.eq(link.decode(url), l)
end)

t.test("an attach link with a parked pane round-trips", function()
	local l: Link.Link = {
		request = { kind = "attach", address = "abc" },
		beside = 7,
		side = "right",
		parked = 5312874545153,
	}
	local url = link.encode(l)
	t.eq(url, "tern-herdr-picker:attach?addr=abc&parked=5312874545153&beside=7&side=right")
	t.eq(link.decode(url), l)
end)

local NAME = "hp-0123456789abcdef"
local SPACE = "sp" .. string.rep("ab", 16)
local TAB = "tb" .. string.rep("cd", 16)

t.test("a start link with an Agent CLI and a Windows hc round-trips", function()
	local l: Link.Link = {
		request = { kind = "start", name = NAME, cwd = "C:\\Users\\me\\src", space = SPACE, tab = TAB, run = "claude" },
		hc = "C:\\Users\\me\\AppData\\Local\\Programs\\herdr-core\\hc.exe",
		beside = 3,
		side = "right",
		win = "abc",
	}
	local url = link.encode(l)
	t.eq(url, "tern-herdr-picker:start?name=" .. NAME .. "&cwd=C%3A%5CUsers%5Cme%5Csrc"
		.. "&space=" .. SPACE .. "&tab=" .. TAB
		.. "&hc=C%3A%5CUsers%5Cme%5CAppData%5CLocal%5CPrograms%5Cherdr-core%5Chc.exe"
		.. "&beside=3&side=right&win=abc&run=claude")
	t.eq(link.decode(url), l)
end)

t.test("a start link without an Agent CLI round-trips", function()
	local l: Link.Link = {
		request = { kind = "start", name = NAME, cwd = "/home/me", space = SPACE, tab = TAB },
		hc = "/home/me/.local/bin/hc",
		beside = 12,
		side = "down",
		win = "f00",
	}
	t.eq(link.decode(link.encode(l)), l)
end)

t.test("an attach link with only an address round-trips", function()
	local l: Link.Link = { request = { kind = "attach", address = "abc" }, side = "right" }
	t.eq(link.encode(l), "tern-herdr-picker:attach?addr=abc")
	t.eq(link.decode(link.encode(l)), l)
end)

t.test("paths with spaces, &, = and non-ASCII are percent-encoded and come back whole", function()
	local cwd = "/Users/me/my docs/a&b=c/项目"
	local hc = "/Users/me/my tools/hc"
	local l: Link.Link = { request = { kind = "attach", address = "abc" }, cwd = cwd, hc = hc, side = "right" }
	local url = link.encode(l)
	t.eq(string.find(url, " ", 1, true), nil, "no raw space")
	t.eq(select(2, string.gsub(url, "&", "")), 2, "only the separators' &")
	t.eq(string.match(url, "cwd=([^&]*)"), "%2FUsers%2Fme%2Fmy%20docs%2Fa%26b%3Dc%2F%E9%A1%B9%E7%9B%AE")
	t.eq(link.decode(url), l)
end)

t.test("a link of another protocol or action is not this module's", function()
	for _, url in {
		"https://example.com/?addr=abc",
		"xtern-herdr-picker:attach?addr=abc",
		"tern-herdr-picker:attachx?addr=abc",
		"tern-herdr-picker:close?addr=abc",
		"tern-herdr-picker:attach",
		"tern-herdr-picker://attach?addr=abc",
		" tern-herdr-picker:attach?addr=abc",
	} do
		t.eq(link.decode(url), nil, url)
	end
end)

local ATTACH = "tern-herdr-picker:attach?"
local START = "tern-herdr-picker:start?name=" .. NAME .. "&cwd=%2Fhome%2Fme&space=" .. SPACE .. "&tab=" .. TAB

-- Each a link of this protocol with one parameter of the wrong shape.
local BAD: { [string]: string } = {
	["no addr"] = ATTACH .. "cwd=%2Fhome",
	["empty addr"] = ATTACH .. "addr=",
	["addr with a space"] = ATTACH .. "addr=ab%20c",
	["addr with ;"] = ATTACH .. "addr=abc%3Brm%20-rf",
	["addr with a quote"] = ATTACH .. "addr=ab'c",
	["addr with a newline"] = ATTACH .. "addr=abc%0A",
	["no name"] = "tern-herdr-picker:start?cwd=%2Fhome%2Fme&space=" .. SPACE .. "&tab=" .. TAB,
	["name not hp-"] = "tern-herdr-picker:start?name=xx-0123456789abcdef&cwd=%2Fhome&space=" .. SPACE .. "&tab=" .. TAB,
	["name too short"] = "tern-herdr-picker:start?name=hp-0123&cwd=%2Fhome&space=" .. SPACE .. "&tab=" .. TAB,
	["name over 32 characters"] = "tern-herdr-picker:start?name=hp-" .. string.rep("a", 30)
		.. "&cwd=%2Fhome&space=" .. SPACE .. "&tab=" .. TAB,
	["name with a trailing ;"] = "tern-herdr-picker:start?name=" .. NAME .. "%3B&cwd=%2Fhome&space=" .. SPACE .. "&tab=" .. TAB,
	["space not sp<hex>"] = "tern-herdr-picker:start?name=" .. NAME .. "&cwd=%2Fhome&space=spxyz&tab=" .. TAB,
	["tab not tb<hex>"] = "tern-herdr-picker:start?name=" .. NAME .. "&cwd=%2Fhome&space=" .. SPACE .. "&tab=" .. SPACE,
	["no cwd on start"] = "tern-herdr-picker:start?name=" .. NAME .. "&space=" .. SPACE .. "&tab=" .. TAB,
	["empty cwd on start"] = "tern-herdr-picker:start?name=" .. NAME .. "&cwd=&space=" .. SPACE .. "&tab=" .. TAB,
	["cwd with a control character"] = "tern-herdr-picker:start?name=" .. NAME .. "&cwd=%2Fhome%07&space=" .. SPACE .. "&tab=" .. TAB,
	["run with ;"] = START .. "&run=claude%3Brm",
	["run with $()"] = START .. "&run=%24(id)",
	["run with a space"] = START .. "&run=claude%20--yolo",
	["empty run"] = START .. "&run=",
	["beside not a number"] = ATTACH .. "addr=abc&beside=7x",
	["parked not a number"] = ATTACH .. "addr=abc&parked=-1",
}

t.test("a link with a parameter of the wrong shape is bad", function()
	for what, url in BAD do
		t.eq(link.decode(url), { bad = true }, what)
	end
end)

t.test("a bad link keeps its win, so a window leaves another window's alone", function()
	t.eq(link.decode(ATTACH .. "addr=a%20b&win=1f"), { bad = true, win = "1f" })
	t.eq(link.decode(START .. "&run=%24(id)&win=2e"), { bad = true, win = "2e" })
	-- A token that isn't hex is no window's: bad, with the token, which no
	-- window issued.
	t.eq(link.decode(ATTACH .. "addr=abc&win=zz"), { bad = true, win = "zz" })
end)

t.test("unknown parameters are ignored", function()
	local l: Link.Link = { request = { kind = "attach", address = "abc" }, side = "right" }
	t.eq(link.decode(ATTACH .. "addr=abc&x=%3Brm&junk"), l)
	t.eq((link.decode(START .. "&parked=4") :: any).parked, nil, "a start has no parked pane")
end)

t.test("an hc that isn't an absolute path to hc or herdr-core is dropped, not run", function()
	for _, hc in {
		"hc",
		"relative/hc",
		"/usr/bin/sh",
		"/opt/hc-dev",
		"/usr/local/bin/hc;rm -rf ~",
		"/usr/local/bin/hc'",
		"/tmp/$(id)/hc",
		"/tmp/`id`/hc",
		"/tmp/a|b/hc",
		"/tmp/a%b/hc",
		"C:\\a&b\\hc.exe",
		"C:\\a^b\\hc.exe",
		"C:\\a!b\\hc.exe",
		"/tmp/a\nb/hc",
	} do
		local url = link.encode({ request = { kind = "attach", address = "abc" }, hc = hc, side = "right" })
		t.eq(link.decode(url), { request = { kind = "attach", address = "abc" }, side = "right" }, hc)
	end
end)

t.test("hc paths named hc, hc.exe, herdr-core or herdr-core.exe are kept", function()
	for _, hc in {
		"/usr/local/bin/hc",
		"/opt/herdr/herdr-core",
		"C:/Programs/hc.exe",
		"D:\\tools\\HERDR-CORE.EXE",
	} do
		local l: Link.Link = { request = { kind = "attach", address = "abc" }, hc = hc, side = "right" }
		t.eq(link.decode(link.encode(l)), l, hc)
	end
end)

t.test("a side other than down is right", function()
	t.eq((link.decode(ATTACH .. "addr=abc&beside=4&side=up") :: any).side, "right")
	t.eq((link.decode(ATTACH .. "addr=abc&beside=4&side=down") :: any).side, "down")
end)

t.done()
