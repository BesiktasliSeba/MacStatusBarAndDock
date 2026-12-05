// statusbar/LockFirstPage.h -- "Fix View to First Page" and the desktop menu bar's permanent View menu (1.8.9.4).
// Included by statusbar/StatusBar.x (SpringBoard) and Mac-tested directly by tools/test-lockfirstpage-sim.m (Mac Catalyst UIKit).
// Pure C11 rules live in common/LockFirstPageRule.h (tools/test-lockfirstpage.c).
#ifndef MSBD_LOCK_FIRST_PAGE_H
#define MSBD_LOCK_FIRST_PAGE_H

#include "../common/CrashGuard.h"
#include "../common/LockFirstPageRule.h"

#ifndef MSBD_RECENT_SWITCH_PATH
#define MSBD_RECENT_SWITCH_PATH MSBD_GUARD_RECENT
#endif

@interface DMDesktop (LockFirstPageCleanUp)
- (void)dm_cleanUp;
@end

static BOOL gLockFirstPage = NO;
static BOOL gLockFirstPageHooksInstalled = NO;
static Class gLFPRootFolderViewClass = Nil;
static Class gLFPRootFolderControllerClass = Nil;
static Class gLFPIconScrollViewClass = Nil;
static Class gLFPPageControlClass = Nil;

static void DMLockFirstPageSnapIfNeeded(BOOL animated);

// ---- Preference read & write --------------------------------------------------------------------------------------------------------------------
__attribute__((noinline)) static BOOL DMLockFirstPagePrefOn(void) {
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR(MSBD_LOCK_FIRST_PAGE_KEY), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    BOOL on = NO;   // (OFF by default on new and existing installs unless switched on)
    if (v) {
        if (CFGetTypeID(v) == CFBooleanGetTypeID()) on = CFBooleanGetValue(v) ? YES : NO;
        else if (CFGetTypeID(v) == CFNumberGetTypeID()) { int n = 0; CFNumberGetValue((CFNumberRef)v, kCFNumberIntType, &n); on = n != 0; }
        CFRelease(v);
    }
    return on;
}

static const char *DMLockFirstPageClassImage(Class cls) {
    if (!cls) return NULL;
#ifdef MSBD_LFP_CLASS_IMAGE_OVERRIDE
    const char *ov = MSBD_LFP_CLASS_IMAGE_OVERRIDE(cls);
    if (ov) return ov;
#endif
    return class_getImageName(cls);
}

// ---- Home Screen state queries (all shape-checked) ----------------------------------------------------------------------------------------------
static id DMLockFirstPageIconManager(void) {
    id ic = DMSBManager("SBIconController");
    return ic ? DMCall(ic, @"iconManager") : nil;
}

static UIViewController *DMLockFirstPageRootFolderController(void) {
    id im = DMLockFirstPageIconManager();
    id rfc = im ? DMCall(im, @"rootFolderController") : nil;
    return [rfc isKindOfClass:[UIViewController class]] ? (UIViewController *)rfc : nil;
}

static UIView *DMLockFirstPageMainRootFolderView(void) {
    UIViewController *rfc = DMLockFirstPageRootFolderController();
    if (!rfc || !rfc.isViewLoaded) return nil;
    SEL s1 = NSSelectorFromString(@"rootFolderView"), s2 = NSSelectorFromString(@"folderView");
    id v = [rfc respondsToSelector:s1] ? ((id (*)(id, SEL))objc_msgSend)(rfc, s1)
         : [rfc respondsToSelector:s2] ? ((id (*)(id, SEL))objc_msgSend)(rfc, s2) : nil;
    return [v isKindOfClass:[UIView class]] ? (UIView *)v : nil;
}

static BOOL DMLockFirstPageAskBool(id obj, SEL sel) {
    if (!obj || !sel || ![obj respondsToSelector:sel]) return NO;
    Method m = class_getInstanceMethod(object_getClass(obj), sel);
    if (!m || ![DMSMSigOfMethod(m) isEqualToString:DMSMExpect(@encode(BOOL), NULL)]) return NO;
    return ((BOOL (*)(id, SEL))objc_msgSend)(obj, sel);
}

static BOOL DMLockFirstPageAskLongLong(id obj, SEL sel, long long *outVal) {
    if (!obj || !sel || ![obj respondsToSelector:sel]) return NO;
    Method m = class_getInstanceMethod(object_getClass(obj), sel);
    if (!m || ![DMSMSigOfMethod(m) isEqualToString:DMSMExpect(@encode(long long), NULL)]) return NO;
    *outVal = ((long long (*)(id, SEL))objc_msgSend)(obj, sel);
    return YES;
}

static BOOL DMLockFirstPageIsHomeRootView(UIView *fv) {
    if (!fv || !gLFPRootFolderViewClass || ![fv isKindOfClass:gLFPRootFolderViewClass]) return NO;
    // Exact Home Screen root folder view if SBIconController's rootFolderController already loaded one; otherwise verify Mach-O image
    // so iPadOS 18's ControlCenterUI.IconListRootFolderView and open SBFloatyFolderViews are never touched.
    UIView *mainRFV = DMLockFirstPageMainRootFolderView();
    if (mainRFV) return fv == mainRFV;
    return MSBDLockFirstPageIsHomeRootImage(DMLockFirstPageClassImage(object_getClass(fv))) != 0;
}

__attribute__((noinline)) static BOOL DMLockFirstPageActiveForRootView(UIView *fv) {
    if (!gLockFirstPage || !fv) return NO;
    BOOL isHome = DMLockFirstPageIsHomeRootView(fv);
    if (!isHome) return NO;
    BOOL ext = DMExternalScreenOf(fv) != nil;
    id im = DMLockFirstPageIconManager();
    UIViewController *rfc = DMLockFirstPageRootFolderController();
    SEL editSel = @selector(isEditing);
    BOOL editing = DMLockFirstPageAskBool(fv, editSel) || DMLockFirstPageAskBool(rfc, editSel) || DMLockFirstPageAskBool(im, editSel);
    SEL pm1 = NSSelectorFromString(@"isDisplayingPageManagementUI"), pm2 = NSSelectorFromString(@"isPageManagementUIVisible");
    BOOL pageMgmt = DMLockFirstPageAskBool(rfc, pm1) || DMLockFirstPageAskBool(rfc, pm2)
                 || DMLockFirstPageAskBool(fv, pm1) || DMLockFirstPageAskBool(fv, pm2);
    id drags = im ? DMCall(im, @"iconDragManager") : nil;
    BOOL dragging = DMLockFirstPageAskBool(drags, NSSelectorFromString(@"isTrackingActiveOrDroppingIconDrags"));
    return MSBDLockFirstPageActive(gLockFirstPage ? 1 : 0, isHome ? 1 : 0, ext ? 1 : 0, editing ? 1 : 0, pageMgmt ? 1 : 0, dragging ? 1 : 0) != 0;
}

static UIView *DMLockFirstPageOwnerRootView(UIScrollView *sv) {
    if (!sv || !gLFPRootFolderViewClass) return nil;
    id del = sv.delegate;
    if ([del isKindOfClass:gLFPRootFolderViewClass]) return (UIView *)del;
    UIView *p = sv.superview;
    for (int d = 0; d < 5 && p; d++, p = p.superview) {
        if ([p isKindOfClass:gLFPRootFolderViewClass]) return p;
    }
    return nil;
}

static BOOL DMLockFirstPageFirstIndexOf(id folderObj, long long *outFirst) {
    return DMLockFirstPageAskLongLong(folderObj, NSSelectorFromString(@"firstIconPageIndex"), outFirst);
}

static BOOL DMLockFirstPageMetricsForRootView(UIView *fv, UIScrollView *sv, double *outPage1X, int *outRTL) {
    if (!fv || !sv) return NO;
    *outRTL = (sv.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft) ? 1 : 0;
    long long firstIdx = 0;
    if (!DMLockFirstPageFirstIndexOf(fv, &firstIdx)) return NO;
    SEL s1 = NSSelectorFromString(@"contentOffsetForPageAtIndex:");
    SEL s2 = NSSelectorFromString(@"_scrollOffsetForPageAtIndex:");
    SEL chosen = [fv respondsToSelector:s1] ? s1 : ([fv respondsToSelector:s2] ? s2 : NULL);
    if (chosen) {
        Method m = class_getInstanceMethod(object_getClass(fv), chosen);
        if (m && [DMSMSigOfMethod(m) isEqualToString:@"{dd}@:q"]) {
            CGPoint pt = ((CGPoint (*)(id, SEL, long long))objc_msgSend)(fv, chosen, firstIdx);
            if (isfinite(pt.x)) { *outPage1X = pt.x; return YES; }
        }
    }
    SEL atIdx = NSSelectorFromString(@"iconListViewAtIndex:");
    if ([fv respondsToSelector:atIdx]) {
        Method m = class_getInstanceMethod(object_getClass(fv), atIdx);
        if (m && [DMSMSigOfMethod(m) isEqualToString:@"@@:Q"]) {
            UIView *list0 = ((UIView *(*)(id, SEL, unsigned long long))objc_msgSend)(fv, atIdx, 0ULL);
            double w = sv.bounds.size.width;
            if ([list0 isKindOfClass:[UIView class]] && list0.superview == sv && w > 1.0) {
                *outPage1X = floor(CGRectGetMidX(list0.frame) / w) * w;
                return YES;
            }
        }
    }
    if (!*outRTL && firstIdx == 0) { *outPage1X = 0.0; return YES; }
    return NO;
}

// Whether the Today View is on the Home Screen, at page 1's leading side, where a swipe from page 1 opens it: as a page (iPadOS 15's "Keep on Home
// Screen": the root folder view's leading custom view, not hidden) or as SpringBoard's overlay (iPadOS 15 without it, 16-18), which SpringBoard shows
// only while -[SBIconController allowsHomeScreenOverlay] says yes. With Clock Opens Today View on (StatusBar.x) the menu bar's clock has it: that
// page is hidden and that answer is no, so nothing is at that side. An iPadOS that answers neither question keeps the swipe as before.
__attribute__((noinline)) static BOOL DMLockFirstPageTodayOnHomeScreen(UIView *fv) {
    SEL lv = NSSelectorFromString(@"leadingCustomView"), hid = NSSelectorFromString(@"isLeadingCustomViewPageHidden");
    Method pm = (fv && [fv respondsToSelector:lv]) ? class_getInstanceMethod(object_getClass(fv), lv) : NULL;
    const char *pt = pm ? method_getTypeEncoding(pm) : NULL;
    id page = (pt && pt[0] == '@') ? ((id (*)(id, SEL))objc_msgSend)(fv, lv) : nil;
    if (page && !DMLockFirstPageAskBool(DMLockFirstPageRootFolderController(), hid) && !DMLockFirstPageAskBool(fv, hid)) return YES;
    id ic = DMSBManager("SBIconController");
    SEL al = NSSelectorFromString(@"allowsHomeScreenOverlay");
    Method am = (ic && [ic respondsToSelector:al]) ? class_getInstanceMethod(object_getClass(ic), al) : NULL;
    if (!am || ![DMSMSigOfMethod(am) isEqualToString:DMSMExpect(@encode(BOOL), NULL)]) return YES;
    return ((BOOL (*)(id, SEL))objc_msgSend)(ic, al);
}

// ---- Out-of-line decision & snap helpers (attributed to lockFirstPage in CrashMap) --------------------------------------------------------------
__attribute__((noinline)) static BOOL DMLockFirstPageShouldBlockScrollGesture(UIScrollView *sv, UIGestureRecognizer *gr) {
    if (!gLockFirstPage || !sv || !gr || gr != sv.panGestureRecognizer) return NO;
    UIView *fv = DMLockFirstPageOwnerRootView(sv);
    if (!DMLockFirstPageActiveForRootView(fv)) return NO;
    double page1X = 0.0; int rtl = 0;
    if (!DMLockFirstPageMetricsForRootView(fv, sv, &page1X, &rtl)) return NO;
    UIPanGestureRecognizer *pan = (UIPanGestureRecognizer *)gr;
    CGPoint tr = [pan translationInView:sv];
    CGPoint vel = [pan velocityInView:sv];
    if (MSBDLockFirstPageBlockPanBegin(sv.contentOffset.x, page1X, rtl, tr.x, tr.y, vel.x, vel.y, DMLockFirstPageTodayOnHomeScreen(fv) ? 1 : 0)) {
        DM_FEATURE_MARK("lock-first-page-pan");
        return YES;
    }
    return NO;
}

__attribute__((noinline)) static BOOL DMLockFirstPageShouldBlockAXScroll(UIScrollView *sv, long long dir) {
    if (!gLockFirstPage || !sv) return NO;
    UIView *fv = DMLockFirstPageOwnerRootView(sv);
    if (!DMLockFirstPageActiveForRootView(fv)) return NO;
    double page1X = 0.0; int rtl = 0;
    if (!DMLockFirstPageMetricsForRootView(fv, sv, &page1X, &rtl)) return NO;
    return MSBDLockFirstPageBlockAXScroll(dir, sv.contentOffset.x, page1X, rtl) != 0;
}

__attribute__((noinline)) static CGPoint DMLockFirstPageClampAdjustedOffset(UIView *fv, UIScrollView *sv, CGPoint adj) {
    if (!DMLockFirstPageActiveForRootView(fv)) return adj;
    double page1X = 0.0; int rtl = 0;
    if (!DMLockFirstPageMetricsForRootView(fv, sv, &page1X, &rtl)) return adj;
    adj.x = MSBDLockFirstPageClampOffsetX(adj.x, page1X, rtl);
    return adj;
}

__attribute__((noinline)) static void DMLockFirstPageClampTargetOffset(UIView *fv, UIScrollView *sv, CGPoint *target) {
    if (!target || !DMLockFirstPageActiveForRootView(fv)) return;
    double page1X = 0.0; int rtl = 0;
    if (!DMLockFirstPageMetricsForRootView(fv, sv, &page1X, &rtl)) return;
    target->x = MSBDLockFirstPageClampOffsetX(target->x, page1X, rtl);
}

__attribute__((noinline)) static void DMLockFirstPageClampInteractiveScroll(UIView *fv, UIScrollView *sv) {
    if (!sv || !(sv.isTracking || sv.isDragging || sv.isDecelerating)) return;
    if (!DMLockFirstPageActiveForRootView(fv)) return;
    double page1X = 0.0; int rtl = 0;
    if (!DMLockFirstPageMetricsForRootView(fv, sv, &page1X, &rtl)) return;
    if (MSBDLockFirstPageBlocksOffsetX(sv.contentOffset.x, page1X, rtl)) {
        sv.contentOffset = CGPointMake(page1X, sv.contentOffset.y);
    }
}

__attribute__((noinline)) static long long DMLockFirstPageFilterTargetIndexForView(UIView *fv, long long idx) {
    if (!DMLockFirstPageActiveForRootView(fv)) return idx;
    long long firstIdx = 0;
    if (!DMLockFirstPageFirstIndexOf(fv, &firstIdx)) return idx;
    if (!MSBDLockFirstPageAllowPageIndex(idx, firstIdx)) {
        DM_FEATURE_MARK("lock-first-page-index");
        return firstIdx;
    }
    return idx;
}

__attribute__((noinline)) static long long DMLockFirstPageFilterTargetIndexForController(UIViewController *rfc, long long idx) {
    if (!gLockFirstPage || !rfc || !gLFPRootFolderControllerClass || ![rfc isKindOfClass:gLFPRootFolderControllerClass]) return idx;
    SEL s1 = NSSelectorFromString(@"rootFolderView"), s2 = NSSelectorFromString(@"folderView");
    id fv = (rfc.isViewLoaded && [rfc respondsToSelector:s1]) ? ((id (*)(id, SEL))objc_msgSend)(rfc, s1)
          : (rfc.isViewLoaded && [rfc respondsToSelector:s2]) ? ((id (*)(id, SEL))objc_msgSend)(rfc, s2) : nil;
    if (![fv isKindOfClass:[UIView class]]) return idx;
    return DMLockFirstPageFilterTargetIndexForView((UIView *)fv, idx);
}

__attribute__((noinline)) static BOOL DMLockFirstPageShouldBlockPageControl(UIView *pc) {
    if (!gLockFirstPage || !pc) return NO;
    SEL ds = @selector(delegate);
    Method m = class_getInstanceMethod(object_getClass(pc), ds);
    const char *t = m ? method_getTypeEncoding(m) : NULL;
    id owner = (t && t[0] == '@') ? ((id (*)(id, SEL))objc_msgSend)(pc, ds) : nil;
    return [owner isKindOfClass:[UIView class]] && DMLockFirstPageActiveForRootView((UIView *)owner);
}

__attribute__((noinline)) static BOOL DMLockFirstPageShouldBlockPageControlGesture(UIView *pc, UIGestureRecognizer *gr) {
    if (!DMLockFirstPageShouldBlockPageControl(pc)) return NO;
    // Allow long-press recognizers (>= 0.35 s) that enter Edit Home Screen; block taps and horizontal scrubs that jump to page 2+.
    if ([gr isKindOfClass:[UILongPressGestureRecognizer class]] && ((UILongPressGestureRecognizer *)gr).minimumPressDuration >= 0.35) return NO;
    DM_FEATURE_MARK("lock-first-page-dots");
    return YES;
}

__attribute__((noinline)) static BOOL DMLockFirstPageShouldBlockOverscrollLibrary(BOOL presented) {
    if (!presented || !gLockFirstPage) return NO;
    UIView *fv = DMLockFirstPageMainRootFolderView();
    return DMLockFirstPageActiveForRootView(fv);
}

__attribute__((noinline)) static void DMLockFirstPageSnapIfNeeded(BOOL animated) {
    if (!gLockFirstPage) return;
    UIView *fv = DMLockFirstPageMainRootFolderView();
    if (!DMLockFirstPageActiveForRootView(fv)) return;
    long long firstIdx = 0, curIdx = 0;
    if (!DMLockFirstPageFirstIndexOf(fv, &firstIdx)) return;
    UIViewController *rfc = DMLockFirstPageRootFolderController();
    BOOL haveCur = DMLockFirstPageAskLongLong(fv, NSSelectorFromString(@"currentPageIndex"), &curIdx)
                || DMLockFirstPageAskLongLong(rfc, NSSelectorFromString(@"currentPageIndex"), &curIdx);
    SEL setSel = NSSelectorFromString(@"setCurrentPageIndex:animated:");
    if (haveCur && !MSBDLockFirstPageAllowPageIndex(curIdx, firstIdx)) {
        id target = (rfc && [rfc respondsToSelector:setSel]) ? (id)rfc : ([fv respondsToSelector:setSel] ? (id)fv : nil);
        Method m = target ? class_getInstanceMethod(object_getClass(target), setSel) : NULL;
        if (m && [DMSMSigOfMethod(m) isEqualToString:DMSMExpect(@encode(BOOL), @encode(long long), @encode(BOOL), NULL)]) {
            DMLog([NSString stringWithFormat:@"[lockpage] returning Home Screen from page %lld to first page (%lld)", curIdx, firstIdx]);
            ((BOOL (*)(id, SEL, long long, BOOL))objc_msgSend)(target, setSel, firstIdx, animated);
        }
    }
    SEL svSel = NSSelectorFromString(@"scrollView");
    UIScrollView *sv = ([fv respondsToSelector:svSel]) ? DMCall(fv, @"scrollView") : nil;
    if ([sv isKindOfClass:[UIScrollView class]]) {
        double page1X = 0.0; int rtl = 0;
        if (DMLockFirstPageMetricsForRootView(fv, sv, &page1X, &rtl) && MSBDLockFirstPageBlocksOffsetX(sv.contentOffset.x, page1X, rtl)) {
            [sv setContentOffset:CGPointMake(page1X, sv.contentOffset.y) animated:animated];
        }
    }
}

__attribute__((noinline)) static void DMLockFirstPageAfterEditingChange(BOOL editingNow) {
    if (editingNow || !gLockFirstPage) return;
    dispatch_async(dispatch_get_main_queue(), ^{ DMLockFirstPageSnapIfNeeded(YES); });
}

// ---- Thin pass-through hooks (DMLFPHook*: transparent in CrashMap; installed lazily once Fix View to First Page is turned ON) -------------------
static BOOL (*o_LFPScrollGestureShouldBegin)(UIScrollView *, SEL, UIGestureRecognizer *);
static BOOL DMLFPHookScrollGestureShouldBegin(UIScrollView *self, SEL _cmd, UIGestureRecognizer *gr) {
    if (DMLockFirstPageShouldBlockScrollGesture(self, gr)) return NO;
    return o_LFPScrollGestureShouldBegin(self, _cmd, gr);
}

static BOOL (*o_LFPScrollAX)(UIScrollView *, SEL, long long);
static BOOL DMLFPHookScrollAX(UIScrollView *self, SEL _cmd, long long dir) {
    if (DMLockFirstPageShouldBlockAXScroll(self, dir)) return NO;
    return o_LFPScrollAX(self, _cmd, dir);
}

static CGPoint (*o_LFPRFVAdjustedOffset)(UIView *, SEL, UIScrollView *, CGPoint, CGPoint, CGPoint, CGPoint, double *, double *);
static CGPoint DMLFPHookRFVAdjustedOffset(UIView *self, SEL _cmd, UIScrollView *sv, CGPoint off, CGPoint tr, CGPoint sp, CGPoint loc, double *hv, double *vv) {
    CGPoint adj = o_LFPRFVAdjustedOffset(self, _cmd, sv, off, tr, sp, loc, hv, vv);
    return DMLockFirstPageClampAdjustedOffset(self, sv, adj);
}

static void (*o_LFPRFVWillEndDragging)(UIView *, SEL, UIScrollView *, CGPoint, CGPoint *);
static void DMLFPHookRFVWillEndDragging(UIView *self, SEL _cmd, UIScrollView *sv, CGPoint vel, CGPoint *target) {
    DMLockFirstPageClampTargetOffset(self, sv, target);
    o_LFPRFVWillEndDragging(self, _cmd, sv, vel, target);
    DMLockFirstPageClampTargetOffset(self, sv, target);
}

static void (*o_LFPRFVDidScroll)(UIView *, SEL, UIScrollView *);
static void DMLFPHookRFVDidScroll(UIView *self, SEL _cmd, UIScrollView *sv) {
    DMLockFirstPageClampInteractiveScroll(self, sv);
    o_LFPRFVDidScroll(self, _cmd, sv);
}

static BOOL (*o_LFPRFVSetPage)(UIView *, SEL, long long, BOOL);
static BOOL DMLFPHookRFVSetPage(UIView *self, SEL _cmd, long long idx, BOOL anim) {
    return o_LFPRFVSetPage(self, _cmd, DMLockFirstPageFilterTargetIndexForView(self, idx), anim);
}

static BOOL (*o_LFPRFVSetPageComp)(UIView *, SEL, long long, BOOL, id);
static BOOL DMLFPHookRFVSetPageComp(UIView *self, SEL _cmd, long long idx, BOOL anim, id comp) {
    return o_LFPRFVSetPageComp(self, _cmd, DMLockFirstPageFilterTargetIndexForView(self, idx), anim, comp);
}

static BOOL (*o_LFPRFCSetPage)(UIViewController *, SEL, long long, BOOL);
static BOOL DMLFPHookRFCSetPage(UIViewController *self, SEL _cmd, long long idx, BOOL anim) {
    return o_LFPRFCSetPage(self, _cmd, DMLockFirstPageFilterTargetIndexForController(self, idx), anim);
}

static BOOL (*o_LFPRFCSetPageComp)(UIViewController *, SEL, long long, BOOL, id);
static BOOL DMLFPHookRFCSetPageComp(UIViewController *self, SEL _cmd, long long idx, BOOL anim, id comp) {
    return o_LFPRFCSetPageComp(self, _cmd, DMLockFirstPageFilterTargetIndexForController(self, idx), anim, comp);
}

static BOOL (*o_LFPPCBeginTracking)(UIControl *, SEL, UITouch *, UIEvent *);
static BOOL DMLFPHookPCBeginTracking(UIControl *self, SEL _cmd, UITouch *touch, UIEvent *event) {
    if (DMLockFirstPageShouldBlockPageControl(self)) { DM_FEATURE_MARK("lock-first-page-dots"); return NO; }
    return o_LFPPCBeginTracking(self, _cmd, touch, event);
}

static BOOL (*o_LFPPCGestureShouldBegin)(UIView *, SEL, UIGestureRecognizer *);
static BOOL DMLFPHookPCGestureShouldBegin(UIView *self, SEL _cmd, UIGestureRecognizer *gr) {
    if (DMLockFirstPageShouldBlockPageControlGesture(self, gr)) return NO;
    return o_LFPPCGestureShouldBegin(self, _cmd, gr);
}

static void (*o_LFPRFVDotsMove)(UIView *, SEL, UIPageControl *, long long);
static void DMLFPHookRFVDotsMove(UIView *self, SEL _cmd, UIPageControl *pc, long long page) {
    if (DMLockFirstPageActiveForRootView(self)) {
        if ([pc isKindOfClass:[UIPageControl class]] && pc.currentPage != 0) pc.currentPage = 0;
        return;
    }
    o_LFPRFVDotsMove(self, _cmd, pc, page);
}

static void (*o_LFPOverscrollLibrary)(id, SEL, BOOL);
static void DMLFPHookOverscrollLibrary(id self, SEL _cmd, BOOL presented) {
    if (DMLockFirstPageShouldBlockOverscrollLibrary(presented)) return;
    o_LFPOverscrollLibrary(self, _cmd, presented);
}

static void (*o_LFPIMSetEditing)(id, SEL, BOOL);
static void DMLFPHookIMSetEditing(id self, SEL _cmd, BOOL editing) {
    o_LFPIMSetEditing(self, _cmd, editing);
    DMLockFirstPageAfterEditingChange(editing);
}

static void (*o_LFPIMSetEditingFB)(id, SEL, BOOL, id);
static void DMLFPHookIMSetEditingFB(id self, SEL _cmd, BOOL editing, id fb) {
    o_LFPIMSetEditingFB(self, _cmd, editing, fb);
    DMLockFirstPageAfterEditingChange(editing);
}

static void (*o_LFPRFCDismissPM)(UIViewController *, SEL, id);
static void DMLFPHookRFCDismissPM(UIViewController *self, SEL _cmd, id completion) {
    o_LFPRFCDismissPM(self, _cmd, completion);
    DMLockFirstPageAfterEditingChange(NO);
}

static BOOL DMLockFirstPageHookOne(Class cls, const char *selName, NSString *wantSig, IMP repl, IMP *origOut, NSMutableArray<NSString *> *ok) {
    if (!cls || *origOut) return *origOut != NULL;
    SEL sel = sel_registerName(selName);
    Method m = class_getInstanceMethod(cls, sel);
    if (!m || ![DMSMSigOfMethod(m) isEqualToString:wantSig]) return NO;
    MSHookMessageEx(cls, sel, repl, origOut);
    if (*origOut && ok) [ok addObject:[NSString stringWithFormat:@"%s.%s", class_getName(cls), selName]];
    return *origOut != NULL;
}

__attribute__((noinline)) static void DMLockFirstPageInstallHooks(void) {
    if (gLockFirstPageHooksInstalled) return;
    Class rfv = objc_getClass("SBRootFolderView");
    Class rfc = objc_getClass("SBRootFolderController");
    Class isv = objc_getClass("SBIconScrollView");
    Class pc  = objc_getClass("SBIconListPageControl");
    Class im  = objc_getClass("SBHIconManager");
    if (!rfv || !isv) {
        DMLog(@"[lockpage] SBRootFolderView or SBIconScrollView missing here: Fix View to First Page cannot hook");
        return;
    }
    Method firstM = class_getInstanceMethod(rfv, sel_registerName("firstIconPageIndex"));
    if (!firstM || ![DMSMSigOfMethod(firstM) isEqualToString:DMSMExpect(@encode(long long), NULL)]) {
        DMLog(@"[lockpage] -[SBRootFolderView firstIconPageIndex] is missing or unexpected: Fix View to First Page left inactive");
        return;
    }
    gLFPRootFolderViewClass = rfv;
    gLFPRootFolderControllerClass = rfc;
    gLFPIconScrollViewClass = isv;
    gLFPPageControlClass = pc;
    gLockFirstPageHooksInstalled = YES;

    NSString *sigBoolId = DMSMExpect(@encode(BOOL), @encode(id), NULL);
    NSString *sigBoolIdId = DMSMExpect(@encode(BOOL), @encode(id), @encode(id), NULL);
    NSString *sigBoolLL = DMSMExpect(@encode(BOOL), @encode(long long), NULL);
    NSString *sigSetPage = DMSMExpect(@encode(BOOL), @encode(long long), @encode(BOOL), NULL);
    NSString *sigSetPageComp = DMSMExpect(@encode(BOOL), @encode(long long), @encode(BOOL), @encode(id), NULL);
    NSString *sigVoidBool = DMSMExpect(@encode(void), @encode(BOOL), NULL);
    NSString *sigVoidBoolId = DMSMExpect(@encode(void), @encode(BOOL), @encode(id), NULL);
    NSString *sigVoidId = DMSMExpect(@encode(void), @encode(id), NULL);
    NSString *sigVoidIdLL = DMSMExpect(@encode(void), @encode(id), @encode(long long), NULL);

    NSMutableArray<NSString *> *ok = [NSMutableArray array];
    DMLockFirstPageHookOne(isv, "gestureRecognizerShouldBegin:", sigBoolId, (IMP)DMLFPHookScrollGestureShouldBegin, (IMP *)&o_LFPScrollGestureShouldBegin, ok);
    DMLockFirstPageHookOne(isv, "accessibilityScroll:", sigBoolLL, (IMP)DMLFPHookScrollAX, (IMP *)&o_LFPScrollAX, ok);

    DMLockFirstPageHookOne(rfv, "_scrollView:adjustedOffsetForOffset:translation:startPoint:locationInView:horizontalVelocity:verticalVelocity:",
                           @"{dd}@:@{dd}{dd}{dd}{dd}^d^d", (IMP)DMLFPHookRFVAdjustedOffset, (IMP *)&o_LFPRFVAdjustedOffset, ok);
    DMLockFirstPageHookOne(rfv, "scrollViewWillEndDragging:withVelocity:targetContentOffset:",
                           @"v@:@{dd}^{dd}", (IMP)DMLFPHookRFVWillEndDragging, (IMP *)&o_LFPRFVWillEndDragging, ok);
    DMLockFirstPageHookOne(rfv, "scrollViewDidScroll:", sigVoidId, (IMP)DMLFPHookRFVDidScroll, (IMP *)&o_LFPRFVDidScroll, ok);
    DMLockFirstPageHookOne(rfv, "setCurrentPageIndex:animated:", sigSetPage, (IMP)DMLFPHookRFVSetPage, (IMP *)&o_LFPRFVSetPage, ok);
    DMLockFirstPageHookOne(rfv, "setCurrentPageIndex:animated:completion:", sigSetPageComp, (IMP)DMLFPHookRFVSetPageComp, (IMP *)&o_LFPRFVSetPageComp, ok);
    DMLockFirstPageHookOne(rfv, "pageControl:didMoveCurrentPageToPage:", sigVoidIdLL, (IMP)DMLFPHookRFVDotsMove, (IMP *)&o_LFPRFVDotsMove, ok);

    DMLockFirstPageHookOne(rfc, "setCurrentPageIndex:animated:", sigSetPage, (IMP)DMLFPHookRFCSetPage, (IMP *)&o_LFPRFCSetPage, ok);
    DMLockFirstPageHookOne(rfc, "setCurrentPageIndex:animated:completion:", sigSetPageComp, (IMP)DMLFPHookRFCSetPageComp, (IMP *)&o_LFPRFCSetPageComp, ok);
    DMLockFirstPageHookOne(rfc, "dismissPageManagementUIWithCompletionHandler:", sigVoidId, (IMP)DMLFPHookRFCDismissPM, (IMP *)&o_LFPRFCDismissPM, ok);

    DMLockFirstPageHookOne(pc, "beginTrackingWithTouch:withEvent:", sigBoolIdId, (IMP)DMLFPHookPCBeginTracking, (IMP *)&o_LFPPCBeginTracking, ok);
    DMLockFirstPageHookOne(pc, "gestureRecognizerShouldBegin:", sigBoolId, (IMP)DMLFPHookPCGestureShouldBegin, (IMP *)&o_LFPPCGestureShouldBegin, ok);

    DMLockFirstPageHookOne(im, "_updateOverscrollModalLibraryForScrollToPresented:", sigVoidBool, (IMP)DMLFPHookOverscrollLibrary, (IMP *)&o_LFPOverscrollLibrary, ok);
    DMLockFirstPageHookOne(im, "setEditing:", sigVoidBool, (IMP)DMLFPHookIMSetEditing, (IMP *)&o_LFPIMSetEditing, ok);
    DMLockFirstPageHookOne(im, "setEditing:withFeedbackBehavior:", sigVoidBoolId, (IMP)DMLFPHookIMSetEditingFB, (IMP *)&o_LFPIMSetEditingFB, ok);

    DM_FEATURE_MARK("lock-first-page-hooks");
    DMLog([NSString stringWithFormat:@"[lockpage] Fix View to First Page hooks installed (%lu): %@", (unsigned long)ok.count, [ok componentsJoinedByString:@", "]]);
}

__attribute__((noinline)) static void DMLockFirstPageApplyPref(void) {
    BOOL was = gLockFirstPage;
    BOOL on = DMLockFirstPagePrefOn() && !DMCtorSkip("lockfirstpage");
    gLockFirstPage = on;
    if (on) DMLockFirstPageInstallHooks();
    if (on != was) DMLog([NSString stringWithFormat:@"[lockpage] Fix View to First Page %@", on ? @"on" : @"off"]);
    if (gDMInCtor) {
        if (on) dispatch_async(dispatch_get_main_queue(), ^{ DMLockFirstPageSnapIfNeeded(NO); });
        return;
    }
    if (on && !was) DMLockFirstPageSnapIfNeeded(YES);
}

__attribute__((noinline)) static void DMLockFirstPageSetFromMenu(BOOL on) {
    BOOL was = DMLockFirstPagePrefOn();
    CFPreferencesSetValue(CFSTR(MSBD_LOCK_FIRST_PAGE_KEY), on ? kCFBooleanTrue : kCFBooleanFalse, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesAppSynchronize(MSB_DOMAIN);
    if ((was ? 1 : 0) != (on ? 1 : 0)) {
        MSBDLockFirstPageNoteRecent(MSBD_RECENT_SWITCH_PATH, (long)time(NULL), "com.besiktasliseba.macstatusbar", MSBD_LOCK_FIRST_PAGE_KEY, MSBD_LOCK_FIRST_PAGE_TITLE, on ? 1 : 0, (int)getpid());
    }
    DMLockFirstPageApplyPref();
    notify_post("com.besiktasliseba.macstatusbar.finder.pref");
    notify_post(MSBD_DESKTOP_VIEWMENU_NOTIFY);
}

__attribute__((noinline)) static void DMLockFirstPagePrependMenuRow(NSMutableArray *items, UIButton *btn) {
    if (!items || DMExternalScreenOf(btn) != nil) return;
    DMRow *r = [[DMRow alloc] initWithTitle:@MSBD_LOCK_FIRST_PAGE_TITLE enabled:YES handler:DMCloseThen(^{
        DMLockFirstPageSetFromMenu(!gLockFirstPage);
    })];
    r.checked = gLockFirstPage;
    [items insertObject:[NSNull null] atIndex:0];
    [items insertObject:r atIndex:0];
}
#define MSBD_LOCK_FIRST_PAGE_MENU_ROW(items, btn) DMLockFirstPagePrependMenuRow((items), (btn))

// ---- Desktop menu bar's permanent View menu (Finder, Edit, View, Go, Window; attributed to finder in CrashMap) ----------------------------------
static BOOL DMFinderDesktopViewHasItems(void) {
    if (!gDesktop) return NO;
    for (UIView *sub in gDesktop.subviews) {
        if ([sub isKindOfClass:[DMDesktopItemView class]] && !sub.hidden) return YES;
    }
    return NO;
}

__attribute__((noinline)) static void DMFinderDesktopViewSetSwitch(const char *key, const char *recentTitle, BOOL was, BOOL on) {
    CFStringRef cfKey = CFStringCreateWithCString(kCFAllocatorDefault, key, kCFStringEncodingUTF8);
    if (!cfKey) return;
    CFPreferencesSetValue(cfKey, on ? kCFBooleanTrue : kCFBooleanFalse, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFRelease(cfKey);
    CFPreferencesAppSynchronize(MSB_DOMAIN);
    if ((was ? 1 : 0) != (on ? 1 : 0)) {
        MSBDLockFirstPageNoteRecent(MSBD_RECENT_SWITCH_PATH, (long)time(NULL), "com.besiktasliseba.macstatusbar", key, recentTitle, on ? 1 : 0, (int)getpid());
    }
    DMDesktopApplyPref();
    notify_post("com.besiktasliseba.macstatusbar.finder.pref");
    notify_post(MSBD_DESKTOP_VIEWMENU_NOTIFY);
}

__attribute__((noinline)) static void DMFinderDesktopViewSetIconSize(double pts) {
    if (pts <= 0.0) {
        CFPreferencesSetValue(CFSTR("desktopIconSize"), NULL, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    } else {
        CFNumberRef num = CFNumberCreate(kCFAllocatorDefault, kCFNumberDoubleType, &pts);
        if (num) {
            CFPreferencesSetValue(CFSTR("desktopIconSize"), num, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
            CFRelease(num);
        }
    }
    CFPreferencesAppSynchronize(MSB_DOMAIN);
    DMDesktopApplyPref();
    notify_post("com.besiktasliseba.macstatusbar.finder.pref");
    notify_post(MSBD_DESKTOP_VIEWMENU_NOTIFY);
}

static NSArray *DMFinderDesktopViewIconSizeRows(void) {
    double cur = gDesktopIconSize;
    int match = MSBDDesktopViewIconPresetMatch(cur);
    NSMutableArray *rows = [NSMutableArray array];
    DMRow *home = [[DMRow alloc] initWithTitle:@"Match Home Screen" enabled:YES handler:DMCloseThen(^{
        DMFinderDesktopViewSetIconSize(0.0);
    })];
    home.checked = (match == -1);
    [rows addObject:home];
    [rows addObject:[NSNull null]];
    for (int i = 0; i < kMSBDDesktopViewIconPresetCount; i++) {
        double pts = MSBDDesktopViewIconPresetPoints(i);
        NSString *title = [NSString stringWithUTF8String:MSBDDesktopViewIconPresetTitle(i)];
        DMRow *r = [[DMRow alloc] initWithTitle:title enabled:YES handler:DMCloseThen(^{
            DMFinderDesktopViewSetIconSize(pts);
        })];
        r.checked = (match == i);
        [rows addObject:r];
    }
    if (match == -2) {
        [rows addObject:[NSNull null]];
        DMRow *custom = [[DMRow alloc] initWithTitle:[NSString stringWithFormat:@"Custom (%.0f pt)", cur] enabled:NO handler:nil];
        custom.checked = YES;
        [rows addObject:custom];
    }
    return rows;
}

static BOOL DMFinderDesktopViewAvailable(void) {
    return !DMCtorSkip("desktop") && (!DMNewOS() || DMDesktopNewOSReady());
}

__attribute__((noinline)) static NSArray *DMFinderDesktopViewBuildMenuItems(void) {
    int ids[16];
    BOOL ready = DMFinderDesktopViewAvailable();
    BOOL hasItems = ready && gDesktopOn && DMFinderDesktopViewHasItems();
    int count = MSBDDesktopViewBuildRows(ready ? 1 : 0, gDesktopOn ? 1 : 0, hasItems ? 1 : 0, gDesktopHideNames ? 1 : 0, gDesktopNotesOn ? 1 : 0, ids, 16);
    NSMutableArray *items = [NSMutableArray array];
    for (int i = 0; i < count && i < 16; i++) {
        int idv = ids[i];
        if (idv == kMSBDDesktopViewDivider) {
            [items addObject:[NSNull null]];
            continue;
        }
        NSString *title = [NSString stringWithUTF8String:MSBDDesktopViewRowTitle(idv)];
        if (idv == kMSBDDesktopViewFixFirstPage) {
            DMRow *r = [[DMRow alloc] initWithTitle:title enabled:YES handler:DMCloseThen(^{
                DMLockFirstPageSetFromMenu(!gLockFirstPage);
            })];
            r.checked = gLockFirstPage;
            [items addObject:r];
        } else if (idv == kMSBDDesktopViewCleanUp) {
            DMRow *r = [[DMRow alloc] initWithTitle:title enabled:YES handler:DMCloseThen(^{
                [gDesktop dm_cleanUp];
            })];
            [items addObject:r];
        } else if (idv == kMSBDDesktopViewIconSizeSubmenu) {
            __block __weak DMRow *weakRow = nil;
            DMRow *r = [[DMRow alloc] initWithTitle:title enabled:YES handler:^{
                UIControl *ov = (UIControl *)gOverlay;
                DMRow *row = weakRow;
                if (!ov || !row) return;
                DMFinderMenuPanel(ov, DMFinderDesktopViewIconSizeRows(), [row convertRect:row.bounds toView:ov], YES, 2);
            }];
            r.hint = @"›";
            weakRow = r;
            [items addObject:r];
        } else if (idv == kMSBDDesktopViewShowIcons) {
            [items addObject:[[DMRow alloc] initWithTitle:title enabled:YES handler:DMCloseThen(^{
                DMFinderDesktopViewSetSwitch("desktopIcons", "Show Desktop Icons", NO, YES);
            })]];
        } else if (idv == kMSBDDesktopViewHideIcons) {
            [items addObject:[[DMRow alloc] initWithTitle:title enabled:YES handler:DMCloseThen(^{
                DMFinderDesktopViewSetSwitch("desktopIcons", "Show Desktop Icons", YES, NO);
            })]];
        } else if (idv == kMSBDDesktopViewShowIconNames) {
            [items addObject:[[DMRow alloc] initWithTitle:title enabled:YES handler:DMCloseThen(^{
                DMFinderDesktopViewSetSwitch("desktopHideNames", "Hide Desktop Icon Names", YES, NO);
            })]];
        } else if (idv == kMSBDDesktopViewHideIconNames) {
            [items addObject:[[DMRow alloc] initWithTitle:title enabled:YES handler:DMCloseThen(^{
                DMFinderDesktopViewSetSwitch("desktopHideNames", "Hide Desktop Icon Names", NO, YES);
            })]];
        } else if (idv == kMSBDDesktopViewShowStickyNotes) {
            [items addObject:[[DMRow alloc] initWithTitle:title enabled:YES handler:DMCloseThen(^{
                DMFinderDesktopViewSetSwitch("stickyNotes", "Show Sticky Notes", NO, YES);
            })]];
        } else if (idv == kMSBDDesktopViewHideStickyNotes) {
            [items addObject:[[DMRow alloc] initWithTitle:title enabled:YES handler:DMCloseThen(^{
                DMFinderDesktopViewSetSwitch("stickyNotes", "Show Sticky Notes", YES, NO);
            })]];
        }
    }
    return items;
}

__attribute__((noinline)) static void DMFinderDesktopViewMenuOpen(UIButton *btn) {
    if (DMTitleTapWithMenuOpen(btn)) return;
    for (UIView *v in [gOverlay.subviews copy]) if (v.tag >= 2) [v removeFromSuperview];
    DMPresentMenu(btn, kViewLabelKey, kViewPillKey, DMFinderDesktopViewBuildMenuItems());
}

#if DEBUG && !defined(MSBD_LOCK_FIRST_PAGE_SIM)
__attribute__((noinline)) static BOOL DMLockFirstPageTrigger(NSString *cmd) {
    if ([cmd isEqualToString:@"lockpage_state"]) {
        UIView *fv = DMLockFirstPageMainRootFolderView();
        UIViewController *rfc = DMLockFirstPageRootFolderController();
        long long firstIdx = -1, curIdx = -1;
        DMLockFirstPageFirstIndexOf(fv, &firstIdx);
        if (!DMLockFirstPageAskLongLong(fv, NSSelectorFromString(@"currentPageIndex"), &curIdx))
            DMLockFirstPageAskLongLong(rfc, NSSelectorFromString(@"currentPageIndex"), &curIdx);
        SEL svSel = NSSelectorFromString(@"scrollView");
        UIScrollView *sv = ([fv respondsToSelector:svSel]) ? DMCall(fv, @"scrollView") : nil;
        double page1X = NAN; int rtl = 0;
        if ([sv isKindOfClass:[UIScrollView class]]) DMLockFirstPageMetricsForRootView(fv, sv, &page1X, &rtl);
        BOOL barViewShown = NO;
        for (UIView *fg in gCopies.allObjects) {
            UIButton *vb = objc_getAssociatedObject(fg, kViewButtonKey);
            if (vb && !vb.hidden && fg.window && !fg.window.hidden && !DMExternalScreenOf(fg)) { barViewShown = YES; break; }
        }
        DMLog([NSString stringWithFormat:@"[lockpage] state: pref=%d hooked=%d active=%d cur=%lld first=%lld offX=%.1f page1X=%.1f rtl=%d barView=%d finder=%d desktop=%d",
               gLockFirstPage ? 1 : 0, gLockFirstPageHooksInstalled ? 1 : 0, DMLockFirstPageActiveForRootView(fv) ? 1 : 0,
               curIdx, firstIdx, [sv isKindOfClass:[UIScrollView class]] ? sv.contentOffset.x : -1.0, page1X, rtl,
               barViewShown ? 1 : 0, gFinderOn ? 1 : 0, gDesktopOn ? 1 : 0]);
        return YES;
    }
    if ([cmd isEqualToString:@"lockpage_0"] || [cmd isEqualToString:@"lockpage_1"]) {
        DMLockFirstPageSetFromMenu([cmd hasSuffix:@"_1"]);
        return YES;
    }
    if ([cmd hasPrefix:@"lockpage_goto_"]) {
        long long page = [[cmd substringFromIndex:14] longLongValue];
        UIViewController *rfc = DMLockFirstPageRootFolderController();
        SEL setSel = NSSelectorFromString(@"setCurrentPageIndex:animated:");
        BOOL ok = rfc && [rfc respondsToSelector:setSel] && ((BOOL (*)(id, SEL, long long, BOOL))objc_msgSend)(rfc, setSel, page, NO);
        DMLog([NSString stringWithFormat:@"[lockpage] goto %lld -> ok=%d", page, ok ? 1 : 0]);
        return YES;
    }
    if ([cmd isEqualToString:@"lockpage_edit_1"] || [cmd isEqualToString:@"lockpage_edit_0"]) {
        BOOL ed = [cmd hasSuffix:@"_1"];
        id im = DMLockFirstPageIconManager();
        SEL s = @selector(setEditing:);
        if (im && [im respondsToSelector:s]) ((void (*)(id, SEL, BOOL))objc_msgSend)(im, s, ed);
        DMLog([NSString stringWithFormat:@"[lockpage] setEditing:%d", ed ? 1 : 0]);
        return YES;
    }
    if ([cmd isEqualToString:@"deskview_rows"]) {
        NSArray *items = DMFinderDesktopViewBuildMenuItems();
        NSMutableArray *desc = [NSMutableArray array];
        for (id it in items) {
            if (it == [NSNull null]) [desc addObject:@"---"];
            else if ([it isKindOfClass:[DMRow class]]) {
                DMRow *r = (DMRow *)it;
                [desc addObject:[NSString stringWithFormat:@"%@%@%@", r.checked ? @"[x] " : @"", r.label.text ?: @"", r.hint.length ? [NSString stringWithFormat:@" (%@)", r.hint] : @""]];
            }
        }
        DMLog([NSString stringWithFormat:@"[deskview] rows (%lu): %@", (unsigned long)items.count, [desc componentsJoinedByString:@" | "]]);
        return YES;
    }
    if ([cmd isEqualToString:@"deskview_open"]) {
        for (UIView *fg in gCopies.allObjects) {
            UIButton *vb = objc_getAssociatedObject(fg, kViewButtonKey);
            if (vb && !vb.hidden && fg.window && !fg.window.hidden && !DMExternalScreenOf(fg)) {
                DMFinderDesktopViewMenuOpen(vb);
                DMLog(@"[deskview] opened from bar");
                return YES;
            }
        }
        DMLog(@"[deskview] no visible iPad View button");
        return YES;
    }
    return NO;
}
#endif

#endif
