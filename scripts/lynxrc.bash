#!/usr/bin/env bash

# Generate the lynx config file (~/.lynxrc) by writing its settings with one
# command per option so that it is always a real file and never a symlink.
# This keeps the lynx settings under version control while the file itself
# stays machine specific.
#
# The config is only generated when lynx is installed on this system.
#
# Usage: lynxrc.bash install|uninstall

# Stop on first error.
set -e

# shellcheck disable=SC1090,SC1091
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.bash"

trap 'rm -f "$tmp"' EXIT

conf="${LYNXRC_PATH:-$HOME/.lynxrc}"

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
	case "${1:-}" in
	install)
		require_tool lynx "$conf"
		if ! prepare_target "$conf"; then
			exit "$EXIT_SKIP"
		fi
		mkdir -pv "$(dirname "$conf")"
		tmp="$(mktemp)"
		gen_lynxrc
		mv "$tmp" "$conf"
		echo "Generated $(tilde "$conf")."
		;;
	uninstall)
		remove_target "$conf" gen_lynxrc
		;;
	*)
		gen_usage lynxrc.bash
		exit "$EXIT_ERROR"
		;;
	esac
}

main "$@"
