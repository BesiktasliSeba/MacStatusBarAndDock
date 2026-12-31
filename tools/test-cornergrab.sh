#!/bin/bash
# FEATURE: corner-drag-window
# test-cornergrab.sh -- Mac test for "Drag a Corner into a Window" (1.8.9.11, 225 / 225e; common/CornerGrab.h, statusbar/MSBDWindowState.x section CornerGrab.h).
# 1. the pure C11 rules (zones, the no-hold move-threshold / commit state machine, system-gesture failure-requirement rules, live and final rects): -std=c11 -O2 -Wall -Wextra -Werror -Wpedantic
# 2. the same under AddressSanitizer + UndefinedBehaviorSanitizer
# 3. compiled Objective-C snapshot test of MSBGroupedRowSentence + MSBComposeGroupFooters over Resources/Windows.plist across Aerial, Zetsu, MilkyWay4, Stage Manager and None
# 4. the wiring in the source: ONE hold switch, Settings row + updated footer sentence (no em dashes, no "we"), live reload on windowEngine change, pref read,
#    crash map target + section/symbol rules, feature marker, nothing at rest (no timer, no display link, no tick, no hold timer), _UISystemGestureManager registration,
#    system gestures required to wait for ours to fail, Stage Manager left to Apple's own corner drag, and on-demand DMOnScreenKeyboardHeight()
# 5. made-to-fail copies of the rules (each must make step 1 fail)
set -u
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
pass=0; fail=0
ok() { pass=$((pass+1)); echo "PASS  $1"; }
no() { fail=$((fail+1)); echo "FAIL  $1"; }
check() { if eval "$2" >/dev/null 2>&1; then ok "$1"; else no "$1"; fi; }

H=../common/CornerGrab.h
X=../statusbar/MSBDWindowState.x
LE=../statusbar/MSBDLegacyEngines.x
CI=../statusbar/MSBDCoreInit.x
OP=../common/OwnPageRows.h
PL=../statusbar/macstatusbarprefs/Resources/Windows.plist
RL=../statusbar/macstatusbarprefs/MSBRootListController.m
CM=crashmap-rules.txt
CFL="-std=c11 -O2 -Wall -Wextra -Werror -Wpedantic"

# 1 + 2
if xcrun clang $CFL -I"$W/h" -I../common test-cornergrab.c -o "$W/t" 2>"$W/cc.txt" && "$W/t" > "$W/run.txt" 2>&1; then ok "rules: $(tail -1 "$W/run.txt")"; else no "rules"; cat "$W/cc.txt" "$W/run.txt" 2>/dev/null | head -20; fi
if xcrun clang -std=c11 -O1 -g -fsanitize=address,undefined -fno-sanitize-recover=all -I../common test-cornergrab.c -o "$W/ta" 2>"$W/cca.txt" && "$W/ta" > "$W/runa.txt" 2>&1; then ok "rules under ASan + UBSan"; else no "rules under ASan + UBSan"; head -20 "$W/cca.txt" "$W/runa.txt"; fi

# 3: compiled snapshot test of MSBGroupedRowSentence + MSBComposeGroupFooters over Resources/Windows.plist for every engine
{
  cat <<'OBJC_HEAD'
#import <Foundation/Foundation.h>
#import "Texts.h"
typedef NSInteger PSCellType;
enum { PSGroupCell = 0, PSSwitchCell = 6 };
@interface PSSpecifier : NSObject
@property (nonatomic, copy) NSString *identifier;
@property (nonatomic, assign) PSCellType cellType;
@property (nonatomic, strong) NSMutableDictionary *props;
- (id)propertyForKey:(NSString *)k;
- (void)setProperty:(id)v forKey:(NSString *)k;
- (void)removePropertyForKey:(NSString *)k;
@end
@implementation PSSpecifier
- (instancetype)init { if ((self = [super init])) _props = [NSMutableDictionary dictionary]; return self; }
- (id)propertyForKey:(NSString *)k { return _props[k]; }
- (void)setProperty:(id)v forKey:(NSString *)k { if (v) _props[k] = v; else [_props removeObjectForKey:k]; }
- (void)removePropertyForKey:(NSString *)k { [_props removeObjectForKey:k]; }
@end
#import "../common/OwnPageRows.h"
OBJC_HEAD
  awk '!p && index($0, "static NSString *MSBGroupedRowSentence(NSString *rowKey) {") == 1 {p=1} p {print} p && /^}/ {exit}' "$RL"
  awk '!p && index($0, "static NSMutableArray *MSBComposeGroupFooters(NSArray *specs) {") == 1 {p=1} p {print} p && /^}/ {exit}' "$RL"
  cat <<'OBJC_MAIN'
int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc < 2) return 2;
        NSDictionary *plist = [NSDictionary dictionaryWithContentsOfFile:@(argv[1])];
        NSArray *items = plist[@"items"];
        NSString *sent = MSBGroupedRowSentence(@"cornerDragToWindow");
        if (!sent.length || ![sent hasPrefix:@"Drag a Corner into a Window: "] || ![sent hasSuffix:@"."]
            || ![sent containsString:@"window"] || ![sent containsString:@"Screenshot, Quick Note or going Home"]
            || [sent containsString:@"hold"] || [sent containsString:@"\u2014"] || [sent containsString:@"\u2013"]
            || [sent.lowercaseString containsString:@" we "] || [[sent componentsSeparatedByString:@". "] count] > 2) {
            fprintf(stderr, "bad footer sentence: %s\n", sent.UTF8String);
            return 1;
        }
        NSString *engines[] = {@"aerial", @"zetsu", @"milkyway", @"stagemanager", @"none"};
        BOOL wantShown[] = {YES, YES, YES, NO, NO};
        for (int e = 0; e < 5; e++) {
            MSBDOwnPages st = {0};
            st.barLine = YES;
            st.engineWorks = ![engines[e] isEqualToString:@"none"];
            st.stageManagerEngine = [engines[e] isEqualToString:@"stagemanager"];
            st.milkyWayEngine = [engines[e] isEqualToString:@"milkyway"];
            NSMutableArray<PSSpecifier *> *specs = [NSMutableArray array];
            NSString *curGroup = nil; BOOL curStock = NO;
            for (NSDictionary *it in items) {
                BOOL isGroup = [it[@"cell"] isEqualToString:@"PSGroupCell"];
                if (isGroup) { curGroup = it[@"id"]; curStock = [it[@"stockHides"] boolValue]; }
                else if (MSBDOwnRowHidden(st, @"MAC_WINDOWS", curGroup, curStock, it[@"key"], it[@"id"], NO)) continue;
                PSSpecifier *sp = [PSSpecifier new];
                sp.cellType = isGroup ? PSGroupCell : PSSwitchCell;
                sp.identifier = it[@"id"];
                if (it[@"key"]) [sp setProperty:it[@"key"] forKey:@"key"];
                if (it[@"footerText"]) [sp setProperty:it[@"footerText"] forKey:@"footerText"];
                [specs addObject:sp];
            }
            NSArray<PSSpecifier *> *composed = MSBComposeGroupFooters(specs);
            BOOL rowPresent = NO; NSString *wbFooter = nil;
            for (PSSpecifier *sp in composed) {
                if ([sp.identifier isEqualToString:kMSBDWindowBehaviorGroupID]) wbFooter = [sp propertyForKey:@"footerText"];
                if ([sp.identifier isEqualToString:kMSBDCornerGrabRowID]) rowPresent = YES;
            }
            BOOL footerHas = wbFooter && [wbFooter containsString:sent];
            if (rowPresent != wantShown[e] || footerHas != wantShown[e]) {
                fprintf(stderr, "engine %s mismatch: rowPresent=%d footerHas=%d want=%d\n", engines[e].UTF8String, rowPresent, footerHas, wantShown[e]);
                return 1;
            }
        }
        return 0;
    }
}
OBJC_MAIN
} > "$W/snap.m"
if xcrun clang -fobjc-arc -Wall -Wextra -Werror -Wno-unused-function -I../common -framework Foundation "$W/snap.m" -o "$W/snap" 2>"$W/snapcc.txt" && "$W/snap" "$PL" >"$W/snaprun.txt" 2>&1; then
  ok "225e snapshot: MSBGroupedRowSentence + MSBComposeGroupFooters across aerial, zetsu, milkyway, stagemanager and none"
else
  no "225e snapshot: MSBGroupedRowSentence + MSBComposeGroupFooters"
  cat "$W/snapcc.txt" "$W/snaprun.txt" 2>/dev/null | head -20
fi

# 4: source wiring
SEC="$W/section.x"
awk '/^\/\/ ==== SECTION: CornerGrab\.h ====$/{f=1} f{print} /^\/\/ ==== END SECTION: CornerGrab\.h ====$/{exit}' "$X" > "$SEC"
check "the section is in MSBDWindowState.x" "[ \$(wc -l < '$SEC') -gt 100 ]"
check "the hold: ONE switch, MSBD_CORNER_GRAB_SHIPPED 1 in common/CornerGrab.h only" \
  "grep -q '^#define MSBD_CORNER_GRAB_SHIPPED 1\$' $H && [ \$(grep -rl 'define MSBD_CORNER_GRAB_SHIPPED' ../statusbar ../common | wc -l) = 1 ]"
check "the recognizer is attached only while the switch is on, the hold is 1, and the engine is NOT Stage Manager (ADD 3)" \
  "grep -q 'BOOL want = DMCornerGrabWantNow();' '$SEC' && grep -q 'MSBDCornerGrabShouldAttach(gCornerGrabOn, MSBD_CORNER_GRAB_SHIPPED, MSBDWin_DMWindowingEnabled(),' '$SEC' && grep -q 'DMSMEngine(), MSBDStage_DMSMEnginePicked(),' '$SEC'"
check "Settings: the row, default off, its key the rules' key" \
  "python3 -I -c \"import plistlib,sys; d=plistlib.load(open('$PL','rb')); r=[i for i in d['items'] if i.get('key')=='cornerDragToWindow']; sys.exit(0 if len(r)==1 and r[0].get('default') is False and r[0].get('cell')=='PSSwitchCell' and r[0].get('PostNotification')=='com.besiktasliseba.macstatusbar/prefsChanged' else 1)\" && grep -q '#define MSBD_CORNER_GRAB_KEY \"cornerDragToWindow\"' $H"
check "Settings: the row sits in the Window Behavior group" \
  "python3 -I -c \"import plistlib,sys; it=plistlib.load(open('$PL','rb'))['items']; i=[n for n,x in enumerate(it) if x.get('key')=='cornerDragToWindow'][0]; g=[x for x in it[:i] if x.get('cell')=='PSGroupCell'][-1]; sys.exit(0 if g.get('id')=='WINDOW_BEHAVIOR_GROUP' else 1)\""
check "Settings: identical ADD 3 + 237 S9 plain Screenshot, Quick Note or going Home sentence in MSBRootListController.m and Windows.plist (no hold, no em dash, no we)" \
  "grep -qF '@\"cornerDragToWindow\": TX(@\"Drag a Corner into a Window: drag a full-screen app'\''s bottom corner inward to turn it into a window. While on, swipes that start in those corners do this instead of Screenshot, Quick Note or going Home.\")' $RL && grep -qF \"Drag a Corner into a Window: drag a full-screen app's bottom corner inward to turn it into a window. While on, swipes that start in those corners do this instead of Screenshot, Quick Note or going Home.\" $PL"
check "SpringBoard reads the key, off unless switched on" \
  "grep -q 'CFPreferencesCopyValue(CFSTR(\"cornerDragToWindow\")' $CI && grep -A3 'CFSTR(\"cornerDragToWindow\")' $CI | grep -q 'DMCornerGrabApply(cg);' && grep -B2 'CFSTR(\"cornerDragToWindow\")' $CI | grep -q 'BOOL cg = NO;'"
check "crash map: the switch is a target and the section is mapped to it" \
  "grep -q '^target cornerDragToWindow pref com.besiktasliseba.macstatusbar cornerDragToWindow 0 0 ' $CM && grep -q '^sec MacStatusBarCore .*CornerGrab.* cornerDragToWindow\$' $CM"
check "crash map: no other section header inside the section (it would end the mapping)" \
  "[ \$(grep -c -E '^//\\s?(====|----)' '$SEC') = 2 ]"
check "the feature marker is there" "grep -q 'DM_FEATURE_MARK(\"corner-drag-window\")' '$SEC'"
check "nothing at rest: no timer, no display link, no tick, and no hold timer (dm_holdDone / kMSBDCornerGrabHold gone)" \
  "! grep -q -E 'NSTimer|CADisplayLink|scheduledTimer|DMTick|dispatch_source|dm_holdDone|kMSBDCornerGrabHold' '$SEC' $H"
check "the recognizer is registered in one place, with iPadOS's system gestures manager (never added to a window or a view by us)" \
  "[ \$(grep -c 'addGestureRecognizer:toDisplayWithIdentity:), g, display);' '$SEC') = 1 ] && ! grep -q -E '\\[[A-Za-z_.]+ addGestureRecognizer:' '$SEC'"
check "the recognizer's handler never reads .view.window (the touch's own window first: an app's touch has no view)" "! grep -q -E '\\.view\\.window|self\\.view\\.window' '$SEC'"
check "the manager is UIKit's _UISystemGestureManager, every selector asked first, the display the one whose system gestures window it is (225a1-F1, 225b)" \
  "grep -q 'objc_getClass(\"_UISystemGestureManager\")' '$SEC' && grep -q 'respondsToSelector:@selector(removeGestureRecognizer:fromDisplayWithIdentity:)' '$SEC' && grep -q 'objc_msgSend)(m, win, display) == w)' '$SEC' && grep -q 'mgr = DMCGGestureManager(w, &display, &dispMgr);' '$SEC'"
check "no manager: not attached anywhere, said in the log (no silent attach that sees nothing)" "grep -q 'if (!mgr || !display) {' '$SEC' && grep -q 'system gestures manager of the iPad.s screen was not found' '$SEC'"
check "the on: line names the manager, the view and the window (a device row shows where)" "grep -q 'watching the bottom corners of full-screen apps (dragged inward, replacing iPadOS.s corner swipes), registered with %@; on %@%@ in %@' '$SEC' && grep -q 'if (MSBDCornerGrabIsHostClass(class_getName(k))) return YES;' '$SEC'"
check "once begun the finger is no longer the app's (cancelsTouchesInView YES, as iPadOS's own system gestures)" "grep -q 'g.cancelsTouchesInView = YES;' '$SEC' && ! grep -q 'cancelsTouchesInView = NO' '$SEC'"
check "off: taken back from the manager (and from any view it is on), every reference let go" "grep -q 'objc_msgSend)(gCornerGrabMgr, @selector(removeGestureRecognizer:fromDisplayWithIdentity:), rec, gCornerGrabDisplay);' '$SEC' && grep -q 'gCornerGrabRec = nil; gCornerGrabHost = nil; gCornerGrabMgr = nil; gCornerGrabDisplay = nil; gCornerGrabDisplayMgr = nil;' '$SEC' && grep -B3 'the recognizer left iPadOS.s system gestures' '$SEC' | grep -q 'DMCGUnregister();'"
check "the Stage Manager engine never attaches our recognizer and keeps its own corner drag & corner swipes (ADD 3)" \
  "grep -q 'if (DMSMEngine() ||' '$SEC' && grep -q 'DMCornerGrabSync();' ../statusbar/MSBDWindowCore.x"
check "ADD 2 Stage Manager animation parity: live _UIPortalView, DMWPPlane + PBUISnapshotReplicaView backdrop, UIViewPropertyAnimator + UISpringTimingParameters + 120 Hz ProMotion" \
  "grep -q 'objc_getClass(\"_UIPortalView\")' '$SEC' && grep -q 'MSBDWallpaperDesktopPictureView()' '$SEC' && grep -q 'PBUISnapshotReplicaView' '$SEC' && grep -q 'UISpringTimingParameters' '$SEC' && grep -q 'UIViewPropertyAnimator' '$SEC' && grep -q 'CASpringAnimation' '$SEC' && grep -q 'CAFrameRateRangeMake(80, 120, 120)' '$SEC' && grep -q 'MSBDCornerGrabCornerRadius(' '$SEC'"
check "225e immediate overtake: Began fires directly from touchesMoved: on kMSBDGrabActBegin, and system gestures require ours to fail (subclass + delegate)" \
  "[ \$(grep -c 'self.state = UIGestureRecognizerStateBegan' '$SEC') = 1 ] && grep -B12 'self.state = UIGestureRecognizerStateBegan' '$SEC' | grep -q 'if (a == kMSBDGrabActBegin)' && grep -q 'shouldBeRequiredToFailByGestureRecognizer:' '$SEC' && grep -q 'gestureRecognizer:(UIGestureRecognizer \\*)g shouldBeRequiredToFailByGestureRecognizer:' '$SEC' && grep -q 'MSBDCornerGrabMustFailBefore(' '$SEC' && grep -q '_internalGestures' '$SEC'"
check "the let-go goes the green light's way with the frame asked for, and the ask is always taken back" \
  "grep -q 'gWindowLayoutFrameAsked = YES;' '$SEC' && grep -q '@finally { gWindowLayoutFrameAsked = NO;' '$SEC' && grep -q 'CGRect target = gWindowLayoutFrameAsked ? gWindowLayoutAskedFrame : DMLayoutFrame(name);' $X"

check "the hand-over: DMSendToWindow (Zetsu, MilkyWay4) shows no cover of its own while the corner drag's picture covers the screen" \
  "[ \$(awk '/^MSBD_WINDOW_CORE_SHARED void DMSendToWindow\\(NSString \\*bundleID\\) \\{/{f=1} f&&/^}/{exit} f' $X | grep -c 'if (ownCover) DMCoverShow();') = 2 ] && grep -q 'BOOL ownCover = !gWindowLayoutFrameAsked;' $X"
check "225-R1: Zetsu commit wait accepts an adopted UIWindow stage (UIWindow.window is nil)" \
  "grep -q 'BOOL isWin = \\[st isKindOfClass:\\[UIWindow class\\]\\];' '$SEC' && grep -q 'objc_getAssociatedObject(st, kZetsuAdoptedKey)' '$SEC' && grep -q 'MSBDCornerGrabHandOffReady(' '$SEC' && grep -q 'MSBDCornerGrabStageReady(' $H"
check "225-R2: Aerial skips DMStageCoverPrepare during corner-drag commit and preserves Aerial 5's 1.5 s edge hold" \
  "grep -qF 'if (!gWindowLayoutFrameAsked) DMStageCoverPrepare(YES);' $X && grep -A4 'DM_FEATURE_MARK(\"aerial-asked-place-no-cover\")' $LE | grep -qF 'if (gAerialFlavor == 5 && !DMTestFlag(\"/tmp/msb-a5-nohold\")) DMA5HoldStageAt(stage, askedAt, CACurrentMediaTime() + 1.5);'"
check "225-R3: DMCGEligible guards Mac Switcher, Control Center, Spotlight, App Library, menus, Guided Access, front engine windows and front native windows" \
  "grep -q 'MSBDCornerGrabBlockedByOverlay(DMScreenOnAndUnlocked(), DMSwitcherVisible(), DMCoverSheetShown(), gMSWOpen,' '$SEC' && grep -q 'DMControlCenterActive(), DMSpotlightShown(), DMLibraryVisible(), gMenuWindow && !gMenuWindow.hidden, gDockMenuOpen)' '$SEC' && grep -q 'DMGARefuses(@\"corner drag\")' '$SEC' && grep -q 'MSBDCornerGrabWindowLayerInFront(DMDesiredWindowLevel())' '$SEC' && grep -q 'for (DMNativeWindow \\*nw in gNativeWindows)' '$SEC'"
check "225-R4: DMCGCommit and DMWindowLayout read DMFrontApp() (never DMActiveApp(), which prefers floating windows)" \
  "! grep -q 'DMActiveApp()' '$SEC' && grep -qF 'SBApplication *app = gWindowLayoutFrameAsked ? DMFrontApp() : DMActiveApp();' $X"
check "225-R5: kMSBDGrabActBegin re-checks DMCGStillEligible(), touches and commit check rotation, overlay checks host alpha, unregister tears down active state" \
  "grep -q 'if (!DMCGStillEligible())' '$SEC' && [ \$(grep -c 'MSBDCornerGrabScreenRotated(&gCG,' '$SEC') -ge 4 ] && [ \$(grep -c 'MSBDCornerGrabHostReady(' '$SEC') = 1 ] && grep -q 'MSBDCornerGrabReset(&gCG); gCGBundle = nil; \\[gCGHint removeFromSuperview\\]; gCGHint = nil; DMCGOverlayEnd(0.0);' '$SEC'"
check "237 B1: DMCGOverlayBegin synchronously ends any live or fading MSBDCornerGrabOverlay before stopping animators, and 30 s safety checks mine.superview" \
  "grep -A6 'static BOOL DMCGOverlayBegin(void)' '$SEC' | grep -q 'if (gCGOverlay) DMCGOverlayEnd(0.0);' && grep -A9 'static BOOL DMCGOverlayBegin(void)' '$SEC' | grep -q 'isEqualToString:@\"MSBDCornerGrabOverlay\"' && grep -q 'if (!mine.superview) return;' '$SEC' && grep -q '\\[mine removeFromSuperview\\];' '$SEC'"
check "237 B2: SBCornerFingerPanGestureRecognizer -_shouldBegin refuses corner swipes via MSBDCornerGrabShouldBlockCornerSwipe when active, and is mapped to cornerDragToWindow" \
  "grep -q '%group MSBDCornerGrabHooks' '$SEC' && grep -q '%hook SBCornerFingerPanGestureRecognizer' '$SEC' && grep -q 'DMCGShouldBlockSystemCornerSwipe(' '$SEC' && grep -q 'MSBDCornerGrabShouldBlockCornerSwipe(' '$SEC' && grep -q '%init(MSBDCornerGrabHooks);' '$SEC' && grep -q 'MSBDCornerGrabHooks' $CM"
check "237 S1..S8: inward direction gate, Split View / Slide Over guard, deferred post-settle commit re-check + live portal throughout spring, replicant content check, no layer-copy promotion, extra touches owned while grabbed, 12 pt radius + 24 pt title-bar picture placement" \
  "grep -q 'MSBDCornerGrabInwardStart(' $H && grep -q 'DMCGSceneEligible(' '$SEC' && grep -q 'MSBDCornerGrabSceneCoversScreen(' '$SEC' && grep -q 'MSBDCornerGrabCornerCoveredByOtherScene(' '$SEC' && grep -F -A14 'layoutDelay * NSEC_PER_SEC' '$SEC' | grep -q 'MSBDCornerGrabCanCommit(' && grep -F -A18 'layoutDelay * NSEC_PER_SEC' '$SEC' | grep -q 'DMCGFreezeLivePortal();' && grep -q 'DMCGReplicantHasContent(' '$SEC' && ! grep -q 'DMCGPromoteLayerAnimations120Hz' '$SEC' && ! grep -q 'ignoreTouch:t forEvent:event' '$SEC' && grep -q '#define kMSBDCornerGrabWindowRadius    12.0' $H && grep -q 'MSBDCornerGrabPicturePlacement(' '$SEC'"
check "259: centred uniform-fit picture placement during drag + scene-committed zero-black-flash hand-off wired to FBScene completion and live CALayerHost contextId" \
  "grep -q 'pic.layer.anchorPoint = CGPointMake(0.5, 0.5);' '$SEC' && grep -q 'setAllowsBackdropGroups:' '$SEC' && grep -q 'kCAFilterTrilinear' '$SEC' && grep -q 'DMCGViewHasLiveContextLayerHost(' '$SEC' && grep -q 'contextId' '$SEC' && grep -q 'MSBDCornerGrabHandOffReady(' '$SEC' && grep -q 'MSBDCornerGrabSceneCompletion(' '$SEC' && [ \$(grep -c 'MSBDCornerGrabSceneCompletion(' ../statusbar/MSBDWindowCore.x) -ge 5 ]"
WC=../statusbar/MSBDWindowCore.x
r1_wire() {   # 259-R1: DMSetSceneFrame's plain send never wraps the corner drag's completion (that sent it past our FBScene settings chain); the three-argument hook adds it after the chain
  ! grep -q 'picDone = MSBDCornerGrabSceneCompletion(' "$1" &&
  [ "$(awk '/^MSBD_WINDOW_CORE_SHARED BOOL DMSetSceneFrame\(id scene, CGRect frame\) \{/{f=1} f&&/^}/{exit} f' "$1" | grep -c 'MSBDCornerGrabSceneCompletion(')" = 2 ] &&
  awk '/^MSBD_WINDOW_CORE_SHARED BOOL DMSetSceneFrame\(id scene, CGRect frame\) \{/{f=1} f&&/^}/{exit} f' "$1" | grep -qF 'else _logos_orig$_ungrouped$FBScene$updateSettings$withTransitionContext$((FBScene *)scene, NSSelectorFromString(@"updateSettings:withTransitionContext:"), mutable, context);' &&
  awk '/- \(void\)updateSettings:\(id\)settings withTransitionContext:\(id\)context completion:\(id\)completion \{/{f=1} f&&/^}/{exit} f' "$1" |
    awk '/settings = DMBarSizeAerialWindowSettings\(self, settings\);/{a=NR} /settings = DMPortraitWindowSettings\(self, settings\);/{p=NR} /settings = DMZetsuFlexSettings\(self, settings\);/{z=NR} /if \(!gCGForwardingCompletion\) completion = MSBDCornerGrabSceneCompletion\(self, settings, completion\);/{c=NR} /%orig\(settings, context, completion\);/{o=NR} END{exit !(a && p && z && c && o && z < c && p < c && a < c && c < o)}'
}
check "259-R1: DMSetSceneFrame's plain path keeps the whole FBScene settings chain while a corner drag waits (hand-off completion added in the 3-arg hook after the chain)" "r1_wire $WC"
sed 's/^\(            id picDone = gA5PicStages.count ? DMA5PicCompletion(scene, mutable, nil) : nil;.*\)$/\1\
            picDone = MSBDCornerGrabSceneCompletion(scene, mutable, picDone);/' "$WC" > "$W/wc-r1.x"
if cmp -s "$WC" "$W/wc-r1.x"; then no "mtf 259-R1 wiring: the mutation did not apply"; elif r1_wire "$W/wc-r1.x"; then no "mtf 259-R1 wiring: the check did not catch the plain-path wrap"; else ok "mtf 259-R1 wiring: plain-path wrap caught"; fi
sed 's/^    if (!gCGForwardingCompletion) completion = MSBDCornerGrabSceneCompletion(self, settings, completion);$//' "$WC" > "$W/wc-r1b.x"
if cmp -s "$WC" "$W/wc-r1b.x"; then no "mtf 259-R1 wiring: the hook mutation did not apply"; elif r1_wire "$W/wc-r1b.x"; then no "mtf 259-R1 wiring: the check did not catch the missing hook wrap"; else ok "mtf 259-R1 wiring: missing hook wrap caught"; fi
c_wire() {   # 259c: the frozen still is a real bitmap of the scene (FrontBoard's capture), made before DMWindowLayout re-hosts the scene; the replica only as the fallback
  local fz bm cm
  fz=$(awk '/^static void DMCGFreezeLivePortal\(void\) \{/{f=1} f&&/^}/{exit} f' "$1")
  bm=$(awk '/^static UIView \*DMCGSceneBitmapInHost\(/{f=1} f&&/^}/{exit} f' "$1")
  cm=$(awk '/^static void DMCGCommit\(void\) \{/{f=1} f&&/^}/{exit} f' "$1")
  printf '%s\n' "$fz" | awk '/bitmap = \(fsv && host\) \? DMCGSceneBitmapInHost\(gCGBundle, fsv, host, gCGPicture, &how\) : nil;/{b=NR} /\} else if \(!gCGStillView\) \{/{e=NR} /DMCGSceneReplicantInHost\(/{r=NR} /gCGStillView = bitmap; gCGStillIsBitmap = YES;/{s=NR} END{exit !(b && e && r && s && b < s && s < e && e < r)}' &&
  printf '%s\n' "$fz" | grep -q 'if (gCGPicture && !gCGStillIsBitmap) {' &&
  printf '%s\n' "$bm" | grep -q 'createSnapshotWithContext:' && printf '%s\n' "$bm" | grep -q 'NSSelectorFromString(@"capture")' &&
  printf '%s\n' "$bm" | grep -q 'MSBDCornerGrabStillGeometry(iw, ih, hb.width, hb.height, vb.width, vb.height)' &&
  printf '%s\n' "$bm" | grep -q 'still.layer.contents = contents;' && ! printf '%s\n' "$bm" | grep -q 'snapshotViewAfterScreenUpdates' &&
  printf '%s\n' "$cm" | awk '/DMCGFreezeLivePortal\(\);/{f=NR} /DMWindowLayout\(@"corner drag"\);/{l=NR} END{exit !(f && l && f < l)}' &&
  grep -q 'gCGStillView = nil; gCGTitleBar = nil; gCGRim = nil; gCGShowTitleBar = NO; gCGStillIsBitmap = NO;' "$1"
}
check "259c: the frozen still is a real bitmap of the scene (FBScene capture laid as its layer host), made before DMWindowLayout re-hosts the scene; the replica only as the fallback" "c_wire '$SEC'"
perl -0pe 's/        else bitmap = \(fsv && host\) \? DMCGSceneBitmapInHost\(gCGBundle, fsv, host, gCGPicture, &how\) : nil;\n//' "$SEC" > "$W/sec-c1.x"
if cmp -s "$SEC" "$W/sec-c1.x"; then no "mtf 259c: the bitmap mutation did not apply"; elif c_wire "$W/sec-c1.x"; then no "mtf 259c: the check did not catch a freeze without the bitmap (replica again)"; else ok "mtf 259c: a freeze back to the replica caught"; fi
perl -0pe 's/(        \[CATransaction begin\]; \[CATransaction setDisableActions:YES\];\n        DMCGFreezeLivePortal\(\);\n        \[CATransaction commit\];\n)(.*?)(        \@try \{ DMWindowLayout\(\@"corner drag"\); \} \@finally \{[^\n]*\n)/$2$3$1/s' "$SEC" > "$W/sec-c2.x"
if cmp -s "$SEC" "$W/sec-c2.x"; then no "mtf 259c: the order mutation did not apply"; elif c_wire "$W/sec-c2.x"; then no "mtf 259c: the check did not catch a still taken after the re-host"; else ok "mtf 259c: a still taken after the re-host caught"; fi
h_wire() {   # 259c: the engine's windows held under the card's window from the re-host (before DMWindowLayout) until the hand-off's fade has ended
  local cm en dl
  cm=$(awk '/^static void DMCGCommit\(void\) \{/{f=1} f&&/^}/{exit} f' "$1")
  en=$(awk '/^static void DMCGOverlayEnd\(NSTimeInterval fade\) \{/{f=1} f&&/^}/{exit} f' "$1")
  dl=$(awk '/^static CGFloat DMDesiredWindowLevel\(void\) \{/{f=1} f&&/^}/{exit} f' "$2")
  printf '%s\n' "$cm" | awk '/DMCGFreezeLivePortal\(\);/{f=NR} /DMCGHoldWindows\(box\.window, @"the re-host"\);/{h=NR} /DMWindowLayout\(@"corner drag"\);/{l=NR} END{exit !(f && h && l && f < h && h < l)}' &&
  printf '%s\n' "$cm" | grep -q 'else if (MSBDCornerGrabHoldWindowsUnderCard(layerInFront ? 1 : 0, ' &&
  printf '%s\n' "$cm" | grep -q 'if (sw && sw.windowLevel > gCGHoldCardLevel - 0.25) {' &&
  printf '%s\n' "$en" | awk '/\[ov removeFromSuperview\];/{r=NR} /if \(gCGHoldGen == holdGen\) DMCGReleaseWindows\(@"the card has faded"\);/{c=NR} END{exit !(r && c && r < c)}' &&
  printf '%s\n' "$en" | grep -q 'if (!ov) { DMCGReleaseAllPortals(); DMCGReleaseWindows(@"no card"); return; }' &&
  printf '%s\n' "$en" | grep -q 'if (fade <= 0.0) { DMCGReleaseAllPortals(); \[ov removeFromSuperview\]; DMCGReleaseWindows(@"the card is gone"); return; }' &&
  grep -q '^MSBD_INTERNAL CGFloat MSBDCornerGrabWindowsHeldUnder(void) { return gCGHoldOn ? gCGHoldCardLevel : (CGFloat)NAN; }' "$1" &&
  printf '%s\n' "$dl" | awk '/if \(host\) return MAX\(kMilkyWayBackLevel, MIN\(kMilkyWayFrontLevel, host\.windowLevel - 0\.5\)\);/{m=NR} /CGFloat card = MSBDCornerGrabWindowsHeldUnder\(\);/{c=NR} /if \(isfinite\(card\)\) return MAX\(kMilkyWayBackLevel, MIN\(kMilkyWayFrontLevel, card - 0\.5\)\);/{r=NR} /return kMilkyWayFrontLevel;/{f=NR} END{exit !(m && c && r && f && m < c && c < r && r < f)}'
}
check "259c: the engine's windows are held just under the card's window from before DMWindowLayout until the hand-off's fade has ended (released on every end), and DMDesiredWindowLevel honours it" "h_wire '$X' '$LE'"
perl -0pe 's/        else if \(MSBDCornerGrabHoldWindowsUnderCard\(layerInFront \? 1 : 0, [^\n]*\n//' "$X" > "$W/x-h1.x"
if cmp -s "$X" "$W/x-h1.x"; then no "mtf 259c hold: the mutation did not apply"; elif h_wire "$W/x-h1.x" "$LE"; then no "mtf 259c hold: the check did not catch a commit that never holds the windows"; else ok "mtf 259c hold: a commit without the hold caught"; fi
perl -0pe 's/        \[ov removeFromSuperview\];\n        if \(gCGHoldGen == holdGen\) DMCGReleaseWindows\(\@"the card has faded"\);\n/        [ov removeFromSuperview];\n/' "$X" > "$W/x-h2.x"
if cmp -s "$X" "$W/x-h2.x"; then no "mtf 259c hold: the release mutation did not apply"; elif h_wire "$W/x-h2.x" "$LE"; then no "mtf 259c hold: the check did not catch windows left held after the fade"; else ok "mtf 259c hold: windows never released after the fade caught"; fi
perl -0pe 's/        if \(isfinite\(card\)\) return MAX\(kMilkyWayBackLevel, MIN\(kMilkyWayFrontLevel, card - 0\.5\)\);\n//' "$LE" > "$W/le-h3.x"
if cmp -s "$LE" "$W/le-h3.x"; then no "mtf 259c hold: the level mutation did not apply"; elif h_wire "$X" "$W/le-h3.x"; then no "mtf 259c hold: the check did not catch DMDesiredWindowLevel ignoring the hold"; else ok "mtf 259c hold: a window level that ignores the hold caught"; fi
g_wire() {   # 259c: going into a window, the Home transaction's context-less background request keeps the app's window scene in the foreground
  local kf
  kf=$(awk '/^MSBD_WINDOW_CORE_SHARED id DMKeepGoingWindowForeground\(id scene, id settings, id context\) \{/{f=1} f&&/^}/{exit} f' "$1")
  printf '%s\n' "$kf" | grep -q 'CACurrentMediaTime() > gGoingWindowUntil || context || !settings || DMSettingsForeground(settings)) return settings;' &&
  printf '%s\n' "$kf" | grep -q 'if (!stage || !DMStageIsLiveWindow(stage) || DMStageMinimized(stage) || \[objc_getAssociatedObject(stage, kStageClosingKey) boolValue\]) return settings;' &&
  printf '%s\n' "$kf" | grep -q 'if (!DMSceneAlive(scene) || !DMSceneIsStageScene(scene, gGoingWindowBundle)) return settings;' &&
  grep -q 'gGoingWindowUntil = CACurrentMediaTime() + 3.0;' "$1" &&
  awk '/^ *DMGoingWindowStart\(bundleID\);/{g=NR} /DMAerialTrigger\(bundleID, target\);/{if (g && !t) t=NR} END{exit !(g && t && t == g + 1)}' "$1" &&
  awk '/settings = DMKeepGoingFullForeground\(self, settings, context\);/{f=NR} /settings = DMKeepGoingWindowForeground\(self, settings, context\);/{if (f && f == NR - 1) n++} END{exit !(n == 2)}' "$2"
}
check "259c: going into a window (green or corner drag, Aerial), the Home transaction's context-less background request keeps the app's live window scene in the foreground for 3 s (both scene hooks)" "g_wire '$X' '$WC'"
perl -0pe 's/\n *DMGoingWindowStart\(bundleID\);[^\n]*//' "$X" > "$W/x-g1.x"
if cmp -s "$X" "$W/x-g1.x"; then no "mtf 259c going-window: the mutation did not apply"; elif g_wire "$W/x-g1.x" "$WC"; then no "mtf 259c going-window: the check did not catch a window open that never arms the guard"; else ok "mtf 259c going-window: an unarmed guard caught"; fi
perl -0pe 's/\n    settings = DMKeepGoingWindowForeground\(self, settings, context\);[^\n]*//' "$WC" > "$W/wc-g2.x"
if cmp -s "$WC" "$W/wc-g2.x"; then no "mtf 259c going-window: the hook mutation did not apply"; elif g_wire "$X" "$W/wc-g2.x"; then no "mtf 259c going-window: the check did not catch a hook without the guard"; else ok "mtf 259c going-window: a hook without the guard caught"; fi
perl -0pe 's/gGoingWindowUntil \|\| context \|\| !settings/gGoingWindowUntil || !settings/' "$X" > "$W/x-g3.x"
if cmp -s "$X" "$W/x-g3.x"; then no "mtf 259c going-window: the context mutation did not apply"; elif g_wire "$W/x-g3.x" "$WC"; then no "mtf 259c going-window: the check did not catch a guard that also overrides SpringBoard's own (context) requests"; else ok "mtf 259c going-window: a guard over context requests caught"; fi
s_wire() {   # 259c: the hand-off's readiness reads the on-screen opacity of our veils and of the window's whole chain, through the pure rule
  local ins
  ins=$(awk '/^static void DMCGInspectStageReadiness\(/{f=1} f&&/^}/{exit} f' "$1")
  printf '%s\n' "$ins" | grep -qF 'if (aid.length && [aid hasPrefix:@"MSBVeil-"]) veilShown = MAX(veilShown, DMCGShownOpacity(v));' &&
  printf '%s\n' "$ins" | grep -qF 'for (UIView *u = st; u; u = u.superview) { shown *= DMCGShownOpacity(u); model *= u.hidden ? 0.0 : (double)u.layer.opacity; }' &&
  printf '%s\n' "$ins" | grep -qF 'veilClear = MSBDCornerGrabOnScreenClear(veilShown, shown, model) != 0;' &&
  ! printf '%s\n' "$ins" | grep -qF 'v.alpha > 0.01) veilClear = NO;' &&
  awk '/^static double DMCGShownOpacity\(UIView \*v\) \{/{f=1} f&&/^}/{exit} f' "$1" | grep -qF 'return (double)(pl ? pl.opacity : l.opacity);'
}
check "259c: the hand-off waits until no veil of ours shows on screen and the window's on-screen opacity (whole chain) equals the model's: no fade still running" "s_wire '$X'"
perl -0pe 's/\n *if \(aid\.length && \[aid hasPrefix:\@"MSBVeil-"\]\) veilShown = MAX\(veilShown, DMCGShownOpacity\(v\)\);/\n            if (aid.length \&\& [aid hasPrefix:\@"MSBVeil-"] \&\& !v.hidden \&\& v.alpha > 0.01) veilClear = NO;/' "$X" > "$W/x-s1.x"
if cmp -s "$X" "$W/x-s1.x"; then no "mtf 259c on-screen: the veil mutation did not apply"; elif s_wire "$W/x-s1.x"; then no "mtf 259c on-screen: the check did not catch a veil read by its model alpha"; else ok "mtf 259c on-screen: a veil read by its model alpha caught"; fi
perl -0pe 's/return \(double\)\(pl \? pl\.opacity : l\.opacity\);/return (double)l.opacity;/' "$X" > "$W/x-s2.x"
if cmp -s "$X" "$W/x-s2.x"; then no "mtf 259c on-screen: the presentation mutation did not apply"; elif s_wire "$W/x-s2.x"; then no "mtf 259c on-screen: the check did not catch an opacity read from the model layer"; else ok "mtf 259c on-screen: an opacity read from the model layer caught"; fi
check "225-R6: Settings and Spotlight hide CORNER_DRAG_WINDOW on Stage Manager and no-engine, and CrashMap maps trampoline + helpers before MSBDWin_ catch-all" \
  "grep -qF '#define kMSBDCornerGrabRowID @\"CORNER_DRAG_WINDOW\"' $OP && grep -qF 'if ([ident isEqualToString:kMSBDCornerGrabRowID] && (!s.engineWorks || s.stageManagerEngine)) return YES;' $OP && [ \$(grep -cF 'if ([sp.identifier isEqualToString:kMSBDCornerGrabRowID]) continue;' $RL) = 2 ] && awk '/MSBDWin_DMCornerGrabApply.*MSBDCornerGrab.*cornerDragToWindow/{a=NR} /\\^\\(\\?!\\.\\*\\\\\\.cold\\\\\\.\\\\d\\+\\$\\)_\\*MSBDWin\\(Core\\)\\?_ transparent/{b=NR} END{exit !(a && b && a < b)}' $CM"
check "225-R7: corner drag measures on-screen keyboard height on demand via DMOnScreenKeyboardHeight() (never stale gSoftKeyboardH when 0 floating windows are open)" \
  "! grep -q 'gSoftKeyboardH' '$SEC' && [ \$(grep -c 'DMOnScreenKeyboardHeight() >= 100.0' '$SEC') = 2 ] && grep -q 'MSBD_WINDOW_CORE_SHARED CGFloat DMOnScreenKeyboardHeight(void)' ../statusbar/MSBDWindowCore.x && grep -q 'gSoftKeyboardH = 0.0; gKbBarOnly = NO; gOwnBarUnderFloor = NO; return;' ../statusbar/MSBDWindowCore.x"

# 5: made-to-fail copies of the rules
mtf() {   # $1 name, $2 perl substitution on CornerGrab.h
  mkdir -p "$W/m"; perl -pe "$2" "$H" > "$W/m/CornerGrab.h"
  if cmp -s "$H" "$W/m/CornerGrab.h"; then no "mtf $1: the mutation did not apply"; return; fi
  if xcrun clang $CFL -I"$W/m" test-cornergrab.c -o "$W/mt" 2>/dev/null && "$W/mt" >/dev/null 2>&1; then no "mtf $1: the test did not catch it"; else ok "mtf $1 caught"; fi
}
mtf "225e: zero move threshold (a plain tap with tiny roll is stolen from the app)" 's/#define kMSBDCornerGrabStart    6\.0/#define kMSBDCornerGrabStart    0.0/'
mtf "225e: huge move threshold (a corner drag fails to start immediately)" 's/#define kMSBDCornerGrabStart    6\.0/#define kMSBDCornerGrabStart    80.0/'
mtf "225e: system corner swipes not required to wait for ours to fail" 's/return activeOnEngine && !isSelf/return 0 && activeOnEngine && !isSelf/'
mtf "225e: __UISystemGestureManager _internalGestures forced to wait for ours" 's/&& !isInternalManagerGesture//'
mtf "225e: hover or Pencil-only recognizers forced to wait for ours" 's/&& !isHover && takesDirectTouch//'
mtf "ADD 3: Stage Manager allowed to attach our recognizer" 's/\|\| smEngine \|\| smPicked//'
mtf "ADD 2: display corner radius ignored at full screen" 's/if \(!isfinite\(ramp\) \|\| ramp <= 0\.0\) return displayRadius;/if (!isfinite(ramp) || ramp <= 0.0) return 0.0;/'
mtf "ADD 2: spring stiffness ignores response" 's/return w0 \* w0;/return 100.0;/'
mtf "ADD 2: stationary pause before lift fails to reset throw velocity" 's/dt >= kMSBDCornerGrabPauseReset/dt >= 999.0/'
mtf "commit always" 's/>= kMSBDCornerGrabCommit\)/>= -1.0)/'
mtf "the zone across the bottom (the Home indicator)" 's/if \(x <= kMSBDCornerGrabZone\) return kMSBDCornerBottomLeft;/if (x <= screenW \/ 2) return kMSBDCornerBottomLeft;/'
mtf "the host is the window object (225a1-F1: never asked for an app's touch)" 's/const char \*want = "UISystemGestureView";/const char *want = "_UISystemGestureWindow";/'
mtf "any view is the host" 's/if \(className\[i\] != want\[i\]\) return 0;/if (className[i] != want[i]) return 1;/'
mtf "225-R1: Zetsu UIWindow checked by view.window instead of kZetsuAdoptedKey" 's/return isWindowSubclass \? \(zetsuAdopted != 0\) : \(hasHostWindow != 0\);/return hasHostWindow != 0;/'
mtf "225-R3: Mac Switcher / Control Center not blocking corner grab" 's/\|\| macSwitcher \|\| controlCenter//g'
mtf "225-R3: backgrounded negative window layer treated as in front" 's/windowLevel > 0\.0/windowLevel >= -2.0/'
mtf "225-R4: commit skips front-app identity check" 's/&& sameFrontApp //'
mtf "225-R5: mid-drag screen rotation ignored" 's/fabs\(screenW - g->screenW\) > 1\.0 \|\| fabs\(screenH - g->screenH\) > 1\.0/0/'
mtf "225-R5: faded alpha=0 host window accepted" 's/alpha > 0\.05/alpha >= 0.0/'
mtf "231 polish: straight-up height shrink gets no chrome ramp" 's/double d = dw > dh \? dw : dh;/double d = dw;/'
mtf "237 S1: direction gate disabled (downward/outward scroll steals app touch)" 's/0\.5 \* travel \? 1 : -1;/0.5 * travel ? 1 : 1;/'
mtf "237 B2: SBCornerFingerPanGestureRecognizer never blocked when active" 's/return activeOnEngine && \(grabState != kMSBDGrabIdle \|\| cornerEligible != 0\);/return 0;/'
mtf "237 B2: SBCornerFingerPanGestureRecognizer blocked even when switch is OFF" 's/return activeOnEngine && \(grabState != kMSBDGrabIdle \|\| cornerEligible != 0\);/return 1;/'
mtf "237 S2: Split View half-screen scene accepted as full-screen" 's/fabs\(rw - screenW\) <= 4\.0/fabs(rw - screenW) <= 900.0/'
mtf "237 S2: Slide Over card covering bottom-right corner ignored" 's/return \(ox \+ ow\) > zx0 && ox < zx1 && \(oy \+ oh\) > zy0 && oy < zy1;/return 0;/'
mtf "237 S7: window corner radius reverts from 12.0 pt to 10.0 pt" 's/#define kMSBDCornerGrabWindowRadius    12\.0/#define kMSBDCornerGrabWindowRadius    10.0/'
mtf "259: drag picture placement reverts from uniform fit (sx < sy) to aspect-fill clipping (sx > sy)" 's/double s = sx < sy \? sx : sy;/double s = sx > sy ? sx : sy;/'
mtf "259: drag picture placement pins to left edge instead of centering horizontally" 's/p\.centerX = cw \* 0\.5;/p.centerX = 0.0;/'
mtf "259: hand-off fades onto black stage before scene layer host attaches" 's/if \(!hostAttached \|\| !veilClear \|\| !sceneContentReady\) return 0;/if (!veilClear || !sceneContentReady) return 0;/'
mtf "259: hand-off fades before FBScene resize completion fires" 's/if \(needsSceneResize && !sceneResizeCommitted\) return 0;/if (0 && needsSceneResize && !sceneResizeCommitted) return 0;/'
mtf "259: hand-off fades while engine resize veil is still covering content" 's/if \(!hostAttached \|\| !veilClear \|\| !sceneContentReady\) return 0;/if (!hostAttached || !sceneContentReady) return 0;/'
mtf "259c: the still's bitmap laid by the full-screen view's shape first (a portrait capture shown un-turned)" 's/if \(MSBDCornerGrabSideOK\(hostW\) && MSBDCornerGrabSideOK\(hostH\) && fabs\(a \/ \(hostW \/ hostH\) - 1\.0\) <= 0\.01\) return kMSBDCornerGrabStillHost;/if (0) return kMSBDCornerGrabStillHost;/'
mtf "259c: any capture shape accepted as the scene's picture" 's/fabs\(a \/ \(viewW \/ viewH\) - 1\.0\) <= 0\.01\) return kMSBDCornerGrabStillView;/1) return kMSBDCornerGrabStillView;/'
mtf "259c: an empty or tiny capture accepted" 's/return isfinite\(v\) && v >= 50\.0;/return 1;/'
mtf "259c: windows showing in front of the app held under the card (hidden for the wait)" 's/return !\(layerInFront && visibleWindows > 0\);/return 1;/'
mtf "259c: windows behind the app never held under the card (the black body again)" 's/return !\(layerInFront && visibleWindows > 0\);/return layerInFront \&\& 0;/'
mtf "259c: the hand-off by the model again (a window still fading in counts as there)" 's/return d >= -0\.02 && d <= 0\.02;/return 1;/'
mtf "259c: a veil still fading out on screen counts as gone" 's/if \(!\(veilShownOpacity <= 0\.01\)\) return 0;   \/\/ \(NaN: not clear\)/if (0) return 0;/'

echo "test-cornergrab: $pass passed, $fail failed"
[ "$fail" = 0 ] && echo "ALL PASSED"
[ "$fail" = 0 ]
