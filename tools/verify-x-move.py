#!/usr/bin/env python3
"""verify-x-move.py: mechanical equivalence proof for Wave 2 Logos (.x) module extractions (Mac only).

Proves that moving Logos-hooked code out of StatusBar.x into sibling MacStatusBarCore .x/.m units preserves:
  init         Mach-O initializers == reference (count, owner roles, link order: main %ctor first,
               SpotlightFiles second) and 0 +load methods across all slices (arm64, arm64e).
  hooks        Exact bijection of all Logos %hook (instance + metaclass), %new (with exact ObjC type encodings
               and C prototypes), %hookf, and %c() lookups across MacStatusBarCore_FILES in both release
               (DEBUG=0, FINALPACKAGE=1) and debug (DEBUG=1, FINALPACKAGE=0) modes; 0 %group merges, 0 split
               %groups across files, 0 uninitialized %groups.
  hook_bodies  Every _logos_method / _logos_meta_method / _logos_function C body matches token-for-token
               (modulo mechanical cross-TU bridge/accessor renames in --rename-map or built-in Wave 1 map).
  order        1) Only --ctor-host (StatusBar.x; MSBDCoreInit.x in M02) has %ctor or emits _logosLocalCtor_*;
               2) Zero ungrouped hooks in any non-ctor-host .x unit, and explicit %init in --ctor-host (no
                  hidden Logos constructor);
               3) Identical MSHookMessageEx / class_addMethod / MSHookFunction sequence inside every %group;
               4) Identical top-level startup call sequence and transitively expanded %init(<group>) sequence
                  from the single %ctor.
  statics      Per-.o split-brain local data symbol check (reused from verify-x-equiv.py).
  undef        Per-unit -Wundef -Werror=undef and #if macro parity vs core TU (reused from verify-x-equiv.py).
  hook_funcs   Binary disassembly equivalence on all _logos_* hook/function symbols (verify-x-equiv rules).
  funcs        Full-image binary disassembly equivalence across all __TEXT,__text functions (improved rules).

Runs $THEOS/bin/logos.pl -c warnings=error -c generator=MobileSubstrate directly on source trees, so
hooks, hook_bodies, and order require zero build and zero build slot.
Exit 0 when every requested check passes, 1 on any check failure, 2 on bad arguments.
"""
import sys
sys.dont_write_bytecode = True

import argparse, collections, difflib, glob, os, re, shutil, subprocess, tempfile

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

import importlib.util as _ilu
_vxe_spec = _ilu.spec_from_file_location('verify_x_equiv', os.path.join(SCRIPT_DIR, 'verify-x-equiv.py'))
vxe = _ilu.module_from_spec(_vxe_spec)
_vxe_spec.loader.exec_module(vxe)

# Known mechanical renames from Wave 0 + Wave 1 (used when comparing against published 1.8.9.5.1)
BUILTIN_CALL_RENAMES = {
    'DMSpotPublishOff': 'MSBDSpotlightPublishOff',
    'DMALGalleryIconInit': 'MSBDAppLibraryGalleryInit',
    'DMActivityMonitorOpen': 'MSBDActivityMonitorOpen',
    'DMSpotInit': 'MSBDSpotlightBridgeInit',
    'DMCtorSkip': 'MSBDCtorSkip',
    'DMALIsOurs': 'MSBDAppLibraryIsOurs',
    'DMAMCmdTabPicked': 'MSBDActMonCmdTabPicked',
    'DMSpotReadPrefs': 'MSBDSpotlightReadPrefs',
    'DMCrashNoteAppExit': 'MSBDCrashReporterNoteAppExit',
    'DMCrashRecordUserQuitImpl': 'MSBDCrashReporterRecordUserQuit',
    'DMCrashReporterLoadPrefs': 'MSBDCrashReporterLoadPrefs',
}

BUILTIN_EXPR_RENAMES = [
    (['gDotsTraceUntil'], ['MSBDDebugDotsTraceUntil', '(', ')']),
    (['gIdleQuietUntil'], ['MSBDDebugIdleQuietUntil', '(', ')']),
    (['gDMInCtor'], ['MSBDIsInCtor', '(', ')']),
    (['gDMInCtor'], ['(', 'MSBDIsInCtor', '(', ')', ')']),
]

def find_logos_pl(explicit=None):
    if explicit and os.path.exists(explicit):
        return explicit
    theos = os.environ.get('THEOS') or os.path.expanduser('~/theos')
    cand = os.path.join(theos, 'bin', 'logos.pl')
    if os.path.exists(cand):
        return cand
    sys.exit('error: cannot find logos.pl (set THEOS or pass --logos-bin)')

def materialize_tree(spec, git_repo, tmp_roots):
    if os.path.isdir(spec):
        return os.path.abspath(spec)
    repo = git_repo
    if not repo or not os.path.isdir(repo):
        sys.exit(f'error: {spec!r} is not a directory and no valid --git-repo was provided')
    rev = spec[4:] if spec.startswith('git:') else spec
    chk = subprocess.run(['git', '-C', repo, 'rev-parse', '--verify', f'{rev}^{{commit}}'],
                         capture_output=True, text=True)
    if chk.returncode != 0:
        sys.exit(f'error: cannot resolve git revision {rev!r} in {repo}: {chk.stderr.strip()}')
    td = tempfile.mkdtemp(prefix='vxm-tree-')
    tmp_roots.append(td)
    p1 = subprocess.Popen(['git', '-C', repo, 'archive', rev, 'statusbar', 'common'], stdout=subprocess.PIPE)
    p2 = subprocess.Popen(['tar', '-x', '-C', td], stdin=p1.stdout, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    p1.stdout.close()
    _, err = p2.communicate()
    if p1.wait() != 0 or p2.returncode != 0:
        sys.exit(f'error: git archive {rev} failed: {err.decode(errors="replace")}')
    return td

def strip_comments_keep_lines(s):
    out = []
    i = 0
    n = len(s)
    in_str = None
    while i < n:
        ch = s[i]
        if in_str:
            out.append(ch)
            if ch == '\\' and i + 1 < n:
                out.append(s[i + 1])
                i += 2
                continue
            if ch == in_str:
                in_str = None
            i += 1
        else:
            if ch in ('"', "'"):
                in_str = ch
                out.append(ch)
                i += 1
            elif ch == '/' and i + 1 < n and s[i + 1] == '/':
                nl = s.find('\n', i)
                if nl < 0:
                    break
                i = nl
            elif ch == '/' and i + 1 < n and s[i + 1] == '*':
                endc = s.find('*/', i + 2)
                if endc < 0:
                    break
                out.append(' ' + '\n' * s[i:endc + 2].count('\n'))
                i = endc + 2
            else:
                out.append(ch)
                i += 1
    return ''.join(out)

def eval_debug_cond_expr(expr, debug_val):
    e = re.sub(r'\s+', ' ', expr).strip()
    if e in ('0', 'false'):
        return False
    if e in ('1', 'true'):
        return True
    if e in ('DEBUG', 'defined(DEBUG)', 'defined (DEBUG)', 'DEBUG != 0', 'DEBUG == 1'):
        return debug_val == 1
    if e in ('!DEBUG', '!defined(DEBUG)', '!defined (DEBUG)', 'DEBUG == 0'):
        return debug_val == 0
    if e.startswith('DEBUG &&') or e.endswith('&& DEBUG'):
        return False if debug_val == 0 else True
    if e.startswith('!DEBUG &&') or e.endswith('&& !DEBUG'):
        return False if debug_val == 1 else True
    return True

def filter_ifdef_mode(text, debug_val):
    """Evaluate #if / #ifdef / #ifndef / #elif / #else / #endif for DEBUG=0 vs DEBUG=1."""
    lines = text.splitlines()
    # stack entries: (parent_active, branch_taken, current_active)
    stack = [(True, True, True)]
    out = []
    i = 0
    while i < len(lines):
        ln = lines[i]
        # Join line continuations on preprocessor directives
        s = ln.lstrip()
        if s.startswith('#'):
            full = ln
            while full.rstrip().endswith('\\') and i + 1 < len(lines):
                i += 1
                full = full.rstrip()[:-1] + ' ' + lines[i].strip()
            s_clean = strip_comments_keep_lines(full).strip()
            m = re.match(r'^#\s*(if|ifdef|ifndef|elif|else|endif)\b(.*)$', s_clean)
            if m:
                kw, arg = m.group(1), m.group(2).strip()
                parent_act = stack[-1][2]
                if kw == 'ifdef':
                    cond = (debug_val == 1) if arg == 'DEBUG' else (False if arg == 'FINALPACKAGE' and debug_val == 1 else True)
                    act = parent_act and cond
                    stack.append((parent_act, cond, act))
                elif kw == 'ifndef':
                    cond = (debug_val == 0) if arg == 'DEBUG' else True
                    act = parent_act and cond
                    stack.append((parent_act, cond, act))
                elif kw == 'if':
                    cond = eval_debug_cond_expr(arg, debug_val)
                    act = parent_act and cond
                    stack.append((parent_act, cond, act))
                elif kw == 'elif':
                    if len(stack) > 1:
                        p_act, taken, _ = stack.pop()
                        if taken:
                            stack.append((p_act, True, False))
                        else:
                            cond = eval_debug_cond_expr(arg, debug_val)
                            stack.append((p_act, cond, p_act and cond))
                elif kw == 'else':
                    if len(stack) > 1:
                        p_act, taken, _ = stack.pop()
                        stack.append((p_act, True, p_act and (not taken)))
                elif kw == 'endif':
                    if len(stack) > 1:
                        stack.pop()
                i += 1
                continue
        if stack[-1][2]:
            out.append(ln)
        i += 1
    return '\n'.join(out)

def extract_brace_body(txt, brace_idx):
    depth = 0
    in_str = None
    n = len(txt)
    j = brace_idx
    while j < n:
        ch = txt[j]
        if in_str:
            if ch == '\\':
                j += 2
                continue
            if ch == in_str:
                in_str = None
        else:
            if ch in ('"', "'"):
                in_str = ch
            elif ch == '{':
                depth += 1
            elif ch == '}':
                depth -= 1
                if depth == 0:
                    return txt[brace_idx + 1:j], j + 1
        j += 1
    return txt[brace_idx + 1:], n

def parse_type_encoding_block(snippet):
    """Extract canonical type encoding from Logos's class_addMethod wrapper block."""
    m_lit = re.search(r'_typeEncoding\s*=\s*"([^"]*)"', snippet)
    if m_lit:
        return m_lit.group(1)
    # Reconstruct char-by-char and @encode(...) pieces in order
    pieces = []
    pos = 0
    tok_re = re.compile(
        r"_typeEncoding\[i\]\s*=\s*'(?:\\.|[^'])*'"
        r"|memcpy\(_typeEncoding\s*\+\s*i,\s*(@encode\([^)]+\))"
    )
    for m in tok_re.finditer(snippet):
        s = m.group(0)
        if s.startswith('_typeEncoding'):
            ch_m = re.search(r"'(.*)'$", s)
            ch = ch_m.group(1) if ch_m else ''
            if ch in ('\\0', '\\x00'):
                break
            pieces.append(ch)
        else:
            pieces.append('{' + re.sub(r'\s+', '', m.group(1)) + '}')
        pos = m.end()
    if pieces:
        return ''.join(pieces)
    # Direct 4th argument to class_addMethod if not _typeEncoding
    m_arg = re.search(r'class_addMethod\([^,]+,[^,]+,[^,]+,\s*([^)]+)\)', snippet)
    return re.sub(r'\s+', '', m_arg.group(1)) if m_arg else '?'

def norm_c_sig(ret_str, params_str):
    def clean(x):
        x = re.sub(r'\b(_LOGOS_SELF_TYPE_NORMAL|_LOGOS_SELF_TYPE_INIT|_LOGOS_SELF_CONST|_LOGOS_RETURN_RETAINED|__unused)\b', ' ', x)
        x = re.sub(r'\s+', ' ', x).strip()
        return x
    ret = clean(ret_str)
    # Split top-level comma-separated parameters and drop parameter names where straightforward
    parts = []
    cur = []
    depth = 0
    for ch in params_str:
        if ch in '([':
            depth += 1
            cur.append(ch)
        elif ch in ')]':
            depth -= 1
            cur.append(ch)
        elif ch == ',' and depth == 0:
            parts.append(clean(''.join(cur)))
            cur = []
        else:
            cur.append(ch)
    if cur:
        parts.append(clean(''.join(cur)))
    canon_params = []
    for idx, p in enumerate(parts):
        if idx == 0 and ('self' in p or p.endswith('*') or p.startswith('Class')):
            # Normalize self parameter (instance Foo* vs Class)
            canon_params.append('Class' if p.startswith('Class') else 'SELF_OBJ')
        elif idx == 1 and p.startswith('SEL'):
            canon_params.append('SEL')
        else:
            # Strip trailing identifier name if not a function/block pointer
            if '^' not in p and '(' not in p:
                p = re.sub(r'^(.+?[\*\s])\b[A-Za-z_]\w*$', r'\1', p).strip()
                p = re.sub(r'\s*\*\s*', '*', p)
            canon_params.append(p)
    ret = re.sub(r'\s*\*\s*', '*', ret)
    return ret, tuple(canon_params)

def tokenize_c(s):
    s = re.sub(r'^\s*#line\b[^\n]*', '', s, flags=re.M)
    s = strip_comments_keep_lines(s)
    tok_re = re.compile(
        r'@"(\\.|[^"\\])*"|"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'|0x[0-9a-fA-F]+[uUlL]*|\d+\.\d+[fFlL]?|\d+[uUlL]*|[A-Za-z_$][\w$]*|==|!=|<=|>=|&&|\|\||->|\+\+|--|<<|>>|[+\-*/%&|^~!=<>?:.,;()\[\]{}@]'
    )
    return [m.group(0) for m in tok_re.finditer(s)]

class LogosUnitData:
    def __init__(self, unit_name):
        self.unit = unit_name
        self.has_raw_ctor = False
        self.logos_ctors = []           # [_logosLocalCtor_xxx, ...]
        self.rows = []                  # list of dicts: kind, group, cls, sel, imp, type_enc, sig, cls_expr, unit
        self.group_sequences = collections.OrderedDict()  # group -> list of (kind, cls, sel)
        self.bodies = {}                # imp_name -> list of tokens
        self.sigs = {}                  # imp_name -> (ret, params_tuple)
        self.defined_imps = set()       # all _logos_(meta_)?method$* / _logos_function$* defined
        self.c_lookups = set()          # %c(...) class names
        self.raw_ungrouped_hooks = []   # source-level ungrouped %hook/%hookf names

def parse_logos_unit(tree_dir, unit_rel, logos_bin, debug_val, cache_dir):
    src_path = os.path.join(tree_dir, 'statusbar', unit_rel)
    raw_src = open(src_path, errors='replace').read()
    clean_src = filter_ifdef_mode(strip_comments_keep_lines(raw_src), debug_val)

    data = LogosUnitData(unit_rel)
    data.has_raw_ctor = bool(re.search(r'(?:^|\s)%ctor\b', clean_src))

    # Source-level check for ungrouped %hook / %hookf
    cur_grp = '_ungrouped'
    hook_stack = []
    for ln in clean_src.splitlines():
        s = ln.strip()
        mg = re.match(r'^%group\s+(\w+)', s)
        if mg:
            cur_grp = mg.group(1)
            continue
        mh = re.match(r'^%hook\s+(\w+)', s)
        if mh:
            hook_stack.append(mh.group(1))
            if cur_grp == '_ungrouped':
                data.raw_ungrouped_hooks.append(('hook', mh.group(1)))
            continue
        mhf = re.match(r'^%hookf\s*\(([^)]+)\)', s)
        if mhf and cur_grp == '_ungrouped':
            data.raw_ungrouped_hooks.append(('hookf', mhf.group(1).strip()))
            continue
        if re.match(r'^%end\b', s):
            if hook_stack:
                hook_stack.pop()
            else:
                cur_grp = '_ungrouped'

    # Run logos.pl once per (tree, unit) and cache raw .x.m output
    xm_cache = os.path.join(cache_dir, unit_rel.replace('/', '_') + '.m')
    if not os.path.exists(xm_cache):
        r = subprocess.run(['perl', logos_bin, '-c', 'warnings=error', '-c', 'generator=MobileSubstrate', src_path],
                           capture_output=True, text=True, errors='replace')
        if r.returncode != 0:
            raise RuntimeError(f'logos.pl failed on {src_path}: {r.stderr.strip()}')
        open(xm_cache, 'w').write(r.stdout)
    xm_raw = open(xm_cache, errors='replace').read()
    xm = filter_ifdef_mode(strip_comments_keep_lines(xm_raw), debug_val)

    data.logos_ctors = re.findall(r'static\s+__attribute__\(\(constructor\)\)\s+void\s+(_logosLocalCtor_\w+)\s*\(', xm)
    data.c_lookups = set(re.findall(r'_logos_static_class_lookup\$(\w+)', xm))

    # Extract all _logos_(meta_)?method$* and _logos_function$* definitions + C signatures + bodies
    def_re = re.compile(
        r'static\s+([^\n;{()]+?)\s+(_logos_(?:meta_)?method\$[\w$]+|_logos_function\$[\w$]+)\s*\(([^;{]*)\)\s*(?:_LOGOS_RETURN_RETAINED\s*)?\{'
    )
    for m in def_re.finditer(xm):
        ret_str, imp_name, params_str = m.group(1), m.group(2), m.group(3)
        data.defined_imps.add(imp_name)
        data.sigs[imp_name] = norm_c_sig(ret_str, params_str)
        body_txt, _ = extract_brace_body(xm, m.end() - 1)
        toks = tokenize_c(body_txt)
        # Canonicalize _logos_(meta_)?orig$<grp>$<cls>$<sel> and _logos_orig$<grp>$<sym> -> %orig_fn
        norm_toks = [
            '%orig_fn' if re.match(r'^_logos_(?:meta_)?orig\$[\w$]+$', t) else t
            for t in toks
        ]
        data.bodies[imp_name] = norm_toks

    # Map Class _logos_class$<grp>$<cls> = <expr>; and void * _logos_symbol$<grp>$<sym> = (void *)<expr>;
    cls_exprs = {}
    for m in re.finditer(r'Class\s+_logos_class\$(\w+)\$(\w+)\s*=\s*([^;]+);', xm):
        cls_exprs[(m.group(1), m.group(2))] = re.sub(r'\s+', '', m.group(3))
    sym_exprs = {}
    for m in re.finditer(r'void\s*\*\s*_logos_symbol\$(\w+)\$(\w+)\s*=\s*([^;]+);', xm):
        sym_exprs[(m.group(1), m.group(2))] = re.sub(r'\s+', '', m.group(3))

    # Extract ordered hook / %new / %hookf installation calls in source emission order
    install_re = re.compile(
        r'(?P<new_blk>\{\s*(?:char\s+_typeEncoding\[[^\]]+\];|const\s+char\s*\*\s*_typeEncoding\s*=)[^}]*?class_addMethod\(\s*_logos_(?P<nmeta>meta)?class\$(?P<ngrp>\w+)\$(?P<ncls>\w+)\s*,\s*(?:@selector\((?P<nsel1>[^)]+)\)|sel_registerName\("(?P<nsel2>[^"]+)"\))\s*,\s*\(IMP\)&(?P<nimp>_logos_(?:meta_)?method\$[\w$]+)\s*,\s*[^)]+\)\s*;\s*\})'
        r'|(?P<hook_call>MSHookMessageEx\(\s*_logos_(?P<hmeta>meta)?class\$(?P<hgrp>\w+)\$(?P<hcls>\w+)\s*,\s*(?:@selector\((?P<hsel1>[^)]+)\)|sel_registerName\("(?P<hsel2>[^"]+)"\))\s*,\s*\(IMP\)&(?P<himp>_logos_(?:meta_)?method\$[\w$]+)\s*,\s*\(IMP\s*\*\)&_logos_(?:meta_)?orig\$[\w$]+\s*\)\s*;)'
        r'|(?P<hookf_call>MSHookFunction\(\s*\(void\s*\*\)_logos_symbol\$(?P<fgrp>\w+)\$(?P<fsym>\w+)\s*,\s*\(void\s*\*\)&(?P<fimp>_logos_function\$[\w$]+)\s*,\s*\(void\s*\*\*\)&_logos_orig\$[\w$]+\s*\)\s*;)',
        re.S,
    )
    seen_row_keys = set()
    group_lists = collections.defaultdict(list)
    for m in install_re.finditer(xm):
        if m.group('new_blk'):
            kind = 'meta_new' if m.group('nmeta') else 'new'
            grp = m.group('ngrp')
            cls = m.group('ncls')
            sel = re.sub(r'\s+', '', m.group('nsel1') or m.group('nsel2'))
            imp = m.group('nimp')
            tenc = parse_type_encoding_block(m.group('new_blk'))
            cexp = cls_exprs.get((grp, cls), '')
        elif m.group('hook_call'):
            kind = 'meta_hook' if m.group('hmeta') else 'hook'
            grp = m.group('hgrp')
            cls = m.group('hcls')
            sel = re.sub(r'\s+', '', m.group('hsel1') or m.group('hsel2'))
            imp = m.group('himp')
            tenc = ''
            cexp = cls_exprs.get((grp, cls), '')
        else:
            kind = 'hookf'
            grp = m.group('fgrp')
            cls = ''
            sel = m.group('fsym')
            imp = m.group('fimp')
            tenc = ''
            cexp = sym_exprs.get((grp, sel), '')

        rkey = (kind, grp, cls, sel, imp)
        # Note: if a %group were %init'd twice in the same unit, group_lists records one group definition
        if rkey not in seen_row_keys:
            seen_row_keys.add(rkey)
            data.rows.append({
                'kind': kind,
                'group': grp,
                'cls': cls,
                'sel': sel,
                'imp': imp,
                'type_enc': tenc,
                'sig': data.sigs.get(imp),
                'cls_expr': cexp,
                'unit': unit_rel,
            })
            group_lists[grp].append((kind, cls, sel))

    for g, seq in group_lists.items():
        data.group_sequences[g] = seq
    return data

def parse_tree_logos(tree_dir, logos_bin, mode, cache_dir):
    debug_val = 1 if mode == 'debug' else 0
    mk_path = os.path.join(tree_dir, 'statusbar', 'Makefile')
    units = vxe.makefile_units(mk_path, include_debug=(debug_val == 1))
    x_units = [u for u in units if u.endswith(('.x', '.xm'))]
    parsed = collections.OrderedDict()
    for u in x_units:
        parsed[u] = parse_logos_unit(tree_dir, u, logos_bin, debug_val, cache_dir)
    return units, parsed

# ---------------------------------------------------------------- Check 2: hooks
def check_hooks_mode(before_units, after_units, mode, allow):
    issues = []
    moved = []

    # 1. Every defined _logos_* symbol in every unit must be installed by a %init expansion
    for side, umap in (('before', before_units), ('after', after_units)):
        for u, d in umap.items():
            installed_imps = {r['imp'] for r in d.rows}
            orphan = sorted(d.defined_imps - installed_imps)
            if orphan and side == 'after':
                issues.append(f'{mode}: uninitialized Logos hook/function in after/{u} (missing %init): {orphan[:6]}')

    # 2. Check duplicate rows and split %groups within before / after
    def build_index(umap, side):
        idx = {}
        grp_owner = {}
        c_all = set()
        for u, d in umap.items():
            c_all |= d.c_lookups
            for r in d.rows:
                k = (r['kind'], r['group'], r['cls'], r['sel'])
                if k in idx:
                    issues.append(f'{mode}: duplicate row in {side}: {k} in {idx[k]["unit"]} and {u}')
                idx[k] = r
                if r['group'] != '_ungrouped':
                    prev_u = grp_owner.get(r['group'])
                    if prev_u and prev_u != u:
                        issues.append(f'{mode}: %group {r["group"]} split across files in {side}: {prev_u} and {u}')
                    grp_owner[r['group']] = u
        return idx, c_all

    b_idx, b_clook = build_index(before_units, 'before')
    a_idx, a_clook = build_index(after_units, 'after')

    # Allow explicit ungrouped-wrap:<NewGroup> rules in --allow (only from _ungrouped -> fresh group)
    allowed_ungrouped_wraps = set()
    for rx, _why in allow:
        if rx.startswith('ungrouped-wrap:'):
            allowed_ungrouped_wraps.add(rx.split(':', 1)[1].strip())

    b_keys = set(b_idx)
    a_keys = set(a_idx)
    dropped = sorted(b_keys - a_keys)
    added = sorted(a_keys - b_keys)

    # Pair authorized _ungrouped -> <NewGroup> wraps if any
    if dropped and added and allowed_ungrouped_wraps:
        b_groups = {r['group'] for r in b_idx.values()}
        still_dropped = []
        matched_added = set()
        for dk in dropped:
            kind, grp, cls, sel = dk
            if grp == '_ungrouped':
                cands = [ak for ak in added if ak not in matched_added and ak[0] == kind and ak[2] == cls and ak[3] == sel
                         and ak[1] in allowed_ungrouped_wraps and ak[1] not in b_groups]
                if len(cands) == 1:
                    ak = cands[0]
                    matched_added.add(ak)
                    b_idx[ak] = b_idx.pop(dk)
                    continue
            still_dropped.append(dk)
        dropped = still_dropped
        added = [ak for ak in added if ak not in matched_added]

    if dropped:
        issues.append(f'{mode}: dropped {len(dropped)} hook/new/hookf row(s): {dropped[:6]}')
    if added:
        issues.append(f'{mode}: added/renamed-group {len(added)} hook/new/hookf row(s): {added[:6]}')

    # 3. Attribute parity on every matched row (%new type encoding, C prototype, class/symbol lookup expr)
    for k in sorted(set(b_idx) & set(a_idx)):
        rb, ra = b_idx[k], a_idx[k]
        if rb['unit'] != ra['unit']:
            moved.append((k[1], k[0], k[2], k[3], rb['unit'], ra['unit']))
        if rb['kind'] in ('new', 'meta_new'):
            if rb['type_enc'] != ra['type_enc']:
                issues.append(f'{mode}: %new type encoding changed on {k}: {rb["type_enc"]!r} -> {ra["type_enc"]!r}')
        if rb['sig'] != ra['sig']:
            issues.append(f'{mode}: C prototype changed on {k}: {rb["sig"]} -> {ra["sig"]}')
        if rb['cls_expr'] != ra['cls_expr']:
            issues.append(f'{mode}: class/symbol lookup changed on {k}: {rb["cls_expr"]!r} -> {ra["cls_expr"]!r}')

    if b_clook != a_clook:
        issues.append(f'{mode}: %c() class lookup set changed: before={sorted(b_clook)} after={sorted(a_clook)}')

    counts = collections.Counter(r['kind'] for r in a_idx.values())
    return issues, moved, counts, b_idx, a_idx

# ---------------------------------------------------------------- Check 3: hook_bodies
def load_rename_maps(rename_map_path):
    tok_map = dict(BUILTIN_CALL_RENAMES)
    seq_map = list(BUILTIN_EXPR_RENAMES)
    if rename_map_path and os.path.exists(rename_map_path):
        for ln in open(rename_map_path, errors='replace'):
            s = ln.strip()
            if not s or s.startswith('#'):
                continue
            lhs, _, rhs = s.partition('\t')
            lt = tokenize_c(lhs)
            rt = tokenize_c(rhs)
            if len(lt) == 1 and len(rt) == 1:
                tok_map[lt[0]] = rt[0]
            elif lt and rt:
                seq_map.append((lt, rt))
    return tok_map, seq_map

def apply_token_renames(toks, tok_map, seq_map):
    out = []
    i = 0
    n = len(toks)
    while i < n:
        matched = False
        for lt, rt in seq_map:
            L = len(lt)
            if i + L <= n and toks[i:i + L] == lt:
                out.extend(rt)
                i += L
                matched = True
                break
        if matched:
            continue
        t = toks[i]
        out.append(tok_map.get(t, t))
        i += 1
    return out

def is_mechanical_bridge_diff(tb, ta):
    """Check if every differing token span between tb and ta is a mechanical DM<Name> -> MSBD*<Name>
    bridge call or g<Name> -> MSBD*<Name>() accessor call."""
    sm = difflib.SequenceMatcher(a=tb, b=ta, autojunk=False)
    reasons = []
    for op, i1, i2, j1, j2 in sm.get_opcodes():
        if op == 'equal':
            continue
        seg_b = tb[i1:i2]
        seg_a = ta[j1:j2]
        # 1) Direct identifier rename DMFoo -> MSBD*Foo or MSBD_DBG_DMFoo
        if len(seg_b) == 1 and len(seg_a) == 1:
            b0, a0 = seg_b[0], seg_a[0]
            if (b0.startswith('DM') or b0.startswith('MSB')) and a0.startswith('MSBD'):
                reasons.append(f'{b0}->{a0}')
                continue
        # 2) Global variable gFoo -> accessor MSBD*Foo() or (*MSBD*FooPtr())
        if len(seg_b) == 1 and seg_b[0].startswith('g') and len(seg_a) == 3 and seg_a[0].startswith('MSBD') and seg_a[1:] == ['(', ')']:
            reasons.append(f'{seg_b[0]}->{seg_a[0]}()')
            continue
        if len(seg_b) == 1 and seg_b[0].startswith('g') and len(seg_a) == 6 and seg_a[0:2] == ['(', '*'] and seg_a[2].startswith('MSBD') and seg_a[3:] == ['(', ')', ')']:
            reasons.append(f'{seg_b[0]}->(*{seg_a[2]}())')
            continue
        return False, []
    return bool(reasons), reasons

def check_hook_bodies_mode(before_units, after_units, b_idx, a_idx, mode, tok_map, seq_map, allow):
    b_bodies = {}
    for d in before_units.values():
        b_bodies.update(d.bodies)
    a_bodies = {}
    for d in after_units.values():
        a_bodies.update(d.bodies)

    identical = 0
    renamed = 0
    allowed_cnt = 0
    unexplained = []
    details = []

    for k in sorted(set(b_idx) & set(a_idx)):
        rb, ra = b_idx[k], a_idx[k]
        tb = b_bodies.get(rb['imp'])
        ta = a_bodies.get(ra['imp'])
        if tb is None or ta is None:
            unexplained.append(f'{mode} {ra["imp"]} (missing body)')
            continue
        if tb == ta:
            identical += 1
            continue
        tb_mapped = apply_token_renames(tb, tok_map, seq_map)
        ta_mapped = apply_token_renames(ta, tok_map, seq_map)
        if tb_mapped == ta_mapped:
            renamed += 1
            details.append(f'{mode}\t{ra["imp"]}\trenamed-map')
            continue
        mech_ok, mech_why = is_mechanical_bridge_diff(tb_mapped, ta_mapped)
        if mech_ok:
            renamed += 1
            details.append(f'{mode}\t{ra["imp"]}\tmechanical-bridge: {", ".join(mech_why)}')
            continue
        hit_allow = None
        for rx, why in allow:
            if rx.startswith('body:') and re.search(rx[5:], ra['imp']):
                hit_allow = why
                break
        if hit_allow:
            allowed_cnt += 1
            details.append(f'{mode}\t{ra["imp"]}\tallow: {hit_allow}')
            continue
        unexplained.append(f'{mode} {ra["imp"]}')
        diff_preview = list(difflib.unified_diff(tb, ta, 'before', 'after', lineterm='', n=2))[:30]
        details.append(f'{mode}\t{ra["imp"]}\tUNEXPLAINED\n' + '\n'.join('  ' + l for l in diff_preview))

    return identical, renamed, allowed_cnt, unexplained, details

# ---------------------------------------------------------------- Check 4: order
INIT_HELPER_NAME_RE = re.compile(r'(Init|Install|TryHook|Hook|Start|ApplyPref|LoadPrefs)')
CTOR_STEP_CALL_RE = re.compile(r'(Init|Install|TryHook|Hook|Start|ApplyPref|LoadPrefs|Publish|Watch|DropConnected|GiveBackPrefs|HoldPrefs|SwallowPrefs|Tick|EnsureLogo)')

def parse_calls_and_inits_in_body(body):
    items = []
    i = 0
    n = len(body)
    in_str = None
    while i < n:
        ch = body[i]
        if in_str:
            if ch == '\\':
                i += 2
                continue
            if ch == in_str:
                in_str = None
            i += 1
            continue
        if ch in ('"', "'"):
            in_str = ch
            i += 1
            continue
        if body.startswith('%init', i) and (i == 0 or not (body[i - 1].isalnum() or body[i - 1] == '_')):
            j = i + 5
            while j < n and body[j].isspace():
                j += 1
            if j < n and body[j] == '(':
                pdepth = 0
                k = j
                ps = None
                while k < n:
                    c2 = body[k]
                    if ps:
                        if c2 == '\\':
                            k += 2
                            continue
                        if c2 == ps:
                            ps = None
                    else:
                        if c2 in ('"', "'"):
                            ps = c2
                        elif c2 == '(':
                            pdepth += 1
                        elif c2 == ')':
                            pdepth -= 1
                            if pdepth == 0:
                                break
                    k += 1
                inner = body[j + 1:k].strip()
                first = inner.split(',')[0].strip()
                grp = '_ungrouped' if ('=' in first or not first) else first
                items.append(('%init', grp, re.sub(r'\s+', '', inner)))
                i = k + 1
                continue
            else:
                items.append(('%init', '_ungrouped', ''))
                i = j
                continue
        m = re.match(r'([A-Za-z_]\w*)\s*\(', body[i:])
        if m:
            fn = m.group(1)
            if fn not in ('if', 'for', 'while', 'switch', 'return', 'sizeof', 'typeof', '__typeof__', '__attribute__'):
                items.append(('call', fn, ''))
            i += m.end() - 1
            continue
        i += 1
    return items

def strip_attributes(s):
    out = s
    while True:
        m = re.search(r'__attribute__\s*\(\(', out)
        if not m:
            break
        j = m.end()
        depth = 2
        while j < len(out) and depth > 0:
            if out[j] == '(':
                depth += 1
            elif out[j] == ')':
                depth -= 1
            j += 1
        out = out[:m.start()] + ' ' + out[j:]
    return out

def collect_tree_c_funcs(tree_dir, mode):
    """Return (by_unit, global_defs) where by_unit[unit_basename][fn] = body and global_defs[fn] = (unit_basename, body)
    preferring non-forwarder / non-static definitions for cross-unit calls."""
    debug_val = 1 if mode == 'debug' else 0
    mk_path = os.path.join(tree_dir, 'statusbar', 'Makefile')
    units = set(vxe.makefile_units(mk_path, include_debug=(debug_val == 1)))
    paths = []
    for pat in ('statusbar/*.h', 'statusbar/*.m', 'statusbar/*.x', 'statusbar/*.xm'):
        for p in sorted(glob.glob(os.path.join(tree_dir, pat))):
            bn = os.path.basename(p)
            if bn.endswith(('.x', '.xm', '.m')) and bn not in units:
                continue
            paths.append(p)
    by_unit = collections.defaultdict(dict)
    global_defs = {}
    fn_re = re.compile(r'(?:^|\n)[ \t]*([A-Za-z_][\w\s\*]*?[ \t\*])?([A-Za-z_]\w*)\s*\([^;{}]*\)\s*\{')
    for p in paths:
        bn = os.path.basename(p)
        raw = open(p, errors='replace').read()
        clean = strip_attributes(filter_ifdef_mode(strip_comments_keep_lines(raw), debug_val))
        for m in fn_re.finditer(clean):
            prefix = (m.group(1) or '').strip()
            fn = m.group(2)
            if fn in ('if', 'for', 'while', 'switch'):
                continue
            body, _ = extract_brace_body(clean, m.end() - 1)
            by_unit[bn][fn] = body
            is_static_inline = ('static' in prefix and 'inline' in prefix)
            if fn not in global_defs or not is_static_inline:
                global_defs[fn] = (bn, body)
    # Also resolve #define Foo Bar aliases in active mode
    macros = {}
    for p in paths:
        bn = os.path.basename(p)
        raw = open(p, errors='replace').read()
        clean = filter_ifdef_mode(strip_comments_keep_lines(raw), debug_val)
        for m in re.finditer(r'^\s*#\s*define\s+([A-Za-z_]\w*)(?:\([^)]*\))?\s+([A-Za-z_]\w*)(?:\([^)]*\))?\s*$', clean, re.M):
            macros[(bn, m.group(1))] = m.group(2)
            macros.setdefault(('*', m.group(1)), m.group(2))
    return by_unit, global_defs, macros

def resolve_fn(name, cur_unit, funcs_pack, seen=()):
    by_unit, global_defs, macros = funcs_pack
    if cur_unit in by_unit and name in by_unit[cur_unit]:
        return cur_unit, name, by_unit[cur_unit][name]
    alias = macros.get((cur_unit, name)) or macros.get(('*', name))
    if alias and alias != name:
        if cur_unit in by_unit and alias in by_unit[cur_unit] and (cur_unit, alias) not in seen:
            return cur_unit, alias, by_unit[cur_unit][alias]
        if alias in global_defs and (global_defs[alias][0], alias) not in seen:
            u2, b2 = global_defs[alias]
            return u2, alias, b2
    if name in global_defs:
        u2, b2 = global_defs[name]
        return u2, name, b2
    return None, name, None

def extract_ctor_body(tree_dir, ctor_unit, mode):
    debug_val = 1 if mode == 'debug' else 0
    p = os.path.join(tree_dir, 'statusbar', ctor_unit)
    if not os.path.exists(p):
        return None
    clean = filter_ifdef_mode(strip_comments_keep_lines(open(p, errors='replace').read()), debug_val)
    m = re.search(r'(?:^|\s)%ctor\s*\{', clean)
    if not m:
        return None
    body, _ = extract_brace_body(clean, m.end() - 1)
    return body

def expand_init_sequence(items, cur_unit, funcs_pack, seen=()):
    res = []
    for kind, name, _extra in items:
        if kind == '%init':
            res.append(name)
        elif kind == 'call' and INIT_HELPER_NAME_RE.search(name):
            u2, fn2, body2 = resolve_fn(name, cur_unit, funcs_pack, seen)
            if body2 is not None and (u2, fn2) not in seen:
                sub = parse_calls_and_inits_in_body(body2)
                res.extend(expand_init_sequence(sub, u2, funcs_pack, seen + ((u2, fn2),)))
    return res

def normalize_ctor_top_steps(items, ctor_unit, funcs_pack, tok_map):
    """Produce canonical top-level %ctor step sequence, expanding pure cross-TU init wrappers
    (functions whose only startup actions are %init(...) / helper calls moved out of %ctor, or empty #if !DEBUG stubs)."""
    out = []
    for kind, name, _extra in items:
        if kind == '%init':
            out.append(f'%init({name})')
        elif kind == 'call':
            mapped = tok_map.get(name, name)
            if not CTOR_STEP_CALL_RE.search(mapped):
                continue
            if mapped.startswith('MSBD') and ('Init' in mapped or 'Install' in mapped):
                u2, fn2, body2 = resolve_fn(mapped, ctor_unit, funcs_pack)
                if body2 is not None:
                    # Empty compile-time no-op stub (e.g. MSBDDebugTriggersInitInCtor in !DEBUG) -> 0 steps
                    if not re.sub(r'\s+', '', body2):
                        continue
                    sub = [x for x in parse_calls_and_inits_in_body(body2)
                           if x[0] == '%init' or CTOR_STEP_CALL_RE.search(tok_map.get(x[1], x[1]))]
                    if sub:
                        for sk, sn, _ in sub:
                            out.append(f'%init({sn})' if sk == '%init' else f'call:{tok_map.get(sn, sn)}')
                        continue
            out.append(f'call:{mapped}')
    return out

CTOR_SKIP_IF_RE = re.compile(r'\bif\s*\(\s*!\s*(?:DM|MSBD)CtorSkip\s*\(\s*"([^"]+)"\s*\)\s*\)')

def parse_calls_and_inits_with_pos(body):
    items = []
    i = 0
    n = len(body)
    in_str = None
    while i < n:
        ch = body[i]
        if in_str:
            if ch == '\\':
                i += 2
                continue
            if ch == in_str:
                in_str = None
            i += 1
            continue
        if ch in ('"', "'"):
            in_str = ch
            i += 1
            continue
        if body.startswith('%init', i) and (i == 0 or not (body[i - 1].isalnum() or body[i - 1] == '_')):
            pos = i
            j = i + 5
            while j < n and body[j].isspace():
                j += 1
            if j < n and body[j] == '(':
                pdepth = 0
                k = j
                ps = None
                while k < n:
                    c2 = body[k]
                    if ps:
                        if c2 == '\\':
                            k += 2
                            continue
                        if c2 == ps:
                            ps = None
                    else:
                        if c2 in ('"', "'"):
                            ps = c2
                        elif c2 == '(':
                            pdepth += 1
                        elif c2 == ')':
                            pdepth -= 1
                            if pdepth == 0:
                                break
                    k += 1
                inner = body[j + 1:k].strip()
                first = inner.split(',')[0].strip()
                grp = '_ungrouped' if ('=' in first or not first) else first
                items.append((pos, '%init', grp, re.sub(r'\s+', '', inner)))
                i = k + 1
                continue
            else:
                items.append((pos, '%init', '_ungrouped', ''))
                i = j
                continue
        m = re.match(r'([A-Za-z_]\w*)\s*\(', body[i:])
        if m:
            fn = m.group(1)
            if fn not in ('if', 'for', 'while', 'switch', 'return', 'sizeof', 'typeof', '__typeof__', '__attribute__'):
                items.append((i, 'call', fn, ''))
            i += m.end() - 1
            continue
        i += 1
    return items

def ctor_skip_guards_for_inits(ctor_body, ctor_unit, funcs_pack):
    """Map each %init group reachable from %ctor to the list of frozensets of DMCtorSkip/MSBDCtorSkip
    guard tokens enclosing each call/init site in %ctor."""
    intervals = []
    n = len(ctor_body)
    for m in CTOR_SKIP_IF_RE.finditer(ctor_body):
        tok = m.group(1)
        j = m.end()
        while j < n and ctor_body[j].isspace():
            j += 1
        if j >= n:
            continue
        if ctor_body[j] == '{':
            _, end_pos = extract_brace_body(ctor_body, j)
            intervals.append((j, end_pos, tok))
        else:
            k = j
            pdepth = 0
            in_str = None
            while k < n:
                ch = ctor_body[k]
                if in_str:
                    if ch == '\\':
                        k += 2
                        continue
                    if ch == in_str:
                        in_str = None
                else:
                    if ch in ('"', "'"):
                        in_str = ch
                    elif ch == '(':
                        pdepth += 1
                    elif ch == ')':
                        pdepth -= 1
                    elif ch == ';' and pdepth == 0:
                        k += 1
                        break
                k += 1
            intervals.append((j, k, tok))
    out = collections.defaultdict(list)
    for pos, kind, name, extra in parse_calls_and_inits_with_pos(ctor_body):
        gtoks = frozenset(tok for lo, hi, tok in intervals if lo <= pos < hi)
        if kind == '%init':
            out[name].append(gtoks)
        elif kind == 'call' and INIT_HELPER_NAME_RE.search(name):
            for grp in expand_init_sequence([(kind, name, extra)], ctor_unit, funcs_pack):
                out[grp].append(gtoks)
    return out

def collapse_ungrouped_runs(seq, ug_tokens, canonical_tok):
    out = []
    in_run = False
    for x in seq:
        if x in ug_tokens:
            if not in_run:
                out.append(canonical_tok)
                in_run = True
        else:
            in_run = False
            out.append(x)
    return out

def check_order_mode(before_tree, after_tree, before_units, after_units, ctor_host, before_ctor_host, mode, tok_map, allow=()):
    issues = []
    notes = []

    # 1. Source %ctor uniqueness and hidden-constructor / ungrouped-hook guard
    for u, d in after_units.items():
        if u == ctor_host:
            if not d.has_raw_ctor:
                issues.append(f'{mode}: ctor-host {u} has no %ctor')
            if len(d.logos_ctors) != 1:
                issues.append(f'{mode}: ctor-host {u} emitted {len(d.logos_ctors)} Logos constructors ({d.logos_ctors}), expected 1')
        else:
            if d.has_raw_ctor:
                issues.append(f'{mode}: non-ctor-host {u} contains %ctor (only {ctor_host} may own %ctor)')
            if d.logos_ctors:
                issues.append(f'{mode}: non-ctor-host {u} emitted hidden Logos constructor {d.logos_ctors} (ungrouped hook or %ctor)')
            if d.raw_ungrouped_hooks or '_ungrouped' in d.group_sequences:
                issues.append(f'{mode}: non-ctor-host {u} contains ungrouped hook(s) {d.raw_ungrouped_hooks[:4]} (creates hidden constructor)')

    # Also verify ctor_host's _ungrouped hooks (if any) have an explicit %init in %ctor
    a_ctor_body = extract_ctor_body(after_tree, ctor_host, mode)
    b_ctor_body = extract_ctor_body(before_tree, before_ctor_host, mode)
    if a_ctor_body is None:
        issues.append(f'{mode}: could not parse %ctor body in after/{ctor_host}')
        return issues, notes, 0
    if b_ctor_body is None:
        issues.append(f'{mode}: could not parse %ctor body in before/{before_ctor_host}')
        return issues, notes, 0

    a_ctor_items = parse_calls_and_inits_in_body(a_ctor_body)
    b_ctor_items = parse_calls_and_inits_in_body(b_ctor_body)

    host_data = after_units.get(ctor_host)
    if host_data and (host_data.raw_ungrouped_hooks or '_ungrouped' in host_data.group_sequences):
        has_explicit_ungrouped_init = any(k == '%init' and g == '_ungrouped' for k, g, _ in a_ctor_items)
        if not has_explicit_ungrouped_init:
            issues.append(f'{mode}: {ctor_host} has ungrouped hooks without explicit %init(...) in %ctor')

    # 2. Per-group MSHookMessageEx / class_addMethod / MSHookFunction order
    b_grps = {}
    for d in before_units.values():
        b_grps.update(d.group_sequences)
    a_grps = {}
    for d in after_units.values():
        a_grps.update(d.group_sequences)
    wrapped_ug = {rx.split(':', 1)[1].strip() for rx, _ in allow if rx.startswith('ungrouped-wrap:')}
    wrapped_ug -= (set(b_grps) - {'_ungrouped'})
    for g in sorted((set(b_grps) & set(a_grps)) - ({'_ungrouped'} if wrapped_ug else set())):
        if b_grps[g] != a_grps[g]:
            issues.append(f'{mode}: hook install order inside %group {g} changed: {b_grps[g][:4]} -> {a_grps[g][:4]}')
    if wrapped_ug and '_ungrouped' in b_grps:
        b_ug_seq = b_grps['_ungrouped']
        ug_union = collections.Counter()
        for g in ['_ungrouped'] + sorted(wrapped_ug):
            if g not in a_grps:
                continue
            aseq = a_grps[g]
            aset = set(aseq)
            ug_union.update(aseq)
            if aseq != [x for x in b_ug_seq if x in aset]:
                issues.append(f'{mode}: hook install order inside wrapped ungrouped %group {g} changed: {aseq[:4]}')
        if ug_union != collections.Counter(b_ug_seq):
            issues.append(f'{mode}: _ungrouped + {sorted(wrapped_ug)} row multiset differs from before _ungrouped')

    # 3. Per-helper-function %init(<group>) order across all functions containing %init
    b_pack = collect_tree_c_funcs(before_tree, mode)
    a_pack = collect_tree_c_funcs(after_tree, mode)
    b_global = b_pack[1]
    for fn, (bu_name, bbody) in sorted(b_global.items()):
        b_direct = [g for k, g, _ in parse_calls_and_inits_in_body(bbody) if k == '%init']
        if not b_direct:
            continue
        binits = expand_init_sequence(parse_calls_and_inits_in_body(bbody), bu_name, b_pack, seen=((bu_name, fn),))
        afn = tok_map.get(fn, fn)
        au_name, rfn, abody = resolve_fn(afn, bu_name, a_pack)
        if abody is None:
            au_name, rfn, abody = resolve_fn(afn, ctor_host, a_pack)
        if abody is not None:
            ainits = expand_init_sequence(parse_calls_and_inits_in_body(abody), au_name, a_pack, seen=((au_name, rfn),))
            if binits != ainits:
                issues.append(f'{mode}: %init order inside {fn} (-> {afn}) changed: {binits} -> {ainits}')

    # 4. Transitively expanded %init(<group>) sequence reachable from %ctor
    b_exp = expand_init_sequence(b_ctor_items, before_ctor_host, b_pack)
    a_exp_raw = expand_init_sequence(a_ctor_items, ctor_host, a_pack)
    a_exp = a_exp_raw
    if wrapped_ug:
        b_ug_exp_cnt = b_exp.count('_ungrouped')
        b_guards = ctor_skip_guards_for_inits(b_ctor_body, before_ctor_host, b_pack)
        a_guards = ctor_skip_guards_for_inits(a_ctor_body, ctor_host, a_pack)
        b_ug_guards = b_guards.get('_ungrouped', [])
        for wg in sorted(wrapped_ug & set(a_grps)):
            wg_cnt = a_exp_raw.count(wg)
            if wg_cnt == 0:
                issues.append(f'{mode}: wrapped ungrouped %group {wg} is never %init-ed from %ctor')
            elif wg_cnt != b_ug_exp_cnt:
                issues.append(f'{mode}: wrapped ungrouped %group {wg} %init count differs from before _ungrouped: {wg_cnt} vs {b_ug_exp_cnt}')
            if b_ug_guards and a_guards.get(wg, []) != b_ug_guards:
                issues.append(f'{mode}: wrapped ungrouped %group {wg} DMCtorSkip guard differs: before={b_ug_guards} after={a_guards.get(wg, [])}')
        if '_ungrouped' in a_grps:
            if a_exp_raw.count('_ungrouped') != b_ug_exp_cnt:
                issues.append(f'{mode}: remaining _ungrouped %init count differs from before _ungrouped: {a_exp_raw.count("_ungrouped")} vs {b_ug_exp_cnt}')
            if b_ug_guards and a_guards.get('_ungrouped', []) != b_ug_guards:
                issues.append(f'{mode}: remaining _ungrouped DMCtorSkip guard differs: before={b_ug_guards} after={a_guards.get("_ungrouped", [])}')
        ug_names = {'_ungrouped'} | wrapped_ug
        b_exp = collapse_ungrouped_runs(b_exp, ug_names, '_ungrouped')
        a_exp = collapse_ungrouped_runs(a_exp_raw, ug_names, '_ungrouped')
    if b_exp != a_exp:
        for idx, (x, y) in enumerate(zip(b_exp, a_exp)):
            if x != y:
                issues.append(f'{mode}: expanded %ctor %init sequence differs at index {idx}: before={x} after={y} (len {len(b_exp)} vs {len(a_exp)})')
                break
        else:
            issues.append(f'{mode}: expanded %ctor %init sequence length differs: before={len(b_exp)} after={len(a_exp)}')

    # 5. Direct top-level %ctor startup step sequence
    b_top = normalize_ctor_top_steps(b_ctor_items, before_ctor_host, b_pack, tok_map)
    a_top_raw = normalize_ctor_top_steps(a_ctor_items, ctor_host, a_pack, tok_map)
    a_top = a_top_raw
    if wrapped_ug:
        b_ug_top_cnt = b_top.count('%init(_ungrouped)')
        for wg in sorted(wrapped_ug & set(a_grps)):
            wg_tok = f'%init({wg})'
            if a_top_raw.count(wg_tok) != b_ug_top_cnt:
                issues.append(f'{mode}: wrapped ungrouped %ctor step {wg_tok} count differs: {a_top_raw.count(wg_tok)} vs {b_ug_top_cnt}')
        if '_ungrouped' in a_grps and a_top_raw.count('%init(_ungrouped)') != b_ug_top_cnt:
            issues.append(f'{mode}: remaining %init(_ungrouped) step count differs: {a_top_raw.count("%init(_ungrouped)")} vs {b_ug_top_cnt}')
        ug_steps = {f'%init({g})' for g in ({'_ungrouped'} | wrapped_ug)}
        b_top = collapse_ungrouped_runs(b_top, ug_steps, '%init(_ungrouped)')
        a_top = collapse_ungrouped_runs(a_top_raw, ug_steps, '%init(_ungrouped)')
    if b_top != a_top:
        for idx, (x, y) in enumerate(zip(b_top, a_top)):
            if x != y:
                issues.append(f'{mode}: %ctor startup step order differs at index {idx}: before={x} after={y} (len {len(b_top)} vs {len(a_top)})')
                break
        else:
            issues.append(f'{mode}: %ctor startup step count differs: before={len(b_top)} after={len(a_top)}')

    notes.append(f'{mode}: expanded_inits={len(a_exp_raw)}, ctor_steps={len(a_top_raw)}, groups={len(a_grps)}')
    return issues, notes, len(a_exp_raw)

def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--before-tree', help='Directory or git rev (e.g. HEAD~1, 63575599) of the reference tree')
    ap.add_argument('--after-tree', help='Directory or git rev of the tree under test')
    ap.add_argument('--git-repo', help='Git repository used when --before-tree / --after-tree is a git rev')
    ap.add_argument('--before-dylib', help='Reference FINALPACKAGE MacStatusBarCore.dylib (for init / hook_funcs / funcs)')
    ap.add_argument('--before-dsym-dir', help='Reference dSYM folder (<arch>/MacStatusBarCore.dylib.dSYM)')
    ap.add_argument('--after-dylib', help='New FINALPACKAGE MacStatusBarCore.dylib (for init / hook_funcs / funcs)')
    ap.add_argument('--after-dsym-dir', help='New dSYM folder (<arch>/MacStatusBarCore.dylib.dSYM)')
    ap.add_argument('--objdir', help='Object root (<tree>/.theos/obj) for statics check')
    ap.add_argument('--makefile', help='Path to statusbar/Makefile (defaults to <after-tree>/statusbar/Makefile)')
    ap.add_argument('--cc-log', action='append', help='Build log(s) made with messages=yes for undef check')
    ap.add_argument('--units', help='Comma-separated unit names for undef check')
    ap.add_argument('--ctor-host', default='StatusBar.x', help='Single %ctor owner in after-tree (default: StatusBar.x; M02: MSBDCoreInit.x)')
    ap.add_argument('--before-ctor-host', default='StatusBar.x', help='Single %ctor owner in before-tree (default: StatusBar.x)')
    ap.add_argument('--rename-map', help='Optional TSV of old_expr<TAB>new_expr mechanical renames')
    ap.add_argument('--allow', help='Optional TSV of allow rules (regex<TAB>reason)')
    ap.add_argument('--logos-bin', help='Path to logos.pl (defaults to $THEOS/bin/logos.pl)')
    ap.add_argument('--modes', default='release,debug', help='Comma-separated Logos modes to check (default: release,debug)')
    ap.add_argument('--checks', default='hooks,hook_bodies,order',
                    help='Comma-separated checks: init,hooks,hook_bodies,order,statics,undef,hook_funcs,funcs')
    ap.add_argument('--archs', default='arm64,arm64e')
    ap.add_argument('--out', default='verify-x-move.out')
    a = ap.parse_args()

    checks = [c.strip() for c in a.checks.split(',') if c.strip()]
    modes = [m.strip() for m in a.modes.split(',') if m.strip()]
    archs = [x.strip() for x in a.archs.split(',') if x.strip()]
    os.makedirs(a.out, exist_ok=True)
    allow = vxe.parse_allow_file(a.allow)
    tok_map, seq_map = load_rename_maps(a.rename_map)

    tmp_roots = []
    try:
        git_repo = a.git_repo
        if not git_repo:
            for cand in (a.after_tree, a.before_tree, os.getcwd()):
                if cand and os.path.isdir(cand):
                    git_repo = cand
                    break

        before_dir = materialize_tree(a.before_tree, git_repo, tmp_roots) if a.before_tree else None
        after_dir = materialize_tree(a.after_tree, git_repo, tmp_roots) if a.after_tree else None

        needs_logos = any(c in ('hooks', 'hook_bodies', 'order') for c in checks)
        logos_parsed = {}
        if needs_logos:
            if not before_dir or not after_dir:
                sys.exit('error: --before-tree and --after-tree are required for hooks / hook_bodies / order checks')
            logos_bin = find_logos_pl(a.logos_bin)
            b_cache = tempfile.mkdtemp(prefix='vxm-logos-b-')
            a_cache = tempfile.mkdtemp(prefix='vxm-logos-a-')
            tmp_roots.extend([b_cache, a_cache])
            for mode in modes:
                try:
                    _, bu = parse_tree_logos(before_dir, logos_bin, mode, b_cache)
                    _, au = parse_tree_logos(after_dir, logos_bin, mode, a_cache)
                except RuntimeError as exc:
                    for chk in checks:
                        if chk in ('hooks', 'hook_bodies', 'order'):
                            print(f'{chk}: FAIL {exc}')
                    print('VERIFY-X-MOVE: FAIL')
                    sys.exit(1)
                logos_parsed[mode] = (bu, au)

        overall_ok = True
        hook_indices = {}

        for chk in checks:
            if chk == 'init':
                if not a.before_dylib or not a.after_dylib:
                    print('init: FAIL missing --before-dylib / --after-dylib')
                    overall_ok = False
                    continue
                ns = argparse.Namespace(
                    pub_dylib=a.before_dylib,
                    pub_dsym_dir=a.before_dsym_dir,
                    new_dylib=a.after_dylib,
                    new_dsym_dir=a.after_dsym_dir,
                    archs=archs,
                )
                overall_ok &= vxe.check_init(ns, a.out)

            elif chk in ('hooks', 'hook_bodies'):
                if not hook_indices:
                    all_issues = []
                    all_moved = []
                    mode_summaries = []
                    for mode in modes:
                        bu, au = logos_parsed[mode]
                        iss, mov, cnts, b_idx, a_idx = check_hooks_mode(bu, au, mode, allow)
                        hook_indices[mode] = (bu, au, b_idx, a_idx, iss, mov, cnts)
                        all_issues.extend(iss)
                        all_moved.extend((mode,) + m for m in mov)
                        nh = cnts['hook'] + cnts['meta_hook']
                        nn = cnts['new'] + cnts['meta_new']
                        nf = cnts['hookf']
                        mode_summaries.append(f'{mode}: {nh} hooks, {nn} %new, {nf} %hookf')
                    with open(os.path.join(a.out, 'hooks.txt'), 'w') as f:
                        for ms in mode_summaries:
                            f.write(ms + '\n')
                        if all_moved:
                            by_grp = collections.Counter((m[0], m[1], m[5], m[6]) for m in all_moved)
                            f.write('moved groups:\n')
                            for (md, grp, u_from, u_to), n in sorted(by_grp.items()):
                                f.write(f'  {md}: %group {grp}: {u_from} -> {u_to} ({n} rows)\n')
                        if all_issues:
                            f.write('issues:\n' + '\n'.join('  ' + x for x in all_issues) + '\n')
                    hook_indices['_summary'] = (all_issues, all_moved, mode_summaries)

                if chk == 'hooks':
                    all_issues, all_moved, mode_summaries = hook_indices['_summary']
                    ok = not all_issues
                    overall_ok &= ok
                    moved_grps = sorted({m[1] for m in all_moved})
                    mv_txt = f'; moved groups ({len(moved_grps)}): {moved_grps[:10]}' if moved_grps else '; 0 moved groups'
                    err_txt = f'; FAIL: {all_issues[:3]}' if all_issues else ''
                    print(f'hooks: {"PASS" if ok else "FAIL"} ' + '; '.join(mode_summaries) + mv_txt + err_txt)

                elif chk == 'hook_bodies':
                    b_issues = []
                    b_details = []
                    b_summaries = []
                    for mode in modes:
                        bu, au, b_idx, a_idx, _, _, _ = hook_indices[mode]
                        ident, ren, alw, unexp, det = check_hook_bodies_mode(bu, au, b_idx, a_idx, mode, tok_map, seq_map, allow)
                        b_issues.extend(unexp)
                        b_details.extend(det)
                        b_summaries.append(f'{mode}: identical {ident}, renamed {ren}, allowed {alw}, unexplained {len(unexp)}')
                    with open(os.path.join(a.out, 'hook_bodies.txt'), 'w') as f:
                        f.write('\n'.join(b_summaries) + '\n')
                        if b_details:
                            f.write('\n'.join(b_details) + '\n')
                    ok = not b_issues
                    overall_ok &= ok
                    err_txt = f'; e.g. {b_issues[:5]}' if b_issues else ''
                    print(f'hook_bodies: {"PASS" if ok else "FAIL"} ' + '; '.join(b_summaries) + err_txt)

            elif chk == 'order':
                o_issues = []
                o_notes = []
                for mode in modes:
                    bu, au = logos_parsed[mode]
                    iss, nts, _ = check_order_mode(before_dir, after_dir, bu, au, a.ctor_host, a.before_ctor_host, mode, tok_map, allow)
                    o_issues.extend(iss)
                    o_notes.extend(nts)
                with open(os.path.join(a.out, 'order.txt'), 'w') as f:
                    f.write('\n'.join(o_notes) + '\n')
                    if o_issues:
                        f.write('issues:\n' + '\n'.join('  ' + x for x in o_issues) + '\n')
                ok = not o_issues
                overall_ok &= ok
                err_txt = f'; FAIL: {o_issues[:3]}' if o_issues else ''
                print(f'order: {"PASS" if ok else "FAIL"} ctor_host={a.ctor_host}; ' + '; '.join(o_notes) + err_txt)

            elif chk == 'statics':
                mk = a.makefile or (os.path.join(after_dir, 'statusbar', 'Makefile') if after_dir else None)
                if not a.objdir or not mk:
                    print('statics: FAIL missing --objdir or --makefile')
                    overall_ok = False
                    continue
                ns = argparse.Namespace(objdir=a.objdir, makefile=mk)
                overall_ok &= vxe.check_statics(ns, a.out)

            elif chk == 'undef':
                mk = a.makefile or (os.path.join(after_dir, 'statusbar', 'Makefile') if after_dir else None)
                if not a.cc_log or not a.units or not mk:
                    print('undef: FAIL missing --cc-log, --units, or --makefile')
                    overall_ok = False
                    continue
                ns = argparse.Namespace(cc_log=a.cc_log, units=a.units, makefile=mk)
                overall_ok &= vxe.check_undef(ns, a.out)

            elif chk == 'hook_funcs':
                if not a.before_dylib or not a.after_dylib or not a.before_dsym_dir or not a.after_dsym_dir:
                    print('hook_funcs: FAIL missing --before-dylib/--before-dsym-dir/--after-dylib/--after-dsym-dir')
                    overall_ok = False
                    continue
                _, _, ltot, lunexp = vxe.run_funcs_compare(
                    a.before_dylib, a.before_dsym_dir, a.after_dylib, a.after_dsym_dir,
                    archs, a.out, allow, only_logos=True
                )
                ok = (ltot['unexplained'] == 0 and ltot['gone'] == 0 and ltot['new-other'] == 0)
                overall_ok &= ok
                print(f'hook_funcs: {"PASS" if ok else "FAIL"} identical {ltot["identical"]} / explained {ltot["explained"]} '
                      f'/ unexplained {ltot["unexplained"]} / gone {ltot["gone"]}'
                      + (f' e.g. {lunexp[:6]}' if not ok else ''))

            elif chk == 'funcs':
                if not a.before_dylib or not a.after_dylib or not a.before_dsym_dir or not a.after_dsym_dir:
                    print('funcs: FAIL missing --before-dylib/--before-dsym-dir/--after-dylib/--after-dsym-dir')
                    overall_ok = False
                    continue
                ns = argparse.Namespace(
                    pub_dylib=a.before_dylib,
                    pub_dsym_dir=a.before_dsym_dir,
                    new_dylib=a.after_dylib,
                    new_dsym_dir=a.after_dsym_dir,
                    archs=archs,
                )
                overall_ok &= vxe.check_funcs(ns, a.out, allow)

            else:
                sys.exit(f'error: unknown check {chk!r}')

        print('VERIFY-X-MOVE:', 'PASS' if overall_ok else 'FAIL')
        sys.exit(0 if overall_ok else 1)
    finally:
        for td in tmp_roots:
            shutil.rmtree(td, ignore_errors=True)

if __name__ == '__main__':
    main()
