// test-findersecondary.m -- Direct-linked Mac Catalyst test of secondary click in Finder windows (Wave 1 M11 MSBDNativeWindowFinder.o).
#import "MSBDNativeTestStubs.h"
#import <objc/runtime.h>
#import <objc/message.h>
#include <unistd.h>
#include <signal.h>
#include <execinfo.h>

static int gKFails, gKPasses, gKSkips;
static const char *gKStep = "start";
#define KSTEP(s) (gKStep = (s))
static void KCheck(BOOL ok, NSString *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); if (ok) gKPasses++; else gKFails++; }
static void KSkip(NSString *what) { printf("SKIP  %s\n", what.UTF8String); gKSkips++; }

static NSMutableArray<NSString *> *gKLog;
static void KLog(NSString *s) { [gKLog addObject:s ?: @""]; }

static NSString *const kKDrive = @"/private/var/mnt/NO NAME";
static NSMutableArray<NSDictionary *> *gKShown;
static void KShowMenuHook(UIMenu *menu, CGPoint screenPoint) {
    [gKShown addObject:@{ @"m": menu ?: [NSNull null], @"p": [NSValue valueWithCGPoint:screenPoint] }];
}
static void KTitles(UIMenuElement *e, NSMutableArray<NSString *> *out) {
    if ([e isKindOfClass:[UIMenu class]]) { UIMenu *m = (UIMenu *)e; if (m.title.length) [out addObject:m.title]; for (UIMenuElement *c in m.children) KTitles(c, out); }
    else if ([e isKindOfClass:[UIAction class]]) [out addObject:e.title ?: @""];
}

#define gNativeLayer (*MSBDNativeLayerPtr())

@interface KList : UIView @property (nonatomic) NSInteger kRows; - (NSIndexPath *)indexPathForRowAtPoint:(CGPoint)p; @end
@implementation KList
- (void)reloadData {}
- (NSIndexPath *)indexPathForRowAtPoint:(CGPoint)p { NSInteger r = (NSInteger)floor(p.y / 40.0); return p.y >= 0 && r < _kRows ? [NSIndexPath indexPathForRow:r inSection:0] : nil; }
- (NSInteger)numberOfRowsInSection:(NSInteger)s { (void)s; return _kRows; }
- (void)selectRowAtIndexPath:(NSIndexPath *)ip animated:(BOOL)a scrollPosition:(UITableViewScrollPosition)sp { (void)ip; (void)a; (void)sp; }
- (void)deselectRowAtIndexPath:(NSIndexPath *)ip animated:(BOOL)a { (void)ip; (void)a; }
@end
@interface KGrid : UIView @property (nonatomic) NSInteger kItems; - (NSIndexPath *)indexPathForItemAtPoint:(CGPoint)p; @end
@implementation KGrid
- (void)reloadData {}
- (NSIndexPath *)indexPathForItemAtPoint:(CGPoint)p {
    if (p.x < 0 || p.y < 0 || p.x >= 400) return nil;
    NSInteger i = (NSInteger)floor(p.y / 100.0) * 4 + (NSInteger)floor(p.x / 100.0);
    return i < _kItems ? [NSIndexPath indexPathForItem:i inSection:0] : nil;
}
- (NSInteger)numberOfItemsInSection:(NSInteger)s { (void)s; return _kItems; }
- (void)selectItemAtIndexPath:(NSIndexPath *)ip animated:(BOOL)a scrollPosition:(UICollectionViewScrollPosition)sp { (void)ip; (void)a; (void)sp; }
- (void)deselectItemAtIndexPath:(NSIndexPath *)ip animated:(BOOL)a { (void)ip; (void)a; }
@end
@interface KSide : UIView @property (nonatomic) NSInteger kRows; - (NSIndexPath *)indexPathForRowAtPoint:(CGPoint)p; @end
@implementation KSide
- (void)reloadData {}
- (NSIndexPath *)indexPathForRowAtPoint:(CGPoint)p { NSInteger r = (NSInteger)floor(p.y / 30.0); return p.y >= 0 && r < _kRows ? [NSIndexPath indexPathForRow:r inSection:0] : nil; }
- (NSInteger)numberOfRowsInSection:(NSInteger)s { (void)s; return _kRows; }
- (void)selectRowAtIndexPath:(NSIndexPath *)ip animated:(BOOL)a scrollPosition:(UITableViewScrollPosition)sp { (void)ip; (void)a; (void)sp; }
- (void)deselectRowAtIndexPath:(NSIndexPath *)ip animated:(BOOL)a { (void)ip; (void)a; }
@end

static void KSwizEndRename(DMFinderWindow *self, SEL _cmd, BOOL keep) {
    (void)_cmd;
    UITextField *rf = [self msbd_testRenameField];
    if (!rf) return;
    KLog(keep ? @"rename ended, name kept" : @"rename ended");
    [rf removeFromSuperview];
    [self msbd_setTestRenameField:nil];
}
static UITargetedPreview *KSwizPreview(DMFinderWindow *self, SEL _cmd, UIContextMenuInteraction *i, UIContextMenuConfiguration *c) {
    (void)self; (void)_cmd; (void)i; (void)c;
    return nil;
}
static DMFinderItem *KItemForHook(NSString *path) {
    DMFinderItem *it = [DMFinderItem new]; it.path = path; it.name = path.lastPathComponent; it.dir = YES; return it;
}

@interface KTouch : UITouch
@property (nonatomic) UITouchPhase kPhase; @property (nonatomic, weak) UIWindow *kWindow; @property (nonatomic, weak) UIView *kView; @property (nonatomic) CGPoint kAt;
@end
@implementation KTouch
- (UITouchPhase)phase { return _kPhase; } - (UIWindow *)window { return _kWindow; } - (UIView *)view { return _kView; } - (UITouchType)type { return UITouchTypeDirect; }
- (CGPoint)locationInView:(UIView *)v { return v ? [_kWindow convertPoint:_kAt toView:v] : _kAt; }
@end
@interface KEvent : UIEvent @property (nonatomic) NSInteger kButtons; @property (nonatomic, copy) NSSet<UITouch *> *kTouches; @end
@implementation KEvent
- (UIEventButtonMask)buttonMask { return (UIEventButtonMask)_kButtons; } - (NSSet<UITouch *> *)allTouches { return _kTouches; } - (UIEventType)type { return UIEventTypeTouches; }
@end

static DMFinderWindow *gW;
static UIWindow *gKOther;
static UIContextMenuInteraction *KMenuOf(UIView *v) { for (id<UIInteraction> i in v.interactions) if ([(NSObject *)i isKindOfClass:[UIContextMenuInteraction class]]) return (UIContextMenuInteraction *)i; return nil; }
static void KSpin(void) { [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]]; }
static KTouch *KTouchAt(UIView *in, CGPoint p, UIWindow *win, UIView *hit) {
    KTouch *t = [KTouch new];
    t.kPhase = UITouchPhaseBegan; t.kWindow = win ?: gNativeLayer; t.kView = hit ?: in; t.kAt = [in convertPoint:p toView:nil];
    return t;
}
static void KPress(KTouch *t, NSInteger buttons, NSArray<UITouch *> *also, UIView *askedBy, UIContextMenuConfiguration **config) {
    const char *was = gKStep;
    KSTEP("a press: its event"); KEvent *e = [KEvent new]; e.kButtons = buttons;
    NSMutableSet *all = [NSMutableSet setWithObject:t]; if (also) [all addObjectsFromArray:also]; e.kTouches = all;
    KSTEP("a press: the press note"); MSBDNativeNotePress(e);
    KSTEP("a press: UIKit's ask"); UIContextMenuInteraction *cmi = KMenuOf(askedBy);
    UIContextMenuConfiguration *c = cmi ? [gW contextMenuInteraction:cmi configurationForMenuAtLocation:[t locationInView:askedBy]] : nil;
    if (config) *config = c;
    KSTEP("a press: the main queue after it"); KSpin();
    KSTEP(was);
}
static NSArray<NSString *> *KShownTitles(NSUInteger i) { NSMutableArray *a = [NSMutableArray array]; if (i < gKShown.count && [gKShown[i][@"m"] isKindOfClass:[UIMenu class]]) KTitles(gKShown[i][@"m"], a); return a; }
static BOOL KHasAll(NSArray<NSString *> *have, NSArray<NSString *> *want) { for (NSString *s in want) if (![have containsObject:s]) return NO; return YES; }
static BOOL KShownAt(NSUInteger i, CGPoint p) { if (i >= gKShown.count) return NO; CGPoint q = [gKShown[i][@"p"] CGPointValue]; return fabs(q.x - p.x) < 0.5 && fabs(q.y - p.y) < 0.5; }
static DMFinderItem *KItem(NSString *name, BOOL dir) { DMFinderItem *it = [DMFinderItem new]; it.name = name; it.path = [@"/var/mobile/Documents" stringByAppendingPathComponent:name]; it.dir = dir; it.kind = dir ? @"Folder" : @"Document"; return it; }
static void KReset(void) {
    [gKShown removeAllObjects]; [gKLog removeAllObjects];
    [gW msbd_setTestSel:[NSMutableOrderedSet orderedSet]];
    [gW msbd_setTestSelectedAnchor:nil];
    [gW msbd_setTestMenuByHold:NO];
    [gW msbd_setTestDragLifted:NO];
}

// A finger that holds: the window's own press recognizer as it begins and ends, at a place of the test's.
@interface KHold : UILongPressGestureRecognizer { @public UIGestureRecognizerState kState; UIView *kView; CGPoint kAt; } @end
@implementation KHold
- (UIGestureRecognizerState)state { return kState; }
- (UIView *)view { return kView; }
- (CGPoint)locationInView:(UIView *)v { return [kView convertPoint:kAt toView:v]; }
@end
static void KHoldNow(KHold *h, UIGestureRecognizerState s) { h->kState = s; ((void (*)(id, SEL, id))objc_msgSend)(gW, NSSelectorFromString(@"dm_dragPress:"), h); }

static void KCrashed(int sig) {
    void *f[48]; int n = backtrace(f, 48);
    fprintf(stderr, "CRASH signal %d in step: %s\n", sig, gKStep);
    backtrace_symbols_fd(f, n, 2);
    _exit(99);
}

int main(void) {
    setvbuf(stdout, NULL, _IONBF, 0);
    signal(SIGSEGV, KCrashed); signal(SIGBUS, KCrashed); signal(SIGILL, KCrashed); signal(SIGTRAP, KCrashed); signal(SIGABRT, KCrashed);
    @autoreleasepool {
        method_setImplementation(class_getInstanceMethod([DMFinderWindow class], NSSelectorFromString(@"dm_endRename:")), (IMP)KSwizEndRename);
        method_setImplementation(class_getInstanceMethod([DMFinderWindow class], NSSelectorFromString(@"dm_previewFor:config:")), (IMP)KSwizPreview);

        gKLog = [NSMutableArray array]; gKShown = [NSMutableArray array];
        gMSBDStubLogHook = KLog;
        gMSBDTestShowMenuFn = KShowMenuHook;
        gMSBDTestDriveCanEject = 1;
        gMSBDTestFinderAlwaysWritable = YES;
        gMSBDTestDisableOpenWith = YES;
        gMSBDTestFinderItemForFn = KItemForHook;
        MSBDTestSetFakeDrives(@[@{ @"p": kKDrive, @"t": @"NO NAME" }]);
        *MSBDFinderClipboardPtr() = [NSMutableArray array];

        SEL allowed = NSSelectorFromString(@"_defaultAllowedMouseButtons");
        UITapGestureRecognizer *oldTap = [[UITapGestureRecognizer alloc] initWithTarget:nil action:nil];
        oldTap.buttonMaskRequired = UIEventButtonMaskSecondary; oldTap.allowedTouchTypes = @[@(UITouchTypeIndirectPointer)];
        if ([oldTap respondsToSelector:allowed]) {
            NSInteger m = ((NSInteger (*)(id, SEL))objc_msgSend)(oldTap, allowed);
            KCheck(!(m & UIEventButtonMaskSecondary), [NSString stringWithFormat:@"UIKit: a tap set to the secondary button is still offered the primary button's touches only (allowed mouse buttons %ld): a secondary click's touch never reaches it", (long)m]);
        } else KSkip(@"UIKit: this UIKit has no -_defaultAllowedMouseButtons (the buttons a recognizer is offered)");
        {
            UIView *v = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 100, 100)];
            [v addInteraction:[[UIContextMenuInteraction alloc] initWithDelegate:(id<UIContextMenuInteractionDelegate>)[NSObject new]]];
            BOOL takes = NO, known = NO;
            for (UIGestureRecognizer *g in v.gestureRecognizers) {
                if (![g respondsToSelector:allowed]) continue;
                known = YES;
                NSInteger m = ((NSInteger (*)(id, SEL))objc_msgSend)(g, allowed);
                if ((m & UIEventButtonMaskSecondary) && [g.allowedTouchTypes containsObject:@(UITouchTypeDirect)]) takes = YES;
            }
            if (known) KCheck(takes, @"UIKit: a context menu interaction puts a recognizer on its view that is offered a secondary click's touch, Direct ones too (its menu's ask comes from it)");
            else KSkip(@"UIKit: a context menu interaction's recognizers do not say which mouse buttons they are offered");
        }

        KSTEP("the windows");
        gNativeLayer = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 1366, 1024)];
        gKOther = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 1366, 1024)];
        gW = [[DMFinderWindow alloc] initWithTitle:@"Documents" frame:CGRectMake(100, 80, 800, 500)];
        [gNativeLayer addSubview:gW];
        KSTEP("the views and their interactions");
        KList *list = [[KList alloc] initWithFrame:CGRectMake(190, 30, 610, 470)];
        KGrid *grid = [[KGrid alloc] initWithFrame:CGRectMake(190, 30, 610, 470)];
        KSide *side = [[KSide alloc] initWithFrame:CGRectMake(0, 22, 190, 478)];
        for (UIView *v in @[list, grid, side]) { [gW addSubview:v]; [v addInteraction:[[UIContextMenuInteraction alloc] initWithDelegate:gW]]; }
        [gW msbd_setTestList:(UITableView *)list]; [gW msbd_setTestGrid:(UICollectionView *)grid]; [gW msbd_setTestSidebar:(UITableView *)side];
        KSpin();
        gW.path = @"/var/mobile/Documents";
        NSArray<DMFinderItem *> *items = @[KItem(@"Notes.txt", NO), KItem(@"Photos", YES), KItem(@"Budget.numbers", NO)];
        [gW msbd_setTestItems:items];
        list.kRows = 3; grid.kItems = 3;
        [gW msbd_setTestPlaces:@[ @{ @"rows": @[ @{ @"p": @"/var/mobile/Documents", @"t": @"Documents" }, @{ @"p": kKDrive, @"t": @"NO NAME", @"drive": @YES } ] } ]];
        side.kRows = 2;
        UIView *rowView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 610, 40)]; [list addSubview:rowView];
        UIContextMenuConfiguration *c = nil;
        NSArray *fileRows = @[@"Open", @"Quick Look", @"Get Info", @"Rename", @"Duplicate", @"Copy", @"Move to Trash"];

        // 1. a file in the list
        KSTEP("1. a file in the list");
        KReset();
        KTouch *t = KTouchAt(list, CGPointMake(120, 20), nil, rowView);
        KPress(t, UIEventButtonMaskSecondary, nil, list, &c);
        KCheck(c == nil && gKShown.count == 1, [NSString stringWithFormat:@"a secondary click on a file in the list: our menu opens, once (%lu), and UIKit's own does not (configuration %@)", (unsigned long)gKShown.count, c ? @"given" : @"nil"]);
        KCheck(KHasAll(KShownTitles(0), fileRows), [NSString stringWithFormat:@"  ... the file's menu, as a hold gives it (%@)", [KShownTitles(0) componentsJoinedByString:@", "]]);
        KCheck(KShownAt(0, [list convertPoint:CGPointMake(120, 20) toView:nil]), @"  ... at the pointer");
        KCheck([[gW msbd_testSel].array isEqual:@[items[0].path]], @"  ... and the file is selected first, as a Mac's right click selects it");
        t.kPhase = UITouchPhaseEnded;

        // 2. a folder in the icons
        KSTEP("2. a folder in the icons");
        KReset(); [gW msbd_setTestIcons:YES];
        t = KTouchAt(grid, CGPointMake(150, 50), nil, grid);
        KPress(t, UIEventButtonMaskSecondary, nil, grid, &c);
        NSArray *g2 = KShownTitles(0);
        KCheck(c == nil && gKShown.count == 1 && [g2 containsObject:@"Open"] && [g2 containsObject:@"Get Info"] && ![g2 containsObject:@"Quick Look"] && KShownAt(0, [grid convertPoint:CGPointMake(150, 50) toView:nil]),
               [NSString stringWithFormat:@"a secondary click on a folder in the icons: the folder's menu at the pointer (%@)", [g2 componentsJoinedByString:@", "]]);
        KCheck([[gW msbd_testSel].array isEqual:@[items[1].path]], @"  ... the folder selected");
        t.kPhase = UITouchPhaseEnded; [gW msbd_setTestIcons:NO];

        // 3. the folder's empty space
        KReset();
        t = KTouchAt(list, CGPointMake(300, 400), nil, list);
        KPress(t, UIEventButtonMaskSecondary, nil, list, &c);
        NSArray *g3 = KShownTitles(0);
        KCheck(c == nil && gKShown.count == 1 && KHasAll(g3, @[@"New Folder", @"New Text File", @"Sort By", @"Copy Path"]) && KShownAt(0, [list convertPoint:CGPointMake(300, 400) toView:nil]),
               [NSString stringWithFormat:@"a secondary click on the folder's empty space: the folder's menu at the pointer (%@)", [g3 componentsJoinedByString:@", "]]);
        KCheck([gW msbd_testSel].count == 0, @"  ... nothing selected");
        t.kPhase = UITouchPhaseEnded;

        // 4. a drive in the sidebar
        KSTEP("4. a drive in the sidebar");
        KReset();
        t = KTouchAt(side, CGPointMake(60, 45), nil, side);
        KPress(t, UIEventButtonMaskSecondary, nil, side, &c);
        NSArray *g4 = KShownTitles(0);
        BOOL eject = NO; for (NSString *s in g4) if ([s hasPrefix:@"Eject "] && [s containsString:@"NO NAME"]) eject = YES;
        KCheck(c == nil && gKShown.count == 1 && KHasAll(g4, @[@"Open", @"Open in New Window", @"Get Info"]) && eject && KShownAt(0, [side convertPoint:CGPointMake(60, 45) toView:nil]),
               [NSString stringWithFormat:@"a secondary click on a drive in the sidebar: the drive's menu, Eject in it, at the pointer (%@)", [g4 componentsJoinedByString:@", "]]);
        t.kPhase = UITouchPhaseEnded;

        // 5. another place in the sidebar
        KReset();
        t = KTouchAt(side, CGPointMake(60, 15), nil, side);
        KPress(t, UIEventButtonMaskSecondary, nil, side, &c);
        KCheck(c == nil && gKShown.count == 0, @"a secondary click on another place in the sidebar: no menu (a place has none of its own, as with a hold)");
        t.kPhase = UITouchPhaseEnded;

        // 6. 7. a finger, a primary click
        KReset();
        t = KTouchAt(list, CGPointMake(120, 20), nil, rowView);
        KPress(t, 0, nil, list, &c);
        KCheck(c == nil && gKShown.count == 0 && [gW msbd_testSel].count == 0, @"a finger's press on a file: no menu at UIKit's ask (a finger's menu opens from our hold, as before)");
        t.kPhase = UITouchPhaseEnded;
        KReset();
        t = KTouchAt(list, CGPointMake(120, 20), nil, rowView);
        KPress(t, UIEventButtonMaskPrimary, nil, list, &c);
        KCheck(c == nil && gKShown.count == 0 && [gW msbd_testSel].count == 0, @"a primary click on a file: no menu at UIKit's ask (a click held still opens it from our hold, as before)");
        t.kPhase = UITouchPhaseEnded;
        KReset();
        t = KTouchAt(side, CGPointMake(60, 45), nil, side);
        KPress(t, 0, nil, side, &c);
        KCheck(c == nil && gKShown.count == 0, @"a finger's press on a drive in the sidebar: no menu at UIKit's ask (the hold opens it, -dm_sideDragPress:)");
        t.kPhase = UITouchPhaseEnded;

        // 8. asked twice for one press; a new press after it
        KReset();
        t = KTouchAt(list, CGPointMake(120, 60), nil, list);
        KPress(t, UIEventButtonMaskSecondary, nil, list, &c);
        [gW contextMenuInteraction:KMenuOf(list) configurationForMenuAtLocation:[t locationInView:list]]; KSpin();
        KCheck(gKShown.count == 1, [NSString stringWithFormat:@"UIKit asks twice for the same press: one menu (%lu)", (unsigned long)gKShown.count]);
        t.kPhase = UITouchPhaseEnded;
        t = KTouchAt(list, CGPointMake(120, 100), nil, list);
        KPress(t, UIEventButtonMaskSecondary, nil, list, &c);
        KCheck(gKShown.count == 2 && [[gW msbd_testSel].array isEqual:@[items[2].path]], @"  ... and the next secondary click opens its own");
        t.kPhase = UITouchPhaseEnded;

        // 9. a press already over; 10. a press in another view
        KReset();
        t = KTouchAt(list, CGPointMake(120, 20), nil, rowView);
        { KEvent *e = [KEvent new]; e.kButtons = UIEventButtonMaskSecondary; e.kTouches = [NSSet setWithObject:t]; MSBDNativeNotePress(e); }
        t.kPhase = UITouchPhaseEnded;
        [gW contextMenuInteraction:KMenuOf(list) configurationForMenuAtLocation:CGPointMake(120, 20)]; KSpin();
        KCheck(gKShown.count == 0, @"an ask after the press is over: no menu");
        KReset();
        t = KTouchAt(side, CGPointMake(60, 45), nil, side);
        { KEvent *e = [KEvent new]; e.kButtons = UIEventButtonMaskSecondary; e.kTouches = [NSSet setWithObject:t]; MSBDNativeNotePress(e); }
        [gW contextMenuInteraction:KMenuOf(list) configurationForMenuAtLocation:CGPointMake(120, 20)]; KSpin();
        KCheck(gKShown.count == 0 && [gW msbd_testSel].count == 0, @"a secondary click in the sidebar, asked about by the list's interaction: no menu from the list");
        t.kPhase = UITouchPhaseEnded;

        // 11. SpringBoard's copy of the touch in the system gestures' window
        KReset();
        t = KTouchAt(list, CGPointMake(120, 20), nil, rowView);
        KTouch *copy = KTouchAt(list, CGPointMake(120, 20), gKOther, nil); copy.kView = nil;
        KEvent *ce = [KEvent new]; ce.kButtons = UIEventButtonMaskSecondary; ce.kTouches = [NSSet setWithObject:copy];
        { KEvent *e = [KEvent new]; e.kButtons = UIEventButtonMaskSecondary; e.kTouches = [NSSet setWithObject:t]; MSBDNativeNotePress(e); }
        MSBDNativeNotePress(ce);
        [gW contextMenuInteraction:KMenuOf(list) configurationForMenuAtLocation:[t locationInView:list]]; KSpin();
        KCheck(gKShown.count == 1, @"SpringBoard's copy of the press in the system gestures' window, coming after it: the press is still the layer's touch, its menu opens");
        t.kPhase = UITouchPhaseEnded;
        KReset();
        t = KTouchAt(list, CGPointMake(120, 20), nil, rowView);
        MSBDNativeNotePress(ce);
        KPress(t, UIEventButtonMaskSecondary, nil, list, &c);
        KCheck(gKShown.count == 1, @"  ... coming before it: the same");
        t.kPhase = UITouchPhaseEnded;
        KReset();
        MSBDNativeNotePress(ce);
        [gW contextMenuInteraction:KMenuOf(list) configurationForMenuAtLocation:CGPointMake(120, 20)]; KSpin();
        KCheck(gKShown.count == 0, @"  ... and the copy alone is no press of the layer's: no menu");

        // 12. one of several selected
        KReset();
        [gW msbd_setTestSel:[NSMutableOrderedSet orderedSetWithArray:@[items[0].path, items[2].path]]];
        t = KTouchAt(list, CGPointMake(120, 100), nil, list);
        KPress(t, UIEventButtonMaskSecondary, nil, list, &c);
        NSArray *g12 = KShownTitles(0);
        KCheck(gKShown.count == 1 && [g12 containsObject:@"Copy 2 Items"] && [gW msbd_testSel].count == 2, [NSString stringWithFormat:@"a secondary click on one of two selected files: the menu acts on both and the selection stays (%@)", [g12 componentsJoinedByString:@", "]]);
        t.kPhase = UITouchPhaseEnded;

        // 13. a name being edited
        KReset();
        UITextField *rf = [[UITextField alloc] initWithFrame:CGRectMake(40, 40, 200, 30)];
        [gW msbd_setTestRenameField:rf]; [list addSubview:rf];
        t = KTouchAt(list, CGPointMake(100, 55), nil, rf);
        KPress(t, UIEventButtonMaskSecondary, nil, list, &c);
        KCheck(gKShown.count == 0 && [gW msbd_testRenameField] != nil, @"a secondary click in the name being edited: no Finder menu, the name stays in edit (the field's own)");
        t.kPhase = UITouchPhaseEnded;
        KReset();
        t = KTouchAt(list, CGPointMake(300, 20), nil, rowView);
        KPress(t, UIEventButtonMaskSecondary, nil, list, &c);
        KCheck(gKShown.count == 1 && [gW msbd_testRenameField] == nil && [gKLog containsObject:@"rename ended, name kept"], @"  ... elsewhere: the rename ends with its new name, and the menu opens");
        t.kPhase = UITouchPhaseEnded;

        // 14. the hold, as before
        KSTEP("14. the hold");
        KReset();
        [gW msbd_testMenuByHoldIn:list at:CGPointMake(120, 20)];
        KCheck(gKShown.count == 1 && KHasAll(KShownTitles(0), fileRows) && KShownAt(0, [list convertPoint:CGPointMake(120, 20) toView:nil]) && [[gW msbd_testSel].array isEqual:@[items[0].path]],
               @"a finger's hold that stays still on a file: its menu at the finger, the file selected (as before)");
        KReset();
        [gW msbd_testMenuByHoldIn:list at:CGPointMake(300, 400)];
        KCheck(gKShown.count == 1 && [KShownTitles(0) containsObject:@"New Folder"], @"  ... on the empty space: the folder's menu (as before)");
        KReset();
        [gW msbd_setTestMenuByHold:YES];
        c = [gW contextMenuInteraction:KMenuOf(list) configurationForMenuAtLocation:CGPointMake(120, 20)];
        [gW msbd_setTestMenuByHold:NO];
        KCheck(c != nil && gKShown.count == 0, @"  ... the hold's own ask still gets the menu's configuration, and opens nothing by itself");

        // 15. the folder changes while the finger holds (a copy, a download, an archive unpacking into it, 817)
        KSTEP("15. the folder changes during a hold");
        gMSBDTestShowMenuFn = KShowMenuHook;
        for (int i = 0; i < 4; i++) {
            KReset(); [gW msbd_setTestItems:items]; list.kRows = 3;
            KHold *h = [[KHold alloc] initWithTarget:nil action:nil]; h->kView = list; h->kAt = i == 3 ? CGPointMake(300, 400) : CGPointMake(120, 20);
            [gW setValue:[NSValue valueWithCGPoint:[list convertPoint:h->kAt toCoordinateSpace:list.window.screen.coordinateSpace]] forKey:@"dragDown"];
            KHoldNow(h, UIGestureRecognizerStateBegan);
            DMFinderItem *came = KItem(@"Arrived.zip", NO);
            if (i == 1) { [gW msbd_setTestItems:[@[came] arrayByAddingObjectsFromArray:items]]; list.kRows = 4; }   // (it stands where the held one stood)
            if (i == 2) { [gW msbd_setTestItems:@[items[1], items[2]]]; list.kRows = 2; }                             // (the held one is gone)
            if (i == 3) { [gW msbd_setTestItems:[items arrayByAddingObjectsFromArray:@[came, came, came, came, came, came, came, came, came]]]; list.kRows = 12; }
            [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.7]];
            NSArray *sel = [gW msbd_testSel].array, *rows = KShownTitles(0);
            if (i == 0) KCheck(gKShown.count == 1 && [sel isEqual:@[items[0].path]] && KHasAll(rows, fileRows), @"a finger holds a file: the file's menu, the file selected");
            if (i == 1) KCheck(gKShown.count == 1 && [sel isEqual:@[items[0].path]] && KHasAll(rows, fileRows), [NSString stringWithFormat:@"  ... another file came in under the finger meanwhile: the menu is about the file that was held (%@)", [sel.firstObject lastPathComponent]]);
            if (i == 2) KCheck(gKShown.count == 0 && sel.count == 0, [NSString stringWithFormat:@"  ... the held file is gone: no menu, not the next file's (%@)", [sel.firstObject lastPathComponent] ?: @"none"]);
            if (i == 3) KCheck(gKShown.count == 1 && sel.count == 0 && [rows containsObject:@"New Folder"], [NSString stringWithFormat:@"  ... the empty space was held and a file came there: the folder's menu (%@)", [sel.firstObject lastPathComponent] ?: @"none"]);
            KHoldNow(h, UIGestureRecognizerStateEnded);
        }
        printf("%d PASS, %d FAIL, %d SKIP\n", gKPasses, gKFails, gKSkips);
        fflush(stdout);
        _exit(gKFails > 98 ? 98 : gKFails);
    }
    return 0;
}
