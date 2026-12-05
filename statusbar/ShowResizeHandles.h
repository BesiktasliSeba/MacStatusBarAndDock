// ShowResizeHandles.h -- SpringBoard runtime glue for Settings > Windows & Multitasking > Show Resize Handles (1.8.9.5).
// Included near the end of statusbar/StatusBar.x (after WindowPin.h, before KeepCovered.h).
// Every entry point is __attribute__((noinline)) and named DMShowResizeHandles... so tools/make-crashmap.py maps it to showResizeHandles.
#pragma once
#include "../common/ShowResizeHandlesRule.h"

static MSBDShowHandlesMode gDMShowResizeHandlesStored = kMSBDShowHandlesAlways;
static BOOL gDMShowResizeHandlesLoaded = NO;
static BOOL gDMShowResizeHandlesDirty = YES;

__attribute__((noinline)) static MSBDShowHandlesMode DMShowResizeHandlesEffectiveMode(void) {
    if (gStockBar) return kMSBDShowHandlesAlways;
    BOOL engineWorks = DMSMEngine() || DMActiveEngine() != DMEngineNone;
    return MSBDShowHandlesEffectiveMode(gDMShowResizeHandlesStored, engineWorks);
}

__attribute__((noinline)) static BOOL DMShowResizeHandlesTickNeeded(void) {
    if (gStockBar) return NO;
    return MSBDShowHandlesTickNeeded(DMShowResizeHandlesEffectiveMode(), gDMShowResizeHandlesDirty) ? YES : NO;
}

// The front/key window on the desktop for Aerial (3.0 & 5.x), Zetsu, and MilkyWay4: nil when a built-in window (Finder, TextEdit, About) is
// active in front of the engine's windows, when a full-screen app owns the bar, or at the Home Screen with all windows minimized/away.
__attribute__((noinline)) static UIView *DMShowResizeHandlesFrontStage(void) {
    if (gStockBar || DMSMEngine() || DMActiveEngine() == DMEngineNone) return nil;
    if (DMNativeActiveApp() != nil || !DMWindowsOwnStatusBar()) return nil;
    UIView *rawTop = DMActiveEngine() == DMEngineMilkyWay ? DMTopWindow() : DMTopStage();
    UIView *active = DMWindowPinActiveStage(DMKeepCoveredActive(rawTop));
    if (!active || active.hidden || active.alpha <= 0.05 || DMStageMinimized(active)) return nil;
    if ([objc_getAssociatedObject(active, kStageClosingKey) boolValue] || [objc_getAssociatedObject(active, kMSWAwayKey) boolValue]) return nil;
    return active;
}

__attribute__((noinline)) static BOOL DMShowResizeHandlesStageShown(UIView *w) {
    if (!w || w.hidden || w.alpha <= 0.05 || DMStageMinimized(w)) return NO;
    if ([objc_getAssociatedObject(w, kStageClosingKey) boolValue] || [objc_getAssociatedObject(w, kStageEnteringKey) boolValue]) return NO;
    if ([objc_getAssociatedObject(w, kMSWAwayKey) boolValue]) return NO;
    return YES;
}

// Called from each engine's own chrome pass (DMStyleStage, DMAerial5Theme, DMZetsuMacShape, DMRestyleWindowButtons).
__attribute__((noinline)) static BOOL DMShowResizeHandlesForStage(UIView *w) {
    if (!w || gStockBar) return YES;
    MSBDShowHandlesMode eff = DMShowResizeHandlesEffectiveMode();
    if (eff == kMSBDShowHandlesAlways) return YES;
    if (eff == kMSBDShowHandlesNever) return NO;
    BOOL shown = DMShowResizeHandlesStageShown(w);
    UIView *front = shown ? DMShowResizeHandlesFrontStage() : nil;
    return MSBDShowHandlesMarkVisible(eff, true, shown, front != nil && w == front) ? YES : NO;
}

// The front window key on a Stage Manager card's display (per display when an external TV is connected via DMBarFrontOn; DMSMFrontWindowKey
// on the iPad alone). Nil when a built-in native window is active on that display or the stage is in native full screen / at Home.
__attribute__((noinline)) static NSString *DMShowResizeHandlesSMFrontKeyForCard(UIView *card) {
    if (!card || gStockBar || !DMSMEngine()) return nil;
    UIScreen *tv = DMExternalScreenOf(card);
    if ((!tv && !DMBarFrontTV()) || DMBarFrontSkipped()) {
        if (DMNativeActiveApp() != nil || DMSMFrontIsFullScreen()) return nil;
        return DMSMFrontWindowKey();
    }
    SBApplication *app = nil; NSString *deskKey = nil; BOOL noLights = NO, native = NO;
    int way = DMBarFrontOn(tv, &app, &deskKey, &noLights, &native);
    if (native || way == kMSBDBarFrontNone) return nil;
    if (!tv && !deskKey.length && way == kMSBDBarFrontActive) {
        if (DMSMFrontIsFullScreen()) return nil;
        return DMSMFrontWindowKey();
    }
    return deskKey;
}

// Hooked into gDMShowHandlesSMCardFn for DMSMPlaceGrips and SBAppResizeGrabberView.
__attribute__((noinline)) static BOOL DMShowResizeHandlesForSMCard(UIView *card) {
    if (!card || gStockBar) return YES;
    MSBDShowHandlesMode eff = DMShowResizeHandlesEffectiveMode();
    if (eff == kMSBDShowHandlesAlways) return YES;
    if (eff == kMSBDShowHandlesNever) return NO;
    NSString *ck = DMSMCardKey(card) ?: DMSMCardBundle(card);
    BOOL shown = ck.length > 0 && card.window != nil && !card.hidden && card.alpha > 0.05 && !DMSMCardIsFullSize(card);
    NSString *frontKey = shown ? DMShowResizeHandlesSMFrontKeyForCard(card) : nil;
    return MSBDShowHandlesMarkVisible(eff, true, shown, shown && frontKey.length > 0 && [ck isEqualToString:frontKey]) ? YES : NO;
}

// Syncs built-in Mac windows (Finder, TextEdit, Classic About) while an engine is active without editing NativeWindow.h: hides/shows only the
// decorative grip subview inside _gripL/_gripR, leaving _gripL/_gripR hotboxes untouched so corner resizing always works.
__attribute__((noinline)) static NSUInteger DMShowResizeHandlesSyncNativeWindows(MSBDShowHandlesMode eff) {
    if (gStockBar || !gNativeWindows.count) return 0;
    Class nwc = [DMNativeWindow class];
    Ivar il = nwc ? class_getInstanceVariable(nwc, "_gripL") : NULL;
    Ivar ir = nwc ? class_getInstanceVariable(nwc, "_gripR") : NULL;
    if (!il || !ir) return 0;
    DMNativeWindow *activeNative = DMNativeActiveApp();
    BOOL layerShown = gNativeLayer && !gNativeLayer.hidden && !gNativeAway;
    NSUInteger n = 0;
    for (DMNativeWindow *nw in gNativeWindows) {
        BOOL shown = layerShown && !nw.hidden && nw.alpha > 0.05 && nw.window != nil && !nw.window.hidden;
        BOOL isFront = shown && activeNative != nil && nw == activeNative;
        BOOL wChanged = NO;
        BOOL dark = nw.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
        for (int side = 0; side < 2; side++) {
            UIView *hot = object_getIvar(nw, side == 0 ? il : ir);
            UIView *pill = [hot isKindOfClass:[UIView class]] ? hot.subviews.firstObject : nil;
            if (!pill) continue;
            BOOL vis = MSBDShowHandlesMarkVisible(eff, !hot.hidden, shown, isFront);
            if (pill.hidden == vis) { pill.hidden = !vis; wChanged = YES; }
            if (vis) {
                UIColor *gc = DMResizeGripColor(dark);
                if (![pill.backgroundColor isEqual:gc]) pill.backgroundColor = gc;
            }
        }
        if (wChanged) n++;
    }
    return n;
}

// Updates every live Stage Manager card immediately on front-window or setting changes (both Mac corner grips and Stage Manager's own corner
// grabber arcs SBAppResizeGrabberView, preserving Apple's requested alpha via DMSMGrabberAlphaOurs / kSMGrabberAppleAlphaKey).
__attribute__((noinline)) static void DMShowResizeHandlesSyncSMCards(void) {
    if (gStockBar || !DMSMEngine()) return;
    gDMShowHandlesSMCardFn = DMShowResizeHandlesForSMCard;
    for (UIView *card in gSMCards.allObjects) {
        if (!card.window) continue;
        DMSMTitleBar *bar = objc_getAssociatedObject(card, kSMBarKey);
        BOOL inMain = [NSStringFromClass([card.window class]) isEqualToString:@"SBMainSwitcherWindow"] && !DMSMCardIsFullSize(card);
        BOOL allow = inMain && DMShowResizeHandlesForSMCard(card);
        UIView *gl = objc_getAssociatedObject(card, &kSMGripLKey);
        UIView *gr = objc_getAssociatedObject(card, &kSMGripRKey);
        if (!gSMAppleHandles) {
            BOOL showMac = allow && bar && !bar.hidden && bar.userInteractionEnabled;
            BOOL bothShown = gl && !gl.hidden && gr && !gr.hidden;
            BOOL anyShown = (gl && !gl.hidden) || (gr && !gr.hidden);
            if (showMac && !bothShown) {
                DMSMPlaceGrips(card, DMSMCardBundle(card), YES);
                if (bar) DMSMChromeOnTop(card, bar);
            } else if (!showMac && anyShown) {
                if (gl) gl.hidden = YES;
                if (gr) gr.hidden = YES;
            }
        } else {
            if (gl && !gl.hidden) gl.hidden = YES;
            if (gr && !gr.hidden) gr.hidden = YES;
            UIView *page = DMSMPageViewOf(card);
            for (UIView *g in page.subviews) {
                if (![NSStringFromClass([g class]) isEqualToString:@"SBAppResizeGrabberView"]) continue;
                NSNumber *appleA = objc_getAssociatedObject(g, &kSMGrabberAppleAlphaKey);
                double target = 0.0;
                MSBDGrabberSyncAction act = MSBDGrabberSyncDecide(true, allow, g.alpha, appleA != nil, appleA ? appleA.doubleValue : 0.0, &target);
                if (act != kMSBDGrabberActNone) {
                    DMSMGrabberAlphaOurs(g, (CGFloat)target);
                    [g setNeedsLayout];
                }
            }
        }
    }
}

// Reconciles all open windows across the active engine (and built-in Mac windows) immediately on front changes, preference changes, and watcher ticks.
__attribute__((noinline)) static void DMShowResizeHandlesFollow(void) {
    if (gStockBar) return;
    DM_FEATURE_MARK("show-resize-handles");
    gDMShowHandlesSMCardFn = DMShowResizeHandlesForSMCard;
    MSBDShowHandlesMode eff = DMShowResizeHandlesEffectiveMode();
    NSUInteger changed = 0;
    if (DMSMEngine()) {
        DMShowResizeHandlesSyncSMCards();
    } else if (DMActiveEngine() != DMEngineNone) {
        UIView *front = eff == kMSBDShowHandlesFrontOnly ? DMShowResizeHandlesFrontStage() : nil;
        BOOL dark = DMSystemInterfaceStyle() == UIUserInterfaceStyleDark;
        Class mwClass = objc_getClass("AXWindowView");
        for (UIView *w in DMAerialStagesAll()) {
            BOOL shown = DMShowResizeHandlesStageShown(w);
            BOOL isFront = shown && front != nil && w == front;
            BOOL wChanged = NO;
            for (int side = 0; side < 2; side++) {
                UIView *g3 = objc_getAssociatedObject(w, side == 0 ? kStageGripBLKey : kStageGripBRKey);
                if (g3) {
                    UIView *h3 = DMStageValue(w, @[side == 0 ? @"_handleBL" : @"_handleBR"]);
                    BOOL hLive = [h3 isKindOfClass:[UIView class]] && !h3.hidden;
                    BOOL vis = MSBDShowHandlesMarkVisible(eff, hLive, shown, isFront);
                    if (g3.hidden == vis) { g3.hidden = !vis; wChanged = YES; }
                    if (vis) {
                        UIColor *gc = DMResizeGripColorFor(DMStageBundle(w), dark);
                        if (![g3.backgroundColor isEqual:gc]) g3.backgroundColor = gc;
                        g3.center = CGPointMake(side == 0 ? kMilkyWayCorner : (w.bounds.size.width - kMilkyWayCorner), w.bounds.size.height - kMilkyWayCorner);
                    }
                }
                for (int e = 0; e < 2; e++) {
                    UIView *box = objc_getAssociatedObject(w, e == 0 ? (side == 0 ? kA5GripBLKey : kA5GripBRKey) : (side == 0 ? kZetsuGripLKey : kZetsuGripRKey));
                    UIView *in = box ? box.subviews.firstObject : nil;
                    if (!in) continue;
                    BOOL vis = MSBDShowHandlesMarkVisible(eff, !box.hidden, shown, isFront);
                    if (in.hidden == vis) { in.hidden = !vis; wChanged = YES; }
                    if (vis) {
                        NSString *bid = e == 0 ? DMStageBundle(w) : DMZetsuWindowBundle((UIWindow *)w);
                        UIColor *gc = DMResizeGripColorFor(bid, dark);
                        if (![in.backgroundColor isEqual:gc]) in.backgroundColor = gc;
                    }
                }
            }
            if (mwClass && [w isKindOfClass:mwClass]) {
                UIView *sc = nil; @try { sc = [w valueForKey:@"sizeChanger"]; } @catch (id x) {}
                UIView *gm = [sc isKindOfClass:[UIView class]] ? objc_getAssociatedObject(sc, kMWGripKey) : nil;
                if (gm) {
                    BOOL vis = MSBDShowHandlesMarkVisible(eff, !sc.hidden, shown, isFront);
                    if (gm.hidden == vis) { gm.hidden = !vis; wChanged = YES; }
                    if (vis) {
                        UIColor *gc = DMResizeGripColorFor([(AXWindowView *)w bundleIdentifier], dark);
                        if (![gm.backgroundColor isEqual:gc]) gm.backgroundColor = gc;
                    }
                }
            }
            if (wChanged) changed++;
        }
    }
    changed += DMShowResizeHandlesSyncNativeWindows(eff);
    gDMShowResizeHandlesDirty = NO;
    if (changed && DMTestFlag("/tmp/macstatusbar-debug")) {
        DMLog([NSString stringWithFormat:@"[grips] Show Resize Handles (%s): updated %lu window(s)", MSBDShowHandlesModeText(eff), (unsigned long)changed]);
    }
}

__attribute__((noinline)) static void DMShowResizeHandlesLoadPref(void) {
    gDMShowHandlesSMCardFn = DMShowResizeHandlesForSMCard;
    MSBDShowHandlesMode mode = kMSBDShowHandlesAlways;
    CFPropertyListRef ref = CFPreferencesCopyValue(CFSTR(MSBD_SHOW_RESIZE_HANDLES_KEY), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (ref) {
        if (CFGetTypeID(ref) == CFStringGetTypeID()) mode = MSBDShowHandlesModeFromText((__bridge NSString *)ref ? [(__bridge NSString *)ref UTF8String] : NULL);
        CFRelease(ref);
    }
    BOOL changed = !gDMShowResizeHandlesLoaded || mode != gDMShowResizeHandlesStored;
    gDMShowResizeHandlesLoaded = YES;
    gDMShowResizeHandlesStored = mode;
    if (changed) {
        gDMShowResizeHandlesDirty = YES;
        DMLog([NSString stringWithFormat:@"[grips] Show Resize Handles: %s", MSBDShowHandlesModeText(mode)]);
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        gDMShowResizeHandlesDirty = YES;
        if (DMSMEngine()) DMSMRefreshBars();
        else DMShowResizeHandlesFollow();
    });
}

#if DEBUG
@interface NSObject (DMShowResizeHandlesTouchCorners)
- (unsigned long long)allowedTouchResizeCorners;
@end
__attribute__((noinline)) static void DMShowResizeHandlesInfo(void) {
    MSBDShowHandlesMode eff = DMShowResizeHandlesEffectiveMode();
    NSMutableString *out = [NSMutableString stringWithFormat:@"[handlesinfo] stored=%s effective=%s smEngine=%d activeEngine=%d smAppleHandles=%d tintGrips=%d",
                            MSBDShowHandlesModeText(gDMShowResizeHandlesStored), MSBDShowHandlesModeText(eff), DMSMEngine(), (int)DMActiveEngine(), gSMAppleHandles, gTintGrips];
    if (DMSMEngine()) {
        [out appendFormat:@" smFront=%@", DMSMFrontWindowKey() ?: @"(none)"];
        for (UIView *card in gSMCards.allObjects) {
            if (!card.window) continue;
            NSString *ck = DMSMCardKey(card) ?: DMSMCardBundle(card) ?: @"?";
            UIView *gl = objc_getAssociatedObject(card, &kSMGripLKey), *gr = objc_getAssociatedObject(card, &kSMGripRKey);
            NSMutableArray<NSString *> *grabs = [NSMutableArray array];
            for (UIView *g in DMSMPageViewOf(card).subviews) {
                if (![NSStringFromClass([g class]) isEqualToString:@"SBAppResizeGrabberView"]) continue;
                NSNumber *aa = objc_getAssociatedObject(g, &kSMGrabberAppleAlphaKey);
                [grabs addObject:[NSString stringWithFormat:@"%.2f(apple=%@)", g.alpha, aa ? [NSString stringWithFormat:@"%.2f", aa.doubleValue] : @"unset"]];
            }
            unsigned long long corners = [card respondsToSelector:@selector(allowedTouchResizeCorners)]
                ? [card allowedTouchResizeCorners] : 0;
            [out appendFormat:@"\n  smCard %@ frame=%@ allow=%d macGrips=[L:%@ R:%@] grabbers=[%@] touchCorners=0x%llx",
             ck, NSStringFromCGRect([card convertRect:card.bounds toCoordinateSpace:(card.window.screen ?: [UIScreen mainScreen]).coordinateSpace]),
             DMShowResizeHandlesForSMCard(card),
             gl ? (gl.hidden ? @"hidden" : @"shown") : @"nil",
             gr ? (gr.hidden ? @"hidden" : @"shown") : @"nil",
             [grabs componentsJoinedByString:@","], corners];
        }
    } else if (DMActiveEngine() != DMEngineNone) {
        UIView *front = DMShowResizeHandlesFrontStage();
        [out appendFormat:@" frontStage=%@", front ? (DMStageBundle(front) ?: @"?") : @"(none)"];
        Class mwClass = objc_getClass("AXWindowView");
        for (UIView *w in DMAerialStagesAll()) {
            NSString *bid = DMStageBundle(w) ?: @"?";
            BOOL shown = DMShowResizeHandlesStageShown(w);
            UIView *g3L = objc_getAssociatedObject(w, kStageGripBLKey), *g3R = objc_getAssociatedObject(w, kStageGripBRKey);
            UIView *a5L = objc_getAssociatedObject(w, kA5GripBLKey), *a5R = objc_getAssociatedObject(w, kA5GripBRKey);
            UIView *zL = objc_getAssociatedObject(w, kZetsuGripLKey), *zR = objc_getAssociatedObject(w, kZetsuGripRKey);
            UIView *hBL = DMStageValue(w, @[@"_handleBL"]), *hBR = DMStageValue(w, @[@"_handleBR"]);
            UIView *sc = nil; if (mwClass && [w isKindOfClass:mwClass]) { @try { sc = [w valueForKey:@"sizeChanger"]; } @catch (id x) {} }
            UIView *gm = [sc isKindOfClass:[UIView class]] ? objc_getAssociatedObject(sc, kMWGripKey) : nil;
            [out appendFormat:@"\n  stage %@ shown=%d isFront=%d allow=%d", bid, shown, w == front, DMShowResizeHandlesForStage(w)];
            if (g3L || g3R) [out appendFormat:@" a3=[L:%@ R:%@ hBL:%.3f/%d hBR:%.3f/%d]", g3L ? (g3L.hidden ? @"hidden" : @"shown") : @"nil", g3R ? (g3R.hidden ? @"hidden" : @"shown") : @"nil", hBL.alpha, hBL.hidden, hBR.alpha, hBR.hidden];
            if (a5L || a5R) [out appendFormat:@" a5=[boxL:%d/gripL:%@ boxR:%d/gripR:%@ hBL:%.3f/%d hBR:%.3f/%d]", a5L.hidden, a5L.subviews.firstObject.hidden ? @"hidden" : @"shown", a5R.hidden, a5R.subviews.firstObject.hidden ? @"hidden" : @"shown", hBL.alpha, hBL.hidden, hBR.alpha, hBR.hidden];
            if (zL || zR) [out appendFormat:@" zetsu=[boxL:%d/gripL:%@ boxR:%d/gripR:%@]", zL.hidden, zL.subviews.firstObject.hidden ? @"hidden" : @"shown", zR.hidden, zR.subviews.firstObject.hidden ? @"hidden" : @"shown"];
            if (sc || gm) [out appendFormat:@" mw=[scHidden:%d grip:%@]", sc.hidden, gm ? (gm.hidden ? @"hidden" : @"shown") : @"nil"];
        }
    }
    DMLog(out);
}
#endif
