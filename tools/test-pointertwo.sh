#!/bin/bash
# FEATURE: external-display
# test-pointertwo.sh: the Mac pointer with an external display, each display with its own pointer view and controller (650): one that fades does not take the
# other's arrow with it, the one hidden for Hide in Virtual Mac is the one that comes back, a new colour reaches both. The real functions of
# statusbar/macpointer/MacPointer.x on stand-ins. Then made-to-fail copies. TREE=<another tree>: the rows on that one (it does not build before 1.9.5.3).
cd "$(dirname "$0")" || exit 1
M=${TREE:-..}/statusbar/macpointer/MacPointer.x; W=$(mktemp -d) || exit 1; trap 'rm -rf "${W:?}"' EXIT; bad=0
cat > "$W/t.m" <<'EOM'
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
typedef double CFTimeIntervalT;
@interface UIView : NSObject @property (nonatomic) BOOL hidden; @end
@implementation UIView @end
@interface UIViewController : NSObject @property (nonatomic, strong) UIView *_pointerRootView, *_pointerShapeView; @end
@implementation UIViewController @end
static __weak UIViewController *gMPController; static BOOL gMPStandDown, gMPAutoHidden, gMPHovering, gHide; static int gMPHideToken;
static uint64_t MPState(int t) { return gHide ? 1 : 0; }
static id MPIvar(id o, const char *n) { return [o valueForKey:@(n)]; }
#define MSBD_EXT15 0
#include "cut.inc"
static UIViewController *ctl(void) { UIViewController *c = [UIViewController new]; c._pointerRootView = [UIView new]; c._pointerShapeView = [UIView new]; return c; }
static int bad; static void ok(const char *w, BOOL y) { printf("%s  %s\n", y ? "PASS" : "FAIL", w); if (!y) bad = 1; }
int main(void) { @autoreleasepool {
    UIViewController *pad = ctl(), *tv = ctl();
    gHide = YES; gMPController = pad; MPApplyVisibility(); ok("Virtual Mac in front: the iPad's pointer is hidden", pad._pointerRootView.hidden && !tv._pointerRootView.hidden);
    gHide = NO; gMPController = nil; MPApplyVisibility(); ok("... the display that has the pointer is unplugged and Virtual Mac is left: the iPad's comes back (698)", !pad._pointerRootView.hidden); gHide = YES; gMPController = pad; MPApplyVisibility();
    gHide = NO; gMPController = tv; MPApplyVisibility(); ok("... over, the pointer moved to the display meanwhile: the iPad's comes back all the same", !pad._pointerRootView.hidden && !tv._pointerRootView.hidden);
    pad._pointerRootView.hidden = YES; MPApplyVisibility(); ok("one that iPadOS hid is left alone", pad._pointerRootView.hidden); pad._pointerRootView.hidden = NO;
    gHide = YES; gMPController = pad; MPApplyVisibility(); gMPController = tv; MPApplyVisibility(); ok("the pointer goes to the display with a Virtual Mac in front: hidden there too", pad._pointerRootView.hidden && tv._pointerRootView.hidden);
    gHide = NO; MPApplyVisibility(); ok("... and both come back", !pad._pointerRootView.hidden && !tv._pointerRootView.hidden);
    // each view's own fade
    gMPAutoHidden = NO; ok("one display, nothing noted yet: the state just read", !MPAutoHiddenOn(pad._pointerShapeView));
    MPAutoHiddenNote(pad._pointerShapeView); gMPAutoHidden = YES; MPAutoHiddenNote(tv._pointerShapeView);
    ok("the display's pointer has faded: the iPad's arrow stays", !MPAutoHiddenOn(pad._pointerShapeView) && MPAutoHiddenOn(tv._pointerShapeView));
    MPAutoHiddenNote(pad._pointerShapeView); gMPAutoHidden = NO; MPAutoHiddenNote(tv._pointerShapeView); ok("... the other way round", MPAutoHiddenOn(pad._pointerShapeView) && !MPAutoHiddenOn(tv._pointerShapeView));
    // the colour
    ok("a new colour is taken by both views at once", MPStyleDue(pad._pointerShapeView, 7, 10) && MPStyleDue(tv._pointerShapeView, 7, 10));
    ok("... and then once a second at most", !MPStyleDue(tv._pointerShapeView, 7, 10.5) && MPStyleDue(tv._pointerShapeView, 7, 11.6) && MPStyleDue(tv._pointerShapeView, 8, 11.7));
    return bad; } }
EOM
fn() { awk -v s="$2" 'index($0, s) == 1 {f=1} f {print} f && (/^}/ || (index($0, s) == 1 && /}[ \t]*(\/\/.*)?$/)) {exit}' "$1"; }
go() { { grep -E '^static (NSHashTable \*gMPHidRoots|const void \*kMPAutoHiddenKey)' "$2"; for f in 'static BOOL MPAutoHiddenOn(' 'static void MPAutoHiddenNote(' 'static BOOL MPStyleDue(' 'static void MPApplyVisibility(void) {'; do fn "$2" "$f"; done; } > "$1/cut.inc"
  clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable -framework Foundation -I"$1" -o "$1/t" "$W/t.m" || return 9; "$1/t"; }
mkdir "$W/real"; go "$W/real" "$M" || bad=1; n=0
mtf() { n=$((n + 1)); local d="$W/m$n"; mkdir "$d"; perl -0pe "$2" "$M" > "$d/M"; cmp -s "$M" "$d/M" && { echo "FAIL  '$1' changed nothing"; bad=1; return; }
  go "$d" "$d/M" > "$d/out" 2>&1; local r=$?; [ $r = 1 ] && echo "PASS  made to fail: $1 ($(grep -m1 '^FAIL' "$d/out" | cut -c7-90))" || { echo "FAIL  not noticed: $1 (rc $r)"; head -4 "$d/out"; bad=1; }; }
if [ -z "$TREE" ]; then
mtf "only the last one hidden comes back" 's/for \(UIView \*v in gMPHidRoots\.allObjects\) v\.hidden = NO; \[gMPHidRoots/[gMPHidRoots.allObjects.lastObject setHidden:NO]; [gMPHidRoots/'
mtf "one fade for both displays" 's/return n \? n\.boolValue : gMPAutoHidden;/return gMPAutoHidden;/'
mtf "the first view takes the new colour" 's/config == lastConfig && view == lastView && /config == lastConfig && /'
S=$(fn "$M" '- (BOOL)setPointerState:(id)state options:(unsigned long long)options updateHandlerCollection:(id)collection error:(id *)error {')
if awk '/gMPAutoHidden = \[\[state/{a=NR} /MPAutoHiddenNote\(mine\);/{b=NR} /BOOL r = %orig;/{c=NR} /gMPShapeViews\.count > 1 .*MPHiddenBySystem\(mine\)\) \{ gMPHovering = wasHovering; gMPAutoHidden = wasAutoHidden; \}/{d=NR} END{exit !(a && b && c && d && a < b && b < c && c < d)}' <<< "$S" \
  && [ "$(grep -c 'MPAutoHiddenOn(view)' "$M")" = 1 ] && grep -qF 'if (MPStyleDue(view, MPState(gMPConfigToken), CACurrentMediaTime())) {' "$M"; then echo "PASS  each state is noted for its own view before iPadOS draws it, and the shared one stays the display's that has the pointer"
else echo "FAIL  where the states are noted"; bad=1; fi
fi
[ $bad = 0 ] && echo "PASS  test-pointertwo" || echo "FAIL  test-pointertwo"; exit $bad
