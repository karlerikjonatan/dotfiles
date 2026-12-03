# dotfiles

My personal macOS shell, git, and vim configuration. Reproducible on a new
machine with a single script.

## Setup on a new machine

```sh
git clone <this-repo-url>
cd dotfiles
./install.sh
```

Then adjust the machine-local files the installer seeds for you:

1. `~/.gitconfig.local` — your git `name`/`email` (and any per-directory work
   identity). Git refuses to commit until it's set (`user.useConfigOnly`).
2. `~/.zprofile.local` — machine PATH/env (Homebrew, version managers, extra
   completion `fpath`). Uncomment what this machine has.
3. `~/.zshrc.local` — secrets (e.g. `NPM_TOKEN`), work-specific env/aliases and
   overrides. Sourced last, so its settings win.

Open a new shell (or `exec zsh -l`) to load everything.

### Copy or link

```sh
./install.sh          # copy files into $HOME (default)
./install.sh --link   # symlink files in $HOME to this clone
```

- **Copy** (default): installed files are independent of the clone. Edit them in
  the repo and re-run `./install.sh` after pulling; edits made directly in
  `$HOME` stay there until you port them back (the next install backs them up).
- **Link**: `~/.zshrc` etc. point into the clone, so edits and pulls take effect
  immediately. Keep the clone where it is.

Either way, any existing file that would change is moved into
`~/.dotfiles-backup/<timestamp>.XXXXXX/` first (a copy identical to the repo, or a
link to it, is just replaced), and an existing `*.local` file is **never**
overwritten. Re-running when nothing changed changes nothing.

## What's here

| Repo file | Installs to | Purpose |
|-----------|-------------|---------|
| `.zshenv` | `~/.zshenv` | Env for all zsh invocations (minimal; `EDITOR`). |
| `.zprofile` | `~/.zprofile` | Login-shell entry point. Sources `~/.zprofile.local` for machine PATH/env. |
| `.zshrc` | `~/.zshrc` | Interactive shell: completion, history, git-aware prompt, keybindings. Sources `~/.zshrc.local` last. |
| `.vimrc` | `~/.vimrc` | Vim settings. |
| `.gitconfig` | `~/.gitconfig` | Git settings. Identity-free; includes `~/.gitconfig.local`. |
| `.gitignore_global` | `~/.gitignore` | Global git ignores (macOS and Vim junk); `core.excludesfile`. Merge any old rules from the backup. |
| `.hushlogin` | `~/.hushlogin` | Silences the login banner. |

### Local, untracked files (created per machine)

| File | Seeded from | Holds |
|------|-------------|-------|
| `~/.gitconfig.local` | `.gitconfig.local.example` | Your `[user]` identity + optional per-directory `includeIf`. |
| `~/.zprofile.local` | `.zprofile.local.example` | Machine PATH/env and completion `fpath` (read before `compinit`). |
| `~/.zshrc.local` | `.zshrc.local.example` | Secrets, work env/aliases, overrides (read last). |

### Prompt

The prompt shows the current directory (`~` at home) and, inside a git repo,
the branch plus `+` staged, `*` unstaged and `?` untracked markers. The `?`
check lists untracked files on every prompt; if that's slow in a huge repo,
disable it globally or per repo in `~/.zshrc.local` (see the template).

### Per-directory identity (optional)

To use a different git identity for repos under a directory, uncomment the
`includeIf` block in `~/.gitconfig.local` and point it at an override file you
create (e.g. `~/.gitconfig.work`), which just sets the alternate `[user]`:

```gitconfig
[includeIf "gitdir:~/path/to/work/"]
	path = ~/.gitconfig.work
```

## Secrets

Never put tokens or passwords in tracked files — only in `~/.zshrc.local`.

## Testing

```sh
sh tests/install_test.sh      # installer, against throwaway $HOMEs
zsh -f tests/zshrc_test.zsh   # .zshrc startup, local override, prompt
```
