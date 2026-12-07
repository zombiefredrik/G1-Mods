"""chip: how the module is built into the OS. tools/patch_rom.py calls build(b, type)
with the type module.json gives it."""
import os

from g1rom import Param, audio_type

ASM = os.path.join(os.path.dirname(os.path.abspath(__file__)), "chip.asm")

# X words 14-30
CONSTANTS = (
    0x400000,   # [14] 0.5 (and Shape 64)
    0x7FFFFF,   # [15] 1
    0x800000,   # [16] -1
    0x780000,   # [17] 7.5 << 20: a nibble's middle
    0x00000F,   # [18] 15
    0x7F0000,   # [19] $7F0000: the knob's top
    0x000000,   # [20] 0
    0x000FFF,   # [21] $FFF
    0x0000FF,   # [22] $FF
    0x000001,   # [23] 1
    0x000002,   # [24] 2
    0x000003,   # [25] 3
    0x000004,   # [26] 4
    0x000005,   # [27] 5
    0x000006,   # [28] 6
    0x000007,   # [29] 7
    0x000010,   # [30] 16
)
# X words 32-35: the pulse's four duties, as where the phase / 2 turns it low (1/8, 1/4, 1/2, 3/4)
DUTIES = (0x100000, 0x200000, 0x400000, 0x600000)
# X words 36-99: the eight waves of Mode 1, 32 steps of 4 bits each, four steps a word from bit 0 up:
# triangle, saw, square, sine, organ (a sine and its second), clarinet (a sine and its third), stairs, random
WAVES = (
    0x003210, 0x007654, 0x00BA98, 0x00FEDC, 0x00CDEF, 0x0089AB, 0x004567, 0x000123,
    0x001100, 0x003322, 0x005544, 0x007766, 0x009988, 0x00BBAA, 0x00DDCC, 0x00FFEE,
    0x00FFFF, 0x00FFFF, 0x00FFFF, 0x00FFFF, 0x000000, 0x000000, 0x000000, 0x000000,
    0x00CBA8, 0x00FFED, 0x00DEFF, 0x008ABC, 0x003457, 0x000012, 0x002100, 0x007543,
    0x00DCA9, 0x00DDEE, 0x0089AB, 0x007777, 0x008888, 0x004567, 0x001122, 0x006532,
    0x00DCB9, 0x00ABCD, 0x00DCBA, 0x009BCD, 0x002346, 0x005432, 0x002345, 0x006432,
    0x001111, 0x003333, 0x005555, 0x007777, 0x009999, 0x00BBBB, 0x00DDDD, 0x00FFFF,
    0x00203E, 0x00B321, 0x000007, 0x004EFB, 0x000352, 0x00E27F, 0x008122, 0x00BF92,
)


def build(b, new_type):
    """Chip: a chip tune oscillator in eight modes. Master and a CV for Shape in, Out; Pitch, Fine,
    Mode (0-7), Shape, Level. Pitch's and Fine's laws are worked out on the 68k when a knob moves,
    as the TZFM's are; Mode goes as it is."""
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
    whole = "2002"                            # move.l d2,d0
    audio_type(b, new_type, ASM,
               (0x010000, 0x400000, 0, 64 << 16, 100 << 16, 0, 1, 1) + (0,) * 6 + CONSTANTS + (100,) + DUTIES + WAVES,
               [Param("Pitch", 127, 0, ratio), Param("Fine", 127, 1, cents), Param("Mode", 7, 2, whole),
                Param("Shape", 127, 3, frac), Param("Level", 127, 4, frac)],
               masters=(0,))
