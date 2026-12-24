// Mac test: a window closed while its app runs opens
// again where it was, at that size, until the app quits -- on every engine, iPad and TV. Run by test-closedplace.sh, which cuts the real code out
// of the tweak's files into b5-cut.inc (our Stage Manager engine's looks and where its window opens; the exit's places on Aerial, Zetsu and MilkyWay4;
// Aerial's opening frame) and a3-real.inc (DMCascadeStage's a3Sized and the branch that reads it), and checks the sites it cannot run.
// Here, release and DEBUG, against the tweak's own names (stand-ins below for what SpringBoard has):
//  1. the rules (common/WindowSize.h): kept only if the app has not exited since its window was last seen running; an exit forgets only places of
//     windows that are not open; the own-place cascade.
//  2. our Stage Manager engine (SMClosedPlace.h and the looks in MSBDStagePlacement.x): the report (closed while running, opened again: there); each trap -- 1
//     a swipe-quit's window (also with a look under the App Switcher, and a look before the exit came) leaves none, 2 a move's end is its place
//     at once, 5 a full-screen window keeps the place it had as a window, 6 no turn notes needed, 8 the exit forgets it, 9 the window closed last
//     -- the display and a turn, the gates, a dead window, a respring (the file), the bound.
//     App Window Sizes: a new size picked for the app forgets its place, and an open window's frame of that moment is no place any more.
//  3. Aerial, Zetsu, MilkyWay4 at an app's exit (trap 8): no window open, forgotten at once; one still open, kept until it goes with the app not
//     running, or kept for good once the app runs again; a window being closed is not open.
//  4. Aerial 3.0 (trap 4): its own window is moved to where we last had it, as 5.x's, on every input; Aerial's opening frame reads the place.
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <objc/runtime.h>
#include "SMClosedPlace.h"

static int fails = 0, passes = 0;
static void check(BOOL ok, const char *what) { if (ok) passes++; else fails++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what); }

// ---- stand-ins for UIKit and SpringBoard (the cut code runs against these names) ----
#define UIView NSObject
@interface NSValue (B5Test)
+ (NSValue *)valueWithCGRect:(CGRect)r;
- (CGRect)CGRectValue;
@end
@implementation NSValue (B5Test)
+ (NSValue *)valueWithCGRect:(CGRect)r { return [NSValue valueWithBytes:&r objCType:@encode(CGRect)]; }
- (CGRect)CGRectValue { CGRect r = CGRectNull; [self getValue:&r]; return r; }
@end
static NSString *NSStringFromCGRect(CGRect r) { return [NSString stringWithFormat:@"{{%g, %g}, {%g, %g}}", r.origin.x, r.origin.y, r.size.width, r.size.height]; }
#define DM_FEATURE_MARK(name) do { } while (0)
static double gNow = 100.0;
#define CACurrentMediaTime() (gNow)
static NSMutableArray<NSString *> *gLog;
static void DMLog(NSString *s) { [gLog addObject:s]; }
// Aerial / Zetsu / MilkyWay4
static NSMutableDictionary<NSString *, NSValue *> *gLastWindowFrames;
static NSMutableArray<NSObject *> *gStages;   // (every desktop's windows: DMAerialStagesAll)
static const void *kStageClosingKey = &kStageClosingKey;
static char kBundleKey;
static NSArray<NSObject *> *DMAerialStagesAll(void) { return gStages; }
static NSString *DMStageBundle(NSObject *s) { return objc_getAssociatedObject(s, &kBundleKey); }
static NSSet<NSString *> *gRunning;
static NSSet<NSString *> *DMLiveRunningBundleIDs(void) { return gRunning ?: [NSSet set]; }
static NSMutableArray<NSString *> *gPrewarmQuitSet;   // (the apps the user quit and has not opened since: DMPrewarmQuitAddFromKill)
static NSMutableSet<NSString *> *gBehind;
static void DMBehindDockSet(NSString *b, BOOL behind, NSString *why) { if (!b.length) return; if (behind) [gBehind addObject:b]; else [gBehind removeObject:b]; }
static BOOL gSMOn = YES;
static BOOL DMSMEngine(void) { return gSMOn; }
static CGRect gOpening = {{100, 60}, {800, 600}};   // (where a new window opens: DMOpeningWindowFrameFor)
static CGRect DMOpeningWindowFrameFor(NSString *bundle) { return gOpening; }
static CGRect DMFitInto(CGRect f, CGRect usable) { return MSBDWindowMinFit(f, usable, CGSizeMake(320, 324)); }
// Our Stage Manager engine: a stage is @{@"items": @{window key: attrs}, @"main": @YES/NO}; attrs @{@"f": its whole window, @"full": @YES, @"o": time}
static NSArray *gSMStagesNow;
static int gStagesAsked = 0;
static NSArray *DMSMRecentStages(void) { gStagesAsked++; return gSMStagesNow; }
static BOOL gAppUp = YES;   // (SpringBoard's start: UIKit has no application yet while its constructors run)
@interface UIApplication : NSObject
+ (id)sharedApplication;
@end
@implementation UIApplication
+ (id)sharedApplication { return gAppUp ? @"SpringBoard" : nil; }
@end
static NSDictionary *DMSMStageItemsMap(id al) { id m = [al isKindOfClass:[NSDictionary class]] ? al[@"items"] : nil; return [m isKindOfClass:[NSDictionary class]] ? m : nil; }
static NSString *DMSMItemKey(id it) { return [it isKindOfClass:[NSString class]] ? it : nil; }
static id DMSMStageDisplayIdentity(id al) { return [al[@"main"] boolValue] ? nil : @"tv"; }
static BOOL DMSMIsMainIdentity(id identity) { return !identity; }
static CGSize gMainSize = {1366, 1024}, gTVSize = {1920, 1080};
static CGSize DMSMScreenSizeOfIdentity(id identity) { return DMSMIsMainIdentity(identity) ? gMainSize : gTVSize; }
static BOOL DMSMAttrsFullScreen(id a) { return [a[@"full"] boolValue]; }
static CGRect DMSMWindowFrameOfAttrs(id a, CGSize scr) { NSValue *v = a[@"f"]; return v ? v.CGRectValue : CGRectNull; }
static long long DMSMAttrTimeOr(id a, long long d) { return a[@"o"] ? [a[@"o"] longLongValue] : d; }
static BOOL gSMTurnStartSettled = YES, gMSWSwitching = NO, gGesture = NO;
static BOOL DMSMGestureLive(void) { return gGesture; }
static NSString *gStatePath;
static NSString *DMSMStatePath(void) { return gStatePath; }
static NSMutableDictionary<NSString *, NSNumber *> *gAppExitedAt;
static int gStateWrites = 0;
static NSMutableDictionary<NSString *, NSDictionary *> *DMSMClosedPlaces(void);
static void DMSMStateWrite(void) {   // (as StatusBar.x's: the places with the rest of the engine's state, one file)
    gStateWrites++;
    NSDictionary *closed = DMSMClosedPlacesForFile(DMSMClosedPlaces());
    [(closed.count ? @{@"minimized": @[], @"closed": closed} : @{@"minimized": @[]}) writeToFile:gStatePath atomically:YES];
}

static void DMSMSeenLook(BOOL now);
#include "b5-cut.inc"   // (the tweak's own: the Stage Manager looks, the exit's places, Aerial's opening frame)

static const int kFlavors[] = { 3, 5, 0, -1 };
typedef enum { DMEngineNone = 0, DMEngineMilkyWay, DMEngineAerial, DMEngineZetsu } DMEngine;   // (StatusBar.x's)
static int gAerialFlavor = -1;
static DMEngine gEngine = DMEngineNone;
static DMEngine DMActiveEngine(void) { return gEngine; }
static const DMEngine kEngines[] = { DMEngineAerial, DMEngineZetsu, DMEngineMilkyWay, DMEngineNone };
static BOOL DMCascadeMovesAerialOwn(NSString *me, BOOL preLaunched) {   // (the real a3Sized line and the branch after it, then "return YES")
#include "a3-real.inc"
    return NO;
}

// ---- helpers for the stories ----
static NSString *const kSafari = @"com.apple.mobilesafari", *const kNotes = @"com.apple.mobilenotes";
static NSString *K(NSString *b, NSString *scene) { return DMSMKeyMake(b, [NSString stringWithFormat:@"sceneID:%@-%@", b, scene]); }
static NSDictionary *W(CGRect f, long long o) { return @{@"f": [NSValue valueWithCGRect:f], @"o": @(o)}; }
static NSDictionary *Full(long long o) { return @{@"full": @YES, @"o": @(o)}; }
static NSDictionary *Stage(NSDictionary *items, BOOL main) { return @{@"items": items, @"main": @(main), @"id": [[NSUUID UUID] UUIDString]}; }   // (a new object each time, as SpringBoard's)
static void Reset(void) {
    gLog = [NSMutableArray array]; gNow = 100.0; gSMOn = YES; gSMTurnStartSettled = YES; gMSWSwitching = NO; gGesture = NO;
    gSMSeen = nil; gSMClosedPlaces = nil; gSMClosedOld = NO; gAppExitedAt = [NSMutableDictionary dictionary]; gStateWrites = 0;
    [[NSFileManager defaultManager] removeItemAtPath:gStatePath error:nil];
    gSMStagesNow = @[]; gRunning = [NSSet setWithObjects:kSafari, kNotes, nil];
    gLastWindowFrames = [NSMutableDictionary dictionary]; gStages = [NSMutableArray array]; gBehind = [NSMutableSet set]; gExitKeptPlaces = nil; gPrewarmQuitSet = [NSMutableArray array];
    gMainSize = CGSizeMake(1366, 1024);
}
static void Exit(NSString *b) { gAppExitedAt[b] = @(gNow); NSMutableSet *r = [gRunning mutableCopy]; [r removeObject:b]; gRunning = r; DMAppExitPlaces(b); }
static void Launch(NSString *b) { gRunning = [gRunning setByAddingObject:b]; }
static void Tick(void) { DMSMSeenLook(NO); DMSMClosedLook(nil); }   // (DMSMWatchTurn's two looks, nothing moving)
static BOOL Same(CGRect a, CGRect b) { return fabs(a.origin.x - b.origin.x) < 0.01 && fabs(a.origin.y - b.origin.y) < 0.01 && fabs(a.size.width - b.size.width) < 0.01 && fabs(a.size.height - b.size.height) < 0.01; }
static CGRect Reopen(NSString *b) { return DMSMClosedPlaceOn(b, nil, gMainSize); }
static NSObject *Win(NSString *b) { NSObject *o = [NSObject new]; objc_setAssociatedObject(o, &kBundleKey, b, OBJC_ASSOCIATION_RETAIN_NONATOMIC); [gStages addObject:o]; return o; }

int main(void) {
    @autoreleasepool {
        gStatePath = [NSTemporaryDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"b5-closedplace-%d.plist", getpid()]];
        const CGRect F1 = CGRectMake(40, 70, 700, 560), F2 = CGRectMake(300, 120, 640, 500), F3 = CGRectMake(500, 300, 600, 480);

        // 1. the rules
        check(MSBDClosedPlaceKept(10, 0) && MSBDClosedPlaceKept(10, 9.9) && !MSBDClosedPlaceKept(10, 10) && !MSBDClosedPlaceKept(10, 10.5) && !MSBDClosedPlaceKept(0, 0),
              "rule: a place is kept when the window was seen open with its app running and the app has not exited since (never seen running: none)");
        check(MSBDExitPlaceStepFor(false, false) == MSBDExitPlaceForget && MSBDExitPlaceStepFor(true, false) == MSBDExitPlaceWait
              && MSBDExitPlaceStepFor(true, true) == MSBDExitPlaceStays && MSBDExitPlaceStepFor(false, true) == MSBDExitPlaceStays,
              "rule: an exit forgets the place only with no window open; a window still open waits; the app running again keeps it");
        {   CGRect desk = CGRectMake(0, 48, 1366, 860), other = CGRectMake(140, 150, 700, 560);   // (over F1, its corner 100 x 80 pt away)
            int how = -1; CGRect p = MSBDWindowCascadeIn(F1, &other, 1, desk, 1, &how);
            int how2 = -1; CGRect q = MSBDWindowCascadeIn(CGRectOffset(other, 10, 10), &other, 1, desk, 1, &how2);
            check(how == MSBDCascadeOwnKept && Same(p, F1) && how2 == 1 && !Same(q, CGRectOffset(other, 10, 10)),
                  "trap 3: a window back at its own place stays over another window, moved a step only when its corner sits on the other's (MSBDWindowCascadeIn own)"); }

        // 2. our Stage Manager engine
        Reset();
        NSString *s1 = K(kSafari, @"A"), *s2 = K(kSafari, @"B"), *s3 = K(kSafari, @"C"), *n1 = K(kNotes, @"A");
        gSMStagesNow = @[Stage(@{s1: W(F1, 5), n1: W(F3, 6)}, YES)]; Tick();
        check(CGRectIsNull(Reopen(kSafari)), "Stage Manager: an app with its window open has no closed place (its window keeps Stage Manager's own)");
        gNow = 101.0; gSMStagesNow = @[Stage(@{n1: W(F3, 6)}, YES)]; Tick();
        check(Same(Reopen(kSafari), F1) && gStateWrites == 1, "the report: a window closed while its app runs opens again where it was, at that size (and the place is saved)");
        check(Same(Reopen(kSafari), F1), "  ... and again for its next window (one place per app until it quits, as Aerial, Zetsu and MilkyWay4 keep theirs)");
        Exit(kSafari);
        check(CGRectIsNull(Reopen(kSafari)), "trap 8: the app's exit forgets it -- after a quit its next window is a new one");

        Reset();   // trap 1: the App Switcher's swipe-quit
        gSMStagesNow = @[Stage(@{s1: W(F1, 5)}, YES)]; Tick();
        gNow = 101.0; gSMStagesNow = @[]; Exit(kSafari);   // (the swipe: the window leaves its stage and the app ends while the switcher is up)
        gNow = 106.0; Tick(); Launch(kSafari);
        check(CGRectIsNull(Reopen(kSafari)), "trap 1: an App Switcher swipe-quit leaves no place, though the look runs only after the switcher (decided from the exit, not a time)");
        Reset();
        gSMStagesNow = @[Stage(@{s1: W(F1, 5)}, YES)]; Tick();
        gNow = 100.4; DMSMSeenLook(NO);   // (a look under the App Switcher: the window still there, its app running)
        gNow = 100.5; Exit(kSafari);      // (the swipe ends the app; its item still in the stage a moment)
        gNow = 100.6; gSMStagesNow = @[Stage(@{s1: W(F1, 5)}, YES)]; DMSMSeenLook(NO);   // (seen again, its app ended: not "seen open")
        gNow = 100.7; gSMStagesNow = @[]; gNow = 103.0; Tick(); Launch(kSafari);
        check(CGRectIsNull(Reopen(kSafari)), "  ... also with looks under the App Switcher before and after the app ended, its item still in the stage");
        Reset();
        gSMStagesNow = @[Stage(@{s1: W(F1, 5)}, YES)]; Tick();
        gNow = 100.5; gSMStagesNow = @[]; Tick();   // (the look came before the exit did: the place is taken)
        gNow = 100.7; Exit(kSafari);
        check(CGRectIsNull(Reopen(kSafari)), "  ... and with the look before the exit came: the exit forgets it then");
        Reset();   // a window left in its stage after iPadOS ended the app, closed before the app ran again
        gSMStagesNow = @[Stage(@{s1: W(F1, 5)}, YES)]; Tick();
        gNow = 101.0; Exit(kSafari); gNow = 102.0; gSMStagesNow = @[Stage(@{s1: W(F2, 5)}, YES)]; Tick(); gNow = 103.0; Tick();
        gNow = 104.0; gSMStagesNow = @[]; Tick(); Launch(kSafari);
        check(CGRectIsNull(Reopen(kSafari)), "trap 8 / 1: a window kept after its app ended, closed with the app not running, leaves no place (as Aerial, Zetsu, MilkyWay4: the exit's tick)");
        Reset();
        gSMStagesNow = @[Stage(@{s1: W(F1, 5)}, YES)]; Tick();
        gNow = 101.0; Exit(kSafari); gNow = 102.0; Launch(kSafari); gSMStagesNow = @[Stage(@{s1: W(F2, 5)}, YES)]; Tick();   // (its app runs in it again)
        gNow = 103.0; gSMStagesNow = @[]; Tick();
        check(Same(Reopen(kSafari), F2), "  ... once its app runs in it again, a close leaves its place as any window's");
        Reset();   // never seen running: a stage from before a respring whose app has not started
        gRunning = [NSSet set]; gSMStagesNow = @[Stage(@{s1: W(F1, 5)}, YES)]; Tick(); gNow = 101.0; gSMStagesNow = @[]; Tick(); Launch(kSafari);
        check(CGRectIsNull(Reopen(kSafari)), "a window never seen with its app running leaves no place");

        Reset();   // trap 2: resize, then close at once
        gSMStagesNow = @[Stage(@{s1: W(F1, 5)}, YES)]; Tick();
        gNow = 100.2; gSMStagesNow = @[Stage(@{s1: W(F2, 5)}, YES)]; DMSMSeenLook(YES);   // (our move's drop: at once)
        gNow = 100.25; gSMStagesNow = @[]; Tick();
        check(Same(Reopen(kSafari), F2), "trap 2: a window moved and closed right after opens where the move left it (the drop's look), not where the last tick saw it");
        Reset();
        gSMStagesNow = @[Stage(@{s1: W(F1, 5)}, YES)]; Tick();
        gNow = 100.4; gSMStagesNow = @[Stage(@{s1: W(F2, 5)}, YES)]; Tick();   // (Stage Manager's own resize: a new stage object, the next tick)
        gNow = 100.6; gSMStagesNow = @[]; Tick();
        check(Same(Reopen(kSafari), F2), "  ... a resize Stage Manager made is read at the next tick, not once a second (the stages changed)");

        Reset();   // trap 5 / full screen
        gSMStagesNow = @[Stage(@{s1: W(F1, 5)}, YES)]; Tick();
        gNow = 101.0; gSMStagesNow = @[Stage(@{s1: Full(7)}, YES)]; Tick();
        gNow = 102.0; gSMStagesNow = @[]; Tick();
        check(Same(Reopen(kSafari), F1), "full screen, then closed: the place it had as a window (only its seen time moves on)");
        Reset();
        gSMStagesNow = @[Stage(@{s1: W(F1, 5)}, YES)]; Tick(); gNow = 101.0; gSMStagesNow = @[]; Tick();
        gNow = 102.0; gSMStagesNow = @[Stage(@{s1: Full(8)}, YES)]; Tick();   // (opened again full screen: Open Apps as Windows off)
        check(Same(Reopen(kSafari), F1), "trap 5: an app whose window closed and which then opened full screen still has the place for the green light's way back (the join reads it)");

        Reset();   // trap 9
        gSMStagesNow = @[Stage(@{s1: W(F1, 5), s2: W(F2, 9)}, YES)]; Tick();
        gNow = 101.0; gSMStagesNow = @[]; Tick();
        check(Same(Reopen(kSafari), F2), "trap 9: two windows of one app closed in one look -- the one used last (the window closed last as far as a look can tell)");
        gNow = 102.0; gSMStagesNow = @[Stage(@{s3: W(F3, 11)}, YES)]; Tick(); gNow = 103.0; gSMStagesNow = @[]; Tick();
        check(Same(Reopen(kSafari), F3), "  ... and a window closed later takes over: one place per app, the window closed last (the rule on every engine)");
        Reset();
        gSMStagesNow = @[Stage(@{s1: W(F1, 5), s2: W(F2, 9)}, YES)]; Tick();
        gNow = 101.0; gSMStagesNow = @[Stage(@{s2: W(F2, 9)}, YES)]; Tick();
        check(Same(Reopen(kSafari), F1), "  ... one window of two closed: the app runs, its other window stays open -- the closed one's place (macOS: its next window there, cascaded)");

        Reset();   // trap 6: no turn notes, the gates
        gSMStagesNow = @[Stage(@{s1: W(F1, 5)}, YES)]; Tick();
        gNow = 101.0; gSMStagesNow = @[]; gGesture = YES; Tick();
        BOOL heldGesture = CGRectIsNull(Reopen(kSafari));
        gGesture = NO; gMSWSwitching = YES; BOOL heldSlide = CGRectIsNull(Reopen(kSafari));
        gMSWSwitching = NO; gSMTurnStartSettled = NO; BOOL heldStart = CGRectIsNull(Reopen(kSafari));
        gSMTurnStartSettled = YES;
        check(heldGesture && heldSlide && heldStart, "the look decides nothing under a gesture, a Mac Switcher slide, or before the start has settled (the turn notes' gates)");
        gSMStagesNow = @[Stage(@{n1: W(F3, 6)}, YES), @{@"items": @"not a map", @"main": @YES}];
        check(CGRectIsNull(Reopen(kSafari)), "  ... nor when a stage can't be read (nothing taken for closed)");
        gSMStagesNow = @[Stage(@{n1: W(F3, 6)}, YES)];
        check(Same(Reopen(kSafari), F1), "trap 6 / a quick reopen: the look for the app where its window opens decides at once -- no turn notes, no tick needed");
        Reset();
        gSMStagesNow = @[Stage(@{s1: W(F1, 5), n1: W(F3, 6)}, YES)]; Tick();
        gNow = 100.1; gSMStagesNow = @[]; (void)Reopen(kSafari);
        check(gSMSeen[n1] != nil && !gSMClosedPlaces[kNotes], "  ... and that look is the app's own: another app's closed window waits for the tick's look");
        gSMStagesNow = nil; gNow = 100.2; Tick();
        check(gSMSeen[n1] != nil, "  ... the stages not readable at all: nothing taken for closed");

        Reset();   // the display, a turn
        gSMStagesNow = @[Stage(@{s1: W(F2, 5)}, NO)]; Tick();
        gNow = 101.0; gSMStagesNow = @[]; Tick();
        check(CGRectIsNull(Reopen(kSafari)) && Same(DMSMClosedPlaceOn(kSafari, @"tv", gTVSize), F2), "the TV: a TV window's place is the TV's -- not used on the iPad, used on the TV");
        check(Same(DMSMClosedPlaceOn(kSafari, @"tv", CGSizeMake(3840, 2160)), CGRectMake(600, 240, 1280, 1000)), "  ... scaled for a TV of another size");
        Reset();
        gSMStagesNow = @[Stage(@{s1: W(F1, 5)}, YES)]; Tick(); gNow = 101.0; gSMStagesNow = @[]; Tick();
        CGRect turned = DMSMClosedPlaceIn(gSMClosedPlaces[kSafari], YES, CGSizeMake(1024, 1366));
        check(Same(turned, CGRectMake(40 * 1024.0 / 1366, 70 * 1366.0 / 1024, 700 * 1024.0 / 1366, 560 * 1366.0 / 1024)), "a turn since the close: the place in proportion to the screen as it is (then fitted by the join)");

        Reset();   // trap 8 on this engine: the exit hook's part
        gSMStagesNow = @[Stage(@{s1: W(F1, 5)}, YES)]; Tick(); gNow = 101.0; gSMStagesNow = @[]; Tick();
        gSMOn = NO; Exit(kSafari); gSMOn = YES;
        BOOL otherEngineKeeps = gSMClosedPlaces[kSafari] != nil;
        Launch(kSafari); Exit(kSafari);
        check(otherEngineKeeps && !gSMClosedPlaces[kSafari], "trap 8: the exit forgets the Stage Manager place while the engine runs (another engine's run leaves the engine's file alone)");
        Reset();
        gSMStagesNow = @[Stage(@{s1: W(F1, 5), s2: W(F2, 6)}, YES)]; Tick(); gNow = 101.0; gSMStagesNow = @[Stage(@{s2: W(F2, 6)}, YES)]; Tick();
        gNow = 102.0; Exit(kSafari);
        check(!gSMClosedPlaces[kSafari] && gSMSeen[s2] != nil, "  ... the closed window's place goes; the window still open keeps its record (Stage Manager keeps its size, as it did)");

        Reset();   // a respring: the file
        gSMStagesNow = @[Stage(@{s1: W(F1, 5)}, YES)]; Tick(); gNow = 101.0; gSMStagesNow = @[]; Tick();
        gSMClosedPlaces = nil; gSMSeen = nil;   // (a new SpringBoard)
        check(Same(Reopen(kSafari), F1), "kept across a respring: written with the engine's state, read back at the first use");
        Reset();   // a restart: the apps ended with it, and nothing of ours saw their exits
        gSMStagesNow = @[Stage(@{s1: W(F1, 5), n1: W(F3, 6)}, YES)]; Tick(); gNow = 101.0; gSMStagesNow = @[]; Tick();
        gSMClosedPlaces = nil; gSMSeen = nil; gRunning = [NSSet setWithObject:kNotes]; gNow = 1.0; gStateWrites = 0; Tick();   // (a new SpringBoard, the first tick)
        BOOL written = gStateWrites == 1 && ![NSDictionary dictionaryWithContentsOfFile:gStatePath][@"closed"][kSafari];
        Launch(kSafari);
        check(CGRectIsNull(Reopen(kSafari)) && written, "the first look after a start: an app that does not run any more has no place, in the file neither -- its next window is a new one");
        check(Same(Reopen(kNotes), F3), "  ... an app that still runs keeps its place");
        Reset();
        gSMStagesNow = @[Stage(@{s1: W(F1, 5)}, YES)]; Tick(); gNow = 101.0; gSMStagesNow = @[]; Tick();
        gSMClosedPlaces = nil; gSMSeen = nil; gRunning = [NSSet set]; gNow = 1.0;
        check(CGRectIsNull(Reopen(kSafari)), "  ... also when its window opens before the first tick (asked before the launch)");
        Reset();
        gSMStagesNow = @[Stage(@{s1: W(F1, 5)}, YES)]; Tick(); gNow = 101.0; gSMStagesNow = @[]; Tick();
        gSMClosedPlaces = nil; gSMSeen = nil; gNow = 1.0; Tick(); gRunning = [NSSet set]; gNow = 3.0; Tick();
        check(gSMClosedPlaces[kSafari] != nil, "  ... once: after it an app's own exit decides, as before");
        NSDictionary *bad = DMSMClosedPlacesFromFile(@{kSafari: @{@"f": @[@1, @2, @0, @4], @"s": @[@1366, @1024], @"m": @YES}, K(kNotes, @"A"): @{@"f": @[@1, @2, @3, @4], @"s": @[@1366, @1024], @"m": @YES},
                                                       kNotes: @{@"f": @[@1, @2, @300, @400], @"s": @[@1366, @1024], @"m": @YES}, @"x": @"no", @"y": @{@"f": @[@1, @2, @3, @4], @"s": @[@1366, @1024]}});
        check(bad.count == 1 && bad[kNotes], "  ... anything in the file not as written is left out (an empty frame, a window's key, no display)");
        Reset();
        for (int i = 0; i < kDMSMClosedPlacesMax + 5; i++) {
            NSString *b = [NSString stringWithFormat:@"com.example.app%03d", i];
            Launch(b); gNow = 100.0 + i;
            gSMStagesNow = @[Stage(@{K(b, @"A"): W(F1, i)}, YES)]; Tick(); gNow += 0.5; gSMStagesNow = @[]; Tick();
        }
        check(gSMClosedPlaces.count == kDMSMClosedPlacesMax && !gSMClosedPlaces[@"com.example.app000"] && gSMClosedPlaces[[NSString stringWithFormat:@"com.example.app%03d", kDMSMClosedPlacesMax + 4]],
              "a bound: at most 64 places, the oldest go");

        Reset();   // trap 7: App Window Sizes
        gSMStagesNow = @[Stage(@{s1: W(F1, 5), n1: W(F3, 6)}, YES)]; Tick();
        gNow = 100.5; DMSMClosedPlaceSizeChanged(kSafari);   // (a size picked in Settings, its window open)
        gNow = 101.0; gSMStagesNow = @[Stage(@{s1: W(F1, 7), n1: W(F3, 6)}, YES)]; Tick();   // (used, not moved)
        gNow = 102.0; gSMStagesNow = @[]; Tick();
        check(CGRectIsNull(Reopen(kSafari)) && Same(Reopen(kNotes), F3), "trap 7: a size picked in App Window Sizes while the window is open, the window then closed as it was -- the next opens at that size (another app's place stays)");
        Reset();
        gSMStagesNow = @[Stage(@{s1: W(F1, 5)}, YES)]; Tick(); DMSMClosedPlaceSizeChanged(kSafari);
        gNow = 101.0; gSMStagesNow = @[Stage(@{s1: W(F2, 7)}, YES)]; Tick(); gNow = 102.0; gSMStagesNow = @[]; Tick();
        check(Same(Reopen(kSafari), F2), "  ... moved or resized after that, it is a place of its own again");
        Reset();
        gSMStagesNow = @[Stage(@{s1: W(F1, 5)}, YES)]; Tick(); DMSMClosedPlaceSizeChanged(kSafari);
        gMainSize = CGSizeMake(1024, 1366); gNow = 101.0; gSMStagesNow = @[Stage(@{s1: W(CGRectMake(30, 93, 525, 747), 5)}, YES)]; Tick();
        gNow = 102.0; gSMStagesNow = @[]; Tick();
        check(CGRectIsNull(Reopen(kSafari)), "  ... a turn of the iPad moves it by itself: still none");
        Reset();
        gSMStagesNow = @[Stage(@{s1: W(F1, 5)}, YES)]; DMSMClosedPlaceSizeChanged(kSafari); gNow = 100.1; gSMStagesNow = @[]; Tick();
        check(CGRectIsNull(Reopen(kSafari)), "  ... also a window opened since the last look");
        Reset();
        gSMStagesNow = @[Stage(@{s1: W(F1, 5)}, YES)]; int asked = gStagesAsked; gAppUp = NO; DMSMClosedPlaceSizeChanged(kSafari); gAppUp = YES;
        check(gStagesAsked == asked, "  ... in SpringBoard's start (no application yet) no stage is asked for");

        // 3. Aerial, Zetsu, MilkyWay4 at an app's exit (trap 8)
        Reset(); gSMOn = NO;
        gLastWindowFrames[kSafari] = [NSValue valueWithCGRect:F1]; [gBehind addObject:kSafari];
        Exit(kSafari);
        check(!gLastWindowFrames[kSafari] && ![gBehind containsObject:kSafari] && !gExitKeptPlaces.count, "A / Z / M: no window open at the exit -- its place and its behind-Dock mark go at once, as before");
        Reset(); gSMOn = NO;
        gLastWindowFrames[kSafari] = [NSValue valueWithCGRect:F1]; [gBehind addObject:kSafari];
        NSObject *w = Win(kSafari); Exit(kSafari);
        BOOL kept = gLastWindowFrames[kSafari] && [gBehind containsObject:kSafari];
        DMAppExitPlacesTick(); BOOL waits = gLastWindowFrames[kSafari] != nil;
        [gStages removeObject:w]; DMAppExitPlacesTick();
        check(kept && waits && !gLastWindowFrames[kSafari] && ![gBehind containsObject:kSafari] && !gExitKeptPlaces.count,
              "A / Z / M: a window still open at the exit keeps its place while it is there; gone with the app not running, the place goes (trap 8)");
        Reset(); gSMOn = NO;
        gLastWindowFrames[kSafari] = [NSValue valueWithCGRect:F1];
        w = Win(kSafari); Exit(kSafari); Launch(kSafari); DMAppExitPlacesTick();
        BOOL stays = gLastWindowFrames[kSafari] && !gExitKeptPlaces.count;
        [gStages removeObject:w]; DMAppExitPlacesTick();
        check(stays && gLastWindowFrames[kSafari], "  ... the app running again: the place stays for good (closed while it runs, its next window opens there)");
        Reset(); gSMOn = NO;
        gLastWindowFrames[kSafari] = [NSValue valueWithCGRect:F1];
        w = Win(kSafari); objc_setAssociatedObject(w, kStageClosingKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC); Exit(kSafari);
        check(!gLastWindowFrames[kSafari] && !gExitKeptPlaces.count, "  ... a window being closed (the red light's, Force Quit's, fading out) is not open: forgotten at the exit, as before");
        Reset(); gSMOn = NO;
        gLastWindowFrames[kSafari] = [NSValue valueWithCGRect:F1]; [gBehind addObject:kSafari];
        Win(kSafari); [gPrewarmQuitSet addObject:kSafari]; Exit(kSafari);
        check(!gLastWindowFrames[kSafari] && ![gBehind containsObject:kSafari] && !gExitKeptPlaces.count,
              "  ... the user's quit (the App Switcher's swipe-up, our red light, Force Quit: the prewarm quit set) forgets at once, a window still fading out or not");
        Reset(); gSMOn = NO;
        gLastWindowFrames[kSafari] = [NSValue valueWithCGRect:F1]; w = Win(kSafari); Exit(kSafari); [gLastWindowFrames removeObjectForKey:kSafari]; DMAppExitPlacesTick();
        check(!gExitKeptPlaces.count, "  ... a place forgotten another way meanwhile: nothing left to watch");
        Reset(); gSMOn = NO; Win(kNotes); gLastWindowFrames[kSafari] = [NSValue valueWithCGRect:F1]; Exit(kSafari);
        check(!gLastWindowFrames[kSafari], "  ... another app's window open is not this app's");

        // 4. Aerial 3.0 (trap 4) and Aerial's opening frame
        Reset();
        CGRect usable = CGRectMake(0, 48, 1366, 860);
        check(Same(DMAerialOpeningFor(kSafari, usable), gOpening), "Aerial's opening frame: no place of ours -- where a new window opens (Window Size, or Fill)");
        gLastWindowFrames[kSafari] = [NSValue valueWithCGRect:F1];
        check(Same(DMAerialOpeningFor(kSafari, usable), F1) && Same(DMAerialOpeningFor(kSafari, CGRectNull), gOpening),
              "  ... with one: where we last had it (fitted into the desktop) -- asked by the launch and the cascade alike (no desktop: as before)");
        gLastWindowFrames[kSafari] = [NSValue valueWithCGRect:CGRectMake(1200, 800, 700, 560)];
        check(CGRectContainsRect(usable, DMAerialOpeningFor(kSafari, usable)), "  ... a place past the desktop's edge comes back inside it");
        BOOL a3 = YES, parity = YES, pre = YES, others = YES, none = YES;
        for (int l = 0; l < 2; l++) for (int p = 0; p < 2; p++) for (int fl = 0; fl < 4; fl++) for (int e = 0; e < 4; e++) {
            gAerialFlavor = kFlavors[fl]; gEngine = kEngines[e];
            gLastWindowFrames = [NSMutableDictionary dictionary];
            if (l) gLastWindowFrames[kNotes] = [NSValue valueWithCGRect:F1];
            gLastWindowFrames[kSafari] = [NSValue valueWithCGRect:F2];
            BOOL moves = DMCascadeMovesAerialOwn(kNotes, p);
            if (gAerialFlavor == 3 && gEngine == DMEngineAerial && !p) a3 &= moves;
            if (gAerialFlavor == 3 && gEngine == DMEngineAerial) { gAerialFlavor = 5; parity &= moves == DMCascadeMovesAerialOwn(kNotes, p); gAerialFlavor = 3; }
            if (p) pre &= !moves;
            if (gAerialFlavor == 3 && gEngine != DMEngineAerial) others &= !moves;
            if (gAerialFlavor <= 0) none &= !moves;
        }
        check(a3, "trap 4: Aerial 3.0's own window is moved by the cascade with a last place of ours too -- to it, as 5.x's (it stayed as 3.0 opened it)");
        check(parity, "  ... the same answer as Aerial 5.x's with and without a last place, a tile launch or not (engine parity)");
        check(pre && others && none, "  ... unchanged: never a window launched into its tile, never another engine's, nothing without a working Aerial");
    }
    [[NSFileManager defaultManager] removeItemAtPath:gStatePath error:nil];
    printf("test-closedplace.m: %d passed, %d failed\n", passes, fails);
    return fails > 98 ? 98 : fails;
}
