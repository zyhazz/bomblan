#!/usr/bin/env python3
"""Writes muos/bomblan.png. muOS draws app icons at their own size and tints
them, so this must be a 26x26 white shape on a transparent background."""
import math, os, struct, zlib
N, K = 26, 8  # size, samples per pixel side


def inside(x, y):
    d = math.hypot(x - 11, y - 15.5)
    if d < 9:  # body, with a cut-out highlight
        a = math.degrees(math.atan2(y - 15.5, x - 11))
        return not (4.8 < d < 6.6 and -175 < a < -105)
    # neck and fuse along the diagonal, then the spark
    u, v = (x - 11 - (y - 15.5)) / math.sqrt(2), (x - 11 + y - 15.5) / math.sqrt(2)
    if 8 < u < 11 and abs(v) < 3:
        return True
    if 10 < u < 13.5 and abs(v) < 0.9:
        return True
    sx, sy = abs(x - 21.8), abs(y - 4.7)
    return math.sqrt(sx) + math.sqrt(sy) < 1.95


raw = b""
for y in range(N):
    raw += b"\0"
    for x in range(N):
        n = sum(inside(x + (i + .5) / K, y + (j + .5) / K) for i in range(K) for j in range(K))
        raw += bytes((255, round(255 * n / K / K)))


def chunk(t, d):
    return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))


out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "muos", "bomblan.png")
with open(out, "wb") as f:  # 8-bit grey + alpha
    f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", N, N, 8, 4, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))
