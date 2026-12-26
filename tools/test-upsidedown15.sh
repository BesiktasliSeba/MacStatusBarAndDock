#!/bin/bash
# test-upsidedown15.sh: iPadOS 15, an app in a window and the iPad held upright upside down (678). The real DMWantedSceneOrientation (statusbar/MSBDWindowState.x)
# on stand-ins, and the keyboard's line (statusbar/MSBDWindowCore.x). Then a made-to-fail copy. TREE=<another tree>: the rows on that one.
cd "$(dirname "$0")" || exit 1
R=${TREE:-..}; S=$R/statusbar/MSBDWindowState.x; W=$(mktemp -d) || exit 1; bad=0; trap 'rm -rf "${W:?}"' EXIT
cat > "$W/t.m" <<'EOM'
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <objc/message.h>
static CGSize gScreen; static long gBar, gSide, gLastConfidentLandscapeOrientation = 3;
@interface Info : NSObject + (Info *)processInfo; @property (readonly) NSOperatingSystemVersion operatingSystemVersion; @end static NSInteger gOS = 15; @implementation Info + (Info *)processInfo { return [Info new]; } - (NSOperatingSystemVersion)operatingSystemVersion { return (NSOperatingSystemVersion){gOS, 6, 1}; } @end
#define NSProcessInfo Info
@interface UIScreen : NSObject + (UIScreen *)mainScreen; @property (readonly) CGRect bounds; @end @implementation UIScreen + (UIScreen *)mainScreen { return [UIScreen new]; } - (CGRect)bounds { return (CGRect){CGPointZero, gScreen}; } @end
@interface UIApplication : NSObject + (UIApplication *)sharedApplication; - (long)statusBarOrientation; @end @implementation UIApplication + (UIApplication *)sharedApplication { return [UIApplication new]; } - (long)statusBarOrientation { return gBar; } @end
static BOOL DMTestFlag(const char *p) { return NO; } static long DMLandscapeSide(void) { return gSide; }
#include "cut.inc"
static int bad; static void ok(const char *w, long got, long want) { printf("%s  %s (%ld)\n", got == want ? "PASS" : "FAIL", w, got); if (got != want) bad = 1; }
int main(void) { @autoreleasepool {
    const CGSize up = { 834, 1194 }, wide = { 1194, 834 };
    gScreen = wide; gBar = gSide = 4; ok("upright to landscape: the window goes along", DMWantedSceneOrientation(1), 4); ok("upside down to landscape: it does too (678)", DMWantedSceneOrientation(2), 4); ok("... landscape to the other side: as before", DMWantedSceneOrientation(3), 4);
    gScreen = up; gBar = 2; gSide = 0; ok("held upside down: a window that stands so stays so", DMWantedSceneOrientation(2), 2); ok("... an upright one stays as well", DMWantedSceneOrientation(1), 1); ok("... one from landscape comes upright", DMWantedSceneOrientation(3), 1);
    gScreen = wide; ok("a value nobody knows is left alone", DMWantedSceneOrientation(0), 0); gOS = 16; ok("iPadOS 16 and later: 1, as before", DMWantedSceneOrientation(2), 1);
    return bad; } }
EOM
go() { mkdir -p "$1"; awk '/^static long DMWantedSceneOrientation\(/ {f=1} f {print} f && /^}/ {exit}' "$2" > "$1/cut.inc"; clang -fobjc-arc -Wall -Wno-unused-function -Wno-undeclared-selector -framework Foundation -framework CoreGraphics -I"$1" -o "$1/t" "$W/t.m" || return 9; "$1/t"; }
go "$W/real" "$S" || bad=1
if awk '/^static void DMFixKeyboardHostIOS15\(/ {f=1} f {print} f && /^}/ {exit}' "$R/statusbar/MSBDWindowCore.x" | grep -qF 'else if (!landscapeScreen && (so == 1 || so == 2)) {'; then echo "PASS  its keyboard stands upright there too, without the quarter turn of before"; else echo "FAIL  the keyboard of a window held upside down is passed over"; bad=1; fi
if [ -z "$TREE" ]; then
  mkdir "$W/m"; sed 's/if (current != 1 \&\& current != 2 \&\& !sceneLandscape)/if (current != 1 \&\& !sceneLandscape)/' "$S" > "$W/m/S"; cmp -s "$S" "$W/m/S" && { echo "FAIL  the copy did not change"; bad=1; }
  go "$W/m" "$W/m/S" | grep -q '^FAIL  upside down to landscape' && echo "PASS  made to fail: 2 is a value nobody knows (up to 1.9.5.2)" || { echo "FAIL  not noticed: 2 is a value nobody knows"; bad=1; }
fi
[ $bad = 0 ] && echo "PASS  test-upsidedown15" || echo "FAIL  test-upsidedown15"; exit $bad
