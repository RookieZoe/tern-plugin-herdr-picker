#!/bin/sh
# Type-checks plugin/*.luau against Tern's API (types/tern.d.luau) with
# luau-lsp, and fails on any error not in tests/luau-lsp-baseline.txt.
# Errors are compared by file and message, without line numbers, so edits
# elsewhere in a file don't count as new.
#
#   tests/typecheck-plugin.sh             check
#   tests/typecheck-plugin.sh --baseline  rewrite the baseline (after fixing
#                                         errors, or for one luau-lsp gets wrong)
#
# luau-lsp's default (old) solver: the new one can't load tern.d.luau.
# Install: https://github.com/JohnnyMorganz/luau-lsp/releases

cd "$(dirname "$0")/.." || exit 2
. tests/lib/files.sh

if ! command -v luau-lsp >/dev/null 2>&1; then
	echo "luau-lsp not found: see https://github.com/JohnnyMorganz/luau-lsp/releases" >&2
	exit 2
fi

baseline=tests/luau-lsp-baseline.txt
current=$(mktemp)
trap 'rm -f "$current"' EXIT

# One line per error: its first line, "file(line,col): message" → "file: message".
# shellcheck disable=SC2046 # one path per word
luau-lsp analyze --platform standard --definitions=@tern=types/tern.d.luau \
	$(files 'plugin/*.luau') 2>&1 |
	grep -E '^plugin/[^(]+\([0-9]+,[0-9]+\): ' |
	sed -E 's/\([0-9]+,[0-9]+\)//' | LC_ALL=C sort >"$current"

if [ "$1" = "--baseline" ]; then
	cp "$current" "$baseline"
	echo "wrote $baseline ($(wc -l <"$baseline" | tr -d ' ') errors)"
	exit 0
fi

new=$(LC_ALL=C comm -13 "$baseline" "$current")
if [ -n "$new" ]; then
	echo "$new" | sed 's/^/FAIL  /'
	echo "new type errors in plugin/ (luau-lsp analyze --definitions=@tern=types/tern.d.luau plugin/<file> for line numbers)"
	exit 1
fi
gone=$(LC_ALL=C comm -23 "$baseline" "$current" | wc -l | tr -d ' ')
[ "$gone" -eq 0 ] || echo "$gone baseline error(s) fixed: run tests/typecheck-plugin.sh --baseline"
echo "no new type errors"
