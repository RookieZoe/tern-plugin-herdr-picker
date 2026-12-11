#!/bin/sh
# Reads the live session's blocks back with plugin/split_command.luau, to see
# how Tern really reports the Splits the plugin opened. Needs tern and luau.
# Prints one line per block: id, the Terminal it attaches to (- for none),
# and the start of its command line.
#
#   tests/probe-tern-ls.sh [tern ls options, e.g. --window KEY]
#   ssh host tern ls --json | tests/probe-tern-ls.sh -    another host's blocks
#
# Over ssh to a Windows host, `tern ls` needs TERN_DAEMON_SOCKET
# (docs/tern-plugin-findings.md).

cd "$(dirname "$0")/.." || exit 2

dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT

if [ "$1" = "-" ]; then
	cat >"$dir/ls.json"
else
	tern ls --json "$@" >"$dir/ls.json" || exit 1
fi
if grep -q ']=========]' "$dir/ls.json"; then
	echo "tern ls output holds the probe's string delimiter" >&2
	exit 1
fi

# The luau CLI can't read files, so the JSON goes into the probe as a string;
# the modules sit beside it, for its relative requires.
cp plugin/split_command.luau tests/lib/json.luau tests/lib/tern_stub.luau "$dir/"
{
	cat <<'LUAU'
local json = require("./json")
local split_command = require("./split_command")(require("./tern_stub")())
local doc = json.decode([=========[
LUAU
	cat "$dir/ls.json"
	cat <<'LUAU'
]=========])
for _, session in doc.sessions do
	for _, tab in session.tabs do
		for _, b in tab.blocks do
			local line = b.command or table.concat(b.args or {}, " ")
			print(string.format("%-16s %-20s %s", tostring(b.id), split_command.attached(b) or "-", string.sub(line, 1, 100)))
		end
	end
end
LUAU
} >"$dir/probe.luau"
luau "$dir/probe.luau"
