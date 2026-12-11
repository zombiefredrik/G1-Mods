"""circles: how the module is built into the OS. tools/patch_rom.py calls build(b, type)
with the type module.json gives it."""
import os

from g1rom import Param, audio_type

ASM = os.path.join(os.path.dirname(os.path.abspath(__file__)), "circles.asm")

# the X words, in circles.asm's order (its list says what each is); the partials' block starts at the last of
# them, 80 words
NAMES = ("TJ U POFF NWORDS LEVEL ND1 ONEB R G K096 EIGHTH ST PEND1 ND3 EIGHTHB SIXT PEND3 PBS ND0 PITCH "
         "ONEA F0 STRUCT S BRIGHT B DAMP Q25A G0 KE1 KE0 EPS ND2 POS K006 ONEC QMAX CK4 CK3 CK2 "
         "CK1 Q25B C P0").split()
CONSTANTS = dict(
    ONEA=0x7FFFFF, ONEB=0x7FFFFF, ONEC=0x7FFFFF,    # 1
    K096=0x7AE148,      # 0.96: the stretch is 3.84 s^2 u^2
    EIGHTH=0x100000, EIGHTHB=0x100000,              # 1/8
    QMAX=0x400000,      # 1/2: a partial past it (a quarter of the sample rate) is silent
    Q25A=0x200000, Q25B=0x200000,                   # 1/4, and the cosine's first coefficient
    KE1=0x0020C5,       # 1e-3: eps = d^4 / 1000 + 4e-6
    KE0=0x000022,       # 4e-6
    K006=0x07AE14,      # 0.06: Position's offset, 0.03, times u
    CK4=0x000788,       # cos(pi v) / 4 = c0 + z (c1 + z (c2 + z (c3 + z c4))), z = (2 v)^2: c4
    CK3=0xFF5516,       # c3
    CK2=0x081E10,       # c2
    CK1=0xD88586,       # c1
    SIXT=0x080000,      # 1/16
)

def distances(jump, labels):
    """How far each label is, in words, from the jump that goes to it (circles.asm's labels)."""
    place, n = {}, 0
    for line in open(ASM):
        c = line.split(";")[0].strip()
        if c.endswith(":"):
            place[c[:-1]] = n
        elif c:
            n += 1
    return [place[l] - place[jump] for l in labels]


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
    at = {n: i for i, n in enumerate(NAMES)}
    stages = distances("jumpt", [f"s{k}" for k in range(4)])
    first = at["P0"]                          # the partials' 80 words start at the last named one, five each: an
                                              # output, three coefficients, the other output
    values = dict(CONSTANTS, TJ=stages[0], PITCH=0x010000, STRUCT=0, BRIGHT=100 << 16, DAMP=90 << 16, POS=30 << 16,
                  LEVEL=100 << 16, U=CONSTANTS["SIXT"], POFF=first + 1, PBS=first + 1,
                  PEND1=first + 79, PEND3=first + 79, NWORDS=first + 80)
    values.update({f"ND{k}": stages[(k + 1) % 4] for k in range(4)})
    x = [0] * len(NAMES)
    for name, v in values.items():
        x[at[name]] = v
    audio_type(b, new_type, ASM, tuple(x) + (0,) * 79,
               [Param("Pitch", 127, at["PITCH"], ratio), Param("Structure", 127, at["STRUCT"], frac),
                Param("Brightness", 127, at["BRIGHT"], frac), Param("Damping", 127, at["DAMP"], frac),
                Param("Position", 127, at["POS"], frac), Param("Level", 127, at["LEVEL"], frac)],
               masters=(0,))
