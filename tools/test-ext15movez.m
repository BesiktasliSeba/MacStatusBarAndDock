// test-ext15movez.m -- see test-ext15move.sh. The same move with Zetsu as the window engine, whose own rule gives an app the size of its iPad window with
// every update (statusbar/MSBDWindowState.x DMZetsuFlexSettings): the desktop's own steps keep the size they give, any other update still gets the
// window's. Then the way back to the iPad (statusbar/MSBDLegacyEngines.x MSBExt15StageMinimize): Zetsu's window comes back by Zetsu's way. The real functions
// (one-movez.inc) run here against a made-up scene, screens and window engine.
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <objc/message.h>
#import <objc/runtime.h>
#include <stdio.h>
#define DMLog(...) do { } while (0)
#define XL(...) do { } while (0)
static BOOL gArmed = YES;
#define DM_EXT15 gArmed
typedef NS_ENUM(NSInteger, DMEngine) { DMEngineNone, DMEngineAerial, DMEngineZetsu };
static DMEngine gEngine = DMEngineZetsu;
static DMEngine DMActiveEngine(void) { return gEngine; }
static NSString *NSStringFromCGRect(CGRect r) { return NSStringFromRect(NSRectFromCGRect(r)); }
@interface NSValue (CG)
+ (NSValue *)valueWithCGRect:(CGRect)r;
- (CGRect)CGRectValue;
@end
@implementation NSValue (CG)
+ (NSValue *)valueWithCGRect:(CGRect)r { return [self valueWithRect:NSRectFromCGRect(r)]; }
- (CGRect)CGRectValue { return NSRectToCGRect(self.rectValue); }
@end
@interface UIScreen : NSObject
@property (nonatomic) CGRect bounds;
@end
@implementation UIScreen
+ (NSArray *)screens { return @[ [self mainScreen], [UIScreen new] ]; }
+ (UIScreen *)mainScreen { static UIScreen *s; if (!s) { s = [UIScreen new]; s.bounds = CGRectMake(0, 0, 834, 1194); } return s; }
@end
@interface Settings : NSObject <NSMutableCopying>
@property (nonatomic) CGRect frame;
@property (nonatomic) long interfaceOrientation;
@property (nonatomic) BOOL onDisplay;   // the external display's configuration
@end
@implementation Settings
- (id)mutableCopyWithZone:(NSZone *)z { Settings *s = [Settings new]; s.frame = self.frame; s.interfaceOrientation = self.interfaceOrientation; s.onDisplay = self.onDisplay; return s; }
@end
@interface UIWindow : NSObject
@end
@implementation UIWindow
@end
@interface UIView : NSObject
@end
@implementation UIView
@end
static id XCall(id o, NSString *s) { return [o respondsToSelector:NSSelectorFromString(s)] ? [o valueForKey:s] : nil; }
static BOOL XBool(id o, NSString *s) { return [[o valueForKey:s] boolValue]; }
static NSMutableDictionary<NSString *, NSValue *> *gZetsuFlexFrames;
static BOOL MSBExt15SettingsOnOtherDisplay(id settings) { return [(Settings *)settings onDisplay]; }
static void DMZetsuFixBeforeCommit(NSString *b) { (void)b; }
static NSMutableString *gWay;
static UIView *gStage;
static UIView *DMStageForBundle(NSString *b) { (void)b; return gStage; }
static BOOL gExt15StageCall;
static void DMExt15HideStageNow(UIView *s) { (void)s; [gWay appendString:gExt15StageCall ? @"hide " : @"hide! "]; }
static void DMRestoreStage(UIView *s) { (void)s; [gWay appendString:gExt15StageCall ? @"restore " : @"restore! "]; }
static void DMZetsuSurface(UIWindow *w) { (void)w; [gWay appendString:gExt15StageCall ? @"zetsu " : @"zetsu! "]; }
static CGRect FrameOf(id o, SEL s) { (void)s; return [(Settings *)o frame]; }   // (a structure that comes back from a message is another call on this chip)
#include "one-movez.inc"
@interface Scene : NSObject
@property (nonatomic, copy) NSString *identifier;
@property (nonatomic) BOOL isValid;
@property (nonatomic, strong) Settings *settings;
@end
@implementation Scene
- (void)updateSettings:(id)s withTransitionContext:(id)c { (void)c; self.settings = DMZetsuFlexSettings(self, s); }   // (the hook's part that Zetsu's rule is)
@end
static int fails;
#define CHECK(c, what) do { if (c) printf("PASS  %s\n", what); else { printf("FAIL  %s\n", what); fails++; } } while (0)
static BOOL Is(CGRect r, double x, double y, double w, double h) { return CGRectEqualToRect(r, CGRectMake(x, y, w, h)); }
int main(void) {
    @autoreleasepool {
        CGRect win = CGRectMake(40, 60, 417, 700);   // the app's window on the iPad, narrow
        gZetsuFlexFrames = [@{ @"com.example.app": [NSValue valueWithCGRect:win] } mutableCopy];
        Scene *sc = [Scene new]; sc.identifier = @"sceneID:com.example.app-default"; sc.isValid = YES;
        Settings *st = [Settings new]; st.frame = win; st.interfaceOrientation = 1; sc.settings = st;
        XSizeStep(sc, win, 1, CGSizeMake(1216, 636));
        CHECK(Is(sc.settings.frame, 40, 60, 1216, 636) && !sc.settings.onDisplay, "with Zetsu too the first step gives the app its new size, still on the iPad's display");
        CHECK(!MSBExt15Updating(), "the step is over: Zetsu's rule stands again");
        Settings *z = [sc.settings mutableCopy]; z.frame = CGRectMake(0, 0, 834, 1194);
        [sc updateSettings:z withTransitionContext:nil];
        CHECK(Is(sc.settings.frame, 40, 60, 417, 700), "any other update of an app in a window of Zetsu's still gets that window's size");
        gArmed = NO; z = [sc.settings mutableCopy]; z.frame = CGRectMake(0, 0, 834, 1194);
        [sc updateSettings:z withTransitionContext:nil];
        CHECK(Is(sc.settings.frame, 40, 60, 417, 700), "  ... without an external desktop as well");
        gArmed = YES;
        gWay = [NSMutableString string]; gStage = [UIView new];
        MSBExt15StageMinimize(@"com.example.app", YES);
        CHECK([gWay isEqualToString:@"hide "], "to the display: the iPad window is hidden");
        [gWay setString:@""]; MSBExt15StageMinimize(@"com.example.app", NO);
        CHECK([gWay isEqualToString:@"zetsu "], "back with Zetsu: its window comes as from the Dock, out of its pill and in front");
        gEngine = DMEngineAerial; [gWay setString:@""]; MSBExt15StageMinimize(@"com.example.app", NO);
        CHECK([gWay isEqualToString:@"restore "], "back with Aerial: as it was");
        CHECK(!gExt15StageCall, "the desktop's own call is over");
    }
    return fails != 0;
}
