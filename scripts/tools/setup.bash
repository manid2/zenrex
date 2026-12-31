#!/usr/bin/env bash

# Post-install setup: plugin managers, shell completions and convenience
# links. Run after the tools have been downloaded and installed.
#
# Steps are idempotent: they check the real installed state instead of
# sentinel done-files, so re-running setup only redoes what is missing
# and never alters a working config unless the user cleared it.
#
# nvim and conda are optional: their setup only runs when the tool is
# actually installed.

set -e

# shellcheck disable=SC1090,SC1091
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" \
	&& pwd)/common.bash"

# shellcheck disable=SC1090,SC1091
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" \
	&& pwd)/../../configs/shrex/plugins/lnr/lnr.plugin.sh"

# --- vim-plug (vim and nvim) ---
# PlugInstall is idempotent; only run it when the plugged tree is empty.
setup_vim_plug () {
	local editor="$1" plug_dir plugged
	case "$editor" in
		vim)
			plug_dir="$HOME/.vim/autoload"
			plugged="$HOME/.vim/plugged"
			;;
		nvim)
			plug_dir="${XDG_DATA_HOME:-$HOME/.local/share}/nvim/site/autoload"
			plugged="${XDG_DATA_HOME:-$HOME/.local/share}/nvim/plugged"
			;;
	esac
	[ -f "$plug_dir/plug.vim" ] || return 0
	if [ -d "$plugged" ] && [ -n "$(ls -A "$plugged" 2>/dev/null)" ]; then
		msg_ok "Skip: $editor plug plugins already installed."
		return 0
	fi
	msg_info "Installing $editor plug plugins..."
	"$editor" '+PlugInstall' '+qa'
}

if have vim; then
	setup_vim_plug vim
fi
if have nvim; then
	setup_vim_plug nvim
fi

# --- packer.nvim (nvim) ---
if have nvim && [ -d "${XDG_DATA_HOME:-$HOME/.local/share}/nvim/site/pack/packer/start/packer.nvim" ]; then
	msg_info "Compiling packer.nvim plugins..."
	nvim --headless '+PackerCompile' '+qa' 2>/dev/null || \
		msg_warn "PackerCompile skipped (no plugins configured yet)."
fi

# --- tpm (tmux plugin manager) ---
# install_plugins is idempotent; only run it when the plugins tree only
# holds tpm itself (i.e. no user plugins installed yet).
if [ -x ~/.tmux/plugins/tpm/bin/install_plugins ]; then
	shopt -s nullglob dotglob
	has_other=0
	for entry in ~/.tmux/plugins/*; do
		[ "$(basename "$entry")" = "tpm" ] && continue
		has_other=1
		break
	done
	shopt -u nullglob dotglob
	if [ "$has_other" -eq 0 ]; then
		msg_ok "Skip: tmux plugins already installed."
	else
		msg_info "Installing tmux plugins..."
		~/.tmux/plugins/tpm/bin/install_plugins
	fi
fi

# --- directories ---
mkdir -p ~/.local/{bin,lib,share} \
	~/.local/share/{ba,z}sh/user-{completions,functions}

# --- executables ---
if [ -f /usr/share/doc/git/contrib/git-jump/git-jump ]; then
	install_bin /usr/share/doc/git/contrib/git-jump/git-jump
fi

# --- git-sh-prompt ---
if [ -f /usr/lib/git-core/git-sh-prompt ]; then
	safe_link /usr/lib/git-core/git-sh-prompt ~/.local/lib/git-sh-prompt
else
	download https://raw.githubusercontent.com/git/git/refs/heads/master/contrib/completion/git-prompt.sh \
		~/.local/lib/git-sh-prompt || \
		msg_err "Failed to download git-sh-prompt."
fi

# --- fzf ---
lnr_bin -s ~/.vim/plugged/fzf/bin/fzf || true
lnr_target -s ~/.vim/plugged/fzf/shell/key-bindings.zsh \
	~/.local/share/zsh/user-functions/fzf-key-bindings.zsh || true
lnr_target -s ~/.vim/plugged/fzf/shell/completion.zsh \
	~/.local/share/zsh/user-completions/fzf-completions.zsh || true

# --- uv shell completions ---
setup_uv () {
	local shell comp_dir c f
	shell="$(basename "$SHELL")"
	comp_dir="$HOME/.local/share/$shell/user-completions"
	mkdir -p "$comp_dir"
	for c in uv uvx; do
		if have "$c"; then
			f="$comp_dir/${c}.${shell}"
			"$c" generate-shell-completion "$shell" > "$f"
		fi
	done
}
setup_uv
