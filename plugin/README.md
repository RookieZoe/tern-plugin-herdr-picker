# Herdr Picker

English | [简体中文](README.zh-CN.md)

A Tern plugin for [herdr-core](https://herdr.dev) (`hc`): pick a running herdr-core pane, start a
new herdr space, or add a tab to one, and open it in a Tern block beside the pane you're in.

## Install

```sh
tern plugin install github.com/RookieZoe/tern-plugin-herdr-picker/plugin
```

This installs the latest commit on `main`; only the `plugin/` folder is copied. To update, run it
again with `--force`. Installed before 0.4.0 from the repo root? Run it once with `--force` to switch
to the slim copy.

To pin a version, download `herdr-picker-<version>.zip` from
[Releases](https://github.com/RookieZoe/tern-plugin-herdr-picker/releases), unzip it, and install
the folder:

```sh
tern plugin install ./herdr-picker --force
```

Or from a local clone, using it in place while you edit it:

```sh
git clone https://github.com/RookieZoe/tern-plugin-herdr-picker
tern plugin link ./tern-plugin-herdr-picker/plugin
tern plugin reload herdr-picker
```

### Updates

When a newer release is out, the Herdr block's first page ends with **Update to …**. ↵ on it installs
that release in a new tab, which shows the progress and any error, and Tern reloads the plugin. It
updates the copy on the host the block runs on; a copy on another machine needs its own update.

On Windows the row opens the release's page instead, since Tern keeps an installed plugin's files open.
Download the zip there, unzip it, copy the files in its `herdr-picker` folder over
`<tern plugin dir>\herdr-picker`, and run `tern plugin reload herdr-picker`.

To know, the block asks GitHub for the latest release at most once a day, and sends nothing about you.
Set `HERDR_PICKER_UPDATE_CHECK=0` where Tern's session daemon starts to turn it off. A copy linked with
`tern plugin link` never asks.

### On a remote host

To use the plugin in a window attached to another machine's Tern (`tern remote`), install it on
that machine as well as on yours. Run the same command in a shell on the host (over `ssh`, or in a
pane of that host's session):

```sh
tern plugin install github.com/RookieZoe/tern-plugin-herdr-picker/plugin --force
tern plugin list   # herdr-picker <version> … ready
```

Then, on the host:

- Make sure `hc` is installed there and the block can find it ([below](#finding-hc-and-tern)); set
  `HC_BIN` for the host's daemon if it lives somewhere else.
- Keep both machines on the same plugin version; Tern doesn't check that they match. Update both
  with `--force`.

Works with macOS, Linux and Windows hosts. Open a window on the host's session and press the key, or
run **New Herdr block** from the palette: the list should show the host's panes, not yours.

## Requirements

- Tern with plugin support
- herdr-core's `hc` CLI, version with `hc ls --json`, `hc connect` (`terminal.list`), `hc attach`,
  `hc run --label`, `hc exec` and `hc send`
- The Herdr app is optional. Without it a new space's shell still opens in Tern; the space shows up
  in the app once it runs. Until the app has named a new space or tab, the plugin lists it the way
  the app would: after its folder, with the tabs numbered on (`my-app / 2`).

Works on macOS, Linux and Windows.

## Usage

Press **⌃⌥H** (**Ctrl+Alt+H**), or run **Herdr: open** from the palette: the
Herdr block opens as a card over the whole tab. It offers **Open a pane**, **New space** and **New
tab**; each goes on in the same card, and Esc goes back a step, or closes the card from the first
one, as a click outside it does.

The last step chooses where the new pane goes, beside the pane you were in: ↵ (**Open right**) on its
right, ⇧↵ (**Open below**) below it. In a session with no blocks yet, the key opens the block in a
tab of its own instead, and the pane you end up with takes the block's place.

| Command | macOS | Linux, Windows | Action name |
|---|---|---|---|
| **Herdr: open** | ⌃⌥H | Ctrl+Alt+H | `plugin.herdr-picker.open` |

Before 0.5.11 the macOS key was ⌘⇧H, which Tern 0.9.56 took for Replace in project; Tern drops a
plugin key that its own keys already use.

To change the key, open Settings › Keyboard, find **Herdr: open** and record one with **+** (**×**
on a keycap removes it). Tern keeps the change as the action name in the `keybinds` of its
`settings.json`, where you can also write it by hand; an empty list (`"ctrl+alt+h": []`) turns it off. Before 0.5.8 there were two commands, below and right; a
binding to `plugin.herdr-picker.open-right` no longer does anything.

The pane you end up with runs `hc attach <address>`. Closing it doesn't ask whether to end `hc`, and
only detaches: the herdr-core terminal keeps running.

### Open a pane

Every live herdr-core pane, with tabs to narrow them down: **All**, **Agents** and **Terminals**
(←/→ or Tab to switch). In each tab the panes are a tree by herdr space: a space with several panes
is a row of its own, with its tabs under it, agents and plain shells together; a space with one pane
is a single row. ↵ on a space folds or unfolds it; a search keeps every match unfolded.

- **Agents**, AI coding CLIs such as `claude-code`, `codex`, `opencode` or `agy`, show their logo,
  status (working, needs input, done, idle) and directory. A pane counts as an agent once it reports
  a status, or when its program is a CLI the plugin knows.
- **Terminals**, everything else, show what runs in them right now (`zsh`, or `nvim`, `docker`,
  `htop` started in it) and the directory. Well-known tools show their icon too.

Type to filter, ↑/↓ to move (they wrap around at either end), ↵ to attach.

![Open a pane: the All, Agents and Terminals tabs over a tree of herdr spaces, each agent with its logo and status](https://github.com/RookieZoe/tern-plugin-herdr-picker/raw/main/docs/images/pick.en.jpg)

A pane already attached in a Tern block, by this plugin or not, shows a check. Picking it closes the
Herdr block and focuses that block instead of attaching again; a parked one comes back beside the
focused pane, on its right with ↵ or below it with ⇧↵ (Tern 1.0.2 or later). On a remote Tern host it
comes back in a tab of its own.

### New space

A folder browser opens at the pane's directory:

![New space: a folder browser at ~/Codes with Use ~/Codes, .. and the folders under it](https://github.com/RookieZoe/tern-plugin-herdr-picker/raw/main/docs/images/space.en.jpg)

↵ on a folder goes into it, Backspace (with nothing typed) goes up, and **Use …** or **Create here**
(⌘↵) chooses that folder and goes on to [the last step](#terminal-or-agent-cli). Type to filter the folders, or type a
path starting with `/` or `~` to jump to it (on Windows also `D:\…`, or just `D:`). Folders starting
with `.` aren't listed; type their path instead.

On a Windows host, **..** at a drive's root (`C:\`) lists the drives, with each one's label; ↵ on a
drive goes to its root, and Esc or Backspace goes back to the folder you came from. A drive that
isn't ready, such as an empty card reader, is shown but can't be picked.

The plugin starts a shell in that folder through `hc` and opens it. The Herdr app shows
it as a new space named after the folder or repo, without switching the space it's showing.

### New tab

Every herdr space that has a live pane, with its tab count and directory, so two spaces with the same
name can be told apart:

![New tab: every herdr space with its tab count and directory](https://github.com/RookieZoe/tern-plugin-herdr-picker/raw/main/docs/images/tab.en.jpg)

↵ on a space goes on to [the last step](#terminal-or-agent-cli). The plugin starts the new
tab's shell in the space's first pane's directory. The Herdr app shows it as the space's next tab
(`my-app / 3`). A space whose panes have all finished isn't listed.

### Terminal or agent CLI

The last step of **New space** and **New tab** picks what the new pane runs: **Terminal** (a plain
shell, selected first) or one of the agent CLIs installed on the host, each with its logo and where
it was found:

![The last step: Terminal, or an agent CLI found on the host with where it was found](https://github.com/RookieZoe/tern-plugin-herdr-picker/raw/main/docs/images/launch.en.jpg)

An agent CLI starts in a shell too: the plugin types its command (`claude`, `codex`, …) into the new
shell, so quitting the agent leaves you at a prompt in that folder. The plugin looks for omp
(Tern's own agent, listed first), Claude Code, Codex, Gemini CLI, GitHub Copilot CLI, Cursor CLI
(`cursor-agent`), OpenCode, Kimi Code, Qwen Code, Grok CLI, Antigravity (`agy`), Devin, Kilo Code,
Hermes Agent, Pi, Amp, Crush, Qoder CLI (`qodercli`), Droid, Aider, Auggie and Cline, on
herdr-core's `PATH` (through `hc exec`), as soon as the Herdr block opens. A host with none of them skips this step, and the space or tab opens
as a plain shell right away. If the lookup fails, only **Terminal** is offered. Esc goes back to the
folder or the space list.

### Remote hosts and the phone

The Herdr block runs on the host the session belongs to. In a window attached to a remote Tern host
it lists that host's herdr-core panes, browses that host's folders and starts new spaces there, and
`hc attach` runs on that host. The pane it opens shows up in your window and takes the focus as in a
local session.

The plugin has two halves, and each comes from a different machine:

| Install on | Gives you |
|---|---|
| The machine you're sitting at (the client) | The key and the **Herdr: open** command, and opening the pane the block ends with |
| The remote host | The Herdr block itself, and **New Herdr block** in the command palette |

So install it on both (see [On a remote host](#on-a-remote-host)). With only one:

- **Only on the client:** the keys say "Herdr Picker isn't installed on this host".
- **Only on the host:** the keys do nothing in that host's sessions, but **New Herdr block** in the
  palette works.

herdr-core has to run on the host too: the block only sees the herdr-core of the host the session
belongs to, never the client's or another machine's.

On Tern for iOS, open it from the drawer's search: **New Herdr block**. Nothing needs installing on
the phone; the plugin on the host the phone is attached to does the work.

On iPhone and iPad the block is touch-only: no keys reach it on iOS, so there is no filter and no
typed path in **New space**. Everything else is a tap away: the rows, the **All**, **Agents** and
**Terminals** tabs, **Create here** and **..**. The sheet's **Done** pill (or dragging the sheet
down) goes back a step, or closes the block from the first one. On iPhone one tap acts on a row, as
↵ does; on iPad the first tap selects it and a second acts on it.

Installing the plugin on the phone as well is optional, and only worth it with an external
keyboard, for **⌃⌥H**. Download `herdr-picker-<version>.zip` from
[Releases](https://github.com/RookieZoe/tern-plugin-herdr-picker/releases), unzip it, and put the
`herdr-picker` folder in Files › On My iPhone (or iPad) › Tern › Plugins (via iCloud Drive or
AirDrop, if you unzipped it elsewhere). If it doesn't show up, kill Tern and open it again.
`tern plugin install … --force` on the host doesn't update the phone's copy: to update it, replace
the folder on the phone with the newer release's.

### Language

The block, the commands and their messages follow Tern's language: English, or Simplified Chinese
when Tern runs in Chinese (any `zh` language tag, Traditional Chinese included). Anything not
translated shows in English.

## Finding `hc` and `tern`

The block runs in Tern's session daemon, whose `PATH` is the system default, so the plugin looks for
`hc` in this order:

1. The `HC_BIN` environment variable
2. `~/.local/bin/hc`
3. `/opt/homebrew/bin/hc`, `/usr/local/bin/hc`
4. `%LOCALAPPDATA%\Programs\herdr-core\hc.exe` or `%LOCALAPPDATA%\Programs\herdr-app\hc.exe` (Windows)
5. `hc` on `PATH` (Windows only)

If the block says it can't find `hc`, set `HC_BIN` to its full path where the daemon starts.

It opens panes with the `tern` CLI (`TERN_EXE`, then `/Applications/Tern.app`, `~/.local/bin`,
`/usr/local/bin`, `/usr/bin`, `%LOCALAPPDATA%\Programs\Tern`). Without one, your window opens the
pane instead, running the host's `hc`. That needs the plugin on your machine too, and it doesn't
check whether the pane is already open somewhere.

## How panes are classified

`hc ls --json` reports each pane's foreground program; herdr-core's `terminal.list` adds the labels
that say which herdr space it belongs to. A pane counts as a terminal when that program
is a known shell (`sh`, `bash`, `zsh`, `fish`, `nu`, `pwsh`, `powershell`, `cmd`, …); anything else,
or any pane that reports an agent status, counts as an agent CLI. Finished panes aren't listed.

## Limitations

- Tern plugins can't add a category to the command palette, so the plugin opens its own block.
- New spaces get Herdr's automatic name; naming one needs the Herdr app (rename it there).
- With pane headers on, a pane the plugin opens wears Tern's **Agent** chip and its title shows
  `sh`, even for a plain shell: Tern counts every pane opened with a command as an agent
  ([stencil-hq/tern-sdk#214](https://github.com/stencil-hq/tern-sdk/issues/214)).
- Tern draws the card's frame (its title bar and the hint along the bottom) and sizes it; the
  plugin can't change either.

## License

[MIT](LICENSE)
