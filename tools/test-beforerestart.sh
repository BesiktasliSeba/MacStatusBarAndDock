#!/bin/bash
# test-beforerestart.sh: whoever asks SpringBoard to restart in the orderly way (our menu, our Settings pages, an update's sbreload, a Control Center button),
# what is typed in Finder's text windows and in the notes is written and a running copy stops first (692; the steps themselves: test-findercancel, test-stickynotes).
# The real hook of SBRestartManager (statusbar/MSBDBarLook.x) and MSBDCoreBeforeOthersRestart (statusbar/StatusBar.x) on stand-ins. Then made-to-fail copies.
cd "$(dirname "$0")" || exit 1
R=${TREE:-..}; W=$(mktemp -d) || exit 1; trap 'rm -rf "${W:?}"' EXIT; bad=0
cat > "$W/t.m" <<'EOM'
#import <Foundation/Foundation.h>
#import <objc/message.h>
#define MSBD_INTERNAL static
static double gNow = 100; 
#define CACurrentMediaTime() gNow
static NSMutableArray *gDid; static void did(NSString *s) { [gDid addObject:s]; }
static void DMLog(NSString *s) {} static BOOL DMTestFlag(const char *f) { return NO; }
static void MSBDWindowStateFlush(void) { did(@"windows"); } static void DMStickyFlush(void) { did(@"notes"); } static void MSBDNativeBeforeRestart(void) { did(@"text and copies"); }
static void DMGiveBackStartupAssertionNow(NSString *w) { did(@"assertion"); }
static double gOwnRespringAt = 0; static BOOL gRestartGateOpen, gVPN; static BOOL DMRespringNeedsVPNWarning(void) { return gVPN; }
static dispatch_block_t gThen; static void DMRespringWarnThen(dispatch_block_t b) { gThen = [b copy]; }
#include "steps.inc"
@interface SBRestartManager : NSObject @end
@implementation SBRestartManager
- (void)orig:(id)r { did(@"SpringBoard goes"); }
#include "hook.inc"
@end
static NSString *all(void) { NSString *s = [gDid componentsJoinedByString:@", "]; [gDid removeAllObjects]; return s; }
static int bad; static void ok(NSString *w, BOOL y) { printf("%s  %s\n", y ? "PASS" : "FAIL", w.UTF8String); if (!y) bad = 1; }
int main(void) { @autoreleasepool {
    gDid = [NSMutableArray array]; SBRestartManager *m = [SBRestartManager new]; NSString *want = @"windows, notes, text and copies, assertion, SpringBoard goes", *s;
    [m restartWithTransitionRequest:@"sbreload"]; s = all(); ok([NSString stringWithFormat:@"an update's respring: everything is written first (%@)", s], [s isEqual:want]);
    gOwnRespringAt = gNow - 1; [m restartWithTransitionRequest:@"ours"]; s = all(); ok([NSString stringWithFormat:@"our own: DMRespring has done it already (%@)", s], [s isEqual:@"SpringBoard goes"]);
    gVPN = YES; [m restartWithTransitionRequest:@"settings"]; s = all(); ok([NSString stringWithFormat:@"held for the VPN question: nothing yet (%@)", s], !s.length);
    [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]]; gThen(); s = all(); ok([NSString stringWithFormat:@"... Respring Anyway: everything first (%@)", s], [s isEqual:want]);
    return bad; } }
EOM
go() {   # $1: folder, $2 BarLook, $3 StatusBar
  awk '/^MSBD_INTERNAL void MSBDCoreBeforeOthersRestart\(void\) \{/ {f=1} f {print} f && /^}/ {exit}' "$3" > "$1/steps.inc"
  awk '/^- \(void\)restartWithTransitionRequest:\(id\)request \{/ {f=1} f {print} f && /^}/ {exit}' "$2" | sed 's/%orig;/[self orig:request];/; s/%orig(held);/[self orig:held];/' > "$1/hook.inc"
  clang -fobjc-arc -Wall -Wno-unused-function -framework Foundation -I"$1" -o "$1/t" "$W/t.m" || return 9; "$1/t"; }
B="$R/statusbar/MSBDBarLook.x"; S="$R/statusbar/StatusBar.x"; mkdir "$W/real"; go "$W/real" "$B" "$S" || bad=1
if awk '/^static void DMRespring\(void\) \{/ {f=1} f {print} f && /^}/ {exit}' "$S" | awk '/DMStickyFlush\(\);/{a=NR} /MSBDNativeBeforeRestart\(\);/{b=NR} /MSBDRelaunchLikeSbreload\(\)/{c=NR} END{exit !(a && b && c && a < b && b < c)}'; then echo "PASS  our own respring takes the same steps before it asks"; else echo "FAIL  our own respring leaves Finder's windows out"; bad=1; fi
if [ -z "$TREE" ]; then
  mkdir "$W/m"; sed 's/^        if (!ours && \[NSThread isMainThread\]) MSBDCoreBeforeOthersRestart();.*$//' "$B" > "$W/m/B"; cmp -s "$B" "$W/m/B" && { echo "FAIL  the copy did not change"; bad=1; }
  go "$W/m" "$W/m/B" "$S" | grep -q "^FAIL  an update" && echo "PASS  made to fail: somebody else's respring goes at once (up to 1.9.5.2)" || { echo "FAIL  not noticed: somebody else's respring goes at once"; bad=1; }
fi
[ $bad = 0 ] && echo "PASS  test-beforerestart" || echo "FAIL  test-beforerestart"; exit $bad
