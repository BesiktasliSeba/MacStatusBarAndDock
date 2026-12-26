#!/bin/bash
# test-ext15settings.sh: the iPadOS 15 TV desktop, a setting of ours changes (any): an app the user made full screen by its green light stays so; only an app
# that can be nothing but full screen follows its own option (the real lines of XAutoDesktop and XWantsFullScreen, statusbar/Ext15Desktop.m). Then a
# made-to-fail copy. TREE=<another tree>: the rows on that one.
cd "$(dirname "$0")" || exit 1
E=${TREE:-..}/statusbar/Ext15Desktop.m; W=$(mktemp -d) || exit 1; trap 'rm -rf "${W:?}"' EXIT; bad=0
cat > "$W/t.m" <<'EOM'
#import <Foundation/Foundation.h>
#import <objc/message.h>
#define XL(...) (void)[NSString stringWithFormat:__VA_ARGS__]
@interface Box : NSObject - (void)removeFromSuperview; @end
@implementation Box - (void)removeFromSuperview {} @end
@interface MSBExt15TVApp : NSObject @property (nonatomic) BOOL fullScreen, external; @property (nonatomic, strong) id presenter; @property (nonatomic, strong) Box *box; @end
@implementation MSBExt15TVApp @end
static NSMutableDictionary<NSString *, MSBExt15TVApp *> *gTVApps; static BOOL gOption = YES, gTVPlacingAgain; static NSMutableArray *gPlaced;
static BOOL XPrefBool(CFStringRef k, BOOL d) { return gOption; }
static BOOL MSBExt15NeedsFullScreen(NSString *b) { return [b hasPrefix:@"game"]; }
static double XTVScale(void) { return 1; } static void XTVBetweenHome(NSString *w) {} static void XTVAddExternal(NSString *b) { [gPlaced addObject:b]; }
static void XTVBack(NSString *b) { [gTVApps removeObjectForKey:b]; } static BOOL XWantsFullScreen(NSString *b);
static void put(NSString *b, BOOL full) { MSBExt15TVApp *a = [MSBExt15TVApp new]; a.fullScreen = full; gTVApps[b] = a; }
static void XTVAdd(NSString *b, double s) { [gPlaced addObject:b]; put(b, XWantsFullScreen(b)); }
#include "cut.inc"
static int bad; static void ok(const char *w, BOOL y) { printf("%s  %s\n", y ? "PASS" : "FAIL", w); if (!y) bad = 1; }
int main(void) { @autoreleasepool {
    gTVApps = [NSMutableDictionary dictionary]; gPlaced = [NSMutableArray array]; put(@"notes", YES); put(@"maps", NO); put(@"game", YES); put(@"game2", YES);
    changed(); ok("any setting changes: an app made full screen by hand stays full screen, nothing is placed again", !gPlaced.count && gTVApps[@"notes"].fullScreen && gTVApps[@"game"].fullScreen);
    gOption = NO; changed(); ok("Full-Screen Apps switched off: the apps that can only be full screen are placed anew, no other", [[NSSet setWithArray:gPlaced] isEqual:([NSSet setWithObjects:@"game", @"game2", nil])] && gTVApps[@"notes"].fullScreen && !gTVApps[@"game"].fullScreen);
    [gPlaced removeAllObjects]; gOption = YES; changed(); ok("... and on again: full screen again", gPlaced.count == 2 && gTVApps[@"game"].fullScreen && gTVApps[@"notes"].fullScreen && !gTVApps[@"maps"].fullScreen);
    return bad; } }
EOM
go() { { grep '^static BOOL XWantsFullScreen(NSString \*' "$2"; echo 'static void changed(void) {'; awk '/XTVBarTint\(\); XTVBarReadAutoHide\(\);$/ {p=1; next} p && /XTVBetweenHome\(@"it could not be placed again/ {exit} p {print}' "$2"; echo '}'; } > "$1/cut.inc"
  clang -fobjc-arc -Wall -Wno-unused-function -framework Foundation -I"$1" -o "$1/t" "$W/t.m" || return 9; "$1/t"; }
mkdir "$W/real"; go "$W/real" "$E" || bad=1
if [ -z "$TREE" ]; then
  mkdir "$W/m"; sed 's/if (!MSBExt15NeedsFullScreen(b) || a\.fullScreen == /if (a.fullScreen == /' "$E" > "$W/m/E"; cmp -s "$E" "$W/m/E" && { echo "FAIL  the copy did not change"; bad=1; }
  go "$W/m" "$W/m/E" | grep -q '^FAIL  any setting' && echo "PASS  made to fail: every full-screen app follows the option (up to 1.9.5.2)" || { echo "FAIL  not noticed: every full-screen app follows the option"; bad=1; }
fi
[ $bad = 0 ] && echo "PASS  test-ext15settings" || echo "FAIL  test-ext15settings"; exit $bad
