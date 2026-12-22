#!/usr/bin/env python3
# check-crosspart-exports.py <source-root> [<staged-part-dir>] [--no-ext15] [--archs arm64,arm64e]
#
# Build-time and contract verifier for common/CrossPartAPI.h (Wave 0 Pilot):
#   1. Parses common/CrossPartAPI.h and verifies all 63 main + 13 external desktop (tier ext15) exports carry MSBD_EXPORT
#      (default visibility) and map to their owning library.
#   2. Scans the entire repository (excluding .git, .theos, packages, third_party, tools) for every dlsym(...) and
#      MSBDGuardHelper(...) call targeting an MSBD* or DMDock* symbol (resolving string-literal #define constants too),
#      and fails if any target is missing from common/CrossPartAPI.h.
#   3. When <staged-part-dir> is given (called from Makefile internal-stage), runs xcrun nm -gU -arch <arch> (with a
#      60 s timeout, reading full stdout to prevent a SIGPIPE) on every owning .dylib and verifies that every active
#      CrossPartAPI symbol (and every dlsym target in the repo) is exported as global text ("T _<sym>") in every slice.
import os
import re
import subprocess
import sys

SKIP_DIRS = {".git", ".theos", "packages", "third_party", "tools"}
SOURCE_EXTS = (".c", ".m", ".mm", ".x", ".xm", ".h")


def strip_c_comments(src):
    out, i, n = [], 0, len(src)
    while i < n:
        if src.startswith("//", i):
            j = src.find("\n", i)
            j = n if j < 0 else j
            out.append(" " * (j - i))
            i = j
        elif src.startswith("/*", i):
            j = src.find("*/", i + 2)
            j = n if j < 0 else j + 2
            out.append("".join("\n" if c == "\n" else " " for c in src[i:j]))
            i = j
        elif src[i] in ('"', "'"):
            q = src[i]
            j = i + 1
            while j < n and src[j] != q and src[j] != "\n":
                j += 2 if src[j] == "\\" else 1
            out.append(src[i : j + 1])
            i = j + 1
        else:
            out.append(src[i])
            i += 1
    return "".join(out)


def parse_crosspart_header(api_path):
    if not os.path.isfile(api_path):
        return None, [f"missing header: {api_path}"]
    raw = open(api_path, encoding="utf-8", errors="replace").read()
    problems = []
    if not re.search(r'#\s*define\s+MSBD_EXPORT\s+__attribute__\s*\(\(\s*visibility\s*\(\s*"default"\s*\)', raw):
        problems.append("CrossPartAPI.h does not define MSBD_EXPORT with visibility(\"default\")")

    entries = {}
    lines = raw.splitlines()
    pending = None
    for idx, ln in enumerate(lines, 1):
        m_tag = re.match(r"^\s*//\s*EXPORT:\s*(\w+)\s+(\w+)\s+(main|ext15)\s*$", ln)
        if m_tag:
            pending = (m_tag.group(1), m_tag.group(2), m_tag.group(3), idx)
            continue
        if pending is not None:
            s = ln.strip()
            if not s or s.startswith("//"):
                continue
            dylib, sym, tier, tag_ln = pending
            pending = None
            m_decl = re.match(r"^MSBD_EXPORT(?:_USED)?\s+.+\b" + re.escape(sym) + r"\s*\([^;]*\)\s*;$", s)
            if not m_decl:
                problems.append(
                    f"CrossPartAPI.h:{idx}: expected MSBD_EXPORT prototype for {sym} after EXPORT tag at line {tag_ln}, got: {s}"
                )
                continue
            if sym in entries:
                problems.append(f"CrossPartAPI.h:{idx}: duplicate EXPORT entry for {sym}")
                continue
            entries[sym] = {"dylib": dylib, "tier": tier, "line": idx}
    if pending is not None:
        problems.append(f"CrossPartAPI.h:{pending[3]}: dangling EXPORT tag for {pending[1]} without prototype")
    return entries, problems


def scan_repo_dlsym_targets(src_root):
    macros = {}
    files = []
    for dp, dn, fn in os.walk(src_root):
        dn[:] = [d for d in dn if d not in SKIP_DIRS]
        for f in sorted(fn):
            if f.endswith(SOURCE_EXTS):
                p = os.path.join(dp, f)
                rel = os.path.relpath(p, src_root)
                raw = open(p, encoding="utf-8", errors="replace").read()
                sc = strip_c_comments(raw)
                files.append((rel, sc))
                for m in re.finditer(r'#\s*define\s+([A-Za-z_]\w*)\s+"((?:MSBD|DMDock)[A-Za-z0-9_]*)"', sc):
                    macros[m.group(1)] = m.group(2)

    targets = {}
    dlsym_rx = re.compile(
        r'\b(?:dlsym\s*\(\s*([^,]+?)\s*,|MSBDGuardHelper\s*\()\s*(?:"([A-Za-z0-9_]+)"|([A-Za-z_]\w*))\s*\)'
    )
    for rel, sc in files:
        for lineno, ln in enumerate(sc.splitlines(), 1):
            for m in dlsym_rx.finditer(ln):
                hdl = (m.group(1) or "MacCrashBlame").strip()
                lit, ident = m.group(2), m.group(3)
                sym = lit if lit else macros.get(ident, "")
                if sym.startswith(("MSBD", "DMDock")):
                    targets.setdefault(sym, []).append(f"{rel}:{lineno} ({hdl})")
    return targets


def read_nm_text_exports(dylib_path, arch):
    cmd = ["xcrun", "nm", "-gU", "-arch", arch, dylib_path]
    r = subprocess.run(cmd, check=False, capture_output=True, text=True, timeout=60)
    if r.returncode != 0:
        raise RuntimeError(f"xcrun nm failed ({r.returncode}) on {dylib_path} ({arch}): {r.stderr.strip()}")
    exported = set()
    for ln in r.stdout.splitlines():
        parts = ln.split()
        if len(parts) >= 3 and parts[1] == "T" and parts[2].startswith("_"):
            exported.add(parts[2][1:])
    return exported


def main():
    args = sys.argv[1:]
    if not args or "-h" in args or "--help" in args:
        print("usage: check-crosspart-exports.py <source-root> [<staged-part-dir>] [--no-ext15] [--archs arm64,arm64e]")
        return 0 if ("-h" in args or "--help" in args) else 2

    ext15 = os.environ.get("MSBD_EXT15", "1") != "0"   # (common/ext15.mk: the build switch, 1 in every shipped build)
    archs = ["arm64", "arm64e"]
    pos = []
    i = 0
    while i < len(args):
        a = args[i]
        if a == "--no-ext15":
            ext15 = False
            i += 1
        elif a == "--archs" and i + 1 < len(args):
            archs = [x.strip() for x in args[i + 1].split(",") if x.strip()]
            i += 2
        elif a.startswith("-"):
            print(f"check-crosspart-exports: unknown flag: {a}", file=sys.stderr)
            return 2
        else:
            pos.append(a)
            i += 1

    if len(pos) not in (1, 2):
        print("usage: check-crosspart-exports.py <source-root> [<staged-part-dir>] [--no-ext15] [--archs arm64,arm64e]", file=sys.stderr)
        return 2

    src_root = os.path.abspath(pos[0])
    part_dir = os.path.abspath(pos[1]) if len(pos) == 2 else None

    api_path = os.path.join(src_root, "common", "CrossPartAPI.h")
    entries, problems = parse_crosspart_header(api_path)
    if entries is None:
        for p in problems:
            print(f"crosspart-exports: FAIL: {p}", file=sys.stderr)
        return 1

    main_syms = {s for s, v in entries.items() if v["tier"] == "main"}
    ext15_syms = {s for s, v in entries.items() if v["tier"] == "ext15"}
    if len(main_syms) < 63:
        problems.append(f"CrossPartAPI.h declares only {len(main_syms)} main symbols (expected >= 63)")
    if len(ext15_syms) < 13:
        problems.append(f"CrossPartAPI.h declares only {len(ext15_syms)} ext15 symbols (expected >= 13)")

    dlsym_targets = scan_repo_dlsym_targets(src_root)
    for sym, callers in sorted(dlsym_targets.items()):
        if sym not in entries:
            problems.append(
                f"dlsym target '{sym}' ({', '.join(callers)}) is NOT declared in common/CrossPartAPI.h"
            )
        elif entries[sym]["tier"] == "ext15" and any(not c.startswith("statusbar/Ext15Desktop.m:") for c in callers):
            problems.append(
                f"dlsym target '{sym}' ({', '.join(callers)}) is the external desktop's only (tier ext15) in CrossPartAPI.h but called outside statusbar/Ext15Desktop.m"
            )

    if part_dir is not None:
        active_syms = {s: v for s, v in entries.items() if v["tier"] == "main" or ext15}
        by_dylib = {}
        for s, v in active_syms.items():
            by_dylib.setdefault(v["dylib"], []).append(s)

        for dylib, syms in sorted(by_dylib.items()):
            dpath = os.path.join(part_dir, dylib + ".dylib")
            if not os.path.isfile(dpath):
                problems.append(f"missing staged library: {dpath}")
                continue
            for arch in archs:
                try:
                    exported = read_nm_text_exports(dpath, arch)
                except Exception as exc:
                    problems.append(str(exc))
                    continue
                for sym in sorted(syms):
                    if sym not in exported:
                        callers = ", ".join(dlsym_targets.get(sym, ["CrossPartAPI contract"]))
                        problems.append(
                            f"missing export _{sym} in {dylib}.dylib ({arch}); callers: {callers}"
                        )

    if problems:
        for p in problems:
            print(f"crosspart-exports: FAIL: {p}", file=sys.stderr)
        return 1

    msg = (
        f"crosspart-exports: PASS ({len(main_syms)} main + {len(ext15_syms)} ext15 declared, "
        f"{len(dlsym_targets)} repo dlsym targets matched"
    )
    if part_dir is not None:
        checked_n = len(main_syms) + (len(ext15_syms) if ext15 else 0)
        msg += f", {checked_n} exports verified across {'+'.join(archs)}"
    msg += ")"
    print(msg)
    return 0


if __name__ == "__main__":
    sys.exit(main())
