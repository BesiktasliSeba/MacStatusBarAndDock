#!/bin/bash
# test-morespacekey.sh: "Keep this resolution?" for a display that iPadOS gave a new id (1.9.5.3): every caller names the display by the key it is remembered under,
# the look whether it is still there read its own id: "gone" after 5 s, and the new resolution was taken back. The real DMMoreSpaceThere
# (statusbar/MSBDDisplayRegistry.m) with stand-ins of the screens and both keys. Then a made-to-fail copy.
cd "$(dirname "$0")" || exit 1
S=${TREE:-..}/statusbar/MSBDDisplayRegistry.m; W=$(mktemp -d) || exit 1; bad=0; trap 'rm -rf "${W:?}"' EXIT
cat > "$W/t.m" <<'EOM'
#import <Foundation/Foundation.h>
@interface UIScreen : NSObject @property (copy) NSString *own, *remembered; + (UIScreen *)mainScreen; @end
@implementation UIScreen + (UIScreen *)mainScreen { static UIScreen *m; if (!m) { m = [UIScreen new]; m.own = m.remembered = @"ipad"; } return m; } @end
static NSArray<UIScreen *> *gScreens; static NSArray<UIScreen *> *DMDispScreens(void) { return gScreens; }
static NSString *DMDispKeyOfScreen(UIScreen *s) { return s.remembered; } static NSString *MSBDDispKeyOfScreen(UIScreen *s) { return s.own; }
#include "cut.inc"
static int bad; static void ok(const char *w, BOOL y) { printf("%s  %s\n", y ? "PASS" : "FAIL", w); if (!y) bad = 1; }
int main(void) { @autoreleasepool {
    UIScreen *tv = [UIScreen new]; tv.own = tv.remembered = @"tv-1"; gScreens = @[UIScreen.mainScreen, tv]; ok("a display with its own id: there", DMMoreSpaceThere(@"tv-1"));
    tv.own = @"tv-9"; ok("known again under another id: still there, by the key it is remembered under", DMMoreSpaceThere(@"tv-1"));
    ok("another display, and the iPad's own screen: not", !DMMoreSpaceThere(@"tv-2") && !DMMoreSpaceThere(@"ipad")); gScreens = @[UIScreen.mainScreen]; ok("unplugged: not", !DMMoreSpaceThere(@"tv-1"));
    return bad; } }
EOM
go() { mkdir "$1"; awk 'index($0, "static BOOL DMMoreSpaceThere(NSString *display) {") == 1 {f=1} f {print} f && /^}/ {exit}' "$2" > "$1/cut.inc"
  clang -fobjc-arc -Wall -Wno-unused-function -framework Foundation -I"$1" -o "$1/t" "$W/t.m" || return 9; "$1/t"; }
go "$W/real" "$S" || bad=1
if [ -z "$TREE" ]; then
  sed 's/\[DMDispKeyOfScreen(s) isEqualToString:display\]/[MSBDDispKeyOfScreen(s) isEqualToString:display]/' "$S" > "$W/S"; cmp -s "$S" "$W/S" && { echo "FAIL  the copy did not change"; bad=1; }
  if go "$W/m" "$W/S" 2>&1 | grep -q '^FAIL  known again'; then echo "PASS  made to fail: asked by its own id (up to 1.9.5.2)"; else echo "FAIL  not noticed: asked by its own id"; bad=1; fi
fi
[ $bad = 0 ] && echo "PASS  test-morespacekey" || echo "FAIL  test-morespacekey"; exit $bad
