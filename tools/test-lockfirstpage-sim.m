// test-lockfirstpage-sim.m -- Mac Catalyst UIKit simulation for statusbar/LockFirstPage.h, DMLayoutTitle, DMOpenFinderViewMenu, Desktop.plist & OwnPageRows.h (1.8.9.4).
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <notify.h>

static int gPass = 0, gFail = 0;
static void TCheck(BOOL ok, NSString *what, ...) NS_FORMAT_FUNCTION(2, 3);
static void TCheck(BOOL ok, NSString *what, ...) {
    if (ok) { gPass++; return; }
    gFail++;
    va_list ap;
    va_start(ap, what);
    NSString *s = [[NSString alloc] initWithFormat:what arguments:ap];
    va_end(ap);
    fprintf(stderr, "FAIL: %s\n", s.UTF8String);
}

// Isolated test CFPreferences domain & recent file so nothing on the host Mac is touched.
static CFStringRef gTestDomain = NULL;
static char gRecentPath[512];
#define MSB_DOMAIN gTestDomain
#ifndef MSBD_CHECK_DEFAULT_RECENT_PATH
#define MSBD_RECENT_SWITCH_PATH gRecentPath
#endif
#define MSBD_LOCK_FIRST_PAGE_SIM 1

static const char *TLFPClassImageOverride(Class cls) {
    const char *name = cls ? class_getName(cls) : "";
    if (!strcmp(name, "CCIconListRootFolderView")) return "/System/Library/PrivateFrameworks/ControlCenterUI.framework/ControlCenterUI";
    if (!strcmp(name, "SBRootFolderView")) return "/System/Library/PrivateFrameworks/SpringBoardHome.framework/SpringBoardHome";
    return "/System/Library/PrivateFrameworks/SpringBoardHome.framework/SpringBoardHome";
}
#define MSBD_LFP_CLASS_IMAGE_OVERRIDE TLFPClassImageOverride

// Standard MSHookMessageEx implementation for Mac Catalyst ObjC runtime (handles inherited methods cleanly).
static void MSHookMessageEx(Class cls, SEL sel, IMP repl, IMP *origOut) {
    Method m = class_getInstanceMethod(cls, sel);
    if (!m) return;
    const char *types = method_getTypeEncoding(m);
    IMP prev = class_replaceMethod(cls, sel, repl, types);
    if (!prev) prev = method_getImplementation(m);
    if (origOut) *origOut = prev;
}

// Normalized method signature helper matching statusbar/SMEngineAPI.h DMSMSigOfMethod.
static NSString *DMSMNormEncoding(const char *e) {
    if (!e) return nil;
    NSMutableString *o = [NSMutableString string];
    for (const char *p = e; *p; p++) {
        char ch = *p;
        if (ch >= '0' && ch <= '9') continue;
        if (ch == 'r' || ch == 'n' || ch == 'N' || ch == 'o' || ch == 'O' || ch == 'R' || ch == 'V') continue;
        if (ch == '"') { p++; while (*p && *p != '"') p++; if (!*p) break; continue; }
        if (ch == '{' || ch == '(') {
            [o appendFormat:@"%c", ch];
            const char *q = p + 1;
            while (*q && *q != '=' && *q != '}' && *q != ')' && *q != '{') q++;
            if (*q == '=') p = q;
            continue;
        }
        if (ch == '?' && o.length && [o characterAtIndex:o.length - 1] == '@') continue;
        [o appendFormat:@"%c", ch];
    }
    return o;
}
static NSString *DMSMSigOfMethod(Method m) { return m ? DMSMNormEncoding(method_getTypeEncoding(m)) : nil; }
static NSString *DMSMExpect(const char *ret, ...) {
    NSMutableString *s = [NSMutableString stringWithString:DMSMNormEncoding(ret) ?: @""];
    [s appendString:@"@:"];
    va_list ap;
    va_start(ap, ret);
    for (const char *a = va_arg(ap, const char *); a; a = va_arg(ap, const char *)) [s appendString:DMSMNormEncoding(a) ?: @""];
    va_end(ap);
    return s;
}

static id DMCall(id obj, NSString *selName) {
    if (!obj || !selName) return nil;
    SEL s = NSSelectorFromString(selName);
    if (![obj respondsToSelector:s]) return nil;
    return ((id (*)(id, SEL))objc_msgSend)(obj, s);
}

static NSMutableSet<NSString *> *gMarks;
#define DM_FEATURE_MARK(name) do { if (!gMarks) gMarks = [NSMutableSet set]; [gMarks addObject:@(name)]; } while (0)
static void DMLog(NSString *s) { (void)s; }
static BOOL gDMInCtor = NO;
static BOOL DMCtorSkip(const char *s) { (void)s; return NO; }

// Stand-ins for Desktop, Menus & Finder window menu
static UIScreen *gMockExternalScreen = nil;
static const void *kExtKey = &kExtKey;
static UIScreen *DMExternalScreenOf(UIView *v) {
    for (UIView *p = v; p; p = p.superview) {
        if ([objc_getAssociatedObject(p, kExtKey) boolValue]) return gMockExternalScreen ?: [UIScreen mainScreen];
    }
    return nil;
}

@interface DMDesktopItemView : UIView
@end
@implementation DMDesktopItemView
@end

@interface DMDesktop : UIView
@property (nonatomic, assign) int cleanUpCalls;
- (void)dm_cleanUp;
@end
@implementation DMDesktop
- (void)dm_cleanUp { self.cleanUpCalls++; }
@end

static DMDesktop *gDesktop = nil;
static BOOL gDesktopReady = YES, gDesktopOn = YES, gDesktopHideNames = NO, gDesktopNotesOn = YES;
static double gDesktopIconSize = -1.0;
static BOOL DMNewOS(void) { return YES; }
static BOOL DMDesktopNewOSReady(void) { return gDesktopReady; }
static void DMDesktopApplyPref(void) {
    CFPropertyListRef v;
    v = CFPreferencesCopyValue(CFSTR("desktopIcons"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    gDesktopOn = v ? (CFGetTypeID(v) == CFBooleanGetTypeID() ? CFBooleanGetValue(v) : YES) : YES;
    if (v) CFRelease(v);
    v = CFPreferencesCopyValue(CFSTR("desktopHideNames"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    gDesktopHideNames = v ? (CFGetTypeID(v) == CFBooleanGetTypeID() ? CFBooleanGetValue(v) : NO) : NO;
    if (v) CFRelease(v);
    v = CFPreferencesCopyValue(CFSTR("stickyNotes"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    gDesktopNotesOn = v ? (CFGetTypeID(v) == CFBooleanGetTypeID() ? CFBooleanGetValue(v) : YES) : YES;
    if (v) CFRelease(v);
    v = CFPreferencesCopyValue(CFSTR("desktopIconSize"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    double sz = -1.0;
    if (v && CFGetTypeID(v) == CFNumberGetTypeID()) CFNumberGetValue((CFNumberRef)v, kCFNumberDoubleType, &sz);
    if (v) CFRelease(v);
    gDesktopIconSize = sz;
}

@interface DMRow : UIView
@property (nonatomic, copy) NSString *title, *hint;
@property (nonatomic, assign) BOOL rowEnabled, checked;
@property (nonatomic, copy) dispatch_block_t handler;
- (instancetype)initWithTitle:(NSString *)t enabled:(BOOL)en handler:(dispatch_block_t)h;
@end
@implementation DMRow
- (instancetype)initWithTitle:(NSString *)t enabled:(BOOL)en handler:(dispatch_block_t)h {
    if ((self = [super initWithFrame:CGRectMake(0, 0, 200, 30)])) { _title = [t copy]; _rowEnabled = en; _handler = [h copy]; }
    return self;
}
@end

static UIControl *gOverlay = nil;
static NSArray *gLastMenuItems = nil;
static NSArray *gLastSubmenuItems = nil;
static const void *kViewLabelKey = &kViewLabelKey, *kViewButtonKey = &kViewButtonKey, *kViewPillKey = &kViewPillKey;
static const void *kAMTitleButtonsKey = &kAMTitleButtonsKey;
static const CGFloat kTitleDrop = 0.0, kTitleGap = 14.0;
@interface DMAXButton : UIButton
@end
@implementation DMAXButton
@end
static BOOL DMButtonPointerEffects(void) { return NO; }
static void DMAMTitleTouchEnded(void) {}
static CGFloat DMBarItemScale(UIView *fg) { (void)fg; return 1.0; }
static CGRect DMBarSnapRect(UIView *fg, BOOL rtl, CGRect r) { (void)fg; (void)rtl; return r; }
static CGRect DMBarRect(UIView *fg, BOOL rtl, CGRect r) { (void)fg; (void)rtl; return r; }
static CGFloat DMBarCopyHeight(UIView *fg) { return fg.bounds.size.height > 0 ? fg.bounds.size.height : 24.0; }
static CGFloat MSBDScreenScaleForView(UIView *fg) { (void)fg; return 2.0; }
static CGRect MSBDPixelSnapRect(CGRect r, CGFloat scale) { (void)scale; return r; }
static BOOL gMockFinderNamedInBar = NO;
static BOOL DMFinderNamedInBar(void) { return gMockFinderNamedInBar; }

static dispatch_block_t DMCloseThen(dispatch_block_t b) {
    return [^{
        gOverlay = nil;
        if (b) b();
    } copy];
}
static BOOL DMTitleTapWithMenuOpen(UIButton *b) { (void)b; return NO; }
static void DMPresentMenu(UIButton *btn, const void *lk, const void *pk, NSArray *items) {
    (void)btn; (void)lk; (void)pk;
    gOverlay = [[UIControl alloc] initWithFrame:CGRectMake(0, 0, 1024, 768)];
    gLastMenuItems = [items copy];
    for (id it in items) if ([it isKindOfClass:[UIView class]]) [gOverlay addSubview:(UIView *)it];
}
static void DMFinderMenuPanel(UIControl *o, NSArray *rows, CGRect anchor, BOOL beside, NSInteger tag) {
    (void)anchor; (void)beside;
    for (UIView *v in [o.subviews copy]) if (v.tag >= tag) [v removeFromSuperview];
    UIView *p = [[UIView alloc] initWithFrame:CGRectMake(210, 30, 180, 160)];
    p.tag = tag;
    [o addSubview:p];
    gLastSubmenuItems = [rows copy];
}

// Mock SpringBoard Home Screen classes matching iPadOS 15-18 method encodings
@interface TPanGesture : UIPanGestureRecognizer
@property (nonatomic, assign) CGPoint mockTranslation, mockVelocity;
@property (nonatomic, assign) BOOL mockScrollEvent;   // (a pointer's scroll drives it: UIKit's scroll event, UIEventTypeScroll 10)
@end
@implementation TPanGesture
- (CGPoint)translationInView:(UIView *)v { (void)v; return self.mockTranslation; }
- (CGPoint)velocityInView:(UIView *)v { (void)v; return self.mockVelocity; }
- (id)_activeEventOfType:(long long)type { return (self.mockScrollEvent && type == 10) ? [NSObject new] : nil; }
@end

@interface SBIconScrollView : UIScrollView
@property (nonatomic, strong) TPanGesture *mockPan;
@property (nonatomic, assign) BOOL mockTracking;
@property (nonatomic, assign) long long lastAXDir;
@end
@implementation SBIconScrollView
- (UIPanGestureRecognizer *)panGestureRecognizer { return self.mockPan ?: [super panGestureRecognizer]; }
- (BOOL)isTracking { return self.mockTracking || [super isTracking]; }
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)gr { (void)gr; return YES; }
- (BOOL)accessibilityScroll:(UIAccessibilityScrollDirection)direction { self.lastAXDir = (long long)direction; return YES; }
@end

@interface SBIconListPageControl : UIPageControl
@property (nonatomic, weak) id delegate;
@end
@implementation SBIconListPageControl
- (BOOL)beginTrackingWithTouch:(UITouch *)touch withEvent:(UIEvent *)event { (void)touch; (void)event; return YES; }
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)gr { (void)gr; return YES; }
@end

@interface SBRootFolderView : UIView <UIScrollViewDelegate>
@property (nonatomic, strong) SBIconScrollView *scrollView;
@property (nonatomic, strong) UIPageControl *pageControl;
@property (nonatomic, assign) long long firstIconPageIndex;
@property (nonatomic, assign) long long currentPageIndex;
@property (nonatomic, assign) BOOL editing;
@property (nonatomic, assign) BOOL displayingPageManagementUI;
@property (nonatomic, assign) BOOL rtl;
@property (nonatomic, strong) UIView *leadingCustomView;   // (iPadOS 15 "Keep on Home Screen": the Today View as a page)
- (CGPoint)contentOffsetForPageAtIndex:(long long)idx;
- (BOOL)setCurrentPageIndex:(long long)idx animated:(BOOL)anim;
- (BOOL)setCurrentPageIndex:(long long)idx animated:(BOOL)anim completion:(id)comp;
- (CGPoint)_scrollView:(UIScrollView *)sv adjustedOffsetForOffset:(CGPoint)off translation:(CGPoint)tr startPoint:(CGPoint)sp locationInView:(CGPoint)loc horizontalVelocity:(double *)hv verticalVelocity:(double *)vv;
- (void)scrollViewWillEndDragging:(UIScrollView *)sv withVelocity:(CGPoint)vel targetContentOffset:(inout CGPoint *)target;
- (void)scrollViewDidScroll:(UIScrollView *)sv;
- (void)pageControl:(UIPageControl *)pc didMoveCurrentPageToPage:(long long)page;
@end
static const void *kTWindowKey = &kTWindowKey;   // (the window a view says it is in; a real UIWindow cannot take subviews in this process)
@implementation SBRootFolderView
- (UIWindow *)window { return objc_getAssociatedObject(self, kTWindowKey) ?: [super window]; }
- (BOOL)isEditing { return self.editing; }
- (BOOL)isDisplayingPageManagementUI { return self.displayingPageManagementUI; }
- (CGPoint)contentOffsetForPageAtIndex:(long long)idx {
    double w = self.scrollView.bounds.size.width > 0 ? self.scrollView.bounds.size.width : 1024.0;
    if (self.rtl) {
        // RTL 3-slot layout: index 0 (Today) at 3072, index 100 (Page 1) at 2048, index 101 (Page 2) at 1024, index 102 (Page 3) at 0
        if (idx < self.firstIconPageIndex) return CGPointMake(3.0 * w, 0);
        return CGPointMake(MAX(0.0, (2.0 - (double)(idx - self.firstIconPageIndex)) * w), 0);
    }
    if (idx < self.firstIconPageIndex) return CGPointMake(0.0, 0);
    return CGPointMake((double)(1 + (idx - self.firstIconPageIndex)) * w, 0);
}
- (BOOL)setCurrentPageIndex:(long long)idx animated:(BOOL)anim {
    self.currentPageIndex = idx;
    [self.scrollView setContentOffset:[self contentOffsetForPageAtIndex:idx] animated:anim];
    return YES;
}
- (BOOL)setCurrentPageIndex:(long long)idx animated:(BOOL)anim completion:(id)comp {
    BOOL ok = [self setCurrentPageIndex:idx animated:anim];
    if (comp) ((void (^)(void))comp)();
    return ok;
}
- (CGPoint)_scrollView:(UIScrollView *)sv adjustedOffsetForOffset:(CGPoint)off translation:(CGPoint)tr startPoint:(CGPoint)sp locationInView:(CGPoint)loc horizontalVelocity:(double *)hv verticalVelocity:(double *)vv {
    (void)sv; (void)tr; (void)sp; (void)loc; (void)hv; (void)vv;
    return off;
}
- (void)scrollViewWillEndDragging:(UIScrollView *)sv withVelocity:(CGPoint)vel targetContentOffset:(inout CGPoint *)target { (void)sv; (void)vel; (void)target; }
- (void)scrollViewDidScroll:(UIScrollView *)sv { (void)sv; }
- (void)pageControl:(UIPageControl *)pc didMoveCurrentPageToPage:(long long)page {
    pc.currentPage = page;
    [self setCurrentPageIndex:self.firstIconPageIndex + page animated:YES];
}
@end

// iPadOS 18 Control Center subclass of SBRootFolderView (in ControlCenterUI image)
@interface CCIconListRootFolderView : SBRootFolderView
@end
@implementation CCIconListRootFolderView
@end

// Open Home Screen app folder view (inherits SBFolderView's firstIconPageIndex on iPadOS, NOT a subclass of SBRootFolderView)
@interface SBFloatyFolderView : UIView <UIScrollViewDelegate>
@property (nonatomic, strong) SBIconScrollView *scrollView;
- (long long)firstIconPageIndex;
@end
@implementation SBFloatyFolderView
- (long long)firstIconPageIndex { return 0; }
@end

@interface SBRootFolderController : UIViewController
@property (nonatomic, strong) SBRootFolderView *rootFolderView;
@property (nonatomic, assign) BOOL displayingPageManagementUI;
@property (nonatomic, assign, getter=isLeadingCustomViewPageHidden) BOOL leadingCustomViewPageHidden;
- (long long)currentPageIndex;
- (BOOL)setCurrentPageIndex:(long long)idx animated:(BOOL)anim;
- (BOOL)setCurrentPageIndex:(long long)idx animated:(BOOL)anim completion:(id)comp;
- (void)dismissPageManagementUIWithCompletionHandler:(id)completion;
@end
@implementation SBRootFolderController
- (void)loadView { self.view = self.rootFolderView ?: [[UIView alloc] initWithFrame:CGRectMake(0, 0, 1024, 768)]; }
- (long long)currentPageIndex { return self.rootFolderView.currentPageIndex; }
- (BOOL)isEditing { return self.rootFolderView.editing; }
- (BOOL)isDisplayingPageManagementUI { return self.displayingPageManagementUI; }
- (BOOL)setCurrentPageIndex:(long long)idx animated:(BOOL)anim { return [self.rootFolderView setCurrentPageIndex:idx animated:anim]; }
- (BOOL)setCurrentPageIndex:(long long)idx animated:(BOOL)anim completion:(id)comp { return [self.rootFolderView setCurrentPageIndex:idx animated:anim completion:comp]; }
- (void)dismissPageManagementUIWithCompletionHandler:(id)completion {
    self.displayingPageManagementUI = NO;
    self.rootFolderView.displayingPageManagementUI = NO;
    if (completion) ((void (^)(void))completion)();
}
@end

@interface TIconDragManager : NSObject
@property (nonatomic, assign) BOOL trackingActiveOrDroppingIconDrags;
- (BOOL)isTrackingActiveOrDroppingIconDrags;
@end
@implementation TIconDragManager
- (BOOL)isTrackingActiveOrDroppingIconDrags { return self.trackingActiveOrDroppingIconDrags; }
@end

@interface SBHIconManager : NSObject
@property (nonatomic, strong) SBRootFolderController *rootFolderController;
@property (nonatomic, strong) TIconDragManager *iconDragManager;
@property (nonatomic, assign) BOOL editing;
@property (nonatomic, assign) int overscrollPresentCalls, overscrollDismissCalls;
- (BOOL)isEditing;
- (void)setEditing:(BOOL)ed;
- (void)setEditing:(BOOL)ed withFeedbackBehavior:(id)fb;
- (void)_updateOverscrollModalLibraryForScrollToPresented:(BOOL)presented;
@end
@implementation SBHIconManager
- (BOOL)isEditing { return _editing; }
- (void)setEditing:(BOOL)ed { _editing = ed; self.rootFolderController.rootFolderView.editing = ed; }
- (void)setEditing:(BOOL)ed withFeedbackBehavior:(id)fb { (void)fb; [self setEditing:ed]; }
- (void)_updateOverscrollModalLibraryForScrollToPresented:(BOOL)presented {
    if (presented) self.overscrollPresentCalls++; else self.overscrollDismissCalls++;
}
@end

@interface SBIconController : NSObject
@property (nonatomic, strong) SBHIconManager *iconManager;
@property (nonatomic, assign) BOOL overlayRefused;   // (StatusBar.x's hook answers NO while the menu bar's clock has the Today View)
+ (instancetype)sharedInstance;
- (BOOL)allowsHomeScreenOverlay;
@end
static SBIconController *gSharedIC = nil;
@implementation SBIconController
+ (instancetype)sharedInstance { return gSharedIC; }
- (BOOL)allowsHomeScreenOverlay { return !self.overlayRefused; }
@end

// An iPadOS whose icon controller has no -allowsHomeScreenOverlay (unknown): the Today View's swipe is kept as before
@interface TOldIconController : NSObject
@property (nonatomic, strong) SBHIconManager *iconManager;
@end
@implementation TOldIconController
@end

@interface TWindowedView : UIView
@end
@implementation TWindowedView
- (UIWindow *)window { return objc_getAssociatedObject(self, kTWindowKey) ?: [super window]; }
@end

static id DMSBManager(const char *cls) {
    if (!strcmp(cls, "SBIconController")) return [SBIconController sharedInstance];
    return nil;
}

#include "LockFirstPage.h"
#include "lfp-export.inc"   // (MSBDLockFirstPageHoldsHome as MSBDDesktopNotes.m defines it, outside the LockFirstPage section: test-lockfirstpage.sh)

// Stand-ins for extracted real DMOpenFinderViewMenu from StatusBar.x
typedef struct { int key; int asc; } MSBDSortChoice;
static const MSBDSortChoice kMSBDSortDefault = { 0, 1 };
enum { MSBD_SORT_MENU_COUNT = 2 };
static const int kMSBDSortMenuKeys[MSBD_SORT_MENU_COUNT] = { 0, 1 };
static const char *MSBDSortTitle(int k) { return k == 0 ? "Name" : "Date Modified"; }
@interface DMFinderWindow : UIView
- (void)dm_setIcons:(BOOL)ic;
- (MSBDSortChoice)dm_sort;
- (void)dm_sortBy:(int)k;
- (BOOL)dm_showsHidden;
- (void)dm_toggleHidden;
@end
@implementation DMFinderWindow
- (void)dm_setIcons:(BOOL)ic { (void)ic; }
- (MSBDSortChoice)dm_sort { return kMSBDSortDefault; }
- (void)dm_sortBy:(int)k { (void)k; }
- (BOOL)dm_showsHidden { return NO; }
- (void)dm_toggleHidden {}
@end
static DMFinderWindow *gMockFinderWin = nil;
static DMFinderWindow *DMFinderMenuWindow(void) { return gMockFinderWin; }
static DMRow *DMFinderRow(NSString *title, NSString *keys, DMFinderWindow *f, BOOL enabled, void (^h)(DMFinderWindow *)) {
    DMRow *r = [[DMRow alloc] initWithTitle:title enabled:enabled && f != nil handler:DMCloseThen(^{ if (f && h) h(f); })];
    r.hint = keys;
    return r;
}

#include "lfp-finderview.inc"
#include "lfp-viewlayout.inc"
#include "../common/OwnPageRows.h"

static void TTapBarViewButton(UIView *fg) {
    UIButton *btn = objc_getAssociatedObject(fg, kViewButtonKey);
    gLastMenuItems = nil;
    [btn sendActionsForControlEvents:UIControlEventTouchUpInside];
}

#ifdef MSBD_CHECK_DEFAULT_RECENT_PATH
#include <CrashGuard.h>
#endif

static void pumpMainQueue(void) {
    [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.02]];
}

int main(int argc, char **argv) {
    @autoreleasepool {
#ifdef MSBD_CHECK_DEFAULT_RECENT_PATH
        (void)argc; (void)argv;
        if (strcmp(MSBD_RECENT_SWITCH_PATH, MSBD_GUARD_RECENT) != 0 ||
            strcmp(MSBD_RECENT_SWITCH_PATH, "/var/jb/var/mobile/Library/Preferences/MacStatusBarAndDock-RecentlyOn.txt") != 0) {
            fprintf(stderr, "FAIL: MSBD_RECENT_SWITCH_PATH (%s) != MSBD_GUARD_RECENT (%s)\n", MSBD_RECENT_SWITCH_PATH, MSBD_GUARD_RECENT);
            return 1;
        }
        printf("PASS  default MSBD_RECENT_SWITCH_PATH == MSBD_GUARD_RECENT\n");
        return 0;
#endif
        NSString *plistPath = argc > 1 ? @(argv[1]) : @"../statusbar/macstatusbarprefs/Resources/Desktop.plist";
        NSString *dom = [NSString stringWithFormat:@"com.besiktasliseba.msbd.lfptest.%d", (int)getpid()];
        gTestDomain = (__bridge_retained CFStringRef)dom;
        snprintf(gRecentPath, sizeof(gRecentPath), "/tmp/msbd-lfpsim-%d.recent", (int)getpid());
        unlink(gRecentPath);

        // Build mock Home Screen hierarchy on page 3 (index 102, firstIconPageIndex=100, Today View=0)
        SBIconScrollView *sv = [[SBIconScrollView alloc] initWithFrame:CGRectMake(0, 0, 1024, 768)];
        sv.contentSize = CGSizeMake(4096, 768);
        TPanGesture *pan = [[TPanGesture alloc] initWithTarget:nil action:nil];
        sv.mockPan = pan;

        SBRootFolderView *rfv = [[SBRootFolderView alloc] initWithFrame:CGRectMake(0, 0, 1024, 768)];
        rfv.firstIconPageIndex = 100;
        rfv.scrollView = sv;
        sv.delegate = rfv;
        [rfv addSubview:sv];
        [rfv setCurrentPageIndex:102 animated:NO];   // start on Page 3 (offset 3072)

        SBIconListPageControl *pc = [[SBIconListPageControl alloc] initWithFrame:CGRectMake(460, 720, 104, 24)];
        pc.numberOfPages = 3;
        pc.currentPage = 2;
        pc.delegate = rfv;
        rfv.pageControl = pc;
        [rfv addSubview:pc];

        SBRootFolderController *rfc = [[SBRootFolderController alloc] init];
        rfc.rootFolderView = rfv;
        (void)rfc.view;

        SBHIconManager *im = [[SBHIconManager alloc] init];
        im.rootFolderController = rfc;
        im.iconDragManager = [[TIconDragManager alloc] init];

        gSharedIC = [[SBIconController alloc] init];
        gSharedIC.iconManager = im;

        // 1. Default OFF: zero hooks installed, page stays on 102
        DMLockFirstPageApplyPref();
        TCheck(!gLockFirstPage && !gLockFirstPageHooksInstalled, @"default OFF installs zero hooks");
        TCheck(rfv.currentPageIndex == 102, @"default OFF leaves Home Screen on page 3");

        // 2. Turn ON via menu helper: installs hooks lazily + snaps immediately from page 3 (102) -> page 1 (100, x=1024)
        DMLockFirstPageSetFromMenu(YES);
        TCheck(gLockFirstPage && gLockFirstPageHooksInstalled, @"turning ON installs lazy hooks");
        TCheck(rfv.currentPageIndex == 100 && fabs(sv.contentOffset.x - 1024.0) < 0.5, @"turning ON while on page 3 returns immediately to page 1");
        TCheck(access(gRecentPath, F_OK) == 0, @"turning ON records Crash Guard RecentlyOn file");

        // 3. Pan gestures on SBIconScrollView (LTR)
        pan.mockTranslation = CGPointMake(-30, 2); pan.mockVelocity = CGPointMake(-400, 10);
        TCheck(![sv gestureRecognizerShouldBegin:pan], @"LTR horizontal swipe toward page 2 refused at gesture begin (zero rubber-band)");
        pan.mockTranslation = CGPointMake(30, 2); pan.mockVelocity = CGPointMake(400, 10);
        TCheck([sv gestureRecognizerShouldBegin:pan], @"LTR horizontal swipe toward Today View allowed");
        pan.mockTranslation = CGPointMake(-4, 28); pan.mockVelocity = CGPointMake(-20, 350);
        TCheck([sv gestureRecognizerShouldBegin:pan], @"vertical pull-down for Spotlight allowed");

        // 3b. Today View in the menu bar (Clock Opens Today View: no overlay allowed, no leading page): the swipe toward its old side is refused at
        //     gesture begin too, so the page neither follows the finger nor bounces back; page 2 stays refused; vertical pulls still begin (1.8.9.5).
        gSharedIC.overlayRefused = YES;
        pan.mockTranslation = CGPointMake(30, 2); pan.mockVelocity = CGPointMake(400, 10);
        TCheck(![sv gestureRecognizerShouldBegin:pan], @"Today View in the menu bar: LTR swipe right on page 1 refused at gesture begin");
        pan.mockTranslation = CGPointZero; pan.mockVelocity = CGPointMake(2600, 40);
        TCheck(![sv gestureRecognizerShouldBegin:pan], @"Today View in the menu bar: fast flick right refused");
        pan.mockTranslation = CGPointMake(-30, 2); pan.mockVelocity = CGPointMake(-400, 10);
        TCheck(![sv gestureRecognizerShouldBegin:pan], @"Today View in the menu bar: swipe toward page 2 still refused");
        pan.mockTranslation = CGPointMake(4, 28); pan.mockVelocity = CGPointMake(20, 350);
        TCheck([sv gestureRecognizerShouldBegin:pan], @"Today View in the menu bar: vertical pull still begins");
        UIView *todayPage = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 320, 768)];
        rfv.leadingCustomView = todayPage;
        pan.mockTranslation = CGPointMake(30, 2); pan.mockVelocity = CGPointMake(400, 10);
        TCheck([sv gestureRecognizerShouldBegin:pan], @"iPadOS 15 Today View page kept on the Home Screen: swipe right begins (opens it)");
        rfc.leadingCustomViewPageHidden = YES;
        TCheck(![sv gestureRecognizerShouldBegin:pan], @"iPadOS 15 Today View page hidden (the clock has it): swipe right refused");
        rfc.leadingCustomViewPageHidden = NO;
        rfv.leadingCustomView = nil;
        rfv.editing = YES;
        TCheck([sv gestureRecognizerShouldBegin:pan], @"Today View in the menu bar: jiggle mode still moves pages freely");
        rfv.editing = NO;
        SBIconController *realIC = gSharedIC;
        TOldIconController *oldIC = [[TOldIconController alloc] init];
        oldIC.iconManager = im;
        gSharedIC = (SBIconController *)oldIC;
        TCheck([sv gestureRecognizerShouldBegin:pan], @"iPadOS without allowsHomeScreenOverlay: Today-side swipe kept as before");
        gSharedIC = realIC;
        gSharedIC.overlayRefused = NO;
        TCheck([sv gestureRecognizerShouldBegin:pan], @"Today View back on the Home Screen: swipe right begins again");

        // 4. Returning from Today View (x=200 -> page 1 at x=1024): pan begins, overshoot to x=2048 clamped at 1024!
        sv.contentOffset = CGPointMake(200, 0);
        pan.mockTranslation = CGPointMake(-40, 0); pan.mockVelocity = CGPointMake(-500, 0);
        TCheck([sv gestureRecognizerShouldBegin:pan], @"swipe back from Today View toward page 1 allowed to begin");
        double hv = -1.2, vv = 0.0;
        CGPoint adj = [rfv _scrollView:sv adjustedOffsetForOffset:CGPointMake(1850, 0) translation:pan.mockTranslation startPoint:CGPointZero locationInView:CGPointZero horizontalVelocity:&hv verticalVelocity:&vv];
        TCheck(fabs(adj.x - 1024.0) < 0.5, @"adjustedOffset clamps Today View return drag at page 1 (1024)");
        CGPoint target = CGPointMake(2048, 0);
        [rfv scrollViewWillEndDragging:sv withVelocity:CGPointMake(-2.0, 0) targetContentOffset:&target];
        TCheck(fabs(target.x - 1024.0) < 0.5, @"scrollViewWillEndDragging clamps fling target at page 1 (1024)");
        sv.mockTracking = YES;
        sv.contentOffset = CGPointMake(1600, 0);
        [rfv scrollViewDidScroll:sv];
        TCheck(fabs(sv.contentOffset.x - 1024.0) < 0.5, @"interactive scrollViewDidScroll clamps overshoot at page 1");
        sv.mockTracking = NO;

        // 4b. 1.8.9.6 (iPadOS 16.7.7: one mouse wheel click slid page 1 away). A pointer's scroll on the icon scroll view's pan at page 1:
        //     refused unless toward the Today View on the Home Screen; a finger's pans as before.
        pan.mockScrollEvent = YES;
        pan.mockTranslation = CGPointMake(0, -12); pan.mockVelocity = CGPointMake(0, -300);
        TCheck(![sv gestureRecognizerShouldBegin:pan], @"pointer scroll: a vertical wheel click on page 1 refused (Today View on the Home Screen)");
        pan.mockTranslation = CGPointMake(0, 12); pan.mockVelocity = CGPointMake(0, 300);
        TCheck(![sv gestureRecognizerShouldBegin:pan], @"pointer scroll: the other wheel direction refused too");
        pan.mockTranslation = CGPointMake(-20, 1); pan.mockVelocity = CGPointMake(-300, 0);
        TCheck(![sv gestureRecognizerShouldBegin:pan], @"pointer scroll: a trackpad's two fingers toward page 2 refused");
        pan.mockTranslation = CGPointMake(20, 1); pan.mockVelocity = CGPointMake(300, 0);
        TCheck([sv gestureRecognizerShouldBegin:pan], @"pointer scroll: toward the Today View on the Home Screen begins");
        gSharedIC.overlayRefused = YES;
        TCheck(![sv gestureRecognizerShouldBegin:pan], @"pointer scroll: toward the menu bar's Today View refused");
        pan.mockTranslation = CGPointZero; pan.mockVelocity = CGPointZero;
        TCheck(![sv gestureRecognizerShouldBegin:pan], @"pointer scroll with no direction yet, nothing on the Today side: refused");
        gSharedIC.overlayRefused = NO;
        pan.mockScrollEvent = NO;
        pan.mockTranslation = CGPointMake(0, 12); pan.mockVelocity = CGPointMake(0, 300);
        TCheck([sv gestureRecognizerShouldBegin:pan], @"a finger's vertical pull still begins (no scroll event on the pan)");
        //     A move with no finger on it (neither tracking, dragging nor decelerating: the wheel's slide) is held at page 1 too ...
        TCheck(!sv.isTracking && !sv.isDragging && !sv.isDecelerating, @"(no finger on the scroll view)");
        sv.contentOffset = CGPointMake(2048, 0);
        TCheck(fabs(sv.contentOffset.x - 1024.0) < 0.5, @"no finger: a move to page 2 held at page 1 (%.0f)", sv.contentOffset.x);
        sv.contentOffset = CGPointMake(600, 0);
        TCheck(fabs(sv.contentOffset.x - 600.0) < 0.5, @"no finger: a move toward the Today View left as it is");
        sv.contentOffset = CGPointMake(1024, 0);
        //     ... in every frame of an animated move (UIScrollView's animation sets the offset frame by frame, no finger on it; stepped here: this
        //     process has no app or screen to run a display link)
        double maxX = sv.contentOffset.x;
        for (int f = 1; f <= 32; f++) { sv.contentOffset = CGPointMake(1024.0 + 64.0 * f, 0); maxX = MAX(maxX, sv.contentOffset.x); }
        TCheck(maxX < 1024.5 && fabs(sv.contentOffset.x - 1024.0) < 0.5, @"no finger: an animated move to page 3 held at page 1 in every frame (max %.0f)", maxX);
        //     another scroll view the root folder view is the delegate of is never moved
        UIScrollView *otherSV = [[UIScrollView alloc] initWithFrame:CGRectMake(0, 0, 1024, 768)];
        otherSV.contentSize = CGSizeMake(4096, 768);
        otherSV.delegate = rfv;
        otherSV.contentOffset = CGPointMake(3000, 0);
        TCheck(fabs(otherSV.contentOffset.x - 3000.0) < 0.5, @"another scroll view of the root folder view's left as it is (%.0f)", otherSV.contentOffset.x);
        otherSV.delegate = nil;
        //     jiggle mode moves freely
        rfv.editing = YES;
        sv.contentOffset = CGPointMake(2048, 0);
        TCheck(fabs(sv.contentOffset.x - 2048.0) < 0.5, @"jiggle mode: a move with no finger to page 2 allowed");
        sv.contentOffset = CGPointMake(1024, 0);
        rfv.editing = NO;

        // 4c. 1.8.9.6: the Dock's Swipe Down asks MacStatusBar (MSBDLockFirstPageHoldsHome) whether Fix View
        //     holds the Home Screen its search view is on; held, a pointer's scroll down opens no App Library there (dock/SwipeDownRule.h).
        UIView *searchWrapV = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 1024, 768)];
        UIView *searchV = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 1024, 768)];
        [rfv addSubview:searchWrapV];
        [searchWrapV addSubview:searchV];
        TCheck(DMLockFirstPageHoldsHomeOf(searchV), @"a search view in the Home Screen's root folder view (one view between): held (Fix View on, page 1)");
        TCheck(MSBDLockFirstPageHoldsHome(searchV), @"the export gives the same answer");
        TCheck(!DMLockFirstPageHoldsHomeOf(nil), @"no view: not held");
        rfv.editing = YES;
        TCheck(!DMLockFirstPageHoldsHomeOf(searchV), @"jiggle mode: not held (the wheel's swipe down as before)");
        rfv.editing = NO;
        rfc.displayingPageManagementUI = YES;
        TCheck(!DMLockFirstPageHoldsHomeOf(searchV), @"page management: not held");
        rfc.displayingPageManagementUI = NO;
        im.iconDragManager.trackingActiveOrDroppingIconDrags = YES;
        TCheck(!DMLockFirstPageHoldsHomeOf(searchV), @"an icon drag: not held");
        im.iconDragManager.trackingActiveOrDroppingIconDrags = NO;
        objc_setAssociatedObject(rfv, kExtKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        TCheck(!DMLockFirstPageHoldsHomeOf(searchV), @"an external screen's Home Screen: not held");
        objc_setAssociatedObject(rfv, kExtKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        UIView *looseV = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 10, 10)];
        TCheck(!DMLockFirstPageHoldsHomeOf(looseV), @"a view in no root folder view and no window: not held");
        CCIconListRootFolderView *ccHold = [[CCIconListRootFolderView alloc] initWithFrame:CGRectMake(0, 0, 1024, 768)];
        UIView *ccSearchV = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 10, 10)];
        [ccHold addSubview:ccSearchV];
        TCheck(!DMLockFirstPageHoldsHomeOf(ccSearchV), @"iPadOS 18's Control Center root folder view: not the Home Screen, not held");
        //     a search view beside the root folder view (not inside it): the Home Screen's when it shares its window, else not
        UIWindow *homeWin = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 1024, 768)];   // (identities only: never shown, no subviews)
        UIWindow *otherWin = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 1024, 768)];
        TWindowedView *besideV = [[TWindowedView alloc] initWithFrame:CGRectMake(0, 0, 1024, 768)];
        objc_setAssociatedObject(rfv, kTWindowKey, homeWin, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(besideV, kTWindowKey, homeWin, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        TCheck(rfv.window == homeWin && besideV.window == homeWin, @"(the Home Screen's window holds both)");
        TCheck(DMLockFirstPageHoldsHomeOf(besideV), @"a search view in the Home Screen's window, beside its root folder view: held");
        objc_setAssociatedObject(besideV, kTWindowKey, otherWin, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        TCheck(!DMLockFirstPageHoldsHomeOf(besideV), @"the same view in another window: not held");
        objc_setAssociatedObject(besideV, kTWindowKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        TCheck(!DMLockFirstPageHoldsHomeOf(besideV), @"... in no window: not held");
        objc_setAssociatedObject(rfv, kTWindowKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [searchWrapV removeFromSuperview];
        //     switched off: not held; on again for the rows below
        gLockFirstPage = NO;
        TCheck(!DMLockFirstPageHoldsHomeOf(searchV) && !MSBDLockFirstPageHoldsHome(searchV), @"Fix View off: not held");
        gLockFirstPage = YES;

        // 5. Programmatic page changes: page 2+ redirected to page 1 (with completion still invoked!), Today View (0) allowed
        __block BOOL compCalled = NO;
        [rfc setCurrentPageIndex:102 animated:YES completion:^{ compCalled = YES; }];
        TCheck(rfv.currentPageIndex == 100 && compCalled, @"setCurrentPageIndex:102 stays on page 1 (100) and fires completion block");
        [rfc setCurrentPageIndex:0 animated:NO];
        TCheck(rfv.currentPageIndex == 0, @"setCurrentPageIndex:0 (Today View) allowed");
        [rfc setCurrentPageIndex:100 animated:NO];

        // 6. Page dots, VoiceOver & overscroll App Library
        UITapGestureRecognizer *dotTap = [[UITapGestureRecognizer alloc] initWithTarget:nil action:nil];
        UILongPressGestureRecognizer *dotLP = [[UILongPressGestureRecognizer alloc] initWithTarget:nil action:nil];
        dotLP.minimumPressDuration = 0.5;
        TCheck(![pc beginTrackingWithTouch:(UITouch *)[NSObject new] withEvent:nil], @"page dots beginTracking blocked when locked");
        TCheck(![pc gestureRecognizerShouldBegin:dotTap], @"page dots tap/scrub gesture blocked when locked");
        TCheck([pc gestureRecognizerShouldBegin:dotLP], @"page dots 0.5s long-press allowed for Edit Home Screen");
        [rfv pageControl:pc didMoveCurrentPageToPage:2];
        TCheck(rfv.currentPageIndex == 100 && pc.currentPage == 0, @"pageControl:didMoveCurrentPageToPage:2 blocked and dot reset to 0");
        TCheck(![sv accessibilityScroll:UIAccessibilityScrollDirectionNext] && ![sv accessibilityScroll:UIAccessibilityScrollDirectionLeft],
               @"VoiceOver scroll toward page 2 blocked");
        TCheck([sv accessibilityScroll:UIAccessibilityScrollDirectionRight], @"VoiceOver scroll toward Today View allowed");
        [im _updateOverscrollModalLibraryForScrollToPresented:YES];
        [im _updateOverscrollModalLibraryForScrollToPresented:NO];
        TCheck(im.overscrollPresentCalls == 0 && im.overscrollDismissCalls == 1, @"overscroll App Library presentation blocked, dismissal allowed");

        // 7. RTL layout check on Home Screen
        rfv.rtl = YES;
        sv.semanticContentAttribute = UISemanticContentAttributeForceRightToLeft;
        [rfc setCurrentPageIndex:100 animated:NO];   // page 1 in RTL = x=2048
        pan.mockTranslation = CGPointMake(30, 0); pan.mockVelocity = CGPointMake(400, 0);
        TCheck(![sv gestureRecognizerShouldBegin:pan], @"RTL swipe right toward page 2 blocked");
        pan.mockTranslation = CGPointMake(-30, 0); pan.mockVelocity = CGPointMake(-400, 0);
        TCheck([sv gestureRecognizerShouldBegin:pan], @"RTL swipe left toward Today View allowed");
        rfv.rtl = NO;
        sv.semanticContentAttribute = UISemanticContentAttributeForceLeftToRight;
        [rfc setCurrentPageIndex:100 animated:NO];

        // 8. Scope isolation: open Home Screen folder (SBFloatyFolderView), iPadOS 18 Control Center (CCIconListRootFolderView), external display
        SBIconScrollView *folderSV = [[SBIconScrollView alloc] initWithFrame:CGRectMake(0, 0, 400, 400)];
        TPanGesture *folderPan = [[TPanGesture alloc] initWithTarget:nil action:nil];
        folderPan.mockTranslation = CGPointMake(-30, 0);
        folderSV.mockPan = folderPan;
        SBFloatyFolderView *floaty = [[SBFloatyFolderView alloc] initWithFrame:CGRectMake(0, 0, 400, 400)];
        floaty.scrollView = folderSV; folderSV.delegate = floaty; [floaty addSubview:folderSV];
        TCheck([folderSV gestureRecognizerShouldBegin:folderPan], @"open multi-page app folder (SBFloatyFolderView) swipes freely");

        CCIconListRootFolderView *ccRFV = [[CCIconListRootFolderView alloc] initWithFrame:CGRectMake(0, 0, 1024, 768)];
        ccRFV.firstIconPageIndex = 0;
        SBIconScrollView *ccSV = [[SBIconScrollView alloc] initWithFrame:CGRectMake(0, 0, 1024, 768)];
        TPanGesture *ccPan = [[TPanGesture alloc] initWithTarget:nil action:nil];
        ccPan.mockTranslation = CGPointMake(-30, 0);
        ccSV.mockPan = ccPan; ccRFV.scrollView = ccSV; ccSV.delegate = ccRFV; [ccRFV addSubview:ccSV];
        SBIconListPageControl *ccPC = [[SBIconListPageControl alloc] init];
        ccPC.delegate = ccRFV;
        [ccRFV setCurrentPageIndex:2 animated:NO];
        TCheck(ccRFV.currentPageIndex == 2 && [ccSV gestureRecognizerShouldBegin:ccPan] && [ccPC gestureRecognizerShouldBegin:dotTap],
               @"iPadOS 18 ControlCenterUI.IconListRootFolderView pages and glyphs untouched");

        objc_setAssociatedObject(rfv, kExtKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        pan.mockTranslation = CGPointMake(-30, 0);
        TCheck([sv gestureRecognizerShouldBegin:pan], @"external display root folder view untouched");
        objc_setAssociatedObject(rfv, kExtKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

        // 9. Jiggle mode (Edit Home Screen), Page Management UI & direct icon drag allow page 2+, and Done snaps back to page 1!
        [im setEditing:YES];
        pan.mockTranslation = CGPointMake(-30, 0);
        TCheck([sv gestureRecognizerShouldBegin:pan] && [pc gestureRecognizerShouldBegin:dotTap], @"jiggle mode allows page swipes and page dots");
        [rfc setCurrentPageIndex:102 animated:NO];
        TCheck(rfv.currentPageIndex == 102, @"jiggle mode reaches page 3 (102)");
        [im setEditing:NO];
        pumpMainQueue();
        TCheck(rfv.currentPageIndex == 100 && fabs(sv.contentOffset.x - 1024.0) < 0.5, @"exiting jiggle mode snaps Home Screen back to page 1");

        im.iconDragManager.trackingActiveOrDroppingIconDrags = YES;
        TCheck([sv gestureRecognizerShouldBegin:pan], @"direct icon drag before full jiggle mode allows dragging across pages");
        im.iconDragManager.trackingActiveOrDroppingIconDrags = NO;

        rfc.displayingPageManagementUI = YES;
        [rfc setCurrentPageIndex:101 animated:NO];
        TCheck(rfv.currentPageIndex == 101, @"Page Management UI allows moving pages");
        [rfc dismissPageManagementUIWithCompletionHandler:nil];
        pumpMainQueue();
        TCheck(rfv.currentPageIndex == 100, @"dismissing Page Management UI snaps back to page 1");

        // 10. Desktop View Menu + Icon Size submenu + Finder Window View menu prepend
        gDesktop = [[DMDesktop alloc] initWithFrame:CGRectMake(0, 0, 1024, 768)];
        DMDesktopItemView *itemView = [[DMDesktopItemView alloc] initWithFrame:CGRectMake(20, 20, 64, 64)];
        [gDesktop addSubview:itemView];
        gDesktopReady = YES; gDesktopOn = YES; gDesktopHideNames = NO; gDesktopNotesOn = YES; gDesktopIconSize = 56.0;
        UIButton *barBtn = [UIButton buttonWithType:UIButtonTypeCustom];
        DMFinderDesktopViewMenuOpen(barBtn);
        TCheck(gLastMenuItems.count == 8, @"populated Desktop View menu has 8 items (with Clean Up and two dividers)");
        DMRow *r0 = gLastMenuItems[0];
        TCheck([r0 isKindOfClass:[DMRow class]] && [r0.title isEqualToString:@"Fix View to First Page"] && r0.checked,
               @"Desktop View row 0 is ticked Fix View to First Page");
        DMRow *rClean = gLastMenuItems[2];
        TCheck([rClean.title isEqualToString:@"Clean Up"], @"Desktop View row 2 is Clean Up");
        rClean.handler();
        TCheck(gDesktop.cleanUpCalls == 1, @"Clean Up invokes -[DMDesktop dm_cleanUp]");

        // Open Icon Size submenu when slider is at custom 56 pt -> shows Custom (56 pt), then pick Large (80 pt), then Match Home Screen
        DMFinderDesktopViewMenuOpen(barBtn);
        DMRow *rSize = gLastMenuItems[4];
        TCheck([rSize.title isEqualToString:@"Icon Size"] && [rSize.hint isEqualToString:@"›"], @"Icon Size submenu row has › chevron");
        rSize.handler();
        TCheck(gLastSubmenuItems.count == 8 && [((DMRow *)gLastSubmenuItems[7]).title isEqualToString:@"Custom (56 pt)"] && ((DMRow *)gLastSubmenuItems[7]).checked,
               @"Icon Size submenu displays ticked Custom (56 pt) when slider is between presets");
        DMRow *rLarge = gLastSubmenuItems[4];
        TCheck([rLarge.title isEqualToString:@"Large"], @"Icon Size submenu has Large preset");
        rLarge.handler();
        TCheck(fabs(gDesktopIconSize - 80.0) < 0.5, @"picking Large stores 80 pt and applies live");
        DMFinderDesktopViewMenuOpen(barBtn);
        ((DMRow *)gLastMenuItems[4]).handler();
        ((DMRow *)gLastSubmenuItems[0]).handler();
        TCheck(gDesktopIconSize < 0.0, @"picking Match Home Screen clears desktopIconSize back to Home Screen default");

        // Toggle Hide Desktop Icons from Desktop View menu -> menu collapses to Fix View to First Page + Show Desktop Icons
        DMFinderDesktopViewMenuOpen(barBtn);
        DMRow *rHideIcons = gLastMenuItems[5];
        TCheck([rHideIcons.title isEqualToString:@"Hide Desktop Icons"], @"Hide Desktop Icons row present");
        rHideIcons.handler();
        TCheck(!gDesktopOn, @"Hide Desktop Icons turns desktopIcons off");
        DMFinderDesktopViewMenuOpen(barBtn);
        TCheck(gLastMenuItems.count == 3 && [((DMRow *)gLastMenuItems[2]).title isEqualToString:@"Show Desktop Icons"],
               @"with desktop icons off, Desktop View menu shows Fix View to First Page + Show Desktop Icons only");

        // Real DMOpenFinderViewMenu extracted from StatusBar.x prepends Fix View to First Page on iPad bar, not on TV bar
        gMockFinderWin = [[DMFinderWindow alloc] init];
        DMOpenFinderViewMenu(barBtn);
        TCheck(gLastMenuItems.count >= 5 && [((DMRow *)gLastMenuItems[0]).title isEqualToString:@"Fix View to First Page"] && gLastMenuItems[1] == [NSNull null]
               && [((DMRow *)gLastMenuItems[2]).title isEqualToString:@"as Icons"],
               @"Finder window View menu prepends Fix View to First Page + divider on iPad bar");
        UIView *tvHost = [[UIView alloc] init];
        objc_setAssociatedObject(tvHost, kExtKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        UIButton *tvBtn = [UIButton buttonWithType:UIButtonTypeCustom];
        [tvHost addSubview:tvBtn];
        DMOpenFinderViewMenu(tvBtn);
        TCheck([((DMRow *)gLastMenuItems[0]).title isEqualToString:@"as Icons"],
               @"external TV Finder View menu omits iPad-only Fix View to First Page");

        // 309: a View menu of the app in front (the app menus' View, AppMenus.h) -- its rows, a divider, Fix View to First Page last through the
        // switch's own setter; alone in a View menu of ours; another display's bar: the app's rows as they are
        {
            BOOL was = gLockFirstPage;
            NSArray *appRows = @[[[DMRow alloc] initWithTitle:@"Show Sidebar" enabled:YES handler:nil], [NSNull null]];
            NSArray *v = DMLockFirstPageViewMenuRows(appRows, barBtn);
            TCheck(v.count == 3 && [((DMRow *)v[0]).title isEqualToString:@"Show Sidebar"] && v[1] == [NSNull null]
                   && [((DMRow *)v[2]).title isEqualToString:@"Fix View to First Page"] && ((DMRow *)v[2]).checked == was,
                   @"an app's View menu: its rows (a trailing divider dropped), a divider, Fix View to First Page last with its tick");
            NSArray *alone = DMLockFirstPageViewMenuRows(@[], barBtn);
            TCheck(alone.count == 1 && [((DMRow *)alone[0]).title isEqualToString:@"Fix View to First Page"], @"a View menu of ours: Fix View to First Page alone");
            ((DMRow *)alone[0]).handler();
            TCheck(gLockFirstPage == !was && DMLockFirstPagePrefOn() == !was, @"its row turns Fix View to First Page over through the switch's own setter (stored)");
            ((DMRow *)DMLockFirstPageViewMenuRows(nil, barBtn).lastObject).handler();
            TCheck(gLockFirstPage == was && DMLockFirstPagePrefOn() == was, @"... and back");
            NSArray *tvRows = DMLockFirstPageViewMenuRows(appRows, tvBtn);
            TCheck(tvRows.count == 2 && [((DMRow *)tvRows[0]).title isEqualToString:@"Show Sidebar"], @"another display's bar: the app's View rows as they are, no Fix View to First Page");
        }

        // Real DMLayoutTitle + View button tap-time dispatch across Desktop <-> Finder transitions on the same bar copy
        gDesktopOn = YES;
        UIView *barCopy1 = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 1024, 24)];
        gMockFinderNamedInBar = NO; gMockFinderWin = nil;
        TCheck(TLayOutRealViewTitle(barCopy1, NO, YES), @"View title laid out on Home Screen first");
        UIButton *vb1 = objc_getAssociatedObject(barCopy1, kViewButtonKey);
        TTapBarViewButton(barCopy1);
        TCheck(vb1 != nil && gLastMenuItems.count == 8 && [((DMRow *)gLastMenuItems[2]).title isEqualToString:@"Clean Up"],
               @"direct tap on View on Home Screen opens Desktop View menu");
        gMockFinderNamedInBar = YES; gMockFinderWin = [[DMFinderWindow alloc] init];
        TCheck(TLayOutRealViewTitle(barCopy1, YES, NO) && objc_getAssociatedObject(barCopy1, kViewButtonKey) == vb1,
               @"opening Finder reuses the same kViewButtonKey button on the bar copy");
        TTapBarViewButton(barCopy1);
        TCheck(gLastMenuItems.count >= 5 && [gLastMenuItems[2] isKindOfClass:[DMRow class]] && [((DMRow *)gLastMenuItems[2]).title isEqualToString:@"as Icons"],
               @"direct tap on reused View button with Finder active opens Finder View menu (not Desktop View)");
        gMockFinderNamedInBar = NO; gMockFinderWin = nil;
        TCheck(TLayOutRealViewTitle(barCopy1, NO, YES), @"closing Finder keeps View title for Desktop View");
        TTapBarViewButton(barCopy1);
        TCheck(gLastMenuItems.count == 8 && [((DMRow *)gLastMenuItems[2]).title isEqualToString:@"Clean Up"],
               @"direct tap on View after closing Finder opens Desktop View menu again");

        // Reverse creation order: bar copy first laid out while Finder is already active, then Finder closes
        UIView *barCopy2 = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 1024, 24)];
        gMockFinderNamedInBar = YES; gMockFinderWin = [[DMFinderWindow alloc] init];
        TCheck(TLayOutRealViewTitle(barCopy2, YES, NO), @"View title laid out with Finder active first");
        TTapBarViewButton(barCopy2);
        TCheck(gLastMenuItems.count >= 5 && [gLastMenuItems[2] isKindOfClass:[DMRow class]] && [((DMRow *)gLastMenuItems[2]).title isEqualToString:@"as Icons"],
               @"direct tap on View created under Finder opens Finder View menu");
        gMockFinderNamedInBar = NO; gMockFinderWin = nil;
        TCheck(TLayOutRealViewTitle(barCopy2, NO, YES), @"after closing Finder, barCopy2 lays out Desktop View");
        TTapBarViewButton(barCopy2);
        TCheck(gLastMenuItems.count == 8 && [((DMRow *)gLastMenuItems[2]).title isEqualToString:@"Clean Up"],
               @"direct tap on View created under Finder switches to Desktop View once Finder closes");
        gMockFinderWin = [[DMFinderWindow alloc] init];

        // Toggle OFF from row 0 -> clears lockFirstPage and unlinks empty recent file
        pc.currentPage = 2;
        [rfv setCurrentPageIndex:102 animated:YES];
        TCheck(rfv.currentPageIndex == 100 && pc.currentPage == 0,
               @"programmatic setCurrentPageIndex:102 clamps both page index and pageControl dot back to 0");
        DMOpenFinderViewMenu(barBtn);
        ((DMRow *)gLastMenuItems[0]).handler();
        TCheck(!gLockFirstPage && !DMLockFirstPagePrefOn(), @"tapping Fix View to First Page turns lockFirstPage OFF");
        pan.mockTranslation = CGPointMake(-30, 0);
        TCheck([sv gestureRecognizerShouldBegin:pan], @"when switched OFF again, Home Screen swipes to page 2 freely");

        // 11. Desktop.plist + OwnPageRows.h verification
        NSDictionary *plist = [NSDictionary dictionaryWithContentsOfFile:plistPath];
        NSArray *pItems = plist[@"items"];
        NSDictionary *foundSwitch = nil;
        NSDictionary *foundGroup = nil;
        for (NSDictionary *d in pItems) {
            if ([d[@"id"] isEqualToString:@"DESKTOP_LOCK_FIRST_PAGE_GROUP"]) foundGroup = d;
            if ([d[@"id"] isEqualToString:@"DESKTOP_LOCK_FIRST_PAGE"]) { foundSwitch = d; break; }
        }
        TCheck(foundSwitch != nil && foundGroup != nil, @"Desktop.plist has DESKTOP_LOCK_FIRST_PAGE group and row");
        TCheck([foundGroup[@"footerText"] containsString:@"the App Library icon in the Dock stay available"],
               @"Desktop.plist Fix View to First Page footer clarifies App Library is reached via its Dock icon");
        TCheck([foundSwitch[@"cell"] isEqualToString:@"PSSwitchCell"]
               && [foundSwitch[@"key"] isEqualToString:@"lockFirstPage"]
               && [foundSwitch[@"default"] isEqual:@NO]
               && [foundSwitch[@"defaults"] isEqualToString:@"com.besiktasliseba.macstatusbar"]
               && [foundSwitch[@"PostNotification"] isEqualToString:@"com.besiktasliseba.macstatusbar.finder.pref"]
               && [foundSwitch[@"label"] isEqualToString:@"Fix View to First Page"],
               @"Desktop.plist row has exact PSSwitchCell key/default=false/domain/notification/label");
        TCheck(MSBDDesktopCheckRow(@"lockFirstPage", @"DESKTOP_LOCK_FIRST_PAGE") == 0,
               @"OwnPageRows.h keeps Fix View to First Page independent of desktop icon check failures");

        // Cleanup isolated test domain & file
        CFPreferencesSetValue(CFSTR("lockFirstPage"), NULL, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        CFPreferencesSetValue(CFSTR("desktopIcons"), NULL, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        CFPreferencesSetValue(CFSTR("desktopIconSize"), NULL, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        CFPreferencesAppSynchronize(MSB_DOMAIN);
        unlink(gRecentPath);

        if (gFail == 0) {
            printf("PASS  test-lockfirstpage-sim.m (%d checks)\n", gPass);
            return 0;
        }
        fprintf(stderr, "FAIL  test-lockfirstpage-sim.m (%d failed, %d passed)\n", gFail, gPass);
        return gFail > 90 ? 90 : gFail;
    }
}
