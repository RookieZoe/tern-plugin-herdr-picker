--!strict
-- The command a Split runs, in one place: built for a request (attach a
-- Terminal, or start a new one and attach) and the shell that runs it, and
-- read back from a block as `tern ls` reports it. Both halves use it:
--
--   local split_command = require("./split_command")(tern)
--
-- host.luau hands `argv` to `tern split … --`; window.luau's link route hands
-- `line` to `cx.layout:split`, run by the Split's shell. Quoting, the idle mark
-- (OSC 7501), the `hp-<hex>` name and the sh/PowerShell split live here only.

export type Request =
	{ kind: "attach", address: string }
	| { kind: "start", name: string, cwd: string, space: string, tab: string, run: string? }

export type Shell = "sh" | "powershell"

-- A block as `tern ls --json` reports it; only these fields are read.
export type Block = { command: string?, args: { string }? }

-- What of `tern` this module uses (ADR 0002). The factory takes `any`: the
-- stub and Tern's `tern` are both wider than this, and table types don't
-- widen in both of Luau's solvers.
type Tern = {
	runtime: { os: string, jit: boolean },
	getenv: (name: string) -> string?,
	fs: { exists: (path: string) -> boolean },
}

return function(given: any)
	local tern: Tern = given
	local WINDOWS = tern.runtime.os == "windows"
	local HOME = tern.getenv("HOME") or tern.getenv("USERPROFILE") or ""

	local M = {}

	local function exists(path: string): boolean
		local ok, yes = pcall(tern.fs.exists, path)
		return ok and yes == true
	end

	-- `hc`'s path. The session daemon's PATH is the system default (no
	-- ~/.local/bin, no Homebrew), and a bare name that isn't found raises in
	-- tern.process.run, so look in the usual places. nil when there is none,
	-- except on Windows, where a bare `hc` is left to PowerShell to find.
	function M.hc_bin(): string?
		local override = tern.getenv("HC_BIN")
		if override and override ~= "" then
			return override
		end
		local lad = tern.getenv("LOCALAPPDATA") or ""
		for _, path in {
			if HOME ~= "" then HOME .. "/.local/bin/hc" else "",
			"/opt/homebrew/bin/hc",
			"/usr/local/bin/hc",
			if lad ~= "" then lad .. "/Programs/herdr-core/hc.exe" else "",
			if lad ~= "" then lad .. "/Programs/herdr-app/hc.exe" else "",
		} do
			if path ~= "" and exists(path) then
				return path
			end
		end
		return if WINDOWS then "hc" else nil
	end

	-- The shell a command for `hc` must be written for. A path names its
	-- host's kind (a remote host's `hc` from the link may not be this
	-- machine's); a bare name or a UNC path leaves it to this machine's os.
	function M.shell(hc: string): Shell
		if string.match(hc, "^%a:[\\/]") then
			return "powershell"
		elseif string.sub(hc, 1, 1) == "/" then
			return "sh"
		end
		return if WINDOWS then "powershell" else "sh"
	end

	-- The name a new Terminal gets from the block that starts it, `hp-` and 16
	-- hex digits of `hex`, so a Split can attach to it before `hc run`
	-- answers, and `attached` can tell it from the command line.
	function M.name(hex: string): string
		return "hp-" .. string.sub(hex, 1, 16)
	end

	-- Whether `s` is such a name: 8 hex digits or more, 32 characters at
	-- most (hc's `--name` limit). `attached` reads the same shape.
	function M.is_name(s: string): boolean
		return #s <= 32 and string.match(s, "^hp%-%x%x%x%x%x%x%x%x+$") ~= nil
	end

	-- `printf` marks the Split idle (OSC 7501) so closing it doesn't ask
	-- whether to end a running program; then `hc attach` takes it over.
	-- Args: $0 hc, $1 address.
	local SH_ATTACH = [[printf '\033]7501;state=idle\007'; exec "$0" attach "$1"]]

	-- New space / New tab, started by the Split itself: start the Terminal
	-- under the name the block chose, type the Agent CLI's command into it
	-- when there is one, mark the Split idle, attach. On `hc run` failure it
	-- waits for Enter, so the error stays readable, then exits 0: Tern keeps a
	-- block whose program failed open (and notifies), so Enter would not close it.
	-- Args: $0 hc, $1 name, $2 cwd, $3 space id, $4 tab id, $5 command or "".
	local SH_START = [[n="$1"
"$0" run --bg --keep --no-parent --name "$n" --cwd "$2" --label "herdr.space=$3" --label "herdr.tab=$4" >/dev/null || {
	printf '\nhc run failed; press Enter to close. '; read _; exit 0; }
[ -z "$5" ] || "$0" send "$n" "$5" >/dev/null
printf '\033]7501;state=idle\007'
exec "$0" attach "$n"]]

	-- A word as sh reads it: bare when plain, else single-quoted.
	local function sh_word(s: string): string
		if string.match(s, "^[%w%-_./=:@,+]+$") then
			return s
		end
		return "'" .. string.gsub(s, "'", "'\\''") .. "'"
	end

	-- A string literal as PowerShell reads it.
	local function ps_quote(s: string): string
		return "'" .. string.gsub(s, "'", "''") .. "'"
	end

	local PS_IDLE = "[Console]::Write([char]27+']7501;state=idle'+[char]7); "

	-- The same as one PowerShell command line. There's no `exec`: PowerShell
	-- stays the Split's process, and Tern honours its idle mark all the same.
	-- `&` calls a quoted path. Names, ids and addresses are plain words.
	local function ps_script(req: Request, hc: string): string
		local h = "& " .. ps_quote(hc)
		if req.kind == "attach" then
			return PS_IDLE .. h .. " attach " .. req.address
		end
		local line = h .. " run --bg --keep --no-parent --name " .. req.name .. " --cwd " .. ps_quote(req.cwd)
			.. " --label herdr.space=" .. req.space .. " --label herdr.tab=" .. req.tab .. " | Out-Null; "
			.. "if ($LASTEXITCODE -ne 0) { Read-Host 'hc run failed; press Enter to close' | Out-Null; exit 0 }; "
		if req.run then
			line ..= h .. " send " .. req.name .. " " .. ps_quote(req.run) .. " | Out-Null; "
		end
		return line .. PS_IDLE .. h .. " attach " .. req.name
	end

	-- The argv a Split runs for `req`, for `tern split … -- <argv>`.
	-- On Windows Tern runs a split's argv through the user's shell
	-- (`powershell.exe -c`), single-quoting every word with more than plain
	-- characters, so the script can't go to that shell itself: it goes to a
	-- second PowerShell as one argument.
	function M.argv(req: Request, hc: string, shell: Shell): { string }
		if shell == "powershell" then
			return { "powershell.exe", "-NoProfile", "-Command", ps_script(req, hc) }
		end
		if req.kind == "start" then
			return { "/bin/sh", "-c", SH_START, hc, req.name, req.cwd, req.space, req.tab, req.run or "" }
		end
		return { "/bin/sh", "-c", SH_ATTACH, hc, req.address }
	end

	-- The same command as one line, for the link route: Tern runs it with the
	-- Split's shell, sh-like on a POSIX host, PowerShell on Windows.
	function M.line(req: Request, hc: string, shell: Shell): string
		if shell == "powershell" then
			return ps_script(req, hc)
		end
		local words = {}
		for _, a in M.argv(req, hc, shell) do
			table.insert(words, sh_word(a))
		end
		return table.concat(words, " ")
	end

	-- The Terminal a block attaches to, from its command line as `tern ls`
	-- reports it: a command of this module's, or a typed `… hc attach <addr>`.
	-- nil for any other command.
	function M.attached(b: Block): string?
		local args: { string } = {}
		if type(b.args) == "table" then
			for _, a in b.args do
				if type(a) == "string" then
					table.insert(args, a)
				end
			end
		end
		-- Separate args: the address follows the script and hc.
		local i = table.find(args, SH_ATTACH)
		if i and args[i + 2] and string.match(args[i + 2], "^[%w_%-]+$") then
			return args[i + 2]
		end
		for _, line in { if type(b.command) == "string" then b.command else "", table.concat(args, " ") } do
			-- A Split that started its Terminal names it.
			local name = string.match(line, "%f[%w%-](hp%-%x%x%x%x%x%x%x%x+)")
			if name then
				return name
			end
			-- One line: the script's end (quoted, or bare when the args were
			-- joined as they are), then hc (quoted or bare, named anything)
			-- and the address, the last word.
			local after = string.match(line, "attach \"%$1\"'?(%s.*)$")
			-- Else a PowerShell command, `& '<hc>' attach <addr>` (its quotes
			-- doubled inside -Command '…'), or a typed `…hc attach <addr>`.
			local addr = after and string.match(after, "%S%s+'?([%w_%-]+)'?%s*$")
				or string.match(line, "&%s+'.-'%s+attach%s+([%w_%-]+)")
				or string.match(line, "hc%S*%s+attach%s+['\"]?([%w_%-]+)")
			if addr then
				return addr
			end
		end
		return nil
	end

	return M
end
