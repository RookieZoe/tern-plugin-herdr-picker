--!strict
-- Mode launch: the last step of New space / New tab, a plain shell or an
-- Agent CLI found on this host. Its state is `s.launch`, set by the Host's
-- choose_launch: where the new terminal starts, and the mode it came from.
-- See mode.luau for what a mode's table holds.
--
--   local mode_launch = require("./mode_launch")(tern, host)

local Mode = require("./mode")

type State = Mode.State
type Row = Mode.Row

return function(tern: any, host: Mode.Host): Mode.Mode
	local mode = Mode(tern)
	local t, matches, hits = mode.t, mode.matches, mode.hits
	local short_path = require("./paths")(tern).short_path

	-- The plain terminal, then the Agent CLIs found, then while detection runs
	-- or after it failed, a disabled row saying so.
	local function launch_rows(s: State): { Row }
		local out: { Row } = {}
		local shell = t("launch.terminal")
		if matches(s.query, shell) then
			table.insert(out, {
				id = "@shell",
				item = { id = "@shell", label = shell, detail = t("launch.terminal_detail"), icon = "terminal", hits = hits(shell, s.query) },
			})
		end
		local found: { Mode.Found } = s.clis or {}
		for _, f in found do
			if matches(s.query, f.cli.name, f.command) then
				local id = "cli:" .. f.command
				local item: { [string]: any } = {
					id = id,
					label = f.cli.name,
					detail = f.command .. "  ·  " .. short_path(f.path),
					hits = hits(f.cli.name, s.query),
				}
				-- As a pane's row: the logo when Tern has one, else the sparkle.
				if f.cli.icon then
					item.mark = { text = f.command, icon = f.cli.icon }
				else
					item.icon = "sparkle"
				end
				table.insert(out, { id = id, item = item })
			end
		end
		if s.query == "" and (s.clis_failed or s.clis == nil) then
			local key = if s.clis_failed then "launch.failed" else "launch.detecting"
			table.insert(out, {
				id = "@status",
				item = { id = "@status", label = t(key), icon = "sparkle", disabled = t(key .. "_reason") },
			})
		end
		return out
	end

	local function starts(id: string): boolean
		return id == "@shell" or string.sub(id, 1, 4) == "cli:"
	end

	local M: Mode.Mode = {
		icon = "sparkle",
		primary = "action.open",
		step = true,
		rows = launch_rows,
		activate = function(s: State, id: string)
			local l = s.launch
			if l and starts(id) then
				local command = if id == "@shell" then nil else string.sub(id, 5)
				host.act(s, { kind = "start", dir = l.dir, space = l.space, command = command })
			end
		end,
		-- Back to the folder, or the space list, as it was.
		back = function(s: State): boolean
			if s.launch then
				mode.set_mode(s, s.launch.from)
				return true
			end
			return false
		end,
		opens_pane = function(_s: State, sel: Row): boolean
			return starts(sel.id)
		end,
		sheet = function(s: State, props: { [string]: any }, _rows: { Row })
			local l = s.launch
			if l then
				props.title = t("sheet.launch_title_" .. (if l.from == "tab" then "tab" else "space"))
				props.subtitle = if l.name then l.name .. "  ·  " .. short_path(l.dir) else short_path(l.dir)
			end
		end,
	}

	return M
end
