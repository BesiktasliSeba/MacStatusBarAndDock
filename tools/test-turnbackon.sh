#!/bin/bash
# test-turnbackon.sh: Turn Back On and Enable Anyway in Settings (1.9.5.3): the start before ran without the tweak, so the root helper let every other window engine
# load again. Asked from Settings with the switch on, it keeps them out before the respring; else that start ran with Stage Manager and Aerial at once. The real
# ApplyEngines, TweakMeantToRun, TweakSwitchedOn, ChosenEngine, EngineToKeep and the renames (macsettings/sshtoggled/main.m) on a folder of this test's own; then the
# two alerts (common/LineSwitch.h) and made-to-fail copies.
cd "$(dirname "$0")" || exit 1
R=$(cd "${TREE:-..}" && pwd); W=$(mktemp -d) || exit 1; bad=0; trap 'rm -rf "${W:?}"' EXIT
cat > "$W/t.m" <<'EOM'
#import <Foundation/Foundation.h>
#include <sys/stat.h>
#include <unistd.h>
#include "ExclusiveChoice.h"
#include "EngineBuilds.h"
static NSMutableDictionary *gP; static CFPropertyListRef taken(CFStringRef k) { id v = gP[(__bridge NSString *)k]; return v ? CFBridgingRetain(v) : NULL; }
#define CFPreferencesSynchronize(d, u, h) (void)0
#define CFPreferencesCopyValue(k, d, u, h) taken(k)
#define ELog(...) (void)[NSString stringWithFormat:__VA_ARGS__]
#define MSBD_GATE_DOMAIN "g"
#define MSBD_GATE_STATE "s"
#define MSBD_SAFE_KEY "safeMode"
#define MSBD_GATE_KEY "enableUntested"
#define TWEAKDIR DIR
#define ESTATEDIR DIR
static int gPid = 70; static int SpringBoardPid(time_t *started) { if (started) *started = 1000 + gPid; return gPid; }
#define realpath(a, b) strcpy(b, "one")
enum { kWorkEngines = 1, kChangedEngines = 1, kChangedCCStyle = 2, kChangedBanners = 4 }; static int gPendingWork; static uint64_t gGate; static BOOL gTested = YES, gChoicy; static int gChoicyApplied, gChoicyBack;
static uint64_t MSBDGateReadState(const char *n) { return gGate; } static BOOL MSBDVersionTested(void) { return gTested; }
static void StartOverIfPrefsDaemonRestarted(int w) {} static BOOL DpkgBusy(void) { return NO; } static NSString *DpkgStatus(void) { return @""; } static BOOL MSBDPackageInstalled(NSString *s, NSString *p) { return YES; }
static BOOL MSBDPackageOnDisk(NSString *s, NSString *p) { return ![p isEqualToString:@"jp.akusio.milkyway4"]; } static uint64_t MSBDEnginesNow(void) { return 1; } static void MSBDEnginesSayDone(uint64_t b) {}
static BOOL ChoicyInstalled(NSString *s) { return gChoicy; } static BOOL ICleanerInstalled(NSString *s) { return YES; } static void GiveBackChoicyEntriesOf(NSArray *l, NSString *w) { gChoicyBack++; } static void ChoicyApplyChoices(NSString *w) { gChoicyApplied++; }
static BOOL MacStatusBarSwitchedOff(NSString *s, NSString **how) { return NO; } static NSDictionary *MobilePlist(NSString *p) { return nil; } static BOOL OwnedByPackage(NSString *p, NSString *n) { return YES; }
static BOOL MSBDStageManagerAvailable(void) { return YES; } static int gVerdict = 1; static int MSBDStageManagerVerdict(NSString **w, void *b) { return gVerdict; } static BOOL StageManagerTested(void) { return YES; }
static int ChosenCCStyle(NSString *s, NSString **p) { return 0; } static BOOL MSBDCCStyleLoadsBigSurCenter(int s) { return NO; } static const char *MSBDCCStyleName(int s) { return ""; }
static int ChosenBannerStyle(NSString *s, NSString **p) { return 0; } static BOOL MSBDBannerLoadsDestra(int s) { return NO; } static const char *MSBDBannerStyleName(int s) { return ""; }
static NSMutableOrderedSet *gRecord; static NSMutableOrderedSet<NSString *> *LoadRecord(void) { return [gRecord mutableCopy]; } static void SaveRecord(NSOrderedSet *s) { gRecord = [s mutableCopy]; } static void TellSpringBoardChanged(unsigned w) {}
static BOOL gStageManagerChosen, gEngineUnknown; static void ApplyEngineRenames(NSString *reason, NSString *status);
#include "cut.inc"
static BOOL loads(NSString *n) { return Exists([NSString stringWithFormat:@DIR "/%@.dylib", n]); }
static void fresh(uint64_t gate, NSDictionary *p) { gGate = gate; gP = [p mutableCopy]; gRecord = [NSMutableOrderedSet orderedSet]; gChoicyApplied = gChoicyBack = 0; for (NSString *n in @[@"Aerial", @"Zetsu"]) { unlink([NSString stringWithFormat:@DIR "/%@.disabled", n].UTF8String); [@"x" writeToFile:[NSString stringWithFormat:@DIR "/%@.dylib", n] atomically:NO encoding:NSUTF8StringEncoding error:nil]; } }
static int bad; static void ok(const char *w, BOOL y) { printf("%s  %s\n", y ? "PASS" : "FAIL", w); if (!y) bad = 1; }
int main(void) { @autoreleasepool {
    NSString *off = @"SpringBoard started without MacStatusBar&Dock";
    fresh(1, @{ @"safeMode": @YES, @"windowEngine": @"stagemanager" }); ApplyEngines(@"request"); ok("switched off: a request keeps nothing out", loads(@"Aerial") && loads(@"Zetsu"));
    [gP removeObjectForKey:@"safeMode"]; ApplyEngines(@"request"); ok("Turn Back On, Stage Manager is the pick: no other engine loads at the next start", !loads(@"Aerial") && !loads(@"Zetsu") && gRecord.count == 2);
    gGate = 2; ApplyEngines(@"request"); ok("... nor after it", !loads(@"Aerial") && !loads(@"Zetsu"));
    gGate = 1; ApplyEngines(off); ok("the helper's own look 25 s after that start: they stay out", !loads(@"Aerial") && !loads(@"Zetsu"));
    gReadyFor = nil; ApplyEngines(@"daemon start"); ok("... and when the helper itself started over", !loads(@"Aerial") && !loads(@"Zetsu"));
    gPid = 71; ApplyEngines(off); ok("the next start is without the tweak too: it gives them back, whatever the switch says", loads(@"Aerial") && loads(@"Zetsu") && !gRecord.count);
    ApplyEngines(@"request"); gP[@"safeMode"] = @YES; ApplyEngines(off); BOOL back = loads(@"Aerial"); [gP removeObjectForKey:@"safeMode"]; ApplyEngines(off); ok("switched off again: given back, and on again without a word from Settings changes nothing", back && loads(@"Aerial") && loads(@"Zetsu"));
    gPid = 0; ApplyEngines(off); BOOL gone = loads(@"Aerial"); ApplyEngines(@"request"); ok("no SpringBoard just then: only what was asked counts", gone && !loads(@"Aerial")); gPid = 72;
    fresh(1, @{ @"windowEngine": @"zetsu" }); ApplyEngines(@"request"); ok("another pick: only that one loads", !loads(@"Aerial") && loads(@"Zetsu"));
    gTested = NO; fresh(1, @{ @"windowEngine": @"stagemanager" }); ApplyEngines(@"request"); BOOL none = loads(@"Aerial"); gP[@"enableUntested"] = @YES; ApplyEngines(@"request"); ok("an untested iPadOS: from Enable Anyway on, not before", none && !loads(@"Aerial") && !loads(@"Zetsu")); gTested = YES;
    fresh(0, @{ @"windowEngine": @"stagemanager" }); ApplyEngines(@"boot"); ok("nothing decided yet: the switch is what counts, as before", !loads(@"Aerial")); fresh(2, @{ @"safeMode": @YES, @"windowEngine": @"stagemanager" }); ApplyEngines(@"request"); ok("... switched off while it runs: until the respring as before", !loads(@"Aerial"));
    gChoicy = YES; fresh(1, @{ @"windowEngine": @"stagemanager" }); ApplyEngines(@"request"); ok("with Choicy: its lists are written, not given back", gChoicyApplied == 1 && !gChoicyBack); gPid = 73; ApplyEngines(off); ok("... given back at a start without the tweak", gChoicyApplied == 1 && gChoicyBack == 1);
    return bad; } }
EOM
fn() { awk -v s="$1" 'index($0, s) == 1 && !/;$/ && !/;   \/\// {f=1} f {print} f && /^}/ {exit}' "$2"; }
go() { mkdir -p "$1/dir"; { grep -E '^static BOOL (IsRegular|Exists)\(NSString \*path\)' "$2"; echo 'static BOOL TweakSwitchedOn(void);'; grep -E '^#define READYFOR |^static NSString \*gReadyFor;' "$2"; grep -E '^static NSDictionary.* \*Engine(Libs|Package)\(void\)|^static NSString \*OffWhy' "$2"
  for f in 'static BOOL TweakSwitchedOn(' 'static BOOL ReadyForNextStart(' 'static NSString *ChosenEngine(' 'static NSString *EngineToKeep(' 'static void EnableOurs(' 'static void GiveBackAll(' 'static BOOL DisableOurs(' 'static BOOL TweakMeantToRun(' 'static void ApplyEngines(' 'static void ApplyEngineRenames('; do fn "$f" "$2"; done; } | sed 's/\[NSProcessInfo processInfo\]\.operatingSystemVersion\.majorVersion/17/g' > "$1/cut.inc"
  clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable -DDIR="\"$1/dir\"" -framework Foundation -I"$1" -I"$R/common" -o "$1/t" "$W/t.m" || return 9; "$1/t"; }
say() { if [ "$1" = 0 ]; then echo "PASS  $2"; else echo "FAIL  $2"; return 1; fi; }
sites() { local r=0 f
  for f in MSBDSetUntested MSBDLeaveSafeMode; do
    fn "static void $f(" "$1" | awk '/notify_post\(MSBD_UNTESTED_CHANGED\);/ {n=1} n && /uint64_t asked = .*MSBDAskEnginesForStart\(\)/ {a=1} a && /"Respring Now".*MSBDRespringOnceApplied\(asked\);/ {b=1} END {exit !b}'
    say $? "$f: the helper is asked before the respring, which waits for it" || r=1
  done
  fn 'static void MSBDRespringOnceApplied(' "$1" | awk '/i < 40 && !MSBDEnginesDoneSince\(asked\)/ {a=1} a && /dispatch_get_main_queue\(\), \^\{ MSBDRespring\(\); \}/ {b=1} END {exit !b}'
  say $? "... 4 s at most, off the main thread" || r=1
  return $r; }
S="$R/macsettings/sshtoggled/main.m"; L="$R/common/LineSwitch.h"; go "$W/real" "$S" || bad=1; sites "$L" || bad=1; n=0
mtf() { n=$((n + 1)); local d="$W/m$n"; mkdir "$d"; perl -0pe "$2" "$S" > "$d/S"; cmp -s "$S" "$d/S" && { echo "FAIL  '$1' changed nothing"; bad=1; return; }
  go "$d" "$d/S" > "$d/out" 2>&1; local r=$?; [ $r = 1 ] && echo "PASS  made to fail: $1 ($(grep -m1 '^FAIL' "$d/out" | cut -c7-80))" || { echo "FAIL  not noticed: $1 (rc $r)"; head -4 "$d/out"; bad=1; }; }
if [ -z "$TREE" ]; then
mtf "the start's word alone counts (up to 1.9.5.2)" 's/ && !ReadyForNextStart\(asked\)\) \{/) {/'
mtf "the switch counts for a start without the tweak too" 's/!ReadyForNextStart\(asked\)/!TweakSwitchedOn()/'
mtf "any request keeps them out" 's/!ReadyForNextStart\(asked\)/!asked/'
mtf "the helper's own look gives them back (a first state of 1.9.5.3)" 's/!ReadyForNextStart\(asked\)/!(asked \&\& TweakSwitchedOn())/'
mtf "the helper started over does not know it any more" 's/ \|\| \[\[NSString stringWithContentsOfFile:\@READYFOR[^\n]*isEqualToString:now\];/;/'
sed 's/MSBDRespringOnceApplied(asked); }\]\];/MSBDRespring(); }]];/' "$L" > "$W/L"; cmp -s "$L" "$W/L" && { echo "FAIL  the header's copy did not change"; bad=1; }
if sites "$W/L" > /dev/null; then echo "FAIL  not noticed: the alerts do not wait"; bad=1; else echo "PASS  made to fail: the alerts do not wait"; fi
fi
[ $bad = 0 ] && echo "PASS  test-turnbackon" || echo "FAIL  test-turnbackon"; exit $bad
