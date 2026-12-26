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
@property (nonatomic, strong) NSMutableSet<NSString *> *quit;
- (NSArray *)recentAppLayouts;
- (BOOL)deleteAppLayoutForDisplayItem:(QPItem *)item;
- (void)layoutStateTransitionCoordinator:(id)coord transitionDidEndWithTransitionContext:(id)ctx;
@end
@implementation QPSwitcher   // (a card goes as a whole and every app of it ends: seen on 16.7.7 with Split View, on 16.6 and 18.5 with a stage)
- (NSArray *)recentAppLayouts { return [self.layouts copy]; }
- (void)layoutStateTransitionCoordinator:(id)coord transitionDidEndWithTransitionContext:(id)ctx { (void)coord; (void)ctx; }
- (BOOL)deleteAppLayoutForDisplayItem:(QPItem *)item {
    BOOL changed = NO;
    for (QPLayout *al in [self.layouts copy]) {
        if (![al.items containsObject:item]) continue;
        for (QPItem *it in al.items) [self.terminated addObject:it.bundleIdentifier];
        [self.layouts removeObjectIdenticalTo:al]; changed = YES;
    }
    return changed;
}
@end

static void Purge(QPSwitcher *sw, NSString *app) {   // (as DMQuitPurgeSwitcherItems goes through the cards)
    if (!sw.quit) sw.quit = [NSMutableSet set];
    [sw.quit addObject:app];
    for (QPLayout *al in [sw.recentAppLayouts copy]) {
        int others = 0; for (QPItem *it in al.allItems) if (![it.bundleIdentifier isEqualToString:app] && MSBDQuitOtherCounts([sw.quit containsObject:it.bundleIdentifier], true, false)) others++;
        if (!MSBDQuitTakesFromCard(others)) continue;
        for (QPItem *it in [al.allItems copy]) if ([it.bundleIdentifier isEqualToString:app]) [sw deleteAppLayoutForDisplayItem:it];
    }
}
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

        // Windowing off: the solo card goes, Split View's card stays, and nobody but Safari ends
        QPSwitcher *split = [QPSwitcher new]; split.terminated = [NSMutableArray array];
        QPLayout *solo2 = [QPLayout new]; solo2.items = [@[saf1] mutableCopy];
        QPLayout *pair = [QPLayout new]; pair.items = [@[saf2, notes] mutableCopy];
        split.layouts = [@[solo2, pair] mutableCopy];
        Purge(split, @"com.apple.mobilesafari");
        if (split.layouts.count != 1 || split.layouts[0] != pair || pair.items.count != 2) return 6;
        if ([split.terminated containsObject:@"com.apple.mobilenotes"]) return 7;
        Purge(split, @"com.apple.mobilenotes");   // (the other app quit too, Force Quit All: the card goes)
        if (split.layouts.count != 0) return 8;

        // A stage: once Safari's window has left it by its own Close only its solo card goes; while the window is still in it, nothing of the stage does
        [shared.items removeObject:saf2];
        Purge(sw, @"com.apple.mobilesafari");
        if (sw.layouts.count != 1 || sw.layouts[0] != shared || shared.items.count != 1) return 1;
        if (![shared.items[0].bundleIdentifier isEqualToString:@"com.apple.mobilenotes"]) return 2;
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
sed 's/MSBDQuitTakesFromCard(others)/(others >= 0)/' "$W/model.m" > "$W/model-old.m"
clang -O2 -fobjc-arc -Wall -Werror -I.. -framework Foundation -o "$W/model-old" "$W/model-old.m"
r=0; "$W/model-old" || r=$?; [ $r = 6 ] || { echo "FAIL  the model without the card rule passes (rc $r)"; exit 1; }
echo "PASS  ObjC switcher model simulation: a card of its own deleted, a card with another app (a stage, Split View) left alone (without the rule it ends both apps)"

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

# Site checks: Command-Q in Split View quits the app in use and leaves the other one
grep -q 'SBApplication \*app = MSBDQuitAppInUse(DMActiveApp());' "$IR" && grep -q 'DMQuitAppIsExcluded(MSBDQuitAppInUse(DMActiveApp()))' "$IR" && [ "$(grep -c 'if (DMQuitIPadKeepsCmdQ()) ' "$IR")" = 2 ]
grep -q 'MSBDQuitPurgePlan(true, true, fgNonWin, half, 1, 0)' "$SB"
grep -q 'if (half && afterHome && MSBDStage_DMCloseHalf(bundleID)) { DMQuitAfterHalf(\[bundleID copy\], kMSBDQuitHalfLooks, afterHome); return YES; }' "$SB"
grep -q 'if (!MSBDQuitTakesFromCard(others)) continue;' "$SB"
grep -q 'id vc = bundleID.length ? DMTopAffordanceOfApp(bundleID) : nil;' ../statusbar/MSBDStageManager.x
grep -q '^    if (DMSMEngine() || DMSMStageManagerOnNow()) return out;$' "$SB"   # (with Aerial, Zetsu and MilkyWay4 the apps under their windows: test-splitquit)
grep -q 'MSBDQuitKeysAppFirst(false, (int)on.count, keys.length && \[on containsObject:keys\])' "$SB"
grep -q 'MSBDQuitOtherCounts(DMQuitActsOn(b), DMAppPid(b) != 0, \[gAppsEndedByQuit containsObject:b\] || \[gAppsEndedInCrash containsObject:b\])) others++;' "$SB"
[ "$(grep -c '^    for (NSString \*bid in stale) DMQuitPurgeSwitcherItems(sw, bid);$' "$SB")" = 1 ]      # the stale-card clean-up goes card by card too,
[ "$(grep -v '^ *//' ../statusbar/MSBDForceQuit.x | grep -c '_deleteAppLayoutsMatchingBundleIdentifier:')" = 2 ]   # by name only a quit deletes, where there is no other way (its two lines)
grep -q 'MSBDQuitSlideOverParked(((long long (\*)(id, SEL))objc_msgSend)(state, fc));' "$SB" && grep -q "for (NSString \*name in parked ? @\[@\"appLayout\"\] : @\[@\"appLayout\", @\"floatingAppLayout\"\])" "$SB"
echo "PASS  site checks (Split View): the app with the keyboard is quit, no Home while another app is on the screen; no card with another live app is deleted by the clean-up; a Slide Over app put away is not on the screen"
AMH=../statusbar/MSBDAppMenusHost.x
grep -q '^        BOOL padBar = !otherBar && !DMExternalScreenOf(btn);$' "$AMH" && grep -q '^        if (DM_EXT15 && MSBExt15IsTVView(btn)) padBar = NO;' "$AMH"
grep -q '^        SBApplication \*quitApp = padBar ? MSBDQuitAppInUse(app) ?: app : app;$' "$AMH"
grep -A2 'SBApplication \*quitApp = padBar' "$AMH" | grep -q 'quitApp == app ? name :' && grep -A2 'SBApplication \*quitApp = padBar' "$AMH" | grep -q 'DMForceQuit(quitApp); })\];'
echo "PASS  site checks (the app's menu): on the iPad's own bar its Quit row names and quits the app Command-Q quits"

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
[ "$(grep -c 'DMQuitActsOn(' "$SB")" = 8 ]                                                          # (its definition + the seven places that ask)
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
    cp test-quitpurge.c "$W/mut/tools/"; cp ../common/CommandKey.h "$W/mut/common/"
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
mtf "foreground non-windowed skips going Home first" 'd.goHomeFirst = isForegroundNonWindowed && !othersOnScreen;' 'd.goHomeFirst = false; (void)isForegroundNonWindowed; (void)othersOnScreen;'
mtf "Split View: Home takes the other app away" 'isForegroundNonWindowed && !othersOnScreen;' 'isForegroundNonWindowed; (void)othersOnScreen;'
mtf "Split View: the first half is quit, whichever is used" 'return !windowEngine && appsOnScreen > 1 && keysAppOnScreen;' '(void)windowEngine; (void)appsOnScreen; (void)keysAppOnScreen; return false;'
mtf "Split View: an app that is not on the screen is quit" 'appsOnScreen > 1 && keysAppOnScreen' '((void)keysAppOnScreen, appsOnScreen > 1)'
mtf "Split View: the process ends first, and both apps leave the screen" 'return !windowed && appsOnScreen > 1 && appOnScreen;' '(void)windowed; (void)appsOnScreen; (void)appOnScreen; return false;'
mtf "Split View: a quit in the background closes a half" 'appsOnScreen > 1 && appOnScreen;' '((void)appOnScreen, appsOnScreen > 1);'
mtf "Split View: the kill does not wait for the half" 'return appOnScreen && looksLeft > 0;' '(void)appOnScreen; (void)looksLeft; return false;'
mtf "Split View: the other app's card is taken away with it" 'return othersInCard <= 0;' '(void)othersInCard; return true;'
mtf "Split View: the card stays although both apps were quit" 'return othersInCard <= 0;' '(void)othersInCard; return false;'
mtf "Split View: an app ended for memory does not count, its card goes" 'return !quitOpen && (running || !endedByQuitOrCrash);' '(void)endedByQuitOrCrash; return !quitOpen && running;'
mtf "Split View: an app that was quit or crashed keeps the card for ever" 'return !quitOpen && (running || !endedByQuitOrCrash);' '(void)running; (void)endedByQuitOrCrash; return !quitOpen;'
mtf "Split View: an app whose quit is open still counts" 'return !quitOpen && (running' 'return (quitOpen || true) && (running'
mtf "a Slide Over app put away counts as on the screen" 'return floatingConfiguration == 3 || floatingConfiguration == 4;' '(void)floatingConfiguration; return false;'
mtf "a Slide Over app on the screen counts as put away" 'return floatingConfiguration == 3 || floatingConfiguration == 4;' 'return floatingConfiguration >= 1;'
mtf "shared stage bails out even with per-item delete" 'd.usePerDisplayItemDelete = (matchingSoloLayouts > 0 || matchingSharedItems > 0);' 'd.usePerDisplayItemDelete = (matchingSharedItems == 0 && matchingSoloLayouts > 0);'
mtf "Command-A on a French keyboard quits (770: the key's place alone)" 'return MSBDCommandKey(keyCode, charsIgnoreMods) == kMSBDQuitHIDQ;' '(void)charsIgnoreMods; return keyCode == kMSBDQuitHIDQ;'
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
