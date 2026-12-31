#!/usr/bin/env bash
# shellcheck disable=SC2088  # the descriptions match the tilde shortening
# of the output messages on purpose

# Tests of the zenmoi installer. Every scenario lives in one test
# function that shares its install runs, every install is a full
# workspace setup and slow, so the scenarios are few and complete.

# shellcheck disable=SC1090,SC1091,SC2154  # lib.bash defines repo and helpers
source "$(dirname "${BASH_SOURCE[0]}")/lib.bash"

state_file () {
	echo "$XDG_STATE_HOME/zenmoi/installed"
}

baseline_file () {
	echo "$XDG_STATE_HOME/zenmoi/baseline"
}

# assert_status_in_sync <description>: every record of the last status
# run reports in sync.
assert_status_in_sync () {
	if grep -v '^TYPE' "$TEST_OUT" | grep -qv 'in sync'; then
		t_fail "$1"
	else
		t_ok "$1"
	fi
}

test_usage_and_self () {
	# The usage is printed for a missing, unknown and removed command
	# and for the removed --all options.
	t_run "$repo/zenmoi"
	assert_rc 1 "exits 1 without a command"
	assert_out "Usage: zenmoi .*<command>" "prints the usage"
	t_run "$repo/zenmoi" frobnicate
	assert_rc 1 "exits 1 on an unknown command"
	t_run "$repo/zenmoi" apply
	assert_rc 1 "apply exits 1, it is replaced by pull"
	t_run "$repo/zenmoi" sync --all
	assert_rc 1 "sync --all exits 1, sync has no options"
	t_run "$repo/zenmoi" pull --all
	assert_rc 1 "pull --all exits 1, pull has no options"
	t_run "$repo/zenmoi" repo --all
	assert_rc 1 "repo --all exits 1, repo has no options"
	t_run "$repo/zenmoi" home --all
	assert_rc 1 "home --all exits 1, home has no options"
	t_run "$repo/zenmoi" diff
	assert_rc 1 "diff exits 1, it is replaced by repo and home"

	# The global --unattended option is accepted with any command and
	# self only installs the launcher, the old install --self form is
	# rejected so it cannot be mistaken for a full install.
	t_run "$repo/zenmoi" --unattended self
	assert_rc 0 "--unattended before the command exits 0"
	t_run "$repo/zenmoi" status --unattended
	assert_out "Nothing installed" "runs the command unattended"
	assert_file "$HOME/.local/bin/zenmoi" "self only installs the launcher"
	assert_missing "$HOME/.zshrc" "self does not generate the rc files"
	assert_missing "$(state_file)" "self does not touch the state store"
	t_run "$repo/zenmoi" install --self
	assert_rc 1 "install --self exits 1"

	# The launcher runs zenmoi of the recorded repo from any directory,
	# also after an uninstall: zenmoi is not a component of the
	# workspace.
	stub_tool zsh
	t_run "$repo/zenmoi" install
	assert_rc 0 "install exits 0"
	(
		cd "$TEST_ROOT" || exit 1
		t_run "$HOME/.local/bin/zenmoi" status
	)
	assert_rc 0 "the launcher runs zenmoi from anywhere"
	t_run "$repo/zenmoi" self
	assert_out "Exists, keeping ~/.local/bin/zenmoi" \
		"a second self keeps the launcher"
	t_run "$repo/zenmoi" uninstall
	assert_rc 0 "uninstall exits 0"
	assert_file "$HOME/.local/bin/zenmoi" "uninstall keeps the launcher"
	(
		cd "$TEST_ROOT" || exit 1
		t_run "$HOME/.local/bin/zenmoi" install
	)
	assert_rc 0 "the kept launcher installs again"
}

test_install () {
	# An unattended install of the zsh login shell with the tools
	# installed, lynx stays away so its skip is reported.
	stub_tool zsh
	stub_tool colorit
	stub_tool quilt
	stub_tool tmux
	stub_tool rg
	stub_tool mutt
	stub_tool ranger
	stub_tool tig
	stub_tool delta
	stub_tool git-lfs
	# An identical existing file is only recorded in the state.
	cp "$repo/configs/ripgreprc" "$HOME/.ripgreprc"
	t_run "$repo/zenmoi" install
	assert_rc 0 "install exits 0"

	# The rc of the login shell is generated, the vim suite is the
	# default editor and the gitconfig uses the installed tools.
	assert_grep "$HOME/.zshrc" 'source ~/.config/shrex/common/common.sh' \
		"zshrc loads the shrex common settings"
	assert_grep "$HOME/.zshrc" 'source ~/.config/zshrex/options/options.zsh' \
		"zshrc loads the zshrex parts"
	assert_missing "$HOME/.bashrc" \
		"the rc of the other shell is not generated"
	assert_same "$HOME/.vimrc" "$repo/configs/nvim/init.vim" \
		"~/.vimrc is a copy of the nvim init.vim"
	assert_missing "$HOME/.config/nvim" "the nvim configs stay away"
	assert_grep "$HOME/.gitconfig" 'pager = delta' \
		"gitconfig uses the delta pager when installed"
	assert_grep "$HOME/.gitconfig" 'filter "lfs"' \
		"gitconfig sets the git-lfs filters when installed"

	# The configs of the installed tools are copied, a missing tool is
	# reported so it can be installed and the install run again.
	local f missing=""
	for f in "$HOME/.coloritrc" "$HOME/.quiltrc" "$HOME/.tmux.conf" \
		"$HOME/.ripgreprc" "$HOME/.config/mutt/muttrc" \
		"$HOME/.config/ranger/rc.conf" "$HOME/.config/tig/config" \
		"$HOME/.local/bin/dictls" "$HOME/.local/bin/tmxr"; do
		[ -f "$f" ] || missing+="$(tilde "$f") "
	done
	assert_eq "$missing" "" "copies the configs and the executables"
	if [ -x "$HOME/.local/bin/dictls" ]; then
		t_ok "the executables keep their executable bit"
	else
		t_fail "the executables keep their executable bit"
	fi
	assert_missing "$HOME/.lynxrc" "~/.lynxrc is skipped without lynx"
	assert_out "Skip: lynx is not installed, install it and run" \
		"reports the missing lynx"

	# The actions are listed as the top level components and the state
	# records them as CSV lines.
	assert_out "Copied configs/coloritrc to ~/.coloritrc" \
		"lists the copied config file"
	assert_out "Copied configs/shrex to ~/.config/shrex" \
		"lists the copied config dir"
	assert_out "Copied configs/nvim to ~/.vimrc" "lists the copied vimrc"
	assert_out "Exists, recorded in the state: ~/.ripgreprc" \
		"records the identical existing file"
	if grep -q "Copied configs/shrex/common/common.sh" "$TEST_OUT"; then
		t_fail "does not list every file of a config dir"
	else
		t_ok "does not list every file of a config dir"
	fi
	assert_grep "$(state_file)" \
		"\"gen\",\"scripts/config/shrex.bash zsh\",\"$HOME/.zshrc\"" \
		"state records the zshrc generation with its argument"
	assert_not_grep "$(state_file)" "$(printf '\t')" \
		"state records are CSV, not tab separated"

	# A second install is idempotent and restores a missing file.
	local lines_before
	lines_before="$(wc -l < "$(state_file)" | tr -d ' ')"
	t_run "$repo/zenmoi" install
	assert_eq "$(wc -l < "$(state_file)" | tr -d ' ')" "$lines_before" \
		"the state does not grow on a second install"
	rm "$HOME/.coloritrc"
	t_run "$repo/zenmoi" install
	assert_out "Restored configs/coloritrc to ~/.coloritrc" \
		"restores a missing copy"
}

test_install_preferences () {
	# The rc of the login shell is always generated, the preferred
	# shell is added and the preferred editor wins over the vim default.
	export SHELL=/bin/bash
	export ZENMOI_SHELL=zsh
	export ZENMOI_EDITOR=nvim
	t_run "$repo/zenmoi" install
	assert_file "$HOME/.bashrc" "generates the rc of the login shell"
	assert_file "$HOME/.zshrc" "generates the rc of ZENMOI_SHELL"
	assert_file "$HOME/.config/nvim/init.vim" \
		"installs the nvim configs of ZENMOI_EDITOR"
	assert_missing "$HOME/.vimrc" \
		"the vim suite of the default editor stays away"
	assert_grep "$(state_file)" \
		"\"gen\",\"scripts/config/vimrex.bash nvim\",\"$HOME/.config/nvim\"" \
		"state records the vimrex generation with its argument"

	# Without a preset the recorded preferences are reused, an explicit
	# preset overrides them.
	unset ZENMOI_EDITOR
	t_run "$repo/zenmoi" install
	assert_missing "$HOME/.vimrc" \
		"reuses the recorded editor, not the vim default"
	export ZENMOI_EDITOR=both
	t_run "$repo/zenmoi" install
	assert_file "$HOME/.vim/colors.vim" \
		"installs the vim suite of ZENMOI_EDITOR=both"
}

test_uninstall () {
	# Uninstall without an install is a no op.
	t_run "$repo/zenmoi" uninstall
	assert_rc 0 "uninstall without an install exits 0"
	assert_out "Nothing installed" "reports the empty state store"

	# A foreign executable is skipped by the install and kept by the
	# uninstall: only the files installed by zenmoi are ever removed.
	stub_tool zsh
	stub_tool colorit
	mkdir -p "$HOME/.local/bin" "$XDG_DATA_HOME/nvim/site/autoload"
	echo "# foreign dictls" > "$HOME/.local/bin/dictls"
	echo "plug" > "$XDG_DATA_HOME/nvim/site/autoload/plug.vim"
	t_run "$repo/zenmoi" install
	assert_out "Skip: ~/.local/bin/dictls already exists" \
		"reports the skipped existing executable"
	assert_file "$HOME/.vim/autoload/plug.vim" \
		"copies the vim-plug manager"

	# An unmodified install is removed completely.
	t_run "$repo/zenmoi" uninstall
	assert_rc 0 "uninstall exits 0"
	assert_out "Removed ~/.coloritrc" "lists the removed config file"
	assert_out "Removed ~/.config/shrex" "lists the removed config dir"
	assert_out "Removed ~/.zshrc" "lists the removed zshrc"
	assert_missing "$HOME/.vim" "removes the unmodified vim configs"
	assert_grep "$HOME/.local/bin/dictls" '# foreign dictls' \
		"keeps the foreign executable"
	assert_empty_file "$(state_file)" "empties the state store"
	assert_empty_file "$(baseline_file)" "empties the baseline store"

	# Modified files are kept, unmodified and untracked ones removed.
	t_run "$repo/zenmoi" install
	echo "# local tweak" >> "$HOME/.zshrc"
	echo "# local tweak" >> "$HOME/.config/shrex/common/common.sh"
	echo "\" local tweak" >> "$HOME/.vim/colors.vim"
	echo "foreign" > "$HOME/.foreignrc"
	t_run "$repo/zenmoi" uninstall
	assert_rc 0 "uninstall of modified files exits 0"
	assert_out "Skip: keeping modified ~/.zshrc" "reports the kept zshrc"
	assert_grep "$HOME/.config/shrex/common/common.sh" '# local tweak' \
		"keeps the modified copied config"
	assert_grep "$HOME/.vim/colors.vim" 'local tweak' \
		"keeps the modified suite file"
	assert_missing "$HOME/.vim/init.vim" \
		"still removes the unmodified suite configs"
	assert_missing "$HOME/.gitconfig" \
		"still removes the unmodified generated files"
	assert_grep "$HOME/.foreignrc" 'foreign' "keeps untracked files"

	# Clear empties the state store for a fresh install.
	t_run "$repo/zenmoi" clear
	assert_rc 0 "clear exits 0"
	assert_empty_file "$(state_file)" "empties the state store"
	assert_missing "$(baseline_file)" "removes the baseline store"
	assert_out "Run 'zenmoi install'" "hints to run install"
	t_run "$repo/zenmoi" uninstall
	assert_out "Nothing installed" "uninstall after clear is a no op"
}

test_failed_install_is_reverted () {
	# Make the XDG config location a file so that the install fails
	# after the first copies are created.
	stub_tool colorit
	touch "$XDG_CONFIG_HOME"
	t_run "$repo/zenmoi" install
	assert_rc 1 "install exits 1 on the failure"
	assert_out "reverting the changes of this run" "reports the revert"
	assert_out "Reverted copy ~/.coloritrc" "reverts the created copies"
	assert_missing "$XDG_STATE_HOME/zenmoi/installed" \
		"does not persist the new state"
}

test_status_and_diff () {
	stub_tool zsh
	stub_tool colorit
	t_run "$repo/zenmoi" install
	t_run "$repo/zenmoi" status
	assert_rc 0 "status exits 0"
	assert_status_in_sync "reports the installed files in sync"

	# User edits show as local changes, removed files as missing.
	echo "# local tweak" >> "$HOME/.config/shrex/common/common.sh"
	echo "# local tweak" >> "$HOME/.zshrc"
	echo "# local tweak" >> "$HOME/.coloritrc"
	t_run "$repo/zenmoi" status
	assert_out "local change" "reports the local changes"

	# home shows the local changes of the installed files, repo reports
	# that all the changes are on the system side.
	t_run "$repo/zenmoi" home
	assert_rc 1 "home exits 1 on the local changes"
	assert_out "Local change in ~/.coloritrc" "labels the local change"
	assert_out "pull with 'zenmoi pull'" "hints the pull command"
	assert_out "diff configs/coloritrc ~/.coloritrc" "prints the diff header"
	assert_out "diff generated ~/.zshrc" \
		"prints the header of the generated config"
	assert_out "# local tweak" "shows the changes"
	t_run "$repo/zenmoi" repo
	assert_rc 0 "repo exits 0 with only local changes"
	assert_out "No zenrex changes, the changes are on the system side" \
		"reports the changes of the other side"
	rm "$HOME/.coloritrc"
	t_run "$repo/zenmoi" status
	assert_out "missing" "reports the missing copy"

	# A change of the zenrex repo shows as the other direction: restore
	# the installed file first so only the repo side changed.
	cp "$repo/configs/coloritrc" "$HOME/.coloritrc"
	echo "# repo tweak" >> "$repo/configs/coloritrc"
	t_run "$repo/zenmoi" status
	assert_out "zenrex change" "reports the changed repo source"

	# repo shows only the zenrex change, home only the local changes
	# that the earlier tweaks left in the other components.
	t_run "$repo/zenmoi" repo
	assert_rc 1 "repo exits 1 on the zenrex change"
	assert_out "Zenrex change in ~/.coloritrc" "labels the zenrex change"
	assert_out "push with 'zenmoi push'" "hints the push command"
	assert_out "diff ~/.coloritrc configs/coloritrc" \
		"prints the reversed diff header"
	assert_out "# repo tweak" "shows the repo change"
	if grep -q "diff configs/coloritrc" "$TEST_OUT"; then
		t_fail "repo does not show the local side"
	else
		t_ok "repo does not show the local side"
	fi
	t_run "$repo/zenmoi" home
	assert_rc 1 "home exits 1 on the remaining local changes"
	if grep -q "diff ~/.coloritrc" "$TEST_OUT"; then
		t_fail "home does not show the zenrex side"
	else
		t_ok "home does not show the zenrex side"
	fi

	# The records of the older state format with more columns are
	# migrated on load.
	cp "$(state_file)" "$TEST_ROOT/state.before"
	sed 's/$/,"old","old","old","old"/' "$TEST_ROOT/state.before" > \
		"$(state_file)"
	t_run "$repo/zenmoi" status
	assert_out "Migrated the state store" "reports the migration"
	assert_same "$(state_file)" "$TEST_ROOT/state.before" \
		"trims the records to the new columns"
}

test_pull_and_sync () {
	stub_tool zsh
	stub_tool colorit
	stub_tool delta
	t_run "$repo/zenmoi" install
	assert_rc 0 "install exits 0"

	# Local changes of copied, suite and generated configs are pulled
	# into zenrex, the generators map them back into their scripts.
	echo "# local tweak" >> "$HOME/.coloritrc"
	echo "\" local tweak" >> "$HOME/.vim/colors.vim"
	echo "# local tweak" >> "$HOME/.zshrc"
	t_run git config --global core.editor nvim
	t_run git config --global alias.st status
	t_run git config --global --unset color.grep.filename
	t_run git config --global delta.line-numbers true
	t_run "$repo/zenmoi" pull
	assert_rc 0 "pull exits 0"
	assert_out "Applied ~/.coloritrc to configs/coloritrc" \
		"reports the applied file"
	assert_grep "$repo/configs/coloritrc" "# local tweak" \
		"applies the change to the zenrex source"
	assert_out "Applied ~/.vim/colors.vim to configs/nvim/colors.vim" \
		"reports the applied suite file"
	assert_grep "$repo/configs/nvim/colors.vim" "local tweak" \
		"applies the change to the nvim config tree"
	assert_out "Applied the changes of ~/.zshrc to" \
		"reports the applied generator script"
	assert_grep "$repo/scripts/config/shrex.bash" \
		"w '# local tweak'" \
		"applies the change to the generator script"
	assert_out "Applied the changes of ~/.gitconfig to" \
		"reports the applied gitconfig generator"
	assert_grep "$repo/scripts/config/gitconfig.bash" \
		'cfg core\.editor nvim' "updates the changed key"
	assert_grep "$repo/scripts/config/gitconfig.bash" \
		'cfg alias\.st status' "adds the new key"
	assert_not_grep "$repo/scripts/config/gitconfig.bash" \
		'color\.grep\.filename' "removes the removed key"
	if sed -n '/if has_tool delta/,/fi/p' \
		"$repo/scripts/config/gitconfig.bash" | \
		grep -q 'cfg delta\.line-numbers true'; then
		t_ok "adds the gated key inside its has_tool block"
	else
		t_fail "adds the gated key inside its has_tool block"
	fi
	t_run "$repo/zenmoi" status
	assert_status_in_sync "the pulled files are in sync"

	# Sync pulls the changed config without printing the diff, that is
	# the job of 'zenmoi home', and a second sync has nothing left.
	echo "# another tweak" >> "$HOME/.coloritrc"
	t_run "$repo/zenmoi" sync
	assert_rc 0 "sync exits 0"
	assert_grep "$repo/configs/coloritrc" "# another tweak" \
		"sync applies the change to the zenrex source"
	if grep -q "diff configs/coloritrc" "$TEST_OUT"; then
		t_fail "sync does not print the diff"
	else
		t_ok "sync does not print the diff"
	fi
	t_run "$repo/zenmoi" sync
	assert_rc 0 "second sync exits 0"
	assert_out "All installed files are in sync" "reports the sync state"

	# A structural change of a generated config cannot be mapped back
	# to the generator script, it is reported for a manual apply.
	grep -v "source ~/.config/shrex/common/common.sh" "$HOME/.zshrc" > \
		"$HOME/.zshrc.new"
	mv "$HOME/.zshrc.new" "$HOME/.zshrc"
	t_run "$repo/zenmoi" pull
	assert_rc 0 "pull of the structural change exits 0"
	assert_out "need a manual apply" "reports the manual apply"
	assert_grep "$repo/scripts/config/shrex.bash" \
		"source_part 'shell common settings'" \
		"keeps the generator script unchanged"
	t_run "$repo/zenmoi" status
	assert_out "local change" "the change stays visible"
}

test_push_and_sync () {
	stub_tool colorit
	stub_tool lynx
	t_run "$repo/zenmoi" install
	assert_rc 0 "install exits 0"
	# Keep a pristine copy of the config for the conflict resolution
	# below, the repo side of the test is modified in place.
	cp "$repo/configs/coloritrc" "$TEST_ROOT/coloritrc.pristine"

	# Push updates the installed files that did not change with the
	# zenrex changes.
	echo "# repo change" >> "$repo/configs/coloritrc"
	echo "\" repo change" >> "$repo/configs/nvim/colors.vim"
	t_run "$repo/zenmoi" status
	assert_out "zenrex change" "reports the changed repo sources"
	t_run "$repo/zenmoi" push
	assert_rc 0 "push exits 0"
	assert_out "Pushed configs/coloritrc to ~/.coloritrc" \
		"reports the pushed config"
	assert_grep "$HOME/.coloritrc" "# repo change" \
		"pushes the change to the installed file"
	assert_grep "$HOME/.vim/colors.vim" "repo change" \
		"pushes the change to the installed suite file"
	t_run "$repo/zenmoi" status
	assert_status_in_sync "the pushed files are in sync"
	t_run "$repo/zenmoi" repo
	assert_rc 0 "repo is empty after the push"
	assert_out "All installed files are in sync with zenrex." \
		"repo reports the pushed files in sync"
	t_run "$repo/zenmoi" home
	assert_rc 0 "home is empty after the push"
	assert_out "All installed files are in sync with zenrex." \
		"home reports the pushed files in sync"

	# Push does not touch files with local changes, the component
	# conflicts and is only reported.
	echo "# local tweak" >> "$HOME/.coloritrc"
	echo "# another repo change" >> "$repo/configs/coloritrc"
	t_run "$repo/zenmoi" push
	assert_rc 1 "push exits 1 on the conflict"
	assert_out "Conflict in ~/.coloritrc" "reports the conflict"
	assert_not_grep "$HOME/.coloritrc" "# another repo change" \
		"keeps the local change"

	# Sync reconciles both directions per component: resolve the
	# conflict by reverting the repo change to the pushed content and
	# making a local change on top of it, then a repo change of
	# another component syncs in the same run.
	cp "$TEST_ROOT/coloritrc.pristine" "$repo/configs/coloritrc"
	echo "# repo change" >> "$repo/configs/coloritrc"
	cp "$repo/configs/coloritrc" "$HOME/.coloritrc"
	echo "# local tweak" >> "$HOME/.coloritrc"
	echo "# repo change" >> "$repo/configs/lynxrc"
	t_run "$repo/zenmoi" sync
	assert_rc 0 "sync exits 0"
	assert_out "Applied ~/.coloritrc to configs/coloritrc" \
		"sync pulls the local change"
	assert_out "Pushed configs/lynxrc to ~/.lynxrc" \
		"sync pushes the zenrex change"
	assert_grep "$HOME/.lynxrc" "# repo change" \
		"sync writes the zenrex change to the installed file"
	t_run "$repo/zenmoi" status
	assert_status_in_sync "sync leaves everything in sync"

	# Sync restores a missing installed file from zenrex.
	rm "$HOME/.coloritrc"
	t_run "$repo/zenmoi" sync
	assert_rc 0 "sync exits 0"
	assert_out "Restored configs/coloritrc to ~/.coloritrc" \
		"sync restores the missing file"

	# Both sides of the same component changed: an unattended sync
	# reports the conflict and changes neither side.
	echo "# local edit 2" >> "$HOME/.coloritrc"
	echo "# repo edit 2" >> "$repo/configs/coloritrc"
	t_run "$repo/zenmoi" sync
	assert_rc 1 "sync exits 1 on the conflict"
	assert_out "run 'zenmoi reinstall'" "hints the reinstall"
	assert_out "git checkout -- configs/coloritrc" \
		"hints reverting the zenrex change"
	assert_grep "$HOME/.coloritrc" "# local edit 2" \
		"keeps the local change"
	assert_not_grep "$repo/configs/coloritrc" "# local edit 2" \
		"keeps the zenrex change"
	t_run "$repo/zenmoi" status
	assert_out "conflict" "status reports the conflict"
}

test_reinstall () {
	stub_tool colorit
	# A config that was not installed by zenmoi, e.g. an existing
	# gitconfig the user kept, is not touched by a reinstall.
	echo "# foreign gitconfig" > "$HOME/.gitconfig"
	t_run "$repo/zenmoi" install
	assert_rc 0 "install exits 0"
	assert_out "Skip: ~/.gitconfig already exists" \
		"skips the existing gitconfig"
	assert_not_grep "$(state_file)" '\.gitconfig' \
		"does not record the skipped gitconfig"

	# A reinstall discards the local changes: modified files are backed
	# up and restored from zenrex, unmodified ones are removed without
	# a backup and untracked configs are kept as they are.
	echo "# local tweak" >> "$HOME/.coloritrc"
	echo "# local tweak" >> "$HOME/.config/shrex/common/common.sh"
	echo "# local gitconfig tweak" >> "$HOME/.gitconfig"
	t_run "$repo/zenmoi" reinstall
	assert_rc 0 "reinstall exits 0"
	assert_out "Backed up ~/.coloritrc to" "backs up the modified file"
	assert_same "$HOME/.coloritrc" "$repo/configs/coloritrc" \
		"restores the modified file from zenrex"
	assert_same "$HOME/.config/shrex/common/common.sh" \
		"$repo/configs/shrex/common/common.sh" \
		"restores the modified config dir file"
	if ls "$HOME/.coloritrc.bak."* > /dev/null 2>&1; then
		t_ok "keeps the backup of the modified file"
	else
		t_fail "keeps the backup of the modified file"
	fi
	if ls "$HOME/.config/shrex/common/colors.sh.bak."* > /dev/null 2>&1; then
		t_fail "does not back up unmodified files"
	else
		t_ok "does not back up unmodified files"
	fi
	assert_grep "$HOME/.gitconfig" "# local gitconfig tweak" \
		"keeps the untracked config"
	if ls "$HOME/.gitconfig.bak."* > /dev/null 2>&1; then
		t_fail "does not back up the untracked config"
	else
		t_ok "does not back up the untracked config"
	fi
	t_run "$repo/zenmoi" status
	assert_status_in_sync "reinstall leaves everything in sync"
}

run_tests
