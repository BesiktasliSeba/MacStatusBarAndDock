#!/usr/bin/env python3
# m07view.py -- the window core module's .x files read as one text, for the source checks (tools/test-*.sh) that read
# statusbar/MSBDWindowCore.x. 1.8.9.9 moved the module's code out of MSBDWindowCore.x into unit files (MSBDWindowState.x,
# MSBDWindowChrome.x, ...: the .x files that import MSBDWindowCoreInternal.h) without changing it; a check that read MSBDWindowCore.x reads
# this instead and finds every function, hook and section where it looked before. Usage: python3 -I m07view.py <statusbar dir> > <file>
# The text: MSBDWindowCore.x's prelude and code (the types, macros, interfaces and constants MSBDWindowCoreInternal.h took from it right
# after its first forward declarations line), each unit file's code in the Makefile's order, then the end part (from the line
# "// ==== the trampolines the rest of MacStatusBarCore calls (MSBDWindowCore.h) ====...") of every file: the init functions first, then the
# MSBDWin_* trampolines in MSBDWindowCore.x's own order (by the name each one reaches, as there). MSBD_WINDOW_CORE_SHARED (what was
# `static` before the split and is now shared by two of the module's files) reads as `static` again. Only lines of the files themselves:
# nothing is added (an END SECTION line with no such section open is left out: see below). A tree from before the split (no
# MSBDWindowCoreInternal.h) gives MSBDWindowCore.x as it is.
# python3 -I m07view.py --names <statusbar dir>: for a check that compares FILE NAMES (a grep of the tree listing who calls something): each
# line of stdin that is (or starts with "<path>:") a path of one of the module's files in that folder (a unit file or
# MSBDWindowCoreInternal.h) reads as the same folder's MSBDWindowCore.x; any other line is printed as it is.
# (Made from tools/m04view.py, the menu bar module's view, 1.8.9.8.)
import os, re, sys

IMPORT = '#import "MSBDWindowCoreInternal.h"'
END_PREFIX = "// ==== the trampolines the rest of MacStatusBarCore calls (MSBDWindowCore.h) ===="
if len(sys.argv) == 3 and sys.argv[1] == "--names":
    D = sys.argv[2]
    mods = set()
    for f in os.listdir(D):
        p = os.path.join(D, f)
        if f == "MSBDWindowCoreInternal.h" or (f.endswith(".x") and f != "MSBDWindowCore.x" and os.path.isfile(p)
                                               and IMPORT in open(p, encoding="utf-8", errors="surrogateescape").read().split("\n")):
            mods.add(f)
    here = os.path.realpath(D)
    for ln in sys.stdin:
        ln = ln.rstrip("\n")
        path, sep, rest = ln.partition(":")
        d, b = os.path.split(path)
        if b in mods and os.path.realpath(d or ".") == here:
            ln = os.path.join(d, "MSBDWindowCore.x") + sep + rest
        print(ln)
    sys.exit(0)
if len(sys.argv) != 2:
    sys.exit("usage: m07view.py <statusbar dir> | m07view.py --names <statusbar dir> < file names")
D = sys.argv[1]


def read(name):
    with open(os.path.join(D, name), encoding="utf-8", errors="surrogateescape") as f:
        t = f.read().split("\n")
    return t[:-1] if t and t[-1] == "" else t


main = read("MSBDWindowCore.x")
if not os.path.exists(os.path.join(D, "MSBDWindowCoreInternal.h")) or IMPORT not in main:
    sys.stdout.write("\n".join(main) + "\n")
    sys.exit(0)

# the unit files: the Makefile's order, then any other .x file importing the header (a stray one would not be built: still shown)
order = []
mk = os.path.join(D, "Makefile")
if os.path.exists(mk):
    m = re.search(r"^MacStatusBarCore_FILES\s*=\s*(.*)$", open(mk, encoding="utf-8").read(), re.M)
    if m:
        order = [f for f in m.group(1).split() if f.endswith(".x")]
units = []
for f in order + sorted(os.listdir(D)):
    if f.endswith(".x") and f != "MSBDWindowCore.x" and f not in units and os.path.isfile(os.path.join(D, f)) and IMPORT in read(f):
        units.append(f)


def split(lines, name):
    i = lines.index(IMPORT)
    ends = [k for k, ln in enumerate(lines) if ln.startswith(END_PREFIX)]
    if len(ends) > 1:
        sys.exit(f"m07view: {name}: the trampolines' line {len(ends)} times")
    e = ends[0] if ends else len(lines)
    if e < i:
        sys.exit(f"m07view: {name}: the trampolines' line comes before the header import")
    return lines[:i], lines[i + 1:e], lines[e:e + 1], lines[e + 1:]


BRIDGE = re.compile(r"MSBD_INTERNAL .*?\bMSBDWin_(\w+?)(_ref)?\s*\(")


def tail_blocks(lines):
    """The end part's pieces: a trampoline (one MSBDWin_* line, with its own #if / #endif block) or anything else up to a closing brace
    at column 0 (an init function)."""
    blocks, cur, held = [], [], False
    opened = lambda b: sum(1 for x in b if x.startswith("#if")) - sum(1 for x in b if x.startswith("#endif"))
    for ln in lines:
        cur.append(ln)
        if held:
            if ln.startswith("#endif") and opened(cur) == 0:
                blocks.append(cur)
                cur, held = [], False
            continue
        bridge = BRIDGE.match(ln)
        if ln.startswith("#if") or ln.startswith("//") or not ln.strip():
            continue
        if bridge and opened(cur) > 0:
            held = True
            continue
        if bridge or ln == "}" or ln.startswith("#endif") or (ln.rstrip().endswith("}") and not ln.startswith((" ", "\t"))):
            blocks.append(cur)
            cur = []
    if cur:
        blocks.append(cur)
    return blocks


def bridge_key(block):
    """(0, file order) for the hook's own accessors (logos_orig_..._ref: first, as in MSBDWindowCore.x), else (1, the name it reaches):
    MSBDWindowCore.x lists its trampolines in that order."""
    if any("%init(" in ln for ln in block):
        return None
    for ln in block:
        m = BRIDGE.match(ln)
        if m:
            return (0, "") if m.group(1).startswith("logos_orig_") else (1, m.group(1))
    return None


pre, body0, endline, tail0 = split(main, "MSBDWindowCore.x")
hdr = read("MSBDWindowCoreInternal.h")
moved = []
on = False
for ln in hdr:
    if ln.startswith("// ---- moved here from MSBDWindowCore.x"):
        on = True
        continue
    if ln.startswith("// ---- functions and variables one file defines for another"):
        break
    if on:
        moved.append(ln)

# (the header's moved part goes after MSBDWindowCore.x's first forward declarations line, where the code it came from starts)
FWD = "// (forward declarations StatusBar.x had for the code below)"
k = body0.index(FWD) + 1 if FWD in body0 else 0
out = pre + body0[:k] + moved + body0[k:]
tails = [tail0]
for f in units:
    _, b, _, t = split(read(f), f)
    out += b
    tails.append(t)
out += endline
blocks = [bl for t in tails for bl in tail_blocks(t)]
out += [ln for bl in blocks if bridge_key(bl) is None for ln in bl]
idx = sorted((bridge_key(bl), n) for n, bl in enumerate(blocks) if bridge_key(bl) is not None)
out += [ln for _, n in idx for ln in blocks[n]]

# (In front of a chunk a unit file repeats the line that governed the chunk's crash map section in MSBDWindowCore.x; a repeated
# `// ==== END SECTION: X ====` with no SECTION X open at that point would end, in this text, a section a check looks for before it
# starts. MSBDWindowCore.x had no such line, so one is left out here.)
SEC = re.compile(r"// ==== (END )?SECTION: (\S+) ====$")
kept, open_ = [], []
for ln in out:
    m = SEC.match(ln.rstrip())
    if m and m.group(1):
        if m.group(2) not in open_:
            continue
        del open_[len(open_) - 1 - open_[::-1].index(m.group(2))]
    elif m:
        open_.append(m.group(2))
    kept.append(ln)
out = kept


def unshare(ln):
    ln = re.sub(r"^(\s*)extern MSBD_WINDOW_CORE_SHARED ", r"\1static ", ln)
    return re.sub(r"\bMSBD_WINDOW_CORE_SHARED ", "static ", ln)


sys.stdout.write("\n".join(unshare(ln) for ln in out) + "\n")
