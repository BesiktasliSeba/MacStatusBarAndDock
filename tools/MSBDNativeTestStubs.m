// MSBDNativeTestStubs.m -- Shared Mac Catalyst test stand-ins for MSBDCoreInternal.h bridges when direct-linking MSBDNativeWindowFinder.o.
#import "MSBDNativeTestStubs.h"
#import <objc/message.h>
#import <objc/runtime.h>
#import "../statusbar/MSBDGenie.h"
#import "../statusbar/MSBDTilePlace.h"

void (*gMSBDStubLogHook)(NSString *line) = NULL;
BOOL (*gMSBDStubTestFlagHook)(const char *path) = NULL;
NSArray<UIWindow *> *(*gMSBDStubAllWindowsHook)(void) = NULL;
NSString *(*gMSBDStubICleanBlockerHook)(void) = NULL;
void (*gMSBDStubRespringCheckedOrHook)(dispatch_block_t first, dispatch_block_t otherwise) = NULL;
double (*gMSBDStubProcessAgeHook)(void) = NULL;
void (*gMSBDStubNativeHooksInitHook)(void) = NULL;
BOOL (*gMSBDStubWindowPinBlocksHook)(UIWindow *layer, CGPoint p) = NULL;
UIView *gMSBDStubOverlayView = nil;
UIWindow *gMSBDStubMenuWindow = nil;
UIView *gMSBDStubMenuRotator = nil;
BOOL gMSBDStubDockMenuOpen = NO;
UIWindow *gMSBDStubDockMenuWindow = nil;
CGRect gMSBDStubUsableArea = { {0, 24}, {1366, 1000} };
CGFloat gMSBDStubMenuBarHeight = 24.0;
id (*gMSBDStubSBManagerHook)(const char *cls) = NULL;
BOOL (*gMSBDStubUseSTUIHook)(void) = NULL;
BOOL (*gMSBDStubStockVPNRecheckHook)(UIView *fg) = NULL;

// Headless Mac Catalyst CLI binaries have no NSApplication / Info.plist bundle; stubbing +[UINSApplicationDelegate sharedDelegate]
// prevents UIKitMacHelper from throwing inside -[UIWindow _hostWindow] / -[UIVisualEffectView willMoveToWindow:] / -[UIScrollView _didMoveFromWindow:toWindow:].
__attribute__((constructor)) static void MSBDStubDisableUINSAppDelegate(void) {
    Class c = objc_getClass("UINSApplicationDelegate");
    if (c) {
        Method m = class_getClassMethod(c, NSSelectorFromString(@"sharedDelegate"));
        if (m) method_setImplementation(m, imp_implementationWithBlock(^id(id _self) { (void)_self; return nil; }));
    }
}

void MSBDNativeTestStubsReset(void) {
    gMSBDStubLogHook = NULL;
    gMSBDStubTestFlagHook = NULL;
    gMSBDStubAllWindowsHook = NULL;
    gMSBDStubICleanBlockerHook = NULL;
    gMSBDStubRespringCheckedOrHook = NULL;
    gMSBDStubProcessAgeHook = NULL;
    gMSBDStubNativeHooksInitHook = NULL;
    gMSBDStubWindowPinBlocksHook = NULL;
    gMSBDStubOverlayView = nil;
    gMSBDStubMenuWindow = nil;
    gMSBDStubMenuRotator = nil;
    gMSBDStubDockMenuOpen = NO;
    gMSBDStubDockMenuWindow = nil;
    gMSBDStubUsableArea = CGRectMake(0, 24, 1366, 1000);
    gMSBDStubMenuBarHeight = 24.0;
    gMSBDStubSBManagerHook = NULL;
    gMSBDStubUseSTUIHook = NULL;
    gMSBDStubStockVPNRecheckHook = NULL;
}

// Headless SBLockScreenManager so AlertQueue stays headless on Mac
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
- (BOOL)isUILocked { return YES; }
@end

@implementation SBApplication
- (NSString *)bundleIdentifier { return nil; }
- (NSString *)displayName { return nil; }
@end

@interface DMDesktopItemView : UIView
@property (nonatomic, strong) DMFinderItem *item;
@end
@implementation DMDesktopItemView
@end

@implementation DMLightGroup
- (void)apply {}
- (void)down {}
- (void)up {}
- (void)hover:(UIHoverGestureRecognizer *)g { (void)g; }
@end

@implementation DMRow
- (instancetype)initWithTitle:(NSString *)title enabled:(BOOL)enabled handler:(dispatch_block_t)handler {
    if ((self = [super initWithFrame:CGRectMake(0, 0, 200, 24)])) {
        self.enabled = enabled;
        _handler = [handler copy];
        _label = [[UILabel alloc] initWithFrame:self.bounds];
        _label.text = title;
        [self addSubview:_label];
    }
    return self;
}
- (NSString *)title { return _label.text; }
- (void)refresh {}
- (void)fire:(id)sender forEvent:(UIEvent *)event { (void)sender; (void)event; if (self.enabled && self.handler) self.handler(); }
@end

@implementation DMAXButton
@end

@implementation DMSliderRow
- (instancetype)initWithBundleID:(NSString *)bundleID title:(NSString *)title volume:(float)volume {
    if ((self = [super initWithFrame:CGRectMake(0, 0, 200, 48)])) {
        _bundleID = [bundleID copy];
        _baseTitle = [title copy];
        _nameLabel = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, 200, 16)];
        _nameLabel.text = title;
        _slider = [[UISlider alloc] initWithFrame:CGRectMake(32, 20, 150, 24)];
        _slider.value = volume;
        _muteButton = [UIButton buttonWithType:UIButtonTypeSystem];
        [self addSubview:_nameLabel];
        [self addSubview:_slider];
        [self addSubview:_muteButton];
    }
    return self;
}
@end

MSBD_INTERNAL void MSBDCoreLogWrite(NSString *line) {
    if (gMSBDStubLogHook) gMSBDStubLogHook(line);
}
MSBD_INTERNAL BOOL MSBDCoreTestFlagNow(const char *path) {
    return gMSBDStubTestFlagHook ? gMSBDStubTestFlagHook(path) : NO;
}

MSBD_INTERNAL BOOL MSBDIsInCtor(void) { return NO; }
MSBD_INTERNAL BOOL MSBDCtorSkip(const char *step) { (void)step; return NO; }
MSBD_INTERNAL id MSBDCall(id obj, NSString *name) {
    if (!obj || !name.length) return nil;
    SEL sel = NSSelectorFromString(name);
    if (![obj respondsToSelector:sel]) return nil;
    return ((id (*)(id, SEL))objc_msgSend)(obj, sel);
}
MSBD_INTERNAL id MSBDSBManager(const char *cls) { return gMSBDStubSBManagerHook ? gMSBDStubSBManagerHook(cls) : nil; }
MSBD_INTERNAL SBApplication *MSBDFrontApp(void) { return nil; }
MSBD_INTERNAL UIView *MSBDStageForBundle(NSString *bundleID) { (void)bundleID; return nil; }
MSBD_INTERNAL void MSBDOpenApp(NSString *bundleID) { (void)bundleID; }
MSBD_INTERNAL void MSBDOpenStatusBarSettings(uint32_t target) { (void)target; }
MSBD_INTERNAL void MSBDMemorySetUserQuitCallback(MSBDUserQuitCallbackFn fn) { (void)fn; }

static const char kStubLightGroupKey, kStubOverlayEscapeKey;
static MSBDHomeFolderState gStubHomeFolderState;

MSBD_INTERNAL const void *MSBDCoreLightGroupKey(void) { return &kStubLightGroupKey; }
MSBD_INTERNAL const void *MSBDCoreOverlayEscapeKey(void) { return &kStubOverlayEscapeKey; }
MSBD_INTERNAL UIView *MSBDCoreOverlayView(void) { return gMSBDStubOverlayView; }
MSBD_INTERNAL UIWindow *MSBDCoreMenuWindow(void) { return gMSBDStubMenuWindow; }
MSBD_INTERNAL UIView *MSBDCoreMenuRotator(void) { return gMSBDStubMenuRotator; }
MSBD_INTERNAL BOOL MSBDCoreIsDockMenuOpen(void) { return gMSBDStubDockMenuOpen; }
MSBD_INTERNAL UIWindow *MSBDCoreDockMenuWindow(void) { return gMSBDStubDockMenuWindow; }
MSBD_INTERNAL MSBDHomeFolderState *MSBDCoreHomeFolderStatePtr(void) { return &gStubHomeFolderState; }
MSBD_INTERNAL BOOL MSBDCoreWindowsHiddenForLibrary(void) { return NO; }
MSBD_INTERNAL UIView *MSBDCoreDesktopView(void) { return nil; }
MSBD_INTERNAL void MSBDIdleWakeAll(void) {}   // (nothing rests here)
MSBD_INTERNAL UIScreen *MSBDDisp_DMExternalScreenOf(UIView *v) { (void)v; return nil; }   // (every view is the iPad's)

MSBD_INTERNAL void MSBDCoreAXScreenChanged(id element) { (void)element; }
id gMSBDStubActiveApp;
MSBD_INTERNAL SBApplication *MSBDCoreActiveApp(void) { return gMSBDStubActiveApp; }
MSBD_INTERNAL NSArray<UIView *> *MSBDCoreAerialStages(void) { return @[]; }
MSBD_INTERNAL NSArray<UIWindow *> *MSBDCoreAllWindows(void) { return gMSBDStubAllWindowsHook ? gMSBDStubAllWindowsHook() : @[]; }
MSBD_INTERNAL BOOL MSBDCoreAppInstalled(NSString *bundleID) { (void)bundleID; return NO; }
MSBD_INTERNAL NSString *MSBDCoreBoolStr(id obj, NSString *name) { (void)obj; (void)name; return @"N"; }
MSBD_INTERNAL NSString *MSBDCoreBundleOfSceneID(id scene) { (void)scene; return nil; }
MSBD_INTERNAL void MSBDCoreCloseOverlay(void) { gMSBDStubOverlayView = nil; }
MSBD_INTERNAL dispatch_block_t MSBDCoreCloseThen(dispatch_block_t action) { return action; }
MSBD_INTERNAL void MSBDCoreDeliverURLToWindow(NSString *bundleID, NSURL *url, int attempt) { (void)bundleID; (void)url; (void)attempt; }
MSBD_INTERNAL UIButton *MSBDCoreDialogButton(NSString *title, BOOL bold, UIColor *color, CGRect frame, dispatch_block_t action) {
    (void)bold; (void)color; (void)action;
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    b.frame = frame;
    [b setTitle:title forState:UIControlStateNormal];
    return b;
}
MSBD_INTERNAL CGRect MSBDCoreDockSideKept(CGRect window, unsigned how) { (void)how; return window; }
MSBD_INTERNAL UIWindow *MSBDCoreExtMenuWindowFor(UIView *fg) { (void)fg; return nil; }
MSBD_INTERNAL id MSBDCoreFindJailbreakFolderIcon(NSString **nameOut) { if (nameOut) *nameOut = nil; return nil; }
MSBD_INTERNAL NSString *MSBDCoreFinderICleanAfterBlocker(void) { return gMSBDStubICleanBlockerHook ? gMSBDStubICleanBlockerHook() : nil; }
MSBD_INTERNAL id MSBDCoreFrontBoardSceneForBundle(NSString *bundleID) { (void)bundleID; return nil; }
MSBD_INTERNAL BOOL MSBDCoreGARefuses(NSString *what) { (void)what; return NO; }
MSBD_INTERNAL BOOL MSBDCoreHasHomeIcon(NSString *bundleID) { (void)bundleID; return YES; }
MSBD_INTERNAL void MSBDCoreHomeFolderMovedOn(NSString *what) { (void)what; }
MSBD_INTERNAL BOOL MSBDCoreHomeFolderOpenNow(void) { return NO; }
MSBD_INTERNAL BOOL MSBDCoreIsZetsuWindow(id v) { (void)v; return NO; }
MSBD_INTERNAL BOOL MSBDCoreKeyboardHostIsContainer(UIView *v) { (void)v; return NO; }
MSBD_INTERNAL CGRect MSBDCoreLayoutFrameInArea(NSString *name, CGRect u, CGSize screen) { (void)name; (void)screen; return u; }
MSBD_INTERNAL DMLightGroup *MSBDCoreLightGroupAttach(UIView *container, NSArray<UIControl *> *buttons, NSArray<UIView *> *dots, NSString *(^bundle)(void)) {
    (void)buttons;
    DMLightGroup *g = [DMLightGroup new];
    g.container = container; g.dots = dots; g.bundle = bundle;
    return g;
}
MSBD_INTERNAL void MSBDCoreLightGroupsRefresh(void) {}
@interface MSBDHeadlessVisualEffectView : UIVisualEffectView
@end
@implementation MSBDHeadlessVisualEffectView
- (void)willMoveToWindow:(UIWindow *)newWindow {
    struct objc_super sup = { self, [UIView class] };
    ((void (*)(struct objc_super *, SEL, UIWindow *))objc_msgSendSuper)(&sup, _cmd, newWindow);
}
@end

MSBD_INTERNAL UIVisualEffectView *MSBDCoreMakeBlur(CGFloat radius) {
    UIVisualEffectView *v = [[MSBDHeadlessVisualEffectView alloc] initWithEffect:nil];
    v.layer.cornerRadius = radius;
    return v;
}
MSBD_INTERNAL UIView *MSBDCoreMakeFitPanel(NSArray *items, CGFloat room) { (void)items; (void)room; return [[UIView alloc] initWithFrame:CGRectMake(0, 0, 200, 120)]; }
MSBD_INTERNAL UIView *MSBDCoreMakeLightDot(NSInteger i, BOOL inward, UIImageView **glyphOut) {
    (void)i; (void)inward;
    if (glyphOut) *glyphOut = [UIImageView new];
    return [[UIView alloc] initWithFrame:CGRectMake(0, 0, 12, 12)];
}
int gMSBDStubOverlays;
MSBD_INTERNAL UIControl *MSBDCoreMakeOverlay(UIView *host, CGFloat dimAlpha) {
    gMSBDStubOverlays++;
    (void)dimAlpha;
    UIControl *c = [[UIControl alloc] initWithFrame:host ? host.bounds : CGRectMake(0, 0, 1366, 1024)];
    if (host) [host addSubview:c];
    gMSBDStubOverlayView = c;
    return c;
}
MSBD_INTERNAL UIView *MSBDCoreMakeResizeGrip(void) { return [[UIView alloc] initWithFrame:CGRectMake(0, 0, 12, 12)]; }
MSBD_INTERNAL CGFloat MSBDCoreMenuBarHeight(void) { return gMSBDStubMenuBarHeight; }
MSBD_INTERNAL UIView *MSBDCoreMenuHost(void) { return gMSBDStubMenuRotator; }
MSBD_INTERNAL void MSBDCoreNativeHooksInit(void) { if (gMSBDStubNativeHooksInitHook) gMSBDStubNativeHooksInitHook(); }
MSBD_INTERNAL void MSBDCoreNativeMenuBarChanged(void) {}
MSBD_INTERNAL void MSBDCoreOpenHomeFolder(id icon, NSString *what) { (void)icon; (void)what; }
MSBD_INTERNAL void MSBDCoreOpenSettingsLink(NSString *link) { (void)link; }
// 1.9.0 WA5 (statusbar/MSBDWebAppDock.m, not linked here): Finder's web apps -- none on the Mac (no record), so Finder lists, names and copies as before.
__attribute__((visibility("hidden"))) NSString *MSBDWebAppIDAtPath(NSString *path, BOOL *alias) { (void)path; if (alias) *alias = NO; return nil; }
__attribute__((visibility("hidden"))) NSArray<NSDictionary *> *MSBDWebAppRecordApps(void) { return @[]; }
__attribute__((visibility("hidden"))) BOOL MSBDWebAppAliasFor(NSString *src, NSString **target, NSString **aliasName) { (void)src; (void)target; (void)aliasName; return NO; }
MSBD_INTERNAL double MSBDCoreProcessAge(void) { return gMSBDStubProcessAgeHook ? gMSBDStubProcessAgeHook() : 3600.0; }
MSBD_INTERNAL id MSBDCoreProxyForBundle(NSString *bundleID) { (void)bundleID; return nil; }
MSBD_INTERNAL void MSBDCoreResignWindowedKeyboards(NSString *exceptBundle) { (void)exceptBundle; }
MSBD_INTERNAL UIColor *MSBDCoreResizeGripColor(BOOL dark) { return dark ? [UIColor whiteColor] : [UIColor blackColor]; }
MSBD_INTERNAL void MSBDCoreRespringChecked(void) { if (gMSBDStubRespringCheckedOrHook) gMSBDStubRespringCheckedOrHook(nil, nil); }
MSBD_INTERNAL void MSBDCoreRespringCheckedOr(dispatch_block_t first, dispatch_block_t otherwise) {
    if (gMSBDStubRespringCheckedOrHook) gMSBDStubRespringCheckedOrHook(first, otherwise);
}
MSBD_INTERNAL int MSBDCoreRingerMutedState(void) { return 0; }
MSBD_INTERNAL BOOL MSBDCoreSBIsBarWindowName(NSString *name) { return [name isEqualToString:@"UIStatusBarWindow"]; }
MSBD_INTERNAL BOOL MSBDCoreSMEngine(void) { return NO; }
MSBD_INTERNAL NSArray<NSString *> *MSBDCoreSMWindowBundles(void) { return @[]; }
MSBD_INTERNAL id MSBDCoreSceneForBundle(NSString *bundleID) { (void)bundleID; return nil; }
MSBD_INTERNAL void MSBDCoreScrollTurnWindowClass(Class sub) { (void)sub; }
MSBD_INTERNAL void MSBDCoreShowConfirm(UIView *host, NSString *title, NSString *message, NSString *confirmTitle, BOOL destructive, dispatch_block_t confirm) {
    (void)host; (void)title; (void)message; (void)confirmTitle; (void)destructive; (void)confirm;
}
MSBD_INTERNAL void MSBDCoreSnapInvalidate(void) {}
MSBD_INTERNAL NSString *MSBDCoreStageBundle(UIView *stage) { (void)stage; return nil; }
MSBD_INTERNAL BOOL MSBDCoreStageMinimized(UIView *stage) { (void)stage; return NO; }
MSBD_INTERNAL CGRect MSBDCoreUsableArea(void) { return gMSBDStubUsableArea; }
MSBD_INTERNAL id MSBDCoreZetsuController(UIWindow *w) { (void)w; return nil; }
MSBD_INTERNAL NSString *MSBDCoreZetsuWindowBundle(UIWindow *w) { (void)w; return nil; }

MSBD_INTERNAL void MSBDCoreAMCmdTabAppsForward(void) {}
MSBD_INTERNAL BOOL MSBDCoreDesktopShownAtScreen(CGPoint sp) { (void)sp; return NO; }
MSBD_INTERNAL CGFloat MSBDCoreDesktopWindowLevel(void) { return -2.0; }
MSBD_INTERNAL BOOL MSBDCoreDesktopHasKeysNow(void) { return NO; }
MSBD_INTERNAL void MSBDCoreDesktopYieldKeys(void) {}
BOOL gMSBDStubKeysLocked;
MSBD_INTERNAL BOOL MSBDKeysLocked(void) { return gMSBDStubKeysLocked; }
MSBD_INTERNAL BOOL MSBDCoreDesktopTypingTakes(CGPoint sp, UIScreen *screen) { (void)sp; (void)screen; return NO; }
MSBD_INTERNAL void MSBDCoreKeyboardDockWatch(void) {}
MSBD_INTERNAL NSString *MSBDCoreDesktopFolderAt(CGPoint sp, UIView **icon) { (void)sp; if (icon) *icon = nil; return nil; }
MSBD_INTERNAL void MSBDCoreDesktopTakeDrop(DMFDrag *d, CGPoint sp, NSString *dest, BOOL ontoFolderIcon) { (void)d; (void)sp; (void)dest; (void)ontoFolderIcon; }

MSBD_INTERNAL void MSBDCoreDeskVolNoteExpectedEject(NSString *root) { (void)root; }
MSBD_INTERNAL BOOL MSBDCoreDeskVolConfirmMultiPartitionEject(NSString *root, NSString *name, void (^proceed)(void)) { (void)root; (void)name; (void)proceed; return NO; }
MSBD_INTERNAL void MSBDCoreDeskVolEjectStateChanged(void) {}
MSBD_INTERNAL void MSBDCoreDeskVolDrivesChanged(NSArray<NSDictionary *> *drives, BOOL first) { (void)drives; (void)first; }
MSBD_INTERNAL BOOL MSBDCoreDeskVolShowGetInfo(DMFinderItem *it, DMFinderWindow *win) { (void)it; (void)win; return NO; }

MSBD_INTERNAL void MSBDCoreStickyPutBack(NSString *path, void (^done)(NSError *e)) { (void)path; if (done) done(nil); }
MSBD_INTERNAL void MSBDCoreStickyUndoTrash(NSArray<NSArray<NSString *> *> *pairs, DMFinderWindow *window) { (void)pairs; (void)window; }

MSBD_INTERNAL NSArray<UIScreen *> *MSBDCoreDispScreens(void) { return @[ [UIScreen mainScreen] ]; }
MSBD_INTERNAL void MSBDCoreDispReload(void) {}
MSBD_INTERNAL BOOL MSBDCoreDispBool(UIScreen *s, const char *part, const char *key, BOOL ipad) { (void)s; (void)part; (void)key; return ipad; }

MSBD_INTERNAL CGRect MSBDCoreRStripNativeFlight(DMNativeWindow *w, BOOL into) { (void)w; (void)into; return CGRectNull; }
MSBD_INTERNAL void MSBDCoreRStripNativeLanded(DMNativeWindow *w) { (void)w; }
MSBD_INTERNAL BOOL MSBDCoreRStripWindowDrag(UIView *win, UIGestureRecognizer *g, UIGestureRecognizerState state) { (void)win; (void)g; (void)state; return NO; }
// (the Genie Effect and the tiles at the screen's edges, 1.9.5.2: never used here, so a window minimizes, comes back and is dragged as without them)
BOOL MSBDGenieIn(UIView *window, CGRect icon, int side, id<UICoordinateSpace> space, void (^done)(BOOL finished)) { (void)window; (void)icon; (void)side; (void)space; (void)done; return NO; }
BOOL MSBDGenieOut(UIView *window, CGRect icon, int side, id<UICoordinateSpace> space, void (^done)(BOOL finished)) { (void)window; (void)icon; (void)side; (void)space; (void)done; return NO; }
BOOL MSBDGenieFlies(UIView *window) { (void)window; return NO; }
void MSBDGenieCut(UIView *window) { (void)window; }
BOOL MSBDTileDrag(UIView *win, UIGestureRecognizer *g, UIGestureRecognizerState state, CGPoint at, CGRect before) { (void)win; (void)g; (void)state; (void)at; (void)before; return NO; }
MSBD_INTERNAL int MSBDWin_DMDockSideNow(CGSize screen) { (void)screen; return 0; }   // (the Dock at the bottom, common/DockSide.h)

MSBD_INTERNAL BOOL MSBDCoreSMDeskIsFaded(void) { return NO; }
MSBD_INTERNAL void MSBDCoreTitleTapAttach(UIView *bar, int kind) { (void)bar; (void)kind; }
MSBD_INTERNAL void MSBDCoreTitleRecordMovedView(UIView *v) { (void)v; }
MSBD_INTERNAL void MSBDCoreTitleRecordFollowDesktopView(UIView *v, CGRect wasFrame, CGRect newFrame) { (void)v; (void)wasFrame; (void)newFrame; }
MSBD_INTERNAL void MSBDCoreTitleRecordNativeTo(DMNativeWindow *w, CGRect to) { (void)w; (void)to; }
MSBD_INTERNAL void MSBDCorePinSyncBarButton(UIView *bar, NSString *pinKey, BOOL lightsOnRight, BOOL activeLook) { (void)bar; (void)pinKey; (void)lightsOnRight; (void)activeLook; }
MSBD_INTERNAL BOOL MSBDCoreWindowPinBlocksUnpinnedNativePoint(UIWindow *layer, CGPoint layerPoint) {
    return gMSBDStubWindowPinBlocksHook ? gMSBDStubWindowPinBlocksHook(layer, layerPoint) : NO;
}
MSBD_INTERNAL void MSBDCoreWindowPinSyncNative(void) {}

// (fix after M11: DMFinderApplyPref's two StatusBar.x calls, nothing to do in a unit test -- as the sliced test's empty stubs before)
MSBD_INTERNAL void MSBDCoreDesktopApplyPref(void) {}
MSBD_INTERNAL void MSBDCoreLockFirstPageApplyPref(void) {}
int gMSBDTestFinderDockInits = 0;

// ---- M05 MSBDCoreInternal.h stubs ----
static int gStubBarSize = 0;
static NSHashTable *gStubCopies = nil, *gStubAllBarCopies = nil;
static BOOL gStubScreenOff = NO, gStubWiFiMenuOn = NO, gStubBattMenuOn = NO, gStubAirPodsMenuOn = NO, gStubShowMuteIcon = YES, gStubRingerMuted = NO;
static unsigned gStubSBItemHooks = 0;
#if DEBUG
static unsigned gStubIconsUpdatedCalls = 0, gStubIconsUpdatedLayouts = 0;
MSBD_INTERNAL unsigned *MSBDCoreIconsUpdatedCallsPtr(void) { return &gStubIconsUpdatedCalls; }
MSBD_INTERNAL unsigned *MSBDCoreIconsUpdatedLayoutsPtr(void) { return &gStubIconsUpdatedLayouts; }
MSBD_INTERNAL void MSBDCoreSymbolize(unsigned long long a) { (void)a; }
#endif
static const char kStubLogoKey, kStubClockBtnKey, kStubHoldKey, kStubNoClockKey, kStubAudioLblKey, kStubAudioPillKey;
static const char kStubWiFiIconKey, kStubWiFiBtnKey, kStubBattBtnKey, kStubCCIconKey, kStubCCBtnKey, kStubCCPillKey;
static const char kStubAirPodsBtnKey, kStubAirPodsIconKey, kStubMuteIconKey;

MSBD_INTERNAL int *MSBDCoreBarSizePtr(void) { return &gStubBarSize; }
MSBD_INTERNAL NSHashTable *MSBDCoreCopiesTable(void) { if (!gStubCopies) gStubCopies = [NSHashTable weakObjectsHashTable]; return gStubCopies; }
MSBD_INTERNAL NSHashTable *MSBDCoreAllBarCopiesTable(void) { if (!gStubAllBarCopies) gStubAllBarCopies = [NSHashTable weakObjectsHashTable]; return gStubAllBarCopies; }
MSBD_INTERNAL BOOL *MSBDCoreScreenOffPtr(void) { return &gStubScreenOff; }
MSBD_INTERNAL BOOL *MSBDCoreWiFiMenuOnPtr(void) { return &gStubWiFiMenuOn; }
MSBD_INTERNAL BOOL *MSBDCoreBattMenuOnPtr(void) { return &gStubBattMenuOn; }
MSBD_INTERNAL BOOL *MSBDCoreAirPodsMenuOnPtr(void) { return &gStubAirPodsMenuOn; }
MSBD_INTERNAL BOOL *MSBDCoreShowMuteIconPtr(void) { return &gStubShowMuteIcon; }
MSBD_INTERNAL BOOL *MSBDCoreRingerMutedPtr(void) { return &gStubRingerMuted; }
MSBD_INTERNAL unsigned *MSBDCoreSBItemHooksPtr(void) { return &gStubSBItemHooks; }

MSBD_INTERNAL const void *MSBDCoreLogoKey(void) { return &kStubLogoKey; }
MSBD_INTERNAL const void *MSBDCoreClockButtonKey(void) { return &kStubClockBtnKey; }
MSBD_INTERNAL const void *MSBDCoreHoldKey(void) { return &kStubHoldKey; }
MSBD_INTERNAL const void *MSBDCoreNoClockLayoutKey(void) { return &kStubNoClockKey; }
MSBD_INTERNAL const void *MSBDCoreAudioLabelKey(void) { return &kStubAudioLblKey; }
MSBD_INTERNAL const void *MSBDCoreAudioPillKey(void) { return &kStubAudioPillKey; }
MSBD_INTERNAL const void *MSBDCoreWiFiIconKey(void) { return &kStubWiFiIconKey; }
MSBD_INTERNAL const void *MSBDCoreWiFiButtonKey(void) { return &kStubWiFiBtnKey; }
MSBD_INTERNAL const void *MSBDCoreBattButtonKey(void) { return &kStubBattBtnKey; }
MSBD_INTERNAL const void *MSBDCoreCCIconKey(void) { return &kStubCCIconKey; }
MSBD_INTERNAL const void *MSBDCoreCCButtonKey(void) { return &kStubCCBtnKey; }
MSBD_INTERNAL const void *MSBDCoreCCPillKey(void) { return &kStubCCPillKey; }
MSBD_INTERNAL const void *MSBDCoreAirPodsButtonKey(void) { return &kStubAirPodsBtnKey; }
MSBD_INTERNAL const void *MSBDCoreAirPodsIconKey(void) { return &kStubAirPodsIconKey; }
MSBD_INTERNAL const void *MSBDCoreMuteIconKey(void) { return &kStubMuteIconKey; }

MSBD_INTERNAL void MSBDCoreAbout(void) {}
MSBD_INTERNAL UIImage *MSBDCoreAppIcon(NSString *bundleID) { (void)bundleID; return nil; }
MSBD_INTERNAL unsigned MSBDAppsGen(void) { return 0; }   // (no app comes or goes here)
MSBD_INTERNAL void MSBDCoreAttachMenuHover(UIControl *overlay, UIView *fg, UIView *host, UIButton *currentButton) { (void)overlay; (void)fg; (void)host; (void)currentButton; }
MSBD_INTERNAL CGFloat MSBDCoreBarCopyHeight(UIView *fg) { return fg ? fg.bounds.size.height : 24.0; }
MSBD_INTERNAL CGFloat MSBDCoreBarItemScale(UIView *fg) { (void)fg; return 1.0; }
MSBD_INTERNAL BOOL MSBDCoreBarRTL(UIView *v) { return v.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft; }
MSBD_INTERNAL CGRect MSBDCoreBarRect(UIView *fg, BOOL rtl, CGRect r) {
    if (!rtl) return r;
    return CGRectMake(fg.bounds.size.width - r.origin.x - r.size.width, r.origin.y, r.size.width, r.size.height);
}
MSBD_INTERNAL CGRect MSBDCoreBarSnapRect(UIView *fg, BOOL rtl, CGRect r) { return MSBDCoreBarRect(fg, rtl, r); }
MSBD_INTERNAL CGFloat MSBDCoreBarLead(UIView *fg, BOOL rtl, CGRect r) { return rtl ? (fg.bounds.size.width - CGRectGetMaxX(r)) : r.origin.x; }
MSBD_INTERNAL CGFloat MSBDCoreBarTrail(UIView *fg, BOOL rtl, CGRect r) { return rtl ? (fg.bounds.size.width - r.origin.x) : CGRectGetMaxX(r); }
MSBD_INTERNAL void MSBDCoreBattHoldHookInit(void) {}
MSBD_INTERNAL BOOL MSBDCoreButtonPointerEffects(void) { return NO; }
MSBD_INTERNAL BOOL MSBDCoreCCPanelWanted(void) { return NO; }
MSBD_INTERNAL NSString *MSBDCoreCCTFrameworkString(const char *framework, const char *symbol) { (void)framework; (void)symbol; return nil; }
MSBD_INTERNAL UIImage *MSBDCoreCCTSymbol(NSString *name, CGFloat pt, UIImageSymbolWeight w) {
    return [UIImage systemImageNamed:name withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:pt weight:w]];
}
MSBD_INTERNAL void MSBDCoreCCTWiFiListChanged(void) {}
MSBD_INTERNAL BOOL MSBDCoreCCTWiFiPageShown(void) { return NO; }
MSBD_INTERNAL BOOL MSBDCoreControlCenterActive(void) { return NO; }
MSBD_INTERNAL id MSBDCoreControlCenterController(void) { return nil; }
MSBD_INTERNAL CGRect MSBDCoreConvertToHost(UIView *view, CGRect rect, UIView *host) { return (view && host) ? [view convertRect:rect toView:host] : rect; }
MSBD_INTERNAL BOOL MSBDCoreCoverSheetShown(void) { return NO; }
MSBD_INTERNAL void MSBDCoreDispSettingsOpenIPad(NSString *display) { (void)display; }
MSBD_INTERNAL CGFloat MSBDCoreEffectiveAlpha(UIView *v) {
    CGFloat a = 1.0;
    for (UIView *cur = v; cur; cur = cur.superview) { if (cur.hidden) return 0.0; a *= cur.alpha; }
    return a;
}
MSBD_INTERNAL BOOL MSBDCoreFocusLock18OK(void) { return YES; }
MSBD_INTERNAL uint64_t MSBDCoreFootprintBytes(int pid) { (void)pid; return 0; }
MSBD_INTERNAL void MSBDCoreForceLeftToRight(UIView *v, int depth) { (void)v; (void)depth; }
MSBD_INTERNAL void MSBDCoreGateTimer(NSTimer *t) { (void)t; }
MSBD_INTERNAL BOOL MSBDCoreHardwareKeyboardAttached(void) { return YES; }
MSBD_INTERNAL UIView *MSBDCoreHostFor(UIView *fg) { return fg.window ?: fg; }
MSBD_INTERNAL CGRect MSBDCoreImageInkRect(UIImage *img) {
    if (!img) return CGRectNull;
    CGFloat sc = img.scale > 0 ? img.scale : 2.0;
    size_t w = (size_t)ceil(img.size.width * sc), h = (size_t)ceil(img.size.height * sc);
    if (!w || !h || w > 4096 || h > 4096) return CGRectNull;
    uint8_t *buf = calloc(w * h, 4);
    if (!buf) return CGRectNull;
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef c = CGBitmapContextCreate(buf, w, h, 8, w * 4, cs, kCGImageAlphaPremultipliedLast);
    CGColorSpaceRelease(cs);
    if (!c) { free(buf); return CGRectNull; }
    UIGraphicsPushContext(c);
    CGContextTranslateCTM(c, 0, h); CGContextScaleCTM(c, sc, -sc);
    [img drawAtPoint:CGPointZero];
    UIGraphicsPopContext();
    size_t minx = w, miny = h, maxx = 0, maxy = 0;
    for (size_t y = 0; y < h; y++) for (size_t x = 0; x < w; x++)
        if (buf[(y * w + x) * 4 + 3] > 40) { if (x < minx) minx = x; if (x > maxx) maxx = x; if (y < miny) miny = y; if (y > maxy) maxy = y; }
    CGContextRelease(c); free(buf);
    if (maxx < minx) return CGRectNull;
    return CGRectMake(minx / sc, miny / sc, (maxx - minx + 1) / sc, (maxy - miny + 1) / sc);
}
MSBD_INTERNAL BOOL MSBDCoreIsMenuWindowHost(UIView *host) { (void)host; return YES; }
MSBD_INTERNAL UIColor *MSBDCoreLightColor(NSInteger i) { return i == 0 ? [UIColor systemRedColor] : (i == 1 ? [UIColor systemYellowColor] : [UIColor systemGreenColor]); }
MSBD_INTERNAL void MSBDCoreLoadPrefs(void) {}
MSBD_INTERNAL BOOL MSBDCoreLockUp(id mgr) { (void)mgr; return NO; }
MSBD_INTERNAL UIControl *MSBDCoreMakeOverlayFor(UIView *host, CGFloat dimAlpha, BOOL menu) { (void)menu; return MSBDCoreMakeOverlay(host, dimAlpha); }
MSBD_INTERNAL UIView *MSBDCoreMakePanelLike(NSArray *items, UIView *old) { (void)items; (void)old; return [[UIView alloc] initWithFrame:CGRectMake(0, 0, 220, 120)]; }
MSBD_INTERNAL CGFloat MSBDCoreMenuBarHeightHere(void) { return gMSBDStubMenuBarHeight; }
MSBD_INTERNAL UIColor *MSBDCoreMenuDividerColor(void) { return [UIColor separatorColor]; }
MSBD_INTERNAL CGFloat MSBDCoreMenuHostWidth(UIView *host) { return host ? host.bounds.size.width : 1366.0; }
MSBD_INTERNAL CGFloat MSBDCoreMenuHostHeight(UIView *host) { return host ? host.bounds.size.height : 1024.0; }
MSBD_INTERNAL CGFloat MSBDCoreMenuRowH(void) { return 24.0; }
MSBD_INTERNAL CGFloat MSBDCoreMenuScreenHeight(void) { return 1024.0; }
MSBD_INTERNAL CGFloat MSBDCoreMenuSepH(void) { return 9.0; }
MSBD_INTERNAL int MSBDCoreMenuSize(void) { return gStubBarSize; }
MSBD_INTERNAL CGFloat MSBDCoreMenuTextPt(void) { return 14.0; }
MSBD_INTERNAL BOOL MSBDCoreNewOS(void) { return YES; }
MSBD_INTERNAL void MSBDCoreOpenURL(NSString *urlString, NSString *tag) { (void)urlString; (void)tag; }
MSBD_INTERNAL int MSBDCorePidForApp(SBApplication *app) { (void)app; return 0; }
MSBD_INTERNAL void MSBDCorePresentMenu(UIButton *btn, const void *labelKey, const void *pillKey, NSArray *items) { (void)btn; (void)labelKey; (void)pillKey; (void)items; }
MSBD_INTERNAL void MSBDCoreRemoveOverlayNow(void) { gMSBDStubOverlayView = nil; }
MSBD_INTERNAL BOOL MSBDCoreRowsHostLocked(void) { return NO; }
MSBD_INTERNAL void MSBDCoreSBDiagFlush(void) {}
MSBD_INTERNAL BOOL MSBDCoreSBUseSTUI(void) { return gMSBDStubUseSTUIHook ? gMSBDStubUseSTUIHook() : NO; }
MSBD_INTERNAL BOOL MSBDCoreStockVPNRecheck(UIView *fg) { return gMSBDStubStockVPNRecheckHook ? gMSBDStubStockVPNRecheckHook(fg) : NO; }
MSBD_INTERNAL BOOL MSBDCoreTitleTapWithMenuOpen(UIButton *btn) { (void)btn; return NO; }
MSBD_INTERNAL UIView *MSBDCoreTopStage(void) { return nil; }
MSBD_INTERNAL UIView *MSBDCoreTrailingContainer(UIView *fg) { return [fg.subviews lastObject]; }
MSBD_INTERNAL NSArray *MSBDCoreUserRunningApps(void) { return @[]; }
MSBD_INTERNAL BOOL MSBDCoreWindowsOwnStatusBar(void) { return NO; }
MSBD_INTERNAL BOOL MSBDCoreBridgeSceneOK(id scene, NSString *bundleID) { (void)scene; (void)bundleID; return NO; }
MSBD_INTERNAL id MSBDCoreBridgeScene(NSString *bundleID) { (void)bundleID; return nil; }
MSBD_INTERNAL BOOL MSBDCoreBridgeSendTo(id scene, NSString *bundleID, unsigned long channel, uint64_t word, NSData *data, dispatch_queue_t queue, void (^answer)(NSArray<NSNumber *> *reports, NSData *answerData)) {
    (void)scene; (void)bundleID; (void)channel; (void)word; (void)data; (void)queue; (void)answer; return NO;
}
MSBD_INTERNAL BOOL MSBDCoreBridgeSend(NSString *bundleID, unsigned long channel, uint64_t word, NSData *data, dispatch_queue_t queue, void (^answer)(NSArray<NSNumber *> *reports, NSData *answerData)) {
    (void)bundleID; (void)channel; (void)word; (void)data; (void)queue; (void)answer; return NO;
}

MSBD_INTERNAL UIUserInterfaceStyle MSBDCCCore_DMSystemInterfaceStyle(void) { return UIUserInterfaceStyleLight; }   // (261: the nested folder menus' appearance, StatusBar.x)

#ifdef MSBD_STUB_M05_ONLY
MSBD_INTERNAL NSSet<NSString *> *MSBDFinderHiddenApps(void) { return [NSSet set]; }
MSBD_INTERNAL int MSBDDriveIconStyleStored(void) { return 0; }
MSBD_INTERNAL UIImage *MSBDDrivePictureInStyle(int kind, CGFloat side, int style) { (void)kind; (void)side; (void)style; return [UIImage new]; }
// (174: About This iPad is one of the native windows on the iPad's screen -- MSBDSystemMenus.m's DMAboutWindow: the base it is made of and the
//  bridges it opens with. No host (gMSBDStubNativeHost nil): DMShowAbout takes 1.8.9.8's panel; a host: the windows shown are listed in
//  gMSBDStubNativeWindows (this desktop's), gMSBDStubAwayNatives stands for the other desktops')
UIView *gMSBDStubNativeHost = nil;
NSMutableArray<DMNativeWindow *> *gMSBDStubNativeWindows = nil, *gMSBDStubAwayNatives = nil;
__weak DMNativeWindow *gMSBDStubNativeActive = nil;
int gMSBDStubNativeActivations = 0;
@implementation DMNativeWindow
- (instancetype)initWithTitle:(NSString *)title frame:(CGRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    _title = [title copy]; _appName = @"Finder"; _resizable = YES; _minimizable = YES; _restoreFrame = CGRectNull; _minSize = CGSizeMake(420.0, 260.0);
    return self;
}
- (BOOL)dm_takesPoint:(CGPoint)q { return CGRectContainsPoint(self.frame, q); }
- (BOOL)dm_comesLast { return NO; }
- (void)show {
    self.hidden = NO;
    if (gMSBDStubNativeHost && self.superview != gMSBDStubNativeHost) [gMSBDStubNativeHost addSubview:self];
    if (!gMSBDStubNativeHost) return;
    if (!gMSBDStubNativeWindows) gMSBDStubNativeWindows = [NSMutableArray array];
    if (![gMSBDStubNativeWindows containsObject:self]) [gMSBDStubNativeWindows addObject:self];
    [self activate];
}
- (void)activate { gMSBDStubNativeActive = self; gMSBDStubNativeActivations++; if (self.onActiveChanged) self.onActiveChanged(self, YES); }
- (void)close { if (self.onClose) self.onClose(self); [gMSBDStubNativeWindows removeObjectIdenticalTo:self]; [self removeFromSuperview]; }
- (void)minimize {}
- (void)dm_minimizeNow {}
- (void)zoom {}
- (BOOL)dm_isChrome:(UIView *)v { (void)v; return NO; }
- (UIView *)dm_titleArea { return nil; }
@end
MSBD_INTERNAL BOOL MSBDNativeMayOpen(NSString *what) { (void)what; return YES; }
MSBD_INTERNAL CGRect MSBDNativeDesktop(void) { return gMSBDStubUsableArea; }
MSBD_INTERNAL UIView *MSBDNativeHost(void) { return gMSBDStubNativeHost; }
MSBD_INTERNAL NSArray<DMNativeWindow *> *MSBDCoreNativeWindows(void) { return gMSBDStubNativeWindows ?: @[]; }
MSBD_INTERNAL NSArray<DMNativeWindow *> *MSBDCoreMSWAwayNatives(void) { return gMSBDStubAwayNatives ?: @[]; }
MSBD_INTERNAL NSNumber *MSBDCoreMSWNativeDeskOf(DMNativeWindow *w) { (void)w; return nil; }
MSBD_INTERNAL UIUserInterfaceStyle MSBDMenu_DMSystemInterfaceStyle(void) { return UIUserInterfaceStyleLight; }
#endif
