# SPDX-License-Identifier: BSD-2-Clause
# Copyright (c) 2026 The Minkar contributors
# Part of Minkar.
#
# Screenshot (Atlas, A5): Shift-Command-4 and a drag saves that region to
# the Desktop, its pixels the screen's; Escape gives up; Space and a click
# take a window; Shift-Command-5 shows the Screenshot bar, Return captures
# the whole screen and it goes, Escape closes it.

ss_tests=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
ss_pixels() { python3 -I "$ss_tests/pixels.py" "$@"; }
# The Screenshot bar on the screen (it takes a moment to start).
ss_bar() { guest '/usr/local/bin/wsctl windows' | awk '$NF == "Screenshot" && $4 == "yes" && $6 == "640x52" { print $6 }'; }
ss_wait_bar() { local i; for i in $(seq 30); do [ -n "$(ss_bar)" ] && return 0; sleep 0.5; done; return 1; }
ss_count() { guest 'ls ~/Desktop 2>/dev/null | grep -c "^Screenshot [0-9-]* at [0-9.]*\.png$"'; }
# ss_newest FILE: the last one saved, copied to FILE
ss_newest() { guest 'cat "$(ls -t ~/Desktop/Screenshot*.png | head -1)"' > "$1"; }
ss_at() { guest_pointer "$@" > /dev/null; sleep 0.15; }

guest 'rm -f ~/Desktop/Screenshot*; defaults delete com.apple.screencapture 2>/dev/null; open -R /System/Applications
for i in $(seq 30); do pgrep -x SystemUIServer >/dev/null && pgrep -x Files >/dev/null && break; sleep 1; done; sleep 3' > /dev/null

# A region: dragged from (300,200) to (500,350).
guest_combo shift meta_l 4 > /dev/null; sleep 2
ss_at 300 200; ss_at 300 200 1
for f in 1 2 3 4 5 6 7 8; do ss_at $((300 + 200 * f / 8)) $((200 + 150 * f / 8)) 1; done
ss_at 500 350 0; sleep 3
expect_eq "Shift-Command-4 and a drag: a screenshot on the Desktop" "1" "$(ss_count)"
ss_newest "$WORK/region.png"
expect_eq "the region's size" "200x150" "$(ss_pixels --size "$WORK/region.png")"
guest_screen "$WORK/ss.ppm" > /dev/null
expect_eq "its pixels the screen's" "$(ss_pixels "$WORK/ss.ppm" 400,275)" "$(ss_pixels "$WORK/region.png" 100,75)"

guest_combo shift meta_l 4 > /dev/null; sleep 2
guest_keys esc > /dev/null; sleep 2
expect_eq "Escape gives up: no file" "1" "$(ss_count)"
expect_eq "and the selection is gone" "" "$(guest 'pgrep -x screencapture')"

# A window: Files' (its frame from the window server), with Space.
frame=$(guest '/usr/local/bin/wsctl windows' | awk '$3 == 0 && $4 == "yes" && $NF == "Files" { print $5, $6; exit }')
origin=${frame% *}; size=${frame#* }
x=$((${origin%,*} + 200)); y=$((${origin#*,} + 200))
guest_combo shift meta_l 4 > /dev/null; sleep 2
guest_keys spc > /dev/null; sleep 1
ss_at $x $y; sleep 0.5
ss_at $x $y 1; ss_at $x $y 0; sleep 3
expect_eq "Space and a click: the window" "2" "$(ss_count)"
ss_newest "$WORK/window.png"
expect_eq "its size the window's ($size)" "$size" "$(ss_pixels --size "$WORK/window.png")"

# Shift-Command-5: the bar; Return captures the whole screen.
guest_combo shift meta_l 5 > /dev/null; ss_wait_bar; sleep 1
expect_eq "Shift-Command-5 shows the Screenshot bar" "640x52" "$(ss_bar)"
guest_keys ret > /dev/null; sleep 4
expect_eq "Return: the whole screen" "3" "$(ss_count)"
ss_newest "$WORK/screen.png"
expect_eq "of the display's size" "$(guest '/usr/local/bin/wsctl displays' | awk 'NR == 1 { print $3 }')" \
    "$(ss_pixels --size "$WORK/screen.png")"
expect_eq "and the bar goes" "" "$(guest 'pgrep -f Contents/MacOS/Screenshot$')"
guest_combo shift meta_l 5 > /dev/null; ss_wait_bar; sleep 1
guest_keys esc > /dev/null; sleep 2
expect_eq "Escape closes the bar, nothing captured" "3 " \
    "$(ss_count) $(guest 'pgrep -f Contents/MacOS/Screenshot$')"
guest 'rm -f ~/Desktop/Screenshot*' > /dev/null
