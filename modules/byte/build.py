"""byte: how the module is built into the OS. tools/patch_rom.py calls build(b, type)
with the type module.json gives it."""
import os

from g1rom import Param, audio_type

ASM = os.path.join(os.path.dirname(os.path.abspath(__file__)), "byte.asm")


def build(b, new_type):
    """Byte: bytebeat, a counter and sixteen one-line formulas. CV, Reset and Master in, Out;
    Formula, Rate, A, B. The knobs reach the DSP as whole numbers: their routines shift the
    value down to the formula's number (16 of them over the knob), Rate's octaves (8) and B's
    shift (16); A goes as it is."""
    whole = "2002"                  # move.l d2,d0
    by8 = "2002 e688"               # move.l d2,d0 / lsr.l #3,d0: 0..15
    by16 = "2002 e888"              # move.l d2,d0 / lsr.l #4,d0: 0..7
    audio_type(b, new_type, ASM,
               (12 >> 3, 68 >> 4, 42, 84 >> 3, 0, 0, 0, 0, 0, 0, 0,
                0x7F, 0xFF, 0x80, 0x0CCCCD, 0x066666, 0x000400, 0x155555, 19),
               [Param("Formula", 127, 0, by8), Param("Rate", 127, 1, by16), Param("A", 127, 2, whole),
                Param("B", 127, 3, by8)],
               masters=(2,))
