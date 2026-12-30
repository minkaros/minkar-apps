# SPDX-License-Identifier: BSD-2-Clause
# Copyright (c) 2026 The Minkar contributors
# Part of Minkar.
#
# What the tests check with. Sourced by run.sh, or by a harness that has
# these functions of its own (Tests/README.md).

PASSED=0
FAILED=0

ok() {
	PASSED=$((PASSED + 1))
	echo "  ok    $*"
}

fail() {
	FAILED=$((FAILED + 1))
	echo "  FAIL  $*"
}

# expect_eq "description" expected actual
expect_eq() {
	if [ "$2" = "$3" ]; then ok "$1"; else fail "$1 (expected '$2', got '$3')"; fi
}

# expect_match "description" regex text
expect_match() {
	if printf '%s\n' "$3" | grep -q -E -- "$2"; then
		ok "$1"
	else
		fail "$1 (no match for '$2' in: $(printf '%s' "$3" | head -c 300))"
	fi
}
