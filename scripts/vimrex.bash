#!/usr/bin/env bash

# Install the vimrex editor suite for vim, nvim or both editors. The hand
# written configs keep the nvim directory structure in dot-config/nvim:
# - vim: copied to ~/.vim with init.vim copied as ~/.vimrc
# - nvim: copied to ~/.config/nvim
# - both: copied to ~/.config/nvim and the vim configs are linked to the
#   nvim configs so that both editors share the same files
#
# The uninstall command removes the files of the suite that were not
# modified after installation, modified files are kept.
#
# Usage: vimrex.bash install|uninstall [vim|nvim|both]

# Stop on first error.
set -e

# shellcheck disable=SC1090,SC1091
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.bash"

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# XDG base directories, see the XDG Base Directory Specification.
xdg_config="${XDG_CONFIG_HOME:-$HOME/.config}"
xdg_data="${XDG_DATA_HOME:-$HOME/.local/share}"

nvim_tree="$repo/dot-config/nvim"
nvim_home="$xdg_config/nvim"
nvim_data="$xdg_data/nvim"
vim_home="$HOME/.vim"

# tree_files prints the files of a tree relative to its root.
tree_files () {
	(cd "$1" && find . -type f | sed 's|^\./||' | sort)
}

# Check if a path is a symlink into this repository.
is_our_link () {
	local resolved
	if [ ! -L "$1" ]; then
		return 1
	fi
	resolved="$(readlink -f "$1" 2>/dev/null || true)"
	case "$resolved" in
	"$repo"/*)
		return 0
		;;
	*)
		return 1
		;;
	esac
}

# Print a symlink target relative to the destination directory when
# possible, else the absolute source path.
rel_target () {
	local rel
	if rel="$(realpath --relative-to="$1" "$2" 2>/dev/null)"; then
		echo "$rel"
	else
		echo "$2"
	fi
}

# Prepare a destination path: remove a broken link or a link of an older
# install, ask the user before replacing any other existing file.
# Returns 1 to skip this path.
prepare_path () {
	local dst="$1"

	if [ ! -e "$dst" ] && [ ! -L "$dst" ]; then
		return 0
	fi
	if [ -L "$dst" ] && [ ! -e "$dst" ]; then
		# Broken link, remove it.
		rm "$dst"
		return 0
	fi
	if is_our_link "$dst"; then
		# Our own link from an older install layout, replace it.
		rm "$dst"
		return 0
	fi
	if [ ! -t 0 ]; then
		echo "Skip: $(tilde "$dst") already exists."
		return 1
	fi
	if prompt_yes_no "$(tilde "$dst") already exists, replace it?"; then
		backup_file "$dst"
		return 0
	fi
	echo "Skip: keeping existing $(tilde "$dst")."
	return 1
}

# Prepare a destination tree root: the configs are copied now, an older
# install linked the repository, remove the link so that the copies do
# not write through it. Returns 1 to skip this tree.
prepare_tree_root () {
	local root="$1"

	if [ ! -L "$root" ]; then
		return 0
	fi
	if is_our_link "$root" || [ ! -e "$root" ]; then
		echo "Remove old link $(tilde "$root")."
		rm "$root"
		return 0
	fi
	if [ ! -t 0 ]; then
		echo "Skip: $(tilde "$root") is a link."
		return 1
	fi
	if prompt_yes_no "$(tilde "$root") is a link, remove it to install the copies?"; then
		rm "$root"
		return 0
	fi
	echo "Skip: keeping $(tilde "$root")."
	return 1
}

# copy_file copies a file, existing identical content is kept as is.
copy_file () {
	local src="$1" dst="$2"

	if [ -f "$dst" ] && [ ! -L "$dst" ] && cmp -s "$src" "$dst"; then
		# Already installed with the same content.
		return 0
	fi
	if ! prepare_path "$dst"; then
		return 0
	fi
	mkdir -pv "$(dirname "$dst")"
	cp "$src" "$dst"
	echo "Copied $(tilde "$src") to $(tilde "$dst")."
}

# link_file links src to dst, an existing link to src is kept as is.
link_file () {
	local src="$1" dst="$2" resolved

	resolved="$(readlink -f "$src" 2>/dev/null || true)"
	if [ -n "$resolved" ] && \
		[ "$resolved" = "$(readlink -f "$dst" 2>/dev/null || true)" ]; then
		# Already installed, dst resolves to the same path as src e.g.
		# through a link of an enclosing directory.
		return 0
	fi
	if ! prepare_path "$dst"; then
		return 0
	fi
	mkdir -pv "$(dirname "$dst")"
	ln -s "$(rel_target "$(dirname "$dst")" "$src")" "$dst"
	echo "Linked $(tilde "$src") to $(tilde "$dst")."
}

# remove_copy removes a copied file when it was not modified after the
# installation.
remove_copy () {
	local src="$1" dst="$2"

	if [ ! -e "$dst" ] && [ ! -L "$dst" ]; then
		return 0
	fi
	if [ -L "$dst" ]; then
		# Link of an older install layout.
		echo "Removed $(tilde "$dst")."
		rm "$dst"
		return 0
	fi
	if [ -f "$dst" ] && cmp -s "$src" "$dst"; then
		echo "Removed $(tilde "$dst")."
		rm "$dst"
		return 0
	fi
	echo "Skip: keeping modified $(tilde "$dst")."
}

# remove_link removes a link of this suite.
remove_link () {
	if [ -L "$1" ]; then
		echo "Removed $(tilde "$1")."
		rm "$1"
	fi
}

# install_copies copies the config tree to a destination directory.
install_copies () {
	local dst_dir="$1" src

	if ! prepare_tree_root "$dst_dir"; then
		return 0
	fi
	while IFS= read -r src; do
		copy_file "$nvim_tree/$src" "$dst_dir/$src"
	done < <(tree_files "$nvim_tree")
}

# uninstall_copies removes the copied config tree of a destination
# directory, modified files are kept.
uninstall_copies () {
	local dst_dir="$1" src

	while IFS= read -r src; do
		remove_copy "$nvim_tree/$src" "$dst_dir/$src"
	done < <(tree_files "$nvim_tree")
}

install_vimrex () {
	local editor="$1" src

	# An older install linked the repository as the nvim config directory,
	# remove the link so that the copied configs of the selected editor
	# are used instead.
	if ! prepare_tree_root "$nvim_home"; then
		# Keep the foreign link, do not install into it.
		if [ "$editor" = "nvim" ] || [ "$editor" = "both" ]; then
			return 0
		fi
	fi

	case "$editor" in
	vim)
		install_copies "$vim_home"
		copy_file "$nvim_tree/init.vim" "$HOME/.vimrc"
		;;
	nvim)
		install_copies "$nvim_home"
		;;
	both)
		install_copies "$nvim_home"

		# Link the vim configs to the nvim configs so that both
		# editors share the same files.
		mkdir -pv "$vim_home/autoload"
		link_file "$nvim_home/init.vim" "$HOME/.vimrc"
		for src in "$nvim_home"/*; do
			if [ ! -e "$src" ]; then
				continue
			fi
			if [ "${src##*/}" = "autoload" ]; then
				# Its contents are linked below, linking the
				# directory itself would make the vim autoload
				# paths resolve into the nvim configs.
				continue
			fi
			link_file "$src" "$vim_home/${src##*/}"
		done
		for src in "$nvim_home"/autoload/*; do
			if [ ! -e "$src" ]; then
				continue
			fi
			link_file "$src" "$vim_home/autoload/${src##*/}"
		done
		;;
	esac

	# vim-plug is shared from the nvim data directory.
	if [ "$editor" = "vim" ] || [ "$editor" = "both" ]; then
		mkdir -pv "$vim_home/autoload" "$nvim_data/site/autoload" \
			"$nvim_data/plugged"
		link_file "$nvim_data/site/autoload/plug.vim" \
			"$vim_home/autoload/plug.vim"
		link_file "$nvim_data/plugged" "$vim_home/plugged"
	fi
}

uninstall_vimrex () {
	local editor="$1" src

	case "$editor" in
	vim)
		uninstall_copies "$vim_home"
		remove_copy "$nvim_tree/init.vim" "$HOME/.vimrc"
		remove_link "$vim_home/autoload/plug.vim"
		remove_link "$vim_home/plugged"
		rmdir "$vim_home/autoload" "$vim_home" 2> /dev/null || true
		;;
	nvim)
		uninstall_copies "$nvim_home"
		rmdir "$nvim_home" 2> /dev/null || true
		;;
	both)
		remove_link "$HOME/.vimrc"
		for src in "$nvim_home"/*; do
			if [ ! -e "$src" ] && [ ! -L "$src" ]; then
				continue
			fi
			remove_link "$vim_home/${src##*/}"
		done
		for src in "$nvim_home"/autoload/*; do
			if [ ! -e "$src" ] && [ ! -L "$src" ]; then
				continue
			fi
			remove_link "$vim_home/autoload/${src##*/}"
		done
		remove_link "$vim_home/autoload/plug.vim"
		remove_link "$vim_home/plugged"
		rmdir "$vim_home/autoload" "$vim_home" 2> /dev/null || true
		uninstall_copies "$nvim_home"
		rmdir "$nvim_home" 2> /dev/null || true
		;;
	esac
}

usage () {
	echo "Usage: vimrex.bash install|uninstall [vim|nvim|both]" >&2
}

main () {
	local cmd="${1:-}" editor="${2:-}"

	if [ -z "$editor" ]; then
		# Unattended default.
		editor=vim
	else
		case "$editor" in
		vim | nvim | both)
			;;
		*)
			usage
			exit "$EXIT_ERROR"
			;;
		esac
	fi

	case "$cmd" in
	install)
		install_vimrex "$editor"
		;;
	uninstall)
		uninstall_vimrex "$editor"
		;;
	*)
		usage
		exit "$EXIT_ERROR"
		;;
	esac
}

main "$@"
