# test-releasecalls.py ROOT: functions of ours that a release build calls but only a debug build has. Prints one line for each; exit 1 if there is any.
import sys, re, os
root = sys.argv[1]; dirs = ('statusbar', 'dock', 'common', 'loader', 'macsettings', 'appbridge')
word = re.compile(r'\b(MSBD[A-Za-z0-9]*_?[A-Za-z0-9_]*)\s*\(')
def debug_cond(l):   # 1: compiled in debug builds only, -1: in release builds only, 0: neither
    m = re.match(r'#\s*(ifdef|ifndef|if|elif)\s+(.*)', l)
    if not m: return 0
    k, c = m[1], re.sub(r'\s*//.*', '', m[2]).strip()
    if k == 'ifdef': return 1 if c == 'DEBUG' else 0
    if k == 'ifndef': return -1 if c == 'DEBUG' else 0
    if re.fullmatch(r'\(?\s*(defined\s*\(?\s*)?DEBUG\s*\)?\s*\)?', c) or re.match(r'DEBUG\s*&&', c): return 1
    if re.fullmatch(r'!\s*(defined\s*\(?\s*)?DEBUG\s*\)?', c): return -1
    return 0
defs, uses = {}, {}
for d in dirs:
    for r, _, fs in os.walk(os.path.join(root, d)):
        for f in sorted(fs):
            if not f.endswith(('.m', '.x', '.h', '.c', '.xm')): continue
            p = os.path.join(r, f); st = []
            for n, l in enumerate(open(p, encoding='utf-8', errors='replace'), 1):
                s = l.strip()
                if s.startswith('#'):
                    if re.match(r'#\s*if', s): st.append(debug_cond(s))
                    elif re.match(r'#\s*else', s) and st: st[-1] = -st[-1]
                    elif re.match(r'#\s*elif', s) and st: st[-1] = debug_cond(s)
                    elif re.match(r'#\s*endif', s) and st: st.pop()
                    d1 = re.match(r'#\s*define\s+(MSBD\w+)', s)
                    if d1: defs.setdefault(d1[1], set()).add(1 in st)
                    continue
                dbg = 1 in st
                code = re.sub(r'@?"(\\.|[^"\\])*"', '""', s.split('//')[0]).rstrip()
                m = None if l[:1].isspace() else re.match(r'(?:MSBD_[A-Z_]+|__attribute__|static|extern|void|BOOL|int|id|[A-Z][A-Za-z]+)\b[^{;=]*?\b(MSBD\w+)\s*\(', code)
                brace, semi = code.find('{'), code.find(';')
                if m and (brace >= 0 and (semi < 0 or brace < semi) or brace < 0 and semi < 0):
                    defs.setdefault(m[1], set()).add(dbg)
                    body = code[code.find('{') + 1:] if '{' in code else ''
                else: body = '' if re.match(r'(MSBD_[A-Z_]+|extern)\b.*\);?$', code) else code
                if not dbg and not s.startswith('#'):
                    for w in word.findall(body): uses.setdefault(w, (os.path.relpath(p, root), n))
bad = [(w, uses[w]) for w in sorted(uses) if defs.get(w) == {True}]
for w, (f, n) in bad: print(f'{f}:{n}: {w} is called by a release build, and only a debug build has it')
print(f'{len(defs)} functions, {len(uses)} called in a release build')
sys.exit(1 if bad else 0)
