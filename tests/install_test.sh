#!/bin/sh
# Tests for install.sh, each against a throwaway $HOME. Run: sh tests/install_test.sh
set -u

REPO_DIR=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd -P)
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
failures=0
TRACKED=".zshenv .zprofile .zshrc .vimrc .gitconfig .gitignore .hushlogin"

check() {
	desc=$1
	shift
	if "$@"; then
		echo "ok   - $desc"
	else
		echo "FAIL - $desc"
		failures=$((failures + 1))
	fi
}

new_home() { H=$(mktemp -d "$TMP/home.XXXXXX"); }
# Run the installer against $H; output in $TMP/out, exit status in $rc.
run() {
	HOME=$H sh "$REPO_DIR/install.sh" "$@" >"$TMP/out" 2>&1
	rc=$?
}
# Repo source file for a target name in $HOME.
src_of() {
	case $1 in
		.gitignore) echo "$REPO_DIR/.gitignore_global" ;;
		*) echo "$REPO_DIR/$1" ;;
	esac
}
all_copies() {
	for f in $TRACKED; do
		[ ! -L "$H/$f" ] && cmp -s "$(src_of "$f")" "$H/$f" || return 1
	done
}
all_links() {
	for f in $TRACKED; do
		[ -L "$H/$f" ] && [ "$(readlink "$H/$f")" = "$(src_of "$f")" ] || return 1
	done
}
backups() { find "$H/.dotfiles-backup" -mindepth 1 -maxdepth 1 2>/dev/null | wc -l | tr -d ' '; }
out_has() { grep -q "$1" "$TMP/out"; }
perm_of() { ls -l "$1" | cut -c1-10; }
# git with only $H's config, no fsmonitor daemon, no identity from the env.
hgit() { env -i PATH="$PATH" HOME="$H" GIT_CONFIG_NOSYSTEM=1 git -c core.fsmonitor=false "$@"; }
fails() { ! "$@" >/dev/null 2>&1; }

echo "# fresh install"
new_home
run
check "exits 0 when nothing needed backing up" [ "$rc" -eq 0 ]
check "creates no backup dir" [ ! -e "$H/.dotfiles-backup" ]
check "copies every tracked file" all_copies
check "seeds ~/.gitconfig.local" [ -f "$H/.gitconfig.local" ]
check "seeds ~/.zprofile.local" [ -f "$H/.zprofile.local" ]
check "seeds ~/.zshrc.local with mode 600" [ "$(perm_of "$H/.zshrc.local")" = "-rw-------" ]
check "next steps mention ~/.gitconfig.local" out_has "Edit ~/.gitconfig.local"
check "next steps mention ~/.zprofile.local" out_has "Edit ~/.zprofile.local"
check "next steps mention ~/.zshrc.local" out_has "Edit ~/.zshrc.local"

echo "# re-run"
run
check "exits 0" [ "$rc" -eq 0 ]
check "reports everything up to date" out_has "Everything already up to date"

echo "# drifted copy"
echo "# edited in \$HOME" >>"$H/.zshrc"
echo "export NPM_TOKEN=secret" >"$H/.zshrc.local"
run
check "exits 0" [ "$rc" -eq 0 ]
check "restores the repo version" all_copies
check "backs up the drifted file" grep -q "edited in" "$H"/.dotfiles-backup/*/.zshrc
check "keeps the existing ~/.zshrc.local" grep -q "NPM_TOKEN=secret" "$H/.zshrc.local"

echo "# --link"
before=$(backups)
run --link
check "exits 0" [ "$rc" -eq 0 ]
check "symlinks every tracked file to the repo" all_links
check "backs up nothing (old copies matched the repo)" [ "$(backups)" = "$before" ]
check "leaves ~/.zshrc.local a plain file" [ ! -L "$H/.zshrc.local" ]
run --link
check "re-run reports everything up to date" out_has "Everything already up to date"

echo "# back to copy"
run --copy
check "exits 0" [ "$rc" -eq 0 ]
check "replaces links with copies" all_copies
check "backs up nothing (links pointed at the repo)" [ "$(backups)" = "$before" ]

echo "# copy over a foreign symlink"
new_home
echo "foreign" >"$TMP/foreign.vimrc"
ln -s "$TMP/foreign.vimrc" "$H/.vimrc"
run
check "exits 0" [ "$rc" -eq 0 ]
check "doesn't write through the link" grep -qx "foreign" "$TMP/foreign.vimrc"
check "installs a real copy" all_copies
check "backs up the link itself" [ -L "$(ls -d "$H"/.dotfiles-backup/*/.vimrc)" ]

echo "# two installs in the same second"
new_home
mkdir "$TMP/bin"
printf '#!/bin/sh\necho 20260101-000000\n' >"$TMP/bin/date"
chmod +x "$TMP/bin/date"
# Like run, but with `date` frozen so every run gets the same timestamp.
run_frozen() {
	HOME=$H PATH="$TMP/bin:$PATH" sh "$REPO_DIR/install.sh" >"$TMP/out" 2>&1
	rc=$?
}
echo "first" >"$H/.zshrc"
run_frozen
echo "second" >"$H/.zshrc"
run_frozen
check "exits 0" [ "$rc" -eq 0 ]
check "uses two distinct timestamped backup dirs" \
	[ "$(ls "$H/.dotfiles-backup" | grep -c '^20260101-000000\.')" -eq 2 ]
check "first backup survives" grep -qx "first" "$H"/.dotfiles-backup/*/.zshrc
check "second backup survives" grep -qx "second" "$H"/.dotfiles-backup/*/.zshrc

echo "# dangling local symlink"
new_home
ln -s "$TMP/nowhere" "$H/.zshrc.local"
run
check "keeps it instead of seeding through it" [ ! -e "$TMP/nowhere" ]

echo "# arguments"
run --help
check "--help exits 0" [ "$rc" -eq 0 ]
run --bogus
check "unknown option exits 2" [ "$rc" -eq 2 ]

echo "# git config"
new_home
run
hgit init -q --template= "$H/repo"
echo x >"$H/repo/file"
hgit -C "$H/repo" add file
check "commit fails until an identity is set" fails hgit -C "$H/repo" commit -qm test
hgit config -f "$H/.gitconfig.local" user.name "Test User"
hgit config -f "$H/.gitconfig.local" user.email "test@example.com"
check "commit succeeds once ~/.gitconfig.local sets it" hgit -C "$H/repo" commit -qm test
check "global excludes file ignores .DS_Store" hgit -C "$H/repo" check-ignore -q .DS_Store

echo
if [ "$failures" -eq 0 ]; then
	echo "All install tests passed."
else
	echo "$failures install test(s) failed."
	exit 1
fi
