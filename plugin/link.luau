--!strict
-- The `tern-herdr-picker:` link, the only protocol between the halves, in one
-- place: host.luau encodes the request its block ends with, window.luau's link
-- route decodes it and opens the Split. Both halves use it:
--
--   local link = require("./link")(tern)
--
-- The link can be any text a program printed, and the route builds a command
-- line from what decode returns, so decode refuses every parameter of the
-- wrong shape. Only encoding and decoding live here: when the link is sent
-- (`cx:open` from a key or click handler) is the host half's business.

local SplitCommand = require("./split_command")

-- A Split request in transit.
export type Link = {
	request: SplitCommand.Request,
	cwd: string?, -- attach only: the Split's folder (start keeps its own in request.cwd)
	hc: string?, -- the host's `hc` path; the Split's command runs on the host
	beside: number?, -- the window's own pane id to open beside
	side: "right" | "down",
	win: string?, -- the token of the window that opened the block
	parked: number?, -- attach only: the parked pane already on the Terminal, to bring back instead of a Split
}

-- A link of this protocol with a parameter of the wrong shape. `win` is kept
-- as it came, so a window still leaves another window's link alone; a
-- malformed token is no window's, so every window leaves that link alone.
export type Bad = { bad: true, win: string? }

local PREFIX = "tern-herdr-picker:"

-- Reads nothing of `tern` itself, so it needs no narrow type (ADR 0002):
-- it only builds the Split command module with it.
return function(tern: any)
	local split_command = SplitCommand(tern)

	local M = {}

	local function enc(s: string): string
		return (string.gsub(s, "[^%w%-%._~]", function(c)
			return string.format("%%%02X", string.byte(c))
		end))
	end

	local function dec(s: string): string
		return (string.gsub(s, "%%(%x%x)", function(h)
			return string.char(tonumber(h, 16) :: number)
		end))
	end

	function M.encode(l: Link): string
		local req = l.request
		local parts: { string } = {}
		local function add(k: string, v: string?)
			if v then
				table.insert(parts, k .. "=" .. enc(v))
			end
		end
		local action
		if req.kind == "attach" then
			action = "attach"
			add("addr", req.address)
			add("cwd", l.cwd)
			add("parked", if l.parked then tostring(l.parked) else nil)
		else
			action = "start"
			add("name", req.name)
			add("cwd", req.cwd)
			add("space", req.space)
			add("tab", req.tab)
		end
		add("hc", l.hc)
		if l.beside then
			add("beside", tostring(l.beside))
			add("side", l.side)
		end
		add("win", l.win)
		if req.kind == "start" then
			add("run", req.run)
		end
		return PREFIX .. action .. "?" .. table.concat(parts, "&")
	end

	-- A plain word: an address or an Agent CLI's bare command name.
	local function is_word(s: string?): boolean
		return s ~= nil and string.match(s, "^[%w%-_]+$") ~= nil
	end

	local function attach_request(p: { [string]: string }): SplitCommand.Request?
		local addr = p.addr
		if not addr or not is_word(addr) then
			return nil
		end
		return { kind = "attach", address = addr }
	end

	-- Each parameter must have the exact shape the block makes.
	local function start_request(p: { [string]: string }): SplitCommand.Request?
		local name, space, tab, cwd, run = p.name or "", p.space or "", p.tab or "", p.cwd or "", p.run
		if not split_command.is_name(name) then
			return nil
		end
		if not string.match(space, "^sp%x+$") or not string.match(tab, "^tb%x+$") then
			return nil
		end
		if run and not is_word(run) then
			return nil
		end
		if cwd == "" or string.find(cwd, "%c") then
			return nil
		end
		return { kind = "start", name = name, cwd = cwd, space = space, tab = tab, run = run }
	end

	-- The host's `hc` path, if it looks like one: absolute, named hc, hc.exe,
	-- herdr-core or herdr-core.exe, and free of quotes and shell
	-- metacharacters. Else nil, and the window uses the `hc` it finds itself.
	local function host_hc(path: string?): string?
		if not path or path == "" or string.find(path, "[%c'\"`$;&|<>%%!^]") then
			return nil
		end
		if not (string.match(path, "^/") or string.match(path, "^%a:[\\/]")) then
			return nil
		end
		local base = string.lower(string.match(path, "([^\\/]+)$") or "")
		if base == "hc" or base == "hc.exe" or base == "herdr-core" or base == "herdr-core.exe" then
			return path
		end
		return nil
	end

	-- The link's request, or Bad when a parameter has the wrong shape, or nil
	-- when `url` isn't a link of this protocol. Unknown parameters are ignored.
	function M.decode(url: string): Link | Bad | nil
		if string.sub(url, 1, #PREFIX) ~= PREFIX then
			return nil
		end
		local action, query = string.match(string.sub(url, #PREFIX + 1), "^(%a+)%?(.*)$")
		if action ~= "attach" and action ~= "start" then
			return nil
		end
		local p: { [string]: string } = {}
		for k, v in string.gmatch(query :: string, "([^&=]+)=([^&]*)") do
			p[k] = dec(v :: string)
		end
		local win: string? = p.win
		if win and not string.match(win, "^%x+$") then
			win = nil
		end
		local bad: Bad = { bad = true, win = p.win }
		if p.win and not win then
			return bad
		end
		for _, id in { p.beside or "0", p.parked or "0" } do
			if not string.match(id, "^%d+$") then
				return bad
			end
		end
		local req = if action == "start" then start_request(p) else attach_request(p)
		if not req then
			return bad
		end
		local cwd: string? = if action == "attach" and p.cwd ~= "" then p.cwd :: string? else nil
		local l: Link = {
			request = req,
			cwd = cwd,
			hc = host_hc(p.hc),
			beside = if p.beside then tonumber(p.beside) else nil,
			side = if p.side == "down" then "down" else "right",
			win = win,
			parked = if action == "attach" and p.parked then tonumber(p.parked) else nil,
		}
		return l
	end

	return M
end
