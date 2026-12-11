# Glossary

**Terminal**
A program running in herdr-core, kept alive on its own and known by its address (`t2q`). What the plugin lists and attaches to.
_Avoid_: pane (for this thing)

**Program**
What a Terminal is running right now (`zsh`, `nvim`, `claude`), by its command name: the name an Agent reports for itself, else the program in the foreground, else the program the Terminal was started with. A Terminal's icon follows its Program.

**Agent**
A Terminal that reports an agent status, or whose Program is a known AI coding CLI (`claude`, `codex`, `opencode`, `agy`). Listed under Agents; every other Terminal, an unknown program included, is listed under Terminals.
_Avoid_: agent pane

**Agent CLI**
An AI coding CLI installed on the machine (`claude`, `codex`, `agy`), which a new Terminal can be started with instead of a plain shell. Not a Terminal: once started, the Terminal running it is an Agent. The Agent CLIs offered, the Programs that count as Agents, and the lookup that finds the installed ones are in `plugin/programs.luau`.
_Avoid_: agent (for this thing)

**Space**
A named piece of work in the Herdr desktop app, holding Tabs. A Terminal belongs to at most one Space.

**Tab**
One view inside a Space, showing one or more Terminals.

**Terminal list**
The Terminals the picker shows, each with its Space, Tab, Program and whether it is an Agent, and the Tern blocks already running `hc attach` on them: `hc ls`, herdr-core's `terminal.list` and `tern ls` joined by `plugin/terminal_list.luau`, a pure function of the three outputs. A Space or Tab the Herdr app hasn't named is named there for display only.

**Split**
A Tern pane the plugin opens to show a Terminal, beside the focused one.
_Avoid_: pane (ambiguous between Tern, Herdr and herdr-core)

**Link**
The `tern-herdr-picker:` URL the block sends to ask the window half for a Split: attach a Terminal, or start one and attach. The only protocol between the halves; `plugin/link.luau` encodes and decodes it, and decode refuses any parameter of the wrong shape, since the route builds the Split's command line from it.
_Avoid_: URL (for this thing)

**Mode**
One page of the Herdr block: home, pick (a Terminal), space (a folder for a new Space), tab (a Space to add a Tab to), and launch, the last step of the two before it (a plain shell or an Agent CLI). Each is a table in `plugin/mode_<name>.luau`: its rows, what a row does, where Esc goes, which rows open a Split. It decides; host.luau carries out what it asks.
_Avoid_: screen, step (for any but launch)
