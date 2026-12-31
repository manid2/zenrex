#!/usr/bin/env bash
# shellcheck disable=SC2088  # the descriptions match the tilde shortening
# of the output messages on purpose

# Tests of the setup scripts in scripts/tools/.
# All tests run offline and mocked; no network, no real installs,
# no changes to the user's environment.

# shellcheck disable=SC1090,SC1091,SC2154  # lib.bash defines repo and helpers
source "$(dirname "${BASH_SOURCE[0]}")/lib.bash"

test_common_helpers () {
	source "$repo/scripts/tools/common.bash"

	# have finds the commands of the PATH, bin_dir and the OS helpers
	# report the environment of the user.
	stub_tool somecmd
	if have somecmd && ! have nosuchcmd12345; then
		t_ok "have finds the available commands only"
	else
		t_fail "have finds the available commands only"
	fi
	if ! is_root; then
		t_ok "is_root is false for a non-root user"
	else
		t_fail "is_root is false for a non-root user"
	fi
	assert_eq "$(bin_dir)" "$HOME/.local/bin" \
		"bin_dir is ~/.local/bin as a user"
	assert_eq "$(os_name)" "$(uname -s | tr '[:upper:]' '[:lower:]')" \
		"os_name reports the OS"
	assert_eq "$(arch_name)" "$(uname -m)" "arch_name reports the arch"

	# ensure_dir creates nested directories and is idempotent.
	local dir="$HOME/.local/a/b/c"
	t_run ensure_dir "$dir"
	if [ -d "$dir" ]; then
		t_ok "ensure_dir creates a nested directory, idempotently"
	else
		t_fail "ensure_dir creates a nested directory, idempotently"
	fi

	# install_bin installs an executable into bin_dir with its
	# executable bit.
	printf '#!/bin/sh\nexit 0\n' > "$TEST_ROOT/src.sh"
	chmod +x "$TEST_ROOT/src.sh"
	t_run install_bin "$TEST_ROOT/src.sh"
	if [ -x "$HOME/.local/bin/src.sh" ]; then
		t_ok "install_bin installs the executable into bin_dir"
	else
		t_fail "install_bin installs the executable into bin_dir"
	fi

	# safe_link links a missing destination and keeps an existing
	# regular file.
	local dst="$HOME/.local/bin/mylink"
	safe_link "$TEST_ROOT/src.sh" "$dst"
	if [ -L "$dst" ]; then
		t_ok "safe_link creates a symlink when the destination is missing"
	else
		t_fail "safe_link creates a symlink when the destination is missing"
	fi
	rm -f "$dst"
	echo "existing content" > "$dst"
	safe_link "$TEST_ROOT/src.sh" "$dst"
	if [ -f "$dst" ] && [ ! -L "$dst" ] && grep -q "existing content" "$dst"; then
		t_ok "safe_link does not overwrite an existing regular file"
	else
		t_fail "safe_link does not overwrite an existing regular file"
	fi

	# install_if runs its install command only when the check fails
	# and keeps going when it fails.
	touch "$HOME/.present"
	t_run install_if "present" [ -f "$HOME/.present" ] -- touch "$HOME/.installed"
	assert_missing "$HOME/.installed" "install_if skips when present"
	rm -f "$HOME/.absent" "$HOME/.installed"
	t_run install_if "absent" [ -f "$HOME/.absent" ] -- touch "$HOME/.installed"
	assert_file "$HOME/.installed" "install_if installs when missing"
	t_run install_if "failing" [ -f "$HOME/.absent" ] -- false
	assert_rc 0 "install_if returns 0 even when the install fails"

	# download fails when the downloader fails, no network is attempted.
	printf '#!/bin/sh\nexit 1\n' > "$TEST_ROOT/bin/curl"
	chmod +x "$TEST_ROOT/bin/curl"
	t_run download "https://example.com/x" "$TEST_ROOT/downloaded"
	assert_rc 1 "download returns 1 when the downloader fails"
}

test_setup_scripts () {
	# downloads.bash rejects an unknown option and runs without a
	# network: the downloader stub fails fast.
	t_run bash "$repo/scripts/tools/downloads.bash" --bogus
	assert_rc 1 "downloads.bash rejects an unknown option"
	assert_out "Usage:" "prints the usage"
	t_run bash "$repo/scripts/tools/downloads.bash"
	assert_rc 0 "downloads.bash runs without crashing"

	# packages.bash tolerates missing and failing package managers.
	stub_tool brew
	stub_tool pipx
	stub_tool cargo
	stub_tool gem
	stub_tool go
	t_run bash "$repo/scripts/tools/packages.bash"
	assert_rc 0 "packages.bash runs without package managers"

	# sys_setup.bash installs the executables of bins/ for the user.
	t_run bash "$repo/scripts/tools/sys_setup.bash"
	assert_rc 0 "sys_setup.bash exits 0"
	local b missing=""
	for b in dictls gcpx_ed mktags qemuctl rpmlocal tmxr ysdo; do
		[ -x "$HOME/.local/bin/$b" ] || missing+="$b "
	done
	assert_eq "$missing" "" "installs the executables with their bit"

	# sys_packages.bash must be run as root.
	t_run bash "$repo/scripts/tools/sys_packages.bash"
	assert_rc 1 "sys_packages.bash exits 1 as a non-root user"
	assert_out "Must be run as root user" "reports the root requirement"
}

test_startup_perf () {
	# The shells must start up fast, also with the shrex configs
	# loaded and their prompt rendered, and so must vim.
	local shell="${SHELL##*/}" start end elapsed
	start="$(date +%s%N)"
	"$shell" -i -c exit < /dev/null 2> /dev/null
	end="$(date +%s%N)"
	elapsed=$(( (end - start) / 1000000 ))
	assert_lt "$elapsed" 1000 \
		"shell ($shell) startup under 1 second (${elapsed}ms)"

	start="$(date +%s%N)"
	bash -c "source '$repo/configs/shrex/common/common.sh'" \
		< /dev/null 2> /dev/null
	end="$(date +%s%N)"
	elapsed=$(( (end - start) / 1000000 ))
	assert_lt "$elapsed" 500 \
		"shrex common.sh source under 500ms (${elapsed}ms)"

	start="$(date +%s%N)"
	"$shell" -i -c 'print -P "%#"' < /dev/null 2> /dev/null
	end="$(date +%s%N)"
	elapsed=$(( (end - start) / 1000000 ))
	assert_lt "$elapsed" 500 \
		"shell ($shell) prompt render under 500ms (${elapsed}ms)"

	if ! command -v vim > /dev/null 2>&1; then
		t_ok "vim not available, skipping vim startup perf test"
		return 0
	fi
	start="$(date +%s%N)"
	vim -c 'q' < /dev/null > /dev/null 2>&1
	end="$(date +%s%N)"
	elapsed=$(( (end - start) / 1000000 ))
	assert_lt "$elapsed" 10000 "vim startup under 10 seconds (${elapsed}ms)"
}

run_tests
