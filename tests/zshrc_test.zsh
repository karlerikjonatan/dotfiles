#!/bin/zsh -f
# Tests for .zshrc, each sourcing it in a subshell with a throwaway $HOME.
# Run: zsh -f tests/zshrc_test.zsh
setopt NO_UNSET EXTENDED_GLOB

REPO_DIR=${${0:A}:h:h}
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
failures=0

check() {
  local desc=$1; shift
  if "$@"; then
    print -r -- "ok   - $desc"
  else
    print -r -- "FAIL - $desc"
    (( failures++ ))
  fi
}

# Source .zshrc in a subshell with HOME=$1, then eval $2; prints its output.
in_shell() {
  HOME=$1 GIT_CONFIG_NOSYSTEM=1 zsh -f -c 'source "$1/.zshrc"; eval "$2"' _ "$REPO_DIR" "$2" 2>&1
}
# Same, with compinit stubbed to log its arguments instead of running.
with_stub() {
  HOME=$1 GIT_CONFIG_NOSYSTEM=1 zsh -f -c '
    compinit() { print -r -- "compinit $*" }
    source "$1/.zshrc"' _ "$REPO_DIR" 2>&1
}
new_home() { mktemp -d "$TMP/home.XXXXXX" }
# Literal substring tests (`[[` can't be passed to check as a command).
has() { [[ $1 == *$2* ]] }
lacks() { [[ $1 != *$2* ]] }
mtime() { zstat +mtime -- $1 }
zmodload -F zsh/stat b:zstat
zmodload zsh/datetime

print "# compinit freshness"
H=$(new_home)
check "missing dump: full compinit" [ "$(with_stub $H)" = "compinit " ]
check "missing dump: dump created/touched" [ -e $H/.zcompdump ]
check "fresh dump: fast compinit -C" [ "$(with_stub $H)" = "compinit -C" ]
touch -t 202001010000 $H/.zcompdump
check "stale dump: full compinit" [ "$(with_stub $H)" = "compinit " ]
check "stale dump: next start is fast again" [ "$(with_stub $H)" = "compinit -C" ]
H=$(new_home)
in_shell $H : >/dev/null
touch -t 202001010000 $H/.zcompdump
in_shell $H : >/dev/null
check "real compinit refreshes a stale, unchanged dump" \
  [ $(mtime $H/.zcompdump) -gt $(( EPOCHSECONDS - 3600 )) ]

print "# local override"
H=$(new_home)
check "sourcing without ~/.zshrc.local returns 0" \
  [ "$(HOME=$H zsh -f -c 'source "$1/.zshrc"; print $?' _ $REPO_DIR)" = 0 ]
print -r -- 'HISTSIZE=123; unsetopt AUTO_CD' > $H/.zshrc.local
check "~/.zshrc.local settings win" \
  [ "$(in_shell $H 'print $HISTSIZE; [[ -o AUTO_CD ]] && print on || print off')" = $'123\noff' ]

print "# prompt"
H=$(new_home)
check "sources without errors or output" [ -z "$(in_shell $H :)" ]
p=$(in_shell $H 'cd ~; vcs_info; print -P -- $PROMPT')
check "prompt shows ~ at home" [ "${p//$'\e'\[[0-9;]#m}" = "~ ❯ " ]

G=(env -i PATH="$PATH" HOME="$H" GIT_CONFIG_NOSYSTEM=1 git -c user.name=t -c user.email=t@t -c init.defaultBranch=main)
mkdir -p $H/proj/sub
$G init -q --template= $H/proj
print tracked > $H/proj/sub/tracked
$G -C $H/proj add -A && $G -C $H/proj commit -qm init
touch $H/proj/untracked
vcs() { in_shell $H "cd ~/proj/sub; $1; vcs_info; print -r -- \$vcs_info_msg_0_" }
check "untracked file shows '?' from a subdirectory" has "$(vcs :)" '?'
check "per-repo opt-out hides '?'" \
  lacks "$(vcs "zstyle ':vcs_info:git*+set-message:*:proj' hooks")" '?'
check "global opt-out hides '?'" \
  lacks "$(vcs "zstyle -d ':vcs_info:git*+set-message:*' hooks")" '?'
mkdir $H/proj/emptydir
$G -C $H/proj add untracked
check "staged file clears '?' (empty dirs ignored)" lacks "$(vcs :)" '?'
check "staged file shows '+'" has "$(vcs :)" '+'

print
if (( failures == 0 )); then
  print "All zshrc tests passed."
else
  print "$failures zshrc test(s) failed."
  exit 1
fi
