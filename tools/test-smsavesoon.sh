#!/bin/bash
# test-smsavesoon.sh -- 163-SM (the update after 1.8.9.9): a window's place changed in place under our Stage Manager engine (our title bar's drop, every
# request of ours, Stage Manager's own drag and resize) is written to SpringBoard's stages once the change has settled, so a SpringBoard that ends
# without its restart manager (killall / SIGTERM, a crash, Safe Mode, jetsam) brings the window back where it was moved. The rule (common/SMSaveSoon.h)
# built and run (test-smsavesoon.c: the design's transition rows), made-to-fail copies of the header that must FAIL; then, as built (the module read
# through tools/m08view.py): where the change is noted, the one write (SpringBoard's own call, DMSMSaveStages, unchanged), the waits, the ONE hold.
set -u
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-smsavesoon.XXXXXX"); trap 'rm -rf "$W"' EXIT
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
H=../common/SMSaveSoon.h
if ! xcrun clang -std=c11 -Wall -Wextra -Werror -o "$W/t" test-smsavesoon.c 2>"$W/cc"; then cat "$W/cc"; echo "FAIL  test-smsavesoon.c does not build"; exit 1; fi
"$W/t" > "$W/out" || { grep '^FAIL' "$W/out"; fails=1; }
tail -1 "$W/out"
# made-to-fail: each copy breaks one part of the rule and the same rows must fail
mtf() {   # mtf <name> <perl substitution>
  local d="$W/mtf$((++MTFN))"; mkdir -p "$d/common" "$d/tools"
  perl -pe "$2" $H > "$d/common/SMSaveSoon.h"; cp test-smsavesoon.c "$d/tools/"
  if cmp -s $H "$d/common/SMSaveSoon.h"; then echo "FAIL  made-to-fail ($1): the substitution changed nothing"; fails=1; return; fi
  check "made-to-fail: $1 is caught" "xcrun clang -std=c11 -w -o $d/t $d/tools/test-smsavesoon.c && ! $d/t > $d/out && grep -q '^FAIL' $d/out"
}
MTFN=0
mtf "the quiet counted from the change only (a gesture's end ignored)" 's/double from = gestureEndedAt > changedAt \? gestureEndedAt : changedAt;/double from = changedAt;/'
mtf "a write while a gesture runs" 's/if \(gestureLive\) \{/if (0) {/'
mtf "a write while locked" 's/if \(!unlocked\) \{/if (0) {/'
mtf "the engine not asked" 's/if \(!hold \|\| !engine \|\| /if (!hold || /'
mtf "the hold not asked" 's/if \(!hold \|\| !engine \|\| /if (!engine || /'
mtf "a 0.5 s quiet" 's/#define MSBD_SM_SAVE_QUIET 1.5 /#define MSBD_SM_SAVE_QUIET 0.5 /'
# as built
python3 -I m08view.py ../statusbar > "$W/m08view.x" || { echo "FAIL  tools/m08view.py: the Stage Manager module as one text"; exit 1; }
X="$W/m08view.x"
fn() { awk -v s="$2" 'index($0, s) == 1 {f=1} f {print} f && /^}/ {exit}' "$1"; }
fn $X 'static BOOL DMSMSetWindowGeometry(NSString *key, CGPoint center, CGSize size) {' > "$W/geo"
fn $X 'static BOOL DMSMApplyPlacesMarkedIn(NSDictionary<NSString *, id> *bundleToLayout, id stage, NSSet<NSString *> *placedByUser) {' > "$W/places"
fn $X 'static void DMSMSaveStagesSoon(NSString *why) {' > "$W/soon"
fn $X 'static void DMSMSaveSoonLook(void) {' > "$W/look"
fn $X 'static void DMSMSaveSoonAfter(double s) {' > "$W/after"
fn $X 'static void DMSMSaveStages(void) {' > "$W/save"
fn $X 'static void DMSMGTBegin(id self, SEL _cmd) {' > "$W/gtb"
fn $X 'static void DMSMGTDidComplete(id self, SEL _cmd) {' > "$W/gte"
fn $X 'static BOOL DMSMGTMovesWindow(id t) {' > "$W/moves"
check "the hold: ONE switch, MSBD_SM_SAVE_ON_MOVE 1 in common/SMSaveSoon.h, not defined anywhere else; the module includes the rule" \
  "grep -q '^#define MSBD_SM_SAVE_ON_MOVE 1 ' $H && [ \$(grep -rl 'define MSBD_SM_SAVE_ON_MOVE' ../statusbar ../common | wc -l) = 1 ] && grep -q '^#include \"../common/SMSaveSoon.h\"' ../statusbar/MSBDStageManagerInternal.h"
check "a window placed (our title bar's drop, the keys, the window API): noted after the stage changed in the model, before the request" \
  "awk '/if \\(!newStage \\|\\| !DMSMReplaceStage\\(stage, newStage\\)\\) return NO;/{a=NR} /DMSMSaveStagesSoon\\(@\"a window placed\"\\);/{b=NR} /return DMSMRequestWindow\\(DMSMItemKey\\(item\\), a, -1\\);/{c=NR} END{exit !(a && b == a + 1 && c == b + 1)}' $W/geo"
check "windows placed together (Fit to Window, Swap, the layouts): noted once the request went in, not when refused or when nothing moves" \
  "awk '/if \\(!moves\\) \\{ DMLog/{a=NR} /if \\(!DMSMRequestOn\\(DMSMStageDisplayIdentity\\(stage\\), nil, plan, nil, frontEntity\\)\\) \\{ DMLog\\(@\"\\[sm\\] layouts refused\"\\); return NO; \\}/{b=NR} /DMSMSaveStagesSoon\\(@\"windows placed together\"\\);/{c=NR} END{exit !(a && b > a && c == b + 1)}' $W/places && [ \$(grep -c DMSMSaveStagesSoon $W/places) = 1 ]"
check "Stage Manager's own drag and resize: noted at the transaction's begin and again at its end (the quiet from the end); any other gesture's end looks at a pending write" \
  "grep -qF 'if (DMSMGTMovesWindow(self)) DMSMSaveStagesSoon(@\"Stage Manager'\"'\"'s own drag or resize\");' $W/gtb \
   && grep -qF 'if (DMSMGTMovesWindow(self)) DMSMSaveStagesSoon(@\"Stage Manager'\"'\"'s own drag or resize\"); else DMSMSaveStagesLook();' $W/gte \
   && awk '/gSMGestureEndedAt = CACurrentMediaTime\\(\\);/{a=NR} /DMSMSaveStagesLook\\(\\);/{b=NR} END{exit !(a && b > a)}' $W/gte \
   && grep -qF 'drag = objc_getClass(\"SBWindowDragGestureWorkspaceTransaction\");' $W/moves && grep -qF 'return DMSMGTGetter(t, lr, '\"'\"'B'\"'\"') && ((BOOL (*)(id, SEL))objc_msgSend)(t, lr);' $W/moves"
check "noted only with the hold on and Stage Manager as our engine; the newest change time kept, the changes counted, a look after the quiet" \
  "grep -qF 'if (!MSBD_SM_SAVE_ON_MOVE || !DMSMEngine()) return;' $W/soon && grep -qF 'gSMSaveChangedAt = CACurrentMediaTime(); gSMSaveChanges++; gSMSaveWhy = why;' $W/soon && grep -qF 'DMSMSaveSoonAfter(MSBD_SM_SAVE_QUIET);' $W/soon"
check "one look queued at a time (it reads the newest change when it runs)" \
  "grep -qF 'if (gSMSaveLookQueued) return;' $W/after && [ \$(grep -c dispatch_after $W/after) = 1 ] && grep -qF 'gSMSaveLookQueued = NO; DMSMSaveSoonLook();' $W/after"
check "the look asks the rule with the real states (engine, gesture, lock, screen) and writes ONLY through DMSMSaveStages, once, after clearing the pending change" \
  "grep -qF 'MSBDSMSaveStep step = MSBDSMSaveDecide(MSBD_SM_SAVE_ON_MOVE, DMSMEngine(), DMSMGestureLive(), DMScreenOnAndUnlocked(), !gDMScreenOff, CACurrentMediaTime(), gSMSaveChangedAt, gSMGestureEndedAt, &wait);' $W/look \
   && [ \$(grep -c 'DMSMSaveStages();' $W/look) = 1 ] && ! grep -q '_persist' $W/look \
   && awk '/gSMSaveChangedAt = 0; gSMSaveChanges = 0;/{a=NR} /if \\(step != MSBDSMSaveNow\\)/{b=NR} /DMSMSaveStages\\(\\);/{c=NR} END{exit !(a && b > a && c > b)}' $W/look"
check "locked or the screen off: the lock and screen notifications registered once, each only looking when a change is pending; no look with the screen off" \
  "grep -qF 'if (!gSMSaveBackWatch) {' $W/look && grep -qF 'notify_register_dispatch(\"com.apple.springboard.lockstate\", &tokLock, dispatch_get_main_queue(), ^(int t) { (void)t; if (gSMSaveChangedAt > 0) DMSMSaveSoonAfter(0.4); });' $W/look \
   && grep -qF 'notify_register_dispatch(\"com.apple.springboard.hasBlankedScreen\", &tokBlank, dispatch_get_main_queue(), ^(int t) { (void)t; if (gSMSaveChangedAt > 0) DMSMSaveSoonAfter(0.4); });' $W/look && grep -qF 'if (wait > 0) DMSMSaveSoonAfter(wait);' $W/look"
check "T7: the start's bar re-fit keeps its own write, DMSMSaveStages unchanged (SpringBoard's -_persistSynchronously, type-checked)" \
  "grep -qF 'if (!DMMSWHasMethod(recents ? object_getClass(recents) : Nil, @\"_persistSynchronously\", @\"v@:\")) {' $W/save && grep -qF '@try { ((void (*)(id, SEL))objc_msgSend)(recents, NSSelectorFromString(@\"_persistSynchronously\")); }' $W/save \
   && grep -qF '^{ DMSMSaveStages(); DMRefitTopDone(2); DMSMNoteStagesBar(); });' $X"
check "the module notes changes at those four places only" "[ \$(grep -c 'DMSMSaveStagesSoon(@' $X) = 4 ] && [ \$(grep -c 'DMSMSaveStagesLook()' $X) = 1 ]"
[ $fails = 0 ] && echo "test-smsavesoon: ALL PASS" || echo "test-smsavesoon: SOME FAILED"
exit $fails
