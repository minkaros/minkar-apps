#!/usr/bin/env python3
# SPDX-License-Identifier: BSD-2-Clause
# Copyright (c) 2026 The Minkar contributors
# Part of Minkar.
"""The colours of a picture's pixels.

pixels.py FILE X,Y...    "r,g,b" for each point, from the top left
pixels.py --size FILE    WIDTHxHEIGHT

FILE is a binary PPM, or a PNG of 8 bits a component, RGB or RGBA, not
interlaced.
"""
import struct
import sys
import zlib


def ppm(data):
    fields = data.split(None, 4)
    w, h = int(fields[1]), int(fields[2])
    return w, h, 3, data[len(data) - w * h * 3:]


def png(data):
    pos, idat = 8, b''
    while pos < len(data):
        n, kind = struct.unpack('>I4s', data[pos:pos + 8])
        body = data[pos + 8:pos + 8 + n]
        if kind == b'IHDR':
            w, h, depth, colour, _, _, interlaced = struct.unpack('>IIBBBBB', body)
            if depth != 8 or colour not in (2, 6) or interlaced:
                sys.exit('pixels.py: a PNG of another kind')
        elif kind == b'IDAT':
            idat += body
        pos += 12 + n
    size = 4 if colour == 6 else 3
    raw, stride = zlib.decompress(idat), w * size
    rows, above = [], bytes(stride)
    for y in range(h):
        kind, line = raw[y * (stride + 1)], bytearray(raw[y * (stride + 1) + 1:(y + 1) * (stride + 1)])
        for i in range(stride):
            a = line[i - size] if i >= size else 0
            b, c = above[i], above[i - size] if i >= size else 0
            if kind == 1:
                line[i] = (line[i] + a) & 255
            elif kind == 2:
                line[i] = (line[i] + b) & 255
            elif kind == 3:
                line[i] = (line[i] + (a + b) // 2) & 255
            elif kind == 4:
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                line[i] = (line[i] + (a if pa <= pb and pa <= pc else b if pb <= pc else c)) & 255
        above = bytes(line)
        rows.append(above)
    return w, h, size, b''.join(rows)


args = sys.argv[1:]
only_size = args[:1] == ['--size']
args = args[only_size:]
if not args:
    sys.exit(__doc__)
with open(args[0], 'rb') as f:
    data = f.read()
if only_size and data[:4] == b'\x89PNG':
    print('%dx%d' % struct.unpack('>II', data[16:24]))
    sys.exit()
w, h, size, pixels = png(data) if data[:4] == b'\x89PNG' else ppm(data)
if only_size:
    print('%dx%d' % (w, h))
    sys.exit()
out = []
for point in args[1:]:
    x, y = map(int, point.split(','))
    out.append('%d,%d,%d' % tuple(pixels[(y * w + x) * size:(y * w + x) * size + 3]))
print(' '.join(out))
