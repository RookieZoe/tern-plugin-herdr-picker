--!strict
-- A stand-in for Tern's `tern` global, covering what pure shared modules
-- touch: `runtime.os`, `getenv` and `json`. Each call makes a fresh one:
--
--   stub()                                  macOS, HOME=/Users/me
--   stub({ os = "windows" })                USERPROFILE=C:\Users\me
--   stub({ os = "linux", env = { HOME = "/home/me" } })
--
-- `env` replaces the default environment for that os entirely.

local json = require("./json")

type Opts = { os: string?, env: { [string]: string }? }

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

	return {
		runtime = { os = os, jit = false },
		getenv = function(name: string): string?
			return env[name]
		end,
		json = json,
	}
end
