#!/usr/bin/env bash

# Generate the ripgrep config file (~/.ripgreprc) by writing its settings
# with one command per option so that it is always a real file and never a
# symlink. This keeps the ripgrep settings under version control while the
# file itself stays machine specific.
#
# Usage: ripgreprc.bash

# Stop on first error.
set -e

# shellcheck disable=SC1090,SC1091
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.bash"

conf="${RIPGREPRC_PATH:-$HOME/.ripgreprc}"
tmp="$(mktemp)"
trap 'rm -f "$tmp"' EXIT

# add_opt writes one ripgrep setting in its native option syntax.
add_opt () {
	printf '%s\n' "$1" >> "$tmp"
}

gen_ripgreprc () {
	add_opt --vimgrep
	add_opt --color=auto
}

main () {
	if ! prepare_target "$conf"; then
		exit 0
	fi
	mkdir -pv "$(dirname "$conf")"
	gen_ripgreprc
	mv "$tmp" "$conf"
	echo "Generated $(tilde "$conf")."
}

main
