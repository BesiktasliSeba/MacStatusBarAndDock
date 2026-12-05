// statusbar/WindowPin.h -- Pin Window (Keep It on Top) across Stage Manager (ours & stock),
// Aerial, Zetsu, MilkyWay4, and DMNativeWindow (1.8.9.2).
// Included near the end of statusbar/StatusBar.x after KeepCovered.h.
// Pure-C state & ordering model: common/WindowPin.h (tested by tools/test-windowpin.sh).
#pragma once
#include "../common/WindowPin.h"
#include "../common/HookTypes.h"

#define MSBD_PIN_PIECE "pinWindow"
// 1.8.9.4: Pin Window shipped (its Stage Manager tap-to-front card lookup fixed in DMPinSMTapCard). 0 = switched off and hidden: no menu row, no title-bar pin
// button or pill, no saved pins read, no Stage Manager hooks, no tick or native-layer work; every entry point below returns at its first line
// (and the Zetsu levels are the plain unpinned order, as before Pin Window). 1 = the feature as built. This constant is the only switch.
#define MSBD_PIN_WINDOW_SHIPPED 1

static MSBDPinState gWindowPinState;
static BOOL gWindowPinLoaded = NO;
static BOOL gWindowPinHooksIn = NO;
static BOOL gWindowPinSyncing = NO;
static __weak UIView *gPinActiveStageUnderneath = nil;
static dispatch_queue_t gWindowPinSaveQueue = nil;
static const void *kPinBtnKey = &kPinBtnKey;
static const void *kPinTargetKey = &kPinTargetKey;
static const void *kPinHiddenFSKey = &kPinHiddenFSKey;
static const void *kPinStockBadgeKey = &kPinStockBadgeKey;

static void DMPinEnsureSMHooks(void);
static void DMWindowPinRefreshAll(void);
static UIView *DMKeepCoveredActive(UIView *top);

__attribute__((noinline)) static BOOL DMWindowPinSkipped(void) {
    if (!MSBD_PIN_WINDOW_SHIPPED) return YES;
    if (!MSBDCrashSkipped(MSBD_PIN_PIECE)) return NO;
    if (gWindowPinState.count > 0) {
        MSBDPinInit(&gWindowPinState);
        unlink(MSBD_PIN_PLIST);
    }
    return YES;
}

static int DMPinCurrentDesktopIndex(UIScreen *scr) {
    if (scr && scr != [UIScreen mainScreen]) return -1;
    return DMMSWMulti() ? (int)DMMSWCurId() : -1;
}

static unsigned DMPinDisplayIndexForScreen(UIScreen *scr) {
    if (!scr || scr == [UIScreen mainScreen]) return 0u;
    NSString *dk = DMDispKeyOfScreen(scr);
    if (!dk.length) return 1u;
    uint32_t h = 2166136261u;
    for (const char *c = dk.UTF8String; c && *c; c++) { h ^= (uint8_t)*c; h *= 16777619u; }
    return (h % 100000u) + 1u;
}

__attribute__((noinline)) static void DMWindowPinSave(void) {
    NSMutableArray *arr = [NSMutableArray arrayWithCapacity:(NSUInteger)gWindowPinState.count];
    for (int i = 0; i < gWindowPinState.count; i++) {
        const MSBDPinEntry *e = &gWindowPinState.items[i];
        if (!e->key[0] || strncmp(e->key, "native:", 7) == 0) continue; // native pointer keys are session-scoped
        [arr addObject:@{
            @"key": @(e->key),
            @"display": @(e->display),
            @"desktop": @(e->desktopIndex),
            @"order": @(e->order)
        }];
    }
    NSArray *snapArr = [arr copy];
    uint64_t snapNext = gWindowPinState.nextOrder;
    if (!gWindowPinSaveQueue) {
        gWindowPinSaveQueue = dispatch_queue_create("com.besiktasliseba.msbd.windowpinsave",
            dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_UTILITY, 0));
    }
    dispatch_async(gWindowPinSaveQueue, ^{
        if (!snapArr.count) {
            unlink(MSBD_PIN_PLIST);
            return;
        }
        NSDictionary *root = @{ @"items": snapArr, @"nextOrder": @(snapNext) };
        [root writeToFile:@MSBD_PIN_PLIST atomically:YES];
    });
}

__attribute__((noinline)) static void DMWindowPinEnsureLoaded(void) {
    if (!MSBD_PIN_WINDOW_SHIPPED || gWindowPinLoaded) return;   // (held: never loaded, so every check of gWindowPinLoaded below says no)
    gWindowPinLoaded = YES;
    MSBDPinInit(&gWindowPinState);
    if (DMWindowPinSkipped()) return;
    NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:@MSBD_PIN_PLIST];
    if (![d isKindOfClass:[NSDictionary class]]) return;
    NSArray *items = d[@"items"];
    if (![items isKindOfClass:[NSArray class]]) return;
    for (NSDictionary *it in items) {
        if (![it isKindOfClass:[NSDictionary class]]) continue;
        NSString *k = it[@"key"];
        if (![k isKindOfClass:[NSString class]] || !k.length) continue;
        unsigned disp = [it[@"display"] respondsToSelector:@selector(unsignedIntValue)] ? [it[@"display"] unsignedIntValue] : 0u;
        int desk = [it[@"desktop"] respondsToSelector:@selector(intValue)] ? [it[@"desktop"] intValue] : -1;
        MSBDPinAdd(&gWindowPinState, k.UTF8String, disp, desk);
    }
    if (gWindowPinState.count > 0) DMPinEnsureSMHooks();
}

static NSString *DMPinNativeKey(DMNativeWindow *w) {
    return w ? [NSString stringWithFormat:@"native:%p", w] : nil;
}

static NSString *DMPinStageKeyForBundle(NSString *bundle) {
    return bundle.length ? [@"stage:" stringByAppendingString:bundle] : nil;
}

static BOOL DMPinKeyVisibleNow(NSString *key, UIScreen *scr) {
    if (!key.length || !gWindowPinLoaded || gWindowPinState.count == 0) return NO;
    int idx = MSBDPinFindIndex(&gWindowPinState, key.UTF8String);
    if (idx < 0) return NO;
    return MSBDPinVisibleOnDesktop(&gWindowPinState.items[idx], DMPinDisplayIndexForScreen(scr), DMPinCurrentDesktopIndex(scr)) != 0;
}

// ---- Pin Button Action Target & Bar Button Sync ----
@interface DMPinBarButtonTarget : NSObject
@property (nonatomic, copy) NSString *pinKey;
- (void)dm_pinTapped:(UIButton *)sender;
@end
@implementation DMPinBarButtonTarget
- (void)dm_pinTapped:(UIButton *)sender {
    if (DMGARefuses(@"unpin window")) return;
    if (!self.pinKey.length) return;
    DMWindowPinEnsureLoaded();
    if (MSBDPinRemove(&gWindowPinState, self.pinKey.UTF8String)) {
        DMWindowPinSave();
        DMLog([NSString stringWithFormat:@"[pin] unpinned %@ via title-bar button", self.pinKey]);
        DMWindowPinRefreshAll();
    }
}
@end

static BOOL DMPinRectIsFinite(CGRect r) {
    return !CGRectIsNull(r) && !CGRectIsInfinite(r) &&
           isfinite(r.origin.x) && isfinite(r.origin.y) &&
           isfinite(r.size.width) && isfinite(r.size.height) &&
           r.size.width > 0.0 && r.size.height > 0.0;
}

static BOOL DMPinViewCoveredInParent(UIView *parent, UIView *view) {
    if (!parent || !view) return NO;
    NSArray<UIView *> *subs = parent.subviews;
    NSUInteger idx = [subs indexOfObjectIdenticalTo:view];
    if (idx == NSNotFound || idx + 1 >= subs.count) return NO;
    CGRect vf = view.frame;
    for (NSUInteger i = idx + 1; i < subs.count; i++) {
        UIView *sib = subs[i];
        if (!sib.hidden && sib.alpha > 0.01 && !CGRectIsEmpty(CGRectIntersection(sib.frame, vf))) return YES;
    }
    return NO;
}

__attribute__((noinline)) static void DMPinSyncBarButtonFrame(UIView *bar, NSString *pinKey, CGRect targetFrame, BOOL activeLook, BOOL bringOnlyWhenCovered) {
    if (!MSBD_PIN_WINDOW_SHIPPED || !bar) return;
    BOOL pinned = gWindowPinLoaded && !DMWindowPinSkipped() && pinKey.length && MSBDPinIsPinned(&gWindowPinState, pinKey.UTF8String);
    UIButton *btn = objc_getAssociatedObject(bar, kPinBtnKey);
    if (!pinned) {
        if (btn && !btn.hidden) btn.hidden = YES;
        return;
    }
    DMPinBarButtonTarget *tgt = objc_getAssociatedObject(bar, kPinTargetKey);
    if (!btn) {
        btn = [UIButton buttonWithType:UIButtonTypeCustom];
        btn.accessibilityLabel = @"Unpin Window";
        UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:11.5 weight:UIFontWeightSemibold];
        UIImage *img = [UIImage systemImageNamed:@"pin.fill" withConfiguration:cfg];
        [btn setImage:img forState:UIControlStateNormal];
        btn.pointerInteractionEnabled = DMButtonPointerEffects();
        tgt = [DMPinBarButtonTarget new];
        [btn addTarget:tgt action:@selector(dm_pinTapped:) forControlEvents:UIControlEventTouchUpInside];
        btn.frame = targetFrame;
        [bar addSubview:btn];
        objc_setAssociatedObject(bar, kPinBtnKey, btn, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(bar, kPinTargetKey, tgt, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    tgt.pinKey = pinKey;
    if (btn.superview != bar) [bar addSubview:btn];
    if (btn.hidden) btn.hidden = NO;
    UIColor *wantTint = activeLook ? [UIColor labelColor] : [UIColor secondaryLabelColor];
    if (![btn.tintColor isEqual:wantTint]) btn.tintColor = wantTint;
    if (fabs(btn.frame.origin.x - targetFrame.origin.x) > 0.25 || fabs(btn.frame.origin.y - targetFrame.origin.y) > 0.25 ||
        fabs(btn.frame.size.width - targetFrame.size.width) > 0.25 || fabs(btn.frame.size.height - targetFrame.size.height) > 0.25) {
        btn.frame = targetFrame;
    }
    if (bringOnlyWhenCovered) {
        if (DMPinViewCoveredInParent(bar, btn)) [bar bringSubviewToFront:btn];
    } else {
        if (bar.subviews.lastObject != btn) [bar bringSubviewToFront:btn];
    }
}

__attribute__((noinline)) static void DMPinSyncBarButton(UIView *bar, NSString *pinKey, BOOL lightsOnRight, BOOL activeLook) {
    if (!MSBD_PIN_WINDOW_SHIPPED || !bar) return;
    CGSize bs = bar.bounds.size;
    CGFloat bw = 28.0, bh = MAX(22.0, MIN(bs.height, 28.0));
    CGFloat bx = lightsOnRight ? 8.0 : MAX(8.0, bs.width - bw - 6.0);
    CGFloat by = round((bs.height - bh) / 2.0);
    DMPinSyncBarButtonFrame(bar, pinKey, CGRectMake(bx, by, bw, bh), activeLook, NO);
}

__attribute__((noinline)) static void DMPinSyncAerial5Stage(UIView *stage, CGRect lightsFrame, BOOL hide) {
    if (!MSBD_PIN_WINDOW_SHIPPED || !stage) return;
    NSString *pk = DMPinStageKeyForBundle(DMStageBundle(stage));
    BOOL pinned = !hide && gWindowPinLoaded && !DMWindowPinSkipped() && pk.length && DMPinKeyVisibleNow(pk, DMSnapScreenOf(stage));
    UIButton *btn = objc_getAssociatedObject(stage, kPinBtnKey);
    if (!pinned) {
        if (btn && !btn.hidden) btn.hidden = YES;
        return;
    }
    CGRect f = CGRectMake(MAX(8.0, stage.bounds.size.width - 34.0), lightsFrame.origin.y, 28.0, lightsFrame.size.height);
    DMPinSyncBarButtonFrame(stage, pk, f, [DMActiveBundleForLights() isEqualToString:DMStageBundle(stage)], YES);
}

// ---- Stock Stage Manager Top-Affordance Pin Pill (when Enable Windowing is OFF) ----
static UIView *DMPinFindDotsView(UIView *v, int depth) {
    if (!v || depth < 0) return nil;
    if ([NSStringFromClass([v class]) containsString:@"TopAffordanceDots"]) return v;
    for (UIView *sub in v.subviews) {
        UIView *found = DMPinFindDotsView(sub, depth - 1);
        if (found) return found;
    }
    return nil;
}

__attribute__((noinline)) static void DMPinSyncStockSMBadge(UIView *card, NSString *pinKey, int env) {
    if (!MSBD_PIN_WINDOW_SHIPPED || !card) return;
    BOOL show = !DMSMEngine() && env == 3 && gWindowPinLoaded && !DMWindowPinSkipped() && pinKey.length && DMPinKeyVisibleNow(pinKey, DMSnapScreenOf(card));
    UIButton *pill = objc_getAssociatedObject(card, kPinStockBadgeKey);
    if (!show) {
        if (pill && !pill.hidden) pill.hidden = YES;
        return;
    }
    DMPinBarButtonTarget *tgt = objc_getAssociatedObject(card, kPinTargetKey);
    if (!pill) {
        pill = [UIButton buttonWithType:UIButtonTypeCustom];
        pill.accessibilityLabel = @"Unpin Window";
        pill.layer.cornerRadius = 11.0;
        pill.layer.cornerCurve = kCACornerCurveContinuous;
        pill.clipsToBounds = YES;
        UIVisualEffectView *blur = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemChromeMaterial]];
        blur.frame = CGRectMake(0, 0, 22.0, 22.0);
        blur.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        blur.userInteractionEnabled = NO;
        [pill addSubview:blur];
        UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:10.5 weight:UIFontWeightSemibold];
        [pill setImage:[UIImage systemImageNamed:@"pin.fill" withConfiguration:cfg] forState:UIControlStateNormal];
        pill.tintColor = [UIColor labelColor];
        tgt = [DMPinBarButtonTarget new];
        [pill addTarget:tgt action:@selector(dm_pinTapped:) forControlEvents:UIControlEventTouchUpInside];
        [card addSubview:pill];
        objc_setAssociatedObject(card, kPinStockBadgeKey, pill, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(card, kPinTargetKey, tgt, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    tgt.pinKey = pinKey;
    if (pill.superview != card) [card addSubview:pill];
    pill.hidden = NO;
    UIView *dots = DMPinFindDotsView(card, 3);
    CGFloat x = round(card.bounds.size.width / 2.0 + 24.0), y = 6.0;
    if (dots && dots.window) {
        CGRect df = [card convertRect:dots.bounds fromView:dots];
        x = CGRectGetMaxX(df) + 6.0;
        y = round(CGRectGetMidY(df) - 11.0);
    }
    CGRect want = CGRectMake(x, MAX(4.0, y), 22.0, 22.0);
    if (!CGRectEqualToRect(pill.frame, want)) pill.frame = want;
    [card bringSubviewToFront:pill];
}

// ---- Stage Manager Card Z-Order + Hit-Test + Gesture Separation (Ours & Stock SM) ----
static int DMPinSMEnvForCard(UIView *card) {
    if (!card || !card.window) return 0;
    if (DMSMCardInSwitcher(card)) return 2;
    if (DMSMCardGoesHome(card)) return 1;
    long long env = 3;
    if (DMSwitcherEnvOfView(card, &env) && env > 0) return (int)env;
    return 3;
}

// The Stage Manager content views ordered while a window is pinned (by the layout hook, and by the pin itself before any layout: the first tap after
// a pin needs its stage too, 1.8.9.4 device check): DMPinSMCardAtTouch looks for the tapped card there.
static NSHashTable *gPinSMContentViews;
static void DMPinSMNoteContentView(UIView *contentView) {
    if (!contentView) return;
    if (!gPinSMContentViews) gPinSMContentViews = [NSHashTable weakObjectsHashTable];
    [gPinSMContentViews addObject:contentView];
}

__attribute__((noinline)) static void DMPinApplySMContentLayout(UIView *contentView) {
    if (!MSBD_PIN_WINDOW_SHIPPED || !contentView) return;
    BOOL hasPins = gWindowPinLoaded && !DMWindowPinSkipped() && gWindowPinState.count > 0;
    if (hasPins) DMPinSMNoteContentView(contentView);
    Class cardCls = objc_getClass("SBFluidSwitcherItemContainer");
    NSArray<UIView *> *subs = [contentView.subviews copy];
    NSMutableArray<UIView *> *pinnedCards = hasPins ? [NSMutableArray array] : nil;
    double maxUnpinnedStageZ = 0.0;
    BOOL haveUnpinnedStageZ = NO;

    for (UIView *sub in subs) {
        if (cardCls && ![sub isKindOfClass:cardCls]) continue;
        if (sub.layer.zPosition >= 4999.0) sub.layer.zPosition = 0.0;
        if (!hasPins) {
            UIButton *pill = objc_getAssociatedObject(sub, kPinStockBadgeKey);
            if (pill && !pill.hidden) pill.hidden = YES;
            continue;
        }
        NSString *ck = DMSMCardKey(sub);
        int env = DMPinSMEnvForCard(sub);
        UIScreen *scr = DMSnapScreenOf(sub);
        int rank = ck.length ? MSBDPinStageManagerPinRank(&gWindowPinState, ck.UTF8String, DMPinDisplayIndexForScreen(scr), DMPinCurrentDesktopIndex(scr), env) : 0;
        if (DMSMCardIsFullSize(sub) && rank > 0) {
            // Entered full-screen -> auto-unpin cleanly per MSBDPinOnLifecycle!
            MSBDPinOnLifecycle(&gWindowPinState, ck.UTF8String, 0, 1, 0);
            DMWindowPinSave();
            rank = 0;
        }
        if (rank > 0 && !sub.hidden && sub.alpha > 0.01) {
            [pinnedCards addObject:sub];
        } else if (env == 3 && !sub.hidden && sub.alpha > 0.01 && fabs(sub.layer.zPosition) <= 100.0) {
            if (!haveUnpinnedStageZ || sub.layer.zPosition > maxUnpinnedStageZ) {
                maxUnpinnedStageZ = sub.layer.zPosition;
                haveUnpinnedStageZ = YES;
            }
        }
        DMPinSyncStockSMBadge(sub, ck, env);
        for (DMSMTitleBar *bar in gSMBars.allObjects) {
            if (bar.card == sub) {
                BOOL active = [ck isEqualToString:DMSMFrontWindowKey()];
                DMPinSyncBarButton(bar, ck, NO, active);
            }
        }
    }

    if (pinnedCards.count > 0 && !gMSWOpen && !gMSWSwitching) {
        double safeZ = MSBDPinSafeStagePlaneZ(haveUnpinnedStageZ ? maxUnpinnedStageZ : 0.0, contentView.layer.sublayerTransform.m34);
        [pinnedCards sortUsingComparator:^NSComparisonResult(UIView *a, UIView *b) {
            int ra = MSBDPinRank(&gWindowPinState, DMSMCardKey(a).UTF8String);
            int rb = MSBDPinRank(&gWindowPinState, DMSMCardKey(b).UTF8String);
            return ra < rb ? NSOrderedAscending : (ra > rb ? NSOrderedDescending : NSOrderedSame);
        }];
        for (UIView *pv in pinnedCards) {
            if (fabs(pv.layer.zPosition - safeZ) > 0.01) pv.layer.zPosition = safeZ;
        }
        // Only reorder subviews if pinnedCards are not already the topmost card siblings in ascending rank order
        NSMutableArray<UIView *> *allCards = [NSMutableArray array];
        for (UIView *sub in contentView.subviews) {
            if ((!cardCls || [sub isKindOfClass:cardCls]) && !sub.hidden && sub.alpha > 0.01) [allCards addObject:sub];
        }
        BOOL alreadyTop = (allCards.count >= pinnedCards.count);
        if (alreadyTop) {
            NSUInteger base = allCards.count - pinnedCards.count;
            for (NSUInteger i = 0; i < pinnedCards.count; i++) {
                if (allCards[base + i] != pinnedCards[i]) { alreadyTop = NO; break; }
            }
        }
        if (!alreadyTop) {
            for (UIView *pv in pinnedCards) [contentView bringSubviewToFront:pv];
        }
    }
}

__attribute__((noinline)) static BOOL DMPinTouchInsideHigherPinnedCard(UIView *candidateCard, UITouch *touch) {
    if (!gWindowPinLoaded || DMWindowPinSkipped() || gWindowPinState.count == 0 || !touch || !touch.window) return NO;
    UIScreen *scr = touch.window.screen ?: [UIScreen mainScreen];
    CGPoint sp = [touch.window convertPoint:[touch locationInView:nil] toCoordinateSpace:scr.coordinateSpace];
    NSString *candKey = candidateCard ? DMSMCardKey(candidateCard) : nil;
    int candRank = candKey.length ? MSBDPinRank(&gWindowPinState, candKey.UTF8String) : 0;
    Class cardCls = objc_getClass("SBFluidSwitcherItemContainer");
    for (UIView *card in gSMCards.allObjects) {
        if (!card.window || card.hidden || card.alpha < 0.01 || (cardCls && ![card isKindOfClass:cardCls])) continue;
        if (DMSnapScreenOf(card) != scr || DMPinSMEnvForCard(card) != 3) continue;
        NSString *pk = DMSMCardKey(card);
        if (!pk.length || !DMPinKeyVisibleNow(pk, scr)) continue;
        int pRank = MSBDPinRank(&gWindowPinState, pk.UTF8String);
        if (pRank <= candRank) continue;
        CGRect r = [card convertRect:card.bounds toCoordinateSpace:scr.coordinateSpace];
        if (!DMPinRectIsFinite(r)) continue;
        if (DMSMEngine()) r = CGRectMake(r.origin.x, r.origin.y - kSMBarH, r.size.width, r.size.height + kSMBarH);
        if (CGRectContainsPoint(r, sp)) return YES;
    }
    return NO;
}

static void (*o_DMPinSMContentLayout)(UIView *, SEL);
__attribute__((noinline)) static void DMPinSMContentLayout(UIView *self, SEL _cmd) {
    o_DMPinSMContentLayout(self, _cmd);
    if (!gWindowPinLoaded || gWindowPinState.count == 0) return;
    DMPinApplySMContentLayout(self);
}

// The window card at a touch's point (1.8.9.4, read on the 17.5.1 iPad: the tap-to-front recognizer and the touch are both on SpringBoard's
// UISystemGestureView, in the system gesture window, so neither view is in a card): among the cards of the content views ordered with a pin, on
// the touch's screen and on the stage (not the App Switcher), the one on top there -- the highest zPosition, then the later subview --, our title
// bar above a card counted with it (Stage Manager engine). nil when none.
__attribute__((noinline)) static UIView *DMPinSMCardAtTouch(UITouch *t) {
    if (!t.window) return nil;
    UIScreen *scr = t.window.screen ?: [UIScreen mainScreen];
    CGPoint sp = [t.window convertPoint:[t locationInView:nil] toCoordinateSpace:scr.coordinateSpace];
    Class cardCls = objc_getClass("SBFluidSwitcherItemContainer");
    UIView *best = nil;
    double bestZ = 0.0;
    for (UIView *content in gPinSMContentViews.allObjects) {
        if (!content.window || content.window.hidden || content.hidden || DMSnapScreenOf(content) != scr) continue;   // (a stage shown on the touch's screen)
        for (UIView *card in content.subviews) {
            if ((cardCls && ![card isKindOfClass:cardCls]) || card.hidden || card.alpha < 0.01 || DMPinSMEnvForCard(card) != 3) continue;
            CGRect r = [card convertRect:card.bounds toCoordinateSpace:scr.coordinateSpace];
            if (!DMPinRectIsFinite(r)) continue;
            if (DMSMEngine()) r = CGRectMake(r.origin.x, r.origin.y - kSMBarH, r.size.width, r.size.height + kSMBarH);
            if (!CGRectContainsPoint(r, sp)) continue;
            double z = card.layer.zPosition;
            if (!best || z >= bestZ) { best = card; bestZ = z; }
        }
    }
    return best;
}

// The window card a tap-to-front question is about (1.8.9.4; on iPadOS 17.5.1, 16.7.7 and 18.5: with a window pinned, a tap on a window
// behind it aborted SpringBoard into Safe Mode, "-[_UIPassthroughTapGestureRecognizer superview]: unrecognized selector"). iPadOS asks
// -[SBFluidSwitcherGestureManager _shouldTapToBringItemContainerForward:receiveTouch:] from gestureRecognizer:shouldReceiveTouch: with the tap's
// recognizer and the touch (the Stage Manager engine's and the Dock's own hooks of it take it so); its bare types, "B@:@@", cannot tell a recognizer
// from a view, so each argument's class is asked here. The card is the one the touch is in (what the tap brings forward), else the one the recognizer
// sits in, else the one under the touch's point; a view passed is read as its own card. nil when none: no card is ranked, noted or ordered then.
__attribute__((noinline)) static UIView *DMPinSMTapCard(id arg, UITouch *t) {   // (out of line: a fault here is Pin Window's)
    if ([arg isKindOfClass:[UIView class]]) return DMSMCardOfView((UIView *)arg);
    UIView *card = t ? DMSMCardOfView(t.view) : nil;
    if (!card && [arg isKindOfClass:[UIGestureRecognizer class]]) card = DMSMCardOfView(((UIGestureRecognizer *)arg).view);
    if (!card && t) card = DMPinSMCardAtTouch(t);   // (the touch's point: the 17.5.1 iPad gives both views as UISystemGestureView)
    return card;
}

static BOOL (*o_DMPinSMTapForward)(id, SEL, id, id);
__attribute__((noinline)) static BOOL DMPinSMTapForward(id self, SEL _cmd, id gesture, id touch) {
    UIView *card = nil;
    if (gWindowPinLoaded && gWindowPinState.count > 0) {
        UITouch *t = [touch isKindOfClass:[UITouch class]] ? (UITouch *)touch : nil;
        card = DMPinSMTapCard(gesture, t);
        if (DMPinTouchInsideHigherPinnedCard(card, t)) return NO;   // (a pinned window above the card covers the touch: it stays the touch's)
        NSString *ck = card ? DMSMCardKey(card) : nil;
        if (ck.length && MSBDPinTouch(&gWindowPinState, ck.UTF8String)) DMWindowPinSave();
    }
    BOOL res = o_DMPinSMTapForward(self, _cmd, gesture, touch);   // (Apple's question with its own arguments)
#if DEBUG
    if (gWindowPinLoaded && gWindowPinState.count > 0 && DMTestFlag("/tmp/macstatusbar-debug"))
        DMLog([NSString stringWithFormat:@"[pin] tap to front: %@ on %@, touch in %@, card %@ -> %d", NSStringFromClass([gesture class]),
               [gesture isKindOfClass:[UIGestureRecognizer class]] ? NSStringFromClass([((UIGestureRecognizer *)gesture).view class]) : @"-",
               [touch isKindOfClass:[UITouch class]] ? NSStringFromClass([((UITouch *)touch).view class]) : @"-", card ? (DMSMCardKey(card) ?: @"?") : @"none", res]);
#endif
    UIView *content = res && gWindowPinLoaded && gWindowPinState.count > 0 ? card.superview : nil;
    if (content) {   // (the card Apple brings forward goes over the pinned ones: they are put back on top)
        __weak UIView *wsv = content;
        dispatch_async(dispatch_get_main_queue(), ^{ if (wsv) DMPinApplySMContentLayout(wsv); });
    }
    return res;
}

__attribute__((noinline)) static void DMPinAfterSMClickForward(id gesture) {
    UIView *v = [gesture isKindOfClass:[UIGestureRecognizer class]] ? ((UIGestureRecognizer *)gesture).view : ([gesture isKindOfClass:[UIView class]] ? (UIView *)gesture : nil);
    UIView *card = v ? DMSMCardOfView(v) : nil;
    if (card) {
        NSString *ck = DMSMCardKey(card);
        if (ck.length && MSBDPinTouch(&gWindowPinState, ck.UTF8String)) DMWindowPinSave();
        if (card.superview) {
            __weak UIView *wsv = card.superview;
            dispatch_async(dispatch_get_main_queue(), ^{ if (wsv) DMPinApplySMContentLayout(wsv); });
        }
    }
}

static BOOL (*o_DMPinSMClickForward)(id, SEL, id);
__attribute__((noinline)) static BOOL DMPinSMClickForward(id self, SEL _cmd, id gesture) {
    BOOL orig = o_DMPinSMClickForward(self, _cmd, gesture);
    if (orig && gWindowPinLoaded && gWindowPinState.count > 0) DMPinAfterSMClickForward(gesture);
    return orig;
}

static BOOL DMPinMethodTypesOK(Class cls, SEL sel, const char *wantBare) {
    Method m = cls && sel ? class_getInstanceMethod(cls, sel) : NULL;
    if (!m || !wantBare) return NO;
    char bare[160];
    return MSBDHookBareTypes(method_getTypeEncoding(m), bare, sizeof(bare)) && strcmp(bare, wantBare) == 0;
}

__attribute__((noinline)) static void DMPinEnsureSMHooks(void) {
    if (!MSBD_PIN_WINDOW_SHIPPED || gWindowPinHooksIn || DMWindowPinSkipped()) return;
    Class contentCls = objc_getClass("SBFluidSwitcherContentView");
    Class gmCls = objc_getClass("SBFluidSwitcherGestureManager");
    if (!contentCls) return;
    gWindowPinHooksIn = YES;
    SEL sLayout = @selector(layoutSubviews);
    if (DMPinMethodTypesOK(contentCls, sLayout, "v@:")) {
        MSHookMessageEx(contentCls, sLayout, (IMP)DMPinSMContentLayout, (IMP *)&o_DMPinSMContentLayout);
    }
    // (no hit-test hook: the pinned cards are the content view's last subviews, in rank order (DMPinApplySMContentLayout), so UIKit's own
    //  hit test reaches them first. The one written for 1.8.9.2 checked "@@:{{dd}}@", which no iPadOS has ("@@:{dd}@"), and never went in.)
    if (gmCls) {
        SEL sTap = NSSelectorFromString(@"_shouldTapToBringItemContainerForward:receiveTouch:");
        if ([gmCls instancesRespondToSelector:sTap] && DMPinMethodTypesOK(gmCls, sTap, "B@:@@")) {
            MSHookMessageEx(gmCls, sTap, (IMP)DMPinSMTapForward, (IMP *)&o_DMPinSMTapForward);
        }
        SEL sClick = NSSelectorFromString(@"_shouldBeginClickDownToBringItemContainerForwardGesture:");
        if ([gmCls instancesRespondToSelector:sClick] && DMPinMethodTypesOK(gmCls, sClick, "B@:@")) {
            MSHookMessageEx(gmCls, sClick, (IMP)DMPinSMClickForward, (IMP *)&o_DMPinSMClickForward);
        }
    }
    DM_FEATURE_MARK("pin-window-sm-hooks");
    DMLog(@"[pin] Stage Manager pin hooks installed");
}

// ---- Aerial, MilkyWay4 & Zetsu Pin Ordering + Active App Focus Separation ----
static NSString *DMPinKeyForEngineStage(UIView *stage) {
    if (!stage) return nil;
    if (DMIsZetsuWindow(stage)) return DMPinStageKeyForBundle(DMZetsuWindowBundle((UIWindow *)stage));
    if (DMActiveEngine() == DMEngineMilkyWay && [stage respondsToSelector:@selector(bundleIdentifier)]) {
        return DMPinStageKeyForBundle([(AXWindowView *)stage bundleIdentifier]);
    }
    return DMPinStageKeyForBundle(DMStageBundle(stage));
}

__attribute__((noinline)) static BOOL DMWindowPinHasVisibleStageOnEngine(void) {
    if (!MSBD_PIN_WINDOW_SHIPPED || !gWindowPinLoaded || DMWindowPinSkipped() || gWindowPinState.count == 0 || DMSMEngine()) return NO;
    if (DMActiveEngine() == DMEngineZetsu) {
        for (UIWindow *w in DMZetsuWindows()) {
            NSString *pk = DMPinKeyForEngineStage(w);
            if (pk.length && DMPinKeyVisibleNow(pk, DMSnapScreenOf(w)) && !DMStageMinimized(w)) return YES;
        }
        return NO;
    }
    NSArray<UIView *> *stages = DMAerialStages();
    for (UIView *st in stages) {
        if (!st || st.hidden || DMStageMinimized(st)) continue;
        NSString *pk = DMPinKeyForEngineStage(st);
        if (pk.length && DMPinKeyVisibleNow(pk, DMSnapScreenOf(st))) return YES;
    }
    return NO;
}

__attribute__((noinline)) static void DMWindowPinKeepStagesOnTop(void) {
    if (!MSBD_PIN_WINDOW_SHIPPED || gWindowPinSyncing || !gWindowPinLoaded || DMWindowPinSkipped() || gWindowPinState.count == 0 || DMSMEngine()) return;
    if (DMActiveEngine() == DMEngineZetsu) { DMZetsuApplyLevels(); return; }
    gWindowPinSyncing = YES;
    NSArray<UIView *> *stages = DMAerialStages();
    BOOL fsHideUnpinned = DMFullScreenAppInFront() && ((gWindowsBehindApps || gFullScreenRaised) && !gWindowsPinnedForward);
    NSMutableArray<UIView *> *pinnedViews = [NSMutableArray array];
    for (UIView *st in stages) {
        if (!st || DMStageMinimized(st) || [objc_getAssociatedObject(st, kStageClosingKey) boolValue]) continue;
        NSString *pk = DMPinKeyForEngineStage(st);
        BOOL isPinned = pk.length && DMPinKeyVisibleNow(pk, DMSnapScreenOf(st));
        if (isPinned) {
            if ([objc_getAssociatedObject(st, kPinHiddenFSKey) boolValue]) {
                st.hidden = NO;
                objc_setAssociatedObject(st, kPinHiddenFSKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
            [pinnedViews addObject:st];
        } else if (fsHideUnpinned && gWindowPinState.count > 0 && DMWindowPinHasVisibleStageOnEngine()) {
            if (!st.hidden) {
                st.hidden = YES;
                objc_setAssociatedObject(st, kPinHiddenFSKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
        } else if ([objc_getAssociatedObject(st, kPinHiddenFSKey) boolValue]) {
            st.hidden = NO;
            objc_setAssociatedObject(st, kPinHiddenFSKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
    }
    [pinnedViews sortUsingComparator:^NSComparisonResult(UIView *a, UIView *b) {
        int ra = MSBDPinRank(&gWindowPinState, DMPinKeyForEngineStage(a).UTF8String);
        int rb = MSBDPinRank(&gWindowPinState, DMPinKeyForEngineStage(b).UTF8String);
        return ra < rb ? NSOrderedAscending : (ra > rb ? NSOrderedDescending : NSOrderedSame);
    }];
    // (per parent, moved only when its pinned stages do not already end its subviews in rank order: then each brought up once, lowest first.
    //  Each one asked alone before, two pinned stages in one parent were swapped on every tick: MSBDPinTailInOrder)
    NSMutableArray<UIView *> *parents = [NSMutableArray array];
    for (UIView *pv in pinnedViews) {
        if (pv.superview && [parents indexOfObjectIdenticalTo:pv.superview] == NSNotFound) [parents addObject:pv.superview];
    }
    for (UIView *parent in parents) {
        NSArray<UIView *> *subs = parent.subviews;
        long idx[MSBD_PIN_MAX];
        int n = 0;
        BOOL over = NO;
        for (UIView *pv in pinnedViews) {
            if (pv.superview != parent) continue;
            if (n >= MSBD_PIN_MAX) { over = YES; break; }
            NSUInteger i = [subs indexOfObjectIdenticalTo:pv];
            idx[n++] = i == NSNotFound ? -1 : (long)i;
        }
        if (!over && MSBDPinTailInOrder(idx, n, (long)subs.count)) continue;
        for (UIView *pv in pinnedViews) {
            if (pv.superview == parent) [parent bringSubviewToFront:pv];
        }
    }
    gWindowPinSyncing = NO;
}

__attribute__((noinline)) static void DMWindowPinNoteStageRaised(UIView *stage) {
    if (!MSBD_PIN_WINDOW_SHIPPED || gWindowPinSyncing || !stage || !gWindowPinLoaded || DMWindowPinSkipped() || gWindowPinState.count == 0) return;
    NSString *pk = DMPinKeyForEngineStage(stage);
    if (pk.length && MSBDPinIsPinned(&gWindowPinState, pk.UTF8String)) {
        gPinActiveStageUnderneath = nil;
        MSBDPinTouch(&gWindowPinState, pk.UTF8String);
        DMWindowPinSave();
    } else {
        gPinActiveStageUnderneath = stage;
    }
    DMWindowPinKeepStagesOnTop();
}

__attribute__((noinline)) static UIView *DMWindowPinActiveStage(UIView *top) {
    if (!MSBD_PIN_WINDOW_SHIPPED || !top || !gWindowPinLoaded || DMWindowPinSkipped() || gWindowPinState.count == 0) return top;
    NSString *topKey = DMPinKeyForEngineStage(top);
    if (!topKey.length || !MSBDPinIsPinned(&gWindowPinState, topKey.UTF8String)) return top;
    UIView *under = gPinActiveStageUnderneath;
    if (under && !under.hidden && under.alpha > 0.05 && !DMStageMinimized(under) && ![objc_getAssociatedObject(under, kStageClosingKey) boolValue]) {
        return under;
    }
    return top;
}

__attribute__((noinline)) static void DMWindowPinApplyZetsuLevels(NSArray<UIWindow *> *ordered, CGFloat unpinnedTop) {
    if (!ordered.count) return;
    NSMutableArray<UIWindow *> *unpinned = [NSMutableArray array];
    NSMutableArray<UIWindow *> *pinned = [NSMutableArray array];
    BOOL pinsOn = MSBD_PIN_WINDOW_SHIPPED && gWindowPinLoaded && !DMWindowPinSkipped() && gWindowPinState.count > 0;   // (held or none pinned: the plain order)
    for (UIWindow *w in ordered) {
        NSString *pk = pinsOn ? DMPinKeyForEngineStage(w) : nil;
        if (pinsOn && pk.length && DMPinKeyVisibleNow(pk, DMSnapScreenOf(w)) && !DMStageMinimized(w)) {
            [pinned addObject:w];
        } else {
            [unpinned addObject:w];
        }
    }
    [pinned sortUsingComparator:^NSComparisonResult(UIWindow *a, UIWindow *b) {
        int ra = MSBDPinRank(&gWindowPinState, DMPinKeyForEngineStage(a).UTF8String);
        int rb = MSBDPinRank(&gWindowPinState, DMPinKeyForEngineStage(b).UTF8String);
        return ra < rb ? NSOrderedAscending : (ra > rb ? NSOrderedDescending : NSOrderedSame);
    }];
    CGFloat pTop = MIN(kZetsuFrontLevel, kMenuWindowLevel - 2.5);
    if (pinned.count) {
        UIWindow *menuHost = gOverlay.window;
        if (menuHost) pTop = MIN(pTop, menuHost.windowLevel - 0.5);
        if (gDockMenuOpen) pTop = MIN(pTop, kBelowDockLevel);
    }
    CGFloat uTop = pinned.count ? MIN(unpinnedTop, pTop - 0.01 * (CGFloat)pinned.count) : unpinnedTop;
    for (NSUInteger i = 0; i < unpinned.count; i++) {
        UIWindow *w = unpinned[i];
        CGFloat want = uTop - 0.01 * (CGFloat)(unpinned.count - 1 - i);
        if (fabs(w.windowLevel - want) > 0.0001) w.windowLevel = want;
        objc_setAssociatedObject(w, kZetsuLevelKey, @(want), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (pinned.count) {
        for (NSUInteger i = 0; i < pinned.count; i++) {
            UIWindow *w = pinned[i];
            CGFloat want = pTop - 0.01 * (CGFloat)(pinned.count - 1 - i);
            if (fabs(w.windowLevel - want) > 0.0001) w.windowLevel = want;
            objc_setAssociatedObject(w, kZetsuLevelKey, @(want), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
    }
}

// ---- NativeWindow Floating Layer (`gNativePinnedLayer`) & Cutout Mask on `gNativeLayer` ----
static UIWindow *DMPinEnsureNativePinnedLayer(void) {
    if (gNativePinnedLayer) return gNativePinnedLayer;
    (void)DMNativeLayer(); // ensures MSBNativeLayer class is registered once!
    Class sub = objc_getClass("MSBNativeLayer");
    SEL initRole = NSSelectorFromString(@"initWithRole:debugName:");
    if (!sub || ![sub instancesRespondToSelector:initRole]) return nil;
    @try {
        UIWindow *w = ((id (*)(id, SEL, id, id))objc_msgSend)([sub alloc], initRole, @"SBFTraitsParticipantRoleRecordingIndicator", @"MacStatusBarPinnedNativeWindows");
        w.backgroundColor = [UIColor clearColor];
        w.windowLevel = kNWBackLevel;
        w.hidden = YES;
        if (!w.rootViewController) w.rootViewController = [UIViewController new];
        w.rootViewController.view.backgroundColor = [UIColor clearColor];
        gNativePinnedRotator = [UIView new];
        gNativePinnedRotator.backgroundColor = [UIColor clearColor];
        [w.rootViewController.view addSubview:gNativePinnedRotator];
        gNativePinnedLayer = w;
    } @catch (NSException *e) {}
    return gNativePinnedLayer;
}

static void DMPinCollectPinnedAppScreenRects(MSBDPinRect *outRects, int maxCount, int *outN) {
    int n = 0;
    if (!gWindowPinLoaded || DMWindowPinSkipped() || gWindowPinState.count == 0) { *outN = 0; return; }
    UIScreen *mainScr = [UIScreen mainScreen];
    if (DMSMEngine() || (DMActiveEngine() == DMEngineNone && gSMCheckOK && DMSMStageManagerOnNow())) {
        for (UIView *card in gSMCards.allObjects) {
            if (n >= maxCount || !card.window || card.hidden || card.alpha < 0.01 || DMSnapScreenOf(card) != mainScr) continue;
            if (DMPinSMEnvForCard(card) != 3) continue;
            NSString *ck = DMSMCardKey(card);
            if (!ck.length || !DMPinKeyVisibleNow(ck, mainScr)) continue;
            CGRect r = [card convertRect:card.bounds toCoordinateSpace:mainScr.coordinateSpace];
            if (!DMPinRectIsFinite(r)) continue;
            if (DMSMEngine()) r = CGRectMake(r.origin.x, r.origin.y - kSMBarH, r.size.width, r.size.height + kSMBarH);
            outRects[n++] = (MSBDPinRect){ r.origin.x, r.origin.y, r.size.width, r.size.height };
        }
    } else if (DMActiveEngine() == DMEngineZetsu) {
        for (UIWindow *zw in DMZetsuWindows()) {
            if (n >= maxCount || zw.hidden || DMStageMinimized(zw)) continue;
            NSString *pk = DMPinKeyForEngineStage(zw);
            if (!pk.length || !DMPinKeyVisibleNow(pk, mainScr)) continue;
            CGRect r = zw.frame;
            outRects[n++] = (MSBDPinRect){ r.origin.x, r.origin.y, r.size.width, r.size.height };
        }
    } else {
        NSArray<UIView *> *stages = DMAerialStages();
        for (UIView *st in stages) {
            if (n >= maxCount || !st || st.hidden || DMStageMinimized(st)) continue;
            NSString *pk = DMPinKeyForEngineStage(st);
            if (!pk.length || !DMPinKeyVisibleNow(pk, mainScr)) continue;
            CGRect r = DMKeepCoveredFrame(st);
            if (!CGRectIsNull(r) && !CGRectIsEmpty(r)) outRects[n++] = (MSBDPinRect){ r.origin.x, r.origin.y, r.size.width, r.size.height };
        }
    }
    *outN = n;
}

__attribute__((noinline)) static BOOL DMWindowPinBlocksUnpinnedNativePoint(UIWindow *layer, CGPoint layerPoint) {
    if (!MSBD_PIN_WINDOW_SHIPPED || !layer || layer != gNativeLayer || !gWindowPinLoaded || DMWindowPinSkipped() || gWindowPinState.count == 0) return NO;
    MSBDPinRect pRects[MSBD_PIN_MAX]; int nP = 0;
    DMPinCollectPinnedAppScreenRects(pRects, MSBD_PIN_MAX, &nP);
    if (nP <= 0) return NO;
    CGPoint sp = [layer convertPoint:layerPoint toCoordinateSpace:[UIScreen mainScreen].coordinateSpace];
    for (int i = 0; i < nP; i++) {
        if (sp.x >= pRects[i].x && sp.x <= pRects[i].x + pRects[i].w &&
            sp.y >= pRects[i].y && sp.y <= pRects[i].y + pRects[i].h) {
            return YES;
        }
    }
    return NO;
}

static void DMPinReparentNativeWindow(DMNativeWindow *w, UIView *destRotator) {
    if (!w || !destRotator || w.superview == destRotator) return;
    UIResponder *savedTyping = nil;
    if (w == gNativeActive && w.window) {
        UIResponder *fr = nil; @try { fr = [w.window valueForKey:@"firstResponder"]; } @catch (id e) {}
        if ([UIResponder dm_currentFirstResponderIsIn:w.window] && [fr isKindOfClass:[UIView class]] && [(UIView *)fr isDescendantOfView:w]) {
            savedTyping = fr;
        }
    }
    [destRotator addSubview:w];
    if (savedTyping && w.window) {
        if (!w.window.isKeyWindow) [w.window makeKeyWindow];
        [savedTyping becomeFirstResponder];
    }
}

__attribute__((noinline)) static void DMWindowPinSyncNative(void) {
    if (!MSBD_PIN_WINDOW_SHIPPED) return;   // (held: no pinned layer was ever made and the native layer's mask is never ours)
    if (!gWindowPinLoaded || DMWindowPinSkipped()) {
        if (gNativeLayer.layer.mask) gNativeLayer.layer.mask = nil;
        if (gNativePinnedLayer && !gNativePinnedLayer.hidden) gNativePinnedLayer.hidden = YES;
        return;
    }
    // Prune closed native windows from pin state
    NSMutableSet<NSString *> *liveNativeKeys = [NSMutableSet set];
    for (DMNativeWindow *w in gNativeWindows) [liveNativeKeys addObject:DMPinNativeKey(w)];
    BOOL pruned = NO;
    for (int i = gWindowPinState.count - 1; i >= 0; i--) {
        if (strncmp(gWindowPinState.items[i].key, "native:", 7) == 0) {
            NSString *nk = @(gWindowPinState.items[i].key);
            if (![liveNativeKeys containsObject:nk]) {
                MSBDPinRemove(&gWindowPinState, nk.UTF8String);
                pruned = YES;
            }
        }
    }
    if (pruned) DMWindowPinSave();

    // Reparent pinned vs unpinned DMNativeWindows and sync title-bar pin buttons
    NSMutableArray<DMNativeWindow *> *pinnedNative = [NSMutableArray array];
    MSBDPinRect unpinnedRects[16]; int nUnpinned = 0;
    for (DMNativeWindow *w in gNativeWindows) {
        NSString *nk = DMPinNativeKey(w);
        BOOL isPinned = nk.length && MSBDPinIsPinned(&gWindowPinState, nk.UTF8String);
        DMPinSyncBarButton(w.titleBar, nk, NO, w == gNativeActive);
        if (isPinned && !w.hidden) {
            [pinnedNative addObject:w];
        } else {
            if (gNativeRotator && w.superview == gNativePinnedRotator) DMPinReparentNativeWindow(w, gNativeRotator);
            if (!w.hidden && nUnpinned < 16 && gNativeRotator) {
                CGRect sr = [gNativeRotator convertRect:w.frame toCoordinateSpace:[UIScreen mainScreen].coordinateSpace];
                unpinnedRects[nUnpinned++] = (MSBDPinRect){ sr.origin.x, sr.origin.y, sr.size.width, sr.size.height };
            }
        }
    }

    if (pinnedNative.count > 0 && !gNativeAway) {
        UIWindow *pl = DMPinEnsureNativePinnedLayer();
        if (pl && gNativePinnedRotator) {
            if (pl.hidden) pl.hidden = NO;
            gNativePinnedRotator.userInteractionEnabled = YES;
            gNativePinnedRotator.alpha = gNativeRotator ? gNativeRotator.alpha : 1.0;
            // (its container undoes THIS layer's own lie, measured now that it is on screen: on iPadOS 16 it can lie unlike the native layer
            //  -- made hidden, it kept 768 x 1024 in landscape while the native layer was 1024 x 768 -- and the native layer's turn and size
            //  copied here drew pinned Finder / Trash windows sideways, GitHub #22. common/NativeTurn.h, NativeWindow.h DMNativeTurnRotator)
            DMNativeUpdateRotation();
            [pinnedNative sortUsingComparator:^NSComparisonResult(DMNativeWindow *a, DMNativeWindow *b) {
                int ra = MSBDPinRank(&gWindowPinState, DMPinNativeKey(a).UTF8String);
                int rb = MSBDPinRank(&gWindowPinState, DMPinNativeKey(b).UTF8String);
                return ra < rb ? NSOrderedAscending : (ra > rb ? NSOrderedDescending : NSOrderedSame);
            }];
            for (DMNativeWindow *pw in pinnedNative) {
                if (pw.superview != gNativePinnedRotator) DMPinReparentNativeWindow(pw, gNativePinnedRotator);
                [gNativePinnedRotator bringSubviewToFront:pw];
            }
            CGFloat want = MIN(DMNativeFrontLevel() + 0.3, kMenuWindowLevel - 1.5);
            UIWindow *menuHost = gOverlay.window;
            if (menuHost && menuHost != pl) want = MIN(want, menuHost.windowLevel - 0.5);
            if (gDockMenuOpen && gDockMenuWindow) want = MIN(want, gDockMenuWindow.windowLevel - 0.5);
            if (fabs(pl.windowLevel - want) > 0.001) pl.windowLevel = want;
        }
    } else if (gNativePinnedLayer && !gNativePinnedLayer.hidden) {
        if (gNativePinnedRotator) gNativePinnedRotator.userInteractionEnabled = NO;
        gNativePinnedLayer.hidden = YES;
    }

    // Even-odd cutout mask on gNativeLayer when an unpinned active DMNativeWindow overlaps a pinned app window
    MSBDPinRect pinnedAppRects[MSBD_PIN_MAX]; int nPinnedApps = 0;
    if (gNativeLayer && !gNativeLayer.hidden && gNativeActive && !MSBDPinIsPinned(&gWindowPinState, DMPinNativeKey(gNativeActive).UTF8String)) {
        DMPinCollectPinnedAppScreenRects(pinnedAppRects, MSBD_PIN_MAX, &nPinnedApps);
    }
    if (gNativeLayer && MSBDPinNativeLayerNeedsCutout(unpinnedRects, nUnpinned, pinnedAppRects, nPinnedApps)) {
        UIBezierPath *path = [UIBezierPath bezierPathWithRect:gNativeLayer.bounds];
        for (int i = 0; i < nPinnedApps; i++) {
            CGRect sr = CGRectMake(pinnedAppRects[i].x, pinnedAppRects[i].y, pinnedAppRects[i].w, pinnedAppRects[i].h);
            CGRect lr = [gNativeLayer convertRect:sr fromCoordinateSpace:[UIScreen mainScreen].coordinateSpace];
            [path appendPath:[UIBezierPath bezierPathWithRoundedRect:lr cornerRadius:12.0]];
        }
        CAShapeLayer *mask = [gNativeLayer.layer.mask isKindOfClass:[CAShapeLayer class]] ? (CAShapeLayer *)gNativeLayer.layer.mask : [CAShapeLayer layer];
        mask.fillRule = kCAFillRuleEvenOdd;
        mask.path = path.CGPath;
        if (gNativeLayer.layer.mask != mask) gNativeLayer.layer.mask = mask;
    } else if (gNativeLayer.layer.mask) {
        gNativeLayer.layer.mask = nil;
    }
}

// ---- Lifecycle Hooks (Close / Quit / Full-Screen Zoom) ----
__attribute__((noinline)) static void DMWindowPinOnBundleClosed(NSString *bundle) {
    if (!MSBD_PIN_WINDOW_SHIPPED || !bundle.length || !gWindowPinLoaded || gWindowPinState.count == 0) return;
    if (MSBDPinRemoveForBundle(&gWindowPinState, bundle.UTF8String) > 0) {
        DMWindowPinSave();
        DMWindowPinRefreshAll();
    }
}

__attribute__((noinline)) static void DMWindowPinOnKeyLifecycle(NSString *key, BOOL closedOrQuit, BOOL enteredFullScreen) {
    if (!MSBD_PIN_WINDOW_SHIPPED || !key.length || !gWindowPinLoaded || gWindowPinState.count == 0) return;
    if (MSBDPinOnLifecycle(&gWindowPinState, key.UTF8String, closedOrQuit ? 1 : 0, enteredFullScreen ? 1 : 0, 0)) {
        DMWindowPinSave();
        DMWindowPinRefreshAll();
    }
}

// ---- Refresh All Visuals Across Active Engine ----
__attribute__((noinline)) static void DMWindowPinRefreshAll(void) {
    if (!MSBD_PIN_WINDOW_SHIPPED) return;
    DMWindowPinEnsureLoaded();
    if (DMSMEngine() || (DMActiveEngine() == DMEngineNone && gSMCheckOK && DMSMStageManagerOnNow())) {
        NSMutableSet<NSValue *> *seenSuperviews = [NSMutableSet set];
        for (UIView *card in gSMCards.allObjects) {
            UIView *sv = card.superview;
            if (!sv) continue;
            NSValue *key = [NSValue valueWithPointer:(__bridge const void *)sv];
            if ([seenSuperviews containsObject:key]) continue;
            [seenSuperviews addObject:key];
            DMPinApplySMContentLayout(sv);
        }
        for (DMSMTitleBar *bar in gSMBars.allObjects) {
            NSString *ck = bar.key ?: bar.bundle;
            DMPinSyncBarButton(bar, ck, NO, [ck isEqualToString:DMSMFrontWindowKey()]);
        }
    }
    if (DMActiveEngine() == DMEngineZetsu) {
        DMZetsuApplyLevels();
        for (UIWindow *zw in DMZetsuWindows()) {
            id ctl = DMZetsuController(zw);
            UIView *menu = nil; @try { menu = [ctl valueForKey:@"menu"]; } @catch (id e) {}
            if ([menu isKindOfClass:[UIView class]]) {
                NSString *pk = DMPinKeyForEngineStage(zw);
                DMPinSyncBarButton(menu, pk, NO, zw == DMZetsuOrdered().lastObject);
            }
        }
    } else if (DMActiveEngine() == DMEngineAerial || DMActiveEngine() == DMEngineMilkyWay) {
        DMWindowPinKeepStagesOnTop();
        DMApplyWindowLevel();
    }
    DMWindowPinSyncNative();
}

// ---- Menu Bar Target Resolution & Row Builder (`DMOpenAppMenu` & `DMOpenFinderMenu`) ----
__attribute__((noinline)) static NSString *DMWindowPinMenuTarget(BOOL *outPinned, BOOL *outCanPin, UIScreen **outScreen, NSString *barKey, BOOL otherBar) {
    if (!MSBD_PIN_WINDOW_SHIPPED) return nil;
    if (outPinned) *outPinned = NO;
    if (outCanPin) *outCanPin = NO;
    if (outScreen) *outScreen = [UIScreen mainScreen];
    DMWindowPinEnsureLoaded();
    if (DMWindowPinSkipped() || MSBDGuidedAccessActive()) return nil;

    // 1. Frontmost NativeWindow on built-in screen
    if (!otherBar && gNativeActive && !gNativeActive.hidden) {
        NSString *nk = DMPinNativeKey(gNativeActive);
        BOOL pinned = MSBDPinIsPinned(&gWindowPinState, nk.UTF8String) != 0;
        if (outPinned) *outPinned = pinned;
        if (outCanPin) *outCanPin = YES;
        return nk;
    }

    // 2. Our Stage Manager engine (built-in or external TV barKey)
    if (DMSMEngine()) {
        NSString *k = (otherBar && barKey.length) ? barKey : DMSMFrontWindowKey();
        if (!k.length) return nil;
        UIView *card = DMSMCardFor(k);
        if (card && outScreen) *outScreen = DMSnapScreenOf(card);
        BOOL isFS = (!otherBar && DMSMFrontIsFullScreen()) || (card && DMSMCardIsFullSize(card));
        BOOL pinned = MSBDPinIsPinned(&gWindowPinState, k.UTF8String) != 0;
        if (outPinned) *outPinned = pinned;
        if (outCanPin) *outCanPin = pinned || (MSBDPinCanPin(1, isFS ? 1 : 0, 0, 0) != 0);
        return k;
    }

    // 3. Stock iPadOS Stage Manager with Enable Windowing OFF
    if (!otherBar && DMActiveEngine() == DMEngineNone && gSMCheckOK && DMSMStageManagerOnNow()) {
        id stage = DMSMShownMainStage();
        NSString *k = DMSMNewestKeyIn(stage);
        if (!k.length) return nil;
        id attrs = nil; (void)DMSMItemFor(stage, k, &attrs);
        BOOL isFS = attrs ? DMSMAttrsFullScreen(attrs) : NO;
        BOOL pinned = MSBDPinIsPinned(&gWindowPinState, k.UTF8String) != 0;
        if (outPinned) *outPinned = pinned;
        if (outCanPin) *outCanPin = pinned || (MSBDPinCanPin(1, isFS ? 1 : 0, 0, 0) != 0);
        return k;
    }

    if (otherBar) return nil;

    // 4. Zetsu / Aerial / MilkyWay4
    if (DMActiveEngine() == DMEngineZetsu) {
        UIWindow *zw = DMZetsuOrdered().lastObject;
        if (!zw || DMFullScreenAppInFront()) return nil;
        NSString *pk = DMPinKeyForEngineStage(zw);
        BOOL pinned = pk.length && MSBDPinIsPinned(&gWindowPinState, pk.UTF8String);
        if (outPinned) *outPinned = pinned;
        if (outCanPin) *outCanPin = pk.length > 0;
        return pk;
    }
    if (DMActiveEngine() == DMEngineAerial || DMActiveEngine() == DMEngineMilkyWay) {
        if (!DMWindowsOwnStatusBar()) return nil;
        UIView *rawTop = DMActiveEngine() == DMEngineMilkyWay ? DMTopWindow() : DMTopStage();
        UIView *active = DMWindowPinActiveStage(DMKeepCoveredActive(rawTop));
        if (!active || active.hidden || DMStageMinimized(active)) return nil;
        NSString *pk = DMPinKeyForEngineStage(active);
        BOOL pinned = pk.length && MSBDPinIsPinned(&gWindowPinState, pk.UTF8String);
        if (outPinned) *outPinned = pinned;
        if (outCanPin) *outCanPin = pk.length > 0;
        return pk;
    }
    return nil;
}

__attribute__((noinline)) static DMRow *DMWindowPinMenuRow(NSString *barKey, BOOL otherBar) {
    if (!MSBD_PIN_WINDOW_SHIPPED || DMWindowPinSkipped()) return nil;   // (held: no Pin Window row in the App or Finder menu)
    BOOL pinned = NO, canPin = NO;
    UIScreen *scr = [UIScreen mainScreen];
    NSString *targetKey = DMWindowPinMenuTarget(&pinned, &canPin, &scr, barKey, otherBar);
    NSString *title = pinned ? @"Unpin Window" : @"Pin Window";
    BOOL enabled = targetKey.length > 0 && canPin;
    return [[DMRow alloc] initWithTitle:title enabled:enabled handler:DMCloseThen(^{
        if (DMGARefuses(@"pin window") || !targetKey.length) return;
        DMWindowPinEnsureLoaded();
        DMPinEnsureSMHooks();
        int res = MSBDPinToggle(&gWindowPinState, targetKey.UTF8String, DMPinDisplayIndexForScreen(scr), DMPinCurrentDesktopIndex(scr), 1, 0, 0, MSBDGuidedAccessActive() ? 1 : 0);
        if (res >= 0) {
            DM_FEATURE_MARK("pin-window");
            DMWindowPinSave();
            DMLog([NSString stringWithFormat:@"[pin] %@ -> %@", targetKey, res == 1 ? @"pinned" : @"unpinned"]);
            DMWindowPinRefreshAll();
        }
    })];
}

__attribute__((noinline)) static void DMWindowPinTick(void) {
    if (!MSBD_PIN_WINDOW_SHIPPED) return;   // (held: not even the saved-pins file is looked for)
    if (!gWindowPinLoaded) {
        if (access(MSBD_PIN_PLIST, F_OK) == 0) DMWindowPinEnsureLoaded();
        else return;
    }
    if (gWindowPinState.count == 0 || gMSWOpen || gMSWSwitching) return;
    if (DMActiveEngine() == DMEngineAerial || DMActiveEngine() == DMEngineMilkyWay) DMWindowPinKeepStagesOnTop();
    if (gNativeLayer && !gNativeLayer.hidden) DMWindowPinSyncNative();
}
