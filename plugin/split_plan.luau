--!strict
-- What the block does on Enter, decided in one place: a pure function of
-- what was asked (attach a Terminal, or start one) and what this host has.
-- host.luau carries the plan out:
--
--   local split_plan = require("./split_plan")(tern)
--
-- One way to open a Split: its command (split_command) attaches, or starts
-- the Terminal and attaches. Only who splits differs. In a glimpse the window
-- does, from a link sent while the key or click is being handled: sent later,
-- from a process callback, it would reach every window attached to this host
-- (docs/tern-plugin-findings.md), so a glimpse's plan never waits on anything
-- and judges "already open" by the list's own `tern ls`. In a block of its
-- own, `tern split <target>` splits it, which doesn't broadcast, so an attach
-- asks `tern ls` afresh first.

local SplitCommand = require("./split_command")
local TerminalList = require("./terminal_list")

export type Intent =
	{ kind: "attach", address: string, cwd: string }
	| { kind: "start", dir: string, space: string?, command: string? }

export type Env = {
	hc: string?, -- this host's hc
	tern: string?, -- this host's `tern` CLI
	ids: string?, -- 64 random hex digits for a start's space id, tab id and name
	beside: number?, -- glimpse: the window's own pane id to open beside
	side: "right" | "down",
	win: string?, -- glimpse: the token of the window that opened the block
	target: string, -- a block of its own: the pane `tern split` splits
	attached: { [string]: TerminalList.Attached }, -- address → the block running `hc attach` on it
	fresh: boolean, -- `attached` comes from a `tern ls` asked after Enter
}

-- `toast` message and hint are locale keys. `refresh`: ask `tern ls` afresh
-- and plan again with it as `attached`, `fresh` set. `unpark`: bring the parked
-- block back in a tab of its own, which also focuses it.
export type Plan =
	{ kind: "toast", message: string, hint: string? }
	| { kind: "refresh" }
	| { kind: "focus", block: string }
	| { kind: "unpark", block: string }
	| { kind: "link", url: string }
	| { kind: "split", argv: { string } }

-- Reads nothing of `tern` itself (ADR 0002): it only builds the Split command
-- and link modules with it.
return function(tern: any)
	local split_command = SplitCommand(tern)
	local link = require("./link")(tern)

	local M = {}

	-- The Split command module's request for `intent`. A start's ids come
	-- from `hex`: a fresh space id unless it joins `space`, a fresh tab id,
	-- and a name from the tab id's digits.
	local function request_of(intent: Intent, hex: string): SplitCommand.Request
		if intent.kind == "attach" then
			return { kind = "attach", address = intent.address }
		end
		return {
			kind = "start",
			name = split_command.name(string.sub(hex, 33)),
			cwd = intent.dir,
			space = intent.space or ("sp" .. string.sub(hex, 1, 32)),
			tab = "tb" .. string.sub(hex, 33, 64),
			run = intent.command,
		}
	end

	function M.plan(intent: Intent, env: Env): Plan
		if intent.kind == "start" and not env.ids then
			return { kind = "toast", message = "error.no_id" }
		end
		local glimpse = env.beside ~= nil
		if not glimpse then
			if not env.tern then
				return { kind = "toast", message = "error.no_tern" }
			end
			if intent.kind == "attach" and not env.fresh then
				return { kind = "refresh" }
			end
		end
		if intent.kind == "attach" and env.tern then
			local existing = env.attached[intent.address]
			if existing then
				local block = tostring(existing.block)
				if existing.parked then
					return { kind = "unpark", block = block }
				end
				return { kind = "focus", block = block }
			end
		end
		local hc = env.hc
		if not hc then
			return { kind = "toast", message = "error.no_hc_toast", hint = "error.no_hc_hint" }
		end
		local request = request_of(intent, env.ids or "")
		local cwd = if intent.kind == "attach" then intent.cwd else intent.dir
		if glimpse then
			return {
				kind = "link",
				url = link.encode({
					request = request,
					cwd = if intent.kind == "attach" and cwd ~= "" then cwd else nil,
					hc = hc,
					beside = env.beside,
					side = env.side,
					win = env.win,
				}),
			}
		end
		local argv = { env.tern :: string, "split", env.target, "right", "--json" }
		if cwd ~= "" then
			table.insert(argv, "--cwd")
			table.insert(argv, cwd)
		end
		table.insert(argv, "--")
		for _, a in split_command.argv(request, hc, split_command.shell(hc)) do
			table.insert(argv, a)
		end
		return { kind = "split", argv = argv }
	end

	return M
end
