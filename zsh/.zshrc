# Keep PATH and fpath free of duplicates. A child shell inherits FPATH
# (brew shellenv exports it), and a different fpath makes oh-my-zsh rebuild
# its completion cache.
typeset -U path fpath

# Atuin PTY proxy: hand the terminal to the proxy before anything else, so
# the outer shell does not load the rest of this file only to be replaced.
if [[ -x "$HOME/.atuin/bin/atuin" ]]; then
  . "$HOME/.atuin/bin/env"
  eval "$(atuin pty-proxy init zsh)"
fi

# Completion paths. oh-my-zsh runs compinit once, so add every fpath entry
# before it loads, and do not call compinit anywhere else in this file.
fpath=(
  "$HOME/.oh-my-zsh/custom/completions"
  "$HOME/.zsh_completions"
  "$HOME/.docker/completions"
  "$HOME/.local/share/zsh/site-functions"
  "$HOME/.grok/completions/zsh"
  # Also added by .zprofile (brew shellenv, OrbStack), which non-login shells
  # skip. List them here so every shell has the same fpath, in the same order.
  /opt/homebrew/share/zsh/site-functions
  /Applications/OrbStack.app/Contents/Resources/completions/zsh
  $fpath
)
# OPENSPEC:END

# If you come from bash you might have to change your $PATH.
# export PATH=$HOME/bin:/usr/local/bin:$PATH
export ZSH="$HOME/.oh-my-zsh"

export XDG_CONFIG_HOME="$HOME/.config"

export EDITOR="nvim"
export SUDO_EDITOR="$EDITOR"

# OS Detection
case "$OSTYPE" in
  darwin*)  OS="macos" ;;
  linux*)   OS="linux" ;;
  *)        OS="unknown" ;;
esac
ARCH=$(uname -m)

# Set list of themes to pick from when loading at random
# Setting this variable when ZSH_THEME=random will cause zsh to load
# a theme from this variable instead of looking in $ZSH/themes/
# If set to an empty array, this variable will have no effect.
# ZSH_THEME_RANDOM_CANDIDATES=( "robbyrussell" "agnoster" )

# Uncomment the following line to use case-sensitive completion.
# CASE_SENSITIVE="true"

# Uncomment the following line to use hyphen-insensitive completion.
# Case-sensitive completion must be off. _ and - will be interchangeable.
# HYPHEN_INSENSITIVE="true"

# Uncomment one of the following lines to change the auto-update behavior
# zstyle ':omz:update' mode disabled  # disable automatic updates
# zstyle ':omz:update' mode auto      # update automatically without asking
# zstyle ':omz:update' mode reminder  # just remind me to update when it's time

# Uncomment the following line to change how often to auto-update (in days).
# zstyle ':omz:update' frequency 13

# Uncomment the following line if pasting URLs and other text is messed up.
# DISABLE_MAGIC_FUNCTIONS="true"

# Uncomment the following line to disable colors in ls.
# DISABLE_LS_COLORS="true"

# Uncomment the following line to disable auto-setting terminal title.
# DISABLE_AUTO_TITLE="true"

# Uncomment the following line to enable command auto-correction.
# ENABLE_CORRECTION="true"

# Uncomment the following line to display red dots whilst waiting for completion.
# You can also set it to another string to have that shown instead of the default red dots.
# e.g. COMPLETION_WAITING_DOTS="%F{yellow}waiting...%f"
# Caution: this setting can cause issues with multiline prompts in zsh < 5.7.1 (see #5765)
# COMPLETION_WAITING_DOTS="true"

# Uncomment the following line if you want to disable marking untracked files
# under VCS as dirty. This makes repository status check for large repositories
# much, much faster.
# DISABLE_UNTRACKED_FILES_DIRTY="true"

# Uncomment the following line if you want to change the command execution time
# stamp shown in the history command output.
# You can set one of the optional three formats:
# "mm/dd/yyyy"|"dd.mm.yyyy"|"yyyy-mm-dd"
# or set a custom format using the strftime function format specifications,
# see 'man strftime' for details.
# HIST_STAMPS="mm/dd/yyyy"

# Would you like to use another custom folder than $ZSH/custom?
# ZSH_CUSTOM=/path/to/new-custom-folder

# Which plugins would you like to load?
# Standard plugins can be found in $ZSH/plugins/
# Custom plugins may be added to $ZSH_CUSTOM/plugins/
# Example format: plugins=(rails git textmate ruby lighthouse)
# Add wisely, as too many plugins slow down shell startup.
# Add GOPATH/bin if go is installed (must be before oh-my-zsh for hcloud plugin)
export PATH=$PATH:/usr/local/go/bin
export PATH="$PATH:${GOPATH:-$HOME/go}/bin"

plugins=(git kubectl docker terraform aws jj hcloud)

source "$ZSH/oh-my-zsh.sh"

# User configuration

# export MANPATH="/usr/local/man:$MANPATH"

# You may need to manually set your language environment
# export LANG=en_US.UTF-8

# Preferred editor for local and remote sessions
# if [[ -n $SSH_CONNECTION ]]; then
#   export EDITOR='vim'
# else
#   export EDITOR='mvim'
# fi

# Compilation flags
# export ARCHFLAGS="-arch x86_64"

# Set personal aliases, overriding those provided by oh-my-zsh libs,
# plugins, and themes. Aliases can be placed here, though oh-my-zsh
# users are encouraged to define aliases within the ZSH_CUSTOM folder.
# For a full list of active aliases, run `alias`.
#
# Example aliases
# alias zshconfig="mate ~/.zshrc"
# alias ohmyzsh="mate ~/.oh-my-zsh"

# iTerm2 integration (macOS only)
[[ "$OS" == "macos" ]] && test -e "${HOME}/.iterm2_shell_integration.zsh" && source "${HOME}/.iterm2_shell_integration.zsh"

# My Personal aliases
alias "$"=""
export EZA_CONFIG_DIR=$HOME/.config/eza
alias ls="eza --all --long --icons --git"


alias n="nvim"
alias rm="rip"
alias xx="exit"

# Opening zellij
alias zj="zellij"

# Add zig if exist
[[ -d "$HOME/.zig" ]] && export PATH="$PATH:$HOME/.zig"

# For cargo binaries
export PATH="$PATH:$HOME/.cargo/bin"

[[ -d "$HOME/.rustowl" ]] && export PATH="$PATH:$HOME/.rustowl"

# Add flutter path
[[ -d "$HOME/develop/flutter/bin" ]] && export PATH="$HOME/develop/flutter/bin:$PATH"


# Source a startup file only when it is a regular file that you own and that no
# other account can write. A world-writable file here would run code in every
# shell. Both files stay untracked, so keep them private.
_source_private() {
  local file=$1
  [[ -f $file ]] || return 0
  if [[ ! -O $file ]]; then
    print -u2 "skip $file: not owned by $USER"
    return 1
  fi
  zmodload -F zsh/stat b:zstat 2>/dev/null
  local -A st
  zstat -H st -- "$file" || return 1
  if (( (st[mode] & 8#22) )); then
    print -u2 "skip $file: group or other writable (mode ${(l:3::0:)$(([##8]st[mode]))})"
    return 1
  fi
  source -- "$file"
}

_source_private "$HOME/.fzf.zsh"
_source_private "$HOME/.work.sh"
unset -f _source_private

# Cache dynamic completions instead of generating them every shell startup
# Kubectl
if [[ $commands[kubectl] ]]; then
  if [[ ! -f "$HOME/.zsh_completions/_kubectl" ]]; then
    mkdir -p "$HOME/.zsh_completions"
    kubectl completion zsh > "$HOME/.zsh_completions/_kubectl"
  fi
fi

# jj
if [[ $commands[jj] ]]; then
  if [[ ! -f "$HOME/.zsh_completions/_jj" ]]; then
    mkdir -p "$HOME/.zsh_completions"
    COMPLETE=zsh jj > "$HOME/.zsh_completions/_jj"
  fi
fi


# Lazy-load NVM to avoid slow startup
export NVM_DIR="$HOME/.nvm"
nvm() {
  unset -f nvm
  [ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"
  [ -s "$NVM_DIR/bash_completion" ] && \. "$NVM_DIR/bash_completion"
  nvm "$@"
}
# Also lazy-load node/npm/npx so they trigger nvm load
node() { unset -f node npm npx; nvm &>/dev/null; command node "$@"; }
npm() { unset -f node npm npx; nvm &>/dev/null; command npm "$@"; }
npx() { unset -f node npm npx; nvm &>/dev/null; command npx "$@"; }

# NeoVim paths
[[ -d "$HOME/.local/nvim/bin" ]] && export PATH="$PATH:$HOME/.local/nvim/bin"

export PATH="$HOME/.yarn/bin:$HOME/.config/yarn/global/node_modules/.bin:$HOME/.local/bin:$PATH"

# Docker using layer caching
export DOCKER_BUILDKIT=1

# Homebrew paths
if [[ "$OS" == "macos" ]]; then
  if [[ "$ARCH" == "arm64" ]] && [[ -d "/opt/homebrew" ]]; then
    export PATH="/opt/homebrew/bin:$PATH"
    export PATH="/opt/homebrew/opt/ruby/bin:$PATH"
  elif [[ -d "/usr/local/bin" ]]; then
    export PATH="/usr/local/bin:$PATH"
    export PATH="/usr/local/opt/ruby/bin:$PATH"
  fi
elif [[ "$OS" == "linux" ]]; then
  [[ -x "/home/linuxbrew/.linuxbrew/bin/brew" ]] && eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv)"
fi

# Mise configuration - only run once
if [[ -x "$HOME/.local/bin/mise" ]]; then
  eval "$(~/.local/bin/mise activate zsh)"
elif command -v mise &>/dev/null; then
  eval "$(mise activate zsh)"
fi

eval "$(zoxide init zsh)"

# Ctrl+F: fuzzy-jump to a folder with zoxide (works in any terminal)
_zi_widget() { zle push-line; BUFFER="zi"; zle accept-line }
zle -N _zi_widget
bindkey '^F' _zi_widget

# bun completions
[ -s "$HOME/.bun/_bun" ] && source "$HOME/.bun/_bun"

# bun
export BUN_INSTALL="$HOME/.bun"
export PATH="$BUN_INSTALL/bin:$PATH"

# Render better text with bat for better looking help page
alias bathelp='bat --plain --language=help'
help() {
  "$@" --help 2>&1 | bathelp
}

# ~/.atuin/bin/env is sourced at the top of this file, inside the pty-proxy guard.

eval "$(starship init zsh)"
eval "$(atuin init zsh)"


alias oc="opencode"



# Added by Antigravity CLI installer
export PATH="$HOME/.local/bin:$PATH"


# I make mistakes sometimes typing pi as `pio`
command -v pi >/dev/null 2>&1 && alias pio="pi"

# gcloud comes from the Homebrew cask (gcloud-cli): binaries are symlinked into
# $(brew --prefix)/bin, so PATH needs no line here. Completion is a bashcompinit
# shim that registers itself via the bash `complete` builtin, so it must be
# sourced: zsh only autoloads functions from site-functions and never runs it.
gcloud_comp="${HOMEBREW_PREFIX:-/opt/homebrew}/share/google-cloud-sdk/completion.zsh.inc"
[[ -r "$gcloud_comp" ]] && source "$gcloud_comp"
unset gcloud_comp

# Added by cua-driver-rs installer — see https://github.com/trycua/cua
# $HOME/.local/bin is already prepended by the Antigravity block above, so this
# installer needs no second PATH line.

# >>> grok installer >>>
export PATH="$HOME/.grok/bin:$PATH"
# <<< grok installer <<<

# opencode
export PATH="$HOME/.opencode/bin:$PATH"

[[ -d "$HOME/.blood/bin" ]] && export PATH="$HOME/.blood/bin:$PATH"

# typeset -U only dedupes on array assignment. Scalar PATH= lines above, plus
# whatever third-party installers do, can still repeat entries (this collapsed
# 57 entries to 41). Collapse once, after every PATH change in this file.
path=($path)
fpath=($fpath)
