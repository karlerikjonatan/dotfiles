# ─── Shell options (set first: the compinit freshness glob needs EXTENDED_GLOB) ───
setopt PROMPT_SUBST
setopt AUTO_CD
setopt AUTO_PUSHD
setopt PUSHD_IGNORE_DUPS
setopt PUSHD_SILENT
setopt INTERACTIVE_COMMENTS
setopt EXTENDED_GLOB
setopt NO_BEEP

# ─── Completion (full security check at most once/24h, else fast) ───
# Extra completion dirs belong on fpath in ~/.zprofile.local (sourced before this).
autoload -Uz compinit
if [[ ! -e $HOME/.zcompdump || -n $HOME/.zcompdump(#qN.mh+24) ]]; then
  # compinit reuses an unchanged dump without rewriting it; touch restarts the 24h clock.
  compinit && touch "$HOME/.zcompdump"
else
  compinit -C
fi

# ─── Prompt plumbing ───
autoload -Uz vcs_info add-zsh-hook

# ─── History ───
HISTFILE="$HOME/.zsh_history"
HISTSIZE=50000
SAVEHIST=50000

setopt EXTENDED_HISTORY
setopt HIST_IGNORE_ALL_DUPS
setopt HIST_IGNORE_SPACE
setopt HIST_REDUCE_BLANKS
setopt HIST_VERIFY
setopt SHARE_HISTORY

# ─── Completion styles ───
zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}'
zstyle ':completion:*' use-cache on
zstyle ':completion:*' cache-path "$HOME/.cache/zsh/zcompcache"

# ─── Prompt (git-aware via vcs_info) ───
zstyle ':vcs_info:*' enable git
zstyle ':vcs_info:git:*' check-for-changes true
zstyle ':vcs_info:git:*' stagedstr   '%F{green}+%f'
zstyle ':vcs_info:git:*' unstagedstr '%F{red}*%f'
zstyle ':vcs_info:git:*' formats       '%F{cyan}%b%f%c%u'
zstyle ':vcs_info:git:*' actionformats '%F{yellow}%b|%a%f%c%u'

# Untracked-files marker: append a red '?' when the work tree has untracked files.
# One `git ls-files` from the repo root (vcs_info only runs this hook inside a
# repo); --directory stops at the first untracked dir instead of listing its contents.
# Opt out in ~/.zshrc.local — see .zshrc.local.example.
zstyle ':vcs_info:git*+set-message:*' hooks git-untracked
+vi-git-untracked() {
  local REPLY
  if git -C "${hook_com[base]}" ls-files --others --exclude-standard \
       --directory --no-empty-directory 2>/dev/null | read -r; then
    hook_com[unstaged]+='%F{red}?%f'
  fi
}

add-zsh-hook precmd vcs_info

# path (current folder, ~ for home) + git + status-colored ❯
PROMPT='%F{green}%1~%f${vcs_info_msg_0_:+ }${vcs_info_msg_0_} %(?.%F{green}.%F{red})❯%f '

# ─── Keybindings ───
bindkey -e
# Prefix-aware history search on Up/Down (type a prefix, arrows cycle matches).
autoload -Uz up-line-or-beginning-search down-line-or-beginning-search
zle -N up-line-or-beginning-search
zle -N down-line-or-beginning-search
bindkey '^[[A' up-line-or-beginning-search
bindkey '^[[B' down-line-or-beginning-search

# Treat '/' as a word separator so ^W / M-b / M-f stop at path segments.
WORDCHARS=${WORDCHARS//[\/]}

# ─── Local, untracked overrides & secrets (e.g. NPM_TOKEN, work env). ───
# Sourced last so its settings win. Use `if` (not `&&`) so a missing file
# doesn't leave $? = 1 and turn the first prompt red.
if [[ -f $HOME/.zshrc.local ]]; then
  source "$HOME/.zshrc.local"
fi
