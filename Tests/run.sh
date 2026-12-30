#!/bin/bash
# SPDX-License-Identifier: BSD-2-Clause
# Copyright (c) 2026 The Minkar contributors
# Part of Minkar.
#
# run.sh DRIVER [APP...]: the apps' tests, on a running Minkar that DRIVER
# reaches (Tests/README.md). Without APP, all of them.
set -u
here=$(cd "$(dirname "$0")" && pwd)
[ $# -ge 1 ] || { echo "usage: run.sh DRIVER [APP...]" >&2; exit 2; }
source "$here/lib.sh"
source "$1" || exit 2
shift
for f in guest guest_keys guest_combo guest_type guest_pointer guest_screen guest_put guest_cc; do
	declare -F $f > /dev/null || { echo "run.sh: the driver has no $f" >&2; exit 2; }
done
WORK=$(mktemp -d) && trap 'rm -rf "$WORK"' EXIT || exit 1
[ $# -gt 0 ] || set -- $(cd "$here" && ls *.test.sh | sed 's/\.test\.sh$//')
for app; do
	echo "-- $app"
	source "$here/$app.test.sh"
done
echo "passed: $PASSED  failed: $FAILED"
[ "$FAILED" = 0 ]
