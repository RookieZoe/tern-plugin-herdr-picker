# Testing

- `tests/check.sh` runs every check; its header lists them. `-q` prints only failing checks.
- `tests/run.sh FILE…` runs only those `.test.luau` files.
- `tests/tern-load.sh` loads `plugin/` in a Tern daemon of its own. Run it after changing what runs as the host half loads (top-level code, a `require`, a Luau library call new to the plugin): the luau CLI can't vouch for those.
- `tern plugin types types` refreshes the API types in `types/tern.d.luau` (tracked; `tests/check.sh` type-checks `plugin/` against them). Run it after a Tern upgrade.
- A one-off probe of a plugin module goes in `tests/scratch/` (gitignored).
