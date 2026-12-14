#!/usr/bin/env bash

# Install the vimrex editor suite for vim, nvim or both editors. The hand
# written configs keep the nvim directory structure in configs/nvim:
# - vim: copied to ~/.vim with init.vim copied as ~/.vimrc
# - nvim: copied to ~/.config/nvim
# - both: copied to both directories, no file is symlinked so that each
#   editor keeps its own copy and its own plugin directory
#
# Directory links of an older install that shared the vim and nvim trees,
# e.g. ~/.vim/after -> ~/.config/nvim/after, are replaced by the copies.
#
# The uninstall command removes the files of the suite that were not
# modified after installation, modified files are kept.
#
# Usage: vimrex.bash install|uninstall [vim|nvim|both]

# Stop on first error.
set -e

# shellcheck disable=SC1090,SC1091
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.bash"

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

# XDG base directories, see the XDG Base Directory Specification.
xdg_config="${XDG_CONFIG_HOME:-$HOME/.config}"
xdg_data="${XDG_DATA_HOME:-$HOME/.local/share}"

nvim_tree="$repo/configs/nvim"
nvim_home="$xdg_config/nvim"
nvim_data="$xdg_data/nvim"
vim_home="$HOME/.vim"

# tree_files prints the files of a tree relative to its root.
tree_files () {
	(cd "$1" && find . -type f | sed 's|^\./||' | sort)
}

# tree_dirs prints the directories of a tree relative to its root,
# excluding the root itself.
tree_dirs () {
	(cd "$1" && find . -type d ! -path . | sed 's|^\./||' | sort)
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

# Prepare a destination directory inside a copied tree: an older install
# linked the directories of the vim tree into the nvim config tree, e.g.
# ~/.vim/after -> ~/.config/nvim/after. Remove such links so that the
# copies do not write through them. Returns 1 to skip this tree.
# Usage: prepare_dir <dst>
prepare_dir () {
	local dst="$1" resolved nvim_real

	if [ ! -L "$dst" ]; then
		return 0
	fi
	if [ ! -e "$dst" ]; then
		# Broken link, remove it.
		rm "$dst"
		return 0
	fi
	# Canonicalize both paths, e.g. macOS resolves /var to /private/var
	# so the link target and the nvim config dir have to be compared
	# canonicalized to match.
	resolved="$(readlink -f "$dst" 2> /dev/null || true)"
	nvim_real="$(readlink -f "$nvim_home" 2> /dev/null || echo "$nvim_home")"
	case "$resolved" in
	"$nvim_home"/* | "$nvim_real"/*)
		# Link of an older install that shared the nvim config tree.
		echo "Remove old link $(tilde "$dst")."
		rm "$dst"
		return 0
		;;
	esac
	if [ ! -t 0 ]; then
		echo "Skip: $(tilde "$dst") is a link."
		return 1
	fi
	if prompt_yes_no \
		"$(tilde "$dst") is a link, remove it to install the copies?"; then
		rm "$dst"
		return 0
	fi
	echo "Skip: keeping $(tilde "$dst")."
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

# install_copies copies the config tree to a destination directory.
install_copies () {
	local dst_dir="$1" src dir

	if ! prepare_tree_root "$dst_dir"; then
		return 0
	fi

	# Replace the directory links of an older install with real
	# directories so that the copies do not write through them.
	while IFS= read -r dir; do
		if ! prepare_dir "$dst_dir/$dir"; then
			return 0
		fi
	done < <(tree_dirs "$nvim_tree")

	while IFS= read -r src; do
		copy_file "$nvim_tree/$src" "$dst_dir/$src"
	done < <(tree_files "$nvim_tree")
}

# remove_empty_dirs removes the empty parent directories of a removed
# copy, up to but not including the tree root and the home directory.
# Usage: remove_empty_dirs <dir> <tree root>
remove_empty_dirs () {
	local dir="$1" root="$2"
	while [ "$dir" != "$root" ] && [ "$dir" != "$HOME" ] && \
		[ -d "$dir" ]; do
		rmdir "$dir" 2> /dev/null || return 0
		dir="$(dirname "$dir")"
	done
}

# uninstall_copies removes the copied config tree of a destination
# directory, modified files are kept.
uninstall_copies () {
	local dst_dir="$1" src dir

	# Remove the directory links of an older install before the files so
	# that the file removal does not remove through them.
	while IFS= read -r dir; do
		if [ -L "$dst_dir/$dir" ]; then
			echo "Removed $(tilde "$dst_dir/$dir")."
			rm "$dst_dir/$dir"
		fi
	done < <(tree_dirs "$nvim_tree")

	while IFS= read -r src; do
		remove_copy "$nvim_tree/$src" "$dst_dir/$src"
		remove_empty_dirs "$(dirname "$dst_dir/$src")" "$dst_dir"
	done < <(tree_files "$nvim_tree")
}

# install_plug copies the vim-plug manager from the nvim data directory
# into the vim autoload directory and removes the plugin directory link
# of an older install that shared the nvim plugins.
install_plug () {
	mkdir -pv "$vim_home/autoload"
	if [ -L "$vim_home/plugged" ]; then
		echo "Remove old link $(tilde "$vim_home/plugged")."
		rm "$vim_home/plugged"
	fi
	if [ -f "$nvim_data/site/autoload/plug.vim" ]; then
		copy_file "$nvim_data/site/autoload/plug.vim" \
			"$vim_home/autoload/plug.vim"
	fi
}

# uninstall_plug removes the copied vim-plug manager and the links of
# older installs.
uninstall_plug () {
	if [ -L "$vim_home/plugged" ]; then
		echo "Removed $(tilde "$vim_home/plugged")."
		rm "$vim_home/plugged"
	fi
	if [ -L "$vim_home/autoload/plug.vim" ] || \
		[ -f "$vim_home/autoload/plug.vim" ]; then
		echo "Removed $(tilde "$vim_home/autoload/plug.vim")."
		rm "$vim_home/autoload/plug.vim"
	fi
}

install_vimrex () {
	local editor="$1"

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
		install_plug
		;;
	nvim)
		install_copies "$nvim_home"
		;;
	both)
		install_copies "$nvim_home"
		install_copies "$vim_home"
		copy_file "$nvim_tree/init.vim" "$HOME/.vimrc"
		install_plug
		;;
	esac
}

uninstall_vimrex () {
	local editor="$1"

	case "$editor" in
	vim)
		uninstall_copies "$vim_home"
		remove_copy "$nvim_tree/init.vim" "$HOME/.vimrc"
		uninstall_plug
		rmdir "$vim_home" 2> /dev/null || true
		;;
	nvim)
		uninstall_copies "$nvim_home"
		rmdir "$nvim_home" 2> /dev/null || true
		;;
	both)
		uninstall_copies "$vim_home"
		remove_copy "$nvim_tree/init.vim" "$HOME/.vimrc"
		uninstall_plug
		rmdir "$vim_home" 2> /dev/null || true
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
