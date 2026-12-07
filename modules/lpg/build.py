"""lpg: how the module is built into the OS. tools/patch_rom.py calls build(b, type)
with the type module.json gives it."""
import os

from g1rom import Param, audio_type

ASM = os.path.join(os.path.dirname(os.path.abspath(__file__)), "lpg.asm")

# The knob laws, worked out on the 68k when a knob moves; the DSP code only multiplies.
# n = 128 - value in all of them.
KSHORT = lambda v: ((((128 - v) ** 4) >> 13) * 41943 >> 14) + 84      # 0.01 (n / 128)^4 + 0.00001
DAMP = lambda v: ((128 - v) ** 2 * 39322 >> 8) + 41943                 # q / 2 = 0.3 (n / 128)^2 + 0.005
FULL = lambda v: (v << 16) + (v << 9) + (v << 2)                       # value / 127: 127 is 1


def build(b, new_type):
    """LPG: a vactrol low pass gate. In, Ping and CV, Out; Decay, Level, VCA, Ring, Ping."""
    fr = lambda x: round(x * 2 ** 23)
    kshort = ("707f 9082 5280 c0c0 c0c0"      # moveq #127,d0 / sub.l d2,d0 / addq.l #1,d0 / mulu.w d0,d0 / mulu.w d0,d0: n^4
              " 720d e2a8 c0fc a3d7"          # moveq #13,d1 / lsr.l d1,d0 / mulu.w #41943,d0
              " 720e e2a8 7254 d081")         # moveq #14,d1 / lsr.l d1,d0 / moveq #84,d1 / add.l d1,d0
    damp = ("707f 9082 5280 c0c0"             # n^2
            " c0fc 999a e088"                 # mulu.w #39322,d0 / lsr.l #8,d0
            " 0680 0000 a3d7")                # addi.l #41943,d0
    full = ("2002 7210 e3a0"                  # move.l d2,d0 / moveq #16,d1 / asl.l d1,d0
            " 2202 e581 d081 ef81 d081")      # move.l d2,d1 / asl.l #2,d1 / add.l d1,d0 / asl.l #7,d1 / add.l d1,d0
    audio_type(b, new_type, ASM,
               (KSHORT(80), FULL(0), FULL(127), DAMP(48), FULL(64), 0, 0, 0, 0, 0, 0, 0, 0, 0,
                0x7FFFFF, fr(0.1), fr(0.05), 290, 1, fr(0.25), fr(0.2), fr(0.005), fr(0.5), fr(0.2),
                fr(0.002), fr(0.4), fr(1 / 3), fr(0.75), 29),
               [Param("Decay", 127, 0, kshort), Param("Level", 127, 1, full), Param("VCA", 127, 2, full),
                Param("Ring", 127, 3, damp), Param("Ping", 127, 4, full)])
