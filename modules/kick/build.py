"""kick: how the module is built into the OS. tools/patch_rom.py calls build(b, type)
with the type module.json gives it."""
import math
import os

from g1rom import Param, audio_type, audio_write, m68k

ASM = os.path.join(os.path.dirname(os.path.abspath(__file__)), "kick.asm")
W = lambda v: round(v * 2 ** 23) & 0xFFFFFF        # a fraction as a 24-bit word


def hz(v):
    """Tune: half a semitone a step from E0 (20.6 Hz); 127 is 807 Hz."""
    return 20.6017 * 2 ** (v / 24)


def table(b, f):
    """A law as 128 words, one a value, kept where the build keeps what is only read."""
    return b.put_flash(b"".join(W(f(v)).to_bytes(4, "big") for v in range(128)))


def two_words(first, second):
    """A parameter's routine that writes two X words: `first` and `second` are (X word, 68k that leaves the
    word in d0 from the value in d3)."""
    return m68k("48e7 3030",          # movem.l d2-d3/a2-a3,-(sp)
                "262f 0018",          # move.l (24,sp),d3     the value
                "246f 0014",          # movea.l (20,sp),a2    the module
                first[1], audio_write(first[0]),
                second[1], audio_write(second[0]),
                "4cdf 0c0c",          # movem.l (sp)+,d2-d3/a2-a3
                "4e75")


def look_up(at):
    return f"41f9 {at:08x} 2030 3c00"     # lea table,a0 / move.l (a0,d3.l*4),d0


def build(b, new_type):
    """Kick: a bass drum after the TR-808's circuit (Plaits' model). Trig, Accent and Pitch in, Out; Tune,
    Decay, Tone, Punch, Bend, Accent, Level. The knobs' laws are worked out on the 68k: the DSP code gets
    the frequency (Hz / 3000), the resonator's q / 2^18, the tone filter's 2^(9 t) / 512 and the pulse's
    leak and height. The Pitch input's 2^octaves is the DSP's: a cubic and a table of whole octaves."""
    f0 = table(b, lambda v: hz(v) / 3000)
    q = table(b, lambda v: 1500 * 2 ** (v / 127 * 80 / 12) / 2 ** 18)
    tone = table(b, lambda v: min(1 - 2 ** -23, 2 ** (v / 127 * 9) / 512))
    # the pulse's leak, 0.08 (t + 0.25); what a full accent adds to the pulse's height: a plain strike is the
    # model's accent 0.3, (3 + 2.1) / 16, and the knob's whole range the other 0.7, 4.9 / 16
    leak = f"2003 c0fc {round(0.08 / 127 * 2 ** 23):04x} 0680 {W(0.02):08x}"      # move.l d3,d0 / mulu.w #,d0 / addi.l #,d0
    height = f"2002 c0fc {round(4.9 / 16 / 127 * 2 ** 23):04x}"              # move.l d2,d0 / mulu.w #,d0
    frac = "2002 7210 e3a0"               # move.l d2,d0 / moveq #16,d1 / asl.l d1,d0: value << 16
    x_init = [0] * 68
    x_init[0], x_init[1] = W(hz(36) / 3000), W(5.1 / 16)
    x_init[24:40] = (W(1 / 19.2), W(1 / 9.6), W(1 / 4800), W(0.044), W(1.4 / 64), 0x7FFFFF, W(0.7 / 16),
                     W(2 ** -12), W(1.28 / 4), W(1.7 / 4), W(0.2), W(math.pi / 4), W(-0.8 / 16), 96, 576, 68)
    # a plain strike's height, 1/6 (the Pitch input to octaves * 2^16), the octaves held to
    # -5 .. below 6, the fraction's mask, 2^f / 2 as a cubic (c3, c2, c1, c0), 64 pi / 2000, the highest
    # frequency (840 Hz), two words to keep things in, and 2^n / 64 for n = -5..5
    x_init[44:55] = (W(5.1 / 16), W(1 / 6), (-5 << 16) & 0xFFFFFF, (6 << 16) - 1, 0x00FFFF,
                     W(0.0786469 / 2), W(0.2261745 / 2), W(0.6951786 / 2), W(0.5), W(math.pi / 2000 * 64), W(0.28))
    x_init[57:68] = [W(2.0 ** n / 64) for n in range(-5, 6)]
    audio_type(b, new_type, ASM, x_init,
               [Param("Tune", 127, 0, f"41f9 {f0:08x} 2030 2c00"),      # lea table,a0 / move.l (a0,d2.l*4),d0
                Param("Decay", 127, 2, f"41f9 {q:08x} 2030 2c00"),     # lea table,a0 / move.l (a0,d2.l*4),d0
                Param("Tone", 127, 3, routine=lambda b: b.put(two_words((3, look_up(tone)), (4, leak)))),
                Param("Punch", 127, 6, frac), Param("Bend", 127, 7, frac),
                Param("Accent", 127, 5, height), Param("Level", 127, 8, frac)])
