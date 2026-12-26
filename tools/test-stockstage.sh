#!/bin/bash
# test-stockstage.sh: Use Stock Status Bar (or the crash guard's step to it) after Stage Manager was the window engine: Stage Manager, on only for that, goes off
# again, not before no app is in front, and as ours, not as the user's no (692); the user's own Stage Manager comes back as before. The real
# DMStockGiveBackStageManager and DMStockStageManagerOff (statusbar/MSBDCoreInit.x) with real settings of this test's own. Then made-to-fail copies.
cd "$(dirname "$0")" || exit 1
C=${TREE:-..}/statusbar/MSBDCoreInit.x; W=$(mktemp -d) || exit 1; P=com.besiktasliseba.msbdtest.stockstage.$$; bad=0
trap 'rm -rf "${W:?}"; for f in "$HOME/Library/Preferences/$P".*.plist; do [ -f "$f" ] && { defaults delete "$(basename "$f" .plist)" >/dev/null 2>&1; rm -f "$f"; }; done' EXIT
cat > "$W/t.m" <<'EOM'
#import <Foundation/Foundation.h>
#import <objc/message.h>
#define MSB_DOMAIN CFSTR(DOM)
#define DMLog(...) (void)(__VA_ARGS__)
static double gNow; static NSMutableArray *gLater; static void later(double s, dispatch_block_t b) { [gLater addObject:@[@(gNow + s), [b copy]]]; }
#define dispatch_after(w, q, b) later((double)(w) / 1e9, b)
#define dispatch_time(b, n) (n)
static void run(double s) { double end = gNow + s; for (;;) { NSArray *n = nil; for (NSArray *e in gLater) if ([e[0] doubleValue] <= end && (!n || [e[0] doubleValue] < [n[0] doubleValue])) n = e; if (!n) break; [gLater removeObjectIdenticalTo:n]; gNow = [n[0] doubleValue]; ((dispatch_block_t)n[1])(); } gNow = end; }
typedef NS_ENUM(int, DMSMConsent) { DMSMConsentUnasked = 0, DMSMConsentYes = 1, DMSMConsentDone = 2, DMSMConsentNo = 3 }; static inline int DMSMConsentFrom(id v) { return [v respondsToSelector:@selector(intValue)] ? [v intValue] : 0; }
@interface Defaults : NSObject @property (nonatomic) BOOL chamoisWindowingEnabled; @end
@implementation Defaults @end
static Defaults *gSD; static id DMSwitcherDefaults(void) { return gSD; } static id gFront; static id DMFrontApp(void) { return gFront; }
static BOOL gCan = YES; static int gVerdict = 1; static BOOL MSBDStageManagerAvailable(void) { return gCan; } static int MSBDStageManagerVerdict(void *a, void *b) { return gVerdict; }   // (StageManagerAvailable.h)
#include "cut.inc"
static void put(NSString *k, id v) { CFPreferencesSetValue((__bridge CFStringRef)k, (__bridge CFPropertyListRef)v, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost); }
static id get(NSString *k) { return CFBridgingRelease(CFPreferencesCopyValue((__bridge CFStringRef)k, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)); }
static void fresh(BOOL on, id mine, id users, id consent, id front) { gLater = [NSMutableArray array]; gSD = [Defaults new]; gSD.chamoisWindowingEnabled = on; put(@"stageManagerOnForEngine", mine); put(@"stageManagerUserOn", users); put(@"smConsentOn", consent); gFront = front; DMStockGiveBackStageManager(); }
static int bad; static void ok(const char *w, BOOL y) { printf("%s  %s\n", y ? "PASS" : "FAIL", w); if (!y) bad = 1; }
int main(void) { @autoreleasepool {
    fresh(YES, @YES, nil, @2, nil); ok("on only as the engine, at the Home Screen: off again, our note gone, the consent back to a yes", !gSD.chamoisWindowingEnabled && !get(@"stageManagerOnForEngine") && [get(@"smConsentOn") intValue] == 1);
    fresh(YES, @YES, nil, @2, @"an app"); run(60); ok("an app in front: not while it is", gSD.chamoisWindowingEnabled && get(@"stageManagerOnForEngine")); gFront = nil; run(6); ok("... then at the Home Screen", !gSD.chamoisWindowingEnabled && !get(@"stageManagerOnForEngine"));
    fresh(YES, @YES, nil, nil, @"an app"); run(700); gFront = nil; run(100); ok("never at the Home Screen in ten minutes: the looks end, the next start looks again", gSD.chamoisWindowingEnabled && get(@"stageManagerOnForEngine") && !gLater.count);
    fresh(NO, nil, @YES, nil, nil); ok("held off for another engine: the user's comes back on, as before", gSD.chamoisWindowingEnabled && !get(@"stageManagerUserOn"));
    fresh(YES, nil, nil, @2, nil); ok("the user's own: left alone", gSD.chamoisWindowingEnabled && [get(@"smConsentOn") intValue] == 2);
    fresh(YES, @YES, nil, @3, nil); ok("a no stays a no", !gSD.chamoisWindowingEnabled && [get(@"smConsentOn") intValue] == 3);
    put(@"windowEngine", @"stagemanager"); fresh(YES, @YES, nil, @2, nil); run(700); ok("Stage Manager is still the picked engine: it stays on, the note and the consent too", gSD.chamoisWindowingEnabled && get(@"stageManagerOnForEngine") && [get(@"smConsentOn") intValue] == 2);
    put(@"windowEngine", @"aerial"); fresh(YES, @YES, nil, @2, @"an app"); run(3); put(@"windowEngine", @"stagemanager"); gFront = nil; run(6); ok("... picked again while another pick's look waits for the Home Screen: it stays on", gSD.chamoisWindowingEnabled && get(@"stageManagerOnForEngine"));
    put(@"windowEngine", @"aerial"); fresh(YES, @YES, nil, @2, nil); ok("... another engine picked: from the next start on it is off", !gSD.chamoisWindowingEnabled && !get(@"stageManagerOnForEngine"));
    put(@"windowEngine", @"stagemanager"); gVerdict = 0; fresh(YES, @YES, nil, @2, nil); ok("picked, but its check failed on this iPadOS (another engine loads): off", !gSD.chamoisWindowingEnabled); gVerdict = -1; gCan = NO; fresh(YES, @YES, nil, @2, nil); ok("picked where it cannot run: off", !gSD.chamoisWindowingEnabled);
    gCan = YES; fresh(YES, @YES, nil, @2, nil); ok("picked, not checked yet: it stays on", gSD.chamoisWindowingEnabled); put(@"windowEngine", @7); fresh(YES, @YES, nil, @2, nil); ok("a pick that is no word: off", !gSD.chamoisWindowingEnabled);
    return bad; } }
EOM
go() { for f in 'static BOOL DMStockStageManagerPicked(void) {' 'static void DMStockStageManagerOff(int looks) {' 'static void DMStockGiveBackStageManager(void) {'; do awk -v s="$f" 'index($0, s) == 1 {f=1} f {print} f && /^}/ {exit}' "$2"; done > "$1/cut.inc"
  clang -fobjc-arc -Wall -Wno-unused-function -DDOM="\"$P.$3\"" -framework Foundation -I"$1" -o "$1/t" "$W/t.m" || return 9; "$1/t"; }
mkdir "$W/real"; go "$W/real" "$C" r || bad=1; n=0
mtf() { n=$((n + 1)); local d="$W/m$n"; mkdir "$d"; perl -0pe "$2" "$C" > "$d/C"; cmp -s "$C" "$d/C" && { echo "FAIL  '$1' changed nothing"; bad=1; return; }
  go "$d" "$d/C" m$n > "$d/out" 2>&1; local r=$?; [ $r = 1 ] && echo "PASS  made to fail: $1 ($(grep -m1 '^FAIL' "$d/out" | cut -c7-80))" || { echo "FAIL  not noticed: $1 (rc $r)"; head -4 "$d/out"; bad=1; }; }
if [ -z "$TREE" ]; then
mtf "it stays on (up to 1.9.5.2)" 's/    DMStockStageManagerOff\(120\);\n//'
mtf "off though it is the picked engine (a first state of 1.9.5.3)" 's/    if \(DMStockStageManagerPicked\(\)\) return;\n//'
mtf "a check that failed is not asked" 's/ && MSBDStageManagerVerdict\(NULL, NULL\) != 0;/;/'
mtf "off with windows in front" 's/    if \(DMFrontApp\(\)\) \{/    if (0) {/'
mtf "taken for the user's no" 's/    if \(done\) CFPreferencesSetValue/    if (0) CFPreferencesSetValue/'
fi
[ $bad = 0 ] && echo "PASS  test-stockstage" || echo "FAIL  test-stockstage"; exit $bad
