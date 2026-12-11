"""cz: how the module is built into the OS. tools/patch_rom.py calls build(b, type)
with the type module.json gives it."""
import os

from g1rom import Param, audio_type

ASM = os.path.join(os.path.dirname(os.path.abspath(__file__)), "cz.asm")

# the X words, in cz.asm's order (its list says what each is)
NAMES = ("TJ JB DK NP QP D MQ H MASKH ONE LEVEL NWORDS ND0 PITCH FINE DCW DMAX ND1 HA ND2 QUARTA ND3 QUARTB "
         "IH PH2 JA JBE U P SHP MP HC ONEC K225 JW").split()
CONSTANTS = dict(
    H=0x400000, HA=0x400000, HC=0x400000,     # 1/2 (the cosine's: a quarter of its doubled phase)
    MASKH=0x3FFFFF, ONE=0x7FFFFF, ONEC=0x7FFFFF,
    QUARTA=0x200000, QUARTB=0x200000,         # 1/4
    K225=0x1CCCCD,                            # 0.225, the parabolic sine's
    DMAX=0x7F0000,                            # the DCW's top
    # as at DCW 0 until the turns have been round: the pivot 1/2, no shift, a quarter over 1/2
    P=0x400000, NP=0x400000, QP=0x400000, SHP=0, MP=0x400000, MQ=0x400000,
)
WAVES = ("saw", "squ", "pul", "dsn", "swp", "res", "dpl")           # Wave A's values 0-6; Wave B's 1-7
WINDOWS = ("out", "wsaw", "wtri", "wtrap", "wpul", "wdbl")          # Window's values 0-5 (none: straight to Level)


def distances(jump, labels):
    """How far each label is, in words, from the jump that goes to it (cz.asm's labels)."""
    place, n = {}, 0
    for line in open(ASM):
        c = line.split(";")[0].strip()
        if c.endswith(":"):
            place[c[:-1]] = n
        elif c:
            n += 1
    return [place[l] - place[jump] for l in labels]


def build(b, new_type):
    """CZ: phase distortion, a slave oscillator. Master and a CV for the DCW in, Out; Pitch, Fine,
    Wave A (0-6), Wave B (0-7: 0 is "as A"), Window (0-5), DCW, Level. Pitch's and Fine's laws are
    worked out on the 68k when a knob moves, as the TZFM's are; the three selectors send where their
    code is, as its distance from the jump that goes there."""
    # Pitch: the ratio 2^((v - 64) / 12) as 8.16. The semitones split into octaves and a rest
    # 0..11 (a division rounded down), the rest looked up, the octaves a shift.
    table = b.put(b"".join(round(2 ** (k / 12) * 65536).to_bytes(4, "big") for k in range(12)))
    ratio = ("2002 4880 48c0 7240 9081"       # move.l d2,d0 / ext.w d0 / ext.l d0 / moveq #64,d1 / sub.l d1,d0
             " 81fc 000c"                     # divs.w #12,d0        the octaves; the rest in the high word
             " 2200 4841 4a41 6c06"           # move.l d0,d1 / swap d1 / tst.w d1 / bge.s
             " 5340 0641 000c"                # subq.w #1,d0 / addi.w #12,d1       rounded down
             " 0281 0000 000f"                # andi.l #$F,d1
             f" 41f9 {table:08x} 2230 1400"   # lea table,a0 / move.l (a0,d1.w*4),d1
             " 4a40 6c06 4440 e0a9 6002"      # tst.w d0 / bge.s / neg.w d0 / lsr.l d0,d1 / bra.s
             " e1a9 2001")                    # lsl.l d0,d1 / move.l d1,d0
    # Fine: 2^((v - 64) / 1200) / 2 as a fraction, by its quadratic (within 0.2 cent)
    cents = ("2002 4880 48c0 7240 9081"       # d0 = v - 64
             " 2200 c3c0 c3fc 00b3 e089"      # move.l d0,d1 / muls.w d0,d1 / muls.w #179,d1 / lsr.l #8,d1
             " c1fc 0977"                     # muls.w #2423,d0
             " d081 0680 0040 0000")          # add.l d1,d0 / addi.l #$400000,d0
    frac = "2002 7210 e3a0"                   # move.l d2,d0 / moveq #16,d1 / asl.l d1,d0: value << 16
    turns = distances("jumpt", [f"t{k}" for k in range(4)])
    waves = distances("jumpw", WAVES)
    windows = distances("jumpn", WINDOWS)

    def place(row):
        """A selector's routine: the value's word from a table."""
        at = b.put(b"".join(v.to_bytes(4, "big") for v in row))
        return f"2002 41f9 {at:08x} 2030 0400"     # move.l d2,d0 / lea table,a0 / move.l (a0,d0.w*4),d0

    at = {n: i for i, n in enumerate(NAMES)}
    values = dict(CONSTANTS, TJ=turns[0], PITCH=0x010000, FINE=0x400000, DCW=64 << 16, LEVEL=100 << 16,
                  JA=waves[0], JB=0, JBE=waves[0], JW=windows[0], NWORDS=len(NAMES))
    values.update({f"ND{k}": turns[(k + 1) % 4] for k in range(4)})
    x = [0] * len(NAMES)
    for name, v in values.items():
        x[at[name]] = v
    audio_type(b, new_type, ASM, tuple(x),
               [Param("Pitch", 127, at["PITCH"], ratio), Param("Fine", 127, at["FINE"], cents),
                Param("Wave A", 6, at["JA"], place(waves)), Param("Wave B", 7, at["JB"], place([0] + waves)),
                Param("Window", 5, at["JW"], place(windows)), Param("DCW", 127, at["DCW"], frac),
                Param("Level", 127, at["LEVEL"], frac)],
               masters=(0,))
