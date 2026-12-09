"""The Speak's decoder in floats, as speak.asm has it, for make_phrases.py and check_speak.py.
A phrase is 500 words, five a frame: the gain (a byte) and the pitch (16 bits, f / 8000 * 65536; 0: no
voice) in the first, then ten reflection coefficients as signed bytes (K = b / 128), three a word, the
low byte first."""
import math

FRAMES, PULSE = 100, 32
_p = [math.exp(-n / 6.0) * math.sin(2 * math.pi * n / 10.5) for n in range(PULSE)]
_p[0] = 0.0
CHIRP = [round(v / max(abs(x) for x in _p) * 0.98, 5) for v in _p]     # a damped pulse, its peak at 0.98


def unpack(frame):
    gain, step = (frame[0] & 0xFF) / 256, ((frame[0] >> 8) & 0xFFFF) / 65536
    b = [frame[1] & 0xFF, frame[1] >> 8 & 0xFF, frame[1] >> 16 & 0xFF, frame[2] & 0xFF, frame[2] >> 8 & 0xFF,
         frame[2] >> 16 & 0xFF, frame[3] & 0xFF, frame[3] >> 8 & 0xFF, frame[3] >> 16 & 0xFF, frame[4] & 0xFF]
    return gain, step, [(v - 256 if v >= 128 else v) / 128 for v in b]


def pack(gain, step, k):
    """A frame's five words: gain 0..255, step 0..65535, k ten coefficients in -1..1."""
    b = [max(-127, min(127, round(v * 128))) & 0xFF for v in k]
    return [gain | (step & 0xFF) << 8 | (step >> 8) << 16, b[0] | b[1] << 8 | b[2] << 16, b[3] | b[4] << 8 | b[5] << 16,
            b[6] | b[7] << 8 | b[8] << 16, b[9]]


def decode(words, seconds, speed=1.0, pitch=1.0, loop=False, start=0.0, rate=96000):
    """The module's output before Level (the held value through the 0.2 low-pass), `seconds` of it at 96 kHz,
    a Trig at `start` seconds; nothing sounds before it."""
    frames = [words[5 * i:5 * i + 5] for i in range(FRAMES)]
    n, begin = int(seconds * rate), int(start * rate)
    out = [0.0] * n
    hold = lp = 0.0
    tg = ts = g = 0.0
    tk, k, b = [0.0] * 10, [0.0] * 10, [0.0] * 11
    fp, idx, run, ph, ci, lfsr = 0, -1, 0, 0.0, PULSE, 0xB400
    # the frame's phase in the code's own 24-bit steps: Speed's ratio as 8.16 times 0.8, what is below a step lost
    step = int(round(speed * 65536) * round(0.8 * 2 ** 23) * 2) >> 24
    for i in range(n):
        if i == begin:
            fp, idx, run, lfsr = 0x7FFFFF, -1, 1, 0xB400     # a Trig: the first frame next, the noise from its beginning
        if i >= begin and (i - begin) % 12 == 0 or i < begin and i % 12 == 0:
            fp += step
            taken = False
            if fp >= round((1 - 2 ** -10) * 2 ** 23):      # a hair below 1, as the code has it
                fp -= 0x7FFFFF
                if run:
                    idx += 1
                    if idx >= FRAMES:
                        if loop:
                            idx = 0
                        else:
                            run, tg, ts = 0, 0.0, 0.0
                    if run:
                        tg, ts, tk = unpack(frames[idx])
                        taken = True
            if not taken:
                g += (tg - g) / 32
                k = [v + (t - v) / 32 for v, t in zip(k, tk)]
            if ts > 0:
                ph += ts * pitch
                if ph >= 1.0:
                    ph -= 1.0
                    ci = 0
                s = CHIRP[ci] if ci < PULSE else 0.0
                ci = min(ci + 1, PULSE)
            else:
                lfsr = ((lfsr >> 1) ^ (0xB400 if lfsr & 1 else 0)) & 0xFFFF
                s = 0.5 if lfsr & 1 else -0.5
            f = s * g
            for j in range(9, -1, -1):
                f -= k[j] * b[j]
                b[j + 1] = b[j] + k[j] * f
            b[0] = f
            hold = max(-1.0, min(1.0, f))
        lp += (hold - lp) * 0.2
        out[i] = lp
    return out
