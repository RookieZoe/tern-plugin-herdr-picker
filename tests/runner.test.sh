#!/bin/sh
# tests/run.sh must fail when a test file fails, or a red suite reads as green.
# The fixture's case has to have run, so a missing file can't pass this.
cd "$(dirname "$0")/.." || exit 2

out=$(sh tests/run.sh tests/fixtures/failing.test.luau 2>&1)
code=$?
case "$out" in
*"FAIL  a case that fails"*) ;;
*)
	echo "FAIL  the failing fixture's case didn't run:"
	echo "$out"
	exit 1
	;;
esac
if [ "$code" -eq 0 ]; then
	echo "FAIL  run.sh exited 0 on a failing test file"
	exit 1
fi
echo "ok    run.sh exits non-zero on a failing test file"
