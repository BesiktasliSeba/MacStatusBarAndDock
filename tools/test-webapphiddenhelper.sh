#!/bin/bash
# FEATURE: webapps
# Mac test of common/WebAppHiddenHelperRule.h (497): a hidden web app's graphics helper may be ended only when the web app is hidden AND
# suspended, shows a still picture of its page, is not protected, does nothing a lost helper would break (live 3D, video, a call, a file
# chooser, media, a download) and its helper is old enough for the engine to call it stable; what the web app says about its helper; when
# the still picture goes. Then made-to-fail copies of the header, each of which the checks must catch. Wired in two places (505): the web app's
# side (appbridge/WebAppStill.m) and SpringBoard's (statusbar/MSBDWebAppUnload.m).
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "${W:?}"' EXIT
CC="clang -O1 -fobjc-arc -Wall -Wextra -Werror -Wno-unused-function -framework Foundation"
$CC -o "$W/twh" test-webapphiddenhelper.m
"$W/twh"
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
H=../common/WebAppHiddenHelperRule.h
check "the rule is Foundation and libc only (the Mac test runs the very code)" "! grep -n '#import <UIKit\|#include <substrate\|%hook\|MSHook' $H"
A=../appbridge/WebAppStill.m; U=../statusbar/MSBDWebAppUnload.m; P=../webapps/cookies/WebAppsPacer.sys.mjs
users=$(grep -rlE --include=*.h --include=*.m --include=*.x --include=*.xm --include=*.c --include=*.mm '^#(import|include).*WebAppHiddenHelperRule\.h' .. | grep -v '^\.\./tools/test-webapphiddenhelper' | LC_ALL=C sort | tr '\n' ' ')
check "the rule has two users: the web app's side and SpringBoard's unloading" '[ "$users" = "$A $U " ]'
check "one hold switch, on, in the rule only" \
  'grep -q "^#define MSBD_WEBAPP_HELPER_ENDS 1$" $H && [ $(grep -rl --include=*.h --include=*.m --include=*.x "define MSBD_WEBAPP_HELPER_ENDS" .. | wc -l) -eq 1 ]'
check "the web app never ends its own helper" '! grep -nE "kill\(|SIGKILL|SIGTERM|TerminateRequest" $A'
check "SpringBoard says who may keep a still picture by the one question for kept pictures" 'grep -q "MSBD_WEBAPP_HELPER_ENDS && MSBDAppPictureAllowed(bid)" $U'
check "SpringBoard ends only a process in the web app's own PlugIns folder with the start it was told" \
  'grep -q "/%@.app/PlugIns/" $U && grep -q "p_starttime.tv_sec == s.startedAt" $U && grep -q "WUHelperIsIts(bid, h)" $U && [ $(grep -c "WUTerminate(h.pid" $U) -eq 1 ]'
check "one timer: the helper's next look is on the unloading's own" '[ $(grep -c "WUScheduleAt(next)" $U) -eq 1 ] && ! grep -nE "NSTimer|CADisplayLink|DISPATCH_SOURCE_TYPE_TIMER" $U $A'
check "without SpringBoard's word, or not sure what the pages would lose: no picture kept, nothing said" \
  'grep -qF "if (!WSStillAllowed() || !WSHelperThere(pid, start) || !page" $A && grep -qF "uint64_t raw = sure ? MSBDWebAppHelperStateFor" $A && grep -qF "if (!raw || (MSBDWebAppHelperStateFrom(raw).flags & kMSBDWAHelperBusy)) WSForget();" $A'
check "the pages' answer: the same name and bits on both sides" \
  'grep -q "^const PAGES_ENV = .MSBD_WEBAPP_PAGES.;" $P && grep -q "^#define kMSBDWAPagesEnvName .MSBD_WEBAPP_PAGES.$" $H && grep -q "kMSBDWAPageCanvas = 1, kMSBDWAPageVideo = 2, kMSBDWAPageCapture = 4, kMSBDWAPageUnsure = 8" $H && [ "$(grep -E "^const PAGE_(CANVAS|VIDEO|CAPTURE|UNSURE) = " $P | grep -oE "[0-9]+" | tr "\n" " ")" = "1 2 4 8 " ]'
check "a helper that drew one picture counts as stable for the engine (a short look at a still page draws fewer than its 10)" \
  'grep -q "^pref(.layers.gpu-process.stable.frame-threshold., 1);$" stage-webapps.py'
check "the still picture fills the page at the size the page has now, looked at again on the way back" \
  '[ $(grep -c "^    WSFit();$" $A) -eq 2 ] && grep -qF "CGFloat k = MSBDWebAppStillScale(gWSSize.width, gWSSize.height, now.width, now.height);" $A && ! grep -qF "l.frame = (CGRect){ CGPointZero, gWSSize };" $A'
check "SpringBoard asks: locked, screen off, Cover Sheet; Keep Running; media that stopped; and looks again after the unlock" \
  'grep -qF "return MSBDWebAppLockNow(ui, off, MSBDCoreCoverSheetShown());" $U && grep -qF "(s.flags & kMSBDWAStateKeep) || u->recordKeep," $U && grep -qF "u->mediaStoppedAt + kMSBDWebAppMediaGrace : 0, WULockNow() };" $U && grep -qF "if (v == MSBDWAHelperAfterUnlock) gWUHeldByLock = YES;" $U && [ $(grep -c "WULockLook(); });" $U) -eq 2 ]'
check "a kept picture is asked about again before it is drawn, and before it is left standing" \
  'grep -A3 "^static void WSShow(void) {" $A | tail -1 | grep -qF "if (l && !WSStillAllowed()) { WSForget(); return; }"'
check "a web app that stayed awake after it hid takes its answer and its picture back" \
  'grep -qF "if (raw && gWSStill) WSStayedAwake(turn, 40);" $A && grep -qF "WSSay(0); WSForget();" $A'
check "a helper that goes in the moment of the return finds the picture still there" \
  'grep -qF "else if (turn + 1 == gWSTurn && !gWSHidden && !gWSBack && gWSStill) WSBackWithout(gWSTurn);" $A && grep -qF "if (gWSBack && gWSStill && !gWSFirstPictureAt && WSStillAllowed()) { gWSBack = NO; WSSay(0); return; }" $A'
mtf() {   # $1 name, $2 a filter on the header (stdin to stdout)
  "$2" < $H > "$W/wh.h"
  if cmp -s "$W/wh.h" $H; then echo "FAIL  made-to-fail ($1): the copy did not change"; fails=1; return; fi
  if ! $CC -DWH_HEADER="\"$W/wh.h\"" -o "$W/twhm" test-webapphiddenhelper.m > /dev/null 2>&1; then echo "FAIL  made-to-fail ($1): the copy does not compile"; fails=1
  elif ! "$W/twhm" > /dev/null 2>&1; then echo "PASS  made-to-fail ($1): caught"
  else echo "FAIL  made-to-fail ($1): not caught"; fails=1; fi
}
protectedtoo() { sed 's/    if (f->protectedApp) MSBD_WH(MSBDWAHelperKeep, "a locked or protected app");//'; }
nostill() { sed 's/    if (!(s.flags \& kMSBDWAHelperStill)) MSBD_WH(MSBDWAHelperKeep, "no still picture in place (the way back would show a blank)");//'; }
with3d() { sed 's/    if (s.flags \& kMSBDWAHelper3D) MSBD_WH(MSBDWAHelperKeep, "a page draws into a canvas (live 3D or 2D)");//'; }
withvideo() { sed 's/    if (s.flags \& kMSBDWAHelperVideo) MSBD_WH(MSBDWAHelperKeep, "a video shows");//'; }
withcall() { sed 's/    if (s.flags \& kMSBDWAHelperCapture) MSBD_WH(MSBDWAHelperKeep, "a call or a recording runs");//'; }
enginelimit() { sed 's/static const double kMSBDWAHelperMinAge = 60.0;/static const double kMSBDWAHelperMinAge = 30.0;/'; }
running() { sed 's/    if (f->taskRunning != 0) {   \/\/ (running, or not known/    if (0) {   \/\/ (running, or not known/'; }
timeron() { sed 's/        if (now - hiddenLong > kMSBDWAHelperStopAsking) MSBD_WH(MSBDWAHelperKeep, "hidden but kept running (a task of it, or its window engine)");//'; }
foreign() { sed 's/    if (!f->helperIsIts) MSBD_WH(MSBDWAHelperKeep, "its helper is not there (or the pid is another program.s)");//'; }
twice() { sed 's/    if (f->lastEndedAt > 0 \&\& isfinite(f->lastEndedAt)) due = MAX(due, f->lastEndedAt + kMSBDWAHelperMinAge);//'; }
protectedstill() { sed 's/static inline BOOL MSBDWebAppMayShowStill(const MSBDWebAppHideFacts \*f) { return f \&\& !f->protectedApp \&\& f->helperPid > 0; }/static inline BOOL MSBDWebAppMayShowStill(const MSBDWebAppHideFacts *f) { return f \&\& f->helperPid > 0; }/'; }
stillforever() { sed 's/    return now - cameBackAt >= kMSBDWAStillLongest;.*$/    return NO;/'; }
stillearly() { sed 's/now - firstPictureAt >= kMSBDWAStillAfterPicture/now >= firstPictureAt/'; }
quicklook() { sed 's/kMSBDWAHelperHiddenFirst = 60.0;/kMSBDWAHelperHiddenFirst = 8.0;/'; }
oldpaint() { sed 's/ \&\& paintedAt > firstPictureAt \&\&/ \&\& paintedAt > 0 \&\&/'; }
oldanswer() { sed 's/    if (ms \/ 1000.0 < hidAt - kMSBDWAPagesEarliest) return NO;.*$//'; }
anyanswer() { sed 's/    if (!bdigits || \*p || b > 15) return NO;/    if (!bdigits) return NO;/'; }
lockedtoo() { sed 's/    if (!f->memoryShort \&\& f->lock == kMSBDWALockLocked) MSBD_WH(MSBDWAHelperAfterUnlock, "the iPad is locked or its screen is off");//'; }
nopasscode() { sed 's/    return uiLocked || screenOff ? kMSBDWALockLocked/    return uiLocked || (screenOff \&\& 0) ? kMSBDWALockLocked/'; }
undercover() { sed 's/ : coverSheet ? kMSBDWALockCover : kMSBDWALockNo;/ : coverSheet \&\& 0 ? kMSBDWALockCover : kMSBDWALockNo;/'; }
lockshort() { sed 's/    if (!f->memoryShort \&\& f->lock == kMSBDWALockLocked)/    if (f->lock == kMSBDWALockLocked)/'; }
keepon() { sed 's/    if (f->keepRunning \&\& !f->memoryShort) MSBD_WH(MSBDWAHelperKeep, "Keep Running is on");//'; }
paused() { sed 's/f->mediaUntil > now \&\& f->mediaUntil > due/0/'; }
fitsmall() { sed 's/    return MAX(pageW \/ pictureW, pageH \/ pictureH);/    return MIN(pageW \/ pictureW, pageH \/ pictureH);/'; }
mtf "a helper ended while the iPad is locked" lockedtoo
mtf "without a passcode: a helper ended while the screen is off" nopasscode
mtf "a helper ended under the Cover Sheet" undercover
mtf "the lock keeps the memory although it is short" lockshort
mtf "Keep Running does not keep the helper" keepon
mtf "music paused a moment ago, and its helper goes" paused
mtf "a strip of blank page beside the picture after a turn" fitsmall
mtf "a quick look at another app costs the page its helper" quicklook
mtf "a paint from before the new helper takes the still picture away" oldpaint
mtf "an answer of the pages from an earlier hide taken for this one" oldanswer
mtf "an answer that does not read like one taken" anyanswer
mtf "a locked or protected app's helper ended" protectedtoo
mtf "a helper ended with no still picture in place (a blank on the way back)" nostill
mtf "a helper ended under a page that draws into a canvas" with3d
mtf "a helper ended while a video shows" withvideo
mtf "a helper ended during a call or a recording" withcall
mtf "a helper ended at the engine's own 30 s (one slow start and the engine counts it)" enginelimit
mtf "a helper ended while its web app still runs (the engine starts a new one at once)" running
mtf "a hidden web app that keeps running is asked every 5 s for ever" timeron
mtf "a pid that is not this web app's helper ended" foreign
mtf "a second helper ended right after the first" twice
mtf "a still picture made of a protected web app" protectedstill
mtf "a still picture that never goes when no new picture comes" stillforever
mtf "the still picture gone before the new picture has settled" stillearly
[ $fails = 0 ] && echo "test-webapphiddenhelper: all checks pass" || { echo "test-webapphiddenhelper: checks FAILED"; exit 1; }
