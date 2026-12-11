#!/bin/sh
# Loads plugin/ in a real Tern, apart from the user's: a session daemon of its
# own (temp HOME, TERN_CONFIG_DIR and socket, no window), the plugin linked
# and reloaded, then its status read. It catches what the luau CLI can't: an
# error while host.luau and the modules it requires load in Tern's VM (a
# Luau library call Tern lacks, a require that doesn't resolve there). The
# window half loads only in a window, so window.luau is not checked here.
#
#   tests/tern-load.sh      prints the reload line; exits 1 when the plugin
#                           fails to load, 2 when Tern isn't installed
#
# Uses the `tern` at $TERN_EXE, else the app's. Not part of tests/check.sh,
# which runs without Tern (CI, the test hosts).

cd "$(dirname "$0")/.." || exit 2

tern=${TERN_EXE:-/Applications/Tern.app/Contents/MacOS/tern}
if [ ! -x "$tern" ]; then
	echo "tern not found at $tern (set TERN_EXE)" >&2
	exit 2
fi

# The default TMPDIR keeps the socket path under the 104-byte limit.
dir=$(mktemp -d) || exit 2
export HOME="$dir" TERN_CONFIG_DIR="$dir/tern-config" TERN_DAEMON_SOCKET="$dir/td.sock"
mkdir -p "$TERN_CONFIG_DIR"

cleanup() {
	"$tern" daemon stop --socket "$TERN_DAEMON_SOCKET" >/dev/null 2>&1
	rm -rf "$dir"
}
trap cleanup EXIT

"$tern" daemon --login --socket "$TERN_DAEMON_SOCKET" >"$dir/daemon.log" 2>&1 &
i=0
while [ ! -S "$TERN_DAEMON_SOCKET" ]; do
	i=$((i + 1))
	if [ "$i" -gt 50 ]; then
		echo "the daemon didn't start:" >&2
		cat "$dir/daemon.log" >&2
		exit 2
	fi
	sleep 0.2
done

"$tern" plugin link "$PWD/plugin" >/dev/null || exit 1
# reload exits 1 when a plugin failed to load; its line carries the error.
"$tern" plugin reload herdr-picker
