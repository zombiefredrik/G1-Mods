#!/usr/bin/env python3
"""Makes a bank file for the Wave: a list of banks, each eight waves of 256 samples of eight bits.

    modules/wave/make_bank.py out.json [name=folder ...]

Without folders it writes this repository's banks.json again: the bank "basic", computed here, and
the six banks in banks.json that came from elsewhere, kept as they are (their source and licence
are in each bank's entry and in the module's LICENSE).
A folder is a bank of one's own: its first eight files named *.raw256 in name order, each 256
unsigned bytes, one cycle. A bank file of one's own stays out of the repository; the build takes
it through G1MODS_WAVE_BANKS (build.py), at most 16 banks.
"""
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))


def wave(f):
    """256 samples of f(phase 0..1), scaled to the eight bits' full swing, as a hex string of signed bytes."""
    y = [f(i / 256) for i in range(256)]
    mean = sum(y) / 256
    y = [v - mean for v in y]
    peak = max(abs(v) for v in y)
    return bytes(round(127 * v / peak) & 0xFF for v in y).hex()


def harmonics(amps):
    """A sum of sines: amps[k - 1] is harmonic k's amplitude (a negative one is turned half a cycle)."""
    return lambda p: sum(a * math.sin(2 * math.pi * k * p) for k, a in enumerate(amps, 1))


def basic():
    """Eight waves from a sine to a narrow pulse, each a sum of at most 40 harmonics (a 256-sample cycle
    holds 127), brighter from one to the next so that Position sweeps like a filter opening."""
    saw = lambda n: [1 / k for k in range(1, n + 1)]
    square = lambda n: [1 / k if k % 2 else 0 for k in range(1, n + 1)]
    pulse = lambda d, n: [math.sin(math.pi * k * d) / k for k in range(1, n + 1)]
    return [wave(harmonics(a)) for a in (
        [1],                                               # a sine
        [1 / k ** 2 * (-1) ** (k // 2) if k % 2 else 0 for k in range(1, 20)],   # a triangle
        saw(4), saw(12), saw(40),                          # a sawtooth, opening
        square(40),                                        # a square
        pulse(0.25, 40), pulse(0.1, 40))]                  # two pulses, a quarter and a tenth wide


def folder(path):
    files = sorted(f for f in os.listdir(path) if f.endswith(".raw256"))[:8]
    assert files, f"{path}: no .raw256 files"
    raws = [open(os.path.join(path, f), "rb").read()[:256] for f in files]
    assert all(len(r) == 256 for r in raws), f"{path}: a wave is 256 bytes"
    raws += [raws[-1]] * (8 - len(raws))
    return [bytes((b - 128) & 0xFF for b in r).hex() for r in raws]


def main():
    out, args = sys.argv[1], sys.argv[2:]
    if args:
        banks = [dict(name=n, source=os.path.abspath(p), waves=folder(p)) for n, p in (a.split("=", 1) for a in args)]
    else:
        kept = [b for b in json.load(open(os.path.join(HERE, "banks.json")))["banks"] if b["name"] != "basic"]
        banks = [dict(name="basic", source="computed by make_bank.py (a sine, a triangle, three sawtooths, a square, two pulses)",
                      licence="MIT, as the module", waves=basic())] + kept
    assert len(banks) <= 16
    with open(out, "w") as f:
        f.write('{"banks": [\n' + ",\n".join(
            "  {" + ", ".join(f'"{k}": {json.dumps(v)}' for k, v in b.items() if k != "waves")
            + ',\n   "waves": [\n' + ",\n".join(f'    "{w}"' for w in b["waves"]) + "]}" for b in banks) + "\n]}\n")
    print(f"{out}: {len(banks)} banks: " + ", ".join(b["name"] for b in banks))


if __name__ == "__main__":
    main()
