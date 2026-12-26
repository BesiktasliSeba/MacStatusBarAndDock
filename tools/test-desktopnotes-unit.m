// FEATURE: desktop-notes
// test-desktopnotes-unit.m -- Direct-linked Mac Catalyst unit test for statusbar/MSBDDesktopNotes.m (Wave 1 Batch A, M12).
// Compiles statusbar/MSBDDesktopNotes.m as a real translation unit and links directly against MSBDDesktopNotes.o,
// exercising MSBDDesktopForDisplay/SetForDisplay, DockLevelStack (MSBDDockLevelSetReason/HasReason/IsActive),
// MSBDDesktopAreaChanged, MSBDWallpaperApplyPref/IsDarkOn, MSBDLockFirstPageApplyPref, MSBDDesktopIsTyping/EndTyping,
// MSBDStickyFlush, and %ctor safety (MSBDIsInCtor() == YES -> 0 MSBDSBManager calls).

#import <UIKit/UIKit.h>
#import "../statusbar/MSBDDesktopNotes.h"
#import <objc/message.h>
#include <stdarg.h>

static int gFails = 0;
static void check(BOOL ok, const char *what) {
    printf("%s  %s\n", ok ? "PASS" : "FAIL", what);
    if (!ok) gFails++;
}

// ---- Mock Core / Sibling State ----
static BOOL gMockInCtor = NO;
static int gSBManagerCalls = 0;
static BOOL gMockFinderOn = YES;
static BOOL gMockHomeMenuOpen = NO;
static CGRect gMockOwnKBFrame = {{0, 0}, {0, 0}};
static NSUInteger gMockAppIconGen = 0;
static int gMockDriveStyle = MSBD_DRIVE_STYLE_MODERN;
static NSMutableArray<UIWindow *> *gMockWindows;

void MSHookMessageEx(Class _class, SEL message, IMP hook, IMP *old) {
    if (old && _class && message) *old = class_getMethodImplementation(_class, message);
}

@implementation SBApplication
- (NSString *)bundleIdentifier { return @"com.apple.Preferences"; }
- (NSString *)displayName { return @"Settings"; }
@end

@implementation DMNativeWindow
- (instancetype)initWithTitle:(NSString *)title frame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) { _title = [title copy]; }
    return self;
}
- (BOOL)dm_takesPoint:(CGPoint)q { (void)q; return NO; }
- (void)show {}
- (void)activate {}
- (void)close {}
- (void)minimize {}
- (void)dm_minimizeNow {}
- (void)zoom {}
- (UIView *)dm_titleArea { return nil; }   // (174: the base's, a window that draws its own frame names its own)
- (BOOL)dm_isChrome:(UIView *)v { (void)v; return NO; }
- (BOOL)dm_comesLast { return NO; }
@end

@implementation DMNativeWindow (Sheet)
- (void)sheetTitle:(NSString *)title message:(NSString *)message field:(NSString *)field action:(NSString *)action destructive:(BOOL)destructive then:(void (^)(NSString *text))then {
    (void)title; (void)message; (void)field; (void)action; (void)destructive; (void)then;
}
- (void)sheetTitle:(NSString *)title message:(NSString *)message field:(NSString *)field action:(NSString *)action destructive:(BOOL)destructive then:(void (^)(NSString *text))then cancel:(void (^)(void))cancel {
    (void)title; (void)message; (void)field; (void)action; (void)destructive; (void)then; (void)cancel;
}
- (BOOL)hasSheet { return NO; }
@end

@implementation DMAXButton
@end

@implementation DMRow
- (instancetype)initWithTitle:(NSString *)title enabled:(BOOL)enabled handler:(dispatch_block_t)handler {
    if ((self = [super initWithFrame:CGRectMake(0, 0, 180, 24)])) {
        _label = [UILabel new]; _label.text = title;
        self.enabled = enabled; _handler = [handler copy];
    }
    return self;
}
- (void)refresh {}
- (void)fire:(id)sender forEvent:(UIEvent *)event { (void)sender; (void)event; if (_handler) _handler(); }
@end

@implementation DMWiFiHeaderRow
- (instancetype)initWithTitle:(NSString *)title { return [super initWithTitle:title enabled:NO handler:nil]; }
@end

@implementation DMFinderItem
@end

@implementation DMFDrag
@end

@implementation DMFinderWindow
- (NSString *)path { return @"/var/mobile/Documents/Desktop"; }
- (void)setPath:(NSString *)p { (void)p; }
- (void)dm_selectPathsWhenListed:(NSArray<NSString *> *)paths { (void)paths; }
- (void)dm_renameWhenListed:(NSString *)path { (void)path; }
- (void)fileWork:(NSString *)what work:(NSError *(^)(void))work { (void)what; if (work) (void)work(); }
- (void)dm_moveItems:(NSArray<NSString *> *)paths to:(NSString *)dir copy:(BOOL)copy { (void)paths; (void)dir; (void)copy; }
- (void)dm_trashItems:(NSArray<NSString *> *)paths { (void)paths; }
- (void)dm_duplicateItems:(NSArray<NSString *> *)paths { (void)paths; }
- (void)dm_putBackItems:(NSArray<NSString *> *)paths { (void)paths; }
- (void)dm_deleteItems:(NSArray<NSString *> *)paths { (void)paths; }
- (void)fail:(NSError *)e what:(NSString *)what { (void)e; (void)what; }
- (void)dm_renameItem:(NSString *)path to:(NSString *)name { (void)path; (void)name; }
- (void)dm_pasteInto:(NSString *)dir { (void)dir; }
- (BOOL)dm_canUndo { return NO; }
- (NSString *)dm_undoTitle { return @"Undo"; }
- (void)dm_undo {}
- (void)dm_drivesChanged {}
- (void)alertTitle:(NSString *)title message:(NSString *)message field:(NSString *)field action:(NSString *)action destructive:(BOOL)destructive then:(void (^)(NSString *text))then {
    (void)title; (void)message; (void)field; (void)action; (void)destructive; (void)then;
}
@end

@implementation DMFinderOpsHost
@end

@implementation DMQuickLookWindow
- (void)dm_show:(NSString *)path { _file = [path copy]; }
- (void)dm_follow:(NSString *)path { (void)path; }
@end

@interface SBFloatingDockWindow : UIWindow
@end
@implementation SBFloatingDockWindow
@end

// ---- MSBDCore* / MSBDCoreDesk* Stubs ----
MSBD_INTERNAL BOOL MSBDIsInCtor(void) { return gMockInCtor; }
MSBD_INTERNAL BOOL MSBDCtorSkip(const char *step) { (void)step; return NO; }
MSBD_INTERNAL id MSBDCall(id obj, NSString *name) {
    if (!obj || !name) return nil;
    SEL s = NSSelectorFromString(name);
    return [obj respondsToSelector:s] ? ((id (*)(id, SEL))objc_msgSend)(obj, s) : nil;
}
MSBD_INTERNAL id MSBDSBManager(const char *cls) { (void)cls; gSBManagerCalls++; return nil; }
MSBD_INTERNAL SBApplication *MSBDFrontApp(void) { return nil; }
MSBD_INTERNAL UIView *MSBDStageForBundle(NSString *bundleID) { (void)bundleID; return nil; }
MSBD_INTERNAL void MSBDOpenApp(NSString *bundleID) { (void)bundleID; }
MSBD_INTERNAL void MSBDOpenStatusBarSettings(uint32_t target) { (void)target; }
MSBD_INTERNAL BOOL MSBDNativeMayOpen(NSString *what) { (void)what; return YES; }
MSBD_INTERNAL CGRect MSBDNativeDesktop(void) { return CGRectMake(0, 24, 1024, 670); }
MSBD_INTERNAL UIWindow *MSBDNativeLayerWindow(void) { return nil; }
MSBD_INTERNAL void MSBDMemorySetUserQuitCallback(MSBDUserQuitCallbackFn fn) { (void)fn; }

MSBD_INTERNAL void MSBDCoreLog(NSString *line) { (void)line; }
MSBD_INTERNAL BOOL MSBDCoreTestFlag(const char *path) { (void)path; return NO; }
MSBD_INTERNAL void MSBDCoreLogWrite(NSString *line) { (void)line; }
MSBD_INTERNAL BOOL MSBDCoreTestFlagNow(const char *path) { (void)path; return NO; }
MSBD_INTERNAL void MSBDCoreSymbolize(unsigned long long a) { (void)a; }
MSBD_INTERNAL BOOL MSBDCoreIsScreenOff(void) { return NO; }
MSBD_INTERNAL void MSBDCoreGateTimer(NSTimer *t) { (void)t; }
MSBD_INTERNAL BOOL MSBDCoreStockBarSwitch(void) { return NO; }
MSBD_INTERNAL BOOL MSBDCoreLockUp(id mgr) { (void)mgr; return NO; }
MSBD_INTERNAL void MSBDCoreLockScreen(void) {}
MSBD_INTERNAL NSArray<UIView *> *MSBDCoreBarCopies(void) { return @[]; }
MSBD_INTERNAL UIColor *MSBDCoreStatusTextColor(void) { return [UIColor labelColor]; }
MSBD_INTERNAL CGFloat MSBDCoreBarCopyHeight(UIView *fg) { (void)fg; return 24.0; }
MSBD_INTERNAL BOOL MSBDCoreBarRTL(UIView *v) { (void)v; return NO; }
MSBD_INTERNAL CGRect MSBDCoreBarRect(UIView *fg, BOOL rtl, CGRect r) { (void)fg; (void)rtl; return r; }
MSBD_INTERNAL BOOL MSBDCoreButtonPointerEffects(void) { return NO; }
MSBD_INTERNAL int MSBDCoreMenuSize(void) { return 0; }
MSBD_INTERNAL CGFloat MSBDCoreMenuTextPt(void) { return 13.0; }
MSBD_INTERNAL BOOL MSBDCoreRowsHostLocked(void) { return NO; }
MSBD_INTERNAL BOOL MSBDCoreTitleTapWithMenuOpen(UIButton *btn) { (void)btn; return NO; }
MSBD_INTERNAL dispatch_block_t MSBDCoreCloseThen(dispatch_block_t action) { return action; }
MSBD_INTERNAL void MSBDCoreCloseOverlay(void) {}
MSBD_INTERNAL UIView *MSBDCoreOverlayView(void) { return nil; }
MSBD_INTERNAL void MSBDCorePresentMenu(UIButton *btn, const void *labelKey, const void *pillKey, NSArray *items) { (void)btn; (void)labelKey; (void)pillKey; (void)items; }
MSBD_INTERNAL UIWindow *MSBDCoreMenuWindow(void) { return nil; }
MSBD_INTERNAL void MSBDCoreCreateMenuWindow(void) {}
MSBD_INTERNAL UIView *MSBDCoreMenuHost(void) { return nil; }
MSBD_INTERNAL void MSBDCoreShowConfirm(UIView *host, NSString *title, NSString *message, NSString *confirmTitle, BOOL destructive, dispatch_block_t confirm) { (void)host; (void)title; (void)message; (void)confirmTitle; (void)destructive; (void)confirm; }
MSBD_INTERNAL void MSBDCoreShowForceQuitList(UIView *host) { (void)host; }
MSBD_INTERNAL NSArray<UIWindow *> *MSBDCoreAllWindows(void) { return gMockWindows ?: @[]; }
MSBD_INTERNAL SBApplication *MSBDCoreActiveApp(void) { return nil; }
MSBD_INTERNAL SBApplication *MSBDCoreForceQuitTargetApp(void) { return nil; }
MSBD_INTERNAL NSArray *MSBDCoreUserRunningApps(void) { return @[]; }
MSBD_INTERNAL NSSet<NSString *> *MSBDCoreLiveRunningBundleIDs(void) { return [NSSet set]; }
MSBD_INTERNAL BOOL MSBDCoreWasAppOpenedByUser(NSString *bundleID) { (void)bundleID; return NO; }
MSBD_INTERNAL int MSBDCoreAppPid(NSString *bundleID) { (void)bundleID; return 0; }
MSBD_INTERNAL int MSBDCorePidForApp(SBApplication *app) { (void)app; return 0; }
MSBD_INTERNAL void MSBDCoreForceQuitBundle(NSString *bundleID) { (void)bundleID; }
MSBD_INTERNAL void MSBDCoreQuitPurgeFromCmdTab(NSString *bundleID) { (void)bundleID; }
MSBD_INTERNAL id MSBDCoreCmdTabSelectedItem(id vc) { (void)vc; return nil; }
MSBD_INTERNAL BOOL MSBDCoreFullScreenAppInFront(void) { return NO; }
MSBD_INTERNAL void MSBDCoreMinimize(void) {}
MSBD_INTERNAL NSUInteger MSBDCoreMinimizeAllWindowsOn(UIScreen *screen) { (void)screen; return 0; }
MSBD_INTERNAL BOOL MSBDCoreSurfaceWindowForApp(NSString *bundleID) { (void)bundleID; return NO; }
MSBD_INTERNAL BOOL MSBDCoreSpotlightShown(void) { return NO; }
MSBD_INTERNAL BOOL MSBDCoreSwitcherVisible(void) { return NO; }
MSBD_INTERNAL CFTimeInterval MSBDCoreSwitcherEventAt(void) { return 0; }
MSBD_INTERNAL BOOL MSBDCoreLibraryVisible(void) { return NO; }
MSBD_INTERNAL NSString *MSBDCoreLibraryShowCall(BOOL up) { (void)up; return nil; }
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
MSBD_INTERNAL NSString *MSBDCoreSMKeyBundle(NSString *key) { (void)key; return nil; }
MSBD_INTERNAL BOOL MSBDCoreSMKeyIsApp(NSString *key) { (void)key; return NO; }
MSBD_INTERNAL BOOL MSBDCoreIsFinderOn(void) { return gMockFinderOn; }
MSBD_INTERNAL NSArray<DMNativeWindow *> *MSBDCoreNativeWindows(void) { return @[]; }
MSBD_INTERNAL DMNativeWindow *MSBDCoreNativeActiveWindow(void) { return nil; }
MSBD_INTERNAL DMNativeWindow *MSBDCoreNativeActiveApp(void) { return nil; }
MSBD_INTERNAL void MSBDCoreNativeStepBack(NSString *why) { (void)why; }
MSBD_INTERNAL BOOL MSBDCoreNativeWindowKeys(DMNativeWindow *w, UIKey *key) { (void)w; (void)key; return NO; }
MSBD_INTERNAL NSSet<NSString *> *MSBDCoreFinderHiddenApps(void) { return [NSSet set]; }
MSBD_INTERNAL NSString *MSBDCoreFinderOnMyIPad(void) { return NSTemporaryDirectory(); }
MSBD_INTERNAL void MSBDCoreFinderOpen(NSString *path, BOOL newWindow) { (void)path; (void)newWindow; }
MSBD_INTERNAL NSString *MSBDCoreFinderNorm(NSString *p) { return p; }
MSBD_INTERNAL NSArray<NSDictionary *> *MSBDCoreFinderAppFoldersScan(void) { return @[]; }
MSBD_INTERNAL NSString *MSBDCoreMSWBareTypes(const char *enc) { (void)enc; return @""; }
MSBD_INTERNAL BOOL MSBDCoreMSWHasMethod(Class c, NSString *sel, NSString *types) { (void)c; (void)sel; (void)types; return NO; }
MSBD_INTERNAL NSString *MSBDCoreMSWAppName(NSString *bundle) { return bundle; }
MSBD_INTERNAL BOOL MSBDCoreMSWForMain(void) { return YES; }
MSBD_INTERNAL BOOL MSBDCoreMSWMulti(void) { return NO; }
MSBD_INTERNAL NSArray<NSNumber *> *MSBDCoreMSWDesks(void) { return @[@1]; }
MSBD_INTERNAL NSUInteger MSBDCoreMSWCur(void) { return 0; }
MSBD_INTERNAL NSInteger MSBDCoreMSWCurId(void) { return 1; }
MSBD_INTERNAL NSString *MSBDCoreMSWDeskName(NSUInteger i) { return [NSString stringWithFormat:@"Desktop %lu", (unsigned long)(i + 1)]; }
MSBD_INTERNAL void MSBDCoreMSWSwitchTo(NSUInteger to, NSString *why, void (^done)(void)) { (void)to; (void)why; if (done) done(); }
MSBD_INTERNAL NSArray<DMNativeWindow *> *MSBDCoreMSWAwayNatives(void) { return @[]; }
MSBD_INTERNAL NSNumber *MSBDCoreMSWNativeDeskOf(DMNativeWindow *w) { (void)w; return nil; }
MSBD_INTERNAL NSDictionary<NSString *, NSNumber *> *MSBDCoreMSWWinDesk(void) { return @{}; }
MSBD_INTERNAL NSUInteger MSBDCoreMSWElsewhereIndex(NSString *b) { (void)b; return NSNotFound; }
MSBD_INTERNAL NSArray<NSArray *> *MSBDCoreMSWSMDeskWindows(NSInteger did) { (void)did; return @[]; }
MSBD_INTERNAL NSNumber *MSBDCoreMSWSMRecordOf(NSString *k) { (void)k; return nil; }

MSBD_INTERNAL NSArray<UIView *> *MSBDCoreDeskAerialStages(void) { return @[]; }
MSBD_INTERNAL UIViewController *MSBDCoreDeskAnyContextMenuVC(UIWindow **inWindow) { if (inWindow) *inWindow = nil; return nil; }
MSBD_INTERNAL UIColor *MSBDCoreDeskBarWindowTextOn(UIScreen *scr, UIView **stripOut) { (void)scr; if (stripOut) *stripOut = nil; return nil; }
MSBD_INTERNAL BOOL MSBDCoreDeskCCPanelLeavesDesktop(void) { return NO; }
MSBD_INTERNAL void MSBDCoreDeskCollectClassNames(UIView *v, int depth, NSMutableArray *out) { (void)v; (void)depth; (void)out; }
MSBD_INTERNAL BOOL MSBDCoreDeskControlCenterActive(void) { return NO; }
MSBD_INTERNAL BOOL MSBDCoreDeskCoverSheetShown(void) { return NO; }
MSBD_INTERNAL int MSBDCoreDeskDockSideNow(CGSize screen) { (void)screen; return 0; }
MSBD_INTERNAL UIScreen *MSBDCoreDeskExternalScreenOf(UIView *v) { (void)v; return nil; }
MSBD_INTERNAL BOOL MSBDCoreDeskFocusLock18OK(void) { return YES; }
MSBD_INTERNAL BOOL MSBDCoreDeskFrontWindowTakesKeys(NSString *why) { (void)why; return NO; }
MSBD_INTERNAL BOOL MSBDKeysLocked(void) { return NO; }
MSBD_INTERNAL BOOL MSBDCoreDeskHardwareKeyboardAttached(void) { return NO; }
MSBD_INTERNAL BOOL MSBDCoreDeskIsZetsuWindow(id v) { (void)v; return NO; }
MSBD_INTERNAL id MSBDCoreDeskKeyboardFocusController(void) { return nil; }
MSBD_INTERNAL BOOL MSBDCoreDeskKeyboardHostIsContainer(UIView *v) { (void)v; return NO; }
MSBD_INTERNAL UIView *MSBDCoreDeskMakeResizeGrip(void) { return [UIView new]; }
MSBD_INTERNAL UIColor *MSBDCoreDeskResizeGripColor(BOOL dark) { return dark ? [UIColor whiteColor] : [UIColor blackColor]; }
MSBD_INTERNAL BOOL MSBDCoreDeskNewOS(void) { return NO; }
MSBD_INTERNAL id MSBDCoreDeskProxyForBundle(NSString *bundleID) { (void)bundleID; return nil; }
MSBD_INTERNAL BOOL MSBDCoreDeskSBTextInputTypingBut(UIWindow *skip, UIResponder *except) { (void)skip; (void)except; return NO; }
MSBD_INTERNAL BOOL MSBDCoreDeskSMAttrsFullScreen(id attrs) { (void)attrs; return NO; }
MSBD_INTERNAL BOOL MSBDCoreDeskSMFrontIsFullScreen(void) { return NO; }
MSBD_INTERNAL id MSBDCoreDeskSMIdentityOfScreen(UIScreen *sc) { (void)sc; return nil; }
MSBD_INTERNAL NSDictionary<NSString *, NSValue *> *MSBDCoreDeskSMOpenWindowFrames(void) { return @{}; }
MSBD_INTERNAL NSString *MSBDCoreDeskSMSigOfMethod(Method m) { return m ? @(method_getTypeEncoding(m) ?: "") : nil; }
MSBD_INTERNAL NSString *MSBDCoreDeskSMExpect(const char *ret, ...) {
    NSMutableString *s = [NSMutableString stringWithUTF8String:ret ?: "v"];
    [s appendString:@"@:"];
    va_list ap; va_start(ap, ret);
    for (const char *a = va_arg(ap, const char *); a; a = va_arg(ap, const char *)) [s appendFormat:@"%s", a];
    va_end(ap);
    return s;
}
MSBD_INTERNAL NSString *MSBDCoreDeskSMSigObj(void) { return @"@@:"; }
MSBD_INTERNAL NSString *MSBDCoreDeskSMSigTime(void) { return @"q@:"; }
MSBD_INTERNAL NSDictionary *MSBDCoreDeskSMStageItemsMap(id stage) { (void)stage; return @{}; }
MSBD_INTERNAL void MSBDCoreDeskSnapInvalidate(void) {}
MSBD_INTERNAL void MSBDCoreDeskSyncWindowFade(void) {}
MSBD_INTERNAL CGFloat MSBDCoreDeskTopLimit(void) { return 24.0; }
MSBD_INTERNAL BOOL MSBDCoreDeskWaitForOwnMenus(NSString *key, dispatch_block_t again) { (void)key; (void)again; return NO; }
MSBD_INTERNAL NSHashTable *MSBDCoreDeskBarCopiesTable(void) { return nil; }
MSBD_INTERNAL NSHashTable *MSBDCoreDeskAllBarCopiesTable(void) { return nil; }
MSBD_INTERNAL BOOL MSBDCoreDeskWatcherStarted(void) { return YES; }
MSBD_INTERNAL BOOL *MSBDCoreDeskHomeMenuOpenPtr(void) { return &gMockHomeMenuOpen; }
MSBD_INTERNAL UIView *MSBDCoreDeskMenuRotator(void) { return nil; }
MSBD_INTERNAL long long MSBDCoreDeskEnvMode(void) { return 0; }
static const void *kMockBtn = &kMockBtn, *kMockLbl = &kMockLbl, *kMockPill = &kMockPill;
MSBD_INTERNAL const void *MSBDCoreDeskViewButtonKey(void) { return kMockBtn; }
MSBD_INTERNAL const void *MSBDCoreDeskViewLabelKey(void) { return kMockLbl; }
MSBD_INTERNAL const void *MSBDCoreDeskViewPillKey(void) { return kMockPill; }
MSBD_INTERNAL CGFloat MSBDCoreDeskMenuWindowLevel(void) { return 1040.0; }
MSBD_INTERNAL BOOL MSBDCoreDeskMSWIsOpen(void) { return NO; }
MSBD_INTERNAL BOOL MSBDCoreDeskMSWOn(void) { return NO; }
MSBD_INTERNAL BOOL MSBDCoreDeskMSWStockOnce(void) { return NO; }
MSBD_INTERNAL void MSBDCoreDeskMSWOurWallChanged(void) {}
MSBD_INTERNAL CGRect MSBDCoreDeskRStripHomeAreaBeside(CGRect area) { return area; }
MSBD_INTERNAL BOOL MSBDCoreDeskRStripHomeBandOn(void) { return NO; }
MSBD_INTERNAL CGRect MSBDCoreDeskNativeResized(CGRect start, CGPoint d, int tag, CGSize minSize, CGRect desk, BOOL inside) {
    (void)d; (void)tag; (void)minSize; (void)desk; (void)inside; return start;
}
MSBD_INTERNAL BOOL MSBDCoreDeskPointOnOwnKeyboard(CGPoint p) { (void)p; return NO; }
MSBD_INTERNAL BOOL MSBDCoreDeskViewNearlyScreen(UIView *v) { (void)v; return NO; }
MSBD_INTERNAL BOOL MSBDCoreDeskTextViewEditKey(UITextView *text, UIKey *key, BOOL editable) { (void)text; (void)key; (void)editable; return NO; }
MSBD_INTERNAL void MSBDCoreDeskDrawFolder(CGContextRef c, CGFloat s) { (void)c; (void)s; }
MSBD_INTERNAL id MSBDCoreDeskNativeFocusLock(void) { return nil; }
MSBD_INTERNAL CGRect *MSBDCoreDeskOwnKeyboardFramePtr(void) { return &gMockOwnKBFrame; }
MSBD_INTERNAL BOOL MSBDCoreDeskDriveCanEject(void) { return YES; }
MSBD_INTERNAL void MSBDCoreDeskDriveEject(NSString *root, NSString *name) { (void)root; (void)name; }
MSBD_INTERNAL BOOL MSBDCoreDeskDriveEjecting(NSString *root) { (void)root; return NO; }
MSBD_INTERNAL int MSBDCoreDeskDriveIconStyleStored(void) { return gMockDriveStyle; }
MSBD_INTERNAL int MSBDCoreDeskDriveIconStyleGet(void) { return gMockDriveStyle; }
MSBD_INTERNAL void MSBDCoreDeskDriveIconStyleSet(int style) { gMockDriveStyle = style; }
MSBD_INTERNAL void MSBDCoreDeskDrivePicturesForget(void) {}
MSBD_INTERNAL UIImage *MSBDCoreDeskDrivePicture(int kind, CGFloat side) { (void)kind; (void)side; return nil; }
MSBD_INTERNAL BOOL MSBDCoreDeskFDCopies(DMFDrag *d, NSString *dest) { (void)d; (void)dest; return NO; }
MSBD_INTERNAL void MSBDCoreDeskFDDropInto(DMFDrag *d, NSString *dest, DMFinderWindow *host, NSString *where) { (void)d; (void)dest; (void)host; (void)where; }
MSBD_INTERNAL void MSBDCoreDeskFDFinish(DMFDrag *d, BOOL ok) { (void)d; (void)ok; }
MSBD_INTERNAL BOOL MSBDCoreDeskFDFromFinderWindow(DMFDrag *d) { (void)d; return NO; }
MSBD_INTERNAL void MSBDCoreDeskFDPlaceTile(DMFDrag *d, CGPoint sp) { (void)d; (void)sp; }
MSBD_INTERNAL void MSBDCoreDeskFDRecMove(CFTimeInterval took) { (void)took; }
MSBD_INTERNAL DMFDrag *MSBDCoreDeskFDCurrent(void) { return nil; }
MSBD_INTERNAL void MSBDCoreDeskFDSetCustomTile(UIView *pic, CGPoint grab) { (void)pic; (void)grab; }
MSBD_INTERNAL UIImage *MSBDCoreDeskFinderAliasArrow(UIImage *base) { return base; }
MSBD_INTERNAL BOOL MSBDCoreDeskFinderCanChange(NSString *path) { (void)path; return YES; }
MSBD_INTERNAL BOOL MSBDCoreDeskFinderCanWriteInto(NSString *dir) { (void)dir; return YES; }
MSBD_INTERNAL NSString *MSBDCoreDeskFinderDesktopFolder(BOOL make) {
    NSString *p = [NSTemporaryDirectory() stringByAppendingPathComponent:@"msbd-m12-unit-desk"];
    if (make) [[NSFileManager defaultManager] createDirectoryAtPath:p withIntermediateDirectories:YES attributes:nil error:nil];
    return p;
}
MSBD_INTERNAL void MSBDCoreDeskFinderDragBegin(DMFinderWindow *from, NSArray<DMFinderItem *> *items, CGPoint sp) { (void)from; (void)items; (void)sp; }
MSBD_INTERNAL void MSBDCoreDeskFinderDragMove(CGPoint sp, BOOL option) { (void)sp; (void)option; }
MSBD_INTERNAL void MSBDCoreDeskFinderDragEnd(CGPoint sp, BOOL drop, BOOL option) { (void)sp; (void)drop; (void)option; }
MSBD_INTERNAL NSDictionary *MSBDCoreDeskFinderDriveInfo(NSString *root) { (void)root; return nil; }
MSBD_INTERNAL int MSBDCoreDeskFinderDriveKind(NSString *mountPoint) { (void)mountPoint; return MSBD_DRIVE_KIND_EXTERNAL; }
MSBD_INTERNAL NSArray<NSDictionary *> *MSBDCoreDeskFinderDrives(void) { return @[]; }
MSBD_INTERNAL NSError *MSBDCoreDeskFinderError(NSString *text) { return [NSError errorWithDomain:@"Finder" code:1 userInfo:@{NSLocalizedDescriptionKey: text ?: @""}]; }
MSBD_INTERNAL dispatch_queue_t MSBDCoreDeskFinderFileQueue(void) { return dispatch_get_global_queue(QOS_CLASS_DEFAULT, 0); }
MSBD_INTERNAL NSString *MSBDCoreDeskFinderFreeName(NSString *dir, NSString *name, NSString *suffix) { (void)suffix; return [dir stringByAppendingPathComponent:name]; }
MSBD_INTERNAL UIImage *MSBDCoreDeskFinderIcon(DMFinderItem *it, CGFloat side) { (void)it; (void)side; return nil; }
MSBD_INTERNAL UIImage *MSBDCoreDeskFinderIconWithAlias(DMFinderItem *it, CGFloat side) { (void)it; (void)side; return nil; }
MSBD_INTERNAL NSArray<DMFinderItem *> *MSBDCoreDeskFinderList(NSString *path, BOOL hidden, NSError **err) { (void)path; (void)hidden; if (err) *err = nil; return @[]; }
MSBD_INTERNAL void MSBDCoreDeskFinderLooseSheet(NSString *title, NSString *message, NSString *action, BOOL destructive, void (^then)(NSString *text), void (^cancel)(void)) { (void)title; (void)message; (void)action; (void)destructive; (void)then; (void)cancel; }
MSBD_INTERNAL void MSBDCoreDeskFinderMenuPanel(UIControl *o, NSArray *rows, CGRect anchor, BOOL beside, NSInteger tag) { (void)o; (void)rows; (void)anchor; (void)beside; (void)tag; }
MSBD_INTERNAL UIAction *MSBDCoreDeskFinderInstallAction(DMFinderItem *it, DMFinderWindow *w, dispatch_block_t before) { (void)it; (void)w; (void)before; return nil; }
MSBD_INTERNAL UIMenu *MSBDCoreDeskFinderOpenWithMenu(DMFinderItem *it, DMFinderWindow *w, dispatch_block_t before) { (void)it; (void)w; (void)before; return nil; }
MSBD_INTERNAL DMFinderWindow *MSBDCoreDeskFinderOps(void) { static DMFinderWindow *w; if (!w) w = [[DMFinderWindow alloc] initWithTitle:@"Finder" frame:CGRectZero]; return w; }
MSBD_INTERNAL NSString *MSBDCoreDeskFinderOrigin(NSString *p) { (void)p; return nil; }
MSBD_INTERNAL NSError *MSBDCoreDeskFinderPrepareTrash(NSString *t) { (void)t; return nil; }
MSBD_INTERNAL void MSBDCoreDeskFinderPushUndo(NSString *kind, NSString *what, NSArray<NSArray<NSString *> *> *pairs) { (void)kind; (void)what; (void)pairs; }
MSBD_INTERNAL NSString *MSBDCoreDeskFinderReal(NSString *p) { return p; }
MSBD_INTERNAL void MSBDCoreDeskFinderRefreshFolders(NSSet<NSString *> *dirs) { (void)dirs; }
MSBD_INTERNAL NSError *MSBDCoreDeskFinderRemove(NSString *p) { (void)p; return nil; }
MSBD_INTERNAL void MSBDCoreDeskFinderSetDesktopPlace(NSString *p, NSString *place) { (void)p; (void)place; }
MSBD_INTERNAL void MSBDCoreDeskFinderSetOrigin(NSString *p, NSString *origin) { (void)p; (void)origin; }
MSBD_INTERNAL NSArray<NSString *> *MSBDCoreDeskFinderShareApps(void) { return @[]; }
MSBD_INTERNAL NSArray<UIMenuElement *> *MSBDCoreDeskFinderCompressRows(NSArray<DMFinderItem *> *items, DMFinderWindow *w) { (void)items; (void)w; return @[]; }
MSBD_INTERNAL BOOL MSBDCC_DMBannerTyping(void); MSBD_INTERNAL BOOL MSBDCC_DMBannerTyping(void) { return NO; }
MSBD_INTERNAL void MSBDCoreDeskFinderShareTo(NSArray<DMFinderItem *> *items, NSString *bundle, DMFinderWindow *from) { (void)items; (void)bundle; (void)from; }
MSBD_INTERNAL void MSBDCoreDeskFinderShowMenuIn(UIView *host, UIMenu *menu, CGPoint screenPoint) { (void)host; (void)menu; (void)screenPoint; }
MSBD_INTERNAL BOOL MSBDCoreDeskFinderTaken(NSString *p) { (void)p; return NO; }
MSBD_INTERNAL const char *MSBDCoreDeskFinderDesktopPlaceAttr(void) { return "com.besiktasliseba.desktop.place"; }
MSBD_INTERNAL UIImage *MSBDCoreDeskFinderThumb(DMFinderItem *it, CGFloat side, void (^done)(void)) { (void)it; (void)side; (void)done; return nil; }
MSBD_INTERNAL void MSBDCoreDeskQuickLookOpen(NSString *path) { (void)path; }
MSBD_INTERNAL void MSBDCoreDeskQuickLookOpenFrom(NSString *path, id<DMQuickLookBrowser> browser) { (void)path; (void)browser; }
static MSBDFinderPlaceForFn gMockPlaceFor;
static MSBDFinderFoldersChangedFn gMockFoldersChanged;
MSBD_INTERNAL NSUInteger *MSBDCoreDeskFinderAppIconGenPtr(void) { return &gMockAppIconGen; }
MSBD_INTERNAL void MSBDCoreDeskSetFinderClipboard(NSMutableArray<NSString *> *paths) { (void)paths; }
MSBD_INTERNAL int MSBDCoreDeskCrashSkipped(const char *name) { (void)name; return 0; }
MSBD_INTERNAL BOOL MSBDCoreDeskDiagEnabled(void) { return NO; }
MSBD_INTERNAL void MSBDCoreDeskDiagWrite(NSString *name, NSString *text) { (void)name; (void)text; }
MSBD_INTERNAL MSBDFinderPlaceForFn *MSBDCoreDeskFinderPlaceForPtr(void) { return &gMockPlaceFor; }
MSBD_INTERNAL MSBDFinderFoldersChangedFn *MSBDCoreDeskFinderFoldersChangedPtr(void) { return &gMockFoldersChanged; }

int main(void) {
    @autoreleasepool {
        gMockWindows = [NSMutableArray array];

        // 1. %ctor safety: while MSBDIsInCtor() == YES, init/pref/drive-scan paths make 0 MSBDSBManager calls
        gMockInCtor = YES;
        gSBManagerCalls = 0;
        MSBDDesktopApplyPref();
        MSBDLockFirstPageApplyPref();
        MSBDDeskVolDrivesChanged(@[@{@"p": @"/var/mobile/Library/LiveFiles/test/USB", @"from": @"fat://disk4s1/USB", @"t": @"USB", @"total": @(1000000ULL)}], NO);
        BOOL multiInCtor = MSBDDeskVolConfirmMultiPartitionEject(@"/var/mobile/Library/LiveFiles/test/USB", @"USB", ^{});
        check(gSBManagerCalls == 0 && !multiInCtor, "%ctor safety: MSBDDesktopApplyPref / MSBDLockFirstPageApplyPref / MSBDDeskVol* make 0 MSBDSBManager calls when MSBDIsInCtor() == YES");
        gMockInCtor = NO;

        // 2. Per-display Desktop registry seam (MSBDDesktopForDisplay / MSBDDesktopSetForDisplay / MSBDDesktopAreaChanged)
        NSString *tmpDesk = MSBDCoreDeskFinderDesktopFolder(YES);
        DMDesktop *mainDesk = [[DMDesktop alloc] initWithFolder:tmpDesk];
        DMDesktop *tvDesk = [[DMDesktop alloc] initWithFolder:tmpDesk];
        MSBDDesktopSetForDisplay(nil, mainDesk);
        MSBDDesktopSetForDisplay(@"ext-tv-1", tvDesk);
        check(MSBDDesktopForDisplay(nil) == mainDesk && MSBDDesktopForDisplay(@"builtin") == mainDesk,
              "MSBDDesktopForDisplay(nil | 'builtin') resolves primary iPad DMDesktop");
        check(MSBDDesktopForDisplay(@"ext-tv-1") == tvDesk && MSBDDesktopForDisplay(@"unknown") == nil,
              "MSBDDesktopForDisplay(displayKey) isolates per-display DMDesktop instances");
        MSBDDesktopAreaChanged(@"ext-tv-1");
        MSBDDesktopAreaChanged(nil);

        // 3. DockLevelStack token API + cross-part MSBDDockLevelAfterKeyboard handover
        SBFloatingDockWindow *dockWin = [[SBFloatingDockWindow alloc] initWithFrame:CGRectMake(0, 700, 1024, 68)];
        dockWin.hidden = NO;
        dockWin.windowLevel = 25.0;
        [gMockWindows addObject:dockWin];
        check(!MSBDDockLevelIsActive() && !MSBDDockLevelHasReason(@"smKeyboard"), "DockLevelStack starts inactive");
        MSBDDockLevelSetReason(@"smKeyboard", YES, 5.5);
        check(MSBDDockLevelIsActive() && MSBDDockLevelHasReason(@"smKeyboard") && fabs(dockWin.windowLevel - 5.5) < 0.01,
              "MSBDDockLevelSetReason lowers SBFloatingDockWindow to 5.5 and tracks token");
        MSBDDockLevelSetReason(@"keyboard", YES, -3.0);
        check(fabs(dockWin.windowLevel - (-3.0)) < 0.01, "DockLevelStack takes lowest active reason level (-3.0)");
        BOOL handed = MSBDDockLevelAfterKeyboard(dockWin, 24.0);
        check(handed && fabs(dockWin.windowLevel - (-3.0)) < 0.01,
              "MSBDDockLevelAfterKeyboard keeps Dock lowered while tokens remain active and updates saved restore level");
        MSBDDockLevelSetReason(@"keyboard", NO, -3.0);
        check(MSBDDockLevelIsActive() && fabs(dockWin.windowLevel - 5.5) < 0.01,
              "Removing -3.0 token steps SBFloatingDockWindow up to remaining 5.5 token");
        MSBDDockLevelSetReason(@"smKeyboard", NO, 5.5);
        check(!MSBDDockLevelIsActive() && fabs(dockWin.windowLevel - 24.0) < 0.01,
              "Removing last DockLevelStack token restores SBFloatingDockWindow to handed-over level 24.0");

        // 4. Typing / Sticky flush / Cross-part touch exports / Wallpaper & LockFirstPage entry points
        check(!MSBDDesktopIsTyping(), "MSBDDesktopIsTyping() is NO at rest");
        MSBDDesktopEndTyping(@"unit-test");
        MSBDStickyFlush();
        MSBDWallpaperApplyPref();
        (void)MSBDWallpaperIsDarkOn(nil);
        check(!MSBDDesktopTouchIsOurs(nil), "MSBDDesktopTouchIsOurs(nil) safely returns NO");
        MSBDDesktopTouchGivenAway(nil);
        MSBDDesktopFollowPage();

        NSMutableArray *menuRows = [NSMutableArray array];
        UIButton *menuBtn = [UIButton buttonWithType:UIButtonTypeSystem];
        MSBD_LOCK_FIRST_PAGE_MENU_ROW(menuRows, menuBtn);
        check(menuRows.count == 2 && [menuRows[0] isKindOfClass:[DMRow class]],
              "MSBD_LOCK_FIRST_PAGE_MENU_ROW prepends Fix View to First Page row + divider");

        MSBDDesktopSetForDisplay(@"ext-tv-1", nil);
        [mainDesk dm_teardown];
        MSBDDesktopSetForDisplay(nil, nil);
        [[NSFileManager defaultManager] removeItemAtPath:tmpDesk error:nil];

        return gFails ? 1 : 0;
    }
}
