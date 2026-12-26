#!/bin/bash
# FEATURE: external-display
# test-mswreplug.sh: Mac Switcher with Stage Manager: which records of windows on desktops are forgotten (closed windows), and when: not in the first 20 s after
# a display was connected, whose stages are not there yet (691: all its windows were forgotten as it was plugged in again), as not after a start. The real
# lines of DMMSWSMApply (statusbar/MSBDMacSwitcher.m) with the real MSWDispRecordFate (statusbar/MSWDisplays.h). Then made-to-fail copies.
cd "$(dirname "$0")" || exit 1
R=${TREE:-..}; W=$(mktemp -d) || exit 1; trap 'rm -rf "${W:?}"' EXIT; bad=0
cat > "$W/t.m" <<'EOM'
#import <Foundation/Foundation.h>
@interface DMMSWModel : NSObject { @public double connectedAt; } @property (nonatomic, strong) NSMutableArray<NSNumber *> *desks; @property (nonatomic, copy) NSString *key; @end
@implementation DMMSWModel @end
typedef double CFTimeIntervalT;
static double gMSWSMFirstTick, gNowT; static DMMSWModel *gMSWMain, *gMSWModel; static NSMutableDictionary<NSString *, DMMSWModel *> *gMSWModels;
static NSMutableDictionary<NSString *, NSNumber *> *gMSWWinDesk; static NSMutableDictionary *gMSWWinFrame, *gMSWWinShots, *gMSWSMWinScreen, *gMSWAsideDesk;
#include "fate.inc"
typedef enum { MSWSMRecordClosed, MSWSMRecordToApp } MSWSMRecordFate; static MSWSMRecordFate MSWSMRecordFateOf(NSString *k, BOOL per, NSSet *apps) { return MSWSMRecordClosed; }
static NSArray *gStages; static NSArray *DMSMRecentStages(void) { return gStages; }   // (a stage: @[its display's key, its windows])
static BOOL DMMSWStageHere(NSArray *al) { return [al[0] isEqual:gMSWModel.key]; } static NSArray *DMSMStageItemsMap(NSArray *al) { return al[1]; }
static NSString *DMSMItemKey(id i) { return i; } static NSString *DMSMKeyBundle(NSString *k) { return [k componentsSeparatedByString:@"|"][0]; } static BOOL DMSMKeyIsApp(NSString *k) { return ![k containsString:@"|"]; }
static NSString *DMSMKeyText(NSString *k) { return k; } static BOOL DMSMPerWindow(void) { return YES; } static void DMLog(NSString *s) {} static int gSaved; static void DMMSWSave(void) { gSaved++; }
static void apply(DMMSWModel *model) { gMSWModel = model; BOOL main = model == gMSWMain, dirty = NO; double now = gNowT;
#include "lines.inc"
}
static NSString *left(void) { return [[gMSWWinDesk.allKeys sortedArrayUsingSelector:@selector(compare:)] componentsJoinedByString:@" "]; }
static int bad; static void ok(NSString *w, BOOL y) { printf("%s  %s (%s)\n", y ? "PASS" : "FAIL", w.UTF8String, left().UTF8String); if (!y) bad = 1; }
static DMMSWModel *tv; static void fresh(double since) {
    gMSWMain = [DMMSWModel new]; gMSWMain.key = @"ipad"; gMSWMain.desks = [@[@1, @2] mutableCopy]; tv = [DMMSWModel new]; tv.key = @"tv"; tv.desks = [@[@1001, @1002] mutableCopy]; tv->connectedAt = 5000;
    gMSWModels = [@{@"tv": tv} mutableCopy]; gMSWSMFirstTick = 100; gNowT = 5000 + since;
    gMSWWinDesk = [@{@"notes|a": @1001, @"maps|b": @1002, @"tips|c": @1} mutableCopy]; gMSWWinFrame = [NSMutableDictionary dictionary]; gMSWWinShots = [NSMutableDictionary dictionary];
}
int main(void) { @autoreleasepool {
    NSArray *ipad = @[@"ipad", @[@"tips|c"]];
    fresh(0); gStages = @[ipad]; apply(tv); ok(@"plugged in again, its stages not there yet: every record stays", gMSWWinDesk.count == 3);
    fresh(30); gStages = @[ipad]; apply(tv); ok(@"... still none after half a minute: they stay", gMSWWinDesk.count == 3);
    fresh(30); gStages = @[ipad, @[@"tv", @[@"notes|a"]]]; apply(tv); ok(@"its stages are there and one window is not: closed, forgotten, as before", [left() isEqual:@"notes|a tips|c"]);
    fresh(5); gStages = @[ipad, @[@"tv", @[@"notes|a"]]]; apply(tv); ok(@"... not in its first 20 s", gMSWWinDesk.count == 3);
    fresh(30); gStages = @[@[@"ipad", @[@"tips|c", @"notes|a"]]]; apply(tv); ok(@"its last window went to the iPad: forgotten there, the other one stays", [left() isEqual:@"maps|b tips|c"]);
    fresh(30); gStages = @[@[@"ipad", @[@"other|x"]]]; apply(gMSWMain); ok(@"the iPad's own closed window: forgotten, as before; the display's are not its business", [left() isEqual:@"maps|b notes|a"]);
    fresh(0); gNowT = 110; tv->connectedAt = 0; gStages = @[@[@"ipad", @[@"other|x"]]]; apply(gMSWMain); ok(@"... not in the first 20 s after the start, as before", gMSWWinDesk.count == 3);
    return bad; } }
EOM
go() {   # $1: folder, $2: the source
  { echo 'static id MSWDispOwner(id desk, DMMSWModel *main, NSDictionary<NSString *, DMMSWModel *> *displays) { if ([main.desks containsObject:desk]) return main; for (NSString *k in displays) if ([displays[k].desks containsObject:desk]) return displays[k]; return nil; }'
    awk '/^typedef NS_ENUM\(int, MSWDispFate\)/ {p=1} p {print} p && /^}/ {exit}' "$R/statusbar/MSWDisplays.h"; } > "$1/fate.inc"
  awk '/^static void DMMSWSMApply\(void\) \{/ {f=1} f && /NSArray \*recent = DMSMRecentStages\(\);/ {p=1} f && /^}/ {exit} p {print}' "$2" > "$1/lines.inc"
  clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable -framework Foundation -I"$1" -o "$1/t" "$W/t.m" || return 9; "$1/t"; }
M="$R/statusbar/MSBDMacSwitcher.m"; mkdir "$W/real"; go "$W/real" "$M" || bad=1; n=0
mtf() { n=$((n + 1)); local d="$W/m$n"; mkdir "$d"; perl -0pe "$2" "$M" > "$d/M"; cmp -s "$M" "$d/M" && { echo "FAIL  '$1' changed nothing"; bad=1; return; }
  go "$d" "$d/M" > "$d/out" 2>&1; local r=$?; [ $r = 1 ] && echo "PASS  made to fail: $1 ($(grep -m1 '^FAIL' "$d/out" | cut -c7-80))" || { echo "FAIL  not noticed: $1 (rc $r)"; head -4 "$d/out"; bad=1; }; }
if [ -z "$TREE" ]; then
mtf "the 20 s count from SpringBoard's start only (up to 1.9.5.2)" 's/now - MAX\(gMSWSMFirstTick, main \? 0\.0 : model->connectedAt\) > 20\.0/now - gMSWSMFirstTick > 20.0/'
mtf "a display with no stage has lost them all" 's/if \(!main && !alive\.count\) \{ elsewhere/if (0) { elsewhere/'
mtf "a window that went to the iPad stays with the display" 's/\(elsewhere && !\[elsewhere containsObject:k\]\)/(elsewhere != nil)/'
fi
[ $bad = 0 ] && echo "PASS  test-mswreplug" || echo "FAIL  test-mswreplug"; exit $bad
