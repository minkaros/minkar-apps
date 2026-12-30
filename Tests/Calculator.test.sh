# SPDX-License-Identifier: BSD-2-Clause
# Copyright (c) 2026 The Minkar contributors
# Part of Minkar.
#
# Calculator (Atlas, A9): its engine alone (built with a test main:
# precedence, repeated =, percent, functions, the programmer's 64 bits, the
# paper tape's lines); then the app installed, driven by the keyboard in its
# three modes, each result copied with Command-C and read with pbpaste.

calc_here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
if guest_cc "$WORK/calculator-engine" "$calc_here/calculator-engine.m" "$calc_here/../Calculator/CLEngine.m" \
    -I"$calc_here/../Calculator" -fobjc-arc -framework Foundation -lobjc 2> "$WORK/calculator-engine.cc.txt"; then
	guest_put "$WORK/calculator-engine" /tmp/calculator-engine
	out=$(guest 'LANG=en_US.UTF-8 /tmp/calculator-engine 2>&1')
	expect_eq "the engine's checks all pass" "" "$(printf '%s\n' "$out" | grep -v '^ok ')"
	expect_eq "and there are 64 of them" "64" "$(printf '%s\n' "$out" | grep -c '^ok ')"
else
	fail "the engine's test builds ($(head -3 "$WORK/calculator-engine.cc.txt"))"
fi

# The calculator's window (the paper tape's is 227x348).
windows() { guest '/usr/local/bin/wsctl windows' | awk '$NF == "Calculator" && $4 == "yes" && $3 == 0 && $6 != "227x348" { print $6 }'; }
# Keys typed, then the display copied.
calc() {
	guest_type "$1" > /dev/null; sleep 0.5
	guest_combo meta_l c > /dev/null; sleep 0.5
	guest pbpaste
}

guest "for i in \$(seq 30); do pgrep -x Dock >/dev/null && break; sleep 1; done; sleep 2
defaults delete org.minkar.Calculator 2>/dev/null; defaults write org.minkar.Calculator ProgrammerBase -int 16
open -a /System/Applications/Calculator.app; for i in \$(seq 20); do pgrep -x Calculator >/dev/null && break; sleep 0.5; done; sleep 3" > /dev/null
expect_eq "it opens in Basic, with its 36-point bar" "232x352" "$(windows)"
expect_eq "2 + 3 x 4 is 14" "14" "$(calc '2+3*4=')"
expect_eq "= again repeats x 4" "56" "$(calc '=')"
guest_keys esc > /dev/null; sleep 0.3
expect_eq "Escape clears it" "0" "$(calc '')"
expect_eq "50 + 10% is 55" "55" "$(calc '50+10%=')"
guest 'printf 42 | pbcopy'
guest_combo meta_l v > /dev/null; sleep 0.3
expect_eq "a number pasted" "84" "$(calc '*2=')"

guest_combo meta_l 2 > /dev/null; sleep 1.5
expect_eq "Command-2: Scientific" "574x352" "$(windows)"
guest_keys esc esc > /dev/null
expect_eq "parentheses" "20" "$(calc '(2+3)*4=')"
expect_eq "x^y" "1024" "$(calc '2^10=')"
expect_eq "x!" "120" "$(calc '5!')"

guest_combo meta_l 3 > /dev/null; sleep 1.5
expect_eq "Command-3: Programmer" "398x486" "$(windows)"
guest_keys esc > /dev/null
expect_eq "hexadecimal" "0x100" "$(calc 'ff+1=')"
expect_eq "AND" "0x30" "$(calc 'f0&3c=')"

guest_combo meta_l t > /dev/null; sleep 1
expect_eq "Command-T shows the paper tape" "1" \
    "$(guest '/usr/local/bin/wsctl windows' | awk '$NF == "Calculator" && $4 == "yes" && $6 == "227x348"' | wc -l | tr -d ' ')"
guest_combo meta_l 1 > /dev/null; sleep 1
expect_eq "Command-1: Basic again" "232x352" "$(windows)"
expect_eq "the mode is kept" "0" "$(guest 'defaults read org.minkar.Calculator ViewMode')"

# Closing its window quits it (the tape hidden first:
# it is the key window).
guest_combo meta_l t > /dev/null; sleep 1
guest_combo meta_l w > /dev/null; sleep 2
expect_eq "closing its window quits it" "" "$(guest 'pgrep -x Calculator')"
guest 'defaults delete org.minkar.Calculator' > /dev/null 2>&1
