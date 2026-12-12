#!/usr/bin/env bash
# shellcheck disable=SC2088  # the descriptions match the tilde shortening
# of the output messages on purpose

# Tests of the config generator scripts in scripts/.

# shellcheck disable=SC1090,SC1091,SC2154  # lib.bash defines repo and helpers
source "$(dirname "${BASH_SOURCE[0]}")/lib.bash"

line_no () {
	grep -n "$2" "$1" | head -n 1 | cut -d: -f1
}

test_shrex_generates_bashrc () {
	export BASHRC_PATH="$TEST_ROOT/bashrc"
	t_run bash "$repo/scripts/shrex.bash" install bash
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
	t_run bash "$repo/scripts/shrex.bash" install zsh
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
	t_run bash "$repo/scripts/shrex.bash" install
	assert_rc 0 "install without a shell argument exits 0"
	assert_file "$ZSHRC_PATH" "generates the rc of the login shell zsh"
	assert_missing "$BASHRC_PATH" "does not generate the other shell rc"
}

test_shrex_rejects_an_unknown_shell () {
	export BASHRC_PATH="$TEST_ROOT/bashrc"
	t_run bash "$repo/scripts/shrex.bash" install fish
	assert_rc 1 "install fish exits 1"
	assert_out "Usage: shrex.bash install|uninstall" "prints the usage"
	assert_missing "$BASHRC_PATH" "does not generate a file"
}

test_shrex_skips_an_existing_config () {
	export BASHRC_PATH="$TEST_ROOT/bashrc"
	t_run bash "$repo/scripts/shrex.bash" install bash
	assert_rc 0 "first install exits 0"
	t_run bash "$repo/scripts/shrex.bash" install bash
	assert_rc 2 "second install skips with exit code 2"
	assert_out "Skip: .*bashrc already exists" \
		"reports the skipped existing file"
}

test_shrex_uninstall () {
	export BASHRC_PATH="$TEST_ROOT/bashrc"
	t_run bash "$repo/scripts/shrex.bash" install bash
	t_run bash "$repo/scripts/shrex.bash" uninstall bash
	assert_rc 0 "uninstall of an unmodified config exits 0"
	assert_missing "$BASHRC_PATH" "removes the unmodified config"

	t_run bash "$repo/scripts/shrex.bash" install bash
	echo "# local tweak" >> "$BASHRC_PATH"
	t_run bash "$repo/scripts/shrex.bash" uninstall bash
	assert_rc 2 "uninstall of a modified config skips with exit code 2"
	assert_out "Skip: keeping modified" "reports the kept file"
	assert_grep "$BASHRC_PATH" '# local tweak' "keeps the modified config"
}

test_quiltrc_is_conditional_on_quilt () {
	export QUILTRC_PATH="$TEST_ROOT/quiltrc"
	t_run bash "$repo/scripts/quiltrc.bash" install
	assert_rc 2 "install without quilt skips with exit code 2"
	assert_out "quilt is not installed" "reports the missing tool"
	assert_missing "$QUILTRC_PATH" "does not generate a config"

	stub_tool quilt
	t_run bash "$repo/scripts/quiltrc.bash" install
	assert_rc 0 "install with quilt exits 0"
	assert_file "$QUILTRC_PATH" "generates the config"
	assert_grep "$QUILTRC_PATH" 'QUILT_DIFF_ARGS' "config has the quilt settings"
}

test_gitconfig_conditional_tools () {
	export GIT_CONFIG_GLOBAL="$TEST_ROOT/gitconfig"
	t_run bash "$repo/scripts/gitconfig.bash" install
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
	t_run bash "$repo/scripts/gitconfig.bash" install
	assert_rc 0 "install with tools exits 0"
	assert_eq "$(git config --file "$GIT_CONFIG_GLOBAL" core.pager)" delta \
		"sets the delta pager when installed"
	assert_eq "$(git config --file "$GIT_CONFIG_GLOBAL" filter.lfs.required)" \
		true "sets the git-lfs filters when installed"
}

test_gitconfig_skips_an_existing_config () {
	export GIT_CONFIG_GLOBAL="$TEST_ROOT/gitconfig"
	echo "[core]" > "$GIT_CONFIG_GLOBAL"
	t_run bash "$repo/scripts/gitconfig.bash" install
	assert_rc 2 "unattended install of an existing config skips"
	assert_out "Skip: .*gitconfig already exists" "reports the skip"
	assert_grep "$GIT_CONFIG_GLOBAL" '^\[core\]$' "keeps the existing config"
}

test_gitconfig_uninstall () {
	export GIT_CONFIG_GLOBAL="$TEST_ROOT/gitconfig"
	t_run bash "$repo/scripts/gitconfig.bash" install
	t_run bash "$repo/scripts/gitconfig.bash" uninstall
	assert_rc 0 "uninstall of an unmodified config exits 0"
	assert_missing "$GIT_CONFIG_GLOBAL" "removes the unmodified config"

	t_run bash "$repo/scripts/gitconfig.bash" install
	git config --file "$GIT_CONFIG_GLOBAL" custom.tweak yes
	t_run bash "$repo/scripts/gitconfig.bash" uninstall
	assert_rc 2 "uninstall of a modified config skips with exit code 2"
	assert_grep "$GIT_CONFIG_GLOBAL" 'tweak = yes' "keeps the modified config"
}

test_vimrex_defaults_to_vim () {
	t_run bash "$repo/scripts/vimrex.bash" install
	assert_rc 0 "install without an editor argument exits 0"
	assert_file "$HOME/.vimrc" "copies init.vim as ~/.vimrc"
	assert_file "$HOME/.vim/init.vim" "copies the configs to ~/.vim"
	assert_missing "$HOME/.config/nvim" "does not install the nvim configs"
}

test_vimrex_install_nvim () {
	t_run bash "$repo/scripts/vimrex.bash" install nvim
	assert_rc 0 "install nvim exits 0"
	assert_file "$HOME/.config/nvim/init.vim" \
		"copies the configs to ~/.config/nvim"
	assert_missing "$HOME/.vimrc" "does not install a vimrc"
}

test_vimrex_install_both () {
	t_run bash "$repo/scripts/vimrex.bash" install both
	assert_rc 0 "install both exits 0"
	assert_file "$HOME/.config/nvim/init.vim" \
		"copies the configs to ~/.config/nvim"
	assert_link "$HOME/.vimrc" "links ~/.vimrc to the nvim init.vim"
	assert_link "$HOME/.vim/colors.vim" \
		"links the vim configs to the nvim configs"
}

test_vimrex_uninstall_keeps_modified () {
	t_run bash "$repo/scripts/vimrex.bash" install
	echo '" local tweak' >> "$HOME/.vim/colors.vim"
	t_run bash "$repo/scripts/vimrex.bash" uninstall
	assert_rc 0 "uninstall exits 0"
	assert_grep "$HOME/.vim/colors.vim" 'local tweak' \
		"keeps the modified copied config"
	assert_missing "$HOME/.vim/init.vim" "removes the unmodified configs"
	assert_missing "$HOME/.vimrc" "removes the vimrc"
}

test_vimrex_both_keeps_the_vim_autoload_dir () {
	# The autoload directory must stay a real directory, linking it to
	# the nvim autoload would make the vim autoload paths resolve into
	# the nvim configs and the links of the contents become circular.
	mkdir -p "$HOME/.vim/autoload"
	t_run bash "$repo/scripts/vimrex.bash" install both
	assert_rc 0 "install both exits 0"
	if [ -L "$HOME/.vim/autoload" ]; then
		t_fail "~/.vim/autoload stays a real directory"
	else
		t_ok "~/.vim/autoload stays a real directory"
	fi
	assert_link "$HOME/.vim/autoload/statusline" \
		"the autoload contents are linked to the nvim configs"
	assert_file "$HOME/.vim/autoload/statusline/statusline.vim" \
		"the autoload contents resolve through the link"
}

test_source_plugins_is_quiet_in_zsh () {
	if ! command -v zsh > /dev/null 2>&1; then
		t_ok "zsh is not installed, nothing to test"
		return 0
	fi
	mkdir -p "$HOME/.config"
	ln -s "$repo/dot-config/shrex" "$HOME/.config/shrex"
	local out
	out="$(zsh -c "source '$repo/dot-config/shrex/common/functions.sh'; \
source_plugins sh" 2>&1)"
	if [ -z "$out" ]; then
		t_ok "source_plugins prints nothing in zsh"
	else
		t_fail "source_plugins prints nothing in zsh ($out)"
	fi
}

test_vimrex_replaces_old_config_link () {
	mkdir -p "$HOME/.config"
	ln -s "$repo/dot-config/nvim" "$HOME/.config/nvim"
	t_run bash "$repo/scripts/vimrex.bash" install nvim
	assert_rc 0 "install exits 0"
	assert_out "Remove old link" "reports the old link removal"
	assert_file "$HOME/.config/nvim/init.vim" \
		"copies the configs instead of writing through the link"
}

test_vimrex_rejects_an_unknown_editor () {
	t_run bash "$repo/scripts/vimrex.bash" install emacs
	assert_rc 1 "install emacs exits 1"
	assert_out "Usage: vimrex.bash install|uninstall" "prints the usage"
}

run_tests
