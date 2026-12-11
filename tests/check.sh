#!/bin/sh
# Every check the pre-commit hook and CI run:
#   1. each tracked .luau file in plugin/ and tests/ starts with --!strict
#   2. plugin/, the package Tern installs, holds only package files
#   3. luau-analyze type-checks the tests
#   4. tests/typecheck-plugin.sh: luau-lsp type-checks plugin/ against Tern's API
#      (luau-analyze can't load types/tern.d.luau), failing on new errors only
#   5. tests/run.sh
# Needs luau and luau-analyze (`brew install luau`) and luau-lsp (release
# binary, see tests/typecheck-plugin.sh). Exits non-zero on any failure.

cd "$(dirname "$0")/.." || exit 2
failed=0

echo "== --!strict"
for f in $(git ls-files 'plugin/*.luau' 'tests/*.luau'); do
	if [ "$(head -n 1 "$f")" != "--!strict" ]; then
		echo "FAIL  $f: first line must be --!strict"
		failed=1
	fi
done

echo "== package contents"
for f in $(git ls-files plugin); do
	case "$f" in
	plugin/plugin.toml | plugin/LICENSE | plugin/README.md | plugin/README.zh-CN.md) ;;
	plugin/*.luau | plugin/locales/*.toml) ;;
	*)
		echo "FAIL  $f: plugin/ is the package Tern installs; keep this file outside it"
		failed=1
		;;
	esac
done

echo "== luau-analyze"
# shellcheck disable=SC2046 # one path per word
luau-analyze $(git ls-files 'tests/*.luau') || failed=1

echo "== luau-lsp (plugin/)"
sh tests/typecheck-plugin.sh || failed=1

sh tests/run.sh || failed=1

[ "$failed" -eq 0 ] || exit 1
