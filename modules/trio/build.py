"""trio: how the module is built into the OS. tools/patch_rom.py calls build(b, type)
with the type module.json gives it."""
import os

from g1rom import Param, audio_type, audio_write, m68k

ASM = os.path.join(os.path.dirname(os.path.abspath(__file__)), "trio.asm")
W = lambda v: round(v * 2 ** 23) & 0xFFFFFF        # a fraction as a 24-bit word
G3, G2, G1 = 11000, 15000, 24000                   # an oscillator's level with three sounding, two, one (of 32768)
RING, SYNC = 1, 2
# Wave's sixteen sets: the three oscillators' waves, Ring and Sync, their levels
SETS = [("SAW3", "saw saw saw", 0, (G3, G3, G3)),
        ("PLS3", "pls pls pls", 0, (G3, G3, G3)),
        ("PPT", "pls pls tri", 0, (G3, G3, G3 + 3000)),
        ("SST", "saw saw tri", 0, (G3, G3, G3 + 3000)),
        ("TRI3", "tri tri tri", 0, (G3 + 2000, G3 + 2000, G3 + 2000)),
        ("S&T", "st st tri", 0, (G3 + 3000, G3 + 3000, G3)),
        ("P&S", "ps ps tri", 0, (G3 + 3000, G3 + 3000, G3)),
        ("P+N", "pls off noi", 0, (G2, 0, G2 - 4000)),
        ("NOIS", "saw off noi", 0, (0, 0, G1)),            # the noise is oscillator 3's: its pitch is Int3's
        ("SYNC", "saw saw off", SYNC, (G2 - 5000, G2 + 5000, 0)),
        ("SYNCP", "pls pls off", SYNC, (G2 - 5000, G2 + 5000, 0)),
        ("SYNC3", "saw saw tri", SYNC, (G3 - 3000, G3 + 4000, G3)),
        ("RING", "tri off off", RING, (G1, 0, 0)),
        ("RING3", "tri off tri", RING, (G2 + 2000, 0, G2 - 3000)),
        ("R+S", "tri saw off", RING | SYNC, (G2 + 2000, G2, 0)),
        ("R+SP", "tri pls off", RING | SYNC, (G2 + 2000, G2, 0))]
DEFAULTS = (0, 24, 12, 6, 64, 64, 64, 100)


def places():
    """Where each label of trio.asm is, as a word of its code."""
    at, n = {}, 0
    for line in open(ASM):
        c = line.split(";")[0].strip()
        if c.endswith(":"):
            at[c[:-1]] = n
        elif c:
            n += 1
    return at


def words(*pairs):
    """A parameter's routine that writes several X words: each pair is (X word, 68k that leaves the word in
    d0 from the value in d3)."""
    return m68k("48e7 3030",          # movem.l d2-d3/a2-a3,-(sp)
                "262f 0018",          # move.l (24,sp),d3     the value
                "246f 0014",          # movea.l (20,sp),a2    the module
                *[part for x_word, code in pairs for part in (code, audio_write(x_word))],
                "4cdf 0c0c",          # movem.l (sp)+,d2-d3/a2-a3
                "4e75")


def build(b, new_type):
    """Trio: three oscillators that work on each other. Master and PW in, Out; Wave, Int2, Int3, Detune, PW,
    Pitch, Fine, Level. The knobs' laws are worked out here: a set's three waves (each as the distance from
    its oscillator's branch to the wave's code), levels, Ring and Sync; the intervals' and Detune's ratios;
    Pitch's and Fine's as a slave oscillator's."""
    at_code = places()
    table = lambda values: b.put_once(b"".join((v & 0xFFFFFF).to_bytes(4, "big") for v in values))
    look_up = lambda at: f"41f9 {at:08x} 2030 3c00"     # lea table,a0 / move.l (a0,d3.l*4),d0
    by_value = lambda at: f"41f9 {at:08x} 2030 2c00"    # the same from d2, for a parameter's plain routine
    wave = lambda k: [at_code[f"w{k}{s[1].split()[k - 1]}"] - at_code[f"jump{k}"] for s in SETS]
    level = lambda k: [W(s[3][k - 1] / 32768 / 2) for s in SETS]
    cols = dict(W1=wave(1), W2=wave(2), W3=wave(3), GP=level(1),
                GN=[W((-1 if s[2] & RING else 1) * s[3][0] / 32768 / 2) for s in SETS],
                G2=level(2), G3=level(3), SYNM=[0x7FFFFF if s[2] & SYNC else 0 for s in SETS])
    interval = [W(2 ** ((v - 24) / 12) / 8) for v in range(49)]
    up = [W(2 ** (v / 1200) / 2) for v in range(51)]
    down = [W(2 ** (-v / 1200) / 2) for v in range(51)]
    semis = b.put(b"".join(round(2 ** (k / 12) * 65536).to_bytes(4, "big") for k in range(12)))
    ratio = ("2002 4880 48c0 7240 9081"       # move.l d2,d0 / ext.w d0 / ext.l d0 / moveq #64,d1 / sub.l d1,d0
             " 81fc 000c"                     # divs.w #12,d0        the octaves; the rest in the high word
             " 2200 4841 4a41 6c06"           # move.l d0,d1 / swap d1 / tst.w d1 / bge.s
             " 5340 0641 000c"                # subq.w #1,d0 / addi.w #12,d1       rounded down
             " 0281 0000 000f"                # andi.l #$F,d1
             f" 41f9 {semis:08x} 2230 1400"   # lea table,a0 / move.l (a0,d1.w*4),d1
             " 4a40 6c06 4440 e0a9 6002"      # tst.w d0 / bge.s / neg.w d0 / lsr.l d0,d1 / bra.s
             " e1a9 2001")                    # lsl.l d0,d1 / move.l d1,d0
    cents = ("2002 4880 48c0 7240 9081"       # d0 = v - 64
             " 2200 c3c0 c3fc 00b3 e089"      # move.l d0,d1 / muls.w d0,d1 / muls.w #179,d1 / lsr.l #8,d1
             " c1fc 0977"                     # muls.w #2423,d0
             " d081 0680 0040 0000")          # add.l d1,d0 / addi.l #$400000,d0
    frac = "2002 7210 e3a0"                   # move.l d2,d0 / moveq #16,d1 / asl.l d1,d0: value << 16
    width = "2002 7240 9081 7211 e3a0"        # move.l d2,d0 / moveq #64,d1 / sub.l d1,d0 / moveq #17,d1 / asl.l d1,d0
    # the X words by name, in trio.asm's order (its header)
    names = ("PR FINE BASE PWK PWT RS3 RDN PH3 GP GN W3 G3 RS2 "
             "RD PH2 PH1 SYNM W1 W2 G2 DCP DCR DCY LEVEL GE NST").split()
    at = {n: i for i, n in enumerate(names)}
    x_init = [0] * len(names)
    values = dict(PR=0x010000, FINE=0x400000, PWK=(DEFAULTS[4] - 64) << 17, RS3=interval[DEFAULTS[2]],
                  RS2=interval[DEFAULTS[1]], RD=up[DEFAULTS[3]], RDN=down[DEFAULTS[3]],
                  PH1=0x800000, PH2=W(2 * 0x1C / 256 - 1), PH3=W(2 * 0x38 / 256 - 1),      # a little apart
                  DCR=W(1 - 2 * 3.14159265 * 5 / 96000), LEVEL=DEFAULTS[7] << 16, NST=1,
                  **{n: col[DEFAULTS[0]] for n, col in cols.items()})
    values["GE"] = values["GP"]
    for n, v in values.items():
        x_init[at[n]] = v & 0xFFFFFF
    tables = {n: table(col) for n, col in cols.items()}
    rs, rd, rdn = table(interval), table(up), table(down)
    audio_type(b, new_type, ASM, x_init,
               [Param("Wave", 15, at["W1"], routine=lambda bd: bd.put(words(*[(at[n], look_up(t)) for n, t in tables.items()]))),
                Param("Int2", 48, at["RS2"], by_value(rs)), Param("Int3", 48, at["RS3"], by_value(rs)),
                Param("Detune", 50, at["RD"], routine=lambda bd: bd.put(words((at["RD"], look_up(rd)), (at["RDN"], look_up(rdn))))),
                Param("PW", 127, at["PWK"], width), Param("Pitch", 127, at["PR"], ratio),
                Param("Fine", 127, at["FINE"], cents), Param("Level", 127, at["LEVEL"], frac)],
               masters=(0,))
