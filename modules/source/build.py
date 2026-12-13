"""source: how the module is built into the OS. tools/patch_rom.py calls build(b, type)
with the type module.json gives it."""
import os

from g1rom import Param, control_type

ASM = os.path.join(os.path.dirname(os.path.abspath(__file__)), "source.asm")
# the X words (source.asm's list): ten constants, the seven parameters' words, the state
X = (0x100000, 0x200000, 0x00FFFF, 0x7FFFFF, 0x400000, 255, 0x7F0000, 0x3FFFFF, 0xC00000, 1,
     0x400000, 8, 0x400000, 0, 0, 0, 255,
     0x2F6B1D, 0, 0, 0, 0x009C35, 0, 0, 0, 0, 0, 0, 0, 0, 156, 0, 0, 0, 0, 0, 0,
     0, 0, 0)               # [37] X1 owed, [38] X2 owed, [39] which is first when both are
WORD = "2002 4840 4240"     # v << 16:  move.l d2,d0 / swap d0 / clr.w d0


def build(b, new_type):
    """Source: Clk, Rst, Data and two CVs in; X1, X2, Smooth and Gate out; Prob, Length, Spread, Bias,
    Slew, Mode and Bits; eight LEDs, the newest 8 bits (X word 30)."""
    control_type(b, new_type, ASM, X,
                 [Param("Prob", 127, 10, WORD),
                  # Length: v = 0..15 for 1..16, as the shift 15 - v     moveq #15,d0 / sub.l d2,d0
                  Param("Length", 15, 11, "700f 9082"),
                  Param("Spread", 127, 12, WORD),
                  # Bias, around 0: (v - 64) << 16
                  #   move.l d2,d0 / moveq #64,d1 / sub.l d1,d0 / swap d0 / clr.w d0
                  Param("Bias", 127, 13, "2002 7240 9081 4840 4240"),
                  # Slew: the shift v / 8, 0..15     move.l d2,d0 / lsr.l #3,d0
                  Param("Slew", 127, 14, "2002 e688"),
                  Param("Mode", 2, 15),
                  # Bits: v = 0..5 for 3..8 bits, the mask $FF without its low 5 - v bits
                  #   moveq #5,d1 / sub.l d2,d1 / move.l #$FF,d0 / lsr.l d1,d0 / lsl.l d1,d0
                  Param("Bits", 5, 16, "7205 9282 203c 000000ff e2a8 e3a8")],
                 bits=(30, 0xFF))
