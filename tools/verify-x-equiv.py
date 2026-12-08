#!/usr/bin/env python3
"""verify-x-equiv.py: cross-build equivalence checks of a restructured MacStatusBarCore against a reference build.

Usage:
  verify-x-equiv.py --pub-dylib P.dylib --pub-dsym-dir D1 --new-dylib N.dylib --new-dsym-dir D2
                    --objdir <statusbar/.theos/obj> --makefile <statusbar/Makefile>
                    [--cc-log <build log made with messages=yes>]... [--units a.m,b.m] [--out DIR]
                    [--checks statics,undef,init,funcs] [--archs arm64,arm64e] [--allow FILE]

  --pub-dsym-dir / --new-dsym-dir: folders holding <arch>/MacStatusBarCore.dylib.dSYM (or the .dSYM itself for one arch).
Checks (each prints one summary line, details go to --out):
  statics  split-brain statics: local data symbols g[A-Z]*, s[A-Z]*, orig_*, _logos_orig_* defined in two or more of the image's
           object files (xcrun nm -pa); each hit with the header lines that define it
  undef    every unit in --units compiled again from its exact compile line (taken from --cc-log) with -Wundef -Werror=undef;
           Theos' own include paths become system paths so only our code is checked; 0 errors
  init     per slice: constructors (__mod_init_func / __init_offsets entries) equal to reference (count, owner roles, link order
           when dSYMs are supplied); 0 +load (__objc_nlclslist / __objc_nlcatlist)
  funcs    per-function normalized disassembly (xcrun otool -tV, function ranges from the dSYM symbol tables; stub calls named from
           __objc_stubs / __stubs / __auth_stubs and the indirect symbol table; addresses, PC-relative targets and adrp page offsets
           normalized; branch targets named by function): identical / differs-explained / differs-unexplained / new / gone.
           Mechanical reasons recognized and labelled per function: layout only, forwarder to moved body, cross-unit calling
           convention, register allocation + argument setup, block renumbering within a method family, module global through an
           accessor + ARC traffic, callee-saved / stack-frame / getters / folded SDK inline helpers, or --allow regex<TAB>reason.
Exit 0 when every requested check passes, 1 otherwise, 2 on bad input. xcrun tools run under a timeout; one slice at a time.
"""
import sys
sys.dont_write_bytecode = True

import argparse, bisect, collections, difflib, os, re, shlex, subprocess

def sh(argv, timeout=900):
    return subprocess.run(['perl', '-e', 'alarm shift; exec @ARGV', str(timeout)] + argv,
                          capture_output=True, text=True, errors='replace')

def find_dsym_dwarf(d, arch):
    if not d:
        return None
    for c in (os.path.join(d, arch, 'MacStatusBarCore.dylib.dSYM'), d):
        p = os.path.join(c, 'Contents', 'Resources', 'DWARF', 'MacStatusBarCore.dylib')
        if os.path.exists(p):
            return p
    return None

def dsym_dwarf(d, arch):
    p = find_dsym_dwarf(d, arch)
    if p:
        return p
    sys.exit(f'no dSYM for {arch} under {d}')

# ---------------------------------------------------------------- statics
PAT = re.compile(r'^(g[A-Z]|s[A-Z]|orig_|_logos_orig)')

def makefile_units(makefile_path, include_debug=False):
    txt = open(makefile_path, errors='replace').read()
    files = []
    m = re.search(r'^MacStatusBarCore_FILES\s*=\s*(.*)$', txt, re.M)
    if m:
        files.extend(m.group(1).split())
    if include_debug:
        for m2 in re.finditer(r'^MacStatusBarCore_FILES\s*\+=\s*(.*)$', txt, re.M):
            for u in m2.group(1).split():
                if u not in files:
                    files.append(u)
    return files

def check_statics(a, out):
    files = makefile_units(a.makefile, include_debug=False)
    od = os.path.join(a.objdir, 'arm64')
    objs = {}
    for fn in sorted(os.listdir(od)):
        for f in files:
            if fn.startswith(f + '.') and fn.endswith('.o'):
                objs[fn] = os.path.join(od, fn)
    seen = collections.defaultdict(set)
    for fn, p in objs.items():
        r = sh(['xcrun', 'nm', '-pa', p], 120)
        for ln in r.stdout.splitlines():
            m = re.match(r'^[0-9a-f]+\s+([bdsBDS])\s+(\S+)$', ln)
            if not m or m.group(1).isupper():
                continue
            name = m.group(2)
            base = name[1:] if name.startswith('_') else name
            base = base.split('.')[0]
            if PAT.match(base):
                seen[name].add(fn)
    hits = {k: v for k, v in seen.items() if len(v) > 1}
    src = os.path.dirname(os.path.abspath(a.makefile))
    with open(os.path.join(out, 'statics.txt'), 'w') as f:
        f.write(f'objects: {", ".join(objs)}\n')
        for k in sorted(hits):
            nm = (k[1:] if k.startswith('_') else k).split('.')[0]
            r = subprocess.run(['grep', '-rnE', r'^\s*static\b[^;(]*\b' + re.escape(nm) + r'\b',
                                src, os.path.join(src, '..', 'common'), '--include=*.h'],
                               capture_output=True, text=True)
            f.write(f'{k}: {sorted(hits[k])}\n' + ''.join('    ' + l + '\n' for l in r.stdout.splitlines()[:4]))
    print(f'statics: {"PASS" if not hits else "FAIL"} {len(hits)} duplicate local data symbols in {len(objs)} objects'
          + (f' {sorted(hits)[:12]}' if hits else ''))
    return not hits

# ---------------------------------------------------------------- undef
def cc_lines(logs):
    lines = {}
    for lg in logs:
        for ln in open(lg, errors='replace'):
            ln = re.sub(r'\x1b\[[0-9;]*m', '', ln)
            if 'clang' not in ln or ' -c ' not in ln:
                continue
            i = ln.find('/clang')
            j = ln.rfind(' ', 0, i) + 1
            try:
                argv = shlex.split(ln[j:].strip().rstrip(')'))
            except ValueError:
                continue
            if argv:
                argv[0] = argv[0].lstrip('(')
            k = argv.index('-o') if '-o' in argv else -1
            src = argv[k - 1] if k > 0 and not argv[k - 1].startswith('-') else None
            arch = argv[argv.index('-arch') + 1] if '-arch' in argv else '?'
            if src:
                lines[(os.path.basename(src), arch, 'dbg' if '-DDEBUG' in ' '.join(argv) else 'rel', lg)] = argv
    return lines

def check_undef(a, out):
    units = [u for u in (a.units or '').split(',') if u]
    lines = cc_lines(a.cc_log or [])
    ok = True
    n = 0
    res = []
    logos_pl = os.path.join(os.environ.get('THEOS') or os.path.expanduser('~/theos'), 'bin', 'logos.pl')
    cwd = os.path.dirname(os.path.abspath(a.makefile))
    import tempfile
    tmp_xm_dir = tempfile.mkdtemp(prefix='vxe-undef-')
    try:
        def prepare_cc_argv(argv, base_name):
            r2, skip = [], 0
            for x in argv:
                if skip:
                    skip -= 1
                    continue
                if x in ('-MT', '-MF', '-o'):
                    skip = 1
                    continue
                if x in ('-MMD', '-MP', '-fcolor-diagnostics') or x.startswith(('-fbuild-session-file', '-fmodules-validate-once')):
                    continue
                if re.match(r'-F.*/theos/', x):
                    x = '-iframework' + x[2:]
                elif re.match(r'-I.*/theos/', x):
                    r2.append('-isystem')
                    x = x[2:]
                elif base_name.endswith(('.x', '.xm')) and x.endswith(('.m', '.mm')) and os.path.basename(x).startswith(base_name):
                    cand = x if os.path.isabs(x) else os.path.join(cwd, x)
                    if not os.path.exists(cand) and os.path.exists(logos_pl) and os.path.exists(os.path.join(cwd, base_name)):
                        gen = os.path.join(tmp_xm_dir, base_name.replace('/', '_') + '.m')
                        if not os.path.exists(gen):
                            lr = subprocess.run(['perl', logos_pl, '-c', 'warnings=error', '-c', 'generator=MobileSubstrate', os.path.join(cwd, base_name)],
                                                capture_output=True, text=True, errors='replace')
                            open(gen, 'w').write(lr.stdout)
                        x = gen
                r2.append(x)
            return r2

        for (src, arch, mode, lg), argv in sorted(lines.items()):
            base = re.sub(r'\.(x|xm)\.(m|mm)$', r'.\1', src)
            if base not in units:
                continue
            r2 = prepare_cc_argv(argv, base)
            if mode == 'rel':
                r2.append('-DDEBUG=0')
            p = subprocess.run(['perl', '-e', 'alarm 900; exec @ARGV'] + r2 + ['-Wundef', '-Werror=undef', '-fsyntax-only'],
                               cwd=cwd, capture_output=True, text=True, errors='replace')
            bad = re.findall(r"'(\w+)' is not defined, evaluates to 0", p.stderr)
            n += 1
            good = p.returncode == 0 and not bad
            ok &= good
            res.append(f'{base} {arch} {mode}: rc {p.returncode}, undefined in #if: {sorted(set(bad))}')
            open(os.path.join(out, f'undef-{base}-{arch}-{mode}.log'), 'w').write(p.stderr[-20000:])
            sb = [v for (s2, a2, m2, l2), v in lines.items()
                  if re.sub(r'\.(x|xm)\.(m|mm)$', r'.\1', s2) in ('StatusBar.x', 'MSBDCoreInit.x') and a2 == arch and m2 == mode]
            if sb:
                sb_argv = prepare_cc_argv(sb[0], re.sub(r'\.(x|xm)\.(m|mm)$', r'.\1', 'StatusBar.x.m'))
                if mode == 'rel':
                    sb_argv.append('-DDEBUG=0')
                def dm(av):
                    q = subprocess.run(['perl', '-e', 'alarm 900; exec @ARGV'] + [x for x in av if x not in ('-c',)] + ['-E', '-dM', '-o', '-'],
                                       cwd=cwd, capture_output=True, text=True, errors='replace')
                    return dict(re.findall(r'^#define (\w+)(?:\(.*?\))?(?: (.*))?$', q.stdout, re.M))
                srcp = os.path.join(cwd, base)
                used = set()
                for f_ in (srcp, os.path.splitext(srcp)[0] + '.h'):
                    if os.path.exists(f_):
                        for ln in open(f_, errors='replace'):
                            if re.match(r'\s*#\s*(if|ifdef|ifndef|elif)\b', ln):
                                used |= set(re.findall(r'\b((?:MSBD|DM)_\w+)\b', ln))
                per_tu_guards = {'MSBD_CORE_MONOLITH_TU', 'MSBD_MSW_DISPLAYS_NO_IMPL', 'MSBD_CRASH_RULE_NO_IMPL'}
                mu, ms = dm(r2), dm(sb_argv)
                diff = sorted(k for k in (used - per_tu_guards) if k in ms and mu.get(k) != ms.get(k))
                if diff:
                    ok = False
                res[-1] += f'; #if macros used {len(used)}, differing from core TU: {diff}'
    finally:
        import shutil as _sh
        _sh.rmtree(tmp_xm_dir, ignore_errors=True)
    missing = [u for u in units if not any(r.startswith(u + ' ') for r in res)]
    ok &= not missing and n > 0
    open(os.path.join(out, 'undef.txt'), 'w').write('\n'.join(res) + f'\nmissing compile lines: {missing}\n')
    print(f'undef: {"PASS" if ok else "FAIL"} {n} compiles of {len(units)} units with -Wundef -Werror=undef'
          + (f'; failing: {[r for r in res if "rc 0," not in r or "evaluates" in r or not r.split("differing from core TU: ")[-1].startswith("[]")][:6]}' if not ok else '')
          + (f'; no compile line: {missing}' if missing else ''))
    return ok

# ---------------------------------------------------------------- init
def sections(dylib, arch):
    r = sh(['xcrun', 'otool', '-arch', arch, '-l', dylib], 120)
    secs = {}
    cur = None
    cur_seg = None
    for ln in r.stdout.splitlines():
        s = ln.strip()
        if s.startswith('sectname '):
            cur = s.split()[1]
        elif s.startswith('segname ') and cur:
            cur_seg = s.split()[1]
        elif s.startswith('size ') and cur:
            secs[cur] = secs.get(cur, 0) + int(s.split()[1], 16)
            secs[(cur_seg, cur)] = int(s.split()[1], 16)
            cur = None
    return secs

def init_entries(dylib, dsym_dir, arch):
    """Return ordered list of (addr, cu_basename, func_name, role) for every Mach-O initializer in slice `arch`."""
    secs = sections(dylib, arch)
    addrs = []
    if secs.get('__init_offsets', 0) > 0:
        r = sh(['xcrun', 'otool', '-arch', arch, '-s', '__TEXT', '__init_offsets', dylib], 60)
        for ln in r.stdout.splitlines():
            m = re.match(r'^[0-9a-f]+\s+([0-9a-f\s]+)$', ln.strip())
            if m:
                addrs.extend(int(w, 16) for w in m.group(1).split())
    if secs.get('__mod_init_func', 0) > 0:
        for seg in ('__DATA_CONST', '__DATA'):
            if secs.get((seg, '__mod_init_func'), 0) > 0:
                r = sh(['xcrun', 'otool', '-arch', arch, '-s', seg, '__mod_init_func', dylib], 60)
                words = []
                for ln in r.stdout.splitlines():
                    m = re.match(r'^[0-9a-f]+\s+([0-9a-f\s]+)$', ln.strip())
                    if m:
                        words.extend(int(w, 16) for w in m.group(1).split())
                for i in range(0, len(words) - 1, 2):
                    ptr = (words[i] | (words[i + 1] << 32)) & 0xFFFFFFFF
                    addrs.append(ptr)
    dw = find_dsym_dwarf(dsym_dir, arch)
    entries = []
    for addr in addrs:
        cu, fn = '?', f'{addr:#x}'
        if dw:
            dr = sh(['xcrun', 'dwarfdump', '-arch', arch, f'--lookup={addr:#x}', dw], 60)
            tag = None
            got_cu = None
            got_fn = None
            for ln in dr.stdout.splitlines():
                s = ln.strip()
                if 'DW_TAG_compile_unit' in s:
                    tag = 'cu'
                elif 'DW_TAG_subprogram' in s:
                    tag = 'fn'
                elif 'DW_TAG_' in s:
                    tag = 'other'
                elif s.startswith('DW_AT_name'):
                    m = re.search(r'"([^"]+)"', s)
                    if m:
                        if tag == 'cu' and got_cu is None:
                            got_cu = os.path.basename(m.group(1))
                        elif tag == 'fn' and got_fn is None:
                            got_fn = m.group(1)
            if got_cu:
                cu = got_cu
            if got_fn:
                fn = got_fn
        role = init_owner_role(cu, fn)
        entries.append((addr, cu, fn, role))
    return entries, secs

def init_owner_role(cu, fn):
    base_cu = re.sub(r'\.(x|xm)\.(m|mm)$', r'.\1', cu or '')
    clean_fn = (fn or '').lstrip('_')
    if base_cu in ('StatusBar.x', 'MSBDCoreInit.x') and clean_fn.startswith('logosLocalCtor_'):
        return 'main_ctor'
    if (base_cu == 'SpotlightFiles.x' and clean_fn.startswith('logosLocalCtor_')) or (
        base_cu == 'MSBDSystemUtilities.m' and clean_fn == 'MSBDSpotlightFilesCtor'
    ):
        return 'spotlight_files_ctor'
    if cu == '?':
        return '?'
    return f'unexpected:{base_cu}:{clean_fn}'

def check_init(a, out):
    ok = True
    parts = []
    detail_lines = []
    for arch in a.archs:
        pe, P = init_entries(a.pub_dylib, getattr(a, 'pub_dsym_dir', None), arch)
        ne, N = init_entries(a.new_dylib, getattr(a, 'new_dsym_dir', None), arch)
        pc = len(pe)
        nc = len(ne)
        nl = N.get('__objc_nlclslist', 0) // 8 + N.get('__objc_nlcatlist', 0) // 8
        pl = P.get('__objc_nlclslist', 0) // 8 + P.get('__objc_nlcatlist', 0) // 8
        good = (pc == nc) and (nl == 0)
        owner_note = ''
        if pe and ne and all(x[3] != '?' for x in pe + ne):
            proles = [x[3] for x in pe]
            nroles = [x[3] for x in ne]
            good &= (proles == nroles) and (nroles[0] == 'main_ctor')
            owner_note = ' [' + ', '.join(f'{cu}:{fn}' for _, cu, fn, _ in ne) + ']'
        elif ne and any(x[3] != '?' for x in ne):
            nroles = [x[3] for x in ne]
            good &= (not any(r.startswith('unexpected:') for r in nroles)) and (nroles[0] == 'main_ctor')
            owner_note = ' [' + ', '.join(f'{cu}:{fn}' for _, cu, fn, _ in ne) + ']'
        ok &= good
        parts.append(f'{arch}: constructors reference {pc} / new {nc}{owner_note}, +load reference {pl} / new {nl}')
        detail_lines.append(f'{arch} reference: {pe}\n{arch} new:       {ne}\n{arch} +load ref={pl} new={nl}\n')
    with open(os.path.join(out, 'init.txt'), 'w') as f:
        f.writelines(detail_lines)
    print(f'init: {"PASS" if ok else "FAIL"} ' + '; '.join(parts))
    return ok

# ---------------------------------------------------------------- funcs (improved rules)
BR = re.compile(r'^(b|bl|b\.\w+|cbz|cbnz|tbz|tbnz|adr|bc\.\w+)$')
TP_NAMES = set()
TP_ALL = {}
TN_ALL = {}
C2 = None

def funcs_of(dylib, dwarf, arch):
    r = sh(['xcrun', 'nm', '-arch', arch, '-n', '-m', dwarf], 300)
    syms = []
    for ln in r.stdout.splitlines():
        m = re.match(r'^([0-9a-f]+) \(__TEXT,__text\) (?:non-)?external (?:\[[^\]]*\] |\([^)]*\) )*(\S.*?)$', ln)
        if m:
            syms.append((int(m.group(1), 16), m.group(2)))
    syms.sort()
    stubs = {}
    for ln in r.stdout.splitlines():
        m = re.match(r'^([0-9a-f]+) \(__TEXT,__(?:objc_stubs|stubs|auth_stubs)\) (?:non-)?external (?:\([^)]*\) )*(\S.*?)$', ln)
        if m:
            stubs[int(m.group(1), 16)] = m.group(2)
    ri = sh(['xcrun', 'otool', '-arch', arch, '-Iv', dylib], 300)
    for ln in ri.stdout.splitlines():
        m = re.match(r'^0x([0-9a-f]+)\s+\d+\s+(\S+)$', ln.strip())
        if m:
            stubs.setdefault(int(m.group(1), 16), m.group(2))
    names = {}
    for s, n in syms:
        names.setdefault(s, n)
    uniq = sorted(names)
    r = sh(['xcrun', 'otool', '-arch', arch, '-tV', dylib], 1800)
    body = collections.defaultdict(list)
    tend = max(uniq) + 4 * 65536 if uniq else 0
    rl = sh(['xcrun', 'otool', '-arch', arch, '-l', dylib], 120)
    cur = None
    ta = 0
    for ln in rl.stdout.splitlines():
        s = ln.strip()
        if s.startswith('sectname '):
            cur = s.split()[1]
        elif s.startswith('addr ') and cur == '__text':
            ta = int(s.split()[1], 16)
        elif s.startswith('size ') and cur == '__text':
            tend = ta + int(s.split()[1], 16)
            cur = None

    def owner(addr):
        if addr >= tend:
            return None
        i = bisect.bisect_right(uniq, addr) - 1
        return uniq[i] if i >= 0 else None

    for ln in r.stdout.splitlines():
        m = re.match(r'^([0-9a-f]{8,16})\s+(\S+)\s*(.*)$', ln)
        if not m:
            continue
        addr = int(m.group(1), 16)
        op = m.group(2)
        rest = m.group(3)
        f = owner(addr)
        if f is None:
            continue
        body[f].append((addr, op, rest))
    return uniq, names, body, owner, stubs

def norm_body(start, ins, names, owner, stubs_now=None):
    stubs_now = stubs_now or {}
    out = []
    adrp_regs = set()
    for addr, op, rest in ins:
        operands, _, comment = rest.partition(';')
        operands = operands.strip()
        comment = comment.strip()
        comment = re.sub(r'0x[0-9a-f]+', 'ADDR', comment)
        if op == 'adrp':
            reg = operands.split(',')[0].strip()
            adrp_regs.add(reg)
            out.append(f'adrp {reg}, PAGE ; {comment}'.rstrip(' ;'))
            continue
        if BR.match(op):
            def tgt(m):
                t = int(m.group(0), 16)
                if t == addr:
                    return 'SELF'
                o = owner(t)
                if o == start:
                    return f'L+{t - start:#x}'
                if o is not None and t == o:
                    return '<' + names[o] + '>'
                if o is not None:
                    return '<' + names[o] + f'+{t - o:#x}>'
                st = stubs_now.get(t)
                return f'<stub {st}>' if st else 'EXT'
            operands = re.sub(r'0x[0-9a-f]{4,}', tgt, operands)
        elif op.startswith('ldr') and re.search(r'^\w+,\s*#?0x[0-9a-f]+$', operands):
            operands = re.sub(r'0x[0-9a-f]+', 'LIT', operands)
        else:
            regs = re.findall(r'\b([xw]\d+)\b', operands)
            if adrp_regs and any(r_.replace('w', 'x') in adrp_regs for r_ in regs[1:2] + regs[:1]) and re.search(r'#0x[0-9a-f]+|#\d+', operands):
                if op in ('add',) or op.startswith(('ldr', 'str', 'ldp', 'stp')):
                    operands = re.sub(r'#(0x[0-9a-f]+|\d+)\]?', lambda m: '#OFF' + (']' if m.group(0).endswith(']') else ''), operands, count=1)
            dst = regs[0].replace('w', 'x') if regs else None
            if dst in adrp_regs and op not in ('add',) and not op.startswith(('ldr', 'str')):
                adrp_regs.discard(dst)
        out.append(f'{op} {operands}' + (f' ; {comment}' if comment else ''))
    return out

NAME_NORM = [
    (re.compile(r'_block_invoke(_\d+)?'), '_block_invoke'),
    (re.compile(r'\.cold\.\d+'), '.cold'),
    (re.compile(r'^_*\d+'), ''),
    (re.compile(r'\.\d+$'), ''),
]

def nname(n):
    for p, s in NAME_NORM:
        n = p.sub(s, n)
    return n

TRAMP = re.compile(r'<_?_?MSBD[A-Za-z]*?_(_?DM\w+|_?MSBD\w+|g\w+)>')

def soft(b):
    """Layout-blind form: local label offsets, data offsets of loads/stores/adds, page offset 0 written as [xN],
    trampoline / forwarder names (_MSBDMSW_DMFoo, MSBDCoreFoo -> DMFoo) and cold-split suffixes."""
    o = []
    for x in b:
        x = re.sub(r'L\+0x[0-9a-f]+', 'L', x)
        x = re.sub(r'<([^>]*?)\+0x[0-9a-f]+>', r'<\1+X>', x)
        x = TRAMP.sub(lambda m: '<' + m.group(1).lstrip('_') + '>', x)
        x = re.sub(r'<_?MSBDCore(\w+)>', lambda m: '<DM' + m.group(1) + '>', x)
        x = re.sub(r'<_?(DM\w+)>', r'<\1>', x)
        if re.match(r'^(ldr|ldur|str|stur|ldrb|strb|ldrh|strh|ldrsw|ldp|stp|add)\b', x) and not re.search(r'\[(sp|x29)\b', x):
            x = re.sub(r'\[(x\d+)\]', r'[\1, #OFF]', x)
            x = re.sub(r'#(0x[0-9a-f]+|\d+)(\]?)( ;.*)?$', r'#IMM\2', x)
        x = re.sub(r' ; .*$', '', x).replace('#OFF', '#IMM')
        o.append(x)
    return o

def strip_cc(b):
    """Cross-unit calling convention: argument moves into x0-x7 / d0-d7 / w0-w7 right before a bl,
    and a module global read through its accessor (bl <..._ref> + load from x0) instead of adrp + load."""
    o = []
    i = 0
    while i < len(b):
        x = b[i]
        if re.match(r'^(mov|fmov|movi) [xwdsq][0-7],', x) or re.match(r'^(mov|fmov) [xwdsq][0-7], [xwdsq]\d+$', x):
            j = i
            while j < len(b) and re.match(r'^(mov|fmov|movi) [xwdsq][0-7],', b[j]):
                j += 1
            if j < len(b) and b[j].startswith('bl '):
                i = j
                continue
        if x.startswith('bl <') and x.rstrip('>').endswith('_ref'):
            o.append('GLOBAL')
            i += 1
            if i < len(b) and re.match(r'^(ldr\w*|str\w*) \w+, \[x0', b[i]):
                i += 1
            continue
        if x.startswith('adrp ') and i + 1 < len(b) and re.match(r'^(ldr\w*|str\w*) \w+, \[x\d+, #IMM\]', b[i + 1]) and not b[i + 1].startswith('ldr x'):
            o.append('GLOBAL')
            i += 2
            continue
        o.append(x)
        i += 1
    return o

CSAVE = re.compile(r'^(stp|ldp|str|ldr) (x(19|2[0-9]|30)|d(8|9|1[0-5])), ((x(19|2[0-9]|30)|d(8|9|1[0-5])), )?\[sp(, #[^\]]*)?\](!|, #\S+)?$')
SDKINL = re.compile(r'^bl <_?_?(CG\w+Make|CGRectGet\w+|CGPointEqualToPoint|CGSizeEqualToSize|CGRectEqualToRect|UIEdgeInsets\w*|NSMakeRange|NSEqualRanges|NSMaxRange|UIOffsetMake|UIEdgeInsetsMake|NSDirectionalEdgeInsetsMake|CGVectorMake|__CGPointApplyAffineTransform|__CGSizeApplyAffineTransform)>$')
ARC = re.compile(r'stub _objc_(retain|release|autorelease|claimAutoreleased|retainAutoreleased|unsafeClaim|storeStrong)')
ARGW = re.compile(r'^(mov|fmov|movi|movz|movk|movn) ([xwdsqv][0-7])(\.\w+)?,')
_GET = {}

def getters():
    if 'g' in _GET:
        return _GET['g']
    g = set()
    for T in (TP_ALL, TN_ALL):
        for k, v in T.items():
            for b in v:
                sb = soft(b)
                if len(sb) <= 10 and any(x.startswith('adrp ') for x in sb) and not any(x.startswith('bl <') and 'stub' not in x for x in sb):
                    g.add(k)
    _GET['g'] = g
    return g

def dearc(b):
    return [x for x in b if not ARC.search(x) and not re.match(r'^mov GR\d+, GR\d+$', x)]

def deglobal(b):
    o = []
    i = 0
    while i < len(b):
        x = b[i]
        if x.startswith('adrp ') and i + 1 < len(b) and re.match(r'^(ldr|add)\w* ', b[i + 1]):
            o.append('GLOBAL')
            i += 2
            continue
        o.append(x)
        i += 1
    return o

def strip_args(b):
    o = []
    i = 0
    while i < len(b):
        x = b[i]
        if ARGW.match(x):
            i += 1
            continue
        m = re.match(r'^adrp (x[0-7]), PAGE$', x)
        if m and i + 1 < len(b) and re.match(r'^(add|ldr) [xd][0-7], ' + m.group(1) + r', #IMM$|^ldr [xd][0-7], \[' + m.group(1) + r', #IMM\]$', b[i + 1]):
            i += 2
            continue
        if re.match(r'^ldr [xd][0-7], \[x\d+, #IMM\]$', x) and o and o[-1].startswith('adrp '):
            o.pop()
            i += 1
            continue
        o.append(x)
        i += 1
    return o

def canon_regs(b):
    mp = {}
    def r(m):
        k = ('g' + m.group(2)) if m.group(1) in 'xw' else ('f' + m.group(2))
        if k not in mp:
            mp[k] = f'R{len(mp)}'
        return ('G' if m.group(1) in 'xw' else 'F') + mp[k]
    return [re.sub(r'\b([xwdsqv])(\d+)\b', r, x) for x in b]

def soft_explain(bp0, bn0, TN, nn, strict_args=False):
    sp, sn = soft(bp0), soft(bn0)
    if sp == sn:
        return 'layout only: local label / data offsets, trampoline names (same instructions)'
    calls = [x for x in bn0 if x.startswith(('bl <', 'b <'))]
    if len(bn0) <= 12 and len(calls) == 1:
        tgt = re.sub(r'^b l?<|^bl <|^b <|>$', '', calls[0]).split('+')[0]
        for body in TN.get(tgt, []):
            st = soft(body)
            if st == sp:
                return f'forwarder: the body moved to {tgt} (same instructions there)'
            if not strict_args and strip_cc(st) == strip_cc(sp):
                return f'forwarder: the body moved to {tgt} (same instructions there but the cross-unit call convention)'
    if strict_args:
        return None
    if strip_cc(sp) == strip_cc(sn):
        return 'cross-unit call convention only (argument moves before calls into another unit, module globals through their accessor)'
    newonly = lambda x: x.startswith('bl <') and x[4:-1] not in TP_NAMES and x[4:-1] in TN
    acc = lambda b: ['GLOBAL' if newonly(x) else x for x in b]
    if canon_regs(strip_args(acc(strip_cc(sp)))) == canon_regs(strip_args(acc(strip_cc(sn)))):
        return 'register allocation and argument setup only (same operations in the same order; a static callee kept or lost a constant / unused parameter)'
    if '_block_invoke' in nn:
        fam = nn.split('_block_invoke')[0]
        fam_p = _ug_to_old(fam)
        fp = sorted(tuple(soft(b)) for k, v in TP_ALL.items() if '_block_invoke' in k and k.split('_block_invoke')[0] in (fam, fam_p) for b in v)
        fn_ = sorted(tuple(soft(b)) for k, v in TN.items() if '_block_invoke' in k and k.split('_block_invoke')[0] == fam for b in v)
        if fp == fn_:
            return 'block renumbered: the enclosing method has the same block bodies, numbered in another order'
        if tuple(sp) in set(fn_):
            return 'block renumbered: its body is another number of the same method in the new build'
    acc2 = lambda b: deglobal(dearc(canon_regs(strip_args(acc(strip_cc(b))))))
    if acc2(sp) == acc2(sn):
        names = sorted({x[4:-1] for x in sn if newonly(x)})
        return 'global read through an accessor function, with ARC traffic for its result: ' + ', '.join(names)[:160]
    g = getters()
    global C2
    def c2(b):
        b = [('GLOBAL' if (x.startswith('bl <') and (x[4:-1] in g or newonly(x))) else x) for x in strip_cc(b) if not SDKINL.match(x)]
        b = [x for x in b if not ARC.search(x) and x != 'mov x29, x29']
        b = [x for x in b if not CSAVE.match(x) and not re.match(r'^(sub|add) sp, sp, #', x)]
        b = strip_args(b)
        b = [re.sub(r'^(bl|b) <(?!stub )[^>]*>', r'\1 <F>', x) for x in b]
        b = deglobal(b)
        b = canon_regs(b)
        b = [re.sub(r'\[(sp|x29|GR\w+), #-?(0x[0-9a-f]+|\d+|IMM|S)\](!)?', r'[\1, #S]', x) for x in b]
        b = [x for x in b if not re.match(r'^mov GR\w+, GR\w+$', x)]
        return b
    C2 = c2
    if c2(sp) == c2(sn):
        return 'register allocation (callee-saved set, stack slots), getters for globals, folded SDK inline helpers only'
    return None

LOGOS_SYM_RE = re.compile(r'^_*logos_(?:meta_)?(?:method|function)\$')
LOGOS_GRP_RE = re.compile(r'^(_*logos_(?:meta_)?(?:method|function)\$)([A-Za-z_]\w*)(\$.*)$')
_WRAPPED_UG = set()

def _ug_to_old(s):
    if _WRAPPED_UG:
        m = LOGOS_GRP_RE.match(s)
        if m and m.group(2) in _WRAPPED_UG:
            return m.group(1) + '_ungrouped' + m.group(3)
    return s

def run_funcs_compare(pub_dylib, pub_dsym_dir, new_dylib, new_dsym_dir, archs, out, allow, only_logos=False):
    tot = collections.Counter()
    logos_tot = collections.Counter()
    unexplained_all = []
    logos_unexplained_all = []
    for arch in archs:
        P = funcs_of(pub_dylib, dsym_dwarf(pub_dsym_dir, arch), arch)
        N = funcs_of(new_dylib, dsym_dwarf(new_dsym_dir, arch), arch)
        def table(X):
            uniq, names, body, owner, stubs = X
            t = collections.defaultdict(list)
            for s in uniq:
                t[names[s]].append(tuple(norm_body(s, body.get(s, []), names, owner, stubs)))
            return t
        TP, TN = table(P), table(N)
        global TP_NAMES, TP_ALL, TN_ALL, _WRAPPED_UG
        TP_NAMES = set(TP)
        TP_ALL = TP
        TN_ALL = TN
        _WRAPPED_UG = {rx.split(':', 1)[1].strip() for rx, _ in allow if rx.startswith('ungrouped-wrap:')}
        if _WRAPPED_UG:
            _WRAPPED_UG -= {m.group(2) for s in TP for m in [LOGOS_GRP_RE.match(s)] if m}
        _GET.clear()
        cnt = collections.Counter()
        lcnt = collections.Counter()
        rows = []
        newn = set(TN) - set(TP)
        gone = set(TP) - set(TN)
        bp = collections.defaultdict(list)
        bn = collections.defaultdict(list)
        for n in gone:
            bp[nname(n)].append(n)
        for n in newn:
            bn[nname(_ug_to_old(n))].append(n)
        pairs = {}
        for k in bp:
            if k in bn and len(bp[k]) == len(bn[k]) == 1:
                pairs[bp[k][0]] = bn[k][0]
            elif k in bn and len(bp[k]) == len(bn[k]):
                for x, y in zip(sorted(bp[k]), sorted(bn[k])):
                    pairs[x] = y
        gone -= set(pairs)
        newn -= set(pairs.values())
        common = [(n, n) for n in TP if n in TN] + list(pairs.items())
        diff_path = os.path.join(out, f'funcs-{arch}-unexplained.diff')
        if os.path.exists(diff_path):
            os.remove(diff_path)
        for po, nn in common:
            is_logos = bool(LOGOS_SYM_RE.match(po) or LOGOS_SYM_RE.match(nn))
            if only_logos and not is_logos:
                continue
            bodies_p, bodies_n = TP[po], TN[nn]
            if sorted(bodies_p) == sorted(bodies_n):
                cnt['identical'] += 1
                if is_logos:
                    lcnt['identical'] += 1
                continue
            if set(bodies_p) == set(bodies_n):
                cnt['explained'] += 1
                if is_logos:
                    lcnt['explained'] += 1
                rows.append((nn, 'explained', f'copies {len(bodies_p)} -> {len(bodies_n)} (a static helper in another unit too)'))
                continue
            bp0, bn0 = bodies_p[0], bodies_n[0]
            why = None
            if any(b in bodies_p for b in bodies_n):
                why = f'one copy identical, {len(bodies_n)} copies now (static helper per unit)'
            elif len(bp0) == len(bn0):
                d = [(x, y) for x, y in zip(bp0, bn0) if x != y]
                ops_same = all(x.split(' ', 1)[0] == y.split(' ', 1)[0] for x, y in d)
                if ops_same and all(x.split(' ', 1)[0] in ('b', 'bl') for x, y in d):
                    why = 'only callee names differ: ' + ', '.join(sorted({re.sub(r'^\S+ ', '', y) for x, y in d}))[:200]
                elif ops_same and all(re.sub(r'<[^>]*>', '<>', x) == re.sub(r'<[^>]*>', '<>', y) for x, y in d):
                    why = 'only branch target names differ: ' + ', '.join(sorted({re.sub(r'^\S+ ', '', y) for x, y in d}))[:200]
                elif ops_same and all(re.sub(r';.*$', '', x) == re.sub(r';.*$', '', y) for x, y in d):
                    why = 'only otool annotations differ (same instructions)'
            if why is None:
                calls_p = [x for x in bp0 if x.startswith('bl ')]
                calls_n = [x for x in bn0 if x.startswith('bl ')]
                np_ = [c for c in calls_n if c not in calls_p]
                pp_ = [c for c in calls_p if c not in calls_n]
                if np_ and all(re.search(r'<_?(MSBD|DM\w*Core|_?MSBDMSW)', c) for c in np_) and len(bn0) <= len(bp0):
                    why = 'calls cross-unit glue where the code was inlined: ' + ', '.join(sorted(set(np_)))[:200]
                elif pp_ and not np_ and len(bn0) >= len(bp0):
                    why = 'inlines what it called before: ' + ', '.join(sorted(set(pp_)))[:200]
            if why is None:
                why = soft_explain(bp0, bn0, TN, nn, strict_args=only_logos)
            for rx, reason in allow:
                if rx.startswith(('ungrouped-wrap:', 'body:')):
                    continue
                if why is None and re.search(rx, nn):
                    why = 'allow: ' + reason
            if why:
                cnt['explained'] += 1
                if is_logos:
                    lcnt['explained'] += 1
                rows.append((nn, 'explained', why))
            else:
                cnt['unexplained'] += 1
                unexplained_all.append(f'{arch} {nn}')
                if is_logos:
                    lcnt['unexplained'] += 1
                    logos_unexplained_all.append(f'{arch} {nn}')
                with open(diff_path, 'a') as f:
                    left = C2(soft(bp0)) if C2 else list(bp0)
                    right = C2(soft(bn0)) if C2 else list(bn0)
                    f.write(f'==== {nn}\n' + '\n'.join(list(difflib.unified_diff(left, right, 'reference', 'new', lineterm='', n=1))[:60]) + '\n')
                rows.append((nn, 'UNEXPLAINED', f'{len(bp0)} -> {len(bn0)} instructions'))
        for n in sorted(newn):
            is_logos = bool(LOGOS_SYM_RE.match(n))
            if only_logos and not is_logos:
                continue
            glue = re.match(r'^_*(MSBD|_?MSBDMSW|__?MSBD)', n) or 'MSBD' in n
            k = 'new-glue' if glue else 'new-other'
            cnt[k] += 1
            if is_logos:
                lcnt[k] += 1
                logos_unexplained_all.append(f'{arch} new:{n}')
            rows.append((n, k, ''))
        for n in sorted(gone):
            is_logos = bool(LOGOS_SYM_RE.match(n))
            if only_logos and not is_logos:
                continue
            cnt['gone'] += 1
            if is_logos:
                lcnt['gone'] += 1
                logos_unexplained_all.append(f'{arch} gone:{n}')
            rows.append((n, 'gone', 'no symbol now (inlined, or folded into its trampoline)'))
        with open(os.path.join(out, f'funcs-{arch}.txt'), 'w') as f:
            f.write(f'{arch}: {dict(cnt)}\n')
            f.write(f'{arch} logos_hooks: {dict(lcnt)}\n')
            for r in sorted(rows, key=lambda r: (r[1], r[0])):
                f.write('\t'.join(r) + '\n')
        print(f'funcs {arch}: identical {cnt["identical"]} / differs-explained {cnt["explained"]} / differs-unexplained {cnt["unexplained"]} '
              f'/ new glue {cnt["new-glue"]} / new other {cnt["new-other"]} / gone {cnt["gone"]}', flush=True)
        tot += cnt
        logos_tot += lcnt
    return tot, unexplained_all, logos_tot, logos_unexplained_all

def check_funcs(a, out, allow):
    tot, unexplained_all, _, _ = run_funcs_compare(
        a.pub_dylib, a.pub_dsym_dir, a.new_dylib, a.new_dsym_dir, a.archs, out, allow, only_logos=False
    )
    ok = tot['unexplained'] == 0
    print(f'funcs: {"PASS" if ok else "FAIL"} unexplained {tot["unexplained"]}'
          + (f' e.g. {unexplained_all[:8]}' if not ok else ''))
    return ok

def parse_allow_file(path):
    allow = []
    if path:
        for ln in open(path, errors='replace'):
            if ln.strip() and not ln.startswith('#'):
                rx, _, why = ln.rstrip('\n').partition('\t')
                allow.append((rx, why))
    return allow

def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--pub-dylib')
    ap.add_argument('--pub-dsym-dir')
    ap.add_argument('--new-dylib')
    ap.add_argument('--new-dsym-dir')
    ap.add_argument('--objdir')
    ap.add_argument('--makefile')
    ap.add_argument('--cc-log', action='append')
    ap.add_argument('--units')
    ap.add_argument('--out', default='verify-x-equiv.out')
    ap.add_argument('--checks', default='statics,undef,init,funcs')
    ap.add_argument('--archs', default='arm64,arm64e')
    ap.add_argument('--allow')
    a = ap.parse_args()
    a.archs = [x for x in a.archs.split(',') if x]
    os.makedirs(a.out, exist_ok=True)
    allow = parse_allow_file(a.allow)
    ok = True
    for c in [x for x in a.checks.split(',') if x]:
        fn = {'statics': check_statics, 'undef': check_undef, 'init': check_init}.get(
            c, lambda a_, o_: check_funcs(a_, o_, allow)
        )
        ok &= fn(a, a.out)
    print('VERIFY-X-EQUIV:', 'PASS' if ok else 'FAIL')
    sys.exit(0 if ok else 1)

if __name__ == '__main__':
    main()
