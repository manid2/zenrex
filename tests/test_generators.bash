#!/usr/bin/env bash
# shellcheck disable=SC2088  # the descriptions match the tilde shortening
# of the output messages on purpose

# Tests of the config generator scripts in scripts/config/. Every
# generator has one test function that walks through its whole command
# contract: install, list, regen, diff, apply and uninstall.

# shellcheck disable=SC1090,SC1091,SC2154  # lib.bash defines repo and helpers
source "$(dirname "${BASH_SOURCE[0]}")/lib.bash"

line_no () {
	grep -n "$2" "$1" | head -n 1 | cut -d: -f1
}

test_shrex () {
	export BASHRC_PATH="$TEST_ROOT/bashrc"
	export ZSHRC_PATH="$TEST_ROOT/zshrc"

	# The rc files are generated per shell with their parts in order.
	t_run bash "$repo/scripts/config/shrex.bash" install bash
	assert_rc 0 "install bash exits 0"
	assert_grep "$BASHRC_PATH" '^#!/bin/bash' "bashrc has the bash shebang"
	assert_grep "$BASHRC_PATH" 'source ~/.config/bashrex/options/options.bash' \
		"bashrc loads the bashrex parts"
	assert_lt "$(line_no "$BASHRC_PATH" 'plugins/plugins.bash')" \
		"$(line_no "$BASHRC_PATH" 'prompt/prompt.bash')" \
		"bashrc loads the plugins before the prompt"
	t_run bash "$repo/scripts/config/shrex.bash" install zsh
	assert_rc 0 "install zsh exits 0"
	assert_grep "$ZSHRC_PATH" '^#!/bin/zsh' "zshrc has the zsh shebang"
	assert_lt "$(line_no "$ZSHRC_PATH" 'prompt/prompt.zsh')" \
		"$(line_no "$ZSHRC_PATH" 'plugins/plugins.zsh')" \
		"zshrc loads the prompt before the plugins"

	# list prints the rc path, regen regenerates it into a mirror and
	# rejects a missing mirror argument.
	t_run bash "$repo/scripts/config/shrex.bash" list zsh
	assert_out "$ZSHRC_PATH" "lists the rc path"
	t_run bash "$repo/scripts/config/shrex.bash" regen "$TEST_ROOT/mirror" bash
	assert_rc 0 "regen bash exits 0"
	assert_same "$TEST_ROOT/mirror$BASHRC_PATH" "$BASHRC_PATH" \
		"the mirror matches the installed rc"
	t_run bash "$repo/scripts/config/shrex.bash" regen
	assert_rc 1 "regen without a mirror exits 1"

	# Without a shell argument the rc of the login shell is used, an
	# unknown shell is rejected.
	rm "$BASHRC_PATH" "$ZSHRC_PATH"
	t_run bash "$repo/scripts/config/shrex.bash" install
	assert_rc 0 "install without a shell argument exits 0"
	assert_file "$ZSHRC_PATH" "generates the rc of the login shell zsh"
	assert_missing "$BASHRC_PATH" "does not generate the other shell rc"
	t_run bash "$repo/scripts/config/shrex.bash" install fish
	assert_rc 1 "install fish exits 1"
	assert_out "Usage: shrex.bash install|uninstall" "prints the usage"

	# An existing config is skipped by the install, an unmodified one
	# is removed by the uninstall while a modified one is kept.
	t_run bash "$repo/scripts/config/shrex.bash" install bash
	t_run bash "$repo/scripts/config/shrex.bash" install bash
	assert_rc 2 "second install skips with exit code 2"
	t_run bash "$repo/scripts/config/shrex.bash" uninstall bash
	assert_rc 0 "uninstall of an unmodified config exits 0"
	assert_missing "$BASHRC_PATH" "removes the unmodified config"
	t_run bash "$repo/scripts/config/shrex.bash" install bash
	echo "# local tweak" >> "$BASHRC_PATH"
	t_run bash "$repo/scripts/config/shrex.bash" uninstall bash
	assert_rc 2 "uninstall of a modified config skips with exit code 2"
	assert_grep "$BASHRC_PATH" '# local tweak' "keeps the modified config"
}

test_gitconfig () {
	export GIT_CONFIG_GLOBAL="$TEST_ROOT/gitconfig"

	# The config is generated with the settings of the installed tools.
	printf 'Test User\ntest@example.com\n' | \
		bash "$repo/scripts/config/gitconfig.bash" install > /dev/null
	assert_eq "$(git config --file "$GIT_CONFIG_GLOBAL" core.editor)" vim \
		"sets the core editor"
	if git config --file "$GIT_CONFIG_GLOBAL" core.pager > /dev/null; then
		t_fail "does not set the delta pager without delta"
	else
		t_ok "does not set the delta pager without delta"
	fi
	stub_tool delta
	stub_tool git-lfs
	rm -f "$GIT_CONFIG_GLOBAL"
	t_run bash "$repo/scripts/config/gitconfig.bash" install
	assert_eq "$(git config --file "$GIT_CONFIG_GLOBAL" core.pager)" delta \
		"sets the delta pager when installed"
	assert_eq "$(git config --file "$GIT_CONFIG_GLOBAL" filter.lfs.required)" \
		true "sets the git-lfs filters when installed"

	# An existing config is skipped by an unattended install.
	echo "[core]" > "$GIT_CONFIG_GLOBAL"
	t_run bash "$repo/scripts/config/gitconfig.bash" install
	assert_rc 2 "unattended install of an existing config skips"
	assert_grep "$GIT_CONFIG_GLOBAL" '^\[core\]$' "keeps the existing config"

	# list prints the config path, regen writes a fresh regeneration
	# into a mirror with the identity of the existing config and diff
	# shows the changes against it.
	rm -f "$GIT_CONFIG_GLOBAL"
	printf 'Test User\ntest@example.com\n' | \
		bash "$repo/scripts/config/gitconfig.bash" install > /dev/null
	t_run bash "$repo/scripts/config/gitconfig.bash" list
	assert_out "$GIT_CONFIG_GLOBAL" "lists the config path"
	t_run bash "$repo/scripts/config/gitconfig.bash" regen "$TEST_ROOT/mirror"
	assert_rc 0 "regen exits 0"
	assert_same "$TEST_ROOT/mirror$GIT_CONFIG_GLOBAL" "$GIT_CONFIG_GLOBAL" \
		"the mirror matches the installed config with its identity"
	t_run bash "$repo/scripts/config/gitconfig.bash" diff
	assert_rc 0 "diff exits 0 when in sync"
	git config --global core.editor nvim
	t_run bash "$repo/scripts/config/gitconfig.bash" diff
	assert_rc 1 "diff exits 1 on differences"
	assert_out "diff generated $GIT_CONFIG_GLOBAL" "prints the diff header"

	# The uninstall keeps a modified config and removes an unmodified
	# one, the regen fails without the config to take the identity
	# from.
	t_run bash "$repo/scripts/config/gitconfig.bash" uninstall
	assert_rc 2 "uninstall of a modified config skips with exit code 2"
	rm -f "$GIT_CONFIG_GLOBAL"
	printf 'Test User\ntest@example.com\n' | \
		bash "$repo/scripts/config/gitconfig.bash" install > /dev/null
	t_run bash "$repo/scripts/config/gitconfig.bash" uninstall
	assert_rc 0 "uninstall of an unmodified config exits 0"
	assert_missing "$GIT_CONFIG_GLOBAL" "removes the unmodified config"
	t_run bash "$repo/scripts/config/gitconfig.bash" regen "$TEST_ROOT/mirror2"
	assert_rc 1 "regen without the config exits 1"
}

test_vimrex () {
	# The nvim editor suite is copied to ~/.config/nvim only.
	t_run bash "$repo/scripts/config/vimrex.bash" install nvim
	assert_rc 0 "install nvim exits 0"
	assert_file "$HOME/.config/nvim/init.vim" \
		"copies the configs to ~/.config/nvim"
	assert_missing "$HOME/.vimrc" "does not install a vimrc"

	# Both editors get their own copy, no file is symlinked, and the
	# vim-plug manager is copied from the nvim data directory.
	mkdir -p "$XDG_DATA_HOME/nvim/site/autoload"
	echo "plug" > "$XDG_DATA_HOME/nvim/site/autoload/plug.vim"
	t_run bash "$repo/scripts/config/vimrex.bash" install both
	assert_rc 0 "install both exits 0"
	assert_file "$HOME/.vimrc" "copies init.vim as ~/.vimrc"
	assert_file "$HOME/.vim/autoload/statusline/statusline.vim" \
		"copies the autoload contents to the vim configs"
	assert_file "$HOME/.vim/autoload/plug.vim" \
		"copies the vim-plug manager to the vim autoload dir"
	assert_same "$HOME/.vim/colors.vim" "$repo/configs/nvim/colors.vim" \
		"the vim copy matches the nvim configs"

	# list prints the suite files with their repo source and regen
	# regenerates them into a mirror.
	t_run bash "$repo/scripts/config/vimrex.bash" list both
	assert_out "$(printf '%s\t%s' "$HOME/.vimrc" "configs/nvim/init.vim")" \
		"lists the vimrc with its source"
	t_run bash "$repo/scripts/config/vimrex.bash" regen "$TEST_ROOT/mirror" both
	assert_rc 0 "regen both exits 0"
	local f diffs=""
	for f in "$HOME/.vimrc" "$HOME/.vim/colors.vim" \
		"$HOME/.config/nvim/init.vim"; do
		cmp -s "$TEST_ROOT/mirror$f" "$f" || diffs+="$f "
	done
	assert_eq "$diffs" "" "the mirror matches the installed suite"

	# The uninstall keeps modified suite files and removes the
	# unmodified ones, an unknown editor is rejected.
	echo '" local tweak' >> "$HOME/.vim/colors.vim"
	t_run bash "$repo/scripts/config/vimrex.bash" uninstall both
	assert_rc 0 "uninstall exits 0"
	assert_grep "$HOME/.vim/colors.vim" 'local tweak' \
		"keeps the modified copied config"
	assert_missing "$HOME/.vim/init.vim" "removes the unmodified configs"
	assert_missing "$HOME/.vimrc" "removes the vimrc"
	t_run bash "$repo/scripts/config/vimrex.bash" install emacs
	assert_rc 1 "install emacs exits 1"
	assert_out "Usage: vimrex.bash install|uninstall" "prints the usage"
}

run_tests
