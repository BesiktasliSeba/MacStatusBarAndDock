#!/bin/bash
# test-splitquit.sh: Command-Q in Split View with a window engine on (Aerial, Zetsu, MilkyWay4) but none of its windows in front: it quits the half that has
# the keyboard and leaves the other one, as without an engine; with a window in front it is that window's app. The real DMQuitAppsOnScreen, MSBDQuitAppInUse
# and DMQuitPurgePrepare (statusbar/MSBDForceQuit.x) with the real common/QuitPurge.h on stand-ins of SpringBoard. Then made-to-fail copies.
cd "$(dirname "$0")" || exit 1
R=${TREE:-..}; W=$(mktemp -d) || exit 1; trap 'rm -rf "${W:?}"' EXIT; bad=0
cat > "$W/t.m" <<'EOM'
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#define MSBD_INTERNAL static
#define DMLog(...) (void)(__VA_ARGS__)
#include "QuitPurge.h"
#define dispatch_after(w, q, b) (b)()
static id DMCall(id o, NSString *s) { return [o respondsToSelector:NSSelectorFromString(s)] ? ((id (*)(id, SEL))objc_msgSend)(o, NSSelectorFromString(s)) : nil; }
typedef enum { DMEngineNone, DMEngineAerial, DMEngineZetsu, DMEngineMilkyWay } DMEngine;
static DMEngine gE; static DMEngine DMActiveEngine(void) { return gE; }
static BOOL gStage; static BOOL DMSMEngine(void) { return NO; } static BOOL DMSMStageManagerOnNow(void) { return gStage; }
@interface SBApplication : NSObject
@property (nonatomic, copy) NSString *bundleIdentifier;
@end
@implementation SBApplication
@end
static SBApplication *DMAppForBundle(NSString *b) { SBApplication *a = [SBApplication new]; a.bundleIdentifier = b; return a; }
@interface Layout : NSObject
@property (nonatomic, strong) NSArray *allItems;
@end
@implementation Layout
@end
@interface State : NSObject
@property (nonatomic, strong) Layout *appLayout, *floatingAppLayout; @property (nonatomic) long long floatingConfiguration;
@end
@implementation State
@end
static State *gState; static id MSBDStage_DMSMHomeCurrentState(void) { return gState; } static id DMSwitcherController(void) { return nil; }
static BOOL gWindow; static BOOL DMWindowsOwnStatusBar(void) { return gWindow; } static NSString *gBeside; static BOOL DMBarFrontTVBeside(NSString *b) { return [gBeside isEqual:b]; }
static NSString *gKeys; @interface KFC : NSObject
@end
@implementation KFC
- (id)externalSceneWithFocus { return gKeys; }
@end
static id MSBDWin_DMKeyboardFocusController(void) { return [KFC new]; } static BOOL MSBDFocusHas(id k, SEL s, NSString *t) { return YES; }
static NSString *MSBDCoreBundleOfSceneID(id s) { return s; }
static NSString *gFront; static SBApplication *DMFrontApp(void) { return gFront ? DMAppForBundle(gFront) : nil; }
static NSString *gHalf; static BOOL gWentHome; static BOOL gNoClose; static BOOL MSBDStage_DMCloseHalf(NSString *b) { if (gNoClose) return NO; gHalf = b; if ([gBeside isEqual:b]) { gBeside = nil; return YES; } NSMutableArray *a = [gState.appLayout.allItems mutableCopy]; for (SBApplication *i in [a copy]) if ([i.bundleIdentifier isEqual:b]) [a removeObject:i]; gState.appLayout.allItems = a; return YES; }
static void DMQuitPurgeOurLists(NSString *b) {} static void DMMinimize(void) { gWentHome = YES; }
#include "cut.inc"
static void screen(DMEngine e, NSArray *split, NSString *slide, NSString *keys) {
    gE = e; gStage = gWindow = NO; gBeside = nil; gKeys = keys; gFront = split.firstObject; gHalf = nil; gWentHome = NO; gState = [State new];
    NSMutableArray *a = [NSMutableArray array]; for (NSString *b in split) [a addObject:DMAppForBundle(b)]; if (a.count) { gState.appLayout = [Layout new]; gState.appLayout.allItems = a; }
    if (slide) { gState.floatingAppLayout = [Layout new]; gState.floatingAppLayout.allItems = @[DMAppForBundle(slide)]; gState.floatingConfiguration = 1; }
}
static NSString *quits(NSString *active) { return [MSBDQuitAppInUse(DMAppForBundle(active)) bundleIdentifier]; }
static int bad; static void ok(NSString *w, BOOL y) { printf("%s  %s\n", y ? "PASS" : "FAIL", w.UTF8String); if (!y) bad = 1; }
int main(void) { @autoreleasepool {
    const char *names[] = {"no engine", "Aerial", "Zetsu", "MilkyWay4"};
    for (int e = 0; e < 4; e++) {
        NSString *n = @(names[e]);
        screen(e, @[@"left", @"right"], nil, @"right"); ok([n stringByAppendingString:@": Split View, the right half has the keyboard: Command-Q quits the right one"], [quits(@"left") isEqual:@"right"]);
        screen(e, @[@"left", @"right"], nil, @"right"); __block BOOL killed = NO; BOOL waits = DMQuitPurgePrepare(@"right", NO, ^{ killed = YES; });
        ok([n stringByAppendingString:@": ... its half closes first, the other app stays on the screen"], waits && killed && [gHalf isEqual:@"right"] && !gWentHome);
        screen(e, @[@"left", @"right"], nil, @"left"); ok([n stringByAppendingString:@": ... the left one has it: the left one"], [quits(@"left") isEqual:@"left"]);
        screen(e, @[@"only"], nil, @"only"); killed = NO; DMQuitPurgePrepare(@"only", NO, ^{ killed = YES; }); ok([n stringByAppendingString:@": one app on the screen: Home first, as before"], [quits(@"only") isEqual:@"only"] && gWentHome && killed && !gHalf);
    }
    for (int e = 1; e < 4; e++) {
        screen(e, @[@"left", @"right"], nil, @"right"); ok([@(names[e]) stringByAppendingString:@": a window in front of them: its own app, whoever has the keyboard"], [quits(@"window") isEqual:@"window"]);
        screen(e, @[@"left", @"right"], nil, @"right"); ok([@(names[e]) stringByAppendingString:@": ... and its quit closes no half"], !DMQuitPurgePrepare(@"window", YES, ^{}) && !gHalf && !gWentHome);
        screen(e, @[@"left", @"right"], nil, @"right"); gWindow = YES; ok([@(names[e]) stringByAppendingString:@": ... also a window of the left one's own app: that app, not the right one (698)"], [quits(@"left") isEqual:@"left"]); gWindow = NO;
        screen(e, @[], nil, nil); ok([@(names[e]) stringByAppendingString:@": the Home Screen under the windows: the window's app"], [quits(@"window") isEqual:@"window"]);
    }
    screen(0, @[@"left", @"right"], nil, @"right"); ok(@"no engine, an app of another display in use: that app, not the half that had the keyboard (698)", [quits(@"display") isEqual:@"display"]);
    screen(0, @[@"other"], nil, nil); gFront = gBeside = @"display"; gNoClose = YES; ok(@"one of several windows of iPadOS's on a display is quit: the iPad does not go Home (698)", !DMQuitPurgePrepare(@"display", NO, ^{}) && !gWentHome); gNoClose = NO;
    { __block BOOL killed = NO, early = NO; screen(0, @[@"other"], nil, nil); gFront = gBeside = @"display"; BOOL waits = DMQuitPurgePrepare(@"display", NO, ^{ killed = YES; early = gBeside != nil; });
      ok(@"... its own place there closes first, the app beside it has the display (664, C3)", waits && killed && !early && [gHalf isEqual:@"display"] && !gWentHome); }
    screen(0, @[@"left", @"right"], nil, @"right"); gStage = YES; ok(@"Stage Manager: its windows are not halves", [quits(@"left") isEqual:@"left"] && !DMQuitPurgePrepare(@"none", NO, ^{}));
    return bad; } }
EOM
go() {   # $1: folder, $2: the quit file
  for f in 'static NSSet<NSString *> *DMQuitAppsOnScreen(void) {' 'MSBD_INTERNAL SBApplication *MSBDQuitAppInUse(SBApplication *front) {' 'static void DMQuitAfterHalf(' 'static BOOL DMQuitPurgePrepare(NSString *bundleID, BOOL windowed, void (^afterHome)(void)) {'; do
    awk -v s="$f" 'index($0, s) == 1 { on = 1 } on { print } on && /^}/ { exit }' "$2"; done > "$1/cut.inc"
  clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable -Wno-unused-value -framework Foundation -I"$1" -I"$R/common" -o "$1/t" "$W/t.m" || return 9; "$1/t"; }
Q="$R/statusbar/MSBDForceQuit.x"; mkdir "$W/real"; go "$W/real" "$Q" || bad=1; n=0
mtf() { n=$((n + 1)); local d="$W/m$n"; mkdir "$d"; perl -0pe "$2" "$Q" > "$d/Q"; cmp -s "$Q" "$d/Q" && { echo "FAIL  '$1' changed nothing"; bad=1; return; }
  go "$d" "$d/Q" > "$d/out" 2>&1; local r=$?; [ $r = 1 ] && echo "PASS  made to fail: $1 ($(grep -m1 '^FAIL' "$d/out" | cut -c7-100))" || { echo "FAIL  not noticed: $1 (rc $r)"; head -4 "$d/out"; bad=1; }; }
if [ -z "$TREE" ]; then
mtf "nobody is on the screen with an engine on (up to 1.9.5.2)" 's/    if \(DMSMEngine\(\) \|\| DMSMStageManagerOnNow\(\)\) return out;/    if (DMActiveEngine() != DMEngineNone || DMSMEngine() || DMSMStageManagerOnNow()) return out;/'
mtf "the half behind a window is quit instead of the window" 's/    if \(DMWindowsOwnStatusBar\(\) \|\| !\[on containsObject:[^\n]*\n//'
mtf "a window of a half's own app is taken for that half (698)" 's/if \(DMWindowsOwnStatusBar\(\) \|\| !\[on containsObject:\[front bundleIdentifier\]\]\)/if (DMActiveEngine() != DMEngineNone \&\& ![on containsObject:[front bundleIdentifier]])/'
mtf "the iPad goes Home for a display's app (698)" 's/ && !DMBarFrontTVBeside\(bundleID\);/;/; s/ \|\| \(!windowed && DMBarFrontTVBeside\(bundleID\)\);/;/'
mtf "its place on the display stays when it has ended (595)" 's/ \|\| \(!windowed && DMBarFrontTVBeside\(bundleID\)\);/;/'
mtf "Stage Manager's windows taken for halves" 's/    if \(DMSMEngine\(\) \|\| DMSMStageManagerOnNow\(\)\) return out;\n//'
fi
[ $bad = 0 ] && echo "PASS  test-splitquit" || echo "FAIL  test-splitquit"; exit $bad
