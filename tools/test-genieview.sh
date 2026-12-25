#!/bin/bash
# FEATURE: windows
# test-genieview.sh -- the Genie's drawing (statusbar/MSBDGenie.m, FB06 part B) on the Mac (Mac Catalyst), see test-genieview.m: a release and a DEBUG build;
# then where it is asked for: every engine's minimize and way back, our own windows, the external display, each before the Scale Effect and never in
# place of it; no row, no key. Then broken copies, each of which must FAIL.
cd "$(dirname "$0")" || exit 1
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
[ -d "$FW/UIKit.framework" ] || { echo "FAIL  no Mac Catalyst UIKit in $SDK"; exit 1; }
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-genieview.XXXXXX"); trap 'rm -rf "$W"' EXIT
fails=0
build() {   # tree, out, debug
    xcrun clang -target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -L"$SDK/System/iOSSupport/usr/lib" -DDEBUG=$3 -fobjc-arc -Wall -Wno-unused-function -Werror=implicit-function-declaration \
        -framework UIKit -framework CoreGraphics -framework QuartzCore -framework Metal -o "$2" "$1/tools/test-genieview.m"
}
for d in 0 1; do if ! build .. "$W/t$d" $d 2>"$W/cc"; then cat "$W/cc"; echo "FAIL  it does not build (DEBUG=$d)"; exit 1; fi; done
"$W/t0" > "$W/out0" 2>"$W/err0" & p0=$!
"$W/t1" > "$W/out1" 2>"$W/err1" & p1=$!
wait $p0 || fails=1; wait $p1 || fails=1
cat "$W/out0"; grep '^FAIL' "$W/out1"; tail -1 "$W/out1" | sed 's/^/DEBUG build: /'
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
L=../statusbar/MSBDLegacyEngines.x; M=../statusbar/MSBDStageModel.x; N=../statusbar/MSBDNativeWindowFinder.m; D=../statusbar/MSBDNativeWindowDisplay.h; K=../statusbar/MSBDWindowMinimize.x; P=../dock/dockmagnificationprefs/Resources/Root.plist
first_rule() {   # the crash map's first rule by name for each of these functions: the Genie's
    python3 -I -c '
import re, sys
r = [l.split(None, 3) for l in open("crashmap-rules.txt", encoding="utf-8") if l.startswith("sym MacStatusBarCore ")]
for n in sys.argv[1:]:
    t = [x[3].strip() for x in r if re.search(x[2], n)][:1]
    if t != ["genieMinimize"]: print(n, "->", t); sys.exit(1)' "$@"; }
fn() { awk -v s="$2" 'index($0, s) == 1 {f=1} f {print} f && /^}/ {exit}' "$1"; }
check "MilkyWay4, Aerial, Zetsu: asked before the Scale Effect, only for a flight into the Dock (not the Recent Windows Strip, not a fade), both ways" \
  "fn $L 'static void DMMinimizeAnimate(UIView *window, CGAffineTransform away, void (^done)(BOOL)) {' | awk '/DMGenieIn\\(window, done\\)\\) return;/{a=NR} /animateKeyframesWithDuration:0.36/{b=NR} END{exit !(a && b > a)}' && fn $L 'static void DMRestoreAnimate(UIView *window) {' | awk '/DMGenieOut\\(window\\)/{a=NR} /window.transform = from;/{b=NR} END{exit !(a && b > a)}' && fn $L 'static CGAffineTransform DMMinimizedTransform(UIView *window) {' | grep -qF 'if (CGRectIsNull(strip)) gFlightDockPlace = target;'"
check "Stage Manager: the flight in, the way back and the desktop's last window (before the Home Screen is asked for)" \
  "fn $M 'static void DMSMFlyToDock(' | awk '/MSBDGenieIn\\(box, target/{a=NR} /animateKeyframesWithDuration:0.36/{b=NR} END{exit !(a && b > a)}' && fn $M 'static void DMSMGrowFromDockSince(' | grep -qF 'if (!DMSMGrowsAsGenie(keep, to, target, root)) DMSMGrowAnimate(keep, to, 0.36, YES);' && awk '/        gSMHomeQuiet = DMSMFlyHomeAsGenie\\(wk\\);/{a=NR} /DMSMGoHomeForReal\\(@\"the desktop.s last window minimized\"\\);/{b=NR} END{exit !(a && b == a + 1)}' $M"
check "Stage Manager: a window on another display uses that display's Dock" "fn $M 'static void DMSMFlyToDock(' | grep -qF 'DMSMDockIconViewOn(bundle, on)' && fn $M 'static void DMSMGrowFromDockSince(' | grep -qF 'elsewhere ? DMSMDockPlaceOn(DMSMKeyBundle(key), on)'"
check "the iPad's own windows fly to the iPad's Dock, whatever stands on another display (1.9.5.2: the first Dock found was taken)" \
  "grep -qF 'DMSMDockIconViewFor(NSString *bundle) { return DMSMDockIconViewOn(bundle, [UIScreen mainScreen]); }' $M && grep -qF 'DMSMDockViewForTarget(void) { return DMSMDockViewOn([UIScreen mainScreen]); }' $M && [ \$(grep -cF 'if ((w.screen ?: [UIScreen mainScreen]) != on) continue;' $M) = 2 ] && ! grep -q 'DockIconViewOn(bundle, nil)\|DockViewOn(nil)' $M && fn $M 'static UIWindow *DMSMDockWindowForPictures(' | grep -qF '!= [UIScreen mainScreen] || !['"
check "Stage Manager: asked back while its picture still goes in: that picture ends before the other one starts, on both ways in" \
  "[ \$(fn $M 'static void DMSMFlyToDock(' | grep -c '&kSMMinBoxKey, way') = 1 ] && [ \$(fn $M '__attribute__((noinline)) static BOOL DMSMFlyHomeAsGenie(' | awk '/DMSMKeepMinPicture\\(key/{a=NR} /&kSMMinBoxKey, way/{b=NR} END{print (a && b > a)}') = 1 ] && fn $M 'static void DMSMGrowFromDockSince(' | awk '/if \\(goingIn.superview\\) \\{ MSBDGenieCut\\(goingIn\\); \\[goingIn removeFromSuperview\\]; \\}/{a=NR} /gSMGrowing\\[key\\] = keep;/{b=NR} END{exit !(a && b > a)}'"
check "the iPad turned in the middle of a flight: it ends there, for the engines' windows and for ours" \
  "fn ../statusbar/MSBDWindowState.x 'static void DMRelayoutForOrientation(CGSize oldSize, CGSize newSize) {' | awk '/for \\(UIView \\*s in \\[DMAerialStages\\(\\) copy\\]\\) MSBDGenieCut\\(s\\);/{a=NR} /s.frame = f;/&&!b{b=NR} END{exit !(a && b > a)}' && fn $N 'static void DMNativeLayoutForDesktop(BOOL log) {' | grep -qF 'if (log) MSBDGenieCut(w); DMNativeLayoutOneForDesktop(w, desk);'"
check "our own window closed or put away at once on its way: the flight ends first, so its end takes nothing from the next window" \
  "awk '/^- \\(void\\)close \\{\$/{f=1} f&&/MSBDGenieCut\\(self\\);/{a=NR} f&&/gNativeWindows removeObjectIdenticalTo:self/{b=NR} f&&/^}/{exit} END{exit !(a && b > a)}' $N && fn $N '- (void)dm_minimizeNow {' | awk '/MSBDGenieCut\\(self\\);/{a=NR} /self.hidden = YES;/{b=NR} END{exit !(a && b > a)}' && fn $D 'static BOOL MSBDDisplayWinMinimize(' | grep -qF 'if (now) MSBDGenieCut(w);'"
check "Stage Manager: the way back keeps one scale (FB06 part A's last flight with two)" "! fn $M 'static void DMSMGrowAnimate(' | grep -q 'sx, sy' && fn $M 'static void DMSMPictureFills(' | grep -qF 'CGAffineTransformMakeScale(s, s)'"
check "our own windows, on the iPad and on an external display" "[ \$(grep -c 'MSBDGenieIn(self, target' $N) = 1 ] && [ \$(grep -c 'MSBDGenieOut(self, target' $N) = 1 ] && grep -qF 'MSBDGenieIn(w, target, MSBDDockBottom' $D && grep -qF 'MSBDGenieOut(w, target, MSBDDockBottom' $D"
check "... there, shown again on its way in: turned round, and a flight is ended by its own way before the window's animations go" \
  "fn $D 'static BOOL MSBDDisplayWinShow(' > $W/show && grep -qF 'w.dm_wasMinimized || MSBDGenieFlies(w)' $W/show && awk '/MSBDGenieOut\\(w, target/{a=NR} /MSBDGenieCut\\(w\\); \\[w.layer removeAllAnimations\\];/{b=NR} END{exit !(a && b > a)}' $W/show && [ \$(grep -c 'removeAllAnimations' $W/show) = 1 ]"
check "our own window on its way into the Dock: put away from the start, brought back by Finder's icon, and its flight's end leaves a window alone that is shown again" \
  "fn $N '- (void)minimize {' > $W/mini && awk '/if \\(self.dm_wasMinimized && MSBDGenieFlies\\(self\\)\\) return;/{a=NR} /DMRStripNativeFlight\\(self, YES\\)/{b=NR} /self.dm_wasMinimized = YES;/{c=NR} /if \\(!self.dm_wasMinimized\\) \\{ DMRStripNativeLanded\\(self\\); return; \\}/{d=NR} /MSBDGenieIn\\(self, target/{e=NR} END{exit !(a && b > a && c > b && d > c && e > d)}' $W/mini \
   && fn $N '- (void)show {' > $W/own && awk '/self.dm_wasMinimized = NO;/{a=NR} /self.userInteractionEnabled = YES;/{b=NR} /MSBDGenieOut\\(self, target/{c=NR} /^    if \\(!genie\\) MSBDGenieCut\\(self\\);/{d=NR} /^    if \\(genie\\) \\{/{e=NR} END{exit !(a && b > a && c > b && d > c && e > d)}' $W/own && [ \$(grep -c 'MSBDGenieCut' $W/own) = 1 ] \
   && fn $N 'static void DMFinderDockTapped(' | grep -qF '[(w.hidden || w.dm_wasMinimized) ? mini : open addObject:w];' && [ \$(fn $K 'static NSArray<DMNativeWindow *> *DMMinimizeAllOurs(' | grep -c '!nw.hidden && !nw.dm_wasMinimized') = 2 ]"
check "... on an external display: asked for twice it goes on; its display gone on the way, it is put away" \
  "fn $D 'static BOOL MSBDDisplayWinMinimize(' | grep -qF 'if (!now && w.dm_wasMinimized && MSBDGenieFlies(w)) return YES;' && fn $D 'static void DWToIPad(' | awk '/MSBDGenieCut\\(w\\);/{a=NR} /if \\(w.dm_wasMinimized\\) w.hidden = YES;/{b=NR} /gDWList removeObjectIdenticalTo:w/{c=NR} END{exit !(a && b > a && c > b)}'"
check "Stage Manager: minimized while it grows: its flight is ended before its picture goes" "fn $M 'static void DMSMEndGrowNow(' | awk '/MSBDGenieCut\\(keep\\);/{a=NR} /\\[keep removeFromSuperview\\];/{b=NR} END{exit !(a && b > a)}'"
check "the external display's app windows (iPadOS 15)" "fn $L 'void MSBExt15MinimizeAnimate(' | grep -q 'MSBDGenieIn(box, icon' && fn $L 'void MSBExt15RestoreAnimate(' | grep -q 'MSBDGenieOut(box, icon'"
check "the restyling of MilkyWay4's and Zetsu's windows leaves their clip alone while one flies" "grep -qF 'if (!MSBDGenieFlies(w)) w.layer.masksToBounds = YES;' $L && grep -qF 'if (!MSBDGenieFlies(stage)) stage.clipsToBounds = YES;' $L && ! grep -q '^    \(w.layer.masksToBounds\|stage.clipsToBounds\) = YES;' $L && fn ../statusbar/MSBDWindowChrome.x 'static void DMRestyleWindowButtons(' > $W/mw && grep -qF 'if (!MSBDGenieFlies(w)) w.clipsToBounds = YES;' $W/mw && ! grep -q '^    w\.\(clipsToBounds\|layer.masksToBounds\) = YES;' $W/mw"
check "several windows at once: the Scale Effect (Minimize All Windows, Home)" "[ \$(grep -c 'if (all > 1) DMGenieRests(' $K) = 2 ]"
check "... Home counts only the windows that go: pinned ones stay" "fn $K '__attribute__((noinline)) static void DMMinimizeAllForHome(' | grep -qF 'NSUInteger all = DMUnpinnedVisibleWindowCount() + DMNativeUnpinnedVisibleWindowCount();' && fn $K 'static NSUInteger DMNativeUnpinnedVisibleWindowCount(' | grep -qF '!DMPinKeepsAtHome(w)' && [ \$(fn $K 'static NSUInteger DMUnpinnedVisibleWindowCount(' | grep -c '!DMPinKeepsAtHome(') = 4 ]"
check "... and one of ours that is on its way in already is not counted, nor asked again" "fn $K 'static NSUInteger DMNativeUnpinnedVisibleWindowCount(' | grep -qF '!w.dm_wasMinimized' && fn $K '__attribute__((noinline)) static void DMMinimizeNativeWindowsForHome(' | grep -qF '!nw.dm_wasMinimized'"
check "... the same on the display on iPadOS 15" "grep -A2 -F 'if (all.count > 1) MSBDGenieRest(YES);' ../statusbar/Ext15Desktop.m | grep -qF 'if (all.count > 1) MSBDGenieRest(NO);'"
check "Stage Manager: a picture on its way back is turned to its window's new place only after the flight" "grep -qF 'if (!MSBDGenieFlies(keep) && (fabs(want.origin.x - to.origin.x) > 2.0' ../statusbar/MSBDStageModel.x"
"$W/t0" crashed > "$W/out2" 2>/dev/null || fails=1; cat "$W/out2"; grep -c "^PASS  off after a crash" "$W/out2" | grep -qx 1 || { echo "FAIL  the run with the crash guard's list said nothing"; fails=1; }
check "no row in Settings, no key read: an old choice is ignored" "! grep -q 'minimizeEffect\|MINIMIZE_EFFECT\|Genie\|Minimize Windows Using' $P && ! grep -rq 'minimizeEffect\|CFPreferences\|prefsChanged' ../statusbar/MSBDGenie.m ../common/GenieRule.h"
check "the crash guard: a piece, on its list, back with Turn Back On" "grep -qxF 'target genieMinimize piece the minimize animation|the Genie Effect' crashmap-rules.txt && grep -q '^file MacStatusBarCore .*MSBDGenie.*GenieRule.*genieMinimize' crashmap-rules.txt && first_rule ___DMSMGrowsAsGenie_block_invoke ___DMSMFlyHomeAsGenie_block_invoke_2 _DMSMFlyHomeAsGenie.cold.1 _DMSMGrowsAsGenie && grep -qF 'HIDDEN int MSBDCoreDeskCrashSkipped(const char *name);' ../statusbar/MSBDGenie.m && grep -qF 'MSBD_INTERNAL int MSBDCoreDeskCrashSkipped(const char *name) { return MSBDCrashSkipped(name); }' ../statusbar/StatusBar.x"
broken() {   # number, what, perl expression on MSBDGenie.m, the check that must fail
    local d="$W/b$1"; mkdir -p "$d/common" "$d/tools" "$d/statusbar"; cp ../common/*.h "$d/common/"; cp ../statusbar/MSBDGenie.h "$d/statusbar/"; cp test-genieview.m "$d/tools/"
    perl -0pe "$3" ../statusbar/MSBDGenie.m > "$d/statusbar/MSBDGenie.m"
    if cmp -s ../statusbar/MSBDGenie.m "$d/statusbar/MSBDGenie.m"; then echo "FAIL  made-to-fail: $2: the line it changes is gone"; return 1; fi
    if ! build "$d" "$d/t" 0 2>"$d/cc"; then tail -3 "$d/cc"; echo "FAIL  made-to-fail: $2: does not build"; return 1; fi
    if "$d/t" > "$d/out" 2>/dev/null; then echo "FAIL  made-to-fail: $2: NOT caught"; return 1; fi
    if grep -q "^FAIL  .*$4" "$d/out"; then echo "PASS  made-to-fail: $2"; else echo "FAIL  made-to-fail: $2: caught, but not by \"$4\""; grep '^FAIL' "$d/out" | head -3; return 1; fi
}
# (they mostly wait for flights to end: five side by side, each takes about 100 MB)
ended() { local j; for j in "$@"; do wait $j || fails=1; done; }
broken 1 "off for good after its rest" 's/!GSkipped\(\) && MSBDGenieKeepsUp\(&gPace, GNow\(\)\)/!GSkipped() \&\& gPace.until == 0/' "its rest is over" & j1=$!
broken 2 "the caller told twice" 's/if \(!run \|\| run->over\) return;/if (!run) return;/; s/ run\.done = nil;//' "told once" & j2=$!
broken 3 "turned round: the first caller hears YES (the window would be hidden)" 's/GEnd\(was, NO\); \}/GEnd(was, YES); }/' "turned round: the first caller" & j3=$!
broken 4 "a third at the same time" 's/gFlying\.allObjects\.count >= 2/gFlying.allObjects.count >= 200/' "two at a time" & j4=$!
broken 5 "late pictures without a consequence" 's/MSBDGenieKeepsUp\(&gPace, GNow\(\)\) && !MSBReduceMotion/!MSBReduceMotion/' "after two late flights" & j5=$!
ended $j1 $j2 $j3 $j4 $j5
broken 6 "the last picture not quite the window" 's/memset\(&b, 0, sizeof b\);/b.x[3] = 0.001;/' "ends flat" & j6=$!
broken 7 "the Dock's side not turned with the window" 's/if \(fabs\(dx\) > fabs\(dy\)\) return dx > 0 \? MSBDGenieRight : MSBDGenieLeft;/if (side != MSBDDockBottom) return side == MSBDDockRight ? MSBDGenieRight : MSBDGenieLeft;/' "lies turned" & j7=$!
broken 8 "a window that clips itself cut off where it stood" 's/if \(run->funnel\.clips\) w\.layer\.masksToBounds = NO;/;/' "not on its way" & j8=$!
broken 9 "its clip not put back" 's/if \(w && run->funnel\.clips\) w\.layer\.masksToBounds = YES;/;/' "clip is back" & j9=$!
broken 10 "its hairline drawn past its edges" 's/if \(w\.layer\.masksToBounds\) MSBDGenieClips/if (0) MSBDGenieClips/' "it clips itself" & j10=$!
ended $j6 $j7 $j8 $j9 $j10
broken 11 "its clip put back only after the caller was told" 's/(    if \(w && run->funnel\.clips\)[^\n]*\n)(    if \(done\) done\(finished\);\n)/$2$1/' "the next flight" & j11=$!
broken 12 "the render server left to smooth the bend by itself" 's/objc_msgSend\)\(m, smooth, (0|steps)\);/objc_msgSend)(m, smooth, -1);/' "no smoothing" & j12=$!
broken 13 "judged by the length asked for, not the length it got" 's/run->plays = bend\.duration > 0\.0 \? bend\.duration : /run->plays = /' "sped up by a tweak" & j13=$!
broken 14 "a flight cut short counted like any other" 's/ && CACurrentMediaTime\(\) - run->began >= 0\.9 \* run->plays\)/)/' "cut short" & j14=$!
ended $j11 $j12 $j13 $j14
[ $fails = 0 ] && echo "test-genieview: ALL PASS" || echo "test-genieview: SOME FAILED"
exit $fails
