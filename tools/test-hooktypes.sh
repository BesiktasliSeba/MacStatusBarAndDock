#!/bin/bash
# test-hooktypes.sh: our Lock Screen hooks are written for the types iPadOS's methods have (1.8.9, after a test build's Lock Screen crash:
# -[SBDashBoardStatusBarController setStatusBarAlpha:style:legibilitySettings:] was hooked with a double alpha where iPadOS passes an NSNumber).
# 1. common/HookTypes.h as built (test-hooktypes.m): the reduction of a type string and the check a group passes before its %init.
# 2. Every hook declaration of LockStatusBar.x and MacLockScreen.x, compiled (hooktypes.py gen), against iPadOS 15.6.1 / 16.7.7 / 17.5.1 / 18.5's
#    methods read from Apple's IPSWs (hooktypes-ipados.txt), and each guarded group's kHookSigs table against its declarations.
# 3. The wiring: every guarded group's %init behind its check. 4. Made-to-fail copies (the test build's declaration among them): each must fail.
# (307: Web Apps' Delete App and Rename, statusbar/MSBDWebAppHome.m's MSHookMessageEx hooks and typed calls, and MSBDWebAppDock.m's label call.)
# MSBD_TEST_LSB / MSBD_TEST_MLS / MSBD_TEST_HT: other copies of the sources.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
python3 -I m08view.py ../statusbar > "$W/m08view.x" || { echo "FAIL  tools/m08view.py: the Stage Manager module as one text"; exit 1; }
python3 -I m04view.py ../statusbar > "$W/m04view.x" || { echo "FAIL  tools/m04view.py: the menu bar module as one text"; exit 1; }
LSB=${MSBD_TEST_LSB:-../macsettings/LockStatusBar.x}; MLS=${MSBD_TEST_MLS:-../macsettings/MacLockScreen.x}; HT=${MSBD_TEST_HT:-../common/HookTypes.h}
DATA=hooktypes-ipados.txt
GLSB="LSBReal,LSBRealAlpha"
GMLS="MLCore,MLStatusWatch,MLPages,MLSwitcher,MLFloatWatch,MLClock15,MLClock17,MLCards,MLUser,MLGroupNotifs,MLHint,MLHintCTA,MLHint17,MLHint17b"
wiring() {   # $1 LockStatusBar.x, $2 MacLockScreen.x: PASS / FAIL lines
  local l="$1" m="$2" g
  if [ "$(grep -c "%init(LSBRealAlpha);" "$l")" -ge 1 ] && ! grep "%init(LSBRealAlpha);" "$l" | grep -vqF "LSB_TYPES_OK(LSBRealAlpha)"; then echo "PASS  wiring: every %init(LSBRealAlpha) is behind LSB_TYPES_OK(LSBRealAlpha)"; else echo "FAIL  wiring: a %init(LSBRealAlpha) without LSB_TYPES_OK(LSBRealAlpha)"; fi
  if [ "$(grep -c '%init(LSBReal);' "$l")" = 1 ] && awk '/&& LSB_TYPES_OK\(LSBReal\)\) \{$/{a=NR} /%init\(LSBReal\);/{b=NR} END{exit !(a && b == a + 1)}' "$l"; then
    echo "PASS  wiring: %init(LSBReal) (and with it the alpha hook and the switch's note) only behind LSB_TYPES_OK(LSBReal)"
  else echo "FAIL  wiring: %init(LSBReal) not behind LSB_TYPES_OK(LSBReal)"; fi
  for g in MLStatusWatch MLPages MLSwitcher MLFloatWatch MLHint MLHintCTA MLHint17 MLHint17b; do
    if [ "$(grep -c "%init($g);" "$m")" -ge 1 ] && ! grep "%init($g);" "$m" | grep -vqF "ML_TYPES_OK($g)"; then echo "PASS  wiring: every %init($g) is behind ML_TYPES_OK($g)"; else echo "FAIL  wiring: a %init($g) without ML_TYPES_OK($g)"; fi
  done
  if [ "$(grep -c '%init(MLCore);' "$m")" = 1 ] && awk '/if \(!ML_TYPES_OK\(MLCore\)\) \{ gCoreRefused = YES; .*return YES; \}/{a=NR} /%init\(MLCore\);/{b=NR} END{exit !(a && b == a + 1)}' "$m" \
     && awk '/^static BOOL MLInstallWanted\(void\)/{f=1} f&&/if \(gCoreRefused\) return YES;/{x=1} f&&x&&/MLTableBuild\(&gTable\);/{print "ok"; exit}' "$m" | grep -q ok; then
    echo "PASS  wiring: the core goes in only behind its check; refused, nothing of Mac Lock Screen is installed in this SpringBoard life"
  else echo "FAIL  wiring: the core's %init is not behind ML_TYPES_OK(MLCore), or a refused core is tried again"; fi
  if awk '/^static BOOL MLPartTypesOK\(int p\)/{f=1} f&&/case kMLPartClock: return MLProminentClock\(\) \? ML_TYPES_OK\(MLClock17\) : ML_TYPES_OK\(MLClock15\);/{a=1} f&&/case kMLPartCards: return ML_TYPES_OK\(MLCards\);/{b=1} f&&/case kMLPartUser: return ML_TYPES_OK\(MLUser\);/{c=1} f&&/case kMLPartGroupNotifs: return ML_TYPES_OK\(MLGroupNotifs\);/{d=1} f&&/^}/{exit !(a&&b&&c&&d)}' "$m" \
     && awk '/if \(!MLPartTypesOK\(p\)\) \{ .*gInstallWhy\[p\] = kMLWhyNone; continue; \}/{a=NR} /switch \(p\) \{/{if (a && !b) b=NR} END{exit !(a && b > a)}' "$m"; then
    echo "PASS  wiring: a part's own groups (clock, cards, user, groupNotifs) go in only behind their checks, before the part's switch"
  else echo "FAIL  wiring: a part's group without its check"; fi
  if grep -qE 'setStatusBarAlpha:\(double\)' "$l" "$m"; then echo "FAIL  the test build's declaration (a double alpha) is still there"; else echo "PASS  no hook declares the alpha as a double"; fi
}
all() {   # $1 LockStatusBar.x, $2 MacLockScreen.x, $3 HookTypes.h, $4 dir: every check; status 0 = all pass
  mkdir -p "$4"; local rc=0 ht
  ht="$(cd "$(dirname "$3")" && pwd)/$(basename "$3")"
  clang -fobjc-arc -Wall -Wno-unused-function -U__OBJC_BOOL_IS_BOOL -D__OBJC_BOOL_IS_BOOL=1 -DHT_HEADER="\"$ht\"" -framework Foundation -framework CoreGraphics -o "$4/unit" test-hooktypes.m 2> "$4/cc0" || { cat "$4/cc0"; return 99; }
  [ -s "$4/cc0" ] && { echo "FAIL  warnings:"; cat "$4/cc0"; rc=1; }
  "$4/unit" || rc=1
  python3 -I hooktypes.py gen "$4/probe.m" "$1" "$2" || return 97
  clang -fobjc-arc -Wall -Wno-unused-function -U__OBJC_BOOL_IS_BOOL -D__OBJC_BOOL_IS_BOOL=1 -DHT_HEADER="\"$ht\"" -framework Foundation -framework CoreGraphics -o "$4/probe" "$4/probe.m" 2> "$4/cc" || { cat "$4/cc"; return 99; }
  [ -s "$4/cc" ] && { echo "FAIL  probe warnings:"; cat "$4/cc"; rc=1; }
  "$4/probe" > "$4/types.txt" || { cat "$4/types.txt"; return 98; }
  python3 -I hooktypes.py check "$4/types.txt" "$DATA" "$1" "$2" --guarded "$1=$GLSB" --guarded "$2=$GMLS" --unread-ok LSBGeneric || rc=1
  wiring "$1" "$2" > "$4/wiring.txt"; cat "$4/wiring.txt"; grep -q '^FAIL' "$4/wiring.txt" && rc=1
  return $rc
}
rc=0
all "$LSB" "$MLS" "$HT" "$W/real" || rc=1
# the MSHookMessageEx hooks 1.8.9 added or changed (F51's hovered edge, GitHub #20's Stage Manager gates) check their methods' types themselves
# (statusbar/SMEngineAPI.h DMSMSigOfMethod): the types they check for are iPadOS's on every version that has the method
echo "== F51 and #20's own checks"
python3 -I - "$DATA" ../statusbar/MSBDInputRouter.x "$W/m04view.x" ../statusbar/StatusBar.x "$W/m08view.x" <<'PY' || rc=1
import sys
sys.path.insert(0, ".")
from hooktypes import bare
data = sys.argv[1]
real = {}
for line in open(data):
    if line.strip() and not line.startswith("#"):
        p = line.rstrip("\n").split("\t")
        real.setdefault(p[1], []).append((p[0], bare(p[2])))
src = "".join(open(p).read() for p in sys.argv[2:])
fails = 0
for key, want, line in [
    ("-[SBFluidSwitcherItemContainer _updateForPointerHoveringOverEdge:]", "v@:Q", "DMSMExpect(@encode(void), @encode(unsigned long long), NULL)"),
    ("-[SBFluidSwitcherGestureManager _shouldBeginTapToBringItemContainerForwardGesture:]", "B@:@", "NSString *want = DMSMExpect(@encode(BOOL), @encode(id), NULL);"),
    ("-[SBFluidSwitcherGestureManager _shouldBeginClickDownToBringItemContainerForwardGesture:]", "B@:@", "NSString *want = DMSMExpect(@encode(BOOL), @encode(id), NULL);"),
    ("-[SBFluidSwitcherGestureManager _shouldBeginLiveWindowResizeGesture:]", "B@:@", "NSString *want = DMSMExpect(@encode(BOOL), @encode(id), NULL);"),
    ("-[SBFluidSwitcherGestureManager _shouldSceneResizeGesture:receiveTouch:]", "B@:@@", "DMSMExpect(@encode(BOOL), @encode(id), @encode(id), NULL)"),
    ("-[SBFluidSwitcherGestureManager _shouldTapToBringItemContainerForward:receiveTouch:]", "B@:@@", "DMSMExpect(@encode(BOOL), @encode(id), @encode(id), NULL)")]:
    rows = real.get(key, [])
    ok = bool(rows) and all(b == want for _, b in rows) and line in src
    if not ok:
        fails += 1
    print("%s  %s checks for %s: iPadOS's on %s" % ("PASS" if ok else "FAIL", key, want, ", ".join(v for v, _ in rows) or "no version"))
sys.exit(1 if fails else 0)
PY
# F50R: Group Notifications by App's hosts (macsettings/MacLockNotifHost.h). The 15-17 host's hooks (their own group, in their own file,
# checked with every other .x file below) go in only behind their check. The iPadOS 18 host (1.8.9.7) has no Logos hook: its two
# MSHookMessageEx hooks and its one call are the methods of its table (kHookSigs_MLNotifHost18), each with the types iPadOS 18.5 has, each
# hook function and its original written with those types, hooked once and called only after the table's check.
echo "== Group Notifications by App's hosts"
STK=${MSBD_TEST_STK:-../macsettings/MacLockNotifHostStack.x}; H18=${MSBD_TEST_H18:-../macsettings/MacLockNotifHost18.m}
hosts() {   # $1 MacLockNotifHostStack.x, $2 MacLockNotifHost18.m, $3 the type data: PASS / FAIL lines; status 0 = all pass
  python3 -I - "$1" "$2" "$3" <<'PY2'
import re, sys
sys.path.insert(0, ".")
from hooktypes import bare
stk, h18, data = open(sys.argv[1]).read(), open(sys.argv[2]).read(), sys.argv[3]
fails = 0
def say(ok, msg):
    global fails
    print(("PASS  " if ok else "FAIL  ") + msg)
    fails += 0 if ok else 1
inst = re.search(r"static void MLStackInstall\(void\) \{(.*?)\n\}", stk, re.S)
inst = inst.group(1) if inst else ""
say(stk.count("%init(MLNotifHostStack);") == 1 and re.search(r"if \(done \|\| !ML_STACK_TYPES_OK\(\)\) return;.*%init\(MLNotifHostStack\);", inst, re.S) is not None,
    "the 15-17 host's %init(MLNotifHostStack) only behind ML_STACK_TYPES_OK(), once")
av = re.search(r"static BOOL MLStackAvailable\(void\) \{(.*?)\n\}", stk, re.S)
say(av is not None and "ML_STACK_TYPES_OK()" in av.group(1), "the 15-17 host is available only with its hooks' types as written")
say(re.search(r"^\s*%(hook|group|init|ctor)", h18, re.M) is None, "the iPadOS 18 host has no Logos hook")
real = {}
for line in open(data):
    if line.strip() and not line.startswith("#"):
        p = line.rstrip("\n").split("\t")
        real.setdefault(p[1], {})[p[0]] = bare(p[2])
t = re.search(r"static const MSBDHookSig kHookSigs_MLNotifHost18\[\] = \{(.*?)\n\};", h18, re.S)
rows = re.findall(r'\{"(\w+)", "([^"]+)", "([^"]+)"\}', t.group(1)) if t else []
say(len(rows) == 3, "the iPadOS 18 host's table: %d methods" % len(rows))
for c, sel, ty in rows:
    have = real.get("-[%s %s]" % (c, sel), {})
    bad = [v for v, b in sorted(have.items()) if b != ty]
    say("18.5" in have and not bad, "-[%s %s] as %s: iPadOS's on %s%s" % (c, sel, ty, ", ".join(sorted(have)) or "no version",
        " (NOT on %s)" % ", ".join(bad) if bad else ""))
tab = {(c, sel): ty for c, sel, ty in rows}
C = {"void": "v", "UIEdgeInsets": "{dddd}", "CGRect": "{{dd}{dd}}", "id": "@", "SEL": ":", "BOOL": "B", "double": "d", "CGFloat": "d", "long long": "q"}
def enc(ret, args):   # a C function's or function pointer's types, as the runtime writes the method's (bare)
    out = C.get(ret.strip(), "?")
    for a in args.split(","):
        a = a.strip()
        k = a if a in C else a.rsplit(" ", 1)[0].strip()
        out += C.get(k, "?")
    return out
hooks = re.findall(r'MSHookMessageEx\(objc_getClass\("(\w+)"\), sel_registerName\("([^"]+)"\), \(IMP\)(\w+), \(IMP \*\)&(\w+)\);', h18)
say(len(hooks) == 2 and h18.count("MSHookMessageEx(") == 2, "two MSHookMessageEx hooks (%d)" % len(hooks))
for c, sel, fn, orig in hooks:
    f = re.search(r"^static (\w+) %s\(([^)]*)\) \{" % re.escape(fn), h18, re.M)
    o = re.search(r"^static (\w+) \(\*%s\)\(([^)]*)\);" % re.escape(orig), h18, re.M)
    fe, oe = (enc(f.group(1), f.group(2)) if f else "-"), (enc(o.group(1), o.group(2)) if o else "-")
    want = tab.get((c, sel))
    say(want is not None and fe == want and oe == want, "-[%s %s] hooked by %s, original %s: written as %s / %s, its table row %s" % (c, sel, fn, orig, fe, oe, want))
inst = re.search(r"static void ML18Install\(void\) \{(.*?)\n\}", h18, re.S)
inst = inst.group(1) if inst else ""
say(re.search(r"if \(done \|\| !ML18TypesOK\(\)\) return;\s*done = YES;", inst) is not None and inst.count("MSHookMessageEx(") == 2,
    "the iPadOS 18 host's hooks go in once, only behind its table's check")
calls = re.findall(r'\(\((\w+) \(\*\)\(([^)]*)\)\)objc_msgSend\)\((\w+), sel_registerName\("([^"]+)"\)\);', h18)
for ret, args, recv, sel in calls:
    rows_for = [ty for (c, s), ty in tab.items() if s == sel]
    say(len(rows_for) == 1 and enc(ret, args) == rows_for[0], "the call of %s typed %s, its table row %s" % (sel, enc(ret, args), rows_for or "none"))
say(len(calls) == 1, "one objc_msgSend call to a table method (%d)" % len(calls))
say(re.search(r'if \(!comb \|\| !comb\.isViewLoaded \|\| !ML18TypesOK\(\)\) return;\s*\(\(void \(\*\)\(id, SEL\)\)objc_msgSend\)\(comb, sel_registerName\("_updateListViewContentInset"\)\);', h18) is not None
    and re.search(r"static double ML18ListTop\(void\) \{[^}]*if \(!comb \|\| !ML18TypesOK\(\)\) return -1\.0;", h18, re.S) is not None,
    "the iPadOS 18 host calls iPadOS's methods only after its table's check")
used = set(re.findall(r'sel_registerName\("([^"]+)"\)', h18))
extra = sorted(u for u in used if u not in set(s for _, s in tab) | {"_stackView"})
say(not extra, "every selector the iPadOS 18 host names is in its table (the adjunct's _stackView checked where it is read)%s" % (": NOT " + ", ".join(extra) if extra else ""))
sys.exit(1 if fails else 0)
PY2
}
hosts "$STK" "$H18" "$DATA" > "$W/hosts.out" 2>&1 || rc=1
cat "$W/hosts.out"
hmut() {   # $1 name, $2 which (stk|h18|data), $3 old, $4 new: the copy must fail
  rm -rf "$W/hm"; mkdir -p "$W/hm"; cp "$STK" "$W/hm/s.x"; cp "$H18" "$W/hm/h.m"; cp "$DATA" "$W/hm/d.txt"
  local f; case $2 in stk) f="$W/hm/s.x";; h18) f="$W/hm/h.m";; data) f="$W/hm/d.txt";; esac
  python3 -I -c 'import sys; s=open(sys.argv[1]).read(); assert s.count(sys.argv[2]) >= 1; open(sys.argv[1], "w").write(s.replace(sys.argv[2], sys.argv[3], 1))' "$f" "$3" "$4" 2>/dev/null \
    || { echo "FAIL  made to fail ($1): the line to change is gone"; rc=1; return; }
  if hosts "$W/hm/s.x" "$W/hm/h.m" "$W/hm/d.txt" > "$W/hm/out" 2>&1; then echo "FAIL  made to fail ($1): the test still passes"; rc=1
  else echo "PASS  made to fail ($1): caught ($(grep '^FAIL' "$W/hm/out" | head -1 | cut -c7-150))"; fi
}
hmut "the 15-17 host's hooks in without their check" stk '    if (done || !ML_STACK_TYPES_OK()) return;' '    if (done) return;'
hmut "the 15-17 host available with its types unchecked" stk '        && ML_STACK_TYPES_OK();' ';'
hmut "a Logos hook in the iPadOS 18 host" h18 '// ---------------------------------------------------------------------------------------------------------------- the host' '%hook NCNotificationListView
%end'
hmut "a hooked method with types iPadOS does not have (the insets as two doubles)" h18 '{"CSCombinedListViewController", "_listViewDefaultContentInsets", "{dddd}@:"},' '{"CSCombinedListViewController", "_listViewDefaultContentInsets", "{dd}@:"},'
hmut "a called method missing from the table" h18 '    {"CSCombinedListViewController", "_updateListViewContentInset", "v@:"},
' ''
hmut "a hook function written with another answer (a CGRect)" h18 'static UIEdgeInsets h18Insets(id self, SEL _cmd) {' 'static CGRect h18Insets(id self, SEL _cmd) {'
hmut "an original written with another argument" h18 'static void (*o18Layout)(id, SEL);' 'static void (*o18Layout)(id, SEL, BOOL);'
hmut "the hooks made before the table is checked" h18 '    if (done || !ML18TypesOK()) return;' '    if (done) return;'
hmut "the update called before the table is checked" h18 '        if (!comb || !comb.isViewLoaded || !ML18TypesOK()) return;' '        if (!comb || !comb.isViewLoaded) return;'
hmut "a third hook outside the table" h18 '    g18Hooked = o18Insets != NULL && o18Layout != NULL;' '    MSHookMessageEx(objc_getClass("CSCombinedListViewController"), sel_registerName("viewDidLoad"), (IMP)h18Layout, (IMP *)&o18Layout);
    g18Hooked = o18Insets != NULL && o18Layout != NULL;'
hmut "iPadOS 18.5's own types changed under the table" data '18.5	-[CSCombinedListViewController _updateListViewContentInset]	v16@0:8' '18.5	-[CSCombinedListViewController _updateListViewContentInset]	B16@0:8'
hmut "the inherited layout method not read for 18.5" data '18.5	-[NCNotificationStructuredListViewController viewDidLayoutSubviews]	v16@0:8	inherited' '17.5.1	-[NCNotificationStructuredListViewController viewDidLayoutSubviews]	v16@0:8	inherited'

# 307: a web app's Delete App and Rename (statusbar/MSBDWebAppHome.m) hook with MSHookMessageEx after checking each method's types, and read
# SpringBoard's getters only in the shape they check; the Dock's label pass (MSBDWebAppDock.m) calls -[SBIconView _updateLabel] the same way.
echo "== web app icons' Delete App and Rename (307)"
WHM=${MSBD_TEST_WHM:-../statusbar/MSBDWebAppHome.m}; WDM=${MSBD_TEST_WDM:-../statusbar/MSBDWebAppDock.m}
whome() {   # $1 MSBDWebAppHome.m, $2 MSBDWebAppDock.m, $3 the type data: PASS / FAIL lines; status 0 = all pass
  python3 -I - "$1" "$2" "$3" <<'PY3'
import re, sys
sys.path.insert(0, ".")
from hooktypes import bare
src, dock, data = open(sys.argv[1]).read(), open(sys.argv[2]).read(), sys.argv[3]
VERS = ["15.6.1", "16.7.7", "17.5.1", "18.5"]
fails = 0
def say(ok, msg):
    global fails
    print(("PASS  " if ok else "FAIL  ") + msg)
    fails += 0 if ok else 1
real = {}
for line in open(data):
    if line.strip() and not line.startswith("#"):
        p = line.rstrip("\n").split("\t")
        real.setdefault(p[1], {})[p[0]] = p[2]
def asread(key, ty):   # the full types string, as the runtime reports it: the same on all four versions
    have = real.get(key, {})
    bad = [v for v in VERS if have.get(v) != ty]
    return not bad, "%s %s: %s" % (key, ty, "iPadOS's on all four" if not bad else "NOT iPadOS's on " + ", ".join(bad))
def body(text, head):
    m = re.search(re.escape(head) + r"(.*?)\n\}", text, re.S)
    return m.group(1) if m else ""
C = {"void": "v", "id": "@", "SEL": ":", "BOOL": "B", "unsigned long long": "Q", "NSString*": "@", "NSDictionary*": "@"}
def enc(ret, args):   # a C function's or function pointer's types (bare); a block is an object pointer
    out = C.get(ret.strip(), "?")
    for a in args.split(","):
        a = a.strip()
        k = a if a in C else (a[:a.rindex("*") + 1].replace(" ", "") if "*" in a else a.rsplit(" ", 1)[0].strip())
        out += C.get(k, "?")
    return out
def bare_abi(ty): return bare(ty).replace("@?", "@")
# the two hook helpers and the one shape check: the method's whole types string compared, the hook made only after it
say(re.search(r'static BOOL WHShape\(Method m, const char \*types\) \{ const char \*t = m \? method_getTypeEncoding\(m\) : NULL; return t && !strcmp\(t, types\); \}', src) is not None,
    "WHShape compares the method's whole types string")
hi, hc = body(src, "static BOOL WHHookInstance("), body(src, "static BOOL WHHookClass(")
say(re.search(r"if \(!c \|\| !WHShape\(class_getInstanceMethod\(c, sel_registerName\(sel\)\), types\)\) \{[^\n]*return NO; \}\s*MSHookMessageEx\(c, sel_registerName\(sel\), hook, orig\);", hi) is not None,
    "WHHookInstance hooks the instance method only after its types are checked")
say(re.search(r"if \(!c \|\| !WHShape\(class_getClassMethod\(c, sel_registerName\(sel\)\), types\)\) \{[^\n]*return NO; \}\s*MSHookMessageEx\(object_getClass\(c\), sel_registerName\(sel\), hook, orig\);", hc) is not None,
    "WHHookClass hooks the class method only after its types are checked")
say(src.count("MSHookMessageEx(") == 3 and src.count("extern void MSHookMessageEx(") <= 1, "no MSHookMessageEx outside the two helpers (%d)" % src.count("MSHookMessageEx("))
say(re.search(r"^\s*%(hook|group|init|ctor)", src, re.M) is None and "NSSelectorFromString" not in src and "performSelector" not in src and "valueForKey" not in src,
    "no Logos hook, no untyped call by name")
# every hook: its class's method as read on 15.6.1 to 18.5, its function and original written with those types
hooks = re.findall(r'WHHook(Instance|Class)\("(\w+)", "([^"]+)", "([^"]+)", \(IMP\)(\w+), \(IMP \*\)&(\w+)\)', src)
say(len(hooks) == 6 and src.count("WHHookInstance(\"") + src.count("WHHookClass(\"") == 6, "six hooks (%d)" % len(hooks))
for kind, c, sel, ty, fn, orig in hooks:
    key = "%s[%s %s]" % ("-" if kind == "Instance" else "+", c, sel)
    # (the App Library's pod icon view has no +activateShortcut:... of its own in the four IPSWs' symbols: class_getClassMethod finds SBIconView's)
    readkey = "+[SBIconView %s]" % sel if c == "SBHLibraryCategoryPodIconView" else key
    ok, msg = asread(readkey, ty)
    say(ok, "hook %s: %s" % (key, msg))
    f = re.search(r"^static ([\w ]+?) %s\(([^)]*)\) \{" % re.escape(fn), src, re.M)
    o = re.search(r"^static ([\w ]+?) \(\*%s\)\(([^)]*)\);" % re.escape(orig), src, re.M)
    fe, oe = (enc(f.group(1), f.group(2)) if f else "-"), (enc(o.group(1), o.group(2)) if o else "-")
    say(fe == bare_abi(ty) and oe == bare_abi(ty), "%s hooked by %s, original %s: written as %s / %s, iPadOS's %s" % (key, fn, orig, fe, oe, bare_abi(ty)))
start = body(src, "static void WHStart(void) {")
pre = re.search(r"BOOL del = (.*?);\n", start, re.S)
pre = set(re.findall(r'WHShape\(class_getInstanceMethod\(objc_getClass\("(\w+)"\), sel_registerName\("([^"]+)"\)\), "([^"]+)"\)', pre.group(1))) if pre else set()
dl = re.search(r"if \(del\) \{\s*del = (.*?);\s*\}", start, re.S)
dl = set((c, s, t) for k, c, s, t, _, _ in re.findall(r'WHHook(Instance|Class)\("(\w+)", "([^"]+)", "([^"]+)", \(IMP\)(\w+), \(IMP \*\)&(\w+)\)', dl.group(1))) if dl else set()
say(len(dl) == 3 and pre == dl and start.index("BOOL del =") < start.index("if (del) {"),
    "Delete App's three hooks go in together, only after all three are checked (%d checked, %d hooked)" % (len(pre), len(dl)))
say(re.search(r'BOOL ren = WHHookInstance\("SBIconView", "applicationShortcutItems", [^;]*&& WHHookClass\("SBIconView", "activateShortcut:withBundleIdentifier:forIconView:"', start, re.S) is not None
    and re.search(r'if \(ren && objc_getClass\("SBHLibraryCategoryPodIconView"\)\)\s*WHHookClass\("SBHLibraryCategoryPodIconView"', start) is not None,
    "Rename's row and its tap go in together; the App Library's only with them")
# every getter and call read typed: the method as read, the call written with its types
CALLS = {"displayName": ["-[SBApplication displayName]"], "bundleIdentifier": ["-[FBSBundleInfo bundleIdentifier]", "-[SBApplication bundleIdentifier]"],
         "bundleURL": ["-[FBSBundleInfo bundleURL]"], "_appLibraryObserver": ["-[SBApplicationController _appLibraryObserver]"],
         "suspendCalloutsAssertionWithReason:": ["-[SBApplicationLibraryObserver suspendCalloutsAssertionWithReason:]"],
         "applicationWithBundleIdentifier:": ["-[SBApplicationController applicationWithBundleIdentifier:]"],
         "applicationBundleIdentifierForShortcuts": ["-[SBIconView applicationBundleIdentifierForShortcuts]"]}
typed = re.findall(r'WHTyped\([^"\n]*?, "([^"]+)", "([^"]+)"\)', src)
typed += re.findall(r'sel_registerName\("([^"]+)"\)\) : NULL;\s*(?:return |id \w+ = )WHShape\(\w+, "([^"]+)"\)', src)
say(len(typed) >= 8, "%d typed reads and calls" % len(typed))
wt = body(src, "static id WHTyped(id o, const char *sel, const char *types) {")
say("WHShape(m, types) ? ((id (*)(id, SEL))objc_msgSend)(o, sel_registerName(sel)) : nil;" in wt, "WHTyped calls a getter only in the shape it checks")
for sel, ty in typed:
    keys = CALLS.get(sel)
    if not keys:
        say(False, "%s read as %s: not one of the methods read from the IPSWs" % (sel, ty)); continue
    for k in keys:
        ok, msg = asread(k, ty)
        say(ok, "call %s" % msg)
for ret, args, sel in re.findall(r'\(\((\w+) \(\*\)\(([^)]*)\)\)objc_msgSend\)\(\w+, sel_registerName\("([^"]+)"\)', src):
    want = [ty for s, ty in typed if s == sel]
    say(bool(want) and all(enc(ret, args) == bare_abi(t) for t in want), "the call of %s written as %s, its check %s" % (sel, enc(ret, args), want or "none"))
for sel, ty in typed:
    if ty != "@16@0:8" and not re.search(r'objc_msgSend\)\(\w+, sel_registerName\("%s"\)' % re.escape(sel), src):
        say(False, "%s checked as %s but not called with those types" % (sel, ty))
named = set(re.findall(r'sel_registerName\("([^"]+)"\)', src)) | set(s for s, _ in typed)
known = set(CALLS) | set(s for _, _, s, _, _, _ in hooks)
say(named <= known, "every selector it names is hooked or read typed%s" % (": NOT " + ", ".join(sorted(named - known)) if named - known else ""))
# the Dock's label pass: -[SBIconView _updateLabel] only in its shape
vc = body(dock, "static BOOL WDVoidCall(id o, SEL s) {")
say('if (!t || strcmp(t, "v16@0:8")) return NO;' in vc and "((void (*)(id, SEL))objc_msgSend)(o, s);" in vc, "the Dock's void call checks v16@0:8 before calling")
ok, msg = asread("-[SBIconView _updateLabel]", "v16@0:8")
say(ok and 'WDVoidCall(v, NSSelectorFromString(@"_updateLabel"))' in dock, "label pass %s" % msg)
sys.exit(1 if fails else 0)
PY3
}
whome "$WHM" "$WDM" "$DATA" > "$W/whome.out" 2>&1 || rc=1
cat "$W/whome.out"
wmut() {   # $1 name, $2 which (home|dock|data), $3 old, $4 new: the copy must fail
  rm -rf "$W/wm"; mkdir -p "$W/wm"; cp "$WHM" "$W/wm/h.m"; cp "$WDM" "$W/wm/d.m"; cp "$DATA" "$W/wm/t.txt"
  local f; case $2 in home) f="$W/wm/h.m";; dock) f="$W/wm/d.m";; data) f="$W/wm/t.txt";; esac
  python3 -I -c 'import sys; s=open(sys.argv[1]).read(); assert s.count(sys.argv[2]) >= 1; open(sys.argv[1], "w").write(s.replace(sys.argv[2], sys.argv[3], 1))' "$f" "$3" "$4" 2>/dev/null \
    || { echo "FAIL  made to fail ($1): the line to change is gone"; rc=1; return; }
  if whome "$W/wm/h.m" "$W/wm/d.m" "$W/wm/t.txt" > "$W/wm/out" 2>&1; then echo "FAIL  made to fail ($1): the test still passes"; rc=1
  else echo "PASS  made to fail ($1): caught ($(grep '^FAIL' "$W/wm/out" | head -1 | cut -c7-150))"; fi
}
wmut "the uninstall request hooked with an int options" home '"v40@0:8@16Q24@?32", (IMP)WHRequest' '"v40@0:8@16i24@?28", (IMP)WHRequest'
wmut "the hook function written with another answer" home 'static unsigned long long WHCapability(id self, SEL _cmd) {' 'static BOOL WHCapability(id self, SEL _cmd) {'
wmut "an original written without the completion" home 'static void (*o_WHRequest)(id, SEL, id, unsigned long long, id);' 'static void (*o_WHRequest)(id, SEL, id, unsigned long long);'
wmut "a hook made before its types are checked" home '    if (!c || !WHShape(class_getInstanceMethod(c, sel_registerName(sel)), types)) { WHLog(@"-[%s %s] is not as read on 15.6.1-18.5: not hooked", cls, sel); return NO; }
    MSHookMessageEx(c, sel_registerName(sel), hook, orig);' '    if (!c) return NO;
    MSHookMessageEx(c, sel_registerName(sel), hook, orig);
    if (!WHShape(class_getInstanceMethod(c, sel_registerName(sel)), types)) { WHLog(@"-[%s %s] is not as read on 15.6.1-18.5: not hooked", cls, sel); return NO; }'
wmut "Delete App's capability hooked without the other two checked" home '        && WHShape(class_getInstanceMethod(objc_getClass("SBApplicationController"), sel_registerName("uninstallApplication:")), "v24@0:8@16");' ';'
wmut "a getter read without its check" home 'WHTyped(info, "bundleURL", "@16@0:8")' 'WHTyped(info, "bundleURLForUnknown", "@16@0:8")'
wmut "a call written with another argument" home '((id (*)(id, SEL, id))objc_msgSend)(c, sel_registerName("applicationWithBundleIdentifier:"), bundleID)' '((id (*)(id, SEL, BOOL))objc_msgSend)(c, sel_registerName("applicationWithBundleIdentifier:"), bundleID)'
wmut "the label call without its shape check" dock 'if (!t || strcmp(t, "v16@0:8")) return NO;' 'if (!t) return NO;'
wmut "iPadOS 16.7.7's uninstall request read with other types" data '16.7.7	-[SBApplicationController requestUninstallApplicationWithBundleIdentifier:options:withCompletion:]	v40@0:8@16Q24@?32' '16.7.7	-[SBApplicationController requestUninstallApplicationWithBundleIdentifier:options:withCompletion:]	v32@0:8@16@?24'
wmut "the App Library's tap hook without SBIconView's read" data '18.5	+[SBIconView activateShortcut:withBundleIdentifier:forIconView:]	v40@0:8@16@24@32' '18.5	+[SBIconView activateShortcutX:withBundleIdentifier:forIconView:]	v40@0:8@16@24@32'

echo "== made-to-fail copies"
mut() {   # $1 name, $2 which (l|m|h), then old / new pairs (each old must be there)
  rm -rf "$W/m"; mkdir -p "$W/m"
  local name="$1" src l="$LSB" m="$MLS" h="$HT"
  case "$2" in l) src="$LSB"; l="$W/m/$(basename "$LSB")";; m) src="$MLS"; m="$W/m/$(basename "$MLS")";; h) src="$HT"; h="$W/m/$(basename "$HT")";; esac
  shift 2
  python3 -I -c "
import sys
s = open(sys.argv[1]).read()
for i in range(3, len(sys.argv), 2):
    assert s.count(sys.argv[i]) >= 1, 'gone'
    s = s.replace(sys.argv[i], sys.argv[i + 1], 1)
open(sys.argv[2], 'w').write(s)" "$src" "$W/m/$(basename "$src")" "$@" 2>/dev/null \
    || { echo "FAIL  made to fail ($name): the line to change is gone"; rc=1; return; }
  set -- "$name"
  if all "$l" "$m" "$h" "$W/m/b" > "$W/m/out" 2>&1; then echo "FAIL  made to fail ($1): the test still passes"; rc=1; else echo "PASS  made to fail ($1): caught ($(grep -c '^FAIL' "$W/m/out") checks)"; fi
}
mut "the test build's declaration in Hide Status Bar on Lock Screen (a double alpha)" l '- (void)setStatusBarAlpha:(id)alpha style:(long long)style legibilitySettings:(id)ls {' '- (void)setStatusBarAlpha:(double)alpha style:(long long)style legibilitySettings:(id)ls {'
mut "the test build's declaration in Mac Lock Screen (a double alpha)" m '- (void)setStatusBarAlpha:(id)alpha style:(long long)style legibilitySettings:(id)ls {' '- (void)setStatusBarAlpha:(double)alpha style:(long long)style legibilitySettings:(id)ls {'
mut "the test build's declaration with its table written to match it (iPadOS's own types still catch it)" l '- (void)setStatusBarAlpha:(id)alpha style:(long long)style legibilitySettings:(id)ls {' '- (void)setStatusBarAlpha:(double)alpha style:(long long)style legibilitySettings:(id)ls {' \
  '{"SBDashBoardStatusBarController", "setStatusBarAlpha:style:legibilitySettings:", "v@:@q@"},' '{"SBDashBoardStatusBarController", "setStatusBarAlpha:style:legibilitySettings:", "v@:dq@"},'
mut "an int argument declared long long (-setInScreenOffMode:forAutoUnlock:fromUnlockSource:)" m '- (void)setInScreenOffMode:(BOOL)off forAutoUnlock:(BOOL)autoUnlock fromUnlockSource:(int)source {' '- (void)setInScreenOffMode:(BOOL)off forAutoUnlock:(BOOL)autoUnlock fromUnlockSource:(long long)source {'
mut "a table's types not the declaration's" m '{"SBDashBoardStatusBarController", "setStatusBarHidden:forReason:", "v@:B@"},' '{"SBDashBoardStatusBarController", "setStatusBarHidden:forReason:", "v@:q@"},'
mut "a hooked method missing from its group's table" m '    {"SBDashBoardStatusBarController", "setStatusBarHidden:forReason:", "v@:B@"},
' ''
mut "the alpha hook's %init without its check" l '&& LSB_TYPES_OK(LSBRealAlpha)) %init(LSBRealAlpha);' ') %init(LSBRealAlpha);'
mut "the status watch's %init without its check" m ' && ML_TYPES_OK(MLStatusWatch)) %init(MLStatusWatch);' ') %init(MLStatusWatch);'
mut "a part's groups without their check" m '        if (!MLPartTypesOK(p)) {' '        if (0 && !MLPartTypesOK(p)) {'
mut "a refused core tried again at each settings change" m '    if (gCoreRefused) return YES;
' ''
mut "a block argument not folded into an object" h '        if (ch == '"'"'?'"'"' && k > 0 && out[k - 1] == '"'"'@'"'"') continue;
' ''
mut "a missing method taken for a refusal" h '        if (!m) continue;   // (not there: Logos hooks nothing for it)' '        if (!m) return @"missing";'
mut "a declaration whose { is on the next line passed over" m '- (void)setStatusBarHidden:(BOOL)hidden forReason:(id)reason {' '- (void)setStatusBarHidden:(BOOL)hidden forReason:(id)reason
{'
mut "an array's length dropped" h '        if (ch >= '"'"'0'"'"' && ch <= '"'"'9'"'"' && !arrayLength) continue;' '        if (ch >= '"'"'0'"'"' && ch <= '"'"'9'"'"') continue;'
mut "offsets kept" h '        if (ch >= '"'"'0'"'"' && ch <= '"'"'9'"'"' && !arrayLength) continue;' ''

# 5. (1.8.9.3) every other .x file: each hook declaration (class methods too) compiled in a Mac Catalyst probe, so UIKit's types and our own
#    structs read as on the iPad, against iPadOS 15.6.1 / 16.7.7 / 17.5.1 / 18.5's own types (hooktypes-ipados.txt). Another tweak's classes
#    (hooktypes-thirdparty.txt: Aerial, Zetsu, MilkyWay) and the methods not read yet (hooktypes-unread.txt) are SKIPs; that list only
#    shrinks: an entry read now or hooked nowhere fails, and a new hook whose method is not read fails. MSBD_TEST_ROOT: another tree.
echo "== every other .x file"
AR=$(cd "${MSBD_TEST_ROOT:-..}" && pwd)
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk); FWK="$SDK/System/iOSSupport/System/Library/Frameworks"
xfiles() { (cd "$1" && find . \( -name '*.x' -o -name '*.xm' \) -not -path './.theos/*' -not -path './packages/*' -not -path './tools/*' | sed 's|^\./||' \
  | grep -v -x -e 'macsettings/LockStatusBar.x' -e 'macsettings/MacLockScreen.x' | sort); }
allx() {   # $1 tree, $2 dir: the check; status 0 = all pass
  local r=$1 d=$2 files
  mkdir -p "$d"; files=$(xfiles "$r")
  (cd "$r" && python3 -I tools/hooktypes.py gen --plus "$d/all.m" $files) || return 97
  clang -target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FWK" -F "$FWK" -L"$SDK/System/iOSSupport/usr/lib" -fobjc-arc -Wall \
        -Wno-unused-function -U__OBJC_BOOL_IS_BOOL -D__OBJC_BOOL_IS_BOOL=1 -DHT_UIKIT=1 -DHT_HEADER="\"$r/common/HookTypes.h\"" \
        -framework UIKit -framework QuartzCore -framework AVFoundation -o "$d/all" "$d/all.m" 2> "$d/cca" || { cat "$d/cca"; return 99; }
  [ -s "$d/cca" ] && { echo "FAIL  probe warnings:"; cat "$d/cca"; return 1; }
  "$d/all" > "$d/alltypes.txt" || { cat "$d/alltypes.txt"; return 98; }
  (cd "$r" && python3 -I tools/hooktypes.py check "$d/alltypes.txt" tools/hooktypes-ipados.txt $files --third-party tools/hooktypes-thirdparty.txt \
     --unread tools/hooktypes-unread.txt)
}
t0=$(date +%s)
allx "$AR" "$W/allreal" > "$W/allreal.out"; arc=$?
echo "$(grep -c '^PASS' "$W/allreal.out") hook declarations as iPadOS types them, $(grep -c '^SKIP' "$W/allreal.out") skipped (other tweaks' classes, not read yet), $(( $(date +%s) - t0 )) s"
grep '^FAIL' "$W/allreal.out"
if [ $arc = 0 ]; then echo "PASS  every other .x file: each hook declared with iPadOS's types where they are read"; else echo "FAIL  every other .x file (status $arc)"; rc=1; fi
amut() {   # $1 name, $2 file (in the tree), then old / new pairs (each old must be there): a copy of the tree's hooks with one change, must fail
  local name="$1" f="$2" d="$W/am"
  rm -rf "$d"; mkdir -p "$d/t/tools" "$d/t/common"
  (cd "$AR" && xfiles . | while read -r x; do mkdir -p "$d/t/$(dirname "$x")"; cp "$x" "$d/t/$x"; done)
  cp "$AR/tools/hooktypes.py" "$AR"/tools/hooktypes-*.txt "$d/t/tools/"; cp "$AR/common/HookTypes.h" "$d/t/common/"
  shift 2
  python3 -I -c "
import sys
s = open(sys.argv[1]).read()
for i in range(2, len(sys.argv), 2):
    assert s.count(sys.argv[i]) >= 1, 'gone'
    s = s.replace(sys.argv[i], sys.argv[i + 1], 1)
open(sys.argv[1], 'w').write(s)" "$d/t/$f" "$@" 2>/dev/null || { echo "FAIL  made to fail ($name): the line to change is gone"; rc=1; return; }
  if allx "$d/t" "$d/b" > "$d/out" 2>&1; then echo "FAIL  made to fail ($name): the test still passes"; rc=1
  else echo "PASS  made to fail ($name): caught ($(grep '^FAIL' "$d/out" | head -1 | cut -c7-150))"; fi
}
amut "an int argument declared long long (MSBDLegacyEngines.x, -lockUIFromSource:withOptions:)" statusbar/MSBDLegacyEngines.x '- (void)lockUIFromSource:(int)source withOptions:(id)options {' '- (void)lockUIFromSource:(long long)source withOptions:(id)options {'
amut "a long long argument declared int (MSBDLegacyEngines.x, -setInterfaceOrientation:)" statusbar/MSBDLegacyEngines.x '- (void)setInterfaceOrientation:(long long)o {' '- (void)setInterfaceOrientation:(int)o {'
m04f() { (cd "$AR" && grep -l -F -e "$1" statusbar/MSBDMenuBar.x $(grep -l -F '#import "MSBDMenuBarInternal.h"' statusbar/*.x) 2>/dev/null | head -1); }   # (the menu bar module's file with that line: 1.8.9.8 split MSBDMenuBar.x)
amut "a BOOL argument declared id (MSBDMenuBar.x, -setRingerMuted:)" "$(m04f '- (void)setRingerMuted:(BOOL)muted {')" '- (void)setRingerMuted:(BOOL)muted {' '- (void)setRingerMuted:(id)muted {'
amut "an object argument declared double (MSBDMenuBar.x, -[_UIStatusBarStringView setText:])" "$(m04f '- (void)setText:(NSString *)text {')" '- (void)setText:(NSString *)text {' '- (void)setText:(double)text {'
amut "a BOOL argument declared int (Dock.x, -setRecentsEnabled:)" dock/Dock.x '- (void)setRecentsEnabled:(BOOL)enabled {' '- (void)setRecentsEnabled:(int)enabled {'
amut "a double answer declared float (Dock.x, -platterVerticalMargin)" dock/Dock.x '- (CGFloat)platterVerticalMargin {' '- (float)platterVerticalMargin {'
amut "a struct pointer declared id (Dock.x, -getMetrics:forBounds:)" dock/Dock.x '- (void)getMetrics:(DMDockMetrics *)m forBounds:(CGRect)bounds {' '- (void)getMetrics:(id)m forBounds:(CGRect)bounds {'
amut "a new hook whose method is not read (Dock.x)" dock/Dock.x '- (CGFloat)platterVerticalMargin {' '- (void)msbdNotAMethod:(id)x { %orig; }
- (CGFloat)platterVerticalMargin {'
amut "an entry of the not-read list that nothing hooks" tools/hooktypes-unread.txt '# -[Class selector]' '-[SBNoSuchClass noSuchMethod:]	(test)
# -[Class selector]'
amut "another tweak's class taken off its list (Aerial)" tools/hooktypes-thirdparty.txt 'AerialStage	' 'NotAerialStage	'
[ $rc = 0 ] && echo "test-hooktypes: all pass" || echo "test-hooktypes: FAILED"
exit $rc
