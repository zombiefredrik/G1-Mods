#!/usr/bin/env python3
"""Makes a phrase file for the Speak: a list of phrases, each 100 frames of 20 ms as 500 words.

    modules/speak/make_phrases.py out.json [name=file.spk ...]

Without files it writes this repository's phrases.json again: three phrases computed here from
formant tables, no recording in them. A phrase of one's own is a .spk file (500 words, three bytes
each, the high byte first: what NM 3.03 Dirty's speak_model.py encodes from a recording); a phrase
file of one's own stays out of the repository and the build takes it through G1MODS_SPEAK_PHRASES
(build.py), at most 16 phrases.

The computed phrases: a frame's ten coefficients are those of five resonances (four formants and two
poles at 0 Hz for the voice's tilt), worked back from the filter's polynomial by the step-down
recursion; the vowels' formants are the usual textbook averages.
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import model

FS = 8000
#        F1    F2    F3    F4
VOWEL = dict(a=(730, 1090, 2440, 3300), e=(530, 1840, 2480, 3300), i=(270, 2290, 3010, 3400),
             o=(570, 840, 2410, 3300), u=(300, 870, 2240, 3300))
WIDTH = (120, 150, 250, 400)
HISS = dict(s=(3600, 3000), sh=(2500, 1800), f=(1200, 3500))     # a noise's two resonances


def coefficients(resonances):
    """The lattice's ten coefficients for a filter with these (frequency, bandwidth) pairs, five of them."""
    a = [1.0]
    for f, bw in resonances:
        r, c = math.exp(-math.pi * bw / FS), math.cos(2 * math.pi * f / FS)
        q = [1.0, -2 * r * c, r * r]
        a = [sum(a[i] * q[n - i] for i in range(len(a)) if 0 <= n - i < 3) for n in range(len(a) + 2)]
    k = []
    for i in range(10, 0, -1):                      # the step-down recursion
        ki = a[i]
        k.append(ki)
        a = [(a[j] - ki * a[i - j]) / (1 - ki * ki) for j in range(i)]
    return k[::-1]


def voiced(formants, hz, gain):
    res = list(zip(formants, WIDTH)) + [(0, 3000)]       # and two poles at 0 Hz: the voice's tilt
    return model.pack(gain, round(hz / FS * 65536), coefficients(res))


def unvoiced(kind, gain):
    f1, f2 = HISS[kind]
    return model.pack(gain, 0, coefficients([(f1, 500), (f2, 700), (1000, 2500), (2000, 2500), (3000, 2500)]))


def glide(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def vowels():
    """a e i o u, one after the other, the pitch falling."""
    frames, order = [], "aeiou"
    for n in range(90):
        at = n / 18
        v, t = order[min(4, int(at))], at - int(at)
        nxt = order[min(4, int(at) + 1)]
        f = glide(VOWEL[v], VOWEL[nxt], max(0.0, (t - 0.75) * 4))
        frames.append(voiced(f, 140 - 40 * n / 90, 255 if n < 86 else 60 * (90 - n)))
    return frames


def wow():
    """u to a and back, three times, the pitch going up with the mouth."""
    frames = []
    for n in range(90):
        t = 0.5 - 0.5 * math.cos(2 * math.pi * n / 30)
        frames.append(voiced(glide(VOWEL["u"], VOWEL["a"], t), 105 + 45 * t, 255 if n < 86 else 60 * (90 - n)))
    return frames


def hiss():
    """sa, shi, fu, so: a noise and a vowel four times."""
    frames = []
    for kind, v, hz in (("s", "a", 120), ("sh", "i", 135), ("f", "u", 110), ("s", "o", 100)):
        frames += [unvoiced(kind, 200)] * 6
        frames += [voiced(VOWEL[v], hz, 255)] * 12
        frames += [voiced(VOWEL[v], hz, 0)] * 4
    return frames


def levelled(frames, peak=0.6):
    """The frames with their gains scaled so that the decoder's output peaks near `peak`, and padded with
    silence to 100."""
    frames = frames + [[0] * 5] * (model.FRAMES - len(frames))
    words = [w for f in frames for w in f]
    for _ in range(12):
        top = max(abs(v) for v in model.decode(words, 2.1)[::4])
        if abs(top / peak - 1) < 0.05:
            break
        scale = min(4.0, peak / max(top, 1e-9)) if top < 0.99 else 0.5      # at 1 it is clipped: halve
        words = [min(255, round((w & 0xFF) * scale)) | (w & 0xFFFF00) if i % 5 == 0 else w for i, w in enumerate(words)]
    return words


def main():
    out, args = sys.argv[1], sys.argv[2:]
    if args:
        phrases = []
        for name, path in (a.split("=", 1) for a in args):
            d = open(path, "rb").read()
            words = [int.from_bytes(d[i:i + 3], "big") for i in range(0, len(d) - 2, 3)]
            assert len(words) <= 500, f"{path}: {len(words)} words, a phrase is 500"
            phrases.append(dict(name=name, source=os.path.abspath(path), words=words + [0] * (500 - len(words))))
    else:
        phrases = [dict(name=n, source="computed by make_phrases.py from formant tables: " + f.__doc__.strip(),
                        licence="MIT, as the module", words=levelled(f())) for n, f in (("vowels", vowels), ("wow", wow), ("hiss", hiss))]
    assert len(phrases) <= 16
    with open(out, "w") as f:
        f.write('{"phrases": [\n' + ",\n".join(
            "  {" + ", ".join(f'"{k}": {json.dumps(v)}' for k, v in p.items() if k != "words")
            + ',\n   "words": "' + "".join(f"{w:06x}" for w in p["words"]) + '"}' for p in phrases) + "\n]}\n")
    print(f"{out}: {len(phrases)} phrases: " + ", ".join(p["name"] for p in phrases))


if __name__ == "__main__":
    main()
