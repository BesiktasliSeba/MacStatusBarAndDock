#!/bin/bash
# test-menublink.sh: while the picked row of a menu blinks (0.12 s) the menu is seen and takes every touch, and one command runs (693). The real touch test of the
# menu window, the row's way to its command and the blink (statusbar/MSBDMenuWindow.x) on stand-ins. Then made-to-fail copies. TREE=<another tree>: its rows.
cd "$(dirname "$0")" || exit 1
S=${TREE:-..}/statusbar/MSBDMenuWindow.x; W=$(mktemp -d) || exit 1; bad=0; trap 'rm -rf "${W:?}"' EXIT
cat > "$W/t.m" <<'EOM'
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <objc/runtime.h>
#include "MenuFeel.h"
#define DMLog(...) (void)(__VA_ARGS__)
#define MSBD_MENU_BAR_SHARED static
@interface UIEvent : NSObject @property (nonatomic, strong) NSSet *allTouches; @end @implementation UIEvent @end
@interface UITouch : NSObject @property (nonatomic) NSInteger type; @end @implementation UITouch @end
@interface UIView : NSObject @property (nonatomic, weak) UIView *window; @property (nonatomic) CGRect bounds; - (instancetype)initWithFrame:(CGRect)f; @property (nonatomic, weak) UIView *superview; @property (nonatomic, strong) NSMutableArray *subviews; @property (nonatomic) BOOL hidden, userInteractionEnabled; @property (nonatomic) CGFloat alpha; @end
@implementation UIView
- (instancetype)init { if ((self = [super init])) { _subviews = [NSMutableArray array]; _alpha = 1; _userInteractionEnabled = YES; } return self; } - (instancetype)initWithFrame:(CGRect)f { return [self init]; }
- (void)addSubview:(UIView *)v { [self.subviews addObject:v]; v.superview = self; } - (void)removeFromSuperview { [self.superview.subviews removeObject:self]; self.superview = nil; }
- (BOOL)isDescendantOfView:(UIView *)o { for (UIView *v = self; v; v = v.superview) if (v == o) return YES; return NO; }
- (CGPoint)convertPoint:(CGPoint)p toView:(UIView *)v { return p; } - (UIView *)hitTest:(CGPoint)p withEvent:(id)e { return self.subviews.lastObject ?: self; }
@end
@interface UIWindow : UIView @end @implementation UIWindow @end
@interface UIControl : UIView @end @implementation UIControl @end
@interface UIButton : UIControl @end @implementation UIButton @end
@interface DMOverlayControl : UIControl @end @implementation DMOverlayControl @end
@interface UILabel : UIView @property (copy) NSString *text; @end @implementation UILabel @end
static UIView *gOverlay, *gMenuRotator; static UIButton *gOverlayTitle; enum { kDMRowsHostMenu = 0 }; static int gDMRowsHost; static BOOL MSBReduceMotion(void) { return NO; }
static dispatch_block_t DMCCTCloseThen(dispatch_block_t a) { return a; } static void DMCloseOverlay(void) { [gOverlay removeFromSuperview]; gOverlay = nil; gOverlayTitle = nil; }
static __weak UIView *gDMSwitchKeptFrom; static __weak UIButton *gDMSwitchKeptTitle; static BOOL gDMSwitchEndPending; static int gSwitches; static void DMMenuSwitchBegin(void) { gSwitches++; DMCloseOverlay(); } static void DMMenuSwitchEndPending(void) {} static void DMMenuSizeTake(id b) {}
@interface DMRow : UIControl @property (nonatomic) BOOL enabled; @property (nonatomic, strong) UILabel *label; @property (nonatomic, copy) dispatch_block_t handler; - (void)msbd_setBlink:(int)b; - (void)fire:(id)s forEvent:(UIEvent *)e; @end
#include "vars.inc"
@implementation DMRow - (instancetype)init { if ((self = [super init])) _enabled = YES; return self; } - (void)msbd_setBlink:(int)b {}
#include "fire.inc"
@end
#include "cut.inc"
static int bad; static void ok(const char *w, BOOL y) { printf("%s  %s\n", y ? "PASS" : "FAIL", w); if (!y) bad = 1; }
static void run(double s) { [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:s]]; }
static UIWindow *w; static UIView *hit(void) { return DMMenuWindowHitTest(w, NULL, CGPointMake(10, 10), nil); }
static DMOverlayControl *menu(void) { DMOverlayControl *o = [DMOverlayControl new]; [w addSubview:o]; o.window = w; gOverlay = o; return o; }
int main(void) { @autoreleasepool {
    Class own = objc_allocateClassPair([UIWindow class], "MSBMenuWindow", 0); class_addMethod(own, @selector(hitTest:withEvent:), (IMP)DMMenuWindowHitTest, "@@:{CGPoint=dd}@"); objc_registerClassPair(own);   // (as our menu windows are made)
    w = [own new]; __block int a = 0, b = 0; UIEvent *e = [UIEvent new]; UIButton *title = [UIButton new], *other = [UIButton new];
    ok("no menu: a touch goes to what is below", hit() == nil);
    DMOverlayControl *o = menu(); gOverlayTitle = title; DMRow *ra = [DMRow new], *rb = [DMRow new]; [o addSubview:rb]; [o addSubview:ra]; ra.handler = DMCloseThen(^{ a++; }); rb.handler = DMCloseThen(^{ b++; });
    ok("a menu is open: a touch reaches its row", hit() == ra);
    [ra fire:nil forEvent:e]; ok("its row is picked: the menu is still seen, no command yet", gOverlay == o && !a);
    ok("... a second tap goes nowhere: not to the row, not to the app behind the menu", hit() == w);
    [rb fire:nil forEvent:e]; ok("... a second finger's row is not picked too", !b); UIView *kept = nil;
    ok("... a tap on another title waits for no menu and opens none", DMTitleTapWithMenuOpen(other) && DMTitleTapWithMenuOpenKeep(other, &kept) && !kept && !gSwitches && gOverlay == o);
    run(0.5); ok("... then the menu goes and the one command has run once", !gOverlay && a == 1 && !b && hit() == nil);
    o = menu(); gOverlayTitle = title; [o addSubview:rb]; ok("the next menu takes its touches as ever", hit() == rb && !DMTitleTapWithMenuOpen(other) && gSwitches == 1);
    o = menu(); [o addSubview:rb]; [rb fire:nil forEvent:e]; DMCloseOverlay(); DMOverlayControl *n = menu(); [n addSubview:ra]; ok("closed while it blinks, and another one opened: that one takes its touches", hit() == ra);
    run(0.5); ok("... it stays open, and the command picked before still runs", gOverlay == n && b == 1);
    o = menu(); [o addSubview:rb]; [rb fire:nil forEvent:e]; DMCloseOverlay(); n = menu(); [n addSubview:ra]; gDMBlinkFrom = n; run(0.3); ok("closed while it blinks, and the next one blinks already: the end of the first leaves that one's alone (682)", gDMBlinkFrom == n && hit() == w); gDMBlinkFrom = nil; DMCloseOverlay();
    o = menu(); gOverlayTitle = title; [o addSubview:ra]; gDMSwitchKeptFrom = o; gDMSwitchKeptTitle = other; [ra fire:nil forEvent:e]; ok("an app's own menu on its way is not wanted once a row is picked", !DMMenuSwitchKeptStill(o, other)); run(0.5);
    // (a menu in a window that is not ours: a banner's, 1.9.5.3)
    UIWindow *ban = [UIWindow new]; DMOverlayControl *bo = [DMOverlayControl new]; bo.window = ban; [ban addSubview:bo]; gOverlay = bo; gOverlayTitle = nil; DMRow *rc = [DMRow new]; __block int c = 0; rc.handler = DMCloseThen(^{ c++; }); [bo addSubview:rc];
    UIView *(^at)(void) = ^UIView *{ UIView *v = ban.subviews.lastObject; return v.userInteractionEnabled ? [v hitTest:CGPointZero withEvent:nil] : nil; };
    ok("a banner's menu: a touch reaches its row", at() == rc); [rc fire:nil forEvent:e]; UIView *k = at(); ok("... its row is picked: a second tap stays in the menu, on nothing, and does not fall through the banner's window", k && k != rc && k.superview == bo && !c);
    run(0.5); ok("... then the menu goes and the command has run once", !gOverlay && c == 1);
    return bad; } }
EOM
fn() { awk -v h="$2" 'index($0, h) == 1 && !/;$/ {f=1} f {print} f && (/^}/ || /^static .*\{ .*\}/) {exit}' "$1"; }
go() { mkdir -p "$1"; { grep '^static __weak UIView \*gDMBlinkFrom;' "$2"; fn "$2" 'static BOOL DMMenuBlinking(void) {'; echo 'static DMRow *gDMRowFiring;'; } > "$1/vars.inc"; [ -n "$TREE" ] && echo '#define DMMenuBlinking() NO' >> "$1/vars.inc"
  fn "$2" '- (void)fire:(id)sender forEvent:(UIEvent *)event {' > "$1/fire.inc"
  for h in 'static UIView *DMMenuWindowHitTest(' 'static void DMRowBlinkThenClose(' 'MSBD_MENU_BAR_SHARED dispatch_block_t DMCloseThen(' 'MSBD_MENU_BAR_SHARED BOOL DMTitleTapWithMenuOpen(' 'MSBD_MENU_BAR_SHARED BOOL DMTitleTapWithMenuOpenKeep(' 'MSBD_MENU_BAR_SHARED BOOL DMMenuSwitchKeptStill('; do fn "$2" "$h"; done > "$1/cut.inc"
  clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-value -Wno-unused-variable -framework Foundation -framework CoreGraphics -I"$1" -I"${TREE:-..}/common" -o "$1/t" "$W/t.m" || return 9; "$1/t"; }
go "$W/real" "$S" || bad=1; n=0
mtf() { n=$((n + 1)); local d="$W/m$n" r; mkdir "$d"; perl -0pe "$2" "$S" > "$d/S"; cmp -s "$S" "$d/S" && { echo "FAIL  '$1' changed nothing"; bad=1; return; }
  go "$d" "$d/S" > "$d/out" 2>&1; r=$?; [ $r = 1 ] && echo "PASS  made to fail: $1 ($(grep -m1 '^FAIL' "$d/out" | cut -c7-90))" || { echo "FAIL  not noticed: $1 (rc $r)"; head -4 "$d/out"; bad=1; }; }
if [ -z "$TREE" ]; then
mtf "the blinking menu lets touches through (up to 1.9.5.2)" 's/        if \(v == gDMBlinkFrom && [^\n]*\n//'
mtf "a second finger picks a second command (up to 1.9.5.2)" 's/if \(!self\.handler \|\| DMMenuBlinking\(\)\) return;/if (!self.handler) return;/'
mtf "another title opens its menu under the command to come" 's/    if \(DMMenuBlinking\(\)\) return YES;[^\n]*\n//'
mtf "the end of one blink ends the next one's (682)" 's/if \(gDMBlinkFrom == o\) gDMBlinkFrom = nil;/gDMBlinkFrom = nil;/'
mtf "the app's own menu comes up under the command" 's/    gDMSwitchKeptFrom = nil; gDMSwitchKeptTitle = nil;   \/\/ \(an app[^\n]*\n//'
mtf "a banner's menu lets a second tap through" 's/    else \{ UIView \*still = [^\n]*\n/    else o.userInteractionEnabled = NO;\n/'
fi
c() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; bad=1; fi; }
c "a second finger on another title in the same moment opens no menu under the command, nor does the pointer on a display with iPadOS 15 (682)" "grep -qF 'if (!bfg || DMMenuBlinking() || (under && gOverlay != under)) return;' '$S' && awk '/^void MSBExt15MenuHover\(UIWindow \*from, CGPoint p\) \{/ {f=1} f && /\|\| DMMenuBlinking\(\)\) return;/ {a=1} f && /^}/ {exit !a}' '$S'"
[ $bad = 0 ] && echo "PASS  test-menublink" || echo "FAIL  test-menublink"; exit $bad
