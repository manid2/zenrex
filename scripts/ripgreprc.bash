#!/usr/bin/env bash

# Generate the ripgrep config file (~/.ripgreprc) by writing its settings
# with one command per option so that it is always a real file and never a
# symlink. This keeps the ripgrep settings under version control while the
# file itself stays machine specific.
#
# The config is only generated when ripgrep (rg) is installed on this system.
#
# Usage: ripgreprc.bash install|uninstall

# Stop on first error.
set -e

# shellcheck disable=SC1090,SC1091
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.bash"

trap 'rm -f "$tmp"' EXIT

conf="${RIPGREPRC_PATH:-$HOME/.ripgreprc}"

# add_opt writes one ripgrep setting in its native option syntax.
add_opt () {
	printf '%s\n' "$1" >> "$tmp"
}

gen_ripgreprc () {
	add_opt --vimgrep
	add_opt --color=auto
}

main () {
	case "${1:-}" in
	install)
		require_tool rg "$conf"
		if ! prepare_target "$conf"; then
			exit "$EXIT_SKIP"
		fi
		mkdir -pv "$(dirname "$conf")"
		tmp="$(mktemp)"
		gen_ripgreprc
		mv "$tmp" "$conf"
		echo "Generated $(tilde "$conf")."
		;;
	uninstall)
		remove_target "$conf" gen_ripgreprc
		;;
	*)
		gen_usage ripgreprc.bash
		exit "$EXIT_ERROR"
		;;
	esac
}

main "$@"
