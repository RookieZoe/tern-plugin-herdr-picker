# Architecture

The plugin runs as two halves, each a Luau VM of its own:

- **Host half**, `plugin/host.luau`, runs in the session daemon and draws the Herdr block. Each of the block's modes is a table in `mode_<name>.luau`; what the modes share is in `mode.luau`.
- **Window half**, `plugin/window.luau`, holds the commands and keys, and the link route that opens the Split a glimpse block ends with.

The block opens as a glimpse over the tab. The chosen pane, running `hc attach`, opens beside the pane that had the focus, on its right or below it; in a block opened in a pane of its own, it takes the block's place.

The halves talk only through the `tern-herdr-picker:` link (`link.luau`).

Shared modules in `plugin/` are factories, `require("./x")(tern)`: see [ADR 0002](../adr/0002-shared-modules-take-tern.md). Each module's header comment says what it owns.

## The package

`plugin/` holds only what Tern installs: `plugin.toml`, the `.luau` modules, `locales/*.toml`, `README.md`, `README.zh-CN.md` and `LICENSE`. `tests/check.sh` fails on anything else.
