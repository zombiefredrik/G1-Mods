"""op4: how the module is built into the OS. tools/patch_rom.py calls build(b, type)
with the type module.json gives it."""
import os

from g1rom import Param, audio_type, audio_write, m68k

ASM = os.path.join(os.path.dirname(os.path.abspath(__file__)), "op4.asm")
W = lambda v: min(round(v * 2 ** 23), 0x7FFFFF) & 0xFFFFFF       # a fraction as a 24-bit word
OPS = (1, 2, 3, 4)
ENV_RATE = 12000                    # an envelope's job comes this many times a second
# A level knob (an operator's Level and Sustain): half a decibel a step under the top, 0 is silence
LEVEL = [0.0] + [10 ** (-(127 - v) * 0.5 / 20) for v in range(1, 128)]
# Attack: the time to the top, 0.5 ms to 10 s, as the step a visit
ATTACK_S = [0.0005 * 20000 ** (v / 127) for v in range(128)]
ATTACK = [min(0.99, 1 / (t * ENV_RATE)) for t in ATTACK_S]
# Decay and Release: the time to fall 60 dB of the way, 5 ms to 30 s, as the part of the way a visit
FALL_S = [0.005 * 6000 ** (v / 127) for v in range(128)]
FALL = [1 - 1000 ** (-1 / (t * ENV_RATE)) for t in FALL_S]
FEEDBACK = round(0.25 / 127 * 2 ** 23)          # Feedback's step: at 127 a full operator 4 moves its own phase half a cycle
# The eight algorithms: which operator goes into which one's phase, and which are heard
WAYS = ("M34", "M23", "M24", "M12", "M13", "M14")
ALGORITHMS = [({"M34", "M23", "M12"}, {1}),          # 1  4 > 3 > 2 > 1
              ({"M24", "M23", "M12"}, {1}),          # 2  4 and 3 > 2 > 1
              ({"M14", "M23", "M12"}, {1}),          # 3  4 and (3 > 2) > 1
              ({"M34", "M13", "M12"}, {1}),          # 4  (4 > 3) and 2 > 1
              ({"M34", "M12"}, {1, 3}),              # 5  4 > 3, 2 > 1
              ({"M34", "M24", "M14"}, {1, 2, 3}),    # 6  4 > 3, 2 and 1
              ({"M34"}, {1, 2, 3}),                  # 7  4 > 3; 2; 1
              (set(), {1, 2, 3, 4})]                 # 8  all four heard
# The knobs as the module comes: an electric piano's two pairs, no velocity wired
#           Ratio Fine Detune Level Attack Decay Sustain Release Velocity
DEFAULTS = {1: (1, 0, 64, 120, 0, 92, 0, 45, 0),
            2: (14, 0, 64, 82, 0, 60, 0, 45, 0),
            3: (1, 0, 67, 120, 0, 92, 0, 45, 0),
            4: (1, 0, 64, 98, 0, 80, 0, 45, 0)}
ALGORITHM, FEEDBACK_KNOB, BRIGHT, LEVEL_KNOB = 4, 0, 127, 100
NAMES = (
             "PH INC4 PHA4 FBG GB4 GA4 O4 F4 C4 INC3 PHA3 M34 GB3 GA3 O3 C3 SA INC2 PHA2 M23 M24 GB2 GA2 C2 "
             "INC1 PHA1 M12 M13 M14 GB1 GA1 C1 LVL VAL JPE JNO GT TRG OFF NV BRT BNOW NWORDS M34B M23B M24B "
             "M12B M13B M14B AR4 DR4 SUS4 RR4 E4 LV4 VS4 LB4 LA4 DST4 NXP4 AR3 DR3 SUS3 RR3 E3 LV3 VS3 LB3 LA3 "
             "DST3 NXP3 AR2 DR2 SUS2 RR2 E2 LV2 VS2 LB2 LA2 DST2 NXP2 AR1 DR1 SUS1 RR1 E1 LV1 VS1 LB1 LA1 DST1 "
             "NXP1 FIN4 DET4 CRS4 FIN3 DET3 CRS3 FIN2 DET2 CRS2 FIN1 DET1 CRS1").split()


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
    """Op4: a voice of four operators. Master, Gate, Vel, Bright and an input an operator in; Out and Out 3.
    The knobs' laws are worked out here: a level and the envelope's steps from tables, a ratio as it is,
    Fine and Detune as a slave oscillator's, the algorithm as ten words (its six ways and which are heard)."""
    table = lambda values: b.put_once(b"".join(W(v).to_bytes(4, "big") for v in values))
    look_up = lambda at: f"41f9 {at:08x} 2030 2c00"      # lea table,a0 / move.l (a0,d2.l*4),d0
    look_up3 = lambda at: f"41f9 {at:08x} 2030 3c00"     # the same by d3, inside words()
    level, attack, fall = look_up(table(LEVEL)), look_up(table(ATTACK)), look_up(table(FALL))
    ratio = ("2002 7212 e3a0"                 # move.l d2,d0 / moveq #18,d1 / asl.l d1,d0: the ratio / 32
             " 6606 203c 0002 0000")          # bne.s / move.l #$20000,d0: Ratio 0 is a half
    fine = "2002 720f e3a0 0680 0040 0000"    # move.l d2,d0 / moveq #15,d1 / asl.l d1,d0 / addi.l #$400000,d0: (1 + v / 128) / 2
    cents = ("2002 4880 48c0 7240 9081"       # d0 = v - 64
             " 2200 c3c0 c3fc 00b3 e089"      # move.l d0,d1 / muls.w d0,d1 / muls.w #179,d1 / lsr.l #8,d1
             " c1fc 0977"                     # muls.w #2423,d0
             " d081 0680 0040 0000")          # add.l d1,d0 / addi.l #$400000,d0: 2^((v - 64) / 1200) / 2
    frac = "2002 7210 e3a0"                   # move.l d2,d0 / moveq #16,d1 / asl.l d1,d0: value << 16
    feedback = f"2002 c0fc {FEEDBACK:04x}"    # move.l d2,d0 / mulu.w #,d0
    at = {n: i for i, n in enumerate(NAMES)}
    one = lambda on: 0x7FFFFF if on else 0
    algorithm = [(at[w + "B"], look_up3(b.put_once(b"".join(one(w in ways).to_bytes(4, "big") for ways, _ in ALGORITHMS))))
                 for w in WAYS]
    algorithm += [(at[f"C{k}"], look_up3(b.put_once(b"".join(one(k in heard).to_bytes(4, "big") for _, heard in ALGORITHMS))))
                  for k in OPS]

    x_init = [0] * len(NAMES)
    ways, heard = ALGORITHMS[ALGORITHM]
    values = dict(JPE=at["AR4"], JNO=1 << 16, OFF=0x800000, NV=0x7F0000, BRT=BRIGHT << 16, BNOW=BRIGHT << 16,
                  NWORDS=len(NAMES), LVL=LEVEL_KNOB << 16, FBG=FEEDBACK_KNOB * FEEDBACK)
    for w in WAYS:
        values[w + "B"] = values[w] = one(w in ways)
    for k in OPS:
        r, f, d, lv, a, dc, s, rl, vs = DEFAULTS[k]
        values.update({f"C{k}": one(k in heard), f"CRS{k}": (r << 18) or 0x20000, f"FIN{k}": 0x400000 + (f << 15),
                       f"DET{k}": W(2 ** ((d - 64) / 1200) / 2), f"LV{k}": W(LEVEL[lv]), f"AR{k}": W(ATTACK[a]),
                       f"DR{k}": W(FALL[dc]), f"SUS{k}": W(LEVEL[s]), f"RR{k}": W(FALL[rl]), f"VS{k}": vs << 16,
                       f"DST{k}": at[f"GB{k}"], f"NXP{k}": at[f"AR{k - 1 if k > 1 else 4}"]})
    for n, v in values.items():
        x_init[at[n]] = v

    params = []
    for k in OPS:
        params += [Param(f"{k} Ratio", 31, at[f"CRS{k}"], ratio), Param(f"{k} Fine", 127, at[f"FIN{k}"], fine),
                   Param(f"{k} Detune", 127, at[f"DET{k}"], cents), Param(f"{k} Level", 127, at[f"LV{k}"], level),
                   Param(f"{k} Attack", 127, at[f"AR{k}"], attack), Param(f"{k} Decay", 127, at[f"DR{k}"], fall),
                   Param(f"{k} Sustn", 127, at[f"SUS{k}"], level), Param(f"{k} Rel", 127, at[f"RR{k}"], fall),
                   Param(f"{k} Vel", 127, at[f"VS{k}"], frac)]
    params += [Param("Algo", 7, at["M34B"], routine=lambda bd: bd.put(words(*algorithm))),
               Param("Feedback", 127, at["FBG"], feedback), Param("Bright", 127, at["BRT"], frac),
               Param("Level", 127, at["LVL"], frac)]
    audio_type(b, new_type, ASM, x_init, params, masters=(0,))
