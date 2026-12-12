#!/usr/bin/env bash
# shellcheck disable=SC2088  # the descriptions match the tilde shortening
# of the output messages on purpose

# Tests of the zenmoi installer: install, uninstall and their options.

# shellcheck disable=SC1090,SC1091,SC2154  # lib.bash defines repo and helpers
source "$(dirname "${BASH_SOURCE[0]}")/lib.bash"

state_file () {
	echo "$XDG_STATE_HOME/zenmoi/installed"
}

test_usage_without_command () {
	t_run "$repo/zenmoi"
	assert_rc 1 "exits 1 without a command"
	assert_out "Usage: zenmoi install|uninstall" "prints the usage"
}

test_unknown_command () {
	t_run "$repo/zenmoi" frobnicate
	assert_rc 1 "exits 1 on an unknown command"
	assert_out "Usage: zenmoi install|uninstall" "prints the usage"
}

test_unattended_install_zsh_login () {
	t_run "$repo/zenmoi" install
	assert_rc 0 "install exits 0"

	# An unattended install prefers the login shell, here zsh.
	assert_file "$HOME/.zshrc" "~/.zshrc is a generated real file"
	assert_missing "$HOME/.bashrc" "~/.bashrc is not generated"
	assert_grep "$HOME/.zshrc" 'source ~/.config/shrex/common/common.sh' \
		"zshrc loads the shrex common settings"
	assert_grep "$HOME/.zshrc" 'source ~/.config/zshrex/options/options.zsh' \
		"zshrc loads the zshrex parts"

	# Symlinked hand written configs.
	assert_link "$HOME/.coloritrc" "~/.coloritrc is linked"
	assert_link "$HOME/.local/bin/dictls" "~/.local/bin/dictls is linked"
	assert_link "$HOME/.config/shrex" "~/.config/shrex is linked"
	assert_link "$HOME/.config/zshrex" "~/.config/zshrex is linked"

	# The default editor is vim, the configs are copied to ~/.vim.
	assert_missing "$HOME/.config/nvim" "nvim configs are not installed"
	assert_file "$HOME/.vimrc" "~/.vimrc is a copied file"
	assert_file "$HOME/.vim/init.vim" "~/.vim/init.vim is a copied file"
	if cmp -s "$repo/dot-config/nvim/init.vim" "$HOME/.vimrc"; then
		t_ok "~/.vimrc is a copy of the nvim init.vim"
	else
		t_fail "~/.vimrc is a copy of the nvim init.vim"
	fi

	# Generated configs.
	assert_file "$HOME/.gitconfig" "~/.gitconfig is generated"
	assert_grep "$HOME/.gitconfig" 'editor = vim' \
		"gitconfig sets the core editor"

	# Tools are not installed so their configs are skipped.
	assert_missing "$HOME/.quiltrc" "~/.quiltrc is skipped without quilt"
	assert_missing "$HOME/.tmux.conf" "~/.tmux.conf is skipped without tmux"

	# The ssh template defaults to not generated.
	assert_missing "$HOME/.ssh/config" "ssh template is not generated"

	# The state store.
	assert_file "$(state_file)" "the state file is created"
	assert_grep "$(state_file)" \
		"$(printf 'link\t%s/.coloritrc' "$HOME")" \
		"state records the links"
	assert_grep "$(state_file)" \
		"$(printf 'gen\t%s/.zshrc\tshrex.bash\tzsh' "$HOME")" \
		"state records the zshrc generation with its argument"
}

test_unattended_install_bash_login () {
	export SHELL=/bin/bash
	t_run "$repo/zenmoi" install
	assert_rc 0 "install exits 0"
	assert_file "$HOME/.bashrc" "~/.bashrc is a generated real file"
	assert_missing "$HOME/.zshrc" "~/.zshrc is not generated"
	assert_grep "$HOME/.bashrc" 'source ~/.config/bashrex/options/options.bash' \
		"bashrc loads the bashrex parts"
}

test_install_with_tools_installed () {
	stub_tool quilt
	stub_tool tmux
	stub_tool lynx
	stub_tool rg
	stub_tool delta
	stub_tool git-lfs
	t_run "$repo/zenmoi" install
	assert_rc 0 "install exits 0"
	assert_file "$HOME/.quiltrc" "~/.quiltrc is generated with quilt"
	assert_file "$HOME/.tmux.conf" "~/.tmux.conf is generated with tmux"
	assert_file "$HOME/.lynxrc" "~/.lynxrc is generated with lynx"
	assert_file "$HOME/.ripgreprc" "~/.ripgreprc is generated with rg"
	assert_grep "$HOME/.gitconfig" 'pager = delta' \
		"gitconfig uses the delta pager when installed"
	assert_grep "$HOME/.gitconfig" 'filter "lfs"' \
		"gitconfig sets the git-lfs filters when installed"
}

test_install_editor_nvim () {
	export ZENMOI_EDITOR=nvim
	t_run "$repo/zenmoi" install
	assert_rc 0 "install exits 0"
	assert_file "$HOME/.config/nvim/init.vim" \
		"nvim configs are copied to ~/.config/nvim"
	assert_grep "$(state_file)" \
		"$(printf 'gen\t%s/.config/nvim\tvimrex.bash\tnvim' "$HOME")" \
		"state records the vimrex generation with its argument"
	assert_missing "$HOME/.vimrc" "~/.vimrc is not installed"
	assert_missing "$HOME/.vim" "~/.vim is not installed"
}

test_install_editor_both () {
	export ZENMOI_EDITOR=both
	t_run "$repo/zenmoi" install
	assert_rc 0 "install exits 0"
	assert_file "$HOME/.config/nvim/init.vim" \
		"nvim configs are copied to ~/.config/nvim"
	assert_link "$HOME/.vimrc" \
		"~/.vimrc is linked to the nvim init.vim"
	assert_link "$HOME/.vim/init.vim" \
		"~/.vim/init.vim is linked to the nvim configs"
	assert_link "$HOME/.vim/colors.vim" \
		"~/.vim/colors.vim is linked to the nvim configs"
}

test_install_pref_shell_from_env () {
	export SHELL=/bin/bash
	export ZENMOI_SHELL=zsh
	t_run "$repo/zenmoi" install
	assert_rc 0 "install exits 0"
	assert_file "$HOME/.bashrc" "generates the rc of the login shell"
	assert_file "$HOME/.zshrc" "generates the rc of ZENMOI_SHELL"
}

test_install_skips_existing_foreign_file () {
	export SHELL=/bin/bash
	echo "# foreign bashrc" > "$HOME/.bashrc"
	t_run "$repo/zenmoi" install
	assert_rc 0 "install still exits 0"
	assert_out "Skip: ~/.bashrc already exists" \
		"reports the skipped existing file"
	assert_grep "$HOME/.bashrc" '# foreign bashrc' "keeps the foreign content"
	assert_not_grep "$(state_file)" '\.bashrc' \
		"does not record the skipped file in the state"

	t_run "$repo/zenmoi" uninstall
	assert_rc 0 "uninstall exits 0"
	assert_grep "$HOME/.bashrc" '# foreign bashrc' \
		"uninstall keeps the foreign file"
}

test_install_is_idempotent () {
	t_run "$repo/zenmoi" install
	assert_rc 0 "first install exits 0"
	lines_before="$(wc -l < "$(state_file)")"
	t_run "$repo/zenmoi" install
	assert_rc 0 "second install exits 0"
	lines_after="$(wc -l < "$(state_file)")"
	assert_eq "$lines_after" "$lines_before" \
		"the state does not grow on a second install"
}

test_uninstall_removes_installed_files () {
	t_run "$repo/zenmoi" install
	t_run "$repo/zenmoi" uninstall
	assert_rc 0 "uninstall exits 0"
	assert_missing "$HOME/.zshrc" "removes the generated zshrc"
	assert_missing "$HOME/.gitconfig" "removes the generated gitconfig"
	assert_missing "$HOME/.coloritrc" "removes the linked coloritrc"
	assert_missing "$HOME/.config/shrex" "removes the linked config dirs"
	assert_missing "$HOME/.local/bin/dictls" "removes the linked executables"
	assert_missing "$HOME/.vimrc" "removes the copied vimrc"
	assert_missing "$HOME/.vim/init.vim" "removes the copied vim configs"
	assert_empty_file "$(state_file)" "empties the state store"
}

test_uninstall_keeps_modified_generated_file () {
	t_run "$repo/zenmoi" install
	echo "# local tweak" >> "$HOME/.zshrc"
	echo "foreign" > "$HOME/.foreignrc"
	t_run "$repo/zenmoi" uninstall
	assert_rc 0 "uninstall exits 0"
	assert_out "Skip: keeping modified ~/.zshrc" "reports the kept file"
	assert_grep "$HOME/.zshrc" '# local tweak' "keeps the modified zshrc"
	assert_grep "$HOME/.foreignrc" 'foreign' "keeps untracked files"
	assert_missing "$HOME/.gitconfig" \
		"still removes the unmodified generated files"
}

test_uninstall_without_install () {
	t_run "$repo/zenmoi" uninstall
	assert_rc 0 "uninstall without an install exits 0"
	assert_out "Nothing installed" "reports the empty state store"
}

test_old_layout_links_are_migrated () {
	mkdir -p "$HOME/.config"
	ln -s "$repo/dot-zshrc" "$HOME/.zshrc"
	ln -s "$repo/dot-config/shellcommon" "$HOME/.config/shellcommon"
	ln -s "$repo/dot-lynxrc" "$HOME/.lynxrc"
	ln -s "$repo/dot-config/nvim" "$HOME/.config/nvim"
	ln -s "$repo/dot-config/nvim/init.vim" "$HOME/.vimrc"
	t_run "$repo/zenmoi" install
	assert_rc 0 "install exits 0"
	assert_out "Remove old link" "reports the old link removal"
	assert_file "$HOME/.zshrc" \
		"the old broken zshrc link is replaced by a generated file"
	assert_missing "$HOME/.config/shellcommon" \
		"the link of the renamed config dir is removed"
	assert_missing "$HOME/.lynxrc" "the old broken lynxrc link is removed"
	assert_missing "$HOME/.config/nvim" \
		"the old nvim config link is removed, configs are copied now"
	assert_file "$HOME/.vimrc" \
		"the old vimrc link is replaced by a copied file"
}

test_uninstall_keeps_modified_copy () {
	t_run "$repo/zenmoi" install
	echo "\" local tweak" >> "$HOME/.vim/colors.vim"
	t_run "$repo/zenmoi" uninstall
	assert_rc 0 "uninstall exits 0"
	assert_out "Skip: keeping modified ~/.vim/colors.vim" \
		"reports the kept file"
	assert_grep "$HOME/.vim/colors.vim" 'local tweak' \
		"keeps the modified copied config"
	assert_missing "$HOME/.vim/init.vim" \
		"still removes the unmodified copied configs"
}

test_failed_install_is_reverted () {
	# Make the XDG config location a file so that the install fails after
	# the first links are created.
	touch "$XDG_CONFIG_HOME"
	t_run "$repo/zenmoi" install
	assert_rc 1 "install exits 1 on the failure"
	assert_out "reverting the changes of this run" "reports the revert"
	assert_missing "$HOME/.coloritrc" "reverts the created links"
	assert_missing "$HOME/.local/bin/dictls" "reverts the created bin links"
	assert_missing "$XDG_STATE_HOME/zenmoi/installed" \
		"does not persist the new state"
}

run_tests
