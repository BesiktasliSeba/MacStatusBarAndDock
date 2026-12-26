#!/bin/bash
# test-onehand.sh: a Finder window is moved or resized by one hand at a time, and not at all once it is put away (693). The real -dm_move:, -dm_resize: and
# -dm_putAwayUnder: (statusbar/MSBDNativeWindowFinder.m) with common/OneHand.h on stand-ins; the note's two by their lines, and the keys an app forgets
# (common/MenuKeys.h). Then made-to-fail copies. TREE=<another tree>: the rows on that one.
cd "$(dirname "$0")" || exit 1
R=${TREE:-..}; F=$R/statusbar/MSBDNativeWindowFinder.m; W=$(mktemp -d) || exit 1; bad=0; trap 'rm -rf "${W:?}"' EXIT
cat > "$W/t.m" <<'EOM'
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <QuartzCore/QuartzCore.h>
#define DMLog(...) (void)(__VA_ARGS__)
typedef NS_ENUM(NSInteger, UIGestureRecognizerState) { UIGestureRecognizerStatePossible, UIGestureRecognizerStateBegan, UIGestureRecognizerStateChanged, UIGestureRecognizerStateEnded, UIGestureRecognizerStateCancelled, UIGestureRecognizerStateFailed };
typedef enum { UITouchPhaseBegan, UITouchPhaseMoved, UITouchPhaseStationary, UITouchPhaseEnded, UITouchPhaseCancelled } UITouchPhase;
@interface UITouch : NSObject @property UITouchPhase phase; @property double timestamp; @end @implementation UITouch @end
@interface UIView : NSObject @property (strong) UIView *superview; @property (nonatomic) CGRect frame; @property NSInteger tag; @property BOOL hidden; @end @implementation UIView @end
@interface UIGestureRecognizer : NSObject @property UIGestureRecognizerState state; @property (strong) UIView *view; @property CGPoint tr; @property NSUInteger numberOfTouches; - (CGPoint)locationInView:(id)v; - (CGPoint)translationInView:(id)v; @end
@implementation UIGestureRecognizer - (CGPoint)locationInView:(id)v { return self.tr; } - (CGPoint)translationInView:(id)v { return self.tr; } @end
@interface UIPanGestureRecognizer : UIGestureRecognizer @end @implementation UIPanGestureRecognizer @end
#include "OneHand.h"
typedef struct { int x; } MSBDSmoothDrag; static void MSBDSmoothDragBegin(MSBDSmoothDrag *d, uintptr_t t, double at, double x, double y, int n) {} static void MSBDSmoothDragStep(MSBDSmoothDrag *d, BOOL one, double x, double y, double rx, double ry, BOOL end, double *dx, double *dy) {}
enum { MSBDSnapMove = 1, MSBDSnapLeft = 2, MSBDSnapRight = 4, MSBDSnapBottom = 8 }; static const CGPoint MSBD_TILE_NOWHERE = { INFINITY, INFINITY };
static CGRect DMNativeClamp(CGRect r, CGSize m) { return r; } static CGRect MSBDPixelSnapRect(CGRect r, CGFloat s) { return r; } static CGFloat MSBDScreenScaleForView(id v) { return 2; } static CGRect DMNativeDesktop(void) { return CGRectMake(0, 0, 1000, 700); }
static CGRect DMNativeResized(CGRect f, CGPoint d, int tag, CGSize m, CGRect desk, BOOL n) { if (tag) f.size.width += d.x; else { f.origin.x += d.x; f.size.width -= d.x; } f.size.height += d.y; return f; }
static NSMutableArray *gDid; static BOOL DMRStripWindowDrag(id w, id g, UIGestureRecognizerState s) { return NO; } static BOOL MSBDTileDrag(id w, id g, UIGestureRecognizerState s, CGPoint p, CGRect b) { if (s >= UIGestureRecognizerStateEnded) [gDid addObject:s == UIGestureRecognizerStateEnded ? @"tile asked" : @"drag over"]; return NO; } static void DMTitleRecordMovedView(id v) {}
@interface DMNativeWindow : UIView { @public CGRect _panStart; __weak UIGestureRecognizer *_hand; MSBDSmoothDrag _moveDrag, _resizeDrag; __weak UITouch *_moveDownTouch, *_resizeDownTouch; } @property CGSize minSize; @property CGRect restoreFrame; @property (copy) NSString *layoutName; @property BOOL dm_wasMinimized; - (void)dm_move:(UIPanGestureRecognizer *)g; - (void)dm_resize:(UIPanGestureRecognizer *)g; - (void)dm_keepOutOfSideDock:(unsigned)h; @end
static void DMNativeSetActive(id w) {}
@implementation DMNativeWindow - (void)dm_keepOutOfSideDock:(unsigned)h {}
#include "cut.inc"
@end
static int bad; static void ok(const char *w, BOOL y) { printf("%s  %s\n", y ? "PASS" : "FAIL", w); if (!y) bad = 1; }
#define TO(m, g, s, x) do { (g).state = UIGestureRecognizerState##s; (g).tr = CGPointMake(x, 0); [w m:g]; } while (0)
int main(void) { @autoreleasepool {
    gDid = [NSMutableArray array]; DMNativeWindow *w = [DMNativeWindow new]; w.superview = [UIView new]; UIPanGestureRecognizer *a = [UIPanGestureRecognizer new], *b = [UIPanGestureRecognizer new]; a.numberOfTouches = b.numberOfTouches = 1; b.view = [UIView new]; b.view.tag = 1; const CGRect f0 = CGRectMake(100, 100, 400, 300);
    w.frame = f0; TO(dm_move, a, Began, 0); TO(dm_move, a, Changed, 50); TO(dm_move, a, Ended, 60); ok("one finger moves it", w.frame.origin.x == 160 && w.frame.size.width == 400);
    w.frame = f0; TO(dm_resize, b, Began, 0); TO(dm_resize, b, Changed, 50); TO(dm_resize, b, Ended, 60); ok("one finger on a corner makes it wider", w.frame.origin.x == 100 && w.frame.size.width == 460);
    w.frame = f0; TO(dm_move, a, Began, 0); TO(dm_move, a, Changed, 200); TO(dm_resize, b, Began, 0); TO(dm_resize, b, Changed, 30); ok("a second finger on a corner while the first one moves it: nothing jumps", w.frame.origin.x == 300 && w.frame.size.width == 400);
    TO(dm_move, a, Changed, 210); ok("... the first one goes on from where it is", w.frame.origin.x == 310); TO(dm_resize, b, Ended, 30); TO(dm_move, a, Changed, 220); ok("... also after the second one is gone", w.frame.origin.x == 320); TO(dm_move, a, Ended, 220);
    TO(dm_resize, b, Began, 0); TO(dm_resize, b, Changed, 10); ok("... and the next pull of the corner is taken again", w.frame.size.width == 410); TO(dm_resize, b, Cancelled, 10);
    w.frame = f0; TO(dm_move, a, Began, 0); TO(dm_resize, b, Began, 0); TO(dm_move, a, Ended, 20); TO(dm_resize, b, Changed, 300); ok("the first one lets go, the second still down: it does not take the window over halfway", w.frame.origin.x == 120 && w.frame.size.width == 400); TO(dm_resize, b, Ended, 300);
    w.frame = f0; [gDid removeAllObjects]; TO(dm_move, a, Began, 0); TO(dm_move, a, Changed, 40); w.dm_wasMinimized = YES; CGRect at = w.frame; TO(dm_move, a, Changed, 400); TO(dm_move, a, Changed, 500); TO(dm_move, a, Ended, 500);
    ok("put away with Command-M under the finger: it is not moved any more", CGRectEqualToRect(w.frame, at)); ok("... and no tile is asked for it, its drag is over once", [gDid isEqual:@[@"drag over"]]);
    w.dm_wasMinimized = NO; TO(dm_move, a, Began, 0); TO(dm_move, a, Changed, 25); ok("... brought back it moves again", w.frame.origin.x == at.origin.x + 25);
    return bad; } }
EOM
fn() { awk -v h="$2" 'index($0, h) == 1 && !/;$/ {f=1} f {print} f && /^}/ {exit}' "$1"; }
go() { mkdir -p "$1"; for m in dm_putAwayUnder: dm_move: dm_resize:; do fn "$2" "- (BOOL)$m"; fn "$2" "- (void)$m"; done > "$1/cut.inc"; H=$R/common; [ -f "$H/OneHand.h" ] || { H=$W/none; mkdir -p "$H"; : > "$H/OneHand.h"; }
  clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-value -Wno-unused-variable -framework Foundation -framework CoreGraphics -framework QuartzCore -I"$1" -I"$H" -o "$1/t" "$W/t.m" || return 9; "$1/t"; }
go "$W/real" "$F" || bad=1; n=0
c() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; bad=1; fi; }
c "the note being typed in: its bar and its corners too" "[ \$(grep -c 'g.view.superview != ed || !MSBDOneHand(g, &gNoteHand)) return;' $R/statusbar/MSBDDesktopNotes.m) = 2 ]"
printf '#include <stdio.h>\n#include "MenuKeys.h"\nstatic int on; static int menu(void) { return on; }\nint main(void) { MSBDMenuKeyHeld h = {{0},{0}}; int bad = 0;\n on = 1; MSBDMenuKeyAct(&h, 0x0e, 1, 0, menu); on = 0; MSBDMenuKeyForget(&h); bad |= MSBDMenuKeyAct(&h, 0x0e, 1, 0, menu) != MSBDMenuKeyPass;\n MSBDMenuKeyAct(&h, 0x0e, 0, 0, menu); MSBDMenuKeyAct(&h, kMSBDKeyEsc, 1, 0, menu); MSBDMenuKeyForget(&h); on = 1; bad |= MSBDMenuKeyAct(&h, kMSBDKeyEsc, 1, 0, menu) != MSBDMenuKeyClose; return bad; }\n' > "$W/k.c"
c "a key held while the keyboard leaves the app: its next press is typed, and Esc closes the next menu" "clang -Wall -Wno-unused-function -I$R/common -o $W/k $W/k.c && $W/k && grep -qF 'static void MABCSKeyboardGone(void) { MSBDCSKeyForget(&gMABCSHeld); MSBDMenuKeyForget(&gMABMenuHeld); }' $R/appbridge/AppBridge.x"
mtf() { n=$((n + 1)); local d="$W/m$n" r; mkdir "$d"; perl -0pe "$2" "$F" > "$d/S"; cmp -s "$F" "$d/S" && { echo "FAIL  '$1' changed nothing"; bad=1; return; }
  go "$d" "$d/S" > "$d/out" 2>&1; r=$?; [ $r = 1 ] && echo "PASS  made to fail: $1 ($(grep -m1 '^FAIL' "$d/out" | cut -c7-90))" || { echo "FAIL  not noticed: $1 (rc $r)"; head -4 "$d/out"; bad=1; }; }
if [ -z "$TREE" ]; then
mtf "any finger pulls (up to 1.9.5.2)" 's/ \|\| !MSBDOneHand\(g, &_hand\)//g; s/if \(_hand != g\) return YES;//'
mtf "a window put away goes on moving (up to 1.9.5.2)" 's/if \(!self\.dm_wasMinimized && !self\.hidden\) return NO;/return NO;/'
fi
[ $bad = 0 ] && echo "PASS  test-onehand" || echo "FAIL  test-onehand"; exit $bad
