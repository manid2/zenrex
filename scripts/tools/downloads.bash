#!/usr/bin/env bash

# Download and install user level developer tools.
# Every tool is installed only when it is not already present; a failure
# of one tool is reported but does not abort the installation of the rest.
# Tool locations (NVM_DIR, RVM_DIR, RUST_HOME, CARGO_HOME, CONDA_DIR and
# msp) come from the sourced shell common config.
#
# Usage: downloads.bash [--extras]
#   --extras   also install optional tools (conda) that are not part of
#              the default set.

set -e

# shellcheck disable=SC1090,SC1091
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" \
	&& pwd)/common.bash"

# shellcheck disable=SC1090,SC1091,SC2154
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" \
	&& pwd)/../../configs/shrex/common/common.sh"

# --- Options ---
install_extras=0
for arg in "$@"; do
	case "$arg" in
	--extras) install_extras=1 ;;
	*)
		msg_err "Unknown option: $arg"
		echo "Usage: $0 [--extras]" >&2
		exit 1
		;;
	esac
done

# --- Tool locations ---
VIM_PLUG="${XDG_DATA_HOME:-$HOME/.local/share}/nvim/site/autoload/plug.vim"
VIM_PLUG_URL=https://raw.githubusercontent.com/junegunn/vim-plug/master/plug.vim

PACKER_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/nvim/site/pack/packer/start/packer.nvim"
PACKER_URL=https://github.com/wbthomason/packer.nvim

NVM_URL=https://raw.githubusercontent.com/nvm-sh/nvm/master/install.sh

RVM_URL=https://get.rvm.io

RUST_URL=https://sh.rustup.rs

GO_URL=https://git.io/vQhTU

CONDA_URL="https://github.com/conda-forge/miniforge/releases/latest/download/Miniforge3-$(os_name)-$(arch_name).sh"

TPM_DIR=~/.tmux/plugins/tpm
TPM_URL=https://github.com/tmux-plugins/tpm

UV_URL=https://astral.sh/uv/install.sh
UV_BIN="$(bin_dir)/uv"

# --- Tool installs ---

# vim-plug - vim plugin manager (vim and nvim)
install_vim_plug () {
	download "$VIM_PLUG_URL" "$VIM_PLUG"
}
if have vim || have nvim; then
	install_if "vim-plug" \
		[ -f "$VIM_PLUG" ] -- \
		install_vim_plug
else
	msg_warn "Skip: vim-plug needs vim or nvim, install one and rerun."
fi

# packer.nvim - neovim plugin manager
if have nvim; then
	install_if "packer.nvim" \
		[ -d "$PACKER_DIR" ] -- \
		git clone --depth 1 "$PACKER_URL" "$PACKER_DIR"
else
	msg_warn "Skip: packer.nvim needs nvim, install it and rerun."
fi

# nvm - node version manager
install_nvm () {
	mkdir -pv "$NVM_DIR"
	local nvm_install
	nvm_install="$(mktemp)"
	download "$NVM_URL" "$nvm_install"
	PROFILE=/dev/null NVM_DIR="$NVM_DIR" bash "$nvm_install"
	rm -f "$nvm_install"
	# shellcheck source=/dev/null
	[ -s "$NVM_DIR/nvm.sh" ] && source "$NVM_DIR/nvm.sh"
	if command -v nvm > /dev/null 2>&1; then
		nvm install --lts
		nvm use --lts
		nvm alias default node
	fi
}
install_if "nvm" \
	[ -d "$NVM_DIR" ] -- \
	install_nvm

# rvm - ruby version manager
install_rvm () {
	mkdir -pv "$RVM_DIR"
	local rvm_install
	rvm_install="$(mktemp)"
	download "$RVM_URL" "$rvm_install"
	bash "$rvm_install" -s stable --ruby --ignore-dotfiles --path "$RVM_DIR"
	rm -f "$rvm_install"
	# shellcheck source=/dev/null
	[ -s "$RVM_DIR/scripts/rvm" ] && source "$RVM_DIR/scripts/rvm"
	if command -v rvm > /dev/null 2>&1; then
		rvm use ruby --default --latest
	fi
}
install_if "rvm" \
	[ -d "$RVM_DIR" ] -- \
	install_rvm

# rust
install_rust () {
	local rust_install
	rust_install="$(mktemp)"
	download "$RUST_URL" "$rust_install"
	RUST_HOME="$RUST_HOME" CARGO_HOME="$CARGO_HOME" bash "$rust_install" -s -- -y
	rm -f "$rust_install"
}
install_if "rust" \
	[ -d "$RUST_HOME" ] -- \
	install_rust

# golang
install_golang () {
	local go_install
	go_install="$(mktemp)"
	download "$GO_URL" "$go_install"
	bash "$go_install"
	rm -f "$go_install"
}
install_if "golang" \
	have go -- \
	install_golang

# conda - optional, only with --extras
install_conda () {
	local conda_sh="$CONDA_DIR/miniforge.sh"
	download "$CONDA_URL" "$conda_sh"
	bash "$conda_sh" -b -p "$CONDA_DIR"
}
if [ "$install_extras" -eq 1 ]; then
	install_if "conda" \
		[ -d "$CONDA_DIR" ] -- \
		install_conda
else
	msg_info "Skip: conda is optional, run with --extras to install it."
fi

# tpm - tmux plugin manager
if have tmux; then
	install_if "tpm" \
		[ -d "$TPM_DIR" ] -- \
		git clone "$TPM_URL" "$TPM_DIR"
else
	msg_warn "Skip: tpm needs tmux, install it and rerun."
fi

# uv - Python package and project manager
install_uv () {
	local uv_install
	uv_install="$(mktemp)"
	download "$UV_URL" "$uv_install"
	UV_NO_MODIFY_PATH=1 UV_INSTALL_DIR="$(bin_dir)" bash "$uv_install"
	rm -f "$uv_install"
}
install_if "uv" \
	[ -x "$UV_BIN" ] -- \
	install_uv
