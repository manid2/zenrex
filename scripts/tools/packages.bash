#!/usr/bin/env bash

# Install user level language packages (pipx, cargo, gem, go) and
# Homebrew packages on macOS. A package manager is used only when it is
# available; a failure of one package set is reported but does not abort
# the rest.

set -e

# shellcheck disable=SC1090,SC1091,SC2154
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" \
	&& pwd)/common.bash"

# Install Homebrew packages and link the GNU utils on macOS.
install_brew_packages () {
	local brew_prefix pkg
	# shellcheck disable=SC2154  # defined in common.bash, sourced above
	brew_packages=(
		"${common_packages[@]}"
		gnu-sed libsecret-tools
	)
	msg_info "Installing brew packages: ${brew_packages[*]}"
	brew install "${brew_packages[@]}" || \
		msg_err "Failed to install some brew packages."

	# brew command-not-found handler
	brew tap homebrew/command-not-found || \
		msg_err "Failed to tap homebrew/command-not-found."

	# use gnu utils in macos
	brew_prefix="$(brew --prefix 2>/dev/null)" || \
		brew_prefix=""
	gnu_utils=(find grep install make readlink realpath sed)
	for pkg in "${gnu_utils[@]}"; do
		if [ -n "$brew_prefix" ] && [ -f "$brew_prefix/bin/g$pkg" ]; then
			safe_link "$brew_prefix/bin/g$pkg" "/usr/local/bin/$pkg" || \
				msg_err "Failed to link $pkg."
		fi
	done
}

# pipx packages
if have pipx; then
	pipx_packages=(gita grip weasyprint)
	msg_info "Installing pipx packages: ${pipx_packages[*]}"
	pipx install "${pipx_packages[@]}" || \
		msg_err "Failed to install some pipx packages."
fi

# cargo packages
if have cargo; then
	cargo_packages=(bat fd-find git-delta ripgrep sd tldr zoxide)
	msg_info "Installing cargo packages: ${cargo_packages[*]}"
	cargo install "${cargo_packages[@]}" || \
		msg_err "Failed to install some cargo packages."
fi

# gem packages
if have gem; then
	gem_packages=(github-linguist)
	msg_info "Installing gem packages: ${gem_packages[*]}"
	gem install "${gem_packages[@]}" || \
		msg_err "Failed to install some gem packages."
fi

# go packages
if have go; then
	go_packages=(github.com/file-go/fil@latest)
	msg_info "Installing go packages: ${go_packages[*]}"
	go install "${go_packages[@]}" || \
		msg_err "Failed to install some go packages."
fi

# Homebrew packages (macOS only)
if [ "$(os_name)" = "darwin" ] && have brew; then
	install_brew_packages
fi
