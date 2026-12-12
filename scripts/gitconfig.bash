#!/usr/bin/env bash

# Generate the global git config file (~/.gitconfig) by running git config
# commands so that it is always a real file and never a symlink. This keeps
# the git settings under version control while the file itself stays
# machine specific.
#
# Settings of tools that are not installed are skipped, e.g. the pager and
# diff settings of git-delta and the filters of git-lfs.
#
# If a global git config already exists then the user is prompted to either
# create a new one (the old file is backed up, identity is preserved) or skip.
#
# Usage: gitconfig.bash install|uninstall

# Stop on first error.
set -e

# shellcheck disable=SC1090,SC1091
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.bash"

gitconfig="${GIT_CONFIG_GLOBAL:-$HOME/.gitconfig}"

cfg () {
	git config --global "$@"
}

has_tool () {
	command -v "$1" > /dev/null 2>&1
}

# gen_gitconfig <user_name> <user_email>
gen_gitconfig () {
	local user_name="$1" user_email="$2"

	cfg core.editor vim

	# git-delta is nice for viewing diffs, skip it when not available.
	if has_tool delta; then
		cfg core.pager delta
		cfg interactive.diffFilter "delta --color-only"
		cfg delta.navigate true
	fi

	# Use git grep with custom colors and 'less' pager as a workaround for
	# git-delta pager changing '-' to ':' in some file names.
	cfg color.grep.filename magenta
	cfg color.grep.linenumber green

	cfg diff.tool vimdiff
	cfg diff.colorMoved default
	cfg merge.tool vimdiff
	cfg difftool.prompt false

	if has_tool git-lfs; then
		cfg filter.lfs.clean "git-lfs clean -- %f"
		cfg filter.lfs.smudge "git-lfs smudge -- %f"
		cfg filter.lfs.process "git-lfs filter-process"
		cfg filter.lfs.required true
	fi

	cfg pull.rebase true
	cfg init.defaultBranch main
	cfg user.useConfigOnly true

	cfg log.abbrevCommit false
	cfg log.decorate false

	if [ -n "$user_name" ]; then
		cfg user.name "$user_name"
	fi
	if [ -n "$user_email" ]; then
		cfg user.email "$user_email"
	fi
}

install_gitconfig () {
	local user_name="" user_email=""

	if [ -f "$gitconfig" ]; then
		if [ ! -t 0 ]; then
			# Not interactive so skip instead of overwriting.
			echo "Skip: $(tilde "$gitconfig") already exists."
			exit "$EXIT_SKIP"
		fi
		if ! prompt_yes_no \
			"$(tilde "$gitconfig") already exists, create a new one?"; then
			echo "Skip: keeping existing $(tilde "$gitconfig")."
			exit "$EXIT_SKIP"
		fi
		# Preserve identity from the existing config before it is replaced.
		user_name="$(git config --global user.name || true)"
		user_email="$(git config --global user.email || true)"
		backup_file "$gitconfig"
	fi

	# Prompt for identity when it is not known.
	if [ -z "$user_name" ] || [ -z "$user_email" ]; then
		echo "Git identity is needed to generate $(tilde "$gitconfig")."
	fi
	if [ -z "$user_name" ]; then
		read -r -p "git user.name (empty to skip): " user_name || true
	fi
	if [ -z "$user_email" ]; then
		read -r -p "git user.email (empty to skip): " user_email || true
	fi

	gen_gitconfig "$user_name" "$user_email"
	echo "Generated $(tilde "$gitconfig")."
}

uninstall_gitconfig () {
	if [ ! -f "$gitconfig" ]; then
		exit "$EXIT_OK"
	fi

	# The git identity is machine specific, read it from the existing config
	# so that a config generated with the same identity is detected as
	# unmodified.
	local user_name="" user_email="" tmpconf=""
	user_name="$(git config --global user.name || true)"
	user_email="$(git config --global user.email || true)"

	tmpconf="$(mktemp)"
	rm -f "$tmpconf"

	(
		export GIT_CONFIG_GLOBAL="$tmpconf"
		gen_gitconfig "$user_name" "$user_email"
	)

	if cmp -s "$tmpconf" "$gitconfig"; then
		rm -f "$tmpconf"
		echo "Removed $(tilde "$gitconfig")."
		rm "$gitconfig"
		exit "$EXIT_OK"
	fi
	rm -f "$tmpconf"
	echo "Skip: keeping modified $(tilde "$gitconfig")."
	exit "$EXIT_SKIP"
}

main () {
	case "${1:-}" in
	install)
		install_gitconfig
		;;
	uninstall)
		uninstall_gitconfig
		;;
	*)
		gen_usage gitconfig.bash
		exit "$EXIT_ERROR"
		;;
	esac
}

main "$@"
