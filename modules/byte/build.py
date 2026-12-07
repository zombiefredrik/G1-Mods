"""byte: how the module is built into the OS. tools/patch_rom.py calls build(b, type)
with the type module.json gives it."""
import os

from g1rom import Param, audio_type

ASM = os.path.join(os.path.dirname(os.path.abspath(__file__)), "byte.asm")


def build(b, new_type):
    """Byte: bytebeat, a counter and sixteen one-line formulas. CV, Reset and Master in, Out;
    Formula (0-15), Rate (0-7 octaves), A (0-127), B (0-15). The knobs reach the DSP as the whole
    numbers they are."""
    whole = "2002"                  # move.l d2,d0
    audio_type(b, new_type, ASM,
               (1, 4, 42, 10, 0, 0, 0, 0, 0, 0, 0,
                0x7F, 0xFF, 0x80, 0x0CCCCD, 0x066666, 0x000400, 0x155555, 19),
               [Param("Formula", 15, 0, whole), Param("Rate", 7, 1, whole), Param("A", 127, 2, whole),
                Param("B", 15, 3, whole)],
               masters=(2,))
