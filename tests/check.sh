#!/bin/sh
# Every check the pre-commit hook and CI run:
#   1. each .luau file in plugin/ and tests/ starts with --!strict
#   2. plugin/, the package Tern installs, holds only package files
#   2b. tests/fixtures/ (recorded output, the repo is public) names no home
#      folder but `me`, nor (outside CI) this machine's user or host name
#   2c. tests/locale-keys.sh: the locale files share their keys, and every key
#      the code names exists and every key is used
#   2d. tests/unused-exports.sh: every re-export in plugin/ (`export type X =
#      Module.Y`) is named by another file
#   3. luau-analyze type-checks the tests
#   4. tests/typecheck-plugin.sh: luau-lsp type-checks plugin/ against Tern's API
#      (luau-analyze can't load types/tern.d.luau), failing on new errors only
#   5. tests/run.sh
#
#   tests/check.sh       every check's output, then a summary line
#   tests/check.sh -q    only failing checks' output, then the summary line
#
# Files new to git count too (tests/lib/files.sh). The two type checkers use
# different solvers: luau-lsp the old one on plugin/, luau-analyze the new one
# on tests/, and through their `require`s on every plugin module a test loads,
# so such a module must satisfy both. Annotating table literals with their
# type (`local l: Link.Link = {...}`) satisfies both; the new solver reads a
# narrowing like `if x ~= "" then x else nil` as a negation type, not string?.
# Needs luau and luau-analyze (`brew install luau`) and luau-lsp (release
# binary, see tests/typecheck-plugin.sh). Exits non-zero on any failure.

cd "$(dirname "$0")/.." || exit 2
. tests/lib/files.sh

quiet=0
[ "$1" = "-q" ] && quiet=1
failures=""

# step NAME CMD...: runs CMD; prints its output (with -q, only on failure)
# and records NAME when it fails.
step() {
	name=$1
	shift
	out=$("$@" 2>&1)
	rc=$?
	if [ "$quiet" -eq 0 ] || [ "$rc" -ne 0 ]; then
		echo "== $name"
		[ -z "$out" ] || printf '%s\n' "$out"
	fi
	[ "$rc" -eq 0 ] || failures="$failures${failures:+, }$name"
}

strict() {
	rc=0
	for f in $(files 'plugin/*.luau' 'tests/*.luau'); do
		if [ "$(head -n 1 "$f")" != "--!strict" ]; then
			echo "FAIL  $f: first line must be --!strict"
			rc=1
		fi
	done
	return $rc
}

package() {
	rc=0
	for f in $(files plugin); do
		case "$f" in
		plugin/plugin.toml | plugin/LICENSE | plugin/README.md | plugin/README.zh-CN.md) ;;
		plugin/*.luau | plugin/locales/*.toml) ;;
		*)
			echo "FAIL  $f: plugin/ is the package Tern installs; keep this file outside it"
			rc=1
			;;
		esac
	done
	return $rc
}

fixtures() {
	rc=0
	# shellcheck disable=SC2046 # one path per word
	set -- $(files 'tests/fixtures/*')
	[ "$#" -gt 0 ] || return 0
	# Home folders: /Users/x, /home/x, C:\Users\x (any number of backslashes).
	# One match per line (-o): a fixture's JSON sits on one long line.
	if grep -noE '(/Users/|/home/|Users\\+)[^/\\"'"'"' ]+' "$@" | grep -vE '(/Users/|/home/|Users\\+)me$'; then
		echo "FAIL  a home folder other than \`me\` above: scrub it to /Users/me"
		rc=1
	fi
	# Only the machine that recorded a fixture can leak its own names, so CI
	# (user `runner`, a word the tests use) skips this; the pre-commit hook
	# on the recording machine runs it.
	[ -z "$CI" ] || return $rc
	for word in "$(id -un 2>/dev/null)" "$(hostname -s 2>/dev/null)"; do
		[ "${#word}" -ge 3 ] || continue
		if grep -nowF -- "$word" "$@"; then
			echo "FAIL  this machine's name \`$word\` above: scrub it"
			rc=1
		fi
	done
	return $rc
}

analyze() {
	# shellcheck disable=SC2046 # one path per word
	luau-analyze $(files 'tests/*.luau')
}

step "--!strict" strict
step "package contents" package
step "fixtures scrubbed" fixtures
step "locale keys" sh tests/locale-keys.sh
step "re-exports used" sh tests/unused-exports.sh
step "luau-analyze" analyze
step "luau-lsp (plugin/)" sh tests/typecheck-plugin.sh
step "tests" sh tests/run.sh

if [ -n "$failures" ]; then
	echo "check: FAILED ($failures)"
	exit 1
fi
echo "check: OK"
