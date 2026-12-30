# SPDX-License-Identifier: BSD-2-Clause
# Copyright (c) 2026 The Minkar contributors
# A two-page PDF, for Document Viewer's test: page 1 a red square and
# "Hello Minkar", page 2 "zebra crossing". Written by hand (Helvetica,
# one of the standard 14 fonts), with its cross-reference table.
import sys

def page_stream(text, red):
    s = ''
    if red:
        s += '1 0 0 rg 156 246 300 300 re f\n'
    s += '0 0 0 rg BT /F1 36 Tf 120 650 Td (%s) Tj ET\n' % text
    return s.encode()

objects = []
objects.append(b'<< /Type /Catalog /Pages 2 0 R >>')
objects.append(b'<< /Type /Pages /Kids [3 0 R 5 0 R] /Count 2 >>')
for i, (text, red) in enumerate((('Hello Minkar', True), ('zebra crossing', False))):
    content = 4 + 2 * i
    objects.append(('<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Resources << /Font << /F1 7 0 R >> >> '
                    '/Contents %d 0 R >>' % content).encode())
    stream = page_stream(text, red)
    objects.append(b'<< /Length %d >>\nstream\n' % len(stream) + stream + b'endstream')
objects.append(b'<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>')

out = bytearray(b'%PDF-1.4\n')
offsets = []
for n, body in enumerate(objects, 1):
    offsets.append(len(out))
    out += b'%d 0 obj\n' % n + body + b'\nendobj\n'
xref = len(out)
out += b'xref\n0 %d\n0000000000 65535 f \n' % (len(objects) + 1)
for o in offsets:
    out += b'%010d 00000 n \n' % o
out += b'trailer\n<< /Size %d /Root 1 0 R >>\nstartxref\n%d\n%%%%EOF\n' % (len(objects) + 1, xref)
open(sys.argv[1], 'wb').write(out)
