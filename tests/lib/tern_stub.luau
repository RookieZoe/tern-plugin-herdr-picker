--!strict
-- A stand-in for Tern's `tern` global, covering what pure shared modules
-- touch: `runtime.os`, `getenv`, `json`, `i18n.t`, `fs.exists` and
-- `fs.list`. Each call makes a fresh one:
--
--   stub()                                  macOS, HOME=/Users/me
--   stub({ os = "windows" })                USERPROFILE=C:\Users\me
--   stub({ os = "linux", env = { HOME = "/home/me" } })
--   stub({ files = { "/opt/homebrew/bin/hc" } })
--   stub({ dirs = { ["/Users/me"] = { "code" }, ["/Users/me/code"] = {} } })
--
-- `env` replaces the default environment for that os entirely. `files` are
-- the paths `fs.exists` finds; none by default. `dirs` are the folders
-- `fs.list` lists, with their entries; it raises on any other path.
-- `i18n.t` returns the key, then its args sorted, as `key{a=1,b=x}`, so a
-- test can see which message was asked for and with what.

local json = require("./json")

type Opts = { os: string?, env: { [string]: string }?, files: { string }?, dirs: { [string]: { string } }? }

local DEFAULT_ENV: { [string]: { [string]: string } } = {
	macos = { HOME = "/Users/me" },
	ios = { HOME = "/Users/me" },
	linux = { HOME = "/home/me" },
	windows = { USERPROFILE = "C:\\Users\\me", LOCALAPPDATA = "C:\\Users\\me\\AppData\\Local" },
}

return function(opts: Opts?)
	local o: Opts = opts or {}
	local os = o.os or "macos"
	local env = o.env or DEFAULT_ENV[os] or {}
	local files: { [string]: boolean } = {}
	for _, f in o.files or {} do
		files[f] = true
	end
	local dirs: { [string]: { string } } = o.dirs or {}

	return {
		runtime = { os = os, jit = false },
		getenv = function(name: string): string?
			return env[name]
		end,
		json = json,
		i18n = {
			t = function(key: string, args: { [string]: any }?): string
				if not args then
					return key
				end
				local parts: { string } = {}
				for k, v in args do
					table.insert(parts, k .. "=" .. tostring(v))
				end
				table.sort(parts)
				return key .. "{" .. table.concat(parts, ",") .. "}"
			end,
		},
		fs = {
			exists = function(path: string): boolean
				return files[path] == true
			end,
			list = function(path: string): { string }
				local entries = dirs[path]
				if not entries then
					error("not a folder: " .. path)
				end
				return table.clone(entries)
			end,
		},
	}
end
