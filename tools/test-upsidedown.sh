#!/bin/bash
# test-upsidedown.sh: which way the iPad's screen is turned (DMRealInterfaceOrientation, statusbar/MSBDMenuWindow.x), upside down too: with a window of Aerial,
# Zetsu or MilkyWay4 in front statusBarOrientation reads 1, its scene's, whichever way the iPad is held (iPadOS 16 to 18), and 2 was never seen (678): the
# pointer's arrow, the edge that shows the hidden bar and an open menu stood on their heads. Then made-to-fail copies. TREE=<another tree>: the rows there.
cd "$(dirname "$0")" || exit 1
M=${TREE:-..}/statusbar/MSBDMenuWindow.x; W=$(mktemp -d) || exit 1; trap 'rm -rf "${W:?}"' EXIT; bad=0
cat > "$W/t.m" <<'EOM'
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <objc/message.h>
#define MSBD_MENU_BAR_SHARED static
typedef long UIDeviceOrientation; enum { UIDeviceOrientationLandscapeLeft = 3, UIDeviceOrientationLandscapeRight = 4 };
static BOOL DMTestFlag(const char *f) { return NO; } static void DMLog(NSString *s) {} static NSString *NSStringFromCGSize(CGSize s) { return @""; }
static long gBar, gActive, gDevice; static BOOL gWide;
@interface UIApplication : NSObject + (instancetype)sharedApplication; - (long)statusBarOrientation; - (long)activeInterfaceOrientation; @end
@implementation UIApplication + (instancetype)sharedApplication { static id a; if (!a) a = [self new]; return a; } - (long)statusBarOrientation { return gBar; } - (long)activeInterfaceOrientation { return gActive; } @end
@interface UIDevice : NSObject + (instancetype)currentDevice; - (long)orientation; @end
@implementation UIDevice + (instancetype)currentDevice { static id a; if (!a) a = [self new]; return a; } - (long)orientation { return gDevice; } @end
@interface UIScreen : NSObject + (instancetype)mainScreen; - (CGRect)bounds; @end
@implementation UIScreen + (instancetype)mainScreen { static id a; if (!a) a = [self new]; return a; } - (CGRect)bounds { return gWide ? CGRectMake(0, 0, 1366, 1024) : CGRectMake(0, 0, 1024, 1366); } @end
static long gLastConfidentLandscapeOrientation = 3;
#include "cut.inc"
static int bad; static void row(const char *w, BOOL wide, long bar, long active, long device, long want) { gWide = wide; gBar = bar; gActive = active; gDevice = device; long o = DMRealInterfaceOrientation(); printf("%s  %s (%ld)\n", o == want ? "PASS" : "FAIL", w, o); if (o != want) bad = 1; }
int main(void) { @autoreleasepool {
    row("upright, a window in front", NO, 1, 1, 1, 1); row("upside down, a window in front", NO, 1, 2, 2, 2); row("upside down, no window: as before", NO, 2, 2, 2, 2);
    row("upside down from landscape, the bar's word still landscape's", NO, 3, 2, 2, 2); row("held upside down, an app that only stands upright", NO, 1, 1, 2, 1);
    row("no word of the screen's: the bar's, as before", NO, 2, 0, 0, 2); row("... nor a fitting one of the bar's: upright, as before", NO, 4, 0, 0, 1); row("the screen's word lags behind, still landscape's: the bar's", NO, 2, 3, 2, 2);
    row("landscape, a window in front: as before", YES, 1, 4, 5, 4); row("landscape, the bar's own word: as before", YES, 3, 3, 0, 3);
    return bad; } }
EOM
go() { { for f in 'static long DMActiveInterfaceOrientation(void) {' 'static long DMLandscapeSide(void) {' 'MSBD_MENU_BAR_SHARED long DMRealInterfaceOrientation(void) {'; do awk -v s="$f" 'index($0, s) == 1 {f=1} f {print} f && /^}/ {exit}' "$2"; done; } > "$1/cut.inc"
  clang -fobjc-arc -Wall -Wno-unused-function -framework Foundation -framework CoreGraphics -I"$1" -o "$1/t" "$W/t.m" || return 9; "$1/t"; }
mkdir "$W/real" "$W/m"; go "$W/real" "$M" || bad=1
if [ -z "$TREE" ]; then
  sed 's/^        if (a == 1 || a == 2) o = a; else if (o != 1 \&\& o != 2) o = 1;$/        (void)a; if (o != 1 \&\& o != 2) o = 1;/' "$M" > "$W/m/M"; cmp -s "$M" "$W/m/M" && { echo "FAIL  the copy did not change"; bad=1; }
  go "$W/m" "$W/m/M" | grep -q '^FAIL  upside down, a window in front' && echo "PASS  made to fail: the bar's word alone (up to 1.9.5.2)" || { echo "FAIL  not noticed: the bar's word alone"; bad=1; }
fi
[ $bad = 0 ] && echo "PASS  test-upsidedown" || echo "FAIL  test-upsidedown"; exit $bad
