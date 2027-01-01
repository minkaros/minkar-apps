# SPDX-License-Identifier: BSD-2-Clause
# Copyright (c) 2026 The Minkar contributors
# Part of Minkar.
#
# Text Editor (Atlas, A2): a file keeps its encoding, byte order mark and
# line endings; rich text is edited and saved as RTF, and a plain document
# made rich; two documents are tabs of one window, in its title bar.

te_windows() { guest '/usr/local/bin/wsctl windows' | awk '$NF == "TextEditor" && $3 == 0 { print $4, $5, $6 }'; }
te_hex() { guest "od -An -tx1 -v '$1' | tr -d ' \n'"; }
te_bytes() { printf "$1" | od -An -tx1 | tr -d ' \n'; }

guest 'for i in $(seq 30); do pgrep -x Dock >/dev/null && break; sleep 1; done; sleep 2
pkill -x TextEditor; defaults write -g AppleWindowTabbingMode manual' > /dev/null

# Each file is opened, an "x" typed at its start and saved: the bytes are the
# same but for the "x" in the file's encoding. Name, bytes, bytes after.
te_encoding() {
	guest "printf '$(echo "$2" | sed 's/../\\x&/g')' > /tmp/enc-$1.txt; open -a TextEditor /tmp/enc-$1.txt; sleep 5" > /dev/null
	guest_type 'x' > /dev/null; sleep 0.5
	guest_combo meta_l s > /dev/null; sleep 2
	expect_eq "$1: saved in its encoding, with its endings" "$3" "$(te_hex /tmp/enc-$1.txt)"
	guest_combo meta_l w > /dev/null; sleep 1
}
te_encoding utf8bom "efbbbf$(te_bytes 'uno\r\ndos\r\n')" "efbbbf78$(te_bytes 'uno\r\ndos\r\n')"
te_encoding utf16 fffe75006e006f000a00 fffe780075006e006f000a00
te_encoding latin1 "$(te_bytes 'a\361o\rfin\r')" "78$(te_bytes 'a\361o\rfin\r')"

# An RTF document keeps its bold word when it is edited and saved.
guest 'pkill -x TextEditor
printf "{\\\\rtf1\\\\ansi{\\\\fonttbl\\\\f0 Inter;}\\\\f0 Hola {\\\\b negrita} fin\\\\par}" > /tmp/doc.rtf
open -a TextEditor /tmp/doc.rtf; sleep 6' > /dev/null
guest_type 'x' > /dev/null; sleep 1
expect_eq "only the opened document (no new one besides)" 1 "$(te_windows | grep -c '^yes')"
guest_combo meta_l s > /dev/null; sleep 2
out=$(guest 'cat /tmp/doc.rtf')
expect_match "an RTF document is saved as RTF" '^\{\\rtf' "$out"
expect_match "with the text typed" 'xHola' "$out"
expect_match "and its bold word" '\\b[^0]*negrita' "$out"
expect_match "which ends with its group (\\b0 before fin)" '\\b0.*fin' "$out"
expect_eq "the typed text in the text's own size" "" "$(echo "$out" | grep -o '\\fs24 x')"
guest_combo meta_l w > /dev/null; sleep 1
guest 'open -a TextEditor /tmp/doc.rtf; sleep 4' > /dev/null
expect_match "it opens again" 'opened (/private)?/tmp/doc\.rtf \(RTF\)' \
    "$(guest 'log show --last 1m --info 2>/dev/null | grep -o "opened .*" | tail -1')"
guest_combo meta_l w > /dev/null; sleep 1

# A new plain document made rich (Shift-Command-T), saved by the panel.
guest_combo meta_l n > /dev/null; sleep 2
guest_type 'rico' > /dev/null; sleep 0.5
guest_combo meta_l shift t > /dev/null; sleep 1
guest_combo meta_l s > /dev/null; sleep 2
guest_combo meta_l a > /dev/null; guest_type 'rich' > /dev/null; sleep 0.3
guest_keys ret > /dev/null; sleep 2
expect_match "Make Rich Text: saved as RTF, with .rtf" '^\{\\rtf.*rico' "$(guest 'tr -d "\n" < /var/root/rich.rtf 2>&1')"

# Two documents with Prefer tabs: always: one window shown, the other tab
# behind it, and the window as high as with one (the tabs are in the title bar).
guest 'pkill -x TextEditor; sleep 1; defaults write -g AppleWindowTabbingMode always
printf "uno\n" > /tmp/te-uno.txt; printf "dos\n" > /tmp/te-dos.txt; open -a TextEditor /tmp/te-uno.txt; sleep 5' > /dev/null
one=$(te_windows | awk '$1 == "yes" { print $3 }')
guest 'open -a TextEditor /tmp/te-dos.txt; sleep 4' > /dev/null
expect_eq "two documents are two tabs of one window" "1 1" "$(te_windows | grep -c '^yes') $(te_windows | grep -c '^no')"
expect_eq "which keeps its size" "$one" "$(te_windows | awk '$1 == "yes" { print $3 }')"
expect_eq "no exception" "" "$(guest 'log show --last 4m 2>/dev/null | grep -a -i "TextEditor.*exception" | head -1')"

guest 'pkill -x TextEditor; defaults delete -g AppleWindowTabbingMode
rm -rf /tmp/enc-*.txt /tmp/doc.rtf /var/root/rich.rtf /tmp/te-uno.txt /tmp/te-dos.txt; true' > /dev/null
