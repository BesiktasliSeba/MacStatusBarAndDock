#!/bin/bash
# Mac logic + as-built extraction test for 1.8.9.6 (common/WindowSceneRule.h + statusbar/MSBDWindowCore.x):
# 1. Pure C rules (-O2, ASan + UBSan where available, and -DMSBD_WINDOW_SCENE_VETO_SHIPPED=0 held mode).
# 2. As-built extraction of MSBDWindowCore.x's scene & stage functions run against stand-in FBScene / FBSceneManager /
#    _UIScenePresentationView / AerialStage hierarchies (both SHIPPED=1 and SHIPPED=0, verifying feature marker
#    "window-scene-veto-live", 1.8.9.4 F-6 fix, 1.8.9.5 RC 1 0b2de40c fix, closing-stage shadow fix, Aerial
#    forceBackgrounded:NO context-less pass-through, SBSuspendedWorkspaceTransaction retry veto, and multi-scene apps).
# 3. Wiring checks in MSBDWindowCore.x.
# 4. Made-to-fail copies (18 broken copies covering 1.8.9.4's object-only rule, 1.8.9.5 RC 1's 0b2de40c unconditional
#    identifier rule, missing context/currentFg guard, broken SBSuspendedWorkspaceTransaction veto, closing-stage
#    shadowing, stale kStageSceneKey cache, invalidated _UIScenePresentationView, and wiring regressions).
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
python3 -I m07view.py ../statusbar > "$W/m07view.x" || { echo "FAIL  tools/m07view.py: the window core module as one text"; exit 1; }
python3 -I m04view.py ../statusbar > "$W/m04view.x" || { echo "FAIL  tools/m04view.py: the menu bar module as one text"; exit 1; }
rc=0
R0="../common/WindowSceneRule.h"
SB="$W/m07view.x"   # (Wave 2 M07: the scene and stage functions moved here from StatusBar.x)

fn() { awk -v h="$2" '!p && index($0, h) == 1 && /\{ *(\/\/.*)?$/ {p=1} p {print} p && /^}/ {exit}' "$1"; }

SAN_FLAGS="-O1 -g"
if clang -std=c11 -O1 -g -fsanitize=address,undefined -fno-sanitize-recover=all -x c - -o "$W/san_probe" >/dev/null 2>&1 <<'EOF'
int main(void) { return 0; }
EOF
then
    if "$W/san_probe" >/dev/null 2>&1; then
        SAN_FLAGS="-O1 -g -fsanitize=address,undefined -fno-sanitize-recover=all"
    fi
fi

rule_run() {   # rule_run <header_path> <bin_path> <extra_cflags> [q]
    local hdr="$1" bin="$2" cfl="$3" q="${4:-}"
    local dir; dir=$(dirname "$bin")
    mkdir -p "$dir/common" "$dir/tools"
    cp "$hdr" "$dir/common/WindowSceneRule.h"
    cp test-windowscene.c "$dir/tools/test-windowscene.c"
    clang -std=c11 $cfl -Wall -Werror -o "$bin" "$dir/tools/test-windowscene.c" >/dev/null 2>&1 || return 99
    "$bin" $q
}

echo "-- 1. Pure C rules (-O2, sanitizer, and held mode)"
rule_run "$R0" "$W/r_o2/t" "-O2" || rc=1
rule_run "$R0" "$W/r_san/t" "$SAN_FLAGS" "q" && echo "PASS  sanitizer run clean ($SAN_FLAGS)" || { echo "FAIL  sanitizer run"; rc=1; }
rule_run "$R0" "$W/r_held/t" "-O2 -DMSBD_WINDOW_SCENE_VETO_SHIPPED=0" || rc=1

built_run() {   # built_run <MSBDWindowCore.x> <WindowSceneRule.h> <work_subdir> <shipped_val> [q]
    local sbx="$1" hdr="$2" d="$3" shipped="$4" q="${5:-}"
    mkdir -p "$d/common"
    cp "$hdr" "$d/common/WindowSceneRule.h"
    {
        cat <<'PRE'
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <QuartzCore/QuartzCore.h>
#include "common/WindowSceneRule.h"

static NSMutableSet<NSString *> *gMarks;
#define DM_FEATURE_MARK(name) do { if (!gMarks) gMarks = [NSMutableSet set]; [gMarks addObject:@(name)]; } while (0)
static NSMutableArray<NSString *> *gLogs;
static void DMLog(NSString *s) { if (!gLogs) gLogs = [NSMutableArray array]; if (s) [gLogs addObject:s]; }
static BOOL DMTestFlag(const char *p) { (void)p; return NO; }

@interface UIView : NSObject
@property (nonatomic, strong) NSMutableArray<UIView *> *subviews;
@property (nonatomic, weak) UIView *superview;
@property (nonatomic) BOOL hidden;
@end
@implementation UIView
- (instancetype)init { if ((self = [super init])) _subviews = [NSMutableArray array]; return self; }
- (void)addSubview:(UIView *)v { if (!v) return; v.superview = self; [_subviews addObject:v]; }
- (void)removeFromSuperview { [_superview.subviews removeObject:self]; _superview = nil; }
@end

@interface DMWeakScene : NSObject
@property (nonatomic, weak) id scene;
@end
@implementation DMWeakScene
@end

@interface TSettings : NSObject <NSMutableCopying>
@property (nonatomic, getter=isForeground) BOOL foreground;
@end
@implementation TSettings
- (id)mutableCopyWithZone:(NSZone *)z { (void)z; TSettings *c = [TSettings new]; c.foreground = _foreground; return c; }
@end

@interface TProcess : NSObject
@property (nonatomic, getter=isRunning) BOOL running;
@end
@implementation TProcess
@end

@interface TScene : NSObject
@property (nonatomic, copy) NSString *identifier;
@property (nonatomic, strong) TSettings *settings;
@property (nonatomic, strong) TProcess *clientProcess;
@property (nonatomic, getter=isValid) BOOL valid;
@end
@implementation TScene
+ (instancetype)sceneWithID:(NSString *)sid fg:(BOOL)fg valid:(BOOL)v running:(BOOL)r {
    TScene *s = [TScene new];
    s.identifier = sid;
    s.settings = [TSettings new]; s.settings.foreground = fg;
    s.clientProcess = [TProcess new]; s.clientProcess.running = r;
    s.valid = v;
    return s;
}
@end

@interface FBSceneManager : NSObject
@property (nonatomic, strong) NSMutableDictionary<NSString *, id> *map;
+ (instancetype)sharedInstance;
- (id)sceneWithIdentifier:(NSString *)sid;
@end
@implementation FBSceneManager
+ (instancetype)sharedInstance {
    static FBSceneManager *m;
    if (!m) { m = [FBSceneManager new]; m.map = [NSMutableDictionary dictionary]; }
    return m;
}
- (id)sceneWithIdentifier:(NSString *)sid { return sid ? _map[sid] : nil; }
@end

@interface TPresenter : NSObject
@property (nonatomic, getter=isInvalidated) BOOL invalidated;
@end
@implementation TPresenter
@end

@interface _UIScenePresentationView : UIView {
@public
    id _scene;
    BOOL _invalidated;
}
@property (nonatomic, strong) TPresenter *presenter;
@end
@implementation _UIScenePresentationView
@end

@interface AerialStage : UIView {
@public
    BOOL _isClosing;
    BOOL _isRemovingStage;
    BOOL _isMinimized;
}
@property (nonatomic, copy) NSString *bundleID;
@end
@implementation AerialStage
@end

static NSMutableArray<UIView *> *gStages;
static BOOL gScreenUnlocked = YES;
static NSString *gFullFrameGuardBundle = nil;
static CFTimeInterval gFullFrameGuardUntil = 0;
static const void *kStageClosingKey = &kStageClosingKey;
static NSArray<UIView *> *DMAerialStages(void) { return gStages ?: @[]; }
static NSArray<UIView *> *DMAerialStagesAll(void) { return gStages ?: @[]; }
static NSString *DMStageBundle(UIView *st) { return [st isKindOfClass:[AerialStage class]] ? ((AerialStage *)st).bundleID : nil; }
static BOOL DMStageMinimized(UIView *st) { return [st isKindOfClass:[AerialStage class]] ? ((AerialStage *)st)->_isMinimized : NO; }
static BOOL DMScreenOnAndUnlocked(void) { return gScreenUnlocked; }
static BOOL DMSettingsForeground(id s) { return [s respondsToSelector:@selector(isForeground)] && [s isForeground]; }
static BOOL DMKeepFgShouldYield(id scene, NSString *sid, NSString *bundle) { (void)scene; (void)sid; (void)bundle; return NO; }
static void DMKeptForegroundStyle(id copy, id scene, NSString *app) { (void)copy; (void)scene; (void)app; }   /* (1.8.9.9 190-F8: the appearance step, test-keptfgstyle.sh) */
PRE
        fn "$sbx" 'static BOOL DMSceneAlive(id scene) {'
        echo 'static const void *kStageSceneKey = &kStageSceneKey;'
        fn "$sbx" 'static BOOL DMObjBoolIvar(id obj, const char *name) {'
        fn "$sbx" 'static BOOL DMStageIsLiveWindow(UIView *stage) {'
        fn "$sbx" 'static int DMSceneManagerCurrentState(id scene, NSString *sid) {'
        fn "$sbx" 'static BOOL DMIsSceneOfBundle(id s, NSString *bundle) {'
        fn "$sbx" 'static BOOL DMHostedViewSceneUsable(UIView *view, id sc, NSString *bundle) {'
        fn "$sbx" 'static id DMStageScene(UIView *stage, NSString *bundle) {'
        echo 'static UIView *DMStageForBundle(NSString *bundleID);'
        fn "$sbx" 'static BOOL DMSceneIsStageScene(id scene, NSString *bundle) {'
        fn "$sbx" 'static NSString *DMShortSceneID(id scene) {'
        fn "$sbx" 'static id DMKeepWindowedSettings(id scene, id settings,'
        fn "$sbx" 'static id DMHoldBackUnwantedForeground(id scene, id settings, id context) {'
        fn "$sbx" 'static UIView *DMStageForBundle(NSString *bundleID) {'
        cat <<'MAIN'
static int gBad = 0;
static int gQ = 0;
static void Check(BOOL ok, const char *msg) {
    if (ok) { if (!gQ) printf("PASS  [as-built] %s\n", msg); }
    else { if (!gQ) printf("FAIL  [as-built] %s\n", msg); gBad++; }
}
int main(int argc, char **argv) {
    @autoreleasepool {
        gQ = (argc > 1 && strcmp(argv[1], "q") == 0);
        gStages = [NSMutableArray array];
        FBSceneManager *mgr = [FBSceneManager sharedInstance];
        NSString *prefB = @"com.apple.Preferences";
        NSString *prefID = @"sceneID:com.apple.Preferences-default";

#if MSBD_WINDOW_SCENE_VETO_SHIPPED
        /* Case 1: Closing old AerialStage (_isClosing=YES) in subviews before new live AerialStage. */
        AerialStage *oldSt = [AerialStage new]; oldSt.bundleID = prefB; oldSt->_isClosing = YES;
        TScene *oldSc = [TScene sceneWithID:prefID fg:NO valid:YES running:YES];
        _UIScenePresentationView *oldPV = [_UIScenePresentationView new]; oldPV->_scene = oldSc;
        [oldSt addSubview:oldPV];

        AerialStage *newSt = [AerialStage new]; newSt.bundleID = prefB;
        TScene *newSc = [TScene sceneWithID:prefID fg:YES valid:YES running:YES];
        _UIScenePresentationView *newPV = [_UIScenePresentationView new]; newPV->_scene = newSc;
        [newSt addSubview:newPV];

        [gStages addObject:oldSt];
        [gStages addObject:newSt];
        mgr.map[prefID] = newSc;

        Check(DMStageForBundle(prefB) == newSt, "DMStageForBundle picks newest live stage over closing old stage");
        Check(DMSceneIsStageScene(newSc, prefB) == YES, "new live FBScene on new stage is recognized as window scene");
        Check([gMarks containsObject:@"window-scene-veto-live"], "DM_FEATURE_MARK(\"window-scene-veto-live\") emitted");

        /* Case 2 (1.8.9.5 RC 1 0b2de40c regression): SpringBoard sends superseded oldSc (same identifier!) to background. */
        Check(DMSceneIsStageScene(oldSc, prefB) == NO, "RC 1 fix: superseded oldSc with same identifier is NOT window scene while newSt hosts newSc");
        TSettings *bgReq = [TSettings new]; bgReq.foreground = NO;
        id outOld = DMKeepWindowedSettings(oldSc, bgReq, [NSObject new], @"test");
        Check(!DMSettingsForeground(outOld), "RC 1 fix: SpringBoard deactivation of superseded oldSc is NOT vetoed");
        TSettings *fgReq = [TSettings new]; fgReq.foreground = YES;
        id heldOld = DMHoldBackUnwantedForeground(oldSc, fgReq, nil);
        Check(!DMSettingsForeground(heldOld), "RC 1 fix: context-less wake of superseded oldSc is held back");

        /* Case 3 (Aerial forceBackgrounded:NO before setForeground:YES): context==nil while newSc is currently backgrounded. */
        [gStages removeObject:oldSt];
        newSc.settings.foreground = NO;
        TSettings *forceBgNo = [TSettings new]; forceBgNo.foreground = NO;
        id outForceBg = DMKeepWindowedSettings(newSc, forceBgNo, nil, @"forceBg");
        Check(!DMSettingsForeground(outForceBg), "Aerial context-less forceBackgrounded:NO on backgrounded scene passes untouched");
        /* Followed by Aerial setForeground:YES (context==nil): must NOT be held back! */
        id outSetFg = DMHoldBackUnwantedForeground(newSc, fgReq, nil);
        Check(DMSettingsForeground(outSetFg), "Aerial context-less setForeground:YES on window's live scene passes through");
        /* Once foreground, SBSuspendedWorkspaceTransaction retry (context==nil, current.foreground==YES -> incoming NO) MUST be vetoed! */
        newSc.settings.foreground = YES;
        id outSuspendRetry = DMKeepWindowedSettings(newSc, bgReq, nil, @"suspendRetry");
        Check(DMSettingsForeground(outSuspendRetry), "SBSuspendedWorkspaceTransaction context-less backgrounding of foreground window IS vetoed");

        /* Case 4 (1.8.9.4's background watchdog): FrontBoard replaces newSc with recreatedSc (mgr.map[prefID] = recreatedSc) while stage still holds old PV. */
        TScene *recreatedSc = [TScene sceneWithID:prefID fg:YES valid:YES running:YES];
        mgr.map[prefID] = recreatedSc;
        Check(DMSceneIsStageScene(recreatedSc, prefB) == YES, "F-6 fix: recreated current FBScene counts as window scene even before PV re-hosts");
        id outRecBg = DMKeepWindowedSettings(recreatedSc, bgReq, [NSObject new], @"sbLayout");
        Check(DMSettingsForeground(outRecBg), "F-6 fix: SpringBoard layout backgrounding of recreated current FBScene IS vetoed");
        recreatedSc.settings.foreground = NO;
        id outRecWake = DMHoldBackUnwantedForeground(recreatedSc, fgReq, nil);
        Check(DMSettingsForeground(outRecWake), "F-6 fix: context-less foreground restore of recreated current FBScene is NOT held back");

        /* Case 5: Invalidated _UIScenePresentationView or re-hosted PV updates kStageSceneKey instead of returning stale scene. */
        newPV->_invalidated = YES;
        newSc.valid = NO;
        Check(DMStageScene(newSt, prefB) == nil, "invalidated _UIScenePresentationView + dead scene clears stale kStageSceneKey");
        _UIScenePresentationView *rehostedPV = [_UIScenePresentationView new]; rehostedPV->_scene = recreatedSc;
        [newPV removeFromSuperview];
        [newSt addSubview:rehostedPV];
        recreatedSc.settings.foreground = YES;
        Check(DMStageScene(newSt, prefB) == recreatedSc, "re-hosted _UIScenePresentationView immediately yields recreatedSc");

        /* Case 6: Multi-scene app (Maps extra scene with different identifier) is still let go and held back. */
        NSString *mapsB = @"com.apple.Maps";
        NSString *mapsWinID = @"sceneID:com.apple.Maps-B86633D9EBA7";
        NSString *mapsExtraID = @"sceneID:com.apple.Maps-253ED59B";
        [gStages removeAllObjects];
        AerialStage *mapsSt = [AerialStage new]; mapsSt.bundleID = mapsB;
        TScene *mapsWinSc = [TScene sceneWithID:mapsWinID fg:YES valid:YES running:YES];
        TScene *mapsExtraSc = [TScene sceneWithID:mapsExtraID fg:NO valid:YES running:YES];
        mgr.map[mapsWinID] = mapsWinSc;
        mgr.map[mapsExtraID] = mapsExtraSc;
        _UIScenePresentationView *mapsPV = [_UIScenePresentationView new]; mapsPV->_scene = mapsWinSc;
        [mapsSt addSubview:mapsPV];
        [gStages addObject:mapsSt];
        Check(DMSceneIsStageScene(mapsWinSc, mapsB) == YES, "Maps hosted scene is window scene");
        Check(DMSceneIsStageScene(mapsExtraSc, mapsB) == NO, "Maps extra scene is NOT window scene");
        Check(!DMSettingsForeground(DMHoldBackUnwantedForeground(mapsExtraSc, fgReq, nil)), "Maps extra scene stays held back");
#else
        AerialStage *st = [AerialStage new]; st.bundleID = prefB;
        TScene *s1 = [TScene sceneWithID:prefID fg:YES valid:YES running:YES];
        TScene *s2 = [TScene sceneWithID:prefID fg:YES valid:YES running:YES];
        _UIScenePresentationView *pv = [_UIScenePresentationView new]; pv->_scene = s1;
        [st addSubview:pv];
        [gStages addObject:st];
        mgr.map[prefID] = s2;
        Check(DMSceneIsStageScene(s1, prefB) == YES, "HELD=0: same object -> YES");
        Check(DMSceneIsStageScene(s2, prefB) == NO, "HELD=0: different object -> NO (1.8.9.5.1 baseline)");
        Check(![gMarks containsObject:@"window-scene-veto-live"], "HELD=0: window-scene-veto-live feature mark absent");
#endif
        return gBad ? 1 : 0;
    }
}
MAIN
    } > "$d/built.m"
    clang -fobjc-arc -O1 -Wall -Werror -Wno-unused-function -DMSBD_WINDOW_SCENE_VETO_SHIPPED="$shipped" -I"$d" -framework Foundation -framework QuartzCore "$d/built.m" -o "$d/built" >/dev/null 2>&1 || return 99
    "$d/built" $q
}

echo "-- 2. As-built MSBDWindowCore.x extraction (SHIPPED=1 and SHIPPED=0)"
built_run "$SB" "$R0" "$W/b_ship" 1 || rc=1
built_run "$SB" "$R0" "$W/b_held" 0 || rc=1

echo "-- 3. Wiring checks in MSBDWindowCore.x"
wire_import() { grep -qF '#import "../common/WindowSceneRule.h"' "$1"; }
wire_mark() { grep -qF 'DM_FEATURE_MARK("window-scene-veto-live");' "$1"; }
wire_rules() {
    grep -qF 'MSBDStageIsLiveWindow(' "$1" &&
    grep -qF 'MSBDHostedViewSceneUsable(' "$1" &&
    grep -qF 'MSBDIsWindowsScene(' "$1" &&
    grep -qF 'MSBDShouldVetoWindowBackground(' "$1" &&
    grep -qF 'MSBDShouldHoldBackWindowForeground(' "$1"
}
wire_callers() {
    grep -qF 'settings = DMKeepWindowedSettings(self, settings, context, @"update with completion");' "$1" &&
    grep -qF 'BOOL veto = windowed && MSBDShouldVetoWindowBackground(1, 1, 0, 1, guard, stageLive, stageMin, alive, isWin);' "$1" &&
    [ "$(grep -c 'DMSceneIsStageScene(' "$1")" = 7 ] &&
    [ "$(cat $W/m04view.x ../statusbar/MSBDLegacyEngines.x | grep -c 'DMSceneIsStageScene(')" = 2 ]   # (Wave 2: the definition, 5 callers and the bridge here; 2 callers in M04 / M09 through it; 259c: + DMKeepGoingWindowForeground)
}
site() { if "$2" "$3"; then echo "PASS  $1"; else echo "FAIL  $1"; rc=1; fi; }
site "MSBDWindowCore.x imports common/WindowSceneRule.h" wire_import "$SB"
site "MSBDWindowCore.x emits DM_FEATURE_MARK(\"window-scene-veto-live\") under hold switch" wire_mark "$SB"
site "MSBDWindowCore.x routes stage, hosted-view, scene-identity, veto, and hold-back through WindowSceneRule.h" wire_rules "$SB"
site "all 7 callers of DMSceneIsStageScene and 3-arg context forwarding are wired" wire_callers "$SB"

echo "-- 4. Made-to-fail copies (every mutation must fail)"
k=0
caught() { [ "$1" -ne 0 ] && [ "$1" -ne 99 ]; }
mtf_rule() {
    local what="$1" expr="$2"
    local d="$W/mr$((++k))"; mkdir -p "$d"
    perl -0777 -pe "$expr" "$R0" > "$d/WindowSceneRule.h"
    if cmp -s "$d/WindowSceneRule.h" "$R0"; then echo "FAIL  mutation unchanged: $what"; rc=1; return; fi
    rule_run "$d/WindowSceneRule.h" "$d/t" "$SAN_FLAGS" "q"; local st=$?
    if caught "$st"; then echo "PASS  caught: $what"; else echo "FAIL  not caught ($st): $what"; rc=1; fi
}
mtf_built() {
    local what="$1" expr="$2"
    local d="$W/mb$((++k))"; mkdir -p "$d"
    perl -0777 -pe "$expr" "$SB" > "$d/MSBDWindowCore.x"
    if cmp -s "$d/MSBDWindowCore.x" "$SB"; then echo "FAIL  mutation unchanged: $what"; rc=1; return; fi
    built_run "$d/MSBDWindowCore.x" "$R0" "$d/run" 1 "q"; local st=$?
    if [ "$st" -eq 99 ]; then echo "FAIL  compile broke ($st) instead of logic catch: $what"; rc=1; return; fi
    if [ "$st" -ne 0 ] || ! wire_import "$d/MSBDWindowCore.x" || ! wire_mark "$d/MSBDWindowCore.x" || ! wire_rules "$d/MSBDWindowCore.x" || ! wire_callers "$d/MSBDWindowCore.x"; then
        echo "PASS  caught: $what"
    else
        echo "FAIL  not caught: $what"; rc=1
    fi
}

mtf_rule "1.8.9.4 object-only rule (F-6 black window on recreated scene)" \
    's/if \(sceneIsManagerCurrent == 0\) return 0;\n    if \(!windowSceneKnown \|\| sameObject\) return 1;\n    if \(!sceneID \|\| !windowSceneID \|\| !sceneID\[0\] \|\| strcmp\(sceneID, windowSceneID\) != 0\) return 0;\n    if \(windowSceneIsManagerCurrent == 1\) return 0;\n    return windowSceneIsManagerCurrent == 0 \|\| sceneIsManagerCurrent == 1;/return !windowSceneKnown || sameObject;/'
mtf_rule "1.8.9.5 RC 1 0b2de40c unconditional identifier-equality rule (9/9 black returns on iPadOS 15)" \
    's/if \(sceneIsManagerCurrent == 0\) return 0;\n    if \(!windowSceneKnown \|\| sameObject\) return 1;\n    if \(!sceneID \|\| !windowSceneID \|\| !sceneID\[0\] \|\| strcmp\(sceneID, windowSceneID\) != 0\) return 0;\n    if \(windowSceneIsManagerCurrent == 1\) return 0;\n    return windowSceneIsManagerCurrent == 0 \|\| sceneIsManagerCurrent == 1;/if (!windowSceneKnown || sameObject) return 1; if (!sceneID || !windowSceneID || !sceneID[0]) return 0; return strcmp(sceneID, windowSceneID) == 0;/'
mtf_rule "superseded sceneIsManagerCurrent==0 check dropped" \
    's/if \(sceneIsManagerCurrent == 0\) return 0;/if (0) return 0;/'
mtf_rule "windowSceneIsManagerCurrent==1 duplicate rejection dropped" \
    's/if \(windowSceneIsManagerCurrent == 1\) return 0;\n    return windowSceneIsManagerCurrent == 0 \|\| sceneIsManagerCurrent == 1;/return 1;/'
mtf_rule "identifier prefix match instead of exact strcmp" \
    's/strcmp\(sceneID, windowSceneID\) != 0/strncmp(sceneID, windowSceneID, strlen(windowSceneID)) != 0/'
mtf_rule "every scene treated as window scene (2026-09-25 WhatsApp 7-scene regression)" \
    's/if \(!sceneID \|\| !windowSceneID \|\| !sceneID\[0\] \|\| strcmp\(sceneID, windowSceneID\) != 0\) return 0;/if (0) return 0;/'
mtf_rule "Aerial _isClosing ignored in MSBDStageIsLiveWindow" \
    's/!engineIsClosing/1/'
mtf_rule "Aerial _isRemovingStage ignored in MSBDStageIsLiveWindow" \
    's/!engineIsRemoving/1/'
mtf_rule "invalidated _UIScenePresentationView accepted in MSBDHostedViewSceneUsable" \
    's/!viewInvalidated/1/'
mtf_rule "invalidated _UIScenePresenter accepted in MSBDHostedViewSceneUsable" \
    's/!presenterInvalidated/1/'
mtf_rule "dead scene accepted in MSBDHostedViewSceneUsable" \
    's/sceneAlive && !viewInvalidated/!viewInvalidated/'
mtf_rule "context-less forceBackgrounded:NO on backgrounded scene prematurely vetoed" \
    's/if \(!hasTransitionContext && !currentIsForeground\) return 0;/if (0) return 0;/'
mtf_rule "SBSuspendedWorkspaceTransaction context-less retry broken by requiring transition context always" \
    's/if \(!hasTransitionContext && !currentIsForeground\) return 0;/if (!hasTransitionContext) return 0;/'
mtf_rule "hold-back lets extra or superseded scenes come back to foreground" \
    's/if \(sceneAlive && isWindowsScene\) return 0;\n    return 1;/return 0;/'

mtf_built "MSBDWindowCore.x DMStageForBundle picks oldest closing stage first" \
    's/if \(DMStageIsLiveWindow\(s\)\) live = s;/if (!live) live = s;/'
mtf_built "MSBDWindowCore.x DMStageScene returns stale kStageSceneKey without re-checking view" \
    's/#if !MSBD_WINDOW_SCENE_VETO_SHIPPED\n    if \(box\.scene && DMIsSceneOfBundle\(box\.scene, bundle\)\) return box\.scene;\n#endif/if (box.scene && DMIsSceneOfBundle(box.scene, bundle)) return box.scene;/'
mtf_built "MSBDWindowCore.x DMKeepWindowedSettings ignores nil context on already-backgrounded scene" \
    's/if \(!context && !currentFg && !MSBDShouldVetoWindowBackground\(0, 0, 0, 1, 0, 1, 0, 1, 1\)\) return settings;/(void)context; (void)currentFg;/; s/MSBDShouldVetoWindowBackground\(context != nil, currentFg,/MSBDShouldVetoWindowBackground(1, 1,/'
mtf_built "MSBDWindowCore.x feature marker dropped" \
    's/DM_FEATURE_MARK\("window-scene-veto-live"\);/(void)0;/'

if [ "$rc" = 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; fi
exit "$rc"
