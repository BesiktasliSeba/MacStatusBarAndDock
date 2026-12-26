#!/bin/bash
# Mac test of the Dock's hover magnification held through UIKit's cancel while the pointer rests over the platter (1.8.4.1, spec item 4;
# common/DockHover.h, test-dockhoverhold.c), then the sites (dock/Dock.x, dock/EditProxy.m): a cancel with the magnification on is held; backboardd's
# place of the pointer read off the main thread in its shape only, in the platter's own space; UIKit's hover beginning again takes over; the Launchpad
# stand-in of Edit Home Screen gets the magnification back after a Dock layout under a resting pointer.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
clang -O2 -Wall -Wno-unused-function -framework CoreGraphics -o "$W/thh" test-dockhoverhold.c
"$W/thh"
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
D=../dock/Dock.x; E=../dock/EditProxy.m
fn() { awk -v head="$1" 'index($0, head) == 1 {f=1} f {print} f && /^}/ {exit}' $2 > "$W/fn"; }
fnin() { awk -v head="$1" 'index($0, head) && !f {f=1} f {print} f && /^}/ {exit}' $2 > "$W/fn"; }   # (a method in a %hook: indented head)
has() { grep -qF -- "$1" "$W/fn"; }
before() { awk -v a="$1" -v b="$2" 'index($0, a) && !x {x=NR} index($0, b) && !y {y=NR} END{exit !(x && y && x < y)}' "$W/fn"; }
check "the platter's hover: UIKit's end is held first (before the ease-out); UIKit's Began or Changed ends a hold" \
  "grep -qF '#include \"../common/DockHover.h\"' $D && fnin '- (void)dm_hover:(UIHoverGestureRecognizer *)gesture {' $D \
   && before 'if (DMDockHoverHold(self, gesture)) break;' 'gHovering = NO;' && before 'gHoverHeld = NO;   // (UIKit has the pointer again' 'gHovering = YES;'"
check "  ... held only for a cancel with the magnification on (1.8.7: the hovered Dock's display's, test-displayreaders), on the iPad's own screen; then the pointer looked for" \
  "fn 'static BOOL DMDockHoverHold(UIView *platter, UIGestureRecognizer *g) {' $D && has 'if (!MSBDHoverHoldsAfter((long)g.state, gHovering && gHoverMagOn, gDMDockTouchAt < 0 ? -1.0 : CACurrentMediaTime() - gDMDockTouchAt) || !platter.window) return NO;' \
   && has 'if (platter.window.screen && platter.window.screen != [UIScreen mainScreen]) return NO;' && before 'gHoverHeld = YES;' 'DMDockHoverLook(gHoverHoldGen);' \
   && has 'gHoverHeld = YES; gHoverHoldLooks = 0; gHoverHoldPlatter = platter; gHoverHoldGen++;'"
check "  ... one chain of looks at a time: each hold its own, a look of an earlier hold's stops at once and after its read (review 1.8.4.1 L3: a cancel, a move, a cancel again ran two chains, two reads a second)" \
  "grep -qF 'static void DMDockHoverLook(unsigned gen);' $D && fn 'static void DMDockHoverLook(unsigned gen) {' $D && has 'if (!gHoverHeld || gen != gHoverHoldGen) return;' \
   && has 'if (!gHoverHeld || gen != gHoverHoldGen || pl != platter || !pl.window) return;' && has 'dispatch_get_main_queue(), ^{ DMDockHoverLook(gen); });' \
   && [ \$(grep -c 'DMDockHoverLook(' $D) = 4 ]"
check "  ... each look: backboardd's place off the main thread, in its shape only, in the iPad's own region for a Dock on the iPad (1.8.7, test-pointerregion), turned to the screen and into the platter; kept, UIKit's, or the ease-out (MSBDHoverHoldStep); less often while the pointer rests; ended with the screen off or the Dock gone" \
  "fn 'static void DMDockHoverLook(unsigned gen) {' $D && has 'dispatch_async(q, ^{' && has 'BOOL known = m && !strcmp(method_getTypeEncoding(m) ?: \"\", \"{CGPoint=dd}16@0:8\");' \
   && has 'p = [pl convertPoint:MSBDDockPointerOnScreen(m, o, native) fromCoordinateSpace:(pl.window.screen ?: [UIScreen mainScreen]).coordinateSpace];' \
   && has 'if (known && onIPad && DMDockPointerOnIPad(n, &m) <= 0) m = CGPointMake(NAN, NAN);' \
   && has 'switch (MSBDHoverHoldStep(DMDockHoverTracking(pl), known, attached, MSBDHoverInside(p, pl.bounds))) {' && has 'double next = MSBDHoverHoldInterval(gHoverHoldLooks++);' \
   && has 'if (DMDockScreenBlank()) { DMDockHoverHoldEnd(platter, @\"the screen is off\"); return; }' && has 'if (!platter.window) { DMDockHoverHoldEnd(platter, @\"the Dock is gone\"); return; }' \
   && has 'gFocusX = p.x;' && has 'if (!gLink) [(SBFloatingDockPlatterView *)pl dm_startLink];'"
check "  ... a hold that ends eases the magnification out as UIKit's end does" \
  "fn 'static void DMDockHoverHoldEnd(UIView *platter, NSString *why) {' $D && has 'gHovering = NO;' && has '[(SBFloatingDockPlatterView *)platter dm_startLink];'"
check "every cancel is held unless a touch came just before it; either order: the touch first, the cancel finds its time; the cancel first, the touch ends the hold (review 1.8.4.1 L4; the iPad 2's cancel of a resting pointer is held)" \
  "fn 'static void DMDockHoverTouchBegan(BOOL click) {' $D && before 'gDMDockTouchAt = CACurrentMediaTime();' 'if (gHoverHeld) { gHoverEasedByTouch = click; DMDockHoverHoldEnd(gHoverHoldPlatter, @\"a touch or a click\"); return; }' && before 'if (gHoverHeld) {' 'gHovering = NO;' && has '[(SBFloatingDockPlatterView *)gLinkPlatter dm_startLink];' \
   && grep -qF 'if (t.phase == UITouchPhaseBegan) { DMDownloadsTouchBegan(t.view); break; }' $D && grep -qF 'if (t.phase == UITouchPhaseBegan && t.type != UITouchTypeIndirect) { DMDockHoverMarkEnds(event.buttonMask != 0, t); DMDockHoverTouchBegan(event.buttonMask != 0); break; }' $D && ! grep -q 'gDMDockLayoutChangedAt' $D"
check "Edit Home Screen: the Launchpad stand-in fitted at rest size by a Dock layout gets the magnification back at once under a resting pointer" \
  "fn 'static void EPFollow(UIView *proxy, UIView *library) {' $E && before 'EPFit(proxy, want, t);' 'DMDockHoverReapply();' \
   && fn 'void DMDockHoverReapply(void) {' $D && has 'if (gHovering && !gLink && pl.window) [(SBFloatingDockPlatterView *)pl dm_startLink];'"
# (654) the real functions, run: a touch while the hover is held after UIKit's cancel -- Downloads asks DMDockPointerHovering when it closes over a full-screen app
W2=$(mktemp -d); trap 'rm -rf "${W2:?}"' EXIT
cat > "$W2/t.m" <<'EOM'
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#define CACurrentMediaTime() 5.0
#define DMLog(...) (void)(__VA_ARGS__)
@interface UIWindow : NSObject @property (strong) id screen; @end @implementation UIWindow @end
@interface UITouch : NSObject @property (strong) UIWindow *window; @property CGPoint at; - (CGPoint)locationInView:(id)v; @end @implementation UITouch - (CGPoint)locationInView:(id)v { return self.at; } @end
@interface SBFloatingDockPlatterView : NSObject @property (strong) UIWindow *window; @property CGRect bounds; - (void)dm_startLink; @end
@implementation SBFloatingDockPlatterView - (void)dm_startLink {} @end
typedef SBFloatingDockPlatterView UIView;
static BOOL gHovering, gHoverMagOn = YES; static double gDMDockTouchAt; static UIView *gLinkPlatter; static BOOL gHoverHeld; static UIView *gHoverHoldPlatter;
#include "cut.inc"
int main(void) { @autoreleasepool {
    int bad = 0; UIView *p = gLinkPlatter = gHoverHoldPlatter = [UIView new];
    #define ROW(w, held, click, want) do { gHovering = YES; gHoverHeld = held; gHoverEasedByTouch = NO; DMDockHoverTouchBegan(click); BOOL y = DMDockPointerHovering() == want; if (!y) bad = 1; printf("%s  %s\n", y ? "PASS" : "FAIL", w); } while (0)
    ROW("held, then a finger on the screen: the pointer is no longer on the Dock (Downloads closes, the Dock goes)", YES, NO, NO);
    ROW("held, then a click: it is still there, the Dock stays under it", YES, YES, YES);
    ROW("not held, a click: still there, as before", NO, YES, YES);
    ROW("not held, a finger: UIKit's own end of the hover is still to come, as before", NO, NO, YES);
    p.window = [UIWindow new]; p.window.screen = @"iPad"; p.bounds = CGRectMake(0, 0, 600, 80); UITouch *t = [UITouch new]; t.window = [UIWindow new]; t.window.screen = @"iPad";
    #define AFTER(w, click, x, want) do { gHovering = YES; gHoverHeld = YES; DMDockHoverTouchBegan(YES); t.at = CGPointMake(x, 40); DMDockHoverMarkEnds(click, t); DMDockHoverTouchBegan(click); BOOL y = DMDockPointerHovering() == want; if (!y) bad = 1; printf("%s  %s\n", y ? "PASS" : "FAIL", w); } while (0)
    AFTER("a click on Downloads, held, then one more on the Dock: still there", YES, 100, YES); AFTER("... then a click beside the Dock closes Downloads: the pointer is not on the Dock, which goes (698)", YES, 900, NO); AFTER("... or a finger does (698)", NO, 900, NO);
    t.window.screen = @"display"; AFTER("... or a click on another display", YES, 100, NO);
    (void)p; return bad; } }
EOM
{ grep '^static BOOL gHoverEasedByTouch' $D; grep '^BOOL DMDockPointerHovering(void)' $D; awk '/^static void DMDockHoverHoldEnd\(/ {f=1} f {print} f && /^}/ {exit}' $D; awk '/^static void DMDockHoverTouchBegan\(/ {f=1} f {print} f && /^}/ {exit}' $D; awk '/^static void DMDockHoverMarkEnds\(/ {f=1} f {print} f && /^}/ {exit}' $D; } > "$W2/cut.inc"
clang -fobjc-arc -Wno-everything -framework Foundation -framework CoreGraphics -I"$W2" -o "$W2/t" "$W2/t.m" && "$W2/t" || fails=1
sed 's/gHoverEasedByTouch = click; DMDockHoverHoldEnd/gHoverEasedByTouch = YES; DMDockHoverHoldEnd/' "$W2/cut.inc" > "$W2/c2"; cmp -s "$W2/c2" "$W2/cut.inc" && { echo "FAIL  the made-to-fail copy did not change"; fails=1; }; mv "$W2/c2" "$W2/cut.inc"
clang -fobjc-arc -Wno-everything -framework Foundation -framework CoreGraphics -I"$W2" -o "$W2/t" "$W2/t.m" && "$W2/t" | grep -q '^FAIL  held, then a finger' && echo "PASS  made to fail: every touch leaves the mark (up to 1.9.5.2)" || { echo "FAIL  every touch leaves the mark: not noticed"; fails=1; }
exit $fails
