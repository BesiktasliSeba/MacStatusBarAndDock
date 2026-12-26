#!/bin/bash
# FEATURE: external-display
# test-dragunplug.sh: an external display goes while a file of a Finder window there is on the finger (iPadOS 16 to 18, 691): the file is put back before the
# windows go to the iPad, so the let go that follows drops nothing there. The real MSBDDisplayWinsToIPad and DWDragCut (statusbar/MSBDNativeWindowDisplay.h)
# and the head of the real DMFinderDragEnd (statusbar/MSBDNativeWindowFinder.m) on stand-ins. Then a made-to-fail copy.
cd "$(dirname "$0")" || exit 1
R=${TREE:-..}; W=$(mktemp -d) || exit 1; trap 'rm -rf "${W:?}"' EXIT; bad=0
cat > "$W/t.m" <<'EOM'
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#define MSBD_INTERNAL static
#define DMLog(...) (void)(__VA_ARGS__)
@interface DMFDrag : NSObject @property (nonatomic) BOOL finished, answered, option; @property (nonatomic, strong) id tile; @end
@implementation DMFDrag @end
@interface DMNativeWindow : NSObject @end
@implementation DMNativeWindow @end
static NSMutableArray *gDid; static NSMutableArray<DMNativeWindow *> *gDWList; static DMNativeWindow *gDWActive; static BOOL DM_DISPDESK; static DMFDrag *gFD;
static void DMFDFinish(DMFDrag *d, BOOL ok) { if (d.finished) return; d.finished = YES; d.tile = nil; [gDid addObject:ok ? @"done" : @"put back"]; }
static void DWToIPad(DMNativeWindow *w, NSString *why) { [gDid addObject:@"window to the iPad"]; } static void MSBDDeskKeys(BOOL on) {}
#include "cut.inc"
static BOOL MSBDDisplayDragEnd(DMFDrag *d, CGPoint sp, BOOL drop, BOOL option) { if (d != gDWDrag) return NO; [gDid addObject:@"dropped on the display"]; return YES; }
static void end_(CGPoint sp, BOOL drop, BOOL option) {
#include "end.inc"
    [gDid addObject:@"dropped on the iPad"];
}
static NSString *all(void) { NSString *s = [gDid componentsJoinedByString:@", "]; [gDid removeAllObjects]; return s; }
static int bad; static void ok(const char *w, BOOL y) { printf("%s  %s\n", y ? "PASS" : "FAIL", w); if (!y) bad = 1; }
int main(void) { @autoreleasepool {
    gDid = [NSMutableArray array]; DMFDrag *d;
    #define BEGIN do { d = [DMFDrag new]; d.tile = @"picture"; gFD = gDWDrag = d; gDWList = [@[[DMNativeWindow new]] mutableCopy]; DM_DISPDESK = YES; } while (0)
    BEGIN; end_(CGPointZero, YES, NO); ok("let go with the display there: the display's, as before", [all() isEqual:@"dropped on the display"]);
    BEGIN; MSBDDisplayWinsToIPad(@"its display went away"); DM_DISPDESK = NO; ok("the display goes: the file is put back first, then its window comes over", [all() isEqual:@"put back, window to the iPad"]);
    end_(CGPointMake(500, 500), YES, NO); ok("... let go now: nothing lands on the iPad", [all() isEqual:@""]);
    BEGIN; gDWList = nil; MSBDDisplayWinsToIPad(@"x"); ok("... its window closed meanwhile: put back all the same", [all() isEqual:@"put back"]);
    gFD = [DMFDrag new]; gFD.tile = @"p"; gDWDrag = nil; gDWList = [@[[DMNativeWindow new]] mutableCopy]; MSBDDisplayWinsToIPad(@"x"); end_(CGPointZero, YES, NO); ok("a drag of the iPad's own goes on, as before", [all() isEqual:@"window to the iPad, dropped on the iPad"]);
    return bad; } }
EOM
fn() { awk -v s="$2" 'index($0, s) == 1 && !/;[ \t]*(\/\/.*)?$/ {f=1} f {print} f && /^}/ {exit}' "$1"; }
go() { { grep '^static __weak DMFDrag \*gDWDrag;' "$2"; echo 'static void DWDragCut(NSString *why);'; fn "$2" 'static void DWDragCut(NSString *why) {'; fn "$2" 'MSBD_INTERNAL void MSBDDisplayWinsToIPad(NSString *why) {'; } > "$1/cut.inc"
  fn "$R/statusbar/MSBDNativeWindowFinder.m" 'static void DMFinderDragEnd(CGPoint sp, BOOL drop, BOOL option) {' | awk 'NR > 1 && !/^#/ {print} /MSBDDisplayDragEnd\(d, sp, drop, option\)/ {exit}' > "$1/end.inc"
  clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable -framework Foundation -framework CoreGraphics -I"$1" -o "$1/t" "$W/t.m" || return 9; "$1/t"; }
H="$R/statusbar/MSBDNativeWindowDisplay.h"; mkdir "$W/real" "$W/m"; go "$W/real" "$H" || bad=1
fn "$R/statusbar/SceneDesktop.h" 'static void SDDown(NSString *why) {' | awk '/MSBDDisplayWinsToIPad\(why\);/{a=NR} /gMSBDDeskOn = NULL;/{b=NR} END{exit !(a && b && a < b)}' && echo "PASS  asked while the display still counts" || { echo "FAIL  asked too late"; bad=1; }
sed 's/^    DWDragCut(why);$//' "$H" > "$W/m/H"; cmp -s "$H" "$W/m/H" && { echo "FAIL  the copy did not change"; bad=1; }
go "$W/m" "$W/m/H" 2>/dev/null | grep -q '^FAIL  \.\.\. let go now' && echo "PASS  made to fail: the drag lives on after its display (up to 1.9.5.2): it lands on the iPad" || { echo "FAIL  not noticed: the drag lives on after its display"; bad=1; }
[ $bad = 0 ] && echo "PASS  test-dragunplug" || echo "FAIL  test-dragunplug"; exit $bad
