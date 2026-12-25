#!/bin/bash
# Mac test of 1.8.9.7's release speed and link step (common/MotionFeel.h, test-motionfeel.c): a spring that ends a drag or a swipe starts at the
# finger's speed along the way still to go (capped, none for almost no way, none with Reduce Motion or the hold switch at 0), and the Dock's
# magnification link steps to the frame it is shown on at 80-120 Hz -- then the wiring: common/ReduceMotion.h (MSBAnimate unchanged for every
# caller), dock/Dock.x (the link), statusbar/MSBDControlCenterToday.x (Notification Center rows and banners let go), statusbar/MSBDMacSwitcher.m
# (a thumbnail let go by the trackpad, the drag link), statusbar/MSBDWindowCore.x (a window let go into its snapped place). Made-to-fail copies of
# the rule and of each site: each must fail. Mac only (clang, no device).
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
clang -O2 -Wall -Wno-unused-function -o "$W/t" test-motionfeel.c
"$W/t"
clang -O2 -Wall -Wno-unused-function -DMSBD_FEEL_FB02_SHIPPED=0 -o "$W/t0" test-motionfeel.c
"$W/t0" | sed 's/^/held: /'
fails=0
H=../common/MotionFeel.h
fn() { awk -v h="$2" 'index($0, h) == 1 {f=1} f {print} f && /^[}]/ {exit}' "$1"; }   # one function / method, from its first line
sites() {   # $1 dir with common/ dock/ statusbar/: prints failed checks, returns their count
  local D=$1 n=0 R=$1/common/ReduceMotion.h K=$1/dock/Dock.x T=$1/statusbar/MSBDControlCenterToday.x M=$1/statusbar/MSBDMacSwitcher.m C=$1/m07view.x
  python3 -I m07view.py "$1/statusbar" > "$C" || return 1   # (the window core module as one text: 1.8.9.9 split MSBDWindowCore.x into unit files)
  local anim tick start settle pan banner scroll endv engine stage
  anim=$(fn "$R" 'static inline void MSBAnimateWithVelocity(') ; tick=$(fn "$K" '- (void)dm_tick:(CADisplayLink *)link {'); start=$(fn "$K" '- (void)dm_startLink {')
  settle=$(fn "$T" 'static void DMTNRowSettleV(DMTNRow *row, CGFloat to, CGFloat v) {'); pan=$(fn "$T" '- (void)rowPan:(UIPanGestureRecognizer *)g {')
  banner=$(awk '/^- \(void\)pan:\(UIPanGestureRecognizer \*\)g \{/{f=1} f{print} f&&/^}/{exit}' "$T"); scroll=$(fn "$M" '__attribute__((noinline)) static void DMMSWScrollPan(UIPanGestureRecognizer *g) {')
  engine=$(fn "$C" 'static void DMSnapMoveEngineTo(UIView *st, CGRect s) {'); stage=$(fn "$C" 'static void DMAerialMoveStageV(UIView *stage, CGRect target, CGPoint v, void (^done)(void)) {')
  sc() { if ! eval "$2"; then echo "  site FAIL  $1"; n=$((n+1)); fi; }
  sc "the hold switch ships (1): this test is for the shipped state" "grep -qx '#define MSBD_FEEL_FB02_SHIPPED 1' $D/common/MotionFeel.h"
  sc "MSBAnimate is MSBAnimateWithVelocity at rest (every existing caller unchanged)" \
    "grep -qF '    MSBAnimateWithVelocity(duration, delay, damping, 0, options, animations, completion);' $R && grep -qF '#include \"MotionFeel.h\"' $R"
  sc "  ... Reduce Motion: the cross-fade, never the speed; a spring takes it (a non-number as 0); no spring: the curve" \
    "printf 2>/dev/null '%s\n' \"\$anim\" | awk '/if \(MSBReduceMotion\(\)\) \{/{r=1} r&&/return;/{exit} r&&/velocity/{bad=1} END{exit bad}' && printf 2>/dev/null '%s\n' \"\$anim\" | grep -qF 'usingSpringWithDamping:damping initialSpringVelocity:(isfinite(velocity) ? velocity : 0)' && printf 2>/dev/null '%s\n' \"\$anim\" | grep -qF 'else [UIView animateWithDuration:duration delay:delay options:options animations:animations completion:completion];'"
  sc "the Dock's link steps by MotionFeel.h (to the frame it is shown on), never by link.timestamp itself" \
    "printf 2>/dev/null '%s\n' \"\$tick\" | grep -qF 'CGFloat dt = (CGFloat)MSBDLinkStep(link.timestamp, link.targetTimestamp, &gLastTimestamp);' && ! printf 2>/dev/null '%s\n' \"\$tick\" | grep -qF 'CFTimeInterval now = link.timestamp;'"
  sc "  ... and asks for 80-120 Hz while it runs (the hold switch's rate)" "printf 2>/dev/null '%s\n' \"\$start\" | grep -qF 'CAFrameRateRangeMake(kMSBDLinkMinHz, 120.0, 120.0)'"
  sc "a Notification Center row let go: its spring starts at the finger's speed over the way from where it is" \
    "printf 2>/dev/null '%s\n' \"\$settle\" | grep -qF 'CGFloat from = row.slide.transform.tx;' && printf 2>/dev/null '%s\n' \"\$settle\" | grep -qF 'MSBAnimateWithVelocity(0.42, 0.0, 0.82, (CGFloat)MSBDSpringVelocity(v, to - from),' && grep -qF 'static void DMTNRowSettle(DMTNRow *row, CGFloat to) { DMTNRowSettleV(row, to, 0.0); }' $T"
  sc "  ... only when let go (a cancelled pan settles from rest)" "printf 2>/dev/null '%s\n' \"\$pan\" | grep -qF ', ended ? v : 0.0);'"
  sc "a banner let go short of leaving: back at the finger's speed towards its place, only when let go" \
    "printf 2>/dev/null '%s\n' \"\$banner\" | grep -qF 'CGFloat v0 = g.state == UIGestureRecognizerStateEnded ? (CGFloat)MSBDSpringVelocity(dir * vx, -dir * tx) : 0.0;' && printf 2>/dev/null '%s\n' \"\$banner\" | grep -qF 'MSBAnimateWithVelocity(0.3, 0, 0.8, v0, 0, ^{ b.transform = CGAffineTransformIdentity; b.alpha = 1; }, nil);'"
  sc "a Mac Switcher thumbnail let go by the trackpad: back down at the fingers' speed, only when let go" \
    "printf 2>/dev/null '%s\n' \"\$scroll\" | grep -qF 'CGFloat v0 = g.state == UIGestureRecognizerStateEnded ? (CGFloat)MSBDSpringVelocity(v.y, -t.transform.ty) : 0.0;' && printf 2>/dev/null '%s\n' \"\$scroll\" | grep -qF 'MSBAnimateWithVelocity(0.34, 0, 0.84, v0,'"
  sc "  ... the thumbnail drag's link asks for 80-120 Hz" "grep -qF 'gMSWDragLink.preferredFrameRateRange = CAFrameRateRangeMake(kMSBDLinkMinHz, 120, 120);' $M"
  sc "  ... the module reaches the spring through its core trampoline (Wave 1 M13: the macro only in the module, the core calls ReduceMotion.h's) and has the rule itself" \
    "grep -qx '#define MSBAnimateWithVelocity MSBDMSWCore_MSBAnimateWithVelocity' \$(dirname $M)/MSBDMacSwitcherCore.h && grep -qF '{ MSBAnimateWithVelocity(duration, delay, damping, velocity, options, animations, completion); }' \$(dirname $M)/MSBDMacSwitcherCoreImpl.h && grep -qx '#include \"../common/MotionFeel.h\".*' $M"
  sc "a window let go (MilkyWay4, Aerial): its snap gets the drag's speed in the window's superview" \
    "grep -qF 'if (g.state == UIGestureRecognizerStateEnded) DMSnapMoveEndedV(win, [g velocityInView:win.superview]);' $C && grep -qF 'DMSnapMoveEndedV(stage, [g isKindOfClass:[UIPanGestureRecognizer class]] ? [(UIPanGestureRecognizer *)g velocityInView:stage.superview] : CGPointZero);' $C"
  sc "  ... for that call only (set, the snap, cleared): every other snap and move starts at rest" \
    "grep -qF 'static void DMSnapMoveEndedV(UIView *st, CGPoint v) { gDMSnapLetGoV = v; DMSnapMoveEnded(st); gDMSnapLetGoV = CGPointZero; }' $C && [ \$(grep -c 'gDMSnapLetGoV = ' $C) = 1 ] && grep -qF 'static void DMAerialMoveStage(UIView *stage, CGRect target, void (^done)(void)) { DMAerialMoveStageV(stage, target, CGPointZero, done); }' $C"
  sc "  ... the snap takes it on both ways (MilkyWay4's own, Aerial's / Zetsu's through the stage move) as the speed along the way" \
    "printf 2>/dev/null '%s\n' \"\$stage\" | grep -qF 'CGFloat v0 = (CGFloat)MSBDSpringVelocityAlong(v.x, v.y, CGRectGetMidX(target) - CGRectGetMidX(was), CGRectGetMidY(target) - CGRectGetMidY(was));' && printf 2>/dev/null '%s\n' \"\$stage\" | grep -qF 'CGRect was = stage.frame;' && printf 2>/dev/null '%s\n' \"\$engine\" | grep -qF 'CGPoint v = gDMSnapLetGoV;' && printf 2>/dev/null '%s\n' \"\$engine\" | grep -qF 'MSBDSpringVelocityAlong(v.x, v.y, CGRectGetMidX(target) - CGRectGetMidX(now), CGRectGetMidY(target) - CGRectGetMidY(now));' && printf 2>/dev/null '%s\n' \"\$engine\" | grep -qF 'DMAerialMoveStageV(st, target, v, ^{ DMSaveWindowState(); });' && printf 2>/dev/null '%s\n' \"\$stage\" | grep -c 'MSBAnimateWithVelocity(time, 0, ratio, v0,' | grep -qx 2 && printf 2>/dev/null '%s\n' \"\$stage\" | grep -qF ': 0.36, ratio = gMSBDTileLanding ? MSBDSpringRatio(kMSBDSpringPlace) : 1.0;'"
  return $n
}
mkdir -p "$W/s"; cp -R ../common ../dock ../statusbar "$W/s/" 2>/dev/null
out=$(sites "$W/s") && echo "PASS  site checks" || { echo "$out"; echo "FAIL  site checks"; fails=1; }
mut() {   # $1 name, $2 file (relative), $3 old, $4 new: a site changed, the site checks must fail
  rm -rf "$W/m"; mkdir -p "$W/m"; cp -R "$W/s/common" "$W/s/dock" "$W/s/statusbar" "$W/m/"
  # (statusbar/MSBDWindowCore.x: the line in whichever of the window core module's files has it -- 1.8.9.9 split it into unit files)
  python3 -I -c 'import glob, os, sys; d=os.path.dirname(sys.argv[1]); c=[sys.argv[1]]+(sorted(p for p in glob.glob(os.path.join(d,"*.x")) if p!=sys.argv[1] and "#import \"MSBDWindowCoreInternal.h\"" in open(p).read()) if sys.argv[1].endswith("/MSBDWindowCore.x") else []); f=[p for p in c if sys.argv[2] in open(p).read()]; assert f; s=open(f[0]).read(); open(f[0],"w").write(s.replace(sys.argv[2],sys.argv[3],1))' "$W/m/$2" "$3" "$4" || { echo "FAIL  mutant $1: anchor missing"; fails=1; return; }
  if sites "$W/m" >/dev/null; then echo "FAIL  mutant $1 passed the site checks"; fails=1; else echo "PASS  mutant $1 is caught"; fi
}
mut held common/MotionFeel.h '#define MSBD_FEEL_FB02_SHIPPED 1' '#define MSBD_FEEL_FB02_SHIPPED 0'
mut msbanimatefast common/ReduceMotion.h 'MSBAnimateWithVelocity(duration, delay, damping, 0, options' 'MSBAnimateWithVelocity(duration, delay, damping, 1, options'
mut rmtakesspeed common/ReduceMotion.h '[UIView animateWithDuration:kMSBRMDuration delay:0 options:keep | UIViewAnimationOptionCurveEaseInOut animations:animations completion:completion];' '[UIView animateWithDuration:kMSBRMDuration delay:0 usingSpringWithDamping:1 initialSpringVelocity:velocity options:keep animations:animations completion:completion];'
mut springnospeed common/ReduceMotion.h 'initialSpringVelocity:(isfinite(velocity) ? velocity : 0)' 'initialSpringVelocity:0'
mut docktimestamp dock/Dock.x 'MSBDLinkStep(link.timestamp, link.targetTimestamp, &gLastTimestamp)' 'MSBDLinkStep(link.timestamp, link.timestamp, &gLastTimestamp)'
mut dock60 dock/Dock.x 'CAFrameRateRangeMake(kMSBDLinkMinHz, 120.0, 120.0)' 'CAFrameRateRangeMake(60.0, 120.0, 120.0)'
mut rowfromrest statusbar/MSBDControlCenterToday.x '(CGFloat)MSBDSpringVelocity(v, to - from),' '0,'
mut rowcancelled statusbar/MSBDControlCenterToday.x ', ended ? v : 0.0);' ', v);'
mut rowwrongway statusbar/MSBDControlCenterToday.x 'MSBDSpringVelocity(v, to - from)' 'MSBDSpringVelocity(v, from - to)'
mut bannercancel statusbar/MSBDControlCenterToday.x 'CGFloat v0 = g.state == UIGestureRecognizerStateEnded ? (CGFloat)MSBDSpringVelocity(dir * vx, -dir * tx) : 0.0;' 'CGFloat v0 = (CGFloat)MSBDSpringVelocity(dir * vx, -dir * tx);'
mut bannersign statusbar/MSBDControlCenterToday.x 'MSBDSpringVelocity(dir * vx, -dir * tx)' 'MSBDSpringVelocity(dir * vx, dir * tx)'
mut switcherway statusbar/MSBDMacSwitcher.m 'MSBDSpringVelocity(v.y, -t.transform.ty)' 'MSBDSpringVelocity(v.y, t.transform.ty)'
mut switcherlink statusbar/MSBDMacSwitcher.m 'CAFrameRateRangeMake(kMSBDLinkMinHz, 120, 120);' 'CAFrameRateRangeMake(60, 120, 120);'
mut switchernobridge statusbar/MSBDMacSwitcherCoreImpl.h '{ MSBAnimateWithVelocity(duration, delay, damping, velocity, options, animations, completion); }' '{ MSBAnimate(duration, delay, damping, options, animations, completion); }'
mut mwnospeed statusbar/MSBDWindowCore.x 'DMSnapMoveEndedV(win, [g velocityInView:win.superview]);' 'DMSnapMoveEnded(win);'
mut aerialwrongview statusbar/MSBDWindowCore.x 'velocityInView:stage.superview] : CGPointZero);' 'velocityInView:stage] : CGPointZero);'
mut speedstays statusbar/MSBDWindowCore.x 'DMSnapMoveEnded(st); gDMSnapLetGoV = CGPointZero; }' 'DMSnapMoveEnded(st); }'
mut ourmovesfast statusbar/MSBDWindowCore.x 'DMAerialMoveStageV(stage, target, CGPointZero, done); }' 'DMAerialMoveStageV(stage, target, gDMSnapLetGoV, done); }'
mut snapacross statusbar/MSBDWindowCore.x 'MSBDSpringVelocityAlong(v.x, v.y, CGRectGetMidX(target) - CGRectGetMidX(now), CGRectGetMidY(target) - CGRectGetMidY(now));
        MSBAnimateWithVelocity(0.36, 0, 1.0, v0, UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction, ^{ DMSetStageFrameSafe(st' 'MSBDSpringVelocityAlong(v.y, v.x, CGRectGetMidX(target) - CGRectGetMidX(now), CGRectGetMidY(target) - CGRectGetMidY(now));
        MSBAnimateWithVelocity(0.36, 0, 1.0, v0, UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction, ^{ DMSetStageFrameSafe(st'
mut stagewrongway statusbar/MSBDWindowCore.x 'CGRectGetMidX(target) - CGRectGetMidX(was)' 'CGRectGetMidX(was) - CGRectGetMidX(target)'
mut aerialfromrest statusbar/MSBDWindowCore.x '    DMAerialMoveStageV(st, target, v, ^{ DMSaveWindowState(); });' '    DMAerialMoveStage(st, target, ^{ DMSaveWindowState(); });'
hmut() {   # $1 name, $2 old, $3 new: the rule changed, test-motionfeel.c must fail
  rm -rf "$W/h"; mkdir -p "$W/h/common" "$W/h/tools"; cp test-motionfeel.c "$W/h/tools/"
  python3 -I -c 'import sys; s=open(sys.argv[1]).read(); assert s.count(sys.argv[2])==1; open(sys.argv[3],"w").write(s.replace(sys.argv[2],sys.argv[4]))' $H "$2" "$W/h/common/MotionFeel.h" "$3" || { echo "FAIL  rule mutant $1: anchor missing"; fails=1; return; }
  clang -O2 -Wall -Wno-unused-function -o "$W/h/t" "$W/h/tools/test-motionfeel.c" 2>/dev/null || { echo "FAIL  rule mutant $1 does not build"; fails=1; return; }
  if "$W/h/t" >/dev/null; then echo "FAIL  rule mutant $1 passed"; fails=1; else echo "PASS  rule mutant $1 is caught"; fi
}
hmut cap25 '#define kMSBDSpringVelocityMax 12.0' '#define kMSBDSpringVelocityMax 25.0'
hmut nominway '#define kMSBDSpringVelocityMinWay 0.5' '#define kMSBDSpringVelocityMinWay 0.0'
hmut nosign 'double v = ptsPerSec / remaining;' 'double v = fabs(ptsPerSec / remaining);'
hmut nocap 'return v > kMSBDSpringVelocityMax ? kMSBDSpringVelocityMax : v < -kMSBDSpringVelocityMax ? -kMSBDSpringVelocityMax : v;' 'return v;'
hmut nanpass 'if (!isfinite(ptsPerSec) || !isfinite(remaining) || fabs(remaining) < kMSBDSpringVelocityMinWay) return 0.0;' 'if (fabs(remaining) < kMSBDSpringVelocityMinWay) return 0.0;'
hmut alongsum 'return MSBDSpringVelocity((vx * dx + vy * dy) / way, way);' 'return MSBDSpringVelocity(hypot(vx, vy), way);'
hmut first60 'double dt = *last > 0.0 ? now - *last : (targetTimestamp > timestamp ? targetTimestamp - timestamp : 1.0 / 60.0);' 'double dt = *last > 0.0 ? now - *last : 1.0 / 60.0;'
hmut bytimestamp 'double now = targetTimestamp > timestamp ? targetTimestamp : timestamp;' 'double now = timestamp;'
hmut nohitchcap 'if (dt > 1.0 / 20.0) dt = 1.0 / 20.0;' ''
hmut negative 'if (!(dt >= 1.0 / 240.0)) dt = 1.0 / 240.0;' ''
hmut min60 '#define kMSBDLinkMinHz 80.0' '#define kMSBDLinkMinHz 60.0'
[ $fails = 0 ] && echo "test-motionfeel: all checks pass" || { echo "test-motionfeel: FAILED"; exit 1; }
