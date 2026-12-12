#!/usr/bin/env bash

# Run all zenrex tests, usage: bash tests/run.bash

cd "$(dirname "$0")/.." || exit 1

rc=0
for test_file in tests/test_*.bash; do
	echo "== $test_file"
	if bash "$test_file"; then
		:
	else
		rc=1
	fi
done

if [ "$rc" -eq 0 ]; then
	echo "ALL TESTS PASSED"
else
	echo "TESTS FAILED"
fi
exit "$rc"
