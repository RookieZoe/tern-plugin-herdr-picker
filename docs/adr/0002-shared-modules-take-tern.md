# Shared modules take `tern` as a factory argument

A shared module in `plugin/` returns a function that takes `tern` and returns the module: `host.luau` writes `require("./x")(tern)`, and a module that needs another passes it on, `require("./y")(tern)`. We chose this because the tests run on the `luau` CLI, where a plugin module can't reach a `tern` set up by a test. The CLI freezes the root global table, and every module it requires gets its own environment chained to that root, so a global `tern` set in a test file never reaches the module (checked with luau 0.749). Each call builds a fresh instance, so one test file can build a module for `"windows"` and again for `"macos"`, which the CLI's `require` cache wouldn't allow for a module that reads a global as it loads.

## Considered Options

- Keep the global `tern` and have `tests/run.sh` embed each module's source in a generated Luau file, which a harness loads with `loadstring` in an environment holding the stub, through its own `require`. Rejected: more machinery, a build step before every run, and the CLI's own `require` resolution would go untested. The CLI has no file IO, so a harness can't read the sources itself.
- Pure functions that take `os`, `getenv` or a decoder as plain arguments. Fine where it fits, but a module that reads several of them would thread them through every call.

## Consequences

`host.luau` and `window.luau` themselves still use the global `tern`; only modules they `require` take it as an argument. Tern itself doesn't need this: its entry and modules share one global environment per VM, so a module could read the global `tern` (checked with Tern 0.9.51, [research/tern-require.md](../research/tern-require.md)). The factory is there for the tests. Tern caches what a module returns, here the factory, so every `(tern)` call builds a new instance: a module that keeps state is built once in its entry and passed on, not rebuilt by each module that needs it. A test builds its stub with `tests/lib/tern_stub.luau`, which covers `runtime.os`, `getenv`, `json` and `fs.exists` (over a list of files the test gives). A module that needs more of `tern` (`process`, the rest of `fs`, a `cx`) isn't a pure module, and isn't loaded in tests.
