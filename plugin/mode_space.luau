--!strict
-- Mode space: a folder browser; starts a shell there as a new herdr space.
-- See mode.luau for what a mode's table holds.
--
--   local mode_space = require("./mode_space")(tern, host)

local Mode = require("./mode")

type State = Mode.State
type Row = Mode.Row

return function(tern: any, host: Mode.Host): Mode.Mode
	local mode = Mode(tern)
	local paths = require("./paths")(tern)
	local t, matches, hits, trim = mode.t, mode.matches, mode.hits, mode.trim
	local short_path, parent, join, is_dir = paths.short_path, paths.parent, paths.join, paths.is_dir
	local typed_path, is_drive_root, looks_like_path = paths.typed_path, paths.is_drive_root, paths.looks_like_path

	local function space_rows(s: State): { Row }
		local out: { Row } = {}
		local q = trim(s.query)
		if s.drives and not looks_like_path(q) then
			for _, d in s.drives do
				if matches(q, d.root, d.label) then
					local bits = { d.kind }
					if d.label ~= "" then
						table.insert(bits, 1, d.label)
					end
					table.insert(out, {
						id = "v:" .. d.root,
						item = {
							id = "v:" .. d.root,
							label = d.root,
							detail = if d.ready then table.concat(bits, "  ·  ") else d.kind .. "  ·  " .. t("space.drive_not_ready"),
							icon = "folder",
							hits = hits(d.root, q),
							disabled = if d.ready then nil else t("space.drive_not_ready_reason"),
						},
					})
				end
			end
			return out
		end
		if looks_like_path(q) then
			local path = typed_path(q)
			local ok = is_dir(path)
			table.insert(out, {
				id = "@go",
				item = {
					id = "@go",
					label = t("space.go", { path = q }),
					detail = if ok then "" else t("space.not_folder"),
					icon = "folder",
					disabled = if ok then nil else t("space.not_folder_reason"),
				},
			})
			return out
		end
		if q == "" then
			table.insert(out, {
				id = "@use",
				item = { id = "@use", label = t("space.use", { path = short_path(s.dir) }), detail = t("space.use_detail"), icon = "terminal" },
			})
			local up = parent(s.dir)
			if up then
				table.insert(out, { id = "@up", item = { id = "@up", label = "..", detail = short_path(up), icon = "folder" } })
			elseif is_drive_root(s.dir) then
				table.insert(out, { id = "@drives", item = { id = "@drives", label = "..", detail = t("space.drives"), icon = "folder" } })
			end
		end
		for _, name in s.subdirs do
			if matches(q, name) then
				table.insert(out, {
					id = "d:" .. name,
					item = { id = "d:" .. name, label = name .. "/", icon = "folder", hits = hits(name, q) },
				})
			end
		end
		return out
	end

	-- One level up: from the drive list back to the folder, from a folder to
	-- its parent, from a drive root (Windows) to the drive list.
	local function go_up(s: State)
		local up = parent(s.dir)
		if s.drives then
			host.load_dir(s, s.dir)
		elseif up then
			host.load_dir(s, up)
		elseif is_drive_root(s.dir) then
			host.load_drives(s)
		end
	end

	-- Create here (⌘↵, the button): a new space in the folder shown, not from
	-- the drive list.
	local function create_here(s: State)
		if not s.drives then
			host.choose_launch(s, s.dir, nil, nil)
		end
	end

	local M: Mode.Mode = {
		icon = "folder",
		primary = "action.choose",
		launches = true,
		enter = function(s: State)
			host.load_dir(s, s.dir)
		end,
		rows = space_rows,
		activate = function(s: State, id: string)
			if id == "@use" then
				host.choose_launch(s, s.dir, nil, nil)
			elseif id == "@up" or id == "@drives" then -- the ".." row
				go_up(s)
			elseif id == "@go" then
				local path = typed_path(trim(s.query))
				if is_dir(path) then
					host.load_dir(s, path)
				end
			elseif string.sub(id, 1, 2) == "v:" then
				host.load_dir(s, string.sub(id, 3))
			elseif string.sub(id, 1, 2) == "d:" then
				host.load_dir(s, join(s.dir, string.sub(id, 3)))
			end
		end,
		-- The drive list steps back to the folder it came from.
		back = function(s: State): boolean
			if s.drives then
				host.load_dir(s, s.dir)
				return true
			end
			return false
		end,
		-- Use this folder, when the last step is skipped.
		opens_pane = function(s: State, sel: Row): boolean
			return mode.skips_launch(s) and sel.id == "@use"
		end,
		sheet = function(s: State, props: { [string]: any }, _rows: { Row })
			props.title = t("sheet.space_title")
			props.subtitle = if s.drives then t("space.drives") else short_path(s.dir)
			-- Before the primary button, the last.
			local before_primary = #props.actions
			table.insert(props.actions, before_primary,
				{ id = "create", label = t("action.create_here"), keys = { "cmd", "enter" }, disabled = (s.drives ~= nil) or nil })
		end,
		-- Backspace in an empty query goes up a folder; ⌘↵ / Ctrl+↵ uses this one.
		key = function(s: State, key: Mode.KeyPress): boolean
			local name = key.name
			if name == "backspace" and s.query == "" then
				go_up(s)
				return true
			elseif name == "enter" and (key.meta or key.ctrl) then
				s.side = if key.shift then "down" else "right"
				create_here(s)
				return true
			end
			return false
		end,
		action = function(s: State, ev: Mode.Event)
			if ev.act == "create" then
				s.side = "right"
				create_here(s)
			end
		end,
	}

	return M
end
