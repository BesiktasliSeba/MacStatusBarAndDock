#!/bin/bash
# FEATURE: external-display
# test-newdisplay.sh: a display that is new to the iPad gets its Resolution row the first time it is plugged in (691): what iPadOS offers it was read before the
# registry had it, and never again. The real DMMoreSpaceRead (statusbar/MSBDDisplayRegistry.m) on stand-ins; and three checks of the lines beside it (a mode that
# changes while it is connected, the bar's edge that grows with it, a second display of the same make). Then a made-to-fail copy.
cd "$(dirname "$0")" || exit 1
R=${TREE:-..}; D=$R/statusbar/MSBDDisplayRegistry.m; W=$(mktemp -d) || exit 1; P=com.besiktasliseba.msbdtest.newdisplay.$$; bad=0
trap 'rm -rf "${W:?}"; for f in "$HOME/Library/Preferences/$P".*.plist; do [ -f "$f" ] && { defaults delete "$(basename "$f" .plist)" >/dev/null 2>&1; rm -f "$f"; }; done' EXIT
cat > "$W/t.m" <<'EOM'
#import <Foundation/Foundation.h>
#include <notify.h>
#include "DisplayScale.h"
#define MSBD_DISP_INFO_SUFFIX "/info"
#define MSBD_DISP_NOTIFY "com.besiktasliseba.test.newdisplay.note"
static double gNow; static NSMutableArray *gLater; static void later(double s, dispatch_block_t b) { [gLater addObject:@[@(gNow + s), [b copy]]]; }
#define dispatch_after(w, q, b) later((double)(w) / 1e9, b)
#define dispatch_time(b, n) (n)
static void run(double s) { double end = gNow + s; for (;;) { NSArray *n = nil; for (NSArray *e in gLater) if ([e[0] doubleValue] <= end && (!n || [e[0] doubleValue] < [n[0] doubleValue])) n = e; if (!n) break; [gLater removeObjectIdenticalTo:n]; gNow = [n[0] doubleValue]; ((dispatch_block_t)n[1])(); } gNow = end; }
static BOOL DMMoreSpaceOn(void) { return YES; } static int gReads; static NSArray *gThere; static NSMutableDictionary *gStore; static void DMLog(NSString *s) {}
static void DMMoreSpaceInfos(void (^b)(NSArray *, id)) { gReads++; b(gThere, nil); } static NSString *DMMoreSpaceKeyOf(id i) { return i[@"key"]; }
static NSDictionary *MSBDDispStoreAll(void) { return gStore; } static NSDictionary *MSBDDispStoreInfo(NSDictionary *all, NSString *d) { return all[d]; }
static unsigned long long DMDispGetUnsigned(id o, const char *k) { return [o[@(k)] unsignedLongLongValue]; } static id MSBDDispGet(id o, const char *k) { return o[@(k)]; } static NSString *MSBDDispStr(id v) { return v; } static id DMMoreSpaceMake(unsigned long long m, int s, long long o) { return nil; }
static void DMMoreSpaceReadBack(void) {} typedef void (^DMMoreSpaceThen)(BOOL, BOOL, unsigned long long, int); static NSMutableDictionary<NSString *, NSDictionary *> *gDMMoreSpaceStartReverts; static NSMutableSet<NSString *> *gDMMoreSpaceStartTrying;
static BOOL gHere; static int gScale; static BOOL DMMoreSpaceDropRecord(NSString *d, long at) { return at != 0; } static void DMMoreSpaceApply(NSString *d, int want, BOOL r, DMMoreSpaceThen then) { int was = gScale; if (gHere) gScale = want; then(gHere, gHere, 7, was); }
static NSMutableArray *gRows; static void seen(NSString *k) { [gRows addObject:k]; }
#define CFPreferencesSetValue(k, v, d, u, h) seen((__bridge NSString *)(k))
#define CFPreferencesSynchronize(d, u, h) (void)0
#define MSBD_DISP_DOMAIN DOM
#include "cut.inc"
// ---- the display's Display Settings panel holds SpringBoard's keys (681)
@interface Host : NSObject @property (copy) NSString *bundleIdentifier; @end @implementation Host @end
static Host *gFront; static Host *DMActiveApp(void) { return gFront; } static BOOL gCover; static BOOL DMCoverSheetShown(void) { return gCover; } static BOOL DMHardwareKeyboardAttached(void) { return YES; }
static id gDMDispPanel, gDMDispPanelWindow, gDMDispPanelLock; static BOOL gDMDispPanelKeys; static int gHeld; static id DMSpringBoardFocusLock(id w, NSString *why) { gHeld++; return @"lock"; } static void MSBDFocusUnlock(id l) { gHeld--; }
#include "keys.inc"
static int bad; static void ok(const char *w, BOOL y) { printf("%s  %s\n", y ? "PASS" : "FAIL", w); if (!y) bad = 1; }
int main(void) { @autoreleasepool {
    gLater = [NSMutableArray array]; gRows = [NSMutableArray array]; gStore = [NSMutableDictionary dictionary]; NSDictionary *tv = @{@"key": @"u-new", @"supportedScales": @7, @"displayModeSettings": @{@"scale": @1}};
    gThere = @[tv]; DMMoreSpaceRead(@"a display connected"); ok("not in the registry yet: nothing to write into", !gRows.count); gNow += 0.1; gStore[@"u-new"] = @{@"name": @"TV"}; run(3); ok("... the registry has it a moment later: read again, it gets its choices", [gRows isEqual:@[@"u-new/info"]] && gReads == 2 && !gLater.count);
    gReads = 0; [gRows removeAllObjects]; gStore = [NSMutableDictionary dictionary]; DMMoreSpaceRead(@"x"); run(60); ok("never in the registry: three looks more, then no more", gReads == 4 && !gLater.count);
    gReads = 0; gStore[@"u-new"] = @{@"name": @"TV"}; DMMoreSpaceRead(@"x"); run(60); ok("known already: one look, as before", gReads == 1); gStore = [NSMutableDictionary dictionary]; gReads = 0; DMMoreSpaceRead(@"another one"); run(60); ok("... and the next new one has its looks again", gReads == 4);
    gDMMoreSpaceStartReverts = [NSMutableDictionary dictionary]; gScale = 3; long old = (long)time(NULL) - 3600; gDMMoreSpaceStartReverts[@"d"] = @{@"old": @1, @"at": @(old), @"gone": @YES};
    DMMoreSpaceStartRevert(@"another display connected"); ok("unplugged before its question was answered: still waiting while another display connects", gScale == 3 && gDMMoreSpaceStartReverts.count == 1);
    gHere = YES; DMMoreSpaceStartRevert(@"a display connected"); ok("... plugged in an hour later: its old resolution, not the one nobody had kept", gScale == 1 && !gDMMoreSpaceStartReverts.count);
    gScale = 3; gDMMoreSpaceStartReverts[@"d"] = @{@"old": @1, @"at": @(old)}; DMMoreSpaceStartRevert(@"x"); ok("a change from before a restart, an hour old: left alone, as before", gScale == 3 && !gDMMoreSpaceStartReverts.count);
    gDMDispPanel = gDMDispPanelWindow = @"panel"; gFront = [Host new]; gFront.bundleIdentifier = @"a.first"; DMDispPanelKeys(YES, @"opened"); DMDispPanelKeysFollow(); DMDispPanelKeysFollow(); ok("Display Settings on the display: it has the keys while the same app stays in front", gHeld == 1 && gDMDispPanelKeys);
    gFront.bundleIdentifier = @"b.second"; DMDispPanelKeysFollow(); ok("... an app comes to the front by Command-Tab, with no click: it gets the keys (681)", !gHeld && !gDMDispPanelKeys);
    DMDispPanelKeys(YES, @"a click in it"); DMDispPanelKeysFollow(); ok("... a click in the panel over that app: the panel has them again, and keeps them", gHeld == 1);
    gFront = nil; DMDispPanelKeysFollow(); ok("... no app in front (the desktop): kept", gHeld == 1); gCover = YES; DMDispPanelKeysFollow(); ok("... the Lock Screen comes down: given back, the passcode is not typed into it", !gHeld);
    return bad; } }
EOM
go() { awk '/^static void DMMoreSpace(Read|StartRevert)\(NSString \*why\) \{/ {f=1} f {print} f && /^}/ {f=0}' "$2" > "$1/cut.inc"; awk '/^static NSString \*gDMDispPanelFront;/ {print} /^static void DMDispPanelKeys(Follow)?\((BOOL take, NSString \*why|void)\) \{/ {f=1} f {print} f && /^}/ {f=0}' "$2" > "$1/keys.inc"; clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-value -Wno-unused-variable -DDOM="\"$P.$3\"" -framework Foundation -I"$1" -I"$R/common" -o "$1/t" "$W/t.m" || return 9; "$1/t"; }
mkdir "$W/real" "$W/m"; go "$W/real" "$D" r || bad=1
c() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; bad=1; fi; }
c "a mode that changes while the display stays connected: the registry reads it again" "grep -F 'addObserverForName:UIScreenModeDidChangeNotification' $R/statusbar/DisplayPrefs.h | grep -qF 'n.object != [UIScreen mainScreen]) DMDispScheduleUpdate(@\"a display'"
c "the edge that brings a display's hidden bar grows with the display" "awk '/^static void DMAutoHideTVStrip\\(BOOL on\\) \\{/ {f=1} f {print} f && /^}/ {exit}' $R/statusbar/MSBDBarAutoHide.x | grep -q '^        strip.autoresizingMask = UIViewAutoresizingFlexibleWidth;'"
c "a second display of the same make is another one for its turn too" "grep -qF 'isEqual:fp] && !MSBDDispEdidOther(k.UTF8String, d.UTF8String)) { one = d; n++; }' $R/statusbar/TVTurn.h"
if [ -z "$TREE" ]; then
  sed 's/^        else if (again++ < 3) dispatch_after.*$//' "$D" > "$W/m/D"; cmp -s "$D" "$W/m/D" && { echo "FAIL  the copy did not change"; bad=1; }
  mkdir "$W/m2"; sed 's/^    else if (front\.length && !\[front isEqualToString:gDMDispPanelFront\]) .*$//' "$D" > "$W/m2/D"; cmp -s "$D" "$W/m2/D" && { echo "FAIL  the second copy did not change"; bad=1; }
  go "$W/m2" "$W/m2/D" m2 2>/dev/null | grep -q '^FAIL  \.\.\. an app comes to the front by Command-Tab' && echo "PASS  made to fail: the keys kept until a click (up to 1.9.5.2)" || { echo "FAIL  not noticed: the keys kept until a click"; bad=1; }
  go "$W/m" "$W/m/D" m 2>/dev/null | grep -q '^FAIL  \.\.\. the registry has it' && echo "PASS  made to fail: read once (up to 1.9.5.2)" || { echo "FAIL  not noticed: read once"; bad=1; }
fi
[ $bad = 0 ] && echo "PASS  test-newdisplay" || echo "FAIL  test-newdisplay"; exit $bad
