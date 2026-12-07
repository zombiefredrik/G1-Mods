"""frame16: how the module is built into the OS. tools/patch_rom.py calls build(b, type)
with the type module.json gives it."""
import os

from g1rom import audio_type

ASM = os.path.join(os.path.dirname(os.path.abspath(__file__)), "frame16.asm")


def build(b, new_type):
    """An escape frame: a stub with the frame's sixteen parameters (none of its own) and one custom
    value, the subtype. Its variants are the modules that name it in their module.json."""
    audio_type(b, new_type, ASM, (0,))
