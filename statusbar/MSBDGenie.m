// MSBDGenie.m -- the Genie's drawing (FB06 part B; the shape and the springs: common/GenieRule.h, how it is used: MSBDGenie.h).
// The window's own layer is bent, with everything in it: the app's live picture, the title bar, the shadow. Core Animation bends a layer by a mesh (a grid of
// points: where each is taken from, where it is drawn) and the render server plays the whole flight by itself from the meshes handed over at its start, so
// a busy SpringBoard does not make it stutter. No picture of the window is taken or kept, and nothing of the window is changed: when the mesh goes, it
// stands where it stood. Points outside the layer are drawn too (that is how it reaches the Dock), and points taken from past its edges bring the shadow
// along (both seen on a Mac with CARenderer, scratchpad 572; a live app window's layer bends: iPadOS 15.6.1 and 18.5, design FB06 3.3).
// Mac test: tools/test-genieview.sh (this very file, Mac Catalyst).
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <dlfcn.h>
#import <mach/mach.h>
#import <unistd.h>
#import <time.h>
#import "MSBDGenie.h"
#include "../common/ReduceMotion.h"
#include "../common/GenieRule.h"
#include "../common/DockSide.h"

#define HIDDEN __attribute__((visibility("hidden")))
#define DM_FEATURE_MARK(name) do { static const char *const dmFeatureMark = "msbd-feature:" name; __asm__ volatile("" :: "r"(dmFeatureMark)); } while (0)
#if DEBUG
HIDDEN void MSBDCoreLogWrite(NSString *line);
#define GLog(...) MSBDCoreLogWrite([@"[genie] " stringByAppendingString:[NSString stringWithFormat:__VA_ARGS__]])
static double GSlow(void) { return access("/tmp/msb-fb06-slow", F_OK) == 0 ? 8.0 : 1.0; }   // (the zoom's own slow motion, for pictures)
#else
#define GLog(...) do { if (0) { (void)[NSString stringWithFormat:__VA_ARGS__]; } } while (0)
static double GSlow(void) { return 1.0; }
#endif

// ---- off after a crash in it ----
// It has no setting: a piece of the crash guard's (tools/crashmap-rules.txt genieMinimize). Off, every window goes with the Scale Effect.
HIDDEN int MSBDCoreDeskCrashSkipped(const char *name);   // (StatusBar.x: one list read per process)
#define MSBD_GENIE_PIECE "genieMinimize"
static BOOL GSkipped(void) { static int s = -1; if (s < 0) s = MSBDCoreDeskCrashSkipped(MSBD_GENIE_PIECE); return s != 0; }

// ---- the mesh ----
typedef struct { CGFloat x, y, z; } GPoint3;
typedef struct { CGPoint from; GPoint3 to; } GVertex;
typedef struct { unsigned int corner[4]; float w[4]; } GFace;
static Class gMesh;
static SEL gMeshMake;
static BOOL GMeshThere(void) {   // (QuartzCore's own maker, its shape checked once: anything else and there is no Genie)
    static int there = -1;
    if (there >= 0) return there;
    gMesh = NSClassFromString(@"CAMutableMeshTransform");
    gMeshMake = NSSelectorFromString(@"meshTransformWithVertexCount:vertices:faceCount:faces:depthNormalization:");
    Method m = gMesh ? class_getClassMethod(gMesh, gMeshMake) : NULL;
    const char *types = m ? method_getTypeEncoding(m) : NULL;
    there = types && strstr(types, "{CGPoint=dd}{CAPoint3D=ddd}") && strstr(types, "[4I][4f]") ? 1 : 0;
    if (!there) GLog(@"no mesh of the known shape here (%s): the Scale Effect", types ?: "none");
    return there;
}
static id GMesh(const MSBDGenie *g, const MSBDGenieBeads *b) {
    CGPoint from[kMSBDGeniePoints], to[kMSBDGeniePoints];
    GVertex v[kMSBDGeniePoints];
    GFace f[kMSBDGenieRows * kMSBDGenieCols];
    MSBDGenieShape(g, b, from, to);
    for (int i = 0; i < kMSBDGeniePoints; i++) v[i] = (GVertex){ { from[i].x / g->w, from[i].y / g->h }, { to[i].x / g->w, to[i].y / g->h, 0 } };
    for (int r = 0; r < kMSBDGenieRows; r++) for (int c = 0; c < kMSBDGenieCols; c++) {
        unsigned a = (unsigned)(r * (kMSBDGenieCols + 1) + c), n = kMSBDGenieCols + 1;
        f[r * kMSBDGenieCols + c] = (GFace){ { a, a + 1, a + n + 1, a + n }, { 0, 0, 0, 0 } };
    }
    id m = ((id (*)(id, SEL, NSUInteger, GVertex *, NSUInteger, GFace *, NSString *))objc_msgSend)(gMesh, gMeshMake, kMSBDGeniePoints, v, kMSBDGenieRows * kMSBDGenieCols, f, @"none");
    // Left alone the render server cuts every face into 64 more, for each picture: 3.8 ms of processor time on a Mac, 0.8 without. The rows stand close
    // enough together: the pictures look the same.
    static SEL smooth; static BOOL can; if (!smooth) { smooth = NSSelectorFromString(@"setSubdivisionSteps:"); can = [gMesh instancesRespondToSelector:smooth]; }
    if (can) ((void (*)(id, SEL, int))objc_msgSend)(m, smooth, 0);
    return m;
}

// ---- smooth enough? (GenieRule.h MSBDGenieWasLate, MSBDGenieCounted) ----
// Two questions to the render server for each flight on the iPad's own screen (its count is not said to be another display's too).
static MSBDGeniePace gPace;
static double GNow(void) { return clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW) / 1e9; }   // (the rest's clock: it goes on while the iPad sleeps)
static uint32_t GPictures(void) {   // (0: cannot be read)
#ifdef MSBD_GENIE_PICTURES
    return MSBD_GENIE_PICTURES();
#else
    static uint32_t (*count)(mach_port_t); static BOOL asked;
    if (!asked) { asked = YES; count = (uint32_t (*)(mach_port_t))dlsym(RTLD_DEFAULT, "CARenderServerGetFrameCounter"); }
    return count ? count(MACH_PORT_NULL) : 0;
#endif
}
static BOOL GOnTheIPad(UIView *w) { UIScreen *s = ([w isKindOfClass:[UIWindow class]] ? (UIWindow *)w : w.window).screen; return !s || s == [UIScreen mainScreen]; }
static void GCount(uint32_t before, uint32_t after, double seconds) {
    if (!before || !after) return;
    long n = (long)(uint32_t)(after - before);
    BOOL late = MSBDGenieWasLate(n, seconds);
    MSBDGenieCounted(&gPace, late, GNow());
    GLog(@"%ld pictures in %.2f s%@%@", n, seconds, late ? @": too few" : @"", late && !MSBDGenieKeepsUp(&gPace, GNow()) ? [NSString stringWithFormat:@", the Scale Effect for %.0f s", gPace.rest] : @"");
}

// ---- a flight ----
@interface MSBDGenieRun : NSObject { @public MSBDGenie funnel; MSBDGenieFlight flight; double lasts, plays; CFTimeInterval began; uint32_t pictures; BOOL counts, over; }
@property (nonatomic, weak) UIView *window;
@property (nonatomic, copy) void (^done)(BOOL finished);
@end
@implementation MSBDGenieRun
@end
static char kRunKey;
static NSString *const kBend = @"msbd.genie.bend", *const kFade = @"msbd.genie.fade";
static NSHashTable<UIView *> *gFlying;
static int gRest;

static MSBDGenieRun *GRunOf(UIView *w) { return w ? objc_getAssociatedObject(w, &kRunKey) : nil; }
// Over: the caller is told first (it hides a window that went in), then the mesh goes, in the same turn.
static void GEnd(MSBDGenieRun *run, BOOL finished) {
    if (!run || run->over) return;
    run->over = YES;
    UIView *w = run.window;
    // (cut short -- an engine or a second show took the window's animations away --: Core Animation tells that as an end like any other, and its few pictures
    //  would pass for a slow iPad)
    if (finished && run->counts && CACurrentMediaTime() - run->began >= 0.9 * run->plays) GCount(run->pictures, GPictures(), run->plays);
    if (w && GRunOf(w) == run) { objc_setAssociatedObject(w, &kRunKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); [gFlying removeObject:w]; }
    void (^done)(BOOL) = run.done; run.done = nil;
    if (w && run->funnel.clips) w.layer.masksToBounds = YES;   // (before the caller is told: a flight begun from there asks for it again)
    if (done) done(finished);
    if (w && !GRunOf(w)) { [w.layer removeAnimationForKey:kBend]; [w.layer removeAnimationForKey:kFade]; }
}
static double GSince(MSBDGenieRun *run) {   // (how far the flight is: by the time the render server began it, once it has)
    CALayer *l = run.window.layer;
    CFTimeInterval began = [l animationForKey:kBend].beginTime;
    double t = began > 0.0 ? [l convertTime:CACurrentMediaTime() fromLayer:nil] - began : CACurrentMediaTime() - run->began;
    return t < 0.0 ? 0.0 : t * run->lasts / run->plays;
}
static BOOL GPlay(MSBDGenieRun *run) {
    UIView *w = run.window;
    run->lasts = MSBDGenieTime(&run->flight);
    int n = (int)ceil(run->lasts / kMSBDGenieStep);
    NSMutableArray *bends = [NSMutableArray arrayWithCapacity:(NSUInteger)n + 1], *fades = [NSMutableArray arrayWithCapacity:(NSUInteger)n + 1], *times = [NSMutableArray arrayWithCapacity:(NSUInteger)n + 1];
    for (int k = 0; k <= n; k++) {
        double t = run->lasts * k / n;
        MSBDGenieBeads b = MSBDGenieBeadsAt(&run->flight, t);
        if (k == n && !run->flight.in) memset(&b, 0, sizeof b);   // (at home exactly: nothing moves when the mesh goes)
        id m = GMesh(&run->funnel, &b);
        if (!m) return NO;
        [bends addObject:m]; [fades addObject:@(k == n ? (run->flight.in ? 0.0 : 1.0) : MSBDGenieSolid(&run->flight, t))]; [times addObject:@((double)k / n)];
    }
    CAKeyframeAnimation *bend = [CAKeyframeAnimation animationWithKeyPath:@"meshTransform"], *fade = [CAKeyframeAnimation animationWithKeyPath:@"opacity"];
    bend.values = bends; fade.values = fades;
    for (CAKeyframeAnimation *a in @[bend, fade]) { a.keyTimes = times; a.duration = run->lasts * GSlow(); a.fillMode = kCAFillModeBoth; a.removedOnCompletion = NO; }
    run->plays = bend.duration > 0.0 ? bend.duration : run->lasts * GSlow();   // (as it was taken: Speedster and tweaks like it shorten every length given to an animation)
    run->began = CACurrentMediaTime();
    if (run->counts) run->pictures = GPictures();
    [CATransaction begin];
    [CATransaction setCompletionBlock:^{ GEnd(run, YES); }];
    [w.layer addAnimation:bend forKey:kBend];
    [w.layer addAnimation:fade forKey:kFade];
    if (run->funnel.clips) w.layer.masksToBounds = NO;   // (its own clip would cut the flight off where the window stood; Core Animation does not animate this one: back in GEnd)
    [CATransaction commit];
    // (the window taken out of its window or SpringBoard asleep on the way: Core Animation may drop the flight without a word)
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((run->plays + 0.3) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ run->counts = NO; GEnd(run, YES); });
    return YES;
}
static int GWay(UIView *w, int side, id<UICoordinateSpace> space) {   // (the Dock's side, in the window's own space: a window may lie turned in it)
    CGPoint far = side == MSBDDockLeft ? CGPointMake(-100, 0) : side == MSBDDockRight ? CGPointMake(100, 0) : CGPointMake(0, 100);
    CGPoint a = [w convertPoint:CGPointZero fromCoordinateSpace:space], b = [w convertPoint:far fromCoordinateSpace:space];
    CGFloat dx = b.x - a.x, dy = b.y - a.y;
    if (fabs(dx) > fabs(dy)) return dx > 0 ? MSBDGenieRight : MSBDGenieLeft;
    return dy < 0 ? MSBDGenieUp : MSBDGenieDown;
}
static BOOL GReady(void) { return gRest == 0 && !GSkipped() && MSBDGenieKeepsUp(&gPace, GNow()) && !MSBReduceMotion() && GMeshThere(); }
BOOL MSBDGenieReady(void) { return GReady(); }
static BOOL GGo(UIView *w, CGRect icon, int side, id<UICoordinateSpace> space, BOOL in, void (^done)(BOOL)) {
    if (!w || ![NSThread isMainThread]) return NO;
    MSBDGenieRun *was = GRunOf(w);
    if (was && was->flight.in == in) { void (^old)(BOOL) = was.done; was.done = done; if (old) old(NO); return YES; }   // (asked for again: it is on its way there)
    BOOL turns = was != nil;
    if (!turns) {
        if (CGRectIsNull(icon) || !space || !GReady()) return NO;
        if (gFlying.allObjects.count >= 2) return NO;   // (a third at the same time goes the quicker way)
        if (!w.window && ![w isKindOfClass:[UIWindow class]]) return NO;
        if (!CGAffineTransformIsIdentity(w.transform)) return NO;   // (the Scale Effect has it: it goes on)
    }
    MSBDGenieRun *run = [MSBDGenieRun new];
    run.window = w;
    if (turns) {
        run->funnel = was->funnel;
        run->flight = MSBDGenieTurn(&was->flight, GSince(was));
    } else {
        if (!MSBDGenieMake(w.bounds.size, [w convertRect:icon fromCoordinateSpace:space], GWay(w, side, space), &run->funnel)) return NO;
        if (w.layer.masksToBounds) MSBDGenieClips(&run->funnel, (w.layer.maskedCorners & 15) == 15 ? w.layer.cornerRadius : 0.0);
        run->flight = MSBDGenieFly(in);
        run->counts = GSlow() == 1.0 && GOnTheIPad(w);
    }
    if (turns) { was->counts = NO; GEnd(was, NO); }
    run.done = done;
    if (!gFlying) gFlying = [NSHashTable weakObjectsHashTable];
    objc_setAssociatedObject(w, &kRunKey, run, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [gFlying addObject:w];
    if (!GPlay(run)) { run.done = nil; GEnd(run, NO); return NO; }
    DM_FEATURE_MARK("genie");
    GLog(@"%@ %@ (%.0f x %.0f, way %d), %.2f s%@", NSStringFromClass([w class]), in ? @"into the Dock" : @"out of the Dock", run->funnel.w, run->funnel.h, run->funnel.way, run->lasts, turns ? @", turned round on its way" : @"");
    return YES;
}
BOOL MSBDGenieIn(UIView *window, CGRect icon, int side, id<UICoordinateSpace> space, void (^done)(BOOL)) { return GGo(window, icon, side, space, YES, done); }
BOOL MSBDGenieOut(UIView *window, CGRect icon, int side, id<UICoordinateSpace> space, void (^done)(BOOL)) { return GGo(window, icon, side, space, NO, done); }
BOOL MSBDGenieFlies(UIView *window) { return GRunOf(window) != nil; }
void MSBDGenieCut(UIView *window) { MSBDGenieRun *run = GRunOf(window); if (run) { run->counts = NO; GEnd(run, YES); } }
void MSBDGenieRest(BOOL rest) { gRest += rest ? 1 : -1; if (gRest < 0) gRest = 0; }
