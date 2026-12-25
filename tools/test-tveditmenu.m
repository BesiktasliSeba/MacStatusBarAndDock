// test-tveditmenu.m -- the Edit menu of a display's own bar (statusbar/MSBDAppMenusHost.x DMOpenEditMenu, cut out as it is) in a small world: an iPad with
// an app in front, a display with our desktop. Whose rows the menu has, and what a pick reaches.
#import <Foundation/Foundation.h>
#include <stdbool.h>
#include "EditMenuRule.h"
#include "AppBridgeRoute.h"
#define MSBD_EXT15 1
#define MSBD_MENU_BAR_SHARED

@interface UIButton : NSObject @property (nonatomic) BOOL tv; @end
@implementation UIButton @end
@interface UIPasteboard : NSObject @property (nonatomic) NSInteger numberOfItems; @property (nonatomic, copy) NSArray *items; + (instancetype)generalPasteboard; @end
@implementation UIPasteboard + (instancetype)generalPasteboard { static UIPasteboard *p; if (!p) { p = [UIPasteboard new]; p.numberOfItems = 1; } return p; } @end
@interface SBApplication : NSObject @property (nonatomic, copy) NSString *bundleIdentifier; @end
@implementation SBApplication @end
@interface DMNativeWindow : NSObject @property (nonatomic, copy) NSString *name; @end
@implementation DMNativeWindow @end
@interface DMFinderWindow : DMNativeWindow @end
@implementation DMFinderWindow @end
@interface DMRow : NSObject
@property (nonatomic, copy) NSString *title, *hint; @property (nonatomic) BOOL enabled; @property (nonatomic, copy) dispatch_block_t handler;
- (instancetype)initWithTitle:(NSString *)t enabled:(BOOL)e handler:(dispatch_block_t)h;
@end
@implementation DMRow
- (instancetype)initWithTitle:(NSString *)t enabled:(BOOL)e handler:(dispatch_block_t)h { if ((self = [super init])) { _title = [t copy]; _enabled = e; _handler = [h copy]; } return self; }
@end

// the world
static BOOL gDesk, gOS15, gTVOther; static DMNativeWindow *gIPadOwn, *gTVOwn; static SBApplication *gFront, *gTVApp; static NSString *gKey;
static NSMutableArray<NSString *> *gSent; static NSString *gMenu; static NSArray *gRows;
#define DM_DISPDESK gDesk
#define DM_EXT15 gOS15
static const void *kEditLabelKey = "l", *kEditPillKey = "p";
static NSString *gDMRowsBarKey; static BOOL gDMRowsBarStuck; static id gOverlay, gDMEditLiveOverlay; static NSString *gDMEditLiveBundle; static uint32_t gDMEditLiveSeq; static int gDMEditLivePid; static BOOL gDMEditLiveHasClip, gDMEditLiveStuck; static NSPointerArray *gDMEditLiveRows;
static void DMLog(NSString *s) { (void)s; }
static DMRow *DMShortcutRow(NSString *t, NSString *h, BOOL e, uint32_t u, BOOL s) { (void)t; (void)h; (void)e; (void)u; (void)s; return nil; }
static BOOL DMTitleTapWithMenuOpen(UIButton *b) { (void)b; return NO; }
static id DMExternalScreenOf(UIButton *b) { return b.tv && !gOS15 ? @"tv" : nil; }
static BOOL MSBExt15IsTVView(UIButton *b) { return b.tv; }
static BOOL MSBDDeskIsView(UIButton *b) { return b.tv; }
static DMNativeWindow *DMNativeActiveApp(void) { return gIPadOwn; }
static DMNativeWindow *MSBDDisplayWinActiveNow(void) { return gTVOwn; }
static void DMOpenFinderEditMenu(UIButton *b, DMFinderWindow *f) { (void)b; gMenu = [@"Finder's: " stringByAppendingString:f.name]; }
static void DMOpenNativeEditMenu(UIButton *b, DMNativeWindow *w, BOOL c) { (void)b; (void)c; gMenu = [@"our window's: " stringByAppendingString:w.name]; }
static BOOL DMBarFrontTV(void) { return gDesk || gTVApp; }
static SBApplication *DMBarFrontOfTitle(UIButton *b, NSString **key, BOOL *other) {   // (MSBDDisplayRegistry.m: our desktop in use on the display: no app, and "not another bar")
    *key = nil; *other = NO;
    if (!b.tv) return gIPadOwn ? nil : gFront;
    if (gTVApp) { *other = gTVOther; if (gTVOther) *key = gKey; }
    return gTVApp;
}
static SBApplication *DMActiveApp(void) { return gFront; }   // (Stage Manager's front window, whatever is in use on the display)
static int DMAMPid(SBApplication *a) { return a ? 42 : 0; }
static BOOL DMEditQueryAppOnDemand(NSString *b, int p, uint32_t *s, uint32_t *m) { (void)b; (void)p; *s = 1; *m = 0xffff; return YES; }
static BOOL DMEditLastFor(NSString *b, int p, uint32_t *m) { (void)b; (void)p; (void)m; return NO; }
static dispatch_block_t DMCloseThen(dispatch_block_t b) { return b; }
static void DMEditDispatchAppAction(NSString *b, NSString *key, unsigned long ch, NSData *t) { (void)t; [gSent addObject:[NSString stringWithFormat:@"%@ %lu%@", b ?: @"nobody", ch, key ? [@" key " stringByAppendingString:key] : @""]]; }
static void DMEditDispatchAppPaste(NSString *b, NSString *key) { (void)key; [gSent addObject:[NSString stringWithFormat:@"%@ paste", b ?: @"nobody"]]; }
static NSString *DMClipboardSummary(void) { return @"1 item"; }
static NSArray *DMAMEditExtras(NSString *b) { NSString *c = [b copy]; return b ? @[[[DMRow alloc] initWithTitle:@"Find Next" enabled:YES handler:^{ [gSent addObject:[c stringByAppendingString:@" extra"]]; }]] : nil; }
static void DMAMAsk(NSString *b, BOOL now) { (void)b; (void)now; }
static void DMPresentMenu(UIButton *b, const void *l, const void *p, NSArray *items) { (void)b; (void)l; (void)p; gMenu = @"an app's"; gRows = items; }

#include "editmenu-real.inc"

static int gFail;
static void Check(BOOL ok, NSString *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); if (!ok) gFail++; }
static SBApplication *App(NSString *b) { SBApplication *a = [SBApplication new]; a.bundleIdentifier = b; return a; }
static DMNativeWindow *Win(Class c, NSString *n) { DMNativeWindow *w = [c new]; w.name = n; return w; }
static NSString *Run(BOOL tv) {   // opens the menu, picks every row that can be picked but Clear Clipboard: who got something
    UIButton *b = [UIButton new]; b.tv = tv; gMenu = nil; gRows = nil; gSent = [NSMutableArray array];
    DMOpenEditMenu(b);
    for (DMRow *r in gRows) if ([r isKindOfClass:[DMRow class]] && r.enabled && r.handler && ![r.title isEqualToString:@"Clear Clipboard"]) r.handler();
    NSMutableOrderedSet *who = [NSMutableOrderedSet orderedSet]; for (NSString *s in gSent) [who addObject:[s componentsSeparatedByString:@" "].firstObject];
    return [NSString stringWithFormat:@"%@ -> %@", gMenu, who.count ? [who.array componentsJoinedByString:@", "] : @"nobody"];
}
static void Row(BOOL tv, NSString *want, NSString *what) { NSString *got = Run(tv); Check([got isEqualToString:want], [NSString stringWithFormat:@"%@: %@%@", what, got, [got isEqualToString:want] ? @"" : [NSString stringWithFormat:@" (wanted %@)", want]]); }

int main(void) {
    @autoreleasepool {
        gFront = App(@"notes"); gDesk = YES;
        for (int os15 = 0; os15 < 2; os15++) {
            gOS15 = os15; NSString *v = os15 ? @"iPadOS 15" : @"iPadOS 16 to 18";
            gTVApp = nil; gTVOther = NO; gIPadOwn = nil;
            gTVOwn = Win([DMNativeWindow class], @"TextEdit there"); Row(YES, @"our window's: TextEdit there -> nobody", [v stringByAppendingString:@", TextEdit in use on the display, a note open on the iPad, the display's Edit"]);
            gTVOwn = Win([DMFinderWindow class], @"Finder there"); Row(YES, @"Finder's: Finder there -> nobody", [v stringByAppendingString:@", Finder in use there"]);
            gTVOwn = nil; Row(YES, @"an app's -> nobody", [v stringByAppendingString:@", only our desktop in use there: every row grey"]);
            gIPadOwn = Win([DMNativeWindow class], @"TextEdit here"); Row(YES, @"an app's -> nobody", [v stringByAppendingString:@", and TextEdit open on the iPad: not the iPad's either"]);
            Row(NO, @"our window's: TextEdit here -> nobody", [v stringByAppendingString:@", the iPad's own bar then: the iPad's window"]);
            gTVOwn = Win([DMNativeWindow class], @"TextEdit there"); gIPadOwn = nil; Row(NO, @"an app's -> notes", [v stringByAppendingString:@", the iPad's bar with TextEdit in use on the display: the iPad's app"]);
            gTVOwn = nil; gTVApp = App(@"mail"); if (os15) gFront = App(@"notes"); else gFront = gTVApp;
            Row(YES, @"an app's -> mail", [v stringByAppendingString:@", an app in use on the display: its rows, as before"]);
            gFront = App(@"notes"); if (!os15) { gTVOther = YES; gKey = @"mail|1"; Row(YES, @"an app's -> mail", [v stringByAppendingString:@", an app there, the iPad in use: that app's, by its window"]); Check([gSent.firstObject hasSuffix:@"key mail|1"], @"  ... made the active one first"); }
        }
        gOS15 = NO; gDesk = NO; gTVApp = nil; gTVOwn = nil; gIPadOwn = nil; Row(NO, @"an app's -> notes", @"no display: the iPad's app, as before");
    }
    printf(gFail ? "test-tveditmenu: %d FAILED\n" : "test-tveditmenu: all pass\n", gFail);
    return gFail ? 1 : 0;
}
