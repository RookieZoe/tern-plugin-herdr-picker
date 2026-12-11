#!/bin/sh
# Checks plugin/locales/*.toml against the message keys plugin/*.luau uses:
#
#   - every locale file has the same keys as en.toml;
#   - every key written whole in the code ("error.no_id", a string literal
#     whose part before the dot is a locale section) is in en.toml;
#   - every key in en.toml is written whole somewhere, or is one the code
#     builds at run time (DYNAMIC below).
#
# Run from the repo root (tests/check.sh does).

# Keys plugin/ builds by joining strings, so no literal names them:
#   home.<row>, home.<row>_detail        HOME_ROWS in mode_home.luau
#   sheet.<mode>_placeholder / _noun     the sheet of each mode
#   sheet.launch_title_<from>            the last step's title
#   <key>_reason                         a disabled row's reason
DYNAMIC='^home\.|^sheet\.[a-z]+_(placeholder|noun)$|^sheet\.launch_title_|_reason$'

tmp=$(mktemp -d) || exit 2
trap 'command rm -rf "$tmp"' EXIT

# keys FILE: section.key, one per line, sorted.
keys() {
	sed -n -e 's/^\[\([a-z_]*\)\][[:space:]]*$/S \1/p' -e 's/^\([a-z_][a-z_0-9]*\)[[:space:]]*=.*/K \1/p' "$1" |
		while read -r kind name; do
			if [ "$kind" = S ]; then
				section=$name
			else
				echo "$section.$name"
			fi
		done | sort -u
}

rc=0
keys plugin/locales/en.toml >"$tmp/en"
for f in plugin/locales/*.toml; do
	[ "$f" = plugin/locales/en.toml ] && continue
	keys "$f" >"$tmp/other"
	for k in $(comm -23 "$tmp/en" "$tmp/other"); do
		echo "FAIL  $f: missing $k (in en.toml)"
		rc=1
	done
	for k in $(comm -13 "$tmp/en" "$tmp/other"); do
		echo "FAIL  $f: $k is not in en.toml"
		rc=1
	done
done

sections=$(sed 's/\..*//' "$tmp/en" | sort -u | tr '\n' '|' | sed 's/|$//')
# A literal ending in "_" is the start of a built key, not a key.
grep -ohE '"[a-z_]+\.[a-z_0-9]*[a-z0-9]"' plugin/*.luau | tr -d '"' | grep -E "^($sections)\." | sort -u >"$tmp/used"

for k in $(comm -23 "$tmp/used" "$tmp/en"); do
	echo "FAIL  plugin/*.luau uses $k, which plugin/locales/en.toml lacks"
	rc=1
done
for k in $(comm -23 "$tmp/en" "$tmp/used" | grep -vE "$DYNAMIC"); do
	echo "FAIL  plugin/locales/en.toml: $k is used nowhere (or add its pattern to DYNAMIC in $0)"
	rc=1
done
exit $rc
