// BarStatusIcon.h -- which views in the status bar's regions are status icons (1.9.5.2, 569). Our own icons (Wi-Fi, VPN, bell, SSH) stand left of
// the first of them, so a view taken for an icon that is none moves ours.
//
// What went wrong (KT, 18.5, 24 Dec: some icons slid to the middle of the bar when iPadOS's activity icon was pointed at or pressed; measured on
// 16.7.7): while the pointer lights an item of the bar, UIKit puts the light and its helpers beside the item, into the same region
// (_UIPointerContentEffect): a platter over the item, and a copy (_UIPortalView) and a brightness sensor (_UILumaTrackingBackdropView) of
// 1 x 1 pt at the region's very start, far left of its first icon. Any view at least 1 pt wide counted, so the icons "began" in the bar's middle
// at our next layout: ours went there, and the titles and the date gave way to them.
//
// iPadOS's own icons all answer to one protocol of its status bar (the views of its display items: _UIStatusBarDisplayable on 15 and 16,
// STUIStatusBarDisplayable on 17 and later); UIKit's helpers, the plain views and the press highlight do not. So: an icon is a shown view that
// answers to it. A view of another tweak's own class counts as before. Where iPadOS has no such protocol, everything counts but the pointer's helpers.
#ifndef MSBD_BAR_STATUS_ICON_H
#define MSBD_BAR_STATUS_ICON_H
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#include <string.h>

// The pointer's light and its helpers, by class: never an icon, and nothing of the bar's own is drawn by them.
static inline BOOL MSBDBarIsPointerHelper(UIView *v) {
    const char *n = v ? class_getName(object_getClass(v)) : "";
    return !strncmp(n, "_UIPointer", 10) || !strcmp(n, "_UIPortalView") || !strcmp(n, "_UILumaTrackingBackdropView");
}
// The protocol iPadOS's icons in this region answer to; nil when none of them answers to one (another iPadOS's way: then as before, helpers left out).
// Asked anew each time: 17 and later may know both names, and theirs only counts once SystemStatusUI is there.
static inline Protocol *MSBDBarItemProtocolIn(UIView *region) {
    Protocol *p = objc_getProtocol("STUIStatusBarDisplayable") ?: objc_getProtocol("_UIStatusBarDisplayable");
    if (p) for (UIView *v in region.subviews) if ([v conformsToProtocol:p]) return p;
    return nil;
}
static inline BOOL MSBDBarClassIsApples(Class c) {   // (a class of iPadOS's own; one of no image, made at run time, counts as such)
    const char *image = c ? class_getImageName(c) : NULL;
    return !image || !strncmp(image, "/System/", 8) || !strncmp(image, "/usr/lib/", 9);
}
// One of the icons, shown or not
static inline BOOL MSBDBarViewIsIcon(UIView *v, Protocol *item) {
    if (!v || MSBDBarIsPointerHelper(v)) return NO;
    if (!item || [v conformsToProtocol:item]) return YES;
    return !MSBDBarClassIsApples([v class]);
}
// ... and it takes room in the bar now
static inline BOOL MSBDBarIconShown(UIView *v, Protocol *item) {
    return v && !v.hidden && v.alpha >= 0.05 && v.bounds.size.width >= 1.0 && MSBDBarViewIsIcon(v, item);
}
static inline NSUInteger MSBDBarIconCount(UIView *region, Protocol *item) {
    NSUInteger n = 0;
    for (UIView *v in region.subviews) if (MSBDBarViewIsIcon(v, item)) n++;
    return n;
}
#endif
