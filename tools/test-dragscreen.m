// test-dragscreen.m -- a file dragged in Finder with a display connected (statusbar/MSBDNativeWindowFinder.m, direct-linked, Mac Catalyst): the Dock's
// Trash and Downloads stack and the apps' windows are asked on the drag's own screen, never on the other one, where the same numbers are another place.
// Finder's own windows and the Home Screen's desktop are the iPad's: a drag out of the display's Downloads stack never reaches them (672).
#import "MSBDNativeTestStubs.h"
#import "../common/CrossPartAPI.h"
#import <objc/runtime.h>

static int gFail = 0;
static void Check(NSString *got, NSString *want, NSString *what) {
    BOOL ok = [got isEqualToString:want];
    printf("%s  %s%s\n", ok ? "PASS" : "FAIL", what.UTF8String, ok ? "" : [NSString stringWithFormat:@" (got %@, wanted %@)", got, want].UTF8String);
    if (!ok) gFail++;
}
// The display: a screen of its own whose points have the same numbers as the iPad's.
@interface TVScreen : UIScreen @end
@implementation TVScreen
- (CGRect)bounds { return [UIScreen mainScreen].bounds; }
- (CGFloat)scale { return 1.0; }
- (id<UICoordinateSpace>)coordinateSpace { return [UIScreen mainScreen].coordinateSpace; }
@end
static UIScreen *gTV;
@interface SBFloatingDockWindow : UIWindow
@property (nonatomic) BOOL tv;
@end
@implementation SBFloatingDockWindow
- (UIScreen *)screen { return self.tv ? gTV : [UIScreen mainScreen]; }
@end
@interface SBMainSwitcherWindow : SBFloatingDockWindow @end   // (an app's window lies in one)
@implementation SBMainSwitcherWindow @end
@interface DMDownloadsIconView : UIView @end
@implementation DMDownloadsIconView
- (NSString *)dm_dropFolder { return @"/tmp"; }
@end
@interface DMTrashIconView : UIView @end
@implementation DMTrashIconView
- (BOOL)dm_trashTarget { return YES; }
@end
@interface _UIScenePresentationView : UIView
@property (nonatomic, strong) id scene;
@end
@implementation _UIScenePresentationView @end
NSString *MSBDCoreBundleOfSceneID(id scene) { return [scene isKindOfClass:[NSString class]] ? scene : nil; }   // (the stand-ins' own is left out: test-dragscreen.sh)
// The Home Screen's desktop takes a drop in the lower right; what was moved, and where to.
static NSMutableArray<NSString *> *gMoved;
NSString *MSBDCoreDesktopFolderAt(CGPoint sp, UIView **icon) { if (icon) *icon = nil; return sp.x > 500 && sp.y > 550 ? @"/tmp/desktop" : nil; }
void MSBDCoreDesktopTakeDrop(DMFDrag *d, CGPoint sp, NSString *dest, BOOL onto) { [gMoved addObject:@"the desktop"]; MSBDFinderDragEndAt(sp, NO, NO); }
static void Moved(id self, SEL _cmd, NSArray *paths, NSString *dest, BOOL copy) { [gMoved addObject:dest.lastPathComponent ?: @"?"]; }
static NSString *Drop(NSString *file, UIScreen *on, CGPoint p) {   // (a whole drag: begun, moved there, let go)
    gMoved = [NSMutableArray array];
    if (!MSBDFinderDragBeginPaths(@[file], CGPointMake(500, 500), CGRectZero, on)) return @"no drag";
    MSBDFinderDragMoveTo(p, NO); MSBDFinderDragEndAt(p, YES, NO); MSBDFinderDragEndAt(p, NO, NO);
    return gMoved.count ? [gMoved componentsJoinedByString:@", "] : @"nothing";
}
static BOOL Has(UIView *v, Class c) { if ([v isKindOfClass:c]) return YES; for (UIView *s in v.subviews) if (Has(s, c)) return YES; return NO; }
static NSString *Rests(NSString *file, UIScreen *on, CGPoint p) {   // (a drag resting on a Downloads stack: the folder menu beside it, in the iPad's menu window)
    if (!MSBDFinderDragBeginPaths(@[file], CGPointMake(500, 500), CGRectZero, on)) return @"no drag";
    MSBDFinderDragMoveTo(p, NO);
    BOOL menu = NO;
    NSDate *end = [NSDate dateWithTimeIntervalSinceNow:1.0];   // (it opens after 0.6 s)
    while (!menu && end.timeIntervalSinceNow > 0) { [[NSRunLoop mainRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.02]]; menu = Has(gMSBDStubMenuRotator, NSClassFromString(@"DMNCColumnView")); }
    MSBDFinderDragEndAt(CGPointMake(500, 500), NO, NO);
    return menu ? @"a menu" : @"no menu";
}

static NSArray<UIWindow *> *gWins;
static NSArray<UIWindow *> *Wins(void) { return gWins; }
static UIWindow *Win(Class c, BOOL tv, NSArray<UIView *> *views) {
    SBFloatingDockWindow *w = [[c alloc] initWithFrame:[UIScreen mainScreen].bounds];
    w.tv = tv; w.hidden = NO; w.backgroundColor = nil;
    for (UIView *v in views) [w addSubview:v];
    return w;
}
static UIView *At(Class c, CGFloat x, CGFloat y, CGFloat w, CGFloat h) { return [[c alloc] initWithFrame:CGRectMake(x, y, w, h)]; }
static UIView *App(NSString *b, CGFloat x, CGFloat y, CGFloat w, CGFloat h) { _UIScenePresentationView *v = (id)At([_UIScenePresentationView class], x, y, w, h); v.scene = b; return v; }

int main(int argc, const char **argv) {
    @autoreleasepool {
        if (argc < 2) return 2;
        NSString *file = [@(argv[1]) stringByAppendingPathComponent:@"file.txt"];
        [[NSFileManager defaultManager] createDirectoryAtPath:@(argv[1]) withIntermediateDirectories:YES attributes:nil error:nil];
        [@"x" writeToFile:file atomically:NO encoding:NSUTF8StringEncoding error:nil];
        gTV = (UIScreen *)[TVScreen alloc];
        *MSBDFinderOnPtr() = YES;
        gMSBDStubMenuRotator = [[UIView alloc] initWithFrame:[UIScreen mainScreen].bounds];
        gMSBDStubAllWindowsHook = Wins;
        // the iPad: Downloads at 300, Trash at 400, Notes in the lower left. The display: Downloads at 100, Trash at 200, Mail in the upper left
        UIWindow *pd = Win([SBFloatingDockWindow class], NO, @[At([DMDownloadsIconView class], 300, 300, 40, 40), At([DMTrashIconView class], 400, 300, 40, 40)]);
        UIWindow *td = Win([SBFloatingDockWindow class], YES, @[At([DMDownloadsIconView class], 100, 300, 40, 40), At([DMTrashIconView class], 200, 300, 40, 40)]);
        UIWindow *pa = Win([SBMainSwitcherWindow class], NO, @[App(@"notes", 0, 400, 200, 200)]), *ta = Win([SBMainSwitcherWindow class], YES, @[App(@"mail", 0, 0, 200, 200), App(@"maps", 500, 50, 150, 200)]);
        // a Finder window on the iPad, where the display has Maps on its left half and nothing on its right
        UIWindow *layer = *MSBDNativeLayerPtr() = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
        *MSBDNativeRotatorPtr() = [[UIView alloc] initWithFrame:layer.bounds]; [layer addSubview:*MSBDNativeRotatorPtr()];
        *MSBDNativeWindowsPtr() = [NSMutableArray array]; layer.hidden = NO;
        DMFinderWindow *fw = [[DMFinderWindow alloc] initWithTitle:@"Documents" frame:CGRectMake(500, 50, 300, 200)];
        fw.path = [@(argv[1]) stringByAppendingPathComponent:@"Documents"]; [[NSFileManager defaultManager] createDirectoryAtPath:fw.path withIntermediateDirectories:YES attributes:nil error:nil];
        [*MSBDNativeRotatorPtr() addSubview:fw]; [*MSBDNativeWindowsPtr() addObject:fw];
        gMSBDTestFinderAlwaysWritable = YES;
        class_replaceMethod([DMFinderWindow class], NSSelectorFromString(@"dm_moveItems:to:copy:"), (IMP)Moved, "v@:@@B");
        for (int order = 0; order < 2; order++) {
            gWins = order ? @[pd, pa, td, ta] : @[td, ta, pd, pa];
            NSString *o = order ? @"the iPad's windows first" : @"the display's windows first";
            if (!MSBDFinderDragBeginPaths(@[file], CGPointMake(500, 500), CGRectZero, nil)) { printf("FAIL  no drag\n"); return 1; }
            Check(MSBDTestFinderDropAt(CGPointMake(320, 320)), @"downloads", [o stringByAppendingString:@", a drag on the iPad: its Downloads stack takes it"]);
            Check(MSBDTestFinderDropAt(CGPointMake(420, 320)), @"trash", [o stringByAppendingString:@", its Trash takes it"]);
            Check(MSBDTestFinderDropAt(CGPointMake(100, 500)), @"notes", [o stringByAppendingString:@", an app of the iPad takes it"]);
            Check(MSBDTestFinderDropAt(CGPointMake(220, 320)), @"none", [o stringByAppendingString:@", where the display has its Trash: nothing"]);
            Check(MSBDTestFinderDropAt(CGPointMake(120, 320)), @"none", [o stringByAppendingString:@", where the display has its Downloads stack: nothing"]);
            Check(MSBDTestFinderDropAt(CGPointMake(100, 100)), @"none", [o stringByAppendingString:@", where the display has an app: nothing"]);
            Check(MSBDTestFinderDropAt(CGPointMake(700, 150)), @"finder window", [o stringByAppendingString:@", a Finder window takes it"]);
            Check(MSBDTestFinderDropAt(CGPointMake(560, 150)), @"finder window", [o stringByAppendingString:@", also where the display has an app"]);
            Check(MSBDTestFinderDropAt(CGPointMake(700, 600)), @"desktop", [o stringByAppendingString:@", the desktop takes it"]);
            MSBDFinderDragEndAt(CGPointMake(500, 500), NO, NO);
            // out of the Downloads stack of the display's own Dock: its points are the display's
            if (!MSBDFinderDragBeginPaths(@[file], CGPointMake(500, 500), CGRectZero, gTV)) { printf("FAIL  no drag\n"); return 1; }
            Check(MSBDTestFinderDropAt(CGPointMake(220, 320)), @"trash", [o stringByAppendingString:@", a drag out of the display's stack: the display's Trash takes it"]);
            Check(MSBDTestFinderDropAt(CGPointMake(100, 100)), @"mail", [o stringByAppendingString:@", an app of the display takes it, as before"]);
            Check(MSBDTestFinderDropAt(CGPointMake(420, 320)), @"none", [o stringByAppendingString:@", where the iPad has its Trash: nothing"]);
            Check(MSBDTestFinderDropAt(CGPointMake(560, 150)), @"maps", [o stringByAppendingString:@", an app of the display where the iPad has a Finder window: the app"]);
            Check(MSBDTestFinderDropAt(CGPointMake(700, 150)), @"none", [o stringByAppendingString:@", empty space where the iPad has a Finder window: nothing"]);
            Check(MSBDTestFinderDropAt(CGPointMake(700, 600)), @"none", [o stringByAppendingString:@", empty space where the iPad has its desktop: nothing"]);
            MSBDFinderDragEndAt(CGPointMake(500, 500), NO, NO);
            // the next drag is the iPad's again
            MSBDFinderDragBeginPaths(@[file], CGPointMake(500, 500), CGRectZero, nil);
            Check(MSBDTestFinderDropAt(CGPointMake(420, 320)), @"trash", [o stringByAppendingString:@", the next drag on the iPad: the iPad's Trash"]);
            MSBDFinderDragEndAt(CGPointMake(500, 500), NO, NO);
        }
        // whole drags, let go: what is moved
        Check(Drop(file, nil, CGPointMake(700, 150)), @"Documents", @"let go on the iPad over a Finder window: into its folder");
        Check(Drop(file, nil, CGPointMake(700, 600)), @"the desktop", @"let go on the iPad over the desktop: onto it");
        Check(Drop(file, gTV, CGPointMake(700, 150)), @"nothing", @"let go on the display's empty space, a Finder window of the iPad at the same numbers: nothing is moved");
        Check(Drop(file, gTV, CGPointMake(700, 600)), @"nothing", @"let go on the display's empty space, the iPad's desktop at the same numbers: nothing is moved");
        Check(Rests(file, nil, CGPointMake(320, 320)), @"a menu", @"resting on the iPad's Downloads stack: its folder menu opens");
        Check(Rests(file, gTV, CGPointMake(120, 320)), @"no menu", @"resting on the display's Downloads stack: no folder menu on the iPad, which would take the drop unseen");
        printf(gFail ? "test-dragscreen: %d FAILED\n" : "test-dragscreen: all pass\n", gFail);
        return gFail ? 1 : 0;
    }
}
