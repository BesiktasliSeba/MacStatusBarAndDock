#!/bin/bash
# test-halfbars.sh: the bars of Split View's halves and of a Slide Over window, no window engine (test-halfbars.m): the clock balancer, the titles of
# a bar without the time and the dots' zones as built, cut out of statusbar/MSBDBarLook.x, with common/DotsNotch.h and common/BarEnds.h, run with
# stand-ins for UIKit; then the places in the bar's layout that use them; then made-to-fail copies. MSBD_TEST_LOOK: another MSBDBarLook.x, e.g. an
# older build's (parts it does not have yet are filled with nothing, so that every check still runs and fails there).
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "${W:?}"' EXIT
X=${MSBD_TEST_LOOK:-../statusbar/MSBDBarLook.x}; L=../statusbar/MSBDBarLayout.x; N=../common/DotsNotch.h
fn() { awk -v s="$2" 'index($0, s) == 1 && !f {f=1; print; if ($0 ~ /[;}] *(\/\/.*)?$/ && $0 !~ /\{ *(\/\/.*)?$/) exit; next} f {print} f && /^}/ {exit}' "$1"; }
build() {   # $1 MSBDBarLook.x, $2 DotsNotch.h, $3 out dir
  mkdir -p "$3"
  {
    cat "$2"
    grep -q 'MSBDNotchDateEnd(' "$2" || echo 'static inline double MSBDNotchDateEnd(const MSBDNotch *z, double leadNoDate, double gap) { return 0.0; }'
    grep -E '^#define DM_AM_(LABELS|BUTTONS|PILLS) ' ../statusbar/MSBDMenuBarCore.h
    fn "$1" 'MSBD_MENU_BAR_SHARED BOOL DMLabelShown(UIView *v)'
    fn "$1" 'MSBD_MENU_BAR_SHARED CGFloat DMEffectiveAlpha(UIView *v) {'
    fn "$1" 'MSBD_MENU_BAR_SHARED MSBDNotch DMDotsNotchFor(UIView *fg, BOOL rtl, CGFloat k) {'
    if grep -q '^static void DMTitlesKeepClear(' "$1"; then
      grep '^MSBD_MENU_BAR_SHARED const void \*kTitlesOffKey = ' "$1"
      fn "$1" 'static void DMTitlesKeepClear(UIView *fg, BOOL rtl, CGFloat iconsLead, CGFloat k) {'
    else echo 'static void DMTitlesKeepClear(UIView *fg, BOOL rtl, CGFloat iconsLead, CGFloat k) {}'; fi
    fn "$1" 'MSBD_MENU_BAR_SHARED UIView *DMTrailingContainer(UIView *fg) {'
    fn "$1" 'MSBD_MENU_BAR_SHARED BOOL DMLayoutWithoutClock(UIView *fg) {'
    # from the balancer's class to its end, then the starter (the debug part between them is not cut)
    awk '/^@interface DMClockBalancer : NSObject$/{f=1} f{print} f&&/^@implementation DMClockBalancer$/{i=1} i&&/^@end$/{exit}' "$1"
    fn "$1" 'MSBD_MENU_BAR_SHARED void DMStartClockBalanceIfNeeded(void) {'
  } > "$3/halfbars-gen.h"
  clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable -I"$3" -framework Foundation -framework CoreGraphics -o "$3/t" test-halfbars.m 2> "$3/cc" || { cat "$3/cc"; return 99; }
  [ -s "$3/cc" ] && { echo "FAIL  warnings:"; cat "$3/cc"; return 98; }
  return 0
}
rc=0
build "$X" "$N" "$W/real" || { echo "FAIL  the sources as built did not build"; exit 1; }
"$W/real/t" || rc=1
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; rc=1; fi; }
if [ -z "${MSBD_TEST_LOOK:-}" ]; then
  nc() { fn "$X" 'MSBD_MENU_BAR_SHARED BOOL DMLayoutWithoutClock(UIView *fg) {'; }
  check "the layout without a clock asks for it on both its ways: with status icons (after ours are placed) and with none (a Slide Over window)" \
    "[ \$(nc | grep -c 'DMTitlesKeepClear(') = 2 ] && nc | awk '/if \\(!trailing\\) \\{/{a=NR} /^        DMTitlesKeepClear\\(fg, rtl, CGFLOAT_MAX, .*return NO;\$/{b=NR} END{exit !(a && b > a && b <= a + 4)}' && nc | awk '/closeUp\\(kSSHIconKey, kSSHButtonKey\\);\$/{a=NR} /^    DMTitlesKeepClear\\(fg, rtl, left, k\\);/{b=NR} END{exit !(a && b == a + 1)}'"
  check "the layout with the clock forgets what was taken away before it places the titles" \
    "awk '/^- \\(void\\)dm_layoutLogoBody \\{/{f=1} f&&/objc_setAssociatedObject\\(fg, kTitlesOffKey, nil,/{a=NR} f&&/CGFloat appRight = DMLayoutTitle\\(/{b=NR} f&&/^}/{exit} END{exit !(a && b && a < b)}' $L"
  check "the date's place in the layout: it gives way to the titles or to the dots, whichever reach further" \
    "grep -qF 'if (MSBDBarDateShows(tw > 0, !dateOff, MAX(leftEnd, MSBDNotchDateEnd(&pillNotch, dateOff ? rightLead : rightLeadOther, endsGap)), dateOff ? rightLeadOther : rightLead, endsGap) == dateOff) {' $L"
  mtf() {   # $1 what, $2 look or notch, $3 sed, $4 the check that must catch it
    local lx=$X nx=$N; mkdir -p "$W/m"; rm -f "$W/m/t"
    if [ "$2" = look ]; then lx="$W/m/look.x"; sed -E "$3" "$X" > "$lx"; cmp -s "$lx" "$X" && { echo "FAIL  made to fail ($1): the change did not apply"; rc=1; return; }
    else nx="$W/m/notch.h"; sed -E "$3" "$N" > "$nx"; cmp -s "$nx" "$N" && { echo "FAIL  made to fail ($1): the change did not apply"; rc=1; return; }; fi
    build "$lx" "$nx" "$W/m" > "$W/m/log" || { echo "FAIL  made to fail ($1): did not build"; cat "$W/m/log"; rc=1; return; }
    if "$W/m/t" > "$W/m/out" 2>&1; then echo "FAIL  made to fail ($1): the test still passes"; rc=1
    elif grep -q "^FAIL  $4" "$W/m/out"; then echo "PASS  made to fail ($1): caught ($(grep '^FAIL' "$W/m/out" | awk '{ print $2 }' | sort -u | tr '\n' ' ' | sed 's/ $//'))"
    else echo "FAIL  made to fail ($1): not caught by $4"; rc=1; fi
  }
  mtf "the clock chosen by opacity alone, as until 1.9.2" look 's/^        NSArray<UIView \*> \*can = DMCopiesWithTime\(group\);.*$/        NSArray<UIView *> *can = group;/' H1
  mtf "a change of who has the time does not start the balancing again" look 's/, DMEffectiveAlpha\(fg\), DMCopyHasTime\(fg\)\]/, DMEffectiveAlpha(fg), 0]/' H1
  mtf "the titles stay as they are" look 's/^    if \(from == DBL_MAX\) return;.*$/    return;/' T1
  mtf "only the title over the dots goes, the ones after it stay" look 's/ < from - 0\.5\) continue;/ != from) continue;/' T1
  mtf "a title taken away does not come back" look 's/^    for \(UIView \*v in off\) v\.hidden = NO;$//' T5
  mtf "the dots looked for at the top of the screen only" look 's/^        f = \[fg convertRect:f fromCoordinateSpace:.*$/        f = CGRectOffset(f, [fg convertPoint:CGPointZero fromCoordinateSpace:screen.coordinateSpace].x, 0);/' T6
  mtf "our icons only moved along, as until 1.9.4: hidden in the first half, away after the swap" look 's/^    BOOL anew = .*$/    BOOL anew = NO;/' W1
  mtf "placed anew on the Lock Screen too" look 's/ \&\& !DMBarLockedNow\(\) \&\& !\[objc_getAssociatedObject\(fg, kBarLookLockedKey\) boolValue\];$/;/' W5
  mtf "a second Wi-Fi icon in a bar that is not ours" look 's/^    BOOL anew = objc_getAssociatedObject\(fg, kLogoKey\) != nil \&\& /    BOOL anew = /' W7
  mtf "an icon without a place stays where it was" look 's/^        icon\.hidden = btn\.hidden = !show;$//' W4
  mtf "our icons stay in a Slide Over window's bar" look 's/^        for \(size_t i = 0; anew \&\& i < sizeof own.*$//' W10
  mtf "our icons on the dots of a narrow half" look 's/^    if \(anew\) dots = DMDotsNotchFor\(fg, rtl, k\);$//' W8
  mtf "an icon to tap in the touch area of the dots" notch 's/\(tapped \? 0\.0 : kMSBDDotsTouchHalf \/ 2\.0\)/kMSBDDotsTouchHalf \/ 2.0/' W9
  mtf "the mute icon taken for one to tap" notch 's/\(tapped \? 0\.0 : kMSBDDotsTouchHalf \/ 2\.0\)/0.0/' W8
  mtf "titles come back on a locked bar" look 's/^    if \(DMBarLockedNow\(\)\) return;   \/\/ \(every title.*$//' T9
  mtf "the date does not mind the dots" notch 's/^    return e;.*$/    return 0.0;/' E1
fi
[ $rc = 0 ] && echo "test-halfbars: all pass" || echo "test-halfbars: FAILED"
exit $rc
