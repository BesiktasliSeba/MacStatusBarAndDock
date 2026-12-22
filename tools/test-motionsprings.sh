#!/bin/bash
# Mac test of the shared springs (common/MotionSprings.h, test-motionsprings.c): what each does (how far past its place, how soon there, at rest when), the
# hand's speed, a window dropped in mid-move, pages -- then where the external display's desktop uses them (statusbar/Ext15Desktop.m, Ext15Motion.h,
# Ext15Overview.h, MSBDLegacyEngines.x): one table, no numbers of its own; no spring under the hand; places that are true from the start; a movement turned
# round from where it is seen. Then made-to-fail copies of both, each must fail. Mac only (clang, no device).
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "${W:?}"' EXIT
rc=0
run() { clang -O1 -Wall -Wno-unused-function -I "$1" -o "$W/t" test-motionsprings.c && "$W/t"; }
run ../common || rc=1
fn() { awk -v h="$2" 'index($0, h) == 1 {f=1} f {print} f && /^[}]/ {exit}' "$1"; }   # one function, from its first line
has() { grep -qF -- "$1" <<< "$B"; }
before() { local a b; a=$(grep -nF -- "$1" <<< "$B" | head -1 | cut -d: -f1); b=$(grep -nF -- "$2" <<< "$B" | head -1 | cut -d: -f1); [ -n "$a" ] && [ -n "$b" ] && [ "$a" -lt "$b" ]; }
sites() {   # $1 a folder with common/ and statusbar/
  local n=0 E=$1/statusbar/Ext15Desktop.m O=$1/statusbar/Ext15Overview.h M=$1/statusbar/Ext15Motion.h L=$1/statusbar/MSBDLegacyEngines.x R=$1/common/ReduceMotion.h
  s() { if [ "$2" = 0 ]; then [ -n "$LOUD" ] && echo "PASS  $1"; else [ -n "$LOUD" ] && echo "FAIL  $1"; n=1; fi; }
  B=$(fn "$R" 'static inline void MSBAnimateSpring('); has 'MSBAnimateWithVelocity(MSBDSpringSettle(spring), 0, MSBDSpringRatio(spring), velocity,'; s "a shared spring is a fade with Reduce Motion, like every movement of ours" $?
  ! cat "$E" "$O" "$M" | grep -q 'usingSpringWithDamping'; s "the display's desktop has no spring of its own" $?
  B=$(fn "$E" 'static void XAnimateIn(UIView *box) {'); has 'MSBAnimateSpring(kMSBDSpringArrive,' && has 'MSBAnimate(kMSBDFadeTime,'; s "a window that opens swings, its opacity does not" $?
  B=$(fn "$E" 'static void XAnimateOut('); ! has 'MSBAnimateSpring(' && has 'kXTurns'; s "a window that closes does not swing, and goes from where it is seen" $?
  B=$(fn "$L" 'void MSBExt15RestoreAnimate(UIView *box, CGRect icon) {'); has 'if (!onItsWay) [UIView performWithoutAnimation:' && has '(onItsWay ? UIViewAnimationOptionBeginFromCurrentState : 0)'; s "a window brought back on its way into the Dock turns round where it is" $?
  B=$(fn "$E" 'static BOOL XBoxDragMove('); before 'gMoveBox.frame = f;' 'if (!end) MSBDHandAt(&gMoveHand,' && before 'if (end && !CGPointEqualToPoint(' 'MSBAnimateSpring(kMSBDSpringLetGo,' && has 'MSBDSpringVelocityAlong(vx, vy, dx, dy)' && before 'MSBAnimateSpring(kMSBDSpringLetGo,' 'if (far > 0) XSwingOn(gMoveBox,' && ! has 'else if (end)'; s "a window under the hand is where the hand is; the spring comes when it lets go, at its speed" $?
  B=$(fn "$M" 'static inline void XSlideEdge('); before 'v.alpha = show ? 1 : 0;' 'addAnimation:g' && has 'l.presentationLayer'; s "the Dock over its edge: there or not from the start, turned round from where it is seen" $?
  B=$(fn "$E" 'static void XDockFollows('); has 'objc_setAssociatedObject(v, @selector(applicationBundleID), nil' && has '[was removeFromSuperview];'; s "an icon that leaves the Dock is no icon any more" $?
  B=$(fn "$E" '+ (void)tick:(CADisplayLink *)l {'); before 'if (pages) {' 'else if (XScrollGlides('; s "pages land from the lift, they do not glide first" $?
  B=$(fn "$E" 'static void XScrollFeed('); has 'XPagesCaught(sv); gPanelScrollStart = sv.contentOffset;'; s "a hand on moving pages holds them where they are" $?
  B=$(fn "$E" 'static void XDragBegin(BOOL scroll) {'); has 'XPagesCaught(sv); gPanelScrollStart = sv.contentOffset;'; s "... and so does a press that drags them" $?
  B=$(fn "$E" 'static void XSetChromeVisible('); has 'gTVRoot.bounds.size.height - XBarTop(v)' && B=$(fn "$E" 'static CGFloat XBarTop(UIView *bar) {') && has 'XDockIconsOf(bar).subviews) top = MIN(top,'; s "the Dock goes out as far as its enlarged icons reach" $?
  B=$(fn "$E" 'static void XShowPanel('); has 'XPanelSeen(panel, NO); XPanelPose(panel, YES);' && has '^{ XPanelSeen(panel, YES); }' && ! has 'panel.alpha'; a=$?; B=$(fn "$E" 'static void XClosePanel('); has '^{ XPanelSeen(p, NO); XPanelPose(p, NO); }' && has 'p.userInteractionEnabled = NO;' && ! has 'p.alpha' && [ $a = 0 ]; s "a panel's parts fade, never the panel round its blur, and one that goes takes no click" $?
  B=$(fn "$E" 'static void XPanelSeen('); has 'v.layer.allowsGroupOpacity = NO;' && has 'v.alpha = seen ? 1 : 0;' && ! has '.effect ='; s "a panel's finished blur fades, none is worked out anew at each step" $?
  return $n
}
LOUD=1 sites .. || rc=1
echo "-- made-to-fail copies (each must fail)"
k=0
mtf() {   # the numbers: $1 what, $2 the change
  local d="$W/h$((++k))"; mkdir -p "$d"; perl -0777 -pe "$2" ../common/MotionSprings.h > "$d/MotionSprings.h"
  cmp -s "$d/MotionSprings.h" ../common/MotionSprings.h && { echo "FAIL  made-to-fail copy \"$1\": nothing changed"; rc=1; return; }
  if ! clang -O1 -Wno-unused-function -I "$d" -o "$W/m" test-motionsprings.c; then echo "FAIL  made-to-fail copy \"$1\": did not build"; rc=1; elif "$W/m" > /dev/null; then echo "FAIL  not caught: $1"; rc=1; else echo "PASS  caught: $1"; fi
}
mts() {   # a place that uses them: $1 what, $2 the file, $3 the change
  local d="$W/s$((++k))"; mkdir -p "$d/common" "$d/statusbar"; cp ../common/ReduceMotion.h "$d/common/"; cp ../statusbar/Ext15Desktop.m ../statusbar/Ext15Overview.h ../statusbar/Ext15Motion.h ../statusbar/MSBDLegacyEngines.x "$d/statusbar/"
  perl -0777 -i -pe "$3" "$d/$2"
  cmp -s "$d/$2" "../$2" && { echo "FAIL  made-to-fail copy \"$1\": nothing changed"; rc=1; return; }
  if LOUD= sites "$d"; then echo "FAIL  not caught: $1"; rc=1; else echo "PASS  caught: $1"; fi
}
mtf "calm bounces" 's/(kMSBDSpringCalm\s*= \{ 0\.32, )0\.00/${1}0.20/'
mtf "arrive does not" 's/(kMSBDSpringArrive\s*= \{ 0\.36, )0\.30/${1}0.05/'
mtf "a slow spring" 's/(kMSBDSpringLand\s*= \{ )0\.42/${1}0.80/'
mtf "another settling rule" 's/log\(1000\.0 \* z/log(1200.0 * z/'
mtf "a hand that rested keeps its speed" 's/ \|\| now - h->t\[last\] > 0\.05//'
mtf "the hand's whole way counts" 's/<= 0\.07\)/<= 9)/'
mtf "a slow drop swings" 's/if \(!\(speed > kMSBDDropSwingFrom\)\) return 0\.0;//; s/#define kMSBDDropSwingFrom 120\.0/#define kMSBDDropSwingFrom 0.0/'
mtf "a throw goes any distance" 's/return far > most \? most : far;/return far;/'
mtf "a flick does nothing" 's/if \(to == home[^\n]*\n//'
mtf "a flick back turns the page" 's/ && \(x - start\) \* speed >= 0\.0//'
mtf "pages past the last" 's/ : to > most \? most//'
mtf "no pull past the end" 's/most \+ MSBDPulledPast\(at - most, length\)/most/'
mts "a window opens on a curve" statusbar/Ext15Desktop.m 's/(static void XAnimateIn\(.*?)MSBAnimateSpring\(kMSBDSpringArrive, 0,/$1MSBAnimate(0.2, 0, 0,/s'
mts "a spring of its own" statusbar/Ext15Overview.h 's/MSBAnimateSpring\(kMSBDSpringLand, 0, kXTurns, spread, nil\);/[UIView animateWithDuration:1 delay:0 usingSpringWithDamping:1 initialSpringVelocity:0 options:0 animations:spread completion:nil];/'
mts "brought back, it jumps to the Dock" statusbar/MSBDLegacyEngines.x 's/if \(!onItsWay\) (\[UIView performWithoutAnimation:)/$1/'
mts "a window dragged on a spring" statusbar/Ext15Desktop.m 's/(static BOOL XBoxDragMove\(.*?)if \(end && !CGPointEqualToPoint\(/$1if (!CGPointEqualToPoint(/s'
mts "the hand's speed is lost" statusbar/Ext15Desktop.m 's/MSBDSpringVelocityAlong\(vx, vy, dx, dy\)/0/'
mts "the Dock is only there at the end" statusbar/Ext15Motion.h 's/\[UIView performWithoutAnimation:\^\{ v\.alpha = show \? 1 : 0; \}\];//'
mts "a left icon still takes clicks" statusbar/Ext15Desktop.m 's/(static void XDockFollows\(.*?)objc_setAssociatedObject\(v, \@selector\(applicationBundleID\), nil/$1objc_setAssociatedObject(v, \@selector(self), nil/s'
mts "pages glide first" statusbar/Ext15Desktop.m 's/if \(pages\) \{/if (0) {/'
mts "moving pages jump under the hand" statusbar/Ext15Desktop.m 's/XPagesCaught\(sv\); gPanel/gPanel/'
mts "moving pages jump under a press" statusbar/Ext15Desktop.m 's/(gPanelScrolling = YES; )XPagesCaught\(sv\); /$1/'
mts "a drop at an edge stops dead" statusbar/Ext15Desktop.m 's/        \}\n        if \(end\) \{   \/\/ \(what the hand had left/        } else if (end) {   \/\/ (what the hand had left/'
mts "enlarged icons stay in sight" statusbar/Ext15Desktop.m 's/size\.height - XBarTop\(v\)/size.height - CGRectGetMinY(v.frame)/'
mts "the whole panel fades, its blur jumps in" statusbar/Ext15Desktop.m 's/\^\{ XPanelSeen\(panel, YES\); \}/^{ XPanelSeen(panel, YES); panel.alpha = 1; }/'
mts "a panel's blur grows, at the cost of frames" statusbar/Ext15Desktop.m 's/v\.layer\.allowsGroupOpacity = NO;/((UIVisualEffectView *)v).effect = seen ? [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThickMaterialDark] : nil;/'
mts "a panel that goes takes clicks" statusbar/Ext15Desktop.m 's/    p\.userInteractionEnabled = NO;[^\n]*\n//'
[ $rc = 0 ] && echo "PASS: test-motionsprings" || echo "FAIL: test-motionsprings"
exit $rc
