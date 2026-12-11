#!/bin/sh
# Every re-export in plugin/ (`export type X = Module.Y`, a type passed on
# from another module) is named as `<Module>.X` by another file in plugin/
# or tests/; one no other file names is listed, and the script exits 1. A
# re-export exists only to be named elsewhere, and one left behind when code
# moves reads as part of the module's interface when nothing uses it.
# luau-lsp doesn't report it. Other exports are a module's own types, which
# its functions' signatures carry whether or not a caller names them.

cd "$(dirname "$0")/.." || exit 2
. tests/lib/files.sh

status=0
for f in $(files 'plugin/*.luau'); do
	for name in $(sed -n 's/^export type \([A-Za-z_][A-Za-z0-9_]*\) = [A-Za-z_][A-Za-z0-9_]*\.[A-Za-z_][A-Za-z0-9_]*$/\1/p' "$f"); do
		if ! files 'plugin/*.luau' 'tests/*.luau' 'tests/**/*.luau' | grep -v "^$f\$" | xargs grep -qE "[A-Za-z_]\.$name\b"; then
			echo "$f: re-exported type $name is named by no other file"
			status=1
		fi
	done
done
exit $status
