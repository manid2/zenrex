#!/usr/bin/env bash

# Generate the lynx config file (~/.lynxrc) by writing its settings with one
# command per option so that it is always a real file and never a symlink.
# This keeps the lynx settings under version control while the file itself
# stays machine specific.
#
# Usage: lynxrc.bash

# Stop on first error.
set -e

# shellcheck disable=SC1090,SC1091
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.bash"

conf="${LYNXRC_PATH:-$HOME/.lynxrc}"
tmp="$(mktemp)"
trap 'rm -f "$tmp"' EXIT

# set_opt writes one lynx setting in its native key=value syntax.
set_opt () {
	printf '%s=%s\n' "$1" "$2" >> "$tmp"
}

gen_lynxrc () {
	set_opt file_editor vim
	set_opt vi_keys on
	set_opt accept_all_cookies on
}

main () {
	if ! prepare_target "$conf"; then
		exit 0
	fi
	mkdir -pv "$(dirname "$conf")"
	gen_lynxrc
	mv "$tmp" "$conf"
	echo "Generated $(tilde "$conf")."
}

main
