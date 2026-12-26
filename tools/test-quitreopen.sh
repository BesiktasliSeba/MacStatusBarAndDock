#!/bin/bash
# test-quitreopen.sh -- an app quit and opened again just after stays open, and the app beside it is never ended (1.9.5; iPadOS 16.6, the TV's desktop).
# Runs the shipped functions, cut out of their sources, on a clock of its own (test-quitreopen.m), then made-to-fail copies of them.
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
        if re.match(r"[A-Za-z_][^{]*\b%s\(" % name, l) and "{" in l:
            if l.count("{") == l.count("}"): return [l]
            for j in range(i + 1, len(lines)):
                if lines[j].startswith("}"): return lines[i:j + 1]
    if need: sys.exit("test-quitreopen: %s not found" % name)
    return []
def var(lines, name, need=True):
    for l in lines:
        if re.match(r"static .*\b%s\b.*;" % name, l) and "(" not in l.split(";")[0]: return [l]
    if need: sys.exit("test-quitreopen: %s not found" % name)
    return []
def part(lines, first, last):   # (whole lines, from the one that starts with first to the one before last)
    i = [n for n, l in enumerate(lines) if l.startswith(first)]
    if len(i) != 1: sys.exit("test-quitreopen: %d x %s" % (len(i), first))
    j = next(n for n in range(i[0], len(lines)) if lines[n] == last)
    return lines[i[0]:j]
fq, su, wc, sp, sm = text("MSBDForceQuit.x"), text("MSBDSystemUtilities.m"), text("MSBDWindowCore.x"), text("MSBDStagePlacement.x"), text("MSBDStageModel.x")
o = []
since = fn(fq, "DMQuitReopenedSince", need=False)
if since: o += ["#define HAVE_SINCE 1", "#define MSBDWin_DMQuitReopenedSince DMQuitReopenedSince"]
o += ["#define MSBDWin_DMQuitOpenedAgain DMQuitOpenedAgain", "#define MSBDStage_DMSMIsEntity DMSMIsEntity", "static void MSBDMemoryForgetHeldOpen(NSString *bid);"]
o += var(fq, "gQuitInstancePid") + var(fq, "gQuitReopenedAt", need=False) + since + var(fq, "gAppEnding") + var(fq, "gQuitPurgeUntil") + var(fq, "gQuitGoesOn", need=False)
for n in ("DMQuitOpenedAgain", "DMAppEndingPid", "DMNoteAppEnding", "DMAppIsEnding", "DMAppEndOver", "DMQuitNoteInstance", "DMQuitActsOn", "DMQuitLayoutContainsBundle", "DMQuitPurgeSwitcherItems"): o += fn(fq, n)
o += ["static void LatePurge(NSString *b) { DMQuitPurgeSwitcherItems(gSW, b); }"]
o += ["static void TheKill(NSString *bundleID, BOOL sm) {"] + part(fq, "    void (^kill)(void) = ^{", "    if (windowed) {") + ["    kill();", "}"]
o += [l for l in fq if l.startswith("static void (*o_DMSwitcherTransitionDidEndPurge)")] + fn(fq, "DMSwitcherTransitionDidEndPurge")
o += var(su, "gMemRelaunchWaiting") + var(su, "gMemOpenHeld")
o += fn(su, "DMMemLastWindowStillGoes", need=False)
for n in ("DMMemEngineWindowLeft", "DMMemRelaunchStep", "DMMemRelaunchTick", "MSBDMemoryOpenIsHeld", "MSBDMemoryHoldOpen", "MSBDMemoryLaunchWaits", "MSBDMemoryHoldLaunch", "MSBDMemoryForgetHeldOpen", "DMMemEndSettled", "DMMemEndHeard"): o += fn(su, n)
# the TV's last window, and the iPad's (a block of a long function)
o += fn(sm, "DMSMTVTakeOut") + fn(sm, "DMSMTVEmptyFirst")
act = fn(sm, "DMSMWindowActionAs"); t = next(n for n, l in enumerate(act) if l.startswith("        void (^takeOut)(BOOL) = ^(BOOL homeEnded) {"))
o += ["static void (^IPadTakeOut(id closing, NSString *wk))(BOOL) {", "    id action = nil, vc = nil;"] + (act[t - 1:t] if "CACurrentMediaTime()" in act[t - 1] else [])
o += act[t:next(n for n in range(t, len(act)) if act[n] == "        };") + 1] + ["    return takeOut;", "}"]
# the tap that is added to the stage: from the web engine's check to the turn's records; what comes after is SpringBoard's
add = fn(sp, "DMSMAddToStage"); a = next(n for n, l in enumerate(add) if "if (MSBDWebAppEngineBlocksOpen(bundle)) return YES;" in l); b = next(n for n, l in enumerate(add) if "DMSMTurnForgetOpening(bundle);" in l)
o += ["static BOOL DMSMAddToStage(NSString *bundle, id from) {"] + add[a + 1:b] + ["    AddedToStage(bundle);", "    return YES;", "}", "static void AddToStage(NSString *b) { DMSMAddToStage(b, nil); }"]
# the two hooks that are there with every engine and with none
i = wc.index("%group QuitTapHold"); g = wc[i:next(n for n in range(i, len(wc)) if wc[n] == "%end" and wc[n + 1] == "%end")]
def body(head, orig):
    k = [n for n, l in enumerate(g) if l.startswith(head)]
    return [l.replace("%orig;", orig) for l in g[k[0] + 1:next(n for n in range(k[0], len(g)) if g[n] == "}")]] if k else []
b = body("- (void)activateApplication:", "SpringBoardsLaunch(bundleID);")
o += ["#define DMIconTapAgain(ctl, app, icon, location, settings, actions) ^{ MSBDOpenApp(bundleID); }"]   # (the iPad's own tap; one on another display is test-reopenending's)
o += ["static void ActivateFromIcon(NSString *app, id icon) {"] + [l.replace("[app bundleIdentifier]", "app") for l in b] + ["}"]
o += fn(wc, "DMQuitEndsAtTransition", need=False) + ["static void Finalize(id self) {"] + body("- (void)finalize {", ";") + ["}"]
open(out, "w", encoding="utf-8").write("\n".join(o) + "\n")
PY
  clang -fobjc-arc -O1 -Wall -Werror -Wno-unused-function -Wno-unused-variable -Wno-nullability-completeness -Wno-arc-performSelector-leaks -I"$2" -I"$1/tools" -framework Foundation \
    -o "$2/t" test-quitreopen.m
}
cut_and_build "$SRC" "$W/now"
r=0; "$W/now/t" || r=1
[ $r = 0 ] || exit 1

# Made to fail: each copy must be caught. A copy without the first net must still pass the second net's own rows, and the other way round
[ "$SRC" = .. ] || exit 0
mut() {   # folder, then file, old, new, ...
  local d=$1; shift
  mkdir -p "$d/statusbar" "$d/common"
  cp ../common/QuitPurge.h ../common/CommandKey.h "$d/common/"; for f in MSBDForceQuit.x MSBDSystemUtilities.m MSBDWindowCore.x MSBDStagePlacement.x MSBDStageModel.x; do cp "../statusbar/$f" "$d/statusbar/"; done
  python3 -I - "$d/statusbar" "$@" <<'PY'
import sys
d, rest = sys.argv[1], sys.argv[2:]
for i in range(0, len(rest), 3):
    p, a, b = d + "/" + rest[i], rest[i + 1], rest[i + 2]; s = open(p, encoding="utf-8").read()
    if s.count(a) != 1: sys.exit("FAIL  the copy cannot be made: %d x %s" % (s.count(a), a))
    open(p, "w", encoding="utf-8").write(s.replace(a, b))
PY
}
one() {   # folder, what, "": caught by any row / "net2": the second net's rows pass all the same, then file, old, new, ...
  local d=$1 what=$2 net=$3; shift 3
  mut "$d" "$@" 2>&1 && cut_and_build "$d" "$d/b" 2>&1 || { echo "FAIL  the copy '$what' does not build"; return; }
  if "$d/b/t" > "$d/log" 2>&1; then echo "FAIL  not caught: $what"; return; fi
  /usr/bin/grep -q '^test-quitreopen: ' "$d/log" || { echo "FAIL  the copy '$what' did not run to its end"; tail -3 "$d/log"; return; }
  if [ -n "$net" ]; then "$d/b/t" net2 > "$d/net" 2>&1 || { echo "FAIL  $what: the second net alone does not hold"; cat "$d/net"; return; }; fi
  echo "PASS  caught: $what ($(grep -c '^FAIL' "$d/log") rows)${net:+, and the second net alone keeps the neighbour}"
}
n=0
m() { n=$((n + 1)); one "$W/m$n" "$@" > "$W/m$n.out" & [ $((n % 2)) = 1 ] || wait; }   # (two at a time)
TAP='    MSBDWin_DMQuitOpenedAgain(bundle);   // (the tap'; ICON='    if (icon) MSBDWin_DMQuitOpenedAgain(bundleID);'; CTX='    DMQuitEndsAtTransition(self);'
m "a tap added to the stage does not end the quit" net2 MSBDStagePlacement.x "$TAP" '    // (the tap'
m "an icon SpringBoard launches does not end the quit" net2 MSBDWindowCore.x "$ICON" ''
m "a transition that names the app does not end the quit" net2 MSBDWindowCore.x "$CTX" ''
m "none of the three does" net2 MSBDStagePlacement.x "$TAP" '    // (the tap' MSBDWindowCore.x "$ICON" '' MSBDWindowCore.x "$CTX" ''
m "an app woken in the background ends the quit" "" MSBDWindowCore.x ' || ((BOOL (*)(id, SEL))objc_msgSend)(ctx, bg)) return;' ') return;'
m "the TV's last window is taken out although the app was opened again" "" MSBDStageModel.x 'if (!MSBDWin_DMQuitReopenedSince(DMSMKeyBundle(k), at)) DMSMTVTakeOut(' 'DMSMTVTakeOut('
m "the iPad's last window is taken out although the app was opened again" "" MSBDStageModel.x '            if (MSBDWin_DMQuitReopenedSince(DMSMKeyBundle(wk), at)) return;' ''
m "an open before this quit counts too" "" MSBDForceQuit.x 'if (!at || at.doubleValue < asked) return NO;' 'if (!at) return NO;'
m "a removal takes a card with another app" "" MSBDForceQuit.x '!MSBDQuitTakesFromCard(others)' '0 && others'
m "a removal takes nothing at all" "" MSBDForceQuit.x '!MSBDQuitTakesFromCard(others)' 'others >= 0'
wait
for i in $(seq 1 $n); do cat "$W/m$i.out"; done
[ "$(cat "$W"/m*.out | grep -c '^PASS  caught: ')" = "$n" ] || exit 1
echo "PASS  test-quitreopen ($n copies caught)"
