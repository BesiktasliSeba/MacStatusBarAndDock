#!/bin/bash
# Mac test of 1.8.9.7's Lock Screen notification group moves (common/NotifGroupFeel.h, test-notifgroupfeel.c): a tap on an app in the strip
# opens its cards with a spring, switches to another app's quicker, closes them with a fading picture; nothing else moves; Reduce Motion
# fades only -- then the wiring in macsettings/MacLockScreen.x: only the tap goes through MLNotifTapMove, iPadOS's list changes at once with
# no animation of its own, each card goes back to the look iPadOS gave it, the picture is ours and goes at every end, the user block moves
# in the same animation. Made-to-fail copies of the rule and of each site: each must fail. Mac only.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
clang -O2 -Wall -Wno-unused-function -o "$W/t" test-notifgroupfeel.c
"$W/t"
clang -O2 -Wall -Wno-unused-function -DMSBD_FEEL_FB14_SHIPPED=0 -o "$W/t0" test-notifgroupfeel.c
"$W/t0" | sed 's/^/held: /'
fails=0
H=../common/NotifGroupFeel.h
fn() { awk -v h="$2" 'index($0, h) == 1 {f=1} f {print} f && /^[}]/ {exit}' "$1"; }
sites() {   # $1 dir with common/ macsettings/
  local n=0 X=$1/macsettings/MacLockScreen.x tap move fo col
  tap=$(fn "$X" 'static void MLNotifTapSection(NSString *secID) {'); move=$(fn "$X" 'static void MLNotifTapMove(NSString *was, NSString *now, void (^sync)(void)) {')
  fo=$(fn "$X" 'static void MLNotifFailOpenRestore(const char *reason, BOOL unmountStrip, BOOL clearModel) {'); col=$(fn "$X" 'static void MLNotifCollapseExpandedCards(void) {')
  sc() { if ! eval "$2"; then echo "  site FAIL  $1"; n=$((n+1)); fi; }
  sc "the hold switch ships (1)" "grep -qx '#define MSBD_FEEL_FB14_SHIPPED 1   // (hold switch: 0 = every change of the list instant, as before)' $1/common/NotifGroupFeel.h"
  sc "MacLockScreen.x has the rule and MSBAnimate" "grep -q '^#include \"../common/NotifGroupFeel.h\"' $X && grep -q '^#include \"../common/ReduceMotion.h\"' $X"
  sc "a tap: the app shown before it kept, then the toggle, then the sync through the move" \
    "printf 2>/dev/null '%s\n' \"\$tap\" | grep -qF 'NSString *was = [gNotifModel.selectedSection copy];' && printf 2>/dev/null '%s\n' \"\$tap\" | grep -qF 'MLNotifTapMove(was, gNotifModel.selectedSection, ^{ MLNotifSyncSLVC(\"tap\"); });' && [ \$(printf 2>/dev/null '%s\n' \"\$tap\" | grep -n 'was = ' | cut -d: -f1) -lt \$(printf 2>/dev/null '%s\n' \"\$tap\" | grep -n 'toggleSectionSelection' | cut -d: -f1) ]"
  sc "  ... the only way in: every other sync (appear, wake, adjunct layout, clear, screen off, fail-open) stays instant" "[ \$(grep -c 'MLNotifTapMove(' $X) = 3 ]"
  sc "iPadOS's own list never animates its reveal (ours moves the cards)" "! grep -qE 'MLNotifCallSLVCReveal\\([a-z]+, (YES|NO), YES\\)' $X"
  sc "the move: only with the list on the Lock Screen's face, the part on, no fault; none: the sync as before" \
    "printf 2>/dev/null '%s\n' \"\$move\" | grep -qF 'BOOL shown = gFaceUp && lv.window && !lv.window.hidden && lv.superview' && printf 2>/dev/null '%s\n' \"\$move\" | grep -qF '&& MLNotifFeatureEnabled() && !MLNotifDebugFault();' && printf 2>/dev/null '%s\n' \"\$move\" | grep -qF 'if (m.kind == kMSBDNotifMoveNone) { sync(); return; }' && printf 2>/dev/null '%s\n' \"\$move\" | grep -qF 'MSBReduceMotion());'"
  sc "  ... the list's change at once, laid out (the cards made at their places), the user block put back where it was" \
    "printf 2>/dev/null '%s\n' \"\$move\" | grep -A5 -F '[UIView performWithoutAnimation:^{' | head -6 | tr -d ' \n' | grep -qF '[UIViewperformWithoutAnimation:^{sync();[lvsetNeedsLayout];[lvlayoutIfNeeded];if(!CGRectIsNull(userWas)&&gUser.superview==mp)gUser.frame=userWas;}];' && printf 2>/dev/null '%s\n' \"\$move\" | grep -qF 'CGRect userWas = gUser.superview == mp ? gUser.frame : CGRectNull;'"
  sc "  ... a card shown before an open stays still; at most five move" \
    "printf 2>/dev/null '%s\n' \"\$move\" | grep -qF 'before = MLNotifCardsShown(lv);' && printf 2>/dev/null '%s\n' \"\$move\" | grep -qF 'if ([before indexOfObjectIdenticalTo:c] != NSNotFound) continue;' && printf 2>/dev/null '%s\n' \"\$move\" | grep -qF 'if (i >= kMSBDNotifMaxCards) break;'"
  sc "  ... a card starts nearly clear (never 0: the list walk's cut) from the far place, and goes back to the alpha and transform iPadOS gave it" \
    "printf 2>/dev/null '%s\n' \"\$move\" | grep -qF 'c.alpha = kMSBDNotifAlphaFloor; c.transform = CGAffineTransformConcat(t, far);' && printf 2>/dev/null '%s\n' \"\$move\" | grep -qF '^{ c.alpha = a; c.transform = t; }' && printf 2>/dev/null '%s\n' \"\$move\" | grep -qF 'if (!(a > kMSBDNotifAlphaFloor)) continue;' && fn $X 'static void MLListBottomWalk(UIView *v, UIView *cv, CGFloat *bottom, int depth) {' | sed -n 2p | grep -qxF '    if (depth > 9 || v.hidden || v.alpha < 0.01) return;'"
  sc "  ... each card after the one above it" "printf 2>/dev/null '%s\n' \"\$move\" | grep -qF 'MSBAnimate(m.duration, MSBDNotifCardDelay(m, i), m.damping, opts,'"
  sc "  ... a close: a picture of the cards, ours (the coexistence tag), not touchable, kept to be dropped" \
    "printf 2>/dev/null '%s\n' \"\$move\" | grep -qF 'snap = [lv snapshotViewAfterScreenUpdates:NO];' && printf 2>/dev/null '%s\n' \"\$move\" | grep -qF 'MLTagOurs(snap.layer);' && printf 2>/dev/null '%s\n' \"\$move\" | grep -qF 'snap.userInteractionEnabled = NO;' && printf 2>/dev/null '%s\n' \"\$move\" | grep -qF 'gNotifCloseSnap = snap;'"
  sc "  ... one animation fades it and lays the main page out (the user block to its new place), and drops it at its end" \
    "printf 2>/dev/null '%s\n' \"\$move\" | grep -qF 'if (snap) { snap.alpha = 0.0; snap.transform = far; }' && printf 2>/dev/null '%s\n' \"\$move\" | grep -A3 -F 'if (snap) { snap.alpha = 0.0;' | grep -qF '[mp setNeedsLayout];' && printf 2>/dev/null '%s\n' \"\$move\" | grep -A3 -F 'if (snap) { snap.alpha = 0.0;' | grep -qF '[mp layoutIfNeeded];' && printf 2>/dev/null '%s\n' \"\$move\" | grep -qF 'if (snap && gNotifCloseSnap == snap) MLNotifDropCloseSnap();'"
  sc "the picture goes at the next tap, at the fail-open and when the cards are put away (screen off, the Lock Screen gone)" \
    "printf 2>/dev/null '%s\n' \"\$move\" | sed -n 2p | grep -qx '    MLNotifDropCloseSnap();' && printf 2>/dev/null '%s\n' \"\$fo\" | sed -n 2p | grep -qx '    MLNotifDropCloseSnap();' && printf 2>/dev/null '%s\n' \"\$col\" | sed -n 2p | grep -qx '    MLNotifDropCloseSnap();' && grep -qx 'static __weak UIView \\*gNotifCloseSnap;' $X"
  return $n
}
mkdir -p "$W/s"; cp -R ../common ../macsettings "$W/s/"
out=$(sites "$W/s") && echo "PASS  site checks" || { echo "$out"; echo "FAIL  site checks"; fails=1; }
mut() {
  rm -rf "$W/m"; mkdir -p "$W/m"; cp -R "$W/s/common" "$W/s/macsettings" "$W/m/"
  python3 -I -c 'import sys; s=open(sys.argv[1]).read(); assert s.count(sys.argv[2])>=1; open(sys.argv[1],"w").write(s.replace(sys.argv[2],sys.argv[3],1))' "$W/m/$2" "$3" "$4" || { echo "FAIL  mutant $1: anchor missing"; fails=1; return; }
  if sites "$W/m" >/dev/null; then echo "FAIL  mutant $1 passed the site checks"; fails=1; else echo "PASS  mutant $1 is caught"; fi
}
X=macsettings/MacLockScreen.x
mut held common/NotifGroupFeel.h '#define MSBD_FEEL_FB14_SHIPPED 1' '#define MSBD_FEEL_FB14_SHIPPED 0'
mut wasafter $X '    NSString *was = [gNotifModel.selectedSection copy];
    [gNotifModel toggleSectionSelection:secID];' '    [gNotifModel toggleSectionSelection:secID];
    NSString *was = [gNotifModel.selectedSection copy];'
mut wakemoves $X 'MLNotifSyncSLVC("appear");' 'MLNotifTapMove(nil, gNotifModel.selectedSection, ^{ MLNotifSyncSLVC("appear"); });'
mut animreveal $X 'MLNotifCallSLVCReveal(slvc, YES, NO);' 'MLNotifCallSLVCReveal(slvc, YES, YES);'
mut notfaceup $X 'BOOL shown = gFaceUp && lv.window' 'BOOL shown = lv.window'
mut faultmoves $X '&& MLNotifFeatureEnabled() && !MLNotifDebugFault();' '&& MLNotifFeatureEnabled();'
mut nosyncwhennone $X 'if (m.kind == kMSBDNotifMoveNone) { sync(); return; }' 'if (m.kind == kMSBDNotifMoveNone) return;'
mut noreducemotion $X 'MSBReduceMotion());' '0);'
mut syncanimated $X '[UIView performWithoutAnimation:^{
        sync();' 'sync();
    [UIView performWithoutAnimation:^{'
mut userjumps $X '        if (!CGRectIsNull(userWas) && gUser.superview == mp) gUser.frame = userWas;
' ''
mut beforemoves $X '            if ([before indexOfObjectIdenticalTo:c] != NSNotFound) continue;
' ''
mut allcards $X '            if (i >= kMSBDNotifMaxCards) break;
' ''
mut fromzero $X 'c.alpha = kMSBDNotifAlphaFloor; c.transform' 'c.alpha = 0.0; c.transform'
mut forcedlook $X '^{ c.alpha = a; c.transform = t; }' '^{ c.alpha = 1.0; c.transform = CGAffineTransformIdentity; }'
mut hiddenshown $X '            if (!(a > kMSBDNotifAlphaFloor)) continue;
' ''
mut nostagger $X 'MSBAnimate(m.duration, MSBDNotifCardDelay(m, i), m.damping, opts,' 'MSBAnimate(m.duration, 0, m.damping, opts,'
mut untagged $X '            MLTagOurs(snap.layer);
' ''
mut snaptouch $X '            snap.userInteractionEnabled = NO;
' ''
mut snapnotkept $X '            gNotifCloseSnap = snap;
' ''
mut snapstays $X 'if (snap && gNotifCloseSnap == snap) MLNotifDropCloseSnap();' 'if (snap && gNotifCloseSnap == snap) {}'
mut userjumpsafter $X '        [mp setNeedsLayout];
        [mp layoutIfNeeded];
    }, ^(BOOL finished) {' '    }, ^(BOOL finished) {'
mut failopenkeeps $X 'static void MLNotifFailOpenRestore(const char *reason, BOOL unmountStrip, BOOL clearModel) {
    MLNotifDropCloseSnap();' 'static void MLNotifFailOpenRestore(const char *reason, BOOL unmountStrip, BOOL clearModel) {'
mut collapsekeeps $X 'static void MLNotifCollapseExpandedCards(void) {
    MLNotifDropCloseSnap();' 'static void MLNotifCollapseExpandedCards(void) {'
mut tapkeeps $X 'static void MLNotifTapMove(NSString *was, NSString *now, void (^sync)(void)) {
    MLNotifDropCloseSnap();' 'static void MLNotifTapMove(NSString *was, NSString *now, void (^sync)(void)) {'
mut walkcut $X 'if (depth > 9 || v.hidden || v.alpha < 0.01) return;
    NSString *c = NSStringFromClass([v class]);' 'if (depth > 9 || v.hidden || v.alpha < 0.05) return;
    NSString *c = NSStringFromClass([v class]);'
hmut() {
  rm -rf "$W/h"; mkdir -p "$W/h/common" "$W/h/tools"; cp test-notifgroupfeel.c "$W/h/tools/"
  python3 -I -c 'import sys; s=open(sys.argv[1]).read(); assert s.count(sys.argv[2])==1; open(sys.argv[3],"w").write(s.replace(sys.argv[2],sys.argv[4]))' $H "$2" "$W/h/common/NotifGroupFeel.h" "$3" || { echo "FAIL  rule mutant $1: anchor missing"; fails=1; return; }
  clang -O2 -Wall -Wno-unused-function -o "$W/h/t" "$W/h/tools/test-notifgroupfeel.c" 2>/dev/null || { echo "FAIL  rule mutant $1 does not build"; fails=1; return; }
  if "$W/h/t" >/dev/null; then echo "FAIL  rule mutant $1 passed"; fails=1; else echo "PASS  rule mutant $1 is caught"; fi
}
hmut instant '    if (!shown) return m;' '    return m;'
hmut background '    if (!shown) return m;' '    (void)shown;'
hmut slowopen 'm.kind = kMSBDNotifMoveOpen; m.duration = 0.32; m.damping = 0.88;' 'm.kind = kMSBDNotifMoveOpen; m.duration = 0.5; m.damping = 0.88;'
hmut bouncyclose 'm.kind = kMSBDNotifMoveClose; m.duration = 0.24; m.damping = 1.0;' 'm.kind = kMSBDNotifMoveClose; m.duration = 0.24; m.damping = 0.8;'
hmut switchasopen 'else if (hadSel && hasSel && !sameSel) {' 'else if (0) {'
hmut sameswitches 'else if (hadSel && hasSel && !sameSel) {' 'else if (hadSel && hasSel) {'
hmut rmmoves '    if (reduceMotion) { m.farScale = 1.0; m.farDy = 0.0; m.stagger = 0.0; }' '    if (reduceMotion) { m.farScale = 1.0; m.stagger = 0.0; }'
hmut rmstagger '    if (reduceMotion) { m.farScale = 1.0; m.farDy = 0.0; m.stagger = 0.0; }' '    if (reduceMotion) { m.farScale = 1.0; m.farDy = 0.0; }'
hmut floorlow '#define kMSBDNotifAlphaFloor 0.02' '#define kMSBDNotifAlphaFloor 0.005'
hmut uncapped '    if (i > kMSBDNotifMaxCards - 1) i = kMSBDNotifMaxCards - 1;' ''
hmut topwaits '    if (i <= 0 || !(m.stagger > 0.0)) return 0.0;' '    if (i < 0 || !(m.stagger > 0.0)) return 0.0; i++;'
[ $fails = 0 ] && echo "test-notifgroupfeel: all checks pass" || { echo "test-notifgroupfeel: FAILED"; exit 1; }
