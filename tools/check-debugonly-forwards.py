#!/usr/bin/env python3
# check-debugonly-forwards.py [<tree>] -- a forwarding name of a statusbar module that stands inside #if DEBUG (#define DMx MSBDWin_DMx) and is used by
# code every build compiles: a debug build passes, a release build does not (1.9.4, DMRemoteKeyboardRects). Each .x and .m file is read twice with
# its statusbar headers, as a debug and as a release build, by a small preprocessor (our own headers and #if lines only); nothing is compiled.
# Exit 0: none; 1: each one with its place.
import pathlib, re, sys
root = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else pathlib.Path(__file__).resolve().parent.parent) / 'statusbar'
TOK = re.compile(r'//[^\n]*|/\*.*?\*/|"(?:\\.|[^"\\\n])*"|\'(?:\\.|[^\'\\\n])*\'', re.S)
WORD = re.compile(r'[A-Za-z_]\w*')
DIR = re.compile(r'\s*#\s*(\w+)\s*(.*)')
FWD = re.compile(r'(\w+)(?:\([^)]*\))?\s+\(?\*?(MSBD\w*?_\w+)')
cache = {}
def text(name):   # (its lines without comments and strings; an include keeps its file name)
    if name not in cache:
        keep = lambda m: '\n' * m.group(0).count('\n') if m.group(0)[0] == '/' else m.group(0) if m.group(0).endswith('.h"') else '""'
        cache[name] = TOK.sub(keep, (root / name).read_text(errors='replace')).split('\n') if (root / name).is_file() else None
    return cache[name]
def value(expr, macros):   # 1, 0, or None: not known here
    py = re.sub(r'defined\s*\(?\s*(\w+)\s*\)?', lambda m: '1' if m.group(1) in macros else '0' if m.group(1).startswith(('MSBD_', 'DM_', 'DEBUG')) else 'None', expr)
    py = WORD.sub(lambda m: m.group(0) if m.group(0) == 'None' else str(macros.get(m.group(0))) if re.fullmatch(r'\d+', str(macros.get(m.group(0)))) else 'None', py)
    if 'None' in py or not re.fullmatch(r'[\d\s()!&|<>=+*-]+', py): return None
    try: return 1 if eval(re.sub(r'!(?!=)', ' not ', py.replace('&&', ' and ').replace('||', ' or ')), {'__builtins__': {}}) else 0
    except Exception: return None
def read(unit, debug):   # -> forwarding names at the end, every other name of a definition, [(file, line, words)] of the code
    macros, fwd, own, code, once = {'DEBUG': '1' if debug else '0', 'MSBD_EXT15': '1'}, set(), set(), [], set()
    def walk(name):
        if name in once: return
        once.add(name)
        stack = []   # [taken now, one was taken, not known]
        for n, l in enumerate(text(name), 1):
            on = all(s[0] for s in stack)
            m = DIR.match(l)
            if not m:
                if not on: continue
                words = WORD.findall(l)
                if words: code.append((name, n, words))
                if re.match(r'MSBD_\w+\s|static\s|extern\s|__attribute__|typedef', l): own.update(WORD.findall(l.split('{')[0]))
                continue
            d, rest = m.group(1), m.group(2).strip()
            if d in ('if', 'ifdef', 'ifndef'):
                v = value(rest if d == 'if' else ('defined(%s)' if d == 'ifdef' else '!defined(%s)') % rest.split()[0], macros)
                stack.append([v != 0, v != 0, v is None])
            elif d == 'elif' and stack:
                s = stack[-1]; v = value(rest, macros); s[0] = (s[2] or not s[1]) and v != 0; s[1] = s[1] or s[0]; s[2] = s[2] or v is None
            elif d == 'else' and stack: stack[-1][0] = stack[-1][2] or not stack[-1][1]
            elif d == 'endif' and stack: stack.pop()
            elif not on: continue
            elif d in ('include', 'import'):
                f = re.match(r'"([^"/]+)"', rest)
                if f and text(f.group(1)) is not None: walk(f.group(1))
            elif d == 'undef': fwd.discard(rest); macros.pop(rest, None)
            elif d == 'define':
                f = FWD.match(rest); w = WORD.match(rest)
                if not w: continue
                macros[w.group(0)] = rest[w.end():].strip() or '1'
                if f and re.sub(r'_ref$', '', f.group(2)).endswith('_' + f.group(1)): fwd.add(f.group(1))
                else: own.add(w.group(0))
    walk(unit)
    return fwd, own, code
bad, looked, units = set(), 0, 0
for p in sorted(root.iterdir()):
    if p.suffix not in ('.x', '.m'): continue
    units += 1
    release, own, code = read(p.name, False)
    only = read(p.name, True)[0] - release - own
    looked += len(only)
    for f, n, words in code:
        for w in words:
            if w in only: bad.add((f, n, w, p.name))
for f, n, w, u in sorted(bad): print(f'FAIL  statusbar/{f}:{n}: every build uses {w}, but {u} has the name in a debug build only')
print(f'check-debugonly-forwards: {len(bad)} found ({units} files, {looked} debug-only names)')
sys.exit(1 if bad else 0)
