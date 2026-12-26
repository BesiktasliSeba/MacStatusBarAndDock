// test-webapprenamekeys.m -- the Rename dialog of a web app and the hardware keyboard (656), for test-webapprenamekeys.sh: the real WHShow and WHHide
// (statusbar/MSBDWebAppHome.m) with stand-ins for the windows and for SpringBoard's keyboard lock.
#import <Foundation/Foundation.h>
static int fails;
static void Check(BOOL ok, NSString *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); if (!ok) fails++; }
@interface UIAlertController : NSObject @end @implementation UIAlertController @end
@interface UIViewController : NSObject @property (nonatomic, strong) id presentedViewController; @end
@implementation UIViewController
- (void)presentViewController:(id)a animated:(BOOL)an completion:(id)c { self.presentedViewController = a; } - (void)dismissViewControllerAnimated:(BOOL)a completion:(id)c { self.presentedViewController = nil; }
@end
@interface UIWindow : NSObject @property (nonatomic) BOOL hidden; @property (nonatomic, strong) UIViewController *rootViewController; @property (nonatomic, strong) id windowScene; @end
static UIWindow *gKey;
@implementation UIWindow - (void)makeKeyWindow { gKey = self; } @end
static const double UIWindowLevelAlert = 2000;
static UIWindow *MSBDMakeAlertWindow(double l) { UIWindow *w = [UIWindow new]; w.rootViewController = [UIViewController new]; w.windowScene = @"scene"; return w; }
static void (^gLocked)(void); static void MSBDAlertCloseOnLock(UIWindow *w, void (^closed)(void)) { __weak UIWindow *ww = w; gLocked = ^{ ww.hidden = YES; if (closed) closed(); }; }
static int gHeld;
@interface Lock : NSObject @end @implementation Lock - (void)invalidate { gHeld--; } @end
static id MSBDFocusLockIn(id scene, NSString *why, NSString **how) { if (!scene) return nil; gHeld++; return [Lock new]; }
static void MSBDFocusUnlock(id l) { [(Lock *)l invalidate]; }
#include "wk-real.inc"
int main(void) {
    @autoreleasepool {
        __block int gone = 0;
        UIWindow *w = WHShow([UIAlertController new], NO, nil);
        Check(gHeld == 0 && !gKey, @"a question without a name to type: the keys stay where they are, as before");
        WHHide(w);
        w = WHShow([UIAlertController new], YES, nil);
        Check(gHeld == 1 && gKey == w, @"Rename: what is typed on a hardware keyboard comes to the dialog, not to the app behind it");
        WHHide(w); Check(gHeld == 0 && w.hidden, @"  ... Cancel or Rename: the app has the keys again");
        WHHide(w); Check(gHeld == 0, @"  ... closed twice: nothing more is given back");
        w = WHShow([UIAlertController new], YES, ^{ gone++; }); gLocked();
        Check(gHeld == 0 && gone == 1, @"the iPad locks while it is open: the keys are given back");
        UIWindow *a = WHShow([UIAlertController new], YES, nil), *b = WHShow([UIAlertController new], YES, nil);
        Check(gHeld == 1 && a.hidden && !b.hidden, @"another dialog takes its place: one lock is held");
        WHHide(a); Check(gHeld == 1, @"  ... the old one's button changes nothing"); WHHide(b); Check(gHeld == 0, @"  ... the new one's gives the keys back");
        printf(fails ? "test-webapprenamekeys: %d FAILED\n" : "test-webapprenamekeys: all rows pass\n", fails);
        return fails ? 1 : 0;
    }
}
