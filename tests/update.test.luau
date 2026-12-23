--!strict
-- The plugin's own updates: what counts as newer, when to look, which copy
-- updates itself, and the command that installs a Release.
local t = require("./lib/test")
local stub = require("./lib/tern_stub")
local Update = require("../plugin/update")
local update = Update(stub())

t.test("the manifest's version, not another key's", function()
	t.eq(update.version('schema = 1\nmin_version = "9"\nversion = "0.5.12-dev"\n'), "0.5.12-dev")
	t.eq(update.version('version = "1.2.3"'), "1.2.3")
	t.eq(update.version("schema = 1\n"), nil)
end)

t.test("only a plain x.y.z tag is a Release", function()
	t.eq(update.parse_latest('{"tag_name":"v0.5.13","name":"x"}'), "0.5.13")
	for _, body in { '{"tag_name":"v0.5.13; rm"}', '{"tag_name":"0.5.13"}', '{"tag_name":"v0.6.0-rc1"}', '{"message":"rate limit"}', "<html>", "" } do
		t.eq(update.parse_latest(body), nil, body)
	end
end)

t.test("newer compares numbers, and a -dev build is older than its Release", function()
	for _, c in {
		{ "0.5.13", "0.5.12", true },
		{ "0.5.10", "0.5.9", true },
		{ "1.0.0", "0.9.9", true },
		{ "0.5.12", "0.5.12", false },
		{ "0.5.11", "0.5.12", false },
		{ "0.5.12", "0.5.12-dev", true },
		{ "0.5.11", "0.5.12-dev", false },
		{ "nope", "0.5.12", false },
		{ "0.5.12", "nope", false },
	} :: { { any } } do
		t.eq(update.newer(c[1], c[2]), c[3], c[1] .. " over " .. c[2])
	end
end)

t.test("an installed copy looks; a linked checkout or a turned-off one doesn't", function()
	t.eq(update.enabled("/Users/me/Library/Application Support/Tern/plugins/herdr-picker"), true)
	t.eq(update.enabled("C:\\Users\\me\\AppData\\Roaming\\Tern\\plugins\\herdr-picker"), true)
	t.eq(update.enabled("/Users/me/code/herdr-picker/plugin"), false)
	local off = Update(stub({ env = { HERDR_PICKER_UPDATE_CHECK = "0" } }))
	t.eq(off.enabled("/x/plugins/herdr-picker"), false)
end)

t.test("it looks once a day", function()
	local seen = { at = 1000000, latest = "0.5.12" }
	t.eq(update.due(nil, 1000000), true)
	t.eq(update.due(seen, 1000000 + 86399), false)
	t.eq(update.due(seen, 1000000 + 86400), true)
	t.eq(update.due(seen, 999999), true, "a clock set back")
	t.eq(update.seen(seen), seen)
	t.eq(update.seen({ at = "x" }), nil)
	t.eq(update.seen(nil), nil)
end)

t.test("the Release is installed in a tab from its own tag; not in place on Windows", function()
	local argv = update.argv("/bin/tern", "0.5.13", { doing = "a", done = "b", failed = "c" })
	t.eq({ argv[1], argv[2], argv[3], argv[6] }, { "/bin/tern", "new", "tab", "/bin/sh" })
	t.eq({ argv[9], argv[10] }, {
		"/bin/tern",
		"https://github.com/RookieZoe/tern-plugin-herdr-picker/archive/refs/tags/v0.5.13.tar.gz",
	})
	t.eq(update.in_place(), true)
	t.eq(Update(stub({ os = "windows" })).in_place(), false)
end)

t.done()
