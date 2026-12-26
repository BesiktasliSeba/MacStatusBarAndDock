// test-ext15quit.m: the real XTVClose (statusbar/Ext15Desktop.m) and the real two halves of a quit (statusbar/MSBDForceQuit.x), cut out by test-ext15quit.sh;
// everything else is a stand-in. The clock is moved by hand: what is due later runs in its order.
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <objc/message.h>
static double gNow = 100;
static NSMutableArray *gLater;
static void later(double s, dispatch_block_t b) { [gLater addObject:@[@(gNow + s), [b copy]]]; }
static void run(double s) {
    double end = gNow + s;
    for (;;) {
        NSArray *next = nil; for (NSArray *e in gLater) if ([e[0] doubleValue] <= end + 1e-9 && (!next || [e[0] doubleValue] < [next[0] doubleValue])) next = e;
        if (!next) break;
        [gLater removeObjectIdenticalTo:next]; gNow = MAX(gNow, [next[0] doubleValue]); ((dispatch_block_t)next[1])();
    }
    gNow = end;
}
#define CACurrentMediaTime() gNow
#define dispatch_after(when, queue, block) later((double)(when) / 1e9, block)
#define dispatch_time(base, ns) (ns)
#define XL(...) (void)[NSString stringWithFormat:__VA_ARGS__]
#define DMLog(...) (void)(__VA_ARGS__)
#define MSBD_INTERNAL static
#include "../common/QuitPurge.h"
@interface UIView : NSObject
@property (nonatomic, strong) UIView *superview; @property (nonatomic) BOOL hidden;
- (void)removeFromSuperview;
@end
@implementation UIView
- (void)removeFromSuperview { _superview = nil; }
@end
@interface MSBExt15TVApp : NSObject
@property (nonatomic, strong) id scene, presenter, oldDisplay; @property (nonatomic, strong) UIView *box; @property (nonatomic) CGRect oldFrame; @property (nonatomic) long oldOrientation;
@property (nonatomic) BOOL leaving, external;
@property (nonatomic, strong) NSNumber *quits;
@end
@implementation MSBExt15TVApp
@end
static NSMutableDictionary<NSString *, MSBExt15TVApp *> *gTVApps; static NSString *gTVActiveBundle; static UIView *gTVWindow;
static void XOverviewEnd(NSString *why, BOOL x) {} static void XTVRememberFrame(NSString *b) {} static void XRefreshDock(void) {} static void XTVFocusNext(NSString *g, NSString *w) {}
static BOOL XTVPictureFirst(BOOL in, BOOL hidden, BOOL tv, BOOL leaving) { return in && !hidden && tv && !leaving; }
static void XAnimateOut(UIView *box, dispatch_block_t done) { later(0.16, done); }
static void XUpdateScene(id scene, void (^b)(id)) {}
// -- the iPad's side: an app is a process number, 0 none; a quit ends it 0.05 s later
static int gPid, gNext = 500, gEnded, gQuits;
static dispatch_block_t gHeld;
static int DMAppPid(NSString *b) { return gPid; }
static void MSBDMemoryForgetHeldOpen(NSString *b) { gHeld = nil; }
static NSMutableDictionary *gWindowLaunchUntil;
static BOOL DMTestFlag(const char *f) { return NO; }
static void DMForceQuitBundle(NSString *b);
#include "ext15quit.inc"
static void ended(NSString *b, int pid) { DMAppEndOver(b, pid); dispatch_block_t h = gHeld; gHeld = nil; if (h) h(); }
static void DMForceQuitBundle(NSString *b) {
    gQuits++; int pid = gPid; DMNoteAppEnding(b, pid); if (![gQuitGoesOn isEqualToString:b]) MSBDMemoryForgetHeldOpen(b);
    later(0.05, ^{ if (gPid == pid) { gPid = 0; gEnded = pid; } later(0.1, ^{ ended(b, pid); }); });
}
// -- the user: opens the app on the TV (as XTVAdd: held while its quit is under way)
static NSString *const B = @"com.example.app";
static void put(void) { MSBExt15TVApp *a = [MSBExt15TVApp new]; a.box = [UIView new]; a.box.superview = gTVWindow; a.scene = B; a.oldDisplay = B; gTVApps[B] = a; }
static void openApp(void) { if (DMAppIsEnding(B)) { gHeld = [^{ openApp(); } copy]; return; } if (!gPid) gPid = gNext++; put(); }
static void fresh(void) { gLater = [NSMutableArray array]; gTVApps = [NSMutableDictionary dictionary]; gTVWindow = [UIView new]; gAppEnding = nil; gHeld = nil; gQuits = gEnded = 0; gNow += 60; gPid = 0; gQuitGoesOn = nil; openApp(); }
static int bad; static void ok(const char *w, BOOL y) { printf("%s  %s\n", y ? "PASS" : "FAIL", w); if (!y) bad = 1; }
int main(void) { @autoreleasepool {
    fresh(); int was = gPid; XTVClose(B); run(2); ok("red on the TV: the window goes and the app is quit, once", gQuits == 1 && gEnded == was && !gPid && !gTVApps[B]);
    fresh(); XTVClose(B); run(0.1); ok("the app counts as ending from the press on, while its window still goes", DMAppIsEnding(B));
    fresh(); XTVClose(B); XTVClose(B); run(2); ok("red pressed twice: one quit", gQuits == 1);
    for (int i = 0; i < 4; i++) {
        double at[] = {0.05, 0.2, 0.3, 0.43};
        fresh(); was = gPid; XTVClose(B); run(at[i]); openApp(); run(3);
        char w[160]; snprintf(w, sizeof w, "opened again %.2f s after red: the old one has ended, the new one is open and stays", at[i]);
        ok(w, gEnded == was && gPid && gPid != was && gTVApps[B] != nil && gQuits == 1);
    }
    fresh(); was = gPid; XTVClose(B); run(0.05); [gTVApps removeObjectForKey:B]; run(2); ok("the TV unplugged while the window goes: the app is quit all the same", gQuits == 1 && gEnded == was);
    fresh(); was = gPid; XTVClose(B); run(0.2); gPid = 0; DMAppEndOver(B, was); openApp(); int now = gPid; run(2); ok("it ended by itself meanwhile and was opened again: the new one is not quit", gPid == now && now != was && !gQuits);
    fresh(); XTVClose(B); run(2); openApp(); was = gPid; run(1); XTVClose(B); run(2); ok("opened later and closed again: quit again", gQuits == 2 && gEnded == was);
    return bad; } }
