"""circles: how the module is built into the OS. tools/patch_rom.py calls build(b, type)
with the type module.json gives it."""
import os

from g1rom import Param, audio_type

ASM = os.path.join(os.path.dirname(os.path.abspath(__file__)), "circles.asm")

# X words 18-28
CONSTANTS = (
    0x7FFFFF,   # [18] 1
    0x7AE148,   # [19] 0.96: the stretch is 3.84 s^2 u^2
    0x733333,   # [20] 0.9: a partial past it (near Nyquist) is silent
    0x200000,   # [21] 0.25, and the cosine's first coefficient
    0x0020C5,   # [22] 1e-3: eps = d^4 / 1000 + 4e-6
    0x000022,   # [23] 4e-6
    0x07AE14,   # [24] 0.06: Position's offset, 0.03, times u
    0x000788,   # [25] cos(pi v) / 4 = c0 + z (c1 + z (c2 + z (c3 + z c4))), z = (2 v)^2: c4
    0xFF5516,   # [26] c3
    0x081E10,   # [27] c2
    0xD88586,   # [28] c1
)
# X words 32-47: n/16 for the partials n = 1..16
PARTIALS = tuple(min(n * 0x080000, 0x7FFFFF) for n in range(1, 17))


def build(b, new_type):
    """Circles: a modal resonator of 16 partials. Master, three CVs and In (the exciter) in, Out;
    Pitch, Structure, Brightness, Damping, Position, Level. Pitch's law is worked out on the 68k
    when the knob moves, as the TZFM's is; the rest go as fractions."""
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
    frac = "2002 7210 e3a0"                   # move.l d2,d0 / moveq #16,d1 / asl.l d1,d0: value << 16
    audio_type(b, new_type, ASM,
               (0x010000, 0, 100 << 16, 90 << 16, 30 << 16, 100 << 16) + (0,) * 12 + CONSTANTS + (0, 0, 128)
               + PARTIALS + (0,) * 80,
               [Param("Pitch", 127, 0, ratio), Param("Structure", 127, 1, frac), Param("Brightness", 127, 2, frac),
                Param("Damping", 127, 3, frac), Param("Position", 127, 4, frac), Param("Level", 127, 5, frac)],
               masters=(0,))
