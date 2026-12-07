#!/usr/bin/env python3
"""Every aliased module (modules/registry.json, "aliases") played as a frame's variant, by its own test.

    tests/check_aliases.py [module ...]

An alias is a module with a type of its own that the build also makes a frame's variant (tools/g1rom.py,
Build.alias): the same code under a second name. This runs each such module's own tests (module.json,
"tests") unchanged, with one thing swapped under them: every patch a test hands to g1patchtest is rewritten
first, so the module is in it as the frame (the frame's type, the frame's number of parameters, the subtype
in the module's custom value 0) and no longer as its own type. A test that passes has then checked the
variant with everything it checks of the module. A test that played no patch with the module in it fails
here. Exit code 0 when all pass.
"""
import atexit
import json
import os
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MODULES = os.path.join(ROOT, "modules")


def aliases():
    """{a module's folder: (its type, the frame's type, the subtype, the frame's parameters)}"""
    reg = json.load(open(os.path.join(MODULES, "registry.json")))
    meta = lambda folder: json.load(open(os.path.join(MODULES, folder, "module.json")))
    out = {}
    for frame, subs in reg.get("aliases", {}).items():
        f = meta(frame)
        for sub, folder in subs.items():
            out[folder] = (meta(folder)["type"], f["type"], int(sub), f["frame_params"])
    return out


def as_variants(text, table):
    """A patch (.pch text) with every module whose type is in table {type: (frame, subtype, parameters)}
    written as that frame's variant. Returns (the patch, how many modules were changed)."""
    lines = text.split("\n")
    subs = {}                     # (section, module): subtype
    tag = section = None
    for i, line in enumerate(lines):
        s = line.strip()
        if s.startswith("[/"):
            tag = None
        elif s.startswith("["):
            tag, section = s, None
        elif tag in ("[ModuleDump]", "[ParameterDump]") and s:
            p = s.split()
            if section is None:
                section = p[0]
            elif int(p[1]) in table:
                frame, sub, total = table[int(p[1])]
                if tag == "[ModuleDump]":
                    subs[section, p[0]] = sub
                    p[1] = str(frame)
                else:
                    values = p[3:3 + int(p[2])]
                    p = [p[0], str(frame), str(total)] + values + ["0"] * (total - len(values))
                lines[i] = " ".join(p) + " "
    if not subs:
        return text, 0
    custom = lambda section: [f"{m} 1 {sub} " for (sec, m), sub in sorted(subs.items()) if sec == section]
    if "[CustomDump]" in lines:
        out, tag, section = [], None, None
        for line in lines:
            s = line.strip()
            if s == "[CustomDump]":
                tag, section = s, None
            elif s == "[/CustomDump]":
                out += custom(section)
                tag = None
            elif tag and s and section is None:
                section = s.split()[0]
            out.append(line)
        lines = out
    else:
        at = lines.index("[NameDump]")
        lines[at:at] = sum((["[CustomDump]", f"{sec} "] + custom(sec) + ["[/CustomDump]"] for sec in ("1", "0")), [])
    return "\n".join(lines), len(subs)


def child(test, folder):
    """Runs a module's test with g1patchtest's patches rewritten on their way in."""
    real, frame, sub, total = aliases()[folder]
    table = {real: (frame, sub, total)}
    tmp = tempfile.mkdtemp()
    played = [0]
    run = subprocess.run

    def swapped(arg):
        if isinstance(arg, str) and arg.endswith(".pch") and os.path.isfile(arg):
            text, n = as_variants(open(arg).read(), table)
            if n:
                played[0] += 1
                arg = os.path.join(tmp, f"{played[0]}", os.path.basename(arg))
                os.makedirs(os.path.dirname(arg))
                open(arg, "w").write(text)
        return arg

    def patched(args, *a, **k):
        if isinstance(args, (list, tuple)) and args and os.path.basename(str(args[0])) == "g1patchtest":
            args = [swapped(x) for x in args]
        return run(args, *a, **k)

    subprocess.run = patched
    atexit.register(lambda: print(f"ALIAS-PLAYED {played[0]}"))
    sys.argv = [test]
    import runpy
    runpy.run_path(test, run_name="__main__")


def main():
    if sys.argv[1:2] == ["--child"]:
        return child(sys.argv[2], sys.argv[3])
    table = aliases()
    ok = True
    for folder in sys.argv[1:] or table:
        real, frame, sub, total = table[folder]
        for test in json.load(open(os.path.join(MODULES, folder, "module.json")))["tests"]:
            r = subprocess.run([sys.executable, os.path.abspath(__file__), "--child", os.path.join(MODULES, folder, test), folder],
                               capture_output=True, text=True)
            out = r.stdout.strip().splitlines()
            played = next((int(l.split()[1]) for l in out if l.startswith("ALIAS-PLAYED")), 0)
            wrong = [l for l in out if "WRONG" in l]
            good = r.returncode == 0 and played > 0
            ok &= good
            print(f"{folder} (type {real}) as {frame} / {sub}: {test}, {played} patches played as the variant -> {'ok' if good else 'FAILED'}")
            for l in wrong[:6] + ([] if good or wrong else out[-3:] + r.stderr.strip().splitlines()[-3:]):
                print("    " + l[:220])
    print("OK" if ok else "FAILED")
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
