#!/bin/bash
# test-tvscrollpress.sh: on the iPadOS 15 desktop of a display the held button and two scrolling fingers never share a drag, and a card of the Recent Windows Strip
# follows one finger (693). The shield's real -scroll:, its touches and XPressDrop (statusbar/Ext15Desktop.m), and DMRStripPress (statusbar/MSBDMacSwitcher.m),
# on stand-ins. Then made-to-fail copies. TREE=<another tree>: the rows on that one.
cd "$(dirname "$0")" || exit 1
R=${TREE:-..}; E=$R/statusbar/Ext15Desktop.m; M=$R/statusbar/MSBDMacSwitcher.m; W=$(mktemp -d) || exit 1; bad=0; trap 'rm -rf "${W:?}"' EXIT
cat > "$W/t.m" <<'EOM'
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#define XLINE(...) (void)0
typedef NS_ENUM(NSInteger, UIGestureRecognizerState) { UIGestureRecognizerStatePossible, UIGestureRecognizerStateBegan, UIGestureRecognizerStateChanged, UIGestureRecognizerStateEnded, UIGestureRecognizerStateCancelled, UIGestureRecognizerStateFailed };
typedef long UIKeyModifierFlags; enum { UITouchTypeDirect = 0, UITouchTypeIndirectPointer = 3, UIEventButtonMaskSecondary = 2 };
@interface UIEvent : NSObject @property long buttonMask; @end @implementation UIEvent @end
@interface UITouch : NSObject @property long type; @property CGPoint at; @property double timestamp; - (CGPoint)locationInView:(id)v; @end @implementation UITouch - (CGPoint)locationInView:(id)v { return self.at; } @end
@interface UIScreen : NSObject + (UIScreen *)mainScreen; @property (readonly) id coordinateSpace; @end @implementation UIScreen + (UIScreen *)mainScreen { return nil; } - (id)coordinateSpace { return self; } @end
@interface UIResponder : NSObject - (void)touchesBegan:(NSSet *)t withEvent:(id)e; - (void)touchesMoved:(NSSet *)t withEvent:(id)e; - (void)touchesEnded:(NSSet *)t withEvent:(id)e; - (void)touchesCancelled:(NSSet *)t withEvent:(id)e; @end
@implementation UIResponder - (void)touchesBegan:(NSSet *)t withEvent:(id)e {} - (void)touchesMoved:(NSSet *)t withEvent:(id)e {} - (void)touchesEnded:(NSSet *)t withEvent:(id)e {} - (void)touchesCancelled:(NSSet *)t withEvent:(id)e {} @end
@interface UIView : UIResponder - (CGPoint)convertPoint:(CGPoint)p toCoordinateSpace:(id)s; @end @implementation UIView - (CGPoint)convertPoint:(CGPoint)p toCoordinateSpace:(id)s { return p; } @end
@interface UIGestureRecognizer : UIResponder @property UIGestureRecognizerState state; @property UIKeyModifierFlags modifierFlags; @end @implementation UIGestureRecognizer @end
@interface UIPanGestureRecognizer : UIGestureRecognizer @property CGPoint tr; - (CGPoint)translationInView:(id)v; @end @implementation UIPanGestureRecognizer - (CGPoint)translationInView:(id)v { return self.tr; } @end
static NSMutableArray *gDid; static BOOL gOnTV = YES, gStayCarried, gPressCancelled; static double gShieldHeardAt; static double CACurrentMediaTime(void) { return 1; }
typedef struct { BOOL down, begun, x; } XPress; static XPress gPress; static CGPoint gPressMoved; static CGFloat XPointerGain(void) { return 1; } static CGFloat XTVScale(void) { return 1; } static void XCarryRead(void) {} static BOOL XEventIsRightClick(id e) { return NO; } static void XCursorRightClick(void) {}
static BOOL XTouchIsPointer(UITouch *t) { return t.type == UITouchTypeIndirectPointer; } static BOOL gLight; static void XLightsPress(BOOL on) { gLight = on; }
static NSString *gWhat;   // (what is dragged under the cursor: one thing, as the real one's shared state)
static void XDragBegin(BOOL scroll) { if (gWhat) [gDid addObject:[gWhat stringByAppendingString:@" lost"]]; gWhat = scroll ? @"scroll" : @"file"; }
static void XDragMove(CGPoint t, BOOL end) { if (!gWhat) return; if (end) { [gDid addObject:[NSString stringWithFormat:@"%@ %@ at %.0f", gWhat, gPressCancelled ? @"put back" : @"let go", t.x]]; gWhat = nil; } }
#include "drop.inc"
@interface Shield : UIView @end
@implementation Shield
- (void)press:(UITouch *)t phase:(int)phase {   // (the real one's order: a press that becomes a drag begins it)
    if (phase == 0) { gPress = (XPress){YES, YES, NO}; gPressMoved = CGPointZero; BEGIN XDragBegin(NO); } else if (phase == 1) { gPressMoved = t.at; XDragMove(gPressMoved, NO); } else if (gPress.begun) { gPressCancelled = phase == 3; XDragMove(gPressMoved, YES); gPressCancelled = NO; gPress = (XPress){NO, NO, NO}; } }
#include "shield.inc"
@end
static id gRStripRoot;
#include "strip.inc"
static NSString *all(void) { NSString *s = [gDid componentsJoinedByString:@", "]; [gDid removeAllObjects]; return s; }
static int bad; static void ok(const char *w, BOOL y, NSString *s) { printf("%s  %s%s%s\n", y ? "PASS" : "FAIL", w, y ? "" : ": ", y ? "" : s.UTF8String ?: ""); if (!y) bad = 1; }
static NSSet *S(id a, id b) { return [NSSet setWithObjects:a, b, nil]; }
int main(void) { @autoreleasepool {
    gDid = [NSMutableArray array]; Shield *v = [Shield new]; UIPanGestureRecognizer *g = [UIPanGestureRecognizer new]; UITouch *btn = [UITouch new], *fin = [UITouch new]; btn.type = UITouchTypeIndirectPointer; UIEvent *e = [UIEvent new]; NSString *s;
    #define SC(st, x) do { g.state = UIGestureRecognizerState##st; g.tr = CGPointMake(x, 0); [v scroll:g]; } while (0)
    SC(Began, 0); SC(Changed, 40); SC(Ended, 50); s = all(); ok("two fingers scroll the app on the display", [s isEqual:@"scroll let go at 50"], s);
    [v touchesBegan:S(btn, nil) withEvent:e]; btn.at = CGPointMake(70, 0); [v touchesMoved:S(btn, nil) withEvent:e]; [v touchesEnded:S(btn, nil) withEvent:e]; s = all(); ok("the button carries a file and drops it", [s isEqual:@"file let go at 70"] && !gLight, s);
    [v touchesBegan:S(btn, nil) withEvent:e]; SC(Began, 0); SC(Changed, 40); SC(Ended, 50); s = all(); ok("a scroll while a file is carried: the file is not dropped", !s.length && [gWhat isEqual:@"file"], s);
    btn.at = CGPointMake(90, 0); [v touchesMoved:S(btn, nil) withEvent:e]; [v touchesEnded:S(btn, nil) withEvent:e]; s = all(); ok("... it is let go where the button comes up", [s isEqual:@"file let go at 90"], s);
    SC(Began, 0); SC(Changed, 40); [v touchesBegan:S(btn, nil) withEvent:e]; s = all(); ok("the button goes down in the middle of a scroll: that one is ended, not lost", [s isEqual:@"scroll put back at 40"] && [gWhat isEqual:@"file"], s); SC(Changed, 60); SC(Ended, 60); s = all(); ok("... the rest of the scroll does nothing", !s.length, s); [v touchesEnded:S(btn, nil) withEvent:e]; all();
    SC(Began, 0); SC(Changed, 30); XPressDrop(); s = all(); ok("a finger on the iPad in the middle of a scroll: the app's touch on the display ends", [s isEqual:@"scroll put back at 30"], s); SC(Ended, 30); s = all(); ok("... once", !s.length, s);
    BOOL good = YES; for (int i = 0; i < 40; i++) { UITouch *f = [UITouch new]; [v touchesBegan:S(btn, nil) withEvent:e]; [v touchesEnded:i & 1 ? S(btn, f) : S(f, btn) withEvent:e]; good &= [all() isEqual:@"file let go at 0"] && !gPress.down; btn = [UITouch new]; btn.type = UITouchTypeIndirectPointer; } ok("the button and a finger come up in one event: the button's lift is never missed", good, @"");
    [v touchesBegan:S(btn, nil) withEvent:e]; [v touchesEnded:S(fin, nil) withEvent:e]; ok("a finger lifted elsewhere leaves the pressed light alone", gLight, @""); [v touchesEnded:S(btn, nil) withEvent:e]; all();
    DMRStripPress *p = [DMRStripPress new]; UITouch *a = [UITouch new], *b = [UITouch new]; a.at = CGPointMake(10, 0); b.at = CGPointMake(500, 0); [p touchesBegan:S(a, nil) withEvent:e]; a.at = CGPointMake(30, 0); [p touchesMoved:S(a, nil) withEvent:e]; ok("a card of the strip follows its finger", p.last.x == 30 && p.state == UIGestureRecognizerStateChanged, @"");
    [p touchesBegan:S(b, nil) withEvent:e]; [p touchesMoved:S(b, nil) withEvent:e]; ok("... a second finger on it does not take it along", p.last.x == 30, @""); [p touchesEnded:S(b, nil) withEvent:e]; ok("... nor let it go", p.state == UIGestureRecognizerStateChanged, @"");
    a.at = CGPointMake(60, 0); [p touchesEnded:S(a, b) withEvent:e]; ok("... its own does, where it is", p.state == UIGestureRecognizerStateEnded && p.last.x == 60, @"");
    return bad; } }
EOM
fn() { awk -v h="$2" 'index($0, h) == 1 && !/;$/ {f=1} f {print} f && (/^}/ || /^[-s].*\{ .*\}$/ || /^static .*\{ .*\}/) {exit}' "$1"; }
go() { mkdir -p "$1"; { grep '^static BOOL gShieldScroll;' "$2"; for h in 'static void XScrollDrop(void) {' 'static UITouch *XPointerTouch(' 'static void XPressDrop(void) {'; do fn "$2" "$h"; done; } > "$1/drop.inc"
  for h in '- (void)scroll:(UIPanGestureRecognizer *)g {' '- (void)touchesBegan:(' '- (void)touchesMoved:(' '- (void)touchesEnded:(' '- (void)touchesCancelled:('; do awk -v h="$h" '/^@implementation MSBExt15ShieldView/ {on=1} on' "$2" > "$1/half"; fn "$1/half" "$h"; done > "$1/shield.inc"
  awk '/^@interface DMRStripPress : UIGestureRecognizer/ {f=1} f {print} /^@implementation DMRStripPress/ {g=1} f && g && /^@end/ {exit}' "$3" > "$1/strip.inc"
  local begin=; grep -B2 'gTVCursorPos = gPressCursor; XDragBegin(NO);' "$2" | grep -q '^        XScrollDrop();' && begin='XScrollDrop();'
  clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-value -Wno-unused-variable -DBEGIN="$begin" -framework Foundation -framework CoreGraphics -I"$1" -o "$1/t" "$W/t.m" || return 9; "$1/t"; }
go "$W/real" "$E" "$M" || bad=1; n=0
mtf() { n=$((n + 1)); local d="$W/m$n" r a=$E b=$M; mkdir "$d"; if [ "$2" = E ]; then perl -0pe "$3" "$E" > "$d/S"; a=$d/S; cmp -s "$E" "$d/S"; else perl -0pe "$3" "$M" > "$d/S"; b=$d/S; cmp -s "$M" "$d/S"; fi && { echo "FAIL  '$1' changed nothing"; bad=1; return; }
  go "$d" "$a" "$b" > "$d/out" 2>&1; r=$?; [ $r = 1 ] && echo "PASS  made to fail: $1 ($(grep -m1 '^FAIL' "$d/out" | cut -c7-90))" || { echo "FAIL  not noticed: $1 (rc $r)"; head -4 "$d/out"; bad=1; }; }
if [ -z "$TREE" ]; then
mtf "a scroll takes the carried file (up to 1.9.5.2)" E 's/ && !gPress\.down && !gPress\.begun\) \{ XDragBegin\(YES\);/) { XDragBegin(YES);/'
mtf "the button takes over without ending the scroll (up to 1.9.5.2)" E 's/        XScrollDrop\(\);\n(        CGPoint at = gTVCursorPos;)/$1/'
mtf "a scroll stays down when the pointer leaves (up to 1.9.5.2)" E 's/(static void XPressDrop\(void\) \{\n)    XScrollDrop\(\);\n/$1/'
mtf "the first touch of an event is asked for its kind (up to 1.9.5.2)" E 's/\{ for \(UITouch \*t in touches\) if \(XTouchIsPointer\(t\)\) return t; return nil; \}/{ UITouch *t = touches.anyObject; return XTouchIsPointer(t) ? t : nil; }/'
mtf "any finger lets the strip's card go (up to 1.9.5.2)" M 's/    if \(t && !\[touches containsObject:t\]\) return;\n//'
fi
[ $bad = 0 ] && echo "PASS  test-tvscrollpress" || echo "FAIL  test-tvscrollpress"; exit $bad
