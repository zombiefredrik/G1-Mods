"""divider: how the module is built into the OS. tools/patch_rom.py calls build(b, type)
with the type module.json gives it."""
import os

from g1rom import Param, control_type

ASM = os.path.join(os.path.dirname(os.path.abspath(__file__)), "divider.asm")
# the X words (divider.asm's list): constants, parameters and state (29), the sixteen counters at 1,
# lane A's sixteen buttons (the second on) and lane B's (the third on), each button its own bit
X = ((0x100000, 0x200000, 0x00FFFF, 1, 0, 0, 0, 16) + (0,) * 7 + (0xFFFF,) + (0,) * 13
     + (0x010000,) * 16 + tuple(2 if k == 1 else 0 for k in range(16)) + tuple(4 if k == 2 else 0 for k in range(16)))
A0, B0 = 45, 61
WORD = "2002 4840 4240"     # v << 16:  move.l d2,d0 / swap d0 / clr.w d0


def bit(k):
    """A button (0 or 1) as bit k: move.l d2,d0, then lsl.l #k,d0, or moveq #k,d1 / lsl.l d1,d0 past 8."""
    if k == 0:
        return ""
    if k <= 8:
        return f"2002 {0xE188 | (k % 8) << 9:04x}"
    return f"2002 {0x7200 | k:04x} e3a8"


def build(b, new_type):
    """Divider: Clk, Rst and two rotation CVs in; A, B, Logic and Val out; two lanes of sixteen buttons,
    Rot A, Rot B, Logic and Span; three LEDs (the bits of X word 28)."""
    assert len(X) == 77
    control_type(b, new_type, ASM, X,
                 [Param(f"A {k + 1}", 1, A0 + k, bit(k)) for k in range(16)]
                 + [Param(f"B {k + 1}", 1, B0 + k, bit(k)) for k in range(16)]
                 + [Param("Rot A", 15, 4, WORD),
                    Param("Rot B", 15, 5, WORD),
                    Param("Logic", 5, 6),
                    # Span: v = 0..15 for 1..16     move.l d2,d0 / addq.l #1,d0
                    Param("Span", 15, 7, "2002 5280")],
                 bits=(28, 0x07))
