#!/bin/bash
# test-weekpasses.sh: SpringBoard and the helpers run on for weeks (699): the wall clock is set back, the iPad sleeps with a timer running, another time zone, an app
# is updated. common/SteadyClock.h, the tombstones of cleared notifications (common/MacLockNotifModel.h) and DMLAScreenOn (statusbar/MSBDSystemMenus.m), the real
# code on stand-ins; the rest by its lines. Then made-to-fail copies. TREE=<another tree>: the rows on that one.
cd "$(dirname "$0")" || exit 1
R=${TREE:-..}; W=$(mktemp -d) || exit 1; bad=0; trap 'rm -rf "${W:?}"' EXIT
cat > "$W/t.m" <<'EOM'
#import <Foundation/Foundation.h>
#if HAS_STEADY
#include "SteadyClock.h"
#endif
#define MLS_NOTIF_CLEAR_TOMBSTONE_S 4.0
@interface Model : NSObject { @public NSMutableDictionary *_clearedReqUntil, *_clearedSecWindow, *_requests; } @end
@implementation Model
- (instancetype)init { if ((self = [super init])) { _clearedReqUntil = [NSMutableDictionary dictionary]; _clearedSecWindow = [NSMutableDictionary dictionary]; _requests = [NSMutableDictionary dictionary]; } return self; }
#include "model.inc"
@end
enum { kMSBDLATimer = 1, kMSBDLACall = 2 }; enum { kDMLASrcNowPlaying = 0, kDMLASrcTimers, kDMLASrcCalls, kDMLASrcs };
@interface DMLAItem : NSObject @property int kind; @property double endedAt, fireAt, callStart; @end @implementation DMLAItem @end
static NSMutableDictionary<NSString *, DMLAItem *> *gLAItems; static BOOL gLASrcDirty[kDMLASrcs]; static NSMutableArray *gAsked; static void DMLASrcChanged(int s, double a, double b) { [gAsked addObject:@(s)]; }
#include "on.inc"
static int bad; static void ok(const char *w, BOOL y) { printf("%s  %s\n", y ? "PASS" : "FAIL", w); if (!y) bad = 1; }
static NSString *on(void) { gAsked = [NSMutableArray array]; DMLAScreenOn(); return [gAsked componentsJoinedByString:@","]; }
int main(void) { @autoreleasepool {
#if HAS_STEADY
    double off = 0; int set = 0; double t0 = MSBDSteadyFrom(1000, 5, &off, &set); ok("the time is the wall clock's", t0 == 1000 && MSBDSteadyFrom(1020, 25, &off, &set) == 1020);
    ok("the wall clock set back by an hour: 20 s later is 20 s later", MSBDSteadyFrom(1040 - 3600, 45, &off, &set) == 1040 && MSBDSteadyFrom(1060 - 3600, 65, &off, &set) == 1060);
    ok("... set right again, or forward: followed", MSBDSteadyFrom(1080, 85, &off, &set) == 1080 && MSBDSteadyFrom(9000, 90, &off, &set) == 9000);
    double a = MSBDSteadyNow(), d = [NSDate date].timeIntervalSince1970; usleep(20000); ok("the real one runs, and is today's", fabs(a - d) < 1 && MSBDSteadyNow() > a + 0.015);
#endif
    Model *m = [Model new]; m->_requests[@"r1"] = @{@"sectionID": @"mail"}; [m markSectionCleared:@"mail" requestIDs:@[@"r1"] now:5000];
    ok("Mail's notifications cleared: one still on its way stays away, a new one comes", [m isRequestSuppressed:@"r2" sectionID:@"mail" requestTimestamp:4999 now:5001] && ![m isRequestSuppressed:@"r3" sectionID:@"mail" requestTimestamp:5001 now:5001.5]);
    ok("the clock set back by an hour: Mail's next one is not swallowed", ![m isRequestSuppressed:@"r4" sectionID:@"mail" requestTimestamp:5010 - 3600 now:5010 - 3600]);
    gLAItems = [NSMutableDictionary dictionary]; ok("the screen on, no activity: nothing is asked", [on() isEqual:@""]);
    DMLAItem *t = [DMLAItem new]; t.kind = kMSBDLATimer; t.fireAt = 900; gLAItems[@"t"] = t; ok("a timer runs: it is asked again, its time left went on in the sleep", [on() isEqual:@"1"]);
    DMLAItem *c = [DMLAItem new]; c.kind = kMSBDLACall; c.callStart = 100; gLAItems[@"c"] = c; ok("... a call too", [on() isEqual:@"1,2"]);
    t.fireAt = 0; c.endedAt = 5; ok("a paused timer and a call that is over are not", [on() isEqual:@""]);
    gLASrcDirty[0] = YES; ok("what changed with the screen off is asked as ever, once", [on() isEqual:@"0"] && [on() isEqual:@""]);
    return bad; } }
EOM
fn() { awk -v h="$2" 'index($0, h) == 1 && !/;$/ {f=1} f {print} f && /^}/ {exit}' "$1"; }
go() { mkdir -p "$1"; for h in '- (void)pruneExpiredTombstonesAt:' '- (BOOL)isRequestSuppressed:' '- (void)markSectionCleared:'; do fn "$2" "$h"; done > "$1/model.inc"; fn "$3" 'static void DMLAScreenOn(void) {' > "$1/on.inc"; [ -f "$R/common/SteadyClock.h" ] && has=1 || has=0
  clang -fobjc-arc -Wall -Wno-unused-function -DHAS_STEADY=$has -framework Foundation -I"$1" -I"$R/common" -o "$1/t" "$W/t.m" || return 9; "$1/t"; }
M=$R/common/MacLockNotifModel.h; S=$R/statusbar/MSBDSystemMenus.m; go "$W/real" "$M" "$S" || bad=1; n=0
c() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; bad=1; fi; }
c "the charge helper and the quiet cable count by the clock that is not set back; its log has the wall clock" "[ \$(grep -c 'timeIntervalSince1970' $R/chargehelper/main.m) = 1 ] && [ \$(grep -c 'MSBDSteadyNow()' $R/chargehelper/main.m) = 15 ] && ! grep -q 'CFAbsoluteTimeGetCurrent' $R/statusbar/ChargeQuiet.x"
c "Audio Mixing's three seconds too, and Sleep Guard's minute starts over" "fn $S 'static void DMAudioSingleSourceUpdate(NSArray<NSString *> *playing, BOOL mixingJustChanged) {' | grep -qF 'CFTimeInterval now = CACurrentMediaTime();' && fn $R/macsettings/sshtoggled/SleepGuardDaemon.h 'static void SGPruneClears(' | grep -qF 'if (gSGStuckSince > now) gSGStuckSince = now;'"
c "another time zone: the bar's time and date are written again at once" "grep -A1 -F 'addObserverForName:NSSystemTimeZoneDidChangeNotification' $R/statusbar/MSBDCoreInit.x | grep -qF 'gDMLocaleGen++;' && grep -qF 'if (wantGen != gDMLocaleGen) formatter = nil;' $R/statusbar/MSBDBarLook.x && grep -qF 'wantGen = gDMLocaleGen; formatter = nil;' $R/statusbar/StatusBar.x"
c "an app installed or updated: what its Info.plist said is read again, and the Dock looks where it downloads" "grep -A6 -F 'addObserverForName:@\"SBInstalledApplicationsDidChangeNotification\"' $R/statusbar/MSBDCoreInit.x | grep -qF 'downloadsSourcesChanged' && [ \$(cat $R/statusbar/StatusBar.x $R/statusbar/MSBDWindowState.x $R/statusbar/MSBDNativeWindowFinder.m | grep -c 'if (!cache || gen != MSBDAppsGen()) { gen = MSBDAppsGen(); cache = \\[NSMutableDictionary dictionary\\]; }') = 4 ] && grep -qF '#define MSBD_DL_SOURCES_NOTIFY \"com.besiktasliseba.dockmagnification/downloadsSourcesChanged\"' $R/common/DownloadsStackStyle.h"
mtf() { n=$((n + 1)); local d="$W/m$n" a=$M b=$S; mkdir "$d"; if [ "$2" = M ]; then perl -0pe "$3" "$M" > "$d/S"; a=$d/S; cmp -s "$M" "$d/S"; else perl -0pe "$3" "$S" > "$d/S"; b=$d/S; cmp -s "$S" "$d/S"; fi && { echo "FAIL  '$1' changed nothing"; bad=1; return; }
  go "$d" "$a" "$b" > "$d/out" 2>&1; [ $? = 1 ] && echo "PASS  made to fail: $1 ($(grep -m1 '^FAIL' "$d/out" | cut -c7-90))" || { echo "FAIL  not noticed: $1"; head -4 "$d/out"; bad=1; }; }
if [ -z "$TREE" ]; then
mtf "a cleared app's new notifications are swallowed until the clock has caught up (up to 1.9.5.2)" M 's/ \|\| \[w\[1\] doubleValue\] > furthest//'
mtf "a timer's time left stands still in the sleep (up to 1.9.5.2)" S 's/        if \(it\.kind == kMSBDLATimer && it\.fireAt > 0\) gLASrcDirty\[kDMLASrcTimers\] = YES;\n        else if/        if/'
fi
[ $bad = 0 ] && echo "PASS  test-weekpasses" || echo "FAIL  test-weekpasses"; exit $bad
