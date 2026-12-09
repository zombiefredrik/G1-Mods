"""chiparp: how the module is built into the OS. tools/patch_rom.py calls build(b, type)
with the type module.json gives it."""
import os

from g1rom import Param, control_type

ASM = os.path.join(os.path.dirname(os.path.abspath(__file__)), "chiparp.asm")
# the X words (chiparp.asm's list): seven constants, the seven parameters' words, the state
X = (0x100000, 0x400000, 0x200000, 0x060000, 0x7FFFFF, 48000, 350,
     50, 3, 0, 0x020000, 0x038000, 0x060000, 0x060000,
     0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0)
# a note: (v - 64) semitones of $8000
#   move.l d2,d0 / moveq #64,d1 / sub.l d1,d0 / swap d0 / clr.w d0 / asr.l #1,d0
NOTE = "2002 7240 9081 4840 4240 e280"


def build(b, new_type):
    """ChipArp: Clk, Rst and two note CVs in; Pitch and Trig out; Rate, Steps, four notes and Oct; four
    LEDs, the chord's note (the bits of X word 19)."""
    control_type(b, new_type, ASM, X,
                 [Param("Rate", 127, 7),
                  # Steps: v = 0..2 for 2..4     moveq #2,d0 / add.l d2,d0
                  Param("Steps", 2, 8, "7002 d082"),
                  Param("Note 1", 88, 9, NOTE),
                  Param("Note 2", 88, 10, NOTE),
                  Param("Note 3", 88, 11, NOTE),
                  Param("Note 4", 88, 12, NOTE),
                  # Oct: v = 0..2 for 1..3 octaves, the limit (v + 1) * 12 semitones
                  #   move.l d2,d0 / addq.l #1,d0 / mulu.w #6,d0 / swap d0 / clr.w d0
                  Param("Oct", 2, 13, "2002 5280 c0fc 0006 4840 4240")],
                 bits=(19, 0x0F))
