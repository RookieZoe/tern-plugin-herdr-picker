<p align="center">
  <img src="docs/images/hero.en.svg" width="100%" alt="Herdr Picker, a Tern plugin: press ⌘⇧H, pick a herdr-core pane by its agent status, and it opens beside the pane you're in">
</p>

<p align="center">English | <a href="README.zh-CN.md">简体中文</a></p>

Herdr Picker is a Tern plugin for [herdr-core](https://herdr.dev) (`hc`). Press
**⌘⇧H** (**Ctrl+Alt+H** on Linux and Windows) and a card opens over the tab. **Open a pane** lists every
running herdr-core pane grouped by herdr space, with each agent's logo and status; pick one and it opens on the
right of the pane you were in (or below it, with ⇧↵), attached with `hc attach`.

![Open a pane: every herdr-core pane grouped by herdr space, with agent logos and statuses such as working, needs input and done](docs/images/pick.en.jpg)

## What it does

- **Open a pane**: attach to any live herdr-core pane. Filter by typing, or narrow to **Agents** or
  **Terminals**. A pane already open in Tern gets the focus instead of a second copy.
- **New space**: browse to a folder and start a herdr space there.
- **New tab**: add a tab to an existing herdr space.

New space and New tab end by asking what the new pane runs: a plain shell, or one of the agent CLIs
installed on the host (Claude Code, Codex, Gemini CLI, omp and 18 more).

<p>
  <img src="docs/images/space.en.jpg" width="49%" alt="New space: a folder browser with Use ~/Codes and the folders under it">
  <img src="docs/images/launch.en.jpg" width="49%" alt="Open the new space with: Terminal, or an agent CLI found on the host such as omp, Claude Code, Codex or Gemini CLI">
</p>

## Install

```sh
tern plugin install github.com/RookieZoe/tern-plugin-herdr-picker/plugin
```

It works on macOS, Linux and Windows, and needs herdr-core's `hc`. For a window
attached to a remote Tern host, install it on both machines:
[On a remote host](plugin/README.md#on-a-remote-host).

Keys, every step, remote hosts, the phone and limitations: [plugin/README.md](plugin/README.md).

## Development

`plugin/` is the package Tern installs; tests, types and docs stay outside it.

```sh
git config core.hooksPath .githooks   # once per clone: the pre-commit hook runs tests/check.sh
tests/check.sh                        # every check the hook and CI run
tests/run.sh tests/paths.test.luau    # one test file
```

The tests run with the [Luau](https://luau.org) CLI (`brew install luau`); `tests/check.sh` also
type-checks `plugin/` with [luau-lsp](https://github.com/JohnnyMorganz/luau-lsp/releases) against
Tern's API types in `types/` (`tern plugin types types` refreshes them). A shared module in `plugin/`
is a factory that takes `tern`, so a test loads it with a stand-in:
[docs/adr/0002-shared-modules-take-tern.md](docs/adr/0002-shared-modules-take-tern.md). The hook
also refuses a staged `README.md` without its `README.zh-CN.md`.

To try a change for real, `scripts/install-on.sh <ssh host>` installs this checkout on a Linux, macOS
or Windows test host, and `tests/probe-tern-ls.sh` shows how the live session's blocks read back as
Terminals.

[`docs/`](docs/) holds the Tern plugin API findings, research notes and decision records;
[`GLOSSARY.md`](GLOSSARY.md) the terms used in code and docs.

## License

[MIT](LICENSE)
