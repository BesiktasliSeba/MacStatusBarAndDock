// test-focusdisplay.m -- the keys of something of ours on another display (649, 650, 654), for test-focusdisplay.sh (Mac Catalyst): the real lock
// (common/FocusLock.h), the real ones who take it -- a menu or question (statusbar/MSBDMenuWindow.x), the settings panel (MSBDDisplayRegistry.m), the
// Dock's Downloads stack (dock/Downloads.m) -- and a stand-in for SpringBoard's focus controller that gives the keys as each iPadOS does.
#import <UIKit/UIKit.h>
#import "../common/FocusLock.h"
static int fails;
static void Check(BOOL ok, NSString *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); if (!ok) fails++; }
@interface Screen : UIScreen @end
@implementation Screen
- (CGRect)bounds { return CGRectMake(0, 0, 1000, 700); } - (CGFloat)scale { return 1; }
@end
static UIScreen *gTV;
@interface TestScene : UIWindowScene @property (nonatomic, strong) UIScreen *on; @end
@implementation TestScene @synthesize on;
- (UIScreen *)screen { return self.on; } - (NSString *)description { return self.on == gTV ? @"the display" : @"the iPad"; } - (void)dealloc {}
@end
static TestScene *gPadScene, *gTVScene;
@interface TestWindow : UIWindow @property (nonatomic, strong) TestScene *sc; @end
@implementation TestWindow @synthesize sc; - (UIWindowScene *)windowScene { return self.sc; } - (UIWindow *)window { return self; } @end
@interface TestApp : NSObject @end
@implementation TestApp - (NSSet *)connectedScenes { return [NSSet setWithObjects:gPadScene, gTVScene, nil]; } @end
static id SharedApp(id self, SEL _cmd) { static TestApp *a; if (!a) a = [TestApp new]; return a; }
// SpringBoard: the locks held, and whether it has the keys while the person works on that display
static NSMutableArray *gHeld; static int gOS;
@interface Lock : NSObject @property (nonatomic, strong) id scene; @end
@implementation Lock - (void)invalidate { [gHeld removeObjectIdenticalTo:self]; } @end
static id Take(id scene) { Lock *l = [Lock new]; l.scene = scene; [gHeld addObject:l]; return l; }
@interface SBKeyboardFocusLockReason : NSObject @end
@implementation SBKeyboardFocusLockReason + (id)activeTransientOverlay { return [self new]; } @end
@interface K15 : NSObject @end @implementation K15 - (id)lockFocusToSpringBoardForReason:(id)r { return Take(@"any"); } @end
@interface K16 : NSObject @end @implementation K16 - (id)lockFocusToSpringBoardWindowScene:(id)s forReason:(id)r { return Take(s); } @end
@interface K18 : NSObject @end @implementation K18 - (id)focusLockSpringBoardWindowScene:(id)s forReason:(id)r { return Take(s); } @end
@interface SBMainWorkspace : NSObject @end
@implementation SBMainWorkspace
+ (id)sharedInstance { static id i; if (!i) i = [self new]; return i; }
- (id)keyboardFocusController { static id a, b, c; if (!a) { a = [K15 new]; b = [K16 new]; c = [K18 new]; } return gOS == 15 ? a : gOS == 18 ? c : b; }
@end
static BOOL Keys(id inUse) { for (Lock *l in gHeld) if (gOS == 15 || l.scene == (gOS == 18 ? gPadScene : inUse)) return YES; return NO; }
static NSString *Says(void) { return [NSString stringWithFormat:@"display %@, iPad %@", Keys(gTVScene) ? @"yes" : @"no", Keys(gPadScene) ? @"yes" : @"no"]; }
// what the real code asks for
static BOOL DMHardwareKeyboardAttached(void) { return YES; } static BOOL DMDLHardwareKeyboard(void) { return YES; }
static BOOL DMTestFlag(const char *p) { return NO; } static void DMLog(NSString *s) {}
static UIView *gOverlay; static UIWindow *gMenuWindow, *gExtMenu; static id gOverlayFocusLock;
static BOOL DMIsExtMenuHost(UIView *h) { return h && h == gExtMenu; }
static UIWindow *gDMDispPanelWindow; static UIView *gDMDispPanel; static id gDMDispPanelLock; static BOOL gDMDispPanelKeys; static NSString *gDMDispPanelFront; static id DMActiveApp(void) { return nil; }   // (the app in front: test-newdisplay)
#include "fd-real.inc"
@interface DMDownloadsPanel : NSObject @property (nonatomic, strong) UIView *panel; @property (nonatomic, strong) id openFocusLock; @end
@implementation DMDownloadsPanel
#include "fd-hold.inc"
@end
static UIWindow *Win(TestScene *s) { TestWindow *w = [[TestWindow alloc] initWithFrame:CGRectMake(0, 0, 100, 100)]; w.sc = s; return w; }
int main(void) {
    @autoreleasepool {
        gTV = (UIScreen *)[Screen alloc]; gPadScene = [TestScene alloc]; gPadScene.on = [UIScreen mainScreen]; gTVScene = [TestScene alloc]; gTVScene.on = gTV;
        gHeld = [NSMutableArray array];
        method_setImplementation(class_getClassMethod([UIApplication class], @selector(sharedApplication)), (IMP)SharedApp);
        gMenuWindow = Win(gPadScene); gExtMenu = Win(gTVScene); gDMDispPanelWindow = Win(gTVScene); gDMDispPanel = [UIView new];
        for (NSNumber *os in @[@15, @16, @18]) {
            gOS = os.intValue; NSString *o = gOS == 16 ? @"16 and 17" : os.stringValue;
            // a menu or question of ours on the iPad: as it was
            UIView *over = [UIView new]; [gMenuWindow addSubview:over]; gOverlay = over;
            DMOverlayFocus(YES, gMenuWindow); BOOL pad = Keys(gPadScene); int one = (int)gHeld.count; DMOverlayFocus(NO, nil);
            Check(pad && one == 1 && !gHeld.count, [NSString stringWithFormat:@"iPadOS %@: a menu on the iPad has the keys by one lock, and gives it back, as before", o]);
            // on another display
            UIView *host = gExtMenu; [gExtMenu addSubview:over];
            DMOverlayFocus(YES, EXT_ARG); NSString *s = Says(); DMOverlayFocus(NO, nil);
            Check([s isEqual:@"display yes, iPad yes"] && !gHeld.count, [NSString stringWithFormat:@"iPadOS %@: a menu or question on another display has Esc, whichever display is in use, and gives it back (%@)", o, s]);
            DMOverlayFocus(YES, LOOK_ARG); s = Says(); DMOverlayFocus(NO, nil);
            Check([s isEqual:@"display yes, iPad yes"] && !gHeld.count, [NSString stringWithFormat:@"  ... also taken later, once the app has lost the keyboard (%@)", s]);
            DMDispPanelKeys(YES, @"opened"); s = Says(); DMDispPanelKeys(NO, @"closed");
            Check([s isEqual:@"display yes, iPad yes"] && !gHeld.count, [NSString stringWithFormat:@"  ... the settings panel there (%@)", s]);
            DMDownloadsPanel *d = [DMDownloadsPanel new]; d.panel = [UIView new]; [gExtMenu addSubview:d.panel];
            [d holdKeys:YES]; s = Says(); [d holdKeys:NO];
            Check([s isEqual:@"display yes, iPad yes"] && !gHeld.count, [NSString stringWithFormat:@"  ... the Downloads stack of its Dock (%@)", s]);
            [gMenuWindow addSubview:d.panel]; [d holdKeys:YES]; pad = Keys(gPadScene); one = (int)gHeld.count; [d holdKeys:NO];
            Check(pad && one == 1 && !gHeld.count, @"  ... and the iPad's own, by one lock, as before");
        }
        printf(fails ? "test-focusdisplay: %d FAILED\n" : "test-focusdisplay: all rows pass\n", fails);
        fflush(stdout); _exit(fails ? 1 : 0);
    }
}
