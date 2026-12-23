#!/bin/bash
# test-fullscreenonlymap.sh: the crash map's answer for the full-screen-only rule (statusbar/StatusBar.x: DMAppNeedsFullScreen, which apps cannot
# live in a window, DMAppMedusaFlagOnly, the Stage Manager engine's question whether only UIRequiresFullScreen keeps an app from being resized, and
# DMInfoBool, their Info.plist read): window code, so a crash in it turns Enable Windowing off (windowingEnabled) and the Mac menu bar stays. All sit
# in StatusBar.x's "actions" section, which no rule names, so up to 1.9.2 they fell to MacStatusBarCore's image target, Stock status bar mode.
# Classified with make-crashmap.py's own code (load_rules, section_of, classify) at the functions' real lines; the rule's own hit count (the strict
# build stops on a rule that matches no function); and, when a package was built in this tree, the real CrashMap.txt against the build's symbols.
# Then made-to-fail copies: each takes a part of the fix out and must fail. FSM_RULES / FSM_SB_X: test another copy (e.g. the rules before the fix).
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
R0=${FSM_RULES:-crashmap-rules.txt}; X0=${FSM_SB_X:-../statusbar/StatusBar.x}

cat > "$W/check.py" <<'PY'
import os, re, sys
rules_path, sbx = sys.argv[1], sys.argv[2]
src = open('make-crashmap.py').read().rstrip()   # (make-crashmap.py's own code: its load_rules, section_of and classify)
assert src.endswith('main()'); g = {'__name__': 'fsm'}; exec(compile(src[:-len('main()')], 'make-crashmap.py', 'exec'), g)
targets, images, rules, titles = g['load_rules'](rules_path)
im = images['MacStatusBarCore']['target']
text = open(sbx, errors='replace').read().split('\n')
bad = 0
def check(ok, what):
    global bad
    print(('PASS  ' if ok else 'FAIL  ') + what)
    if not ok: bad += 1
# the functions, where StatusBar.x defines them (their first lines are what the build's line table gives make-crashmap.py)
heads = {'DMAppNeedsFullScreen': 'static BOOL DMAppNeedsFullScreen(NSString *bundleID) {', 'DMAppMedusaFlagOnly': 'static int DMAppMedusaFlagOnly(NSString *bundleID, NSString **why) {',
         'DMInfoBool': 'static BOOL DMInfoBool(NSDictionary *info, NSString *key) {'}
at = {n: [i + 1 for i, t in enumerate(text) if t == h] for n, h in heads.items()}
check(all(len(v) == 1 for v in at.values()), 'StatusBar.x defines DMAppNeedsFullScreen, DMAppMedusaFlagOnly and DMInfoBool once each (lines %s)' % at)
if bad: sys.exit(1)
def body(n):   # (its lines, to its closing brace at column 0)
    a = at[n][0]
    return range(a + 1, next(i + 1 for i in range(a, len(text)) if text[i] == '}') + 1)
inside = set(body('DMAppNeedsFullScreen')) | set(body('DMAppMedusaFlagOnly'))
# DMInfoBool goes with the rule because only these two call it: a caller elsewhere would need its own answer
calls = [i + 1 for i, t in enumerate(text) if 'DMInfoBool(' in t and t != heads['DMInfoBool']]
others = [l for l in calls if l not in inside]
check(calls and not others, 'DMInfoBool is called only from DMAppNeedsFullScreen and DMAppMedusaFlagOnly (lines %s; elsewhere: %s)' % (calls, others or 'none'))
# by their real place: file StatusBar.x, the section their first line sits under (make-crashmap.py's section_of)
srcroot = os.path.dirname(os.path.abspath(sbx))
hits = [0] * len(rules)
got = {}
for n, l in sorted(at.items()):
    sec = g['section_of'](srcroot, os.path.basename(sbx), l[0])
    for v in ('_' + n, '___' + n + '_block_invoke', '___' + n + '_block_invoke_2'):
        got[v] = (g['classify']('MacStatusBarCore', v, os.path.basename(sbx), sec, rules, im, hits), sec)
wrong = ['%s -> %s [%s]' % (v, t, s[:40]) for v, (t, s) in sorted(got.items()) if t != 'windowingEnabled']
check(not wrong, 'the full-screen-only rule (and any block it gets) is Enable Windowing\'s at its real place in StatusBar.x, not Stock status bar mode' + (' -- not: ' + '; '.join(wrong) if wrong else ''))
# by name, whatever section or file it ends up in (a sym rule: a moved function or a renamed section header keeps the answer)
byname = [g['classify']('MacStatusBarCore', v, '', '', rules, im, [0] * len(rules)) for v in ('_DMAppNeedsFullScreen', '_DMAppMedusaFlagOnly', '_DMInfoBool')]
check(byname == ['windowingEnabled'] * 3, 'by name alone (no section, no file): windowingEnabled (got %s)' % byname)
# the rule that answers is a sym rule naming them, and it matches (make-crashmap.py's own hit count: a rule matching nothing stops the build)
first = next((k for k, r in enumerate(rules) if r[0] == 'sym' and r[1] == 'MacStatusBarCore' and r[2].search('_DMAppNeedsFullScreen')), None)
check(first is not None and rules[first][3] == 'windowingEnabled' and hits[first] > 0, 'the first sym rule naming DMAppNeedsFullScreen is windowingEnabled\'s and make-crashmap.py counts it a match (%s)' % (('"%s" %d hits' % (rules[first][2].pattern, hits[first])) if first is not None else 'none'))
# only them: longer names are not the rule's
near = [g['classify']('MacStatusBarCore', v, '', '', rules, im, [0] * len(rules)) for v in ('_DMAppNeedsFullScreenX', '_DMInfoBoolean', '_XDMInfoBool', '_DMAppNeedsFullScreen_x')]
check(near == [im] * 4, 'only them: _DMAppNeedsFullScreenX, _DMInfoBoolean, _XDMInfoBool, _DMAppNeedsFullScreen_x keep the image\'s target %s (got %s)' % (im, near))
# the target is the real switch: Enable Windowing, set off (0), on when never set (1)
check(targets.get('windowingEnabled', [])[:5] == ['pref', 'com.besiktasliseba.macstatusbar', 'windowingEnabled', '0', '1'], 'windowingEnabled is Enable Windowing\'s switch (%s)' % ' '.join(targets.get('windowingEnabled', [])))
sys.exit(1 if bad else 0)
PY

fails=0
echo "== the rules (make-crashmap.py's own code)"
python3 -I "$W/check.py" "$R0" "$X0" || fails=1

# The real map of the last build in this tree, if there is one: the functions' addresses in the build's own symbols fall in windowingEnabled ranges.
echo "== the built map"
MAP=../.theos/_/var/jb/usr/lib/MacStatusBarAndDock/CrashMap.txt
if [ -z "$FSM_RULES$FSM_SB_X" ] && [ -f "$MAP" ]; then
  seen=0
  for o in ../.theos/obj ../.theos/obj/debug; do
    for a in arm64 arm64e; do
      c=$o/$a/MacStatusBarCore.dylib.dSYM/Contents/Resources/DWARF/MacStatusBarCore.dylib
      [ -f "$c" ] || continue
      u=$(dwarfdump --uuid "$c" | awk -v a="($a)" '$3 == a {print tolower($2)}')
      grep -q "^U MacStatusBarCore $u $a\$" "$MAP" || continue   # (symbols of another build than the map's)
      seen=$((seen + 1))
      nm -s __TEXT __text "$c" | python3 -I -c '
import re, sys
mp, u, a = sys.argv[1], sys.argv[2], sys.argv[3]
syms = {m.group(2): int(m.group(1), 16) for m in (re.match(r"([0-9a-f]+) [tT] (_DMAppNeedsFullScreen|_DMAppMedusaFlagOnly|_DMInfoBool)$", l.strip()) for l in sys.stdin) if m}
rs, on = [], False
for l in open(mp):
    f = l.split()
    if f[0] == "U": on = f[1:] == ["MacStatusBarCore", u, a]
    elif f[0] == "R" and on: rs.append((int(f[1], 16), f[2]))
bad = 0
for n in ("_DMAppNeedsFullScreen", "_DMAppMedusaFlagOnly", "_DMInfoBool"):
    t = [x for s, x in rs if s <= syms[n]][-1] if n in syms else None
    ok = t == "windowingEnabled" or (t is None and n != "_DMAppNeedsFullScreen" and "_DMAppNeedsFullScreen" in syms)
    print(("PASS  " if ok else "FAIL  ") + "the built map (%s): %s -> %s" % (a, n, t if n in syms else "inlined (no symbol of its own)"))
    bad += not ok
check = "_DMAppNeedsFullScreen" in syms
print(("PASS  " if check else "FAIL  ") + "the build has DMAppNeedsFullScreen as a function of its own (%s)" % a)
sys.exit(1 if bad or not check else 0)' "$MAP" "$u" "$a" || fails=1
    done
  done
  [ $seen -gt 0 ] || echo "SKIP  the built map: no symbols of the build it was made from"
else echo "SKIP  no built map in this tree (build the package to test it)"; fi

if [ -z "$FSM_RULES$FSM_SB_X" ]; then
  echo "== made-to-fail copies (each must fail)"
  mtf() {   # $1 what, $2 r (the rules) or x (StatusBar.x), $3 perl expression on that file (the whole file at once)
    local d="$W/m$((++k))" r=$R0 x=$X0; mkdir -p "$d"
    if [ "$2" = r ]; then r=$d/crashmap-rules.txt; perl -0777 -pe "$3" "$R0" > "$r"; cmp -s "$r" "$R0" && { echo "FAIL  made to fail ($1): the copy did not change"; fails=1; return; }
    else x=$d/StatusBar.x; perl -0777 -pe "$3" "$X0" > "$x"; cmp -s "$x" "$X0" && { echo "FAIL  made to fail ($1): the copy did not change"; fails=1; return; }; fi
    if python3 -I "$W/check.py" "$r" "$x" > "$d/out.txt" 2>&1; then echo "FAIL  made to fail ($1): still passes"; fails=1
    else echo "PASS  made to fail ($1): caught ($(grep -c '^FAIL' "$d/out.txt") check(s) fail)"; fi
  }
  k=0
  mtf "the rules without the full-screen-only rule (up to 1.9.2)" r 's/^sym MacStatusBarCore \^_\*\(DMAppNeedsFullScreen[^\n]*\n//m'
  mtf "the rule's target Stock status bar mode" r 's/^(sym MacStatusBarCore [^\n]*DMAppNeedsFullScreen[^\n]*) windowingEnabled$/$1 stock/m'
  mtf "the rule without DMInfoBool" r 's/^(sym MacStatusBarCore [^\n]*)\|DMInfoBool([^\n]*)$/$1$2/m'
  mtf "the rule unanchored (it takes longer names)" r 's/^(sym MacStatusBarCore )\^([^\n]*DMAppNeedsFullScreen[^\n]*)\$( windowingEnabled)$/$1$2$3/m'
  mtf "the rule without DMAppMedusaFlagOnly" r 's/^(sym MacStatusBarCore [^\n]*)\|DMAppMedusaFlagOnly([^\n]*)$/$1$2/m'
  mtf "DMInfoBool called by another function" x 's/^(static NSString \*DMAppSettingsURL\(NSString \*bundleID\) \{\n)/$1    (void)DMInfoBool(nil, \@"x");\n/m'
  mtf "DMAppNeedsFullScreen renamed" x 's/^static BOOL DMAppNeedsFullScreen\(NSString \*bundleID\) \{$/static BOOL DMAppNeedsFullScreenOnly(NSString *bundleID) {/m'
fi
[ $fails = 0 ] && echo "test-fullscreenonlymap: all pass" || echo "test-fullscreenonlymap: FAILED"
exit $fails
