#!/bin/bash
# FEATURE: external-display
# test-dlunplug.sh: the display is unplugged while its Downloads stack is open, closing, or gives an item to the finger (691): the hold on the Dock ends (the
# iPad's Dock did not hide in any app any more), the iPad's own Dock is left alone, the item is put back. The real raiseHostWindow:, restoreHostWindowIfIdle,
# hostIsGone and the lines of the 0.1 s look (dock/Downloads.m) on stand-ins. Then made-to-fail copies. TREE=<another tree>: the rows on that one.
cd "$(dirname "$0")" || exit 1
D=${TREE:-..}/dock/Downloads.m; W=$(mktemp -d) || exit 1; trap 'rm -rf "${W:?}"' EXIT; bad=0
cat > "$W/t.m" <<'EOM'
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#define DMLog(...) (void)(__VA_ARGS__)
static NSMutableArray *gDid; static void end_(CGPoint p, BOOL drop, BOOL o) { [gDid addObject:drop ? @"dropped" : @"put back"]; }
#define dlsym(h, n) (strcmp((n), "MSBDFinderDragEndAt") == 0 ? (void *)end_ : NULL)
#define RTLD_DEFAULT NULL
static const CGFloat kPanelWindowLevel = 5000;
@interface UIScreen : NSObject + (UIScreen *)mainScreen; + (NSArray *)screens; @end
static NSArray *gScreens; static UIScreen *gMain;
@implementation UIScreen + (UIScreen *)mainScreen { return gMain; } + (NSArray *)screens { return gScreens; } @end
@interface UIWindow : NSObject @property (nonatomic, strong) UIScreen *screen; @property (nonatomic) CGFloat windowLevel; @end
@implementation UIWindow @end
BOOL gKeepDockVisible, gDockHoverDismissBlocked; BOOL DMDockPointerHovering(void) { return NO; }
static __weak UIWindow *gDMDockHostWindow; static BOOL gUp; static BOOL DMFloatingDockIsPresented(void) { return gUp; }
static void DMFloatingDockPresent(void) { gUp = YES; [gDid addObject:@"Dock out"]; } static void DMFloatingDockDismiss(void) { gUp = NO; [gDid addObject:gDMDockHostWindow.screen == gMain ? @"iPad's Dock away" : gDMDockHostWindow ? @"display's Dock away" : @"some Dock away"]; }
@interface DMDownloadsPanel : NSObject
@property (nonatomic, weak) UIWindow *hostWindow; @property (nonatomic) CGFloat savedLevel; @property (nonatomic) BOOL presentedDockOurselves, hostRaised, hostExternal, dragLifted, dismissAfterDrag; @property (nonatomic, strong) id panel, dragRow;
@end
@implementation DMDownloadsPanel
#include "cut.inc"
- (void)dismissAnimated:(BOOL)a { if (self.dragLifted) { self.dismissAfterDrag = YES; return; } self.panel = nil; if (a) return; [self restoreHostWindowIfIdle]; }   // (animated: 0.14 s later, by the row)
- (void)look { DMDownloadsPanel *me = self; NSTimer *timer = nil;
#include "look.inc"
}
@end
static NSString *all(void) { NSString *s = [gDid componentsJoinedByString:@", "]; [gDid removeAllObjects]; return s; }
static int bad; static void ok(const char *w, BOOL y) { printf("%s  %s\n", y ? "PASS" : "FAIL", w); if (!y) bad = 1; }
static BOOL loose(DMDownloadsPanel *p) { return !gKeepDockVisible && !gDockHoverDismissBlocked && !p.presentedDockOurselves && !gDMDockHostWindow; }
int main(void) { @autoreleasepool {
    gDid = [NSMutableArray array]; gMain = [UIScreen new]; UIScreen *tv = [UIScreen new]; DMDownloadsPanel *p = [DMDownloadsPanel new]; UIWindow *pad = [UIWindow new]; pad.screen = gMain; pad.windowLevel = 25;
    #define OPEN(w) do { gScreens = @[gMain, tv]; gUp = NO; p.panel = @"panel"; [p raiseHostWindow:w]; } while (0)
    OPEN(pad); ok("opened over a full-screen app on the iPad: its Dock comes out and is held", gKeepDockVisible && gUp); all();
    [p dismissAnimated:NO]; ok("... closed: the hold ends, the Dock goes, its level is back", loose(p) && [all() isEqual:@"iPad's Dock away"] && pad.windowLevel == 25);
    @autoreleasepool { UIWindow *w = [UIWindow new]; w.screen = tv; w.windowLevel = 25; OPEN(w); all(); [p look]; ok("open on the display: the look leaves it alone", p.panel != nil && gKeepDockVisible); [p dismissAnimated:YES]; w = nil; }
    gScreens = @[gMain]; gUp = YES; [p restoreHostWindowIfIdle]; ok("unplugged while it closes, its window gone: the hold ends all the same", loose(p)); ok("... and the iPad's Dock is not sent away", ![all() length] && gUp);
    OPEN(pad); all(); ok("... the next one on the iPad holds the iPad's Dock again", gKeepDockVisible && p.hostWindow == pad); [p dismissAnimated:NO]; all();
    UIWindow *w = [UIWindow new]; w.screen = tv; OPEN(w); all(); gScreens = @[gMain]; gUp = YES; [p look]; ok("unplugged while it is open, its window still there: it closes, the hold ends, the iPad's Dock stays", !p.panel && loose(p) && ![all() length] && gUp);
    OPEN(w); all(); p.dragLifted = YES; p.dragRow = @"row"; [p look]; ok("an item on the finger there: nothing happens while the display is there", p.dragLifted && ![all() length]);
    gScreens = @[gMain]; [p look]; ok("... the display is unplugged: the item is put back, not dropped, and the panel goes", [all() isEqual:@"put back"] && !p.dragLifted && !p.dragRow && !p.panel && loose(p));
    @autoreleasepool { UIWindow *x = [UIWindow new]; x.screen = tv; OPEN(x); all(); } gScreens = @[gMain]; [p look]; ok("open, and its window goes at once: it closes too", !p.panel && loose(p));
    return bad; } }
EOM
go() { { for m in 'raiseHostWindow:(UIWindow *)window' hostIsGone putBackLifted restoreHostWindowIfIdle; do awk -v m="$m" 'index($0, "- (") == 1 && index($0, ")" m " {") {f=1} f {print} f && (/^}/ || /}$/ && index($0, m " { return")) {exit}' "$2"; done; } > "$1/cut.inc"
  awk '/^- \(void\)startDockWatch \{/ {f=1} f && /^        if \(\[me hostIsGone\]\) \{/ {p=1} p {print} p && /^        }$/ {exit} f && /^}/ {exit}' "$2" > "$1/look.inc"
  clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable -framework Foundation -framework CoreGraphics -I"$1" -o "$1/t" "$W/t.m" || return 9; "$1/t"; }
mkdir "$W/real"; go "$W/real" "$D" || bad=1; n=0
mtf() { n=$((n + 1)); local d="$W/m$n"; mkdir "$d"; perl -0pe "$2" "$D" > "$d/D"; cmp -s "$D" "$d/D" && { echo "FAIL  '$1' changed nothing"; bad=1; return; }
  go "$d" "$d/D" > "$d/out" 2>&1; local r=$?; [ $r = 1 ] && echo "PASS  made to fail: $1 ($(grep -m1 '^FAIL' "$d/out" | cut -c7-90))" || { echo "FAIL  not noticed: $1 (rc $r)"; head -4 "$d/out"; bad=1; }; }
if [ -z "$TREE" ]; then
mtf "asked by the window, which can be gone (up to 1.9.5.2)" 's/if \(self\.panel \|\| !self\.hostRaised\) return;/if (self.panel || !self.hostWindow) return;/'
mtf "whatever Dock there is is sent away" 's/BOOL gone = \[self hostIsGone\];/BOOL gone = NO;/'
mtf "the look does not see that the display went" 's/        if \(\[me hostIsGone\]\) \{/        if ([me hostIsGone] && 0) {/'
fi
[ $bad = 0 ] && echo "PASS  test-dlunplug" || echo "FAIL  test-dlunplug"; exit $bad
