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

-- Link route: opens the Split a glimpse block ends with ---------------------

-- The command a Split runs (shared with the host half).
local split_command = require("./split_command")(tern)
-- The link the block sends, decoded (shared with the host half).
local Link = require("./link")
local link = Link(tern)

-- The `hc` the link route's command runs: the host's own path from the link
-- wins, since the command runs on the session's host, which in a remote
-- session isn't this machine; else the one found here.
local function hc_for(from_host: string?): string
	return from_host or split_command.hc_bin() or "hc"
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

tern.route.link(function(req_link: LinkRequest, cx: WindowCx): RouteDecision?
	local decoded = link.decode(req_link.url)
	if not decoded then
		return nil
	end
	-- Another window's block: that window opens the pane. (A block from
	-- before 0.5.9 sends no token.)
	local win = decoded.win
	if win then
		if not sent[win] then
			return { handled = true }
		end
		sent[win] = nil
	end
	if (decoded :: Link.Bad).bad then
		cx:toast("error", t("error.bad_link"), req_link.url)
		return { handled = true }
	end
	local l = decoded :: Link.Link
	local req = l.request
	local address = if req.kind == "start" then req.name else req.address
	local hc = hc_for(l.hc)
	local command = split_command.line(req, hc, split_command.shell(hc))
	-- A glimpse block names the pane to open beside (this window's id); a
	-- block in a split is replaced, by splitting it before it closes.
	local beside = l.beside
	local info = if beside then cx.session:pane(beside) else nil
	local target, side: Dir = nil, "right"
	if beside and info and not info.parked then
		target = beside
		side = l.side
	else
		target = herdr_block(cx, req_link.pane) or cx.session:focused() or req_link.pane
	end
	local pane = cx.layout:split(target :: number, side, {
		command = command,
		cwd = if req.kind == "start" then req.cwd else l.cwd,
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
