#!/usr/bin/env python3
"""An OS image stored packed in the flash, and the flash it frees for the modules.

    tools/packos.py <OS image> <out>          that OS, packed, nothing else changed

The boot ROM reads the length at $300008, copies that many bytes from $300020 to $100000 and
jumps there. It checks nothing else. So what the flash holds may be a head, the OS packed
(tools/lz.py) and a tail: the head (packos_head.s) moves the packed OS and the tail up to end at
TOP; the tail (packos_tail.s, with tools/unlz.m68k after it) unpacks the OS to $100000, clears
itself and starts the OS. The OS in RAM is the plain one byte for byte; no address in it changes.
Clavia's 3.03b goes from 385,024 bytes to 145 KB: 248 KB of the six sectors an update erases
are then free, where 8 KB were. `compose` also takes blocks to store after it, at flash addresses
of their own (g1rom.py's PACKOS layout: the package, unpacked, and the modules' data).
The boot takes about a second longer (the unpacking).
"""
import os
import sys

import lz

HERE = os.path.dirname(os.path.abspath(__file__))
FLASH_OS = 0x300020                 # the flash's address of the image's first byte
TOP, FIN = 0x1EF000, 0x1FFF80       # the blob ends below the stacks' page; the last instructions in the stack's first 128 bytes
MARKS = {"PACKED": 0x5A5A0002, "OSEND": 0x5A5A0004, "FIN": 0x5A5A0006, "TOP": 0x5A5A0008,
         "BLOBLEN": 0x5A5A000A, "ENTRY": 0x5A5A000C, "XDST": 0x5A5A000E, "XLEN": 0x5A5A0010}


def _code(name, counts, **values):
    """An assembled part with its marks replaced; counts: how often each mark is in it."""
    code = open(os.path.join(HERE, name), "rb").read()
    assert code.count(b"\x5a\x5a") == sum(counts.values()), name
    for mark, n in counts.items():
        m = MARKS[mark].to_bytes(4, "big")
        assert code.count(m) == n, (name, mark)
        code = code.replace(m, values[mark].to_bytes(4, "big"))
    return code


def compose(image, stored=(), after=None, leds=False):
    """image: the OS as the boot ROM would copy it to $100000. after: (RAM address, bytes) to put past the
    OS's end, RAM cleared from the OS's end up to it (a bootstrap). stored: [(flash address, bytes)] to keep
    after it all in the flash. leds: the unpacker that fills the knobs' LEDs as a bar while it works
    (unlz_leds.s), and the tail assembled for its length. Returns what the flash holds from $300020 on."""
    xdst, extra = after or (0x100000 + len(image), b"")
    assert len(image) % 2 == 0 and len(extra) % 2 == 0 and xdst % 2 == 0 and xdst >= 0x100000 + len(image)
    packed = lz.pack(image)
    assert lz.unpack(packed, len(image)) == image
    packed += b"\0" * (len(packed) & 1)
    unlz_name, tail_name, unlz_len = (("unlz_leds.m68k", "packos_tail_leds.m68k", 106) if leds else
                                      ("unlz.m68k", "packos_tail.m68k", 74))
    unlz = open(os.path.join(HERE, unlz_name), "rb").read()
    assert len(unlz) == unlz_len      # packos_tail.s's UNLZLEN
    tail_len = len(open(os.path.join(HERE, tail_name), "rb").read()) + len(unlz) + len(extra)
    at = TOP - tail_len - len(packed)
    assert at > xdst + len(extra) + 0x1000, "the packed OS would lie on the OS it unpacks"
    tail = _code(tail_name, {"PACKED": 2, "OSEND": 2, "FIN": 2, "TOP": 1, "XDST": 1, "XLEN": 1},
                 PACKED=at, OSEND=0x100000 + len(image), FIN=FIN, TOP=TOP, XDST=xdst, XLEN=len(extra)) + unlz + extra
    blob = packed + tail
    head = _code("packos_head.m68k", {"BLOBLEN": 2, "TOP": 1, "ENTRY": 1},
                 BLOBLEN=len(blob), TOP=TOP, ENTRY=TOP - len(tail))
    out = bytearray(head + blob)
    for addr, data in sorted(stored):
        o = addr - FLASH_OS
        assert o >= len(out), f"${addr:06X} is in the packed OS ({len(out)} bytes)"
        out += b"\xff" * (o - len(out)) + data
    out += b"\xff" * (-len(out) % 4)
    return bytes(out)


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    image = open(sys.argv[1], "rb").read()
    out = compose(image)
    open(sys.argv[2], "wb").write(out)
    print(f"{len(image)} bytes -> {len(out)}; {0x60000 - 0x20 - len(out)} bytes left in the sectors an update erases")


if __name__ == "__main__":
    main()
