// DockPicture.h -- where a Dock icon's picture is drawn (GitHub #32, found and first repaired by HYWmdev in a fork of 1.9.2): a window is minimized into the
// picture one sees and comes back out of it. An icon's view is its touch area, and that is bigger: 76 pt for a picture of 41.65 pt on iPadOS 16.7.7, 68 pt for
// one of 48 pt on 17.5.1. The flight ended in that whole square: wider than the icon, and before it.
// The same reading as the Dock part's (dock/Dock.x DMDockPicture, dock/DockStyle.m DMStylePicture), here because the windows need it with that part off too.
// Every getter is asked in the one shape read here; anything else, and a crash in this piece before (tools/crashmap-rules.txt genieMinimize): the whole view,
// as in 1.9.5.3. Main thread only. Mac test: tools/test-dockpicture.sh.
#ifndef MSBD_DOCK_PICTURE_H
#define MSBD_DOCK_PICTURE_H
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <math.h>
#include <string.h>

#ifndef MSBD_DOCK_PICTURE_IOS   // (the test sets it: every iPadOS on one Mac)
#define MSBD_DOCK_PICTURE_IOS ((long)[NSProcessInfo processInfo].operatingSystemVersion.majorVersion)
#endif
#if defined(__x86_64__)
#define MSBD_DOCK_PICTURE_RECT objc_msgSend_stret   // (the Mac test on an Intel Mac: a CGRect comes back another way there)
#else
#define MSBD_DOCK_PICTURE_RECT objc_msgSend
#endif
__attribute__((visibility("hidden"))) int MSBDCoreDeskCrashSkipped(const char *name);   // (StatusBar.x: one list read per process)

static BOOL MSBDDockPictureAsks(id o, SEL s, const char *types) {
    Method m = o ? class_getInstanceMethod(object_getClass(o), s) : NULL;
    return m && !strcmp(method_getTypeEncoding(m) ?: "", types);
}
// 17 and later: the icon image view itself, among the icon view's subviews, or (18) in a container that carries the scale.
static UIView *MSBDDockPictureView(UIView *icon) {
    for (UIView *v in icon.subviews) if (!v.hidden && [NSStringFromClass([v class]) rangeOfString:@"IconImageView"].location != NSNotFound) return v;
    SEL get = NSSelectorFromString(@"_iconImageView");
    id pic = MSBDDockPictureAsks(icon, get, "@16@0:8") ? ((id (*)(id, SEL))objc_msgSend)(icon, get) : nil;
    return [pic isKindOfClass:[UIView class]] && pic != icon && [pic isDescendantOfView:icon] ? pic : nil;
}
static BOOL MSBDDockPictureFits(CGRect r, CGRect all) {   // (a size, and its middle in the icon's view)
    return isfinite(r.origin.x) && isfinite(r.origin.y) && r.size.width > 8.0 && r.size.height > 8.0 && isfinite(r.size.width) && isfinite(r.size.height)
        && CGRectContainsPoint(all, CGPointMake(CGRectGetMidX(r), CGRectGetMidY(r)));
}
static CGRect MSBDDockPictureRect(UIView *icon) {   // (in the icon view's own space)
    CGRect all = icon.bounds;
    Class ic = objc_getClass("SBIconView");
    if (!ic || ![icon isKindOfClass:ic] || MSBDCoreDeskCrashSkipped("genieMinimize")) return all;
    if (MSBD_DOCK_PICTURE_IOS >= 17) {
        UIView *pic = MSBDDockPictureView(icon);
        CGRect r = pic ? [pic convertRect:pic.bounds toView:icon] : CGRectNull;
        return MSBDDockPictureFits(r, all) ? r : all;
    }
    // 15 and 16: the picture's frame, drawn smaller about its middle by the Dock's content scale (the icon view's own, else the first view's above that has one).
    SEL frame = NSSelectorFromString(@"iconImageFrame"), scale = NSSelectorFromString(@"iconContentScale");
    if (!MSBDDockPictureAsks(icon, frame, "{CGRect={CGPoint=dd}{CGSize=dd}}16@0:8")) return all;
    CGRect img = ((CGRect (*)(id, SEL))MSBD_DOCK_PICTURE_RECT)(icon, frame);
    CGFloat k = 1.0;
    for (UIView *v = icon; v; v = v.superview) {
        if (!MSBDDockPictureAsks(v, scale, "d16@0:8")) continue;
        CGFloat s = ((CGFloat (*)(id, SEL))objc_msgSend)(v, scale);
        if (isfinite(s) && s > 0.1 && s <= 1.5) { k = s; break; }
    }
    CGRect r = CGRectMake(CGRectGetMidX(img) - img.size.width * k / 2.0, CGRectGetMidY(img) - img.size.height * k / 2.0, img.size.width * k, img.size.height * k);
    return MSBDDockPictureFits(r, all) ? r : all;
}
#endif
