"""Reads, writes and compares PNG pictures with Python alone (8 bits a channel, as games write them)."""
import struct
import zlib

CHANNELS = {0: 1, 2: 3, 4: 2, 6: 4}


def read(data):
    """bytes of a PNG -> (width, height, rows of RGB bytes)"""
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError("this isn't a PNG picture")
    at, packed, head = 8, b"", None
    while at + 8 <= len(data):
        size, kind = struct.unpack(">I4s", data[at:at + 8])
        body = data[at + 8:at + 8 + size]
        if kind == b"IHDR":
            head = struct.unpack(">IIBBBBB", body)
        elif kind == b"IDAT":
            packed += body
        at += 12 + size
    if head is None or head[2] != 8 or head[3] not in CHANNELS or head[6]:
        raise ValueError("this kind of PNG can't be read: save it with 8 bits a channel and without a palette")
    w, h, n = head[0], head[1], CHANNELS[head[3]]
    raw, line = zlib.decompress(packed), w * n
    rows, before = [], bytearray(line)
    for y in range(h):
        start = y * (line + 1)
        how, row = raw[start], bytearray(raw[start + 1:start + 1 + line])
        if how == 1:
            for c in range(n):
                v = 0
                for i in range(c, line, n):
                    v = row[i] = (row[i] + v) & 255
        elif how == 2:
            row = bytearray([(a + b) & 255 for a, b in zip(row, before)])
        elif how == 3:
            for i in range(line):
                row[i] = (row[i] + (((row[i - n] if i >= n else 0) + before[i]) >> 1)) & 255
        elif how == 4:
            for i in range(line):
                a, b, c = (row[i - n], before[i], before[i - n]) if i >= n else (0, before[i], 0)
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                row[i] = (row[i] + (a if pa <= pb and pa <= pc else b if pb <= pc else c)) & 255
        before = row
        if n >= 3:
            rgb = bytearray(w * 3)
            for c in range(3):
                rgb[c::3] = row[c::n]
        else:
            rgb = bytearray(w * 3)
            for c in range(3):
                rgb[c::3] = row[0::n]
        rows.append(bytes(rgb))
    return w, h, rows


def write(w, h, rows):
    """rows of RGB bytes -> bytes of a PNG"""
    def part(kind, body):
        return struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body))
    raw = b"".join(b"\0" + bytes(r) for r in rows)
    return b"\x89PNG\r\n\x1a\n" + part(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + part(b"IDAT", zlib.compress(raw, 6)) + part(b"IEND", b"")


def compare(a, b, tolerance=16, ignore=()):
    """Compares two pictures (from read). tolerance: how far each colour may be off, 0 to 255. ignore: boxes (x, y, w, h).
    -> (share of pixels that differ 0..1, rows of a picture that shows them in red)"""
    if a[:2] != b[:2]:
        raise ValueError("the pictures have different sizes: %dx%d and %dx%d" % (a[0], a[1], b[0], b[1]))
    w, h = a[:2]
    wrong, out = 0, []
    for y in range(h):
        p, q = a[2][y], b[2][y]
        row = bytearray(v >> 2 for v in p)
        if p != q:
            skip = [(x, x + bw) for x, by, bw, bh in ignore if by <= y < by + bh]
            for x in {i // 3 for i in range(w * 3) if p[i] != q[i] and abs(p[i] - q[i]) > tolerance}:
                if any(s <= x < e for s, e in skip):
                    continue
                wrong += 1
                row[x * 3:x * 3 + 3] = b"\xff\x20\x20"
        out.append(bytes(row))
    return wrong / float(max(1, w * h)), out
