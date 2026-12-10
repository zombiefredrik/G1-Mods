"""reverb: how the module is built into the OS. tools/patch_rom.py calls build(b, type)
with the type module.json gives it."""
import os

from g1rom import Param, audio_type, audio_write, m68k

ASM = os.path.join(os.path.dirname(os.path.abspath(__file__)), "reverb.asm")
# the lines: (name, length), in their order in X (after the words by name) and in Y. They are 0.78 of
# NM 3.03 Dirty's, 0.13 of Clouds': the DSP that has the common area must hold a voice too (NOTES.md).
XLINES = (("ap1", 16), ("ap2", 23), ("ap3", 34), ("ap4", 55), ("dap1a", 218), ("dap1b", 265), ("dap2b", 219))
YLINES = (("del1", 452), ("dap2a", 250), ("del2", 593))
SMEAR = 8                               # ap1 is read 2 to 2 + 8 words on (and that written 13 on: reverb.asm)
TAP2 = (580, 12)                        # del2 is read 580 to 580 + 12 words on
DEFAULTS = (32, 90, 90, 80, 64, 100)    # Size, Decay, Bright, Diff, Mix, Mod
STEPS = (87, 52)                        # a wave's step a sample: 0.5 and 0.3 Hz of 2^24 a turn at 96 kHz
JOBS = 4                                # the network's jobs a round; Size adds 0 to 15 samples of wait
# the X words by name, in reverb.asm's order (its header); the X lines follow them
NAMES = ("JN CL KXL CNT W MODD DECAY BRIGHT DIFF MIX LP1 LP2 APOUT TACC KS1 KS2 KD2 AP1END AP1L DEL2END DEL2L "
         "NWORDS NY STEP1 PH1 TRI1 STEP2 PH2 TRI2 AP1BOT AP1TOP AP1P AP2BOT AP2TOP AP2P AP3BOT AP3TOP AP3P "
         "AP4BOT AP4TOP AP4P DAP1ABOT DAP1ATOP DAP1AP DAP1BBOT DAP1BTOP DAP1BP DEL1BOT DEL1TOP DEL1P "
         "DAP2ABOT DAP2ATOP DAP2AP DAP2BBOT DAP2BTOP DAP2BP DEL2BOT DEL2TOP DEL2P WETL SML WETR SMR RN ACC").split()


def words(*pairs):
    """A parameter's routine that writes several X words: each pair is (X word, 68k that leaves the word in
    d0 from the value in d3)."""
    return m68k("48e7 3030",          # movem.l d2-d3/a2-a3,-(sp)
                "262f 0018",          # move.l (24,sp),d3     the value
                "246f 0014",          # movea.l (20,sp),a2    the module
                *[part for x_word, code in pairs for part in (code, audio_write(x_word))],
                "4cdf 0c0c",          # movem.l (sp)+,d2-d3/a2-a3
                "4e75")


def layout():
    """The X words' first values by name (the lines' places among them), and how many X words and Y words
    there are in all."""
    at = {n: i for i, n in enumerate(NAMES)}
    x_lines, y_lines = sum(length for _, length in XLINES), sum(length for _, length in YLINES)
    assert y_lines >= x_lines           # the start clears a word of each a sample, by the Y lines' count
    v = dict(CL=y_lines - 1, KXL=x_lines - 1, KS1=SMEAR, KS2=TAP2[1], KD2=TAP2[0],
             NWORDS=len(NAMES) + x_lines, NY=y_lines)
    for lines, first in ((XLINES, len(NAMES)), (YLINES, 0)):
        for name, length in lines:
            v[name.upper() + "BOT"] = v[name.upper() + "P"] = first
            v[name.upper() + "TOP"] = first + length - 1
            first += length
    v.update(AP1END=v["AP1TOP"] + 1, AP1L=dict(XLINES)["ap1"], DEL2END=v["DEL2TOP"] + 1, DEL2L=dict(YLINES)["del2"])
    size, decay, bright, diff, mix, mod = DEFAULTS
    v.update(RN=(0xFFFF // (JOBS + (size >> 3))) << 7, W=size >> 3, STEP1=(JOBS + (size >> 3)) * STEPS[0], STEP2=(JOBS + (size >> 3)) * STEPS[1],
             DECAY=decay << 16, BRIGHT=bright << 16, DIFF=diff << 16, MIX=mix << 16, MODD=mod << 16)
    return at, v, len(NAMES) + x_lines, y_lines


def build(b, new_type):
    """Reverb: In L, In R, Mod 1 and Mod 2 in, Left and Right out; Size, Decay, Bright, Diff, Mix, Mod.
    Size is the samples a round waits (value / 8) and with it the two waves' steps a round, so that they
    stay 0.5 and 0.3 Hz; the rest are fractions, value / 128."""
    at, values, x_words, y_words = layout()
    text = open(ASM).read()
    for mem, lines in (("X", XLINES), ("Y", YLINES)):       # reverb.asm's lines are these
        assert f";   {mem} lines: " + ", ".join(f"{n} {length}" for n, length in lines) + "\n" in text, mem
    # the first job is clear: half its distance from the branch that goes to the jobs, in the top byte
    code = [c for c in (line.split(";")[0].strip() for line in text.splitlines()) if c]
    place = lambda label: sum(1 for c in code[:code.index(label + ":")] if not c.endswith(":"))
    values["JN"] = ((place("clear") - place("jump")) // 2) << 16
    x_init = [0] * len(NAMES)
    for n, val in values.items():
        x_init[at[n]] = val
    frac = "2002 7210 e3a0"                             # move.l d2,d0 / moveq #16,d1 / asl.l d1,d0: value << 16
    wait = "2003 e688"                                  # move.l d3,d0 / lsr.l #3,d0: value / 8
    step = lambda k: f"2003 e688 5880 c0fc {k:04x}"     # ... / addq.l #4,d0 / mulu.w #k,d0: (4 + value / 8) * k
    # one by a round's samples, as a fraction: move.l d3,d1 / lsr.l #3,d1 / addq.l #4,d1 / move.l #$ffff,d0 /
    # divu.w d1,d0 / andi.l #$ffff,d0 / lsl.l #7,d0
    one_by = "2203 e689 5881 203c 0000 ffff 80c1 0280 0000 ffff ef88"
    audio_type(b, new_type, ASM, x_init,
               [Param("Size", 127, at["W"], routine=lambda bd: bd.put(words(
                   (at["W"], wait), (at["STEP1"], step(STEPS[0])), (at["STEP2"], step(STEPS[1])), (at["RN"], one_by)))),
                Param("Decay", 127, at["DECAY"], frac), Param("Bright", 127, at["BRIGHT"], frac),
                Param("Diff", 127, at["DIFF"], frac), Param("Mix", 127, at["MIX"], frac),
                Param("Mod", 127, at["MODD"], frac)],
               x_words=x_words, y_words=y_words)
