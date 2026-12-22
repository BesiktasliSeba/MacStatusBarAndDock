// test-locknotifswitch.m: a tap on another app in the Lock Screen's notification strip shows that app's cards at the first tap. The real
// MLNotifSyncSLVC and its list calls (taken out of macsettings/MacLockScreen.x by test-locknotifswitch.sh into sync.inc) run against a stand-in
// for iPadOS's list with what iPadOS 18.5 was seen to do: a list emptied while its cards are on the screen starts to scroll back to the top;
// history without a notification folds; a reveal scrolls to the cards only when the list is not at them already, and never stops a scroll
// that has started; closing an app with new and older notifications before the list is laid out leaves it below its top, and from there a
// reveal asked before the layout does not show the next app; the first older notification put in beside new ones the list was laid out with
// makes it scroll to its new ones, through every layout until it is there: the older ones fold away, and with no new one left nothing is seen.
// So the list is emptied on the way in that one case only: elsewhere the cards would slide in from below instead of standing there at once.
// A card counts as seen only once the list has come to rest. Second part: iPadOS 15 to 17's list, seen on 17.5: nothing scrolls away, but cards put
// in while another app's are still there stay a stack until they are tapped; put into an empty list they stand spread out. So there the other
// app's cards come out first, and the sync never lays the list out itself.
#import <Foundation/Foundation.h>
#import <objc/message.h>
#import <objc/runtime.h>

@interface UIView : NSObject
@property (nonatomic, strong) UIView *superview;
@property (nonatomic, strong) NSObject *window;
@property (nonatomic, copy) void (^laidOut)(void);
- (void)setNeedsLayout;
- (void)layoutIfNeeded;
@end
@implementation UIView { BOOL _needs; }
- (void)setNeedsLayout { _needs = YES; }
- (void)layoutIfNeeded { if (_needs && self.laidOut) self.laidOut(); _needs = NO; }
@end
@interface UIViewController : NSObject
@property (nonatomic, strong) UIView *view;
@property (nonatomic, readonly) BOOL isViewLoaded;
@end
@implementation UIViewController
- (BOOL)isViewLoaded { return _view != nil; }
@end

@interface Req : NSObject
@property (nonatomic, copy) NSString *rid, *sec;
@property (nonatomic) double ts;
@property (nonatomic) BOOL fresh;   // (goes to the incoming section; else to the history)
@end
@implementation Req
@end

@interface Section : NSObject { @public NSMutableArray<Req *> *reqs; }
@end
@implementation Section
- (instancetype)init { if ((self = [super init])) reqs = [NSMutableArray array]; return self; }
// (bool: its type is 'B' as on the iPad; BOOL is a char on an Intel Mac, and the real code then would not call these)
- (bool)containsNotificationRequest:(id)r { return [reqs containsObject:r]; }
- (bool)removeNotificationRequest:(id)r { BOOL had = [reqs containsObject:r]; [reqs removeObject:r]; return had; }
@end
@interface ListModel : NSObject
@property (nonatomic, strong) Section *incomingSectionList, *historySectionList;
@end
static BOOL gCannotAsk;   // (an iPadOS without the method below)
@implementation ListModel
- (id)_sectionForInsertingNotificationRequest:(Req *)r { return r.fresh ? _incomingSectionList : _historySectionList; }
@end
@interface OtherListModel : NSObject
@property (nonatomic, strong) Section *incomingSectionList, *historySectionList;
@end
@implementation OtherListModel
@end

@interface List : UIViewController {
    @public BOOL scrolls, revealed, atCards, toTop, stale, mixed, offTop, bare, toNew, folded, stacked; NSUInteger laid; int emptied, hurried, twice, reveals, layouts; }
@property (nonatomic, strong) ListModel *listModel;
@end
@implementation List
- (instancetype)init {
    if ((self = [super init])) { _listModel = gCannotAsk ? (ListModel *)[OtherListModel new] : [ListModel new]; _listModel.incomingSectionList = [Section new]; _listModel.historySectionList = [Section new];
        __weak List *me = self;
        self.view = [UIView new]; self.view.window = [NSObject new]; self.view.laidOut = ^{ [me lay]; }; }
    return self;
}
- (void)lay { layouts++; stale = NO; mixed = _listModel.incomingSectionList->reqs.count && _listModel.historySectionList->reqs.count; if (!self.all.count && !toTop) offTop = NO;
    laid = self.all.count; bare = NO;
    if (!laid && toTop) { toTop = NO; atCards = NO; }   // (emptied and laid out: at its top, nothing under way)
}
- (NSArray<Req *> *)all { return [_listModel.incomingSectionList->reqs arrayByAddingObjectsFromArray:_listModel.historySectionList->reqs]; }
- (void)insertNotificationRequest:(Req *)r {
    if ([self.all containsObject:r]) { twice++; return; }
    stale = YES;
    if (bare) hurried++;
    if (scrolls && !r.fresh && laid && !_listModel.historySectionList->reqs.count) toNew = YES;
    if (!scrolls) for (Req *o in self.all) if (![o.sec isEqualToString:r.sec]) stacked = YES;
    [(r.fresh ? _listModel.incomingSectionList : _listModel.historySectionList)->reqs addObject:r];
}
- (void)removeNotificationRequest:(Req *)r {
    NSUInteger was = self.all.count; stale = YES;
    [_listModel.incomingSectionList->reqs removeObject:r];
    [_listModel.historySectionList->reqs removeObject:r];
    if (scrolls && !_listModel.historySectionList->reqs.count) revealed = NO;
    if (was && !self.all.count) { emptied++; bare = YES; stacked = NO; if (scrolls && atCards) toTop = YES; }
}
- (void)revealNotificationHistory:(BOOL)on animated:(BOOL)animated {
    (void)animated;
    reveals++; revealed = on; folded = NO;
    if (scrolls && !on && stale && mixed && !self.all.count) offTop = YES;
    if (on && !atCards && self.all.count && !(offTop && stale)) { atCards = YES; offTop = NO; }
    if (!on && !scrolls) atCards = NO;
}
- (void)rest {   // the scroll that was started ends, the list is laid out (its rest below the top stays)
    if (toTop) { toTop = NO; atCards = _listModel.incomingSectionList->reqs.count && !_listModel.historySectionList->reqs.count; }   // (new ones put in meanwhile bring it back to them)
    if (toNew) { toNew = NO; if (_listModel.incomingSectionList->reqs.count) folded = YES; else atCards = NO; }
    if (!self.all.count) atCards = NO;
    BOOL o = offTop; [self lay]; layouts--; offTop = o;
}
- (NSArray<Req *> *)seen { return !atCards ? @[] : folded ? [_listModel.incomingSectionList->reqs copy] : self.all; }
@end

@interface Model : NSObject
@property (nonatomic, copy) NSString *selectedSection;
@property (nonatomic) NSUInteger totalNotificationCount;
@end
@implementation Model
@end

typedef struct { BOOL faultInjected; } MLNotifFailOpenFacts;
static NSMutableDictionary<NSString *, id> *gNotifHeldReqs;
static NSMutableSet<NSString *> *gNotifShownInSLVC;
static NSHashTable *gNotifHiddenChrome, *gNotifRevealHints;
static UIView *gNotifStrip;
static Model *gNotifModel;
static UIViewController *gNotifStructuredVC;
static BOOL gNotifInOwnSync, gCanWithhold = YES;
static int gRestores, gOS;
#define MLLog(...) ((void)0)
static void MLNotifDiscoverControllers(void) {}
static BOOL MLNotifFeatureEnabled(void) { return YES; }
static void MLNotifFailOpenRestore(const char *w, BOOL a, BOOL b) { (void)w; (void)a; (void)b; gRestores++; }
static void MLNotifRefreshStrip(BOOL a) { (void)a; }
static MLNotifFailOpenFacts MLNotifReadFacts(id x) { (void)x; return (MLNotifFailOpenFacts){ NO }; }
static void MLNotifNoteHostFacts(MLNotifFailOpenFacts f) { (void)f; }
static void MLNotifUnhideChrome(void) {}
static BOOL MLNotifDebugFault(void) { return NO; }
static void MLNotifUnmountStrip(void) {}
static BOOL MLNotifCanWithholdFromList(MLNotifFailOpenFacts f) { (void)f; return gCanWithhold; }
static const char *MLNotifFailOpenReason(MLNotifFailOpenFacts f) { (void)f; return "test"; }
static void MLNotifHideRevealHint(UIView *h, const char *w) { (void)h; (void)w; }
static double MLNotifRequestTimestamp(Req *r) { return r.ts; }
static BOOL MLNotifRequestIsGroupable(Req *r, NSString **rid, NSString **sec) { if (rid) *rid = r.rid; if (sec) *sec = r.sec; return r.sec.length > 0; }
static id MLObjCall(id o, SEL s) { return [o respondsToSelector:s] ? ((id (*)(id, SEL))objc_msgSend)(o, s) : nil; }

#include "sync.inc"

static int fails;
static void ck(NSString *what, BOOL ok) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); if (!ok) fails++; }
static List *start(BOOL scrolls, NSDictionary<NSString *, NSArray<NSNumber *> *> *apps) {   // app -> one entry per notification: 1 new, 0 older
    List *l = [List new]; l->scrolls = scrolls; gOS = scrolls ? 18 : 17;
    gNotifStructuredVC = l; gNotifHeldReqs = [NSMutableDictionary dictionary]; gNotifShownInSLVC = [NSMutableSet set];
    gNotifHiddenChrome = [NSHashTable weakObjectsHashTable]; gNotifRevealHints = [NSHashTable weakObjectsHashTable];
    gNotifStrip = [UIView new]; gNotifModel = [Model new]; gRestores = 0; gCanWithhold = YES;
    double t = 0;
    for (NSString *a in [apps.allKeys sortedArrayUsingSelector:@selector(compare:)]) for (NSNumber *fresh in apps[a]) {
        Req *r = [Req new]; r.sec = a; r.ts = ++t; r.fresh = fresh.boolValue; r.rid = [NSString stringWithFormat:@"%@-%.0f", a, t];
        gNotifHeldReqs[r.rid] = r;
    }
    gNotifModel.totalNotificationCount = gNotifHeldReqs.count;
    return l;
}
static void tap(List *l, NSString *app) {   // one tap: the model's toggle, the sync, the list at rest
    gNotifModel.selectedSection = [gNotifModel.selectedSection isEqualToString:app] ? nil : app;
    MLNotifSyncSLVC("tap");
    [l rest];
}
static BOOL shows(List *l, NSString *app) {   // on the screen: all of this app's cards and no other
    NSUInteger want = 0;
    for (Req *r in gNotifHeldReqs.allValues) if ([r.sec isEqualToString:app]) want++;
    NSArray<Req *> *seen = l.seen;
    for (Req *r in seen) if (![r.sec isEqualToString:app]) return NO;
    return seen.count == want && l.all.count == want && gNotifShownInSLVC.count == want;
}

static BOOL has(NSArray<NSNumber *> *app, int fresh) { return [app containsObject:@(fresh)]; }
static void part(BOOL scrolls, NSString *name) {
    NSArray *kinds = @[ @[ @"both older", @{ @"a": @[ @0, @0, @0 ], @"b": @[ @0 ] } ], @[ @"a new, b older", @{ @"a": @[ @1, @1, @1 ], @"b": @[ @0 ] } ],
                        @[ @"a older, b new", @{ @"a": @[ @0 ], @"b": @[ @1, @1 ] } ], @[ @"both new", @{ @"a": @[ @1, @1 ], @"b": @[ @1 ] } ],
                        @[ @"each with new and older", @{ @"a": @[ @0, @1, @1 ], @"b": @[ @1, @0 ] } ],
                        @[ @"a new, b with new and older", @{ @"a": @[ @1 ], @"b": @[ @1, @0, @0 ] } ], @[ @"a older, b with new and older", @{ @"a": @[ @0, @0 ], @"b": @[ @1, @0 ] } ] ];
    for (NSArray *k in kinds) {
        List *l = start(scrolls, k[1]);
        NSUInteger held = gNotifHeldReqs.count;
        tap(l, @"a");
        BOOL first = shows(l, @"a");
        int ok = 0, spread = 0, emptied = l->emptied, hurried = l->hurried;
        for (int i = 0; i < 20; i++) { NSString *app = i % 2 ? @"a" : @"b"; tap(l, app); ok += shows(l, app); spread += !l->stacked; }
        ck([NSString stringWithFormat:@"%@, %@: the first tap opens a's cards", name, k[0]], first);
        ck([NSString stringWithFormat:@"%@, %@: 20 switches b, a, b ..., one tap each: %d show the tapped app's cards alone", name, k[0], ok], ok == 20);
        NSArray *a = k[1][@"a"], *b = k[1][@"b"];
        int mayEmpty = (!has(a, 0) && has(b, 0) ? 10 : 0) + (!has(b, 0) && has(a, 0) ? 10 : 0);   // (from new ones only to an app with an older one)
        if (scrolls) ck([NSString stringWithFormat:@"%@, %@: no card goes into a list that was just emptied and not laid out", name, k[0]], l->hurried == hurried);
        if (scrolls && !gCannotAsk) ck([NSString stringWithFormat:@"%@, %@: the list is empty on the way %d times of 20 (only from new ones to an app with an older one: %d)", name, k[0], l->emptied - emptied, mayEmpty], l->emptied - emptied == mayEmpty);
        if (!scrolls) ck([NSString stringWithFormat:@"%@, %@: the cards stand spread out after %d of 20 switches", name, k[0], spread], spread == 20);
        tap(l, @"a");
        ck([NSString stringWithFormat:@"%@, %@: a tap on the open app closes it: no card left in the list, every notification still held", name, k[0]],
           !l.all.count && !gNotifShownInSLVC.count && !l->revealed && gNotifHeldReqs.count == held);
        tap(l, @"b");
        ck([NSString stringWithFormat:@"%@, %@: and the next tap opens again; no card put in twice, nothing handed back", name, k[0]], shows(l, @"b") && !l->twice && !gRestores && !gNotifInOwnSync);
    }
    List *l = start(scrolls, @{ @"a": @[ @1, @0, @0 ], @"b": @[ @1, @0 ] });   // open, close, the other app: each opens at its first tap
    int ok = 0;
    for (int i = 0; i < 10; i++) { NSString *app = i % 2 ? @"b" : @"a"; tap(l, app); ok += shows(l, app); tap(l, app); }
    ck([NSString stringWithFormat:@"%@, each with new and older, one closed before the other is opened: %d of 10 open at the first tap", name, ok], ok == 10);
    l = start(scrolls, @{ @"a": @[ @0 ], @"b": @[ @0 ], @"c": @[ @1, @0 ] });
    ok = 0;
    for (NSString *app in @[ @"a", @"b", @"c", @"a", @"c", @"b", @"a" ]) { tap(l, app); ok += shows(l, app); }
    ck([NSString stringWithFormat:@"%@, three apps in turn: %d of 7 show at the first tap", name, ok], ok == 7);
    Req *r = [Req new]; r.sec = @"a"; r.ts = 99; r.fresh = YES; r.rid = @"a-new";   // (a has arrived while open: held, the next sync puts it in)
    gNotifHeldReqs[r.rid] = r; MLNotifSyncSLVC("arrival"); [l rest];
    ck([NSString stringWithFormat:@"%@, a new notification of the open app: beside its other cards", name], shows(l, @"a") && l.all.count == 2);
    int laid = l->layouts;
    MLNotifSyncSLVC("wake"); [l rest];
    ck([NSString stringWithFormat:@"%@, a sync that is no tap lays nothing out", name], l->layouts == laid);
    if (!scrolls) ck([NSString stringWithFormat:@"%@: no tap laid the list out before its reveal", name], laid == 0);
    ck([NSString stringWithFormat:@"%@, a sync with nothing to change changes nothing", name], shows(l, @"a") && !l->twice);
}

int main(void) {
    @autoreleasepool {
        part(YES, @"iPadOS 18's list");
        gCannotAsk = YES; part(YES, @"iPadOS 18's list, its choice not to be asked"); gCannotAsk = NO;
        part(NO, @"iPadOS 15 to 17's list");
        printf("test-locknotifswitch: %d check(s) failed\n", fails);
    }
    return fails > 90 ? 90 : fails;
}
