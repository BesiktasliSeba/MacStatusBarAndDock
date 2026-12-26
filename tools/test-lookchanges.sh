#!/bin/bash
# test-lookchanges.sh: the look changes while things of ours are open (702). Light / Dark: Finder's and our other windows, the Mac Switcher's kept pictures, the
# Lock Screen at its wake. Bold Text: the bar's titles. A very long name: the menus after it, iPadOS's dots. The real functions on stand-ins, then made-to-fail
# copies. TREE=<another tree>: its rows.
cd "$(dirname "$0")" || exit 1
R=${TREE:-..}; W=$(mktemp -d) || exit 1; bad=0; trap 'rm -rf "${W:?}"' EXIT
cat > "$W/t.m" <<'EOM'
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#include "DotsNotch.h"
#define DMLog(...) (void)(__VA_ARGS__)
#define MLLog(...) (void)0
#define MSBD_INTERNAL static
#define MSBD_MENU_BAR_SHARED static
typedef enum { UIUserInterfaceStyleUnspecified, UIUserInterfaceStyleLight, UIUserInterfaceStyleDark } UIUserInterfaceStyle;
@interface UITraitCollection : NSObject @property UIUserInterfaceStyle userInterfaceStyle; @end @implementation UITraitCollection @end
static UITraitCollection *gTraits; @interface UIScreen : NSObject @property (readonly) UITraitCollection *traitCollection; + (UIScreen *)mainScreen; @end @implementation UIScreen + (UIScreen *)mainScreen { return [UIScreen new]; } - (UITraitCollection *)traitCollection { return gTraits; } @end
@interface UIView : NSObject @property (readonly) UITraitCollection *traitCollection; @property int laid; - (void)setNeedsLayout; @end @implementation UIView - (UITraitCollection *)traitCollection { return gTraits; } - (void)setNeedsLayout { self.laid++; } @end
@interface UIWindow : UIView @property (nonatomic) UIUserInterfaceStyle overrideUserInterfaceStyle; @property int sets; @end @implementation UIWindow - (void)setOverrideUserInterfaceStyle:(UIUserInterfaceStyle)s { _overrideUserInterfaceStyle = s; self.sets++; } @end
@interface DMNativeWindow : UIView @end @implementation DMNativeWindow @end static UIWindow *gNativeLayer, *gNativePinnedLayer; static NSArray *gNativeWindows;
#include "native.inc"
// the Mac Switcher
static NSMutableDictionary *gMSWShots, *gMSWShotSet, *gMSWWinShots; static BOOL gMSWSwitching; static void DMMSWFreePictures(NSString *w) { [gMSWShots removeAllObjects]; [gMSWShotSet removeAllObjects]; [gMSWWinShots removeAllObjects]; }
#include "msw.inc"
// the Lock Screen
enum { kMLPartBackground = 1 }; static BOOL gFaceUp = YES, gContrast; static BOOL MLPart(int p) { return YES; } static NSString *gSource = @"w1", *gBackdropKeyShown; static NSString *MLBackdropSource(void) { return gSource; } static BOOL MLLandscape(UIView *v) { return NO; } static NSSet *gEmptyKeys; static int gMade, gLaid; static BOOL UIAccessibilityDarkerSystemColorsEnabled(void) { return gContrast; }
static NSString *MLBackdropKey(NSString *s, BOOL l, BOOL d, BOOL c) { return [NSString stringWithFormat:@"%@ %d%d%d", s, l, d, c]; } static void MLRelayoutAll(void) { gLaid++; } static void MLBackdropPrepare(UIView *cv) { gMade++; gBackdropKeyShown = MLBackdropKey(gSource, NO, gTraits.userInterfaceStyle == UIUserInterfaceStyleDark, gContrast); }
#include "lock.inc"
// Bold Text
static BOOL gBold; static BOOL UIAccessibilityIsBoldTextEnabled(void) { return gBold; } enum { UIFontWeightRegular }; #define NSFontAttributeName @"f"
@interface UIFont : NSObject @property double pointSize; @property BOOL bold; + (UIFont *)systemFontOfSize:(double)s weight:(double)w; @end @implementation UIFont + (UIFont *)systemFontOfSize:(double)s weight:(double)w { UIFont *f = [UIFont new]; f.pointSize = s; f.bold = gBold; return f; } @end
@interface NSString (T) - (CGSize)sizeWithAttributes:(NSDictionary *)a; @end @implementation NSString (T) - (CGSize)sizeWithAttributes:(NSDictionary *)a { return CGSizeMake(self.length * (((UIFont *)a[@"f"]).bold ? 9 : 8), 10); } @end
#include "width.inc"
static UIFont *title(UIFont *baseFont, double weight) {
#include "font.inc"
    return font; }
static int bad; static void ok(const char *w, BOOL y) { printf("%s  %s\n", y ? "PASS" : "FAIL", w); if (!y) bad = 1; }
int main(void) { @autoreleasepool { gTraits = [UITraitCollection new]; gTraits.userInterfaceStyle = UIUserInterfaceStyleLight; DMNativeWindow *f = [DMNativeWindow new]; gNativeWindows = @[f];
    MSBDNativeStyleFollow(UIUserInterfaceStyleLight); gNativeLayer = [UIWindow new]; gNativePinnedLayer = [UIWindow new]; MSBDNativeStyleFollow(UIUserInterfaceStyleLight); ok("our windows take the iPad's light look, SpringBoard's own may stay dark", gNativeLayer.overrideUserInterfaceStyle == UIUserInterfaceStyleLight && gNativePinnedLayer.overrideUserInterfaceStyle == UIUserInterfaceStyleLight && f.laid == 1);
    MSBDNativeStyleFollow(UIUserInterfaceStyleLight); ok("... and nothing is written while it stays", gNativeLayer.sets == 1 && f.laid == 1); MSBDNativeStyleFollow(UIUserInterfaceStyleDark); ok("dark at sunset: open windows follow, their grips too", gNativeLayer.overrideUserInterfaceStyle == UIUserInterfaceStyleDark && gNativePinnedLayer.sets == 2 && f.laid == 2);
    void (^fill)(void) = ^{ gMSWShots = [@{ @1: @1 } mutableCopy]; gMSWShotSet = [@{ @1: @1 } mutableCopy]; gMSWWinShots = [@{ @1: @1 } mutableCopy]; }; fill(); DMMSWStyleWatch(); DMMSWStyleWatch(); ok("the Mac Switcher keeps its pictures while the look stays", gMSWShots.count && gMSWWinShots.count);
    gTraits.userInterfaceStyle = UIUserInterfaceStyleDark; gMSWSwitching = YES; DMMSWStyleWatch(); BOOL kept = gMSWShots.count == 1; gMSWSwitching = NO; DMMSWStyleWatch(); ok("... Light / Dark switched: they go, not in the middle of a slide", kept && !gMSWShots.count && !gMSWWinShots.count); fill(); DMMSWStyleWatch(); ok("... new ones stay", gMSWShots.count);
    UIView *cv = [UIView new]; gTraits.userInterfaceStyle = UIUserInterfaceStyleLight; MLBackdropPrepare(cv); gMade = gLaid = 0; MLBackdropWake(cv); ok("woken in the same look: nothing is made", !gMade && !gLaid); gTraits.userInterfaceStyle = UIUserInterfaceStyleDark; MLBackdropWake(cv); ok("locked in the light, woken in the dark: the Lock Screen's picture and cards follow", gMade == 1 && gLaid == 1);
    gContrast = YES; MLBackdropWake(cv); gSource = @"w2"; MLBackdropWake(cv); ok("... another contrast, another picture: the same", gMade == 3); gFaceUp = NO; gContrast = NO; MLBackdropWake(cv); gFaceUp = YES; gEmptyKeys = [NSSet setWithObject:@"w2 010"]; MLBackdropWake(cv); ok("... not without our face up, nor for one that has no picture", gMade == 3);
    UIFont *b = [UIFont new]; b.pointSize = 14; double w1 = DMAMTitleWidth(@"Window", b); UIFont *t1 = title(b, 0), *t2 = title(b, 0); gBold = YES; double w2 = DMAMTitleWidth(@"Window", b); UIFont *t3 = title(b, 0); gBold = NO; ok("Bold Text turned on: the bar's titles are made and measured anew; one kept font each", w2 > w1 && t1 == t2 && t3 != t1 && t3.bold && title(b, 0) == t1 && DMAMTitleWidth(@"Window", b) == w1);
    MSBDNotch none = { 0 }, dots = { 0 }; MSBDNotchAdd(&dots, 600, 20, 10); double e = MSBDBarNameEnd(&none, 50, 900, 120); ok("a very long name takes less than half of the bar's room", e > 170 && e < 450); ok("... in a narrow one at least 120 points, never past its end", MSBDBarNameEnd(&none, 50, 250, 120) == 170 && MSBDBarNameEnd(&none, 50, 120, 120) == 120);
    double d = MSBDBarNameEnd(&dots, 300, 1300, 120); ok("... with iPadOS's dots in the bar it stops before them, and does not start past them", d == dots.lo[0] && MSBDNotchSkip(&dots, 300, d - 300) == 300); double n = MSBDBarNameEnd(&dots, 480, 1300, 120); ok("... too near them for any name: past them, as before", n > dots.lo[0] && MSBDNotchSkip(&dots, 480, 200) == dots.hi[0]);
    ok("... and not the whole bar behind them either", n > dots.hi[0] + 200 && n < 1000); MSBDNotch two = { 0 }; MSBDNotchAdd(&two, 252, 10, 16); MSBDNotchAdd(&two, 392, 10, 16); double behind = MSBDBarNameEnd(&two, 150, 1300, 120); ok("... two apps' dots, both close: behind the second", behind > two.hi[1] + 200 && behind < 1000);
    MSBDNotch near = { 0 }, half = { 0 }; MSBDNotchAdd(&near, 252, 10, 16); MSBDNotchAdd(&half, 219, 10, 16); double a = MSBDBarNameEnd(&near, 89, 380, 120), b2 = MSBDBarNameEnd(&half, 78, 322, 120);
    ok("Split View's larger half, the dots right behind the start: the name gets the room behind them, to the end of the bar", MSBDNotchSkip(&near, 89, 120) >= near.hi[0] && a == 380 && b2 == 322); ok("... dots that leave it room: as before", MSBDBarNameEnd(&near, 60, 380, 120) == near.lo[0]);
    return bad; } }
EOM
sed -i '' 's/ #define NSFontAttributeName @"f"$/\
#define NSFontAttributeName @"f"/' "$W/t.m"
fn() { awk -v h="$2" 'index($0, h) == 1 && !/;$/ && !/;   \/\// {f=1} f {print} f && /^}/ {exit}' "$1"; }
go() { mkdir -p "$1"; fn "$2/statusbar/MSBDNativeWindowFinder.m" 'MSBD_INTERNAL void MSBDNativeStyleFollow(' > "$1/native.inc"; fn "$2/statusbar/MSBDMacSwitcher.m" 'static void DMMSWStyleWatch(void) {' > "$1/msw.inc"; fn "$2/macsettings/MacLockScreen.x" 'static void MLBackdropWake(' > "$1/lock.inc"
  fn "$2/statusbar/MSBDAppMenusHost.x" 'MSBD_MENU_BAR_SHARED CGFloat DMAMTitleWidth(NSString *text, UIFont *baseFont) {' > "$1/width.inc"; awk '/^    static NSMutableDictionary<NSString \*, UIFont \*> \*fonts;/{f=1} f{print} f&&/fonts\[fontKey\] = font; \}/{exit}' "$2/statusbar/MSBDBarLook.x" > "$1/font.inc"
  clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-value -Wno-unused-variable -framework Foundation -framework CoreGraphics -I"$1" -I"$2/common" -o "$1/t" "$W/t.m" || return 9; "$1/t"; }
sites() { local T=$1 r=0; c() { if eval "$2"; then [ -n "$Q" ] || echo "PASS  $1"; else [ -n "$Q" ] || echo "FAIL  $1"; r=1; fi; }
  c "asked on the watcher's tick, at every wake, at every look of the switcher" "fn $T/statusbar/MSBDMenuWindow.x 'static void DMOverlayStyleFollow(void) {' | grep -q 'MSBDNativeStyleFollow(DMSystemInterfaceStyle());' && fn $T/macsettings/MacLockScreen.x 'static void MLWake(' | grep -q '^    MLBackdropWake(cs.view);' && fn $T/statusbar/MSBDMacSwitcher.m 'static void DMMSWTick(void) {' | grep -q 'DMMSWStyleWatch();'"
  c "another Desktop Picture: the other desktops' kept pictures go" "fn $T/statusbar/MSBDMacSwitcher.m 'static void DMMSWOurWallChanged(void) {' | grep -q 'DMMSWDeskShotsDrop();' && grep -qF 'static void DMMSWDeskShotsDrop(void) { [gMSWShots removeAllObjects]; [gMSWShotSet removeAllObjects]; }' $T/statusbar/MSBDMacSwitcher.m"
  c "the name's limit is asked for in the bar; the two questions stay on the screen" "grep -q 'MSBDBarNameEnd(&gDMNotchNow, titlesStart, titleMaxRight, 120.0 \* k)' $T/statusbar/MSBDBarLayout.x && [ \$(grep -c 'CGFloat pillW = MIN(q.bounds.size.width + 44.0, host.bounds.size.width - 24.0)' $T/statusbar/MSBDWindowMinimize.x) = 2 ] && [ \$(grep -c 'q.frame = CGRectMake(22.0, 0, pillW - 44.0, 40.0);' $T/statusbar/MSBDWindowMinimize.x) = 2 ]"
  c "the gallery of pictures follows Light / Dark" "fn $T/statusbar/macstatusbarprefs/MSBWallpaperController.m '- (void)traitCollectionDidChange:' | grep -q 'reloadData'"
  return $r; }
go "$W/real" "$R" || bad=1; sites "$R" || bad=1; [ -n "$TREE" ] && exit $bad; n=0
F="statusbar/MSBDNativeWindowFinder.m statusbar/MSBDMacSwitcher.m macsettings/MacLockScreen.x statusbar/MSBDAppMenusHost.x statusbar/MSBDBarLook.x common/DotsNotch.h"
broke() { n=$((n+1)); local d="$W/b$n" f; for f in $F; do mkdir -p "$d/tree/${f%/*}"; cp "$R/$f" "$d/tree/$f"; done; A="$3" B="$4" perl -0pi -e 's/\Q$ENV{A}\E/$ENV{B}/' "$d/tree/$2"; cmp -s "$R/$2" "$d/tree/$2" && { echo "FAIL  broken copy ($1): its line is not there"; bad=1; return; }
  go "$d" "$d/tree" > "$d/log" 2>&1; local r=$?; if [ $r = 1 ] && grep -q '^FAIL' "$d/log"; then echo "PASS  caught: $1"; else echo "FAIL  not caught ($r): $1"; grep -m2 error "$d/log"; bad=1; fi; }
if [ $bad = 0 ]; then
broke "pinned windows do not follow" statusbar/MSBDNativeWindowFinder.m 'UIWindow *l = i ? gNativePinnedLayer : gNativeLayer;' 'UIWindow *l = gNativeLayer;'
broke "written at every tick" statusbar/MSBDNativeWindowFinder.m 'if (l && l.overrideUserInterfaceStyle != now)' 'if (l)'
broke "the pictures go in the middle of a slide" statusbar/MSBDMacSwitcher.m 'if (now == last || gMSWSwitching) return;' 'if (now == last) return;'
broke "the old pictures stay" statusbar/MSBDMacSwitcher.m 'if (!first && (gMSWShots.count' 'if (0 && (gMSWShots.count'
broke "every wake makes the picture" macsettings/MacLockScreen.x '[gBackdropKeyShown isEqualToString:key] || ' ''
broke "the titles keep their font" statusbar/MSBDBarLook.x 'baseFont.pointSize, weight, UIAccessibilityIsBoldTextEnabled()]' 'baseFont.pointSize, weight, 0]'
broke "the titles keep their measure" statusbar/MSBDAppMenusHost.x 'baseFont.pointSize, UIAccessibilityIsBoldTextEnabled(), text' 'baseFont.pointSize, 0, text'
broke "a long name takes the bar" common/DotsNotch.h '(end - x) * 0.45' '(end - x)'
broke "it goes into the dots" common/DotsNotch.h 'e = z->lo[i];' ';'
broke "dots right behind the start leave it no room (a first state of 1.9.5.3)" common/DotsNotch.h $'        x = z->hi[i]; room = (end - x) * 0.45; e = x + (room > least ? room : least);\n' ''
broke "behind the dots it takes the whole bar (a first state of 1.9.5.3)" common/DotsNotch.h 'x = z->hi[i]; room = (end - x) * 0.45; e = x + (room > least ? room : least);' 'return end;'
fi
exit $bad
