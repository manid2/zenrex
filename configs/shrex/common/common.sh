# shellcheck shell=bash disable=SC2034

# --- OS / architecture detection ---
SYS_NAME="$(uname -s)"
export SYS_PREFIX="/usr"

case "$SYS_NAME" in
    Darwin)
        export CLICOLOR=1
        export LANG="en_US.UTF-8"
        export LC_ALL="en_US.UTF-8"
        export HOMEBREW_NO_AUTO_UPDATE=1
        # Support both Apple Silicon (/opt/homebrew) and Intel (/usr/local) Macs
        for _brew in /opt/homebrew/bin/brew /usr/local/bin/brew; do
            if [ -x "$_brew" ]; then
                eval "$("$_brew" shellenv)"
                SYS_PREFIX="$(brew --prefix 2>/dev/null || echo /usr/local)"
                break
            fi
        done
        unset _brew
        ;;
esac

# --- XDG base directories ---
xdg_config="${XDG_CONFIG_HOME:-$HOME/.config}"

# --- Tool detection (only export when the tool is present) ---
if command -v fzf > /dev/null 2>&1; then
    if command -v fd > /dev/null 2>&1; then
        export FZF_DEFAULT_COMMAND='fd --strip-cwd-prefix'
    else
        export FZF_DEFAULT_COMMAND='find . -printf "%P\n"'
    fi
    export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
    export FZF_ALT_C_COMMAND="$FZF_DEFAULT_COMMAND"
    export FZF_DEFAULT_OPTS='--no-mouse'
fi

if command -v rg > /dev/null 2>&1; then
    export RIPGREP_CONFIG_PATH="$HOME/.ripgreprc"
fi

export MANPATH="$HOME/.local/share/man:${MANPATH:-}"

# Workspace aliases for faster navigation
export mwp="$HOME/Documents/myworkspace"
export msp="$HOME/Downloads/softwares"

alias mwp='cd "$mwp"'
alias msp='cd "$msp"'

# Lazy-loaded nvm (Node Version Manager)
export NVM_DIR="$msp/nvm"
if [ -s "$NVM_DIR/nvm.sh" ]; then
	# Prepend default/latest installed node bin to PATH so global CLIs work immediately
	_nvm_default_bin=$(find "$NVM_DIR"/versions/node -maxdepth 2 -type d -name bin 2>/dev/null | sort | tail -n 1)
	[ -n "$_nvm_default_bin" ] && export PATH="$_nvm_default_bin:$PATH"
	unset _nvm_default_bin

	_lazy_load_nvm() {
		unset -f nvm node npm npx corepack _lazy_load_nvm
		# shellcheck source=/dev/null
		source "$NVM_DIR/nvm.sh"
		# shellcheck source=/dev/null
		[ -s "$NVM_DIR/bash_completion" ] && source "$NVM_DIR/bash_completion"
	}

	nvm()      { _lazy_load_nvm; nvm "$@"; }
	node()     { _lazy_load_nvm; node "$@"; }
	npm()      { _lazy_load_nvm; npm "$@"; }
	npx()      { _lazy_load_nvm; npx "$@"; }
	corepack() { _lazy_load_nvm; corepack "$@"; }
fi

# Lazy-loaded rvm (Ruby Version Manager)
export RVM_DIR="$msp/rvm"
export rvm_path="$RVM_DIR"
if [ -s "$RVM_DIR/scripts/rvm" ]; then
	# Optional: expose default gemset bin dir without loading RVM.
	# find keeps the argument order, so the default bin dir wins when present.
	_rvm_default_bin=$(find "$RVM_DIR"/rubies/default/bin "$RVM_DIR"/gems -maxdepth 2 -type d -name bin 2>/dev/null | head -n 1)
	[ -n "$_rvm_default_bin" ] && export PATH="$_rvm_default_bin:$PATH"
	unset _rvm_default_bin

	_lazy_load_rvm() {
		unset -f rvm ruby gem bundle irb rake _lazy_load_rvm
		# shellcheck source=/dev/null
		source "$RVM_DIR/scripts/rvm"
		# shellcheck source=/dev/null
		[ -s "$RVM_DIR/scripts/completion" ] && source "$RVM_DIR/scripts/completion"
	}

	rvm()    { _lazy_load_rvm; rvm "$@"; }
	ruby()   { _lazy_load_rvm; ruby "$@"; }
	gem()    { _lazy_load_rvm; gem "$@"; }
	bundle() { _lazy_load_rvm; bundle "$@"; }
	irb()    { _lazy_load_rvm; irb "$@"; }
	rake()   { _lazy_load_rvm; rake "$@"; }
fi

# rust environment
RUST_DIR="$msp/rust"
export RUST_HOME="$RUST_DIR/.rustup"
export CARGO_HOME="$RUST_DIR/.cargo"
# shellcheck source=/dev/null
[ -s "$CARGO_HOME/env" ] && source "$CARGO_HOME/env"

# go environment
if command -v go > /dev/null 2>&1; then
    export GOPATH="${GOPATH:-$HOME/go}"
    _go_bin="$(go env GOPATH)/bin"
    export PATH="$_go_bin:$PATH"
    unset _go_bin
fi

# conda environment (PATH only, no shell hook for faster startup).
# Run `eval "$(conda shell.zsh hook)"` manually if auto-activation is needed.
CONDA_DIR="$msp/conda"
if command -v conda > /dev/null 2>&1; then
    _conda_bin="$(dirname "$(command -v conda)")"
    _conda_root="$(dirname "$_conda_bin")"
    export PATH="$_conda_bin:$PATH"
    unset _conda_bin _conda_root
fi

_shell="$(basename "${SHELL:-/bin/sh}")"

# init zoxide (zsh only, same reason as conda above)
if [ -n "${ZSH_VERSION:-}" ] && command -v zoxide > /dev/null 2>&1; then
    eval "$(zoxide init "$_shell")"
fi

unset _shell

# --- Unicode characters (box drawing) ---
uc_bdl_dr='┌'
uc_bdl_ur='└'
uc_bdl_h='─'

# --- ANSI color codes ---
BLUE='\e[34m'
CYAN='\e[36m'
GREEN='\e[32m'
RED='\e[31m'
YELLOW='\e[33m'
RESET='\e[0m'

# --- Plugin discovery and sourcing ---
find_plugins () {
    local pdir=~/.config/"$1"/plugins/
    find "$pdir" -maxdepth 1 -not -path "$pdir" -type d \
         -printf "%p\n" 2>/dev/null | sort
}

source_plugins () {
    local shell="$1"
    local psfx="${shell}"
    local pdir="${shell}rex"
    local ppath="" pname="" pfile=""

    if [ "$shell" = "sh" ]; then
        pdir="shrex"
    fi

    while IFS= read -r ppath;
    do
        pname="$(basename "$ppath")"
        pfile="$ppath/$pname.plugin.$psfx"

        if [ -f "$pfile" ]; then
            # shellcheck disable=SC1090
            source "$pfile"
        fi
    done < <(find_plugins "$pdir")
}

# --- Source shared sub-configs ---
for _f in \
    "$xdg_config/shrex/aliases/aliases.sh" \
    "$xdg_config/shrex/plugins/plugins.sh" \
    "$xdg_config/shrex/prompt/prompt.sh" \
    ; do
    # shellcheck disable=SC1090
    [ -f "$_f" ] && . "$_f"
done
unset _f
