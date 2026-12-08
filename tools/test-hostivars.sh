#!/bin/bash
# test-hostivars.sh: Mac Lock Screen's host checks (MLHostTypes in macsettings/MacLockScreen.x) ask only for instance variables and methods
# that iPadOS 15.6.1, 16.7.7, 17.5.1 and 18.5 really have (tools/hostivars-ipados.txt, read from Apple's IPSWs).
# 3 Dec 2026 (1.8.9.5): on iPadOS 15.6.1, Group Notifications by App stood down at every start ("a class or method it draws with is missing on this
# iPadOS") because its check asked for a _stackView instance variable; on every iPadOS -[CSNotificationAdjunctListViewController _stackView]
# is a method and there is no such ivar. The source-text tests could not see it.
# 1. Every class_getInstanceVariable(objc_getClass("C"), "n") in MacLockScreen.x: n is an ivar of C on all four.
# 2. Every [objc_getClass("C") instancesRespondToSelector:...] inside MLHostTypes, for a class the table lists: a method of C on all four.
# 3. Group Notifications by App's host check asks for the _stackView method. 4. Made-to-fail copies: each must fail.
#    (F50R, 1.8.9.6: the part's check asks this iPadOS's host; the 15-17 host's own check, MLStackAvailable in macsettings/MacLockNotifHostStack.x,
#    is where the _stackView method is asked for: checks 2 and 3 read it there.)
# (The table also lists NCNotificationListSectionRevealHintView, whose _revealHintTitle label the strip hides as Axon does: check 1 covers it.)
# 5. The long-press sheet's two UIPopoverPresentationController methods (_setSoftAssertWhenNoSourceViewOrBarButtonItemSpecified: to be
#    presented with no place named, as Axon's; _setShouldHideArrow: where that is missing): the table lists both on all four, each asked first.
# MSBD_TEST_MLS: another copy of MacLockScreen.x; MSBD_TEST_STK: of MacLockNotifHostStack.x; MSBD_TEST_HIDATA: another copy of the table.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
MLS=${MSBD_TEST_MLS:-../macsettings/MacLockScreen.x}
STK=${MSBD_TEST_STK:-../macsettings/MacLockNotifHostStack.x}
DATA=${MSBD_TEST_HIDATA:-hostivars-ipados.txt}
checks() {   # $1 MacLockScreen.x, $2 the table, $3 MacLockNotifHostStack.x: PASS / FAIL lines; status 0 = all pass
  python3 -I - "$1" "$2" "$3" <<'PY'
import re, sys
src = open(sys.argv[1]).read()
stk = open(sys.argv[3]).read()
data, vers, classes = set(), set(), set()
for ln in open(sys.argv[2]):
    if ln.startswith("#") or not ln.strip():
        continue
    v, kind, c, n = ln.split()
    data.add((v, kind, c, n)); vers.add(v); classes.add(c)
fails = 0
def say(ok, msg):
    global fails
    print(("PASS  " if ok else "FAIL  ") + msg)
    fails += 0 if ok else 1
say(vers == {"15.6.1", "16.7.7", "17.5.1", "18.5"}, "the table has iPadOS 15.6.1, 16.7.7, 17.5.1 and 18.5 (%s)" % ", ".join(sorted(vers)))
for c in sorted(classes):
    say(all(any(d[0] == v and d[2] == c for d in data) for v in vers), "the table lists %s on every iPadOS" % c)
ivs = re.findall(r'class_getInstanceVariable\(objc_getClass\("(\w+)"\), "(\w+)"\)', src)
say(len(ivs) >= 2, "%d host ivar checks found" % len(ivs))
for c, n in ivs:
    if c not in classes:
        say(False, "ivar %s.%s: %s is not in the table (add the class to tools/hostivars-ipados.txt)" % (c, n, c))
        continue
    missing = [v for v in sorted(vers) if (v, "ivar", c, n) not in data]
    say(not missing, "ivar %s.%s on every iPadOS%s" % (c, n, " (NO SUCH IVAR on %s)" % ", ".join(missing) if missing else ""))
m = re.search(r"static BOOL MLHostTypes\(int p\) \{(.*?)\n\}", src, re.S)
body = m.group(1) if m else ""
say(bool(body), "MLHostTypes found")
ms = re.search(r"static BOOL MLStackAvailable\(void\) \{(.*?)\n\}", stk, re.S)
sbody = ms.group(1) if ms else ""
say(bool(sbody), "the 15-17 host's check (MLStackAvailable) found")
sels = re.findall(r'\[objc_getClass\("(\w+)"\) instancesRespondToSelector:(?:NSSelectorFromString\(@"([^"]+)"\)|@selector\(([^)]+)\))\]', body + sbody)
for c, s1, s2 in sels:
    s = s1 or s2
    if c not in classes:
        continue
    missing = [v for v in sorted(vers) if (v, "method", c, s) not in data]
    say(not missing, "method -[%s %s] on every iPadOS%s" % (c, s, " (NO SUCH METHOD on %s)" % ", ".join(missing) if missing else ""))
g = re.search(r"case kMLPartGroupNotifs:(.*?);", body, re.S)
g = g.group(1) if g else ""
say("gNotifHost != NULL && gNotifHost->available()" in g and "class_getInstanceVariable" not in g,
    "Group Notifications by App's check asks this iPadOS's host (MacLockNotifHost.h), no ivar")
say('[objc_getClass("CSNotificationAdjunctListViewController") instancesRespondToSelector:NSSelectorFromString(@"_stackView")]' in sbody
    and "class_getInstanceVariable" not in sbody, "the 15-17 host's check asks for the _stackView method, not an ivar")
for var in ("softAssert", "hideArrow"):
    m5 = re.search(r'SEL %s = NSSelectorFromString\(@"(\w+:)"\);' % var, src)
    sel5 = m5.group(1) if m5 else ""
    missing = [v for v in sorted(vers) if (v, "method", "UIPopoverPresentationController", sel5) not in data]
    say(bool(sel5) and not missing and ("[pop respondsToSelector:%s]" % var) in src,
        "the sheet's %s: -[UIPopoverPresentationController %s] on every iPadOS, asked first%s"
        % (var, sel5 or "?", " (NO SUCH METHOD on %s)" % ", ".join(missing) if sel5 and missing else ""))
sys.exit(1 if fails else 0)
PY
}
rc=0
checks "$MLS" "$DATA" "$STK" > "$W/out" 2>&1 || rc=1
cat "$W/out"
mut() {   # $1 name, $2 file (mls|data|stk), then pairs: text, replacement. The copy must fail.
  local name="$1" which="$2" f; shift 2
  cp "$MLS" "$W/m.x"; cp "$DATA" "$W/d.txt"; cp "$STK" "$W/s.x"
  case "$which" in mls) f="$W/m.x";; stk) f="$W/s.x";; *) f="$W/d.txt";; esac
  python3 -I -c "
import sys
s = open(sys.argv[1]).read()
for i in range(2, len(sys.argv), 2):
    assert s.count(sys.argv[i]) >= 1, 'gone'
    s = s.replace(sys.argv[i], sys.argv[i + 1])
open(sys.argv[1], 'w').write(s)" "$f" "$@" 2>/dev/null || { echo "FAIL  made to fail ($name): the text to change is gone"; rc=1; return; }
  if checks "$W/m.x" "$W/d.txt" "$W/s.x" > "$W/mout" 2>&1; then echo "FAIL  made to fail ($name): the test still passes"; rc=1
  else echo "PASS  made to fail ($name): caught ($(grep '^FAIL' "$W/mout" | head -1 | cut -c7-150))"; fi
}
mut "the older check again: a _stackView ivar" stk '[objc_getClass("CSNotificationAdjunctListViewController") instancesRespondToSelector:NSSelectorFromString(@"_stackView")]' 'class_getInstanceVariable(objc_getClass("CSNotificationAdjunctListViewController"), "_stackView") != NULL'
mut "a host ivar no iPadOS has" mls '"_fixedFooterView")' '"_fixedFooterViewX")'
mut "a host method no iPadOS has" stk 'NSSelectorFromString(@"_stackView")]' 'NSSelectorFromString(@"stackView")]'
mut "the part's check not asking the host" mls 'gNotifHost != NULL && gNotifHost->available()' 'gNotifHost != NULL'
mut "a host ivar of a class the table does not list" mls 'class_getInstanceVariable(objc_getClass("CSCoverSheetView"), "_backgroundView")' 'class_getInstanceVariable(objc_getClass("CSNoSuchView"), "_backgroundView")'
mut "an ivar one iPadOS lost (18.5 without _fixedFooterView)" data '18.5 ivar CSCoverSheetView _fixedFooterView
' ''
mut "the table without 16.7.7" data '16.7.7 ' 'x16.7.7 '
mut "the reveal hint's label under a name no iPadOS has" mls '"_revealHintTitle")' '"_revealHintLabel")'
mut "the sheet's arrow under a method name no iPadOS has" mls '@"_setShouldHideArrow:"' '@"_setHidesArrow:"'
mut "the sheet's arrow method called without asking first" mls '[pop respondsToSelector:hideArrow]' 'pop'
mut "the sheet's soft assert under a method name no iPadOS has" mls '@"_setSoftAssertWhenNoSourceViewOrBarButtonItemSpecified:"' '@"_setSoftAssertWhenNoSourceView:"'
mut "the sheet's soft assert called without asking first" mls '[pop respondsToSelector:softAssert]' 'pop'
[ $rc = 0 ] && echo "test-hostivars: all pass" || echo "test-hostivars: FAILED"
exit $rc
