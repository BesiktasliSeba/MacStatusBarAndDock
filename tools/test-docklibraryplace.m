// test-docklibraryplace.m -- Mac test (Mac Catalyst): the App Library's icon next to Finder keeps its place in the Dock while the library is open (1.9.5.3.2; GitHub
// #32, found by HYWmdev). Built and run by tools/test-docklibraryplace.sh: the Dock's real layout (dock/Dock.x -getMetrics:forBounds: and what the change added)
// is cut out into dl-real.inc and runs on a stand-in of SpringBoard's Dock: its view works its numbers out as -[SBFloatingDockView getMetrics:forBounds:] of
// iPadOS 15.6.1 does (read there: icons, gaps, the divider, the icon's place 0 wide when it is not shown), and its controller opens and closes the library in
// Apple's order: "open" set, the icon hidden, a layout; on the way back "not open", then the icon shown, then the flight, which reads where the icon stood on
// the screen last. A tree without the change (DL_TREE) builds too, and fails.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include "DockSide.h"
#include "DockAppLibrary.h"
#import "DockTrash.h"
#include "PixelGrid.h"
#define DM_FEATURE_MARK(name) do { } while (0)
#define DMLog(...) do { if (0) { (void)(__VA_ARGS__); } } while (0)

// ---- SpringBoard's Dock
typedef struct { CGRect userList; UIEdgeInsets padding; CGRect recentsList, libraryIcon, divider, platter; double iconScale, spacing; } StockMetrics;   // (the record's shape, tools/test-dockrecord.sh)
@interface KController : NSObject   // SBFloatingDockViewController
@property (nonatomic) BOOL enabled, presenting;
@end
@implementation KController
- (BOOL)isLibraryPodIconEnabled { return _enabled; }
- (BOOL)isPresentingLibrary { return _presenting; }
@end
@interface SBFloatingDockView : UIView
@property (nonatomic, strong) UIView *accessoryIconView;
@property (nonatomic, getter=isAccessoryIconViewVisible) BOOL accessoryIconViewVisible;
@property (nonatomic, weak) id delegate;
@property (nonatomic) int users, recents;
@property (nonatomic) BOOL mirrored;
@property (nonatomic) StockMetrics last;
@property (nonatomic) CGPoint iconOnGlass;   // (where the icon stood at the last commit, in the Dock view)
- (BOOL)_shouldDisplayAccessoryIconView;
- (void)getMetrics:(void *)m forBounds:(CGRect)bounds;
@end
static int gAsked;   // (how often the view was asked outside of its own numbers and said yes though the icon is hidden)
@implementation SBFloatingDockView
- (BOOL)_shouldDisplayAccessoryIconView { return _accessoryIconView && _accessoryIconViewVisible; }
- (UIUserInterfaceLayoutDirection)effectiveUserInterfaceLayoutDirection { return _mirrored ? UIUserInterfaceLayoutDirectionRightToLeft : UIUserInterfaceLayoutDirectionLeftToRight; }
- (void)getMetrics:(void *)out forBounds:(CGRect)bounds {   // (Apple's numbers: reference and largest icon 62 on a long side, 46 on a short one; spacing 14, margin 20.5)
    StockMetrics *m = out; memset(m, 0, sizeof *m);
    BOOL lib = [self _shouldDisplayAccessoryIconView];
    double ref = bounds.size.width > 900 ? 62 : 46, icon = ref, sp = 14, avail = bounds.size.width - 2 * 20;
    int u = self.users, r = self.recents, around = u ? (r ? 2 : lib ? 1 : 0) : 0, last = r && lib;
    double line = u && r ? 1 : 0, icons = u + r + (lib ? 1 : 0), gaps = MAX(u - 1, 0) + MAX(r - 1, 0) + around + last + 2, scale = 1;
    if (ref * icons + gaps * sp + line > avail) { icon = floor((avail - line) / (gaps * sp / ref + icons) * 2) / 2; scale = icon / ref; sp = round(scale * sp * 2) / 2; }
    double uw = u * icon + MAX(u - 1, 0) * sp, rw = r * icon + MAX(r - 1, 0) * sp, lw = lib ? icon : 0;
    double inner = uw + (u && (r || lib) ? around * sp + line : 0) + rw + (last ? sp : 0) + lw, h = icon + 2 * sp, w = inner + 2 * sp, more = 0, least = 4 * icon + 6 * sp + 1;
    if (w < least) { more = (least - w) / 2; w = least; }
    double x0 = more + sp, end = x0 + inner;
    m->platter = CGRectMake(CGRectGetMidX(bounds) - w / 2, CGRectGetMaxY(bounds) - 20.5 - h, w, h);
    m->libraryIcon = CGRectMake(end - lw, sp, lw, icon);
    double lineX = x0 + uw + (r ? sp : sp / 3);
    m->divider = CGRectMake(lineX, sp - 1, 1, icon + 2);
    m->recentsList = r ? CGRectMake((lib ? end - lw : end + sp) - (rw + 2 * sp), 0, rw + 2 * sp, h) : CGRectMake(x0 + uw, 0, 0, h);
    double ue = u && r ? lineX : lib ? end - lw : w;
    m->userList = CGRectMake(more, 0, ue - more, h);
    m->padding = UIEdgeInsetsMake(sp, x0 - more, sp, ue - (x0 + uw));
    m->iconScale = scale; m->spacing = sp;
    if (_mirrored) { CGRect *all[4] = { &m->userList, &m->recentsList, &m->libraryIcon, &m->divider }; for (int i = 0; i < 4; i++) all[i]->origin.x = w - all[i]->origin.x - all[i]->size.width; double l = m->padding.left; m->padding.left = m->padding.right; m->padding.right = l; }
}
- (void)layoutSubviews {   // (Apple's puts the icon's middle in the middle of its place, wide or not)
    StockMetrics m; [self getMetrics:&m forBounds:self.bounds]; self.last = m;
    self.accessoryIconView.center = CGPointMake(m.platter.origin.x + CGRectGetMidX(m.libraryIcon), m.platter.origin.y + CGRectGetMidY(m.libraryIcon));
    if ([self _shouldDisplayAccessoryIconView] != (_accessoryIconView && _accessoryIconViewVisible)) gAsked++;
}
@end
@interface KOddDockView : SBFloatingDockView   // (a getter of another shape)
@end
static int gOdd;
@implementation KOddDockView
@end

// ---- what the Dock part around the cut code has
#define DMDockMetrics DMDockMetricsReal
typedef struct {
    CGRect userList; UIEdgeInsets padding; CGRect recentsList; CGRect libraryIcon; CGRect divider; CGRect platter;
    double iconScale; double spacing;
} DMDockMetrics;
static int gSide; static UIView *gDockSideHost; static UIView *gDMDockInLayout; static const void *kDMDockSizedForKey = &kDMDockSizedForKey;
static BOOL gLaunchpadLeft = YES, gShowFinder = YES, gShowDownloads = YES, gShowTrash = YES, gTweakOn = YES, gPortraitLarger = NO, gEnabled = YES, gDownloadsOwnSlot, gDivider2Alone;
static CGFloat gIconSize = 0.85, gBottomGap = 6.0; static CGRect gFinderSlot, gDownloadsSlot, gTrashSlot, gDivider2Rect;
static int DMDockSideOf(UIView *v) { return gSide; }
static BOOL MSBDDiagEnabled(void) { return NO; }
static void MSBDDiagWrite(NSString *a, NSString *b) { }
static NSString *gDMDiagDock; static void DMDiagDockWrite(void) { }   // (1.9.5.3.4: the record goes out through this one)
static BOOL DMDockIconCounts(UIView *v, NSUInteger *u, NSUInteger *r) { *u = ((SBFloatingDockView *)v).users; *r = ((SBFloatingDockView *)v).recents; return YES; }
static CGFloat DMDockRefIconHeight(UIView *v) { return 62; }
static BOOL DMDockShowsTrash(UIView *v) { return gShowTrash; }
static CGFloat DMDockIconSizeOn(UIScreen *s) { return gIconSize; }
static BOOL DMDockMagOn(UIScreen *s) { return gEnabled; }
static CGFloat DMDockMagOf(UIScreen *s) { return 1.22; }
static void DMDockSideBars(UIView *v, double *a, double *b) { *a = *b = 24; }
static CGFloat DMDockGapOf(UIView *v, int side) { return gBottomGap; }
static int gHooks;
static void MSHookMessageEx(Class c, SEL s, IMP hook, IMP *old) { gHooks++; *old = method_setImplementation(class_getInstanceMethod(c, s), hook); }
static void (*o_getMetrics)(id, SEL, void *, CGRect);
#include "dl-real.inc"

// ---- opening and closing it, in Apple's order
static SBFloatingDockView *gDock; static KController *gCtl; static BOOL gLayoutBetween;
static void Commit(void) { [gDock setNeedsLayout]; [gDock layoutIfNeeded]; gDock.iconOnGlass = gDock.accessoryIconView.center; }
static void Open(void) { gCtl.presenting = YES; gDock.accessoryIconViewVisible = NO; Commit(); }
static CGPoint Close(void) {   // (where the library's tiles fly to)
    gCtl.presenting = NO;
    if (gLayoutBetween) { [gDock setNeedsLayout]; [gDock layoutIfNeeded]; }
    gDock.accessoryIconViewVisible = YES;
    CGPoint to = gDock.iconOnGlass;
    Commit();
    return to;
}
typedef struct { StockMetrics m; CGRect finder, downloads, trash, line; CGPoint icon; } State;
static State Now(void) { return (State){ gDock.last, gFinderSlot, gDownloadsSlot, gTrashSlot, gDivider2Rect, gDock.accessoryIconView.center }; }
static BOOL Near(const State *a, const State *b, BOOL iconToo) {
    const double *x = (const double *)a, *y = (const double *)b; size_t n = (offsetof(State, icon)) / sizeof(double);
    for (size_t i = 0; i < n; i++) if (fabs(x[i] - y[i]) > 0.01) return NO;
    return !iconToo || (fabs(a->icon.x - b->icon.x) < 0.01 && fabs(a->icon.y - b->icon.y) < 0.01);
}
static int gFails, gChecks;
static void ok(BOOL c, NSString *what) { gChecks++; if (!c) gFails++; if (!c || [what hasPrefix:@"*"]) printf("%s  %s\n", c ? "PASS" : "FAIL", [what hasPrefix:@"*"] ? [what substringFromIndex:1].UTF8String : what.UTF8String); }
static void Fresh(Class c, CGFloat width, int users, int recents) {
    [gDock removeFromSuperview];
    static UIWindow *w; if (!w) w = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 1366, 1024)];
    gDock = [[c alloc] initWithFrame:CGRectMake(0, 0, width, 120)]; [w addSubview:gDock];
    gCtl = [KController new]; gCtl.enabled = YES; gDock.delegate = gCtl;
    gDock.accessoryIconView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 62, 62)]; gDock.accessoryIconViewVisible = YES; [gDock addSubview:gDock.accessoryIconView];
    gDock.users = users; gDock.recents = recents;
    Commit();
}

int main(void) { @autoreleasepool {
    Method real = class_getInstanceMethod([SBFloatingDockView class], @selector(getMetrics:forBounds:));
    o_getMetrics = (void (*)(id, SEL, void *, CGRect))method_setImplementation(real, (IMP)DLGetMetrics);

    // every kind of Dock: nothing in it moves, and the library goes back to where its icon is
    int kinds = 0, moved = 0, wrong = 0, between = 0; double worst = 0;
    CGFloat widths[4] = { 1366, 1194, 834, 1024 }; int fills[5][2] = { {3, 0}, {6, 3}, {5, 1}, {13, 3}, {0, 2} };
    for (int part = 0; part < 2; part++) for (int side = 0; side < 3; side++) for (int w = 0; w < 4; w++) for (int f = 0; f < 5; f++) for (int bits = 0; bits < 32; bits++) {
        if (side && w != 2) continue;   // (at a side the Dock lies along the short side)
        gTweakOn = !part; gIconSize = part ? 0.4 : 0.85;   // (the Dock part off with small icons: a side Dock asks for the long side's numbers too)
        gSide = side; gDockSideHost = side ? [[UIView alloc] initWithFrame:CGRectMake(0, 0, 834, 1194)] : nil;
        gShowFinder = bits & 1; gShowDownloads = bits & 2; gShowTrash = bits & 4; gEnabled = bits & 8; gLayoutBetween = f % 2;
        Fresh([SBFloatingDockView class], widths[w], fills[f][0], fills[f][1]); gDock.mirrored = (bits & 16) != 0; Commit();
        State shut = Now(); Open(); State open = Now(); Commit(); State still = Now(); CGPoint to = Close(); State back = Now();
        kinds++;
        if (!Near(&shut, &open, YES) || !Near(&shut, &still, YES)) moved++;
        if (!Near(&shut, &back, YES)) between++;
        double off = hypot(to.x - shut.icon.x, to.y - shut.icon.y); worst = MAX(worst, off); if (off > 0.01) wrong++;
        if (gCtl.presenting || !gDock.accessoryIconViewVisible) ok(NO, @"the stand-in closed it");
    }
    ok(kinds == 1920 && !moved, [NSString stringWithFormat:@"*the library open: nothing in the Dock moves (%d kinds of Dock: bottom, left, right, landscape and portrait, a few and too many apps, with and without Finder, Downloads, Trash, magnification, both writing directions, the Dock part on and off): %d moved", kinds, moved]);
    ok(!wrong, [NSString stringWithFormat:@"*it closes to where its icon is: %d kinds elsewhere, the farthest %.0f pt away", wrong, worst]);
    ok(!between, [NSString stringWithFormat:@"*closed again: everything as before it was opened (%d not)", between]);
    gTweakOn = YES; gIconSize = 0.85; gSide = 0; gDockSideHost = nil; gShowFinder = gShowDownloads = gShowTrash = gEnabled = YES;

    // a layout after "not open" and before the icon is shown again
    Fresh([SBFloatingDockView class], 1194, 6, 3); State shut = Now(); Open(); gCtl.presenting = NO; Commit(); State mid = Now();
    ok(Near(&shut, &mid, YES), @"*... also at a layout between \"not open\" and the icon's return");
    gDock.accessoryIconViewVisible = YES; Commit();

    // ---- iPadOS's own way where it is to stay
    Fresh([SBFloatingDockView class], 1194, 6, 3); gLaunchpadLeft = NO; Commit(); shut = Now(); Open(); State open = Now();
    ok(open.m.libraryIcon.size.width == 0 && open.m.platter.size.width < shut.m.platter.size.width - 40, @"*Next to Finder off: the icon at the Dock's end leaves it as iPadOS has it");
    Close(); gLaunchpadLeft = YES;
    Fresh([SBFloatingDockView class], 1194, 6, 3); shut = Now(); gCtl.enabled = NO; gDock.accessoryIconView = nil; gDock.accessoryIconViewVisible = NO; Commit(); State none = Now();
    ok(none.m.libraryIcon.size.width == 0 && none.m.platter.size.width < shut.m.platter.size.width - 40, @"*Show App Library in Dock off: no empty place next to Finder");
    Fresh([SBFloatingDockView class], 1194, 6, 3); Open(); gCtl.enabled = NO; Commit(); State off = Now();
    ok(Near(&off, &none, NO), @"*... switched off while it is open, its icon view still there: no empty place either");
    Fresh([SBFloatingDockView class], 1194, 6, 3); gDock.accessoryIconViewVisible = NO; Commit(); State other = Now();
    ok(Near(&other, &none, NO), @"*the icon hidden with the library closed (none known): as iPadOS gives it, no empty place");
    Fresh([SBFloatingDockView class], 1194, 6, 3); Open(); Close(); gDock.accessoryIconViewVisible = NO; Commit(); other = Now();
    ok(Near(&other, &none, NO), @"*... nor after the library was open once");
    Fresh([SBFloatingDockView class], 1194, 6, 3); Open(); gLaunchpadLeft = NO; Commit(); gLaunchpadLeft = YES; gCtl.presenting = NO; Commit(); other = Now();
    ok(Near(&other, &none, NO), @"*Next to Finder switched off in between: the place is not held any more");
    ok(gAsked == 0, [NSString stringWithFormat:@"*the Dock's view says yes for its own numbers only (%d times elsewhere)", gAsked]);

    // two Docks: another display's library is open, this one's Dock is not asked
    Fresh([SBFloatingDockView class], 1194, 6, 3); SBFloatingDockView *first = gDock; KController *firstCtl = gCtl; Open(); State firstOpen = Now();
    gDock = nil; Fresh([SBFloatingDockView class], 1366, 4, 2); gDock.accessoryIconViewVisible = NO; Commit();
    ok(gDock.last.libraryIcon.size.width == 0, @"*two displays: the library open on one keeps no place in the other's Dock");
    gDock = first; gCtl = firstCtl; Commit(); State again = Now(); ok(Near(&firstOpen, &again, YES), @"*... and its own Dock's place stays");

    // ---- anything not as read
    class_addMethod([KOddDockView class], @selector(isAccessoryIconViewVisible), imp_implementationWithBlock(^double(id s) { gOdd++; return 0; }), "d16@0:8");
    Fresh([KOddDockView class], 1194, 6, 3); Open(); other = Now();
    ok(Near(&other, &none, NO) && gOdd == 0, @"*a getter of another shape: not called, as iPadOS gives it");
    ok(gHooks <= 1, [NSString stringWithFormat:@"*one hook, put in once (%d)", gHooks]);
    printf("%d checks, %d failed\n", gChecks, gFails);
    return gFails ? 1 : 0;
} }
