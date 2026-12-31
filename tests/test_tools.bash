#!/usr/bin/env bash
# shellcheck disable=SC2088  # the descriptions match the tilde shortening
# of the output messages on purpose

# Tests of the setup scripts in scripts/tools/.
# All tests run offline and mocked; no network, no real installs,
# no changes to the user's environment.

# shellcheck disable=SC1090,SC1091,SC2154  # lib.bash defines repo and helpers
source "$(dirname "${BASH_SOURCE[0]}")/lib.bash"

test_common_have () {
	source "$repo/scripts/tools/common.bash"
	stub_tool somecmd
	if have somecmd; then
		t_ok "have finds an available command"
	else
		t_fail "have finds an available command"
	fi
	if have nosuchcmd12345; then
		t_fail "have rejects a missing command"
	else
		t_ok "have rejects a missing command"
	fi
}

test_common_bin_dir () {
	source "$repo/scripts/tools/common.bash"
	if is_root; then
		t_fail "is_root is false for a non-root user"
	else
		t_ok "is_root is false for a non-root user"
	fi
	assert_eq "$(bin_dir)" "$HOME/.local/bin" "bin_dir is ~/.local/bin as a user"
}

test_common_install_bin () {
	source "$repo/scripts/tools/common.bash"
	printf '#!/bin/sh\nexit 0\n' > "$TEST_ROOT/src.sh"
	chmod +x "$TEST_ROOT/src.sh"
	t_run install_bin "$TEST_ROOT/src.sh"
	assert_rc 0 "install_bin exits 0"
	assert_file "$HOME/.local/bin/src.sh" "installs the executable into bin_dir"
	if [ -x "$HOME/.local/bin/src.sh" ]; then
		t_ok "keeps the executable bit"
	else
		t_fail "keeps the executable bit"
	fi
}

test_common_safe_link () {
	source "$repo/scripts/tools/common.bash"
	printf '#!/bin/sh\nexit 0\n' > "$TEST_ROOT/src.sh"
	chmod +x "$TEST_ROOT/src.sh"
	ensure_dir "$HOME/.local/bin"
	local dst="$HOME/.local/bin/mylink"
	safe_link "$TEST_ROOT/src.sh" "$dst"
	if [ -L "$dst" ]; then
		t_ok "creates a symlink when the destination is missing"
	else
		t_fail "creates a symlink when the destination is missing"
	fi
	# an existing regular file is not overwritten
	rm -f "$dst"
	echo "existing content" > "$dst"
	safe_link "$TEST_ROOT/src.sh" "$dst"
	if [ -f "$dst" ] && [ ! -L "$dst" ] && grep -q "existing content" "$dst"; then
		t_ok "does not overwrite an existing regular file"
	else
		t_fail "does not overwrite an existing regular file"
	fi
}

test_common_ensure_dir () {
	source "$repo/scripts/tools/common.bash"
	local dir="$HOME/.local/a/b/c"
	t_run ensure_dir "$dir"
	assert_rc 0 "ensure_dir exits 0"
	if [ -d "$dir" ]; then
		t_ok "creates a nested directory"
	else
		t_fail "creates a nested directory"
	fi
	t_run ensure_dir "$dir"
	assert_rc 0 "ensure_dir is idempotent"
}

test_common_os_and_arch () {
	source "$repo/scripts/tools/common.bash"
	assert_eq "$(os_name)" "$(uname -s | tr '[:upper:]' '[:lower:]')" "os_name reports the OS"
	assert_eq "$(arch_name)" "$(uname -m)" "arch_name reports the architecture"
}

test_common_install_if () {
	source "$repo/scripts/tools/common.bash"
	touch "$HOME/.present"
	t_run install_if "present" [ -f "$HOME/.present" ] -- touch "$HOME/.installed"
	assert_rc 0 "install_if returns 0 when skipped"
	assert_missing "$HOME/.installed" "does not run the install when present"

	rm -f "$HOME/.absent" "$HOME/.installed"
	t_run install_if "absent" [ -f "$HOME/.absent" ] -- touch "$HOME/.installed"
	assert_rc 0 "install_if returns 0 when installing"
	assert_file "$HOME/.installed" "runs the install when missing"

	t_run install_if "failing" [ -f "$HOME/.absent" ] -- false
	assert_rc 0 "install_if returns 0 even when the install command fails"
}

test_common_download_fails_fast () {
	source "$repo/scripts/tools/common.bash"
	# a downloader that fails immediately, so no network is attempted
	printf '#!/bin/sh\nexit 1\n' > "$TEST_ROOT/bin/curl"
	chmod +x "$TEST_ROOT/bin/curl"
	t_run download "https://example.com/x" "$TEST_ROOT/downloaded"
	assert_rc 1 "download returns 1 when the downloader fails"
}

test_downloads_unknown_option () {
	t_run bash "$repo/scripts/tools/downloads.bash" --bogus
	assert_rc 1 "downloads.bash rejects an unknown option"
	assert_out "Usage:" "prints the usage"
}

test_downloads_runs_without_network () {
	# make the downloader fail fast so no network is attempted
	printf '#!/bin/sh\nexit 1\n' > "$TEST_ROOT/bin/curl"
	chmod +x "$TEST_ROOT/bin/curl"
	t_run bash "$repo/scripts/tools/downloads.bash"
	assert_rc 0 "downloads.bash runs without crashing (rc 0)"
}

test_packages_runs_without_managers () {
	# Stub all package managers to fail fast: offline, no real installs,
	# no network. packages.bash must tolerate missing/failed managers.
	stub_tool brew
	stub_tool pipx
	stub_tool cargo
	stub_tool gem
	stub_tool go

	t_run bash "$repo/scripts/tools/packages.bash"
	assert_rc 0 "packages.bash runs without package managers"
}

test_sys_setup_installs_bins () {
	t_run bash "$repo/scripts/tools/sys_setup.bash"
	assert_rc 0 "sys_setup.bash exits 0"
	for bin in dictls gcpx_ed mktags qemuctl rpmlocal tmxr ysdo; do
		assert_file "$HOME/.local/bin/$bin" "installs $bin"
		if [ -x "$HOME/.local/bin/$bin" ]; then
			t_ok "$bin is executable"
		else
			t_fail "$bin is executable"
		fi
	done
}

test_sys_packages_requires_root () {
	t_run bash "$repo/scripts/tools/sys_packages.bash"
	assert_rc 1 "sys_packages.bash exits 1 as a non-root user"
	assert_out "Must be run as root user" "reports the root requirement"
}

# --- Performance tests ---

# Measure shell startup time (interactive shell, exit immediately).
test_shell_startup_perf () {
	local shell="${SHELL##*/}"
	local start end elapsed
	start="$(date +%s%N)"
	"$shell" -i -c exit < /dev/null 2>/dev/null
	end="$(date +%s%N)"
	elapsed=$(( (end - start) / 1000000 ))  # milliseconds
	assert_lt "$elapsed" 1000 \
		"shell ($shell) startup under 1 second (${elapsed}ms)"
}

# Measure shrex common.sh source time (the config loaded by every shell).
test_shrex_common_source_perf () {
	local start end elapsed
	start="$(date +%s%N)"
	bash -c "source '$repo/configs/shrex/common/common.sh'" < /dev/null 2>/dev/null
	end="$(date +%s%N)"
	elapsed=$(( (end - start) / 1000000 ))  # milliseconds
	assert_lt "$elapsed" 500 \
		"shrex common.sh source under 500ms (${elapsed}ms)"
}

# Measure shell prompt render time (one prompt display).
test_shell_prompt_perf () {
	local shell="${SHELL##*/}"
	local start end elapsed
	start="$(date +%s%N)"
	printf '' | "$shell" -i -c 'print -P "%#"' < /dev/null 2>/dev/null
	end="$(date +%s%N)"
	elapsed=$(( (end - start) / 1000000 ))  # milliseconds
	assert_lt "$elapsed" 500 \
		"shell ($shell) prompt render under 500ms (${elapsed}ms)"
}

# Measure vim startup time.
test_vim_startup_perf () {
	if ! command -v vim > /dev/null 2>&1; then
		t_ok "vim not available, skipping vim startup perf test"
		return
	fi
	local start end elapsed
	start="$(date +%s%N)"
	vim -c 'q' < /dev/null > /dev/null 2>&1
	end="$(date +%s%N)"
	elapsed=$(( (end - start) / 1000000 ))  # milliseconds
	assert_lt "$elapsed" 10000 \
		"vim startup under 10 seconds (${elapsed}ms)"
}

run_tests
