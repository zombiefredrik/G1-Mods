"""acid: how the module is built into the OS. tools/patch_rom.py calls build(b, type)
with the type module.json gives it."""
import os

from g1rom import Param, audio_type

ASM = os.path.join(os.path.dirname(os.path.abspath(__file__)), "acid.asm")

# the X words, in acid.asm's order (its list says what each is)
NAMES = ("PH NWORDS RESO RC3 RC2 RC1 K17 QUARTER EIGHTH KBT K23 CUT KCUT EMIN EMAX MASK C3 C2 C1 HALF KFX FX N1 N0 "
         "D2 D1 ONE8 K5 K4 K3 K2 K1 K0 K KR TP HC1 HC2 HPY DG THIRD B0 Y1 Y2 Y3 Y4 G").split()
# The constants (fractions of the word; acid.asm says what each is over).
CONSTANTS = dict(
    HALF=0x400000,      # 0.5
    K23=0x555555,       # 2/3
    C1=0x590F40,        # 2^f - 1 = f (c1 + f (c2 + f c3)): c1
    C2=0x1CD35B,        # c2
    C3=0x0A1CAC,        # c3
    MASK=0x0FFFFF,      # the fraction of e/8
    EMIN=0x000000,      # 0
    EMAX=0x7A4D3C,      # log2(200)/8: 20 kHz
    KCUT=0x7B43C4,      # that times 128/127: Cutoff 127 is 20 kHz
    KFX=0x001823,       # 100 Hz / (96 kHz sqrt 2)
    N0=0x0001DD,        # n0/8
    N1=0x631354,        # n1/8
    ONE8=0x100000,      # 1/8
    D1=0x62DDE9,        # d1/16
    D2=0x46A670,        # d2/8
    K0=0x10FFB1,        # k/128's polynomial in u = 4 fx: k0
    K1=0x3577C3,        # k1
    K2=0x266F4C,        # k2
    K3=0xF88E1C,        # k3
    K4=0xE93235,        # k4
    K5=0x0707AD,        # k5
    RC1=0x41E5E4,       # r/8's cubic in Reso: c1
    RC2=0xB73151,       # c2
    RC3=0x1D9EFE,       # c3
    K17=0x787878,       # 128/17/8
    QUARTER=0x200000,   # 1/4
    EIGHTH=0x100000,    # 1/8
    HC1=0x7F5FF0,       # the highpass's (1 + x)/2, x = e^(-2 pi 150/fs)
    HC2=0x7EBFE0,       # its x
    THIRD=0x2AAAAB,     # 1/3
)
# Drive: the input's gain is 1 + 7 Drive; the word is an eighth of it, 1/8 + v * 7/1024
DRIVE = lambda v: 0x100000 + v * 0xE000


def build(b, new_type):
    """Acid: the TB-303's ladder after Open303. CV and In in, Out; Cutoff, Reso and KBT sent as fractions
    (value << 16), Drive as an eighth of the gain it gives: the filter's coefficients are worked out on the DSP,
    in turns."""
    frac = "2002 7210 e3a0"                   # move.l d2,d0 / moveq #16,d1 / asl.l d1,d0: value << 16
    drive = "2002 c0fc e000 0680 0010 0000"   # move.l d2,d0 / mulu.w #$E000,d0 / addi.l #$100000,d0
    at = {n: i for i, n in enumerate(NAMES)}
    x = [0] * len(NAMES)
    for name, v in dict(CONSTANTS, CUT=64 << 16, RESO=40 << 16, DG=DRIVE(0), NWORDS=len(NAMES)).items():
        x[at[name]] = v
    audio_type(b, new_type, ASM, tuple(x),
               [Param("Cutoff", 127, at["CUT"], frac), Param("Reso", 127, at["RESO"], frac),
                Param("KBT", 127, at["KBT"], frac), Param("Drive", 127, at["DG"], drive)])
