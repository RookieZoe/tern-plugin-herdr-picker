# Herdr Picker

A Tern plugin, in Luau, that opens a Herdr block where the user picks a herdr-core pane, starts a herdr space or adds a tab to one, and opens it beside the focused pane.

- `plugin/` is the package Tern installs; everything else stays outside it.
- `tests/check.sh` runs every check (the pre-commit hook and CI run it; turn the hook on once per clone with `git config core.hooksPath .githooks`).
- A change to a `README.md` (root or `plugin/`) goes into its `README.zh-CN.md` in the same commit.
- Before changing how the plugin is laid out (the halves, a mode, a shared module), read [docs/agents/architecture.md](docs/agents/architecture.md).
- Before running or adding tests, or after changing what the host half runs as it loads, read [docs/agents/testing.md](docs/agents/testing.md).
- Before using a Tern API the plugin hasn't used yet, read [docs/tern-plugin-findings.md](docs/tern-plugin-findings.md) (the research behind it, one file per question: `docs/research/`).

## Agent skills

### Issue tracker

GitHub Issues of RookieZoe/tern-plugin-herdr-picker: [docs/agents/issue-tracker.md](docs/agents/issue-tracker.md).

### Triage labels

[docs/agents/triage-labels.md](docs/agents/triage-labels.md).

### Domain docs

[docs/agents/domain.md](docs/agents/domain.md).
