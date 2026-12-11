# Coding standards

Read at review. Mechanical rules live in `tests/check.sh`, not here; these are the judgement calls a check can't make.

## Docs follow the code

When a change removes, renames or changes what a code path does, every description of it is updated in the same change: `AGENTS.md`, `GLOSSARY.md`, `docs/` (the findings, ADRs), both READMEs, and the comments in `plugin/` that name it. A past-tense line that names the version it describes is history and stays.

## Decisions go in a pure module

A decision with more than one branch (which path opens a Split, what a link means, how the Terminal list joins its sources) lives in a module of `plugin/` that a test can load (`split_plan.luau`, `link.luau`, `terminal_list.luau`, `programs.luau`, each `mode_<name>.luau`), with its branches tested. `host.luau` and `window.luau` carry decisions out: they gather what the module needs, call it, and act on the answer.
