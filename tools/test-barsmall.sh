#!/bin/bash
# test-barsmall.sh: four small faults of the menu bar (652): a light of the bar stays pale after a long press, a mouse that rests on a bar made larger counts as
# gone, the end of any menu takes the mark of a Dock or Home Screen icon's menu away, the Wi-Fi icon lies over iPadOS's dots the first time a narrow half gets
# it. The real lines on stand-ins, then made-to-fail copies. TREE=<another tree>: its rows.
cd "$(dirname "$0")" || exit 1
S=${TREE:-..}/statusbar; W=$(mktemp -d) || exit 1; bad=0; trap 'rm -rf "${W:?}"' EXIT
cat > "$W/t.m" <<'EOM'
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <objc/runtime.h>
#define DMLog(...) (void)(__VA_ARGS__)
#define CACurrentMediaTime() 5.0
@interface UIWindow : NSObject @end @implementation UIWindow @end
@interface SBFloatingDockWindow : UIWindow @end @implementation SBFloatingDockWindow @end
@interface SBHomeScreenWindow : UIWindow @end @implementation SBHomeScreenWindow @end
@interface UIView : NSObject @property (nonatomic, strong) UIWindow *window; @property (nonatomic) CGFloat alpha; @property (nonatomic) BOOL hidden; @property (nonatomic) CGRect frame; @end
@implementation UIView @end
typedef UIView UIImageView;
// 1: the lights
@interface Mag : NSObject @property (nonatomic, strong) NSMutableArray *dotAlphas; - (void)note:(UIView *)real; @end
@implementation Mag - (void)note:(UIView *)real { self.dotAlphas = [NSMutableArray array];
#include "alpha.inc"
} @end
// 2: the zones
static CGFloat gH = 24; static CGFloat DMMenuBarHeight(void) { return gH; } static CGPoint gSBFakePointer = {-1, -1}; static uint64_t gZone; static void DMAutoHideSetZone(uint64_t z) { gZone = z; }
static struct { int known; } gDMPtrRegion; static BOOL DMAutoHideActive(void) { return YES; } static CGFloat DMAutoHidePointerY(CGPoint n) { return n.y; }
#include "zone.inc"
static uint64_t poll(CGFloat y) { gZone = 9; gSBFakePointer.y = y; 
#include "poll.inc"
    return gZone; }
static uint64_t hover(CGFloat y) { gZone = 9; DMAutoHideIPadHover(CGPointMake(4, y), YES); return gZone; }
// 3: the menus
static BOOL gDockMenuOpen, gHomeMenuOpen; static UIWindow *gDockMenuWindow; static double gCtxAskedAt; static void MSBDIdleWakeAll(void) {} static void DMApplyWindowLevel(void) {} static void DMSyncWindowFade(void) {}
#include "from.inc"
@interface Box : UIView @end @implementation Box
#include "box.inc"
@end
static Box *box(void) { return [Box new]; } static void put(Box *b, UIWindow *w) { b.window = w; [b didMoveToWindow]; }
// 4: the Wi-Fi icon
typedef struct { double lo, hi; } MSBDNotch; static const void *kWiFiIconKey = &kWiFiIconKey, *kWiFiButtonKey = &kWiFiButtonKey; static const CGFloat kTitleGap = 8;
static BOOL MSBDNotchTakesIcon(const MSBDNotch *n, CGFloat x, CGFloat w, CGFloat gap, int side) { return w > 0 && x < n->hi + gap && x + w > n->lo - gap; }
static CGFloat DMWiFiLayoutIcon(UIView *fg, CGFloat left, CGFloat midY, CGFloat k) { UIView *i = objc_getAssociatedObject(fg, kWiFiIconKey);
    if (!i) { i = [UIView new]; objc_setAssociatedObject(fg, kWiFiIconKey, i, 1); objc_setAssociatedObject(fg, kWiFiButtonKey, [UIView new], 1); }
    i.hidden = NO; ((UIView *)objc_getAssociatedObject(fg, kWiFiButtonKey)).hidden = NO; i.frame = CGRectMake(left - 26, 4, 18, 14); return left - 26; }
static void wifi(UIView *fg, CGFloat *l, MSBDNotch dots) { CGFloat left = *l, iconMidY = 12, k = 1;
#include "wifi.inc"
    *l = left; }
static int bad; static void ok(const char *w, BOOL y) { printf("%s  %s\n", y ? "PASS" : "FAIL", w); if (!y) bad = 1; }
int main(void) { @autoreleasepool {
    Mag *m = [Mag new]; UIView *v = [UIView new]; double a[3] = { 1, 0.7, 0 }; BOOL all = YES; for (int i = 0; i < 3; i++) { v.alpha = a[i]; [m note:v]; all &= m.dotAlphas.count == 1 && [m.dotAlphas[0] doubleValue] == 1; }
    ok("a long press on a light: it comes back in its own full colour, whatever the press showed", all);
    ok("a bar of the usual height: the edge, the bar, below it", poll(3) == 1 && poll(20) == 2 && poll(26) == 2 && poll(30) == 3 && hover(3) == 1 && hover(26) == 2 && hover(30) == 3);
    gH = 34; ok("a larger bar: a mouse that rests in its lower part is on it", poll(32) == 2 && hover(32) == 2 && poll(36) == 2 && poll(38) == 3 && hover(38) == 3 && poll(5) == 1);
    UIWindow *dock = [SBFloatingDockWindow new], *home = [SBHomeScreenWindow new], *app = [UIWindow new]; Box *d = box(), *h = box(), *o = box();
    put(d, dock); ok("a Dock icon's menu opens: its mark is set", gDockMenuOpen && gDockMenuWindow == dock && !gHomeMenuOpen);
    put(o, app); put(o, nil); ok("... another menu ends meanwhile: the mark stays", gDockMenuOpen && gDockMenuWindow == dock);
    Box *d2 = box(); put(d2, dock); put(d, nil); ok("... a second one opens while the first one goes: the mark is the second one's", gDockMenuOpen && gDockMenuWindow == dock);
    put(d2, nil); ok("... it ends: the mark is gone", !gDockMenuOpen && !gDockMenuWindow);
    put(h, home); put(o, app); put(o, nil); BOOL s = gHomeMenuOpen; put(h, nil); ok("a Home Screen icon's menu: the same", s && !gHomeMenuOpen);
    put(d, dock); put(h, home); put(h, nil); s = gDockMenuOpen && !gHomeMenuOpen; put(d, nil); ok("both at once: each one ends its own", s && !gDockMenuOpen);
    UIView *fg = [UIView new]; MSBDNotch dots = { 80, 110 }; CGFloat left = 130; wifi(fg, &left, dots); UIView *i = objc_getAssociatedObject(fg, kWiFiIconKey), *b = objc_getAssociatedObject(fg, kWiFiButtonKey);
    ok("a narrow half gets the Wi-Fi icon for the first time, over the dots: it is left out, no room is taken", i && i.hidden && b.hidden && left == 130);
    left = 300; wifi(fg, &left, dots); ok("... with room it shows", !i.hidden && !b.hidden && left == 274); left = 130; wifi(fg, &left, dots); ok("... and without room it goes again", i.hidden && b.hidden && left == 130);
    return bad; } }
EOM
go() {   # go <folder> <the four files' folder>
  mkdir -p "$1"; grep -F '[self.dotAlphas addObject:' "$2/MSBDWindowChrome.x" > "$1/alpha.inc"
  { grep '^static uint64_t DMAutoHideZoneAt(CGFloat y)' "$2/MSBDBarAutoHide.x"; awk '/^static void DMAutoHideIPadHover\(CGPoint n, BOOL inside\) \{/{f=1} f{print} f&&/^}/{exit}' "$2/MSBDBarAutoHide.x"; } > "$1/zone.inc"
  grep -F '    if (gSBFakePointer.y >= 0) {' "$2/MSBDBarAutoHide.x" | sed 's/ return; }$/ }/' > "$1/poll.inc"
  grep '^static __weak UIView \*gDockMenuFrom' "$2/MSBDBarLayout.x" > "$1/from.inc"
  awk '/^%hook _UIContextMenuContainerView/{f=1;next} f&&/^%end/{exit} f{print}' "$2/MSBDBarLayout.x" | sed 's/^    %orig;$//' > "$1/box.inc"
  awk '/^        CGFloat was = left;/{f=1} f&&/^    \} else/{exit} f{print}' "$2/MSBDBarLook.x" > "$1/wifi.inc"
  local x; for x in alpha zone poll box wifi; do [ -s "$1/$x.inc" ] || { echo "FAIL  no $x lines found"; return 9; }; done
  clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable -framework Foundation -framework CoreGraphics -I"$1" -o "$1/t" "$W/t.m" || return 9; "$1/t"; }
go "$W/real" "$S" || bad=1; n=0
[ -n "$TREE" ] && exit $bad
broke() {   # broke <what> <file> <exact old text> <new text>
  n=$((n+1)); local d="$W/b$n"; mkdir -p "$d/s"; cp "$S/MSBDWindowChrome.x" "$S/MSBDBarAutoHide.x" "$S/MSBDBarLayout.x" "$S/MSBDBarLook.x" "$d/s/"
  A="$3" B="$4" perl -0pi -e 's/\Q$ENV{A}\E/$ENV{B}/' "$d/s/$2"; cmp -s "$S/$2" "$d/s/$2" && { echo "FAIL  broken copy ($1): its line is not there"; bad=1; return; }
  go "$d" "$d/s" > "$d/log" 2>&1; local r=$?; if [ $r = 1 ] && grep -q '^FAIL' "$d/log"; then echo "PASS  caught: $1"; else echo "FAIL  not caught ($r): $1"; bad=1; fi; }
if [ $bad = 0 ]; then
broke "the press's colour is noted" MSBDWindowChrome.x 'dotAlphas addObject:@1.0]' 'dotAlphas addObject:@(real.alpha < 0.01 ? 1.0 : real.alpha)]'
broke "26 points for every bar" MSBDBarAutoHide.x 'y <= DMMenuBarHeight() + 2.0 ?' 'y <= 26.0 ?'
broke "any menu's end clears the Dock's mark" MSBDBarLayout.x ' && gDockMenuFrom == self' ''
broke "any menu's end clears the Home Screen's mark" MSBDBarLayout.x ' && gHomeMenuFrom == self' ''
broke "the second menu is not noted" MSBDBarLayout.x 'gDockMenuWindow = w; gDockMenuFrom = self;' 'gDockMenuWindow = w; if (!gDockMenuFrom) gDockMenuFrom = self;'
broke "the icon is read before it is made" MSBDBarLook.x $'was = left;\n        left = DMWiFiLayoutIcon(fg, left, iconMidY, k);\n        UIView *wifi = objc_getAssociatedObject(fg, kWiFiIconKey);' $'was = left; UIView *wifi = objc_getAssociatedObject(fg, kWiFiIconKey);\n        left = DMWiFiLayoutIcon(fg, left, iconMidY, k);'
fi
exit $bad
