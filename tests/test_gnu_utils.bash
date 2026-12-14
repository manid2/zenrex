#!/usr/bin/env bash

# Tests that the utilities used by the scripts provide the required GNU
# behavior. On macOS this is provided by the GNU utilities from homebrew
# that scripts/tools/packages.bash links over the builtin BSD utilities, the
# builtin ones e.g. find do not support the used options.

# shellcheck disable=SC1090,SC1091,SC2154  # lib.bash defines repo and helpers
source "$(dirname "${BASH_SOURCE[0]}")/lib.bash"

# These tests verify the environment and not the installer, keep the real
# PATH: on macOS the GNU utilities are linked outside the minimal test
# PATH of the test environment e.g. in /usr/local/bin.
real_path="$PATH"

test_gnu_find () {
	export PATH="$real_path"
	# find_plugins of the shrex plugin loader uses find -printf.
	if find "$TEST_ROOT" -maxdepth 0 -printf "%p\n" > /dev/null 2>&1; then
		t_ok "find supports -printf"
	else
		t_fail "find supports -printf"
	fi
}

test_gnu_realpath () {
	export PATH="$real_path"
	# rel_target of the installers uses realpath --relative-to.
	mkdir -p "$TEST_ROOT/dir/target"
	if realpath --relative-to="$TEST_ROOT/dir" \
		"$TEST_ROOT/dir/target" > /dev/null 2>&1; then
		t_ok "realpath supports --relative-to"
	else
		t_fail "realpath supports --relative-to"
	fi
}

test_gnu_readlink () {
	export PATH="$real_path"
	# is_our_link of the installers uses readlink -f to resolve a link
	# fully, compare the resolved paths as e.g. /var is itself a link on
	# macOS.
	mkdir -p "$TEST_ROOT/dir"
	ln -s "$TEST_ROOT/dir" "$TEST_ROOT/link"
	if [ "$(readlink -f "$TEST_ROOT/link" 2> /dev/null)" = \
		"$(readlink -f "$TEST_ROOT/dir" 2> /dev/null)" ]; then
		t_ok "readlink resolves links fully with -f"
	else
		t_fail "readlink resolves links fully with -f"
	fi
}

test_gnu_sed () {
	export PATH="$real_path"
	# gcpx_ed uses sed -i without a backup suffix.
	echo "line" > "$TEST_ROOT/sed-test"
	if sed -i 's/line/changed/' "$TEST_ROOT/sed-test" 2> /dev/null; then
		t_ok "sed edits in place with -i and no suffix"
	else
		t_fail "sed edits in place with -i and no suffix"
	fi
	assert_grep "$TEST_ROOT/sed-test" 'changed' "sed -i changed the file"
}

test_gnu_install () {
	export PATH="$real_path"
	# setup.bash uses install -D to create leading directories.
	if install -D /dev/null "$TEST_ROOT/a/b/c" 2> /dev/null; then
		t_ok "install supports -D with leading directories"
	else
		t_fail "install supports -D with leading directories"
	fi
}

run_tests
