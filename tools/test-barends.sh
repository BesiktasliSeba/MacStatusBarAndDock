#!/bin/bash
# test-barends.sh: the menu bar's two ends never meet (1.8.8.1; the owner, 21 Nov: in portrait on the smaller iPads, do the app's menus in the bar reach
# the right side?). The real code of the bar's layout from statusbar/StatusBar.x (from the end of the traffic lights to the items' colour: the
# titles and the whole right end) with the real helpers it calls from StatusBar.x, AppMenus.h, BatteryMenu.h, WiFiMenu.h and BarUnlock.h, and
# common/BarEnds.h, built for the Mac (Mac Catalyst) and run in bars of every iPad's portrait width (744 mini, 768 Air 2 / 9.7, 810 9th gen,
# 820 Air / 10th gen, 834 11", 1024 12.9") at each Menu Bar Size, with three right ends (light, heavy, the most iPadOS 15-18 shows at once with
# ours; 1.8.8.2: and one where iPadOS's AirPods item is the first thing of it) and three sets of titles, left to right and right to left, from
# either date state (test-barends.m). With F3's AirPods button and the battery's button, the real code of both (statusbar/AirPodsMenu.h,
# statusbar/BatteryMenu.h) on iPadOS's bar as they read it: no title's touch area meets one of the right end's (C9), and both buttons stay over
# their items after the layout, the date's turn included (C10); where the tree's F3 covers the glyph alone too (the 1.8.8.1.1 rework,
# DMAPBluetoothState), a fifth right end with that glyph alone first (TB_AP_GLYPH) and a made-to-fail copy for it. BE_SB_X: another StatusBar.x (e.g.
# 1.8.8's, which must fail); BE_ENDS: another BarEnds.h; BE_BEFORE_X: 1.8.8's StatusBar.x for C3 (wherever 1.8.8's titles end a title gap or
# more before its right end, every frame as 1.8.8 lays it out); BE_TABLE=1: the numbers, per width and size. Then site checks and made-to-fail copies.
# 1.8.8.2 (Scroll Menus That Don't Fit): statusbar/MenuStrip.h and common/MenuStrip.h are the real code too, and every bar runs with the switch off
# and on (test-barends.m S0-S8: where the two ends' rule left the app's menus out, the strip). With BE_SB_X a StatusBar.x without the strip's call
# (1.8.8.1.1's) fails S0: the app's menus left out with the switch on.
# 1.8.9.5 (the owner, 4 Dec: Safari on the 11" in landscape, a wide empty gap before our Go): no half-bar cap (C2: the titles use the room up to the
# right end, no gap inside them wider than a title gap), the Live Activities' pills part of the right end, the strip's chevron right after its last
# title with ours right after it (S2, S8, S11, S12), the real title sets of Safari, Maps and Settings. Made-to-fail copies put each back.
# 1.8.9.7 (the owner, 8 Dec: with no window engine iPadOS's multitasking dots show, and the titles could sit under them): common/DotsNotch.h is the
# real code too, and block D runs every iPad width with the dots in the bar (full screen, Split View, Slide Over; test-barends.m D1-D6): the titles
# go on past them. Everywhere else no dots are in the bar, so every other block is the bar as before (BE_DUMP_ONLY=1: the main loop's dump only,
# for a before / after compare of the same bars on two trees). BE_NOTCH: another DotsNotch.h.
cd "$(dirname "$0")" || exit 1
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
[ -d "$FW/UIKit.framework" ] || { echo "FAIL  no Mac Catalyst UIKit in $SDK"; exit 1; }
if [ -n "$BE_KEEP" ]; then W=$BE_KEEP; mkdir -p "$W"; else W=$(mktemp -d); trap 'rm -rf "$W"' EXIT; fi
python3 -I m04view.py ../statusbar > "$W/m04view.x" || { echo "FAIL  tools/m04view.py: the menu bar module as one text"; exit 1; }
awk '/^\/\/ ==== SECTION: AirPodsMenu ====$/{f=1;next} /^\/\/ ==== END SECTION: AirPodsMenu ====$/{exit} f{print}' ../statusbar/MSBDSystemMenus.m > "$W/AirPodsMenu.h"
awk '/^\/\/ ==== SECTION: BatteryMenu ====$/{f=1;next} /^\/\/ ==== END SECTION: BatteryMenu ====$/{exit} f{print}' ../statusbar/MSBDSystemMenus.m > "$W/BatteryMenu.h"
awk '/^\/\/ ==== SECTION: WiFiMenu ====$/{f=1;next} /^\/\/ ==== END SECTION: WiFiMenu ====$/{exit} f{print}' ../statusbar/MSBDSystemMenus.m > "$W/WiFiMenu.h"
awk '/^\/\/ ==== SECTION: MenuStrip\.h ====$/{f=1;next} /^\/\/ ==== END SECTION: MenuStrip\.h ====$/{exit} f{print}' "$W/m04view.x" > "$W/MenuStrip.h"
awk '/^\/\/ ==== SECTION: AppMenus\.h ====$/{f=1;next} /^\/\/ ==== END SECTION: AppMenus\.h ====$/{exit} f{print}' "$W/m04view.x" > "$W/AppMenus.h"
if [ -n "${BE_SB_X:-}" ]; then X0="$BE_SB_X"; else mkdir -p "$W/sb0"; { awk '/^\/\/ ===== end Haptic Touch menus wait =====$/{print; exit} {print}' ../statusbar/StatusBar.x; awk '/^MSBD_INTERNAL .* MSBDMenu_/{exit} /^\/\/ ==== SECTION: (AppMenus|MenuStrip|EditMenuRoom|BarReveal)\.h ====$/{s=1;next} /^\/\/ ==== END SECTION: (AppMenus|MenuStrip|EditMenuRoom|BarReveal)\.h ====$/{s=0;next} /^\/\/ ---- Intra-module forward declarations ----$/{b=1;next} b && !s{print}' "$W/m04view.x"; awk 'f{print} /^\/\/ ===== end Haptic Touch menus wait =====$/{f=1}' ../statusbar/StatusBar.x; } > "$W/sb0/StatusBar.x"; X0="$W/sb0/StatusBar.x"; fi; E0=${BE_ENDS:-../common/BarEnds.h}; AP0="$W/AirPodsMenu.h"; MS0="$W/MenuStrip.h"; MC0=../common/MenuStrip.h; NC0=${BE_NOTCH:-../common/DotsNotch.h}
AM="$W/AppMenus.h"; BM="$W/BatteryMenu.h"; WM="$W/WiFiMenu.h"; BU=../statusbar/BarUnlock.h; SM0=../statusbar/MSBDSystemMenus.m
fn() { awk -v h="$2" 'f == 0 && index($0, h) == 1 { f = 1 } f { print; n = gsub(/[{]/, "{"); m = gsub(/[}]/, "}"); d += n - m; if (n > 0) o = 1; if (o && d <= 0) exit }' "$1"; }   # a function by its first line
line() { awk -v h="$2" 'index($0, h) == 1 { print; exit }' "$1"; }

build() {   # $1 StatusBar.x, $2 BarEnds.h, $3 dir, $4 quiet, $5 statusbar/AirPodsMenu.h, $6 statusbar/MenuStrip.h, $7 common/MenuStrip.h, $8 common/DotsNotch.h (default the tree's)
  local X=$1 d=$3 AP=${5:-$AP0} MS=${6:-$MS0} MC=${7:-$MC0} NC=${8:-$NC0}; mkdir -p "$d"
  if [ -f "$2" ]; then cp "$2" "$d/BarEnds.h"; else : > "$d/BarEnds.h"; fi
  cp "$NC" "$d/DotsNotch.h" 2>/dev/null || { echo "FAIL  no $NC"; return 99; }
  # (the strip's two files: statusbar/MenuStrip.h whole, its include of the common one pointed at the copy beside it)
  cp "$MC" "$d/MenuStripC.h" 2>/dev/null || { echo "FAIL  no $MC"; return 99; }
  sed 's#"../common/MenuStrip.h"#"MenuStripC.h"#' "$MS" > "$d/menustrip.inc" 2>/dev/null && grep -q '^__attribute__((noinline)) static BOOL DMStripLayout(' "$d/menustrip.inc" \
    || { echo "FAIL  no strip layout in $MS"; return 99; }
  awk 'index($0, "static const CGFloat kAppGap = ") == 1 { f = 1 } f { print } f && index($0, "static const CGFloat kSpotHitSlop = ") == 1 { exit }' "$X" > "$d/consts.inc"
  { awk 'index($0, "static inline BOOL DMBarRTL(") == 1 { f = 1 } f { print } f && index($0, "static inline CGFloat DMBarShiftOf(") == 1 { exit }' "$X"
    fn "$X" 'static inline CGRect DMBarUntransformed(UIView *v) {'
    line "$X" 'static BOOL gApplyingClockTransform = NO;'
    fn "$X" 'static void DMShiftLabel(UIView *fg, UIView *label, CGFloat targetLeft) {'
    fn "$X" 'static BOOL DMLabelShown(UIView *v) {'
    fn "$X" 'static UIFont *DMTabularFont(UIFont *base) {'
    fn "$X" 'static NSString *DMDateString(void) {'
    fn "$X" 'static NSString *DMTimeString(void) {'
    line "$X" '#define kTitleMinShown 30.0'
    line "$X" 'static MSBDNotch gDMNotchNow;'
    fn "$X" 'static CGFloat DMLayoutTitle(UIView *fg, BOOL rtl, const void *labelKey, const void *buttonKey, const void *pillKey,'
    fn "$X" 'static BOOL DMLogoInkAt100(CGRect *ink) {'
    fn "$X" 'static UIImage *DMVPNGlyph(CGFloat textSize) {'
    fn "$X" 'static CGRect DMImageInkRect(UIImage *img) {'; } | sed -E 's/\[NSLocale autoupdatingCurrentLocale\]/TLocale()/g; s/\[NSDate date\]/TNow()/g' > "$d/helpers.inc"
  { line "$AM" 'static const void *kAMShownKey = &kAMShownKey;'
    fn "$AM" 'static void DMAMHideSlots(UIView *fg, NSUInteger from) {'
    fn "$AM" 'static CGFloat DMAMTitleWidth(NSString *text, UIFont *baseFont) {'
    grep -q '^static BOOL DMAMNotchRoom(' "$X" && fn "$X" 'static BOOL DMAMNotchRoom('; } > "$d/appmenus.inc"
  { fn "$BM" 'static UIImage *DMBattCCGlyph(CGFloat timePt) {'
    fn "$BM" 'static void DMBattCCLightCopy(UIView *fg) {'
    fn "$BM" 'static MSBDBattRightSide DMBattCCLayout(UIView *fg, BOOL rtl, CGFloat clockEdge,'; } > "$d/batt.inc"
  { fn "$WM" 'static UIImage *DMWiFiFanImage(NSInteger bars, CGFloat height) {'
    line "$WM" 'static const CGFloat kWiFiIconH = '
    fn "$WM" 'static CGFloat DMWiFiIconHeight(CGFloat k) {'
    fn "$WM" 'static UIView *DMWiFiMakeIcon(void) {'
    fn "$WM" 'static CGSize DMWiFiApplyIconState(UIView *icon, CGFloat k) {'
    fn "$WM" 'static CGFloat DMWiFiLayoutIcon(UIView *fg, CGFloat left, CGFloat midY, CGFloat k) {'; } > "$d/wifi.inc"
  { fn "$BU" 'static inline double MSBDTimeLabelWidth('
    if grep -q '^static UIImage \*DMMuteGlyph(' "$X"; then
      fn "$X" 'static UIImage *DMMuteGlyph(CGFloat iconH) {'
      fn "$X" 'static UIImageView *DMMuteIcon(UIView *fg, CGFloat k) {'
    else
      fn "$SM0" 'static UIImage *DMMuteGlyph(CGFloat iconH) {'
      fn "$SM0" 'static UIImageView *DMMuteIcon(UIView *fg, CGFloat k) {'
    fi; } > "$d/late.inc"
  # (1.8.8.2: the right end's two buttons over iPadOS's own items, as the layout places them -- the AirPods button, F3, then the battery's --
  #  the real code, cut as test-airpodsmenu cuts it, on iPadOS's bar as their readers see it: test-barends.m TBar)
  { line "$BM" 'static const void *kBattAXWasKey = '
    fn "$BM" 'static Class DMBattItemClass(void) {'
    fn "$BM" 'static BOOL DMBattViewShown(UIView *v, UIView *fg) {'
    fn "$BM" 'static NSArray<UIView *> *DMBattItemViews(UIView *fg) {'
    fn "$BM" 'static CGRect DMBattItemRect(UIView *fg, NSArray<UIView *> *views) {'
    fn "$BM" 'static void DMBattCoverAX(UIView *fg, NSArray<UIView *> *views, BOOL cover) {'
    fn "$BM" 'static void DMBattLayoutButton(UIView *fg, CGFloat left, CGFloat k) {'
    line "$AP" 'static const void *kAPAXWasKey = '
    fn "$AP" 'static BOOL DMAPTypes(id obj, SEL sel, const char *types) {'
    fn "$AP" 'static id DMAPObj(id obj, SEL sel) {'
    fn "$AP" 'static Class DMAPItemClass(void) {'
    fn "$AP" 'static BOOL DMAPItemViews(UIView *fg, '
    # (where the tree's F3 asks the bar's data for the glyph alone -- b1882/f3's rework, 1.8.8.1.1: DMAPBluetoothState -- that real function too)
    grep -q '^static long long DMAPBluetoothState(' "$AP" && fn "$AP" 'static long long DMAPBluetoothState('
    fn "$AP" 'static void DMAPCoverAX(UIView *fg, NSArray<UIView *> *views, BOOL cover) {'
    fn "$AP" 'static CGRect DMAPUnion(UIView *fg, NSArray<UIView *> *views) {'
    fn "$AP" 'static void DMAPHideButton(UIView *fg) {'
    # (1.8.8.2: the button made in one place, and our own headphones icon where iPadOS shows no item -- laid out by the region's code too)
    if grep -q '^static UIButton \*DMAPButton(UIView \*fg) {' "$AP"; then
      fn "$AP" 'static UIButton *DMAPButton(UIView *fg) {'
      line "$AP" 'static const void *kAPItemSeenKey = '
      fn "$AP" 'static void DMAPItemSeen(UIView *fg, NSNumber *shown) {'
      fn "$AP" 'static BOOL DMAPOwnHolds(UIView *fg) {'
      fn "$AP" 'static void DMAPOwnLetGo(UIView *fg, BOOL hideButton) {'
      fn "$AP" 'static UIImage *DMAPOwnGlyph(CGFloat iconH) {'
    fi
    fn "$AP" '__attribute__((noinline)) static void DMAirPodsLayoutButton(UIView *fg, CGFloat left, CGFloat k) {'
    grep -q '^__attribute__((noinline)) static CGFloat DMAirPodsLayoutOwnIcon(' "$AP" && fn "$AP" '__attribute__((noinline)) static CGFloat DMAirPodsLayoutOwnIcon(UIView *fg, CGFloat left, CGFloat midY, CGFloat k) {'; } > "$d/buttons.inc"
  awk 'index($0, "- (void)dm_layoutLogoBody {") == 1 { b = 1 } b && s == 0 && index($0, "        lights.hidden = YES;") == 1 { s = 1; next }
       s == 1 && index($0, "    }") == 1 { s = 2; next } s == 2 && index($0, "    DMApplyBarItemColor(fg, barColor, YES);") == 1 { exit } s == 2 { print }' "$X" > "$d/region.inc"
  local n; n=$(wc -l < "$d/region.inc" | tr -d ' ')
  [ "$n" -gt 300 ] && grep -q 'CGFloat titleMaxRight = ' "$d/region.inc" && grep -q 'left = DMLALayoutPills(fg, left, timeCentre.y, k);' "$d/region.inc" \
    && grep -q 'CGFloat DMLayoutTitle(' "$d/helpers.inc" && grep -q 'DMWiFiLayoutIcon' "$d/wifi.inc" && grep -q 'DMBattCCLayout' "$d/batt.inc" && grep -q 'DMMuteIcon' "$d/late.inc" \
    && [ "$(grep -cE '^(__attribute__\(\(noinline\)\) )?static [^(]*[ *](DMBattItemClass|DMBattViewShown|DMBattItemViews|DMBattItemRect|DMBattCoverAX|DMBattLayoutButton|DMAPTypes|DMAPObj|DMAPItemClass|DMAPItemViews|DMAPCoverAX|DMAPUnion|DMAPHideButton|DMAirPodsLayoutButton)\(' "$d/buttons.inc")" = 14 ] \
    && grep -q '^static const void \*kAPAXWasKey = ' "$d/buttons.inc" && grep -q '^static const void \*kBattAXWasKey = ' "$d/buttons.inc" \
    || { echo "FAIL  the code was not found in $X ($n lines of the layout)"; return 99; }
  # (where the tree's F3 puts its button over the glyph alone too -- the 1.8.8.1.1 rework, DMAPBluetoothState --: the bars also with that item first)
  local GL=-DTB_AP_GLYPH=0; grep -q '^static long long DMAPBluetoothState(' "$AP" && GL=-DTB_AP_GLYPH=1
  clang -target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -L"$SDK/System/iOSSupport/usr/lib" \
        -fobjc-arc $GL -Wall -Wno-unused-function -Wno-unused-variable -Wno-unused-but-set-variable -Werror=implicit-function-declaration -I"$d" \
        -framework UIKit -framework QuartzCore -framework CoreText -framework CoreGraphics -o "$d/t" test-barends.m 2> "$d/cc.txt" \
    || { [ -n "$4" ] || head -30 "$d/cc.txt"; echo "FAIL  the real code did not build"; return 99; }
  [ -s "$d/cc.txt" ] && [ -z "$4" ] && { echo "FAIL  warnings:"; head -30 "$d/cc.txt"; return 97; }
  return 0
}

fails=0; which=   # (which: the failed parts' names, for the last line: a runner may keep only that)
build "$X0" "$E0" "$W/real" || exit 1
[ -n "$BE_TABLE" ] && { echo "== the numbers ($X0): the right end's leading edge, the titles' end, the gap (minus: they overlap)"; "$W/real/t" table; "$W/real/t" dates; }
if [ -n "$BE_DUMP_ONLY" ]; then "$W/real/t" table "$W/real/dump.txt" > /dev/null; cp "$W/real/dump.txt" "$BE_DUMP_ONLY"; echo "dump: $(wc -l < "$BE_DUMP_ONLY" | tr -d ' ') bars -> $BE_DUMP_ONLY"; exit 0; fi
"$W/real/t" check "$W/real/dump.txt" | tee "$W/real/out.txt"; [ ${PIPESTATUS[0]} = 0 ] || { fails=1; which="$which; $(grep '^FAIL' "$W/real/out.txt" | head -4 | cut -c1-200 | tr '\n' ' ')"; }

# C3: before / after, where the rule has nothing to do (1.8.8's titles end a title gap or more before its right end): every frame as 1.8.8's
if [ -n "$BE_BEFORE_X" ]; then
  if build "$BE_BEFORE_X" /nonexistent "$W/before" q; then
    "$W/before/t" check "$W/before/dump.txt" > "$W/before/check.txt" 2>&1
    r=$(python3 -I - "$W/before/dump.txt" "$W/real/dump.txt" <<'EOF'
import re, sys
def rows(p):
    d = {}
    for l in open(p):
        tag, nums, frames = l.rstrip('\n').split(' | ')
        d[tag] = (nums, frames)
    return d
b, a = rows(sys.argv[1]), rows(sys.argv[2])
same = diff = bad = 0; ex = []
for tag, (nb, fb) in b.items():
    na, fa = a[tag]
    m = dict(re.findall(r'(lead|titles|gap|date|n) (-?[0-9.]+)', nb))
    size = int(re.search(r'size (\d)', tag).group(1)); k = [1.0, 1.125, 1.25][size]
    w = float(re.search(r'^w (\d+)', tag).group(1)); half = w / 2 - 24
    dw = float(re.search(r'dw (-?[0-9.]+)', nb).group(1))
    # (free: the date stays where it shows (a title gap, half a point either way), and a copy that had given it up takes it back only from half
    #  a point past the gap: BarEnds.h MSBDBarDateShows, so it does not switch at every layout)
    free = float(m['gap']) >= 16 * k + (0.5 if tag.endswith('from off') else -0.5) - 1e-6 or int(m['n']) == 0
    if fa == fb: same += 1
    else: diff += 1
    if 'region 1' not in tag and free and fa != fb:
        bad += 1; ex.append(tag)
print(same, diff, bad, ex[:5])
EOF
)
    set -- $r
    if [ "$3" = 0 ]; then echo "PASS  C3 before / after: every frame as 1.8.8's wherever its titles ended a title gap or more before its right end ($1 bars the same, $2 changed: where the two met)"
    else echo "FAIL  C3 before / after: $3 bars changed where the rule had nothing to do: ${*:4}"; fails=1; fi
    echo "   (1.8.8's code here: $(tail -1 "$W/before/check.txt" | cut -c1-90)...; $(grep -c '^FAIL  C1' "$W/before/check.txt") C1 lines shown)"
  else echo "FAIL  C3: $BE_BEFORE_X did not build"; fails=1; fi
fi

# site checks (what the bars can't see)
S=$X0; E=$E0
fnb() { awk 'index($0, "- (void)dm_layoutLogoBody {") == 1 { f = 1 } f { print } f && /^[}]/ { exit }' "$S"; }
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; which="$which; ${1:0:120}"; fi; }
check "the titles are laid out after the right end (its icons and ours, the Live Activities' pills), before the items' colour; up to the bar's end, no left half (1.8.9.5, D62)" \
  "fnb | awk '/left = DMLALayoutPills\\(fg, left, timeCentre.y, k\\);/{a=NR} /^        if \\(left < pillsFrom\\) \\{ rightLead = MSBDBarEndWithPills\\(rightLead, left\\); rightLeadOther = MSBDBarEndWithPills\\(rightLeadOther, left\\); \\}$/{p=NR} /^    titleMaxRight = MSBDBarTitlesEnd\\(titleMaxRight, dateOff \\? rightLead : rightLeadOther, endsGap\\);/{b=NR} /CGFloat appRight = DMLayoutTitle\\(/{c=NR} /^    DMApplyBarItemColor\\(fg, barColor, YES\\);/{e=NR} END{exit !(a && a < p && p < b && b < c && c < e)}' && [ \$(grep -cF 'CGFloat titleMaxRight = locked ? 0.0 : fg.bounds.size.width;   // (the bar' $S) = 1 ] && ! grep -qF 'width / 2.0 - 24.0;   // stay in the left half' $S"
check "the date's turn lays the copy out again once, at once (never from inside that layout), and clears its mark on the way out" \
  "fnb | grep -qxF '        if (!gDMBarDateTurn) {' && fnb | grep -qxF '            @try { [self dm_layoutLogoBody]; } @finally { gDMBarDateTurn = NO; }' && [ \$(grep -c 'gDMBarDateTurn = YES;' $S) = 1 ] && [ \$(grep -c 'dm_layoutLogoBody\\]' $S) = 2 ]"
check "the copy's date mark: set in one place (the turn), read in one (the clock), only while the time shows" \
  "[ \$(grep -c 'objc_setAssociatedObject(fg, kBarDateOffKey' $S) = 1 ] && [ \$(grep -c 'kBarDateOffKey' $S) = 3 ] && grep -qF 'BOOL dateOff = tw > 0 && [objc_getAssociatedObject(fg, kBarDateOffKey) boolValue];' $S"
check "at the turn the status icons move at once (a slide went over the date), every other big move slides as before" \
  "grep -qF '        if (gDMBarDateTurn) [trailing.layer removeAnimationForKey:@\"transform\"];' $S && grep -qF '        if (!gDMBarDateTurn && fabs(DMBarShiftOf(rtl, trailing.transform) - want) > 20.0 && fg.window && !fg.window.hidden && !lookWasLocked && ![trailing.layer animationForKey:@\"transform\"])' $S"
check "F3's AirPods button, then the battery's, placed after the status icons' move and before the right end's start is read, in every layout (the date's turn too): one call each" \
  "fnb | awk '/^        else trailing.transform = DMBarShift\\(rtl, want\\);/{a=NR} /^        DMAirPodsLayoutButton\\(fg, left, k\\);/{b=NR} /^        DMBattLayoutButton\\(fg, left, k\\);/{c=NR} /^            rightLead = MSBDBarEndLead\\(iconsEnd, trailLead, regionLead, ours, 0\\.0\\);/{e=NR} END{exit !(a && a < b && b < c && c < e)}' && [ \$(grep -c 'DMAirPodsLayoutButton(fg, ' $S) = 1 ] && [ \$(grep -c 'DMBattLayoutButton(fg, ' $S) = 1 ]"
check "Scroll Menus That Don't Fit: the strip is laid out once, after the titles and before the app's titles' slots are recorded, in the room left before ours (titleMaxRight less the room kept for them)" \
  "fnb | awk '/^    \\/\\/ \\(Scroll Menus That Don.t Fit, 1\\.8\\.8\\.2:/{a=NR} /^    DMStripLayout\\(fg, rtl, timeFont, timeCentre\\.y, k, stripKey, barTV \\? 1 : 0, amWant, amShown, appRight, titleMaxRight - amReserve, titleMaxRight, &leftEnd\\);$/{b=NR} /^    objc_setAssociatedObject\\(fg, kAMShownKey, \\[amShown copy\\]/{c=NR} /^    if \\(MSBDBarDateShows\\(/{e=NR} END{exit !(a && a < b && b < c && c < e)}' && [ \$(grep -c 'DMStripLayout(fg, ' $S) = 1 ]"
check "  ... statusbar/MenuStrip.h included before the bar's layout hook, common/MenuStrip.h plain C" \
  "awk '/^(#include \"MenuStrip.h\"|\\/\\/ ==== SECTION: MenuStrip\\.h ====$)/{a=NR} /^- \\(void\\)dm_layoutLogoBody \\{/{b=NR} END{exit !(a && a < b)}' $W/m04view.x && ! grep -qE '@|UIKit|UIView|NSString' $MC0 && grep -qF '#include \"../common/MenuStrip.h\"' $MS0"
check "BarEnds.h is plain C (the Mac test runs its numbers) and StatusBar.x includes it" \
  "! grep -qE '@|UIKit|UIView|NSString' $E && grep -qF '#include \"../common/BarEnds.h\"' $S"
fdn() { fn "$S" 'static MSBDNotch DMDotsNotchFor(UIView *fg, BOOL rtl, CGFloat k) {'; }
check "1.8.9.7: the dots' zones found right before the app's name is laid out and cleared right after the strip, once each; DMLayoutTitle starts a title past them" \
  "fnb | awk '/^    gDMNotchNow = DMDotsNotchFor\\(fg, rtl, k\\);$/{a=NR} /CGFloat appRight = DMLayoutTitle\\(/{b=NR} /^    DMStripLayout\\(fg, /{c=NR} /^    gDMNotchNow\\.n = 0;/{d=NR} /^    if \\(MSBDBarDateShows\\(/{e=NR} END{exit !(a && a < b && b < c && c < d && d < e)}' && [ \$(grep -c 'gDMNotchNow = ' $S) = 1 ] && [ \$(grep -c 'gDMNotchNow\\.n = 0;' $S) = 1 ] && grep -qF 'CGFloat past = MSBDNotchSkip(&gDMNotchNow, x, MIN(natural.CGSizeValue.width, maxW));' $S"
check "  ... only real dots: the dots view in a window on this bar's screen, in the bar at the screen's top, nothing of it hidden, not our Stage Manager engine's (kept invisible); the dots' own alpha never read (iPadOS 17 / 18 fade them)" \
  "fdn | grep -qF 'if (!screen || DMSMEngine() || (!gDotsViews.count && !gDotsAffordance)) return z;' && fdn | grep -qF 'if (!dots || dots.hidden || aff.hidden || !w || w.hidden || w.alpha < 0.01 || w.screen != screen) continue;' && fdn | grep -qF 'CGRectGetMinY(f) >= barH' && ! fdn | grep -qE '(dots|aff)\\.alpha'"
check "  ... the bars laid out again when the dots in them change, asked from the affordance view's layout and show / hide; none at the start (an engine user's bar never laid out for it)" \
  "[ \$(grep -c '^    DMDotsNotchWatch();\$' $S) = 2 ] && grep -qF 'static NSString *seen = @\"\";' $S && grep -qF 'if ([now isEqualToString:seen]) return;' $S"
check "  ... the room the app's menus leave to ours past the dots counts the titles amReserve counts (Go, Window, Display, Audio, as wanted)" \
  "fnb | grep -qF 'if (DMActiveEngine() != DMEngineNone || DMSMEngine() || DMNativeActiveApp()) amReserve += MAX(DMAMTitleWidth(@\"Window\", timeFont), kTitleMinShown) + amGap;' && fnb | grep -qF 'if (DMDispMenuWanted()) amReserve += MAX(DMAMTitleWidth(@\"Display\", timeFont), kTitleMinShown) + amGap;' && fnb | grep -qF 'if (gAudioTabShown) amReserve += MAX(DMAMTitleWidth(@\"Audio\", timeFont), kTitleMinShown) + amGap;' && grep -qF 'if (DMActiveEngine() != DMEngineNone || DMSMEngine() || DMNativeActiveApp()) w[n++] = MAX(DMAMTitleWidth(@\"Window\", timeFont), kTitleMinShown);' $S && grep -qF 'if (DMDispMenuWanted()) w[n++] = MAX(DMAMTitleWidth(@\"Display\", timeFont), kTitleMinShown);' $S && grep -qF 'if (gAudioTabShown) w[n++] = MAX(DMAMTitleWidth(@\"Audio\", timeFont), kTitleMinShown);' $S && [ \$(fnb | grep -c 'gDMNotchNow.n > 0 ? ') = 2 ]"
check "DotsNotch.h is plain C and the menu bar includes it" "! grep -qE '@|UIKit|UIView|NSString' $NC0 && grep -qF '#include \"../common/DotsNotch.h\"' $W/m04view.x"
check "no em or en dash in the test or BarEnds.h" "! grep -q \$'\\xe2\\x80\\x94\\|\\xe2\\x80\\x93' test-barends.m test-barends.sh $E $MS0 $MC0 $NC0"

# made-to-fail copies: each must fail (a bar check, or not build). 1.8.9.9 (fixed: the full test now ends in time): they build and run BE_JOBS at a time (default 2),
# and a copy that only a late block can catch runs that block alone ($4, TB_ONLY: e.g. D) instead of every bar before it; each result says its
# seconds. (Before: one copy after another, each through the whole matrix first: over 2 h on the Intel Mac, never done under the caps.)
BE_JOBS=${BE_JOBS:-2}
mtf() {   # $1 what, $2 file (sbx|ends|ap: statusbar/AirPodsMenu.h|strip: statusbar/MenuStrip.h|stripc: common/MenuStrip.h|notch: common/DotsNotch.h), $3 sed, $4 blocks (TB_ONLY)
  local d="$W/m$((++mi))" x=$X0 e=$E0 a=$AP0 ms=$MS0 mc=$MC0 nc=$NC0
  mkdir -p "$d"
  if [ "$2" = notch ]; then nc="$d/DotsNotch0.h"; sed -E "$3" "$NC0" > "$nc"; cmp -s "$nc" "$NC0" && { echo "FAIL  made-to-fail ($1): the change did not apply"; fails=1; return; }
  elif [ "$2" = sbx ]; then x="$d/StatusBar.x"; sed -E "$3" "$X0" > "$x"; cmp -s "$x" "$X0" && { echo "FAIL  made-to-fail ($1): the change did not apply"; fails=1; return; }
  elif [ "$2" = strip ]; then ms="$d/MenuStrip.h"; sed -E "$3" "$MS0" > "$ms"; cmp -s "$ms" "$MS0" && { echo "FAIL  made-to-fail ($1): the change did not apply"; fails=1; return; }
  elif [ "$2" = stripc ]; then mc="$d/MenuStripC.h"; sed -E "$3" "$MC0" > "$mc"; cmp -s "$mc" "$MC0" && { echo "FAIL  made-to-fail ($1): the change did not apply"; fails=1; return; }
  elif [ "$2" = ap ]; then a="$d/AirPodsMenu.h"; sed -E "$3" "$AP0" > "$a"; cmp -s "$a" "$AP0" && { echo "FAIL  made-to-fail ($1): the change did not apply"; fails=1; return; }
  else e="$d/BarEnds.h"; sed -E "$3" "$E0" > "$e"; cmp -s "$e" "$E0" && { echo "FAIL  made-to-fail ($1): the change did not apply"; fails=1; return; }; fi
  while [ "$(jobs -rp | wc -l | tr -d ' ')" -ge "$BE_JOBS" ]; do sleep 1; done
  ( t0=$SECONDS; only=${4:+, block $4 alone}
    if ! build "$x" "$e" "$d/b" q "$a" "$ms" "$mc" "$nc"; then echo "PASS  made-to-fail ($1): caught (does not build; $((SECONDS - t0)) s)" > "$d/result"; exit 0; fi
    out=$(TB_FIRST=1 TB_ONLY="${4:-}" "$d/b/t" check 2>&1)
    if [ $? != 0 ]; then echo "PASS  made-to-fail ($1): caught ($(echo "$out" | grep -o '^FAIL  [CSDV][0-9]*' | sort | uniq -c | awk '{printf "%s%s x%s", s, $3, $1; s=", "}')$only; $((SECONDS - t0)) s)" > "$d/result"
    else echo "FAIL  made-to-fail ($1): not caught$only ($((SECONDS - t0)) s)" > "$d/result"; fi ) &
}
mtf_results() {   # every copy's line, in their order
  wait
  local i; for i in $(seq 1 "$mi"); do [ -f "$W/m$i/result" ] || continue; cat "$W/m$i/result"; grep -q '^FAIL' "$W/m$i/result" && { fails=1; which="$which; $(cut -c1-160 "$W/m$i/result")"; }; done
}
mi=0
mtf "the titles' room without the right end (1.8.8)" sbx '/^    titleMaxRight = MSBDBarTitlesEnd\(titleMaxRight, dateOff \? rightLead : rightLeadOther, endsGap\);$/d'
mtf "the date never gives way" sbx 's/^    if \(MSBDBarDateShows\(/    if (0 \&\& MSBDBarDateShows(/'
mtf "the date always gives way" ends 's/^    return shown \? need <= leadWithDate \+ 0\.5 : need <= leadWithDate - 0\.5;$/    return 0;/'
mtf "no layout again at the turn" sbx 's/^            @try \{ \[self dm_layoutLogoBody\]; \} @finally \{ gDMBarDateTurn = NO; \}$/            gDMBarDateTurn = NO;/'
mtf "no gap kept before the right end" ends 's/^    double e = leadNoDate - gap;$/    double e = leadNoDate;/'
mtf "our icons not counted in the right end" ends '/^    if \(icons < DBL_MAX\) icons -= ours;$/d'
mtf "iPadOS's other region's items not counted" sbx '/^                if \(x > fg\.bounds\.size\.width \/ 2\.0 && x < regionLead\) regionLead = x;$/d'
mtf "the date's room without the gap before the time" sbx 's/^            CGFloat dateRoom = tw > 0 && proxyW > 0 \? proxyW \+ kClockGap \* k : 0\.0;$/            CGFloat dateRoom = tw > 0 \&\& proxyW > 0 ? proxyW : 0.0;/'
mtf "the half-bar cap back (the titles kept in the left half, D62: 1.8.9.4)" sbx 's|^    CGFloat titleMaxRight = locked \? 0\.0 : fg\.bounds\.size\.width;|    CGFloat titleMaxRight = locked ? 0.0 : fg.bounds.size.width / 2.0 - 24.0;|'
mtf "the Live Activities' pills not part of the right end (the titles run into them)" sbx '/^        if \(left < pillsFrom\) \{ rightLead = MSBDBarEndWithPills\(rightLead, left\); rightLeadOther = MSBDBarEndWithPills\(rightLeadOther, left\); \}$/d'
mtf "the pills judged where they would go with the date the other way (it comes and goes)" ends 's/^static inline double MSBDBarEndWithPills\(double lead, double pillsLead\) \{ return pillsLead < lead \? pillsLead : lead; \}$/static inline double MSBDBarEndWithPills(double lead, double pillsLead) { return lead; }/'
mtf "the date hidden but still taking its room" sbx 's/^    CGFloat dw = dateOff \? 0\.0 : needProxy/    CGFloat dw = 0 ? 0.0 : needProxy/'
mtf "the AirPods button not placed again in the date's turn layout (F3's button left where the icons were)" sbx 's/^        DMAirPodsLayoutButton\(fg, left, k\);$/        if (!gDMBarDateTurn) DMAirPodsLayoutButton(fg, left, k);/'
mtf "the AirPods button reaching 12 pt x k before its item (into a title's touch area)" ap 's/MSBDAirPodsButtonSpan\(lead, trail, 4\.0 \* k, left - 2\.0 \* k, /MSBDAirPodsButtonSpan(lead, trail, 12.0 * k, left - 12.0 * k, /'
# (Scroll Menus That Don't Fit: each of these must be caught by S0-S8 or the two ends' checks)
mtf "the strip never laid out (the app's menus left out with the switch on)" sbx '/^    DMStripLayout\(fg, rtl, timeFont, timeCentre\.y, k, stripKey, barTV \? 1 : 0, amWant, amShown, appRight, titleMaxRight - amReserve, titleMaxRight, &leftEnd\);$/d'
mtf "the strip's room up to the titles' end (no room kept for ours)" sbx 's/^    DMStripLayout\(fg, rtl, timeFont, timeCentre\.y, k, stripKey, barTV \? 1 : 0, amWant, amShown, appRight, titleMaxRight - amReserve, titleMaxRight, &leftEnd\);$/    DMStripLayout(fg, rtl, timeFont, timeCentre.y, k, stripKey, barTV ? 1 : 0, amWant, amShown, appRight, titleMaxRight, titleMaxRight, \&leftEnd);/'
mtf "ours at the fixed place after the strip's room (1.8.9.4: the empty gap before Go back)" strip 's/^        CGFloat x = shownEnd \+ in\.gap, sx = stableEnd \+ in\.gap;$/        CGFloat x = in.end + in.gap, sx = stableEnd + in.gap;/'
mtf "the strip's room for touches up to its layout's end (a swipe or a scroll over Go moves the strip)" strip 's/^    return lead >= st->in\.start - 8\.0 \* st->k && lead <= st->shownEnd \+ 8\.0 \* st->k;$/    return lead >= st->in.start - 8.0 * st->k \&\& lead <= st->in.end + 8.0 * st->k;/'
mtf "the titles' end for the date's turn from the page shown (the date comes and goes as the strip moves)" strip 's/^    if \(leftEnd\) \*leftEnd = stableEnd;(.*)$/    if (leftEnd) *leftEnd = withOurs ? in.end : MAX(shownEnd, stableEnd - (MSBDStripWidestEnd(\&in) - shownEnd));\1/'
mtf "no chevron after the titles" stripc 's/^    if \(o\.count > 0\) \{ o\.next = first \+ o\.count < s->n; o\.nextX = x; \}$/    if (o.count > 0) { o.next = 0; o.nextX = x; }/'
mtf "no room kept for the chevron after the titles" stripc 's/^    double limit = s->end - s->gap - s->chev;(.*)$/    double limit = s->end;\1/'
mtf "another app keeps the strip's place" strip 's/^    if \(bundle\.length && display >= 0 && display <= 1 && !\[gStripBundle\[display\] isEqualToString:bundle\]\) \{ gStripBundle\[display\] = \[bundle copy\]; gStripFirst\[display\] = nil; \}$/    if (bundle.length \&\& display >= 0 \&\& display <= 1 \&\& !gStripBundle[display]) gStripBundle[display] = [bundle copy];/'
mtf "the place reset only where a strip is laid out (an app with no strip keeps the one before, seen on iPadOS 17.5.1)" strip 's/^    if \(bundle\.length && display >= 0 && display <= 1 && !\[gStripBundle\[display\] isEqualToString:bundle\]\) \{ gStripBundle\[display\] = \[bundle copy\]; gStripFirst\[display\] = nil; \}$//; s/^    DM_FEATURE_MARK\("scroll-menus"\);$/    DM_FEATURE_MARK("scroll-menus"); if (![gStripBundle[display] isEqualToString:bundle]) { gStripBundle[display] = [bundle copy]; gStripFirst[display] = nil; }/'
mtf "View of ours alone left out of the strip (309 as committed: Show Apps' Own Menus off, no strip owner; 332, review 329 309-F1)" sbx 's/k, stripKey, barTV/k, amBundle, barTV/' real
mtf "a scroll's place where UIKit's pan has moved it (a scroll over Go moved the strip; up and down never did, seen on iPadOS 17.5.1)" strip 's/^    CGPoint t = \[g translationInView:fg\];$/    CGPoint t = CGPointZero;/'
mtf "a mouse wheel's place taken less its translation, as the continuous scroll's (its notches up and down over the strip never begin)" strip 's/DMStripBeganAt\(fg, \(UIPanGestureRecognizer \*\)g, g == self\.swipe, /DMStripBeganAt(fg, (UIPanGestureRecognizer *)g, !finger, /'
mtf "a scroll's place from the pan with the pointer over the copy (its first 10 pt left out: a scroll 7 pt past the room moved the strip, 17.5.1; 1.8.8.3)" strip 's/^    if \(pointerIn\) return pointerAt;.*$//'
mtf "the copy's hover given touches in the room only (a pointer that came on past it never followed: its scroll judged from the pan; review 1.8.8.3)" strip 's/^    if \(g == self\.hover\) return YES;$//'
mtf "the copy's hover with UIKit's defaults (it may hold back a click's end on a title; review 1.8.8.3)" strip 's/^    hover\.cancelsTouchesInView = NO; hover\.delaysTouchesBegan = NO; hover\.delaysTouchesEnded = NO;.*$//'
mtf "a scroll begun in the chevrons' touch areas past the strip's room (Go's button)" strip 's/^        if \(lead < st->in\.start \|\| lead > st->shownEnd\) return NO;$//'
mtf "the strip's room not ours (iPadOS's region actions in it)" strip 's/^    return lead >= st->in\.start - 8\.0 \* st->k && lead <= st->shownEnd \+ 8\.0 \* st->k;$/    return NO;/'
mtf "no room beside ours: still the two ends' rule (ours never join the strip)" strip 's/^        if \(!MSBDStripRoomOK\(&in\)\) \{ MSBD_STRIP_REFUSED\(fg, &in\); DMStripOff\(fg\); return NO; \}   \/\/ \(too little room even for that(.*)$/        MSBD_STRIP_REFUSED(fg, \&in); DMStripOff(fg); return NO;   \/\/ (\1/'
mtf "ours in the strip, the titles' end from the page shown (the date comes and goes as it moves)" strip 's/^    if \(leftEnd\) \*leftEnd = stableEnd;(.*)$/    if (leftEnd) *leftEnd = withOurs ? shownEnd : stableEnd;\1/'
mtf "a page on by one title" stripc 's/^    int f = o\.first \+ \(o\.count > 0 \? o\.count : 1\), last = MSBDStripLastFirst\(s\);$/    int f = o.first + 1, last = MSBDStripLastFirst(s);/'
# (review: no move under one of our menus open on its screen, F-7 -- each of these is the code before the review's fix, and must be caught by S9)
mtf "a chevron used with a menu open moves the strip under it" strip 's/^    if \(gOverlay\) \{ DMLog\(@"\[menustrip\] a chevron used while a menu is open: the menu closes, the strip stays"\); DMCloseOverlay\(\); return; \}$//'
mtf "a swipe, the wheel or a reveal move the strip under an open menu" strip 's/^    if \(gOverlay && \(fg\.window\.screen \?: ms\) == \(gOverlay\.window\.screen \?: ms\)\) \{   \/\/ \(F-7: no title moves under one of our menus open on its screen, whatever asks\)$/    if (0) {/'
# (review: a whole title shown however close to the titles' end it ends -- the code before the fix hid Go, the last title with no window engine: S10)
mtf "a whole title narrower than the least room hidden at the titles' end (Go unreachable)" strip 's/ : MAX\(titleMaxRight, x \+ kTitleMinShown\);$/ : titleMaxRight;/'
# (the tree's F3 covers the glyph alone: the bars with it first are built and checked -- its button taken away there must be caught)
grep -q '^static long long DMAPBluetoothState(' "$AP0" && mtf "the AirPods glyph alone left without its button (F3's glyph-alone bars)" ap 's/long long state = views\.count && !battShown \? DMAPBluetoothState\(fg, &stateRead\) : MSBD_AP_BT_HEADPHONES;/long long state = views.count \&\& !battShown ? 0 : MSBD_AP_BT_HEADPHONES; stateRead = views.count \&\& !battShown;/'
# (1.8.9.7, the multitasking dots in the bar: each of these must be caught by block D)
mtf "the titles not past the dots (no skip: a title under them)" sbx 's/^        CGFloat past = MSBDNotchSkip\(&gDMNotchNow, x, MIN\(natural\.CGSizeValue\.width, maxW\)\);/        CGFloat past = x;/' D
mtf "the titles stop before the dots (76's bound: the empty gap after them)" sbx 's/^            x = past; maxW = maxRight - x;$/            maxW = 0;/' D
mtf "the app's menus' room checked without the dots (ours pushed out past them)" sbx 's/gDMNotchNow\.n > 0 \? (!?)DMAMNotchRoom/0 ? \1DMAMNotchRoom/' D
mtf "the zone without the title gap (a title's touch area into the dots')" notch 's/\+ \(gap > 0\.0 \? gap : 0\.0\);$/+ 0.0;/' D
mtf "the zone as wide as the dots view alone (narrower than their touch area)" notch 's/\(halfW > kMSBDDotsTouchHalf \? halfW : kMSBDDotsTouchHalf\)/halfW/' D
mtf "only the first dots skipped (Split View's second app's under a title)" notch 's/for \(int i = 0; i < z->n && i < kMSBDNotchMax; i\+\+\) if/for (int i = 0; i < z->n \&\& i < 1; i++) if/' D
mtf "no View of ours where the app has none (309: Settings in landscape without View)" sbx '/^    if \(MSBDAppMenuOursView\(barTV != nil, finderTitles, desktopView, appRight > 0\)\) amWant = MSBDAppMenuTitlesWithView\(amWant\);$/d' real
mtf_results
[ "$fails" = 0 ] && echo "test-barends: all pass" || { echo "test-barends: FAILED${which}"; exit 1; }
