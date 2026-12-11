--!strict
-- A stand-in for Tern's `tern` global, covering what pure shared modules
-- touch: `runtime.os`, `getenv`, `json` and `fs.exists`. Each call makes a
-- fresh one:
--
--   stub()                                  macOS, HOME=/Users/me
--   stub({ os = "windows" })                USERPROFILE=C:\Users\me
--   stub({ os = "linux", env = { HOME = "/home/me" } })
--   stub({ files = { "/opt/homebrew/bin/hc" } })
--
-- `env` replaces the default environment for that os entirely. `files` are
-- the paths `fs.exists` finds; none by default.

local json = require("./json")

type Opts = { os: string?, env: { [string]: string }?, files: { string }? }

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

	return {
		runtime = { os = os, jit = false },
		getenv = function(name: string): string?
			return env[name]
		end,
		json = json,
		fs = {
			exists = function(path: string): boolean
				return files[path] == true
			end,
		},
	}
end
