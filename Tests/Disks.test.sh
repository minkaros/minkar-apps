# SPDX-License-Identifier: BSD-2-Clause
# Copyright (c) 2026 The Minkar contributors
# Part of Minkar.
#
# Disks (Atlas, A7), driven by its keys:
# File > New Blank Image (Command-N) makes an image and opens it, chosen
# in the sidebar; Erase (Shift-Command-E) empties it under a new name;
# Unmount and Mount (Shift-Command-U); Eject (Command-E); closing its
# window quits it.

dk_mounted() { guest "[ -d '/Volumes/$1' ] && mount | grep -c ' on /Volumes/$1 ' || echo 0" | tr -d ' '; }
dk_wait() {
	local i
	for i in $(seq 40); do [ "$(dk_mounted "$1")" = "$2" ] && return 0; sleep 0.5; done
	return 1
}

guest 'rm -f ~/Desktop/blank.dmg; for d in $(hdiutil info 2>/dev/null | awk "/blank|Clean/ { print \$1 }"); do hdiutil detach $d; done
for i in $(seq 30); do pgrep -x Dock >/dev/null && break; sleep 1; done; sleep 1
open -a /System/Applications/Utilities/Disks.app
for i in $(seq 30); do /usr/local/bin/wsctl windows | grep -q " Disks$" && break; sleep 0.5; done; sleep 3' > /dev/null
expect_eq "its window opens" "1" \
    "$(guest '/usr/local/bin/wsctl windows' | awk '$NF == "Disks" && $4 == "yes" && $3 == 0' | wc -l | tr -d ' ')"

# A blank image named in the save panel.
guest_combo meta_l n > /dev/null; sleep 2
guest_combo meta_l a > /dev/null; guest_type "blank.dmg" > /dev/null; sleep 0.3
guest_keys ret > /dev/null
dk_wait blank 1
expect_eq "New Blank Image: made and opened" "1" "$(dk_mounted blank)"
expect_eq "on the Desktop" "yes" "$(guest '[ -f ~/Desktop/blank.dmg ] && echo yes')"
guest 'echo data > /Volumes/blank/note.txt' > /dev/null
sleep 3

# Erased under a new name: the volume chosen (the image just opened).
guest_combo shift meta_l e > /dev/null; sleep 2
guest_combo meta_l a > /dev/null; guest_type "Clean" > /dev/null; sleep 0.3
guest_keys ret > /dev/null
dk_wait Clean 1
expect_eq "Erase: the volume renamed" "1" "$(dk_mounted Clean)"
expect_eq "and empty" "" "$(guest 'ls /Volumes/Clean 2>/dev/null')"
sleep 3

guest_combo shift meta_l u > /dev/null
dk_wait Clean 0
expect_eq "Unmount" "0" "$(dk_mounted Clean)"
sleep 3
guest_combo shift meta_l u > /dev/null
dk_wait Clean 1
expect_eq "and Mount again" "1" "$(dk_mounted Clean)"
sleep 3

guest_combo meta_l e > /dev/null
for i in $(seq 30); do guest 'hdiutil info 2>/dev/null' | grep -q blank.dmg || break; sleep 0.5; done
expect_eq "Eject: the image is gone" "0" "$(guest 'hdiutil info 2>/dev/null | grep -c blank.dmg')"
expect_eq "its volume too" "0" "$(dk_mounted Clean)"

guest_combo meta_l w > /dev/null; sleep 2
expect_eq "closing its window quits it" "" "$(guest 'pgrep -x Disks')"
guest 'rm -f ~/Desktop/blank.dmg' > /dev/null
