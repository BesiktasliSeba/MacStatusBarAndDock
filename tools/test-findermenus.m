// test-findermenus.m -- Direct-linked Mac Catalyst test of the menu bar's Finder menus (Wave 1 M11 MSBDNativeWindowFinder.o).
#import "MSBDNativeTestStubs.h"
#import <objc/runtime.h>
#include "../common/FinderSort.h"
#include "../common/ShownWords.h"   // (the Go menu leaves out two places by their ids)

static NSMutableArray<NSString *> *gKLog;
static void KLog(NSString *s) { [gKLog addObject:s ?: @""]; }
#undef DMLog
#define DMLog(...) KLog(__VA_ARGS__)
#undef DM_FEATURE_MARK
#define DM_FEATURE_MARK(name)

static dispatch_block_t DMCloseThen(dispatch_block_t action) { return action; }
static BOOL DMTitleTapWithMenuOpen(UIButton *btn) { (void)btn; return NO; }
static const void *kFileLabelKey = &kFileLabelKey, *kFilePillKey = &kFilePillKey, *kViewLabelKey = &kViewLabelKey, *kViewPillKey = &kViewPillKey,
                  *kEditLabelKey = &kEditLabelKey, *kEditPillKey = &kEditPillKey, *kGoLabelKey = &kGoLabelKey, *kGoPillKey = &kGoPillKey;
static NSArray *gKMenu;
static void DMPresentMenu(UIButton *btn, const void *labelKey, const void *pillKey, NSArray *items) { (void)btn; (void)labelKey; (void)pillKey; gKMenu = items; }

static NSMutableArray<NSMutableString *> *gKDone;
#define gNativeWindows (*MSBDNativeWindowsPtr())
#define gNativeActive (*MSBDNativeActivePtr())
#define gNativeLayer (*MSBDNativeLayerPtr())
#define gFinderClipboard (*MSBDFinderClipboardPtr())
#define gFinderOn (*MSBDFinderOnPtr())

static void KLayerLevel(void) { BOOL any = NO; for (DMNativeWindow *w in gNativeWindows) if (!w.hidden) any = YES; gNativeLayer.hidden = !any; }
static void KSetActive(DMNativeWindow *w) {
    gNativeActive = w;
    if (w) { [gNativeWindows removeObjectIdenticalTo:w]; [gNativeWindows addObject:w]; }
    KLayerLevel();
}

static void KSwizShow(DMNativeWindow *self, SEL _cmd) {
    (void)_cmd;
    if (![gNativeWindows containsObject:self]) [gNativeWindows addObject:self];
    self.hidden = NO;
    KSetActive(self);
}
static void KSwizActivate(DMNativeWindow *self, SEL _cmd) { (void)_cmd; KSetActive(self); }
static void KSwizMinimize(DMNativeWindow *self, SEL _cmd) {
    (void)_cmd;
    self.hidden = YES;
    DMNativeWindow *next = nil;
    for (DMNativeWindow *w in gNativeWindows) if (!w.hidden) next = w;
    KSetActive(next);
}
static void KSwizClose(DMNativeWindow *self, SEL _cmd) {
    (void)_cmd;
    [gKDone addObject:[NSMutableString stringWithFormat:@"%@ close", self.title]];
    [gNativeWindows removeObjectIdenticalTo:self];
    DMNativeWindow *next = gNativeWindows.lastObject;
    KSetActive(next && !next.hidden ? next : nil);
}

@interface DMActivityMonitorWindow : DMNativeWindow @end
@implementation DMActivityMonitorWindow @end
@interface DMDispSettingsWindow : DMNativeWindow @end
@implementation DMDispSettingsWindow @end
@interface KDesktop : NSObject @end
@implementation KDesktop @end

@interface KTestFinderWindow : DMFinderWindow
@property (nonatomic, assign) BOOL selected;
@end
@implementation KTestFinderWindow
- (void)did:(NSString *)what { [gKDone addObject:[NSMutableString stringWithFormat:@"%@ %@", self.title, what]]; }
- (DMFinderItem *)dm_selectedItem { return self.selected ? [DMFinderItem new] : nil; }
- (NSArray<DMFinderItem *> *)dm_selectedItems { return self.selected ? @[[DMFinderItem new]] : @[]; }
- (BOOL)dm_canChangeSelection { return YES; }
- (BOOL)dm_canWriteHere { return YES; }
- (void)dm_newFolder { [self did:@"new folder"]; }
- (void)dm_newTextFile { [self did:@"new text file"]; }
- (void)dm_openSelected { [self did:@"open"]; }
- (void)dm_quickLookSelected { [self did:@"quick look"]; }
- (void)dm_infoSelected { [self did:@"get info"]; }
- (void)dm_renameSelected { [self did:@"rename"]; }
- (void)dm_duplicateSelected { [self did:@"duplicate"]; }
- (void)dm_trashSelected { [self did:@"trash"]; }
- (void)dm_setIcons:(BOOL)icons { [self did:icons ? @"icons" : @"list"]; }
- (MSBDSortChoice)dm_sort { return kMSBDSortDefault; }
- (void)dm_sortBy:(int)key { [self did:[NSString stringWithFormat:@"sort %d", key]]; }
- (BOOL)dm_showsHidden { return NO; }
- (void)dm_toggleHidden { [self did:@"hidden files"]; }
- (NSString *)dm_undoTitle { return @"Undo"; }
- (BOOL)dm_canUndo { return NO; }
- (void)dm_undo { [self did:@"undo"]; }
- (void)dm_keyCopy:(id)s { (void)s; [self did:@"copy"]; }
- (void)dm_keyPaste:(id)s { (void)s; [self did:@"paste"]; }
- (void)dm_keyFind:(id)s { (void)s; [self did:@"find"]; }
- (void)goBack { [self did:@"back"]; }
- (void)goForward { [self did:@"forward"]; }
- (void)goUp { [self did:@"up"]; }
- (void)dm_goToFolder { [self did:@"go to folder"]; }
@end

static NSArray<NSDictionary *> *KDriveTargets(DMFinderWindow *f) {
    return [f.path hasPrefix:@"/var/mobile/Library/LiveFiles/"] ? @[@{@"t": @"USB", @"p": f.path}] : @[];
}
static void KDriveEjectWin(DMFinderWindow *f) {
    [gKDone addObject:[NSMutableString stringWithFormat:@"%@ eject", f.title]];
}

// Monolith shims used by StatusBar.x's menu builders
static inline DMNativeWindow *DMNativeActiveApp(void) { return MSBDNativeActiveApp(); }
static inline DMFinderWindow *DMFinderFront(void) { return MSBDFinderFront(); }
static inline BOOL DMFinderNamedInBar(void) { return MSBDFinderNamedInBar(); }
static inline BOOL DMFinderMenuCanAct(DMFinderWindow *f) { return MSBDFinderMenuCanAct(f); }
static inline DMFinderWindow *DMFinderMenuWindow(void) { return MSBDFinderMenuWindow(); }
static inline NSArray *DMDriveEjectMenuWith(NSArray *items, DMFinderWindow *f) { return MSBDDriveEjectMenuWith(items, f); }

static BOOL DMFinderInOwnTrash(NSString *p) { (void)p; return NO; }
static void DMFinderOpen(NSString *path, BOOL newWindow) { [gKDone addObject:[NSMutableString stringWithFormat:@"finder open %@%@", path ?: @"(home)", newWindow ? @" new" : @""]]; }
static NSArray<NSDictionary *> *DMFinderSidebar(void) { return @[@{@"rows": @[@{@"t": @"Documents", @"p": @"/var/mobile/Documents"}, @{@"t": @"Trash", @"p": @"/var/mobile/.Trash"}]}]; }
static void DMOpenURL(NSString *url, NSString *tag) { (void)url; (void)tag; }
static void DMActivityMonitorOpen(void) {}
static void MSBDActivityMonitorOpen(void) { DMActivityMonitorOpen(); }
static NSArray<NSString *> *DMGoAppBundleIDs(void) { return @[]; }
#define kDMTerminalToken @"@terminal"
#define kDMTerminalApps (@[@"ws.hbang.Terminal"])
#define kDMReynardBundle @"com.minh-ton.Reynard"
#define kDMReynardPage @"https://example.invalid/reynard"
static BOOL DMAppInstalled(NSString *b) { (void)b; return NO; }
static NSSet<NSString *> *MSBDSystemHiddenApps(void) { return NSSet.set; }   // (common/HiddenApps.h, checked by test-hiddenapps)
static id DMProxyForBundle(NSString *b) { (void)b; return nil; }
static id DMCall(id o, NSString *n) { (void)o; (void)n; return nil; }
static void DMOpenApp(NSString *b) { (void)b; }
static void DMOpenStatusBarSettings(uint32_t t) { (void)t; }
static UIScreen *DMExternalScreenOf(UIView *v) { (void)v; return nil; }

#include "fm-sbx.inc"

static int gFails = 0;
static void check(BOOL ok, NSString *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); if (!ok) gFails++; }
static void reset(void) {
    for (DMNativeWindow *w in [gNativeWindows copy]) [gNativeWindows removeObjectIdenticalTo:w];
    gNativeActive = nil; gNativeLayer.hidden = YES;
    [gKDone removeAllObjects]; [gKLog removeAllObjects]; gKMenu = nil;
}
static KTestFinderWindow *finder(NSString *title, NSString *path, BOOL selected) {
    KTestFinderWindow *f = [[KTestFinderWindow alloc] initWithFrame:CGRectMake(0, 0, 400, 300)];
    f.title = title; f.appName = @"Finder"; f.path = path; f.selected = selected;
    [f show];
    return f;
}
static DMNativeWindow *other(Class c, NSString *name) {
    DMNativeWindow *w = [[c alloc] initWithFrame:CGRectMake(0, 0, 400, 300)];
    w.title = name; w.appName = name;
    [w show];
    return w;
}
static DMRow *row(NSString *title) { for (id r in gKMenu) if ([r isKindOfClass:[DMRow class]] && [((DMRow *)r).label.text isEqualToString:title]) return r; return nil; }
static BOOL fire(NSString *title) { DMRow *r = row(title); if (!r || !r.enabled || !r.handler) return NO; r.handler(); return YES; }
static NSString *done(void) { return [gKDone componentsJoinedByString:@", "]; }
static UIButton *btn(void) { return [UIButton new]; }

int main(void) {
    @autoreleasepool {
        method_setImplementation(class_getInstanceMethod([DMNativeWindow class], @selector(show)), (IMP)KSwizShow);
        method_setImplementation(class_getInstanceMethod([DMNativeWindow class], @selector(activate)), (IMP)KSwizActivate);
        method_setImplementation(class_getInstanceMethod([DMNativeWindow class], @selector(minimize)), (IMP)KSwizMinimize);
        method_setImplementation(class_getInstanceMethod([DMNativeWindow class], @selector(close)), (IMP)KSwizClose);

        gKLog = [NSMutableArray array]; gKDone = [NSMutableArray array];
        gMSBDStubLogHook = KLog;
        gMSBDTestDriveCanEject = 1;
        gMSBDTestDriveTargetsFn = KDriveTargets;
        gMSBDTestDriveEjectWinFn = KDriveEjectWin;
        gFinderOn = YES;
        gNativeWindows = [NSMutableArray array];
        gFinderClipboard = [NSMutableArray array];
        gNativeLayer = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 100, 100)]; gNativeLayer.hidden = YES;

        reset();
        KTestFinderWindow *F = finder(@"Docs", @"/var/mobile/Documents", YES);
        other([DMTextWindow class], @"TextEdit");
        check(!KFinderTitles(40), @"TextEdit active over a Finder window: no File or View in the bar (Finder's titles)");
        DMOpenGoMenu(btn());
        check(!row(@"Back") && !row(@"Go to Folder…") && row(@"Documents") && row(@"Battery"), @"  ... its Go menu has no Back, Forward, Enclosing Folder or Go to Folder (the places and the rest stay)");
        DMOpenFinderFileMenu(btn());
        fire(@"Close Window"); fire(@"Move to Trash");
        check([gNativeWindows containsObject:F] && gKDone.count == 0, [NSString stringWithFormat:@"  ... no File row acts on the Finder window behind (asked: %@)", done()]);
        check(row(@"New Finder Window").enabled && !row(@"Close Window").enabled && !row(@"Move to Trash").enabled, @"  ... File's rows for a window are greyed, New Finder Window stays");

        reset();
        F = finder(@"Docs", @"/var/mobile/Documents", YES);
        DMNativeWindow *T = other([DMTextWindow class], @"TextEdit");
        [F activate]; [F minimize];
        check(gNativeActive == T && F.hidden, @"(set-up) the Finder window minimized, TextEdit active");
        check(!KFinderTitles(40), @"TextEdit active, the Finder window minimized: no File or View");
        DMOpenGoMenu(btn()); fire(@"Back"); fire(@"Go to Folder…");
        DMOpenFinderFileMenu(btn()); fire(@"Close Window");
        DMOpenFinderViewMenu(btn()); fire(@"as List");
        check(gKDone.count == 0 && [gNativeWindows containsObject:F], [NSString stringWithFormat:@"  ... Go, File and View never act on the minimized window (asked: %@)", done()]);

        reset();
        other([DMActivityMonitorWindow class], @"Activity Monitor");
        check(!KFinderTitles(40), @"Activity Monitor active: no File or View");
        DMOpenGoMenu(btn());
        check(!row(@"Back") && !row(@"Enclosing Folder") && row(@"Activity Monitor"), @"  ... no Finder rows in Go (before: enabled and doing nothing)");

        reset();
        F = finder(@"Docs", @"/var/mobile/Documents", YES);
        other([DMDispSettingsWindow class], @"Display Settings");
        check(!KFinderTitles(40), @"Display Settings active over a Finder window: no File or View");
        DMOpenGoMenu(btn()); fire(@"Back");
        check(!row(@"Back") && gKDone.count == 0, @"  ... no Finder rows in Go");

        reset();
        KTestFinderWindow *F1 = finder(@"One", @"/var/mobile/Documents", YES);
        F = finder(@"Two", @"/var/mobile/Library/LiveFiles/com.apple.filesystems.userfsd/USB", YES);
        check(KFinderTitles(40) && !KFinderTitles(0), @"a Finder window active: File and View shown (none when the app title had no room)");
        DMOpenFinderFileMenu(btn()); fire(@"Move to Trash"); fire(@"Eject “USB”");
        DMOpenFinderViewMenu(btn()); fire(@"as List");
        DMOpenGoMenu(btn()); fire(@"Back");
        DMOpenFinderEditMenu(btn(), F); fire(@"Copy");
        check([done() isEqualToString:@"Two trash, Two eject, Two list, Two back, Two copy"], [NSString stringWithFormat:@"  ... File, File > Eject, View, Go and Edit act on the active window, not the one behind (asked: %@)", done()]);
        [gKDone removeAllObjects];
        DMOpenFinderFileMenu(btn()); fire(@"Close Window");
        check([done() isEqualToString:@"Two close"] && [gNativeWindows containsObject:F1] && gNativeActive == F1, @"  ... File > Close Window closes the active window; the one behind becomes active");

        reset();
        F = finder(@"Docs", @"/var/mobile/Documents", YES);
        DMQuickLookWindow *Q = [[DMQuickLookWindow alloc] initWithFrame:CGRectMake(0, 0, 400, 300)]; Q.title = @"a.png"; Q.appName = @"Finder"; Q.browser = F; [Q show];
        check(KFinderTitles(40), @"Quick Look from a Finder window: File and View stay (Finder's Quick Look)");
        DMOpenFinderFileMenu(btn()); fire(@"Move to Trash");
        DMOpenGoMenu(btn()); fire(@"Enclosing Folder");
        check([done() isEqualToString:@"Docs trash, Docs up"], [NSString stringWithFormat:@"  ... File and Go act on the Finder window it was opened from (asked: %@)", done()]);

        [gKDone removeAllObjects];
        [F activate]; [F minimize];
        check(gNativeActive == Q && F.hidden, @"(set-up) the Finder window minimized, its Quick Look active");
        DMOpenFinderFileMenu(btn()); fire(@"Close Window");
        DMOpenGoMenu(btn()); fire(@"Back");
        check(gKDone.count == 0 && [gNativeWindows containsObject:F] && row(@"Back") && !row(@"Back").enabled,
              [NSString stringWithFormat:@"  ... File > Close Window and Go > Back never act on the minimized window, Go's Finder rows greyed (asked: %@)", done()]);

        reset();
        F = finder(@"Docs", @"/var/mobile/Documents", YES); [F minimize];
        KDesktop *desk = [KDesktop new];
        Q = [[DMQuickLookWindow alloc] initWithFrame:CGRectMake(0, 0, 400, 300)]; Q.title = @"b.pdf"; Q.appName = @"Finder"; Q.browser = (id)desk; [Q show];
        check(KFinderTitles(40), @"Quick Look from the desktop: File and View stay");
        DMOpenFinderFileMenu(btn()); fire(@"Close Window"); fire(@"Move to Trash");
        BOOL fileOK = row(@"New Finder Window").enabled && !row(@"Close Window").enabled;
        DMOpenFinderViewMenu(btn()); fire(@"as Icons");
        check(gKDone.count == 0 && fileOK, [NSString stringWithFormat:@"  ... no row acts on the minimized Finder window; New Finder Window stays (asked: %@)", done()]);

        reset();
        F1 = finder(@"One", @"/var/mobile/Documents", YES);
        F = finder(@"Two", @"/var/mobile/Library/LiveFiles/com.apple.filesystems.userfsd/USB", YES);
        DMOpenFinderFileMenu(btn());
        DMRow *trash = row(@"Move to Trash"), *eject = row(@"Eject “USB”");
        [gNativeWindows removeObjectIdenticalTo:F]; KSetActive(F1);
        if (trash.enabled) trash.handler();
        if (eject.enabled) eject.handler();
        check(gKDone.count == 0, [NSString stringWithFormat:@"File menu opened for a window closed before the row fired: Move to Trash and Eject do nothing (asked: %@)", done()]);
        check([[gKLog componentsJoinedByString:@"\n"] containsString:@"[finder] Move to Trash: its Finder window was closed or minimized meanwhile, nothing done"], @"  ... and the log says so");
        reset();
        F1 = finder(@"One", @"/var/mobile/Documents", YES);
        F = finder(@"Two", @"/var/mobile/Documents/Two", YES);
        DMOpenGoMenu(btn());
        DMRow *back = row(@"Back");
        [F minimize];
        if (back.enabled) back.handler();
        check(gKDone.count == 0, [NSString stringWithFormat:@"Go menu opened for a window minimized before Back fired: nothing (asked: %@)", done()]);

        reset();
        F = finder(@"Docs", @"/var/mobile/Documents", YES);
        KSetActive(nil);
        check(!KFinderTitles(40), @"no native window active: no File or View");
        DMOpenGoMenu(btn());
        check(!row(@"Back") && row(@"Documents"), @"  ... no Finder rows in Go, the places stay");
        fire(@"Documents");
        check([done() isEqualToString:@"finder open /var/mobile/Documents"], @"  ... Go > Documents opens in Finder, as before");
    }
    return gFails;
}
