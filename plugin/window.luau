--!strict
-- Herdr Picker, window half: the command that opens the host half's block
-- (`herdr-picker.herdr`, see host.luau) as a glimpse over the tab, and the
-- `tern-herdr-picker:` link route that opens the pane it ends with.
--
--   Herdr: open     (⌘⇧H; Ctrl+Alt+H on Linux and Windows)
--
-- The block offers open a pane / new space / new tab; the pane it ends with
-- opens beside the pane that had the focus, on its right (Enter) or below it
-- (Shift+Enter). Users rebind the key in settings.json `keybinds`
-- (plugin.herdr-picker.open).

local KIND = "herdr-picker.herdr"
local MAC = tern.runtime.os == "macos" or tern.runtime.os == "ios"
local t = tern.i18n.t -- messages from locales/<lang>.toml

-- The default key per platform. On a Mac, ⌘⇧H. Elsewhere `cmd` would be the
-- Windows/Super key, and Tern's Linux/Windows preset already binds
-- Ctrl+Shift+H (a plugin key the preset binds is dropped), so Ctrl+Alt+H,
-- free there.
local KEY = if MAC then "cmd+shift+h" else "ctrl+alt+h"

-- Tokens of the Herdr blocks this window opened. The block's link reaches
-- every window attached to its host (`cx:open` from a process callback, not
-- from an event, goes to all of them, a remote client on another machine
-- included, and they may share the window key ""), so the link carries the
-- token back (`win=`) and only the window holding it opens the pane.
local sent: { [string]: boolean } = {}

local function new_token(): string
	local tok = string.format("%x", math.floor(tern.now() * 1000))
	sent[tok] = true
	return tok
end

-- With no pane to open beside (an empty session, e.g. a remote host's with
-- no blocks yet), or when the glimpse can't open: in a tab of its own, which
-- the pane it ends with replaces.
local function open_tab(cx: WindowCx)
	local ok, pane = pcall(function()
		return cx:new_block(KIND, { "mode=home", "win=" .. new_token() }, "tab", { focus = true })
	end)
	if not ok then
		cx:toast("error", t("error.cant_open_block"), tostring(pane))
	elseif not pane then
		cx:toast("error", t("error.not_installed"), t("error.not_installed_hint"))
	end
end

-- The block floats over the whole tab ("glimpse"); the pane it ends with
-- opens beside the pane that had the focus. That pane's id is this window's,
-- which a remote host numbers differently, so the block hands it back in its
-- link (`beside=`) and the link route below splits it.
local function open(cx: WindowCx)
	local focused = cx.session:focused()
	if not focused then
		open_tab(cx)
		return
	end
	local args = { "mode=home", "beside=" .. tostring(focused), "win=" .. new_token() }
	local ok, pane = pcall(function()
		return cx:new_block(KIND, args, "glimpse", { focus = true })
	end)
	if not ok then
		open_tab(cx)
	elseif not pane then
		cx:toast("error", t("error.not_installed"), t("error.not_installed_hint"))
	end
end

-- The palette row. Registered again when Tern's language changes, so its
-- title follows it; that time without keys, which would bind again.
local function command(keys: boolean)
	tern.command({
		id = "open",
		title = t("command.open"),
		icon = "terminal",
		keys = if keys then { KEY } else nil,
		run = open,
	})
end

command(true)
tern.on("locale", function(_ev: LocaleEvent, _cx: WindowCx)
	command(false)
end)

-- Link route fallback ------------------------------------------------------

local function quote(s: string): string
	return "'" .. string.gsub(s, "'", "'\\''") .. "'"
end

local function hc_bin(): string
	local override = tern.getenv("HC_BIN")
	if override and override ~= "" then
		return override
	end
	local home = tern.getenv("HOME") or ""
	local lad = tern.getenv("LOCALAPPDATA") or ""
	for _, path in {
		if home ~= "" then home .. "/.local/bin/hc" else "",
		if lad ~= "" then lad .. "/Programs/herdr-core/hc.exe" else "",
		if lad ~= "" then lad .. "/Programs/herdr-app/hc.exe" else "",
		"/opt/homebrew/bin/hc",
		"/usr/local/bin/hc",
	} do
		if path ~= "" and tern.fs.exists(path) then
			return path
		end
	end
	return "hc"
end

-- The host's `hc` path from the link, if it looks like one: absolute, named
-- hc, hc.exe or herdr-core, and free of quotes and shell metacharacters. The
-- link can be any text a program printed, so nothing else is run.
local function host_hc(path: string?): string?
	if not path or path == "" or string.find(path, "[%c'\"`$;&|<>%%!^]") then
		return nil
	end
	if not (string.match(path, "^/") or string.match(path, "^%a:[\\/]")) then
		return nil
	end
	local name = string.lower(string.match(path, "([^\\/]+)$") or "")
	if name == "hc" or name == "hc.exe" or name == "herdr-core" or name == "herdr-core.exe" then
		return path
	end
	return nil
end

-- `hc attach <address>` as the host's shell runs it. The command runs on the
-- session's host, which in a remote session isn't this machine, so the host's
-- own `hc` path (from the link) wins over the one found here.
local IDLE_ATTACH = [[printf '\033]7501;state=idle\007'; exec "$0" attach "$1"]]

local function attach_command(address: string, from_host: string?): string
	local bin = from_host or hc_bin()
	local windows_path = string.match(bin, "^%a:[\\/]") ~= nil
		or (from_host == nil and tern.runtime.os == "windows")
	if not windows_path then
		-- As the host half's splits run it: mark the pane idle first, so
		-- closing it doesn't ask to end hc (host.luau IDLE_ATTACH).
		return "/bin/sh -c " .. quote(IDLE_ATTACH) .. " " .. quote(bin) .. " " .. address
	end
	-- A quoted program name is not callable in PowerShell without `&`.
	if from_host or string.find(bin, "%s") then
		bin = "& " .. quote(bin)
	end
	return bin .. " attach " .. address
end

-- New space / New tab, started by the pane it opens: the block sends its
-- link while it handles the key or click, so only this window gets it, and
-- `hc run` can't have answered by then. The pane starts the terminal under a
-- name (`hp-<hex>`) the block chose, types the Agent CLI's command into it
-- when there is one, then attaches. Args: hc, name, cwd, space, tab, command.
local START = [[n="$1"
"$0" run --bg --keep --no-parent --name "$n" --cwd "$2" --label "herdr.space=$3" --label "herdr.tab=$4" >/dev/null || {
	printf '\nhc run failed; press Enter to close. '; read _; exit 1; }
[ -z "$5" ] || "$0" send "$n" "$5" >/dev/null
printf '\033]7501;state=idle\007'
exec "$0" attach "$n"]]

local function ps_quote(s: string): string
	return "'" .. string.gsub(s, "'", "''") .. "'"
end

type Start = { name: string, cwd: string, space: string, tab: string, run: string? }

-- The link's start parameters, or nil when any is malformed: they go into a
-- command line, so each must have the exact shape the block makes.
local function start_params(params: { [string]: string }): Start?
	local name, space, tab = params.name or "", params.space or "", params.tab or ""
	local run, cwd = params.run, params.cwd or ""
	if not string.match(name, "^hp%-%x+$") or #name > 32 then
		return nil
	end
	if not string.match(space, "^sp%x+$") or not string.match(tab, "^tb%x+$") then
		return nil
	end
	if run and not string.match(run, "^[%w%-_]+$") then
		return nil
	end
	if cwd == "" or string.find(cwd, "[%c]") then
		return nil
	end
	return { name = name, cwd = cwd, space = space, tab = tab, run = run }
end

local function start_command(st: Start, from_host: string?): string
	local bin = from_host or hc_bin()
	local windows_path = string.match(bin, "^%a:[\\/]") ~= nil
		or (from_host == nil and tern.runtime.os == "windows")
	if not windows_path then
		return "/bin/sh -c " .. quote(START) .. " " .. quote(bin) .. " " .. st.name .. " "
			.. quote(st.cwd) .. " " .. st.space .. " " .. st.tab .. " " .. quote(st.run or "")
	end
	-- One PowerShell line, run by the pane's shell as attach_command's is.
	local h = "& " .. ps_quote(bin)
	local line = h .. " run --bg --keep --no-parent --name " .. st.name .. " --cwd " .. ps_quote(st.cwd)
		.. " --label herdr.space=" .. st.space .. " --label herdr.tab=" .. st.tab .. " | Out-Null; "
		.. "if ($LASTEXITCODE -ne 0) { Read-Host 'hc run failed; press Enter to close' | Out-Null; exit 1 }; "
	if st.run then
		line ..= h .. " send " .. st.name .. " " .. st.run .. " | Out-Null; "
	end
	return line .. "[Console]::Write([char]27+']7501;state=idle'+[char]7); " .. h .. " attach " .. st.name
end

local function urldecode(s: string): string
	return (string.gsub(s, "%%(%x%x)", function(h)
		return string.char(tonumber(h, 16) :: number)
	end))
end

local function query_params(url: string): { [string]: string }
	local out: { [string]: string } = {}
	local q = string.match(url, "%?(.*)$") or ""
	for k, v in string.gmatch(q, "([^&=]+)=([^&]*)") do
		out[k] = urldecode(v)
	end
	return out
end

-- The Herdr block that sent the link, found by its kind, not by a pane id:
-- the host half only knows the host's ids, and a window numbers a remote
-- host's panes its own way, so a host id could name an unrelated local pane.
-- The link's own pane first, then a focused Herdr block, then one in the
-- focused tab, then any.
local function herdr_block(cx: WindowCx, link_pane: number): number?
	local info = cx.session:pane(link_pane)
	if info and info.block == KIND then
		return link_pane
	end
	local focused = cx.session:focused()
	local focused_tab = if focused then cx.session:tab_of(focused) else nil
	local in_tab, any
	for _, p in cx.session:panes() do
		if p.block == KIND and not p.parked then
			if p.focused then
				return p.pane
			end
			if focused_tab and p.tab == focused_tab then
				in_tab = in_tab or p.pane
			end
			any = any or p.pane
		end
	end
	return in_tab or any
end

tern.route.link(function(link: LinkRequest, cx: WindowCx): RouteDecision?
	local action = string.match(link.url, "^tern%-herdr%-picker:(%a+)%?")
	if action ~= "attach" and action ~= "start" then
		return nil
	end
	local params = query_params(link.url)
	-- Another window's block: that window opens the pane. (A block from
	-- before 0.5.9 sends no token.)
	if params.win then
		if not sent[params.win] then
			return { handled = true }
		end
		sent[params.win] = nil
	end
	local command: string
	local address: string
	if action == "start" then
		local st = start_params(params)
		if not st then
			cx:toast("error", t("error.bad_link"), link.url)
			return { handled = true }
		end
		command = start_command(st, host_hc(params.hc))
		address = st.name
	else
		local addr = params.addr
		if not addr or not string.match(addr, "^[%w%-_]+$") then
			cx:toast("error", t("error.bad_link"), link.url)
			return { handled = true }
		end
		command = attach_command(addr, host_hc(params.hc))
		address = addr
	end
	-- A glimpse block names the pane to open beside (this window's id); a
	-- block in a split is replaced, by splitting it before it closes.
	local beside = tonumber(params.beside or "")
	local info = if beside then cx.session:pane(beside) else nil
	local target, side: Dir = nil, "right"
	if beside and info and not info.parked then
		target = beside
		side = if params.side == "down" then "down" else "right"
	else
		target = herdr_block(cx, link.pane) or cx.session:focused() or link.pane
	end
	local pane = cx.layout:split(target :: number, side, {
		command = command,
		cwd = if params.cwd and params.cwd ~= "" then params.cwd else nil,
	})
	if not pane then
		cx:toast("error", t("error.cant_open", { address = address }))
	elseif info then
		-- The glimpse closing may hand the focus back to `beside`.
		cx.layout:focus(pane)
		tern.timer(150, function(c: WindowCx?)
			if c then
				pcall(function()
					c.layout:focus(pane)
				end)
			end
		end)
	end
	return { handled = true }
end)
