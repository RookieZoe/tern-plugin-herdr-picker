# How Tern's `require` loads a plugin's shared modules

Research for ADR 0002 (`docs/adr/0002-shared-modules-take-tern.md`), ahead of issue #21, the first
shared module in `plugin/`. Checked on 2026-12-11 against Tern 0.9.51 (`171dcb3`) on macOS.

Each answer is marked **confirmed** (with its source) or **inferred** (reasoned from sources, not
observed).

## Sources

- **[docs-pkg]**: `tern docs concepts/packages`, section "Modules and `require`" (Tern's built-in
  manual, embedded in the 0.9.51 binary).
- **[docs-rt]**: `tern docs concepts/runtime`, sections "The VM", "Modules", "Budgets" and "JIT".
- **[docs-life]**: `tern docs concepts/lifecycle`, "Reloading" and "What survives a reload".
- **[docs-dist]**: `tern docs guides/distribution`, "Packaging a repository" and "Installing".
- **[types]**: `plugin/tern.d.luau` (0.9.51), the budget comment at the top (line 8). It has no
  other mention of `require`.
- **[help]**: `tern plugin --help`.
- **[probe]**: a throwaway plugin `reqprobe` (host and window entries, no blocks) in the scratchpad,
  linked with `tern plugin link` into the running desktop Tern. Both entries did
  `require("./probe")("host"|"window")`; `probe.luau` exercised the cases below and wrote its results
  to `results-<half>.txt` in `tern.plugin.data` with `tern.fs.write`. Then `tern plugin reload
  reqprobe`, an edit of one module, `tern plugin unlink reqprobe`, and its `plugin-data/reqprobe`
  folder deleted. It wasn't committed. Both halves gave the same results.

The probe's layout:

```text
reqprobe/
  plugin.toml   host.luau   window.luau   probe.luau
  fac.luau      -- factory: sets a global at top level, returns function(t) -> table
  cnt.luau      -- counts its loads in a global, returns { token = random }
  luamod.lua    dup.luau + dup.lua    .luaurc { "aliases": { "probe": "./" } }
  dir/init.luau
  lib/sub.luau  -- requires "../fac", "../cnt", "./sib"
  lib/sib.luau
../outside.luau -- beside the package, outside it
```

## Answers

### 1. `require("./x")` in both halves, and a module that returns a function

**Confirmed** [probe], [docs-rt]. `require("./fac")` worked in `host.luau` and in `window.luau`.
`fac.luau` returned a function; `typeof(require("./fac"))` was `"function"`, and calling it with
`tern` returned the module table, which saw the argument (`t ~= nil`, `t == tern`). Two calls of the
same factory returned two distinct tables.

`require("tern")` returns the global `tern` table itself (`require("tern") == tern`) [probe],
[docs-pkg].

### 2. A module sees the requirer's globals, `tern` included

**Confirmed** [probe], [docs-rt]. Unlike the `luau` CLI, Tern gives the entry and every module it
loads one global environment per VM. The docs: "Globals a plugin defines are ordinary: they live in
a writable layer over the read-only libraries and are shared by the entry and every module it
loads, within that one VM." In the probe:

- the module read the global `tern` (`typeof(tern) == "table"`) and it was the same table as the
  argument;
- a global the entry set before `require` was visible at the module's top level;
- a global the module set at its top level was visible to the entry afterwards.

The built-in libraries are read-only (`string.upper = nil` raises) [docs-rt]; plugin globals are not.

### 3. Path resolution

All **confirmed** [probe] and [docs-pkg]/[docs-rt] unless noted.

| Call | Result |
| --- | --- |
| `require("./lib/sub")` (subfolder) | Loads `lib/sub.luau`. |
| `require("../fac")` inside `lib/sub.luau` | Loads the root's `fac.luau`: paths are relative to the **requiring file**, not the plugin root. |
| `require("./sib")` inside `lib/sub.luau` | Loads `lib/sib.luau`. |
| `require("./dir")` | Loads `dir/init.luau`. `init.lua` also counts [docs-rt]. |
| `require("./luamod")` | Loads `luamod.lua`. |
| `require("./cnt.luau")` (extension written out) | Fails: `could not resolve child component "cnt.luau"`. Leave the extension off. |
| `require("./dup")` with `dup.luau` and `dup.lua` | Fails: `could not resolve child component "dup" (ambiguous)`. |
| `require("../outside")` from the package root | Fails: `could not get parent of requiring context`. The package directory is the root; nothing above it is reachable. |
| `require("./lib/../../outside")` | Fails: `could not get parent of component ".."`. |
| `require("@probe/cnt")` with a `.luaurc` alias | Fails: `@probe is not a valid alias`. `.luaurc` is not read. |
| `require("cnt")` (bare name) | Fails: `require path must start with a valid prefix: ./, ../, or @`. |

The docs' example `require("../shared")` therefore works only from a module in a subfolder. Chunks
are named by absolute path, so tracebacks name the file and line [docs-rt], [probe]. The resolver
is Luau's require-by-string (the traceback goes through mlua's `proxyrequire`), the same scheme the
`luau` CLI uses, so a path that resolves in a test under `tests/` resolves the same way in Tern
(**inferred**; the CLI additionally reads `.luaurc`, which Tern doesn't).

### 4. Caching and reload

**Confirmed** [probe], [docs-rt], [docs-life].

- A module runs once per VM, cached per resolved file. `cnt.luau` counted one load after being
  required twice from `probe.luau` and once from `lib/sub.luau` (as `"../cnt"`), and all three got
  the same table. `require("./fac")` twice returned the same function.
- So a factory module is cached as the factory: every `require("./x")(tern)` call builds a **new**
  instance. Two requirers that each call the factory don't share the instance's state.
- Each half is its own VM (and the window half one VM per window), so the host half and the window
  half never share a module instance [docs-rt].
- `tern plugin reload reqprobe` built fresh VMs: both halves re-ran the modules (a new random token,
  load count 1 again). Editing `cnt.luau` in the linked folder reloaded the plugin by the folder
  watch, and both halves picked up the new code within 3 s. A reload drops every VM, so there is no
  module cache left to go stale [docs-life].

### 5. Budgets

Compiling a module is native work and doesn't count against the per-call Lua budget [types],
[docs-rt] (**confirmed** from docs). Running the module's top-level code **does count**
(**inferred**, not tripped in the probe, to avoid a toast in the user's window): a budget "counts
the time Lua runs", only native code is excluded, and a nested call keeps the outer call's deadline
[docs-rt]. A module required while an entry loads runs under that entry's `load` budget: 2 s in the
host half, 50 ms in the window half. One required lazily inside a handler runs under that
handler's budget. Every VM may allocate 256 MiB in total, modules included [docs-rt]. No limit on
the number or size of modules is documented.

### 6. iOS

**Inferred**. The Modules section lists no platform exception, and the require code is part of
Tern's runtime, not the OS. The only documented difference: iOS forbids executable memory, so
Tern on iOS is built without Luau's code generator and interprets every chunk, entries and modules
alike; "Plugin code is the same in both modes; only speed differs" [docs-rt]. `tern.runtime.jit`
was `true` in both halves on macOS [probe]. On iOS a package is copied into the app's
`Documents/Plugins` by hand [docs-pkg], so the whole folder, modules included, has to be copied.

### 7. `tern plugin install` copies the modules

**Confirmed** from docs [docs-dist], [help]. "Everything in the source is copied except `.git`
directories, so the installed package carries your README, tests and screenshots too." A
`github.com/OWNER/REPO/PATH` install clones the repository and copies the `PATH` directory (here
`plugin/`), following symbolic links and leaving out `.git` and `.tern-origin.json`. So every
`.luau` file in `plugin/` ships. The pre-copy check only verifies `plugin.toml`, the entries and
`styles`, without running Lua; a missing module shows only as a load error after the install. Not
tried with an install in this research (the probe was linked).

## What this means for ADR 0002

- The factory convention works in Tern as written: `require("./x")(tern)` loads, caches the factory
  and returns a fresh module table per call.
- The ADR's premise about the environment holds only for the `luau` CLI. In Tern a module could
  read the global `tern` directly; the factory is needed for the tests, not by Tern. That's worth
  one sentence in the ADR, so nobody "simplifies" a module back to the global.
- Because the cache holds the factory, not the instance, a module with state should be built once
  per entry (`local x = require("./x")(tern)` at the top of `host.luau`) and passed on, rather than
  built again in each module that needs it. A module that needs another can take the instance as
  an argument instead of calling `require("./y")(tern)` itself, if they must share state.
- Write module paths without an extension, relative to the requiring file; `../` stops at
  `plugin/`, and `.luaurc` aliases can't be used in shipped code.
