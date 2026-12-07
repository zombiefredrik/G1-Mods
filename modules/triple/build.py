"""triple: how the module is built into the OS. tools/patch_rom.py calls build(b, type)
with the type module.json gives it."""
import os

from g1rom import Param, audio_type

ASM = os.path.join(os.path.dirname(os.path.abspath(__file__)), "triple.asm")

# X words 25-38
CONSTANTS = (
    0x400000,   # [25] 0.5
    0x555555,   # [26] 2/3: (v - 64)/128 of it is (v - 64)/12 octaves, over 16
    0x00DA74,   # [27] cents to octaves over 16
    0x590F40,   # [28] 2^f - 1 = f (c1 + f (c2 + f c3)): c1
    0x1CD35B,   # [29] c2
    0x0A1CAC,   # [30] c3
    0x07FFFF,   # [31] the fraction of e/16
    0x7FFFFF,   # [32] 1
    0x800000,   # [33] -1
    0x000002,   # [34] Shape 2
    0x1CCCCD,   # [35] 0.225: the parabolic sine's correction
    0x01FFFF,   # [36] an interval knob's fraction, 17 bits
    0x000000,   # [37] 0
    0x000008,   # [38] 8
)
# X words 40-47: the mix's weights (oscillator 1's, then 2's and 3's) for saw, square, triangle, sine
WEIGHTS = (0x400000, 0x500000, 0x400000, 0x500000, 0x2A0000, 0x2A0000, 0x2A0000, 0x2A0000)
# X words 48-112: Braids' 65 intervals, -2 to +2 octaves, as octaves / 16 (a word: octaves * 2^19)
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


def build(b, new_type):
    """Triple: three oscillators of one shape, the second and third at an interval each. Master
    and two CVs in, Out; Pitch, Fine, Shape (0-3), Int2, Int3, Level, Clean (0 or 1). The knobs
    go as fractions (value << 16) and the two selectors as they are: the pitches add as octaves,
    so the DSP works the increments out."""
    frac = "2002 7210 e3a0"                   # move.l d2,d0 / moveq #16,d1 / asl.l d1,d0: value << 16
    whole = "2002"                            # move.l d2,d0
    audio_type(b, new_type, ASM,
               (64 << 16, 64 << 16, 0, 66 << 16, 62 << 16, 100 << 16, 1,
                0, 2796202, 5592405) + (0,) * 15 + CONSTANTS + (113,) + WEIGHTS + INTERVALS,
               [Param("Pitch", 127, 0, frac), Param("Fine", 127, 1, frac), Param("Shape", 3, 2, whole),
                Param("Int2", 127, 3, frac), Param("Int3", 127, 4, frac), Param("Level", 127, 5, frac),
                Param("Clean", 1, 6, whole)],
               masters=(0,))
