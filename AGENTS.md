# Herdr Picker

A Tern plugin (Luau) that opens a Herdr block as a glimpse over the tab: there the user picks a herdr-core pane, starts a new herdr space, or adds a tab to one, and the chosen pane, running `hc attach`, opens beside the pane that had the focus, on its right or below it (in a block opened in a pane of its own, it takes the block's place). `host.luau` draws the block in the session daemon, each of its modes a table in `mode_<name>.luau` (see `mode.luau`); `window.luau` holds the commands and keys and the link route that opens a glimpse's Split. The package Tern installs is `plugin/` (`plugin.toml`, `window.luau`, `host.luau`, the modules the halves `require`, its README in English and Chinese (`README.md`, `README.zh-CN.md`) and LICENSE); keep everything else outside it. A change to `README.md` (root or `plugin/`) goes into its `README.zh-CN.md` too. `tern plugin types types` refreshes the API types (`types/tern.d.luau`, tracked: `tests/check.sh` type-checks `plugin/` against them). `tests/tern-load.sh` loads `plugin/` in a Tern daemon of its own: run it after changing what runs as the host half loads (top-level code, a `require`, a Luau library call new to the plugin), which the luau CLI can't vouch for. Shared modules in `plugin/` are factories, `require("./x")(tern)`: see `docs/adr/0002-shared-modules-take-tern.md`. Tern plugin API findings and gotchas: `docs/tern-plugin-findings.md`; the research notes behind them, one file per question, live in `docs/research/` on `main`.

## Agent skills

### Issue tracker

Issues live in GitHub Issues of RookieZoe/tern-plugin-herdr-picker, via the `gh` CLI. See `docs/agents/issue-tracker.md`.

### Triage labels

The five default labels: `needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: `GLOSSARY.md` and `docs/adr/` at the repo root, created when needed. See `docs/agents/domain.md`.
