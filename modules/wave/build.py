"""wave: how the module is built into the OS. tools/patch_rom.py calls build(b, type)
with the type module.json gives it."""
import json
import os

from g1rom import Param, audio_type, bank_param

HERE = os.path.dirname(os.path.abspath(__file__))
ASM = os.path.join(HERE, "wave.asm")
HEAD = 26                   # the words before the bank (wave.asm's header)
WAVE = 86                   # a wave's words: 256 samples and the next wave's first, three a word
SLOTS = 16                  # Bank's values, whatever the number of banks built


def banks():
    """The banks (make_bank.py): this folder's banks.json, or the file G1MODS_WAVE_BANKS names (banks of
    one's own, which stay out of the repository)."""
    got = json.load(open(os.environ.get("G1MODS_WAVE_BANKS") or os.path.join(HERE, "banks.json")))["banks"]
    assert 1 <= len(got) <= SLOTS and all(len(b["waves"]) == 8 for b in got)
    return got


def packed(waves):
    """A bank as its 688 X words: sample i of wave w is byte i % 3 (the low one first) of word 86 w + i // 3;
    a wave's 257th sample is the next wave's first (the eighth's, the first's), its 258th nothing."""
    raws = [bytes.fromhex(w) for w in waves]
    assert all(len(r) == 256 for r in raws)
    words = []
    for w in range(8):
        s = raws[w] + raws[(w + 1) % 8][:1] + b"\0"
        words += [s[3 * q] | s[3 * q + 1] << 8 | s[3 * q + 2] << 16 for q in range(WAVE)]
    return words


def build(b, new_type):
    """Wave: a wavetable oscillator, a slave. Master, Position CV and Wave CV in, Out; Pitch, Fine, Wave,
    Position, CV amount, Level, Bank. Pitch's and Fine's laws are worked out on the 68k when a knob moves,
    as the CSaw's are: the DSP code only multiplies. Bank sends the chosen bank's 688 words to the
    instance (g1rom.bank_param); the initial X words stop before the bank, which the OS fills through
    that routine when it links the patch."""
    # Pitch: the ratio 2^((v - 64) / 12) as 8.16. The semitones split into octaves and a rest
    # 0..11 (a division rounded down), the rest looked up, the octaves a shift.
    table = b.put_once(b"".join(round(2 ** (k / 12) * 65536).to_bytes(4, "big") for k in range(12)))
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
    rows = [packed(k["waves"]) for k in banks()]
    x_init = [0x010000, 0x400000, 0, 0, 0, 100 << 16, 0, 0x00FFFF, 0x2AAAAB, 0x008000, 0x0FFFFF, 0x7FFFFF,
              0, 0, 0, 0, 0, HEAD + 8 * WAVE] + [HEAD + WAVE * w for w in range(8)]
    assert len(x_init) == HEAD
    audio_type(b, new_type, ASM, x_init,
               [Param("Pitch", 127, 0, ratio), Param("Fine", 127, 1, cents), Param("Wave", 7, 2),
                Param("Position", 127, 3, frac), Param("CV amount", 127, 4, frac), Param("Level", 127, 5, frac),
                bank_param("Bank", HEAD, rows, SLOTS - 1)],
               x_words=HEAD + 8 * WAVE, masters=(0,))
