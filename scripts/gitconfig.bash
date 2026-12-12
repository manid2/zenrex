#!/usr/bin/env bash

# Generate the global git config file (~/.gitconfig) by running git config
# commands so that it is always a real file and never a symlink. This keeps
# the git settings under version control while the file itself stays
# machine specific.
#
# If a global git config already exists then the user is prompted to either
# create a new one (the old file is backed up, identity is preserved) or skip.
#
# Usage: gen-gitconfig.bash

# Stop on first error.
set -e

gitconfig="${GIT_CONFIG_GLOBAL:-$HOME/.gitconfig}"

cfg () {
	git config --global "$@"
}

tilde () {
	echo "${1/#$HOME/~}"
}

prompt_yes_no () {
	local prompt="$1" default="${2:-n}" reply
	while true; do
		if [ "$default" = "y" ]; then
			read -r -p "$prompt [Y/n] " reply || return 1
		else
			read -r -p "$prompt [y/N] " reply || return 1
		fi
		case "$reply" in
			[Yy]*)
				return 0
				;;
			[Nn]*)
				return 1
				;;
			"")
				if [ "$default" = "y" ]; then
					return 0
				fi
				return 1
				;;
			*)
				echo "Please answer yes or no."
				;;
		esac
	done
}

# gen_gitconfig <user_name> <user_email>
gen_gitconfig () {
	local user_name="$1" user_email="$2"

	# Prompt for identity when it is not known.
	if [ -z "$user_name" ] || [ -z "$user_email" ]; then
		echo "Git identity is needed to generate $(tilde "$gitconfig")."
	fi
	[ -z "$user_name" ] && \
		{ read -r -p "git user.name (empty to skip): " user_name || true; }
	[ -z "$user_email" ] && \
		{ read -r -p "git user.email (empty to skip): " user_email || true; }

	cfg core.editor vim
	cfg core.pager delta

	cfg interactive.diffFilter "delta --color-only"
	cfg delta.navigate true

	# Use git grep with custom colors and 'less' pager as a workaround for
	# git-delta pager changing '-' to ':' in some file names.
	cfg color.grep.filename magenta
	cfg color.grep.linenumber green

	cfg diff.tool vimdiff
	cfg diff.colorMoved default
	cfg merge.tool vimdiff
	cfg difftool.prompt false

	cfg pull.rebase true
	cfg init.defaultBranch main
	cfg user.useConfigOnly true

	cfg log.abbrevCommit false
	cfg log.decorate false

	cfg filter.lfs.clean "git-lfs clean -- %f"
	cfg filter.lfs.smudge "git-lfs smudge -- %f"
	cfg filter.lfs.process "git-lfs filter-process"
	cfg filter.lfs.required true

	[ -n "$user_name" ] && cfg user.name "$user_name"
	[ -n "$user_email" ] && cfg user.email "$user_email"

	echo "Generated $(tilde "$gitconfig")."
}

main () {
	local user_name="" user_email=""

	if [ -f "$gitconfig" ]; then
		if [ ! -t 0 ]; then
			# Not interactive so skip instead of overwriting.
			echo "Skip: $(tilde "$gitconfig") already exists."
			exit 0
		fi
		if ! prompt_yes_no \
			"$(tilde "$gitconfig") already exists, create a new one?"; then
			echo "Skip: keeping existing $(tilde "$gitconfig")."
			exit 0
		fi
		# Preserve identity from the existing config before it is replaced.
		user_name="$(git config --global user.name || true)"
		user_email="$(git config --global user.email || true)"
		local backup="$gitconfig.bak.$(date +%Y%m%d%H%M%S)"
		mv "$gitconfig" "$backup"
		echo "Backed up $(tilde "$gitconfig") to $(tilde "$backup")."
	fi

	gen_gitconfig "$user_name" "$user_email"
}

main
