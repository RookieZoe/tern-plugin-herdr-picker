# Sourced by the check scripts: `files PATTERN...` lists the files matching
# each git pathspec, tracked or not (new files included, ignored ones left
# out), so a module and its test are checked before their first `git add`.
files() {
	git ls-files --cached --others --exclude-standard -- "$@"
}
