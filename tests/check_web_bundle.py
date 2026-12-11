#!/usr/bin/env python3
"""Checks that the web builder builds what the command line builds.

    tests/check_web_bundle.py

The page's builder runs in the browser on the files web/make_bundle.py packs, and on nothing else. This
writes those files (make_bundle.builder_files) to an empty folder, builds every module and the panel
functions there through web/builder.py, as the page does, and does the same in the repository: the two
ROMs and the two OS updates must be the same bytes. A file a module's build.py or a tool reads that the
bundle does not carry (a bank, a library, a tool's helper) stops the first build. No emulator is needed.
"""
import json
import os
import shutil
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
ROM = os.path.join(ROOT, "..", "G1-Emu", "Roms", "NORD-MODULAR-RACK-VER-3.03.BIN")

# Run with a tree's root: builds all + panel there through that tree's web/builder.py, prints the sums
BUILD = r'''
import hashlib, json, os, sys
root, rom = sys.argv[1], sys.argv[2]
sys.path[:0] = [os.path.join(root, "tools"), os.path.join(root, "web")]
import builder
reg = json.load(open(os.path.join(root, "modules", "registry.json")))
r = builder.build(open(rom, "rb").read(), reg["build"], True)
sums = {k: hashlib.sha256(r[k]).hexdigest() if r[k] else None for k in ("rom", "os")}
print(json.dumps(sums | {"bytes": r["bytes"], "types": len(r["types"]), "no_os": r["no_os"]}))
'''


def build(root):
    """The sums of what `root` builds, or the last line of what stopped it."""
    got = subprocess.run([sys.executable, "-I", "-c", BUILD, root, ROM], capture_output=True, text=True)
    if got.returncode:
        return None, (got.stderr.strip().splitlines() or ["no message"])[-1]
    return json.loads(got.stdout.strip().splitlines()[-1]), ""


def main():
    sys.path[:0] = [os.path.join(ROOT, "web")]
    import make_bundle
    reg = json.load(open(os.path.join(ROOT, "modules", "registry.json")))
    files = make_bundle.builder_files(reg)
    ok = True
    with tempfile.TemporaryDirectory() as tmp:
        for path, src in files.items():
            dest = os.path.join(tmp, path)
            os.makedirs(os.path.dirname(dest), exist_ok=True)
            shutil.copyfile(src, dest)
        there, why = build(tmp)
    print(f"the bundle's {len(files)} files alone build {len(reg['build'])} modules and the panel functions"
          f" -> {'ok' if there else 'NO: ' + why}")
    if not there:
        sys.exit(1)
    here, why = build(ROOT)
    if not here:
        sys.exit(f"the repository itself does not build: {why}")
    for what in ("rom", "os"):
        same = there[what] == here[what]
        ok &= same
        print(f"the {what} from the bundle's files is the repository's, byte for byte"
              f" ({(here[what] or here['no_os'])[:16]}) -> {'ok' if same else 'DIFFERENT'}")
    if not (here["rom"] or here["os"]):
        ok = False
        print("neither a ROM nor an OS update came out -> NO")
    print("ALL OK" if ok else "FAILED")
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
