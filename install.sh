#!/bin/sh
# install.sh — install these dotfiles into $HOME.
#
#   ./install.sh          Copy files into $HOME (default). Copies don't follow
#                         the repo: re-run after pulling, and port edits made
#                         in $HOME back to the repo yourself.
#   ./install.sh --link   Symlink files to this clone instead, so editing
#                         ~/.zshrc edits the repo. Keep the clone where it is.
#
# - Moves any existing target that would change into
#   ~/.dotfiles-backup/<timestamp>.XXXXXX/ first, so nothing is lost. A plain copy
#   identical to the repo, or a link to it, is replaced without a backup.
# - Seeds local override files (~/.gitconfig.local, ~/.zprofile.local,
#   ~/.zshrc.local) from their *.example templates ONLY if they don't already
#   exist — real secrets are never clobbered. They are always plain files.
# - Idempotent: re-running in the same mode when nothing changed changes nothing.
set -eu

usage() {
	echo "Usage: $0 [--copy | --link]"
	echo "  --copy  copy files into \$HOME (default)"
	echo "  --link  symlink files in \$HOME to this repo"
}

mode=copy
for arg in "$@"; do
	case $arg in
		--copy) mode=copy ;;
		--link) mode=link ;;
		-h | --help)
			usage
			exit 0
			;;
		*)
			usage >&2
			exit 2
			;;
	esac
done

REPO_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd -P)
BACKUP_DIR=
changed=0

# Create this run's backup dir on first use. mktemp makes the name unique, so
# two runs in the same second never share a dir (and overwrite each other).
ensure_backup_dir() {
	if [ -z "$BACKUP_DIR" ]; then
		mkdir -p "$HOME/.dotfiles-backup"
		BACKUP_DIR=$(mktemp -d "$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S).XXXXXX")
	fi
}

# Install $REPO_DIR/$1 at $2 (copy or symlink, per $mode), moving an existing,
# differing target into $BACKUP_DIR first.
install_file() {
	src="$REPO_DIR/$1"
	dest="$2"
	if [ ! -f "$src" ]; then
		echo "  skip   $1 (missing in repo)"
		return
	fi
	if [ -L "$dest" ] && [ "$(readlink "$dest")" = "$src" ]; then
		linked=1
	else
		linked=0
	fi
	if [ "$mode" = link ] && [ "$linked" -eq 1 ]; then
		echo "  ok     $dest (linked)"
		return
	fi
	if [ "$mode" = copy ] && [ ! -L "$dest" ] && [ -f "$dest" ] && cmp -s "$src" "$dest"; then
		echo "  ok     $dest (unchanged)"
		return
	fi
	if [ "$linked" -eq 1 ] || { [ ! -L "$dest" ] && [ -f "$dest" ] && cmp -s "$src" "$dest"; }; then
		# Nothing to lose: a link to the repo, or a copy identical to it.
		rm -f "$dest"
	elif [ -L "$dest" ] || [ -e "$dest" ]; then
		# mv (not cp) keeps symlinks as links and never writes through them.
		ensure_backup_dir
		mv "$dest" "$BACKUP_DIR/"
		echo "  backup $dest -> $BACKUP_DIR/"
	fi
	if [ "$mode" = link ]; then
		ln -s "$src" "$dest"
		echo "  link   $dest -> $src"
	else
		cp "$src" "$dest"
		echo "  copy   $1 -> $dest"
	fi
	changed=1
}

# Seed $2 from template $REPO_DIR/$1 only if $2 does not already exist.
seed_file() {
	src="$REPO_DIR/$1"
	dest="$2"
	perm="${3:-644}"
	if [ -e "$dest" ] || [ -L "$dest" ]; then
		echo "  keep   $dest (exists — not overwritten)"
		return
	fi
	cp "$src" "$dest"
	chmod "$perm" "$dest"
	echo "  seed   $dest (from $1 — edit it and fill in real values)"
	changed=1
}

echo "Installing dotfiles from $REPO_DIR ($mode mode)"
echo

# --- tracked dotfiles: repo file -> target ---
install_file ".zshenv"           "$HOME/.zshenv"
install_file ".zprofile"         "$HOME/.zprofile"
install_file ".zshrc"            "$HOME/.zshrc"
install_file ".vimrc"            "$HOME/.vimrc"
install_file ".gitconfig"        "$HOME/.gitconfig"
install_file ".gitignore_global" "$HOME/.gitignore"
install_file ".hushlogin"        "$HOME/.hushlogin"

echo

# --- local overrides: seed from templates, never overwrite real ones ---
seed_file ".gitconfig.local.example" "$HOME/.gitconfig.local"
seed_file ".zprofile.local.example"  "$HOME/.zprofile.local"
seed_file ".zshrc.local.example"     "$HOME/.zshrc.local" 600

echo
if [ "$changed" -eq 1 ]; then
	echo "Done. Next steps:"
	echo "  1. Edit ~/.gitconfig.local  — set your name/email (commits fail until you do)."
	echo "  2. Edit ~/.zprofile.local   — machine PATH/env (Homebrew, toolchains, fpath)."
	echo "  3. Edit ~/.zshrc.local      — secrets, work env/aliases (kept out of git)."
	echo "  4. Open a new shell (or: exec zsh -l)."
	if [ "$mode" = copy ]; then
		echo "  Files were copied: edit them in the repo and re-run ./install.sh"
		echo "  (or re-run with --link to symlink them instead)."
	fi
	if [ -n "$BACKUP_DIR" ]; then
		echo "  Backups of replaced files: $BACKUP_DIR"
	fi
else
	echo "Done. Everything already up to date."
fi
