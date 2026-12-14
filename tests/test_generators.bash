#!/usr/bin/env bash
# shellcheck disable=SC2088  # the descriptions match the tilde shortening
# of the output messages on purpose

# Tests of the config generator scripts in scripts/config/.

# shellcheck disable=SC1090,SC1091,SC2154  # lib.bash defines repo and helpers
source "$(dirname "${BASH_SOURCE[0]}")/lib.bash"

line_no () {
	grep -n "$2" "$1" | head -n 1 | cut -d: -f1
}

test_shrex_generates_bashrc () {
	export BASHRC_PATH="$TEST_ROOT/bashrc"
	t_run bash "$repo/scripts/config/shrex.bash" install bash
	assert_rc 0 "install bash exits 0"
	assert_file "$BASHRC_PATH" "bashrc is a generated real file"
	assert_grep "$BASHRC_PATH" '^#!/bin/bash' "bashrc has the bash shebang"
	assert_grep "$BASHRC_PATH" 'HISTCONTROL=ignoreboth' \
		"bashrc has the bash history settings"
	assert_grep "$BASHRC_PATH" 'source ~/.config/bashrex/plugins/plugins.bash' \
		"bashrc loads the bashrex plugins"
	assert_grep "$BASHRC_PATH" 'source ~/.config/bashrex/prompt/prompt.bash' \
		"bashrc loads the bashrex prompt"
	assert_lt "$(line_no "$BASHRC_PATH" 'plugins/plugins.bash')" \
		"$(line_no "$BASHRC_PATH" 'prompt/prompt.bash')" \
		"bashrc loads the plugins before the prompt"
}

test_shrex_generates_zshrc () {
	export ZSHRC_PATH="$TEST_ROOT/zshrc"
	t_run bash "$repo/scripts/config/shrex.bash" install zsh
	assert_rc 0 "install zsh exits 0"
	assert_file "$ZSHRC_PATH" "zshrc is a generated real file"
	assert_grep "$ZSHRC_PATH" '^#!/bin/zsh' "zshrc has the zsh shebang"
	assert_grep "$ZSHRC_PATH" 'source ~/.config/zshrex/prompt/prompt.zsh' \
		"zshrc loads the zshrex prompt"
	assert_grep "$ZSHRC_PATH" 'source ~/.config/zshrex/plugins/plugins.zsh' \
		"zshrc loads the zshrex plugins"
	assert_lt "$(line_no "$ZSHRC_PATH" 'prompt/prompt.zsh')" \
		"$(line_no "$ZSHRC_PATH" 'plugins/plugins.zsh')" \
		"zshrc loads the prompt before the plugins"
}

test_shrex_defaults_to_the_login_shell () {
	export BASHRC_PATH="$TEST_ROOT/bashrc"
	export ZSHRC_PATH="$TEST_ROOT/zshrc"
	t_run bash "$repo/scripts/config/shrex.bash" install
	assert_rc 0 "install without a shell argument exits 0"
	assert_file "$ZSHRC_PATH" "generates the rc of the login shell zsh"
	assert_missing "$BASHRC_PATH" "does not generate the other shell rc"
}

test_shrex_rejects_an_unknown_shell () {
	export BASHRC_PATH="$TEST_ROOT/bashrc"
	t_run bash "$repo/scripts/config/shrex.bash" install fish
	assert_rc 1 "install fish exits 1"
	assert_out "Usage: shrex.bash install|uninstall" "prints the usage"
	assert_missing "$BASHRC_PATH" "does not generate a file"
}

test_shrex_skips_an_existing_config () {
	export BASHRC_PATH="$TEST_ROOT/bashrc"
	t_run bash "$repo/scripts/config/shrex.bash" install bash
	assert_rc 0 "first install exits 0"
	t_run bash "$repo/scripts/config/shrex.bash" install bash
	assert_rc 2 "second install skips with exit code 2"
	assert_out "Skip: .*bashrc already exists" \
		"reports the skipped existing file"
}

test_shrex_uninstall () {
	export BASHRC_PATH="$TEST_ROOT/bashrc"
	t_run bash "$repo/scripts/config/shrex.bash" install bash
	t_run bash "$repo/scripts/config/shrex.bash" uninstall bash
	assert_rc 0 "uninstall of an unmodified config exits 0"
	assert_missing "$BASHRC_PATH" "removes the unmodified config"

	t_run bash "$repo/scripts/config/shrex.bash" install bash
	echo "# local tweak" >> "$BASHRC_PATH"
	t_run bash "$repo/scripts/config/shrex.bash" uninstall bash
	assert_rc 2 "uninstall of a modified config skips with exit code 2"
	assert_out "Skip: keeping modified" "reports the kept file"
	assert_grep "$BASHRC_PATH" '# local tweak' "keeps the modified config"
}

test_gitconfig_conditional_tools () {
	export GIT_CONFIG_GLOBAL="$TEST_ROOT/gitconfig"
	t_run bash "$repo/scripts/config/gitconfig.bash" install
	assert_rc 0 "install without tools exits 0"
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
	assert_rc 0 "install with tools exits 0"
	assert_eq "$(git config --file "$GIT_CONFIG_GLOBAL" core.pager)" delta \
		"sets the delta pager when installed"
	assert_eq "$(git config --file "$GIT_CONFIG_GLOBAL" filter.lfs.required)" \
		true "sets the git-lfs filters when installed"
}

test_gitconfig_skips_an_existing_config () {
	export GIT_CONFIG_GLOBAL="$TEST_ROOT/gitconfig"
	echo "[core]" > "$GIT_CONFIG_GLOBAL"
	t_run bash "$repo/scripts/config/gitconfig.bash" install
	assert_rc 2 "unattended install of an existing config skips"
	assert_out "Skip: .*gitconfig already exists" "reports the skip"
	assert_grep "$GIT_CONFIG_GLOBAL" '^\[core\]$' "keeps the existing config"
}

test_gitconfig_uninstall () {
	export GIT_CONFIG_GLOBAL="$TEST_ROOT/gitconfig"
	t_run bash "$repo/scripts/config/gitconfig.bash" install
	t_run bash "$repo/scripts/config/gitconfig.bash" uninstall
	assert_rc 0 "uninstall of an unmodified config exits 0"
	assert_missing "$GIT_CONFIG_GLOBAL" "removes the unmodified config"

	t_run bash "$repo/scripts/config/gitconfig.bash" install
	git config --file "$GIT_CONFIG_GLOBAL" custom.tweak yes
	t_run bash "$repo/scripts/config/gitconfig.bash" uninstall
	assert_rc 2 "uninstall of a modified config skips with exit code 2"
	assert_grep "$GIT_CONFIG_GLOBAL" 'tweak = yes' "keeps the modified config"
}

test_vimrex_defaults_to_vim () {
	t_run bash "$repo/scripts/config/vimrex.bash" install
	assert_rc 0 "install without an editor argument exits 0"
	assert_file "$HOME/.vimrc" "copies init.vim as ~/.vimrc"
	assert_file "$HOME/.vim/init.vim" "copies the configs to ~/.vim"
	assert_missing "$HOME/.config/nvim" "does not install the nvim configs"
}

test_vimrex_install_nvim () {
	t_run bash "$repo/scripts/config/vimrex.bash" install nvim
	assert_rc 0 "install nvim exits 0"
	assert_file "$HOME/.config/nvim/init.vim" \
		"copies the configs to ~/.config/nvim"
	assert_missing "$HOME/.vimrc" "does not install a vimrc"
}

test_vimrex_install_both () {
	t_run bash "$repo/scripts/config/vimrex.bash" install both
	assert_rc 0 "install both exits 0"
	assert_file "$HOME/.config/nvim/init.vim" \
		"copies the configs to ~/.config/nvim"
	assert_file "$HOME/.vimrc" "copies init.vim as ~/.vimrc"
	assert_file "$HOME/.vim/colors.vim" "copies the configs to ~/.vim"
	if cmp -s "$repo/configs/nvim/colors.vim" "$HOME/.vim/colors.vim"; then
		t_ok "the vim copy matches the nvim configs"
	else
		t_fail "the vim copy matches the nvim configs"
	fi
}

test_vimrex_both_copies_the_vim_autoload_dir () {
	t_run bash "$repo/scripts/config/vimrex.bash" install both
	assert_rc 0 "install both exits 0"
	assert_file "$HOME/.vim/autoload/statusline/statusline.vim" \
		"copies the autoload contents to the vim configs"
	assert_file "$HOME/.config/nvim/autoload/statusline/statusline.vim" \
		"keeps the autoload contents in the nvim configs"
}

test_vimrex_copies_vim_plug () {
	mkdir -p "$XDG_DATA_HOME/nvim/site/autoload"
	echo "plug" > "$XDG_DATA_HOME/nvim/site/autoload/plug.vim"
	t_run bash "$repo/scripts/config/vimrex.bash" install vim
	assert_rc 0 "install vim exits 0"
	assert_file "$HOME/.vim/autoload/plug.vim" \
		"copies the vim-plug manager to the vim autoload dir"
}

test_vimrex_uninstall_keeps_modified () {
	t_run bash "$repo/scripts/config/vimrex.bash" install
	echo '" local tweak' >> "$HOME/.vim/colors.vim"
	t_run bash "$repo/scripts/config/vimrex.bash" uninstall
	assert_rc 0 "uninstall exits 0"
	assert_grep "$HOME/.vim/colors.vim" 'local tweak' \
		"keeps the modified copied config"
	assert_missing "$HOME/.vim/init.vim" "removes the unmodified configs"
	assert_missing "$HOME/.vimrc" "removes the vimrc"
}

test_source_plugins_is_quiet_in_zsh () {
	if ! command -v zsh > /dev/null 2>&1; then
		t_ok "zsh is not installed, nothing to test"
		return 0
	fi
	mkdir -p "$HOME/.config"
	ln -s "$repo/configs/shrex" "$HOME/.config/shrex"
	local out
	out="$(zsh -c "source '$repo/configs/shrex/common/functions.sh'; \
source_plugins sh" 2>&1)"
	if [ -z "$out" ]; then
		t_ok "source_plugins prints nothing in zsh"
	else
		t_fail "source_plugins prints nothing in zsh ($out)"
	fi
}

test_vimrex_replaces_old_config_link () {
	mkdir -p "$HOME/.config"
	ln -s "$repo/configs/nvim" "$HOME/.config/nvim"
	t_run bash "$repo/scripts/config/vimrex.bash" install nvim
	assert_rc 0 "install exits 0"
	assert_out "Remove old link" "reports the old link removal"
	assert_file "$HOME/.config/nvim/init.vim" \
		"copies the configs instead of writing through the link"
}

test_gitconfig_lists_and_diffs () {
	t_run bash "$repo/scripts/config/gitconfig.bash" install
	assert_rc 0 "install exits 0"
	t_run bash "$repo/scripts/config/gitconfig.bash" list
	assert_rc 0 "list exits 0"
	assert_out "$HOME/.gitconfig" "lists the config path"
	t_run bash "$repo/scripts/config/gitconfig.bash" diff
	assert_rc 0 "diff exits 0 when in sync"
	git config --global core.editor nvim
	t_run bash "$repo/scripts/config/gitconfig.bash" diff
	assert_rc 1 "diff exits 1 on differences"
	assert_out "diff generated ~/.gitconfig" "prints the diff header"
	assert_out "editor = nvim" "shows the change"
}

test_shrex_lists_the_rc () {
	t_run bash "$repo/scripts/config/shrex.bash" list zsh
	assert_rc 0 "list exits 0"
	assert_out "$HOME/.zshrc" "lists the rc path"
}

test_vimrex_lists_the_suite () {
	t_run bash "$repo/scripts/config/vimrex.bash" list both
	assert_rc 0 "list exits 0"
	assert_out "$(printf '%s\t%s' "$HOME/.vimrc" "configs/nvim/init.vim")" \
		"lists the vimrc with its source"
	assert_out "$HOME/.config/nvim/init.vim" "lists the nvim tree"
}

test_vimrex_replaces_old_dir_links () {
	mkdir -p "$HOME/.config/nvim/after" "$HOME/.vim"
	# Links of an older install that shared the vim tree with the nvim
	# tree, they do not point into the repository.
	ln -s ../.config/nvim/after "$HOME/.vim/after"
	ln -s ../.config/nvim/lua "$HOME/.vim/lua"
	ln -s ../.config/nvim/plugin "$HOME/.vim/plugin"
	t_run bash "$repo/scripts/config/vimrex.bash" install both
	assert_rc 0 "install both exits 0"
	assert_out "Remove old link ~/.vim/after" \
		"reports the old after link removal"
	assert_out "Remove old link ~/.vim/lua" \
		"reports the old lua link removal"
	assert_out "Remove old link ~/.vim/plugin" \
		"reports the old plugin link removal"
	assert_file "$HOME/.vim/after/ftplugin/c.vim" \
		"copies after files instead of writing through the link"
	assert_file "$HOME/.vim/lua/init.lua" \
		"copies lua files instead of writing through the link"
	assert_file "$HOME/.vim/plugin/cscope.vim" \
		"copies plugin files instead of writing through the link"
}

test_vimrex_rejects_an_unknown_editor () {
	t_run bash "$repo/scripts/config/vimrex.bash" install emacs
	assert_rc 1 "install emacs exits 1"
	assert_out "Usage: vimrex.bash install|uninstall" "prints the usage"
}

run_tests
