#!/bin/bash

# Install system packages. Must be run as root.
# Supports apt (Debian/Ubuntu) on Linux and Homebrew on macOS.

set -e

# shellcheck disable=SC1090,SC1091,SC2154
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" \
	&& pwd)/common.bash"

if ! is_root; then
	msg_err "Must be run as root user to install packages"
	exit 1
fi

has_gui () {
	ls /usr/share/xsessions/ 2>/dev/null
}

# Install apt packages on Debian/Ubuntu.
install_apt_packages () {
	local gcc_version="" apt_gcc_libcpp_docs=""
	# shellcheck disable=SC2154  # defined in common.bash, sourced above
	apt_packages=(
		"${common_packages[@]}"
		adduser anacron apt-file build-essential clang clang-tidy
		clang-tools clangd cpio cron cron-daemon-common debconf
		debconf-i18n debian-archive-keyring debianutils dkms expect
		gcc-doc libsecret-tools logrotate vim-addon-manager xclip
	)
	apt_gui_packages=(
		cheese shotcut vlc
	)
	if have gcc; then
		gcc_version="$(gcc --version | grep ^gcc | sed 's/^.* //g' | cut -d'.' -f1)"
		apt_gcc_libcpp_docs="libstdc++-$gcc_version-doc"
	fi
	msg_info "Installing apt packages..."
	apt-get update && \
		apt-get install -y "${apt_packages[@]}" ${apt_gcc_libcpp_docs:+"$apt_gcc_libcpp_docs"}
	if has_gui; then
		msg_info "Installing apt gui packages..."
		apt-get install -y "${apt_gui_packages[@]}" || \
			msg_err "Failed to install some apt gui packages."
	fi
}

os="$(os_name)"
case "$os" in
	linux)
		if have apt-get; then
			install_apt_packages
		fi
		;;
	darwin)
		if ! have brew; then
			msg_info "Installing Homebrew..."
			brew_install="$(mktemp)"
			download https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh \
				"$brew_install" || \
				msg_err "Failed to download Homebrew installer."
			if [ -f "$brew_install" ]; then
				NONINTERACTIVE=1 bash "$brew_install" || \
					msg_err "Failed to install Homebrew."
			fi
			rm -f "$brew_install"
		fi
		;;
esac
