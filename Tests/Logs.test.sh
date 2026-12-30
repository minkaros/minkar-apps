# SPDX-License-Identifier: BSD-2-Clause
# Copyright (c) 2026 The Minkar contributors
# Part of Minkar.
#
# Logs (Atlas, A4): built from its sources with a test main into a
# bundle, then run in English and Spanish: an os_log message from a test
# program appears with its subsystem; the filters by subsystem, process,
# text and level; a crash report listed and read.

lg_tests=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
app_src=$lg_tests/../Logs
app=$WORK/Logs.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$app_src/Info.plist" "$app/Contents/"
cp -R "$app_src/en.lproj" "$app_src/es.lproj" "$app/Contents/Resources/"
if guest_cc "$WORK/logs-post" "$lg_tests/logs-post.c" 2> "$WORK/logs-post.cc.txt" &&
    guest_cc "$app/Contents/MacOS/Logs" "$lg_tests/logs.m" \
    "$app_src/LGWindowController.m" "$app_src/LGLogReader.m" -I"$app_src" \
    "$app_src/../AppsCommon/BarToolbar.m" -I"$app_src/../AppsCommon" \
    -fobjc-arc -framework Cocoa -lobjc 2> "$WORK/logs.cc.txt"; then
	ok "Logs builds"
	guest_put "$WORK/logs-post" /tmp/logs-post
	tar -C "$WORK" -cf "$WORK/Logs.tar" Logs.app
	guest_put "$WORK/Logs.tar" /tmp/Logs.tar
	guest 'rm -rf /tmp/Logs.app; tar -C /tmp -xf /tmp/Logs.tar'
	run() { guest "cd /tmp; timeout 90 /tmp/Logs.app/Contents/MacOS/Logs $1 2>/dev/null"; }

	out=$(run "")
	expect_match "nothing is read until Start" '^idle streaming=0 messages=0$' "$out"
	expect_match "the window" '^window Logs$' "$out"
	expect_match "a test program's messages appear, with their subsystem, category and process" \
	    '^found default=1 error=1 subsystem=org.minkar.test.logs category=check process=logs-post$' "$out"
	expect_match "the time of day to the millisecond; the message to the table's edge" '^columns time=1 fit=1$' "$out"
	expect_match "the filters by subsystem, process and text" '^filters subsystem=1 process=1 search=2$' "$out"
	expect_match "Errors and Faults keeps only those" '^errors only=1 has error=1 has default=0$' "$out"
	expect_match "a crash report is listed, newest first, and read" '^report listed=1 first=1 read=1$' "$out"

	out=$(run "-AppleLanguages '(es)'")
	expect_match "in Spanish: the window" '^window Registros$' "$out"
	expect_match "in Spanish: the messages appear" '^found default=1 error=1 ' "$out"
else
	fail "Logs builds ($(head -3 "$WORK/logs.cc.txt" "$WORK/logs-post.cc.txt"))"
fi
