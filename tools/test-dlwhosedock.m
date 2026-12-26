// test-dlwhosedock.m -- whose Dock the Downloads stack holds, with another display connected (dock/Downloads.m, cut out by test-dlwhosedock.sh, Foundation only).
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>

@interface UIScreen : NSObject + (UIScreen *)mainScreen; @end
@implementation UIScreen + (UIScreen *)mainScreen { static UIScreen *s; if (!s) s = [UIScreen new]; return s; } @end
@interface Dock : NSObject @property (nonatomic, copy) NSString *name; @end
@implementation Dock @end
@class UIWindow;
@interface UIScene : NSObject @end
@implementation UIScene @end
@interface UIWindowScene : UIScene @property (nonatomic, strong) UIScreen *screen; @property (nonatomic, strong) NSArray<UIWindow *> *windows; @end
@implementation UIWindowScene @end
@interface SBWindowScene : UIWindowScene @property (nonatomic, strong) Dock *floatingDockController; @end   // (16 and later: each display's scene has its Dock's controller)
@implementation SBWindowScene @end
@interface UIWindow : NSObject @property (nonatomic, strong) UIWindowScene *windowScene; @end
@implementation UIWindow @end
@interface SBFloatingDockWindow : UIWindow @end
@implementation SBFloatingDockWindow @end
@interface UIApplication : NSObject @property (nonatomic, strong) NSArray<UIScene *> *connectedScenes; + (UIApplication *)sharedApplication; @end   // (the real one is a set: any order; here each order in turn)
@implementation UIApplication + (UIApplication *)sharedApplication { static UIApplication *a; if (!a) a = [UIApplication new]; return a; } @end
@interface SBIconController : NSObject { @public Dock *_floatingDockController; } + (SBIconController *)sharedInstance; @end   // (iPadOS 15: the one controller, an ivar)
@implementation SBIconController + (SBIconController *)sharedInstance { static SBIconController *c; if (!c) c = [SBIconController new]; return c; } @end
static void DMLog(NSString *s) { (void)s; }
#include "dl-whose.inc"

static int fails = 0, checks = 0;
static void Check(BOOL ok, NSString *what) { checks++; if (!ok) fails++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); }
static UIWindow *Window(UIWindowScene *sc, UIScreen *scr) { UIWindow *w = [SBFloatingDockWindow new]; w.windowScene = sc; sc.screen = scr; sc.windows = @[w]; return w; }
static NSString *Held(UIWindow *w) { gDMDockHostWindow = w; Dock *d = DMFloatingDockControllerObj(); return d.name ?: @"none"; }

int main(void) {
    @autoreleasepool {
        SBWindowScene *a = [SBWindowScene new], *b = [SBWindowScene new];
        a.floatingDockController = [Dock new]; a.floatingDockController.name = @"iPad"; b.floatingDockController = [Dock new]; b.floatingDockController.name = @"display";
        UIWindow *ipad = Window(a, [UIScreen mainScreen]), *tv = Window(b, [UIScreen new]);
        for (int order = 0; order < 2; order++) {
            [UIApplication sharedApplication].connectedScenes = order ? @[b, a] : @[a, b];
            NSString *o = order ? @"the display's scene first in the list" : @"the iPad's scene first in the list";
            Check([Held(ipad) isEqual:@"iPad"], [NSString stringWithFormat:@"%@: the stack on the iPad holds the iPad's Dock (%@)", o, Held(ipad)]);
            Check([Held(tv) isEqual:@"display"], [NSString stringWithFormat:@"%@: the stack on the display holds the display's (%@)", o, Held(tv)]);
        }
        [UIApplication sharedApplication].connectedScenes = @[a];
        Check([Held(ipad) isEqual:@"iPad"], @"no display: the iPad's");
        // iPadOS 15: the scenes know no Dock, SpringBoard's icon controller has the one
        UIWindowScene *old = [UIWindowScene new]; UIWindow *w15 = Window(old, [UIScreen mainScreen]);
        [UIApplication sharedApplication].connectedScenes = @[old];
        [SBIconController sharedInstance]->_floatingDockController = [Dock new]; [SBIconController sharedInstance]->_floatingDockController.name = @"15's one";
        Check([Held(w15) isEqual:@"15's one"], @"iPadOS 15: the one controller, as before");
        // a scene that has no controller yet: as before, the first that has one
        [SBIconController sharedInstance]->_floatingDockController = nil;
        SBWindowScene *none = [SBWindowScene new]; UIWindow *wn = Window(none, [UIScreen mainScreen]);
        [UIApplication sharedApplication].connectedScenes = @[none, a];
        Check([Held(wn) isEqual:@"iPad"], @"a scene without a controller: the first that has one, as before");
        printf("test-dlwhosedock: %d checks, %d fail\n", checks, fails);
    }
    return fails ? 1 : 0;
}
