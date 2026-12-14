#!/usr/bin/env bash

# Generate the bash and zsh rc files (~/.bashrc and ~/.zshrc) by writing
# their settings with one command per part so that they are always real
# files and never symlinks. This keeps the shell settings under version
# control while the files themselves stay machine specific.
#
# Both rc files load the common shell settings from shrex and their own
# parts from bashrex or zshrex, only the shell specific header differs.
#
#
# Without a shell argument the rc of the login shell is used, this is the
# unattended default. The zenmoi installer asks for the preferred shell in
# an interactive install and passes it to this script.
#
# The diff command shows the changes of the rc against a fresh
# regeneration and the apply command syncs them back into this script by
# their lines: added lines are appended as w calls of their shell and
# removed lines that map to a w or source_part call drop it. Changes
# that cannot be mapped, e.g. structural edits of the sourced blocks,
# are reported for a manual apply. The patched script is verified to
# regenerate the rc before it replaces this file.
#
# Usage: shrex.bash install|uninstall|list|diff|apply [bash|zsh] [--all]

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
	echo "Usage: shrex.bash install|uninstall|list|diff|apply" \
		"[bash|zsh] [--all]" >&2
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

# regen_rc regenerates the rc of a shell into the given file with the
# path overrides of the tests and the diff and apply commands.
# Usage: regen_rc <file> <shell>
regen_rc () {
	local out="$1" shell="$2"

	rm -f "$out"
	case "$shell" in
	bash)
		BASHRC_PATH="$out" bash "${BASH_SOURCE[0]}" install bash \
			< /dev/null > /dev/null 2>&1
		;;
	zsh)
		ZSHRC_PATH="$out" bash "${BASH_SOURCE[0]}" install zsh \
			< /dev/null > /dev/null 2>&1
		;;
	esac
	[ -f "$out" ]
}

# diff_rc shows the changes of the rc of a shell against a fresh
# regeneration and exits 1 when they differ, like diff.
# Usage: diff_rc <shell>
diff_rc () {
	local shell="$1" conf tmprc
	conf="$(conf_of "$shell")"

	if [ ! -f "$conf" ]; then
		echo "Missing: $(tilde "$conf")."
		exit 1
	fi
	tmprc="$(mktemp)"
	if ! regen_rc "$tmprc" "$shell"; then
		echo "ERROR: could not regenerate $(tilde "$conf")." >&2
		rm -f "$tmprc"
		exit "$EXIT_ERROR"
	fi
	if cmp -s "$tmprc" "$conf"; then
		rm -f "$tmprc"
		exit "$EXIT_OK"
	fi
	echo "diff generated $(tilde "$conf")"
	diff -u -L "generated/$(tilde "$conf")" -L "$(tilde "$conf")" \
		"$tmprc" "$conf" || true
	rm -f "$tmprc"
	exit 1
}

# apply_w_changes rewrites the w lines of this script: removed rc lines
# lose their w line and added lines are appended in a shell specific
# case block at the end of gen_rc. Removed lines that belong to a
# source_part call drop the whole call. Lines that cannot be mapped to
# the script are reported on stderr.
# Usage: apply_w_changes <script> <added file> <removed file> <out file> <shell>
apply_w_changes () {
	local script="$1" addfile="$2" delfile="$3" out="$4" shellarg="$5"
	awk -v ADDFILE="$addfile" -v DELFILE="$delfile" -v SHELLARG="$shellarg" '
		BEGIN {
			Q = sprintf("%c", 39)
			BS = sprintf("%c", 92)
			while ((getline line < DELFILE) > 0)
				rem[line] = 1
			close(DELFILE)
			while ((getline line < ADDFILE) > 0)
				add[++nadd] = line
			close(ADDFILE)
		}
		function escq(s) {
			gsub(Q, Q BS BS Q Q, s)
			return s
		}
		function unescq(s) {
			gsub(Q BS BS Q Q, Q, s)
			return s
		}
		function wcall(s) {
			return "w " Q escq(s) Q
		}
		{
			line = $0
			tail = line
			sub(/^[ \t]*/, "", tail)
			if (tail == "gen_rc () {")
				in_genrc = 1
			# A literal w line of a removed rc line is dropped.
			if (substr(tail, 1, 2) == "w ") {
				content = substr(tail, 3)
				sub("^" Q, "", content)
				sub(Q "$", "", content)
				content = unescq(content)
				if (content in rem) {
					seen[content] = 1
					next
				}
			}
			# A source_part call whose whole emitted block was removed
			# is dropped.
			if (substr(tail, 1, 12) == "source_part ") {
				args = substr(tail, 13)
				if (match(args, Q "[^" Q "]*" Q)) {
					desc = substr(args, RSTART + 1, RLENGTH - 2)
					rest = substr(args, RSTART + RLENGTH)
					if (match(rest, Q "[^" Q "]*" Q)) {
						path = substr(rest, RSTART + 1, RLENGTH - 2)
						l1 = "# source " desc
						l2 = "if [ -f ~/" path " ]; then"
						l3 = "\tsource ~/" path
						if ((l1 in rem) && (l2 in rem) && (l3 in rem) && ("fi" in rem))
							next
					}
				}
			}
			# Added lines are appended in a shell specific block at the
			# end of gen_rc.
			if (in_genrc && tail == "}") {
				if (nadd > 0) {
					print ""
					print "\t# Lines synced from the rc file of the " SHELLARG " shell."
					print "\tcase \"$shell\" in"
					print "\t" SHELLARG ")"
					for (i = 1; i <= nadd; i++)
						print "\t\t" wcall(add[i])
					print "\t\t;;"
					print "\tesac"
				}
				in_genrc = 0
			}
			print line
		}
		END {
			for (l in rem)
				if (!(l in seen))
					print "- " l > "/dev/stderr"
		}
	' "$script" > "$out"
}

# apply_rc syncs the changes of the rc of a shell back into this script
# by their lines. The patched script is verified to regenerate the rc
# before it replaces this file.
# Usage: apply_rc <shell> <apply all>
apply_rc () {
	local shell="$1" all="$2"
	local conf d tmpdir script_dir
	conf="$(conf_of "$shell")"
	script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

	if [ ! -f "$conf" ]; then
		echo "Missing: $(tilde "$conf")."
		exit "$EXIT_SKIP"
	fi
	d="$(mktemp -d)"
	if ! regen_rc "$d/pristine" "$shell"; then
		echo "ERROR: could not regenerate $(tilde "$conf")." >&2
		rm -rf "$d"
		exit "$EXIT_ERROR"
	fi
	diff "$d/pristine" "$conf" > "$d/diff" || true
	awk '/^> / { print substr($0, 3) }' "$d/diff" > "$d/added"
	awk '/^< / { print substr($0, 3) }' "$d/diff" > "$d/removed"

	if [ ! -s "$d/added" ] && [ ! -s "$d/removed" ]; then
		echo "No line changes of $(tilde "$conf") to apply."
		rm -rf "$d"
		exit "$EXIT_OK"
	fi

	echo "Changes of $(tilde "$conf") for scripts/config/shrex.bash:"
	sed 's/^/  + /' "$d/added"
	sed 's/^/  - /' "$d/removed"

	if [ "$all" -ne 1 ]; then
		if [ ! -t 0 ]; then
			echo "Skip: $(tilde "$conf"), run with --all to apply without asking."
			rm -rf "$d"
			exit "$EXIT_SKIP"
		fi
		if ! prompt_yes_no "Apply these changes to scripts/config/shrex.bash?"; then
			echo "Skip: keeping scripts/config/shrex.bash."
			rm -rf "$d"
			exit "$EXIT_SKIP"
		fi
	fi

	# Patch a copy of this script next to a copy of common.bash so it
	# can run, verify it, then replace this file.
	tmpdir="$(mktemp -d)"
	cp "$script_dir/shrex.bash" "$script_dir/common.bash" "$tmpdir/"
	apply_w_changes "$tmpdir/shrex.bash" "$d/added" "$d/removed" \
		"$tmpdir/shrex.bash.new" "$shell" 2> "$d/unmapped"
	if [ -s "$d/unmapped" ]; then
		echo "Skip: these changes of $(tilde "$conf") need a manual apply" \
			"in scripts/config/shrex.bash:"
		sed 's/^/  /' "$d/unmapped"
		rm -rf "$d" "$tmpdir"
		exit "$EXIT_SKIP"
	fi
	if ! regen_patched_rc "$d/check" "$shell" \
		"$tmpdir/shrex.bash.new" || \
		! cmp -s "$d/check" "$conf"; then
		echo "Skip: the patched scripts/config/shrex.bash does not" \
			"reproduce $(tilde "$conf"), apply its changes manually."
		rm -rf "$d" "$tmpdir"
		exit "$EXIT_SKIP"
	fi
	mv "$tmpdir/shrex.bash.new" "$script_dir/shrex.bash"
	echo "Applied the changes of $(tilde "$conf") to scripts/config/shrex.bash."
	rm -rf "$d" "$tmpdir"
	exit "$EXIT_OK"
}

# regen_patched_rc regenerates the rc with a patched copy of this
# script into the given file.
# Usage: regen_patched_rc <file> <shell> <patched script>
regen_patched_rc () {
	local out="$1" shell="$2" script="$3"

	rm -f "$out"
	case "$shell" in
	bash)
		BASHRC_PATH="$out" bash "$script" install bash \
			< /dev/null > /dev/null 2>&1
		;;
	zsh)
		ZSHRC_PATH="$out" bash "$script" install zsh \
			< /dev/null > /dev/null 2>&1
		;;
	esac
	[ -f "$out" ]
}

main () {
	local cmd="${1:-}" shell="" all=0 arg conf

	shift
	for arg in "$@"; do
		case "$arg" in
		bash | zsh)
			if [ -n "$shell" ]; then
				usage
				exit "$EXIT_ERROR"
			fi
			shell="$arg"
			;;
		--all)
			all=1
			;;
		*)
			usage
			exit "$EXIT_ERROR"
			;;
		esac
	done
	if [ -z "$shell" ]; then
		# Unattended default: generate the rc of the login shell.
		shell="$(login_shell)"
	fi

	conf="$(conf_of "$shell")"

	case "$cmd" in
	install)
		if ! prepare_target "$conf"; then
			exit "$EXIT_SKIP"
		fi
		mkdir -p "$(dirname "$conf")"
		tmp="$(mktemp)"
		gen_rc "$shell"
		mv "$tmp" "$conf"
		echo "Generated $(tilde "$conf")."
		;;
	uninstall)
		remove_target "$conf" gen_rc "$shell"
		;;
	list)
		echo "$conf"
		;;
	diff)
		diff_rc "$shell"
		;;
	apply)
		apply_rc "$shell" "$all"
		;;
	*)
		usage
		exit "$EXIT_ERROR"
		;;
	esac
}

main "$@"
