#!/usr/bin/env python3
# m04view.py -- the menu bar module's .x files read as one text, for the source checks (tools/test-*.sh) that read statusbar/MSBDMenuBar.x.
# 1.8.9.8 moved the module's code out of MSBDMenuBar.x into unit files (MSBDMenuWindow.x, MSBDAppMenusHost.x, ...: the .x files that import
# MSBDMenuBarInternal.h) without changing it; a check that read MSBDMenuBar.x reads this instead and finds every function, hook and section
# where it looked before. Usage: python3 -I m04view.py <statusbar dir> > <file>
# The text: MSBDMenuBar.x's prelude and code (the types, macros, interfaces and constants MSBDMenuBarInternal.h took from it right after its
# forward declarations line), each unit file's code in the Makefile's order, then the end part (after "// ===== end menu bar module sections
# =====") of every file, the init functions first and the MSBDMenu_* bridges last, as MSBDMenuBar.x had them. MSBD_MENU_BAR_SHARED (what was `static` before the split and is
# now shared by two of the module's files) reads as `static` again. Only lines of the files themselves: nothing is added (an END SECTION line a unit file repeats
# for the crash map, with no such section open, is left out: see below). A tree from before
# the split (no MSBDMenuBarInternal.h) gives MSBDMenuBar.x as it is.
# python3 -I m04view.py --names <statusbar dir>: for a check that compares FILE NAMES (a grep of the tree listing who calls something): each
# line of stdin that is (or starts with "<path>:") a path of one of the module's files in that folder (a unit file or MSBDMenuBar
# Internal.h) reads as the same folder's MSBDMenuBar.x; any other line is printed as it is.
import os, re, sys

IMPORT = '#import "MSBDMenuBarInternal.h"'
END = "// ===== end menu bar module sections ====="
if len(sys.argv) == 3 and sys.argv[1] == "--names":
    D = sys.argv[2]
    mods = set()
    for f in os.listdir(D):
        p = os.path.join(D, f)
        if f == "MSBDMenuBarInternal.h" or (f.endswith(".x") and f != "MSBDMenuBar.x" and os.path.isfile(p)
                                            and IMPORT in open(p, encoding="utf-8", errors="surrogateescape").read().split("\n")):
            mods.add(f)
    here = os.path.realpath(D)
    for ln in sys.stdin:
        ln = ln.rstrip("\n")
        path, sep, rest = ln.partition(":")
        d, b = os.path.split(path)
        if b in mods and os.path.realpath(d or ".") == here:
            ln = os.path.join(d, "MSBDMenuBar.x") + sep + rest
        print(ln)
    sys.exit(0)
if len(sys.argv) != 2:
    sys.exit("usage: m04view.py <statusbar dir> | m04view.py --names <statusbar dir> < file names")
D = sys.argv[1]


def read(name):
    with open(os.path.join(D, name), encoding="utf-8", errors="surrogateescape") as f:
        t = f.read().split("\n")
    return t[:-1] if t and t[-1] == "" else t


main = read("MSBDMenuBar.x")
if not os.path.exists(os.path.join(D, "MSBDMenuBarInternal.h")) or IMPORT not in main:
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
    if f.endswith(".x") and f != "MSBDMenuBar.x" and f not in units and os.path.isfile(os.path.join(D, f)) and IMPORT in read(f):
        units.append(f)


def split(lines, name):
    i = lines.index(IMPORT)
    e = lines.index(END) if END in lines else len(lines)
    if e < i:
        sys.exit(f"m04view: {name}: the end line comes before the header import")
    return lines[:i], lines[i + 1:e], lines[e + 1:]


def tail_blocks(lines):
    """The end part's pieces: a bridge (one MSBDMenu_* line, with its own #if / #endif) or anything else up to a closing brace at column 0."""
    # (A bridge under its own #if, e.g. `#if DEBUG` / the bridge / `#endif`, ends at that #endif: ended at the bridge line, the #endif
    # was a piece of its own, and the view put every such #endif in front of all the bridges, away from its #if.)
    blocks, cur, held = [], [], False
    opened = lambda b: sum(1 for x in b if x.startswith("#if")) - sum(1 for x in b if x.startswith("#endif"))
    for ln in lines:
        cur.append(ln)
        if held:
            if ln.startswith("#endif") and opened(cur) == 0:
                blocks.append(cur)
                cur, held = [], False
            continue
        bridge = re.match(r"MSBD_INTERNAL .*\bMSBDMenu_", ln)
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


def is_bridge(block):
    return any(re.match(r"MSBD_INTERNAL .*\bMSBDMenu_", ln) for ln in block)


pre, body0, tail0 = split(main, "MSBDMenuBar.x")
hdr = read("MSBDMenuBarInternal.h")
moved = []
on = False
for ln in hdr:
    if ln.startswith("// ---- moved here from MSBDMenuBar.x"):
        on = True
        continue
    if ln.startswith("// ---- functions and variables one file defines for another"):
        break
    if on:
        moved.append(ln)

# (the header's moved part goes after MSBDMenuBar.x's forward declarations line, where the code that rebuilds the old StatusBar.x starts)
FWD = "// ---- Intra-module forward declarations ----"
k = body0.index(FWD) + 1 if FWD in body0 else 0
out = pre + body0[:k] + moved + body0[k:]
tails = [tail0]
for f in units:
    _, b, t = split(read(f), f)
    out += b
    tails.append(t)
out.append(END)
blocks = [bl for t in tails for bl in tail_blocks(t)]
out += [ln for bl in blocks if not is_bridge(bl) for ln in bl]
out += [ln for bl in blocks if is_bridge(bl) for ln in bl]


# (In front of a chunk a unit file repeats the line that governed the chunk's crash map section in MSBDMenuBar.x; a repeated
# `// ==== END SECTION: X ====` with no SECTION X open at that point would end, in this text, a section a check looks for before it
# starts. MSBDMenuBar.x had no such line, so one is left out here.)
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
    ln = re.sub(r"^(\s*)extern MSBD_MENU_BAR_SHARED ", r"\1static ", ln)
    return re.sub(r"\bMSBD_MENU_BAR_SHARED ", "static ", ln)


sys.stdout.write("\n".join(unshare(ln) for ln in out) + "\n")
