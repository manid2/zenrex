#!/usr/bin/env bash

# Generate the quilt config file (~/.quiltrc) by writing its settings with
# one command per variable so that it is always a real file and never a
# symlink. This keeps the quilt settings under version control while the file
# itself stays machine specific.
#
# The config is only generated when quilt is installed on this system.
#
# Usage: quiltrc.bash install|uninstall

# Stop on first error.
set -e

# shellcheck disable=SC1090,SC1091
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.bash"

trap 'rm -f "$tmp"' EXIT

conf="${QUILTRC_PATH:-$HOME/.quiltrc}"

# set_var writes one quilt setting in its native VAR="value" syntax.
set_var () {
	printf '%s="%s"\n' "$1" "$2" >> "$tmp"
}

gen_quiltrc () {
	set_var QUILT_DIFF_ARGS "-u --color=auto"
	set_var QUILT_DIFF_OPTS "-p"
	set_var QUILT_PATCH_OPTS "-u -F0"
	set_var QUILT_REFRESH_ARGS \
		"-u --diffstat --strip-trailing-whitespace --no-timestamps"
}

main () {
	case "${1:-}" in
	install)
		require_tool quilt "$conf"
		if ! prepare_target "$conf"; then
			exit "$EXIT_SKIP"
		fi
		mkdir -pv "$(dirname "$conf")"
		tmp="$(mktemp)"
		gen_quiltrc
		mv "$tmp" "$conf"
		echo "Generated $(tilde "$conf")."
		;;
	uninstall)
		remove_target "$conf" gen_quiltrc
		;;
	*)
		gen_usage quiltrc.bash
		exit "$EXIT_ERROR"
		;;
	esac
}

main "$@"
