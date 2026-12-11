# Herdr Picker

English | [简体中文](README.zh-CN.md)

A Tern plugin for [herdr-core](https://herdr.dev) (`hc`): pick a running herdr-core pane, start a
new herdr space, or add a tab to one, and open it in a Tern block.

![Open a pane: every herdr-core pane with its agent's logo and status, grouped by herdr space](docs/images/showcase-agents.en.jpg)

![New space and New tab: start a herdr space in a folder, or add a tab to one](docs/images/showcase-space-tab.en.jpg)

```sh
tern plugin install github.com/RookieZoe/tern-plugin-herdr-picker/plugin
```

For a window attached to a remote Tern host, install it on both machines:
[On a remote host](plugin/README.md#on-a-remote-host).

Usage, requirements and limitations: [plugin/README.md](plugin/README.md).

## Repository layout

- `plugin/`: the plugin package, the only folder Tern installs.
- `docs/`: Tern plugin API findings, research notes (`docs/research/`) and decision records.
- `tests/`: Luau tests of the plugin's shared modules, outside the package.
- `types/`: Tern's plugin API types (`tern plugin types types` refreshes them).
- `scripts/`: development helpers.
- `GLOSSARY.md`: the terms used in code and docs.

## Development

The tests run with the [Luau](https://luau.org) CLI (`brew install luau`):

```sh
tests/run.sh                          # every tests/*.test.luau, then tests/*.test.sh
tests/run.sh tests/tern_stub.test.luau
```

A shared module in `plugin/` is a factory that takes `tern` and returns the module.
`host.luau` loads it as `require("./x")(tern)`, and a test as
`require("../plugin/x")(stub({ os = "windows" }))`, with the stand-in from
`tests/lib/tern_stub.luau` (`runtime.os`, `getenv`, `json`, `i18n.t`, `fs.exists`, `fs.list`). Each
mode of the Herdr block is such a module, `mode_<name>.luau`, which also takes the Host actions
host.luau carries out, so a test builds it with a fake Host (`tests/modes.test.luau`). Why:
[docs/adr/0002-shared-modules-take-tern.md](docs/adr/0002-shared-modules-take-tern.md).

`tests/check.sh` runs everything the pre-commit hook and CI run: the tests, `luau-analyze` on
the tests, `--!strict` on every `.luau` file, and `plugin/` holding only package files. Turn the
hook on once per clone with `git config core.hooksPath .githooks`; it also refuses a staged
`README.md` without its `README.zh-CN.md`. `luau-analyze` can't load Tern's API types, so
`tests/typecheck-plugin.sh` checks `plugin/` with
[luau-lsp](https://github.com/JohnnyMorganz/luau-lsp/releases) against `types/tern.d.luau`, and
fails only on errors not in `tests/luau-lsp-baseline.txt` (`--baseline` rewrites that file once
errors are fixed).

To try a change for real:

```sh
tests/probe-tern-ls.sh               # how the live session's blocks read back as Terminals
scripts/install-on.sh <ssh host>     # install this checkout on a Linux, macOS or Windows test host
```

## License

[MIT](LICENSE)
