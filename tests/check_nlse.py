#!/usr/bin/env python3
"""Check one NLSE v1 file written by the Ada core. Standard library only."""
import struct
import sys
import zlib

path = sys.argv[1]
data = open(path, "rb").read()
if data[:4] != b"NLSE":
    sys.exit("bad magic")
got = struct.unpack_from("<I", data, len(data) - 4)[0]
if (zlib.crc32(data[:-4]) & 0xFFFFFFFF) != got:
    sys.exit("bad checksum")
ver, flags = struct.unpack_from("<HH", data, 4)
if ver != 1 or flags != 0:
    sys.exit("bad header")
layer, dim, steps = struct.unpack_from("<III", data, 24)
if dim != 16 or steps < 1 or steps > 24:
    sys.exit("bad shape")
need = 36 + steps * (2 + 4 * dim) + 4
if len(data) != need:
    sys.exit("bad length")
p = 36
for _ in range(steps):
    (exp,) = struct.unpack_from("<h", data, p)
    if exp != 8:
        sys.exit("bad exponent")
    mant = struct.unpack_from("<%di" % dim, data, p + 2)
    for m in mant:
        if m < -(2**30) or m > 2**30:
            sys.exit("bad mantissa")
    p += 2 + 4 * dim
print("nlse ok layer=%d steps=%d" % (layer, steps))
