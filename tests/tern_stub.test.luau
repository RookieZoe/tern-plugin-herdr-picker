--!strict
-- The stub's json follows tern.d.luau's `tern.json`, so tests that feed
-- `hc` output through it see what the plugin sees in Tern.
local t = require("./lib/test")
local stub = require("./lib/tern_stub")

local json = stub().json

t.test("decode reads objects, arrays, strings, numbers and booleans", function()
	local doc = json.decode('{"panes": [{"addr": "w1:2", "n": 3, "ok": true, "x": -1.5e2}], "s": "a\\"b\\u00e9\\n"}')
	t.eq(doc, { panes = { { addr = "w1:2", n = 3, ok = true, x = -150 } }, s = 'a"bé\n' })
end)

t.test("decode drops null object members and keeps null array items as json.null", function()
	local doc = json.decode('{"a": null, "b": [1, null, 2]}')
	t.eq(doc.a, nil)
	t.eq(#doc.b, 3)
	t.eq(doc.b[2], json.null)
end)

t.test("decode raises on malformed text", function()
	t.raises(function()
		json.decode('{"a": ')
	end)
	t.raises(function()
		json.decode("[1, 2] extra")
	end)
end)

t.test("decode joins a surrogate pair and refuses a broken one", function()
	t.eq(json.decode('"\\ud83d\\ude00"'), "😀")
	t.raises(function()
		json.decode('"\\ud800\\u0041"')
	end)
	t.raises(function()
		json.decode('"\\udc00"')
	end)
end)

t.test("decode refuses what JSON's grammar doesn't allow", function()
	for _, bad in { "01", "1.", "-", "1e", ".5", '"a\nb"' } do
		t.raises(function()
			json.decode(bad)
		end)
	end
	t.eq(json.decode("-0.5e+2"), -50)
end)

t.test("encode writes the shortest form that reads back the same number", function()
	t.eq(json.encode(0.1), "0.1")
	t.eq(json.encode(1 / 3), "0.3333333333333333")
end)

t.test("encode writes 1..n tables as arrays, others as objects with sorted keys", function()
	t.eq(json.encode({ b = { 1, "two", true }, a = json.null }), '{"a":null,"b":[1,"two",true]}')
	t.eq(json.encode('q"\\\n\1'), '"q\\"\\\\\\n\\u0001"')
	t.eq(json.encode(2.5), "2.5")
end)

t.test("encode writes an empty table as {} unless json.array tagged it", function()
	t.eq(json.encode({}), "{}")
	t.eq(json.encode(json.array()), "[]")
	t.eq(json.encode({ xs = json.decode("[]") }), '{"xs":[]}')
end)

t.done()
