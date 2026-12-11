#!/bin/sh
# Runs the plugin's tests with the luau CLI (`brew install luau`).
#
#   tests/run.sh              every tests/*.test.luau, then tests/*.test.sh
#   tests/run.sh FILE...      only these .test.luau files
#
# Exits non-zero when any file fails. A one-off probe of a plugin module goes
# in tests/scratch/ (gitignored, so the checks skip it): luau's `require`
# takes only paths relative to the file, `require("../../plugin/x")`.

cd "$(dirname "$0")/.." || exit 2

if ! command -v luau >/dev/null 2>&1; then
	echo "luau not found: brew install luau (or see https://github.com/luau-lang/luau/releases)" >&2
	exit 2
fi

failed=0

# run RUNNER FILE: runs FILE with RUNNER, counting a non-zero exit.
run() {
	echo "== $2"
	"$1" "$2" || failed=$((failed + 1))
}

if [ "$#" -gt 0 ]; then
	for f in "$@"; do run luau "$f"; done
else
	for f in tests/*.test.luau; do [ -e "$f" ] && run luau "$f"; done
	for f in tests/*.test.sh; do [ -e "$f" ] && run sh "$f"; done
fi

if [ "$failed" -gt 0 ]; then
	echo "$failed file(s) failed"
	exit 1
fi
echo "all passed"
