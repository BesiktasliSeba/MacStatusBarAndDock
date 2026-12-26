#!/bin/bash
# test-guidedkeys.sh: a Guided Access session keeps the iPad in one app (701). Fit to Window's question is up when it begins: the app it holds stays closed. A
# custom shortcut and a launch into a window do nothing meanwhile, nor does a shortcut at the Lock Screen. The real functions on stand-ins, then made-to-fail
# copies. TREE=<another tree>: its rows.
cd "$(dirname "$0")" || exit 1
R=${TREE:-..}/statusbar; W=$(mktemp -d) || exit 1; bad=0; trap 'rm -rf "${W:?}"' EXIT
cat > "$W/t.m" <<'EOM'
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#define DMLog(...) (void)(__VA_ARGS__)
#define DM_FEATURE_MARK(x) (void)0
static BOOL gGA, gLock; static BOOL MSBDGuidedAccessActive(void) { return gGA; } static id DMSBManager(const char *n) { return @1; } static BOOL DMLockUp(id m) { return gLock; }
// the question's answer
typedef NSObject UIView; static NSObject *gOverlay; static void DMCloseOverlay(void) { gOverlay = nil; } static BOOL DMLaunchWaitsForBack(BOOL held) { return NO; } static void DMHoldUntilBack(dispatch_block_t b) {} static NSMutableArray *gDid;
static void DMSideChoiceFinish(NSMutableDictionary *c, NSString *side) { void (^l)(void) = c[@"prelaunch"] ?: c[@"apply"]; if (l) l(); else [gDid addObject:@"window moved"]; }
typedef void (^Choose)(NSString *, NSString *);
static Choose make(NSMutableDictionary *ctx) { __weak NSMutableDictionary *wctx = ctx; return
#include "choose.inc"
; }
// a shortcut
enum { kMSBDCSActApp, kMSBDCSActURL, kMSBDCSActWindow, kMSBDCSActHome }; static int MSBDCSActionKind(const char *a) { return strncmp(a, "app:", 4) ? kMSBDCSActURL : kMSBDCSActApp; } static const char *MSBDCSActionValue(const char *a) { return a + 4; } static const char *kMSBDModTapUsedNote = "n"; static int notify_post(const char *n) { return 0; }
static id DMAppForBundle(NSString *b) { return b; } static void DMOpenApp(NSString *b) { [gDid addObject:@"opened"]; } static BOOL DMOpenURL(NSString *u, NSString *w) { [gDid addObject:@"link"]; return YES; }
static BOOL gCSSwitch = YES, gCSKeyPilot; static NSArray *gCSRules; static BOOL DMCSRecording(void) { return NO; } static BOOL MSBDCSWantedNow(BOOL on, BOOL k, unsigned n, BOOL r) { return on && !k && n && !r; }
#include "cs.inc"
// a launch into a window
enum { DMEngineNone, DMEngineAerial }; static BOOL gForceFullScreenLaunch; static int DMActiveEngine(void) { return DMEngineAerial; } static BOOL DMWindowedLaunchOn(void) { return YES; } static BOOL DMAppNeedsFullScreen(NSString *b) { return NO; }
@interface App : NSObject - (NSString *)bundleIdentifier; @end @implementation App - (NSString *)bundleIdentifier { return @"front"; } @end static App *DMFrontApp(void) { return [App new]; } static BOOL DMHasHomeIcon(NSString *b) { return YES; } static NSDictionary<NSString *, NSNumber *> *gWindowLaunchUntil;
#define CACurrentMediaTime() 5.0
#include "elig.inc"
// a pick in Spotlight, run a moment later
static BOOL DMSpotLocked(void) { return gLock; } static BOOL DMSpotlightShown(void) { return NO; } @interface UIApplication : NSObject + (id)sharedApplication; @end @implementation UIApplication + (id)sharedApplication { return nil; } @end
#include <objc/message.h>
#include "spot.inc"
static int bad; static void ok(const char *w, BOOL y) { printf("%s  %s\n", y ? "PASS" : "FAIL", w); if (!y) bad = 1; }
int main(void) { @autoreleasepool { gDid = [NSMutableArray array]; gCSRules = @[@1];
    NSMutableDictionary *(^q)(NSString *) = ^(NSString *key) { NSMutableDictionary *c = [@{ @"new": @"third" } mutableCopy]; gOverlay = c[@"overlay"] = [NSObject new]; if (key) c[key] = ^{ [gDid addObject:@"opened"]; }; [gDid removeAllObjects]; return c; };
    NSMutableDictionary *c = q(@"prelaunch"); make(c)(@"left", @"t"); ok("the question is answered: the app opens", [gDid isEqual:@[@"opened"]] && !gOverlay);
    gGA = YES; c = q(@"prelaunch"); make(c)(@"none", @"escape"); ok("Guided Access begins over it: it goes, and the app it held does not open in the session", !gDid.count && !gOverlay && !c[@"prelaunch"]);
    c = q(@"apply"); make(c)(nil, @"12 s"); ok("... Stage Manager's question, and the one that ran out of time: the same", !gDid.count && !c[@"apply"]); c = q(nil); make(c)(@"left", @"t"); ok("... a window that is there already is not moved", !gDid.count); gGA = NO; Choose x = make(c); x(@"left", @"t"); ok("... and nothing comes after the session", !gDid.count);
    c = q(nil); make(c)(@"left", @"t"); ok("no session: the window goes to its side, as before", [gDid isEqual:@[@"window moved"]]);
    ok("a custom shortcut: the keys are taken, but not in a session", DMCSWanted() && (gGA = YES) && !DMCSWanted()); gGA = NO;
    [gDid removeAllObjects]; DMCSRun(@{ @"action": @"app:x" }, 0); ok("... it opens its app", [gDid isEqual:@[@"opened"]]); [gDid removeAllObjects]; gLock = YES; DMCSRun(@{ @"action": @"app:x" }, 0); DMCSRun(@{ @"action": @"url:x" }, 0); ok("... at the Lock Screen neither an app nor a link", !gDid.count); gLock = NO;
    ok("a launch opens in a window, not in a session, not at the Lock Screen", DMWindowedLaunchEligible(@"a") && (gGA = YES) && !DMWindowedLaunchEligible(@"a") && !(gGA = NO) && (gLock = YES) && !DMWindowedLaunchEligible(@"a"));
    gLock = gGA = NO; __block int n = 0; DMSpotRunAfterSpotlight(^{ n++; }, NO, 3); BOOL ran = n == 1; gGA = YES; DMSpotRunAfterSpotlight(^{ n++; }, NO, 3); gGA = NO; gLock = YES; DMSpotRunAfterSpotlight(^{ n++; }, NO, 3); gLock = NO; ok("a pick in Spotlight runs, but not when the session began or the iPad locked since", ran && n == 1);
    return bad; } }
EOM
fn() { awk -v h="$2" 'index($0, h) == 1 && !/;$/ {f=1} f {print} f && (/^}/ || /^static .*\{ .*\}/) {exit}' "$1"; }
go() { mkdir -p "$1"; awk '/^        ctx\[@"choose"\] = \[\^\(NSString \*side, NSString \*why\) \{/{f=1; sub(/^        ctx\[@"choose"\] = /, "")} f&&/^        \} copy\];/{print "        } copy]"; exit} f{print}' "$2/MSBDWindowMinimize.x" > "$1/choose.inc"
  { fn "$2/MSBDInputRouter.x" 'static BOOL DMCSWanted(void)'; fn "$2/MSBDInputRouter.x" 'static void DMCSRun(NSDictionary *r, NSUInteger i) {' | awk '/case kMSBDCSActWindow/{print "        default: break;\n    }\n}"; exit} {print}'; } > "$1/cs.inc"
  fn "$2/MSBDAppMenusHost.x" 'static BOOL DMWindowedLaunchEligible(NSString *bundleID) {' > "$1/elig.inc"
  fn "$2/MSBDSystemUtilities.m" 'static void DMSpotRunAfterSpotlight(' > "$1/spot.inc"
  clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-value -Wno-unused-variable -Wno-nonnull -framework Foundation -framework CoreGraphics -I"$1" -o "$1/t" "$W/t.m" || return 9; "$1/t"; }
site() { awk '/^static void DMGuidedAccessChanged\(BOOL active\) \{/{f=1} f&&/if \(DMMSWIsOpen\(\)\)/{a=1} f&&a&&/DMDispPanelClose\(@"Guided Access began"\);/{b=1} f&&b&&/^    \} else DMLog/{c=1} f&&c&&/^    DMCSFrontChanged\(\);/{d=1} f&&d&&/^    DMQuitPublishCmdQYours\(\);/{e=1} f&&/^}/{exit} END{exit !e}' "$1/StatusBar.x" \
  && fn "$1/StatusBar.x" 'static void DMGAWindowsApply(BOOL active) {' | awk '/MSBDGenieCut\(st\);/{a=1} a&&/kGAWindowAlphaKey, @\(st.alpha\)/{b=1} END{exit !b}'; }
go "$W/real" "$R" || bad=1; if site "$R"; then echo "PASS  its start and end: the shortcuts and Command-Q are told each time, a display's settings panel closes at the start, a window on its way into the Dock is not drawn over it"; else echo "FAIL  the session's start does not tell them"; bad=1; fi
[ -n "$TREE" ] && exit $bad; n=0
broke() { n=$((n+1)); local d="$W/b$n" f; mkdir -p "$d/s"; for f in MSBDWindowMinimize.x MSBDInputRouter.x MSBDAppMenusHost.x MSBDSystemUtilities.m; do cp "$R/$f" "$d/s/"; done; A="$3" B="$4" perl -0pi -e 's/\Q$ENV{A}\E/$ENV{B}/' "$d/s/$2"; cmp -s "$R/$2" "$d/s/$2" && { echo "FAIL  broken copy ($1): its line is not there"; bad=1; return; }
  go "$d" "$d/s" > "$d/log" 2>&1; local r=$?; if [ $r = 1 ] && grep -q '^FAIL' "$d/log"; then echo "PASS  caught: $1"; else echo "FAIL  not caught ($r): $1"; bad=1; fi; }
if [ $bad = 0 ]; then
broke "the question's end is an answer in a session too" MSBDWindowMinimize.x $'            if (MSBDGuidedAccessActive()) {\n                DMLog(' $'            if (0) {\n                DMLog('
broke "the held launch is kept" MSBDWindowMinimize.x '@"prelaunch", @"stageRef"' '@"stageRef"'
broke "the shortcuts take the session's keys" MSBDInputRouter.x 'DMCSRecording()) && !MSBDGuidedAccessActive(); }' 'DMCSRecording()); }'
broke "a shortcut runs at the Lock Screen" MSBDInputRouter.x 'if (DMLockUp(DMSBManager("SBLockScreenManager"))) { DMLog(@"[shortcuts]' 'if (0) { DMLog(@"[shortcuts]'
broke "a launch goes into a window in a session" MSBDAppMenusHost.x '    if (MSBDGuidedAccessActive()) return NO;   // (iPadOS' '    // (iPadOS'
broke "a pick runs in the session" MSBDSystemUtilities.m 'if (DMSpotLocked() || MSBDGuidedAccessActive()) {' 'if (DMSpotLocked()) {'
fi
exit $bad
