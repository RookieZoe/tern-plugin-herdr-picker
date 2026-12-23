# Tern plugin API: what we found

Notes from building this plugin against Tern 0.9.29 (`tern --version` → `0.9.29 (379ecc4)`) and
herdr-core `hc` 0.1.21. The API reference is the type file Tern generates for a plugin directory:

```sh
tern plugin types plugin   # writes plugin/tern.d.luau (git-ignored here)
```

Rechecked against Tern 0.9.35 for 0.5.1 (2026-11-26); the 0.9.32 → 0.9.35 changes to the plugin API
were `actions.outside` and settings `slot = "search"`, neither used here. Recheck these points after
a Tern upgrade; any of them may change.

Rechecked against Tern 0.9.43 for 0.5.8 (2026-12-05). The API changes since 0.9.36: `tern.i18n` and
the manifest's `locales`, `default_locale` and `[l10n.<tag>]` (0.5.8 uses them, see
[Internationalization](#internationalization)); a `locale` event; `fullscreen` on `[[blocks]]`; a
`workplane` pane kind; `name_tab` and `color_tab` raise for an unknown tab. Nothing changed in how a
block or a picker is placed: `How`, `BlockOpts`, `FloatOpts`, `cx:pick` and the `overlay` node are as
described below.

Rechecked against Tern 0.9.56 for 0.5.10 (2026-12-15). The plugin API changes from 0.9.54 to 0.9.56
are all about restricted UI bundles, which this plugin doesn't use (it draws its block from the host
half with `tern.ui.node`):
- each UI is a named `[ui.<name>]` table (`entry`, `slot`, `styles`, `modules`, `capabilities`);
- a UI's capabilities are granted per entry in Settings › Plugins, not on install;
- the CSS variables `--pop-bg`, `--modal-bg` and the like are gone;
- a window entry can mount a UI with no pane (`tern.ui.mount`) in the sidebar, the widget bar, a
  popover, `overlay.modal`, a context menu or a command lens block.

The approval only gates `ui.cap` and `cx.cap`. `tern.process.run`, `tern.fs`, `cx.session` and
`cx.layout` need none. What did break is the Mac key: see [Logs and keys](#logs-and-keys).
Tern 0.9.56 ships its docs offline: `tern docs`, `tern docs <page>`, `tern docs search <words>`.

Rechecked against Tern 0.9.58 (2026-12-16). The plugin API changes from 0.9.56 to 0.9.58 need nothing
here:
- `cx:notify` and the `notification_action` event post a system notification while Tern is in the
  background. The block is used with Tern in front, so it has nothing to post.
- `cx.session:clear_alert(pane)` clears a pane's alert (its inbox entry and tab mark) without moving
  the focus, and `cx.layout:focus` now clears the alert too. So `window.luau` refocusing an open pane
  also clears its alert. Not checked: whether `tern focus`, which the host half runs, does the same.
  `clear_alert` could wipe the `bell` entry left by the chip-free shell split (see
  [Opening, focusing and replacing blocks](#opening-focusing-and-replacing-blocks)), but it is window-only and would race
  the bell, so that way stays closed.
- A `scroll` node with `report = true` reports where it rests; `{ "focus", tern.json.null }` in
  `cx:frame` ends typing and lowers a touch keyboard; `editor_hover` fills a file editor's hover card;
  a drop zone's `data-drop-accept` filters payloads; `tern.ui.md` takes the text's folder. None is
  used here.

Rechecked against Tern 1.0.2 (2026-12-23), whose source is now public
([stencil-hq/tern](https://github.com/stencil-hq/tern), changelog in `app/tern/CHANGELOG.md`). What
0.5.12 takes from 0.9.59 to 1.0.2:
- `tern.command` with an id already registered replaces that command's default keys too, so
  registering it again without `keys` drops the shortcut. Up to 0.5.11 the window half did that on a
  `locale` event. See [Internationalization](#internationalization).
- `tern ls --json` lists a session's parked blocks in `parked`, blocks of the same shape as a tab's.
  `tern focus` refuses a parked block ("in no tab"); `tern unpark <block>` brings it back in a new
  last tab and shows it, and `tern move <block> right-of <block>` only takes one in a tab. The window
  half can put it anywhere: `cx.layout:move(parked, target, "right" | "down")` deals it straight from
  the deck. A window gives this machine's panes the ids `tern ls` shows but packs a remote host's, so
  the host half sends the parked id along only when `beside` is among its own `tern ls` ids; on a
  remote host the plugin stays with `tern unpark`. Before 1.0.2 parked blocks aren't in any session, so the plugin misses them.
- Settings › Keyboard lists a plugin command by its `title`, with the optional `description` under it
  (1.0.1). See [Logs and keys](#logs-and-keys).

Not used: `cx.hosts:send(host, data)` with the host half's `message` event, a request and reply between
the halves, could replace the link, but a glimpse's link is already sent from an event and reaches one
window only. `ev.client` tells clients apart, but `cx:open` takes no client. `[icons]` ships SVG icons for the
manifest, blocks and `tern.command`; the docs name no picker rows. `overlay.panel` and `overlay.modal` take a restricted
UI bundle, which can't hold a `picker` node: `ui.embed`'s native leaves are code, diff, markdown,
terminal and web.

On a phone, a tap on the picker's search now engages typing, and the keys reach the block's `key` hook
(seen in a headless phone window, `tern shot` with `phone`; not yet on a real iPhone). It would
end the touch-only limit under [iOS](#ios).

Tern has no plugin update: no command, and it never compares versions. `tern plugin install <src>
--force` is the only way, and it installs the tip of the default branch, not a release. A copy from
git carries `.tern-origin.json` (`url`, `path`, `commit`). So the plugin updates itself since 0.5.12
(`plugin/update.luau`): it asks GitHub for the latest release and installs that tag's archive as a
local folder, in a tab opened with `tern new tab` (a glimpse block can't name a pane to split).
`tern new tab` opens the tab behind the one shown, so `tern focus` follows with the block it returned
(0.5.12 left that out, and its progress and closing words went unseen).

## Command palette

- A plugin can't add a category (a tab such as Hosts or Sessions) to the command palette.
  `tern.command(def)` only adds an ordinary command row; `def.group` sets the heading it is listed
  under, not a tab.
- The closest thing is `cx:pick(opts)` (window half only). It opens Tern's own picker over the
  focused pane, styled like the palette: a filter field, `group` headings over consecutive items,
  per-item `icon`, dim `detail` text, a check for `current`, and an `action` word in the key legend.
  It returns an `Awaitable`; the chosen item comes back in `:next(function(item, err, cx) … end)`,
  `nil` when dismissed. Extra fields on an item ride along to the answer.
- Typing filters on `label`. Put anything the user should be able to search for in the label.
- `cx:pick` and `cx:prompt` always open over the focused pane. Neither takes a placement, so a
  plugin can't centre them in the window; with several splits they sit off-centre. `tern.ui.node`'s
  `overlay` kind only draws inside a plugin block, and zooming the pane around the picker is a hack
  that leaves the pane zoomed if anything fails.
- Since 0.5.1 the plugin no longer uses `cx:pick`: its own block draws Tern's `picker` node (see
  [The `picker` node](#the-picker-node)), which looks like the palette and can show tabs, badges,
  logos and a tree.
- An unknown icon name raises in `cx:pick` (the `picker` node only leaves it out). The plugin
  called `cx:pick` in `pcall` and retried without icons. For the icon names, see
  [Icons](#icons).

## Window half and host half

- `window.luau` runs in the window, on the machine that shows Tern. `host.luau` runs in the session
  daemon of the host a pane belongs to, which can be a remote machine.
- `tern.process.run` in the window half runs on the window's machine. So a window-half picker that
  calls `hc ls` lists the local herdr-core panes only. Listing a remote host's panes needs the host
  half, through a plugin block (`tern.block.define`), opened with `cx:new_block("<plugin>.<block>")`.
  Up to 0.5.0 this plugin had only a window half and listed local panes only; since 0.5.1 its Herdr
  block lives in `host.luau`, so it lists the panes of the host the session belongs to.
- Every block a manifest declares in `[[blocks]]` also gets a "New … block" row in the palette under
  Plugins (`palette: true` in `tern plugin list --json`). Removing the block removes the row.
- `cx.layout:split(target, "right", { command = …, cwd = … })` opens a terminal split running a shell
  command and returns its pane number. `cx.session:panes()` and `cx.layout:focus(pane)` find and
  focus it again. (0.5.0 kept an address → pane map in `tern.kv` to find a pane it had opened; that
  missed panes attached any other way, so 0.5.1 reads `tern ls --json` instead, below.)
- `tern.getenv`, `tern.fs`, `tern.kv`, `tern.json`, `tern.log` and `tern.timer` work in both halves.
  `tern.runtime.os` is `"macos"`, `"linux"`, `"windows"` or `"ios"`.

## Host-half blocks

Checked on desktop with Tern 0.9.32 and a throwaway plugin (2026-11-24). Full notes:
[research/host-half-block.md](research/host-half-block.md).

- The session daemon's `PATH` is `/usr/bin:/bin:/usr/sbin:/sbin`, and `TERN_EXE` is unset. A bare
  `{"hc", …}` in `tern.process.run` raises and aborts the handler, so call `hc` and `tern` by
  absolute path, inside `pcall`, with `timeout_ms`.
- Starting a process doesn't count toward the host half's 2 s Lua budget per call; one call may take
  at most 20 s of wall time.
- A block can't become a terminal, and `BlockCx` has no layout API. To open a pane from a block, the
  host half runs `tern split <cx.pane> right --window <ev.window> --json -- <cmd>`, then
  `cx:exit(0)` closes the block. `--window` must follow the subcommand; before it, the call fails.
  Alternatively `cx:open("tern-<plugin>:…")` reaches the window half's `tern.route.link`, which can
  call `cx.layout:split`.
- Only the window half opens a block with launch args (`cx:new_block(kind, args)`, `Launch`,
  `RouteDecision`). The palette's "New … block" row passes `args = []`.
- Block lists (`tern.ui.list`) have no `group` field and blocks have no built-in filter.
- `window_start` runs once per window for the window's whole life, not again after
  `tern plugin reload` or unlink + link. A top-level `tern.timer` in the window half gets a fresh
  `cx` on each load; with `cx.session:event` and `cx:action("block:<plugin>.<block>")` it can drive a
  block in tests.

## Opening, focusing and replacing blocks

Checked on macOS with Tern 0.9.35, 2026-11-25/26, first with a throwaway probe plugin, then in 0.5.1.

- `cx:new_block(kind, args, how, opts)` placements (`How`):
  - `"beside"` with `opts.dir = "down"` or `"right"` splits the focused pane and focuses the block.
    0.5.1 to 0.5.7 opened the Herdr block this way (⌘⇧H below, ⌘⌥H right).
  - `"glimpse"` floats the block over the whole tab, in no split, until a click outside it or Esc
    (the block's `key` sees Esc first; only a block's own `cx:exit` closes it then). On 0.9.35 it
    didn't take the keyboard even with `{ focus = true }`: keys kept going to the pane under it
    until `cx.layout:focus(pane)` ran. On 0.9.43 `{ focus = true }` is enough. Tern draws its own
    frame around it (a title bar with picture-in-picture, keep beside, keep in a new tab and close,
    and the hint "click outside the card or press esc to close · drag the title bar to keep" along
    the bottom), which a plugin can't remove, and sizes the card itself (about 90% of the tab).
    0.5.8 opens the Herdr block this way (⌘⇧H), with `beside=<focused pane>`: the block can't split
    that pane from the host half, since a remote host numbers the window's panes its own way, so
    its link hands the id back and the window's link route splits it (`side=right|down`, the last
    step's ↵ or ⇧↵), focuses the new pane, and again after 150 ms, as the glimpse closing hands the
    focus back to the pane it opened over. Checked in an isolated Tern 0.9.43, 2026-12-06, and
    from the Mac in a remote session on Debian (both 0.9.43): the link carried the Mac window's pane
    id (`beside=4521206929686530`) through the host and back intact, ⇧↵ arrived as `side=down`,
    and the next open went beside the new pane, which had the focus.
  - `"over"` takes the focused pane's slot and parks that pane until the block closes. A parked pane
    is in no tab, so `tern split <parked pane>` fails (`no block is called …`). Split the block
    itself instead.
  - Reloading a plugin turns an open glimpse block into an ordinary split.
- A host half's `cx:open(link)` goes only to the window that sent the event when it is called while
  the block handles an event or key; from a process callback (after `hc run`, `tern ls`) it goes to
  every window attached to the host, each running its own `tern.route.link`. Seen 2026-12-11 on
  Tern 0.9.50: with ZOE-PC's Tern attached to the Mac's daemon as a remote client, every pane the
  Herdr block opened opened twice in the same session. `opts.window` can't single out the sender:
  `tern inspect --json` listed both windows with key `""`. A token of the window's own in the
  block's args (`win=`), handed back in the link and checked by the route, only helps when every
  attached client runs a window half that checks it; one more client still opened a second pane.
  So since 0.5.9 the glimpse sends its link while it handles the key or click: picking a pane
  sends `attach?` at once (whether it is open already comes from the list's own `tern ls`), and
  New space / New tab send `start?`, whose pane runs `hc run --name hp-<hex>` (ids fetched when
  the block opens), `hc send` for an agent, then `hc attach hp-<hex>`. The token stays, as a
  second guard. A block in a pane of its own runs the same Split command through `tern split`
  (below), so the host half never runs `hc run` or `hc send` itself, and a failed `hc run` shows
  in the Split.
- A block can't turn into a terminal. To "replace" itself, the Herdr block runs
  `tern split <cx.pane> right --json -- <cmd>` from the host half, then `cx:exit(0)`: the new pane
  takes over the closed block's slot. `tern split` leaves the focus where it was, so the block then
  runs `tern focus <doc.block>` (the `block` field of the `--json` reply).
- A block whose program exits non-zero stays open, marked exited, and Tern notifies; only a zero
  exit closes it (seen 2026-12-11, Tern 0.9.51). So a Split's command that waits for Enter after
  an error exits 0, or Enter only brings the notification and the Split needs ⌘W.
- Call `cx:exit(0)` before `tern focus`: a closing block hands the focus to a neighbour, and that can
  land after the focus call. A process `tern.process.run` started keeps running, and its callback
  still runs, after the block that started it has closed (the VM owns it).
- `tern ls --json` lists `sessions[].tabs[].blocks[]`, each with `id`, `program`, `args`, `command`,
  `live` and `exited`. It covers one window's sessions: `--window`'s, else the window showing
  `$TERN_PANE`, else the first window. The daemon sets no `TERN_PANE`, so the plugin passes the
  block's own pane in `env`.
- A block Tern opened with a command shows that command wrapped in the user's shell:
  `program = "/bin/zsh"`, `args = ["-c", "<the whole command as one shell-quoted line>"]`, and
  `command` the same line. A plugin looking for its own command must match that quoted line, not
  separate arguments (0.5.1 missed its own `/bin/sh -c '…attach "$1"' …/hc t44` blocks until it
  did). A pane a person opened by typing `hc attach t2p` shows `args = ["-l", "-c", "…/hc attach t2p"]`.
- Closing a block whose program is running asks "Close block? … is running" unless the program has
  reported itself idle with OSC 7501: the plugin starts
  `/bin/sh -c "printf '\033]7501;state=idle\007'; exec \"$0\" attach \"$1\"" <hc> <addr>`.
  Since 0.5.8 the window's link route runs the same line for a POSIX host; since 0.5.9 a Windows
  host's `hc attach` from the link route is marked idle too (`plugin/split_command.luau` builds both;
  checked on ZOE-PC 2026-12-11: an attach and two New space/tab Splits from the glimpse closed without asking).
  Checked on the Mac's live session (2026-12-11): `tern ls --json` reports the plugin's Splits as
  `/bin/sh -c 'printf '\''\033]7501;state=idle\007'\''; exec "$0" attach "$1"' '/Users/…/hc' t52`,
  with the hc path quoted or bare.
- Windows (Tern 0.9.35, checked 2026-11-26 on a Windows desktop, issue #12): Tern runs a split's argv through the user's
  shell too, `powershell.exe -c "<line>"`, and builds that line by PowerShell-quoting each element:
  plain words stay bare, anything else (a space, or even `+`, `@`, `;`, `(`, `'`) goes in single
  quotes with `'` doubled, and a quoted first element gets `&` in front (`& 'C:\x y\z.exe' 'a b'`).
  So a script handed over as one element reaches PowerShell as a string literal, and there's no
  `exec`: PowerShell stays the pane's process for its whole life. Tern still honours OSC 7501 from
  it: in a Tern PowerShell pane, `[Console]::Write([char]27+']7501;state=idle'+[char]7); hc attach t4`
  and then closing the block asked nothing, though `powershell.exe` was the running program. Since 0.5.6 the plugin opens
  `powershell.exe -NoProfile -Command "[Console]::Write([char]27+']7501;state=idle'+[char]7); & '<hc>' attach <addr>"`:
  a second PowerShell, so the script is one argument that Tern's quoting delivers intact, and `&`
  so an `hc` path with a space still runs. `tern ls --json` reports it as
  `command = "powershell.exe -NoProfile -Command '[Console]::Write(…); & ''C:\…\hc.exe'' attach t5'"`,
  which `split_command.attached` reads.
- Every pane opened with a command is an agent block in Tern 0.9.43: with pane headers on, its
  header wears the Agent chip (智能体), whatever the command (`hc attach t3`, `zsh -i`,
  `sleep 100000`), with or without OSC 7501, and `state=clear` doesn't take it off. Only a pane
  opened without a command (a shell) has none; neither `tern split` nor `Launch` has an option
  for it. Such a pane's header title is the command's program (`/bin/sh` for the idle wrapper,
  shown as `<cwd> - sh`), unless the program sets one with OSC 2. `hc attach` itself prints no
  OSC 7501 or title (checked on a plain zsh). Checked in an isolated Tern 0.9.43 with
  `"pane_headers": "Always"`, 2026-12-06.
- The way around the chip, a plain shell split that `tern run` types
  ` printf '<OSC 2><OSC 7501 idle>'; exec hc attach <addr>` into, had no chip, the title from OSC 2
  and no close prompt, but every such OSC printed by a command in a shell pane (OSC 2 alone, OSC
  7501 alone, BEL- or ST-terminated, focused or not) added a `bell` entry to the inbox; the same
  sequences from a command pane added none. Without the OSCs (` exec hc attach <addr>`) the title
  is that command line and closing asks. Left as it is; reported to Tern instead.

## The `picker` node

From Tern's docs (UI nodes › picker) and checked in a host-half block on Tern 0.9.35.

- `tern.ui.node("picker", props)` placed in a block view's `layer` region draws the palette-style
  glass sheet over the block; `size = "md"` is the palette's size. In `main` it only covers its
  container.
- It draws no real text field: `query` is shown with a drawn caret, and every key (arrows, Enter,
  Esc, Backspace, Tab, ←/→, text) reaches the block's `key` hook, which updates `query`,
  `selected` and the rest. Key names seen: `up`, `down`, `left`, `right`, `enter`, `escape`,
  `backspace`, `tab`. The node doesn't switch `tabs` on ←/→ itself.
- Pointer input comes as `event`s: `select` / `activate` with `item`, and `action` with `act` =
  `tab` (with `value`), `close`, `clear`, `retry` or an `actions[]` id.
- Useful props: `items` (`id`, `label`, `detail`, `icon`, `mark = {text, icon = "provider:<id>"}`
  for a provider logo, `badges = {{text, tone}}`, `hits` in UTF-16 offsets, `disabled`), `order`
  (ids, or `{group, label, count}` headings), `selected`, `current` (ids drawn with a check), `tabs`
  / `tab`, `actions` (`{id, label, keys, primary, disabled}`; an action with `esc` in its keys
  replaces the head's esc keycap), `title`, `subtitle`, `state` (`loading`, `error`, `ready`),
  `message`, `empty`.
- `layout = "tree"` draws depth guides and a chevron: each item's `depth` indents it, `open = true`
  / `false` draws the chevron open or shut, and an item without `open` is a leaf. Folding is the
  plugin's job: it leaves the children out.
- Tern 0.9.53 added `resize` (a corner grip on text areas) and `repeat(auto-fill | auto-fit, …)`
  grid tracks to plugin style sheets. Both only apply to a block that draws its own nodes with a
  style sheet; the `picker` node has neither a text area nor a grid, so the plugin doesn't use
  them. A card grid of panes would mean dropping the `picker` node and redrawing everything it
  gives (filter, hits, tabs, badges, tree, actions, states) for a list that is a grouped tree
  anyway.

## Icons

Checked on Tern 0.9.36, on screen (2026-11-27). Tern's docs: https://docs.stencil.so/tern/print.html
(Icon names; UI nodes › picker).

- The `picker` node's `icon` and `mark.icon` take Tern icon names only. A `data:image/svg+xml,…`
  URI, a package path (`icons/x.svg`), `file://`, raw `<svg…>` or `svg:`/`image:`/`url(…)`
  prefixes are ignored without an error: `icon` then draws no lead at all, `mark` draws the
  initials of its `text`. A `mark.blob` from `cx:blob` is ignored too. An unknown `icon` name
  doesn't raise either, it draws nothing, so a plugin should prefer `mark` (initials as fallback).
- The `image` node (`tern.ui.node("image", {blob = id})`, PNG/JPEG/GIF/WebP/SVG up to 256 KiB) can
  draw a plugin's image in a block, but picker items take no child nodes.
- The only way to put a custom image in a picker row is the plugin's manifest CSS: give the item a
  placeholder `icon`, then paint `.sf-picker .pk-row[data-v='<id>'] .pk-lead` with a background
  and hide its `svg.ico`. It works, but `pk-*` are inner classes the docs say may change, a remote
  host's sheets refuse file `url()`s (only `data:` URLs), `mask-image` does nothing (so an SVG
  must already be in its final colour, which breaks in one of the themes), and copied icons bring
  their licences along. The plugin doesn't do it.
- Names: the docs list 208 icons. Among them, `app-*` program marks (`app-claude`, `app-codex`,
  `app-docker`, `app-vim`, `app-helix`, `app-emacs`, `app-htop`, `app-btop`, `app-node`,
  `app-python`, `app-rust`, `app-go`, `app-ruby`, `app-java`, `app-deno`, `app-bun`,
  `app-hermes`, `app-omp`), `pi-mark`, and `terminal`, `sparkle`, `server`, `folder`, `branch`,
  `database`. Aliases: `shell`/`bash` → `terminal`, `git` → `branch`, `python` → `app-python`.
  No Apple, Linux or Windows icon.
- About 1070 Material Icon Theme glyphs as `mi-<id>` (`mi-git`, `mi-docker`, `mi-console`,
  `mi-npm`, `mi-kubernetes`, …), and `tile-*` app tiles (`tile-omp`, `tile-lazygit`, …).
- Brand logos are `provider-<id>`; `provider:<id>` (omp's provider id, non-alphanumerics turned
  into `-`) names the same icon. Both work in `icon` and `mark.icon`, and `mark.icon` takes plain
  names too. Seen drawn: anthropic, openai, openai-codex, google, gemini, github-copilot, cursor,
  opencode, kimi-code, moonshot, xai, qwen-portal. About 75 exist (`strings` on the binary:
  `provider-[a-z0-9-]+`), such as google-antigravity, devin, kilo, ollama, deepseek, mistral.
  There is no `provider-github`: copilot's logo is `provider-github-copilot`.
- Why the plugin uses Tern's names rather than the Herdr app's icons: the Herdr app
  ([herdrdev/herdr-app](https://github.com/herdrdev/herdr-app), Apache-2.0) ships about 128
  program icons in `defaults/icons/` (Simple Icons CC0, Lucide ISC, LobeHub MIT, and brand marks)
  and maps programs to them in `defaults/programs.json` and `src/programs.rs`. Drawing them would
  take the CSS route above. The plugin borrows only the program names and aliases from
  `programs.json`.

## Logs and keys

- Only `tern.log.warn` and `tern.log.error` reach the log files; `tern.log.info` is dropped. The
  window half logs to `~/Library/Logs/Tern/tern.log`, the host half to `tern-daemon.log`.
- `tern.command{ keys = { "cmd+shift+h" } }` sets a default key in the plugin layer. A person
  rebinds or turns it off in `settings.json` `keybinds` with the action name
  `plugin.<plugin>.<command id>` (an empty list turns a key off), so a plugin needs no settings UI
  for keys. A plugin key that the defaults or preset already bind is dropped with a
  "plugin bind left out" warning in the log. `cmd` on Windows and Linux is the Windows/Super key, so
  the plugin uses `ctrl` there.
- Tern's Linux/Windows preset binds `ctrl+shift+h`, so 0.5.2's Ctrl+Shift+H for "open below" was
  dropped there (the Linux daemon log: `plugin bind left out: the preset binds these keys
  keys="ctrl+shift+h"`). `ctrl+alt+h` and `ctrl+alt+shift+h` are free in 0.9.35's preset (its
  default chords are in the binary's strings as `pc:…` / `apple:…`); 0.5.3 uses them.
- Tern 0.9.56 takes ⇧⌘H for `replace_in_project` (PC: Ctrl+Alt+Shift+H) and keeps ⌃⌘H for
  `switch_host`, so 0.5.10's Mac key ⌘⇧H is dropped (`plugin bind left out: the preset binds these
  keys keys="cmd+shift+h" action="plugin.herdr-picker.open"` in `tern.log`). Ctrl+Alt+H is still free
  on PCs. The default chords per action are in `tern docs reference/actions`.
- Settings › Keyboard lists a plugin command by its `title`, under its `group` (default: the plugin's
  name), with `description` as the hint, since Tern 1.0.1. Before, it showed the action name
  (`plugin.herdr-picker.open`) and a fixed "A plugin's action."
  ([stencil-hq/tern-sdk#563](https://github.com/stencil-hq/tern-sdk/issues/563)).

## Randomness

- Luau's `math.random` in Tern's VM starts from the same seed on every load, and `os.time` wasn't
  there to reseed it (it is on Tern 1.0.2) (a table's address doesn't help either). Two plugin loads made the same
  "random" herdr space and tab ids, so a new space landed in an older one. Get random bytes from
  the OS instead: `od -An -N32 -tx1 /dev/urandom` (Windows: `[guid]::NewGuid()` in PowerShell).
- `tern.fs.read` can't read `/dev/urandom`: without `max_bytes` it reads forever, and with
  `max_bytes` it takes regular files only.

## iOS

From Tern's docs (Architecture, Support Matrix) and the 0.9.32 changelog; details in
[research/tern-ios-plugins.md](research/tern-ios-plugins.md).

- The phone runs window halves only, from its own folder (Files › On My iPhone › Tern › Plugins),
  without JIT. A `window.luau` installed on the Mac doesn't run there. The Mac's daemon still runs the
  Mac's `host.luau` for Mac panes the phone opens.
- `tern.process.run` raises on iOS; `tern.fetch` works. The phone's `tern.fs` sees only the phone.
- The New (+) sheet is per host: a folder picker, a New tab / In tab toggle, and a "Workspace blocks"
  list of native block kinds only.

Checked on a real iPhone (Tern iOS 0.9.27, the latest; Mac on 0.9.32) with a throwaway probe plugin,
2026-11-24 (issue #7):

- The New sheet lists no plugin blocks, on the phone or on the Mac's +, even with `palette = true`.
  The phone's drawer search pill (its stand-in for the palette) finds a host's "New … block" rows and
  a phone-installed window half's `tern.command` rows.
- A host-half block opened from the phone gets `args = []` and the focused pane's folder as
  `cx.cwd`. Its `hc` calls run on the Mac. Route A (`tern split <cx.pane> right -- hc attach …`, then
  `cx:exit(0)`) shows the new pane on every window of the session, the phone included. Phone events
  carry `window = ""`.
- The phone's keyboard reaches the block's `key` hook. A tapped `input` node took focus but showed
  no text and sent no `edit` events.
- A window half in Files › Tern › Plugins reloads a few seconds after its file changes. On the phone,
  `cx:pick` (groups, icons), `cx:prompt` and `cx.layout:split` with a command (run on the Mac) work.
  An unknown icon name doesn't raise there. `tern.kv` is per device.

Checked on a real iPhone and iPad with herdr-picker 0.5.4, 2026-11-26 (issue #9). The Mac ran Tern
0.9.35 and the phone Tern iOS 0.9.33, the latest iOS build. The daemon logs the phone as `client
protocol level differs version=65 daemon=67`.

- No key reaches the Herdr block's `key` hook from iOS. With an external keyboard, ↓, Enter, Esc
  and a typed letter left nothing in a `tern.log.warn` probe at the top of the hook, which did fire
  for `tern send <block> keys down`. Without an external keyboard, the soft keyboard can't be
  brought up over the block. On iOS 0.9.27 the probe above did get soft-keyboard keys because it
  had a focusable `input`; the Herdr block has none, and a tapped `input` brings the keyboard back
  (issue #16, below).
- Taps work. On iPhone one tap on a picker row sends `activate`. On iPad one tap selects the row
  (the selection shows) and a second tap activates it, as on desktop. Picker `actions` buttons
  (Create here, Back) are tappable.
- `tern focus <block>` after the `tern split` moves the phone to the new pane, and the Mac window
  follows. Closing an `hc attach` pane that sent OSC 7501 `state=idle` asks nothing on the phone.
- With the window half installed on the phone, its `tern.command` keys (⌘⇧H) work from an external
  keyboard. The drawer search shows one "New Herdr block" row, not one per side.

Checked on a real iPhone (Tern iOS 0.9.33, Mac 0.9.35) with a throwaway `keyprobe` block,
2026-11-26 (issue #16):

- An `input` node brings the soft keyboard back, and its keys reach the block's `key` hook (not the
  field). Only the user's tap on the field raises the keyboard. The block answers the tap's
  `{ev = "focus", id}` with `cx:frame({{"focus", id}})`. The focus op alone does nothing visible: not
  at open, and not from a button. Once the field holds the focus, a tap on it brings the keyboard up
  without another `focus` event.
- A `picker` in `layer` raises no keyboard: not when its search bar or a row is tapped, and not when
  it sits over an `input`. This holds with or without an `input` under it.
- The phone's Done pill (or dragging the sheet down) sends the picker action bound to `esc`, so the
  phone needs no visible Back button.
- Node ids are positional (`main.3` for the fourth child of `main`). The node's own `id` prop was
  ignored, while a picker's `key` gave `layer.probe-sheet`. Take the id from the `focus` event.
- A plugin linked on the Mac while the phone was connected didn't show in the phone's drawer search
  after a reconnect. It showed after the iOS app was killed and opened again.
- Not tested: an external keyboard over a focused `input`.

Decided for the Herdr block (issue #14): on iOS it is touch-only. Tapping covers every step
(rows, the All/Agents/Terminals chips, Create here, `..`, and Back/Close through the Done pill).
What is lost is the filter and New space's typed path, both fed only by the `key` hook. There is
no `input` workaround: it would need a second, phone-only layout, and the host half can't tell it's
drawing for a phone (`tern.runtime.os` is the host's). No issue goes upstream for now. The README
says the block is touch-only on iPhone and iPad.

## Remote hosts

From Tern's docs (Distribution, Window API) and checked on two machines, 2026-11-26 (issue #11): a
Mac Tern 0.9.35 window attached to a Debian host (Tern 0.9.35, hc 0.1.17), herdr-picker 0.5.2 on
each. Research notes:
[research/tern-remote-install.md](research/tern-remote-install.md).

- A plugin with both halves needs installing on both machines. The client's copy gives the
  `tern.command` keys and the link route; the host's gives the block and its "New … block" palette
  row. With only the client's, the keys' `cx:new_block` returns nil (the plugin toasts "isn't
  installed on this host") and the palette has no block row. With only the host's, the palette row
  works end to end and the keys do nothing. Tern doesn't compare the two copies' versions.
- The host-half block runs `hc` on the host, so it lists and opens the host's herdr-core panes.
  `tern split` / `tern focus` run by the host's daemon (`--window ""`) reached the remote client's
  window, even with a local window on the host that also has key `""`; a local window showing the
  same session changed along with it. A macOS client honoured OSC 7501 `state=idle` from a Linux
  host: closing the attached pane didn't ask.
- `cx.layout:split(…, { command = … })` in the client's window half runs the command on the host.
  So a window half that builds a program path from the client's `HOME` / `tern.fs` (as 0.5.2's
  link-route fallback did for `hc`) gets a path the host may not have: the pane ended with exit
  127. 0.5.3 has the host half put its own `hc` path in the link. A `cx:open("tern-<plugin>:…")`
  from the host with no window half on the client does nothing visible.
- Pane ids differ between the host and a window attached to it, so a host-half pane id handed to the
  window half (0.5.2's link `target`) can name an unrelated local pane. The window half can find a
  plugin block without ids: `cx.session:panes()` gives each pane's plugin-qualified kind in `block`
  (`"herdr-picker.herdr"`), and `link.pane` is the pane the link came from.
- `cx:new_block(kind, args, "beside", …)` raises "no focused pane to open beside" in a session with
  no blocks (seen on a remote host's empty session). Check `cx.session:focused()` first and open it
  with `"tab"` instead.
- Over ssh to a Windows host, `tern` looks for the admin token's pipe (`tern-<user>-admin`) and finds
  no Tern. Setting `TERN_DAEMON_SOCKET=\\.\pipe\tern-<user>` reaches the desktop daemon, so
  `tern ls`, `split`, `capture` and `close` work from ssh (Tern 0.9.35, 2026-11-26).

## Internationalization

Tern 0.9.43 has plugin i18n (Tern's docs: reference/api-shared › Localization, reference/manifest ›
Localization). Checked on macOS with 0.5.8, 2026-12-05, by logging lookups from both halves:

- `tern.i18n` works in both halves. Each VM loads `<tag>.toml` / `<tag>.json` from the package's
  `locales/` on its own; no call is needed.
- With macOS set to `zh-Hans-CN`, both halves report `locale()` = `zh-Hans` and
  `fallback_chain()` = `zh-Hans, zh, en`. So `locales/zh.toml` covers it, and `args.locale =
  "zh-TW"` also lands on `zh`.
- `t(key, args)` takes ICU arguments (`{path}`) and plurals (`{count, plural, one {# pane} other
  {# panes}}`); an argument's value with `{`, `}` or `'` comes out as given.
- The manifest's `[l10n.<tag>]` translates `name`, `description` and block titles.
- Tern's language is `"language"` in `settings.json` (`"en"`, `"zh"`, `"zh-Hans"`, `"zh-CN"` all
  work; without it, the OS's). Tern doesn't watch the file: **Reload settings** applies it.
- A table of labels built when the file loads keeps the language it had then. The host half looks
  its messages up while rendering, and Tern rerenders blocks after a `locale` event. The window
  half registers its commands again from a `locale` handler (`tern.command` with the same id
  replaces the row and its keys, so `keys` goes along each time; up to 0.5.11 it was left out, which on
  Tern 1.0.2 dropped the shortcut). Checked 0.5.8 in an isolated Tern
  (`TERN_CONFIG_DIR`, `--control`, driven by `tern ctl`): switching zh-Hans → en and reloading
  settings turned an open block and both palette rows English, and ⌘⇧H still worked.
- The picker node's own texts built from `noun` are Tern's, in Tern's language: with `noun = "文件夹"`
  a search with no match reads 没有与"zzz"匹配的文件夹.
- A remote host has its own `language` (zoe-debian: `zh-Hans`), so the block, drawn there, should
  follow the host's and the commands the client's. Not checked on screen.

## herdr-core output

`hc ls --json` prints `{ "terminals": [ … ] }`. Each terminal has:

| field | meaning |
|---|---|
| `address` | what `hc attach` takes, e.g. `t2p` |
| `where` | `<workspace> / <tab>`, the human name |
| `agent` | the agent's own name while it reports a status (`claude-code`, `antigravity`), else the basename of the program the terminal started with (`zsh`), not the foreground program |
| `cwd` | the pane's directory |
| `state` | `live` or `finished` (finished ones appear only with `--all`) |
| `status` | agent status (`working`, `blocked`, `done`, `idle`), present only for agents |
| `turn` | turn count |

There is no `name` field, despite what an earlier version of this plugin read. The foreground
program (`claude` run from a `zsh`) is in `terminal.list`'s `foreground.argv` (below), or
`hc get <addr> --json` for one terminal.

## herdr-core, the Herdr app and spaces

Checked against herdr-app 0.1.17 and hc 0.1.22.

- `herdr` (the TUI, 0.9.x) is a separate, older product with its own server, socket and
  `session.json`. It shares nothing with herdr-core or the Herdr app; `hc --skill` calls it "the older
  terminal multiplexer". This plugin doesn't use it.
- herdr-core runs every terminal. The Herdr app (`herdr-app`) is one client that arranges them into
  spaces and tabs; this plugin is another client.
- The layout lives in herdr-core, in an opaque JSON document named `herdr-app` (`doc.get` through
  `hc connect`): `spaces[] → tabs[] → root → { terminal: "t14" }`. Ids are `sp`/`tb` plus 32 hex
  digits. Writing it directly would race the app (newest write wins, no merge).
- Terminals join it through labels: `herdr.space=<id>` and `herdr.tab=<id>`. An id the app doesn't
  know becomes a new space or tab, named after the folder or repo. The app writes
  `where="<space> / <tab>"` back onto the terminal, the `where` that `hc ls` shows. Adoption leaves
  the space the app shows unchanged.
- `hc ls --json` carries no labels. herdr-core's `terminal.list` method does, in one call:
  `printf '{"jsonrpc":"2.0","id":1,"method":"terminal.list","params":{}}\n' | hc connect --json`
  (`tern.process.run` passes it as `stdin`). Its terminals have no `agent` or `where` field:
  `where` is `labels.where`, `status` is `{app, state, msg}`, `foreground` is
  `{argv, cwd, name, pid}`, and `foreground.name` can be a version (`2.1.331` for Claude Code), so
  the plugin reads the program from `foreground.argv[1]`. The plugin joins it to `hc ls` by address rather than derive those.
  `hc schema` lists every method.
- Every terminal in a space carries `herdr.space`, but some (made inside the Herdr app) lack
  `herdr.tab`, so labels don't show the full tab layout. Count tabs by the tab half of `where`.
- A terminal started with an existing `herdr.space` and a fresh `herdr.tab` joins that space as its
  next tab. Verified 2026-11-24 with hc 0.1.22 (window open): `where` became `herdr-picker / 2`
  within a second.
- `herdr-app do space.new` also makes a space, but only while the app's window is running.
- The app adopts labels when a terminal first appears. Changing an existing terminal's
  `herdr.space` / `herdr.tab` with `hc label` changes the labels only: the terminal stays where it
  was in the `herdr-app` document, and its `where` doesn't change. Moving a terminal to another space
  means starting a new one with the new labels. (Seen 2026-11-26, Herdr app running.)
- Agent status in `hc ls` comes from the program's own OSC 7501 reports, with no per-agent hook.

## Tern APIs the new-space step uses

- There is no native file or folder dialog, so the Herdr block browses folders itself with
  `tern.fs.list` (0.5.0 asked for a path with `cx:prompt`, which resolves with the text, `nil` when
  dismissed).
- `tern.fs.list` gives names only. It raises on a file, which tells folders from files.
  `tern.files.button` can add a button to the Files pane header (unused here).
- `cx.session:panes()` gives each pane's `cwd` (`""` when unknown); `cx.session:focused()` gives the
  focused pane number.

## Agent-to-agent communication: use herdr-core, not Tern

Neither tool lets agents message each other directly; something (a script, a plugin or an agent
itself) reads one agent's reply and sends it to another. For that, herdr-core's `hc` is the better
fit, and Tern is where a person watches and steps in (what this plugin is for). The Tern side comes
from `tern.d.luau` and `tern <cmd> --help`; the `hc` side was verified with live Claude Code agents
(see below).

What Tern offers:

- `cx.agents` (window half only): `list()`, `start({prompt, cwd, command})`, `ask(agent, text)`
  (queued until the agent can take it), `wait(agent)` (resolves with the last reply once idle),
  `transcript(agent)` (structured chat for Tern's own omp agent only; `{}` for others),
  `interrupt`, `stop`. With the `agent_finished` window event, a plugin can relay A's reply to B.
- The CLI, from any Tern pane: `tern send BLOCK text …`, `tern capture BLOCK --scrollback`,
  `tern wait BLOCK --until idle=MS`, `tern events`. This works on screen text and silence, not on
  replies.
- A pane this plugin opens runs `hc attach`, so Tern probably sees `hc`, not an agent, and
  `cx.agents` may not reach it (unverified).

Why `hc` is the better fit:

- It addresses agents by terminal address or name: `hc send <t> <text>`, `hc read <t>`,
  `hc wait <t>` (until it stops working, or `--output X`), `hc interrupt <t>`, `hc keys <t> …`.
- It knows who started whom: a terminal an agent starts with `hc run` records that agent as its
  `parent` (`hc get <t> --json`), and the parent can wait on it with `hc wait --children`.
- It needs no Tern window or plugin, and reaches other machines with `hc machine`.
- It treats every agent CLI the same, where Tern reads structured replies from omp only.

### Verified behaviour

Checked on 2026-11-24 with hc 0.1.22 and Claude Code 2.1.331 (haiku), by a throwaway script that
started every terminal as `proto-*` with `--no-parent` and removed them afterwards; all 6 checks
passed. The script wasn't kept.

1. A plain shell: `hc send` types a line, `hc wait <t> --output X` ends when X is printed,
   `hc read` returns the screen.
2. Script ↔ agent: `hc send <t> --wait "…"` returns when the agent's turn ends (status `idle` →
   `done`, `turn` 0 → 1), and `hc read` shows the reply. The message reaches the agent wrapped as
   `<hc from="t3b">…</hc>`, naming the sender's terminal.
3. Agent → child agent: a parent agent ran `hc run --bg --name proto-child claude …`,
   `hc wait --children all`, `hc read proto-child`, and relayed the child's answer. The child's
   `parent` field held the parent's address.
4. Child → parent: a child that runs `hc send <parent> "…"` lands in the parent's input as
   `<hc from="t3w proto-reporter">REPORT=64</hc>`. Killing the child put
   `<hc>t3w proto-reporter exited (exit 129). Read: hc read t3w</hc>` into the parent's input, and
   the parent went to read it on its own.

What the docs alone got wrong:

- hc does **not** note the parent when a child agent merely finishes a turn. A child is expected to
  report with `hc send <parent>`; hc notes the parent only when a child can't (blocked, error,
  exited), per `hc --skill`. `--no-notify` and `notes = false` in
  `~/.config/herdr-core/config.toml` turn those notes off.
- Sends from a terminal count as from that terminal even with `--no-parent`: a script run inside an
  hc terminal is still `from="<its address>"`.
- `claude --allowedTools 'Bash(hc:*)' "prompt"` swallows the prompt as another tool name. Put `--`
  before the prompt, or start the agent bare and `hc send` the task once it reports `idle`.
- Start helpers with `--no-parent` when the caller is itself an agent in an hc terminal, or their
  exit notes are typed into the caller.

## Modules (require)

Checked against Tern 0.9.51 with a probe plugin; details in
[research/tern-require.md](research/tern-require.md).

- `require("./x")` works in both halves. Paths are relative to the requiring file; write them
  without the extension (`./x.luau` fails). `./x` finds `x.luau`, `x.lua` or `x/init.luau`
  (`init.lua`); two matches are an error. `../` stops at the package root, and `.luaurc` aliases
  and bare names (`require("x")`) fail. `require("tern")` returns the global `tern`.
- Unlike the `luau` CLI, the entry and every module share one global environment per VM: a module
  sees the global `tern` and the requirer's globals. ADR 0002's factory (`require("./x")(tern)`)
  works anyway; it is there for the tests.
- A module runs once per VM and every requirer gets the same cached value. For a factory that is
  the function, so each `(tern)` call builds a new instance: build a stateful module once per entry
  and pass it on. Host and window halves never share a module. A reload builds fresh VMs, so edits
  to modules take effect at once.
- Compiling a module doesn't count against the Lua budget; running its top-level code does, under
  the budget of the call that requires it (`load`: 2 s host, 50 ms window).
- `tern plugin install` copies the whole package folder (minus `.git`), so modules in `plugin/`
  ship.

## Testing a plugin

- `tern shot SCENARIO --theme light` (Tern 1.0.2) runs a script in a headless window, with
  `plugins load DIR` as its first line; `tern plugin test DIR` does the same without that line, in both
  themes. Both halves load and the Herdr block opens. `plugins expect` doesn't see a `layer`, where the
  picker is, and times out after 20 s: wait with `expect-node ".pk-row[data-v=pick]"`. Write keys in
  lower case (`key ctrl+alt+h`; `H` adds Shift). There is no session daemon, so point `HC_BIN` and
  `TERN_EXE` at stand-in scripts and read what they were called with.
- `tern plugin install <dir> --force` replaces an installed copy; `tern plugin link <dir>` uses the
  directory in place. `tern plugin list --json` shows `status` and `problems` after a reload.
- On Windows, `install --force` fails with "os error 32" while Tern runs (the installed files are
  open); copy the files over the install and `tern plugin reload` instead, as
  `scripts/install-on.sh` does (2026-12-11).
- A session daemon of its own, no window, loads a plugin's host half: `tern daemon --login --socket
  S` with `HOME`, `TERN_CONFIG_DIR` and `TERN_DAEMON_SOCKET` pointed at a temp folder, then `tern
  plugin link` and `tern plugin reload`. An error while host.luau or a module it requires loads
  shows as `failed: runtime error: …` and `reload` exits 1; the window half isn't loaded.
  `tests/tern-load.sh` does this. Checked that way: Tern's VM has `table.freeze` (Tern 0.9.51,
  2026-12-11).
- `tern ctl shot NAME` screenshots the live window (saved relative to the window's working
  directory, e.g. `~/target/shots/tern/live/`).
- `tern ctl palette` opens the palette in the live window.
- `tern ctl run TEXT` types TEXT into the focused terminal and presses Enter; it does **not** run a
  plugin command. There is no `tern ctl` command that runs an action by name, so a plugin command
  has to be triggered by hand.
