--!strict
-- The setup itself: a shared module written as a factory, `module(tern)`,
-- loads with the luau CLI's own require and sees the tern stub it's built with.
local t = require("./lib/test")
local stub = require("./lib/tern_stub")
local platform = require("./fixtures/platform")

t.test("a factory module sees the os its stub was made with", function()
	t.eq(platform(stub({ os = "windows" })).home(), "C:\\Users\\me")
	t.eq(platform(stub({ os = "macos" })).home(), "/Users/me")
end)

t.test("a factory module reads the stub's environment", function()
	local p = platform(stub({ os = "macos", env = { HOME = "/home/zoe" } }))
	t.eq(p.home(), "/home/zoe")
end)

t.done()
