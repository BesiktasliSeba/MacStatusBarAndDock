#!/bin/bash
# test-menustrip.sh: Scroll Menus That Don't Fit (1.8.8.2, not offered from 1.8.9.5: the switch's removal is checked here too; the owner, 21 Nov: "And going forward maybe we can make them scrollable in portrait with a
# toggle in settings"). (1) common/MenuStrip.h's numbers on many strips (test-menustrip.c, R1-R12): which titles show from each first, the
# chevrons, a page on and back, a wheel's notch, a swipe, reveal, where the page's items end (R12, 1.8.9.5: ours follow there); (2) the sites: the switch in Settings > Status Bar and its read, the crash guard (no
# rule since 1.8.9.5), the bar's layout calling the strip, the strip's room as ours, the chevrons in every list of the bar's items, the gestures (fingers only for a
# swipe, never under an open menu, never locked), every function the layout or a gesture calls out of line; (3) made-to-fail copies of
# common/MenuStrip.h. The real layout with this code, every bar with the switch off and on: test-barends.sh (S0-S8).
cd "$(dirname "$0")" || exit 1
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
python3 -I m07view.py ../statusbar > "$W/m07view.x" || { echo "FAIL  tools/m07view.py: the window core module as one text"; exit 1; }
python3 -I m04view.py ../statusbar > "$W/m04view.x" || { echo "FAIL  tools/m04view.py: the menu bar module as one text"; exit 1; }
mkdir -p "$W/m02"; { cat ../statusbar/StatusBar.x; awk 'FNR==NR{if(/^\/\/ ---- .* ----$/)h[$0]=1; next} f&&/^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} f&&!s&&!($0 in h){print} /^\/\/ ==== END SECTION: /{s=0} /^#import "MSBDCoreInit\.h"$/{f=1}' ../statusbar/StatusBar.x ../statusbar/MSBDCoreInit.x; } > "$W/m02/StatusBar.x"; awk '$0=="// ==== END SECTION: StockBar.h ===="{f=0} f{print} $0=="// ==== SECTION: StockBar.h ===="{f=1}' ../statusbar/MSBDCoreInit.x > "$W/m02/StockBar.h"   # (Wave 2 M02: StatusBar.x + the code moved to MSBDCoreInit.x, without the section headers it re-states for the crash map that StatusBar.x has too: the M08 chain splices at one; StockBar.h folded into it)
mkdir -p "$W/m07"; { cat $W/m02/StatusBar.x; awk '/\/\/ \(from StatusBar\.x: /' ../statusbar/MSBDWindowCore.h; awk '/^\/\/ \(forward declarations StatusBar\.x had for the code below\)$/{f=1} /^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} !s&&f{print} /^\/\/ ==== END SECTION: /{s=0}' "$W/m07view.x"; } > "$W/m07/StatusBar.x"; MC=../common/MenuStrip.h; awk '/^\/\/ ==== SECTION: MenuStrip\.h ====$/{f=1;next} /^\/\/ ==== END SECTION: MenuStrip\.h ====$/{exit} f{print}' "$W/m04view.x" > "$W/MenuStrip.h"; awk '/^\/\/ ==== SECTION: AppMenus\.h ====$/{f=1;next} /^\/\/ ==== END SECTION: AppMenus\.h ====$/{exit} f{print}' "$W/m04view.x" > "$W/AppMenus.h"; mkdir -p "$W/sb0"; { awk '/^\/\/ ===== end Haptic Touch menus wait =====$/{print; exit} {print}' "$W/m07/StatusBar.x"; awk '/^MSBD_INTERNAL .* MSBDMenu_/{exit} /^\/\/ ==== SECTION: (AppMenus|MenuStrip|EditMenuRoom|BarReveal)\.h ====$/{s=1;next} /^\/\/ ==== END SECTION: (AppMenus|MenuStrip|EditMenuRoom|BarReveal)\.h ====$/{s=0;next} /^\/\/ ---- Intra-module forward declarations ----$/{b=1;next} b && !s{print}' "$W/m04view.x"; awk 'f{print} /^\/\/ ===== end Haptic Touch menus wait =====$/{f=1}' "$W/m07/StatusBar.x"; } > "$W/sb0/StatusBar.x"; MS="$W/MenuStrip.h"; SB="$W/sb0/StatusBar.x"; P=../statusbar/macstatusbarprefs/Resources/Root.plist; R=crashmap-rules.txt   # (Wave 2 M07: StatusBar.x + the code moved to MSBDWindowCore.x)
[ -f "$MC" ] && [ -f "$MS" ] || { echo "FAIL  no common/MenuStrip.h or statusbar/MenuStrip.h"; echo "test-menustrip: FAILED"; exit 1; }
run() {   # $1 common/MenuStrip.h, $2 dir: builds test-menustrip.c on it and runs it
  mkdir -p "$2"; cp "$1" "$2/MenuStripC.h"
  clang -Wall -Werror -I"$2" -o "$2/t" test-menustrip.c 2> "$2/cc.txt" || return 98
  "$2/t"
}
out=$(run "$MC" "$W/real"); rc=$?
echo "$out" | tail -32
[ $rc = 0 ] || fails=1
fn() { awk -v h="$2" 'f == 0 && index($0, h) == 1 { f = 1 } f { print; n = gsub(/[{]/, "{"); m = gsub(/[}]/, "}"); d += n - m; if (n > 0) o = 1; if (o && d <= 0) exit }' "$1"; }

# the switch (1.8.9.5, the owner, 4 Dec: the menu bar arrows removed): not offered. MSBD_SCROLL_MENUS_SHIPPED 0 in StatusBar.x: no row in
# Settings > Status Bar (so none in its search), the group's footer back to 1.8.8.1's words (no switch, no arrow), and the bar reads the switch
# as off whatever is stored (key YES, NO, absent or not a boolean): the menus that do not fit are not shown, as with the switch off since 1.8.8.2.
# The strip's code below stays checked (the real layout with it on and off: test-barends.sh); it goes when the bar's layout is replaced.
FOOTER_1881="With an app in front, the menu bar also shows the app’s own menus, like File, View and History, as on a Mac. A command you choose runs in the app, as its keyboard shortcut would."
row_gone() {   # $1 Root.plist: 0 = no Scroll Menus row, Show Apps' Own Menus kept, the group's footer 1.8.8.1's
  plutil -convert json -o - "$1" | FOOTER="$FOOTER_1881" python3 -I -c '
import json, os, sys
it = json.load(sys.stdin)["items"]
assert not [x for x in it if x.get("key") == "scrollMenus" or x.get("id") == "SCROLL_MENUS" or "Scroll Menus" in str(x.get("label", ""))]
assert len([x for x in it if x.get("key") == "appOwnMenus"]) == 1
g = [x for x in it if x.get("id") == "APP_OWN_MENUS_GROUP"]
assert len(g) == 1 and g[0].get("footerText") == os.environ["FOOTER"]
assert not [x for x in it if "Scroll Menus" in str(x.get("footerText", "")) or "arrow at their end" in str(x.get("footerText", ""))]
' 2>/dev/null
}
read_off() {   # $1 StatusBar.x, $2 work dir: the real declaration and DMLoadPrefs block, run on the Mac with each stored value: 0 = off every time
  mkdir -p "$2"
  grep -E '^#define MSBD_SCROLL_MENUS_SHIPPED |^static BOOL gScrollMenus = ' "$1" > "$2/decl.inc"
  awk '/^    \{   \/\/ Scroll Menus That Don.t Fit \(1\.8\.8\.2, MenuStrip\.h\)/{f=1} f{print} f&&/^    \}$/{exit}' "$1" > "$2/block.inc"
  [ "$(grep -c '' "$2/decl.inc")" = 2 ] && grep -q 'CFPreferencesCopyValue(CFSTR("scrollMenus")' "$2/block.inc" && grep -q 'gScrollMenus = ' "$2/block.inc" || return 97
  cat > "$2/t.m" <<'EOM'
#import <Foundation/Foundation.h>
static CFPropertyListRef gStored;
static CFPropertyListRef StubCopyValue(CFStringRef k, CFStringRef a, CFStringRef u, CFStringRef h) { (void)k; (void)a; (void)u; (void)h; return gStored ? CFRetain(gStored) : NULL; }
#define CFPreferencesCopyValue StubCopyValue
#define MSB_DOMAIN CFSTR("com.besiktasliseba.macstatusbar")
static void DMLog(NSString *s) { (void)s; }
#include "decl.inc"
static void Load(void) {
#include "block.inc"
}
int main(void) { @autoreleasepool {
    int fails = 0;
    if (gScrollMenus) { printf("FAIL  the switch is on before the preferences are read\n"); fails++; }
    CFPropertyListRef cases[4] = { NULL, kCFBooleanTrue, kCFBooleanFalse, CFSTR("yes") };
    const char *names[4] = { "absent", "YES", "NO", "a string" };
    for (int i = 0; i < 4; i++) {
        gStored = cases[i]; gScrollMenus = YES; Load();
        if (gScrollMenus) { printf("FAIL  scrollMenus %s: gScrollMenus YES\n", names[i]); fails++; } else printf("PASS  scrollMenus %s: gScrollMenus NO\n", names[i]);
    }
    return fails ? 1 : 0;
} }
EOM
  clang -fobjc-arc -Wall -Werror -framework Foundation -o "$2/t" "$2/t.m" 2> "$2/cc.txt" || { cat "$2/cc.txt"; return 98; }
  "$2/t"
}
check "Settings: no Scroll Menus That Don't Fit row (1.8.9.5), Show Apps' Own Menus kept, its group's footer 1.8.8.1's (no switch, no arrow)" "row_gone $P"
check "  ... the switch's read: MSBD_SCROLL_MENUS_SHIPPED 0, off before the preferences are read, the stored value gated by it (gScrollMenus)" \
  "grep -qxF '#define MSBD_SCROLL_MENUS_SHIPPED 0' $SB && grep -qxF 'static BOOL gScrollMenus = NO;   // (Settings > Status Bar > Scroll Menus That Don'\''t Fit: on unless switched off where it is offered, DMLoadPrefs)' $SB && grep -qxF '        scroll = MSBD_SCROLL_MENUS_SHIPPED && scroll;' $SB && grep -qF '        gScrollMenus = scroll;' $SB && [ \$(grep -c 'gScrollMenus = ' $SB) = 2 ]"
echo "-- the real read, run here (StatusBar.x's declaration and DMLoadPrefs block)"
read_off $SB "$W/off" || { echo "FAIL  the switch's read: gScrollMenus not NO for every stored value"; fails=1; }
# made-to-fail copies of the removal: each must fail
offmtf() {   # $1 what, $2 file (sb | plist), $3 old, $4 new
  local d="$W/offm$((++ok))"; mkdir -p "$d"; cp $SB "$d/sb.x"; cp $P "$d/root.plist"
  local t="$d/sb.x"; [ "$2" = plist ] && t="$d/root.plist"
  python3 -I -c 'import sys; s=open(sys.argv[1]).read(); assert s.count(sys.argv[2]) == 1; open(sys.argv[1], "w").write(s.replace(sys.argv[2], sys.argv[3]))' "$t" "$3" "$4" \
    || { echo "FAIL  made to fail ($1): the line to change is gone"; fails=1; return; }
  if row_gone "$d/root.plist" && read_off "$d/sb.x" "$d/w" > "$d/out" 2>&1; then echo "FAIL  made to fail ($1): not caught"; fails=1; else echo "PASS  made to fail ($1): caught"; fi
}
ok=0
offmtf "offered again (the ship flag 1)" sb '#define MSBD_SCROLL_MENUS_SHIPPED 0' '#define MSBD_SCROLL_MENUS_SHIPPED 1'
offmtf "the stored value read past the ship flag (1.8.9.4's read)" sb '        scroll = MSBD_SCROLL_MENUS_SHIPPED && scroll;
' ''
offmtf "on before the preferences are read" sb 'static BOOL gScrollMenus = NO;' 'static BOOL gScrollMenus = YES;'
offmtf "the row back in Settings" plist '<string>Show Apps'"'"' Own Menus</string>
		</dict>' '<string>Show Apps'"'"' Own Menus</string>
		</dict>
		<dict>
			<key>cell</key>
			<string>PSSwitchCell</string>
			<key>default</key>
			<true/>
			<key>defaults</key>
			<string>com.besiktasliseba.macstatusbar</string>
			<key>id</key>
			<string>SCROLL_MENUS</string>
			<key>key</key>
			<string>scrollMenus</string>
			<key>label</key>
			<string>Scroll Menus That Don'"'"'t Fit</string>
		</dict>'
offmtf "the footer's arrow words back" plist 'as its keyboard shortcut would.</string>' 'as its keyboard shortcut would. Scroll Menus That Don’t Fit: when there isn’t room for all of them, swipe or click the arrow at their end.</string>'
# the crash guard (1.8.9.5): no target for the switch that is not offered and no rule for MenuStrip.h, so a crash there is the status bar's (the
# image's target), as the layout that calls it; a target with no row would name a switch Settings does not show (test-crashstep.sh checks that
# every target the guard can set off has its row)
crash_rule_gone() { ! grep -qE '^target scrollMenus |^(sym|sec|file) [^ ]+ .*MenuStrip|^(sym|sec|file) .* scrollMenus$' "$1"; }
check "the crash guard: no Scroll Menus That Don't Fit target and no MenuStrip.h rule (a crash there is the status bar's, as the layout calling it)" "crash_rule_gone $R"
for back in "target scrollMenus pref com.besiktasliseba.macstatusbar scrollMenus 0 1 Scroll Menus That Don't Fit|the scrolling menus in the menu bar" \
            'file MacStatusBarCore ^MenuStrip\.h$ scrollMenus'; do
  cp $R "$W/rules-back"; printf '%s\n' "$back" >> "$W/rules-back"
  if crash_rule_gone "$W/rules-back"; then echo "FAIL  made to fail (the crash guard's ${back%% *} back): not caught"; fails=1
  else echo "PASS  made to fail (the crash guard's ${back%% *} back): caught"; fi
done
check "  ... MenuStrip.h has no section headers (the guard's sec rules read those) and every function the layout or a gesture calls is its own (noinline)" \
  "! grep -qE '^// (====|----)' $MS && for f in DMStripChevron DMStripOff DMStripInRoom DMStripLayout DMStripGo DMStripReveal DMStripMoved DMStripWheel DMStripBeganAt DMStripCanBegin DMStripAttach; do grep -qE \"^__attribute__\\(\\(noinline\\)\\) static [A-Za-z]+ \\\\*?\$f\\(\" $MS || exit 1; done"
# the layout: the strip after the two ends' rule laid the titles out (test-barends.sh checks the place in the layout); the room is ours
check "the bar's layout calls the strip once, the chevrons hidden with every other item of the bar (locked, collapsing) and coloured with them" \
  "[ \$(grep -c 'DMStripLayout(fg, ' $SB) = 1 ] && fn $SB 'static void DMHideAppBarItemsOf(UIView *fg) {' | grep -qF '&kStripPrevIconKey, &kStripPrevButtonKey, &kStripNextIconKey, &kStripNextButtonKey' && grep -qF '        DMStripOff(fg);   // (and the scrolling titles' \''chevrons, the strip'\''s record with them: MenuStrip.h)' $SB && fn $SB 'static void DMApplyBarItemColor(UIView *fg, UIColor *c, BOOL background) {' | grep -qF 'kCCIconKey, kStripPrevIconKey, kStripNextIconKey, kPill16KBIconKey, kPill16MicIconKey };' && fn $SB 'static NSArray<NSValue *> *DMBarFadeBackKeys(void) {' | grep -qF '[NSValue valueWithPointer:kStripPrevIconKey], [NSValue valueWithPointer:kStripNextIconKey]'"
check "  ... the strip's room is ours: iPadOS's region actions never start there (DMPointOverOurControl), never on a copy locked or collapsing" \
  "fn $SB 'static BOOL DMPointOverOurControl(UIView *bar, UIGestureRecognizer *g) {' | grep -qF 'if (DMStripInRoom(fg, p)) return YES;' && fn $MS '__attribute__((noinline)) static BOOL DMStripInRoom(UIView *fg, CGPoint p) {' | grep -qF 'fg.bounds.size.width < 300.0 || [objc_getAssociatedObject(fg, kBarLookLockedKey) boolValue]) return NO;'"
check "  ... only with the switch on, an app in front showing its own menus, and the rule having left one or more of them out" \
  "fn $MS '__attribute__((noinline)) static BOOL DMStripLayout(' | grep -qF 'if (!gScrollMenus || !bundle.length || appRight <= 0 || !amWant.count || amShown.count >= amWant.count || display < 0 || display > 1) { DMStripOff(fg); return NO; }'"
check "  ... each display's own place, for its app: another app in front starts at its start, with a strip or without one (before any way out)" \
  "fn $MS '__attribute__((noinline)) static BOOL DMStripLayout(' > $W/sl.txt && grep -qF 'if (bundle.length && display >= 0 && display <= 1 && ![gStripBundle[display] isEqualToString:bundle]) { gStripBundle[display] = [bundle copy]; gStripFirst[display] = nil; }' $W/sl.txt \
   && [ \$(grep -n 'gStripFirst\[display\] = nil; }' $W/sl.txt | head -1 | cut -d: -f1) -lt \$(grep -n 'DMStripOff(fg); return NO; }' $W/sl.txt | head -1 | cut -d: -f1) ] && [ \$(grep -c 'gStripFirst\[display\] = nil' $W/sl.txt) = 1 ] && grep -qF 'stripKey, barTV ? 1 : 0, amWant' $SB"
check "  ... the test's look at a refused strip is nothing in the product (MSBD_STRIP_REFUSED defined empty, never by StatusBar.x)" \
  "grep -qxF '#define MSBD_STRIP_REFUSED(fg, in)   // (the Mac test'\\''s look at a strip refused for its room: tools/test-barends.m; nothing here)' $MS && ! grep -q 'MSBD_STRIP_REFUSED' $SB"
check "  ... no room beside ours: ours join the strip, the same ones the room kept for them counts (Window while windowing, Display, Audio)" \
  "grep -qF '    if (DMActiveEngine() != DMEngineNone || DMSMEngine() || DMNativeActiveApp()) amReserve += MAX(DMAMTitleWidth(@\"Window\", timeFont), kTitleMinShown) + amGap;' $SB && grep -qF '    if (DMDispMenuWanted()) amReserve += ' $SB && grep -qF '    if (gAudioTabShown) amReserve += ' $SB && grep -qF '    return 1 | ((DMActiveEngine() != DMEngineNone || DMSMEngine() || DMNativeActiveApp()) ? 2 : 0) | (DMDispMenuWanted() ? 4 : 0) | (gAudioTabShown ? 8 : 0);' $MS"
check "  ... a menu asked to open whose title the strip does not show: the strip shows it first (AppMenus.h)" \
  "grep -qF '        if ((!b || b.hidden) && DMStripReveal(f, menu)) {' "$W/AppMenus.h" && grep -qF 'static BOOL DMStripReveal(UIView *fg, NSString *title);' $SB"
# the gestures
check "the gestures: a finger's swipe (fingers and the Pencil, never the pointer's click and drag; a tap ends at once), a two-finger scroll, a wheel's notches" \
  "fn $MS '__attribute__((noinline)) static void DMStripAttach(UIView *fg) {' > $W/att.txt; grep -qF 'touch.allowedTouchTypes = @[@(UITouchTypeDirect), @(UITouchTypePencil)];' $W/att.txt && grep -qF 'touch.delaysTouchesEnded = NO;' $W/att.txt && grep -qF 'swipe.allowedTouchTypes = @[];' $W/att.txt && grep -qF 'swipe.allowedScrollTypesMask = UIScrollTypeMaskContinuous;' $W/att.txt && grep -qF 'wheel.allowedTouchTypes = @[];' $W/att.txt && grep -qF 'wheel.allowedScrollTypesMask = UIScrollTypeMaskDiscrete;' $W/att.txt && grep -qF 'objc_setAssociatedObject(fg, kStripHandlerKey, h, OBJC_ASSOCIATION_RETAIN_NONATOMIC);' $W/att.txt"
check "  ... made once per copy, only the first time it has a strip; a touch outside the strip's room is never looked at" \
  "grep -qF 'if (objc_getAssociatedObject(fg, kStripHandlerKey)) return;' $MS && [ \$(grep -c 'DMStripAttach(fg);' $MS) = 1 ] && grep -qF 'return fg && DMStripInRoom(fg, [touch locationInView:fg]);' $MS"
check "  ... never under one of our menus open on that screen (F-7), never locked, a finger only sideways (up and down are iPadOS's pulls); a trackpad scroll from where the pointer is (DMStripBeganAt: its location less its translation), a wheel's location as UIKit gives it, inside the room itself" \
  "fn $MS '__attribute__((noinline)) static BOOL DMStripCanBegin(UIView *fg, CGPoint p, CGPoint velocity, BOOL finger) {' > $W/cb.txt; grep -qF 'if (!DMStripInRoom(fg, p) || DMBarLockedNow() || fg.hidden || !fg.window) return NO;' $W/cb.txt && grep -qF 'if (gOverlay && (fg.window.screen ?: ms) == (gOverlay.window.screen ?: ms)) return NO;' $W/cb.txt && grep -qF 'return !finger || fabs(velocity.x) > fabs(velocity.y);' $W/cb.txt && grep -qF 'if (!DMStripCanBegin(fg, DMStripBeganAt(fg, (UIPanGestureRecognizer *)g, g == self.swipe, !finger && self.pointerIn, self.pointerAt), v, finger)) return NO;' $MS \
   && grep -qF 'if (lead < st->in.start || lead > st->shownEnd) return NO;' $W/cb.txt && fn $MS '__attribute__((noinline)) static CGPoint DMStripBeganAt(UIView *fg, UIPanGestureRecognizer *g, BOOL moving, BOOL pointerIn, CGPoint pointerAt) {' > $W/ba.txt && grep -qF 'if (!moving) return p;' $W/ba.txt && grep -qF 'return CGPointMake(p.x - t.x, p.y - t.y);' $W/ba.txt"
check "  ... 1.8.8.3: a scroll (two fingers or a wheel) begins where the pointer is, as the copy's own hover sees it -- the pan's location less its translation leaves out its first ~10 pt (a sideways scroll 3 to 7 pt past the room's end, at Go, moved the strip); a finger's swipe as before" \
  "grep -qF 'if (pointerIn) return pointerAt;' $W/ba.txt && awk '/if \\(pointerIn\\) return pointerAt;/{a=NR} /CGPoint p = \\[g locationInView:fg\\];/{b=NR} END{exit !(a && b > a)}' $W/ba.txt \
   && fn $MS '__attribute__((noinline)) static void DMStripAttach(UIView *fg) {' | grep -qF 'UIHoverGestureRecognizer *hover = [[UIHoverGestureRecognizer alloc] initWithTarget:h action:@selector(hovered:)];' \
   && fn $MS '__attribute__((noinline)) static void DMStripAttach(UIView *fg) {' | grep -qF '[fg addGestureRecognizer:hover];' \
   && fn $MS '__attribute__((noinline)) static void DMStripAttach(UIView *fg) {' | grep -qF 'hover.delegate = h;' && grep -qF '    if (g == self.hover) return YES;   // (the pointer' $MS \
   && grep -qF 'shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)o { return g == self.hover; }' $MS \
   && awk '/^- \\(void\\)hovered:\\(UIHoverGestureRecognizer \\*\\)g \\{/{f=1} f' $MS | grep -qF 'BOOL in = fg && (g.state == UIGestureRecognizerStateBegan || g.state == UIGestureRecognizerStateChanged);' \
   && awk '/^- \\(void\\)hovered:\\(UIHoverGestureRecognizer \\*\\)g \\{/{f=1} f' $MS | grep -qF 'if (in) self.pointerAt = [g locationInView:fg];'"
check "  ... a wheel: one title a notch; the chevrons are buttons an assistive feature uses as well (More Menus, Previous Menus)" \
  "grep -qF 'if (now - self.wheelAt < 0.08) return;' $MS && grep -qF 'b.accessibilityLabel = before ? @\"Previous Menus\" : @\"More Menus\";' $MS && grep -qF 'DMAXButton *b = [DMAXButton buttonWithType:UIButtonTypeCustom];' $MS"
check "  ... a move lays that copy out again at once and the other copies of its display at their next pass; the slide honours Reduce Motion" \
  "fn $MS '__attribute__((noinline)) static void DMStripGo(UIView *fg, int f, NSString *why) {' | grep -qF 'if (c != fg && (DMExternalScreenOf(c) != nil) == (d == 1)) [c setNeedsLayout];' && grep -qF 'BOOL still = MSBReduceMotion();' $MS"
check "common/MenuStrip.h is plain C (this test runs it), statusbar/MenuStrip.h is included by StatusBar.x, and no em or en dash in the new files" \
  "! grep -qE '@|UIKit|UIView|NSString' $MC && grep -qxF '// ==== SECTION: MenuStrip.h ====' $W/m04view.x && grep -qF '#import \"MSBDMenuBar.h\"' ../statusbar/StatusBar.x && ! grep -q \$'\\xe2\\x80\\x94\\|\\xe2\\x80\\x93' $MC $MS test-menustrip.c test-menustrip.sh && ! LC_ALL=C grep -q '[^ -~	]' $MC $MS test-menustrip.c"

# 1.8.9.5 (the owner, 4 Dec: "put the arrow after the last item"): ours a title gap after the page's last item, the strip's room ending there, the
# date by the page that reaches furthest (the real layout with them: test-barends.sh S2, S8, S11, C2)
check "1.8.9.5: ours start a title gap after the strip's shown end (the chevron after the titles, or the last title), not at a fixed place" \
  "fn $MS '__attribute__((noinline)) static BOOL DMStripLayout(' > $W/sl2.txt; grep -qF 'CGFloat shownEnd = MSBDStripShownEnd(&in, &o), stableEnd = withOurs ? in.end : MSBDStripWidestEnd(&in);' $W/sl2.txt && grep -qF 'CGFloat x = shownEnd + in.gap, sx = stableEnd + in.gap;' $W/sl2.txt && ! grep -qF 'in.end + in.gap' $W/sl2.txt"
check "  ... the strip's room (touches, region actions, a scroll) ends at its shown end; the titles' end for the date's turn is the same from every page" \
  "grep -qF 'st->shownEnd = withOurs ? in.end : shownEnd; st->stableEnd = stableEnd;' $W/sl2.txt && grep -qF 'if (leftEnd) *leftEnd = stableEnd;' $W/sl2.txt && fn $MS '__attribute__((noinline)) static BOOL DMStripInRoom(UIView *fg, CGPoint p) {' | grep -qF 'lead <= st->shownEnd + 8.0 * st->k;'"
check "  ... the chevron after the titles slides with ours when the page changes (DMStripMovers), recorded before the move and read after it" \
  "fn $MS '__attribute__((noinline)) static void DMStripGo(UIView *fg, int f, NSString *why) {' | grep -qF 'NSDictionary<NSString *, UIView *> *movers = DMStripMovers(fg);' && grep -qF 'if (ni && !ni.hidden) m[@\"<chevron after>\"] = ni;' $MS && grep -qF 'NSDictionary<NSString *, UIView *> *now = DMStripMovers(fg);' $MS"

# made-to-fail copies of common/MenuStrip.h: each must fail R1-R12 (or not build)
mi=0
mtf() {   # $1 what, $2 sed
  local d="$W/m$((++mi))"; mkdir -p "$d"
  sed -E "$2" "$MC" > "$d/in.h"; cmp -s "$d/in.h" "$MC" && { echo "FAIL  made-to-fail ($1): the change did not apply"; fails=1; return; }
  local o; o=$(run "$d/in.h" "$d/b"); local r=$?
  if [ $r = 98 ]; then echo "PASS  made-to-fail ($1): caught (does not build)"
  elif [ $r != 0 ]; then echo "PASS  made-to-fail ($1): caught ($(echo "$o" | grep -o '^FAIL  R[0-9]*' | sort | uniq -c | awk '{printf "%s%s x%s", s, $3, $1; s=", "}'))"
  else echo "FAIL  made-to-fail ($1): not caught"; fails=1; fi
}
mtf "no room kept for the chevron after the titles" 's/^    double limit = s->end - s->gap - s->chev;(.*)$/    double limit = s->end;\1/'
mtf "the room without the chevrons" 's/s->end - s->start >= 2\.0 \* \(s->chev \+ s->gap\) \+ s->minShown/s->end - s->start >= s->minShown/'
mtf "the last first one too early" 's/^        if \(MSBDStripFitsFrom\(s, f, s->start \+ s->chev \+ s->gap\)\) last = f;$/        if (MSBDStripFitsFrom(s, f, s->start)) last = f;/'
mtf "no chevron before the titles" 's/^    if \(first > 0\) \{ o\.prev = 1; o\.prevX = x; x \+= s->chev \+ s->gap; \}$/    if (first > 0) { o.prev = 0; o.prevX = x; }/'
mtf "a page back to the title before only" 's/^    int want = o\.first - 1, best = want;$/    int want = o.first - 1, best = want; return best;/'
mtf "a swipe the wrong way" 's/^    double want = MSBDStripOffsetOf\(s, first\) - moved, maxO = MSBDStripOffsetOf\(s, last\);$/    double want = MSBDStripOffsetOf(s, first) + moved, maxO = MSBDStripOffsetOf(s, last);/'
mtf "a first title too wide never cut short (nothing shows)" 's/^    if \(o\.count == 0 && limit - x >= s->minShown - 1e-6\) \{.*$/    if (0) {/'
mtf "reveal of a title after the strip stops short" 's/^    for \(int f = o\.first \+ 1; f <= last; f\+\+\) \{ MSBDStripOut p = MSBDStripAt\(s, f\); if \(i < f \+ p\.count\) return f; \}$/    return o.first;/'
mtf "the shown end at the room's end (ours at the fixed place, the empty gap back)" 's/^    if \(o->next\) return o->nextX \+ s->chev;$/    if (o->next) return s->end;/'
mtf "the shown end after the last title only (the chevron after it not counted)" 's/^    if \(o->next\) return o->nextX \+ s->chev;$//'
mtf "the widest end from the first page only (the date comes and goes as the strip moves)" 's/^    for \(int f = 0; f <= last; f\+\+\) \{ MSBDStripOut o = MSBDStripAt\(s, f\); double x = MSBDStripShownEnd\(s, &o\);/    for (int f = 0; f <= last * 0; f++) { MSBDStripOut o = MSBDStripAt(s, f); double x = MSBDStripShownEnd(s, \&o);/'
[ "$fails" = 0 ] && echo "test-menustrip: all pass" || { echo "test-menustrip: FAILED"; exit 1; }
