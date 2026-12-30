# SPDX-License-Identifier: BSD-2-Clause
# Copyright (c) 2026 The Minkar contributors
# Part of Minkar.
#
# System Monitor (Atlas, A3): built from its sources with a
# test main into a bundle, then run in English and Spanish: a test
# process appears with its PID and is ended from the app (Force Quit and
# Quit), the search and the sorting, the network tab, the system's totals.

sm_tests=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
app_src=$sm_tests/../SystemMonitor
app=$WORK/SystemMonitor.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$app_src/Info.plist" "$app/Contents/"
cp -R "$app_src/en.lproj" "$app_src/es.lproj" "$app/Contents/Resources/"
if guest_cc "$app/Contents/MacOS/SystemMonitor" "$sm_tests/system-monitor.m" \
    "$app_src/SMWindowController.m" "$app_src/SMSampler.m" "$app_src/SMGraphView.m" -I"$app_src" \
    "$app_src/../AppsCommon/BarToolbar.m" -I"$app_src/../AppsCommon" \
    -fobjc-arc -framework Cocoa -lobjc 2> "$WORK/system-monitor.cc.txt"; then
	ok "System Monitor builds"
	tar -C "$WORK" -cf "$WORK/SystemMonitor.tar" SystemMonitor.app
	guest_put "$WORK/SystemMonitor.tar" /tmp/SystemMonitor.tar
	guest 'rm -rf /tmp/SystemMonitor.app; tar -C /tmp -xf /tmp/SystemMonitor.tar'
	run() { guest "cd /tmp; timeout 60 /tmp/SystemMonitor.app/Contents/MacOS/SystemMonitor $1 2>/dev/null"; }

	out=$(run "")
	expect_match "the window and the CPU tab's columns" \
	    '^window System Monitor columns Process Name,% CPU,CPU Time,Threads,PID,User$' "$out"
	expect_match "a test process is listed with its PID, name and user" '^found pid=[1-9][0-9]* name=sleep user=root$' "$out"
	expect_match "the search keeps the processes whose names have it" '^search rows>0=1 all=1 has=1$' "$out"
	expect_match "it sorts by PID and by memory" '^sorted pid=1 memory=1$' "$out"
	expect_match "the system's totals" '^system processors>0=1 memory>0=1 used>0=1 processes>5=1$' "$out"
	expect_match "memory used is less than all of it; files' cache apart" '^memory used<physical=1 cached>0=1$' "$out"
	expect_match "every column in sight, the name the widest" '^columns fit=1 name>=220=1$' "$out"
	expect_match "the history: a point a sample, none for sorting, searching or a tab" \
	    '^history steady=1 sampled=1 memory=1$' "$out"
	expect_match "it samples every two seconds unless asked" '^interval default=2$' "$out"
	expect_match "every five seconds, kept; another value is two" '^interval five=5 kept=5 odd=2$' "$out"
	expect_match "the filters: my processes, windowed ones, all" '^filter mine=1 windowed<all=1 all=1$' "$out"
	expect_match "the network tab lists the interfaces" '^network interfaces>0=1 lo0=1$' "$out"
	expect_match "Force Quit is sent" '^force quit sent=1$' "$out"
	expect_match "and ends it (SIGKILL); it is gone from the table" '^ended signal=9 gone=1$' "$out"
	expect_match "Quit ends a process with SIGTERM" '^quit signal=15$' "$out"

	out=$(run "-AppleLanguages '(es)'")
	expect_match "in Spanish: the window and the columns" \
	    '^window Monitor del sistema columns Nombre del proceso,% CPU,Tiempo de CPU,Hilos,PID,Usuario$' "$out"
	expect_match "in Spanish: a test process is listed" '^found pid=[1-9][0-9]* name=sleep user=root$' "$out"
else
	fail "System Monitor builds ($(head -3 "$WORK/system-monitor.cc.txt"))"
fi
