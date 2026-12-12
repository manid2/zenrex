#!/usr/bin/env bash

# Generate the zsh config file (~/.zshrc) by writing its settings with one
# command per part so that it is always a real file and never a symlink.
# This keeps the zsh settings under version control while the file itself
# stays machine specific.
#
# Usage: zshrc.bash install|uninstall

# Stop on first error.
set -e

# shellcheck disable=SC1090,SC1091
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.bash"

trap 'rm -f "$tmp"' EXIT

conf="${ZSHRC_PATH:-$HOME/.zshrc}"

# w writes one raw line to the config.
w () {
	printf '%s\n' "$1" >> "$tmp"
}

# blank writes an empty line to the config.
blank () {
	printf '\n' >> "$tmp"
}

# source_part writes a guarded source block for one config part.
source_part () {
	local desc="$1" part="$2"
	w "# source $desc"
	w "if [ -f ~/$part ]; then"
	w "	source ~/$part"
	w "fi"
}

gen_zshrc () {
	w '#!/bin/zsh'
	w '#'
	w '# shellcheck shell=bash disable=SC1090'
	blank

	source_part 'shell common settings' \
		'.config/shrex/common/common.sh'
	blank

	source_part 'zsh options' '.config/zshrex/options/options.zsh'
	blank

	source_part 'zsh keymaps' '.config/zshrex/keymaps/keymaps.zsh'
	blank

	source_part 'zsh configurations' \
		'.config/zshrex/configs/configs.zsh'
	blank

	source_part 'zsh completions' \
		'.config/zshrex/completions/completions.zsh'
	blank

	source_part 'zsh local settings' '.config/zshrex/local/local.zsh'
	blank

	source_part 'zsh aliases' '.config/zshrex/aliases/aliases.zsh'
	blank

	source_part 'zsh prompt' '.config/zshrex/prompt/prompt.zsh'
	blank

	source_part 'zsh plugins' '.config/zshrex/plugins/plugins.zsh'
}

main () {
	case "${1:-}" in
	install)
		if ! prepare_target "$conf"; then
			exit "$EXIT_SKIP"
		fi
		mkdir -pv "$(dirname "$conf")"
		tmp="$(mktemp)"
		gen_zshrc
		mv "$tmp" "$conf"
		echo "Generated $(tilde "$conf")."
		;;
	uninstall)
		remove_target "$conf" gen_zshrc
		;;
	*)
		gen_usage zshrc.bash
		exit "$EXIT_ERROR"
		;;
	esac
}

main "$@"
