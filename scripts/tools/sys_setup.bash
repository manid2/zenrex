#!/bin/bash
#
# Setup system executables from bins/. Run as root to install them into
# /usr/local/bin, without root they are installed into ~/.local/bin.

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

install_bin () {
	local dst_dir=/usr/local/bin
	if [ "$(id -u)" -ne 0 ]; then
		dst_dir="$HOME/.local/bin"
	fi
	install -v -p -m 755 -D -t "$dst_dir" "$1"
}

install_bin "$repo/bins/tmxr"
