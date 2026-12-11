"""chip: how the module is built into the OS. tools/patch_rom.py calls build(b, type)
with the type module.json gives it."""
import os

from g1rom import Param, audio_type

ASM = os.path.join(os.path.dirname(os.path.abspath(__file__)), "chip.asm")

# the X words, in chip.asm's order (its list says what each is); the tables start at the last of them: the four
# duties, then the eight waves
NAMES = ("TJ INC SHW TAP THR WADR L15 ST15 L23 ST23 POS NEG MID N15 MFFF ONEI M23 MFF LEVEL4 NWORDS ND0 "
         "PITCH FINE ND1 SHAPE SMAX S64 ONEA SIX ND2 DOFF WOFF PH JM T0").split()
CONSTANTS = dict(
    POS=0x7FFFFF, NEG=0x800000,     # 1 and -1
    MID=0x780000,                   # 7.5 << 20: a nibble's middle
    N15=15, MFFF=0xFFF, ONEI=1, ONEA=1, SIX=6,
    M23=0x7FFFFF, MFF=0xFF0000,     # the 23-bit register's bits; its top eight, a bit up
    SMAX=0x7F0000, S64=0x400000,    # the knob's top; Shape 64
    L15=1, L23=1,                   # the two registers start at 1
)
MODES = ("pulse", "wave", "noise", "tri", "pwm", "cmb5", "cmb6", "noise23")
# the pulse's four duties, as where the phase / 2 turns it low (1/8, 1/4, 1/2, 3/4)
DUTIES = (0x100000, 0x200000, 0x400000, 0x600000)
# the eight waves of Mode 1, 32 steps of 4 bits each, four steps a word from bit 0 up:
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


def distances(jump, labels):
    """How far each label is, in words, from the jump that goes to it (chip.asm's labels)."""
    place, n = {}, 0
    for line in open(ASM):
        c = line.split(";")[0].strip()
        if c.endswith(":"):
            place[c[:-1]] = n
        elif c:
            n += 1
    return [place[l] - place[jump] for l in labels]


def build(b, new_type):
    """Chip: a chip tune oscillator in eight modes. Master and a CV for Shape in, Out; Pitch, Fine,
    Mode (0-7), Shape, Level. Pitch's and Fine's laws are worked out on the 68k when a knob moves,
    as the TZFM's are; Mode sends where its code is, as its distance from the jump that goes there."""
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
    quarter = "2002 720e e3a0"                # move.l d2,d0 / moveq #14,d1 / asl.l d1,d0: a quarter of that
    turns = distances("jumpt", [f"t{k}" for k in range(3)])
    modes = distances("jumpm", MODES)
    at = {n: i for i, n in enumerate(NAMES)}
    place = b.put(b"".join(v.to_bytes(4, "big") for v in modes))
    mode = f"2002 41f9 {place:08x} 2030 0400"     # move.l d2,d0 / lea table,a0 / move.l (a0,d0.w*4),d0
    first = at["T0"]                          # the tables: the four duties, the eight waves
    values = dict(CONSTANTS, TJ=turns[0], PITCH=0x010000, FINE=0x400000, SHAPE=64 << 16, SHW=64 << 16, TAP=6,
                  THR=DUTIES[2], LEVEL4=100 << 14, JM=modes[0], DOFF=first, WOFF=first + 4,
                  NWORDS=first + len(DUTIES) + len(WAVES))
    values.update({f"ND{k}": turns[(k + 1) % 3] for k in range(3)})
    x = [0] * len(NAMES)
    for name, v in values.items():
        x[at[name]] = v
    audio_type(b, new_type, ASM, tuple(x[:first]) + DUTIES + WAVES,
               [Param("Pitch", 127, at["PITCH"], ratio), Param("Fine", 127, at["FINE"], cents),
                Param("Mode", 7, at["JM"], mode), Param("Shape", 127, at["SHAPE"], frac),
                Param("Level", 127, at["LEVEL4"], quarter)],
               masters=(0,))
