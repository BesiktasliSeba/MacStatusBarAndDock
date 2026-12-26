// test-systemutilities-unit.m -- Direct-linked Mac Catalyst test harness for statusbar/MSBDSystemUtilities.m (Wave 1 Batch A, M14).
// Compiles as a separate translation unit and links directly against MSBDSystemUtilities.o (zero file slicing, zero #include of .m).
// Verifies:
//  1. MSBDActivityMonitorOpen / MSBDActivityMonitorOpenOnDisplay honors MSBDNativeMayOpen(@"Activity Monitor"), allocates 1 DMActivityMonitorWindow,
//     lays out all 5 tabs (CPU/Memory/Energy/Disk/Network), gates sampling on MSBDCoreIsScreenOff(), and updates MSBDOwnAppsRunning();
//  2. MSBDAppLibraryApplyPref(YES) and MSBDActMonCmdTabInstall() install runtime hooks via MSHookMessageEx with zero synchronous SB/UIKit queries in %ctor;
//  3. MSBDMemoryMonitorLoadPrefs() stays dormant at rest when switches are OFF, MSBDMemorySetUserQuitCallback wires voluntary quit notifications,
//     and DMMemAppMenuRow dispatches Quit -> callback + MSBDCoreForceQuitBundle;
//  4. MSBDSpotlightPublishOff() cleans MSBD_SPOTLIGHT_CACHE_DIR/Spotlight.plist and MSBDSpotlightFilesInit() initializes idempotently.

#import "../statusbar/MSBDSystemUtilities.h"
#define MSBD_MEM_MODEL_NO_IMPL 1
#include "../common/MemoryMonitorModel.h"
#import <objc/message.h>
#import <objc/runtime.h>

static int gFails = 0;
static void Check(BOOL cond, NSString *label) {
    if (cond) {
        printf("  PASS  %s\n", label.UTF8String);
    } else {
        printf("  FAIL  %s\n", label.UTF8String);
        gFails++;
    }
}

static void SpinMainRunLoop(double seconds) {
    NSDate *until = [NSDate dateWithTimeIntervalSinceNow:seconds];
    while ([until timeIntervalSinceNow] > 0.0) {
        CFRunLoopRunInMode(kCFRunLoopDefaultMode, 0.01, false);
    }
}

// ---- Stand-in SBLockScreenManager for AlertQueue.h ----
static BOOL gTestUILocked = YES;
@interface SBLockScreenManager : NSObject
+ (instancetype)sharedInstance;
+ (instancetype)sharedInstanceIfExists;
- (BOOL)isUILocked;
@end
@implementation SBLockScreenManager
+ (instancetype)sharedInstance {
    static SBLockScreenManager *s;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ s = [SBLockScreenManager new]; });
    return s;
}
+ (instancetype)sharedInstanceIfExists { return [self sharedInstance]; }
- (BOOL)isUILocked { return gTestUILocked; }
@end

// ---- Stand-in SBApplication, DMAXButton, DMRow, DMWiFiHeaderRow, DMFinderWindow, DMNativeWindow ----
@interface SBApplication ()
@property (nonatomic, copy) NSString *testBundleID;
@property (nonatomic, copy) NSString *testDisplayName;
@end
@implementation SBApplication
- (NSString *)bundleIdentifier { return _testBundleID; }
- (NSString *)displayName { return _testDisplayName; }
@end

@implementation DMAXButton
@end

@implementation DMRow
- (instancetype)initWithTitle:(NSString *)title enabled:(BOOL)enabled handler:(dispatch_block_t)handler {
    if (!(self = [super initWithFrame:CGRectZero])) return nil;
    _label = [UILabel new];
    _label.text = title;
    [self addSubview:_label];
    _handler = [handler copy];
    self.enabled = enabled;
    return self;
}
- (void)refresh {}   // (declared in MSBDCoreInternal.h since the Wave 1 menus move; MSBDSystemUtilities.m does not call it)
- (void)fire:(id)sender forEvent:(UIEvent *)event { (void)sender; (void)event; if (_handler) _handler(); }
@end

@implementation DMWiFiHeaderRow
- (instancetype)initWithTitle:(NSString *)title {
    return [super initWithTitle:title enabled:NO handler:nil];
}
@end

static NSMutableArray<DMNativeWindow *> *gShownWindows = nil;
static int gShowCallCount = 0;
@implementation DMNativeWindow {
    UIView *_titleBar;
    UIView *_contentView;
}
@synthesize title = _title;
@synthesize appName = _appName;
@synthesize titleBar = _titleBar;
@synthesize contentView = _contentView;
@synthesize minSize = _minSize;
@synthesize titleBarHeight = _titleBarHeight;
@synthesize fullSizeContent = _fullSizeContent;
@synthesize showsTitle = _showsTitle;
@synthesize restoreFrame = _restoreFrame;
@synthesize onClose = _onClose;
@synthesize dm_wasMinimized = _dm_wasMinimized;
@synthesize onActiveChanged = _onActiveChanged;
@synthesize layoutName = _layoutName;

- (instancetype)initWithTitle:(NSString *)title frame:(CGRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    _title = [title copy];
    _titleBarHeight = 38.0;
    _titleBar = [[UIView alloc] initWithFrame:CGRectMake(0, 0, frame.size.width, _titleBarHeight)];
    _contentView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, frame.size.width, frame.size.height)];
    [self addSubview:_contentView];
    [self addSubview:_titleBar];
    return self;
}
- (BOOL)dm_takesPoint:(CGPoint)q { return CGRectContainsPoint(self.frame, q); }
- (void)show {
    gShowCallCount++;
    if (!gShownWindows) gShownWindows = [NSMutableArray array];
    if (![gShownWindows containsObject:self]) [gShownWindows addObject:self];
    if (_onActiveChanged) _onActiveChanged(self, YES);
}
- (void)activate {}
- (void)close {
    [gShownWindows removeObjectIdenticalTo:self];
    [self removeFromSuperview];
    if (_onClose) _onClose(self);
}
- (void)minimize { _dm_wasMinimized = YES; }
- (void)dm_minimizeNow { _dm_wasMinimized = YES; }   // (declared in MSBDCoreInternal.h since the Wave 1 window finder move)
- (void)zoom {}
- (UIView *)dm_titleArea { return nil; }   // (174: the base's, a window that draws its own frame names its own)
- (BOOL)dm_isChrome:(UIView *)v { return v == _titleBar; }
- (BOOL)dm_comesLast { return NO; }
@end

@implementation DMNativeWindow (Sheet)
- (void)sheetTitle:(NSString *)title message:(NSString *)message field:(NSString *)field action:(NSString *)action destructive:(BOOL)destructive then:(void (^)(NSString *text))then {}
- (void)sheetTitle:(NSString *)title message:(NSString *)message field:(NSString *)field action:(NSString *)action destructive:(BOOL)destructive then:(void (^)(NSString *text))then cancel:(void (^)(void))cancel {}
- (BOOL)hasSheet { return NO; }
@end

@implementation DMFinderWindow
@end

// ---- MSHookMessageEx stub tracking hooked selectors ----
static NSMutableArray<NSString *> *gHookedMethods = nil;
void MSHookMessageEx(Class _class, SEL message, IMP hook, IMP *old) {
    if (!gHookedMethods) gHookedMethods = [NSMutableArray array];
    if (_class && message) {
        [gHookedMethods addObject:[NSString stringWithFormat:@"%@.%@", NSStringFromClass(_class), NSStringFromSelector(message)]];
        Method m = class_getInstanceMethod(_class, message);
        if (old) *old = m ? method_getImplementation(m) : NULL;
    }
}

// ---- MSBDCoreInternal.h & MSBDSystemUtilities.h bridge stand-ins ----
static BOOL gTestInCtor = NO;
static BOOL gTestScreenOff = YES;
static BOOL gTestNativeMayOpen = YES;
static CGRect gTestDesktop = { {0.0, 28.0}, {1180.0, 740.0} };
static int gSBManagerCallsWhileInCtor = 0;
static NSMutableArray<NSString *> *gForceQuitBundles = nil;
static NSMutableArray<NSString *> *gOpenedBundles = nil;
static NSMutableArray<NSTimer *> *gGatedTimers = nil;

MSBD_INTERNAL BOOL MSBDIsInCtor(void) { return gTestInCtor; }
MSBD_INTERNAL BOOL MSBDCtorSkip(const char *step) { (void)step; return NO; }
MSBD_INTERNAL id MSBDCall(id obj, NSString *name) {
    SEL sel = NSSelectorFromString(name);
    if (!obj || ![obj respondsToSelector:sel]) return nil;
    return ((id (*)(id, SEL))objc_msgSend)(obj, sel);
}
MSBD_INTERNAL id MSBDSBManager(const char *cls) {
    if (gTestInCtor) gSBManagerCallsWhileInCtor++;
    (void)cls;
    return nil;
}
MSBD_INTERNAL SBApplication *MSBDFrontApp(void) { return nil; }
MSBD_INTERNAL NSArray<NSString *> *MSBDAudioPlayingBundleIDsGet(void) { return nil; }
MSBD_INTERNAL UIView *MSBDStageForBundle(NSString *bundleID) { (void)bundleID; return nil; }
MSBD_INTERNAL void MSBDOpenApp(NSString *bundleID) {
    if (!gOpenedBundles) gOpenedBundles = [NSMutableArray array];
    if (bundleID) [gOpenedBundles addObject:bundleID];
}
MSBD_INTERNAL void MSBDOpenStatusBarSettings(uint32_t target) { (void)target; }
MSBD_INTERNAL BOOL MSBDNativeMayOpen(NSString *what) { (void)what; return gTestNativeMayOpen; }
MSBD_INTERNAL CGRect MSBDNativeDesktop(void) { return gTestDesktop; }
MSBD_INTERNAL UIWindow *MSBDNativeLayerWindow(void) { return nil; }

MSBD_INTERNAL void MSBDCoreLog(NSString *line) { (void)line; }
MSBD_INTERNAL BOOL MSBDCoreTestFlag(const char *path) { (void)path; return NO; }
MSBD_INTERNAL BOOL MSBDCoreIsScreenOff(void) { return gTestScreenOff; }
MSBD_INTERNAL void MSBDCoreGateTimer(NSTimer *t) {
    if (!gGatedTimers) gGatedTimers = [NSMutableArray array];
    if (t) [gGatedTimers addObject:t];
}
MSBD_INTERNAL BOOL MSBDCoreStockBarSwitch(void) { return NO; }
MSBD_INTERNAL BOOL MSBDCoreLockUp(id mgr) { (void)mgr; return NO; }
MSBD_INTERNAL void MSBDCoreLockScreen(void) {}
MSBD_EXPORT BOOL MSBDCCMacLayoutInForce(void) { return NO; }

#if MSBD_EXT15
BOOL gMSBExt15Armed = NO;   // (the desktop on an external display: off here)
MSBD_INTERNAL BOOL MSBExt15IsTVView(UIView *v) { (void)v; return NO; }
MSBD_INTERNAL CGFloat MSBExt15BarTop(CGFloat top) { return top; }
MSBD_INTERNAL void MSBExt15CmdTabShown(UIViewController *strip) { (void)strip; }
#endif
MSBD_INTERNAL NSArray<UIView *> *MSBDCoreBarCopies(void) { return @[]; }
MSBD_INTERNAL UIColor *MSBDCoreStatusTextColor(void) { return [UIColor whiteColor]; }
MSBD_INTERNAL CGFloat MSBDCoreBarCopyHeight(UIView *fg) { return fg ? fg.bounds.size.height : 24.0; }
MSBD_INTERNAL BOOL MSBDCoreBarRTL(UIView *v) { (void)v; return NO; }
MSBD_INTERNAL CGRect MSBDCoreBarRect(UIView *fg, BOOL rtl, CGRect r) { (void)fg; (void)rtl; return r; }
MSBD_INTERNAL BOOL MSBDCoreButtonPointerEffects(void) { return NO; }
MSBD_INTERNAL int MSBDCoreMenuSize(void) { return 0; }
MSBD_INTERNAL CGFloat MSBDCoreMenuTextPt(void) { return 14.0; }
MSBD_INTERNAL BOOL MSBDCoreRowsHostLocked(void) { return NO; }
MSBD_INTERNAL BOOL MSBDCoreTitleTapWithMenuOpen(UIButton *btn) { (void)btn; return NO; }
MSBD_INTERNAL dispatch_block_t MSBDCoreCloseThen(dispatch_block_t action) { return action ?: ^{}; }
MSBD_INTERNAL void MSBDCoreCloseOverlay(void) {}
MSBD_INTERNAL UIView *MSBDCoreOverlayView(void) { return nil; }
MSBD_INTERNAL void MSBDCorePresentMenu(UIButton *btn, const void *labelKey, const void *pillKey, NSArray *items) { (void)btn; (void)labelKey; (void)pillKey; (void)items; }
MSBD_INTERNAL UIWindow *MSBDCoreMenuWindow(void) { return nil; }
MSBD_INTERNAL void MSBDCoreCreateMenuWindow(void) {}
MSBD_INTERNAL UIView *MSBDCoreMenuHost(void) { return nil; }
MSBD_INTERNAL void MSBDCoreShowConfirm(UIView *host, NSString *title, NSString *message, NSString *confirmTitle, BOOL destructive, dispatch_block_t confirm) {
    (void)host; (void)title; (void)message; (void)confirmTitle; (void)destructive;
    if (confirm) confirm();
}
MSBD_INTERNAL void MSBDCoreShowForceQuitList(UIView *host) { (void)host; }

MSBD_INTERNAL NSArray<UIWindow *> *MSBDCoreAllWindows(void) { return @[]; }
MSBD_INTERNAL SBApplication *MSBDCoreActiveApp(void) { return nil; }
MSBD_INTERNAL SBApplication *MSBDCoreForceQuitTargetApp(void) { return nil; }
MSBD_INTERNAL SBApplication *MSBDCoreAppForOrphanPid(int pid) { (void)pid; return nil; }   // (1.8.9.6: Activity Monitor's app for a process with no FrontBoard record; none here)
MSBD_INTERNAL NSArray *MSBDCoreUserRunningApps(void) { return @[]; }
MSBD_INTERNAL NSSet<NSString *> *MSBDCoreLiveRunningBundleIDs(void) { return [NSSet set]; }
MSBD_INTERNAL BOOL MSBDCoreWasAppOpenedByUser(NSString *bundleID) { (void)bundleID; return YES; }
MSBD_INTERNAL int MSBDCoreAppPid(NSString *bundleID) { (void)bundleID; return 0; }
MSBD_INTERNAL int MSBDCorePidForApp(SBApplication *app) { (void)app; return 0; }
// (the end of an app the user quit, MSBDForceQuit.x: none here; test-reopenending runs the real ones)
MSBD_INTERNAL int MSBDWin_DMAppEndingPid(NSString *bundleID) { (void)bundleID; return 0; }
MSBD_INTERNAL BOOL MSBDWin_DMAppIsEnding(NSString *bundleID) { (void)bundleID; return NO; }
MSBD_INTERNAL int MSBDWindowAppPlacement(NSString *bundle); MSBD_INTERNAL int MSBDWindowAppPlacement(NSString *bundle) { (void)bundle; return 0; }   // (test-autoquitaudio)
MSBD_INTERNAL UIScreen *MSBDDisp_DMExternalScreenOf(UIView *v); MSBD_INTERNAL UIScreen *MSBDDisp_DMExternalScreenOf(UIView *v) { (void)v; return nil; }   // (test-whosescreen)
MSBD_INTERNAL void MSBDWin_DMAppEndOver(NSString *bundleID, int pid) { (void)bundleID; (void)pid; }
MSBD_INTERNAL void MSBDWin_DMPrewarmQuitClear(NSString *bundleID) { (void)bundleID; }
MSBD_INTERNAL BOOL MSBDWin_DMAppQuitRecently(NSString *bundleID) { (void)bundleID; return NO; }
MSBD_INTERNAL BOOL MSBDStage_DMSMTVEmptyAwaited(NSString *bundleID) { (void)bundleID; return NO; }   // (MSBDStageDesktops.x)
MSBD_INTERNAL UIView *MSBDCoreMakePanelLike(NSArray *items, UIView *old) { (void)items; (void)old; return nil; }
MSBD_INTERNAL void MSBDCoreForceQuitBundle(NSString *bundleID) {
    if (!gForceQuitBundles) gForceQuitBundles = [NSMutableArray array];
    if (bundleID) [gForceQuitBundles addObject:bundleID];
}
MSBD_INTERNAL void MSBDCoreQuitPurgeFromCmdTab(NSString *bundleID) { (void)bundleID; }
MSBD_INTERNAL id MSBDCoreCmdTabSelectedItem(id vc) { (void)vc; return nil; }
MSBD_INTERNAL BOOL MSBDCoreFullScreenAppInFront(void) { return NO; }
MSBD_INTERNAL void MSBDCoreMinimize(void) {}
MSBD_INTERNAL NSUInteger MSBDCoreMinimizeAllWindowsOn(UIScreen *screen) { (void)screen; return 0; }
MSBD_INTERNAL BOOL MSBDCoreSurfaceWindowForApp(NSString *bundleID) { (void)bundleID; return NO; }
MSBD_INTERNAL BOOL MSBDCoreSpotlightShown(void) { return NO; }
MSBD_INTERNAL BOOL MSBDCoreSwitcherVisible(void) { return NO; }
MSBD_INTERNAL CFTimeInterval MSBDCoreSwitcherEventAt(void) { return 0.0; }
MSBD_INTERNAL BOOL MSBDCoreLibraryVisible(void) { return NO; }
MSBD_INTERNAL NSString *MSBDCoreLibraryShowCall(BOOL up) { return up ? @"present" : @"dismiss"; }

MSBD_INTERNAL int MSBDCoreActiveEngine(void) { return 0; }
MSBD_INTERNAL NSArray<UIView *> *MSBDCoreAerialStagesAll(void) { return @[]; }
MSBD_INTERNAL NSString *MSBDCoreStageBundle(UIView *stage) { (void)stage; return nil; }
MSBD_INTERNAL BOOL MSBDCoreStageMinimized(UIView *stage) { (void)stage; return NO; }
MSBD_INTERNAL BOOL MSBDCoreStageIsClosing(UIView *stage) { (void)stage; return NO; }
MSBD_INTERNAL BOOL MSBDCoreStageIsHidden(UIView *stage) { (void)stage; return NO; }
MSBD_INTERNAL NSArray<UIWindow *> *MSBDCoreZetsuAllWindows(void) { return @[]; }
MSBD_INTERNAL NSString *MSBDCoreZetsuWindowBundle(UIWindow *w) { (void)w; return nil; }
MSBD_INTERNAL BOOL MSBDCoreSMEngine(void) { return NO; }
MSBD_INTERNAL BOOL MSBDCoreSMWorkspaceBusy(void) { return NO; }
MSBD_INTERNAL NSArray<NSString *> *MSBDCoreSMWindowKeys(void) { return @[]; }
MSBD_INTERNAL NSSet<NSString *> *MSBDCoreSMMinimizedSet(void) { return [NSSet set]; }
MSBD_INTERNAL void MSBDCoreSMBringToFront(NSString *key) { (void)key; }
MSBD_INTERNAL NSString *MSBDCoreSMKeyBundle(NSString *key) { return key; }
MSBD_INTERNAL BOOL MSBDCoreSMKeyIsApp(NSString *key) { return key.length > 0 && ![key containsString:@":"]; }

MSBD_INTERNAL BOOL MSBDCoreIsFinderOn(void) { return YES; }
MSBD_INTERNAL NSArray<DMNativeWindow *> *MSBDCoreNativeWindows(void) { return gShownWindows ?: @[]; }
MSBD_INTERNAL DMNativeWindow *MSBDCoreNativeActiveWindow(void) { return gShownWindows.lastObject; }
MSBD_INTERNAL DMNativeWindow *MSBDCoreNativeActiveApp(void) { return gShownWindows.lastObject; }
MSBD_INTERNAL void MSBDCoreNativeStepBack(NSString *why) { (void)why; }
MSBD_INTERNAL BOOL MSBDCoreNativeWindowKeys(DMNativeWindow *w, UIKey *key) { (void)w; (void)key; return NO; }
MSBD_INTERNAL NSSet<NSString *> *MSBDCoreFinderHiddenApps(void) { return [NSSet set]; }
MSBD_INTERNAL NSString *MSBDCoreFinderOnMyIPad(void) { return @"/tmp"; }
MSBD_INTERNAL void MSBDCoreFinderOpen(NSString *path, BOOL newWindow) { (void)path; (void)newWindow; }
MSBD_INTERNAL NSString *MSBDCoreFinderNorm(NSString *p) { return p; }
MSBD_INTERNAL NSArray<NSDictionary *> *MSBDCoreFinderAppFoldersScan(void) { return @[]; }

MSBD_INTERNAL NSString *MSBDCoreMSWBareTypes(const char *enc) {
    if (!enc) return @"";
    NSMutableString *s = [NSMutableString string];
    for (const char *p = enc; *p; p++) if (*p < '0' || *p > '9') [s appendFormat:@"%c", *p];
    return s;
}
MSBD_INTERNAL BOOL MSBDCoreMSWHasMethod(Class c, NSString *sel, NSString *types) {
    Method m = c ? class_getInstanceMethod(c, NSSelectorFromString(sel)) : NULL;
    return m && [MSBDCoreMSWBareTypes(method_getTypeEncoding(m)) isEqualToString:types];
}
MSBD_INTERNAL NSString *MSBDCoreMSWAppName(NSString *bundle) { return bundle ?: @"App"; }
MSBD_INTERNAL BOOL MSBDCoreMSWForMain(void) { return YES; }
MSBD_INTERNAL BOOL MSBDCoreMSWMulti(void) { return NO; }
MSBD_INTERNAL NSArray<NSNumber *> *MSBDCoreMSWDesks(void) { return @[@1]; }
MSBD_INTERNAL NSUInteger MSBDCoreMSWCur(void) { return 0; }
MSBD_INTERNAL NSInteger MSBDCoreMSWCurId(void) { return 1; }
MSBD_INTERNAL NSString *MSBDCoreMSWDeskName(NSUInteger i) { return [NSString stringWithFormat:@"Desktop %lu", (unsigned long)i + 1]; }
MSBD_INTERNAL void MSBDCoreMSWSwitchTo(NSUInteger to, NSString *why, void (^done)(void)) { (void)to; (void)why; if (done) done(); }
MSBD_INTERNAL NSArray<DMNativeWindow *> *MSBDCoreMSWAwayNatives(void) { return @[]; }
MSBD_INTERNAL NSNumber *MSBDCoreMSWNativeDeskOf(DMNativeWindow *w) { (void)w; return @1; }
MSBD_INTERNAL NSDictionary<NSString *, NSNumber *> *MSBDCoreMSWWinDesk(void) { return @{}; }
MSBD_INTERNAL NSUInteger MSBDCoreMSWElsewhereIndex(NSString *b) { (void)b; return NSNotFound; }
MSBD_INTERNAL NSArray<NSArray *> *MSBDCoreMSWSMDeskWindows(NSInteger did) { (void)did; return @[]; }
MSBD_INTERNAL NSNumber *MSBDCoreMSWSMRecordOf(NSString *k) { (void)k; return nil; }

static NSString *gCallbackBundle = nil;
static int gCallbackPid = 0;
static void RecordUserQuit(NSString *bid, int pid) {
    gCallbackBundle = [bid copy];
    gCallbackPid = pid;
}

static UISegmentedControl *FindSegmented(UIView *root) {
    if ([root isKindOfClass:[UISegmentedControl class]]) return (UISegmentedControl *)root;
    for (UIView *sub in root.subviews) {
        UISegmentedControl *hit = FindSegmented(sub);
        if (hit) return hit;
    }
    return nil;
}

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        if (argc < 2) {
            fprintf(stderr, "usage: test-systemutilities-unit <work-dir>\n");
            return 2;
        }
        NSString *workDir = [NSString stringWithUTF8String:argv[1]];
        NSString *spotDir = [workDir stringByAppendingPathComponent:@"spot"];
        [[NSFileManager defaultManager] createDirectoryAtPath:spotDir withIntermediateDirectories:YES attributes:nil error:nil];

        // 1. Constructor safety across M14 init entry points
        gTestInCtor = YES;
        gSBManagerCallsWhileInCtor = 0;
        MSBDAppLibraryGalleryInit();
        MSBDAppLibraryApplyPref(YES);
        MSBDActMonCmdTabInstall();
        MSBDMemoryMonitorLoadPrefs();
        MSBDSpotlightBridgeInit();
        MSBDSpotlightFilesInit();
        MSBDSpotlightFilesInit(); // idempotent second call
        Check(gSBManagerCallsWhileInCtor == 0,
              @"M14 init entry points perform zero synchronous MSBDSBManager queries while MSBDIsInCtor() is YES");
        gTestInCtor = NO;

        // 2. Activity Monitor window guard, displayKey seam, 5-tab layout, and MSBDOwnAppsRunning()
        gShownWindows = [NSMutableArray array];
        gShowCallCount = 0;
        Check(MSBDOwnAppsRunning() == nil, @"MSBDOwnAppsRunning() is nil when no Activity Monitor window exists");

        gTestNativeMayOpen = NO;
        MSBDActivityMonitorOpenOnDisplay(@"main");
        Check(gShownWindows.count == 0, @"MSBDActivityMonitorOpenOnDisplay honors MSBDNativeMayOpen == NO");

        gTestNativeMayOpen = YES;
        MSBDActivityMonitorOpenOnDisplay(@"main");
        Check(gShownWindows.count == 1 && gShowCallCount == 1,
              @"MSBDActivityMonitorOpenOnDisplay allocates and shows DMActivityMonitorWindow when allowed");
        DMNativeWindow *win = gShownWindows.firstObject;
        Check([win isKindOfClass:[DMActivityMonitorWindow class]] && [win.appName isEqualToString:@"Activity Monitor"],
              @"allocated window is DMActivityMonitorWindow with appName 'Activity Monitor'");
        Check([MSBDOwnAppsRunning() containsObject:@"com.besiktasliseba.macstatusbar.activitymonitor"],
              @"MSBDOwnAppsRunning() reports Activity Monitor while its window is open");

        // Second open reuses the existing window
        MSBDActivityMonitorOpen();
        Check(gShownWindows.count == 1 && gShowCallCount == 2,
              @"MSBDActivityMonitorOpen brings existing DMActivityMonitorWindow forward instead of duplicating");

        [win layoutSubviews];
        UISegmentedControl *tabs = FindSegmented(win);
        Check(tabs != nil && tabs.numberOfSegments == 5,
              @"DMActivityMonitorWindow builds 5-tab UISegmentedControl (CPU/Memory/Energy/Disk/Network)");
        SEL tabSel = NSSelectorFromString(@"dm_tabChanged");
        for (NSInteger i = 0; i < 5; i++) {
            tabs.selectedSegmentIndex = i;
            if ([win respondsToSelector:tabSel]) ((void (*)(id, SEL))objc_msgSend)(win, tabSel);
            [win layoutSubviews];
        }
        [win close];
        Check(MSBDOwnAppsRunning() == nil, @"MSBDOwnAppsRunning() returns nil again after DMActivityMonitorWindow closes");

        // 3. Memory Monitor callback registration + DMMemAppMenuRow quit wiring + dormant bar layout
        MSBDMemorySetUserQuitCallback(RecordUserQuit);
        UIView *fakeBar = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 800, 24)];
        CGFloat afterLeft = MSBDMemoryMonitorLayoutIcon(fakeBar, 620.0, 12.0, [UIFont systemFontOfSize:13.0], 1.0);
        Check(afterLeft == 620.0 && MSBDMemoryMenuTextLabelOf(fakeBar) == nil,
              @"MSBDMemoryMonitorLayoutIcon is a zero-view no-op when memoryMenuBarEnabled is OFF");

        Class rowCls = NSClassFromString(@"DMMemAppMenuRow");
        MSBDMemAppGroup *grp = [MSBDMemAppGroup new];
        grp.bundleID = @"com.example.HeavyApp";
        grp.displayName = @"HeavyApp";
        grp.totalBytes = 512ULL * 1024ULL * 1024ULL;
        grp.rootPid = 4242;
        grp.canQuit = YES;
        id row = ((id (*)(id, SEL, id))objc_msgSend)([rowCls alloc], NSSelectorFromString(@"initWithGroup:"), grp);
        Check(row != nil, @"allocated DMMemAppMenuRow from MSBDSystemUtilities.o");
        gForceQuitBundles = [NSMutableArray array];
        gCallbackBundle = nil;
        gCallbackPid = 0;
        ((void (*)(id, SEL))objc_msgSend)(row, NSSelectorFromString(@"dm_quit"));
        Check([gCallbackBundle isEqualToString:@"com.example.HeavyApp"] && gCallbackPid == 4242
              && [gForceQuitBundles containsObject:@"com.example.HeavyApp"],
              @"DMMemAppMenuRow -dm_quit notifies MSBDMemorySetUserQuitCallback and calls MSBDCoreForceQuitBundle");

        // 4. Spotlight cache cleanup on MSBDSpotlightPublishOff()
        NSString *spotPlist = [spotDir stringByAppendingPathComponent:@"Spotlight.plist"];
        [@"test" writeToFile:spotPlist atomically:YES encoding:NSUTF8StringEncoding error:nil];
        Check([[NSFileManager defaultManager] fileExistsAtPath:spotPlist], @"seeded Spotlight.plist in scratch cache");
        MSBDSpotlightPublishOff();
        Check(![[NSFileManager defaultManager] fileExistsAtPath:spotPlist],
              @"MSBDSpotlightPublishOff removes stale Spotlight.plist from cache dir");

        SpinMainRunLoop(0.02);
        return gFails == 0 ? 0 : 1;
    }
}
