"""chainvca: how the module is built into the OS. tools/patch_rom.py calls build(b, type)
with the type module.json gives it."""
import os

from g1rom import Param, audio_type

ASM = os.path.join(os.path.dirname(os.path.abspath(__file__)), "chainvca.asm")
FRAC = "2002 7210 e3a0"         # move.l d2,d0 / moveq #16,d1 / asl.l d1,d0: value << 16, a fraction
# Slew: k = 2^-(3 + value / 9) above 0, so a gain's time constant (1/k samples at 96 kHz) is about 0.1 ms at 1,
# 11 ms at 64 and 1.5 s at 127, nine steps an octave over the whole knob; 0 is none (k = 1). On the 68k: divu.w #9
# gives the octave (the quotient) and the step in it (the remainder), the step picks a mantissa from a table of nine,
# and the octave plus 3 shifts it right. (Until 2026-12-17 k was 2^-(value / 8): under 0.1 ms up to 24 and audible
# only above about 85, so most of the knob did nothing.)
MANTISSA = [min(round(2 ** 23 * 2 ** (-r / 9)), 0x7FFFFF) for r in range(9)]
SLEW_DEFAULT = 40               # 1.8 ms: a gate opens without a click


def slew_word(v):
    """Slew's k in Python, as the 68k works it out."""
    return 0x7FFFFF if v == 0 else MANTISSA[v % 9] >> (v // 9 + 3)


def build(b, new_type):
    """ChainVCA: Out = Chain + In g, g gliding to Offset + 4 CV amt CV, held to 0..1. In, CV and Chain; Out;
    Offset, CV amt, Slew."""
    table = b.put(b"".join(m.to_bytes(4, "big") for m in MANTISSA))
    slew = (f"2202 6724"                    # move.l d2,d1 / beq.s none
            f" 82fc 0009 2001 4840"         # divu.w #9,d1 / move.l d1,d0 / swap d0: the step
            f" 0280 0000000f"               # andi.l #15,d0
            f" 41f9 {table:08x} 2030 0400"  # lea table,a0 / move.l (a0,d0.w*4),d0
            f" 0281 0000ffff 5681 e2a8"     # andi.l #$FFFF,d1 / addq.l #3,d1 / lsr.l d1,d0: the octave + 3
            f" 6006"                        # bra.s done
            f" 203c 007fffff")              # none: move.l #$7FFFFF,d0 (k = 1)
    # chainvca.asm's X words: Offset, CV amt, k; its Y word: g
    audio_type(b, new_type, ASM, (0, 127 << 16, slew_word(SLEW_DEFAULT)),
               [Param("Offset", 127, 0, FRAC), Param("CV amt", 127, 1, FRAC), Param("Slew", 127, 2, slew)],
               y_init=(0,))
