#!/bin/bash
# FEATURE: external-display
# test-mswunplug.sh: a display goes while the Mac Switcher runs on it (691): a second swipe that waited there does not move the iPad's desktops, and a window just
# dropped on another desktop of it is in the saved file. The real DMMSWEndOtherDisplay (statusbar/MSBDMacSwitcher.m) on stand-ins. Then made-to-fail copies.
cd "$(dirname "$0")" || exit 1
M=${TREE:-..}/statusbar/MSBDMacSwitcher.m; W=$(mktemp -d) || exit 1; trap 'rm -rf "${W:?}"' EXIT; bad=0
cat > "$W/t.m" <<'EOM'
#import <Foundation/Foundation.h>
@interface UIWindow : NSObject @property (nonatomic) BOOL hidden; @end
@implementation UIWindow @end
@interface DMMSWModel : NSObject @property (nonatomic, copy) NSString *key; @end
@implementation DMMSWModel @end
static DMMSWModel *gMSWModel, *gMSWMain; static UIWindow *gMSWWindow, *gMSWMainWindow; static BOOL gMSWOpen, gMSWSwitching; static int gMSWTrack, gMSWPendingSide; static NSString *gSaved; static NSMutableDictionary *gDesk;
static BOOL DMMSWIsMain(void) { return gMSWModel == gMSWMain; } static DMMSWModel *DMMSWM(void) { return gMSWModel; } static void DMLog(NSString *s) {} static void DMMSWSlDrop(void) {} static void DMMSWSMAbort(void) {}
static void DMMSWTeardown(void) { gMSWOpen = NO; gDesk[@"w"] = @1002; }   // (a drop on its way ends here)
static void DMMSWSave(void) { gSaved = [NSString stringWithFormat:@"%@ on %@", gDesk[@"w"], gMSWModel.key]; }
#include "cut.inc"
static int bad; static void ok(const char *w, BOOL y) { printf("%s  %s\n", y ? "PASS" : "FAIL", w); if (!y) bad = 1; }
int main(void) { @autoreleasepool {
    gMSWMain = [DMMSWModel new]; gMSWMain.key = @"ipad"; DMMSWModel *tv = [DMMSWModel new]; tv.key = @"tv"; gMSWMainWindow = [UIWindow new]; gDesk = [@{@"w": @1001} mutableCopy];
    gMSWModel = tv; gMSWWindow = [UIWindow new]; gMSWOpen = gMSWSwitching = YES; gMSWPendingSide = 1; DMMSWEndOtherDisplay(@"unplugged");
    ok("the iPad's desktops are in use again", gMSWModel == gMSWMain && !gMSWSwitching && gMSWWindow == gMSWMainWindow); ok("a swipe that waited on the display is gone with it", gMSWPendingSide == 0); ok("the window dropped there is saved on its new desktop", [gSaved isEqual:@"1002 on tv"]);
    gMSWPendingSide = 1; gSaved = nil; DMMSWEndOtherDisplay(@"again"); ok("nothing runs on a display: the iPad's own is left alone", gMSWPendingSide == 1 && !gSaved);
    return bad; } }
EOM
go() { awk '/^static void DMMSWEndOtherDisplay\(NSString \*why\) \{/ {f=1} f {print} f && /^}/ {exit}' "$2" > "$1/cut.inc"; clang -fobjc-arc -Wall -Wno-unused-function -framework Foundation -I"$1" -o "$1/t" "$W/t.m" || return 9; "$1/t"; }
mkdir "$W/real"; go "$W/real" "$M" || bad=1; n=0
mtf() { n=$((n + 1)); local d="$W/m$n"; mkdir "$d"; perl -0pe "$2" "$M" > "$d/M"; cmp -s "$M" "$d/M" && { echo "FAIL  '$1' changed nothing"; bad=1; return; }
  go "$d" "$d/M" > "$d/out" 2>&1; [ $? = 1 ] && echo "PASS  made to fail: $1" || { echo "FAIL  not noticed: $1"; head -3 "$d/out"; bad=1; }; }
if [ -z "$TREE" ]; then
mtf "the waiting swipe goes to the iPad (up to 1.9.5.2)" 's/    gMSWPendingSide = 0;   \/\/ \(a second swipe made there[^\n]*\n//'
mtf "the dropped window is not saved (up to 1.9.5.2)" 's/    DMMSWSave\(\);   \/\/ \(a window just dropped[^\n]*\n//'
fi
[ $bad = 0 ] && echo "PASS  test-mswunplug" || echo "FAIL  test-mswunplug"; exit $bad
