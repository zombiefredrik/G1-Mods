"""lucy: how the module is built into the OS. tools/patch_rom.py calls build(b, type)
with the type module.json gives it."""
import os

from g1rom import Param, control_type, m68k, osa

ASM = os.path.join(os.path.dirname(os.path.abspath(__file__)), "lucy.asm")
RATE_CODE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "lucy_d.m68k")   # lucy_d.s, by tools/m68kasm.sh
W = lambda v: min(round(v * 2 ** 23), 0x7FFFFF) & 0xFFFFFF       # a fraction as a 24-bit word
CH = (1, 2, 3, 4)
# Rate: a channel's steps a beat, as 48 times it (a whole number, so the channels' steps are whole multiples of
# one another's and they never drift apart)
RATES = [("/16", 3), ("/12", 4), ("/8", 6), ("/6", 8), ("/4", 12), ("/3", 16), ("/2", 24), ("/1.5", 32), ("x1", 48),
         ("x1.5", 72), ("x2", 96), ("x3", 144), ("x4", 192), ("x6", 288), ("x8", 384), ("x12", 576), ("x16", 768),
         ("x24", 1152), ("x32", 1536), ("x48", 2304)]
# Pulses: how many pulses of Clk are a beat (24: the ClkGen's first output and a MIDI clock as they are; 4: its
# second output). A pulse takes a channel's place (-1..1, a pair of steps) D = rate / (48 n) on; the DSP has D / 64
# as 48 bits, which lucy_d.s works out from the two knobs (its tables are these two lists) and words() here for
# the values a patch starts with.
PULSES = [1, 2, 3, 4, 6, 8, 12, 16, 24, 32, 48, 96]
# the guess of a pulse's length the patch starts with: 64 / its ticks, for 120 beats a minute at 24 pulses a beat
GUESS = 64 / 500


def advance(rate, n):
    """D / 64 as the two X words: rate * 2^13 / (3 n), and what is left as 24 bits more, rounded up."""
    q, r = divmod(rate << 13, 3 * n)
    return q, 0 if r == 0 else min(((r << 23) // (3 * n)) * 2 + 2, 0xFFFFFF)


# Swing, 0..63: the pair's second step starts at SP (0: half way; 0.75: seven eighths)
SWING = [v * 0.75 / 63 for v in range(64)]
VALUE = 0x29                                     # a parameter's value in the module's record: +$24 + 8 a parameter, + 5
#           Rate Wave Width Phase Swing Steps Fill Rot Prob      (Steps is the knob + 1)
DEFAULTS = {1: (8, 0, 64, 0, 0, 15, 16, 0, 127),
            2: (10, 0, 64, 0, 0, 15, 16, 0, 127),
            3: (12, 0, 64, 0, 0, 15, 16, 0, 127),
            4: (4, 0, 64, 0, 0, 15, 16, 0, 127)}
PULSES_KNOB, RUN, LOOP = 8, 1, 0
SEED = lambda k: 0x1F3A5 * k                    # a channel's own part of a looped round's first dice
# Chaos and Glide: the logistic map, z = r z (1 - z), a step on at every step. Width is r, 3.25 (two values in
# turn) to 3.99 (chaos from about 3.57, with its islands of order: three values at 99 and 100); the word is r / 4.
CHAOS_R = lambda width: (3.25 + 0.75 * width / 128) / 4
CHAOS_START = lambda k: W(0.3 + 0.05 * k)       # where a channel's chaos is when the patch starts
NAMES = (
    "PCLK PRST JP RUN PRUN GEN PULSES GI GMIN HH HL GC LOOP CLCG OUT1 OUT2 OUT3 OUT4 NWORDS DH1 DL1 PHS1 PHI1 "
    "PLO1 GENB1 SEEN1 SP1 RA1 RB1 REG1 STEPS1 FILL1 CNT1 ACC01 ACC1 SEEDK1 NSC1 PROB1 CR1 CZ1 CZP1 RV1 ACT1 "
    "WAVE1 WIDTH1 DST1 NXP1 DH2 DL2 PHS2 PHI2 PLO2 GENB2 SEEN2 SP2 RA2 RB2 REG2 STEPS2 FILL2 CNT2 ACC02 ACC2 "
    "SEEDK2 NSC2 PROB2 CR2 CZ2 CZP2 RV2 ACT2 WAVE2 WIDTH2 DST2 NXP2 DH3 DL3 PHS3 PHI3 PLO3 GENB3 SEEN3 SP3 RA3 "
    "RB3 REG3 STEPS3 FILL3 CNT3 ACC03 ACC3 SEEDK3 NSC3 PROB3 CR3 CZ3 CZP3 RV3 ACT3 WAVE3 WIDTH3 DST3 NXP3 DH4 "
    "DL4 PHS4 PHI4 PLO4 GENB4 SEEN4 SP4 RA4 RB4 REG4 STEPS4 FILL4 CNT4 ACC04 ACC4 SEEDK4 NSC4 PROB4 CR4 CZ4 CZP4 "
    "RV4 ACT4 WAVE4 WIDTH4 DST4 NXP4").split()


def shapes():
    """Wave's eight shapes as the code takes them: each one's distance, in words, from the branch that goes to it
    (lucy.asm's labels: the branch at jumpwa)."""
    place, n = {}, 0
    for line in open(ASM):
        c = line.split(";")[0].strip()
        if c.endswith(":"):
            place[c[:-1]] = n
        elif c:
            n += 1
    return [place[l] - place["jumpwa"] for l in ("gatea", "downa", "upa", "tria", "sinea", "rnda", "chaosa", "glidea")]


def words(*pairs):
    """A parameter's routine that writes several X words (a control type's: through $10D142): each pair is
    (X word, 68k that leaves the word in d0 from the value in d3, a2 the module)."""
    write = lambda x_word: f"3f3c {x_word:04x} 2f00 2f0a 4eb9 0010d142 4fef 000a"    # move.w #,-(sp) / move.l d0,-(sp) / move.l a2,-(sp) / jsr / lea (10,sp),sp
    return m68k("48e7 3030",          # movem.l d2-d3/a2-a3,-(sp)
                "262f 0018",          # move.l (24,sp),d3     the value
                "246f 0014",          # movea.l (20,sp),a2    the module
                *[part for x_word, code in pairs for part in (code, write(x_word))],
                "4cdf 0c0c",          # movem.l (sp)+,d2-d3/a2-a3
                "4e75")


def build(b, new_type):
    """Lucy: four channels off one clock. Clk and Rst in, four outputs; nine knobs a channel, Pulses, Run, Loop.
    The knobs' laws are worked out here; the three of a pattern (Steps, Fill, Rot) each write what the three make
    together (pattern, below)."""
    table = lambda values: b.put_once(b"".join(v.to_bytes(4, "big") for v in values))
    look_up = lambda at: f"41f9 {at:08x} 2030 2c00"      # lea table,a0 / move.l (a0,d2.l*4),d0
    look_up3 = lambda at: f"41f9 {at:08x} 2030 3c00"     # the same by d3, inside words()
    shape = shapes()
    assert all(0 < d < 128 for d in shape), shape
    wave_law = look_up(table(shape))
    sp, ra, rb = (look_up3(table([W(f(s)) for s in SWING])) for f in
                  (lambda s: s, lambda s: 1 / (1 + s), lambda s: 1 / (4 * (1 - s))))
    frac = "2002 7210 e3a0"                              # move.l d2,d0 / moveq #16,d1 / asl.l d1,d0: value << 16
    frac3 = "2003 7210 e3a0"                             # the same from d3, inside words()
    step = W(CHAOS_R(1)) - W(CHAOS_R(0))
    assert step < 0x10000 and W(CHAOS_R(0)) + 127 * step < 0x800000
    chaos_r = f"2003 c0fc {step:04x} 0680 {W(CHAOS_R(0)):08x}"   # move.l d3,d0 / mulu.w #,d0 / addi.l #,d0
    at = {n: i for i, n in enumerate(NAMES)}
    value = lambda p: VALUE + 8 * p                      # parameter p's value in the record
    # Rate's four routines and Pulses': lucy_d.s, once in the package, with the table it reads after it (each
    # channel's DH and where its Rate's value is in the record; where Pulses' value is)
    code = open(RATE_CODE, "rb").read()
    i = code.index(b"".join(r.to_bytes(2, "big") for _, r in RATES))     # its two tables are these two lists
    assert code[i + 64:i + 64 + len(PULSES)] == bytes(PULSES), "lucy_d.s's tables are not RATES and PULSES"
    write = (0x10D142).to_bytes(4, "big")
    assert code.count(write) == 1
    code = code.replace(write, osa(0x10D142).to_bytes(4, "big"))
    code += b"".join(at[f"DH{k}"].to_bytes(2, "big") + value(9 * (k - 1)).to_bytes(2, "big") for k in CH)
    code += value(36).to_bytes(2, "big")
    entry = [int.from_bytes(code[2 * i:2 * i + 2], "big") for i in range(5)]

    def timing(which):
        """The routine of Rate (which: the channel, 1-4) or Pulses (5): an entry of lucy_d's code, which is put
        into the package the first time one is asked for."""
        def routine(bd):
            if "lucy_d" not in bd.__dict__:
                bd.__dict__["lucy_d"] = bd.put(code)
            return bd.__dict__["lucy_d"] + entry[which - 1]
        return routine

    def pattern(k, which):
        """The routine of one of a pattern's three knobs (which: steps, fill or rot), which writes what the three
        make together: Fill held at Steps, and where the count starts, (Rot * Fill) mod Steps; Steps' its own
        word as well. The knob turned is in d3; the other two are read from the module's record, which a value
        routine is not given: its one caller, the OS's loop over the voices at $10DA00, has the place
        (slot, section, voice, module, parameter) in a2 and the section's table of modules in a4 when it
        calls, so the record is a4's entry for the place's module."""
        p = 9 * (k - 1)
        take = lambda name, q, d: (f"2{'024'[d]}03" if which == name                    # move.l d3,dN
                                   else f"7{'024'[d]}00 1{'024'[d]}2c {value(q):04x}")   # moveq #0,dN / move.b (q,a4),dN
        # d2 = Steps, d1 = Fill, at most Steps:  ... / addq.l #1,d2 / ... / cmp.l d2,d1 / bls.s / move.l d2,d1
        both = f"{take('steps', p + 5, 2)} 5282 {take('fill', p + 6, 1)} b282 6302 2202"
        pairs = [(at[f"STEPS{k}"], "7001 d083 7210 e3a0")] if which == "steps" else []   # moveq #1,d0 / add.l d3,d0 / moveq #16,d1 / asl.l d1,d0
        pairs += [(at[f"FILL{k}"], both + " 2001 4840 4240"),                             # move.l d1,d0 / swap d0 / clr.w d0
                  (at[f"ACC0{k}"], f"{both} {take('rot', p + 7, 0)} c0c1 80c2 4240")]     # mulu.w d1,d0 / divu.w d2,d0 / clr.w d0
        write = lambda x_word: f"3f3c {x_word:04x} 2f00 2f0a 4eb9 0010d142 4fef 000a"
        return lambda bd: bd.put(m68k(
            "48e7 3038",              # movem.l d2-d3/a2-a4,-(sp)
            "7000 102a 0003",         # moveq #0,d0 / move.b (3,a2),d0     the place's module
            "2874 0c00",              # movea.l (0,a4,d0.l*4),a4            its record
            "262f 001c",              # move.l (28,sp),d3                   the value
            "246f 0018",              # movea.l (24,sp),a2                  the request the writer takes
            *[part for x_word, code in pairs for part in (code, write(x_word))],
            "4cdf 1c0c",              # movem.l (sp)+,d2-d3/a2-a4
            "4e75"))

    x_init = [0] * len(NAMES)
    values = dict(JP=at["DH1"], RUN=RUN << 16, PRUN=RUN << 16, GEN=1, LOOP=LOOP << 16, GI=W(GUESS), GMIN=16,
                  CLCG=0x0343FD, NWORDS=len(NAMES))
    for k in CH:
        r, wave, width, phase, swing, steps, fill, rot, prob = DEFAULTS[k]
        s = SWING[swing]
        dh, dl = advance(RATES[r][1], PULSES[PULSES_KNOB])
        values.update({f"DH{k}": dh, f"DL{k}": dl, f"PHS{k}": phase << 16, f"SP{k}": W(s), f"RA{k}": W(1 / (1 + s)),
                       f"RB{k}": W(1 / (4 * (1 - s))), f"REG{k}": 0x400000, f"STEPS{k}": (steps + 1) << 16,
                       f"FILL{k}": min(fill, steps + 1) << 16, f"CNT{k}": 0x7E0000,
                       f"ACC0{k}": ((rot * min(fill, steps + 1)) % (steps + 1)) << 16,
                       f"PROB{k}": prob << 16, f"WAVE{k}": shape[wave], f"WIDTH{k}": width << 16,
                       f"CR{k}": W(CHAOS_R(0)) + width * step, f"CZ{k}": CHAOS_START(k), f"CZP{k}": CHAOS_START(k),
                       f"DST{k}": at[f"OUT{k}"], f"SEEDK{k}": SEED(k), f"NSC{k}": SEED(k)})
    values.update(NXP1=at["DH2"], NXP2=at["DH3"], NXP3=at["DH4"], NXP4=at["DH1"])
    for n, v in values.items():
        x_init[at[n]] = v

    params = []
    for k in CH:
        params += [Param(f"{k} Rate", len(RATES) - 1, at[f"DH{k}"], routine=timing(k)), Param(f"{k} Wave", 7, at[f"WAVE{k}"], wave_law),
                   Param(f"{k} Width", 127, at[f"WIDTH{k}"], routine=(lambda k=k: lambda bd: bd.put(words(
                       (at[f"WIDTH{k}"], frac3), (at[f"CR{k}"], chaos_r))))()), Param(f"{k} Phase", 127, at[f"PHS{k}"], frac),
                   Param(f"{k} Swing", 63, at[f"SP{k}"], routine=(lambda k=k: lambda bd: bd.put(words(
                       (at[f"SP{k}"], sp), (at[f"RA{k}"], ra), (at[f"RB{k}"], rb))))()),
                   Param(f"{k} Steps", 31, at[f"STEPS{k}"], routine=pattern(k, "steps")),
                   Param(f"{k} Fill", 32, at[f"FILL{k}"], routine=pattern(k, "fill")),
                   Param(f"{k} Rot", 31, at[f"ACC0{k}"], routine=pattern(k, "rot")),
                   Param(f"{k} Prob", 127, at[f"PROB{k}"], frac)]
    params += [Param("Pulses", len(PULSES) - 1, at["DH1"], routine=timing(5)), Param("Run", 1, at["RUN"], frac),
               Param("Loop", 127, at["LOOP"], frac)]
    control_type(b, new_type, ASM, x_init, params)
