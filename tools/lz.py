"""The package's packing, as tools/unlz.s unpacks it at boot.

    pack(data) -> bytes        unpack(packed, length) -> bytes   (the same as unlz.s, for checks)

A stream of bytes with the control bits among them: a control byte is taken where the first of
its bits is needed, and gives its bits high first. An item is
  bit 0: a literal, the next byte;
  bit 1: a match: G(high) the byte `low` G(length - 1), where distance - 1 = (high - 1) << 8 | low:
         `length` bytes (2 and up) copied from `distance` (1-32512) back in what is already unpacked.
G(n), n >= 1, is n's bits below its top one, each after a 1 bit, then a 0 bit: 1 is `0`, 2 is `1 0 0`,
3 is `1 1 0`, 5 is `1 0 1 1 0`. So a near, short match is cheap (11 bits for two bytes at most 256
back) and the whole package is in reach, which the first packing (a match of 3-18 bytes at most 4096
back in two bytes) was not: its modules are alike, and further apart than that.
The parse is the cheapest one for these costs (worked back from the end), not a greedy one.
A package is packed once: the result is kept in out/ by the package's hash.
"""
import hashlib
import os

MIN, FAR = 2, 127 << 8          # the shortest match; the distances end below FAR
CACHE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "out")
VERSION = b"lz2"


def _g(n):
    return 2 * (n.bit_length() - 1) + 1


def _matches(data):
    """For every position, the longest match in each class of distance (a class: one cost)."""
    n = len(data)
    short, long_ = {}, {}       # the positions of every 2 bytes (the nearest ones), of every 4 bytes
    out = []
    for i in range(n):
        best = {}
        for table, width, most in ((short, 2, 48), (long_, 4, 400)):
            key = data[i:i + width]
            if len(key) < width:
                continue
            seen = table.setdefault(key, [])
            for j in seen[:-most - 1:-1]:
                d = i - j
                if d > FAR:
                    break
                k = width
                while i + k < n and data[j + k] == data[i + k]:
                    k += 1
                c = ((d - 1) >> 8).bit_length() if d > 256 else 0      # the class: G(high)'s length
                if k > best.get(c, (0, 0))[0]:
                    best[c] = (k, d)
            seen.append(i)
        out.append(sorted(best.values()))
    return out


def _parse(data):
    """The cheapest items: [(length, distance)] with length 1 for a literal."""
    n = len(data)
    matches = _matches(data)
    cost = [0] * (n + 1)
    step = [None] * n
    for i in range(n - 1, -1, -1):
        c, s = 9 + cost[i + 1], (1, 0)
        for longest, d in matches[i]:
            base = 1 + _g(((d - 1) >> 8) + 1) + 8
            lengths = range(MIN, longest + 1) if longest <= 40 else \
                list(range(MIN, 33)) + list(range(longest - 8, longest + 1))
            for k in lengths:
                t = base + _g(k - 1) + cost[i + k]
                if t < c:
                    c, s = t, (k, d)
        cost[i], step[i] = c, s
    items, i = [], 0
    while i < n:
        items.append(step[i])
        i += step[i][0]
    return items


def _pack(data):
    out = bytearray()
    ctrl, left = None, 0

    def bit(b):
        nonlocal ctrl, left
        if not left:
            ctrl, left = len(out), 8
            out.append(0)
        left -= 1
        out[ctrl] |= b << left

    def g(n):
        for k in range(n.bit_length() - 2, -1, -1):
            bit(1)
            bit(n >> k & 1)
        bit(0)

    i = 0
    for length, d in _parse(data):
        if length == 1:
            bit(0)
            out.append(data[i])
        else:
            bit(1)
            g(((d - 1) >> 8) + 1)
            out.append((d - 1) & 0xFF)
            g(length - 1)
        i += length
    return bytes(out)


def pack(data):
    data = bytes(data)
    name = os.path.join(CACHE, "lz-" + hashlib.sha256(VERSION + data).hexdigest()[:24] + ".bin")
    if os.path.isfile(name):
        packed = open(name, "rb").read()
    else:
        packed = _pack(data)
        if os.path.isdir(CACHE):
            open(name, "wb").write(packed)
    assert unpack(packed, len(data)) == data
    return packed


def unpack(packed, length):
    out, p = bytearray(), 0
    ctrl, left = 0, 0

    def bit():
        nonlocal ctrl, left, p
        if not left:
            ctrl, left = packed[p], 8
            p += 1
        left -= 1
        return ctrl >> left & 1

    def g():
        n = 1
        while bit():
            n = n << 1 | bit()
        return n

    while len(out) < length:
        if not bit():
            out.append(packed[p])
            p += 1
        else:
            high = g()
            src = len(out) - ((high - 1) << 8 | packed[p]) - 1
            p += 1
            for k in range(g() + 1):
                out.append(out[src + k])
    return bytes(out)
