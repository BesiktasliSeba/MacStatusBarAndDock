#!/bin/bash
# FEATURE: windows
# test-zoomstill.sh -- FB06 part A (the version after 1.8.9.9): the green light's zoom without a stretched picture on every engine, its waits on
# events, and our own windows' minimize without the pop. The geometry (common/ZoomStill.h) built and run (test-zoomstill.c), a made-to-fail copy
# with two scales (sx != sy, the 1.8.9.9 MilkyWay4 / Zetsu still) that must FAIL; then, as built: MilkyWay4's and Zetsu's greens grow at one
# scale in Aerial's order (flush, close, open in the same turn: no fixed 0.12 s), the cover goes on events (no 50 ms ticks) at most 2.5 s after
# the app is in front, the way back is one scale and cropped, Aerial's zoom takes the same maths and the same waits, our windows fly as the app
# windows do; every change behind the ONE hold MSBD_FB06_SHIPPED, with 1.8.9.9's code kept for 0.
set -u
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-zoomstill.XXXXXX"); trap 'rm -rf "$W"' EXIT
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
if ! xcrun clang -std=c11 -Wall -Wextra -Werror -framework CoreGraphics -o "$W/t" test-zoomstill.c 2>"$W/cc"; then cat "$W/cc"; echo "FAIL  test-zoomstill.c does not build"; exit 1; fi
"$W/t" > "$W/out" || { cat "$W/out"; fails=1; }
tail -2 "$W/out"
# made-to-fail: the same test against a copy of the header that grows with two scales must fail
mkdir -p "$W/mtf/common" "$W/mtf/tools"
sed 's|CGFloat sx = s, sy = s;   // (ONE scale for both sides: the window keeps its shape)|CGFloat sx = screen.width / from.size.width, sy = screen.height / ch;|' ../common/ZoomStill.h > "$W/mtf/common/ZoomStill.h"
cp test-zoomstill.c "$W/mtf/tools/"
check "made-to-fail: a two-scale grow (sx != sy) is caught" \
  "grep -q 'sy = screen.height / ch;' $W/mtf/common/ZoomStill.h && xcrun clang -std=c11 -w -framework CoreGraphics -o $W/mtf/t $W/mtf/tools/test-zoomstill.c && ! $W/mtf/t > $W/mtf/out && grep -q '^FAIL  grow' $W/mtf/out"
S=../statusbar/MSBDLegacyEngines.x; N=../statusbar/MSBDNativeWindowFinder.m; H=../common/ZoomStill.h
fn() { awk -v s="$2" 'index($0, s) == 1 {f=1} f {print} f && /^}/ {exit}' "$1"; }
fn $S 'static BOOL DMZoomToFullScreen(UIView *window, CGRect wf, NSString *bundleID, NSString *tag, void (^close)(void)) {' > "$W/zoom"
fn $S 'static BOOL DMShrinkCoverOneScale(UIView *cover, UIView *window) {' > "$W/back"
fn $S 'static void DMWaitUntil(BOOL (^condition)(void), double seconds, void (^done)(BOOL ok)) {' > "$W/wait"
fn $S 'static void DMExpandWindowToFullScreen(AXWindowView *window, NSString *bundleID, id sender) {' > "$W/mw"
fn $S 'static void DMZetsuToFullScreen(UIWindow *w) {' > "$W/zt"
fn $S 'static void DMShrinkCoverInto(UIView *window) {' > "$W/shrink"
fn $S 'static void DMAerialToFullScreen(UIView *stage) {' > "$W/aerial"
fn $N '- (void)minimize {' > "$W/nmin"
fn $N '- (void)show {' > "$W/nshow"
check "the hold: ONE switch, MSBD_FB06_SHIPPED 1 in common/ZoomStill.h, not defined anywhere else" \
  "grep -q '^#define MSBD_FB06_SHIPPED 1 ' $H && [ \$(grep -rl 'define MSBD_FB06_SHIPPED' ../statusbar ../common | wc -l) = 1 ] && ! grep -q 'fb06\|green-zoom\|native-minimize-flight' held-features.txt"
check "green, MilkyWay4 and Zetsu: the one-scale zoom first under the hold (after the place kept for the way back), 1.8.9.9's two-scale code kept for 0" \
  "awk '/DMRememberStageFrame\\(\\(UIView \\*\\)window\\);/{a=NR} /if \\(MSBD_FB06_SHIPPED && host && DMZoomToFullScreen\\(\\(UIView \\*\\)window, \\[window.superview convertRect:window.frame toView:host\\], bundleID, @\"lights\", \\^\\{ \\[window closeButtonAction:sender\\]; \\}\\)\\) return;/{b=NR} /snap.transform = CGAffineTransformMake\\(sx, 0, 0, sy,/{c=NR} END{exit !(a && b > a && c > b)}' $W/mw \
   && awk '/DMRememberStageFrame\\(\\(UIView \\*\\)w\\);/{a=NR} /if \\(MSBD_FB06_SHIPPED && host\\) \\{/{b=NR} /if \\(DMZoomToFullScreen\\(w, w.frame, bundleID, @\"zetsu\", \\^\\{ DMZetsuClose\\(w\\); \\}\\)\\) return;/{c=NR} /snap.transform = CGAffineTransformMake\\(sx, 0, 0, sy,/{d=NR} END{exit !(a && b > a && c == b + 2 && d > c)}' $W/zt"
check "the zoom: ZoomStill.h's grown frame (the content area under the engine's bar) and the still at one scale; no two-scale transform in it" \
  "grep -qF 'CGRect to = snap ? MSBDZoomGrownFrame(wf, DMZoomBarHeight(window), full.size, &s) : CGRectNull;' $W/zoom && grep -qF 'snap.transform = MSBDZoomStillTransform(wf, s);' $W/zoom \
   && grep -qF 'container.frame = to;' $W/zoom && ! grep -q 'sx\\b\\|sy\\b\\|CGAffineTransformMake(' $W/zoom"
check "Aerial's order: cover and zoom flushed to the screen, then the close, then the full-screen open in the same turn (no fixed 0.12 s)" \
  "awk '/\\[CATransaction flush\\];/{a=NR} /^    close\\(\\);/{b=NR} /^    DMOpenFullScreen\\(bundleID\\);/{c=NR} END{exit !(a && b > a && c > b)}' $W/zoom && ! grep -q 'dispatch_after' <(awk '/^    close\\(\\);/{f=1} f&&/DMOpenFullScreen/{exit} f' $W/zoom)"
check "the app's word: MilkyWay4's scene given back (FrontBoard's completion) is waited for; a close that sent nothing counts as laid out" \
  "grep -qF 'gNextSceneFrameDone = word;' $W/zoom && grep -qF 'BOOL waitsForWord = gNextSceneFrameDone != word;' $W/zoom && grep -qF 'if (!waitsForWord) { gNextSceneFrameDone = nil; laidOut = YES; }' $W/zoom"
check "the cover goes on events (DMWaitUntil, no 50 ms ticks): in front within 2 s, then laid out + SpringBoard's launch over + the zoom ended, at most 2.5 s" \
  "grep -qF 'DMWaitUntil(^BOOL{ return [[DMFrontApp() bundleIdentifier] isEqualToString:bundleID]; }, 2.0, ^(BOOL front) {' $W/zoom \
   && grep -qF 'DMWaitUntil(^BOOL{ return zoomed && laidOut && DMWorkspaceIdle(); }, front ? 2.5 * slow : 0.1, ^(BOOL ready) {' $W/zoom && ! grep -q 'DMWaitFor(' $W/zoom && ! grep -q 'MAX(0.36' $W/zoom"
check "the hand-over: one cut a frame after the app's word (as Aerial's), else the cover's fade; Reduce Motion: no growth, the fade" \
  "grep -qF 'if (front && !rm && laidOut && waitsForWord) {' $W/zoom && grep -qF 'DMCoverFadeOut(0.0);' $W/zoom && grep -qF '__block BOOL zoomed = rm;' $W/zoom && grep -qF 'if (!rm) {' $W/zoom"
check "DMWaitUntil: a main run loop observer (before timers, before waiting; common modes) and one deadline timer; done once, the observer gone after" \
  "grep -qF 'kCFRunLoopBeforeTimers | kCFRunLoopBeforeWaiting, true, 0,' $W/wait && grep -qF 'CFRunLoopAddObserver(CFRunLoopGetMain(), observer, kCFRunLoopCommonModes);' $W/wait \
   && grep -qF 'if (over) return;' $W/wait && grep -qF 'CFRunLoopObserverInvalidate(observer); CFRelease(observer); observer = NULL;' $W/wait \
   && [ \$(grep -c 'dispatch_after' $W/wait) = 1 ] && grep -qF 'if (condition()) { done(YES); return; }' $W/wait"
check "the way back: one scale, covering the content area (MSBDZoomBackFrame), cropped by a clip that shrinks to the window; first under the hold, not with Reduce Motion" \
  "grep -qF 'CGRect pic = MSBDZoomBackFrame(full.size, target.size, DMZoomBarHeight(window), &s);' $W/back && grep -qF 'cover.transform = CGAffineTransformMakeScale(s, s);' $W/back \
   && grep -qF 'clip.clipsToBounds = YES;' $W/back && grep -qF 'clip.frame = target;' $W/back && grep -qF 'gCover = clip;' $W/back \
   && grep -qF 'CGRect target = [window convertRect:window.bounds toCoordinateSpace:sup];' $W/back \
   && grep -qF 'if (MSBD_FB06_SHIPPED && !MSBReduceMotion() && DMShrinkCoverOneScale(cover, window)) return;' $W/shrink \
   && grep -qF 'CGAffineTransform t = CGAffineTransformMake(target.size.width / full.size.width, 0, 0, target.size.height / full.size.height,' $W/shrink"
check "Aerial: the same maths (ZoomStill.h) and both waits on events under the hold (DMGreenWait), 1.8.9.9's ticks for 0" \
  "grep -qF 'to = MSBDZoomGrownFrame(from, kStageBarHeight, sc, &s);' $W/aerial && grep -qF 'grown = MSBDZoomStillTransform(from, s);' $W/aerial \
   && grep -qF 'DMGreenWait(^BOOL{ return [[DMFrontApp() bundleIdentifier] isEqualToString:bundleID]; }, 60, 3.0, ^(BOOL ok) {' $W/aerial \
   && grep -qF '}, 400, ok ? 2.5 : 0.1, ^(BOOL waited) {' $W/aerial && ! grep -qF '}, 60, ^(BOOL ok) {' $W/aerial && ! grep -qF '}, 400, ^(BOOL waited) {' $W/aerial \
   && fn $S 'static void DMGreenWait(BOOL (^condition)(void), int ticks, double seconds, void (^done)(BOOL ok)) {' | grep -qF 'if (MSBD_FB06_SHIPPED) DMWaitUntil(condition, seconds, done);'"
check "our own windows: into the Dock as an app window (0.36 s, cubic, fading out over the last 40 %: no pop), back the mirror; 1.8.9.9's 0.32 s kept for 0" \
  "grep -qF '[UIView addKeyframeWithRelativeStartTime:0.6 relativeDuration:0.4 animations:^{ self.alpha = 0.0; }];' $W/nmin && grep -qF 'animateKeyframesWithDuration:0.36 delay:0 options:UIViewKeyframeAnimationOptionCalculationModeCubic' $W/nmin \
   && grep -qF 'if (MSBD_FB06_SHIPPED) {' $W/nmin && grep -qF '} else [UIView animateWithDuration:0.32 delay:0 options:UIViewAnimationOptionCurveEaseIn animations:^{ self.transform = t; self.alpha = 0.2; } completion:landed];' $W/nmin \
   && grep -qF 'if (!CGRectIsNull(target) && MSBD_FB06_SHIPPED) {' $W/nshow && grep -qF '[UIView addKeyframeWithRelativeStartTime:0.0 relativeDuration:0.4 animations:^{ self.alpha = 1; }];' $W/nshow \
   && grep -qF 'animateKeyframesWithDuration:0.36 delay:0 options:UIViewKeyframeAnimationOptionCalculationModeCubic animations:^{' $W/nshow"
check "the app windows' own flight is the model and unchanged (DMMinimizeAnimate: 0.36 s, the picture fading over the last 40 %)" \
  "fn $S 'static void DMMinimizeAnimate(UIView *window, CGAffineTransform away, void (^done)(BOOL)) {' | grep -qF '[UIView addKeyframeWithRelativeStartTime:0.6 relativeDuration:0.4 animations:^{ window.alpha = 0.0; }];'"
check "the new code stays under the orange button's section (crashmap-rules: windowingEnabled), no new section header" \
  "awk '/^\\/\\/ ---- the orange button/{a=NR} /^static void DMWaitUntil\\(/{b=NR} /^static BOOL DMZoomToFullScreen\\(/{c=NR} /^\\/\\/ ---- Zetsu \\(a third/{d=NR} END{exit !(a && b > a && c > b && d > c)}' $S \
   && ! awk 'NR>1 && /^\\/\\/ ---- /{print NR}' $S | awk -v a=\$(grep -n '^// ---- the orange button' $S | cut -d: -f1) -v d=\$(grep -n '^// ---- Zetsu (a third' $S | cut -d: -f1) '\$1 > a && \$1 < d' | grep -q ."
check "debug only: the slow-motion flag (8x, /tmp/msb-fb06-slow) is 1 in release, the P4 mesh probe and its trigger exist only in debug builds" \
  "fn $S 'static double DMFB06Slow(void) {' | awk '/^#if DEBUG$/{a=NR} /return DMTestFlag\\(\"\\/tmp\\/msb-fb06-slow\"\\) \\? 8.0 : 1.0;/{b=NR} /^#else$/{c=NR} /^    return 1.0;$/{d=NR} END{exit !(a && b == a + 1 && c == b + 1 && d == c + 1)}' \
   && awk '/^#if DEBUG$/{d=1} /^#endif/{d=0} /^MSBD_INTERNAL void MSBDLeg_FB06MeshProbe\\(NSString \\*cmd\\) \\{/{if (d) ok=1} END{exit !ok}' $S && head -5 ../statusbar/MSBDDebugTriggers.x | grep -q '^#if DEBUG$' && grep -qF 'MSBDLeg_FB06MeshProbe(cmd);' ../statusbar/MSBDDebugTriggers.x"
[ $fails = 0 ] && echo "test-zoomstill: ALL PASS" || echo "test-zoomstill: SOME FAILED"
exit $fails
