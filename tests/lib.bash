#!/usr/bin/env bash

# Helper functions for the zenrex tests, sourced by the test_*.bash files.
#
# The tests run the commands unattended i.e. with stdin from /dev/null, so
# the defaults are applied instead of asking the user questions.

# shellcheck disable=SC2034  # used by the sourcing test scripts
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

TEST_ROOT=""
TEST_OUT=""
TEST_RC=""
tests_run=0
tests_failed=0

# new_test_env [login_shell]: create an isolated environment with a
# deterministic command set. Tool stubs are added with stub_tool so that
# the config generation of a tool is only done when a test wants it.
new_test_env () {
	TEST_ROOT="$(mktemp -d)"
	mkdir -p "$TEST_ROOT/bin" "$TEST_ROOT/home"
	TEST_OUT="$TEST_ROOT/out.log"
	TEST_RC=""
	export HOME="$TEST_ROOT/home"
	export XDG_CONFIG_HOME="$HOME/.config"
	export XDG_DATA_HOME="$HOME/.local/share"
	export XDG_STATE_HOME="$HOME/.local/state"
	export SHELL="/bin/${1:-zsh}"
	# Base system commands only, so that tools like quilt or tmux are not
	# found unless a test adds a stub for them.
	export PATH="$TEST_ROOT/bin:/usr/bin:/bin"
	# Generator path overrides and preference presets must not leak
	# between the tests.
	unset BASHRC_PATH ZSHRC_PATH LYNXRC_PATH QUILTRC_PATH RIPGREPRC_PATH
	unset TMUX_CONF_PATH SSH_CONFIG_PATH GIT_CONFIG_GLOBAL
	unset ZENMOI_EDITOR ZENMOI_SHELL ZENMOI_SSH
}

# stub_tool <name>: add a command stub that is found as an installed tool.
stub_tool () {
	printf '#!/bin/sh\nexit 0\n' > "$TEST_ROOT/bin/$1"
	chmod +x "$TEST_ROOT/bin/$1"
}

# t_run <command...>: run a command unattended and record its exit code
# and output in the test log.
t_run () {
	if "$@" < /dev/null > "$TEST_OUT" 2>&1; then
		TEST_RC=0
	else
		TEST_RC=$?
	fi
}

t_ok () {
	tests_run=$((tests_run + 1))
	echo "  ok - $1"
}

t_fail () {
	tests_failed=$((tests_failed + 1))
	echo "  FAIL - $1"
	if [ -s "$TEST_OUT" ]; then
		sed 's/^/      | /' "$TEST_OUT"
	fi
}

# assert_rc <expected_rc> <description>: the last t_run exit code.
assert_rc () {
	if [ "$TEST_RC" = "$1" ]; then
		t_ok "$2"
	else
		t_fail "$2 (rc $TEST_RC, expected $1)"
	fi
}

# assert_out <pattern> <description>: the last t_run output matches.
assert_out () {
	if grep -q "$1" "$TEST_OUT"; then
		t_ok "$2"
	else
		t_fail "$2 (no match in output: $1)"
	fi
}

assert_eq () {
	if [ "$1" = "$2" ]; then
		t_ok "$3"
	else
		t_fail "$3 ($1 != $2)"
	fi
}

assert_lt () {
	if [ "$1" -lt "$2" ]; then
		t_ok "$3"
	else
		t_fail "$3 ($1 is not before $2)"
	fi
}

# assert_file <path> <description>: a regular file, not a symlink.
assert_file () {
	if [ -f "$1" ] && [ ! -L "$1" ]; then
		t_ok "$2"
	else
		t_fail "$2 (not a regular file: $1)"
	fi
}

# assert_link <path> <description>: a symlink with an existing target.
assert_link () {
	if [ -L "$1" ] && [ -e "$1" ]; then
		t_ok "$2"
	else
		t_fail "$2 (not a working link: $1)"
	fi
}

assert_missing () {
	if [ ! -e "$1" ] && [ ! -L "$1" ]; then
		t_ok "$2"
	else
		t_fail "$2 (unexpected path: $1)"
	fi
}

# assert_grep <file> <pattern> <description>
assert_grep () {
	if [ -f "$1" ] && grep -q "$2" "$1"; then
		t_ok "$3"
	else
		t_fail "$3 (no match in $1: $2)"
	fi
}

# assert_not_grep <file> <pattern> <description>
assert_not_grep () {
	if [ ! -f "$1" ] || ! grep -q "$2" "$1"; then
		t_ok "$3"
	else
		t_fail "$3 (unexpected match in $1: $2)"
	fi
}

# assert_empty_file <file> <description>: exists but has no content.
assert_empty_file () {
	if [ -f "$1" ] && [ ! -s "$1" ]; then
		t_ok "$2"
	else
		t_fail "$2 (not an empty file: $1)"
	fi
}

# cleanup_test_env removes the isolated environment.
cleanup_test_env () {
	if [ -n "$TEST_ROOT" ] && [ -d "$TEST_ROOT" ]; then
		chmod -R u+w "$TEST_ROOT" 2> /dev/null || true
		rm -rf "$TEST_ROOT"
	fi
	TEST_ROOT=""
}

# run_tests runs all test_ functions of the sourcing script, each in a
# fresh environment, and returns nonzero when an assertion failed.
run_tests () {
	local fn
	for fn in $(declare -F | awk '{ print $3 }' | grep '^test_' | sort); do
		echo "-- $fn"
		new_test_env ""
		"$fn"
		cleanup_test_env
	done
	echo "$tests_run assertions passed, $tests_failed failed"
	if [ "$tests_failed" -eq 0 ]; then
		return 0
	fi
	return 1
}
