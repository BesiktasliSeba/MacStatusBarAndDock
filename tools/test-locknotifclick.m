// test-locknotifclick.m -- Mac test (Mac Catalyst: UIKit on the Mac) of a pointer's secondary click on a Group Notifications by App group
// (1.8.9.5: a trackpad's hold already opened the options to clear and more, and its double tap should open them too):
// a mouse's right button, a trackpad's two-finger click or its two-finger tap with Tap to Click opens the group's options sheet,
// by the hold's own path; a finger's tap and a primary click open or close the group as before; a finger's or a click's hold still opens the sheet.
// Runs the real common/MacLockNotifView.h and MacLockNotifModel.h (copies in the work dir, -I; tools/test-locknotifclick.sh): the strip, its
// cells, the press note (MLNotifNotePress, MLNotifNotePressOver, MLNotifTakeSecondaryPress), the collection view's context menu interaction and
// its ask, the release guard and the cell's long press. SpringBoard's side is stand-ins: the strip's window and the system gestures' window, a
// press as -[UIApplication sendEvent:] gets it (a touch: phase, window, view, place; its event's buttons), UIKit's ask made as UIKit makes it
// (from the collection view's own interaction, at the touch's place), and the collection view's selection on release.
// It also reads, on this Mac's UIKit, why a recognizer set to the secondary button could never do it (the buttons recognizers are offered).
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <unistd.h>
#include <signal.h>
#include <execinfo.h>

static inline void MLTagOurs(CALayer *l) { (void)l; }   // (MacLockCoexist.h's tag: nothing to coexist with here)
#include "common/MacLockNotifView.h"

static int gKFails, gKPasses, gKSkips;
static const char *gKStep = "start";
#define KSTEP(s) (gKStep = (s))
static void KCheck(BOOL ok, NSString *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); if (ok) gKPasses++; else gKFails++; }
static void KSkip(NSString *what) { printf("SKIP  %s\n", what.UTF8String); gKSkips++; }

static UIView *gRoot;   // (the root view the strip is laid out in: see gKInWindow)
// ---- a press as -[UIApplication sendEvent:] gets it
@interface KTouch : UITouch
@property (nonatomic) UITouchPhase kPhase; @property (nonatomic, weak) UIWindow *kWindow; @property (nonatomic, weak) UIView *kView; @property (nonatomic) CGPoint kAt;
@end
@implementation KTouch
- (UITouchPhase)phase { return _kPhase; } - (UIWindow *)window { return _kWindow; } - (UIView *)view { return _kView; } - (UITouchType)type { return UITouchTypeDirect; }
- (CGPoint)locationInView:(UIView *)v { return v ? [gRoot convertPoint:_kAt toView:v] : _kAt; }   // (kAt: in the root view)
@end
@interface KEvent : UIEvent @property (nonatomic) NSInteger kButtons; @property (nonatomic, copy) NSSet<UITouch *> *kTouches; @property (nonatomic, copy) NSArray<UITouch *> *kInOrder; @end
@implementation KEvent
- (UIEventButtonMask)buttonMask { return (UIEventButtonMask)_kButtons; } - (UIEventType)type { return UIEventTypeTouches; }
- (NSSet<UITouch *> *)allTouches { return _kInOrder ? (NSSet *)_kInOrder : _kTouches; }   // (kInOrder: the touches in that order -- the code only walks them)
@end
// ---- a long press recognizer as UIKit hands it to the cell's action at its start
@interface KHold : UILongPressGestureRecognizer @end
@implementation KHold - (UIGestureRecognizerState)state { return UIGestureRecognizerStateBegan; } @end

static UIWindow *gWin, *gOther;   // (the Lock Screen's window; the system gestures' window, where SpringBoard's copy of a touch is)
// The strip is laid out in a plain root view: a scroll view in a real UIWindow needs a running app on the Mac (Catalyst's host window). The
// strip and its cells say they are in the Lock Screen's window while a press is handled (gKInWindow), as they are in SpringBoard.
static BOOL gKInWindow;
@interface MLNotifStripView (KInWindow) @end
@implementation MLNotifStripView (KInWindow) - (UIWindow *)window { return gKInWindow ? gWin : [super window]; } @end
@interface MLNotifAppCell (KInWindow) @end
@implementation MLNotifAppCell (KInWindow) - (UIWindow *)window { return gKInWindow ? gWin : [super window]; } @end
static MLNotifStripView *gStrip;
static UICollectionView *gCV;
static NSMutableArray<NSString *> *gKDid;   // (what the strip asked MacLockScreen.x to do: "tap:", "hold:", "sheet:" + the group)
static __weak UIView *gKSheetFrom;

static UIContextMenuInteraction *KMenuOf(UIView *v) { for (id<UIInteraction> i in v.interactions) if ([(NSObject *)i isKindOfClass:[UIContextMenuInteraction class]]) return (UIContextMenuInteraction *)i; return nil; }
static void KSpin(void) { [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]]; }
static MLNotifAppCell *KCell(NSInteger i) { return (MLNotifAppCell *)[gCV cellForItemAtIndexPath:[NSIndexPath indexPathForItem:i inSection:0]]; }
static CGPoint KMid(UIView *v) { return [v convertPoint:CGPointMake(CGRectGetMidX(v.bounds), CGRectGetMidY(v.bounds)) toView:gRoot]; }
static KTouch *KTouchAt(CGPoint inWindow, UIWindow *win, UIView *hit) {
    KTouch *t = [KTouch new];
    t.kPhase = UITouchPhaseBegan; t.kWindow = win ?: gWin; t.kView = hit; t.kAt = inWindow;
    return t;
}
// A press: the event as -[UIApplication sendEvent:] gets it (the real note, before UIKit), UIKit's ask from the collection view's own context
// menu interaction at the touch's place (the real delegate method; askAt overrides the place), then the main queue after it.
static UIContextMenuConfiguration *KPress(KTouch *t, NSInteger buttons, const CGPoint *askAt) {
    const char *was = gKStep;
    gKInWindow = YES;
    KEvent *e = [KEvent new]; e.kButtons = buttons; e.kTouches = [NSSet setWithObject:t];
    KSTEP("a press: the note"); MLNotifNotePress(e, gStrip.window);
    KSTEP("a press: UIKit's ask");
    UIContextMenuInteraction *cmi = KMenuOf(gCV);
    CGPoint loc = askAt ? [gCV convertPoint:*askAt fromView:gRoot] : [t locationInView:gCV];
    UIContextMenuConfiguration *c = cmi ? [gStrip contextMenuInteraction:cmi configurationForMenuAtLocation:loc] : nil;
    KSTEP("a press: after UIKit's event"); MLNotifNotePressOver();
    KSTEP("a press: the main queue"); KSpin();
    gKInWindow = NO;
    KSTEP(was);
    return c;
}
// Its release: the touch ends; the collection view selects the group under it, as it does on release (selects == YES), during that event; then
// the hook's note after UIKit (the press forgotten).
static void KRelease(KTouch *t, NSInteger item, BOOL selects) {
    gKInWindow = YES;
    t.kPhase = UITouchPhaseEnded;
    if (selects) [gStrip collectionView:gCV didSelectItemAtIndexPath:[NSIndexPath indexPathForItem:item inSection:0]];
    MLNotifNotePressOver();
    KSpin();
    gKInWindow = NO;
}
static NSUInteger KCount(NSString *prefix) { NSUInteger n = 0; for (NSString *s in gKDid) if ([s hasPrefix:prefix]) n++; return n; }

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
        gKDid = [NSMutableArray array];

        // ---- this Mac's UIKit: the buttons a recognizer is offered (a tap or a long press set to the secondary button; a context menu interaction's own)
        KSTEP("UIKit's buttons");
        SEL allowed = NSSelectorFromString(@"_defaultAllowedMouseButtons");
        UITapGestureRecognizer *tap2 = [[UITapGestureRecognizer alloc] initWithTarget:nil action:nil]; tap2.buttonMaskRequired = UIEventButtonMaskSecondary;
        UILongPressGestureRecognizer *hold2 = [[UILongPressGestureRecognizer alloc] initWithTarget:nil action:nil];
        if ([tap2 respondsToSelector:allowed]) {
            NSInteger a = ((NSInteger (*)(id, SEL))objc_msgSend)(tap2, allowed), b = ((NSInteger (*)(id, SEL))objc_msgSend)(hold2, allowed);
            KCheck(!(a & UIEventButtonMaskSecondary) && !(b & UIEventButtonMaskSecondary), [NSString stringWithFormat:@"UIKit: a tap set to the secondary button, and a long press (the cell's), are offered the primary button's touches only (allowed %ld / %ld): a secondary click never reaches either", (long)a, (long)b]);
        } else KSkip(@"UIKit: this UIKit has no -_defaultAllowedMouseButtons");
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
            if (known) KCheck(takes, @"UIKit: a context menu interaction puts a recognizer on its view that is offered a secondary click's touch, Direct ones too (the strip's ask comes from it)");
            else KSkip(@"UIKit: a context menu interaction's recognizers do not say which mouse buttons they are offered");
        }

        // ---- the strip in the Lock Screen's window, three groups, laid out
        KSTEP("the strip");
        gWin = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 1194, 834)];
        gOther = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 1194, 834)];
        gRoot = [[UIView alloc] initWithFrame:gWin.bounds];
        gStrip = [[MLNotifStripView alloc] initWithFrame:CGRectMake(0, 300, 1194, MLS_NOTIF_STRIP_H)];
        [gRoot addSubview:gStrip];
        gCV = [gStrip valueForKey:@"_collectionView"];
        KCheck([gCV isKindOfClass:[UICollectionView class]], @"the strip's collection view is there");
        UIContextMenuInteraction *cmi = KMenuOf(gCV);
        KCheck(cmi != nil && cmi.delegate == (id)gStrip, @"the strip's collection view has a context menu interaction, the strip its delegate (UIKit asks it about a secondary click)");
        NSUInteger nMenus = 0; for (id<UIInteraction> i in gCV.interactions) if ([(NSObject *)i isKindOfClass:[UIContextMenuInteraction class]]) nMenus++;
        KCheck(nMenus == 1, [NSString stringWithFormat:@"  ... exactly one (%lu)", (unsigned long)nMenus]);
        MLNotifModel *m = [MLNotifModel new];
        [m upsertRequestID:@"r1" sectionID:@"com.example.alpha" appName:@"Alpha" timestamp:30.0];
        [m upsertRequestID:@"r2" sectionID:@"com.example.alpha" appName:@"Alpha" timestamp:31.0];
        [m upsertRequestID:@"r3" sectionID:@"com.example.beta" appName:@"Beta" timestamp:20.0];
        [m upsertRequestID:@"r4" sectionID:@"com.example.gamma" appName:@"Gamma" timestamp:10.0];
        UIImage *ico = [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(44, 44)] imageWithActions:^(UIGraphicsImageRendererContext *ctx) { [[UIColor orangeColor] setFill]; UIRectFill(CGRectMake(0, 0, 44, 44)); }];
        [gStrip reloadWithGroups:[m orderedGroups] selectedSection:nil iconProvider:^UIImage *(NSString *sec) { return ico; }];
        gStrip.onTapSection = ^(NSString *sec) { [gKDid addObject:[@"tap:" stringByAppendingString:sec]]; };
        gStrip.onLongPressSection = ^(NSString *sec, NSString *name, UIView *src) { [gKDid addObject:[@"hold:" stringByAppendingString:sec]]; };
        gStrip.onSecondaryClickSection = ^(NSString *sec, NSString *name, UIView *src) { [gKDid addObject:[NSString stringWithFormat:@"sheet:%@:%@", sec, name]]; gKSheetFrom = src; };
        [gRoot layoutIfNeeded]; [gStrip layoutIfNeeded]; [gCV layoutIfNeeded];
        MLNotifAppCell *a = KCell(0), *b = KCell(1), *g = KCell(2);
        KCheck([a isKindOfClass:[MLNotifAppCell class]] && [b isKindOfClass:[MLNotifAppCell class]] && [g isKindOfClass:[MLNotifAppCell class]]
               && [a.sectionID isEqualToString:@"com.example.alpha"] && [b.sectionID isEqualToString:@"com.example.beta"],
               [NSString stringWithFormat:@"three groups laid out as cells (%lu visible)", (unsigned long)gCV.visibleCells.count]);
        if (!a || !b || !g) { printf("FAIL  no cells: nothing more can run\n"); return 99; }

        // 1. a secondary click on a group: its sheet, once, from that group's cell; UIKit's own menu never; the release opens nothing
        KSTEP("1. a secondary click");
        [gKDid removeAllObjects];
        KTouch *t = KTouchAt(KMid(a), nil, a.contentView);
        UIContextMenuConfiguration *c = KPress(t, UIEventButtonMaskSecondary, NULL);
        KCheck(c == nil && KCount(@"sheet:") == 1 && [gKDid containsObject:@"sheet:com.example.alpha:Alpha"],
               [NSString stringWithFormat:@"a secondary click on a group opens its options sheet, once, and UIKit's own menu does not (configuration %@; %@)", c ? @"given" : @"nil", [gKDid componentsJoinedByString:@", "]]);
        KCheck(gKSheetFrom == a, @"  ... from that group's own cell, as the hold's sheet");
        gKInWindow = YES; c = [gStrip contextMenuInteraction:cmi configurationForMenuAtLocation:[t locationInView:gCV]]; KSpin(); gKInWindow = NO;   // (UIKit asks again about the same press)
        KCheck(c == nil && KCount(@"sheet:") == 1, @"  ... no second sheet when UIKit asks again about the same press");
        KRelease(t, 0, YES);
        KCheck(KCount(@"tap:") == 0, [NSString stringWithFormat:@"  ... and its release neither opens nor closes the group (%@)", [gKDid componentsJoinedByString:@", "]]);

        // 2. a primary click: no sheet; its release opens the group, as before
        KSTEP("2. a primary click");
        [gKDid removeAllObjects];
        t = KTouchAt(KMid(b), nil, b.contentView);
        c = KPress(t, UIEventButtonMaskPrimary, NULL);
        KCheck(c == nil && KCount(@"sheet:") == 0, @"a primary click opens no sheet at its press");
        KRelease(t, 1, YES);
        KCheck(gKDid.count == 1 && [gKDid[0] isEqualToString:@"tap:com.example.beta"], [NSString stringWithFormat:@"  ... and its release opens / closes the group, as before (%@)", [gKDid componentsJoinedByString:@", "]]);

        // 3. a finger's tap: the same
        KSTEP("3. a finger's tap");
        [gKDid removeAllObjects];
        t = KTouchAt(KMid(b), nil, b.contentView);
        c = KPress(t, 0, NULL);
        KCheck(c == nil && KCount(@"sheet:") == 0, @"a finger's press opens no sheet at its press");
        KRelease(t, 1, YES);
        KCheck(gKDid.count == 1 && [gKDid[0] isEqualToString:@"tap:com.example.beta"], @"  ... and its tap opens / closes the group, as before");

        // 4. a finger's or a primary click's hold: the cell's own long press, as before (the same sheet)
        KSTEP("4. a hold");
        [gKDid removeAllObjects];
        KHold *h = [[KHold alloc] initWithTarget:nil action:nil];
        ((void (*)(id, SEL, id))objc_msgSend)(g, NSSelectorFromString(@"ml_handleLongPress:"), h);
        KCheck(gKDid.count == 1 && [gKDid[0] isEqualToString:@"hold:com.example.gamma"], [NSString stringWithFormat:@"a finger's or a click's hold opens the group's sheet through the cell's long press, as before (%@)", [gKDid componentsJoinedByString:@", "]]);
        BOOL lp = NO; for (UIGestureRecognizer *r in g.gestureRecognizers) if ([r isKindOfClass:[UILongPressGestureRecognizer class]] && fabs(((UILongPressGestureRecognizer *)r).minimumPressDuration - 0.5) < 0.001) lp = YES;
        KCheck(lp, @"  ... the cell keeps its 0.5 s long press");

        // 5. a secondary click between the groups (the collection view itself): no sheet
        KSTEP("5. between the groups");
        [gKDid removeAllObjects];
        CGPoint gap = [gCV convertPoint:CGPointMake(CGRectGetMaxX(a.frame) + MLS_NOTIF_CELL_SPACING * 0.5, CGRectGetMidY(a.frame)) toView:gRoot];
        t = KTouchAt(gap, nil, gCV);
        c = KPress(t, UIEventButtonMaskSecondary, NULL);
        KCheck(KCount(@"sheet:") == 0, @"a secondary click between the groups opens no sheet");
        KRelease(t, 0, NO);

        // 6. a press noted on one group, UIKit asking for another: no sheet
        KSTEP("6. another group");
        [gKDid removeAllObjects];
        t = KTouchAt(KMid(a), nil, a.contentView);
        CGPoint onB = KMid(b);
        c = KPress(t, UIEventButtonMaskSecondary, &onB);
        KCheck(KCount(@"sheet:") == 0, @"a secondary press on one group opens no sheet for another group UIKit asks about");
        KRelease(t, 0, NO);

        // 7. the system gestures' copy of a touch (another window) is not the strip's press
        KSTEP("7. another window");
        [gKDid removeAllObjects];
        t = KTouchAt(KMid(a), gOther, nil);
        c = KPress(t, UIEventButtonMaskSecondary, NULL);
        KCheck(KCount(@"sheet:") == 0, @"a secondary press in another window (SpringBoard's system gestures' copy) is not noted: no sheet");
        KRelease(t, 0, NO);

        // 7b. SpringBoard's copy of the touch in the same event, ahead of the real one: the real one is the strip's press
        KSTEP("7b. the copy first");
        [gKDid removeAllObjects];
        {
            KTouch *real = KTouchAt(KMid(a), nil, a.contentView), *copy = KTouchAt(KMid(a), gOther, nil);
            KEvent *e3 = [KEvent new]; e3.kButtons = UIEventButtonMaskSecondary; e3.kInOrder = @[copy, real];
            gKInWindow = YES;
            MLNotifNotePress(e3, gWin);
            (void)[gStrip contextMenuInteraction:cmi configurationForMenuAtLocation:[real locationInView:gCV]];
            MLNotifNotePressOver(); KSpin();
            gKInWindow = NO;
            KCheck(KCount(@"sheet:") == 1, @"SpringBoard's copy of the touch (another window) in the same event, ahead of the real one: the real one is noted, the sheet opens");
            KRelease(real, 0, YES);
        }

        // 7c. a new press while an older one is still noted (its end never seen): the new one is taken on its own
        KSTEP("7c. a new press");
        [gKDid removeAllObjects];
        {
            KTouch *first = KTouchAt(KMid(a), nil, a.contentView), *second = KTouchAt(KMid(b), nil, b.contentView);
            (void)KPress(first, UIEventButtonMaskSecondary, NULL);   // (taken: group a's sheet; its end never comes)
            (void)KPress(second, UIEventButtonMaskSecondary, NULL);
            KCheck(KCount(@"sheet:") == 2 && [gKDid containsObject:@"sheet:com.example.beta:Beta"], [NSString stringWithFormat:@"a new secondary press while an older one is still noted is taken on its own: its group's sheet (%@)", [gKDid componentsJoinedByString:@", "]]);
            KRelease(first, 0, NO); KRelease(second, 1, NO);
        }

        // 8. a pointer's press that comes with no view: by its place
        KSTEP("8. no view");
        [gKDid removeAllObjects];
        t = KTouchAt(KMid(b), nil, nil);
        c = KPress(t, UIEventButtonMaskSecondary, NULL);
        KCheck(KCount(@"sheet:") == 1 && [gKDid containsObject:@"sheet:com.example.beta:Beta"], @"a secondary press that comes with no view is placed by its point: the group's sheet");
        KRelease(t, 1, YES);
        KCheck(KCount(@"tap:") == 0, @"  ... and its release opens nothing");

        // 9. an ask that comes after the press is over: no sheet
        KSTEP("9. over");
        [gKDid removeAllObjects];
        t = KTouchAt(KMid(a), nil, a.contentView);
        gKInWindow = YES;
        KEvent *e = [KEvent new]; e.kButtons = UIEventButtonMaskSecondary; e.kTouches = [NSSet setWithObject:t];
        MLNotifNotePress(e, gWin);
        t.kPhase = UITouchPhaseEnded;
        (void)[gStrip contextMenuInteraction:cmi configurationForMenuAtLocation:[t locationInView:gCV]]; KSpin();
        gKInWindow = NO;
        KCheck(KCount(@"sheet:") == 0, @"UIKit asking after the secondary press is over opens no sheet");
        MLNotifNotePressOver();

        // 10. the press forgotten once over: a selection with no press (VoiceOver's activate) opens the group
        KSTEP("10. forgotten");
        [gKDid removeAllObjects];
        t = KTouchAt(KMid(a), nil, a.contentView);
        c = KPress(t, UIEventButtonMaskSecondary, NULL);
        KRelease(t, 0, YES);
        [gKDid removeAllObjects];
        [gStrip collectionView:gCV didSelectItemAtIndexPath:[NSIndexPath indexPathForItem:2 inSection:0]];   // (VoiceOver: no event, no press)
        KCheck(gKDid.count == 1 && [gKDid[0] isEqualToString:@"tap:com.example.gamma"], [NSString stringWithFormat:@"after a secondary click is over, a selection with no press (VoiceOver's activate) opens the group (%@)", [gKDid componentsJoinedByString:@", "]]);

        // 11. the strip hidden or gone before the sheet would open: nothing
        KSTEP("11. hidden");
        [gKDid removeAllObjects];
        t = KTouchAt(KMid(a), nil, a.contentView);
        {
            gKInWindow = YES;
            KEvent *e2 = [KEvent new]; e2.kButtons = UIEventButtonMaskSecondary; e2.kTouches = [NSSet setWithObject:t];
            MLNotifNotePress(e2, gWin);
            (void)[gStrip contextMenuInteraction:cmi configurationForMenuAtLocation:[t locationInView:gCV]];
            gStrip.hidden = YES;   // (the Lock Screen went away before the main queue ran)
            KSpin();
            gStrip.hidden = NO;
            gKInWindow = NO;
            KRelease(t, 0, NO);
        }
        KCheck(KCount(@"sheet:") == 0, @"the strip hidden before the main queue runs: no sheet over nothing");

        // 12. no handler (MacLockScreen.x not wired): nothing, no crash
        KSTEP("12. no handler");
        [gKDid removeAllObjects];
        id keep = gStrip.onSecondaryClickSection; gStrip.onSecondaryClickSection = nil;
        t = KTouchAt(KMid(a), nil, a.contentView);
        c = KPress(t, UIEventButtonMaskSecondary, NULL);
        KRelease(t, 0, YES);
        gStrip.onSecondaryClickSection = keep;
        KCheck(gKDid.count == 0, @"with no secondary click handler: nothing opens and the release opens nothing");

        printf("%d passed, %d failed, %d skipped\n", gKPasses, gKFails, gKSkips);
        return gKFails > 98 ? 98 : gKFails;
    }
}
