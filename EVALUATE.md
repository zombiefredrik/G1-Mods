# A lab branch to try: frames, shared DSP code, a smaller package

From zombieFredrik (NM 3.03 Dirty), with Claude. **Not a pull request**: a stack of commits on top of
`main` (3b302d8) to run in G1-Emu and judge. Each layer stands on the ones under it and can be taken
without the ones above. Nothing here has run on a real G1.

## Try it

Three folders side by side, as usual:

| Folder | What |
|---|---|
| `G1-Mods` | this branch |
| `Nomad2026` | branch `escape-frames` of the NME fork (five commits on 7bfdc3f): variants as modules of their own |
| `G1-Emu` | your `main` as it is (run on 5bc2afa) |

    python3 tests/run_all.py          # every module's test, then the cross checks and tests/check_aliases.py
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
| A second packing; registration as a table | the `all` build with all of the above: 10,311 bytes packed down to 7,556, inside a plain update again | "The package's packing, again" |
| The 68k assembler for anyone | a Dockerfile for `m68kasm.sh`'s image; the script on macOS | |
| lib/foldcore.asm | two sources with one file name shared one file of assembled words | |
| (NOTES only) | the entry's seven routines, and why a module must not use r0: the notes you asked for | "A type's seven routines, and r0" |

## What we would like your view on

1. **Frames and your map per build.** They answer different things: the room, not the numbers, limits one
   build, so choosing per build is needed either way; frames make a module's ID the same in every build,
   in a patch file and in a patch stored in the synth, with no map. Do you want them, for new modules?
2. **Which numbers, which sizes.** 109 (8 parameters) and 116 (16) are placeholders. A frame's parameter
   count is for ever, as a type's.
3. **The packing** (`tools/lz.py`, `tools/unlz.s`): two files, no other change. Take it alone?
4. **The registration table** (`Build._types`, in `add_type`'s place).
5. **Libraries**: the top of each DSP's program memory, the allocator's budget lowered by their size.

## Known limits

- Emulator only. On a real G1 nothing of this has run; sector 6's erase least of all.
- Frames: Note Out and CtrlSend are not variants (their 68k asks for the type number). `control_type`
  itself does not take a frame yet: the aliases show what it has to set.
- Morphs and assigned knobs on a variant: not tried. The panel's Edit mode on a variant: not tried.
- NME: a frame shows in the MCP's `list_module_types`; a variant's unused parameters show in lists.
- The Micro: none of it (`"micro": false`, and the frames refuse that target).
- `check_frame8.py`'s live subtype needs `--custom-at` in `g1patchtest`, which G1-Emu does not have: that
  step says "left out" on your bench. We have it as a small patch for G1-Emu, with an OS update through
  the boot ROM's own utility (`G1_UPDATE_SYX`, `G1_FLASH_IN/OUT`), if you want them.
