#!/usr/bin/env bash

# Generate the bash and zsh rc files (~/.bashrc and ~/.zshrc) by writing
# their settings with one command per part so that they are always real
# files and never symlinks. This keeps the shell settings under version
# control while the files themselves stay machine specific.
#
# Both rc files load the common shell settings from shrex and their own
# parts from bashrex or zshrex, only the shell specific header differs.
#
# Usage: shrex.bash install|uninstall [bash|zsh]
#
# Without a shell argument the rc of the login shell is used, this is the
# unattended default. The zenmoi installer asks for the preferred shell in
# an interactive install and passes it to this script.

# Stop on first error.
set -e

# shellcheck disable=SC1090,SC1091
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.bash"

trap 'rm -f "$tmp"' EXIT

# conf_of prints the rc file path of a shell.
conf_of () {
	case "$1" in
	bash) echo "${BASHRC_PATH:-$HOME/.bashrc}" ;;
	zsh) echo "${ZSHRC_PATH:-$HOME/.zshrc}" ;;
	esac
}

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

# desc_of prints the description of a config part name.
desc_of () {
	case "$1" in
	configs) echo "configurations" ;;
	local) echo "local settings" ;;
	*) echo "$1" ;;
	esac
}

# gen_header writes the shell specific header of the rc file.
gen_header () {
	case "$1" in
	bash)
		w '#!/bin/bash'
		w '# shellcheck disable=SC1090'
		w '#'
		w '# Root bashrc, contains sym links to logically grouped settings'
		blank
		w '# Do nothing in non-interactive session as invoked by scp using sshd'
		# shellcheck disable=SC2016  # generated content, $- must stay literal
		w 'case $- in'
		w '	*i*) ;;'
		w '	*) return ;;'
		w 'esac'
		blank
		w '# Control bash history'
		w 'HISTCONTROL=ignoreboth # ignore duplicatess and commands with lead space'
		w 'HISTSIZE=1000          # no. of cmds stored in memory in present bash session'
		w 'HISTFILESIZE=2000      # no. of cmds at startup + no. of cmds at session end'
		w 'shopt -s histappend    # append to previous history'
		blank
		w '# Check window size after each command, if necessary, updates LINES & COLUMNS'
		w 'shopt -s checkwinsize'
		blank
		w '# Make less more friendly for non-text input files, see lesspipe(1)'
		# shellcheck disable=SC2016  # generated content, $ must stay literal
		w '[ -x /usr/bin/lesspipe ] && eval "$(SHELL=/bin/sh lesspipe)"'
		blank
		w '# Enable programmable completion features'
		w 'if ! shopt -oq posix; then'
		w '	if [ -f /usr/share/bash-completion/bash_completion ]; then'
		w '		source /usr/share/bash-completion/bash_completion'
		w '	elif [ -f /etc/bash_completion ]; then'
		w '		source /etc/bash_completion'
		w '	fi'
		w 'fi'
		;;
	zsh)
		w '#!/bin/zsh'
		w '#'
		w '# shellcheck shell=bash disable=SC1090'
		;;
	esac
}

# gen_rc generates the rc file of a shell into the temp file.
gen_rc () {
	local shell="$1" part
	local parts=()

	# Config parts of the shell in source order.
	case "$shell" in
	bash)
		parts=(options keymaps configs completions local aliases plugins prompt)
		;;
	zsh)
		parts=(options keymaps configs completions local aliases prompt plugins)
		;;
	esac

	gen_header "$shell"
	blank

	source_part 'shell common settings' '.config/shrex/common/common.sh'

	for part in "${parts[@]}"; do
		blank
		source_part "$shell $(desc_of "$part")" \
			".config/${shell}rex/$part/$part.$shell"
	done
}

usage () {
	echo "Usage: shrex.bash install|uninstall [bash|zsh]" >&2
}

# login_shell prints the login shell of the user, bash when unknown.
login_shell () {
	local shell
	shell="$(basename "${SHELL:-/bin/bash}")"
	case "$shell" in
	bash | zsh)
		echo "$shell"
		;;
	*)
		echo "bash"
		;;
	esac
}

main () {
	local cmd="${1:-}" shell="${2:-}" conf

	if [ -z "$shell" ]; then
		# Unattended default: generate the rc of the login shell.
		shell="$(login_shell)"
	else
		case "$shell" in
		bash | zsh)
			;;
		*)
			usage
			exit "$EXIT_ERROR"
			;;
		esac
	fi

	conf="$(conf_of "$shell")"

	case "$cmd" in
	install)
		if ! prepare_target "$conf"; then
			exit "$EXIT_SKIP"
		fi
		mkdir -pv "$(dirname "$conf")"
		tmp="$(mktemp)"
		gen_rc "$shell"
		mv "$tmp" "$conf"
		echo "Generated $(tilde "$conf")."
		;;
	uninstall)
		remove_target "$conf" gen_rc "$shell"
		;;
	*)
		usage
		exit "$EXIT_ERROR"
		;;
	esac
}

main "$@"
