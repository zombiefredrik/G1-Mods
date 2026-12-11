"""triple: how the module is built into the OS. tools/patch_rom.py calls build(b, type)
with the type module.json gives it."""
import os

from g1rom import Param, audio_type

ASM = os.path.join(os.path.dirname(os.path.abspath(__file__)), "triple.asm")

# the X words, in triple.asm's order (its list says what each is); the three tables come after them
NAMES = ("TJ SHJ MST E E2 E3 SHAPE CLEAN SJB WTB MONES MHALFS K225 NWORDS QUART ND0 PITCH K23 FINE KCENT "
         "EIGHT MASKF C3 C2 C1 HALFA ND1 ND2 ZERO INT2 ONE TB MASKI ND3 ND4 ND5 INT3 ND6 ND7 NI2 "
         "NI3 NI1 INC2 PH2 INC3 PH3 INC1 PH1 W0 W1 LEVEL PPH2 PPL2 SH2 M2 PPH3 PPL3 SH3 M3 PPH1 "
         "PPL1 SH1 M1").split()
CONSTANTS = dict(
    HALFA=0x400000,     # 0.5
    MHALFS=0xC00000,    # -0.5
    K23=0x555555,       # 2/3: (v - 64)/128 of it is (v - 64)/12 octaves, over 16
    KCENT=0x00DA74,     # cents to octaves over 16
    C1=0x590F40,        # 2^f - 1 = f (c1 + f (c2 + f c3)): c1
    C2=0x1CD35B,        # c2
    C3=0x0A1CAC,        # c3
    MASKF=0x07FFFF,     # the fraction of e/16
    ONE=0x7FFFFF,       # 1
    MONES=0x800000,     # -1
    K225=0x1CCCCD,      # 0.225: the parabolic sine's correction
    MASKI=0x01FFFF,     # an interval knob's fraction, 17 bits
    ZERO=0x000000,
    EIGHT=0x000008,
    QUART=0x200000,     # 1/4
)
# the mix's weights (oscillator 1's, then 2's and 3's) for saw, square, triangle, sine
WEIGHTS = (0x400000, 0x500000, 0x400000, 0x500000, 0x2A0000, 0x2A0000, 0x2A0000, 0x2A0000)
# the sample's path for 2 Shape + Clean (triple.asm's labels)
PATHS = ("sawr", "sawc", "sqr", "sqc", "tri", "tri", "sine", "sine")
# Braids' 65 intervals, -2 to +2 octaves, as octaves / 16 (a word: octaves * 2^19)
INTERVALS = (
    0xF00000, 0xF00000, 0xF00555, 0xF0AAAB, 0xF15555, 0xF20000, 0xF2AAAB, 0xF35555,
    0xF40000, 0xF4A555, 0xF4AAAB, 0xF55555, 0xF60000, 0xF6AAAB, 0xF75555, 0xF7FAAB,
    0xF80000, 0xF8AAAB, 0xF95555, 0xFA0000, 0xFAAAAB, 0xFB5000, 0xFB5555, 0xFC0000,
    0xFCAAAB, 0xFD5555, 0xFE0000, 0xFEAAAB, 0xFF5555, 0xFFE000, 0xFFF555, 0xFFFAAB,
    0x000000, 0x000555, 0x000AAB, 0x002000, 0x00AAAB, 0x015555, 0x020000, 0x02AAAB,
    0x035555, 0x040000, 0x04AAAB, 0x04B000, 0x055555, 0x060000, 0x06AAAB, 0x075555,
    0x080000, 0x080555, 0x08AAAB, 0x095555, 0x0A0000, 0x0AAAAB, 0x0B5555, 0x0B5AAB,
    0x0C0000, 0x0CAAAB, 0x0D5555, 0x0E0000, 0x0EAAAB, 0x0F5555, 0x0FFAAB, 0x100000,
    0x100000,
)


def distances(jump, labels):
    """How far each label is, in words, from the jump that goes to it (triple.asm's labels)."""
    place, n = {}, 0
    for line in open(ASM):
        c = line.split(";")[0].strip()
        if c.endswith(":"):
            place[c[:-1]] = n
        elif c:
            n += 1
    return [place[l] - place[jump] for l in labels]


def build(b, new_type):
    """Triple: three oscillators of one shape, the second and third at an interval each. Master
    and two CVs in, Out; Pitch, Fine, Shape (0-3), Int2, Int3, Level, Clean (0 or 1). The knobs
    go as fractions (value << 16) and the two selectors as they are: the pitches add as octaves,
    so the DSP works the increments out, in turns."""
    frac = "2002 7210 e3a0"                   # move.l d2,d0 / moveq #16,d1 / asl.l d1,d0: value << 16
    whole = "2002"                            # move.l d2,d0
    at = {n: i for i, n in enumerate(NAMES)}
    turns = distances("jumpt", [f"t{k}" for k in range(8)])
    paths = distances("jumps", PATHS)
    assert all(0 < d < 0x800 for d in turns + paths), (turns, paths)
    n = len(NAMES)
    values = dict(CONSTANTS, TJ=turns[0], SHJ=paths[1], PITCH=64 << 16, FINE=64 << 16, INT2=66 << 16, INT3=62 << 16,
                  LEVEL=100 << 16, SHAPE=0, CLEAN=1, W0=WEIGHTS[0], W1=WEIGHTS[1], PH2=0, PH3=2796202, PH1=5592405,
                  TB=n, SJB=n + len(INTERVALS), WTB=n + len(INTERVALS) + len(PATHS),
                  NWORDS=n + len(INTERVALS) + len(PATHS) + len(WEIGHTS))
    values.update({f"ND{k}": turns[(k + 1) % 8] for k in range(8)})
    x = [0] * n
    for name, v in values.items():
        x[at[name]] = v & 0xFFFFFF
    audio_type(b, new_type, ASM, tuple(x) + INTERVALS + tuple(paths) + WEIGHTS,
               [Param("Pitch", 127, at["PITCH"], frac), Param("Fine", 127, at["FINE"], frac),
                Param("Shape", 3, at["SHAPE"], whole), Param("Int2", 127, at["INT2"], frac),
                Param("Int3", 127, at["INT3"], frac), Param("Level", 127, at["LEVEL"], frac),
                Param("Clean", 1, at["CLEAN"], whole)],
               masters=(0,))
