// Mac test of 1.8.9.6 (the missing window lights): statusbar/SMOneFullScreen.h's rules and, as built, the functions that use them --
// DMSMFullScreenKeyIn and DMSMFrontIsFullScreen (statusbar/MSBDStageManager.x) and DMMSWSMDismissOtherFullScreen (statusbar/MSBDMacSwitcher.m), cut
// out of those files by tools/test-smonefull.sh into SMOF_EXTRACT -- run against stand-in stages whose items come in a chosen order (Stage Manager's
// dictionary order is the hash table's: both orders are tried), with attributes that say full screen or not and an interaction time.
// The missing-lights state: Notes back full screen (newest) with Safari still full screen in the same stage. The stage's full-screen window must be Notes in
// both orders, so DMSMFrontIsFullScreen is YES (the bar shows the lights) -- with the hold switch at 0 (1.8.9.5) one order gives Safari and NO.
#import <Foundation/Foundation.h>
#include <stdio.h>
#include "../statusbar/SMWindowKey.h"
#include "../statusbar/SMOneFullScreen.h"

static int gFail = 0, gPass = 0;
#define CHECK(cond, what) do { if (cond) gPass++; else { gFail++; printf("FAIL: %s\n", what); } } while (0)

// ---- stand-ins ----
@interface TAttrs : NSObject @property (nonatomic) BOOL fs; @property (nonatomic) long long t; @end
@implementation TAttrs @end
static TAttrs *A(BOOL fs, long long t) { TAttrs *a = [TAttrs new]; a.fs = fs; a.t = t; return a; }
// A stage: items (their keys) in a fixed order, each with its attributes; enumerates in that order, like a dictionary does in its own.
@interface TStage : NSObject <NSFastEnumeration>
@property (nonatomic, strong) NSArray *keys; @property (nonatomic, strong) NSDictionary *attrs;
- (id)objectForKeyedSubscript:(id)k;
@property (nonatomic, readonly) NSUInteger count;
@end
@implementation TStage
- (NSUInteger)countByEnumeratingWithState:(NSFastEnumerationState *)st objects:(id __unsafe_unretained [])buf count:(NSUInteger)len {
    return [self.keys countByEnumeratingWithState:st objects:buf count:len];
}
- (id)objectForKeyedSubscript:(id)k { return self.attrs[k]; }
- (NSUInteger)count { return self.keys.count; }
@end
static TStage *S(NSArray *keys, NSDictionary *attrs) { TStage *s = [TStage new]; s.keys = keys; s.attrs = attrs; return s; }
static NSDictionary *DMSMStageItemsMap(id stage) { return (NSDictionary *)stage; }
static BOOL DMSMAttrsFullScreen(id attrs) { return [attrs isKindOfClass:[TAttrs class]] && ((TAttrs *)attrs).fs; }
static long long DMSMAttrTimeOr(id attrs, long long dflt) { return [attrs isKindOfClass:[TAttrs class]] ? ((TAttrs *)attrs).t : dflt; }
static NSString *DMSMItemKey(id it) { return [it isKindOfClass:[NSString class]] ? it : nil; }
static id gFrontStage;
static id DMSMFrontStage(void) { return gFrontStage; }
static NSString *gFrontKey;
static NSString *DMSMFrontWindowKey(void) { return gFrontKey; }
// a window's card, and its title bar on it
@interface UIView : NSObject
@property (nonatomic) BOOL hidden, covers; @property (nonatomic, strong) UIView *bar;
@end
@implementation UIView
@end
static NSMutableDictionary<NSString *, UIView *> *gCards;   // (key -> its card; none: not drawn)
static const void *kSMBarKey = &kSMBarKey;
static UIView *DMSMCardFor(NSString *key) { return gCards[key]; }
static BOOL DMSMCardIsFullSize(UIView *card) { return card.covers; }
static id TAssociated(UIView *card, const void *k) { return k == kSMBarKey ? card.bar : nil; }
#define objc_getAssociatedObject TAssociated
static UIView *Card(BOOL covers, BOOL bar, BOOL barHidden) { UIView *c = [UIView new]; c.covers = covers; if (bar) { c.bar = [UIView new]; c.bar.hidden = barHidden; } return c; }
static NSMutableArray<NSArray *> *gDismissed;   // (@[stage, keep] per DMSMDismissOtherFullScreen call)
static void DMSMDismissOtherFullScreen(id stage, NSString *keep) { [gDismissed addObject:@[stage, keep ?: @""]]; }
#include SMOF_EXTRACT

static NSString *const kNotes = @"com.apple.mobilenotes|sceneID:com.apple.mobilenotes-default";
static NSString *const kSafari = @"com.apple.mobilesafari|sceneID:com.apple.mobilesafari-default";
static NSString *const kClock = @"com.apple.mobiletimer|sceneID:com.apple.mobiletimer-default";

int main(void) {
    @autoreleasepool {
        // 1. the rules
        CHECK(MSBDSMFullPickBetter(5, @"b", 0, nil), "pick: the first full-screen window is the best so far");
        CHECK(MSBDSMFullPickBetter(11, @"z", 10, @"a") && !MSBDSMFullPickBetter(9, @"a", 10, @"z"), "pick: the newer wins, whatever its key");
        CHECK(MSBDSMFullPickBetter(10, @"a", 10, @"b") && !MSBDSMFullPickBetter(10, @"b", 10, @"a") && !MSBDSMFullPickBetter(10, @"a", 10, @"a"), "pick: the same time -- the smaller key, never the order met");
        CHECK(MSBDSMJoinArrivesFullScreen(NO, NO, NO), "arrives: a new window opened full screen (Open Apps as Windows off)");
        CHECK(!MSBDSMJoinArrivesFullScreen(NO, YES, NO), "arrives: a new window opened as a window: not full screen");
        CHECK(MSBDSMJoinArrivesFullScreen(NO, YES, YES), "arrives: a new window whose plan attributes are full screen (an app that only runs full screen)");
        CHECK(MSBDSMJoinArrivesFullScreen(YES, YES, YES) && MSBDSMJoinArrivesFullScreen(YES, NO, YES), "arrives: a window back with its own full-screen attributes, Open Apps as Windows on or off");
        CHECK(!MSBDSMJoinArrivesFullScreen(YES, NO, NO) && !MSBDSMJoinArrivesFullScreen(YES, YES, NO), "arrives: a window back as a window: nothing leaves (windows over a full-screen app stay)");

        // 2. as built: the stage's full-screen window and the bar's "front is full screen"
        NSDictionary *ki003 = @{ kNotes: A(YES, 11), kSafari: A(YES, 10) };   // (Notes back, newest + 1; Safari still full screen)
        NSArray *orders[2] = { @[kSafari, kNotes], @[kNotes, kSafari] };
        int frontFull = 0;
        for (int o = 0; o < 2; o++) {
            TStage *st = S(orders[o], ki003);
            gFrontStage = st; gFrontKey = kNotes;
#if MSBD_SM_ONE_FULLSCREEN_SHIPPED
            NSString *full = DMSMFullScreenKeyIn(st);
            CHECK([full isEqualToString:kNotes], o ? "missing-lights state, Notes met first: the stage's full-screen window is Notes (the newest)" : "missing-lights state, Safari met first: the stage's full-screen window is Notes (the newest)");
            CHECK(DMSMFrontIsFullScreen(), o ? "missing-lights state, Notes met first: front is full screen (lights in the bar)" : "missing-lights state, Safari met first: front is full screen (lights in the bar)");
#endif
            frontFull += DMSMFrontIsFullScreen() ? 1 : 0;
        }
#if !MSBD_SM_ONE_FULLSCREEN_SHIPPED
        CHECK(frontFull == 1, "held (1.8.9.5): the dictionary's order decides -- one order loses the lights (the missing-lights bug)");
#else
        CHECK(frontFull == 2, "both orders: lights in the bar");
#endif
        // the reverse (Safari back over Notes)
        NSDictionary *rev = @{ kNotes: A(YES, 10), kSafari: A(YES, 11) };
        for (int o = 0; o < 2; o++) { TStage *st = S(orders[o], rev); gFrontStage = st; gFrontKey = kSafari;
#if MSBD_SM_ONE_FULLSCREEN_SHIPPED
            CHECK([DMSMFullScreenKeyIn(st) isEqualToString:kSafari] && DMSMFrontIsFullScreen(), "reverse: Safari back over Notes -- Safari's lights, both orders");
#endif
        }
        // one full-screen window (the normal case): the same answer as before, in any order
        NSDictionary *one = @{ kNotes: A(NO, 12), kSafari: A(YES, 10), kClock: A(NO, 11) };
        NSArray *o3[3] = { @[kNotes, kSafari, kClock], @[kSafari, kClock, kNotes], @[kClock, kNotes, kSafari] };
        for (int o = 0; o < 3; o++) CHECK([DMSMFullScreenKeyIn(S(o3[o], one)) isEqualToString:kSafari], "one full-screen window: it, in any order");
        // a window in front of the full-screen app: the front is a window (its own title bar's lights), as before
        gFrontStage = S(o3[0], one); gFrontKey = kNotes;
        CHECK(!DMSMFrontIsFullScreen(), "a window (Notes, newest) over the full-screen Safari: front is not full screen (Notes' title bar has the lights)");
        // floating window over two full-screen ones: the newest full-screen one is the backdrop
        NSDictionary *flo = @{ kClock: A(NO, 12), kNotes: A(YES, 11), kSafari: A(YES, 10) };
        for (int o = 0; o < 2; o++) {
            TStage *st = S(o ? @[kSafari, kNotes, kClock] : @[kClock, kNotes, kSafari], flo);
#if MSBD_SM_ONE_FULLSCREEN_SHIPPED
            CHECK([DMSMFullScreenKeyIn(st) isEqualToString:kNotes], "a window over two full-screen ones: the newer full-screen one is the stage's");
#endif
            gFrontStage = st; gFrontKey = kClock;
            CHECK(!DMSMFrontIsFullScreen(), "and the window in front keeps its own lights");
        }
        // same time: the smaller key, either order
#if MSBD_SM_ONE_FULLSCREEN_SHIPPED
        NSDictionary *tie = @{ kNotes: A(YES, 10), kSafari: A(YES, 10) };
        CHECK([DMSMFullScreenKeyIn(S(orders[0], tie)) isEqualToString:kNotes] && [DMSMFullScreenKeyIn(S(orders[1], tie)) isEqualToString:kNotes], "the same time: the smaller key in both orders");
#endif
        CHECK(DMSMFullScreenKeyIn(S(@[kNotes, kClock], @{ kNotes: A(NO, 1), kClock: A(NO, 2) })) == nil, "no full-screen window: nil");
#if MSBD_SM_ONE_FULLSCREEN_SHIPPED
        // full screen by its attributes, but it keeps the iPad's shape on the TV (a game): its title bar stays, with its lights
        NSDictionary *game = @{ kSafari: A(YES, 12), kNotes: A(YES, 11), kClock: A(NO, 10) };
        TStage *tv = S(@[kSafari, kNotes, kClock], game); gFrontStage = tv; gFrontKey = kSafari;
        gCards = [@{ kSafari: Card(NO, YES, NO) } mutableCopy];
        CHECK([DMSMFullScreenKeyIn(tv) isEqualToString:kNotes] && !DMSMFrontIsFullScreen(), "a full-screen app in the iPad's shape on the TV, its title bar shown: a window, no lights in the bar too");
        gCards[kSafari] = Card(YES, YES, NO);
        CHECK([DMSMFullScreenKeyIn(tv) isEqualToString:kSafari] && DMSMFrontIsFullScreen(), "... it covers the display now (its title bar goes with this layout): lights in the bar");
        gCards[kSafari] = Card(NO, YES, YES);
        CHECK(DMSMFrontIsFullScreen(), "... no title bar shown on it: lights in the bar, never none at all");
        gCards[kSafari] = Card(NO, NO, NO);
        CHECK(DMSMFrontIsFullScreen(), "... a card that never had a title bar: the same");
        gCards = nil;
        CHECK(DMSMFrontIsFullScreen(), "... no card drawn: what its attributes say");
#endif
        CHECK(DMSMFullScreenKeyIn(S(@[], @{})) == nil && DMSMFullScreenKeyIn(nil) == nil, "an empty stage, no stage: nil");

#if MSBD_SM_ONE_FULLSCREEN_SHIPPED
        // 3. as built: every other full-screen window of the desktop leaves, once per stage
        TStage *s1 = S(@[kSafari, kClock], @{ kSafari: A(YES, 10), kClock: A(NO, 9) });
        TStage *s2 = S(@[@"com.apple.Maps|sceneID:com.apple.Maps-default"], @{ @"com.apple.Maps|sceneID:com.apple.Maps-default": A(YES, 8) });
        NSArray *others = @[ @[s1, kSafari, A(YES, 10), kSafari], @[s1, kClock, A(NO, 9), kClock], @[s2, @"m", A(YES, 8), @"com.apple.Maps|sceneID:com.apple.Maps-default"] ];
        gDismissed = [NSMutableArray array];
        DMMSWSMDismissOtherFullScreen(others, kNotes);
        CHECK(gDismissed.count == 2 && gDismissed[0][0] == s1 && gDismissed[1][0] == s2 && [gDismissed[0][1] isEqualToString:kNotes], "Notes back full screen: Safari's stage and Maps' stage both asked to send their full-screen window away (keep Notes)");
        gDismissed = [NSMutableArray array];
        DMMSWSMDismissOtherFullScreen(@[ @[s1, kSafari, A(YES, 10), kSafari], @[s1, @"x", A(YES, 7), @"com.apple.other|sceneID:x"] ], kNotes);
        CHECK(gDismissed.count == 1, "two full-screen windows in one stage: that stage asked once");
        gDismissed = [NSMutableArray array];
        DMMSWSMDismissOtherFullScreen(@[ @[s1, kClock, A(NO, 9), kClock] ], kNotes);
        CHECK(gDismissed.count == 0, "only windows on the desktop: nothing leaves");
        gDismissed = [NSMutableArray array];
        DMMSWSMDismissOtherFullScreen(@[ @[s1, kNotes, A(YES, 10), kNotes] ], kNotes);
        DMMSWSMDismissOtherFullScreen(@[ @[s1, kNotes, A(YES, 10), kNotes] ], @"com.apple.mobilenotes");
        CHECK(gDismissed.count == 0, "the window that stays (its key, or its app's) is never sent away");
        DMMSWSMDismissOtherFullScreen(@[ @[s1], @[] ], kNotes);
        DMMSWSMDismissOtherFullScreen(@[], kNotes);
        CHECK(gDismissed.count == 0, "short rows and no windows: nothing");
#endif
    }
    printf("test-smonefull%s: %d passed, %d failed\n", MSBD_SM_ONE_FULLSCREEN_SHIPPED ? "" : " (held)", gPass, gFail);
    return gFail ? 1 : 0;
}
