# A lab branch to try: frames, shared DSP code, a smaller package

From zombieFredrik (NM 3.03 Dirty), with Claude. **Not a pull request**: a stack of commits on top of
`main` (fa1d4a8, the panel functions) to run in G1-Emu and judge. Each layer stands on the ones under it and can be taken
without the ones above. Nothing here has run on a real G1.

The one layer that needs nothing else is also a branch of its own, **`packer-only`**: the second packing, one
commit directly on `main`. If only one thing of this is of use now, it is that one (below, "What fits").

## Branch `more-modules`: eight more of our modules

On top of `frames-lab`, eight modules ported from NM 3.03 Dirty as frame8's variants 16-23, each with its
test and each compared with its first version in the other build (the changelog has the numbers): **CSaw**
and **Swarm** (Braids' CSAW and SAW SWARM), **Byte** (bytebeat, sixteen formulas), **Acid** (the TB-303's
filter after Open303), **CZ** (Casio's phase distortion), **Triple** (three oscillators at intervals),
**Chip** (NES, Game Boy and SID waves), **Circles** (a modal resonator of 16 partials). For NME: branch
`more-modules` of `zombiefredrik/Animatek-NME`, the same five commits and the layer written again.

What they showed about the frames and the builder:

- **A variant's parameter can have a maximum of its own** (`audio_type`): in a patch each is 7 bits, as the
  frame's, and its table holds its real maximum, so a selector is a selector (CZ's Wave A is 0-6). NME has to
  write and read such a parameter at the frame's 7 bits, not at its own maximum's width: that is NME's
  `more-modules` from 52cd5c0 on (before it NME itself could not send a Chip, a CZ, a Triple or a Swarm;
  our bench did not show it, being compiled against another NME tree).
- **An unplugged master input reads E4**, 329.6 Hz whatever the note, as Clavia's slaves: `g1rom.py`'s
  comments and the TZFM's text said "the note's own". Corrected there.
- **Twelve of our modules are 12,566 bytes packed** with your fourteen (`all`, no panel): sector 6, by far.
  A build chooses its modules; nothing else is possible in 8,046 bytes.
- **The package's RAM is nearly full in that build**: 44,702 bytes of the 45,056 a build with frames has
  (`$1C6000`-`$1D1000`, since the moved type table went below the panel functions' variations). The next
  module does not fit an `all`. Where the table goes, or what `all` is, is the next thing to decide.

**`tests/run_all.py` on this branch: 30 of 34 pass, 4 do not**, for two reasons, neither in a module:

- `check_panel.py` and `check_panel_frames.py`: `all+panel` no longer builds. The panel functions' 2,100
  bytes do not fit the 354 the package has left (above). They pass on `frames-lab`.
- `check_flipflop.py` and its alias in `check_aliases.py`, the case "RS, Clk unplugged": Q is high 4
  samples (one control step) before the recorded In turns positive. **This is on `main` too** (fa1d4a8,
  nothing of ours): the case passes there because the patch's LFO starts high, so In is high at sample 0
  and nothing is tested. With the LFO's seventh parameter at 0 or 127 it starts low and the case fails the
  same way; at 100 (In a little under zero at the start) Q is high from the first sample. Here the LFO
  starts low without touching the patch: this `all` is big enough to be stored from `$15FFE0` on in the
  rack ROM's image, which is also what the OS's RAM there starts as, and the LFO's start follows it.

**Licences.** Our modules are MIT (`module.json`), and each folder has its `LICENSE`. Six are written after
someone else's code, in DSP56300 assembler, and carry that work's own notice there: CSaw, Swarm and Triple
(Braids), LPG (Plaits' LPGEnvelope), both Emilie Gillet's, MIT; Acid (Open303, Robin Schmidt, MIT); CZ (MAME's
`upd933.cpp`, Devin Acker, BSD-3-Clause). All GPL-compatible. The resonator is not from Mutable's code, only in the
manner of its Rings; it was pushed under that name first and is Circles since, as Mutable asks that a module's
name is not kept.

Not ported, and why: ChipArp and Source are control-rate (`control_type` does not take a frame yet); Divider
has 36 parameters; Wave and Speak keep banks in the flash; the Reverb needs 2,754 words of X and Y.

## Try it

Three folders side by side, as usual:

| Folder | What |
|---|---|
| `G1-Mods` | this branch |
| `Nomad2026` | branch `escape-frames` of `zombiefredrik/Animatek-NME` (five commits on 7bfdc3f): variants as modules of their own |
| `G1-Emu` | your `main` as it is (run on 5bc2afa; fa75174 changes no source) |

    python3 tests/run_all.py          # every module's test, system/panel's, the cross checks, tests/check_aliases.py
                                      # and tests/check_panel_frames.py (the panel functions with variants in the patch)
    ./run-g1emu.sh                    # then NME from that branch: Fold, TZFM, StrikeFold, LPG in the palette

Patches to play: `modules/lpg/lpg.pch`, `modules/strikefold/strikefold.pch`, `modules/frame8/both.pch`.

## What is in it

| Layer (commit subject starts with) | In short | Read in NOTES.md |
|---|---|---|
| Fold, TZFM | two audio modules of ours in this repository's conventions, as plain types; `masters=` for master inputs | |
| Escape frames | a type number that holds up to 32 modules: the subtype is the instance's custom value 0. Five small OS patches and the type table moved | "More than 128 types: escape frames" |
| Room: sector 6 | two bytes of RAM make the boot ROM's update erase sector 6 too | "Room: the flash's sector 6" |
| A frame's variants reach NME | NME's data for variants | |
| DSP libraries | code several modules call, once in each DSP; Fold on it, and StrikeFold | "Shared code: DSP libraries" |
| LPG | a vactrol low pass gate, frame8's variant 4 | |
| Every module as a variant | twelve of your modules as variants too (aliases, the same code), played by their own tests; a second frame of 16 parameters; a fault of the frames found and fixed (parameters lost after a relink) | "Every module as a variant" |
| A second packing | another format for `tools/lz.py` and `tools/unlz.s`. Your `all+panel` on the 3.03b: 7,981 bytes packed with main's, 6,841 with this one, of 8,046 | "The package's packing, again" |
| The 68k assembler for anyone | a Dockerfile for `m68kasm.sh`'s image; the script on macOS | |
| lib/foldcore.asm | two sources with one file name shared one file of assembled words | |
| (NOTES only) | the entry's seven routines, and why a module must not use r0: the notes you asked for | "A type's seven routines, and r0" |
| Frames and the panel functions | the two in one build: the moved type table out of the variations' RAM, the panel's code reading the moved table, the random leaving variants alone | "Frames and the panel functions in one build" |

The stack had a registration table of its own. Yours came with fa1d4a8, so ours is gone:
the stack uses `register_routine`, which in a build with frames (only there) does not mark an internal type
as registered.

## What we would like your view on

1. **Frames and your map per build.** They answer different things: the room, not the numbers, limits one
   build, so choosing per build is needed either way; frames make a module's ID the same in every build,
   in a patch file and in a patch stored in the synth, with no map. Do you want them, for new modules?
2. **Which numbers, which sizes.** 109 (8 parameters) and 116 (16) are placeholders. A frame's parameter
   count is for ever, as a type's.
3. **The packing** (`tools/lz.py`, `tools/unlz.s`, 74 bytes where yours is 66): two files, no other change, and
   the layer that stands alone. `all+panel` is 65 bytes from the update's room with main's packing; this one
   gives back 1,140. Take it alone?
4. **Libraries**: the top of each DSP's program memory, the allocator's budget lowered by their size.
5. **The panel functions and a variant.** The random does not move a variant's parameters: `curves.bin` has a
   bit a type, 128 of them. Variants would need curves of their own (a second bitmap for the internal types).

## What fits

On the 3.03b the packed package has 8,046 bytes before sector 6:

| Build | Bytes | Packed |
|---|---|---|
| main's `all+panel`, main's packing | 18,850 | 7,981 |
| the same, this packing | 18,858 | 6,848 |
| and frame8, no variant | 19,544 | 7,212 |
| and LPG | 21,376 | 7,843 |
| or Fold and StrikeFold (the library) | 22,042 | 7,869 |
| everything here, `all+panel` | 25,678 | 8,906: sector 6 |
| everything but the panel, `all` | 23,578 | 7,282 |

So with the panel functions in, not all four of our modules fit a plain update: a build chooses, as you said
it would. (`all` here also builds twelve of your modules a second time as variants, to test the frames:
7,737. Leave them out with an `aliases`-less `modules/registry.json`.)

## Known limits

- Emulator only. On a real G1 nothing of this has run; sector 6's erase least of all.
- Frames: Note Out and CtrlSend are not variants (their 68k asks for the type number). `control_type`
  itself does not take a frame yet: the aliases show what it has to set.
- Morphs and assigned knobs on a variant: not tried. The panel's Edit mode on a variant: not tried.
- The panel functions on a variant: a variation stores and recalls it; the random leaves it alone.
- `all+panel` with everything here does not fit a plain update (above): it builds for sector 6, which no real
  G1 has taken from us.
- NME: a frame shows in the MCP's `list_module_types`; a variant's unused parameters show in lists.
- The web builder (`web/`): untouched. Its bundle does not carry `lib/`, and it does not know that a variant
  needs its frame.
- The Micro: none of it (`"micro": false`, and the frames refuse that target).
- `check_frame8.py`'s live subtype needs `--custom-at` in `g1patchtest`, which G1-Emu does not have: that
  step says "left out" on your bench. We have it as a small patch for G1-Emu, with an OS update through
  the boot ROM's own utility (`G1_UPDATE_SYX`, `G1_FLASH_IN/OUT`), if you want them.
