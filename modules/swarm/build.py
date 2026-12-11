"""swarm: how the module is built into the OS. tools/patch_rom.py calls build(b, type)
with the type module.json gives it."""
import os

from g1rom import Param, audio_type

ASM = os.path.join(os.path.dirname(os.path.abspath(__file__)), "swarm.asm")

# the X words, in swarm.asm's order (its list says what each is)
NAMES = ("TJ NINC NWORDS ND0 PITCH FINE DETUNE K047 ND1 HP K0245 ND2 QUART INC P DEL Q C1 E2 CLEAN E3 E4 E5 "
         "E6 E7 SHN SP1 SP0 M G16 K75 F BP LP LEVEL4").split()
# where the seven saws began: apart and uneven (evenly spaced they would sum to one saw seven times as high)
STARTS = (10866024, 5061658, 13248078, 1620223, 2430558, 3158480, 12270483)
CONSTANTS = dict(
    K047=0x060000,      # 0.047: delta = inc * 0.047 * d^2
    K0245=0x032000,     # 0.0245: the highpass's f = (inc * 64) (0.0245 + 2 h^2)
    K75=0x600000,       # 0.75
    QUART=0x200000,     # 1/4
    C1=STARTS[0], **{f"E{i + 1}": (STARTS[i] - STARTS[i - 1]) % (1 << 24) for i in range(1, 7)},
)
DRIVE = lambda v: (128 + 15 * v) << 12      # (1 + 15 v / 128) / 16


def distances(jump, labels):
    """How far each label is, in words, from the jump that goes to it (swarm.asm's labels)."""
    place, n = {}, 0
    for line in open(ASM):
        c = line.split(";")[0].strip()
        if c.endswith(":"):
            place[c[:-1]] = n
        elif c:
            n += 1
    return [place[l] - place[jump] for l in labels]


def build(b, new_type):
    """Swarm: seven detuned sawtooths, an overdrive and a highpass that follows the pitch, a slave
    oscillator. Master and two CVs in, Out; Pitch, Fine, Detune, HP, Drive, Level, Clean. Pitch's
    and Fine's laws are worked out on the 68k when a knob moves, as the TZFM's are."""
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
    drive = "2002 c0fc 000f 0680 0000 0080 720c e3a0"   # d0 = (15 v + 128) << 12: (1 + 15 v / 128) / 16
    turns = distances("jumpt", [f"t{k}" for k in range(3)])
    at = {n: i for i, n in enumerate(NAMES)}
    values = dict(CONSTANTS, TJ=turns[0], PITCH=0x010000, FINE=0x400000, DETUNE=40 << 16, HP=20 << 16, G16=DRIVE(30),
                  LEVEL4=100 << 14, CLEAN=1 << 16, M=0x400000, NWORDS=len(NAMES))
    values.update({f"ND{k}": turns[(k + 1) % 3] for k in range(3)})
    x = [0] * len(NAMES)
    for name, v in values.items():
        x[at[name]] = v
    audio_type(b, new_type, ASM, tuple(x),
               [Param("Pitch", 127, at["PITCH"], ratio), Param("Fine", 127, at["FINE"], cents),
                Param("Detune", 127, at["DETUNE"], frac), Param("HP", 127, at["HP"], frac),
                Param("Drive", 127, at["G16"], drive), Param("Level", 127, at["LEVEL4"], quarter),
                Param("Clean", 1, at["CLEAN"], frac)],
               masters=(0,))
