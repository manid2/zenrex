#!/usr/bin/env bash

# Common helpers for the setup scripts in scripts/tools/.
# Meant to be sourced, not run standalone.
#
# Provides colored messages, tool presence checks, the user vs root
# install destination for executables, executable installation, symbolic
# links, directory creation, OS/arch detection, file downloads and an
# "install if missing" guard shared by downloads.bash, packages.bash,
# sys_packages.bash, sys_setup.bash and setup.bash.

# Colored messages, disabled when output is not a terminal or NO_COLOR is set.
if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
	C_OK=$'\033[32m'
	C_WARN=$'\033[33m'
	C_ERR=$'\033[31m'
	C_INFO=$'\033[36m'
	C_OFF=$'\033[0m'
else
	C_OK=""
	C_WARN=""
	C_ERR=""
	C_INFO=""
	C_OFF=""
fi

msg_ok ()   { printf '%s%s%s\n' "$C_OK"   "$*" "$C_OFF"; }
msg_warn () { printf '%s%s%s\n' "$C_WARN" "$*" "$C_OFF" >&2; }
msg_err ()  { printf '%s%s%s\n' "$C_ERR"  "$*" "$C_OFF" >&2; }
msg_info () { printf '%s%s%s\n' "$C_INFO" "$*" "$C_OFF"; }

# Return 0 when the command is available.
have () {
	command -v "$1" > /dev/null 2>&1
}

# Return 0 when running as the root user.
is_root () {
	[ "$(id -u)" -eq 0 ]
}

# Print the install directory for executables:
# /usr/local/bin as root, ~/.local/bin as a regular user.
bin_dir () {
	if is_root; then
		echo "/usr/local/bin"
	else
		echo "$HOME/.local/bin"
	fi
}

# Install an executable into the bin directory.
# Portable across GNU coreutils install and BSD install (macOS): copy the
# source into the destination directory keeping its file name.
install_bin () {
	local src="$1" dir
	dir="$(bin_dir)"
	mkdir -p "$dir"
	install -v -m 755 "$src" "$dir/"
}

# Create a symbolic link when neither a link nor a file exists at dst.
safe_link () {
	local src="$1" dst="$2"
	if [ ! -L "$dst" ] && [ ! -f "$dst" ]; then
		ln -s "$src" "$dst"
	fi
}

# Ensure a directory exists.
ensure_dir () {
	mkdir -p "$1"
}

# Print the lower case OS name, e.g. linux or darwin.
os_name () {
	uname -s | tr '[:upper:]' '[:lower:]'
}

# Print the machine architecture, e.g. x86_64 or arm64.
arch_name () {
	uname -m
}

# Packages with identical names shared by brew (macOS) and apt (Linux).
# Each OS script appends its own OS-specific packages on top of these.
# shellcheck disable=SC2034  # used by the sourcing tool scripts
common_packages=(
	aria2 bash chafa clang-format cmake coreutils curl dict diffutils
	findutils git git-gui git-lfs gitk global go grep hugo info lynx
	make manpages manpages-dev manpages-posix manpages-posix-dev neofetch
	pipx tig tmux universal-ctags vim w3m w3m-img wget zsh
	zsh-autosuggestions zsh-syntax-highlighting uget
)

# Download a file to a destination, creating parent directories.
# Tries curl, then wget, then aria2c, then axel — whichever is available.
download () {
	local url="$1" dst="$2"
	if have curl; then
		curl -sSfL "$url" -o "$dst" --create-dirs
	elif have wget; then
		wget -q --show-progress -O "$dst" "$url" || \
			wget -q -O "$dst" "$url"
	elif have aria2c; then
		aria2c -c -s16 -x16 -d "${dst%/*}" -o "${dst##*/}" "$url"
	elif have axel; then
		axel -a -n 16 -o "${dst%/*}" -O "${dst##*/}" "$url"
	else
		msg_err "No downloader found (curl, wget, aria2c or axel)."
		return 1
	fi
}

# Install <label> when the check command fails, then run the install
# command. A failing install is reported but does not abort the setup;
# the function always returns zero so that one failing tool does not stop
# the installation of the remaining tools.
# Usage: install_if <label> <check-command...> -- <install-command...>
install_if () {
	local label="$1"; shift
	local check=()
	while [ $# -gt 0 ] && [ "$1" != "--" ]; do
		check+=("$1"); shift
	done
	shift  # remove '--'
	if "${check[@]}"; then
		msg_ok "Skip: $label already present."
		return 0
	fi
	msg_info "Installing $label..."
	if "$@"; then
		msg_ok "Installed $label."
	else
		msg_err "Failed to install $label."
	fi
	return 0
}
