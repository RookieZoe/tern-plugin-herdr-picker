--!strict
-- Folder paths as the Herdr block shows and reads them, for this host's os
-- and home folder:
--
--   local paths = require("./paths")(tern)
--   paths.short_path("/Users/me/x")   --> "~/x"

type Tern = {
	runtime: { os: string },
	getenv: (name: string) -> string?,
	fs: { list: (path: string) -> { string } },
}

return function(given: any)
	local tern: Tern = given
	local WINDOWS = tern.runtime.os == "windows"
	local HOME = tern.getenv("HOME") or tern.getenv("USERPROFILE") or ""

	local P = {}

	P.windows = WINDOWS
	P.home = HOME -- "" when unknown

	-- "/Users/me/x" → "~/x".
	function P.short_path(p: string): string
		if HOME == "" then
			return p
		end
		local head = string.sub(p, 1, #HOME)
		local same = if WINDOWS then string.lower(head) == string.lower(HOME) else head == HOME
		if same then
			local rest = string.sub(p, #HOME + 1)
			if rest == "" or string.match(rest, "^[/\\]") then
				return "~" .. rest
			end
		end
		return p
	end

	function P.expand_home(p: string): string
		if string.sub(p, 1, 1) ~= "~" then
			return p
		end
		local rest = string.sub(p, 2)
		if rest ~= "" and not string.match(rest, "^[/\\]") then
			return p
		end
		return if HOME ~= "" then HOME .. rest else p
	end

	function P.is_dir(path: string): boolean
		return (pcall(tern.fs.list, path))
	end

	function P.join(dir: string, name: string): string
		if string.match(dir, "[/\\]$") then
			return dir .. name
		end
		return dir .. "/" .. name
	end

	-- "/a/b" → "/a", "/a" → "/", "C:\a" → "C:\"; nil at a root.
	function P.parent(dir: string): string?
		local trimmed = string.gsub(dir, "[/\\]+$", "")
		local head = string.match(trimmed, "^(.*[/\\])[^/\\]+$")
		if not head then
			return nil
		end
		if head == "/" or string.match(head, "^%a:[/\\]$") then
			return head
		end
		return (string.gsub(head, "[/\\]+$", ""))
	end

	-- Windows: "C:\" and the like, where ".." leads to the drive list.
	function P.is_drive_root(dir: string): boolean
		return WINDOWS and string.match(dir, "^%a:[/\\]?$") ~= nil
	end

	-- What a typed path means: "~" expanded, and on Windows "D:" as "D:\".
	function P.typed_path(q: string): string
		if WINDOWS and string.match(q, "^%a:$") then
			return q .. "\\"
		end
		return P.expand_home(q)
	end

	-- Whether a query is a path to go to rather than a name to filter by.
	function P.looks_like_path(q: string): boolean
		return string.match(q, "^[/~]") ~= nil or string.match(q, "^%a:[/\\]") ~= nil
			or (WINDOWS and string.match(q, "^%a:$") ~= nil)
	end

	return P
end
