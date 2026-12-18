// Mac test of the 1.9.0 Mac Switcher animation fixes (245, from the 230 animation audits), test-mswanimfix.sh:
//  F1  DMMSWClose: the close's spring is made and pushed to the render server (CATransaction flush) BEFORE the pick's bring-forward, which runs a
//      turn later -- before, SpringBoard's work for the pick ran first and no frame came for 150-220 ms after the tap. Not animated / turning /
//      no pick: as before. Debug /tmp/msw-pick-first = the order of before (debug builds only).
//  F2  DMMSWOpenShotLater / DMMSWOpenShotTry / DMMSWOpenShotWithoutViewOK: where no picture can be asked without waiting, the view's picture of
//      the desktop under it is taken after the opening's spring (never while a gesture, drag, drop or slide runs; given up after 6 tries), only
//      for the iPad's screen and only with UIKit's screen-without-the-view call. Debug /tmp/msw-openshot-now = before (debug builds only).
// 245c (review 250): F-1 the pick's bring-forward runs inside DMMSWClose's own call, right after the flush (245 queued it for the next turn and
//      whatever came in between -- another display's end, the switch off, another close or a later app switch -- ran before the older pick);
//      debug /tmp/msw-pick-async = 245's next turn. F-3 the picture waits while the screen turns (seen by the tick or not yet: the real
//      DMMSWTurnedSinceBuilt) and a picture of the other shape goes at a turn (DMMSWOpenShotTurned; a half turn keeps it). F-4 iPadOS 15 takes
//      no picture later (its picture without the view has the view in it once shown). F-5 nor while the trackpad's swipe carries a thumbnail,
//      a menu of ours or the Stage Manager notice is over the view.
// The real code is cut out of statusbar/MSBDMacSwitcher.m by the .sh (close.inc, openshot.inc) and run here against a model: a virtual clock and a
// main queue (DMMSWAsync / DMMSWAfter), a trace of every step. Built twice: -DDEBUG=1 (debug flags read) and without (release: flags ignored).
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#include <string.h>

static NSMutableArray<NSString *> *T;
static void ev(NSString *s) { [T addObject:s]; }
#define DMLog(...) ev([@"log " stringByAppendingString:(__VA_ARGS__)])

// ---- the clock and the main queue ----
static double gNow = 100.0;
static double CACurrentMediaTime(void) { return gNow; }
@interface Job : NSObject
@property (nonatomic) double at;
@property (nonatomic) long seq;
@property (nonatomic, copy) dispatch_block_t b;
@end
@implementation Job
@end
static NSMutableArray<Job *> *Q;
static long gSeq = 0;
static void MQEnqueue(double delay, dispatch_block_t b) { Job *j = [Job new]; j.at = gNow + delay; j.seq = gSeq++; j.b = b; [Q addObject:j]; }
static void DMMSWAsync(dispatch_block_t b) { ev(@"queued: next turn"); MQEnqueue(0, b); }
static void DMMSWAfter(double s, dispatch_block_t b) { ev([NSString stringWithFormat:@"queued: after %.2f s", s]); MQEnqueue(s, b); }
// Runs the queue up to time `until` in time order (the clock moves to each job's time); returns how many ran.
static int RunQueue(double until) {
    int n = 0;
    for (;;) {
        Job *best = nil;
        for (Job *j in Q) if (j.at <= until + 1e-9 && (!best || j.at < best.at - 1e-12 || (fabs(j.at - best.at) < 1e-12 && j.seq < best.seq))) best = j;
        if (!best) break;
        [Q removeObject:best];
        if (best.at > gNow) gNow = best.at;
        ev([NSString stringWithFormat:@"turn at +%.3f", gNow - 100.0]);
        best.b();
        n++;
    }
    if (until > gNow) gNow = until;
    return n;
}

// ---- debug flags ----
static NSMutableSet<NSString *> *gFlags;
#if DEBUG
static BOOL DMTestFlag(const char *path) { return [gFlags containsObject:@(path)]; }
#else
static BOOL DMTestFlag(const char *path) { (void)path; return NO; }   // (as a release build has it: statusbar/MSBDCoreInternal.h, DMTestFlag(path) 0)
#endif

// ---- UIKit and Core Animation, as far as the cut code touches them ----
@interface UIView : NSObject
@property (nonatomic, copy) NSString *name;
@property (nonatomic) CGFloat alpha;
@property (nonatomic) BOOL hidden;
@property (nonatomic) CGRect bounds;
@property (nonatomic, strong) NSMutableArray<UIView *> *subviews;
@property (nonatomic, weak) UIView *superview;
@property (nonatomic) CGAffineTransform transform;   // (308: the strip goes back up on the close)
- (void)bringSubviewToFront:(UIView *)v;
@end
@implementation UIView
- (instancetype)init { if ((self = [super init])) { _alpha = 1; _subviews = [NSMutableArray array]; _transform = CGAffineTransformIdentity; } return self; }
- (void)setHidden:(BOOL)h { _hidden = h; if ([_name isEqualToString:@"hilite"]) ev(h ? @"hilite hidden" : @"hilite shown"); }
- (void)bringSubviewToFront:(UIView *)v { ev([@"to front " stringByAppendingString:v.name ?: @"?"]); [_subviews removeObject:v]; [_subviews addObject:v]; }
@end
@interface UIScreen : NSObject
@property (nonatomic) CGRect bounds;
@end
@implementation UIScreen
@end
// (the model's own class under another name: QuartzCore is loaded in this process too, and two classes of one name are undefined; the cut code's
//  [CATransaction flush] reaches this one through the define)
@interface MQCATransaction : NSObject
+ (void)flush;
@end
@implementation MQCATransaction
+ (void)flush { ev(@"flush"); }
@end
#define CATransaction MQCATransaction
// (the iPadOS version the cut code reads: NSProcessInfo under another name, as CATransaction above -- the Mac's own is macOS's)
static NSInteger gMajor = 17;
@interface MQProcessInfo : NSObject
+ (instancetype)processInfo;
@property (nonatomic, readonly) NSOperatingSystemVersion operatingSystemVersion;
@end
@implementation MQProcessInfo
+ (instancetype)processInfo { return [MQProcessInfo new]; }
- (NSOperatingSystemVersion)operatingSystemVersion { return (NSOperatingSystemVersion){ gMajor, 0, 0 }; }
@end
#define NSProcessInfo MQProcessInfo
typedef NS_OPTIONS(NSUInteger, UIViewAnimationOptions) { UIViewAnimationOptionBeginFromCurrentState = 1 << 2, UIViewAnimationOptionCurveEaseInOut = 0 << 16 };
@interface DMMSWTile : UIView
@property (nonatomic, strong) UIView *inner, *label;
@property (nonatomic) CGRect sourceRect;
@end
@implementation DMMSWTile
- (instancetype)init { if ((self = [super init])) { _inner = [UIView new]; _label = [UIView new]; } return self; }
@end
static void (^gSpringDone)(BOOL);
static int gSprings = 0;
static void MSBAnimate(double d, double delay, double damping, UIViewAnimationOptions o, void (^anim)(void), void (^done)(BOOL)) {
    ev([NSString stringWithFormat:@"spring %.2f s damping %.2f made", d, damping]);
    gSprings++;
    if (anim) anim();
    gSpringDone = done;
}
static int gPlaced = 0;
static void DMMSWPlace(UIView *inner, CGRect from, CGRect to) { gPlaced++; }

// ---- the Mac Switcher's state ----
static BOOL gMSWOpen, gMSWClosing, gMSWSwitching, gMSWDropping;
static UIView *gMSWRoot, *gMSWHilite, *gMSWOpenShot, *gMSWSlRoot;
static UIView *gMSWStrip;     // (the desktops' strip, a subview of the root)
static CGFloat gMSWStripH;
static CFTimeInterval gMSWTurnAt;
static NSMutableArray<DMMSWTile *> *gMSWTiles;
static NSUInteger gMSWOpenShotGen;
static NSInteger gMSWOpenShotId, gCurId;
static int gMSWTrack;
static DMMSWTile *gMSWDragTile, *gMSWScrollTile;
static dispatch_block_t gMSWDropFinish;
static CGSize gMSWBuiltSize;
static NSInteger gMSWBuiltTurn, gTurnKey;
static UIScreen *gScreen;
static BOOL gMenusShown, gNoticeShown;
static UIScreen *DMMSWScreen(void) { return gScreen; }
static NSInteger DMMSWTurnKey(void) { return gTurnKey; }
static BOOL DMMenusOfOursShown(void) { return gMenusShown; }
static BOOL DMMSWSMNoticeShown(void) { return gNoticeShown; }
static BOOL gMain = YES, gRM = NO, gPicNil = NO;
static int gHasMethod = 1;
static const double kMSBRMDuration = 0.22;
static BOOL DMMSWIsOpen(void) { return gMSWOpen; }
static void DMMSWDragAbort(void) { ev(@"drag abort"); }
static void DMMSWBringForward(DMMSWTile *t) { ev([@"bring forward " stringByAppendingString:t.name]); }
static void DMMSWTeardown(void) { ev(@"teardown"); gMSWOpen = NO; gMSWClosing = NO; gMSWRoot = nil; }
static NSInteger DMMSWCurId(void) { return gCurId; }
static BOOL DMMSWIsMain(void) { return gMain; }
static BOOL MSBReduceMotion(void) { return gRM; }
static BOOL DMMSWHasMethod(Class c, NSString *sel, NSString *types) {
    ev([NSString stringWithFormat:@"method check %@ %@", sel, types]);
    return c == [UIScreen class] && [sel isEqualToString:@"_snapshotExcludingWindows:withRect:"] ? (BOOL)gHasMethod : NO;
}
static UIView *DMMSWScreenWithoutView(void) {
    ev(@"picture: the screen without the view");
    if (gPicNil) return nil;
    UIView *v = [UIView new]; v.name = @"without"; v.bounds = gScreen.bounds; return v;
}

#include "close.inc"
#include "openshot.inc"

// ---- the checks ----
static int fails = 0, checks = 0;
static void check(BOOL ok, NSString *what) { checks++; if (!ok) fails++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); }
static NSUInteger At(NSArray<NSString *> *t, NSString *prefix) { NSUInteger i = 0; for (NSString *s in t) { if ([s hasPrefix:prefix]) return i; i++; } return NSNotFound; }
static NSUInteger Count(NSArray<NSString *> *t, NSString *prefix) { NSUInteger n = 0; for (NSString *s in t) if ([s hasPrefix:prefix]) n++; return n; }
static void Fresh(void) {
    T = [NSMutableArray array]; Q = [NSMutableArray array]; gFlags = [NSMutableSet set];
    gNow = 100.0; gSpringDone = nil; gSprings = 0; gPlaced = 0;
    gMSWOpen = YES; gMSWClosing = NO; gMSWSwitching = NO; gMSWDropping = NO; gMSWTurnAt = 0; gMSWTrack = 0; gMSWDragTile = nil; gMSWDropFinish = nil; gMSWSlRoot = nil;
    gMSWRoot = [UIView new]; gMSWRoot.name = @"root";
    gMSWHilite = [UIView new]; gMSWHilite.name = @"hilite";
    UIView *back = [UIView new]; back.name = @"background";
    gMSWTiles = [NSMutableArray array];
    for (NSString *n in @[@"Clock", @"Calculator", @"Tips"]) { DMMSWTile *t = [DMMSWTile new]; t.name = n; [gMSWTiles addObject:t]; }
    [gMSWRoot.subviews addObject:back];
    gMSWStrip = [UIView new]; gMSWStrip.name = @"strip"; gMSWStrip.superview = gMSWRoot; gMSWStripH = 150;
    [gMSWRoot.subviews addObject:gMSWStrip];
    [gMSWRoot.subviews addObjectsFromArray:gMSWTiles];
    gMSWOpenShot = nil; gMSWOpenShotGen = 5; gCurId = 3; gMSWOpenShotId = 3; gMain = YES; gRM = NO; gPicNil = NO;
    gMSWScrollTile = nil; gMenusShown = NO; gNoticeShown = NO; gMajor = 17;
    gScreen = [UIScreen new]; gScreen.bounds = CGRectMake(0, 0, 1366, 1024);   // (landscape, as the view was laid out)
    gMSWBuiltSize = CGSizeMake(1366, 1024); gMSWBuiltTurn = 3; gTurnKey = 3;
}
static BOOL TilesAndBackFaded(void) {
    BOOL ok = YES;
    for (UIView *v in gMSWRoot.subviews) if (![v isKindOfClass:[DMMSWTile class]] && v.alpha != 0) ok = NO;
    for (DMMSWTile *t in gMSWTiles) if (t.label.alpha != 0) ok = NO;
    return ok && gPlaced == (int)gMSWTiles.count;
}

// 308 (KT's iPadOS 18.5 recording, 17 Dec): the strip goes back up as it came down, so its thumbnails are not left as squares over the desktop that is
// back already; with Reduce Motion it fades only (as it came in); debug /tmp/msw-close-old = the fade in place, before
static void StripChecks(BOOL debugBuild) {
    Fresh();
    DMMSWClose(nil, YES);
    check(gMSWStrip.alpha == 0 && gMSWStrip.transform.ty == -150 && gMSWStrip.transform.tx == 0 && gMSWStrip.transform.a == 1,
          [NSString stringWithFormat:@"308: closed (no pick): the strip fades and goes up by its height in the close's spring (moved %.0f pt)", gMSWStrip.transform.ty]);
    Fresh();
    DMMSWClose(gMSWTiles[0], YES);
    check(gMSWStrip.transform.ty == -150, @"308: closed with a pick: the strip goes up too");
    Fresh(); gRM = YES;
    DMMSWClose(nil, YES);
    check(gMSWStrip.alpha == 0 && CGAffineTransformIsIdentity(gMSWStrip.transform), @"308: Reduce Motion: the strip fades only, in place (as it came in)");
    Fresh();
    gMSWStrip.superview = nil;   // (a strip not in the view: nothing of it moved)
    DMMSWClose(nil, YES);
    check(CGAffineTransformIsIdentity(gMSWStrip.transform), @"308: a strip not in the view's root is left alone");
    Fresh(); [gFlags addObject:@"/tmp/msw-close-old"];
    DMMSWClose(nil, YES);
    if (debugBuild) check(CGAffineTransformIsIdentity(gMSWStrip.transform) && gMSWStrip.alpha == 0, @"308: debug /tmp/msw-close-old: the strip fades in place, as before");
    else check(gMSWStrip.transform.ty == -150, @"308: a release build does not read /tmp/msw-close-old");
    Fresh();
    DMMSWClose(nil, NO);
    check(CGAffineTransformIsIdentity(gMSWStrip.transform) && gSprings == 0, @"308: closed without animation: no spring, the strip not moved (the view goes at once)");
}
static void CloseChecks(BOOL debugBuild) {
    // F1 (245c): animated with a pick -- the spring, the flush, then the pick in the same call
    {
        Fresh();
        DMMSWTile *pick = gMSWTiles[1];
        DMMSWClose(pick, YES);
        NSArray *during = [T copy];
        NSUInteger spring = At(during, @"spring 0.30 s damping 0.92 made"), flush = At(during, @"flush"), front = At(during, @"to front Calculator"), hil = At(during, @"hilite hidden");
        NSUInteger bf = At(during, @"bring forward Calculator");
        check(spring != NSNotFound && flush != NSNotFound && spring < flush && bf != NSNotFound && flush < bf && gMSWClosing && TilesAndBackFaded(),
              @"F1: a pick -- the close's spring is made and flushed to the render server, then the pick's bring-forward runs inside the same call");
        check(At(during, @"drag abort") == 0 && hil < front && front < spring, @"  ... the drag ends first, the highlight goes and the pick is on top of the others before the spring, as before");
        check(At(during, @"queued") == NSNotFound && Count(during, @"bring forward") == 1, @"  ... nothing is queued for a later turn (245c, review 250 F-1), the pick runs once");
        RunQueue(gNow + 5);
        check(Count(T, @"bring forward") == 1, @"  ... and never again later");
        check(At(T, @"teardown") == NSNotFound && gSpringDone != nil, @"  ... the view stays until the spring ends");
        gSpringDone(YES);
        check(Count(T, @"teardown") == 1 && !gMSWOpen, @"  ... then it is torn down, once");
    }
    // F1 (245c, review 250 F-1): what lands after the tap -- another display's end / the switch off / the screen off (each tears the view down),
    // another close, or the user's next app switch -- comes after the pick, never before it: the pick is not left waiting for a later turn
    {
        NSArray *later = @[@"another display ends (the session torn down)", @"another close (Esc, Home, the screen off: closing already)", @"the user's next app switch"];
        for (int k = 0; k < 3; k++) {
            Fresh();
            DMMSWTile *pick = gMSWTiles[2];
            DMMSWClose(pick, YES);
            ev(@"LATER");
            if (k == 0) DMMSWTeardown();
            else if (k == 1) DMMSWClose(nil, NO);
            else ev(@"bring forward the user's next app");
            RunQueue(gNow + 5);
            NSUInteger bf = At(T, @"bring forward Tips"), lt = At(T, @"LATER");
            check(Count(T, @"bring forward Tips") == 1 && bf < lt && (k != 1 || Count(T, @"teardown") == 0),
                  [NSString stringWithFormat:@"  ... %@ after the tap: the pick already ran, before it; nothing of the pick after it", later[k]]);
        }
    }
    // F1: animated without a pick (Esc, Mission Control key, a tap on the background)
    {
        Fresh();
        DMMSWClose(nil, YES);
        RunQueue(gNow + 1);
        check(gSprings == 1 && At(T, @"flush") == NSNotFound && At(T, @"bring forward") == NSNotFound && At(T, @"queued") == NSNotFound && TilesAndBackFaded(),
              @"F1: no pick -- the spring only, no flush, nothing queued, as before");
    }
    // not animated / no root / turning: everything at once, as before
    for (int k = 0; k < 3; k++) {
        Fresh();
        if (k == 1) gMSWTurnAt = 99.0;
        DMMSWTile *pick = gMSWTiles[0];
        DMMSWClose(pick, k != 0);
        NSArray *during = [T copy];
        check(gSprings == 0 && At(during, @"bring forward Clock") != NSNotFound && At(during, @"bring forward Clock") < At(during, @"hilite hidden") && At(during, @"hilite hidden") < At(during, @"teardown")
              && At(during, @"queued") == NSNotFound && At(during, @"flush") == NSNotFound,
              k == 0 ? @"not animated with a pick: the pick, then the teardown at once, as before" : k == 1 ? @"  ... the screen turning: the same" : @"  ... (again, animated=YES with the turn over: the spring, see above)");
        if (k == 1) break;
    }
    {
        Fresh();
        gMSWRoot = nil;
        DMMSWClose(gMSWTiles[2], YES);
        check(gSprings == 0 && At(T, @"bring forward Tips") != NSNotFound && At(T, @"teardown") != NSNotFound && At(T, @"queued") == NSNotFound, @"  ... no view built (no root): the pick, then the teardown at once, as before");
    }
    // closing already / not open
    {
        Fresh(); gMSWClosing = YES;
        DMMSWClose(gMSWTiles[0], YES);
        check(T.count == 0, @"closing already: nothing (a second Esc or tap while the spring runs)");
        Fresh(); gMSWOpen = NO;
        DMMSWClose(gMSWTiles[0], YES);
        check(T.count == 0, @"  ... not open: nothing");
    }
    // the debug flags: the order of before 245 (pick first), 245's next turn (debug builds only)
    {
        Fresh(); [gFlags addObject:@"/tmp/msw-pick-first"];
        DMMSWTile *pick = gMSWTiles[1];
        DMMSWClose(pick, YES);
        NSUInteger bf = At(T, @"bring forward Calculator"), spring = At(T, @"spring 0.30");
        if (debugBuild) check(bf != NSNotFound && spring != NSNotFound && bf < spring && At(T, @"flush") == NSNotFound && At(T, @"queued") == NSNotFound,
                              @"debug /tmp/msw-pick-first: the pick first, then the spring, nothing queued (the order of before)");
        else {
            RunQueue(gNow);
            check(spring < At(T, @"flush") && At(T, @"bring forward Calculator") > At(T, @"flush") && Count(T, @"bring forward") == 1 && At(T, @"queued") == NSNotFound,
                  @"release build: /tmp/msw-pick-first is not read (the new order)");
        }
    }
    {
        Fresh(); [gFlags addObject:@"/tmp/msw-pick-async"];
        DMMSWTile *pick = gMSWTiles[1];
        DMMSWClose(pick, YES);
        NSArray *during = [T copy];
        RunQueue(gNow);
        if (debugBuild) check(At(during, @"bring forward") == NSNotFound && Count(during, @"queued: next turn") == 1 && At(during, @"queued: next turn") > At(during, @"flush")
                              && Count(T, @"bring forward Calculator") == 1 && At(T, @"bring forward") > At(T, @"turn at"),
                              @"debug /tmp/msw-pick-async: the pick queued for the next turn after the flush (245's way)");
        else check(At(during, @"bring forward Calculator") > At(during, @"flush") && At(during, @"queued") == NSNotFound && Count(T, @"bring forward") == 1,
                   @"release build: /tmp/msw-pick-async is not read (the pick in the same call)");
    }
}

// One opening's picture: DMMSWOpenShotLater as DMMSWOpenNow calls it, then the queue run to `until` seconds after it.
static BOOL Later(double until) { BOOL r = DMMSWOpenShotLater(gMSWOpenShotGen, gCurId); RunQueue(100.0 + until); return r; }
static double TakenAt(void) {   // (seconds after the call when the picture was taken: the turn just before it)
    NSUInteger i = At(T, @"picture: the screen without the view");
    if (i == NSNotFound) return -1;
    for (NSInteger k = (NSInteger)i; k >= 0; k--) if ([T[k] hasPrefix:@"turn at +"]) return [[T[k] substringFromIndex:9] doubleValue];
    return -1;
}

static void OpenShotChecks(BOOL debugBuild) {
    {
        Fresh();
        BOOL r = DMMSWOpenShotLater(gMSWOpenShotGen, gCurId);
        NSArray *during = [T copy];
        check(r && At(during, @"picture:") == NSNotFound && gMSWOpenShot == nil && Count(during, @"queued: after 0.76 s") == 1 && At(during, @"queued: next turn") == NSNotFound,
              @"F2: iPad's screen, UIKit's call there: YES (the caller takes no picture now), none taken inside the call, one timer (no block for the next turn: the opening commits first)");
        RunQueue(100.0 + 0.75);
        check(At(T, @"picture:") == NSNotFound, @"  ... not before the opening's spring (0.36 s) + 0.40 s has passed (none at +0.75 s)");
        RunQueue(100.0 + 0.77);
        check(gMSWOpenShot && [gMSWOpenShot.name isEqualToString:@"without"] && fabs(TakenAt() - 0.76) < 0.005 && Count(T, @"picture:") == 1,
              @"  ... taken at +0.76 s, without the view's window, kept for a switch from the strip");
        check(At(T, @"log [macswitcher] the view's picture of the desktop under it: in after the opening") != NSNotFound, @"  ... and logged");
        RunQueue(100.0 + 10);
        check(Count(T, @"picture:") == 1, @"  ... once");
    }
    {
        Fresh(); gRM = YES;
        Later(0.61);
        check(gMSWOpenShot == nil, @"  ... Reduce Motion (0.22 s opening): not before +0.62 s");
        RunQueue(100.0 + 0.63);
        check(gMSWOpenShot != nil && fabs(TakenAt() - 0.62) < 0.005, @"  ... taken at +0.62 s");
    }
    {
        Fresh(); gMain = NO;
        BOOL r = Later(5);
        check(!r && T.count == 0, @"another display: NO, nothing queued (its picture is taken before the view shows, as before)");
    }
    {
        Fresh(); gMSWOpenShotGen = 5;
        Later(0.1); gMSWOpenShotGen++;   // (DMMSWOpenShotDrop: a window dragged away, the view closed and opened again)
        RunQueue(100.0 + 5);
        check(gMSWOpenShot == nil && At(T, @"picture:") == NSNotFound, @"  ... the picture dropped meanwhile (a later opening, a window moved): none taken");
    }
    NSArray *names = @[@"the view closed", @"the view closing", @"a switch running", @"another desktop now", @"a picture there already"];
    for (int k = 0; k < 5; k++) {
        Fresh();
        Later(0.2);
        UIView *had = nil;
        if (k == 0) gMSWOpen = NO; else if (k == 1) gMSWClosing = YES; else if (k == 2) gMSWSwitching = YES; else if (k == 3) gCurId = 4;
        else { had = [UIView new]; had.name = @"gesture"; gMSWOpenShot = had; }
        RunQueue(100.0 + 5);
        check(At(T, @"picture:") == NSNotFound && gMSWOpenShot == had && Count(T, @"queued: after 0.30") == 0, [NSString stringWithFormat:@"  ... %@ when it is due: none taken, no retry", names[k]]);
    }
    NSArray *busy = @[@"a gesture followed", @"a window dragged", @"a drop landing", @"a drop to finish", @"a slide"];
    for (int k = 0; k < 5; k++) {
        Fresh();
        Later(0.5);
        if (k == 0) gMSWTrack = 2; else if (k == 1) gMSWDragTile = gMSWTiles[0]; else if (k == 2) gMSWDropping = YES; else if (k == 3) gMSWDropFinish = ^{}; else { gMSWSlRoot = [UIView new]; }
        RunQueue(100.0 + 0.76 + 0.3 * 2 + 0.001);
        BOOL waited = At(T, @"picture:") == NSNotFound && Count(T, @"queued: after 0.30 s") == 3;
        if (k == 0) gMSWTrack = 0; else if (k == 1) gMSWDragTile = nil; else if (k == 2) gMSWDropping = NO; else if (k == 3) gMSWDropFinish = nil; else gMSWSlRoot = nil;
        RunQueue(100.0 + 0.76 + 0.3 * 3 + 0.001);
        check(waited && gMSWOpenShot != nil && fabs(TakenAt() - (0.76 + 0.9)) < 0.005, [NSString stringWithFormat:@"  ... %@ when it is due: asked again every 0.3 s, taken once it is over (%@)", busy[k], waited ? @"waited" : @"did not wait"]);
    }
    {
        Fresh();
        Later(0.5); gMSWTrack = 1;
        RunQueue(100.0 + 20);
        check(gMSWOpenShot == nil && Count(T, @"queued: after 0.30 s") == 6 && At(T, @"picture:") == NSNotFound
              && At(T, @"log [macswitcher] the view's picture of the desktop under it: none (the view stayed busy)") != NSNotFound,
              @"  ... busy all along: 6 more tries, then none (logged) -- a switch from the strip takes the screen then");
    }
    {
        Fresh(); gPicNil = YES;
        Later(1);
        check(gMSWOpenShot == nil && At(T, @"log [macswitcher] the view's picture of the desktop under it: not drawn") != NSNotFound, @"  ... UIKit gave no picture: none kept, logged");
    }
    {
        Fresh(); [gFlags addObject:@"/tmp/msw-openshot-now"];
        BOOL r = Later(5);
        if (debugBuild) check(!r && At(T, @"queued") == NSNotFound, @"debug /tmp/msw-openshot-now: NO (the picture now, as before)");
        else check(r && gMSWOpenShot != nil, @"release build: /tmp/msw-openshot-now is not read");
    }
    // 245c (review 250 F-3 / F-5): more ways the view is busy when the picture is due, each asked again every 0.3 s and taken once it is over
    NSArray *busy2 = @[@"the screen turning (the tick saw it)", @"the screen the other way round (the tick not yet)", @"a half turn (the tick not yet)",
                       @"the trackpad's swipe carrying a thumbnail", @"a menu of ours over the view", @"the Stage Manager notice over the view"];
    for (int k = 0; k < 6; k++) {
        Fresh();
        Later(0.5);
        if (k == 0) gMSWTurnAt = 100.45; else if (k == 1) gScreen.bounds = CGRectMake(0, 0, 1024, 1366); else if (k == 2) gTurnKey = 4;
        else if (k == 3) gMSWScrollTile = gMSWTiles[0]; else if (k == 4) gMenusShown = YES; else gNoticeShown = YES;
        RunQueue(100.0 + 0.76 + 0.3 * 2 + 0.001);
        BOOL waited = At(T, @"picture:") == NSNotFound && Count(T, @"queued: after 0.30 s") == 3;
        // (over: the turn settled and the view was laid out again for the screen now -- DMMSWTick: gMSWTurnAt 0, DMMSWBuildRoot --, or the rest ended)
        if (k == 0) gMSWTurnAt = 0; else if (k == 1) gMSWBuiltSize = CGSizeMake(1024, 1366); else if (k == 2) gMSWBuiltTurn = 4;
        else if (k == 3) gMSWScrollTile = nil; else if (k == 4) gMenusShown = NO; else gNoticeShown = NO;
        RunQueue(100.0 + 0.76 + 0.3 * 3 + 0.001);
        check(waited && gMSWOpenShot != nil && fabs(TakenAt() - (0.76 + 0.9)) < 0.005 && CGSizeEqualToSize(gMSWOpenShot.bounds.size, gScreen.bounds.size),
              [NSString stringWithFormat:@"245c: %@ when it is due: asked again every 0.3 s, taken once it is over, of the screen's shape then (%@)", busy2[k], waited ? @"waited" : @"did not wait"]);
    }
    {   // the real DMMSWTurnedSinceBuilt (the tick's own test of a turn)
        Fresh(); BOOL a = DMMSWTurnedSinceBuilt();
        gTurnKey = 4; BOOL b = DMMSWTurnedSinceBuilt();
        gMain = NO; BOOL c = DMMSWTurnedSinceBuilt();
        gScreen.bounds = CGRectMake(0, 0, 1024, 1366); BOOL d = DMMSWTurnedSinceBuilt();
        gMain = YES; gTurnKey = 3; BOOL e = DMMSWTurnedSinceBuilt();
        check(!a && b && !c && d && e, @"245c F-3: DMMSWTurnedSinceBuilt -- as laid out: NO; a half turn: YES on the iPad, NO on another display (never turned); the other way round: YES on both");
    }
    {   // a turn while open (DMMSWTick calls DMMSWOpenShotTurned as it sees it)
        Fresh(); Later(1);
        NSUInteger gen = gMSWOpenShotGen;
        BOOL had = gMSWOpenShot != nil;
        gScreen.bounds = CGRectMake(0, 0, 1024, 1366);
        DMMSWOpenShotTurned();
        check(had && gMSWOpenShot == nil && gMSWOpenShotGen == gen + 1 && At(T, @"log [macswitcher] the screen turned: the view's picture of the desktop under it is of the other shape") != NSNotFound,
              @"245c F-3: a turn to the other shape: the picture taken before it goes at once (logged)");
        Fresh(); Later(1);
        gen = gMSWOpenShotGen; gTurnKey = 4;
        DMMSWOpenShotTurned();
        check(gMSWOpenShot != nil && gMSWOpenShotGen == gen, @"  ... a half turn (the same shape): kept, as before");
        Fresh(); Later(0.2);
        gen = gMSWOpenShotGen;
        gScreen.bounds = CGRectMake(0, 0, 1024, 1366); gMSWTurnAt = 100.2;
        DMMSWOpenShotTurned();
        BOOL kept = gMSWOpenShotGen == gen && gMSWOpenShot == nil;
        RunQueue(100.0 + 0.76 + 0.3 + 0.001);
        BOOL none = At(T, @"picture:") == NSNotFound;
        gMSWTurnAt = 0; gMSWBuiltSize = CGSizeMake(1024, 1366);   // (settled: laid out again)
        RunQueue(100.0 + 0.76 + 0.6 + 0.001);
        check(kept && none && gMSWOpenShot != nil && CGSizeEqualToSize(gMSWOpenShot.bounds.size, CGSizeMake(1024, 1366)),
              @"  ... none taken yet: nothing given up; the one to come waits for the turn to settle and is of the new shape");
    }
    {   // review 250 F-4: iPadOS 15 takes no picture later; 16-18 do
        Fresh(); gMajor = 15;
        BOOL r15 = Later(5);
        BOOL none15 = At(T, @"queued") == NSNotFound && gMSWOpenShot == nil;
        Fresh(); gMajor = 16; BOOL r16 = Later(5);
        Fresh(); gMajor = 18; BOOL r18 = Later(5);
        check(!r15 && none15 && r16 && r18, @"245c F-4: iPadOS 15: NO, nothing queued (the waiting picture now, before the view shows); iPadOS 16 and 18: YES");
    }
}

int main(int argc, char **argv) {
    @autoreleasepool {
#if DEBUG
        BOOL debugBuild = YES;
#else
        BOOL debugBuild = NO;
#endif
        if (argc > 1 && !strcmp(argv[1], "nomethod")) {   // (its own process: DMMSWOpenShotWithoutViewOK keeps its first answer)
            Fresh(); gHasMethod = 0;
            BOOL r = Later(5);
            check(!r && At(T, @"method check _snapshotExcludingWindows:withRect: @@:@{CGRect={CGPoint=dd}{CGSize=dd}}") != NSNotFound && At(T, @"queued") == NSNotFound,
                  @"F2: no UIKit call for the screen without the view: NO (the waiting picture now, as before)");
            Fresh(); gHasMethod = 1;
            r = Later(5);
            check(!r && At(T, @"method check") == NSNotFound, @"  ... read once: still NO later");
        } else {
            CloseChecks(debugBuild);
            StripChecks(debugBuild);
            OpenShotChecks(debugBuild);
            Fresh();
            Later(0); Later(0);
            check(Count(T, @"method check") == 0, @"F2: UIKit's call is looked up once per SpringBoard (none on later openings)");
        }
        printf("%d checks, %d failed (%s build)\n", checks, fails, debugBuild ? "debug" : "release");
        return fails ? 1 : 0;
    }
}
