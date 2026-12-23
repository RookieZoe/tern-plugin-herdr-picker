--!strict
-- The plugin's own updates, decided in one place: whether to look for a newer
-- Release, whether the one found is newer, and the command that installs it.
-- Tern has no plugin update of its own (docs/tern-plugin-findings.md). Pure:
-- host.luau reads the manifest, asks GitHub and opens the tab.
--
--   local update = require("./update")(tern)

-- What `tern.kv` keeps between looks: when GitHub last answered (os.time),
-- and the Release it named.
export type Seen = { at: number, latest: string }

-- What of `tern` this module uses (ADR 0002).
type Tern = {
	runtime: { os: string, jit: boolean },
	getenv: (name: string) -> string?,
	json: { decode: (text: string) -> any },
}

local REPO = "RookieZoe/tern-plugin-herdr-picker"
local DAY = 24 * 60 * 60

-- Args: $0 tern, $1 the Release's archive, $2 what it's doing, $3 done, $4
-- failed. Exits 0 either way, after Enter, so the tab closes (Tern keeps a
-- block whose program failed open).
local SH_UPDATE = [[printf '%s\n\n' "$2"
d=$(mktemp -d) && curl -fsSL -o "$d/a.tar.gz" "$1" && mkdir "$d/a" &&
	tar -xzf "$d/a.tar.gz" -C "$d/a" --strip-components 1 && "$0" plugin install "$d/a/plugin" --force
ok=$?
[ -z "$d" ] || rm -rf "$d"
if [ "$ok" -eq 0 ]; then printf '\n%s ' "$3"; else printf '\n%s ' "$4"; fi
read _
exit 0]]

return function(given: any)
	local tern: Tern = given

	local M = {}

	M.latest_url = "https://api.github.com/repos/" .. REPO .. "/releases/latest"

	-- A Release's page, with the steps for a host that can't update in place.
	function M.page(version: string): string
		return "https://github.com/" .. REPO .. "/releases/tag/v" .. version
	end

	-- The version in a plugin.toml's text.
	function M.version(manifest: string): string?
		return string.match("\n" .. manifest, '\nversion%s*=%s*"([^"]+)"')
	end

	-- The version GitHub's latest-release answer names, nil unless it's a
	-- plain x.y.z: it goes into a command line and a URL.
	function M.parse_latest(body: string): string?
		local ok, doc = pcall(tern.json.decode, body)
		local tag = if ok and type(doc) == "table" then doc.tag_name else nil
		return if type(tag) == "string" then string.match(tag, "^v(%d+%.%d+%.%d+)$") else nil
	end

	-- Whether Release `latest` is newer than `current`. An unreleased
	-- `x.y.z-dev` is older than x.y.z itself; what doesn't read is never newer.
	function M.newer(latest: string, current: string): boolean
		local a = { string.match(latest, "^(%d+)%.(%d+)%.(%d+)$") }
		local b = { string.match(current, "^(%d+)%.(%d+)%.(%d+)") }
		if #a ~= 3 or #b ~= 3 then
			return false
		end
		for i = 1, 3 do
			local x, y = tonumber(a[i]) or 0, tonumber(b[i]) or 0
			if x ~= y then
				return x > y
			end
		end
		return string.match(current, "^[%d%.]+%-") ~= nil
	end

	-- Whether this copy updates itself: one Tern installed into its plugins
	-- folder, not a linked checkout, and not turned off.
	function M.enabled(dir: string): boolean
		if tern.getenv("HERDR_PICKER_UPDATE_CHECK") == "0" then
			return false
		end
		return string.match(dir, "[/\\]plugins[/\\]herdr%-picker[/\\]?$") ~= nil
	end

	-- What kv held, if it reads as Seen.
	function M.seen(stored: any): Seen?
		if type(stored) == "table" and type(stored.at) == "number" and type(stored.latest) == "string" then
			return { at = stored.at, latest = stored.latest }
		end
		return nil
	end

	-- Whether to ask GitHub again: once a day (a clock set back counts too).
	function M.due(seen: Seen?, now: number): boolean
		return seen == nil or now - seen.at >= DAY or now < seen.at
	end

	-- Whether this host can install over a running Tern. Windows can't: the
	-- installed files are open.
	function M.in_place(): boolean
		return tern.runtime.os ~= "windows"
	end

	-- The argv that opens a tab installing Release `version`, its progress and
	-- errors in view. `text`: the lines it prints, in the host's language.
	function M.argv(tern_exe: string, version: string, text: { doing: string, done: string, failed: string }): { string }
		local archive = "https://github.com/" .. REPO .. "/archive/refs/tags/v" .. version .. ".tar.gz"
		return {
			tern_exe, "new", "tab", "--json", "--",
			"/bin/sh", "-c", SH_UPDATE, tern_exe, archive, text.doing, text.done, text.failed,
		}
	end

	return M
end
