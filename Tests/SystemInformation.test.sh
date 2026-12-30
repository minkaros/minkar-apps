# SPDX-License-Identifier: BSD-2-Clause
# Copyright (c) 2026 The Minkar contributors
# Part of Minkar.
#
# System Information (Atlas, A8), as the reference's: the data types in a
# sidebar grouped under Hardware, Network and Software; the hardware
# overview is system_profiler's, each label beside its value; a category
# of several devices lists them above the chosen one's details; Command-R
# reads them again; closing its window quits it. What the right side
# shows is read with Command-C and pbpaste.

si_window() { guest '/usr/local/bin/wsctl windows' | awk '$NF == "SystemInformation" && $4 == "yes" && $3 == 0 { print $6 }'; }
si_shown() {
	guest_combo meta_l c > /dev/null; sleep 0.5
	guest pbpaste
}

guest "for i in \$(seq 30); do pgrep -x Dock >/dev/null && break; sleep 1; done; sleep 2
open -a /System/Applications/Utilities/SystemInformation.app
for i in \$(seq 30); do pgrep -f Contents/MacOS/SystemInformation\$ >/dev/null && break; sleep 0.5; done; sleep 4" > /dev/null
expect_eq "its window opens" "880x582" "$(si_window)"

# The overview: each of system_profiler's lines, its label then a tab and
# its value.
want=$(guest 'system_profiler SPHardwareDataType' | sed -n 's/^      \([^:]*\): \(.*\)$/\1:\t\2/p')
got=$(si_shown)
expect_eq "Hardware: system_profiler's overview" "Hardware Overview:" "$(printf '%s\n' "$got" | head -1)"
missing=$(printf '%s\n' "$want" | while IFS= read -r line; do
	printf '%s\n' "$got" | grep -qxF "$line" || printf '%s|' "$line"
done)
expect_eq "every line of it, label and value" "" "$missing"

# Down the sidebar: Audio, then Graphics/Displays, then PCI.
guest_keys down > /dev/null; sleep 1
expect_match "Audio: the audio device" '^Manufacturer:' "$(si_shown)"
guest_keys down down > /dev/null; sleep 1.5
got=$(si_shown)
expect_match "PCI: the first device's details" '^Type:	Host Bridge$' "$got"
expect_match "with its location" '^Location:	0:0:0$' "$got"

guest_combo meta_l r > /dev/null; sleep 2
expect_match "Command-R reads them again" '^Type:	Host Bridge$' "$(si_shown)"

guest_combo meta_l w > /dev/null; sleep 2
expect_eq "closing its window quits it" "" "$(guest 'pgrep -f Contents/MacOS/SystemInformation$')"
