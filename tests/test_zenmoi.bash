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
	assert_out "Usage: zenmoi <command>" "prints the usage"
}

test_unknown_command () {
	t_run "$repo/zenmoi" frobnicate
	assert_rc 1 "exits 1 on an unknown command"
	assert_out "Usage: zenmoi <command>" "prints the usage"
}

test_unattended_install_zsh_login () {
	stub_tool zsh
	stub_tool colorit
	t_run "$repo/zenmoi" install
	assert_rc 0 "install exits 0"

	# An unattended install prefers the login shell, here zsh.
	assert_file "$HOME/.zshrc" "~/.zshrc is a generated real file"
	assert_missing "$HOME/.bashrc" "~/.bashrc is not generated"
	assert_grep "$HOME/.zshrc" 'source ~/.config/shrex/common/common.sh' \
		"zshrc loads the shrex common settings"
	assert_grep "$HOME/.zshrc" 'source ~/.config/zshrex/options/options.zsh' \
		"zshrc loads the zshrex parts"

	# Copied configs and executables, no file is symlinked.
	assert_file "$HOME/.coloritrc" "~/.coloritrc is a copied file"
	if cmp -s "$repo/configs/coloritrc" "$HOME/.coloritrc"; then
		t_ok "~/.coloritrc matches configs/coloritrc"
	else
		t_fail "~/.coloritrc matches configs/coloritrc"
	fi
	assert_file "$HOME/.local/bin/dictls" "~/.local/bin/dictls is copied"
	if [ -x "$HOME/.local/bin/dictls" ]; then
		t_ok "~/.local/bin/dictls keeps the executable bit"
	else
		t_fail "~/.local/bin/dictls keeps the executable bit"
	fi
	assert_file "$HOME/.local/bin/tmxr" "~/.local/bin/tmxr is copied"
	assert_file "$HOME/.config/shrex/common/common.sh" \
		"~/.config/shrex is copied"
	assert_file "$HOME/.config/zshrex/prompt/prompt.zsh" \
		"~/.config/zshrex is copied"

	# The default editor is vim, the configs are copied to ~/.vim.
	assert_missing "$HOME/.config/nvim" "nvim configs are not installed"
	assert_file "$HOME/.vimrc" "~/.vimrc is a copied file"
	assert_file "$HOME/.vim/init.vim" "~/.vim/init.vim is a copied file"
	if cmp -s "$repo/configs/nvim/init.vim" "$HOME/.vimrc"; then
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
	assert_out "Skip: lynx is not installed, install it and run" \
		"reports the missing lynx"

	# The state store records the files as CSV lines.
	assert_file "$(state_file)" "the state file is created"
	assert_grep "$(state_file)" \
		"\"copy\",\"bins/dictls\",\"$HOME/.local/bin/dictls\"" \
		"state records the copies"
	assert_grep "$(state_file)" \
		"\"gen\",\"scripts/config/shrex.bash zsh\",\"$HOME/.zshrc\"" \
		"state records the zshrc generation with its argument"
	assert_not_grep "$(state_file)" '\t' \
		"state records are CSV, not tab separated"
}

test_unattended_install_bash_login () {
	export SHELL=/bin/bash
	t_run "$repo/zenmoi" install
	assert_rc 0 "install exits 0"
	assert_file "$HOME/.bashrc" "~/.bashrc is a generated real file"
	assert_missing "$HOME/.zshrc" "~/.zshrc is not generated"
	assert_grep "$HOME/.bashrc" 'source ~/.config/bashrex/options/options.bash' \
		"bashrc loads the bashrex parts"
	assert_file "$HOME/.config/bashrex/prompt/prompt.bash" \
		"~/.config/bashrex is copied"
}

test_install_with_tools_installed () {
	stub_tool quilt
	stub_tool tmux
	stub_tool lynx
	stub_tool rg
	stub_tool colorit
	stub_tool mutt
	stub_tool ranger
	stub_tool tig
	stub_tool delta
	stub_tool git-lfs
	t_run "$repo/zenmoi" install
	assert_rc 0 "install exits 0"
	assert_file "$HOME/.quiltrc" "~/.quiltrc is copied with quilt"
	assert_file "$HOME/.tmux.conf" "~/.tmux.conf is copied with tmux"
	assert_file "$HOME/.lynxrc" "~/.lynxrc is copied with lynx"
	assert_file "$HOME/.ripgreprc" "~/.ripgreprc is copied with rg"
	assert_file "$HOME/.config/mutt/muttrc" "~/.config/mutt is copied with mutt"
	assert_file "$HOME/.config/ranger/rc.conf" \
		"~/.config/ranger is copied with ranger"
	assert_file "$HOME/.config/tig/config" "~/.config/tig is copied with tig"
	if cmp -s "$repo/configs/tmux.conf" "$HOME/.tmux.conf"; then
		t_ok "~/.tmux.conf matches configs/tmux.conf"
	else
		t_fail "~/.tmux.conf matches configs/tmux.conf"
	fi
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
		"\"gen\",\"scripts/config/vimrex.bash nvim\",\"$HOME/.config/nvim\"" \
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
	assert_file "$HOME/.vimrc" "~/.vimrc is a copied file"
	assert_file "$HOME/.vim/init.vim" "~/.vim/init.vim is a copied file"
	assert_file "$HOME/.vim/colors.vim" "~/.vim/colors.vim is a copied file"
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
	mkdir -p "$HOME/.local/bin"
	echo "# foreign dictls" > "$HOME/.local/bin/dictls"
	t_run "$repo/zenmoi" install
	assert_rc 0 "install still exits 0"
	assert_out "Skip: ~/.bashrc already exists" \
		"reports the skipped existing file"
	assert_out "Skip: ~/.local/bin/dictls already exists" \
		"reports the skipped existing executable"
	assert_grep "$HOME/.bashrc" '# foreign bashrc' "keeps the foreign content"
	assert_not_grep "$(state_file)" '\.bashrc' \
		"does not record the skipped file in the state"

	t_run "$repo/zenmoi" uninstall
	assert_rc 0 "uninstall exits 0"
	assert_grep "$HOME/.bashrc" '# foreign bashrc' \
		"uninstall keeps the foreign file"
	assert_grep "$HOME/.local/bin/dictls" '# foreign dictls' \
		"uninstall keeps the foreign executable"
}

test_install_is_idempotent () {
	stub_tool zsh
	stub_tool colorit
	t_run "$repo/zenmoi" install
	assert_rc 0 "first install exits 0"
	lines_before="$(wc -l < "$(state_file)")"
	t_run "$repo/zenmoi" install
	assert_rc 0 "second install exits 0"
	lines_after="$(wc -l < "$(state_file)")"
	assert_eq "$lines_after" "$lines_before" \
		"the state does not grow on a second install"
}

test_uninstall_lists_components () {
	stub_tool zsh
	stub_tool colorit
	t_run "$repo/zenmoi" install
	t_run "$repo/zenmoi" uninstall
	assert_rc 0 "uninstall exits 0"
	assert_out "Removed ~/.coloritrc" "lists the removed config file"
	assert_out "Removed ~/.config/shrex" "lists the removed config dir"
	assert_out "Removed ~/.vimrc" "lists the removed vimrc"
	assert_out "Removed ~/.zshrc" "lists the removed zshrc"
	if grep -q "Removed ~/.vim/colors.vim" "$TEST_OUT"; then
		t_fail "does not list every file of the vim suite"
	else
		t_ok "does not list every file of the vim suite"
	fi
	if grep -q "Removed ~/.config/shrex/common/common.sh" "$TEST_OUT"; then
		t_fail "does not list every file of a config dir"
	else
		t_ok "does not list every file of a config dir"
	fi
	if grep -q "Removed ~/.local/bin/zenmoi" "$TEST_OUT"; then
		t_fail "does not list the launcher as a component"
	else
		t_ok "does not list the launcher as a component"
	fi
}

test_uninstall_removes_installed_files () {
	stub_tool zsh
	stub_tool colorit
	# The vim-plug manager is copied into the vim autoload directory,
	# its removal must leave no empty directory behind.
	mkdir -p "$XDG_DATA_HOME/nvim/site/autoload"
	echo "# vim-plug" > "$XDG_DATA_HOME/nvim/site/autoload/plug.vim"
	t_run "$repo/zenmoi" install
	assert_file "$HOME/.vim/autoload/plug.vim" \
		"copies the vim-plug manager"
	t_run "$repo/zenmoi" uninstall
	assert_rc 0 "uninstall exits 0"
	assert_missing "$HOME/.zshrc" "removes the generated zshrc"
	assert_missing "$HOME/.gitconfig" "removes the generated gitconfig"
	assert_missing "$HOME/.coloritrc" "removes the copied coloritrc"
	assert_missing "$HOME/.config/shrex" "removes the copied config dirs"
	assert_missing "$HOME/.config/zshrex" "removes the copied zshrex dir"
	assert_missing "$HOME/.local/bin/dictls" "removes the copied executables"
	assert_missing "$HOME/.vimrc" "removes the copied vimrc"
	assert_missing "$HOME/.vim" "removes the copied vim configs"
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

test_uninstall_keeps_modified_copied_config () {
	t_run "$repo/zenmoi" install
	echo "# local tweak" >> "$HOME/.config/shrex/common/common.sh"
	t_run "$repo/zenmoi" uninstall
	assert_rc 0 "uninstall exits 0"
	assert_out "Skip: keeping modified ~/.config/shrex/common/common.sh" \
		"reports the kept file"
	assert_grep "$HOME/.config/shrex/common/common.sh" '# local tweak' \
		"keeps the modified copied config"
	assert_missing "$HOME/.config/shrex/common/colors.sh" \
		"still removes the unmodified copied files"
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

test_uninstall_without_install () {
	t_run "$repo/zenmoi" uninstall
	assert_rc 0 "uninstall without an install exits 0"
	assert_out "Nothing installed" "reports the empty state store"
}

test_old_layout_links_are_migrated () {
	stub_tool zsh
	mkdir -p "$HOME/.config"
	ln -s "$repo/dot-zshrc" "$HOME/.zshrc"
	ln -s "$repo/configs/shrex/../nonexistent" "$HOME/.config/shellcommon"
	ln -s "$repo/dot-lynxrc" "$HOME/.lynxrc"
	ln -s "$repo/dot-config/nvim" "$HOME/.config/nvim"
	ln -s "$repo/dot-config/nvim/init.vim" "$HOME/.vimrc"
	ln -s "$repo/dot-config/shrex" "$HOME/.config/shrex"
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
	assert_file "$HOME/.config/shrex/common/common.sh" \
		"the old shrex link is replaced by copied files"
}

test_failed_install_is_reverted () {
	# Make the XDG config location a file so that the install fails after
	# the first copies are created.
	stub_tool colorit
	touch "$XDG_CONFIG_HOME"
	t_run "$repo/zenmoi" install
	assert_rc 1 "install exits 1 on the failure"
	assert_out "reverting the changes of this run" "reports the revert"
	assert_out "Reverted copy ~/.coloritrc" "reverts the created copies"
	assert_missing "$HOME/.coloritrc" "reverts the created copies"
	assert_missing "$XDG_STATE_HOME/zenmoi/installed" \
		"does not persist the new state"
}

test_install_lists_components () {
	stub_tool zsh
	stub_tool colorit
	t_run "$repo/zenmoi" install
	assert_rc 0 "install exits 0"
	assert_out "Copied configs/coloritrc to ~/.coloritrc" \
		"lists the copied config file"
	assert_out "Copied configs/shrex to ~/.config/shrex" \
		"lists the copied config dir"
	assert_out "Copied configs/nvim to ~/.vim" \
		"lists the copied vim tree"
	assert_out "Copied configs/nvim to ~/.vimrc" \
		"lists the copied vimrc"
	assert_out "Copied bins/dictls to ~/.local/bin/dictls" \
		"lists the copied executables"
	if grep -q "Copied configs/shrex/common/common.sh" "$TEST_OUT"; then
		t_fail "does not list every file of a config dir"
	else
		t_ok "does not list every file of a config dir"
	fi
	if grep -q "Copied configs/nvim/init.vim to ~/.vim" "$TEST_OUT"; then
		t_fail "does not list every file of the vim suite"
	else
		t_ok "does not list every file of the vim suite"
	fi
}

test_install_records_existing_files () {
	stub_tool colorit
	cp "$repo/configs/coloritrc" "$HOME/.coloritrc"
	t_run "$repo/zenmoi" install
	assert_rc 0 "install exits 0"
	assert_out "Exists, recorded in the state: ~/.coloritrc" \
		"reports the recorded existing file"
	assert_grep "$(state_file)" "\"copy\",\"configs/coloritrc\",\"$HOME/.coloritrc\"" \
		"records the existing file in the state"
}

test_install_restores_missing_copies () {
	stub_tool colorit
	t_run "$repo/zenmoi" install
	rm "$HOME/.coloritrc"
	t_run "$repo/zenmoi" install
	assert_rc 0 "install exits 0"
	assert_out "Restored configs/coloritrc to ~/.coloritrc" \
		"reports the restored copy"
	assert_file "$HOME/.coloritrc" "restores the missing copy"
	lines="$(wc -l < "$(state_file)" | tr -d ' ')"
	assert_eq "$lines" "$(grep -c . "$(state_file)")" \
		"the state has one record per line"
}

test_old_state_is_migrated () {
	stub_tool colorit
	cp "$repo/configs/coloritrc" "$HOME/.coloritrc"
	mkdir -p "$XDG_STATE_HOME/zenmoi"
	printf 'copy\t%s/.coloritrc\tconfigs/coloritrc\n' "$HOME" > "$(state_file)"
	t_run "$repo/zenmoi" status
	assert_rc 0 "status exits 0"
	assert_out "Migrated the state store to the new format" \
		"reports the migration"
	assert_grep "$(state_file)" \
		"\"copy\",\"configs/coloritrc\",\"$HOME/.coloritrc\"" \
		"state is in the CSV format"
	assert_not_grep "$(state_file)" '\t' \
		"no tab separated records remain"
	assert_out "in sync" "status works on the migrated records"
}

test_clear_empties_the_state () {
	stub_tool colorit
	t_run "$repo/zenmoi" install
	t_run "$repo/zenmoi" clear
	assert_rc 0 "clear exits 0"
	assert_empty_file "$(state_file)" "empties the state store"
	assert_out "Run 'zenmoi install'" "hints to run install"

	# Uninstall after clear is a no op that hints to run install.
	t_run "$repo/zenmoi" uninstall
	assert_rc 0 "uninstall exits 0"
	assert_out "Nothing installed" "reports the empty state store"
}

test_status_shows_the_sync_state () {
	stub_tool zsh
	stub_tool colorit
	t_run "$repo/zenmoi" install
	t_run "$repo/zenmoi" status
	assert_rc 0 "status exits 0"
	assert_out "DESTINATION" "prints the table header"
	assert_out "in sync" "reports the in sync files"

	# A user edit of an installed copy shows as modified.
	echo "# local tweak" >> "$HOME/.config/shrex/common/common.sh"
	t_run "$repo/zenmoi" status
	assert_out "modified" "reports the modified copy"

	# A removed installed file shows as missing.
	rm "$HOME/.coloritrc"
	t_run "$repo/zenmoi" status
	assert_out "missing" "reports the missing copy"

	# A user edit of a generated config shows as modified too.
	echo "# local tweak" >> "$HOME/.zshrc"
	t_run "$repo/zenmoi" status
	assert_out "modified" "reports the modified generated config"
}

test_status_shows_a_changed_repo () {
	# Run zenmoi of a repo copy so that the zenrex sources can be
	# modified without touching the real repository.
	cp -R "$repo" "$TEST_ROOT/repo"
	stub_tool colorit
	t_run "$TEST_ROOT/repo/zenmoi" install
	echo "# repo change" >> "$TEST_ROOT/repo/configs/coloritrc"
	t_run "$TEST_ROOT/repo/zenmoi" status
	assert_rc 0 "status exits 0"
	assert_out "repo changed" "reports the changed repo source"
}

test_diff_shows_changes () {
	stub_tool colorit
	t_run "$repo/zenmoi" install
	t_run "$repo/zenmoi" diff
	assert_rc 0 "diff exits 0 when in sync"
	assert_out "All installed files are in sync" "reports the sync state"

	echo "# local tweak" >> "$HOME/.coloritrc"
	t_run "$repo/zenmoi" diff
	assert_rc 1 "diff exits 1 on differences"
	assert_out "diff configs/coloritrc ~/.coloritrc" "prints the diff header"
	assert_out "# local tweak" "shows the change"
}

test_diff_shows_generated_changes () {
	stub_tool zsh
	t_run "$repo/zenmoi" install
	echo "# local tweak" >> "$HOME/.zshrc"
	t_run "$repo/zenmoi" diff
	assert_rc 1 "diff exits 1 on differences"
	assert_out "diff generated ~/.zshrc" "prints the diff header"
	assert_out "# local tweak" "shows the change against the regeneration"
}

test_apply_writes_changes_to_the_repo () {
	# Run zenmoi of a repo copy so that apply does not write into the
	# real repository.
	cp -R "$repo" "$TEST_ROOT/repo"
	stub_tool colorit
	t_run "$TEST_ROOT/repo/zenmoi" install
	echo "# local tweak" >> "$HOME/.coloritrc"
	t_run "$TEST_ROOT/repo/zenmoi" apply --all
	assert_rc 0 "apply exits 0"
	assert_out "Applied ~/.coloritrc to configs/coloritrc" \
		"reports the applied file"
	assert_grep "$TEST_ROOT/repo/configs/coloritrc" "# local tweak" \
		"applies the change to the zenrex source"

	# The applied file is in sync now, also in the state.
	t_run "$TEST_ROOT/repo/zenmoi" status
	assert_out "in sync" "the applied file is in sync"
}

test_apply_syncs_generated_configs () {
	# Run zenmoi of a repo copy so that apply does not write into the
	# real repository.
	cp -R "$repo" "$TEST_ROOT/repo"
	stub_tool zsh
	t_run "$TEST_ROOT/repo/zenmoi" install
	echo "# local tweak" >> "$HOME/.zshrc"
	t_run "$TEST_ROOT/repo/zenmoi" apply --all
	assert_rc 0 "apply exits 0"
	assert_out "Applied the changes of ~/.zshrc to" \
		"reports the applied generator script"
	assert_grep "$TEST_ROOT/repo/scripts/config/shrex.bash" \
		"w '# local tweak'" \
		"applies the change to the generator script"
	t_run "$TEST_ROOT/repo/zenmoi" status
	assert_out "in sync" "the applied config is in sync"
}

test_apply_skips_structural_generated_changes () {
	cp -R "$repo" "$TEST_ROOT/repo"
	stub_tool zsh
	t_run "$TEST_ROOT/repo/zenmoi" install
	# Remove one structural line of a sourced block, it cannot be
	# mapped back to the generator script.
	grep -v "source ~/.config/shrex/common/common.sh" "$HOME/.zshrc" > \
		"$HOME/.zshrc.new"
	mv "$HOME/.zshrc.new" "$HOME/.zshrc"
	t_run "$TEST_ROOT/repo/zenmoi" apply --all
	assert_rc 0 "apply exits 0"
	assert_out "need a manual apply" "reports the manual apply"
	assert_grep "$TEST_ROOT/repo/scripts/config/shrex.bash" \
		"source_part 'shell common settings'" \
		"keeps the generator script unchanged"
	# The record is kept so the change stays visible.
	t_run "$TEST_ROOT/repo/zenmoi" status
	assert_out "modified" "the change stays visible"
}

test_apply_syncs_gitconfig () {
	cp -R "$repo" "$TEST_ROOT/repo"
	t_run "$TEST_ROOT/repo/zenmoi" install
	t_run git config --global core.editor nvim
	t_run git config --global alias.st status
	t_run git config --global --unset color.grep.filename
	t_run "$TEST_ROOT/repo/zenmoi" apply --all
	assert_rc 0 "apply exits 0"
	assert_out "Applied the changes of ~/.gitconfig to" \
		"reports the applied generator script"
	assert_grep "$TEST_ROOT/repo/scripts/config/gitconfig.bash" \
		'cfg core\.editor nvim' "updates the changed key"
	assert_grep "$TEST_ROOT/repo/scripts/config/gitconfig.bash" \
		'cfg alias\.st status' "adds the new key"
	assert_not_grep "$TEST_ROOT/repo/scripts/config/gitconfig.bash" \
		'color\.grep\.filename' "removes the removed key"
	t_run "$TEST_ROOT/repo/zenmoi" status
	assert_out "in sync" "the applied config is in sync"
}

test_apply_syncs_gitconfig_gated_keys () {
	cp -R "$repo" "$TEST_ROOT/repo"
	stub_tool delta
	t_run "$TEST_ROOT/repo/zenmoi" install
	t_run git config --global delta.line-numbers true
	t_run "$TEST_ROOT/repo/zenmoi" apply --all
	assert_rc 0 "apply exits 0"
	if sed -n '/if has_tool delta/,/fi/p' \
		"$TEST_ROOT/repo/scripts/config/gitconfig.bash" | \
		grep -q 'cfg delta\.line-numbers true'; then
		t_ok "adds the gated key inside its has_tool block"
	else
		t_fail "adds the gated key inside its has_tool block"
	fi
}

test_apply_syncs_vimrex () {
	cp -R "$repo" "$TEST_ROOT/repo"
	t_run "$TEST_ROOT/repo/zenmoi" install
	echo "\" local tweak" >> "$HOME/.vim/colors.vim"
	t_run "$TEST_ROOT/repo/zenmoi" apply --all
	assert_rc 0 "apply exits 0"
	assert_out "Applied ~/.vim/colors.vim to configs/nvim/colors.vim" \
		"reports the applied suite file"
	assert_grep "$TEST_ROOT/repo/configs/nvim/colors.vim" "local tweak" \
		"applies the change to the nvim config tree"
	t_run "$TEST_ROOT/repo/zenmoi" status
	assert_out "in sync" "the applied config is in sync"
}

test_sync_diffs_and_applies () {
	cp -R "$repo" "$TEST_ROOT/repo"
	stub_tool colorit
	t_run "$TEST_ROOT/repo/zenmoi" install
	echo "# local tweak" >> "$HOME/.coloritrc"
	t_run "$TEST_ROOT/repo/zenmoi" sync --all
	assert_rc 0 "sync exits 0"
	assert_out "diff configs/coloritrc ~/.coloritrc" "sync shows the diff"
	assert_grep "$TEST_ROOT/repo/configs/coloritrc" "# local tweak" \
		"sync applies the change to the zenrex source"
}

test_self_installs_the_launcher () {
	stub_tool zsh
	t_run "$repo/zenmoi" install
	t_run "$repo/zenmoi" self
	assert_rc 0 "self exits 0"
	assert_file "$HOME/.local/bin/zenmoi" "installs the launcher"
	if [ -x "$HOME/.local/bin/zenmoi" ]; then
		t_ok "the launcher is executable"
	else
		t_fail "the launcher is executable"
	fi
	assert_grep "$XDG_STATE_HOME/zenmoi/repo" "^$repo$" \
		"records the repo path"

	# The launcher runs zenmoi from another directory.
	(
		cd "$TEST_ROOT" || exit 1
		t_run "$HOME/.local/bin/zenmoi" status
	)
	assert_rc 0 "the launcher runs zenmoi from anywhere"
	assert_out "DESTINATION" "the launcher prints the status table"

	# A second self keeps the launcher as is.
	t_run "$repo/zenmoi" self
	assert_out "Exists, keeping ~/.local/bin/zenmoi" \
		"keeps the installed launcher"

	# Uninstall keeps the launcher and the repo path, zenmoi is not a
	# component of the workspace.
	t_run "$repo/zenmoi" uninstall
	assert_rc 0 "uninstall exits 0"
	assert_file "$HOME/.local/bin/zenmoi" "keeps the launcher"
	assert_file "$XDG_STATE_HOME/zenmoi/repo" "keeps the repo path"

	# The kept launcher can install the workspace again.
	(
		cd "$TEST_ROOT" || exit 1
		t_run "$HOME/.local/bin/zenmoi" install
	)
	assert_rc 0 "the kept launcher installs again"
}

test_self_only_installs_the_launcher () {
	t_run "$repo/zenmoi" self
	assert_rc 0 "self exits 0"
	assert_file "$HOME/.local/bin/zenmoi" "installs the launcher"
	assert_missing "$HOME/.zshrc" "does not generate the rc files"
	assert_missing "$HOME/.coloritrc" "does not copy the configs"
	assert_missing "$(state_file)" "does not touch the state store"

	# The old install --self form is rejected so it cannot be mistaken
	# for a full install.
	t_run "$repo/zenmoi" install --self
	assert_rc 1 "install --self exits 1"
	assert_out "Usage: zenmoi <command>" "prints the usage"
}

test_install_reuses_the_recorded_editor () {
	export ZENMOI_EDITOR=nvim
	t_run "$repo/zenmoi" install
	unset ZENMOI_EDITOR
	t_run "$repo/zenmoi" install
	assert_rc 0 "install exits 0"
	assert_missing "$HOME/.vimrc" \
		"does not install the vim suite of the default editor"
	assert_missing "$HOME/.vim" \
		"does not install the vim suite of the default editor"
}

run_tests
