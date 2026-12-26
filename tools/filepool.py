#!/usr/bin/env python3
"""filepool.py [TREE]: in Finder's code, a loop that takes, moves, copies or removes one item after the other without a pool of its own for each.
A held place (DMFinderSpot) is an open file for as long as a pool keeps it: a copy of 1,000 files stopped at the 630th, "Too many open files" (855, 1.9.5.4).
Asked by tools/test-hundreds.sh. A loop with a number for its end, written there, up to ten, is left alone. Exit 1 when it finds one."""
import os, re, sys
T = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
CALLS = re.compile(r'\b(DMFinder(?:Transfer(?:Tracked)?|MoveNow|Remove|SpotOf|SpotIn|Link|MakeLink|CopyTree|ReplacedBack|New)|DMFDStageItem)\(')
HEAD = re.compile(r'\b(?:for|while)\s*\(')
found = []; loops = 0
def close(s, i, a, b):   # the end of the bracket that opens at s[i]
    d = 0
    while i < len(s):
        if s[i] == a: d += 1
        elif s[i] == b:
            d -= 1
            if not d: return i
        i += 1
    return len(s) - 1
def bare(s):   # strings, characters and comments blanked, every place kept
    return re.sub(r'//[^\n]*|/\*.*?\*/|@?"(?:\\.|[^"\\\n])*"|\'(?:\\.|[^\'\\\n])*\'', lambda m: re.sub(r'[^\n]', ' ', m.group(0)), s, flags=re.S)
D = os.path.join(T, 'statusbar')
for n in sorted(os.listdir(D)):
    if not (n.startswith('Finder') and n.endswith('.h') or n in ('MSBDNativeWindowFinder.m', 'MSBDDesktopNotes.m', 'DockTrash.h')): continue
    raw = open(os.path.join(D, n), encoding='utf-8', errors='replace').read(); s = bare(raw)
    for m in HEAD.finditer(s):
        e = close(s, m.end() - 1, '(', ')'); head = s[m.end():e]; j = e + 1
        while j < len(s) and s[j].isspace(): j += 1
        pool = s.startswith('@autoreleasepool', j)
        if pool: j = s.index('{', j)
        body = s[j:close(s, j, '{', '}') + 1] if s[j:j + 1] == '{' else s[j:s.find(';', j) + 1]
        c = CALLS.search(body)
        if not c: continue
        loops += 1
        small = re.search(r'<\s*(\d+)\b', head)
        if pool or (small and int(small.group(1)) <= 10): continue
        found.append('%s:%d: %s for each, without a pool of its own' % (n, s.count('\n', 0, m.start()) + 1, c.group(1)))
for f in found: print(f)
print('filepool: %d loops over files, %d without a pool' % (loops, len(found)))
sys.exit(1 if found else 0)
