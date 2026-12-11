#!/bin/sh
# Installs this checkout's plugin/ on a test host over ssh and reloads it in
# that host's Tern, so a change can be tried there before it's released.
#
#   scripts/install-on.sh <ssh destination>     e.g. me@linux-box, or a ~/.ssh/config alias
#
# A Linux or macOS host gets `tern plugin install <copy> --force`. A Windows
# host gets the files copied over its install, then `tern plugin reload`:
# there `install --force` fails with "os error 32" while Tern runs, and ssh's
# admin token needs TERN_DAEMON_SOCKET to reach the desktop's Tern
# (docs/tern-plugin-findings.md). Needs ssh keys (BatchMode).

dest=$1
if [ -z "$dest" ]; then
	echo "usage: scripts/install-on.sh <ssh destination>" >&2
	exit 2
fi
cd "$(dirname "$0")/.." || exit 2

# ssh, minus OpenSSH's "** WARNING" banner lines.
ssh_() { ssh -o BatchMode=yes "$dest" "$@" 2>&1 | sed '/^\*\*/d'; }

os=$(ssh -o BatchMode=yes "$dest" uname -s 2>/dev/null)
case "$os" in
Linux | Darwin)
	# shellcheck disable=SC2016 # expanded on the host
	tar -C plugin -cf - . | ssh -o BatchMode=yes "$dest" '
		set -e
		tern=$(command -v tern || echo "$HOME/.local/bin/tern")
		tmp=$(mktemp -d); trap "rm -rf \"$tmp\"" EXIT
		mkdir "$tmp/herdr-picker" && tar -C "$tmp/herdr-picker" -xf -
		"$tern" plugin install "$tmp/herdr-picker" --force
		"$tern" plugin list | grep herdr-picker' 2>&1 | sed '/^\*\*/d'
	;;
*)
	# Windows: no uname. Copy the files to the home folder, then let
	# PowerShell (read from stdin; inline quoting eats `\\`) put them in place.
	ssh_ 'powershell -NoProfile -Command "Remove-Item -Recurse -Force herdr-picker-install -ErrorAction SilentlyContinue"' >/dev/null
	scp -q -o BatchMode=yes -r plugin "$dest:herdr-picker-install" 2>&1 | sed '/^\*\*/d'
	ssh_ 'powershell -NoProfile -Command -' <<'PS'
$ErrorActionPreference = "Stop"
$env:TERN_DAEMON_SOCKET = "\\.\pipe\tern-$env:USERNAME"
$src = Join-Path $HOME "herdr-picker-install"
$dst = Join-Path (tern plugin dir) "herdr-picker"
New-Item -ItemType Directory -Force $dst | Out-Null
Copy-Item -Recurse -Force (Join-Path $src "*") $dst
# Drop what the checkout no longer has. (One statement per line: PowerShell
# runs stdin line by line, so a block can't span lines.)
Get-ChildItem -Recurse -File $dst | Where-Object { -not (Test-Path (Join-Path $src $_.FullName.Substring($dst.Length))) } | Remove-Item -Force
Remove-Item -Recurse -Force $src
tern plugin reload herdr-picker
tern plugin list | Select-String herdr-picker
PS
	;;
esac
