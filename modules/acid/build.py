"""acid: how the module is built into the OS. tools/patch_rom.py calls build(b, type)
with the type module.json gives it."""
import os

from g1rom import Param, audio_type

ASM = os.path.join(os.path.dirname(os.path.abspath(__file__)), "acid.asm")

# The constants, X words 17-47 (fractions of the word; acid.asm says what each is over).
CONSTANTS = (
        0x400000,   # [17] 0.5
        0x555555,   # [18] 2/3
        0x590F40,   # [19] 2^f - 1 = f (c1 + f (c2 + f c3)): c1
        0x1CD35B,   # [20] c2
        0x0A1CAC,   # [21] c3
        0x0FFFFF,   # [22] the fraction of e/8
        0x000000,   # [23] 0
        0x7A4D3C,   # [24] log2(200)/8: 20 kHz
        0x7B43C4,   # [25] that times 128/127: Cutoff 127 is 20 kHz
        0x001823,   # [26] 100 Hz / (96 kHz sqrt 2)
        0x0001DD,   # [27] n0/8
        0x631354,   # [28] n1/8
        0x100000,   # [29] 1/8
        0x62DDE9,   # [30] d1/16
        0x46A670,   # [31] d2/8
        0x10FFB1,   # [32] k/128's polynomial in u = 4 fx: k0
        0x3577C3,   # [33] k1
        0x266F4C,   # [34] k2
        0xF88E1C,   # [35] k3
        0xE93235,   # [36] k4
        0x0707AD,   # [37] k5
        0x41E5E4,   # [38] r/8's cubic in Reso: c1
        0xB73151,   # [39] c2
        0x1D9EFE,   # [40] c3
        0x787878,   # [41] 128/17/8
        0x200000,   # [42] 1/4
        0x100000,   # [43] 1/8
        0x7F5FF0,   # [44] the highpass's (1 + x)/2, x = e^(-2 pi 150/fs)
        0x7EBFE0,   # [45] its x
        0x700000,   # [46] 7/8: the gain is 1 + 7 Drive
        0x2AAAAB,   # [47] 1/3
)


def build(b, new_type):
    """Acid: the TB-303's ladder after Open303. CV and In in, Out; Cutoff, Reso, KBT, Drive, each
    sent as a fraction (value << 16): the filter's coefficients are worked out on the DSP."""
    frac = "2002 7210 e3a0"                   # move.l d2,d0 / moveq #16,d1 / asl.l d1,d0: value << 16
    audio_type(b, new_type, ASM,
               (64 << 16, 40 << 16, 0, 0) + (0,) * 13 + CONSTANTS + (49,),
               [Param("Cutoff", 127, 0, frac), Param("Reso", 127, 1, frac), Param("KBT", 127, 2, frac),
                Param("Drive", 127, 3, frac)])
