--!strict
-- Mode home: the block's first page, one row per mode it leads to.
-- See mode.luau for what a mode's table holds.
--
--   local mode_home = require("./mode_home")(tern, host)

local Mode = require("./mode")

type State = Mode.State
type Row = Mode.Row

return function(tern: any, host: Mode.Host): Mode.Mode
	local mode = Mode(tern)
	local t, matches, hits = mode.t, mode.matches, mode.hits

	-- Labels are message keys: home.<id> and home.<id>_detail. Each id names
	-- the mode its row enters.
	local HOME_ROWS = {
		{ id = "pick", icon = "terminal" },
		{ id = "space", icon = "folder" },
		{ id = "tab", icon = "list" },
	}

	local function home_rows(s: State): { Row }
		local out: { Row } = {}
		for _, r in HOME_ROWS do
			local label, detail = t("home." .. r.id), t("home." .. r.id .. "_detail")
			if matches(s.query, label, detail) then
				table.insert(out, {
					id = r.id,
					item = { id = r.id, label = label, detail = detail, icon = r.icon, hits = hits(label, s.query) },
				})
			end
		end
		return out
	end

	local M: Mode.Mode = {
		icon = "terminal",
		primary = "action.choose",
		launches = true,
		rows = home_rows,
		activate = function(s: State, id: string)
			host.enter_mode(s, id)
		end,
	}

	return M
end
