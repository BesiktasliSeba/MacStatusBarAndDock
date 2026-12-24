// test-latescenefull.m -- see test-latescenefull.sh. Stand-ins for the screen, a scene and its settings; the code under test is cut.h (the shipped functions).
// Times and frames are those of the iPad's own log (iPadOS 15.6.1, an 11-inch screen in landscape 3): the window gone at 0, the scene there 0.18 s later, then
// the engine's frame {{42, -234}, {943, 668}}; the app laid itself out 668 points wide.
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include "DisplayTurn.h"
#if defined(__x86_64__)
#define MSG_RECT objc_msgSend_stret
#else
#define MSG_RECT objc_msgSend
#endif

static double T = 1000.0;
#define CACurrentMediaTime() T
static NSString *NSStringFromCGRect(CGRect r) { return [NSString stringWithFormat:@"{{%g, %g}, {%g, %g}}", r.origin.x, r.origin.y, r.size.width, r.size.height]; }
static BOOL gVerbose = NO;
static void DMLog(NSString *s) { if (gVerbose) printf("      %s\n", s.UTF8String); }
static BOOL gSwitchOff = NO;
static BOOL DMTestFlag(const char *p) { return gSwitchOff && !strcmp(p, "/tmp/msb-nofullowed"); }
#define DM_FEATURE_MARK(x) do {} while (0)

@interface UIView : NSObject @end
@implementation UIView @end
@interface UIScreen : NSObject + (UIScreen *)mainScreen; - (CGRect)bounds; @end
static long gScreenOri = 3;
@implementation UIScreen
+ (UIScreen *)mainScreen { static UIScreen *s; if (!s) s = [UIScreen new]; return s; }
- (CGRect)bounds { return gScreenOri >= 3 ? CGRectMake(0, 0, 1194, 834) : CGRectMake(0, 0, 834, 1194); }
@end

@interface Settings : NSObject <NSMutableCopying>
@property (nonatomic) CGRect frame;
@property (nonatomic) long long interfaceOrientation;
@end
@implementation Settings
- (id)mutableCopyWithZone:(NSZone *)z { Settings *c = [Settings new]; c.frame = self.frame; c.interfaceOrientation = self.interfaceOrientation; return c; }
@end
@interface Scene : NSObject
@property (nonatomic, copy) NSString *identifier;
@property (nonatomic, strong) Settings *settings;   // (what its app got last)
@end
@implementation Scene @end

typedef enum { DMEngineAerial = 1, DMEngineOther = 2 } DMEngine;
static DMEngine gEngine = DMEngineAerial;
static DMEngine DMActiveEngine(void) { return gEngine; }
static int gAerialFlavor = 5;
static NSString *gFullFrameGuardBundle; static CFTimeInterval gFullFrameGuardUntil;
static const void *kStageClosingKey = &kStageClosingKey;
static int gPid; static BOOL gEnding;                             // (the app's process: 0 none, -1 starting; its quit still under way)
static int MSBDCoreAppPid(NSString *b) { return gPid; }
static BOOL MSBDWin_DMAppIsEnding(NSString *b) { return gEnding; }
static NSMutableDictionary<NSString *, UIView *> *gStages;     // app -> its window
static NSMutableDictionary<NSString *, Scene *> *gScenes;      // app -> the scene our hook has seen
static UIView *DMStageForBundle(NSString *b) { return gStages[b]; }
static id DMSceneForBundle(NSString *b) { return gScenes[b]; }
static NSString *DMBundleOfSceneID(id scene) { NSString *i = [scene valueForKey:@"identifier"]; return [[i substringFromIndex:8] componentsSeparatedByString:@"-"].firstObject; }
static long DMRealInterfaceOrientation(void) { return gScreenOri; }
static long gSceneFullOrientation = 0;
static void (^gNextSceneFrameDone)(void);
static BOOL DMSetSceneFrame(id scene, CGRect f);
static long gResetSeq = 0;
static NSMutableSet<NSNumber *> *gResetLaidOut;
// NSProcessInfo says this Mac's version: the code asks for iPadOS 15
@interface NSProcessInfo (T) @end
static NSOperatingSystemVersion v15(id s, SEL c) { return (NSOperatingSystemVersion){15, 6, 1}; }

#include "cut.h"

static void send(Scene *sc, CGRect f, long o) {   // an update as it comes in: the two-argument hook's guard, then the last step before the app has it
    Settings *s = [Settings new]; s.frame = f; s.interfaceOrientation = o;
    id out = hook_guard(sc, s);
    gScenes[DMBundleOfSceneID(sc)] = sc;   // (seen by the hook from now on)
    out = DMWindowSettingsForApp(sc, out);
    sc.settings = [out mutableCopy];
}
static BOOL DMSetSceneFrame(id scene, CGRect f) { send(scene, f, gSceneFullOrientation ?: ((Scene *)scene).settings.interfaceOrientation); return YES; }
static CGSize layout(Scene *sc) {   // the size its app lays itself out for: the frame's, turned for a landscape scene
    CGSize z = sc.settings.frame.size;
    return sc.settings.interfaceOrientation >= 3 ? CGSizeMake(z.height, z.width) : z;
}
static Scene *newScene(NSString *app) { Scene *s = [Scene new]; s.identifier = [NSString stringWithFormat:@"sceneID:%@-default", app]; s.settings = [Settings new]; return s; }
static void fresh(void) { T += 100; gStages = [NSMutableDictionary dictionary]; gScenes = [NSMutableDictionary dictionary]; gFullFrameGuardBundle = nil; gFullFrameGuardUntil = 0; gAerialFlavor = 5; gEngine = DMEngineAerial; gScreenOri = 3; gSwitchOff = NO; gPid = 4711; gEnding = NO; }
static int fails = 0, n = 0;
static void ck(BOOL ok, NSString *what, Scene *sc) {
    n++; if (!ok) fails++;
    printf("%s  %s (frame %s, orientation %lld: laid out %g x %g)\n", ok ? "PASS" : "FAIL", what.UTF8String, NSStringFromCGRect(sc.settings.frame).UTF8String, sc.settings.interfaceOrientation, layout(sc).width, layout(sc).height);
}
#define SIZE(sc, w, h) CGSizeEqualToSize(layout(sc), CGSizeMake(w, h))

int main(int argc, char **argv) { @autoreleasepool {
    gVerbose = argc > 1;
    method_setImplementation(class_getInstanceMethod([NSProcessInfo class], @selector(operatingSystemVersion)), (IMP)v15);
    NSString *A = @"t.app", *B = @"t.other";
    const CGRect late = CGRectMake(42, -234, 943, 668);   // (the log's)

    fresh(); { Scene *s = newScene(A);   // the log: the window gone, then the scene, then the engine's frame for that window
        DMResetSceneFrameForBundle(A); T += 0.18; send(s, late, 3);
        ck(SIZE(s, 1194, 834), @"the window gone before the scene came: the app has the full screen", s);
        T += 0.02; send(s, late, 3); T += 0.5; send(s, CGRectMake(125, 131, 643, 931), 3);
        ck(SIZE(s, 1194, 834), @"... the engine's later frames for that window too", s);
        send(s, late, 1);
        ck(SIZE(s, 1194, 834) && s.settings.interfaceOrientation == 3, @"... and one in the engine's own portrait: the screen's orientation", s); }
    fresh(); gScreenOri = 4; { Scene *s = newScene(A); DMResetSceneFrameForBundle(A); T += 0.18; send(s, late, 4); ck(SIZE(s, 1194, 834), @"the other landscape", s); }
    fresh(); gScreenOri = 1; { Scene *s = newScene(A); DMResetSceneFrameForBundle(A); T += 0.18; send(s, CGRectMake(42, 100, 668, 943), 1); ck(SIZE(s, 834, 1194), @"portrait", s); }
    fresh(); { Scene *s = newScene(A), *o = newScene(B); DMResetSceneFrameForBundle(A); T += 0.18; gStages[B] = [UIView new]; send(o, CGRectMake(125, 60, 643, 931), 3);
        ck(CGRectEqualToRect(o.settings.frame, MSBDFrameForApp(CGRectMake(125, 60, 643, 931), 3, 834, 1194)), @"another app's window keeps its frame, turned once", o); (void)s; }
    fresh(); { Scene *s = newScene(A); DMResetSceneFrameForBundle(A); T += 0.1;   // a window again (DMAerial5AdoptNewStage ends the guard)
        gStages[A] = [UIView new]; if ([gFullFrameGuardBundle isEqualToString:A]) gFullFrameGuardBundle = nil;
        T += 0.4; send(s, CGRectMake(125, 60, 643, 931), 3); ck(SIZE(s, 931, 643), @"opened as a window again: the window's size", s); }
    fresh(); gPid = -1; { Scene *s = newScene(A); DMResetSceneFrameForBundle(A); T += 0.4; send(s, late, 3); ck(SIZE(s, 1194, 834), @"its process only starting: the full screen", s); }
    for (int e = 0; e < 2; e++) { fresh(); gPid = e ? 4711 : 0; gEnding = e; Scene *s = newScene(A); DMResetSceneFrameForBundle(A); T += 1.0; gPid = 4712; gEnding = NO; send(s, CGRectMake(0, 0, 834, 592), 3);
        ck(SIZE(s, 592, 834), e ? @"its quit still under way, then opened in Split View: its half" : @"quit, then opened in Split View 1 s later: its half", s); }
    fresh(); { Scene *a = newScene(A), *b = newScene(B); gFullFrameGuardBundle = A; gFullFrameGuardUntil = T + 3.0;   // app A went full screen (green), then B's window goes
        T += 1.0; DMResetSceneFrameForBundle(B); T += 0.2; send(a, late, 3); ck(SIZE(a, 1194, 834), @"another app's window goes meanwhile: the app that went full screen keeps the guard", a);
        T += 3.0; DMResetSceneFrameForBundle(B); T += 0.2; send(b, late, 3); ck(SIZE(b, 1194, 834), @"... once that guard is over the other app has it", b); }
    fresh(); { Scene *s = newScene(A); DMResetSceneFrameForBundle(A); T += 3.5; send(s, CGRectMake(0, 0, 834, 592), 3); ck(SIZE(s, 592, 834), @"3.5 s later in Split View: its half", s); }
    fresh(); { Scene *s = newScene(A); gStages[A] = [UIView new]; send(s, CGRectMake(125, 60, 643, 931), 3); [gStages removeObjectForKey:A];   // a window closed with its scene known: as before
        DMResetSceneFrameForBundle(A); ck(SIZE(s, 1194, 834), @"a window closed as ever: the full screen, sent", s);
        T += 0.1; send(s, CGRectMake(0, 0, 834, 592), 3); ck(SIZE(s, 592, 834), @"... and at once in Split View: its half, nothing held", s); }
    fresh(); gAerialFlavor = 3; { Scene *s = newScene(A); DMResetSceneFrameForBundle(A); T += 0.18; send(s, late, 3); ck(CGRectEqualToRect(s.settings.frame, late), @"another build of the engine (it has its own guard): not touched here", s); }
    fresh(); gSwitchOff = YES; { Scene *s = newScene(A); DMResetSceneFrameForBundle(A); T += 0.18; send(s, late, 3); ck(CGRectEqualToRect(s.settings.frame, late), @"its switch turns it off", s); }
    printf("%d checks, %d failed\n", n, fails);
    return fails ? 1 : 0;
} }
