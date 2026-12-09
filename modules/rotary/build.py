"""rotary: how the module is built into the OS. tools/patch_rom.py calls build(b, type)
with the type module.json gives it."""
import math
import os

from g1rom import Param, audio_type, audio_write, m68k

ASM = os.path.join(os.path.dirname(os.path.abspath(__file__)), "rotary.asm")
W = lambda v: round(v * 2 ** 23) & 0xFFFFFF        # a fraction as a 24-bit word
ROUNDS = 96000 / 8                 # the slow jobs' rounds a second (eight jobs, one a sample)
SPEED = lambda hz: 2 * hz / ROUNDS * 512           # a rotor's speed as its word: turns of 2 a round, by 512
HORN, DRUM = (0, 0.8, 6.7), (0, 0.7, 5.8)          # Hz at Speed 0, 1, 2 (Felucca's rotors)
LINE = 64                          # a line's samples; each line is written twice
DEFAULTS = (1, 64, 64, 50, 64, 100, 100)
K_SWING, K_TREM = 0.45, 0.4        # Doppler 127: the horn's delay swings 0.45 of the line; Tremolo 127: half of 0.8
DRUM_SWING, DRUM_TREM = 0.46, 0.53                 # the drum's share of both (Felucca: 0.2 of 0.5 %, 21 of 40 %)
K_ACC = 26                         # Accel: (v + 8) * 26 / 2^23 a round: 0.37 s at 64 (the drum four times that)


def words(*pairs):
    """A parameter's routine that writes several X words: each pair is (X word, 68k that leaves the word in
    d0 from the value in d3)."""
    return m68k("48e7 3030",          # movem.l d2-d3/a2-a3,-(sp)
                "262f 0018",          # move.l (24,sp),d3     the value
                "246f 0014",          # movea.l (20,sp),a2    the module
                *[part for x_word, code in pairs for part in (code, audio_write(x_word))],
                "4cdf 0c0c",          # movem.l (sp)+,d2-d3/a2-a3
                "4e75")


def build(b, new_type):
    """Rotary: a rotary speaker. Fast and In in, Left and Right out; Speed, Rate, Accel, Doppler, Tremolo,
    Horn, Drum. The knobs' laws are worked out here: the two rotors' speeds by Speed, Rate as a factor
    of 0.5 to 1.5 (halved), Accel's step, the delays' swing and the tremolo's two parts for horn and drum."""
    table = lambda values: b.put_once(b"".join(W(v).to_bytes(4, "big") for v in values))
    look_up = lambda at: f"41f9 {at:08x} 2030 3c00"     # lea table,a0 / move.l (a0,d3.l*4),d0
    mul = lambda k: f"2003 c0fc {round(k / 127 * 2 ** 23):04x}"          # move.l d3,d0 / mulu.w #,d0: value / 127 * k
    rest = " 223c 007fffff 9280 2001"                   # move.l #$7FFFFF,d1 / sub.l d0,d1 / move.l d1,d0: 1 less it
    frac = "2002 7210 e3a0"                             # move.l d2,d0 / moveq #16,d1 / asl.l d1,d0: value << 16
    rate = "2002 c0fc 8102 0680 0020 0000"              # move.l d2,d0 / mulu.w #33026,d0 / addi.l #$200000,d0
    accel = f"2002 5080 c0fc {K_ACC:04x}"               # move.l d2,d0 / addq.l #8,d0 / mulu.w #,d0
    horn, drum = table(SPEED(h) for h in HORN), table(SPEED(h) for h in DRUM)
    # the X words by name, in rotary.asm's order (its header); the two lines follow them
    names = ("JN TGH TGD FASTH FASTD RATE ACC FF SPH PHH SH CH SPD "
             "PHD AH AD TA TB TAD TBD LH LD HBA DBA NWORDS KX "
             "LO WI HBO TG3 D3 G3 DRV TG1 D1 G1 TG2 D2 G2").split()
    at = {n: i for i, n in enumerate(names)}
    x_init = [0] * len(names) + [0] * (4 * LINE)
    trem, swing = DEFAULTS[4] / 127 * K_TREM, DEFAULTS[3] / 127 * K_SWING
    values = dict(JN=1 << 16, TGH=W(SPEED(HORN[DEFAULTS[0]])), TGD=W(SPEED(DRUM[DEFAULTS[0]])),
                  FASTH=W(SPEED(HORN[2])), FASTD=W(SPEED(DRUM[2])), RATE=DEFAULTS[1] * 33026 + 0x200000,
                  ACC=(DEFAULTS[2] + 8) * K_ACC, SPH=W(SPEED(HORN[DEFAULTS[0]])), SPD=W(SPEED(DRUM[DEFAULTS[0]])),
                  AH=W(swing), AD=W(swing * DRUM_SWING), TB=W(trem), TA=W(1 - trem) - 1, TBD=W(trem * DRUM_TREM),
                  TAD=W(1 - trem * DRUM_TREM) - 1, LH=DEFAULTS[5] << 16, LD=DEFAULTS[6] << 16, NWORDS=len(x_init),
                  KX=W(1 - math.exp(-2 * math.pi * 800 / 96000)), HBO=len(names),
                  TG1=W(0.5), TG2=W(0.5), TG3=W(0.5), D1=W(0.5), D2=W(0.5), D3=W(0.5),
                  G1=DEFAULTS[5] << 16, G2=DEFAULTS[5] << 16, G3=DEFAULTS[6] << 16)
    for n, v in values.items():
        x_init[at[n]] = v
    audio_type(b, new_type, ASM, x_init,
               [Param("Speed", 2, at["TGH"], routine=lambda bd: bd.put(words((at["TGH"], look_up(horn)), (at["TGD"], look_up(drum))))),
                Param("Rate", 127, at["RATE"], rate), Param("Accel", 127, at["ACC"], accel),
                Param("Doppler", 127, at["AH"], routine=lambda bd: bd.put(words(
                    (at["AH"], mul(K_SWING)), (at["AD"], mul(K_SWING * DRUM_SWING))))),
                Param("Tremolo", 127, at["TB"], routine=lambda bd: bd.put(words(
                    (at["TB"], mul(K_TREM)), (at["TA"], mul(K_TREM) + rest),
                    (at["TBD"], mul(K_TREM * DRUM_TREM)), (at["TAD"], mul(K_TREM * DRUM_TREM) + rest)))),
                Param("Horn", 127, at["LH"], frac), Param("Drum", 127, at["LD"], frac)])
