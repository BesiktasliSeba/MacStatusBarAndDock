#!/bin/bash
# test-dotsnotch.sh (1.8.9.7; the owner, 8 Dec: with no window engine iPadOS's multitasking dots show, and the menu titles could sit under them):
# the titles go on past the dots, like a Mac's past its camera housing. The plain C of common/DotsNotch.h (test-dotsnotch.c, N1-N7), its
# made-to-fail copies, then the sites in statusbar/MSBDMenuBar.x: only real dots make a zone (nothing for an engine user: our hide keeps the
# affordance views hidden), the zones live for one layout's titles, DMLayoutTitle starts a title past them, the app's menus leave ours room past
# them, the bars follow the dots as they come, go and move. The bars themselves: test-barends.sh block D (every iPad width, the real layout).
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
python3 -I m04view.py ../statusbar > "$W/m04view.x" || { echo "FAIL  tools/m04view.py: the menu bar module as one text"; exit 1; }
fails=0
cp ../common/DotsNotch.h "$W/DotsNotch.h"
clang -O2 -Wall -Werror -Wno-unused-function -I"$W" -o "$W/t" test-dotsnotch.c -lm || { echo "FAIL  test-dotsnotch.c did not build"; exit 1; }
"$W/t" || fails=1

# made-to-fail copies of DotsNotch.h: each must fail N1-N7
mtf() {   # $1 what, $2 sed
  mkdir -p "$W/m"; sed -E "$2" ../common/DotsNotch.h > "$W/m/DotsNotch.h"
  cmp -s "$W/m/DotsNotch.h" ../common/DotsNotch.h && { echo "FAIL  made-to-fail ($1): the change did not apply"; fails=1; return; }
  clang -O2 -Wall -Wno-unused-function -I"$W/m" -o "$W/m/t" test-dotsnotch.c -lm 2>/dev/null || { echo "PASS  made-to-fail ($1): caught (does not build)"; return; }
  if "$W/m/t" > "$W/m/out.txt" 2>&1; then echo "FAIL  made-to-fail ($1): not caught"; fails=1
  else echo "PASS  made-to-fail ($1): caught ($(grep -o '^FAIL  N[0-9] ' "$W/m/out.txt" | sort | uniq -c | awk '{printf "%s%s x%s", s, $3, $1; s=", "}'))"; fi
}
mtf "the zone without the title gap" 's/\+ \(gap > 0\.0 \? gap : 0\.0\);$/+ 0.0;/'
mtf "the zone as wide as the dots view alone" 's/\(halfW > kMSBDDotsTouchHalf \? halfW : kMSBDDotsTouchHalf\)/halfW/'
mtf "the zones in the order the dots came" 's/^    while \(i > 0 && z->lo\[i - 1\] > mid - h\) .*$//'
mtf "only the first zone skipped" 's/for \(int i = 0; i < z->n && i < kMSBDNotchMax; i\+\+\) if/for (int i = 0; i < z->n \&\& i < 1; i++) if/'
mtf "a title ending at the zone's start moved too" 's/if \(x < z->hi\[i\] && x \+ w > z->lo\[i\]\)/if (x < z->hi[i] \&\& x + w >= z->lo[i])/'
mtf "no check for a middle that is not a number" 's/ \|\| mid != mid//'

# the sites (statusbar/MSBDMenuBar.x)
M="$W/m04view.x"
fnm() { awk -v h="$1" 'f == 0 && index($0, h) == 1 { f = 1 } f { print; n = gsub(/[{]/, "{"); m = gsub(/[}]/, "}"); d += n - m; if (n > 0) o = 1; if (o && d <= 0) exit }' "$M"; }
body() { awk 'index($0, "- (void)dm_layoutLogoBody {") == 1 { f = 1 } f { print } f && /^[}]/ { exit }' "$M"; }
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
check "DotsNotch.h is plain C, included by the menu bar, its touch area the one the status bar's hit test leaves to the dots (36 pt each side)" \
  "! grep -qE '@|UIKit|UIView|NSString' ../common/DotsNotch.h && grep -qF '#include \"../common/DotsNotch.h\"' $M && grep -qF '#define kMSBDDotsTouchHalf 36.0' ../common/DotsNotch.h && fnm 'static NSString *DMPointOnOneDots(UIView *aff, CGPoint p) {' | grep -qF 'CGRect area = CGRectMake(CGRectGetMidX(f) - 36.0, top, 72.0, MAX(34.0, CGRectGetMaxY(f)) - top);'"
check "the zones: found once per layout right before the app's name, cleared once right after the strip (before the date's turn lays the bar out again)" \
  "body | awk '/^    gDMNotchNow = DMDotsNotchFor\\(fg, rtl, k\\);$/{a=NR} /CGFloat appRight = DMLayoutTitle\\(/{b=NR} /^    DMStripLayout\\(fg, /{c=NR} /^    gDMNotchNow\\.n = 0;/{d=NR} /@try \\{ \\[self dm_layoutLogoBody\\]; \\}/{e=NR} END{exit !(a && a < b && b < c && c < d && d < e)}' && [ \$(grep -c 'gDMNotchNow = ' $M) = 1 ] && [ \$(grep -c 'gDMNotchNow\\.n = 0;' $M) = 1 ] && [ \$(grep -c '^static MSBDNotch gDMNotchNow;' $M) = 1 ]"
check "DMLayoutTitle: a title that would reach into a zone starts at its end (as wide as it would be drawn); no room left past it: hidden as any title without room" \
  "fnm 'static CGFloat DMLayoutTitle(UIView *fg, BOOL rtl, const void *labelKey, const void *buttonKey, const void *pillKey,' | awk '/if \\(gDMNotchNow\\.n > 0\\) \\{/{a=NR} /CGFloat past = MSBDNotchSkip\\(&gDMNotchNow, x, MIN\\(natural\\.CGSizeValue\\.width, maxW\\)\\);/{b=NR} /x = past; maxW = maxRight - x;/{c=NR} /if \\(maxW < kTitleMinShown\\) \\{ label\\.hidden = btn\\.hidden = pill\\.hidden = YES; return -1\\.0; \\}/{d=NR} /CGFloat w = MIN\\(natural\\.CGSizeValue\\.width, maxW\\)/{e=NR} END{exit !(a && a < b && b < c && c < d && d < e)}'"
check "the app's menus: with dots in the bar their room is checked past them (File with Edit after it, each other one), without them exactly as before" \
  "body | grep -qF '&& (gDMNotchNow.n > 0 ? DMAMNotchRoom(editStart, (const double[]){ DMAMTitleWidth(kMSBDAppMenuFile, timeFont), MAX(DMAMTitleWidth(@\"Edit\", timeFont), kTitleMinShown) }, 2, timeFont, amGap, titleMaxRight)' && body | grep -qF ': editStart + DMAMTitleWidth(kMSBDAppMenuFile, timeFont) <= titleMaxRight - amReserve - MAX(DMAMTitleWidth(@\"Edit\", timeFont), kTitleMinShown) - amGap)) {' && body | grep -qF 'if (gDMNotchNow.n > 0 ? !DMAMNotchRoom(x, (const double[]){ DMAMTitleWidth(t, timeFont) }, 1, timeFont, amGap, titleMaxRight)' && body | grep -qF ': x + DMAMTitleWidth(t, timeFont) > titleMaxRight - amReserve) break;'"
check "only real dots: SpringBoard's dots view on this bar's screen, in the bar at the screen's top, nothing of it hidden, not our Stage Manager engine's (kept invisible); the dots' own alpha never read (iPadOS 17 / 18 fade them in and out)" \
  "f=\$(fnm 'static MSBDNotch DMDotsNotchFor(UIView *fg, BOOL rtl, CGFloat k) {'); echo \"\$f\" | grep -qF 'if (!screen || DMSMEngine() || (!gDotsViews.count && !gDotsAffordance)) return z;' && echo \"\$f\" | grep -qF 'Class dotsClass = objc_getClass(\"SBTopAffordanceDotsView\");' && echo \"\$f\" | grep -qF 'if (!dots || dots.hidden || aff.hidden || !w || w.hidden || w.alpha < 0.01 || w.screen != screen) continue;' && echo \"\$f\" | grep -qF 'off = sup.hidden || sup.alpha < 0.01;' && echo \"\$f\" | grep -qF 'if (CGRectIsEmpty(f) || CGRectGetMinY(f) >= barH || CGRectGetMaxY(f) <= 0.0) continue;' && echo \"\$f\" | grep -qF 'MSBDNotchAdd(&z, rtl ? width - mid : mid, f.size.width / 2.0, kTitleGap * k);' && ! echo \"\$f\" | grep -qE '(dots|aff)\\.alpha'"
check "the bars follow the dots: the affordance view's layout and show / hide ask, once per turn of the main loop; a layout only when the dots in the bars changed, none at the start" \
  "[ \$(grep -c '^    DMDotsNotchWatch();\$' $M) = 2 ] && awk '/^%hook _SBTopAffordanceView\$/{f=1} f&&/^%end\$/{exit} f&&/DMDotsNotchWatch\\(\\);/{n++} END{exit n != 2}' $M && f=\$(fnm 'static void DMDotsNotchWatch(void) {'); echo \"\$f\" | grep -qF 'static NSString *seen = @\"\";' && echo \"\$f\" | grep -qF 'if ([now isEqualToString:seen]) return;' && echo \"\$f\" | grep -qF 'for (UIView *fg in gCopies.allObjects) [fg setNeedsLayout];'"
check "no em or en dash in the test or DotsNotch.h" "! grep -q \$'\\xe2\\x80\\x94\\|\\xe2\\x80\\x93' test-dotsnotch.c test-dotsnotch.sh ../common/DotsNotch.h"
[ "$fails" = 0 ] && echo "test-dotsnotch: all pass" || { echo "test-dotsnotch: FAILED"; exit 1; }
