// InputFlowGuard.h -- keyboard input host flow-layout negative/NaN size guard (GitHub #28).
// On iPadOS 16 Stage Manager in a window with a hardware keyboard or minimized keyboard, UIInputSetHostView lays out synchronously during
// -[UIInputWindowControllerHostingItem setInputView:] -> -[UIKeyboard didMoveToWindow] -> -[UIInputSetHostView layoutIfNeeded] while the windowed
// compact input assistant container (_UIKeyboardUIPositionInWindowedAppBounds) still has zero or compact pill width. Any UICollectionView with a
// UICollectionViewFlowLayout inside UIInputSetHostView whose delegate subtracts fixed margins or divides by zero columns returns a negative or NaN
// CGSize, tripping UIKitCore's assertion in -[UICollectionViewFlowLayout _getSizingInfosWithExistingSizingDictionary:] (fcmp d, #0.0; b.lt).
// Scope: strictly collection views inside UIInputSetHostView on the main thread. Normal app collection views outside UIInputSetHostView are never
// touched, valid >= 0 finite sizes pass through unchanged, and zero work runs at rest. Objective-C runtime + CoreGraphics only (no UIKit import).
#pragma once
#include <math.h>
#include <stdbool.h>
#include <stddef.h>

// UIKitCore's ARM64 check in _getSizingInfosWithExistingSizingDictionary: is `fcmp d, #0.0; cset w, lt`, which fires on `< 0.0` AND on `NaN`.
// Non-finite `+Inf` is also clamped so downstream content-size arithmetic never turns `Inf - Inf` into `NaN`.
static inline bool MSBDInputFlowAxisNeedsClamp(double v) {
    return !(v >= 0.0) || !isfinite(v);
}

static inline bool MSBDInputFlowSizeNeedsClamp(double width, double height) {
    return MSBDInputFlowAxisNeedsClamp(width) || MSBDInputFlowAxisNeedsClamp(height);
}

static inline double MSBDInputFlowClampAxis(double v) {
    return (v > 0.0 && isfinite(v)) ? v : 0.0;
}

static inline bool MSBDInputFlowShouldGuard(bool onMainThread, bool enabled, bool inInputSetHost) {
    return onMainThread && enabled && inInputSetHost;
}

// Compares a runtime method type encoding (with register/stack byte offsets stripped outside `[N]` array bounds, and x86_64 `'c'` BOOL normalized
// when `'B'` is expected) against `wantPrefix` concatenated with `wantTail`, with zero heap allocation or fixed-size scratch buffer.
static inline bool MSBDInputFlowTypesMatch(const char *actual, const char *wantPrefix, const char *wantTail) {
    if (!actual || !wantPrefix || !wantTail) return false;
    const char *seg = wantPrefix;
    int which = 0;
    int brackets = 0;
    for (const char *p = actual; *p; p++) {
        char ch = *p;
        if (ch == '[') brackets++;
        else if (ch == ']' && brackets > 0) brackets--;
        else if (ch >= '0' && ch <= '9' && brackets == 0) continue;
        while (*seg == '\0' && which == 0) {
            seg = wantTail;
            which = 1;
        }
        if (*seg == '\0') return false;
        char norm = (ch == 'c' && *seg == 'B') ? 'B' : ch;
        if (norm != *seg) return false;
        seg++;
    }
    while (*seg == '\0' && which == 0) {
        seg = wantTail;
        which = 1;
    }
    return *seg == '\0';
}

#ifdef __OBJC__
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <objc/runtime.h>
#import <objc/message.h>

enum {
    kMSBDInputFlowMaxAncestorDepth = 32,
    kMSBDInputFlowItemSlotMax = 16,
    kMSBDInputFlowRefSlotMax = 8
};

static inline CGSize MSBDInputFlowClampCGSize(CGSize s) {
    if (!MSBDInputFlowSizeNeedsClamp((double)s.width, (double)s.height)) return s;
    return CGSizeMake((CGFloat)MSBDInputFlowClampAxis((double)s.width),
                      (CGFloat)MSBDInputFlowClampAxis((double)s.height));
}

// Resolves the exact class in `cls`'s hierarchy that defines the Method `class_getInstanceMethod(cls, sel)` without messaging any class (+initialize
// does not run). Subclasses that merely inherit (including KVO subclasses) resolve to the defining superclass; subclasses with their own override
// resolve to themselves so `[super ...]` calls dispatch cleanly to the superclass's own slot without recursion.
static inline Class MSBDInputFlowDefiningClass(Class cls, SEL sel) {
    if (!cls || !sel) return Nil;
    Method m = class_getInstanceMethod(cls, sel);
    if (!m) return Nil;
    Class cur = cls;
    while (cur) {
        Class sup = class_getSuperclass(cur);
        if (!sup || class_getInstanceMethod(sup, sel) != m) return cur;
        cur = sup;
    }
    return cur;
}

static inline BOOL MSBDInputFlowViewInHost(id view, Class hostClass, Class baseViewClass) {
    if (!view || !hostClass || !baseViewClass) return NO;
    SEL sSuper = sel_registerName("superview");
    id cur = view;
    id seen[kMSBDInputFlowMaxAncestorDepth];
    int count = 0;
    for (int depth = 0; cur && depth < kMSBDInputFlowMaxAncestorDepth; depth++) {
        if ([cur isKindOfClass:hostClass]) return YES;
        if (![cur isKindOfClass:baseViewClass]) return NO;
        for (int i = 0; i < count; i++) {
            if (seen[i] == cur) return NO;
        }
        seen[count++] = cur;
        id next = ((id (*)(id, SEL))objc_msgSend)(cur, sSuper);
        if (next == cur) return NO;
        cur = next;
    }
    return NO;
}

typedef CGSize (*MSBDInputFlowItemIMP)(id, SEL, id, id, id);
typedef CGSize (*MSBDInputFlowRefIMP)(id, SEL, id, id, NSInteger);

typedef struct { Class cls; MSBDInputFlowItemIMP orig; } MSBDInputFlowItemSlot;
typedef struct { Class cls; MSBDInputFlowRefIMP orig; } MSBDInputFlowRefSlot;

static BOOL gMSBDInputFlowInstalled;
static Class gMSBDInputHostClass;
static Class gMSBDViewBaseClass;
static BOOL (*gMSBDInputFlowEnabledFn)(void);
static void (*oMSBDGetSizingInfos)(id, SEL, id);

static SEL gMSBDSelCollectionView;
static SEL gMSBDSelDelegate;
static SEL gMSBDSelItemSize;
static SEL gMSBDSelSetItemSize;
static SEL gMSBDSelHeaderRefSize;
static SEL gMSBDSelSetHeaderRefSize;
static SEL gMSBDSelFooterRefSize;
static SEL gMSBDSelSetFooterRefSize;
static SEL gMSBDSelSizeForItem;
static SEL gMSBDSelRefHeader;
static SEL gMSBDSelRefFooter;

static MSBDInputFlowItemSlot gMSBDItemSlots[kMSBDInputFlowItemSlotMax];
static int gMSBDItemSlotCount;
static MSBDInputFlowRefSlot gMSBDHeaderSlots[kMSBDInputFlowRefSlotMax];
static int gMSBDHeaderSlotCount;
static MSBDInputFlowRefSlot gMSBDFooterSlots[kMSBDInputFlowRefSlotMax];
static int gMSBDFooterSlotCount;

static CGSize MSBDInputFlowCallItemSlot(int idx, id self, SEL _cmd, id cv, id layout, id indexPath) {
    MSBDInputFlowItemIMP orig = gMSBDItemSlots[idx].orig;
    if (!orig) return CGSizeZero;
    CGSize s = orig(self, _cmd, cv, layout, indexPath);
    bool onMain = [NSThread isMainThread] ? true : false;
    bool en = (!gMSBDInputFlowEnabledFn || gMSBDInputFlowEnabledFn()) ? true : false;
    bool inHost = (onMain && en && MSBDInputFlowViewInHost(cv, gMSBDInputHostClass, gMSBDViewBaseClass)) ? true : false;
    if (!MSBDInputFlowShouldGuard(onMain, en, inHost)) return s;
    return MSBDInputFlowClampCGSize(s);
}

static CGSize MSBDInputFlowCallRefSlot(MSBDInputFlowRefSlot *slots, int idx, id self, SEL _cmd, id cv, id layout, NSInteger sec) {
    MSBDInputFlowRefIMP orig = slots[idx].orig;
    if (!orig) return CGSizeZero;
    CGSize s = orig(self, _cmd, cv, layout, sec);
    bool onMain = [NSThread isMainThread] ? true : false;
    bool en = (!gMSBDInputFlowEnabledFn || gMSBDInputFlowEnabledFn()) ? true : false;
    bool inHost = (onMain && en && MSBDInputFlowViewInHost(cv, gMSBDInputHostClass, gMSBDViewBaseClass)) ? true : false;
    if (!MSBDInputFlowShouldGuard(onMain, en, inHost)) return s;
    return MSBDInputFlowClampCGSize(s);
}

#define MSBD_INPUTFLOW_ITEM_TRAMP(N) \
    static CGSize hMSBDInputFlowItem_##N(id self, SEL _cmd, id cv, id layout, id ip) { \
        return MSBDInputFlowCallItemSlot((N), self, _cmd, cv, layout, ip); \
    }
MSBD_INPUTFLOW_ITEM_TRAMP(0)  MSBD_INPUTFLOW_ITEM_TRAMP(1)  MSBD_INPUTFLOW_ITEM_TRAMP(2)  MSBD_INPUTFLOW_ITEM_TRAMP(3)
MSBD_INPUTFLOW_ITEM_TRAMP(4)  MSBD_INPUTFLOW_ITEM_TRAMP(5)  MSBD_INPUTFLOW_ITEM_TRAMP(6)  MSBD_INPUTFLOW_ITEM_TRAMP(7)
MSBD_INPUTFLOW_ITEM_TRAMP(8)  MSBD_INPUTFLOW_ITEM_TRAMP(9)  MSBD_INPUTFLOW_ITEM_TRAMP(10) MSBD_INPUTFLOW_ITEM_TRAMP(11)
MSBD_INPUTFLOW_ITEM_TRAMP(12) MSBD_INPUTFLOW_ITEM_TRAMP(13) MSBD_INPUTFLOW_ITEM_TRAMP(14) MSBD_INPUTFLOW_ITEM_TRAMP(15)
#undef MSBD_INPUTFLOW_ITEM_TRAMP

static const IMP kMSBDItemTramps[kMSBDInputFlowItemSlotMax] = {
    (IMP)hMSBDInputFlowItem_0,  (IMP)hMSBDInputFlowItem_1,  (IMP)hMSBDInputFlowItem_2,  (IMP)hMSBDInputFlowItem_3,
    (IMP)hMSBDInputFlowItem_4,  (IMP)hMSBDInputFlowItem_5,  (IMP)hMSBDInputFlowItem_6,  (IMP)hMSBDInputFlowItem_7,
    (IMP)hMSBDInputFlowItem_8,  (IMP)hMSBDInputFlowItem_9,  (IMP)hMSBDInputFlowItem_10, (IMP)hMSBDInputFlowItem_11,
    (IMP)hMSBDInputFlowItem_12, (IMP)hMSBDInputFlowItem_13, (IMP)hMSBDInputFlowItem_14, (IMP)hMSBDInputFlowItem_15
};

#define MSBD_INPUTFLOW_HDR_TRAMP(N) \
    static CGSize hMSBDInputFlowHdr_##N(id self, SEL _cmd, id cv, id layout, NSInteger sec) { \
        return MSBDInputFlowCallRefSlot(gMSBDHeaderSlots, (N), self, _cmd, cv, layout, sec); \
    }
#define MSBD_INPUTFLOW_FTR_TRAMP(N) \
    static CGSize hMSBDInputFlowFtr_##N(id self, SEL _cmd, id cv, id layout, NSInteger sec) { \
        return MSBDInputFlowCallRefSlot(gMSBDFooterSlots, (N), self, _cmd, cv, layout, sec); \
    }
MSBD_INPUTFLOW_HDR_TRAMP(0) MSBD_INPUTFLOW_HDR_TRAMP(1) MSBD_INPUTFLOW_HDR_TRAMP(2) MSBD_INPUTFLOW_HDR_TRAMP(3)
MSBD_INPUTFLOW_HDR_TRAMP(4) MSBD_INPUTFLOW_HDR_TRAMP(5) MSBD_INPUTFLOW_HDR_TRAMP(6) MSBD_INPUTFLOW_HDR_TRAMP(7)
MSBD_INPUTFLOW_FTR_TRAMP(0) MSBD_INPUTFLOW_FTR_TRAMP(1) MSBD_INPUTFLOW_FTR_TRAMP(2) MSBD_INPUTFLOW_FTR_TRAMP(3)
MSBD_INPUTFLOW_FTR_TRAMP(4) MSBD_INPUTFLOW_FTR_TRAMP(5) MSBD_INPUTFLOW_FTR_TRAMP(6) MSBD_INPUTFLOW_FTR_TRAMP(7)
#undef MSBD_INPUTFLOW_HDR_TRAMP
#undef MSBD_INPUTFLOW_FTR_TRAMP

static const IMP kMSBDHeaderTramps[kMSBDInputFlowRefSlotMax] = {
    (IMP)hMSBDInputFlowHdr_0, (IMP)hMSBDInputFlowHdr_1, (IMP)hMSBDInputFlowHdr_2, (IMP)hMSBDInputFlowHdr_3,
    (IMP)hMSBDInputFlowHdr_4, (IMP)hMSBDInputFlowHdr_5, (IMP)hMSBDInputFlowHdr_6, (IMP)hMSBDInputFlowHdr_7
};
static const IMP kMSBDFooterTramps[kMSBDInputFlowRefSlotMax] = {
    (IMP)hMSBDInputFlowFtr_0, (IMP)hMSBDInputFlowFtr_1, (IMP)hMSBDInputFlowFtr_2, (IMP)hMSBDInputFlowFtr_3,
    (IMP)hMSBDInputFlowFtr_4, (IMP)hMSBDInputFlowFtr_5, (IMP)hMSBDInputFlowFtr_6, (IMP)hMSBDInputFlowFtr_7
};

static void MSBDInputFlowEnsureItemHook(Class delClass) {
    Class def = MSBDInputFlowDefiningClass(delClass, gMSBDSelSizeForItem);
    if (!def) return;
    for (int i = 0; i < gMSBDItemSlotCount; i++) {
        if (gMSBDItemSlots[i].cls == def) return;
    }
    if (gMSBDItemSlotCount >= kMSBDInputFlowItemSlotMax) return;
    Method m = class_getInstanceMethod(def, gMSBDSelSizeForItem);
    if (!m || !MSBDInputFlowTypesMatch(method_getTypeEncoding(m), @encode(CGSize), "@:@@@")) return;
    int idx = gMSBDItemSlotCount++;
    gMSBDItemSlots[idx].cls = def;
    MSHookMessageEx(def, gMSBDSelSizeForItem, kMSBDItemTramps[idx], (IMP *)&gMSBDItemSlots[idx].orig);
}

static void MSBDInputFlowEnsureRefHook(Class delClass, SEL sel, MSBDInputFlowRefSlot *slots, int *countPtr, const IMP *tramps) {
    Class def = MSBDInputFlowDefiningClass(delClass, sel);
    if (!def) return;
    for (int i = 0; i < *countPtr; i++) {
        if (slots[i].cls == def) return;
    }
    if (*countPtr >= kMSBDInputFlowRefSlotMax) return;
    Method m = class_getInstanceMethod(def, sel);
    char tail[16];
    snprintf(tail, sizeof(tail), "@:@@%s", @encode(NSInteger));
    if (!m || !MSBDInputFlowTypesMatch(method_getTypeEncoding(m), @encode(CGSize), tail)) return;
    int idx = (*countPtr)++;
    slots[idx].cls = def;
    MSHookMessageEx(def, sel, tramps[idx], (IMP *)&slots[idx].orig);
}

static void MSBDInputFlowClampLayoutProperty(id layout, SEL getter, SEL setter) {
    if (!layout || !getter || !setter) return;
    Class cls = object_getClass(layout);
    Method mg = class_getInstanceMethod(cls, getter);
    Method ms = class_getInstanceMethod(cls, setter);
    if (!mg || !ms) return;
    if (!MSBDInputFlowTypesMatch(method_getTypeEncoding(mg), @encode(CGSize), "@:")) return;
    if (!MSBDInputFlowTypesMatch(method_getTypeEncoding(ms), "v@:", @encode(CGSize))) return;
    CGSize cur = ((CGSize (*)(id, SEL))objc_msgSend)(layout, getter);
    if (!MSBDInputFlowSizeNeedsClamp((double)cur.width, (double)cur.height)) return;
    CGSize fixed = MSBDInputFlowClampCGSize(cur);
    ((void (*)(id, SEL, CGSize))objc_msgSend)(layout, setter, fixed);
}

static void hMSBDGetSizingInfos(id self, SEL _cmd, id existingSizingDict) {
    bool onMain = [NSThread isMainThread] ? true : false;
    bool en = (!gMSBDInputFlowEnabledFn || gMSBDInputFlowEnabledFn()) ? true : false;
    if (onMain && en) {
        id cv = ((id (*)(id, SEL))objc_msgSend)(self, gMSBDSelCollectionView);
        bool inHost = MSBDInputFlowViewInHost(cv, gMSBDInputHostClass, gMSBDViewBaseClass) ? true : false;
        if (MSBDInputFlowShouldGuard(onMain, en, inHost)) {
            MSBDInputFlowClampLayoutProperty(self, gMSBDSelItemSize, gMSBDSelSetItemSize);
            MSBDInputFlowClampLayoutProperty(self, gMSBDSelHeaderRefSize, gMSBDSelSetHeaderRefSize);
            MSBDInputFlowClampLayoutProperty(self, gMSBDSelFooterRefSize, gMSBDSelSetFooterRefSize);
            Method mDel = cv ? class_getInstanceMethod(object_getClass(cv), gMSBDSelDelegate) : NULL;
            if (mDel && MSBDInputFlowTypesMatch(method_getTypeEncoding(mDel), "@", "@:")) {
                id del = ((id (*)(id, SEL))objc_msgSend)(cv, gMSBDSelDelegate);
                Class delCls = del ? object_getClass(del) : Nil;
                if (delCls) {
                    MSBDInputFlowEnsureItemHook(delCls);
                    MSBDInputFlowEnsureRefHook(delCls, gMSBDSelRefHeader, gMSBDHeaderSlots, &gMSBDHeaderSlotCount, kMSBDHeaderTramps);
                    MSBDInputFlowEnsureRefHook(delCls, gMSBDSelRefFooter, gMSBDFooterSlots, &gMSBDFooterSlotCount, kMSBDFooterTramps);
                }
            }
        }
    }
    oMSBDGetSizingInfos(self, _cmd, existingSizingDict);
}

static inline BOOL MSBDInputFlowGuardInstall(Class flowLayoutClass,
                                             Class hostViewClass,
                                             Class baseViewClass,
                                             BOOL (*enabledFn)(void)) {
    if (gMSBDInputFlowInstalled) return YES;
    if (!flowLayoutClass || !hostViewClass || !baseViewClass) return NO;
    SEL sSizing = sel_registerName("_getSizingInfosWithExistingSizingDictionary:");
    SEL sCV = sel_registerName("collectionView");
    SEL sSuper = sel_registerName("superview");
    Method mSizing = class_getInstanceMethod(flowLayoutClass, sSizing);
    Method mCV = class_getInstanceMethod(flowLayoutClass, sCV);
    Method mSuper = class_getInstanceMethod(baseViewClass, sSuper);
    if (!mSizing || !mCV || !mSuper) return NO;
    if (!MSBDInputFlowTypesMatch(method_getTypeEncoding(mSizing), "v", "@:@")) return NO;
    if (!MSBDInputFlowTypesMatch(method_getTypeEncoding(mCV), "@", "@:")) return NO;
    if (!MSBDInputFlowTypesMatch(method_getTypeEncoding(mSuper), "@", "@:")) return NO;
    gMSBDInputHostClass = hostViewClass;
    gMSBDViewBaseClass = baseViewClass;
    gMSBDInputFlowEnabledFn = enabledFn;
    gMSBDSelCollectionView = sCV;
    gMSBDSelDelegate = sel_registerName("delegate");
    gMSBDSelItemSize = sel_registerName("itemSize");
    gMSBDSelSetItemSize = sel_registerName("setItemSize:");
    gMSBDSelHeaderRefSize = sel_registerName("headerReferenceSize");
    gMSBDSelSetHeaderRefSize = sel_registerName("setHeaderReferenceSize:");
    gMSBDSelFooterRefSize = sel_registerName("footerReferenceSize");
    gMSBDSelSetFooterRefSize = sel_registerName("setFooterReferenceSize:");
    gMSBDSelSizeForItem = sel_registerName("collectionView:layout:sizeForItemAtIndexPath:");
    gMSBDSelRefHeader = sel_registerName("collectionView:layout:referenceSizeForHeaderInSection:");
    gMSBDSelRefFooter = sel_registerName("collectionView:layout:referenceSizeForFooterInSection:");
    MSHookMessageEx(flowLayoutClass, sSizing, (IMP)hMSBDGetSizingInfos, (IMP *)&oMSBDGetSizingInfos);
    gMSBDInputFlowInstalled = (oMSBDGetSizingInfos != NULL);
    return gMSBDInputFlowInstalled;
}
#endif
