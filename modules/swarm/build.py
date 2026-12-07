"""swarm: how the module is built into the OS. tools/patch_rom.py calls build(b, type)
with the type module.json gives it."""
import os

from g1rom import Param, audio_type

ASM = os.path.join(os.path.dirname(os.path.abspath(__file__)), "swarm.asm")


def build(b, new_type):
    """Swarm: seven detuned sawtooths, an overdrive and a highpass that follows the pitch, a slave
    oscillator. Master and two CVs in, Out; Pitch, Fine, Detune, HP, Drive, Level, Clean. Pitch's
    and Fine's laws are worked out on the 68k when a knob moves, as the TZFM's are."""
    # Pitch: the ratio 2^((v - 64) / 12) as 8.16. The semitones split into octaves and a rest
    # 0..11 (a division rounded down), the rest looked up, the octaves a shift.
    table = b.put(b"".join(round(2 ** (k / 12) * 65536).to_bytes(4, "big") for k in range(12)))
    ratio = ("2002 4880 48c0 7240 9081"       # move.l d2,d0 / ext.w d0 / ext.l d0 / moveq #64,d1 / sub.l d1,d0
             " 81fc 000c"                     # divs.w #12,d0        the octaves; the rest in the high word
             " 2200 4841 4a41 6c06"           # move.l d0,d1 / swap d1 / tst.w d1 / bge.s
             " 5340 0641 000c"                # subq.w #1,d0 / addi.w #12,d1       rounded down
             " 0281 0000 000f"                # andi.l #$F,d1
             f" 41f9 {table:08x} 2230 1400"   # lea table,a0 / move.l (a0,d1.w*4),d1
             " 4a40 6c06 4440 e0a9 6002"      # tst.w d0 / bge.s / neg.w d0 / lsr.l d0,d1 / bra.s
             " e1a9 2001")                    # lsl.l d0,d1 / move.l d1,d0
    # Fine: 2^((v - 64) / 1200) / 2 as a fraction, by its quadratic (within 0.2 cent)
    cents = ("2002 4880 48c0 7240 9081"       # d0 = v - 64
             " 2200 c3c0 c3fc 00b3 e089"      # move.l d0,d1 / muls.w d0,d1 / muls.w #179,d1 / lsr.l #8,d1
             " c1fc 0977"                     # muls.w #2423,d0
             " d081 0680 0040 0000")          # add.l d1,d0 / addi.l #$400000,d0
    frac = "2002 7210 e3a0"                   # move.l d2,d0 / moveq #16,d1 / asl.l d1,d0: value << 16
    audio_type(b, new_type, ASM,
               (0x010000, 0x400000, 40 << 16, 20 << 16, 30 << 16, 100 << 16, 1 << 16,
                # the seven phases: apart and uneven (evenly spaced they would sum to one saw seven times as high)
                10866024, 5061658, 13248078, 1620223, 2430558, 3158480, 12270483,
                0, 0, 0, 0, 0, 0, 0, 0, 0x060000, 0x032000, 0x7FFFFF, 0x600000, 27),
               [Param("Pitch", 127, 0, ratio), Param("Fine", 127, 1, cents), Param("Detune", 127, 2, frac),
                Param("HP", 127, 3, frac), Param("Drive", 127, 4, frac), Param("Level", 127, 5, frac),
                Param("Clean", 127, 6, frac)],
               masters=(0,))
