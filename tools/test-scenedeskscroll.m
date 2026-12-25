// test-scenedeskscroll.m: the wheel over a window of ours on an external display, behind the active app there (iPadOS 16 to 18). MSBDSceneDeskScrollLayer
// (statusbar/SceneDesktop.h), DMSceneDeskScrollIsOurs and DMScrollWSWindow (statusbar/MSBDInputRouter.x) are cut out by test-scenedeskscroll.sh and run with
// stand-ins for UIKit's scroll event and SpringBoard's windows: the event is one of the test's, the window it ends at is what UIKit would scroll.
#import <Foundation/Foundation.h>
#import <objc/message.h>
#import <os/lock.h>
#include "../common/SceneDesktopRule.h"
#define MSBD_INTERNAL
#define MSBD_EXT15 1
#define DM_DISPDESK 1
#define DM_FEATURE_MARK(name) do { } while (0)
@interface UIScreen : NSObject
+ (UIScreen *)mainScreen;
@end
@implementation UIScreen
+ (UIScreen *)mainScreen { static UIScreen *m; if (!m) m = [UIScreen new]; return m; }
@end
@interface UIWindowScene : NSObject
@property UIScreen *screen;
@end
@implementation UIWindowScene
@end
@interface UIView : NSObject
@end
@implementation UIView
@end
@interface UIWindow : UIView
@property UIScreen *screen; @property UIWindowScene *windowScene; @property BOOL hidden;
@end
@implementation UIWindow
@end
@interface _UISystemGestureWindow : UIWindow
@end
@implementation _UISystemGestureWindow
@end
@interface SBMainSwitcherWindow : UIWindow
@end
@implementation SBMainSwitcherWindow
@end
@interface SBFloatingDockWindow : UIWindow
@end
@implementation SBFloatingDockWindow
@end
@interface UIEvent : NSObject
@property NSTimeInterval timestamp; @property UIWindow *named; @property CGPoint at; @property BOOL own;
@end
static UIWindow *gSDWinsWin, *gNativeLayer; static UIScreen *gSDScreen;
static BOOL gOurs = YES;      // the point is on a window of ours that no app's window covers (SDPlace's answer)
static UIScreen *DMExternalScreenOf(UIView *v) { UIWindow *w = (UIWindow *)v; UIScreen *s = w.windowScene.screen ?: w.screen; return s && s != UIScreen.mainScreen ? s : nil; }   // (MSBDDisplayRegistry.m)
static BOOL SDOn(UIView *v) { UIScreen *s = gSDScreen; return s && DMExternalScreenOf(v) == s; }
static BOOL MSBDSceneDeskScrollAt(CGPoint p) { return gSDScreen && gOurs; }
static BOOL DMScrollAlsoToLayer(UIEvent *e, UIWindow *layer) { return e.own; }   // (the window server gives our layer its own copy)
static int gNativeAsked = 0;
static BOOL DMNativeScrollIsOurs(UIEvent *e, UIWindow *named) { gNativeAsked++; return !(named && named.screen != gNativeLayer.screen); }
static BOOL DMScrollOldPath(void) { return NO; }
static BOOL DMScrollNone(void) { return NO; }

#include "real.inc"

@implementation UIEvent
- (CGPoint)locationInView:(id)v { return self.at; }
- (void *)_hidEvent { return (__bridge void *)self; }
@end
static id Named(id self, SEL _cmd) { return ((UIEvent *)self).named; }
static int checks = 0, fails = 0;
static void Row(const char *what, UIWindow *got, UIWindow *want) { checks++; BOOL ok = got == want; if (!ok) fails++; printf("%s  %s: %s\n", ok ? "PASS" : "FAIL", what, got == gSDWinsWin ? "our window" : got == gNativeLayer ? "our window on the iPad" : NSStringFromClass([got class]).UTF8String); }
static NSMutableArray *gKeep;
static UIWindow *To(UIWindow *named, double t, BOOL own) { UIEvent *e = [UIEvent new]; e.named = named; e.timestamp = t; e.own = own; [gKeep addObject:e]; return DMScrollWSWindow(e, @selector(description)); }
int main(void) { @autoreleasepool {
    gKeep = [NSMutableArray array]; o_DMScrollWS = Named;
    UIScreen *tv = [UIScreen new], *third = [UIScreen new]; UIWindowScene *scene = [UIWindowScene new]; scene.screen = tv;
    gSDScreen = tv; gSDWinsWin = [UIWindow new]; gSDWinsWin.windowScene = scene; gSDWinsWin.screen = tv;
    gNativeLayer = [UIWindow new]; gNativeLayer.screen = UIScreen.mainScreen;
    // UIKit makes the system gesture window from a display (initWithDisplayConfiguration:): it has a screen and no scene
    _UISystemGestureWindow *all = [_UISystemGestureWindow new]; all.screen = tv;
    SBMainSwitcherWindow *stage = [SBMainSwitcherWindow new]; stage.screen = tv; stage.windowScene = scene;
    SBFloatingDockWindow *dock = [SBFloatingDockWindow new]; dock.screen = tv; dock.windowScene = scene;
    Row("the wheel over our window behind the active app", To(all, 1.0, NO), gSDWinsWin);
    Row("  ... the next notch", To(all, 1.1, NO), gSDWinsWin);
    Row("  ... the same movement for the stage's window as well: once", To(stage, 1.1, NO), stage);
    Row("  ... the third notch", To(all, 1.2, NO), gSDWinsWin);
    Row("only the stage's window hears of it", To(stage, 2.0, NO), gSDWinsWin);
    Row("  ... then the system gesture window, the same movement: once", To(all, 2.0, NO), all);
    Row("our window is the active one: the window server sends it there itself", To(all, 3.0, YES), all);
    Row("  ... its own copy stays its own", To(gSDWinsWin, 3.0, YES), gSDWinsWin);
    gOurs = NO;
    Row("over the app", To(all, 4.0, NO), all);
    gOurs = YES;
    Row("  ... and over our window again, also at that same time for the other window", To(stage, 4.0, NO), gSDWinsWin);
    Row("the Dock's own scroll", To(dock, 5.0, NO), dock);
    _UISystemGestureWindow *pad = [_UISystemGestureWindow new]; pad.screen = UIScreen.mainScreen;
    int asked = gNativeAsked;
    Row("the iPad's own scroll is the iPad's", To(pad, 6.0, NO), gNativeLayer);
    if (gNativeAsked != asked + 1) { fails++; printf("FAIL  the iPad's rule was not asked\n"); }
    _UISystemGestureWindow *other = [_UISystemGestureWindow new]; other.screen = third;
    Row("a scroll on a third display", To(other, 7.0, NO), other);
    gSDWinsWin.hidden = YES;
    Row("our windows hidden there", To(all, 8.0, NO), all);
    gSDWinsWin.hidden = NO; gSDScreen = nil;
    Row("no desktop of ours there", To(all, 9.0, NO), all);
    printf("test-scenedeskscroll: %d rows, %d failed\n", checks, fails);
    return fails ? 1 : 0;
} }
