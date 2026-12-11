--!strict
-- Folder paths as the Herdr block shows and reads them, on macOS and Windows.
local t = require("./lib/test")
local stub = require("./lib/tern_stub")
local Paths = require("../plugin/paths")

local mac = Paths(stub())
local win = Paths(stub({ os = "windows" }))

t.test("short_path writes the home folder as ~, only at a folder boundary", function()
	t.eq(mac.short_path("/Users/me/code"), "~/code")
	t.eq(mac.short_path("/Users/me"), "~")
	t.eq(mac.short_path("/Users/meg"), "/Users/meg")
	t.eq(win.short_path("c:\\users\\me\\code"), "~\\code")
end)

t.test("parent climbs to the root and stops there", function()
	t.eq(mac.parent("/a/b"), "/a")
	t.eq(mac.parent("/a/b/"), "/a")
	t.eq(mac.parent("/a"), "/")
	t.eq(mac.parent("/"), nil)
	t.eq(win.parent("C:\\a"), "C:\\")
	t.eq(win.parent("C:\\"), nil)
end)

t.test("typed paths: ~ expands, and on Windows a bare drive is its root", function()
	t.eq(mac.typed_path("~/x"), "/Users/me/x")
	t.eq(mac.typed_path("~x"), "~x")
	t.eq(win.typed_path("D:"), "D:\\")
	t.eq(mac.looks_like_path("D:"), false)
	t.eq(win.looks_like_path("D:"), true)
	t.eq(mac.looks_like_path("web"), false)
end)

t.test("a drive root is one only on Windows", function()
	t.eq(win.is_drive_root("C:\\"), true)
	t.eq(win.is_drive_root("C:\\a"), false)
	t.eq(mac.is_drive_root("C:\\"), false)
end)

t.test("is_dir asks fs.list", function()
	local p = Paths(stub({ dirs = { ["/x"] = {} } }))
	t.eq(p.is_dir("/x"), true)
	t.eq(p.is_dir("/y"), false)
	t.eq(p.join("/x", "a"), "/x/a")
	t.eq(p.join("/", "a"), "/a")
end)

t.done()
