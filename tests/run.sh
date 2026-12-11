#!/bin/sh
# Runs the plugin's tests with the luau CLI (`brew install luau`).
#
#   tests/run.sh              every tests/*.test.luau, then tests/*.test.sh
#   tests/run.sh FILE...      only these .test.luau files
#
# Exits non-zero when any file fails.

cd "$(dirname "$0")/.." || exit 2

if ! command -v luau >/dev/null 2>&1; then
	echo "luau not found: brew install luau (or see https://github.com/luau-lang/luau/releases)" >&2
	exit 2
fi

failed=0

run_luau() {
	echo "== $1"
	luau "$1" || failed=$((failed + 1))
}

if [ "$#" -gt 0 ]; then
	for f in "$@"; do run_luau "$f"; done
else
	for f in tests/*.test.luau; do run_luau "$f"; done
	for f in tests/*.test.sh; do
		[ -e "$f" ] || continue
		echo "== $f"
		sh "$f" || failed=$((failed + 1))
	done
fi

if [ "$failed" -gt 0 ]; then
	echo "$failed file(s) failed"
	exit 1
fi
echo "all passed"
