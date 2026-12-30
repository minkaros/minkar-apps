# SPDX-License-Identifier: BSD-2-Clause
# Copyright (c) 2026 The Minkar contributors
# Part of Minkar.
#
# Archive Manager (Atlas, A10): an archive opened from Files (open,
# LaunchServices' default for it) is expanded beside itself: one item keeps
# its name, several go into a folder named after the archive, a name taken
# gets a number; zip, tar.gz, tar.xz, gz, bz2 and xz; the archive stays;
# opened only to expand, it quits when done. The archives are made on the
# host by tar, gzip, bzip2, xz and Python's zipfile.

src=$WORK/am
rm -rf "$src"
mkdir -p "$src/src/sub" "$src/multi" "$src/out"
printf 'uno\n' > "$src/src/a.txt"
printf 'dos\n' > "$src/src/sub/b.txt"
printf 'tres\n' > "$src/multi/c.txt"
printf 'cuatro\n' > "$src/multi/d.txt"
made=1
python3 -I - "$src" <<'EOF2' || made=0
import os, sys, zipfile
root = sys.argv[1]
with zipfile.ZipFile(os.path.join(root, 'out', 'one.zip'), 'w', zipfile.ZIP_DEFLATED) as z:
    for name in ('src/', 'src/a.txt', 'src/sub/', 'src/sub/b.txt'):
        z.write(os.path.join(root, name), name)
EOF2
tar -C "$src/multi" -czf "$src/out/multi.tar.gz" c.txt d.txt || made=0
tar -C "$src/multi" -cJf "$src/out/pair.tar.xz" c.txt d.txt || made=0
printf 'cinco\n' | gzip -c > "$src/out/note.txt.gz" || made=0
printf 'seis\n' | bzip2 -c > "$src/out/note2.txt.bz2" || made=0
printf 'siete\n' | xz -c > "$src/out/data.txt.xz" || made=0
expect_eq "the host makes the six archives" "1" "$made"
# .xz's own cases: two streams with padding between and after them, one
# over a megabyte with several blocks, an empty one's, and two that are not
# whole: cut short, and with bytes after its end.
python3 -I - "$src/out" <<'EOF2' || fail "the host makes the .xz cases"
import lzma, os, subprocess, sys
out = sys.argv[1]
w = lambda n, b: open(os.path.join(out, n), 'wb').write(b)
a, b = lzma.compress(b'ocho\n'), lzma.compress(b'nueve\n', check=lzma.CHECK_SHA256)
w('two.txt.xz', a + b'\0' * 8 + b + b'\0' * 4)
big = b''.join(b'%d\n' % (i * 2654435761 % 4294967296) for i in range(400000))
w('big.txt', big)
subprocess.run(['xz', '-k', '-T4', '--block-size=1MiB', os.path.join(out, 'big.txt')], check=True)
os.rename(os.path.join(out, 'big.txt'), os.path.join(out, 'big.want'))
w('none.txt.xz', lzma.compress(b''))
w('cut.txt.xz', a[:-10])
w('junk.txt.xz', a + b'junk')
EOF2
tar -C "$src/out" -cf "$WORK/am.tar" .
guest_put "$WORK/am.tar" /tmp/am.tar
guest 'rm -rf /tmp/am; mkdir -p /tmp/am; tar -C /tmp/am -xf /tmp/am.tar; chmod -R a+rwX /tmp/am
for i in $(seq 30); do pgrep -x Dock >/dev/null && break; sleep 1; done; sleep 1' > /dev/null

# Each opened as from Files, and waited for.
expand() {
	guest "open /tmp/am/$1; for i in \$(seq 40); do [ -e '/tmp/am/$2' ] && break; sleep 0.5; done; sleep 1"
}
expand one.zip src
expect_eq "zip: one folder keeps its name, with what it held" "uno|dos" \
    "$(guest 'cat /tmp/am/src/a.txt /tmp/am/src/sub/b.txt' | tr '\n' '|' | sed 's/|$//')"
expand multi.tar.gz multi
expect_eq "tar.gz: several items into a folder named after it" "c.txt d.txt" \
    "$(guest 'ls /tmp/am/multi' | tr '\n' ' ' | sed 's/ $//')"
expand pair.tar.xz pair
expect_eq "tar.xz" "tres|cuatro" "$(guest 'cat /tmp/am/pair/c.txt /tmp/am/pair/d.txt' | tr '\n' '|' | sed 's/|$//')"
expand note.txt.gz note.txt
expect_eq "gz: the file it holds" "cinco" "$(guest 'cat /tmp/am/note.txt')"
expand note2.txt.bz2 note2.txt
expect_eq "bz2" "seis" "$(guest 'cat /tmp/am/note2.txt')"
expand data.txt.xz data.txt
expect_eq "xz, through the system library" "siete" "$(guest 'cat /tmp/am/data.txt')"
expand two.txt.xz two.txt
expect_eq "xz of two streams, with padding" "ocho|nueve" "$(guest 'cat /tmp/am/two.txt' | tr '\n' '|' | sed 's/|$//')"
expand big.txt.xz big.txt
expect_eq "xz of several blocks and megabytes" "same" "$(guest 'cmp /tmp/am/big.txt /tmp/am/big.want && echo same')"
expand none.txt.xz none.txt
expect_eq "xz of an empty file" "0" "$(guest 'wc -c < /tmp/am/none.txt' | tr -d ' ')"
for bad in cut junk; do
	guest "open /tmp/am/$bad.txt.xz; sleep 4; killall ArchiveManager; rm -f /tmp/am/$bad.txt.xz" > /dev/null 2>&1
	expect_eq "xz $bad: refused, nothing left" "" "$(guest "ls -a /tmp/am | grep -v want | grep -E '^\.?$bad'")"
done
guest 'rm -f /tmp/am/two.txt.xz /tmp/am/big.txt.xz /tmp/am/none.txt.xz' > /dev/null
expand one.zip "src 2"
expect_eq "expanded again: its name numbered" "uno" "$(guest "cat '/tmp/am/src 2/a.txt'")"
expect_eq "the archives stay, no scratch folder left" "6 0" \
    "$(guest 'ls /tmp/am | grep -cE "\.(zip|gz|xz|bz2)$"; ls -a /tmp/am | grep -c expanding' | tr '\n' ' ' | sed 's/ $//')"
sleep 2
expect_eq "opened only to expand, it quits when done" "" \
    "$(guest 'pgrep -f Contents/MacOS/ArchiveManager$')"
guest 'rm -rf /tmp/am /tmp/am.tar' > /dev/null
