#!/usr/bin/env python3
# FEATURE: core
"""livewalk.py [tree]: no walk over a collection that its own body changes (1.9.5.3: Finder's list ended the Home Screen with 17 or more items selected).
An ordered set's `array` is no copy, it is the set itself: taking something out of the set while `for (x in [set array])` goes on moves its end, and the
walk asks for an item behind it. The same for a walk over the set, array or dictionary itself. Right is a copy taken once: `[[set array] copy]`.
A walk that ends right after the change (break, return) is right, and `allObjects`, `allKeys`, `allValues` are copies (test-livewalk.sh asks Foundation).
Prints each such walk; the end: 0 none, 1 some."""
import os, re, sys
ROOT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SKIP = {"third_party", "tools", "packages", ".theos", ".git", "node_modules"}
FOR = re.compile(r"\bfor\s*\(\s*(?:__\w+\s+)?[A-Za-z_][\w<>,\s*]*?[\s*]\w+\s+in\s+")
CHANGES = r"(?:remove|add|insert|replace|exchange|sort|filter|minus|union|intersect|set(?:Array|Set|Dictionary|Object|Value)|move)\w*"
def close(t, i, a, b):   # the place of the b that belongs to the a at t[i]; words and chars in quotes do not count
    d = 0
    while i < len(t):
        c = t[i]
        if c in "\"'":
            j = i + 1
            while j < len(t) and t[j] != c: j += 2 if t[j] == "\\" else 1
            i = j
        elif c == a: d += 1
        elif c == b:
            d -= 1
            if not d: return i
        i += 1
    return -1
def bare(t):   # without comments and the words in strings, the lines' count kept
    return re.sub(r'("(?:\\.|[^"\\\n])*")|/\*.*?\*/|//[^\n]*', lambda m: '""' if m[1] else "\n" * m[0].count("\n"), t, flags=re.S)
def statement(t, i):   # the statement that begins at i: a block, or up to its ; (an if or for with its own)
    while i < len(t) and t[i].isspace(): i += 1
    if t[i:i + 1] == "{": e = close(t, i, "{", "}"); return t[i:e + 1]
    m = re.match(r"(?:if|for|while)\s*(?=\()", t[i:])
    if m: j = close(t, i + m.end(), "(", ")"); return t[i:j + 1] + statement(t, j + 1)
    d = 0; j = i
    while j < len(t):
        if t[j] in "\"'": j += 1 + len(re.match(r"(?:\\.|[^\\%s])*" % t[j], t[j + 1:])[0])   # (to its closing quote)
        elif t[j] in "([{": d += 1
        elif t[j] in ")]}": d -= 1
        elif t[j] == ";" and d <= 0: break
        j += 1
    return t[i:j + 1]
def walks(text):
    t = bare(text)
    for m in FOR.finditer(t):
        p = t.index("(", m.start()); e = close(t, p, "(", ")")
        if e < 0: continue
        what = t[m.end():e].strip(); body = statement(t, e + 1)
        live = re.fullmatch(r"\[\s*(.+?)\s+array\s*\]", what) or re.fullmatch(r"(.+?)\.array", what)
        x = (live[1] if live else what).strip()
        x = re.sub(r"^\(\s*[\w<>, *]+\)\s*", "", x)
        if not re.fullmatch(r"[A-Za-z_]\w*(?:(?:->|\.)\w+)*", x) or x in ("NSArray", "NSMutableArray"): continue
        n = r"(?<![\w.>])" + re.escape(x) + r"(?!\w)"
        hit = re.search(r"\[\s*" + n + r"\s+" + CHANGES, body)
        if not hit and live: hit = re.search(r"\w\([^;{}]*" + n + r"\s*[,)]", body)   # (handed to a function: it may take the item out, sshtoggled's record)
        if not hit: continue
        after = body[hit.end():]
        end = re.search(r";", after); rest = after[end.end():] if end else ""
        if re.match(r"\s*(?:[^;{}]*;\s*){0,3}?(?:break|return|goto)\b", rest): continue   # (changed once, then the walk is over)
        yield t.count("\n", 0, m.start()) + 1, x, " ".join(t[m.start():e + 1].split())
found = files = seen = 0
for d, ds, fs in os.walk(ROOT):
    ds[:] = [x for x in ds if x not in SKIP]
    for f in sorted(fs):
        if not f.endswith((".m", ".x", ".mm", ".h")): continue
        p = os.path.join(d, f); s = open(p, encoding="utf-8", errors="replace").read(); files += 1; seen += len(FOR.findall(s))
        for line, x, w in walks(s):
            found += 1; print(f"{os.path.relpath(p, ROOT)}:{line}: {x} is changed while it is walked: {w[:110]}   (walk over a copy: [[... array] copy])")
print(f"livewalk: {files} files, {seen} walks, {found} over something their own body changes")
sys.exit(1 if found else 0)
