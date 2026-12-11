--!strict
-- Mode pick: herdr-core terminals, All / Agents / Terminals, opened in a split.
-- See mode.luau for what a mode's table holds.
--
--   local mode_pick = require("./mode_pick")(tern, host)

local Mode = require("./mode")

type State = Mode.State
type Row = Mode.Row
type Pane = Mode.Pane

-- Panes sharing a herdr space, by space id (or name, without one).
type Group = { key: string, name: string, panes: { Pane } }

return function(tern: any, host: Mode.Host): Mode.Mode
	local mode = Mode(tern)
	local t, matches, hits = mode.t, mode.matches, mode.hits
	local short_path = require("./paths")(tern).short_path

	-- An agent's status, as its row's badge: message key and tone.
	local STATUS: { [string]: { text: string, tone: string } } = {
		working = { text = "status.working", tone = "info" },
		blocked = { text = "status.blocked", tone = "warning" },
		done = { text = "status.done", tone = "success" },
		idle = { text = "status.idle", tone = "muted" },
		error = { text = "status.error", tone = "error" },
	}

	local VIEWS = { "all", "agents", "terminals" }

	local function set_view(s: State, view: string)
		s.view = view
		s.sel = 1
	end

	local function cycle_view(s: State, step: number)
		local i = table.find(VIEWS, s.view) or 1
		set_view(s, VIEWS[(i - 1 + step) % #VIEWS + 1])
	end

	local function in_view(s: State, p: Pane): boolean
		return s.view == "all" or (s.view == "agents") == p.agent
	end

	local function count_panes(s: State, agents: boolean?): number
		local n = 0
		for _, p in s.panes do
			if agents == nil or p.agent == agents then
				n += 1
			end
		end
		return n
	end

	local function find_pane(s: State, address: string): Pane?
		for _, p in s.panes do
			if p.address == address then
				return p
			end
		end
		return nil
	end

	local function pane_item(s: State, p: Pane, label: string, show_cwd: boolean): { [string]: any }
		local bits = { if p.program ~= "" then p.program else t("pane.terminal") }
		if show_cwd and p.cwd ~= "" then
			table.insert(bits, short_path(p.cwd))
		end
		local st = p.status and STATUS[p.status]
		local item: { [string]: any } = {
			id = p.address,
			label = label,
			detail = table.concat(bits, "  ·  "),
			badges = if st then { { text = t(st.text), tone = st.tone } } else nil,
			hits = hits(label, s.query),
		}
		-- A mark draws the program's initials if Tern lacks the icon.
		local icon = host.icon_of(p.program)
		if icon then
			item.mark = { text = p.program, icon = icon }
		else
			item.icon = if p.agent then "sparkle" else "terminal"
		end
		return item
	end

	local function tab_order(a: Pane, b: Pane): boolean
		local na, nb = tonumber(a.tab), tonumber(b.tab)
		if na and nb and na ~= nb then
			return na < nb
		end
		if a.tab ~= b.tab then
			return a.tab < b.tab
		end
		return a.index < b.index
	end

	-- The panes in view, as a tree: a space with more than one pane is a row
	-- of its own with its panes under it; a space with one pane is a single row.
	-- Spaces keep the order their first pane has in `hc ls`.
	local function pane_rows(s: State): { Row }
		local groups: { Group } = {}
		local by_key: { [string]: Group } = {}
		local function group_of(key: string, name: string): Group
			local found = by_key[key]
			if found then
				return found
			end
			local g: Group = { key = key, name = name, panes = {} }
			by_key[key] = g
			table.insert(groups, g)
			return g
		end
		for _, p in s.panes do
			if in_view(s, p) and matches(s.query, p.where, p.program, p.cwd) then
				table.insert(group_of(p.space_id or ("name:" .. p.space), p.space).panes, p)
			end
		end
		local out: { Row } = {}
		for _, g in groups do
			if #g.panes == 1 then
				local p = g.panes[1]
				local item = pane_item(s, p, p.where, true)
				item.depth = 0
				table.insert(out, { id = p.address, item = item })
			else
				table.sort(g.panes, tab_order)
				local id = "g:" .. g.key
				-- A search keeps every matching group open.
				local open = s.query ~= "" or not s.collapsed[g.key]
				local cwd = g.panes[1].cwd
				local same_cwd = true
				for _, p in g.panes do
					if p.cwd ~= cwd then
						same_cwd = false
					end
				end
				local bits = { t("pane.count", { count = #g.panes }) }
				if same_cwd and cwd ~= "" then
					table.insert(bits, short_path(cwd))
				end
				table.insert(out, {
					id = id,
					item = {
						id = id,
						label = g.name,
						detail = table.concat(bits, "  ·  "),
						icon = "folder",
						depth = 0,
						open = open,
						hits = hits(g.name, s.query),
					},
				})
				if open then
					for _, p in g.panes do
						local item = pane_item(s, p, t("pane.tab", { tab = p.tab }), not same_cwd)
						item.depth = 1
						table.insert(out, { id = p.address, item = item })
					end
				end
			end
		end
		return out
	end

	-- Folds or unfolds a space group row; false for any other row.
	local function toggle_group(s: State, id: string): boolean
		if string.sub(id, 1, 2) ~= "g:" then
			return false
		end
		local key = string.sub(id, 3)
		if s.collapsed[key] then
			s.collapsed[key] = nil
		else
			s.collapsed[key] = true
		end
		return true
	end

	local M: Mode.Mode = {
		icon = "terminal",
		primary = "action.open",
		enter = host.load_panes,
		rows = pane_rows,
		activate = function(s: State, id: string)
			if toggle_group(s, id) then
				return
			end
			local p = find_pane(s, id)
			if p then
				host.act(s, { kind = "attach", address = p.address, cwd = p.cwd })
			end
		end,
		-- A pane, not a space group.
		opens_pane = function(_s: State, sel: Row): boolean
			return sel.item.open == nil
		end,
		sheet = function(s: State, props: { [string]: any }, _rows: { Row })
			local current: { string } = {}
			for _, p in s.panes do
				if s.attached[p.address] then
					table.insert(current, p.address)
				end
			end
			props.current = current
			props.tabs = {
				{ id = "all", label = t("view.all"), count = count_panes(s, nil) },
				{ id = "agents", label = t("view.agents"), count = count_panes(s, true) },
				{ id = "terminals", label = t("view.terminals"), count = count_panes(s, false) },
			}
			props.tab = s.view
			props.layout = "tree"
			if not s.loading and not s.err and #s.panes == 0 then
				props.empty = t("pane.none")
			end
		end,
		-- ←/→ and Tab / Shift+Tab switch the view.
		key = function(s: State, key: Mode.KeyPress): boolean
			local name = key.name
			if name == "right" or name == "left" or name == "tab" then
				cycle_view(s, if name == "left" or (name == "tab" and key.shift) then -1 else 1)
				return true
			end
			return false
		end,
		action = function(s: State, ev: Mode.Event)
			if ev.act == "tab" and type(ev.value) == "string" then
				set_view(s, ev.value)
			end
		end,
	}

	return M
end
