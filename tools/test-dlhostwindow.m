// test-dlhostwindow.m -- the Downloads stack on two displays and its words of age (dock/Downloads.m, cut out by test-dlhostwindow.sh, Foundation only).
// Stand-ins: a Dock window per display with its level, SpringBoard's Dock controller answers "shown".
#import <Foundation/Foundation.h>
#include <dlfcn.h>
#include <unistd.h>

@interface UIScreen : NSObject + (UIScreen *)mainScreen; + (NSArray *)screens; @end   // (both displays are there all the time; unplugged: test-dlunplug)
@implementation UIScreen + (UIScreen *)mainScreen { static UIScreen *s; if (!s) s = [UIScreen new]; return s; } + (NSArray *)screens { return @[[self mainScreen]]; } @end
@interface UIWindow : NSObject
@property (nonatomic, strong) UIScreen *screen;
@property (nonatomic) CGFloat windowLevel;
@property (nonatomic, copy) NSString *name;
@end
@implementation UIWindow @end
static const CGFloat kPanelWindowLevel = 1036.0;
BOOL gKeepDockVisible = NO, gDockHoverDismissBlocked = NO;
BOOL DMDockPointerHovering(void) { return NO; }
static __weak UIWindow *gDMDockHostWindow = nil;
static NSMutableDictionary<NSString *, NSNumber *> *gShown;   // (each display's Dock: is it out?)
static NSString *Asked(void) { UIWindow *w = gDMDockHostWindow; return w.name ?: @"none"; }
static BOOL DMFloatingDockIsPresented(void) { return gShown[Asked()].boolValue; }
static void DMFloatingDockPresent(void) { gShown[Asked()] = @YES; }
static void DMFloatingDockDismiss(void) { gShown[Asked()] = @NO; }
static void DMLog(NSString *s) { (void)s; }

@interface Panel : NSObject
@property (nonatomic, strong) id panel;
@property (nonatomic, weak) UIWindow *hostWindow;
@property (nonatomic) CGFloat savedLevel;
@property (nonatomic) BOOL presentedDockOurselves, hostRaised, hostExternal;
- (void)raiseHostWindow:(UIWindow *)window;
- (void)restoreHostWindowIfIdle;
@end
@implementation Panel
#include "dl-host.inc"
@end
#include "dl-age.inc"

static int fails = 0, checks = 0;
static void Check(BOOL ok, NSString *what) { checks++; if (!ok) fails++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); }
static NSString *S(UIWindow *a, UIWindow *b) { return [NSString stringWithFormat:@"iPad's Dock at %.0f, display's at %.0f", a.windowLevel, b.windowLevel]; }

// (its own process for each round: two threads ask for the first word at the same moment)
static _Atomic int gReady;
static NSString *Ask(NSDate *d) {
    gReady++;
    while (gReady < 2) {}
    NSString *s = nil;
    for (int i = 0; i < 300; i++) @autoreleasepool { s = [DMAgeText(d) copy]; }
    return s;
}
static int TwoThreads(void) {
    NSDate *d = [NSDate dateWithTimeIntervalSinceNow:-7200];
    __block NSString *a = nil, *b = nil;
    dispatch_group_t g = dispatch_group_create();
    dispatch_group_async(g, dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{ a = Ask(d); });
    dispatch_group_async(g, dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{ b = Ask(d); });
    dispatch_group_wait(g, DISPATCH_TIME_FOREVER);
    return a.length && [a isEqualToString:b] ? 0 : 3;
}

int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc > 1 && !strcmp(argv[1], "age")) return TwoThreads();
        UIWindow *ipad = [UIWindow new], *tv = [UIWindow new]; ipad.name = @"iPad"; tv.name = @"display";
        ipad.windowLevel = 25; tv.windowLevel = 24;
        gShown = [@{ @"iPad": @YES, @"display": @YES } mutableCopy];
        Panel *p = [Panel new];
        // one display, as ever
        [p raiseHostWindow:ipad]; p.panel = @1;
        Check(ipad.windowLevel == 1036 && gKeepDockVisible, @"the stack opens on the iPad: its Dock over the windows, held");
        p.panel = nil; [p restoreHostWindowIfIdle];
        Check(ipad.windowLevel == 25 && !gKeepDockVisible && !p.hostWindow, @"  ... and closes: back at its own level");
        // opened again on the same Dock while it fades
        [p raiseHostWindow:ipad]; p.panel = nil; [p raiseHostWindow:ipad]; p.panel = @2;
        [p restoreHostWindowIfIdle];   // (the first one's end: a newer panel is open)
        Check(ipad.windowLevel == 1036 && p.savedLevel == 25, @"opened again on the same Dock while the last one fades: still held, its own level kept");
        p.panel = nil; [p restoreHostWindowIfIdle];
        Check(ipad.windowLevel == 25, @"  ... and back when that one closes");
        // the other display's, while the iPad's still fades (a double click on its icon: the first click closes the iPad's stack, the second opens this one)
        [p raiseHostWindow:ipad]; p.panel = nil;
        [p raiseHostWindow:tv]; p.panel = @3;
        Check(ipad.windowLevel == 25 && tv.windowLevel == 1036, [@"the display's stack opens while the iPad's still fades: the iPad's Dock is back, the display's held: " stringByAppendingString:S(ipad, tv)]);
        Check(p.hostWindow == tv && gDMDockHostWindow == tv && gKeepDockVisible, @"  ... and it is the display's Dock that is asked and kept");
        [p restoreHostWindowIfIdle];   // (the end of the iPad's fade)
        Check(tv.windowLevel == 1036, @"  ... the end of the iPad's fade changes nothing");
        p.panel = nil; [p restoreHostWindowIfIdle];
        Check(ipad.windowLevel == 25 && tv.windowLevel == 24 && !gKeepDockVisible, [@"  ... closed: both Docks at their own level (the display's stayed over everything until a respring): " stringByAppendingString:S(ipad, tv)]);
        // the other way round, with a Dock that was not out before
        ipad.windowLevel = 25; tv.windowLevel = 24; p.hostWindow = nil; gDMDockHostWindow = nil; p.presentedDockOurselves = NO;
        gShown[@"display"] = @NO; gShown[@"iPad"] = @YES;
        [p raiseHostWindow:tv]; BOOL out = gShown[@"display"].boolValue; p.panel = nil;
        [p raiseHostWindow:ipad]; p.panel = @4;
        Check(out && !gShown[@"display"].boolValue && gShown[@"iPad"].boolValue, @"the display's Dock was brought out for its stack; the iPad's opened during its fade: the display's goes in again, the iPad's stays");
        p.panel = nil; [p restoreHostWindowIfIdle];
        Check(ipad.windowLevel == 25 && tv.windowLevel == 24 && gShown[@"iPad"].boolValue, [@"  ... closed: " stringByAppendingString:S(ipad, tv)]);
        printf("test-dlhostwindow: %d checks, %d fail\n", checks, fails);
    }
    return fails ? 1 : 0;
}
