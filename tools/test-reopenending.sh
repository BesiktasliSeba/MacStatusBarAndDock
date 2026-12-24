#!/bin/bash
# test-reopenending.sh -- an app quit and opened again at once with Aerial (1.9.5; SpringBoard's "Must be invalidated before deallocating", iPadOS 15.6.1):
# the open waits until the old process's end is over. The same with Stage Manager, Zetsu and without a window engine, where such a tap was lost. Runs the shipped functions, cut out of their sources, on a clock of its own
# (test-reopenending.m), then made-to-fail copies of them, then the places they are called from.
# SRC=<folder with statusbar/ and common/>: another copy of the sources (the one before the repair: it must fail).
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "${W:?}"' EXIT
SRC=${SRC:-..}
cut_and_build() {   # $1: sources, $2: folder
  mkdir -p "$2"
  python3 -I - "$1" "$2/cut.h" <<'PY'
import re, sys
root, out = sys.argv[1:3]
def text(f): return open(f"{root}/statusbar/{f}", encoding="utf-8").read().split("\n")
def fn(lines, name, need=True):
    for i, l in enumerate(lines):
        if re.match(r"[A-Za-z_].*\b%s\(" % name, l) and "{" in l:
            if l.count("{") == l.count("}"): return [l]
            for j in range(i + 1, len(lines)):
                if lines[j].startswith("}"): return lines[i:j + 1]
    if need: sys.exit("test-reopenending: %s not found" % name)
    return []
def var(lines, name, need=True):
    for l in lines:
        if re.match(r"static .*\b%s\b.*;" % name, l) and "(" not in l.split(";")[0].replace("(nonatomic)", ""): return [l]
    if need: sys.exit("test-reopenending: %s not found" % name)
    return []
fq, su, le, am, wc, sp = text("MSBDForceQuit.x"), text("MSBDSystemUtilities.m"), text("MSBDLegacyEngines.x"), text("MSBDAppMenusHost.x"), text("MSBDWindowCore.x"), text("MSBDStagePlacement.x")
def asks(lines):   # (the line that keeps an open for the end of the quit, in a function too long to cut whole)
    return [l for l in lines if "MSBDMemoryHoldLaunch(" in l]
def group(lines, name):   # (a %group of hooks, whole; nothing: it is not there, or nothing installs it without an engine)
    if "%%group %s" % name not in lines: return []
    i = lines.index("%%group %s" % name); body = fn(lines, "DMTryHookWindowLaunch")
    calls = [n for n, l in enumerate(body) if l.strip() == "DMHookQuitTapHold();"]; engine = [n for n, l in enumerate(body) if "DMActiveEngine() == DMEngineNone" in l]
    return lines[i:lines.index("%end", lines.index("%end", i) + 1)] if calls and engine and calls[0] < engine[0] else []
hold = any("MSBDMemoryHoldOpen(" in l for l in su)
o = ["#define MSBD_INTERNAL static __attribute__((unused))", "#define MSBD_WINDOW_CORE_SHARED static"]
if hold: o += ["#define HAVE_HOLD 1", "static void MSBDMemoryForgetHeldOpen(NSString *bid);"]
o += var(fq, "gAppQuitAt") + fn(fq, "DMAppQuitRecently") + var(fq, "gQuitInstancePid") + var(fq, "gAppsQuitting")
if hold: o += var(fq, "gAppEnding") + fn(fq, "DMAppEndingPid") + fn(fq, "DMNoteAppEnding") + fn(fq, "DMAppIsEnding") + fn(fq, "DMAppEndOver")
for n in ("DMQuitOpenedAgain", "DMQuitNoteInstance", "DMQuitActsOn", "DMNoteAppQuitting"): o += fn(fq, n)
o += var(su, "gMemRelaunchWaiting")
if hold: o += var(su, "gMemOpenHeld")
o += fn(su, "DMMemEngineWindowLeft") + fn(su, "DMMemRelaunchStep") + fn(su, "DMMemRelaunchTick") + fn(su, "DMMemRelaunchBegin")
if hold: o += fn(su, "MSBDMemoryHoldOpen") + fn(su, "MSBDMemoryOpenIsHeld") + fn(su, "MSBDMemoryLaunchWaits", need=False) + fn(su, "MSBDMemoryHoldLaunch", need=False) + fn(su, "MSBDMemoryForgetHeldOpen")
x = fn(su, "DMMemMonNoteAppExit")   # (its first part: what an end does for a kept open; the rest is the memory monitor's history)
end = [i for i, l in enumerate(x) if "BOOL wasUserOpened" in l]
if len(end) != 1: sys.exit("test-reopenending: DMMemMonNoteAppExit is not as expected")
if hold: o += fn(su, "DMMemEndSettled", need=False) + fn(su, "DMMemEndHeard")
o += x[:end[0]] + ["}", "static void DMLaunchIntoTile(NSString *bundleID, CGRect frame);"]
o += fn(le, "DMAerialTrigger")
if any("if (!stage || [objc_getAssociatedObject(stage, kStageClosingKey) boolValue] || MSBDWin_DMAppIsEnding(bundleID)) return NO;" in l for l in fn(le, "DMSurfaceWindowForApp")): o.insert(0, "#define SURFACE_ASKS_END 1")
if any("if (!zw || [objc_getAssociatedObject(zw, kStageClosingKey) boolValue] || MSBDMemoryLaunchWaits(bundleID)) return NO;" in l for l in fn(le, "DMSurfaceWindowForApp")): o.insert(0, "#define ZETSU_SURFACE_ASKS_END 1")
if hold: o += fn(le, "DMAerialHoldsTap")
# (three long functions: only the line each asks with, then what it goes on to, a stand-in)
o += ["static void DMZetsuLaunch(NSString *bundleID) {"] + asks(fn(le, "DMZetsuLaunch")) + ["    ZetsuAsk(bundleID);", "}"]
o += ["static BOOL DMSMAddToStage(NSString *bundle, UIView *from) {"] + asks(fn(sp, "DMSMAddToStage")) + ["    SpringBoardsTap(bundle);", "    return YES;", "}"]
o += ["static void ActivateFromIcon(NSString *bundleID, id icon) {"] + asks(group(wc, "QuitTapHold")) + ["    SpringBoardsTap(bundleID);", "}"]
o += fn(am, "DMLaunchIntoTile") + fn(am, "DMWindowedLaunch") + fn(wc, "DMDeliverURLToWindow") + fn(wc, "DMDeliverActionsToWindow")
open(out, "w", encoding="utf-8").write("\n".join(o) + "\n")
PY
  clang -fobjc-arc -O1 -Wall -Werror -Wno-unused-function -Wno-unused-variable -Wno-nullability-completeness -I"$2" -I"$1/tools" -framework Foundation -framework CoreGraphics \
    -include "$1/common/QuitPurge.h" -o "$2/t" test-reopenending.m
}
cut_and_build "$SRC" "$W/now"
"$W/now/t"

# The net's own half (AerialSceneHostNet), tested alone on this Mac's own UIKit (Mac Catalyst): the view UIKit draws an app's picture in, freed without
# being invalidated, ends the process with iPadOS's very words; with the shipped hook's body in place it does not.
LE=$SRC/statusbar/MSBDLegacyEngines.x
net_build() {   # $1: MSBDLegacyEngines.x, $2: folder. rc 3: no Mac Catalyst here
  mkdir -p "$2"
  awk '/^%group AerialSceneHostNet$/ {g=1} g && /^- \(void\)dealloc \{$/ {p=1; next} p && /^}$/ {exit} p' "$1" | sed 's/%orig;/o_dealloc(self, _cmd);/' > "$2/net-body.h"
  grep -q 'o_dealloc(self, _cmd);' "$2/net-body.h" || { echo "FAIL  the net's hook is not in $1"; return 1; }
  local sdk; sdk=$(xcrun --sdk macosx --show-sdk-path 2>/dev/null) || return 3
  [ -d "$sdk/System/iOSSupport/System/Library/Frameworks/UIKit.framework" ] || return 3
  clang -fobjc-arc -O1 -Wall -Werror -target "$(uname -m)-apple-ios15.0-macabi" -isysroot "$sdk" -iframework "$sdk/System/iOSSupport/System/Library/Frameworks" -I"$2" \
    -framework UIKit -framework Foundation -o "$2/net" test-reopenending-net.m
}
net_run() { perl -e 'alarm 30; exec @ARGV' "$W/$1/net" "$2" > "$W/$1/$2.log" 2>&1; }
r=0; net_build "$LE" "$W/net" || r=$?
if [ $r = 0 ] && net_run net class; then
  if net_run net plain; then echo "FAIL  UIKit's view freed without being invalidated ends nothing here: the row proves nothing"; exit 1; fi
  /usr/bin/grep -q "ended: Must be invalidated before deallocating" "$W/net/plain.log" || { echo "FAIL  another end than iPadOS's:"; tail -5 "$W/net/plain.log"; exit 1; }
  net_run net hooked && /usr/bin/grep -q "freed, invalidated first: 1" "$W/net/hooked.log" || { echo "FAIL  with the net:"; tail -5 "$W/net/hooked.log"; exit 1; }
  net_run net valid && /usr/bin/grep -q "freed, invalidated first: 0" "$W/net/valid.log" || { echo "FAIL  a view that was invalidated is touched by the net:"; tail -5 "$W/net/valid.log"; exit 1; }
  net_run net off && { echo "FAIL  /tmp/msb-nohostnet does not switch the net off"; exit 1; }
  echo "PASS  the net on UIKit's own view: without it 'Must be invalidated before deallocating', with it freed; one invalidated before is left alone; its switch"
  NET=1
elif [ $r = 0 ] || [ $r = 3 ]; then echo "SKIP  the net on UIKit's own view: no Mac Catalyst, or not this view, on this Mac"; NET=0
else exit 1; fi

# Where they are called from
FQ=$SRC/statusbar/MSBDForceQuit.x; AM=$SRC/statusbar/MSBDAppMenusHost.x
want() { [ "$(grep -c -F -- "$2" "$1")" = "$3" ] || { echo "FAIL  site: '$2' is not $3 times in ${1##*/}"; exit 1; }; }
want "$LE" 'triggerAerialForBundle:withFrame:"), bundleID, frame);' 1                      # one place asks Aerial for a window ...
grep -A3 '^static void DMAerialTrigger(NSString \*bundleID, CGRect frame) {$' "$LE" | grep -q 'if (MSBDMemoryHoldOpen(bundleID, ' || { echo "FAIL  site: it does not ask first"; exit 1; }
awk '/^- \(void\)_handleTap \{$/ {t=1} t && /if \(DMAerialHoldsTap\(bundleID\)\)/ {h=NR} t && /^    %orig;$/ {ok = h && NR == h + 2; exit} END {exit !ok}' "$LE" || { echo "FAIL  site: a tap Aerial opens itself is not asked for last, before Aerial has it"; exit 1; }
want "$LE" '%init(AerialSceneHostNet);' 1
awk '/^- \(void\)_handleTap \{$/ {t=1} t && /^        if \(MSBDMemoryOpenIsHeld\(bundleID\)\) \{/ {h=NR} t && /DMThirdWindowSides\(/ {ok = h && NR == h + 2; exit} END {exit !ok}' "$LE" || { echo "FAIL  site: a second tap is asked for its side again"; exit 1; }
grep -B1 -F '%init(AerialSceneHostNet);' "$LE" | grep -q 'if (gAerialFlavor == 5 && \[objc_getClass("_UISceneLayerHostContainerView") instancesRespondToSelector:@selector(invalidate)\]) {' || { echo "FAIL  site: the net's %init"; exit 1; }
names() { sed -n 's/^\(typedef \)\{0,1\}enum { \(DMEngineNone = 0,[^}]*[^ }]\) }.*/\2/p' "$1"; }              # (the engines have the same numbers in MSBDSystemUtilities.m, which has them by hand)
[ -n "$(names "$SRC/statusbar/MSBDWindowCore.h")" ] && [ "$(names "$SRC/statusbar/MSBDWindowCore.h")" = "$(names "$SRC/statusbar/MSBDSystemUtilities.m")" ] || { echo "FAIL  site: the engine names of MSBDSystemUtilities.m are not the shared ones"; exit 1; }
SP=$SRC/statusbar/MSBDStagePlacement.x; WC=$SRC/statusbar/MSBDWindowCore.x
[ "$(cat "$SRC"/statusbar/*.x "$SRC"/statusbar/*.m | grep -c 'MSBDMemoryHoldLaunch(')" = 4 ] || { echo "FAIL  site: the other engines' opens do not ask at their three places"; exit 1; }
awk '/BOOL DMSMAddToStage\(NSString \*bundle, UIView \*from\) \{/ {t=1} t && /if \(MSBDMemoryHoldLaunch\(bundle, / {h=NR} t && /DMSMFitSlots|DMSMTurnForgetOpening\(bundle\)/ {ok = h && NR == h + 1; exit} END {exit !ok}' "$SP" || { echo "FAIL  site: Stage Manager's tap does not ask before it reads the stage"; exit 1; }
awk '/^static void DMZetsuLaunch\(NSString \*bundleID\) \{/ {t=1} t && /if \(MSBDMemoryHoldLaunch\(bundleID, / {h=NR} t && /DMAppNeedsFullScreen\(bundleID\)/ {ok = h && NR == h + 1; exit} END {exit !ok}' "$LE" || { echo "FAIL  site: Zetsu's launch does not ask first"; exit 1; }
awk '/^%group QuitTapHold$/ {t=1} t && /if \(icon && MSBDMemoryHoldLaunch\(bundleID, / {h=NR} t && /^    %orig;$/ {ok = h && NR == h + 1; exit} END {exit !ok}' "$WC" || { echo "FAIL  site: an icon's tap is not asked for last, before SpringBoard has it"; exit 1; }
want "$WC" '    %init(QuitTapHold);' 1
awk '/^static void DMTryHookWindowLaunch\(int attempt\) \{$/ {t=1} t && /^    DMHookQuitTapHold\(\);$/ {h=NR} t && /DMActiveEngine\(\) == DMEngineNone/ {ok = h && NR == h + 1; exit} END {exit !ok}' "$WC" || { echo "FAIL  site: without a window engine nothing installs the hook that asks for an icon's tap"; exit 1; }
echo "PASS  site checks: one door to Aerial's windows, the icon's own tap, the net for Aerial 5 only; the three places of the other engines"

# Made to fail: each copy must be caught
[ "$SRC" = .. ] || exit 0
mut() {   # folder, file, old line part, new
  mkdir -p "$1/statusbar" "$1/common"
  cp ../common/QuitPurge.h "$1/common/"; for f in MSBDForceQuit.x MSBDSystemUtilities.m MSBDLegacyEngines.x MSBDAppMenusHost.x MSBDWindowCore.x MSBDStagePlacement.x; do cp "../statusbar/$f" "$1/statusbar/"; done
  python3 -I - "$1/$2" "$3" "$4" <<'PY'
import sys
p, a, b = sys.argv[1:4]; s = open(p, encoding="utf-8").read()
if s.count(a) != 1: sys.exit("FAIL  the copy cannot be made: %d x %s" % (s.count(a), a))
open(p, "w", encoding="utf-8").write(s.replace(a, b))
PY
}
one() {   # number, what, file, old, new: writes its line to $W/m$1.out
  local d="$W/m$1"
  if ! mut "$d" "$3" "$4" "$5" 2>&1 || ! cut_and_build "$d" "$d/b" 2>&1; then echo "FAIL  the copy '$2' does not build"; return; fi
  if "$d/b/t" quick > "$d/log" 2>&1; then echo "FAIL  not caught: $2"; else echo "PASS  caught: $2 ($(grep -c '^FAIL' "$d/log") rows)"; fi
}
n=0
m() { n=$((n + 1)); one $n "$@" > "$W/m$n.out" & [ $((n % 2)) = 1 ] || wait; }
m "the open never waits" common/QuitPurge.h 'return pidNow == endingPid || pidNow == 0;' 'return (void)pidNow, false;'
m "opened as soon as the end is heard, before the engine had its turn" common/QuitPurge.h 'return pidNow == endingPid || pidNow == 0;' 'return pidNow == endingPid;'
m "waits for ever for a process that does not end" common/QuitPurge.h ' || sentAgo >= kMSBDEndGiveUpS' ''
m "waits although the end is over" statusbar/MSBDSystemUtilities.m '    DMAppEndOver(bid, ending);
    if (relaunch' '    if (relaunch'
m "Aerial is asked without a look" statusbar/MSBDLegacyEngines.x 'if (MSBDMemoryHoldOpen(bundleID, ^{ DMLaunchIntoTile(bundleID, frame); })) return;' ''
m "a tap on the icon does not wait" statusbar/MSBDLegacyEngines.x 'return MSBDMemoryHoldOpen(bundleID, ^{' 'return 0 && MSBDMemoryHoldOpen(bundleID, ^{'
m "clicked again: full screen beside its window" statusbar/MSBDAppMenusHost.x 'if (MSBDMemoryOpenIsHeld(bundleID)) return YES;' ''
m "quit again while its open waits: opened all the same" statusbar/MSBDForceQuit.x '    MSBDMemoryForgetHeldOpen(bundleID);   // (quit again' '    // (quit again'
m "a later quit runs an old open" statusbar/MSBDForceQuit.x 'if (DMAppEndingPid(bundleID) != pid) MSBDMemoryForgetHeldOpen(bundleID);' ''
m "the App Switcher's swipe up is not seen" statusbar/MSBDForceQuit.x ' DMNoteAppEnding(b, DMAppPid(b)); };' ' };'
m "our own quit is not seen before its kill" statusbar/MSBDForceQuit.x '    DMNoteAppEnding(bundleID, DMAppPid(bundleID));
' ''
m "a click on the window that is going does nothing" statusbar/MSBDLegacyEngines.x ' || MSBDWin_DMAppIsEnding(bundleID)) return NO;' ') return NO;'
m "quit again while the old window is slow: opens by itself" statusbar/MSBDSystemUtilities.m '    if (gMemOpenHeld[bid]) [gMemRelaunchWaiting removeObjectForKey:bid];
' ''
m "tapped again while the old window is slow: opened twice" statusbar/MSBDSystemUtilities.m ' && !waitsForWindow)' ')'
m "a click during Relaunch's wait for the old window: opened twice" statusbar/MSBDSystemUtilities.m 'waitsForWindow = gMemRelaunchWaiting[bid] != nil;' 'waitsForWindow = gMemOpenHeld[bid] && gMemRelaunchWaiting[bid];'
m "the end is over while Aerial still lets the old window go: clicks lost" statusbar/MSBDSystemUtilities.m 'if (!relaunch && ending && !gMemOpenHeld[bid]' 'if (0 && !relaunch && ending && !gMemOpenHeld[bid]'
m "opened, quit and opened within 4 s: full screen" statusbar/MSBDForceQuit.x '    [gWindowLaunchUntil removeObjectForKey:bundleID];' '    // removed'
m "a link goes to the process that ends" statusbar/MSBDWindowCore.x ' || MSBDMemoryOpenIsHeld(bundleID)) {   // (a fresh launch' ') {   // (a fresh launch'
m "a Spotlight result goes to the process that ends" statusbar/MSBDWindowCore.x ' || MSBDMemoryOpenIsHeld(bundleID)) {   // (a window coming up' ') {   // (a window coming up'
m "Relaunch's open instead of the kept one: full screen" statusbar/MSBDSystemUtilities.m 'if (held) { DMPrewarmQuitClear(bid); held(); return; }' '(void)held;'
m "Stage Manager: a tap while the quit ends is lost" statusbar/MSBDStagePlacement.x '    if (MSBDMemoryHoldLaunch(bundle, ' '    if (0 && MSBDMemoryHoldLaunch(bundle, '
m "Stage Manager: the kept tap opens full screen, not on the stage" statusbar/MSBDStagePlacement.x '^{ if (!DMSMAddToStage(bundle, from)) DMOpenApp(bundle); })) return YES;' '^{ DMOpenApp(bundle); })) return YES;'
m "no engine: a tap while the quit ends is lost" statusbar/MSBDWindowCore.x '    if (icon && MSBDMemoryHoldLaunch(' '    if (0 && icon && MSBDMemoryHoldLaunch('
m "no engine: the hook is only installed with one" statusbar/MSBDWindowCore.x '    DMHookQuitTapHold();
    if (DMActiveEngine() == DMEngineNone) {' '    if (DMActiveEngine() != DMEngineNone) DMHookQuitTapHold();
    if (DMActiveEngine() == DMEngineNone) {'
m "Zetsu is asked while the quit ends" statusbar/MSBDLegacyEngines.x '    if (MSBDMemoryHoldLaunch(bundleID, ' '    if (0 && MSBDMemoryHoldLaunch(bundleID, '
m "Zetsu: a click on the window that is going does nothing" statusbar/MSBDLegacyEngines.x ' || MSBDMemoryLaunchWaits(bundleID)) return NO;' ') return NO;'
m "Zetsu still lets the old window go: clicks lost" statusbar/MSBDSystemUtilities.m 'DMAppIsEnding(bid) && DMActiveEngine() != DMEngineMilkyWay && DMMemEngineWindowLeft(bid)' 'DMAppIsEnding(bid) && DMActiveEngine() == DMEngineAerial && DMMemEngineWindowLeft(bid)'
m "MilkyWay4 waits too" statusbar/MSBDSystemUtilities.m '!bid.length || DMActiveEngine() == DMEngineMilkyWay || ' '!bid.length || '
m "the debug switch of the other engines does nothing" statusbar/MSBDSystemUtilities.m ' || DMTestFlag("/tmp/msb-nolaunchwait")' ''
wait
for i in $(seq 1 $n); do cat "$W/m$i.out"; done
! grep -q FAIL "$W"/m[0-9]*.out || exit 1
[ "$(cat "$W"/m[0-9]*.out | grep -c '^PASS  caught: ')" = $n ]
if [ $NET = 1 ]; then
  mut "$W/m" statusbar/MSBDLegacyEngines.x '        @try { [(id)self performSelector:@selector(invalidate)]; } @catch (id e) {}
    }
    %orig;' '    }
    %orig;'
  net_build "$W/m/statusbar/MSBDLegacyEngines.x" "$W/netm"
  if net_run netm hooked; then echo "FAIL  not caught: the net does not invalidate"; exit 1; fi; echo "PASS  caught: the net does not invalidate"
fi
echo "test-reopenending: ALL PASS"
