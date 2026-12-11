--!strict
-- The programs the picker knows, in one place: whether each is an Agent and
-- the Tern icon its row shows, the Agent CLIs the last step of New space /
-- New tab offers, the command that looks them up on this host, and reading
-- what it prints. Pure: host.luau runs the lookup and hands its output over.
--
--   local programs = require("./programs")(tern)
--   programs.is_agent("claude") --> true
--   programs.parse_lookup(out)  --> { { cli = …, command = "claude", path = "…" } }

-- An Agent CLI: `commands` are the names a new terminal can start it by,
-- tried in order; `aliases` only name it when it runs.
export type AgentCli = { name: string, icon: string?, commands: { string }, aliases: { string }? }

-- An Agent CLI found on this host: the command that starts it, and where.
export type Found = { cli: AgentCli, command: string, path: string }

-- A known program, by command name (and the name an agent reports for itself
-- in its status).
type Known = { agent: boolean, icon: string? }

-- Agent CLIs, in the order the last step of New space / New tab lists them.
-- `aliases` (`cursor`, `antigravity`, `qoder`) are also the editors' own
-- launchers, so they are never looked up or started. omp, Tern's own agent,
-- comes first.
local CLIS: { AgentCli } = {
	{ name = "omp", icon = "app-omp", commands = { "omp" } },
	{ name = "Claude Code", icon = "provider-anthropic", commands = { "claude", "claude-code" } },
	{ name = "Codex", icon = "provider-openai-codex", commands = { "codex" } },
	{ name = "Gemini CLI", icon = "provider-gemini", commands = { "gemini", "gemini-cli" } },
	{ name = "GitHub Copilot CLI", icon = "provider-github-copilot", commands = { "copilot", "github-copilot" } },
	{ name = "Cursor CLI", icon = "provider-cursor", commands = { "cursor-agent" }, aliases = { "cursor" } },
	{ name = "OpenCode", icon = "provider-opencode", commands = { "opencode" } },
	{ name = "Kimi Code", icon = "provider-kimi-code", commands = { "kimi", "kimi-cli", "kimi-code" } },
	{ name = "Qwen Code", icon = "provider-qwen-portal", commands = { "qwen", "qwen-code" } },
	{ name = "Grok CLI", icon = "provider-xai", commands = { "grok", "grok-cli" } },
	{ name = "Antigravity", icon = "provider-google-antigravity", commands = { "agy" }, aliases = { "antigravity" } },
	{ name = "Devin", icon = "provider-devin", commands = { "devin" } },
	{ name = "Kilo Code", icon = "provider-kilo", commands = { "kilo", "kilocode", "kilo-code" } },
	{ name = "Hermes Agent", icon = "app-hermes", commands = { "hermes" } },
	{ name = "Pi", icon = "pi-mark", commands = { "pi" } },
	{ name = "Amp", commands = { "amp" } },
	{ name = "Crush", commands = { "crush" } },
	{ name = "Qoder CLI", commands = { "qodercli" }, aliases = { "qoder" } },
	{ name = "Droid", commands = { "droid" } },
	{ name = "Aider", commands = { "aider" } },
	{ name = "Auggie", commands = { "auggie" } },
	{ name = "Cline", commands = { "cline" } },
}

-- Only Tern's own icon names: the picker can't draw a plugin's images
-- (docs/tern-plugin-findings.md). Aliases follow the Herdr app's
-- programs.json. Anything not listed is a plain terminal.
local KNOWN: { [string]: Known } = {}

local function known(agent: boolean, icon: string?, names: { string })
	for _, n in names do
		KNOWN[n] = { agent = agent, icon = icon }
	end
end

for _, a in CLIS do
	known(true, a.icon, a.commands)
	known(true, a.icon, a.aliases or {})
end
-- Agents recognised when they run but never offered: `ollama` serves models
-- rather than coding, and bare `goose` and `kiro-cli` print their help
-- instead of starting a session.
known(true, "provider-ollama", { "ollama" })
known(true, nil, { "goose", "kiro", "kiro-cli" })
-- Tools
known(false, "app-vim", { "vim", "nvim", "vi" })
known(false, "app-helix", { "hx", "helix" })
known(false, "app-emacs", { "emacs" })
known(false, "app-docker", { "docker", "lazydocker" })
known(false, "mi-git", { "git", "lazygit", "tig", "gitui" })
known(false, "app-htop", { "htop", "top" })
known(false, "app-btop", { "btop" })
known(false, "app-node", { "node" })
known(false, "mi-npm", { "npm", "npx" })
known(false, "mi-pnpm", { "pnpm" })
known(false, "mi-yarn", { "yarn" })
known(false, "app-bun", { "bun", "bunx" })
known(false, "app-deno", { "deno" })
known(false, "app-python", { "python", "python3", "ipython", "uv", "uvx" })
known(false, "app-rust", { "cargo", "rustc" })
known(false, "app-go", { "go" })
known(false, "app-ruby", { "ruby", "irb" })
known(false, "app-java", { "java" })
known(false, "mi-lua", { "lua", "luajit" })
known(false, "mi-kubernetes", { "kubectl", "k9s" })
known(false, "mi-helm", { "helm" })
known(false, "mi-terraform", { "terraform", "tofu" })
known(false, "mi-makefile", { "make" })
known(false, "mi-database", { "psql", "mysql", "sqlite3", "redis-cli", "mongosh" })
known(false, "server", { "ssh", "mosh" })

for _, a in CLIS do
	table.freeze(a.commands)
	if a.aliases then
		table.freeze(a.aliases)
	end
	table.freeze(a)
end
table.freeze(CLIS)

return function(_tern: any)
	local M = {}

	-- The Agent CLIs offered, in the order the last step lists them. Shared
	-- by every instance, so frozen.
	M.clis = CLIS

	-- Whether `program` is an Agent: an Agent CLI's command or alias, or one
	-- recognised but not offered.
	function M.is_agent(program: string): boolean
		local k = KNOWN[program]
		return k ~= nil and k.agent
	end

	-- The Tern icon a row running `program` shows; nil for the plain one.
	function M.icon_of(program: string): string?
		local k = KNOWN[program]
		return if k then k.icon else nil
	end

	-- The command that finds the offered Agent CLIs on this host, run through
	-- `hc exec` (`hc` is the path to herdr-core's CLI) so it uses herdr-core's PATH, the one a
	-- new terminal gets, not the daemon's bare system PATH. It prints one
	-- line per command found: name, tab, path (CRLF on Windows).
	function M.lookup_argv(hc: string, windows: boolean): { string }
		local names: { string } = {}
		for _, a in CLIS do
			for _, c in a.commands do
				table.insert(names, c)
			end
		end
		if windows then
			-- `-Command` exits 1 when its last statement failed, and a name not
			-- found fails Get-Command, hence the closing `exit 0`.
			return {
				hc, "exec", "powershell.exe", "-NoProfile", "-Command",
				"foreach ($c in @('" .. table.concat(names, "','") .. "')) { "
					.. "$p = Get-Command $c -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1; "
					.. "if ($p) { $c + [char]9 + $p.Source } }; exit 0",
			}
		end
		local argv = { hc, "exec", "/bin/sh", "-c",
			[[for c do p=$(command -v "$c") && printf '%s\t%s\n' "$c" "$p"; done; exit 0]], "sh" }
		for _, c in names do
			table.insert(argv, c)
		end
		return argv
	end

	-- The lookup's output, one line per command found: name, tab, path.
	-- Each CLI is found by the first of its `commands` the output names, in
	-- the catalog's order.
	function M.parse_lookup(out: string): { Found }
		local where: { [string]: string } = {}
		for line in string.gmatch(out, "[^\r\n]+") do
			local c, p = string.match(line, "^(%S+)\t(.+)$")
			if c and p then
				where[c] = string.match(p, "^%s*(.-)%s*$") or p
			end
		end
		local found: { Found } = {}
		for _, a in CLIS do
			for _, c in a.commands do
				if where[c] then
					table.insert(found, { cli = a, command = c, path = where[c] })
					break
				end
			end
		end
		return found
	end

	return M
end
