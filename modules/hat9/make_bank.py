#!/usr/bin/env python3
"""Makes Hat9's bank (bank.json) from two recordings: a closed and an open hi-hat.

    modules/hat9/make_bank.py out.json --closed closed.wav --open open.wav
    modules/hat9/make_bank.py out.json --raw rom.bin 32000 --closed-at 24576:6144 --open-at 0:24576

A recording is thinned to its bank rate by dropping samples (nothing filtered: what folds over is
kept, and the player's short pulses give it back), made flat by its own level (measured over 256
thinned samples at a time), and cut to two bits: twelve samples a word, the first in the word's
top; 10, 11, 00, 01 are -0.75, -0.25, 0.25, 0.75 of the level. The levels, one a block of 256
samples, are kept as fractions of the largest, with a silence after the last.
--raw reads unsigned bytes (a sample ROM's) at the rate given. Nothing of a recording goes into
the repository but what is made from this repository's own modules: a bank of anything else is
its owner's, and is given to the build by G1MODS_HAT9_BANK=path.
"""
import argparse
import json
import math
import wave

STEP = 0.996        # a four-level quantiser's best step for a signal of level 1


def read_wav(path):
    w = wave.open(path)
    n, ch, width, rate = w.getnframes(), w.getnchannels(), w.getsampwidth(), w.getframerate()
    raw = w.readframes(n)
    x = [int.from_bytes(raw[i:i + width], "little", signed=width > 1) - (128 if width == 1 else 0)
         for i in range(0, len(raw), width * ch)]
    top = max(1, max(abs(v) for v in x))
    start = next(i for i, v in enumerate(x) if abs(v) > 0.02 * top)        # from the strike
    return [v / top for v in x[start:]], rate


def segment(x, rate_in, rate, floor_db=-36.0, longest=0.77):
    """{'rate', 'words', 'levels'} of a recording x (floats) at rate_in, kept until it has fallen to floor_db, and
    no longer than `longest` seconds: one that still sounds then is faded out over its last quarter."""
    thin = [x[int(i * rate_in / rate)] for i in range(int(min(len(x) / rate_in, longest) * rate))]
    if len(x) / rate_in > longest:
        n = len(thin) // 4
        thin[-n:] = [v * (n - i) / n for i, v in enumerate(thin[-n:])]
    blocks = [math.sqrt(sum(v * v for v in thin[i:i + 256]) / len(thin[i:i + 256])) for i in range(0, len(thin), 256)]
    top = max(blocks)
    last = max(i for i, v in enumerate(blocks) if v > top * 10 ** (floor_db / 20))
    blocks = blocks[:last + 1]
    thin = thin[:len(blocks) * 256]
    thin += [0.0] * (-len(thin) % 12)
    words = []
    for i in range(0, len(thin), 12):
        word = 0
        for j in range(12):
            level = max(blocks[min((i + j) // 256, len(blocks) - 1)], 1e-9)
            code = max(-2, min(1, math.floor(thin[i + j] / level / STEP)))
            word = word << 2 | code & 3
        words.append(word)
    return dict(rate=rate, words=words, levels=blocks)


def make(closed, opened, closed_rate=16000, open_rate=12000, source=""):
    """closed, opened: (samples, rate). The bank as bank.json holds it."""
    c = segment(closed[0], closed[1], closed_rate)
    o = segment(opened[0], opened[1], open_rate)
    top = max(c["levels"] + o["levels"])
    for s in (c, o):
        s["levels"] = [min(0x7FFFFF, round(v / top * 2 ** 23)) for v in s["levels"]] + [0]
    return dict(source=source, closed=c, open=o)


def main():
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("out")
    p.add_argument("--closed"), p.add_argument("--open")
    p.add_argument("--raw", nargs=2, metavar=("FILE", "RATE"))
    p.add_argument("--closed-at"), p.add_argument("--open-at")
    p.add_argument("--closed-rate", type=int, default=16000), p.add_argument("--open-rate", type=int, default=12000)
    p.add_argument("--source", default="")
    a = p.parse_args()
    if a.raw:
        data, rate = open(a.raw[0], "rb").read(), int(a.raw[1])
        cut = lambda at: [(b - 128) / 128 for b in data[int(at.split(":")[0]):int(at.split(":")[0]) + int(at.split(":")[1])]]
        closed, opened = (cut(a.closed_at), rate), (cut(a.open_at), rate)
    else:
        closed, opened = read_wav(a.closed), read_wav(a.open)
    bank = make(closed, opened, a.closed_rate, a.open_rate, a.source)
    json.dump(bank, open(a.out, "w"))
    for name in ("closed", "open"):
        s = bank[name]
        print(f"{name}: {len(s['words'])} words of samples ({len(s['words']) * 12 / s['rate']:.2f} s at {s['rate']} Hz), {len(s['levels'])} levels")


if __name__ == "__main__":
    main()
