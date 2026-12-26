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
sg = text("MSBDStageManager.x")
sd, xd, lr = text("MSBDStageDesktops.x"), text("Ext15Desktop.m"), text("SBLaunchRule.h")
fq, su, le, am, wc, sp = text("MSBDForceQuit.x"), text("MSBDSystemUtilities.m"), text("MSBDLegacyEngines.x"), text("MSBDAppMenusHost.x"), text("MSBDWindowCore.x"), text("MSBDStagePlacement.x")
def asks(lines):   # (the line that keeps an open for the end of the quit, in a function too long to cut whole)
    return [l.replace("DMIconTapAgain(self, app, icon, location, settings, actions)", "DMIconTapAgain([TapCtl new], [TapApp new], icon, nil, gTapOn, nil)") for l in lines if "MSBDMemoryHoldLaunch(" in l]
def group(lines, name):   # (a %group of hooks, whole; nothing: it is not there, or nothing installs it without an engine)
    if "%%group %s" % name not in lines: return []
    i = lines.index("%%group %s" % name); body = fn(lines, "DMTryHookWindowLaunch")
    calls = [n for n, l in enumerate(body) if l.strip() == "DMHookQuitTapHold();"]; engine = [n for n, l in enumerate(body) if "DMActiveEngine() == DMEngineNone" in l]
    return lines[i:lines.index("%end", lines.index("%end", i) + 1)] if calls and engine and calls[0] < engine[0] else []
hold = any("MSBDMemoryHoldOpen(" in l for l in su)
o = ['#include "SBLaunchRule.h"', "#define MSBD_INTERNAL static __attribute__((unused))", "#define MSBD_WINDOW_CORE_SHARED static", "#define MSBD_STAGE_MODULE_SHARED static"]
if hold: o += ["#define HAVE_HOLD 1", "static void MSBDMemoryForgetHeldOpen(NSString *bid);"]
o += var(fq, "gAppQuitAt") + var(fq, "gQuitReopenedAt", need=False) + fn(fq, "DMAppQuitRecently") + var(fq, "gQuitInstancePid") + var(fq, "gAppsQuitting")
if hold: o += var(fq, "gAppEnding") + fn(fq, "DMAppEndingPid") + fn(fq, "DMNoteAppEnding") + fn(fq, "DMAppIsEnding") + fn(fq, "DMAppEndOver")
o += var(fq, "gQuitGoesOn", need=False)
for n in ("DMQuitOpenedAgain", "DMQuitNoteInstance", "DMQuitActsOn", "DMNoteAppQuitting"): o += fn(fq, n)
o += fn(fq, "DMQuitNoteLeaving", need=False)
if fn(fq, "DMQuitNoteLeaving", need=False): o.insert(0, "#define HAVE_LEAVING 1")
if var(fq, "gQuitGoesOn", need=False): o.insert(0, "#define HAVE_GOESON 1")
fqb = fn(fq, "DMForceQuitBundle")   # (its own first lines: Guided Access, the menu it was chosen in, Stage Manager's strip; the rest of the quit is a stand-in)
a = next(i for i, l in enumerate(fqb) if l.startswith("    NSString *name = [kDMForceQuitName"))
waits = [l for l in fqb if l.startswith("    int asked = ") or "if (DMWaitForContextMenu(name, " in l or "if (DMSMStripHoldsBack(name, " in l]
if len(waits) != 3: sys.exit("test-reopenending: DMForceQuitBundle's waits are not as expected")
o += ["static dispatch_block_t MSBDMemoryQuitCalledOff(NSString *bid);", "static void DMWindowActionLeft(NSString *name);"] + [l for l in fq if l.startswith("#define kDMForceQuitName ")]
for n in ("DMQuitPutOff", "DMQuitGoesOn", "DMQuitCalledOff", "DMWindowActionLeft"): o += fn(fq, n)
o += var(sg, "gSMStripWaiting") + fn(sg, "DMSMStripWaitStep") + fn(sg, "DMSMStripHoldsBack")
o += ["static void DMForceQuitBundle(NSString *bundleID) {"] + fqb[a:next(i for i in range(a, len(fqb)) if fqb[i] == "    }") + 1] + waits + ["    QuitNow(bundleID);", "}"]
o += var(su, "gMemRelaunchWaiting")
if hold: o += var(su, "gMemOpenHeld")
o += ["#define MSBDWin_DMAppQuitRecently DMAppQuitRecently"] + var(sd, "gSMAfterTVEmpty") + fn(sd, "MSBDStage_DMSMTVEmptyAwaited", need=False) + fn(su, "DMMemLastWindowStillGoes", need=False)
o += fn(su, "DMMemEngineWindowLeft") + fn(su, "DMMemRelaunchStep") + fn(su, "DMMemRelaunchTick") + fn(su, "DMMemRelaunchLook", need=False) + fn(su, "DMMemRelaunchBegin")
if hold: o += fn(su, "MSBDMemoryHoldOpen") + fn(su, "MSBDMemoryOpenIsHeld") + fn(su, "MSBDMemoryLaunchWaits", need=False) + fn(su, "MSBDMemoryHoldLaunch", need=False) + fn(su, "MSBDMemoryQuitCalledOff") + fn(su, "MSBDMemoryForgetHeldOpen")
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
o += fn(sp, "DMSMTapAgain") + ["static BOOL DMSMAddToStage(NSString *bundle, UIView *from) {"] + asks(fn(sp, "DMSMAddToStage")) + ["    SpringBoardsTap(bundle);", "    return YES;", "}"]
again = fn(wc, "DMIconTapAgain", need=False); o += again
if again: o.insert(0, "#define HAVE_TAPAGAIN 1")
o += ["static void ActivateFromIcon(NSString *bundleID, id icon) {"] + asks(group(wc, "QuitTapHold")) + ["    SpringBoardsTap(bundleID);", "}"]
o += ["#define MSBD_EXT15 1"] + fn(am, "MSBDOpenLater") + ["#undef MSBD_EXT15"]
o += ["static void DMOpenApp(NSString *bundleID) {"] + asks(fn(am, "DMOpenApp")) + ["    OpenGoesOn(bundleID);", "}"]
i = wc.index("%group QuitOpenHold") if "%group QuitOpenHold" in wc and group(wc, "QuitTapHold") and any("%init(QuitOpenHold);" in l for l in fn(wc, "DMHookQuitTapHold")) else -1
kept = fn(wc, "DMOpenRequestKept", need=False)   # (a window engine's own hook asks it as well, whether or not the hook without an engine is installed)
if i >= 0 or kept:
    k = wc.index("@interface MSBDHeldAnswer : NSObject"); k2 = wc.index("@end", wc.index("@end", k) + 1)
    o += fn(wc, "DMOpenRequestWaits") + wc[k:k2 + 1] + kept
if i >= 0:
    body = wc[i + 3:wc.index("}", i)]
    o += ["static void OpenRequest(id request, id options, id settings, id origin, id result) {"]
    o += [re.sub(r"%orig(\(request, options, settings, origin, (\w+)\))?;", lambda m: "SpringBoardOpens(bundleID, %s);" % (m.group(2) or "result"), l) for l in body] + ["}"]
else: o += ["static void OpenRequest(id request, id options, id settings, id origin, id result) { SpringBoardOpens(request, result); }"]   # (as before)
o += ["static void XTVAddFwd(NSString *bundle) {"] + asks(fn(xd, "XTVAddFwd")) + ["    SpringBoardsTap(bundle);", "}"]
o += fn(am, "DMLaunchIntoTile") + fn(am, "DMWindowedLaunch") + fn(wc, "DMDeliverURLToWindow") + fn(wc, "DMDeliverActionsToWindow")
# (a window engine's own hook of the same request, whole: DMTryHookWindowLaunch installs it after the one above, so it is asked first)
o += ["#define MSBD_EXT15 1"] + fn(sg, "DMCallCompletion") + fn(sg, "DMOpenedAppRuns") + fn(sg, "DMAnswerOpenLook") + fn(sg, "DMAnswerOpenOnceRunning")
o += fn(xd, "XTVOpenRoute") + ["static " + l if l.startswith("int MSBExt15OpenRoute(") else l for l in fn(xd, "MSBExt15OpenRoute")] + fn(wc, "DMOpenOnTVDesktop")
o += ["static " + l if l.startswith("BOOL MSBExt15UserAction(") else l for l in fn(wc, "MSBExt15UserAction")]
k = wc.index("%group WindowLaunch"); k = next(j for j in range(k, len(wc)) if wc[j].startswith("- (void)_handleOpenApplicationRequest:"))
if not k < wc.index("%group QuitOpenHold") if "%group QuitOpenHold" in wc else False: sys.exit("test-reopenending: WindowLaunch's request hook is not found")
o += ["static void WindowLaunchRequest(id request, id options, id settings, id origin, id result) {"]
o += [re.sub(r"\(\(void \(\*\)\(id, SEL, id, id, id, id, id\)\)objc_msgSend\)\(self, _cmd, (request, options, settings, origin, \w+)\)", r"WindowLaunchRequest(\1)",
      l.replace("%orig;", "OpenRequest(request, options, settings, origin, result);")) for l in wc[k + 1:wc.index("}", k)]] + ["}", "#undef MSBD_EXT15"]
open(out, "w", encoding="utf-8").write("\n".join(o) + "\n")
PY
  clang -fobjc-arc -O1 -Wall -Werror -Wno-unused-function -Wno-unused-variable -Wno-nullability-completeness -I"$2" -I"$1/statusbar" -framework Foundation -framework CoreGraphics \
    -include "$1/common/QuitPurge.h" -o "$2/t" test-reopenending.m
}
NET=0
if [ -z "${REOPEN_COPY:-}" ]; then   # (REOPEN_COPY: only the made-to-fail copies with these words in their name)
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
[ "$(cat "$SRC"/statusbar/*.x "$SRC"/statusbar/*.m | grep -c 'MSBDMemoryHoldLaunch(')" = 8 ] || { echo "FAIL  site: the opens do not ask at their six places"; exit 1; }   # (one is the function, one its declaration in Ext15Desktop.m)
awk '/^static void DMOpenApp\(NSString \*bundleID\) \{/ {t=1} t && /MSBExt15AfterTVMenuOpen\(bundleID\);/ {v=NR} t && /MSBDMemoryHoldLaunch\(bundleID, / {h=NR} t && /^    DMNativeStepBackForOpen\(bundleID\);/ {ok = h && v > h && NR > v; exit} END {exit !ok}' "$AM" || { echo "FAIL  site: an open from Finder or a menu does not ask before the app in front steps back and the TV is told"; exit 1; }
awk '/^static void XTVAddFwd\(NSString \*bundle\) \{/ {t=1} t && /^    MSBDWin_DMQuitOpenedAgain\(bundle\);/ {q=NR} t && /MSBDMemoryHoldLaunch\(bundle, / {h=NR} t && /XTVBringBack\(bundle\)/ {ok = h && q == h + 1 && NR == q + 1; exit} END {exit !ok}' "$SRC/statusbar/Ext15Desktop.m" || { echo "FAIL  site: the iPadOS 15 TV's Dock does not ask first"; exit 1; }
awk '/BOOL DMSMAddToStage\(NSString \*bundle, UIView \*from\) \{/ {t=1} t && /if \(MSBDMemoryHoldLaunch\(bundle, / {h=NR} t && /MSBDWin_DMQuitOpenedAgain\(bundle\)/ {q=NR} t && /DMSMFitSlots|DMSMTurnForgetOpening\(bundle\)/ {ok = h && q == h + 1 && NR == q + 1; exit} END {exit !ok}' "$SP" || { echo "FAIL  site: Stage Manager's tap does not ask before it reads the stage"; exit 1; }
awk '/^static void DMZetsuLaunch\(NSString \*bundleID\) \{/ {t=1} t && /if \(MSBDMemoryHoldLaunch\(bundleID, / {h=NR} t && /DMAppNeedsFullScreen\(bundleID\)/ {ok = h && NR == h + 1; exit} END {exit !ok}' "$LE" || { echo "FAIL  site: Zetsu's launch does not ask first"; exit 1; }
awk '/^%group QuitTapHold$/ {t=1} t && /if \(icon && MSBDMemoryHoldLaunch\(bundleID, / {h=NR} t && /MSBDWin_DMQuitOpenedAgain\(bundleID\)/ {q=NR} t && /^    %orig;$/ {ok = h && q == h + 1 && NR == q + 1; exit} END {exit !ok}' "$WC" || { echo "FAIL  site: an icon's tap is not asked for last, before SpringBoard has it"; exit 1; }
want "$WC" '    %init(QuitTapHold);' 1
want "$WC" '        %init(QuitOpenHold);' 1
want "$LE" '    if (DM_EXT15 && !MSBDMemoryLaunchWaits(bundleID) && MSBExt15SurfaceOnTV(bundleID)) {' 1       # (a window that is going is not brought forward: on the iPadOS 15 TV ...
awk '/^static BOOL DMMSWLaunchSwitches\(NSString \*b\) \{$/ {t=1} t && /^    if \(MSBDMemoryLaunchWaits\(b\)\) return NO;/ {h=NR} t && /DMMSWAppWindows\(b\);$/ {ok = h && NR == h + 1; exit} END {exit !ok}' "$SRC/statusbar/MSBDMacSwitcher.m" || { echo "FAIL  site: nor on another desktop"; exit 1; }
want "$FQ" '{ DMQuitNoteLeaving(bundleID); return; }' 1                                    # (the quit that begins with the way off an extended display)
awk '/^static void DMTryHookWindowLaunch\(int attempt\) \{$/ {t=1} t && /^    DMHookQuitTapHold\(\);$/ {h=NR} t && /DMActiveEngine\(\) == DMEngineNone/ {ok = h && NR == h + 1; exit} END {exit !ok}' "$WC" || { echo "FAIL  site: without a window engine nothing installs the hook that asks for an icon's tap"; exit 1; }
echo "PASS  site checks: one door to Aerial's windows, the icon's own tap, the net for Aerial 5 only; the six places of the other opens"

fi
# Made to fail: each copy must be caught
[ "$SRC" = .. ] || exit 0
mut() {   # folder, file, old line part, new
  mkdir -p "$1/statusbar" "$1/common"
  cp ../common/QuitPurge.h ../common/CommandKey.h "$1/common/"; for f in MSBDForceQuit.x MSBDSystemUtilities.m MSBDLegacyEngines.x MSBDStageManager.x MSBDAppMenusHost.x MSBDWindowCore.x MSBDStagePlacement.x MSBDStageDesktops.x Ext15Desktop.m SBLaunchRule.h; do cp "../statusbar/$f" "$1/statusbar/"; done
  python3 -I - "$1/$2" "$3" "$4" <<'PY'
import sys
p, a, b = sys.argv[1:4]; s = open(p, encoding="utf-8").read()
if s.count(a) != 1: sys.exit("FAIL  the copy cannot be made: %d x %s" % (s.count(a), a))
open(p, "w", encoding="utf-8").write(s.replace(a, b))
PY
}
one() {   # number, what, file, old, new: writes its line to $W/m$1.out
  local d="$W/m$1"
  case "$2" in *"${REOPEN_COPY:-}"*) ;; *) return ;; esac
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
m "opened, quit and opened within 4 s: full screen" statusbar/MSBDForceQuit.x '    [gWindowLaunchUntil removeObjectForKey:bundleID];   // (the open before this quit' '    // (the open before this quit'
m "a link goes to the process that ends" statusbar/MSBDWindowCore.x ' || MSBDMemoryOpenIsHeld(bundleID)) {   // (a fresh launch' ') {   // (a fresh launch'
m "a Spotlight result goes to the process that ends" statusbar/MSBDWindowCore.x ' || MSBDMemoryOpenIsHeld(bundleID)) {   // (a window coming up' ') {   // (a window coming up'
m "Relaunch's open instead of the kept one: full screen" statusbar/MSBDSystemUtilities.m 'if (held) { DMPrewarmQuitClear(bid); held(); return; }' '(void)held;'
m "Stage Manager: a tap while the quit ends is lost" statusbar/MSBDStagePlacement.x '    if (MSBDMemoryHoldLaunch(bundle, ' '    if (0 && MSBDMemoryHoldLaunch(bundle, '
m "Stage Manager: the kept tap opens full screen, not on the stage" statusbar/MSBDStagePlacement.x '^{ DMSMTapAgain(bundle, from); })) return YES;' '^{ DMOpenApp(bundle); })) return YES;'
m "a tap in the TV's Dock is done again on the display in use" statusbar/MSBDStagePlacement.x '    if (there && there != [UIScreen mainScreen] && ' '    if (0 && there != [UIScreen mainScreen] && '
m "a tap on the iPad goes the TV's way too" statusbar/MSBDStagePlacement.x '    if (there && there != [UIScreen mainScreen] && ' '    if (there && '
m "the icon there is another app's by now and is tapped" statusbar/MSBDStagePlacement.x ' && [DMIconViewApp(from) isEqual:bundle]) {' ') {'
m "quit off another display: an open asked for on the way is lost" statusbar/MSBDForceQuit.x '    if ([gQuitGoesOn isEqualToString:bundleID]) return;' ''
m "quit again on its way off another display: opened all the same" statusbar/MSBDForceQuit.x 'if (![gQuitGoesOn isEqualToString:bundleID]) MSBDMemoryForgetHeldOpen(bundleID);' ''
m "Force Quit in an icon's menu: a tap before the menu has gone is lost" statusbar/MSBDForceQuit.x 'if (DMWaitForContextMenu(name, ^{ DMQuitGoesOn(bundleID, asked); })) { DMQuitPutOff(bundleID); return; }' 'if (DMWaitForContextMenu(name, ^{ DMQuitGoesOn(bundleID, asked); })) return;'
m "Force Quit in an icon's menu: the quit itself drops the kept tap" statusbar/MSBDForceQuit.x '    gQuitGoesOn = bundleID;
    DMForceQuitBundle' '    DMForceQuitBundle'
m "the debug switch of the menu's Force Quit does nothing" statusbar/MSBDForceQuit.x 'if (!DMTestFlag("/tmp/msb-noputoffhold")) DMQuitNoteLeaving' 'DMQuitNoteLeaving'
m "Stage Manager's strip holds the quit back: a tap meanwhile is lost" statusbar/MSBDForceQuit.x 'if (DMSMStripHoldsBack(name, ^{ DMQuitGoesOn(bundleID, asked); })) { DMQuitPutOff(bundleID); return; }' 'if (DMSMStripHoldsBack(name, ^{ DMQuitGoesOn(bundleID, asked); })) return;'
m "the strip stays: the app that was not quit cannot be opened" statusbar/MSBDStageManager.x ' MSBDWin_DMWindowActionLeft(what);' ''
m "Guided Access begins meanwhile: the app that was not quit cannot be opened" statusbar/MSBDForceQuit.x 'if ([gQuitGoesOn isEqualToString:bundleID]) DMQuitCalledOff(bundleID, NO);' ';'
m "a quit that was left: Relaunch still waits for its end" statusbar/MSBDSystemUtilities.m '    [gMemPendingRelaunch removeObjectsForKeys:@[bid, [@"quit|" stringByAppendingString:bid]]];
    return held;' '    return held;'
m "an app opened again before the menu had gone is ended by the old quit" statusbar/MSBDForceQuit.x 'if (asked >= 0 && now > 0 && now != asked) {' 'if (0 && now != asked) {'
m "another app's quit that goes on keeps this one's open" statusbar/MSBDForceQuit.x '    if ([gQuitGoesOn isEqualToString:bundleID]) return;' '    if (gQuitGoesOn) return;'
m "the TV's last window still goes: the kept tap finds it there and is lost" statusbar/MSBDSystemUtilities.m '    return DMMemLastWindowStillGoes(bid);
}' '    return NO;
}'
m "another app's last window on the TV holds this one up" statusbar/MSBDStageDesktops.x 'if (bundleID.length && [DMSMItemBundle(w[2]) isEqualToString:bundleID]) return YES;' 'if (w) return YES;'
m "a TV that never comes to its empty desktop holds the open until it is given up" statusbar/MSBDSystemUtilities.m 'return MSBDWin_DMAppQuitRecently(bid) && MSBDStage_DMSMTVEmptyAwaited(bid)' 'return MSBDStage_DMSMTVEmptyAwaited(bid)'
m "the debug switch of the TV's last window does nothing" statusbar/MSBDSystemUtilities.m ' && !DMTestFlag("/tmp/msb-notvemptyhold")' ''
m "Finder, a menu: an open while the quit ends is lost" statusbar/MSBDAppMenusHost.x '    if ([NSThread isMainThread] && MSBDMemoryHoldLaunch(' '    if (0 && MSBDMemoryHoldLaunch('
m "the iPadOS 15 TV's Dock: a click while the quit ends is lost" statusbar/Ext15Desktop.m '    if (MSBDMemoryHoldLaunch(bundle, ' '    if (0 && MSBDMemoryHoldLaunch(bundle, '
m "a link, Spotlight: an open while the quit ends is lost" statusbar/MSBDWindowCore.x '    if (MSBDMemoryHoldLaunch(bundleID, MSBDOpenLater(^{ open([held take]); }))) return YES;' ''
m "a window engine's own hook answers and puts away before the quit is over" statusbar/MSBDWindowCore.x '    if (DMOpenRequestKept(request, bundleID, options, origin, result, ^(id answer) {' '    if (0 && DMOpenRequestKept(request, bundleID, options, origin, result, ^(id answer) {'
m "without an engine's hook a link is lost" statusbar/MSBDWindowCore.x '    if (DMOpenRequestKept(request, bundleID, options, origin, result, open)) return;' '    (void)open;'
m "with a window engine nobody answers a kept link's sender" statusbar/MSBDWindowCore.x '(self, _cmd, request, options, settings, origin, answer);
        })) return;' '(self, _cmd, request, options, settings, origin, nil);
        })) return;'
m "the process that ends counts as the app that was asked for" statusbar/MSBDStageManager.x '    if (MSBDMemoryLaunchWaits(bundleID)) return NO;   // (quit a moment ago: that process' '    // (that process'
m "a link of an app on the iPadOS 15 TV brings the window that is going forward" statusbar/Ext15Desktop.m '*t = MSBDMemoryLaunchWaits(bundle) ? nil : gTVApps[bundle]' '*t = gTVApps[bundle]'
m "a link that is not opened after all: its sender waits for ever" statusbar/MSBDWindowCore.x '    if (answer) dispatch_async(dispatch_get_main_queue(), ^{ MSBDWebAppOpenResultRefuse(answer); });' '    (void)answer;'
m "a link that is opened: its sender hears a no as well" statusbar/MSBDWindowCore.x '    _answer = nil;
    return answer;' '    return answer;'
m "an app that never ends keeps a link's answer" statusbar/MSBDSystemUtilities.m 'if (k && gMemOpenHeld[bid] == k && !MSBDMemoryOpenIsHeld(bid)) [gMemOpenHeld removeObjectForKey:bid];' '(void)k;'
m "a link on the Lock Screen is kept" statusbar/MSBDWindowCore.x 'if (DMLockUp(DMSBManager("SBLockScreenManager")) || MSBDWebAppLinkTakes(' 'if (MSBDWebAppLinkTakes('
m "a link that goes to another app waits for this one" statusbar/MSBDWindowCore.x ' || MSBDWebAppLinkTakes(request, options, origin)) return NO;' ') return NO;'
m "a menu on the iPadOS 15 TV: the kept open comes up on the iPad" statusbar/MSBDAppMenusHost.x 'return ^{ MSBExt15TVMenuChoose(); open(); };' 'return open;'
m "a link, Spotlight: nobody answers its sender" statusbar/MSBDWindowCore.x '        %orig(request, options, settings, origin, answer);' '        %orig(request, options, settings, origin, nil);'
m "a launch in the background is kept and brings the app up" statusbar/MSBDWindowCore.x '    return !([suspended respondsToSelector:@selector(boolValue)] && [suspended boolValue]);' '    return YES;'
m "a background refresh is kept and brings the app up" statusbar/MSBDWindowCore.x '    if (MSBDOpenRequesterIsBackground(DMOriginName(origin).UTF8String)) return NO;
' ''
m "the debug switch of links does nothing" statusbar/MSBDWindowCore.x ' || DMTestFlag("/tmp/msb-nolinkhold")) return NO;' ') return NO;'
m "a tap on another display opens on the iPad" statusbar/MSBDWindowCore.x '    if (!tapped) return ^{ MSBDOpenApp(bundleID); };' '    return ^{ MSBDOpenApp(bundleID); };'
m "a tap on a display that has gone is lost" statusbar/MSBDWindowCore.x '        if (!s || ![[UIScreen screens] containsObject:s]) { MSBDOpenApp(bundleID); return; }' '        if (!s || ![[UIScreen screens] containsObject:s]) return;'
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
! grep -h FAIL "$W"/m[0-9]*.out || exit 1
[ -n "${REOPEN_COPY:-}" ] || [ "$(cat "$W"/m[0-9]*.out | grep -c '^PASS  caught: ')" = $n ]
if [ $NET = 1 ]; then
  mut "$W/m" statusbar/MSBDLegacyEngines.x '        @try { [(id)self performSelector:@selector(invalidate)]; } @catch (id e) {}
    }
    %orig;' '    }
    %orig;'
  net_build "$W/m/statusbar/MSBDLegacyEngines.x" "$W/netm"
  if net_run netm hooked; then echo "FAIL  not caught: the net does not invalidate"; exit 1; fi; echo "PASS  caught: the net does not invalidate"
fi
[ -z "${REOPEN_COPY:-}" ] || { [ "$(cat "$W"/m[0-9]*.out | grep -c '^PASS  caught: ')" -gt 0 ]; echo "test-reopenending: the chosen copies are caught, nothing else ran"; exit 0; }
echo "test-reopenending: ALL PASS"
