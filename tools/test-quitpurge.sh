#!/bin/bash
# test-quitpurge.sh -- Headless Mac C11, ASan/UBSan, ObjC switcher-model simulation, wiring, and mutation tests for QuitPurge.h.
set -euo pipefail
cd "$(dirname "$0")"
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-quitpurge.XXXXXX")
trap 'rm -rf "$W"' EXIT
python3 -I m08view.py ../statusbar > "$W/m08view.x" || { echo "FAIL  tools/m08view.py: the Stage Manager module as one text"; exit 1; }
python3 -I m07view.py ../statusbar > "$W/m07view.x" || { echo "FAIL  tools/m07view.py: the window core module as one text"; exit 1; }

cc -std=c11 -O2 -Wall -Wextra -Werror -o "$W/tqp" test-quitpurge.c
"$W/tqp"

ASAN_OPTIONS=detect_leaks=0 cc -std=c11 -O1 -g -fsanitize=address,undefined -fno-omit-frame-pointer -Wall -Wextra -Werror -o "$W/tqp-san" test-quitpurge.c
"$W/tqp-san" >/dev/null

# ObjC switcher model harness: simulates SBMainSwitcherViewController / SBMainSwitcherControllerCoordinator -deleteAppLayoutForDisplayItem:
# with a solo card {Safari} + a shared Stage Manager / Split View stage {Safari + Notes} + transitionDidEnd re-insertion
cat > "$W/model.m" <<'EOF'
#import <Foundation/Foundation.h>
#import <objc/message.h>
#import <objc/runtime.h>
#include "common/QuitPurge.h"

@interface QPItem : NSObject <NSCopying>
@property (nonatomic, copy) NSString *bundleIdentifier;
@property (nonatomic, copy) NSString *uid;
@end
@implementation QPItem
- (id)copyWithZone:(NSZone *)z { return self; }
- (BOOL)isEqual:(id)o { return [o isKindOfClass:[QPItem class]] && [((QPItem *)o).uid isEqualToString:self.uid]; }
- (NSUInteger)hash { return self.uid.hash; }
@end

@interface QPLayout : NSObject
@property (nonatomic, strong) NSMutableArray<QPItem *> *items;
- (NSArray *)allItems;
@end
@implementation QPLayout
- (NSArray *)allItems { return [self.items copy]; }
@end

@interface QPSwitcher : NSObject
@property (nonatomic, strong) NSMutableArray<QPLayout *> *layouts;
@property (nonatomic, strong) NSMutableArray<NSString *> *terminated;
- (NSArray *)recentAppLayouts;
- (BOOL)deleteAppLayoutForDisplayItem:(QPItem *)item;
- (void)layoutStateTransitionCoordinator:(id)coord transitionDidEndWithTransitionContext:(id)ctx;
@end
@implementation QPSwitcher
- (NSArray *)recentAppLayouts { return [self.layouts copy]; }
- (void)layoutStateTransitionCoordinator:(id)coord transitionDidEndWithTransitionContext:(id)ctx { (void)coord; (void)ctx; }
- (BOOL)deleteAppLayoutForDisplayItem:(QPItem *)item {
    BOOL changed = NO;
    for (QPLayout *al in [self.layouts copy]) {
        if (![al.items containsObject:item]) continue;
        [al.items removeObject:item];
        changed = YES;
        if (al.items.count == 0) [self.layouts removeObjectIdenticalTo:al];
    }
    if (changed) [self.terminated addObject:item.bundleIdentifier];
    return changed;
}
@end

int main(void) {
    @autoreleasepool {
        QPItem *saf1 = [QPItem new]; saf1.bundleIdentifier = @"com.apple.mobilesafari"; saf1.uid = @"saf-1";
        QPItem *saf2 = [QPItem new]; saf2.bundleIdentifier = @"com.apple.mobilesafari"; saf2.uid = @"saf-2";
        QPItem *notes = [QPItem new]; notes.bundleIdentifier = @"com.apple.mobilenotes"; notes.uid = @"notes-1";
        QPLayout *solo = [QPLayout new]; solo.items = [@[saf1] mutableCopy];
        QPLayout *shared = [QPLayout new]; shared.items = [@[saf2, notes] mutableCopy];
        QPSwitcher *sw = [QPSwitcher new];
        sw.layouts = [@[solo, shared] mutableCopy];
        sw.terminated = [NSMutableArray array];

        // Purge Safari per-SBDisplayItem: solo layout vanishes, shared layout trims to {Notes} without killing Notes!
        for (QPLayout *al in [sw.recentAppLayouts copy]) {
            for (QPItem *it in [al.allItems copy]) {
                if ([it.bundleIdentifier isEqualToString:@"com.apple.mobilesafari"]) [sw deleteAppLayoutForDisplayItem:it];
            }
        }
        if (sw.layouts.count != 1 || sw.layouts[0].allItems.count != 1) return 1;
        QPItem *rem = sw.layouts[0].allItems[0];
        if (![rem.bundleIdentifier isEqualToString:@"com.apple.mobilenotes"]) return 2;
        if ([sw.terminated containsObject:@"com.apple.mobilenotes"]) return 3;
        // Verify 64-bit ObjC encoding digit-stripping matches both transitionDidEnd ("v@:@@") and deleteAppLayoutForDisplayItem: ("B@:@"/"c@:@")
        Method mTrans = class_getInstanceMethod([QPSwitcher class], @selector(layoutStateTransitionCoordinator:transitionDidEndWithTransitionContext:));
        Method mDel = class_getInstanceMethod([QPSwitcher class], @selector(deleteAppLayoutForDisplayItem:));
        NSMutableString *bTrans = [NSMutableString string], *bDel = [NSMutableString string];
        for (const char *p = method_getTypeEncoding(mTrans); p && *p; p++) if (*p < '0' || *p > '9') [bTrans appendFormat:@"%c", *p];
        for (const char *p = method_getTypeEncoding(mDel); p && *p; p++) if (*p < '0' || *p > '9') [bDel appendFormat:@"%c", *p];
        if (![bTrans isEqualToString:@"v@:@@"]) return 4;
        if (!([bDel isEqualToString:@"B@:@"] || [bDel isEqualToString:@"c@:@"])) return 5;
        return 0;
    }
}
EOF
clang -O2 -fobjc-arc -Wall -Werror -I.. -framework Foundation -o "$W/model" "$W/model.m"
"$W/model"
echo "PASS  ObjC switcher model simulation: solo card deleted and shared stage trimmed to companion app without collateral kill"

# Site checks
msbd_m08_sb() {
  awk 'FNR==NR { if (/^\/\/ Intra-module forward declarations$/) {p=1; next} if (p && /^$/) {p=0; b=1; next} if (/^\/\/ ===== end Stage Manager module body =====$/) {b=0; next} if (b && /^\/\/ ==== SECTION: ([A-Za-z0-9_]+\.h) ====$/) {s=1; t=$0; sub(/^\/\/ ==== SECTION: /,"",t); sub(/ ====$/,"",t); body = body "#include \"" t "\"\n"; next} if (b && /^\/\/ ==== END SECTION: /) {s=0; next} if (p) proto = proto $0 "\n"; else if (b && !s) body = body $0 "\n"; next }
       /^#import "MSBDStageManager\.h"/ { print; printf "%s", proto; next }
       /^\/\/ ---- Stage Manager engine helpers \(tail\) ----$/ { printf "%s", body; print; next }
       { print }' <(python3 -I m08view.py "$1") "$1/StatusBar.x" > "$2"
}
mkdir -p "$W/sb-m08"; msbd_m08_sb ../statusbar "$W/sb-m08/StatusBar.x"; { awk 'index($0, "#include \"BarReveal.h\"") == 1 {exit} index($0, "static void DMAerialLockedNote(UIView *stage) {") == 1 {print "static BOOL DMAerialStageLocked(UIView *stage);"} index($0, "static void DMWindowLayout(NSString *name) {") == 1 {print "static void DMFitFullScreenBackFree(NSString *bundleID);"} {print}' "$W/sb-m08/StatusBar.x"; awk '/^\/\/ ==== SECTION: AerialHeld\.h ====$/{f=1} /^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} !s&&f{print} /^\/\/ ==== END SECTION: /{s=0}' ../statusbar/MSBDLegacyEngines.x; awk 'index($0, "#include \"BarReveal.h\"") == 1 {f=1} f{print}' "$W/sb-m08/StatusBar.x"; } > "$W/StatusBar-m09.x"; mkdir -p "$W/m07"; { cat "$W/StatusBar-m09.x"; [ ! -f "../statusbar/MSBDWindowCore.h" ] || awk '/\/\/ \(from StatusBar\.x: /' "../statusbar/MSBDWindowCore.h"; [ ! -f "$W/m07view.x" ] || awk '/^\/\/ \(forward declarations StatusBar\.x had for the code below\)$/{f=1} /^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} index($0, "static void DMAerialLockedNote(UIView *stage) {") == 1 {print "static BOOL DMAerialStageLocked(UIView *stage);   // (Aerial\x27s Lock Stage, read by name: with Aerial 5\x27s drag below)"} index($0, "static void DMWindowLayout(NSString *name) {") == 1 {print "static void DMFitFullScreenBackFree(NSString *bundleID);"} !s&&f{print} /^\/\/ ==== END SECTION: /{s=0}' "$W/m07view.x"; } > "$W/m07/StatusBar.x"; SB="$W/m07/StatusBar.x"
RS=../statusbar/MSBDMacSwitcher.m
MSW=../statusbar/MSBDMacSwitcher.m
AMD=../statusbar/MSBDSystemUtilities.m
[ -f "$AMD" ] || AMD=../statusbar/ActMonDock.h
FQM=../forcequitmenu/ForceQuitMenu.x

IR=../statusbar/MSBDInputRouter.x
grep -q 'DMQuitPurgeSwitcherItems(' "$SB" && grep -q 'DMSwitcherTransitionDidEndPurge' "$SB" && grep -q 'Quit %@' "$SB" && grep -q 'DMSpringBoardTakesCmdQPresses(' "$SB" && grep -q 'DMQuitCommandTabVisible(' "$IR"
! grep -q 'v40@0:8@16@24' "$SB" "$IR" && ! grep -q 'wantsPriorityOverSystemBehavior' "$SB" "$IR"
grep -q 'MABCmdQTakesKey(' ../appbridge/AppBridge.x
grep -q 'DMRStripForgetQuitApp(' "$RS"
grep -q 'DMMSWPurgeOpenTiles(' "$MSW"
grep -q 'DMQuitPurgeFromCmdTab(' "$AMD"
grep -q 'deleteAppLayoutForDisplayItem:' "$FQM" && grep -q 'FQMethodHasBareTypes(' "$FQM"
echo "PASS  site checks across StatusBar.x, AppBridge.x, RecentStrip.h, MacSwitcher.h, ActMonDock.h, and ForceQuitMenu.x"

# Site checks, 1.8.9.5 Relaunch: what a quit does to its app is the quit instance's own, and Relaunch is a whole quit, then an open
MM=../statusbar/MSBDSystemUtilities.m
[ -f "$MM" ] || MM=../statusbar/MemoryMenu.h
grep -q 'gQuitInstancePid\[bundleID\] = @(DMAppPid(bundleID));' "$SB"                               # the quit records its instance
grep -q '^    DMQuitNoteInstance(bundleID);' "$SB"                                                   # (in DMForceQuitBundle, once it goes ahead)
grep -A1 'static void DMPrewarmQuitClear(NSString \*bundleID) {' "$SB" | grep -q 'DMQuitOpenedAgain(bundleID);'   # an open ends the quit
grep -A1 'void (^removeLate)(void) = ^{' "$SB" | grep -q 'if (!DMQuitActsOn(bundleID))'            # a removal that runs later asks the rule:
grep -q '^    if (!DMSMAfterTVEmptyHolds(bundleID, removeLate)) remove();' "$SB"                        # the first one when it is held,
grep -q 'if (!DMSMAfterTVEmptyHolds(bundleID, removeLate)) removeLate();' "$SB"                     # and the second one, 0.6 s on
grep -q 'if (!MSBDQuitEndsAtOpen(quitPid.intValue, DMAppPid(bundleID))) return;' "$SB"              # an open ends the quit only for a later instance
! grep -q 'DMSMAfterTVEmptyHolds(bundleID, remove))' "$SB"                                         # (no unguarded removal is held or run later)
grep -q 'if (!DMQuitActsOn(b)) { \[gQuitPurgeUntil removeObjectForKey:b\];' "$SB"                     # the transition purge asks it too
[ "$(grep -c 'if (DMQuitActsOn(bid)) DMQuitPurgeSwitcherItems(' "$SB")" = 2 ]
grep -q 'return MSBDQuitActsOnApp(quitPid != nil, quitPid.intValue, DMAppPid(bundleID));' "$SB"
grep -A3 'void (^kill)(void) = ^{' "$SB" | grep -q 'if (!DMQuitActsOn(bundleID))'                   # the kill asks, before anything else
[ "$(grep -c 'DMQuitActsOn(' "$SB")" = 6 ]                                                          # (its definition + the five places that ask)
grep -B1 'static void DMPrewarmQuitClear(NSString \*bundleID) {' "$SB" | grep -qx '}'                # (test-switcherquit's copy needs the two functions next to each other)
grep -qE '(DMMemRelaunchTick|MSBDMemoryRelaunchTick)\(\);' "$SB" "$W/m08view.x"
[ "$(grep -c 'DMOpenApp(bid)' "$MM")" = 1 ]                                                         # Relaunch opens in one place only,
awk '/^static void DMMemRelaunchStep\(/ {f=1} f && /^    \[gMemRelaunchWaiting removeObjectForKey:bid\];$/ {w=NR} f && /^    DMOpenApp\(bid\);$/ {o=NR} f && /^[}]/ {exit} END {exit !(w && o > w)}' "$MM"   # after the ordered step,
grep -q 'MSBDRelaunchStep step = MSBDRelaunchNextStep(exitSeen || DMAppPid(bid) == 0, DMMemEngineWindowLeft(bid));' "$MM"
[ "$(grep -c 'DMMemRelaunchBegin(bid, ' "$MM")" = 2 ]                                               # from the menu's row and the page's action
echo "PASS  site checks (Relaunch): the quit's kill and removals ask MSBDQuitActsOnApp, an open ends the quit, Relaunch opens only through MSBDRelaunchNextStep"

# Made-to-fail mutation checks on QuitPurge.h
mtf() {
    local desc="$1" needle="$2" repl="$3"
    mkdir -p "$W/mut/common" "$W/mut/tools"
    cp test-quitpurge.c "$W/mut/tools/"
    python3 -I - ../common/QuitPurge.h "$W/mut/common/QuitPurge.h" "$needle" "$repl" <<'PY'
import sys
src, dst, old, new = sys.argv[1:5]
s = open(src).read()
assert old in s, f"missing: {old}"
open(dst, "w").write(s.replace(old, new, 1))
PY
    cc -std=c11 -O2 -Wall -Wextra -Werror -o "$W/mut/tqp" "$W/mut/tools/test-quitpurge.c"
    if "$W/mut/tqp" >/dev/null 2>&1; then
        echo "FAIL  mutant survived: $desc"
        exit 1
    fi
    echo "PASS  mutant killed: $desc"
}

mtf "minimize purges cards too" 'if (!isUserQuit) return d;' '(void)isUserQuit;'
mtf "foreground non-windowed skips going Home first" 'd.goHomeFirst = isForegroundNonWindowed;' 'd.goHomeFirst = false; (void)isForegroundNonWindowed;'
mtf "shared stage bails out even with per-item delete" 'd.usePerDisplayItemDelete = (matchingSoloLayouts > 0 || matchingSharedItems > 0);' 'd.usePerDisplayItemDelete = (matchingSharedItems == 0 && matchingSoloLayouts > 0);'
mtf "Control-Command-Q Lock Screen treated as Quit" '(modifierFlags & kMSBDQuitModMask) != kMSBDQuitModCommand' '!(modifierFlags & kMSBDQuitModCommand)'
mtf "VM and remote desktop viewers killed by Command-Q" 'if (MSBDQuitHasSubstrCI(bundleID, kRemoteAndVMTokens[i])) return true;' '(void)kRemoteAndVMTokens;'
mtf "Stock Status Bar or disabled MacStatusBar (state 0) swallows Command-Q in apps" 'return stateWord == kMSBDQuitStateListening;' 'return (stateWord & kMSBDQuitStateCustomYours) == 0;'
mtf "relaunch: Relaunch opens while the engine's old window is still there" 'if (engineWindowLeft) return MSBDRelaunchWaitsForWindow;' '(void)engineWindowLeft;'
mtf "relaunch: Relaunch opens while the old process still runs" 'if (!processEnded) return MSBDRelaunchWaitsForExit;' '(void)processEnded;'
mtf "relaunch: the quit acts although the app was opened again" 'if (!quitOpen) return false;' '(void)quitOpen;'
mtf "relaunch: the quit acts on a new process" 'return quitPid > 0 && pidNow == quitPid;' 'return true;'
mtf "relaunch: a starting process is taken for none" 'if (pidNow == 0 || quitPid < 0) return true;' 'if (pidNow <= 0 || quitPid < 0) return true;'
mtf "relaunch: the kill never ends the running app" 'return quitPid > 0 && pidNow == quitPid;' 'return false;'
mtf "relaunch: the quit leaves an app with no process alone (a plain Quit keeps its ghost card)" 'if (pidNow == 0 || quitPid < 0) return true;' 'if (quitPid < 0) return true;'
mtf "relaunch: an app that was only starting when it was quit is not ended" 'if (pidNow == 0 || quitPid < 0) return true;' 'if (pidNow == 0) return true;'
mtf "relaunch: an open ends the quit while the instance that was quit still runs (the kill never comes)" 'if (quitPid > 0) return pidNow != quitPid;' 'if (quitPid > 0) return true;'
mtf "relaunch: an open after the exit does not end the quit" 'if (pidNow == 0) return true;
    if (quitPid > 0) return pidNow != quitPid;' 'if (pidNow == 0) return false;
    if (quitPid > 0) return pidNow != quitPid;'

echo "test-quitpurge: ALL PASS"
