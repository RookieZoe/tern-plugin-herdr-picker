--!strict
-- Mode tab: the herdr spaces with a live terminal; adds a tab to one.
-- See mode.luau for what a mode's table holds.
--
--   local mode_tab = require("./mode_tab")(tern, host)

local Mode = require("./mode")

type State = Mode.State
type Row = Mode.Row
type Pane = Mode.Pane

type Space = { id: string, name: string, cwd: string, tabs: number }

return function(tern: any, host: Mode.Host): Mode.Mode
	local mode = Mode(tern)
	local t, matches, hits = mode.t, mode.matches, mode.hits
	local short_path = require("./paths")(tern).short_path

	-- Spaces in the order their first terminal appears in `hc ls`.
	local function spaces_of(panes: { Pane }): { Space }
		local ordered = table.clone(panes)
		table.sort(ordered, function(a: Pane, b: Pane)
			return a.index < b.index
		end)
		local out: { Space } = {}
		local by_id: { [string]: Space } = {}
		local seen: { [string]: { [string]: boolean } } = {}
		local function space_of(id: string, p: Pane): Space
			local found = by_id[id]
			if found then
				return found
			end
			local sp: Space = { id = id, name = p.space, cwd = p.cwd, tabs = 0 }
			by_id[id] = sp
			seen[id] = {}
			table.insert(out, sp)
			return sp
		end
		for _, p in ordered do
			local id = p.space_id
			if id then
				local sp = space_of(id, p)
				if sp.cwd == "" then
					sp.cwd = p.cwd
				end
				if not seen[id][p.tab] then
					seen[id][p.tab] = true
					sp.tabs += 1
				end
			end
		end
		return out
	end

	local function tab_rows(s: State): { Row }
		local out: { Row } = {}
		for _, sp in spaces_of(s.panes) do
			if matches(s.query, sp.name, sp.cwd) then
				local bits = { t("space.tabs", { count = sp.tabs }) }
				if sp.cwd ~= "" then
					table.insert(bits, short_path(sp.cwd))
				end
				table.insert(out, {
					id = sp.id,
					item = {
						id = sp.id,
						label = sp.name,
						detail = table.concat(bits, "  ·  "),
						icon = "folder",
						hits = hits(sp.name, s.query),
					},
				})
			end
		end
		return out
	end

	local M: Mode.Mode = {
		icon = "folder",
		primary = "action.add_tab",
		launches = true,
		enter = host.load_panes,
		rows = tab_rows,
		activate = function(s: State, id: string)
			for _, sp in spaces_of(s.panes) do
				if sp.id == id then
					host.choose_launch(s, if sp.cwd ~= "" then sp.cwd else s.dir, sp.id, sp.name)
				end
			end
		end,
		-- Any space, when the last step is skipped.
		opens_pane = function(s: State, _sel: Row): boolean
			return mode.skips_launch(s)
		end,
		-- Terminals, but none in a space.
		sheet = function(s: State, props: { [string]: any }, rows: { Row })
			if not s.loading and not s.err and #s.panes > 0 and #rows == 0 and s.query == "" then
				props.empty = t("space.none")
			end
		end,
	}

	return M
end
