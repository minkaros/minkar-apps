# SPDX-License-Identifier: BSD-2-Clause
# Copyright (c) 2026 The Minkar contributors
# Part of Minkar.
#
# Document Viewer (Atlas, A6b): a two-page PDF (two-pages-pdf.py) opened as
# from Files; page 1's red square on the screen; the sidebar's thumbnails;
# Select All and Copy give the document's text; a word found (searched for
# in capitals, copied as the document has it).

dv_tests=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
dv_window() { guest '/usr/local/bin/wsctl windows' | awk '$NF == "DocumentViewer" && $4 == "yes" && $3 == 0 { print $5, $6; exit }'; }
dv_copied() { guest_combo meta_l c > /dev/null; sleep 0.6; guest pbpaste; }
# dv_red POINT...: "red" when one of the points is
dv_red() {
	python3 -I "$dv_tests/pixels.py" "$WORK/dv.ppm" "$@" | tr ' ' '\n' |
	    awk -F, '$1 > 200 && $2 < 80 && $3 < 80 { r = 1 } { last = $0 } END { print r ? "red" : "not red, " last }'
}

python3 -I "$dv_tests/two-pages-pdf.py" "$WORK/viewer.pdf"
guest_put "$WORK/viewer.pdf" /tmp/viewer.pdf
guest 'chmod 644 /tmp/viewer.pdf; printf x | pbcopy
for i in $(seq 30); do pgrep -x Dock >/dev/null && break; sleep 1; done; sleep 1
open /tmp/viewer.pdf
for i in $(seq 30); do /usr/local/bin/wsctl windows | grep -q " DocumentViewer$" && break; sleep 0.5; done; sleep 4' > /dev/null

frame=$(dv_window); origin=${frame% *}; size=${frame#* }
x=${origin%,*}; y=${origin#*,}; w=${size%x*}
expect_eq "a PDF opened from Files opens in it" "760x662" "$size"
guest_screen "$WORK/dv.ppm" > /dev/null
# The page's middle, right of the 150-point sidebar.
expect_eq "page 1 drawn: its red square" "red" "$(dv_red $((x + 151 + (w - 151) / 2)),$((y + 22 + 300)))"
# The first thumbnail, at the top of the sidebar.
points=
for dy in $(seq 0 4 136); do
	for dx in $(seq -40 4 36); do points="$points $((x + 75 + dx)),$((y + 22 + dy))"; done
done
expect_eq "the sidebar's thumbnails: page 1's" "red" "$(dv_red $points)"

guest_combo meta_l a > /dev/null; sleep 0.5
got=$(dv_copied)
expect_match "Select All and Copy: page 1's text" 'Hello Minkar' "$got"
expect_match "and page 2's" 'zebra crossing' "$got"

guest_combo meta_l f > /dev/null; sleep 1
guest_type ZEBRA > /dev/null; guest_keys ret > /dev/null; sleep 1.5
guest_keys esc > /dev/null; sleep 0.8
expect_eq "found (any case), selected and copied as the document has it" "zebra" "$(dv_copied)"

guest_combo meta_l w > /dev/null; sleep 1
guest 'pkill -f Contents/MacOS/DocumentViewer$; rm -f /tmp/viewer.pdf' > /dev/null
