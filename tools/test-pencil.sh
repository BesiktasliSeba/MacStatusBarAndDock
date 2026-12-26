#!/bin/bash
# test-pencil.sh: the Apple Pencil does on the desktop and on windows what a finger does (693; the traffic lights: test-lightlatchtouch). The touches the bar over a
# full-screen app watches (statusbar/MSBDBarAutoHide.x DMBarRevealSeeTouches), the real code on stand-ins; the desktop's and Stage Manager's by their lines.
cd "$(dirname "$0")" || exit 1
R=${TREE:-..}; B=$R/statusbar/MSBDBarAutoHide.x; W=$(mktemp -d) || exit 1; bad=0; trap 'rm -rf "${W:?}"' EXIT
cat > "$W/t.m" <<'EOM'
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#include "BarReveal.h"
typedef enum { UITouchTypeDirect, UITouchTypeIndirect, UITouchTypePencil, UITouchTypeIndirectPointer } UITouchType; typedef enum { UITouchPhaseBegan, UITouchPhaseMoved, UITouchPhaseStationary, UITouchPhaseEnded, UITouchPhaseCancelled } UITouchPhase;
@interface UIScreen : NSObject @property (readonly) id coordinateSpace; + (UIScreen *)mainScreen; @end @implementation UIScreen + (UIScreen *)mainScreen { static UIScreen *s; return s ?: (s = [UIScreen new]); } - (id)coordinateSpace { return self; } @end
@interface UIWindow : NSObject @property (readonly) UIScreen *screen; - (CGPoint)convertPoint:(CGPoint)p toCoordinateSpace:(id)s; @end @implementation UIWindow - (UIScreen *)screen { return [UIScreen mainScreen]; } - (CGPoint)convertPoint:(CGPoint)p toCoordinateSpace:(id)s { return p; } @end
@interface UITouch : NSObject @property (strong) UIWindow *window; @property UITouchType type; @property UITouchPhase phase; @property CGPoint at; @property NSTimeInterval timestamp; - (CGPoint)locationInView:(id)v; @end @implementation UITouch - (CGPoint)locationInView:(id)v { return self.at; } @end
@interface UIEvent : NSObject @property (copy) NSSet *allTouches; @end @implementation UIEvent @end
static NSString *gBarRevealCandidate, *gBarRevealApp; static BOOL gBarRevealTouchedBelow; static double gBarRevealLastUse; static id gOverlay; static int gShown; static double CACurrentMediaTime(void) { return 1; } static double DMMenuBarHeight(void) { return 24; }
static BOOL DMBarRevealAllowed(void) { return YES; } static void DMBarRevealShow(NSString *b, int how, NSString *why) { gShown++; }
#include "cut.inc"
static int bad; static void ok(const char *w, BOOL y) { printf("%s  %s\n", y ? "PASS" : "FAIL", w); if (!y) bad = 1; }
static UIWindow *win; static void touch(UITouch *t, UITouchPhase p, CGFloat y, double at) { t.window = win; t.phase = p; t.at = CGPointMake(300, y); t.timestamp = at; UIEvent *e = [UIEvent new]; e.allTouches = [NSSet setWithObject:t]; DMBarRevealSeeTouches(e); }
int main(void) { @autoreleasepool {
    win = [UIWindow new]; UITouch *f = [UITouch new], *p = [UITouch new]; p.type = UITouchTypePencil; gBarRevealCandidate = gBarRevealApp = @"game";
    touch(f, UITouchPhaseBegan, 400, 1); ok("the bar is out over a full-screen app: a finger below it sends it away", gBarRevealTouchedBelow); gBarRevealTouchedBelow = NO;
    touch(p, UITouchPhaseBegan, 400, 2); ok("... the Pencil too", gBarRevealTouchedBelow); gBarRevealTouchedBelow = NO; touch(p, UITouchPhaseBegan, 10, 3); ok("... not on the bar itself", !gBarRevealTouchedBelow);
    gBarRevealApp = nil; touch(f, UITouchPhaseBegan, 1, 10); touch(f, UITouchPhaseMoved, 90, 10.1); ok("a finger's swipe down from the top edge brings it", gShown == 1);
    touch(p, UITouchPhaseBegan, 1, 20); touch(p, UITouchPhaseMoved, 90, 20.1); ok("... a line drawn down from there with the Pencil does not", gShown == 1);
    return bad; } }
EOM
awk '/^static struct \{.*gBarRevealFinger;/ {print} /^static CGPoint DMBarRevealScreenPoint\(/ {f=1} /^static void DMBarRevealSeeTouches\(/ {f=1} f {print} f && /^}/ {f=0}' "$B" > "$W/cut.inc"
clang -fobjc-arc -Wall -Wno-unused-function -framework Foundation -framework CoreGraphics -I"$W" -I"$R/common" -o "$W/t" "$W/t.m" && "$W/t" || bad=1
c() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; bad=1; fi; }
c "the desktop follows it: an icon is dragged, a rectangle drawn" "grep -qF 'if (t.type != UITouchTypeDirect && t.type != UITouchTypePencil && t.type != UITouchTypeIndirectPointer) continue;' $R/statusbar/MSBDDesktopNotes.m && grep -qF '(o.type == UITouchTypeDirect || o.type == UITouchTypePencil) && o.phase != UITouchPhaseBegan' $R/statusbar/MSBDDesktopNotes.m"
c "Stage Manager: its tap on a window behind brings that window forward" "awk '/^MSBD_STAGE_MODULE_SHARED void DMSMActivateOnTouch\\(UIEvent \\*event\\) \\{/ {f=1} f {print} f && /^}/ {exit}' $R/statusbar/MSBDStageDragResize.x | grep -qF 'if (x.type != UITouchTypeDirect && x.type != UITouchTypePencil) continue;'"
[ $bad = 0 ] && echo "PASS  test-pencil" || echo "FAIL  test-pencil"; exit $bad
