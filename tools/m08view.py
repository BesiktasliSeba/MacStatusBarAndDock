#!/usr/bin/env python3
# m08view.py -- the Stage Manager module's .x files read as one text, for the source checks (tools/test-*.sh) that read
# statusbar/MSBDStageManager.x. 1.9.0.0 moves the module's code out of MSBDStageManager.x into unit files (MSBDStageModel.x,
# MSBDStageDragResize.x, MSBDStagePlacement.x, MSBDStageDesktops.x: the .x files that import MSBDStageManagerInternal.h) without changing it;
# a check that read MSBDStageManager.x reads this instead and finds every function, hook and section where it looked before.
# Usage: python3 -I m08view.py <statusbar dir> > <file>
# The text: MSBDStageManager.x's prelude and its code, with what MSBDStageManagerInternal.h took from it put back: an item the header marks
# "(moved here from MSBDStageManager.x's SECTION: X)" right after the line that opens SECTION X (wherever that section is now), the other
# moved items and the include lines of the rule headers several files use right after the forward declarations block; each unit file's
# forward declarations block goes back into that block too (before its closing blank line); then each unit file's code in the Makefile's
# order, then the end part (from the line "// ===== end Stage Manager module body =====") of every file: the init functions first, then
# the MSBDStage_* trampolines in MSBDStageManager.x's own order (by the name each one reaches, as there). MSBD_STAGE_MODULE_SHARED (what
# was `static` before the split and is now shared by two of the module's files) reads as `static` again, and a unit's "this file owns"
# line (#define DMSM_..._OWNER 1) is left out. Only lines of the files themselves: nothing is added (an END SECTION line with no such
# section open is left out: see below). A tree from before the split (no MSBDStageManagerInternal.h) gives MSBDStageManager.x as it is.
# python3 -I m08view.py --names <statusbar dir>: for a check that compares FILE NAMES (a grep of the tree listing who calls something): each
# line of stdin that is (or starts with "<path>:") a path of one of the module's files in that folder (a unit file or
# MSBDStageManagerInternal.h) reads as the same folder's MSBDStageManager.x; any other line is printed as it is.
# (Made from tools/m07view.py, the window core module's view, 1.8.9.9.)
import os, re, sys

MAIN = "MSBDStageManager.x"
HEADER = "MSBDStageManagerInternal.h"
IMPORT = '#import "' + HEADER + '"'
END_PREFIX = "// ===== end Stage Manager module body ====="
if len(sys.argv) == 3 and sys.argv[1] == "--names":
    D = sys.argv[2]
    mods = set()
    for f in os.listdir(D):
        p = os.path.join(D, f)
        if f == HEADER or (f.endswith(".x") and f != MAIN and os.path.isfile(p)
                           and IMPORT in open(p, encoding="utf-8", errors="surrogateescape").read().split("\n")):
            mods.add(f)
    here = os.path.realpath(D)
    for ln in sys.stdin:
        ln = ln.rstrip("\n")
        path, sep, rest = ln.partition(":")
        d, b = os.path.split(path)
        if b in mods and os.path.realpath(d or ".") == here:
            ln = os.path.join(d, MAIN) + sep + rest
        print(ln)
    sys.exit(0)
if len(sys.argv) != 2:
    sys.exit("usage: m08view.py <statusbar dir> | m08view.py --names <statusbar dir> < file names")
D = sys.argv[1]


def read(name):
    with open(os.path.join(D, name), encoding="utf-8", errors="surrogateescape") as f:
        t = f.read().split("\n")
    return t[:-1] if t and t[-1] == "" else t


main = read(MAIN)
if not os.path.exists(os.path.join(D, HEADER)) or IMPORT not in main:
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
    if f.endswith(".x") and f != MAIN and f not in units and os.path.isfile(os.path.join(D, f)) and IMPORT in read(f):
        units.append(f)


def split(lines, name):
    i = lines.index(IMPORT)
    ends = [k for k, ln in enumerate(lines) if ln.startswith(END_PREFIX)]
    if len(ends) > 1:
        sys.exit(f"m08view: {name}: the end-of-body line {len(ends)} times")
    e = ends[0] if ends else len(lines)
    if e < i:
        sys.exit(f"m08view: {name}: the end-of-body line comes before the header import")
    return lines[:i], lines[i + 1:e], lines[e:e + 1], lines[e + 1:]


BRIDGE = re.compile(r"MSBD_INTERNAL .*?\bMSBDStage_(\w+?)(_ref)?\s*\(")


def tail_blocks(lines):
    """The end part's pieces: a trampoline (one MSBDStage_* line, with its own #if / #endif block; or a function to its closing brace)
    or anything else up to a closing brace at column 0 (an init function)."""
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
        if bridge and not ln.rstrip().endswith("}"):
            continue   # (a trampoline over several lines: to its closing brace)
        if bridge or ln == "}" or ln.startswith("#endif") or (ln.rstrip().endswith("}") and not ln.startswith((" ", "\t"))):
            blocks.append(cur)
            cur = []
    if cur:
        blocks.append(cur)
    return blocks


def bridge_key(block):
    """(1, the name it reaches) for a trampoline: MSBDStageManager.x lists them in that order; None for an init function."""
    if any("%init(" in ln for ln in block):
        return None
    for ln in block:
        m = BRIDGE.match(ln)
        if m:
            return (0, "") if m.group(1).startswith("logos_orig_") else (1, m.group(1))
    return None


pre, body0, endline, tail0 = split(main, MAIN)
pre = [ln for ln in pre if not re.match(r"#define DMSM_\w+_OWNER 1\b", ln)]
hdr = read(HEADER)
early, moved_free, moved_sec = [], [], []   # (include lines; items outside a SECTION; [(section, lines)])
state, cur = None, None
for ln in hdr:
    if ln.startswith("// ---- the rule headers more than one of the module's files use"):
        state = "early"
        continue
    if ln.startswith("// ---- moved here from " + MAIN):
        state, cur = "moved", None
        continue
    if ln.startswith("// ---- "):
        state = None
        continue
    if state == "early":
        if ln.lstrip().startswith("#include") or ln.lstrip().startswith("#import"):
            early.append(ln)
    elif state == "moved":
        m = re.match(r"// \(moved here from \S+'s SECTION: (\S+)\)$", ln)
        if m:
            cur = (m.group(1), [])
            moved_sec.append(cur)
            continue
        if re.match(r"// \(moved here from \S+, outside its SECTION blocks\)$", ln):
            cur = None
            continue
        (cur[1] if cur else moved_free).append(ln)

FWD = "// (forward declarations StatusBar.x had for the code below)"
STATE_NOTE = "// (the state header this file owns:"
MARK_SEC = re.compile(r"// \(moved here from \S+'s SECTION: (\S+)\)$")
MARK_FREE = re.compile(r"// \(moved here from \S+, outside its SECTION blocks\)$")


def unit_body(b):
    """a unit's code without its forward declarations block and without the marked lines of its owned state headers' block:
    (free forward declarations, [(section, lines)], the rest)"""
    free, secs = [], []
    ks = [k for k, ln in enumerate(b) if ln.startswith(STATE_NOTE)]
    if ks:   # (the include lines of a state header it owns: those marked with a SECTION go back there, the others stay)
        k = ks[0]
        e = k + 2
        keep, cur = [], None
        while e < len(b) and (b[e].lstrip().startswith("#include") or MARK_SEC.match(b[e])):
            m = MARK_SEC.match(b[e])
            if m:
                cur = (m.group(1), [])
                secs.append(cur)
            else:
                (cur[1] if cur else keep).append(b[e])
            e += 1
        b = b[:k + 2] + keep + b[e:]
    if FWD in b:
        k = b.index(FWD)
        e = k + 1
        cur = None
        while e < len(b) and b[e].strip():
            m = MARK_SEC.match(b[e])
            if m:
                cur = (m.group(1), [])
                secs.append(cur)
            elif MARK_FREE.match(b[e]):
                cur = None
            else:
                (cur[1] if cur else free).append(b[e])
            e += 1
        b = b[:k] + b[e + 1:]   # (the block and its closing blank line)
    return free, secs, b


fwds, bodies, tails = [], [], [tail0]
f0, s0, body0 = unit_body(body0)
fwds += f0
moved_sec += s0
for f in units:
    _, b, _, t = split(read(f), f)
    fw, sc, b = unit_body(b)
    fwds += fw
    moved_sec += sc
    bodies.append(b)
    tails.append(t)

# the core's forward declarations block: "// Intra-module forward declarations" up to the first blank line
out = list(body0)
FB = "// Intra-module forward declarations"
if FB in out:
    k = out.index(FB) + 1
    while k < len(out) and out[k].strip():
        k += 1
    out[k:k] = fwds
    k += len(fwds) + 1   # (past the blank line)
    out[k:k] = early + moved_free
else:
    out = fwds + early + moved_free + out
out = pre + out
for b in bodies:
    out += b
for sec, ls in moved_sec:
    opener = "// ==== SECTION: " + sec + " ===="
    ks = [k for k, ln in enumerate(out) if ln.rstrip() == opener]
    if len(ks) != 1:
        sys.exit(f"m08view: SECTION {sec}: its opening line {len(ks)} times")
    out[ks[0] + 1:ks[0] + 1] = ls
out += endline
blocks = [bl for t in tails for bl in tail_blocks(t)]
out += [ln for bl in blocks if bridge_key(bl) is None for ln in bl]
idx = sorted((bridge_key(bl), n) for n, bl in enumerate(blocks) if bridge_key(bl) is not None)
out += [ln for _, n in idx for ln in blocks[n]]

# (In front of a chunk a unit file repeats the line that governed the chunk's crash map section in MSBDStageManager.x; a repeated
# `// ==== END SECTION: X ====` with no SECTION X open at that point would end, in this text, a section a check looks for before it
# starts. MSBDStageManager.x had no such line, so one is left out here.)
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
    ln = re.sub(r"^(\s*)extern MSBD_STAGE_MODULE_SHARED ", r"\1static ", ln)
    return re.sub(r"\bMSBD_STAGE_MODULE_SHARED ", "static ", ln)


sys.stdout.write("\n".join(unshare(ln) for ln in out) + "\n")
