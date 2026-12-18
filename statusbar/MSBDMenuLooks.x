// MSBDMenuLooks.x -- the menu bar module (M04), one of its unit files: the Mac Haptic Touch menus, context menus 15 / 16-18, the Dock menus' arrow,
// the preview target guard, the game status bar. Moved out of MSBDMenuBar.x unchanged in 1.8.9.8 (behaviour as in 1.8.9.7); what the module's files
// share is in MSBDMenuBarInternal.h.
#define MSBD_MENU_BAR_TU 1
#ifndef DM_LOCK_BYPASS
#define DM_LOCK_BYPASS 0
#endif
#import <UIKit/UIKit.h>
#import <UIKit/UIGestureRecognizerSubclass.h>
#import <QuartzCore/QuartzCore.h>
#import <CoreGraphics/CoreGraphics.h>
#import <CoreText/CoreText.h>
#import <NetworkExtension/NetworkExtension.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <dlfcn.h>
#include <notify.h>
#include <ptrauth.h>
#include <pthread.h>
#include <spawn.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include <unistd.h>
#include <stdatomic.h>
#include <os/lock.h>
#include <sys/time.h>
#include <sys/sysctl.h>
#include <sys/utsname.h>
#include <sys/resource.h>
#include <sys/stat.h>
#include <mach/mach.h>
#include <mach/mach_time.h>
#include <mach-o/dyld.h>
#if __has_include(<substrate.h>)
#include <substrate.h>
#else
extern void MSHookMessageEx(Class _class, SEL message, IMP hook, IMP *old);
#endif
#if !DEBUG
#pragma clang diagnostic ignored "-Wunused-function"
#pragma clang diagnostic ignored "-Wunneeded-internal-declaration"
#pragma clang diagnostic ignored "-Wunused-variable"
#pragma clang diagnostic ignored "-Wunused-const-variable"
#endif
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wunused-function"
#define MSBD_MEM_MODEL_NO_IMPL 1
#import "MSBDCoreInternal.h"
#import "MSBDCrashReporter.h"
#define MSBD_CORE_MONOLITH_TU 1
#import "MSBDNativeWindowFinder.h"
#undef MSBD_CORE_MONOLITH_TU
#define MSBD_DMFINDERWINDOW_DECLARED 1
#define MSBD_DMQUICKLOOK_DECLARED 1
#define MSBD_DMFINDERITEM_DECLARED 1
#import "MSBDSystemMenus.h"
#define MSBD_DMWIFIHEADERROW_DECLARED 1
#define MSBD_DMROWSHOST_DECLARED 1
#import "MSBDDesktopNotes.h"
#import "MSBDSystemUtilities.h"
#import "MSBDMacSwitcher.h"
#import "MSBDDisplayRegistry.h"
#import "MSBDDebugTriggers.h"
#import "MSBDInputRouter.h"
#import "MSBDPublishedExports.h"
#include "BarUnlock.h"
#include "OverlayClose.h"
#include "TouchReplay.h"
#include "StartupAssertion.h"
#include "TitleBarRule.h"
#include "WindowMinSize.h"
#include "SMWindowKey.h"
#include "../common/CrossPartAPI.h"
#import "../common/AppBridgeRoute.h" // (scene-action transport to active client scenes and action responses)
#include "../common/VersionGate.h"
#include "../common/WelcomeRule.h"
#include "../common/CrashGuard.h"
#include "../common/CrashStep.h"
#include "../common/EngineBuilds.h"
#include "../common/MacPointerActive.h"
#include "../common/MacPointerStatus.h"
#include "../common/MacResizeCursor.h"
#include "../common/PointerAnim.h"
#include "../common/StageManagerAvailable.h"
#include "../common/SettingsRoot.h"
#include "../common/AlertQueue.h"
#include "../common/CCController.h"
#include "../common/Hypervisor.h"
#include "../common/ReduceMotion.h"
#include "../common/MenuFeel.h"   // (a menu opens at once, a picked row blinks -- plain C, tools/test-menufeel.sh)
#include "../common/ShotMode.h"
#include "../common/OtherTweaks.h"
#include "../common/UpdateCheck.h"
#include "../common/VPNRespring.h"
#include "../common/GuidedAccess.h"
#include "../common/AXText.h"
#include "../common/FocusLock.h"
#include "../common/MenuKeys.h"
#include "../common/BarBackground.h"
#include "../common/DesktopCheck.h"
#include "../common/Relaunch.h"
#include "../common/SSHSwitch.h"
#include "../common/BatteryInside.h"
#include "../common/BatteryMenu.h"
#include "../common/SleepGuard.h"
#include "../common/FinderFolders.h"
#include "../common/HomeFolderRule.h"
#include "../common/BatteryHealthLink.h"
#include "../common/ScrollTurn.h"
#include "../common/NativeTurn.h"
#include "../common/SmoothDrag.h"
#include "../common/DisplayPrefs.h"
#include "../common/MenuBarHeight.h"
#include "../common/MenuBarSize.h"
#include "../common/BarEnds.h"
#include "../common/DotsNotch.h"
#include "../common/MacCardLook.h"
#include "../common/AppMenuRules.h"
#include "../common/PixelGrid.h"
#include "../common/BarFront.h"
#include "../common/DisplayInUse.h"
#include "../common/WindowSize.h"
#include "../common/AppWindowSize.h"
#include "../common/WindowOrder.h"
#include "../common/DockSide.h"
#include "../common/DockAutoHide.h"
#include "../common/TapRule.h"
#include "../common/EditMenuRule.h"
#include "../common/EditMenuRoom.h"
#include "../common/MenuStrip.h"
#include "../common/BarAutoHide.h"
#include "../common/MenuArrow.h"
#include "../common/BarReveal.h"
#include "../common/Diag.h"
#pragma clang diagnostic pop
#import "MSBDMenuBarCore.h"
#import "MSBDMenuBar.h"
#import "MSBDMenuBarInternal.h"
// ---- Intra-module forward declarations ----
static void DMWatchBarOverHidingApp(void);
// ===== macOS-style Haptic Touch menus (M1 pipeline task 4, 2026-09-24; theme only) ===============================================================
// SpringBoard's long-press menus (Home Screen and Dock icons, folders, widgets) use UIKit's own context menu views. Made to look like our status bar
// menus / a macOS menu, ADAPTIVE (2026-09-25): compact Mac rows (30 pt, 14 pt text) while a trackpad or mouse is attached; roomier rows for a
// finger otherwise (40 pt, 15 pt text; a keyboard alone counts as finger use). Everything at native resolution: native font sizes and a smaller
// symbol configuration (never a scale transform: that blurred icons and text). The size is decided once per menu, when it first lays out (kept on
// its _UIContextMenuListView), so an open menu never jumps; the next menu after a connect/disconnect uses the new size. Nothing about what the rows
// do changes; only SpringBoard's own menus are touched (Mac Status Bar runs there only).
// Debug: /tmp/msb-fakeptr = act as if a pointer were attached (debug builds only).
typedef struct { CGFloat rowH, title, subtitle, symbol, top, bottom, leading, iconX; } DMCtxMetrics;
static const DMCtxMetrics kCtxCompact = { 30.0, 14.0, 11.0, 13.0, 20.0, -9.5, 12.0, -22.0 };
static const DMCtxMetrics kCtxFinger  = { 40.0, 15.0, 12.0, 15.0, 25.5, -14.5, 14.0, -25.0 };
static const CGFloat kCtxMaxRowH = 40.0;   // (the taller of the two: rows at or under it may be ours)
static const void *kCtxCompactKey = &kCtxCompactKey;
static const void *kCtxLeadKey = &kCtxLeadKey;   // (on a row's title-stack leading constraint: @[UIKit's own constant, the one set here])
static const CGFloat kCtxSignedLead = 20.0;      // (UIKit's title inset past this leaves room for a sign before the title; a plain row's is under it)
// App Menus > Haptic Touch Menus (with the Home Screen settings since 1.9.0.1; the Status Bar page before): Mac (the default) or Stock (iPadOS's own menus, 28 Sep). Read at most every 2 s, so a
// change applies to the next menu. (debug: /tmp/msb-ctx-stock = the stock look, to compare)
static BOOL DMContextMenuTheme(void) {
    static BOOL on = YES; static CFTimeInterval readAt = -10;
    if (CACurrentMediaTime() - readAt > 2.0) {
        readAt = CACurrentMediaTime(); on = YES;
        CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("contextMenuStyle"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        if (v) { if (CFGetTypeID(v) == CFStringGetTypeID()) on = CFStringCompare((CFStringRef)v, CFSTR("stock"), 0) != kCFCompareEqualTo; CFRelease(v); }
    }
    return on && !DMTestFlag("/tmp/msb-ctx-stock");
}
static BOOL DMCtxPointerNow(void) {
    if (DMTestFlag("/tmp/msb-fakeptr")) return YES;
    id mgr = DMCall([UIApplication sharedApplication], @"mousePointerManager");   // (the same answer as the Pointer row / DMPointerDeviceCheck)
    SEL s = NSSelectorFromString(@"isHardwarePointingDeviceAttached");
    if ([mgr respondsToSelector:s]) return ((BOOL (*)(id, SEL))objc_msgSend)(mgr, s);
    return gDMPointerAttached;
}
static DMCtxMetrics DMCtxMetricsFor(UIView *v) {   // the menu's size, decided the first time one of its views asks
    UIView *list = v;
    Class lc = objc_getClass("_UIContextMenuListView");
    while (list && !(lc && [list isKindOfClass:lc])) list = list.superview;
    static __weak UIView *lastList = nil;   // (a row being made for a menu that is up but not yet in it -- a long menu scrolling -- uses that menu's size)
    if (!list && lastList.window) list = lastList;
    NSNumber *n = list ? objc_getAssociatedObject(list, kCtxCompactKey) : nil;
    if (!n) {
        n = @(DMCtxPointerNow());
        if (list) {
            objc_setAssociatedObject(list, kCtxCompactKey, n, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            lastList = list;
            DMLog([NSString stringWithFormat:@"[ctxmenu] a menu opens: %@ rows", n.boolValue ? @"compact (pointer)" : @"finger"]);
        }
    }
    return n.boolValue ? kCtxCompact : kCtxFinger;
}
static const void *kCtxSizedKey = &kCtxSizedKey;
static UIImage *DMCtxSizedPicture(UIImage *img, CGFloat factor) {
    NSArray *cached = objc_getAssociatedObject(img, kCtxSizedKey);
    if (cached.count == 2 && fabs([cached[0] doubleValue] - factor) < 0.001) return cached[1];
    CGFloat sc = img.scale > 0 ? img.scale : 1.0;
    CGSize s = CGSizeMake(round(img.size.width * factor * sc) / sc, round(img.size.height * factor * sc) / sc);
    if (s.width < 1.0 || s.height < 1.0) return img;
    UIGraphicsImageRendererFormat *f = [UIGraphicsImageRendererFormat defaultFormat];
    f.scale = sc; f.opaque = NO;
    UIImage *r = [[[UIGraphicsImageRenderer alloc] initWithSize:s format:f] imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        CGContextSetInterpolationQuality(ctx.CGContext, kCGInterpolationHigh);
        [img drawInRect:CGRectMake(0, 0, s.width, s.height)];
    }];
    r = r ? [r imageWithRenderingMode:img.renderingMode] : img;
    objc_setAssociatedObject(img, kCtxSizedKey, @[@(factor), r], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return r;
}
static BOOL DMCtxHasSubtitle(UIView *cell) {   // a row showing a subtitle under its title (two labels with text in its stack)
    NSMutableArray *todo = [NSMutableArray arrayWithObject:cell];
    for (NSUInteger i = 0; i < todo.count && i < 12; i++) {
        UIView *v = todo[i];
        if ([v isKindOfClass:[UIStackView class]]) {
            int n = 0;
            for (UIView *l in ((UIStackView *)v).arrangedSubviews) if ([l isKindOfClass:[UILabel class]] && !l.hidden && ((UILabel *)l).text.length) n++;
            return n > 1;
        }
        [todo addObjectsFromArray:v.subviews];
    }
    return NO;
}
%group MacContextMenus
%hook _UIContextMenuCell
- (UICollectionViewLayoutAttributes *)preferredLayoutAttributesFittingAttributes:(UICollectionViewLayoutAttributes *)a {
    UICollectionViewLayoutAttributes *r = %orig;
    if (!DMContextMenuTheme()) return r;
    if (DMCtxHasSubtitle((UIView *)self)) return r;   // (a row with a second line keeps UIKit's height: both lines need it)
    CGFloat h = DMCtxMetricsFor((UIView *)self).rowH;
    CGRect f = r.frame;
    if (f.size.height > h && f.size.height < 90.0) { f.size.height = h; r.frame = f; }
    return r;
}
%end
%hook _UIContextMenuCellContentView
- (void)layoutSubviews {
    UIView *me = (UIView *)self;
    BOOL mine = DMContextMenuTheme() && me.bounds.size.height <= kCtxMaxRowH + 0.5;   // (a row we shortened; others left alone)
    DMCtxMetrics m = mine ? DMCtxMetricsFor(me) : kCtxFinger;
    if (mine && me.bounds.size.height > m.rowH + 0.5) mine = NO;
    if (mine) {
        // the row's own constraints (read on the device): the text's first baseline below the top, its last baseline above the bottom, the
        // leading inset, the symbol centred in from the right -- set for the row height and font above (baseline = middle + half the cap height)
        for (NSLayoutConstraint *k in me.constraints) {
            BOOL stack = [k.firstItem isKindOfClass:[UIStackView class]], image = [k.firstItem isKindOfClass:[UIImageView class]];
            CGFloat want = k.constant;
            if (stack && k.firstAttribute == NSLayoutAttributeFirstBaseline && k.secondAttribute == NSLayoutAttributeTop) want = m.top;
            else if (stack && k.firstAttribute == NSLayoutAttributeLastBaseline && k.secondAttribute == NSLayoutAttributeBottom) want = m.bottom;
            else if (stack && k.firstAttribute == NSLayoutAttributeLeading && k.secondAttribute == NSLayoutAttributeLeading) {
                // (a row with a sign before its title -- iPadOS 15 puts a submenu's chevron there: Share… on a desktop icon -- has a wider inset of
                //  UIKit's, kept: the title went over the sign, 1.3.1 logic test. UIKit's own value is the one it set, unless it is still ours)
                NSArray *rec = objc_getAssociatedObject(k, kCtxLeadKey);
                CGFloat stock = (rec.count == 2 && fabs(k.constant - [rec[1] doubleValue]) < 0.01) ? [rec[0] doubleValue] : k.constant;
                want = stock > kCtxSignedLead ? stock : m.leading;
                if (want == stock && rec.count != 2) DMLog([NSString stringWithFormat:@"[ctxmenu] a row with a sign before its title keeps UIKit's inset (%.1f)", stock]);
                objc_setAssociatedObject(k, kCtxLeadKey, @[@(stock), @(want)], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
            else if (image && k.firstAttribute == NSLayoutAttributeCenterX && k.secondAttribute == NSLayoutAttributeTrailing) want = m.iconX;
            if (fabs(k.constant - want) > 0.01) k.constant = want;
        }
        for (UIView *v in me.subviews) {
            if ([v isKindOfClass:[UIStackView class]]) {
                BOOL first = YES;
                for (UIView *l in ((UIStackView *)v).arrangedSubviews) if ([l isKindOfClass:[UILabel class]]) {
                    UILabel *lab = (UILabel *)l; CGFloat want = first ? m.title : m.subtitle; first = NO;
                    if (fabs(lab.font.pointSize - want) > 0.1) lab.font = [lab.font fontWithSize:want];
                }
            }
        }
    }
    %orig;
}
// The row's symbol size: UIKit asks this for the configuration it gives the row's symbol image view (a font-sized one); the point size is replaced by
// the menu's own, so the symbol is drawn at that size natively (vector art: sharp at any size). Pictures: -setImage: below.
- (UIImageSymbolConfiguration *)_iconSymbolConfigurationForCurrentTraitsUsingBoldFont:(BOOL)bold {
    UIImageSymbolConfiguration *c = %orig;
    if (!DMContextMenuTheme() || ![c isKindOfClass:[UIImageSymbolConfiguration class]]) return c;
    UIImageSymbolConfiguration *size = [UIImageSymbolConfiguration configurationWithPointSize:DMCtxMetricsFor((UIView *)self).symbol];
    return [c configurationByApplyingConfiguration:size] ?: c;
}
// The row's image as it is handed over. A symbol that brings its own size (it ignores the configuration above) is re-made at the menu's size. A
// picture (a tweak's or an app's PNG icon: Force Quit, Launch Without Tweaks) is redrawn once at the menu's size with high-quality filtering, so
// it is shown pixel for pixel like the symbols (a scaled view would resample it at every frame and look soft).
- (void)setImage:(UIImage *)image {
    if (DMContextMenuTheme() && image) {
        CGFloat pt = DMCtxMetricsFor((UIView *)self).symbol;
        UIImage *sized = nil;
        if (image.isSymbolImage) sized = [image imageByApplyingSymbolConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:pt]];
        else if (image.size.width <= 40.0 && image.size.height <= 40.0) sized = DMCtxSizedPicture(image, pt / 17.0);   // (17 pt: the stock symbol size)
        if (sized) image = sized;
    }
    %orig(image);
}
%end
%hook _UIContextMenuListView
- (void)layoutSubviews {
    %orig;
    if (!DMContextMenuTheme()) return;
    for (UIView *v in ((UIView *)self).subviews) {
        if (fabs(v.layer.cornerRadius - 13.0) < 0.6) v.layer.cornerRadius = 10.0;
        for (UIView *c in v.subviews) if (fabs(c.layer.cornerRadius - 13.0) < 0.6) c.layer.cornerRadius = 10.0;
    }
}
%end
%end
// iPadOS 15 names for the two hooks above (checked on the M1, 15.6.1): the symbol configuration is -_symbolConfigurationForCurrentTraitsUsingBoldFont:
// and the row's picture arrives through -setTrailingImage: (the icon sits at the trailing end; there is no -setImage:). Same work, installed only
// where these selectors exist.
static UIImage *DMCtxSizedRowImage(UIView *row, UIImage *image) {
    if (!DMContextMenuTheme() || !image) return image;
    CGFloat pt = DMCtxMetricsFor(row).symbol;
    UIImage *sized = nil;
    if (image.isSymbolImage) sized = [image imageByApplyingSymbolConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:pt]];
    else if (image.size.width <= 40.0 && image.size.height <= 40.0) sized = DMCtxSizedPicture(image, pt / 17.0);
    return sized ?: image;
}
%group MacContextMenus15
%hook _UIContextMenuCellContentView
- (UIImageSymbolConfiguration *)_symbolConfigurationForCurrentTraitsUsingBoldFont:(BOOL)bold {
    UIImageSymbolConfiguration *c = %orig;
    if (!DMContextMenuTheme() || ![c isKindOfClass:[UIImageSymbolConfiguration class]]) return c;
    UIImageSymbolConfiguration *size = [UIImageSymbolConfiguration configurationWithPointSize:DMCtxMetricsFor((UIView *)self).symbol];
    return [c configurationByApplyingConfiguration:size] ?: c;
}
- (void)setTrailingImage:(UIImage *)image {
    %orig(DMCtxSizedRowImage((UIView *)self, image));
}
%end
%end
// ---- 1.7.5 item 5: the Mac's arrow on the Dock's menus (common/MenuArrow.h) ------------------------------------------------------------------------
// The menus of ours that open from a point (release-1.7.5.md, "v175 menu arrow + window fixes"): the Dock's apps, folders and App Library icon
// (SpringBoard's own icon menus), Finder and the Trash (Dock.x's icons), and the Downloads stack's panel (dock/Downloads.m). On a Mac each of these
// opens centred over its Dock item with an arrow pointing at it; the menu bar's menus, the desktop's and the Home Screen's icon menus and menus in
// windows have none, and keep UIKit's place here. A Dock menu is UIKit's context menu whose source is in the Dock's window. UIKit's layout arbiter
// (-[_UIContextMenuLayoutArbiter computedLayoutWithInput:], the same on 15.6.1 and 18.5) puts it at the icon's side -- left-aligned with the icon in
// the screen's left half, right-aligned in the right half -- 8 to 20 pt above it. After it, the menu is centred over the icon (pushed in by UIKit's
// own content bounds at the screen's sides), its bottom an arrow above the icon, and UIKit's own pop-up anchor is worked out for that place. The
// arrow is drawn on the menu view in the menu's own material (a copy of its blur), so it moves, pops up and fades with the menu. With Haptic Touch
// Menus: Stock (iPadOS's look) nothing changes. Debug: /tmp/msb-noctxarrow = UIKit's place, no arrow.
#include "../common/MenuArrow.h"
static const void *kCtxArrowRecKey = &kCtxArrowRecKey;     // (on the arbiter's container view: @[dir, offset, width, height] of the menu laid out there)
static const void *kCtxArrowViewKey = &kCtxArrowViewKey;   // (on the menu view: its arrow; on the arrow: YES)
static const CGFloat kCtxMenuCorner = 10.0;                // (the menus' corner with the Mac look: _UIContextMenuListView above)
static BOOL DMCtxEncIs(id obj, SEL sel, const char *enc) {
    Method m = obj ? class_getInstanceMethod(object_getClass(obj), sel) : NULL;
    const char *e = m ? method_getTypeEncoding(m) : NULL;
    return e && !strcmp(e, enc);
}
static BOOL DMCtxInDockWindow(UIView *v) {
    UIWindow *w = [v isKindOfClass:[UIView class]] ? v.window : nil;
    return w && [NSStringFromClass([w class]) hasPrefix:@"SBFloatingDock"];
}
#define DM_CTX_RECT_GET "{CGRect={CGPoint=dd}{CGSize=dd}}16@0:8"
#define DM_CTX_RECT_SET "v48@0:8{CGRect={CGPoint=dd}{CGSize=dd}}16"
// The arbiter's answer comes in two shapes: frames (15.6.1: -menuFrame / -setMenuFrame:, -previewFrame) or places (18.5: -menu / -setMenu: and
// -preview, each bounds, centre, anchor point, transform and alpha). DMCtxOutputKind tells which, by the methods' exact types; anything else: none.
typedef struct { CGRect bounds; struct { double x, y, z; } center; CGPoint anchorPoint; CGAffineTransform transform; double alpha; } DMCtxPlace;
#define DM_CTX_PLACE_GET "{?={CGRect={CGPoint=dd}{CGSize=dd}}{CAPoint3D=ddd}{CGPoint=dd}{CGAffineTransform=dddddd}d}16@0:8"
#define DM_CTX_PLACE_SET "v144@0:8{?={CGRect={CGPoint=dd}{CGSize=dd}}{CAPoint3D=ddd}{CGPoint=dd}{CGAffineTransform=dddddd}d}16"
enum { DMCtxOutNone = 0, DMCtxOutFrames = 1, DMCtxOutPlaces = 2 };
static int DMCtxOutputKind(id out) {
    if (DMCtxEncIs(out, NSSelectorFromString(@"menuFrame"), DM_CTX_RECT_GET) && DMCtxEncIs(out, NSSelectorFromString(@"setMenuFrame:"), DM_CTX_RECT_SET)) return DMCtxOutFrames;
    if (DMCtxEncIs(out, NSSelectorFromString(@"menu"), DM_CTX_PLACE_GET) && DMCtxEncIs(out, NSSelectorFromString(@"setMenu:"), DM_CTX_PLACE_SET)) return DMCtxOutPlaces;
    return DMCtxOutNone;
}
static DMCtxPlace DMCtxGetPlace(id out, NSString *name) { return ((DMCtxPlace (*)(id, SEL))objc_msgSend)(out, NSSelectorFromString(name)); }
static CGRect DMCtxPlaceFrame(DMCtxPlace p) {   // (where it is drawn: its centre less its anchor's share of its size; a place still being scaled is no frame)
    if (!CGAffineTransformIsIdentity(p.transform)) return CGRectNull;
    CGFloat w = p.bounds.size.width, h = p.bounds.size.height;
    return CGRectMake(p.center.x - p.anchorPoint.x * w, p.center.y - p.anchorPoint.y * h, w, h);
}
// The menu's source in the container's space, when it is in the Dock's window: where its preview is drawn (the lifted icon), else where the view
// it opens from is (a menu without a preview). CGRectNull: not a Dock menu.
static CGRect DMCtxDockSource(UIView *container, id input, CGRect pf) {
    id preview = [input respondsToSelector:NSSelectorFromString(@"sourcePreview")] ? DMCall(input, @"sourcePreview") : nil;
    if (![preview isKindOfClass:[UITargetedPreview class]]) return CGRectNull;
    UITargetedPreview *tp = preview;
    if (!DMCtxInDockWindow(tp.view) && !DMCtxInDockWindow(tp.target.container)) return CGRectNull;
    if (!CGRectIsNull(pf) && pf.size.width >= 8.0 && pf.size.height >= 8.0 && CGRectIntersectsRect(pf, container.bounds)) return pf;
    UIView *in = tp.target.container;
    if (!in.window || in.window != container.window) return CGRectNull;
    CGPoint c = [container convertPoint:tp.target.center fromView:in];
    CGSize s = tp.size;
    if (!(s.width >= 8.0) || !(s.height >= 8.0)) return CGRectNull;
    return CGRectMake(c.x - s.width / 2.0, c.y - s.height / 2.0, s.width, s.height);
}
// Where the icon a Dock menu lifts is, in the container's space (CGPointZero with nothing to go by: a side Dock's menu then stays with UIKit's numbers).
static CGPoint DMCtxDockHome(UIView *container, id input) {
    id preview = [input respondsToSelector:NSSelectorFromString(@"sourcePreview")] ? DMCall(input, @"sourcePreview") : nil;
    if (![preview isKindOfClass:[UITargetedPreview class]]) return CGPointZero;
    UIView *in = ((UITargetedPreview *)preview).target.container;
    UIScreen *screen = container.window.screen ?: [UIScreen mainScreen];
    if (!in.window) {
        if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[ctxarrow] the lifted icon's target %@ is in no window", NSStringFromClass([in class])]);
        return CGPointZero;
    }
    return [container convertPoint:[in convertPoint:((UITargetedPreview *)preview).target.center toCoordinateSpace:screen.coordinateSpace] fromCoordinateSpace:screen.coordinateSpace];   // (through the screen: it may be another window, or the turned Dock)
}
// The menu's own material: the biggest blur view in it (UIKit's list background, 15.6.1 and 18.5), not inside our arrow.
static UIVisualEffectView *DMCtxMenuBackdrop(UIView *menu) {
    UIVisualEffectView *best = nil; CGFloat bestArea = 0;
    NSMutableArray<UIView *> *q = [NSMutableArray arrayWithObject:menu];
    for (NSUInteger i = 0; i < q.count && i < 80; i++) {
        UIView *v = q[i];
        if (v != menu && objc_getAssociatedObject(v, kCtxArrowViewKey) == (id)kCFBooleanTrue) continue;   // (our arrow)
        if (v != menu && [v isKindOfClass:[UIVisualEffectView class]]) {
            CGFloat a = v.bounds.size.width * v.bounds.size.height;
            if (a > bestArea) { best = (UIVisualEffectView *)v; bestArea = a; }
            continue;
        }
        [q addObjectsFromArray:v.subviews];
    }
    return bestArea >= 0.5 * menu.bounds.size.width * menu.bounds.size.height ? best : nil;
}
static void DMCtxPlaceArrow(UIView *menu) {
    NSArray *rec = nil;
    for (UIView *v = menu.superview; v && !rec; v = v.superview) rec = objc_getAssociatedObject(v, kCtxArrowRecKey);
    UIView *arrow = objc_getAssociatedObject(menu, kCtxArrowViewKey);
    CGSize sz = menu.bounds.size;
    BOOL ok = rec.count == 4 && DMContextMenuTheme() && fabs([rec[2] doubleValue] - sz.width) < 0.6 && fabs([rec[3] doubleValue] - sz.height) < 0.6;
    if (!ok) { if (arrow && !arrow.hidden) arrow.hidden = YES; return; }
    int dir = [rec[0] intValue];
    CGFloat off = [rec[1] doubleValue], W = kMSBDArrowWidth, H = kMSBDArrowHeight, o = 0.5;
    UIVisualEffectView *fx = nil;
    if (!arrow) {
        arrow = [[UIView alloc] initWithFrame:CGRectZero];
        arrow.userInteractionEnabled = NO;
        arrow.accessibilityElementsHidden = YES;
        objc_setAssociatedObject(arrow, kCtxArrowViewKey, (id)kCFBooleanTrue, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (marks it: DMCtxMenuBackdrop leaves it out)
        fx = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemMaterial]];   // (until the menu's own is there, below)
        fx.userInteractionEnabled = NO;
        [arrow addSubview:fx];
        objc_setAssociatedObject(menu, kCtxArrowViewKey, arrow, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [menu insertSubview:arrow atIndex:0];   // (under the list: the 0.5 pt that overlaps the menu's edge lies under its own material)
    } else for (UIView *v in arrow.subviews) if ([v isKindOfClass:[UIVisualEffectView class]]) fx = (UIVisualEffectView *)v;
    static char kLookKey;
    BOOL redraw = NO;
    if (!objc_getAssociatedObject(arrow, &kLookKey)) {   // (the menu's own material and shadow: its list -- and its blur -- come after the menu's first layout pass)
        UIVisualEffectView *look = DMCtxMenuBackdrop(menu);
        if (look) {
            objc_setAssociatedObject(arrow, &kLookKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            fx.effect = look.effect;
            id effects = nil; @try { effects = [look valueForKey:@"backgroundEffects"]; } @catch (id e) {}   // (UIKit's own menus set their blur this way)
            if ([effects isKindOfClass:[NSArray class]] && [effects count]) { @try { [fx setValue:effects forKey:@"backgroundEffects"]; } @catch (id e) {} }
            CALayer *shadowFrom = nil;   // (the list's shadow, if UIKit gave it one)
            for (CALayer *l = look.layer; l && l != menu.layer.superlayer; l = l.superlayer) if (l.shadowOpacity > 0.01) { shadowFrom = l; break; }
            if (shadowFrom) {
                arrow.layer.shadowColor = shadowFrom.shadowColor; arrow.layer.shadowOpacity = shadowFrom.shadowOpacity;
                arrow.layer.shadowRadius = shadowFrom.shadowRadius; arrow.layer.shadowOffset = shadowFrom.shadowOffset;
                redraw = YES;   // (drawn again below, with the shadow's path)
            }
            if (DMTestFlag("/tmp/macstatusbar-debug")) {
                NSMutableArray *chain = [NSMutableArray array];
                for (UIView *v = look; v && v != menu; v = v.superview) [chain addObject:[NSString stringWithFormat:@"%@ bg %@ a%.2f r%.1f shadow %.2f", NSStringFromClass([v class]), v.backgroundColor, v.alpha, v.layer.cornerRadius, v.layer.shadowOpacity]];
                DMLog([NSString stringWithFormat:@"[ctxarrow] the arrow takes the menu's material: effect %@, background effects %@, shadow %.2f; %@", look.effect, effects, shadowFrom.shadowOpacity, [chain componentsJoinedByString:@" < "]]);
            }
        }
    }
    BOOL sideways = dir == MSBDArrowRight || dir == MSBDArrowLeft;
    CGFloat asc = MSBDScreenScaleForView(menu);
    CGRect f = sideways ? CGRectMake(dir == MSBDArrowRight ? sz.width - o : -H, MSBDPixelRound(off - W / 2.0, asc), H + o, W) : CGRectMake(MSBDPixelRound(off - W / 2.0, asc), dir == MSBDArrowDown ? sz.height - o : -H, W, H + o);
    NSNumber *was = objc_getAssociatedObject(arrow, &kCtxArrowRecKey);
    if (redraw || arrow.hidden || !CGRectEqualToRect(arrow.frame, f) || was.intValue != dir) {
        arrow.hidden = NO;
        arrow.frame = f;
        fx.frame = arrow.bounds;
        CGPathRef path = MSBDArrowPathCreate(W, H, o, dir, false);
        UIView *mask = fx.maskView ?: [[UIView alloc] init];
        mask.frame = fx.bounds;
        CAShapeLayer *shape = (CAShapeLayer *)mask.layer.sublayers.firstObject;
        if (![shape isKindOfClass:[CAShapeLayer class]]) { shape = [CAShapeLayer layer]; shape.fillColor = [UIColor blackColor].CGColor; [mask.layer addSublayer:shape]; }
        shape.frame = mask.bounds; shape.path = path;
        fx.maskView = mask;   // (a blur view is masked through its mask view, never its layer's mask)
        if (arrow.layer.shadowOpacity > 0.01) arrow.layer.shadowPath = path;
        CGPathRelease(path);
        objc_setAssociatedObject(arrow, &kCtxArrowRecKey, @(dir), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (arrow.superview == menu && menu.subviews.firstObject != arrow) [menu sendSubviewToBack:arrow];
}
// (Settings > Dock > Position: an app icon's lifted picture with the Dock at a side. UIKit measures its size through the turned Dock and comes to a line, 18.5's Right
//  1.5 x 44, 16.7.7 1 x 1: on 16.7.7 nothing lifted. What the input says goes in right: the preview's size at its target's scale, a turn's no matter.)
static void DMCtxSidePreviewSize(id input) {
    SEL pps = NSSelectorFromString(@"preferredPreviewSize"), spps = NSSelectorFromString(@"setPreferredPreviewSize:");
    if (!DMCtxEncIs(input, pps, "{CGSize=dd}16@0:8") || !DMCtxEncIs(input, spps, "v32@0:8{CGSize=dd}16")) return;
    UITargetedPreview *tp = [input respondsToSelector:NSSelectorFromString(@"sourcePreview")] ? DMCall(input, @"sourcePreview") : nil;
    if (![tp isKindOfClass:[UITargetedPreview class]] || !DMCtxInDockWindow(tp.target.container) || !DMDockSideNow(tp.target.container.window.bounds.size)) return;
    CGSize pref = ((CGSize (*)(id, SEL))objc_msgSend)(input, pps);
    if (pref.width >= 8.0 && pref.height >= 8.0) return;
    CGFloat scale = hypot(tp.target.transform.a, tp.target.transform.b);
    CGSize want = CGSizeMake(tp.size.width * scale, tp.size.height * scale);
    if (isfinite(want.width) && isfinite(want.height) && want.width >= 8.0 && want.height >= 8.0) ((void (*)(id, SEL, CGSize))objc_msgSend)(input, spps, want);
}
// (Settings > Dock > Position: the item order of a menu beside a side Dock, 1.8.2.2 iPad 2 F1. UIKit orders a menu from the edge of its source it attached the menu to
//  -- -[_UIContextMenuPresentationController _updateActionsViewReversesOrderForAttachment:] with the layout's anchor, 15.6.1 -- and attached it below the Dock's
//  upper icons and above the lower ones, by the room it saw: moved beside the icon, the upper icons' menus read top-down and the lower ones' bottom-up, Force Quit
//  first, the order flipping at the Dock's middle. A Mac's side Dock menus all read top-down: the layout's anchor takes the attachment UIKit gives a menu below its
//  source (MenuArrow.h MSBDCtxAttachmentBelow), the rest of the anchor as UIKit made it. Shape-checked; another shape keeps UIKit's order, said once in a debug build.)
typedef struct { unsigned long long attachment, alignment; double attachmentOffset, alignmentOffset; long long gravity; } DMCtxAnchor;
#define DM_CTX_ANCHOR_GET "{?=QQddq}16@0:8"
#define DM_CTX_ANCHOR_SET "v56@0:8{?=QQddq}16"
static void DMCtxSideOrderTopDown(id out, BOOL uikitAbove, BOOL say) {
    SEL g = NSSelectorFromString(@"anchor"), s = NSSelectorFromString(@"setAnchor:");
    if (!DMCtxEncIs(out, g, DM_CTX_ANCHOR_GET) || !DMCtxEncIs(out, s, DM_CTX_ANCHOR_SET)) {
        static BOOL told = NO;
        if (!told && DMTestFlag("/tmp/macstatusbar-debug")) { told = YES; DMLog([NSString stringWithFormat:@"[ctxarrow] the layout's anchor is not as on 15.6.1 (%@): a side menu keeps UIKit's item order", NSStringFromClass([out class])]); }
        return;
    }
    DMCtxAnchor a = ((DMCtxAnchor (*)(id, SEL))objc_msgSend)(out, g);
    unsigned long long below = MSBDCtxAttachmentBelow(a.attachment, uikitAbove);
    if (say) DMLog([NSString stringWithFormat:@"[ctxarrow] a side menu's anchor: attachment %llu alignment %llu offsets %.1f %.1f gravity %lld, UIKit put it %@ -> attachment %llu (top-down)",
                    a.attachment, a.alignment, a.attachmentOffset, a.alignmentOffset, a.gravity, uikitAbove ? @"above its source" : @"below it", below ?: a.attachment]);
    if (!below || below == a.attachment) return;
    a.attachment = below;
    ((void (*)(id, SEL, DMCtxAnchor))objc_msgSend)(out, s, a);
    DM_FEATURE_MARK("dock-side-menu-top-down");
}
%group DockMenuArrow
%hook _UIContextMenuLayoutArbiter
- (id)computedLayoutWithInput:(id)input {
    DMCtxSidePreviewSize(input);
    id out = %orig;
    UIView *container = DMCall(self, @"containerView");
    if (![container isKindOfClass:[UIView class]]) return out;
    objc_setAssociatedObject(container, kCtxArrowRecKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (!DMContextMenuTheme() || DMTestFlag("/tmp/msb-noctxarrow")) return out;
    SEL mf = NSSelectorFromString(@"menuFrame"), smf = NSSelectorFromString(@"setMenuFrame:"), cb = NSSelectorFromString(@"contentBounds");
    int kind = DMCtxOutputKind(out);
    if (kind == DMCtxOutNone) return out;
    CGRect menu = CGRectNull, previewAt = CGRectNull;
    DMCtxPlace place = {0};
    if (kind == DMCtxOutFrames) {
        menu = ((CGRect (*)(id, SEL))objc_msgSend)(out, mf);
        if (DMCtxEncIs(out, NSSelectorFromString(@"previewFrame"), DM_CTX_RECT_GET)) previewAt = ((CGRect (*)(id, SEL))objc_msgSend)(out, NSSelectorFromString(@"previewFrame"));
    } else {
        place = DMCtxGetPlace(out, @"menu");
        menu = DMCtxPlaceFrame(place);
        if (DMCtxEncIs(out, NSSelectorFromString(@"preview"), DM_CTX_PLACE_GET)) previewAt = DMCtxPlaceFrame(DMCtxGetPlace(out, @"preview"));
        if (CGRectIsNull(menu)) return out;
    }
    CGRect src = DMCtxDockSource(container, input, previewAt);
    if (CGRectIsNull(src)) return out;
    BOOL uikitAbove = CGRectGetMidY(menu) <= CGRectGetMidY(src);   // (where UIKit itself put the menu: above its source, or below)
    CGRect bounds = DMCtxEncIs(out, cb, DM_CTX_RECT_GET) ? ((CGRect (*)(id, SEL))objc_msgSend)(out, cb) : CGRectNull;
    if (CGRectIsNull(bounds) || bounds.size.width < 100.0 || bounds.size.height < 100.0) bounds = CGRectInset(container.bounds, 8.0, 8.0);
    CGRect reach = CGRectNull;   // (beside a side Dock: how far the menu may move for its arrow to reach the icon's middle, MSBDArrowSideMenuFrameReaching)
    int dir = MSBDArrowNone;
    BOOL movePreview = NO; CGFloat pdx = 0, pdy = 0;   // (beside a side Dock: the lifted picture's move, written once the menu is known to fit)
    static __weak UIView *loggedFor = nil;
    BOOL say = loggedFor != container && DMTestFlag("/tmp/macstatusbar-debug");
#if DEBUG
    if (say) {
        UITargetedPreview *tp = DMCall(input, @"sourcePreview");
        CGSize pref = CGSizeZero; SEL pps = NSSelectorFromString(@"preferredPreviewSize");
        if ([input respondsToSelector:pps]) pref = ((CGSize (*)(id, SEL))objc_msgSend)(input, pps);
        DMLog([NSString stringWithFormat:@"[ctxarrow] UIKit's lifted picture at %@; preview view %@ bounds %@ size %@, its target's transform %@, preferred size %@, in %@ %@", NSStringFromCGRect(previewAt), NSStringFromClass([tp.view class]), NSStringFromCGRect(tp.view.bounds), NSStringFromCGSize(tp.size), NSStringFromCGAffineTransform(tp.target.transform), NSStringFromCGSize(pref), NSStringFromClass([tp.target.container class]), NSStringFromCGRect(tp.target.container.bounds)]);
    }
#endif
    int dockSide = container.window.screen == [UIScreen mainScreen] ? DMDockSideNow(container.window.bounds.size) : MSBDDockBottom;   // (Settings > Dock > Position: beside the Dock, as a Mac's side Dock)
    if (dockSide) {
        // (from the Dock's inner edge, level with the icon, whatever UIKit measured the lifted icon as; and the lifted picture stays over its icon: UIKit keeps it
        //  20 pt inside the screen, and our own icons' lifted copies then showed the icon itself beside them)
        CGRect desk = [container convertRect:DMUsableArea() fromCoordinateSpace:container.window.screen.coordinateSpace];
        src.origin.x = dockSide == MSBDDockRight ? CGRectGetMaxX(desk) + kMSBDDockSideGap : CGRectGetMinX(desk) - kMSBDDockSideGap - src.size.width;
        // (the room along the side, the same for every Dock menu: from under the menu bar to 8 pt over the screen's bottom, where nothing is below the Dock's last
        //  icon. UIKit's own content bounds are 20 pt narrower for Finder's and the Trash's menus (our icons' view): Finder's menu was held 20 pt under the bar,
        //  its arrow 9 pt below Finder's middle, M1 F4 and iPad 2 F2, 1.8.2.2)
        CGFloat barEnd = CGRectGetMinY(desk) + kMSBDArrowTipGap, bottomEnd = CGRectGetMaxY(container.bounds) - 8.0;
        bounds.origin.y = barEnd; bounds.size.height = bottomEnd - barEnd;
        reach = CGRectMake(bounds.origin.x, barEnd, bounds.size.width, CGRectGetMaxY(container.bounds) - kMSBDDockSideEndMargin - barEnd);
        CGPoint home = DMCtxDockHome(container, input);
        if (home.x > 0.0 && home.y > 0.0 && !CGRectIsNull(previewAt)) {
            // (an icon-sized lifted picture stays on its icon; a wider one -- an app's widget or document preview -- stands beside the Dock as at the bottom, and
            //  the menu beside it: MSBDArrowSidePreviewFrame, M1 F1 / A12Z F1)
            int onIcon = 1;
            CGFloat inner = dockSide == MSBDDockRight ? CGRectGetMinX(src) : CGRectGetMaxX(src);
            CGRect lifted = MSBDArrowSidePreviewFrame(previewAt, home, inner, bounds, CGRectGetWidth(container.bounds), kMSBDArrowHeight, kMSBDArrowTipGap, dockSide == MSBDDockRight, &onIcon);
            if (onIcon) src.origin.y = home.y - src.size.height / 2.0;
            else src = lifted;
            if (!onIcon && say) DMLog([NSString stringWithFormat:@"[ctxarrow] a lifted picture %@ too big for the side Dock's icon: beside the Dock at %@, the menu beside it", NSStringFromCGRect(previewAt), NSStringFromCGRect(lifted)]);
            pdx = CGRectGetMidX(lifted) - CGRectGetMidX(previewAt); pdy = CGRectGetMidY(lifted) - CGRectGetMidY(previewAt);
            movePreview = YES;
        }
    }
    CGRect f = dockSide ? MSBDArrowSideMenuFrameReaching(menu, src, bounds, reach, kMSBDArrowHeight, kMSBDArrowTipGap, kCtxMenuCorner, kMSBDArrowWidth, dockSide == MSBDDockRight, &dir) : MSBDArrowMenuFrame(menu, src, bounds, kMSBDArrowHeight, kMSBDArrowTipGap, &dir);
    if (dir == MSBDArrowNone) {
        // (the picture is not moved either: UIKit's own place for the menu and its picture, laid out together. Moved beside the Dock before the menu was known
        //  to fit next to it, a wide picture kept its new place over UIKit's menu; code review 1.8.2.2, 6)
        if (say) { loggedFor = container; DMLog([NSString stringWithFormat:@"[ctxarrow] a Dock menu %@ over %@ has no room for its arrow (bounds %@): UIKit's place, its picture too", NSStringFromCGRect(menu), NSStringFromCGRect(src), NSStringFromCGRect(bounds)]); }
        return out;
    }
    if (movePreview) {   // (the menu fits beside it: the picture goes where it was worked out for, on its icon or beside the Dock)
        previewAt = CGRectOffset(previewAt, pdx, pdy);
        if (kind == DMCtxOutFrames) { if (DMCtxEncIs(out, NSSelectorFromString(@"setPreviewFrame:"), DM_CTX_RECT_SET)) ((void (*)(id, SEL, CGRect))objc_msgSend)(out, NSSelectorFromString(@"setPreviewFrame:"), previewAt); }
        else if (DMCtxEncIs(out, NSSelectorFromString(@"setPreview:"), DM_CTX_PLACE_SET)) {
            DMCtxPlace pv = DMCtxGetPlace(out, @"preview");
            pv.center.x += pdx; pv.center.y += pdy;
            ((void (*)(id, SEL, DMCtxPlace))objc_msgSend)(out, NSSelectorFromString(@"setPreview:"), pv);
        }
    }
    BOOL sideways = dir == MSBDArrowRight || dir == MSBDArrowLeft;
    if (sideways) DMCtxSideOrderTopDown(out, uikitAbove, say);   // (beside a side Dock every menu reads top-down, as a Mac's: iPad 2 F1, 1.8.2.2)
    CGFloat off = sideways ? MSBDArrowOffsetY(f, CGRectGetMidY(src), kCtxMenuCorner, kMSBDArrowWidth) : MSBDArrowOffset(f, CGRectGetMidX(src), kCtxMenuCorner, kMSBDArrowWidth);
    if (kind == DMCtxOutFrames) {
        ((void (*)(id, SEL, CGRect))objc_msgSend)(out, smf, f);
        SEL anchorFor = NSSelectorFromString(@"_computedMenuAnchorPointForMenuFrame:previewFrame:"), setAnchor = NSSelectorFromString(@"setMenuAnchorPoint:");
        if (DMCtxEncIs(self, anchorFor, "{CGPoint=dd}80@0:8{CGRect={CGPoint=dd}{CGSize=dd}}16{CGRect={CGPoint=dd}{CGSize=dd}}48") && DMCtxEncIs(out, setAnchor, "v32@0:8{CGPoint=dd}16")) {   // (where the menu pops up from, as UIKit works it out for this place)
            CGPoint a = ((CGPoint (*)(id, SEL, CGRect, CGRect))objc_msgSend)(self, anchorFor, f, previewAt);
            if (isfinite(a.x) && isfinite(a.y)) ((void (*)(id, SEL, CGPoint))objc_msgSend)(out, setAnchor, a);
        }
    } else {   // (18.5: the place's centre for this frame, its anchor -- where it pops up from and goes back to -- at the arrow's tip)
        place.bounds.size = f.size;
        place.anchorPoint = sideways ? CGPointMake(dir == MSBDArrowRight ? 1.0 : 0.0, f.size.height > 0 ? off / f.size.height : 0.5) : CGPointMake(f.size.width > 0 ? off / f.size.width : 0.5, dir == MSBDArrowDown ? 1.0 : 0.0);
        place.center.x = f.origin.x + place.anchorPoint.x * f.size.width;
        place.center.y = f.origin.y + place.anchorPoint.y * f.size.height;
        ((void (*)(id, SEL, DMCtxPlace))objc_msgSend)(out, NSSelectorFromString(@"setMenu:"), place);
    }
    objc_setAssociatedObject(container, kCtxArrowRecKey, @[@(dir), @(off), @(f.size.width), @(f.size.height)], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    DM_FEATURE_MARK("dock-menu-arrow");
    if (say) {
        loggedFor = container;
        DMLog([NSString stringWithFormat:@"[ctxarrow] a Dock menu: UIKit's %@ over its source %@ -> %@ (bounds %@), the arrow %@ %.1f pt from its left edge (the source's middle %.1f)",
               NSStringFromCGRect(menu), NSStringFromCGRect(src), NSStringFromCGRect(f), NSStringFromCGRect(bounds), dir == MSBDArrowDown ? @"down" : dir == MSBDArrowUp ? @"up" : dir == MSBDArrowRight ? @"right (from its top edge)" : @"left (from its top edge)", off, sideways ? CGRectGetMidY(src) : CGRectGetMidX(src)]);
    }
    return out;
}
%end
%hook _UIContextMenuView
- (void)layoutSubviews {
    %orig;
    DMCtxPlaceArrow((UIView *)self);
}
%end
%end
// iPad 2 crash (2026-09-25 00:50, Safe Mode): SIGABRT from an NSException in -[UIPreviewTarget initWithContainer:center:transform:], thrown while a
// Haptic Touch menu was dismissing (-[_UIContextMenuPresentationAnimation _targetedPreviewForDismissalAnimation], Reduce Motion path): the view the
// menu came from had just left its window (a window minimized or resized at that moment -- Zetsu's own long-press menu on a full-screen game's window).
// UIKit requires the preview's container to be in a window and raises otherwise. In SpringBoard such a container is replaced by the window the menu
// is shown in (or the key window), so the menu just fades out at the same spot instead of taking SpringBoard down. A container that is in a window is
// untouched.
static UIView *DMPreviewFallbackContainer(void) {
    UIWindow *best = nil;
    for (UIWindow *w in DMAllWindows()) {
        if (w.hidden || w.alpha < 0.01) continue;
        NSString *cn = NSStringFromClass([w class]);
        if ([cn containsString:@"ContextMenu"]) return w;   // (the menu's own window, if it has one)
        if (!best && ![cn containsString:@"Keyboard"] && w.bounds.size.width > 300.0) best = w;   // (otherwise the backmost full-size one)
    }
    return best ?: DMAllWindows().firstObject;
}
%group PreviewTargetGuard
// Prevention, for a window that is torn down while a menu from it is still up (Zetsu closes its window by replacing the window's root view
// controller at the end of its close animation -- the 00:50 crash stack): the menu is closed first, without animation, while the view it came
// from is still in the window, so UIKit's own teardown finds nothing left to dismiss.
%hook UIWindow
- (void)setRootViewController:(UIViewController *)root {
    UIViewController *old = self.rootViewController;
    if (old && old != root) {
        UIViewController *menu = DMContextMenuVCInWindow(self);
        if (menu && !menu.isBeingDismissed && menu.presentingViewController) {
            DMLog([NSString stringWithFormat:@"[ctxmenu] %@ is replacing its root view controller with a menu up: the menu (%@) is closed first", NSStringFromClass([self class]), NSStringFromClass([menu class])]);
            [menu.presentingViewController dismissViewControllerAnimated:NO completion:nil];
        }
    }
    %orig;
}
%end
%hook UIPreviewTarget
- (instancetype)initWithContainer:(UIView *)container center:(CGPoint)center transform:(CGAffineTransform)transform {
    if (!container || !container.window) {
        UIView *fallback = DMPreviewFallbackContainer();
        static int told = 0; if (told++ < 20) DMLog([NSString stringWithFormat:@"[ctxmenu] a menu preview's container %@ is not in a window: %@ used instead (UIKit would raise)", container ? NSStringFromClass([container class]) : @"(nil)", fallback ? NSStringFromClass([fallback class]) : @"(none)"]);
        if (fallback) return %orig(fallback, center, transform);
    }
    return %orig;
}
- (instancetype)initWithContainer:(UIView *)container center:(CGPoint)center {
    if (!container || !container.window) {
        UIView *fallback = DMPreviewFallbackContainer();
        static int told = 0; if (told++ < 20) DMLog([NSString stringWithFormat:@"[ctxmenu] a menu preview's container %@ is not in a window: %@ used instead (UIKit would raise)", container ? NSStringFromClass([container class]) : @"(nil)", fallback ? NSStringFromClass([fallback class]) : @"(none)"]);
        if (fallback) return %orig(fallback, center);
    }
    return %orig;
}
%end
%end

// ===== our status bar over an app that hides the status bar (a game) while a window is in front of it ===========================================
// Requested (2026-09-25): a full-screen game hides the status bar; with a window brought over it there was no menu bar and no traffic lights for
// that window. While a window is in front of such an app, SpringBoard is told the app's status bar is NOT hidden, so it draws its status bar (ours) over
// the app again; when the app takes the focus back (a tap on it), no window is in front any more, or the app leaves, it is hidden again. Only
// SpringBoard's answer changes (-[SBDeviceApplicationSceneStatusBarStateProvider_Base statusBarHidden]); nothing is sent to the app, so its own layout
// (its scene settings) does not change. Off switch: /tmp/msb-nogamebar.
MSBD_MENU_BAR_SHARED NSHashTable *gHiddenBarProviders = nil;    // SpringBoard's status bar state providers that answered "hidden" (weak)
MSBD_MENU_BAR_SHARED BOOL DMBarProviderIsFor(id p, NSString *bundle) {
    if (!bundle.length || ![p respondsToSelector:NSSelectorFromString(@"statusBarSceneIdentifier")]) return NO;
    id sid = DMCall(p, @"statusBarSceneIdentifier");
    if (![sid isKindOfClass:[NSString class]]) return NO;
    return [sid containsString:[NSString stringWithFormat:@":%@-", bundle]] || [sid hasSuffix:bundle];   // ("sceneID:<bundle>-default")
}
static BOOL DMBarHiddenAnswer(id provider, BOOL hidden) {
    if (hidden || [gHiddenBarProviders containsObject:provider]) DMBarNoteOrigHidden(provider, hidden);   // (the app's own answer, for BarReveal.h)
    if (!hidden) return NO;
    if (!gHiddenBarProviders) gHiddenBarProviders = [NSHashTable weakObjectsHashTable];
    [gHiddenBarProviders addObject:provider];
    if (gBarOverHidingApp && DMBarProviderIsFor(provider, gBarOverHidingApp)) return NO;
    return YES;
}
static void DMBarHiddenChanged(NSString *bundle) {   // tells SpringBoard's observers (the app's scene view) to read the answer again
    SEL s = NSSelectorFromString(@"sceneWithIdentifier:didChangeStatusBarHiddenTo:withAnimation:");
    SEL en = NSSelectorFromString(@"enumerateObserversWithBlock:");
    NSUInteger told = 0;
    for (id p in gHiddenBarProviders.allObjects) {
        if (!DMBarProviderIsFor(p, bundle) || ![p respondsToSelector:en]) continue;
        id sid = DMCall(p, @"statusBarSceneIdentifier");
        BOOL hidden = ((BOOL (*)(id, SEL))objc_msgSend)(p, @selector(statusBarHidden));
        NSMutableArray *observers = [NSMutableArray array];
        void (^collect)(id) = ^(id o) { if (o && ![observers containsObject:o]) [observers addObject:o]; };
        ((void (*)(id, SEL, id))objc_msgSend)(p, en, collect);
        id all = [p respondsToSelector:NSSelectorFromString(@"_allObservers")] ? DMCall(p, @"_allObservers") : nil;   // (iOS 15: the block above found none)
        if ([all respondsToSelector:@selector(allObjects)]) for (id o in [all allObjects]) collect(o);
        else if ([all isKindOfClass:[NSArray class]]) for (id o in all) collect(o);
        if (DMTestFlag("/tmp/macstatusbar-debug")) {
            NSMutableArray *cls = [NSMutableArray array]; for (id o in observers) [cls addObject:NSStringFromClass([o class])];
            DMLog([NSString stringWithFormat:@"[gamebar] provider %@ (%@): observers %@, all %@", NSStringFromClass([p class]), sid, cls, NSStringFromClass([all class])]);
        }
        for (id o in observers) {
            id target = o;
            if (![target respondsToSelector:s]) { @try { target = [o valueForKey:@"observer"]; } @catch (id e) { target = nil; } }   // (an observer record)
            if (![target respondsToSelector:s]) continue;
            ((void (*)(id, SEL, id, BOOL, long long))objc_msgSend)(target, s, sid, hidden, 1);
            told++;
        }
    }
    DMLog([NSString stringWithFormat:@"[gamebar] %@: status bar %@ (%lu observers told)", bundle, [gBarOverHidingApp isEqualToString:bundle] ? @"shown over the app (a window is in front of it)" : @"back to the app's own choice", (unsigned long)told]);
}
// The app whose bar this is about: SpringBoard's front app, or, with the Stage Manager engine, the stage's full-screen window's app when that window is
// the front one. SpringBoard names the stage's other app there (iPad 2, 16.7.7, 10 Nov: Flappy Bird full screen with its green light in a stage
// shared with Clock, front app com.apple.mobiletimer), so the bar over it never came.
static NSString *DMBarFrontBundle(void) {
    if (DMSMEngine() && DMSMFrontIsFullScreen()) { NSString *b = DMSMFullScreenBundle(); if (b.length) return b; }
    return [DMFrontApp() bundleIdentifier];
}
// 1.8.9.4: the iPad's live menu bar state for a side Dock (`MSBDMenuBarStateForDock`): `layoutBar` is the persistent bar height (`0` while the bar
// auto-hides or a full-screen app hides its status bar with no persistent window bar over it), `revealBar` is the height visible on screen right now (`0` while
// hidden, `barH` while shown). Returns 0 in stock status bar mode (`gStockBar`), so the Dock part reads UIKit's status bar manager itself and Crash Guard's
// `stock` target stops all of this on step 1b.
MSBD_MENU_BAR_SHARED BOOL DMBarAppHidesBar(NSString *bundle);
__attribute__((visibility("default"))) int MSBDMenuBarStateForDock(double *layoutBarOut, double *revealBarOut) {
    if (gStockBar) return 0;
    double barH = DMMenuBarHeight();
    BOOL sysUI = [NSThread isMainThread] && (DMSwitcherVisible() || gWindowsHiddenForLibrary);
    NSString *fb = ([NSThread isMainThread] && !sysUI) ? DMBarFrontBundle() : nil;
    BOOL full = fb.length && (DMSMEngine() ? DMSMFrontIsFullScreen() : DMFullScreenAppInFront());
    BOOL appHides = full && gHiddenBarProviders.count && DMBarAppHidesBar(fb);
    BOOL forcedOverApp = appHides && [gBarOverHidingApp isEqualToString:fb];
    BOOL transientOverApp = forcedOverApp && DMBarRevealWants(fb);
    double lb = MSBDDockSideEffectiveBar(barH, DMAutoHideLayout() || (appHides && (!forcedOverApp || transientOverApp)));
    double rb = MSBDDockSideEffectiveBar(barH, gSBHidden || (appHides && !forcedOverApp));
    if (layoutBarOut) *layoutBarOut = lb;
    if (revealBarOut) *revealBarOut = rb;
    return 1;
}
static int gDMSyncDockPosReset = 0;
MSBD_MENU_BAR_SHARED void DMSyncDockMenuBarState(void);
static void DMDockNotePositionResetForBarSync(void) { gDMSyncDockPosReset++; DMSyncDockMenuBarState(); }
MSBD_MENU_BAR_SHARED void DMSyncDockMenuBarState(void) {
    if (gDMInCtor) return;
    if (gStockBar) return;
    if (gDMDockPosition == MSBDDockBottom) return;
    double lb = 0.0, rb = 0.0;
    if (!MSBDMenuBarStateForDock(&lb, &rb)) return;
    static void (*fn)(void) = NULL; static int tries = 0;
    if (!fn && tries < 40) { tries++; fn = (void (*)(void))dlsym(RTLD_DEFAULT, "MSBDDockMenuBarChanged"); }
    if (!fn) return;
    static double lastLB = -2.0, lastRB = -2.0;
    static int lastReset = -1;
    if (lastReset != gDMSyncDockPosReset) { lastReset = gDMSyncDockPosReset; lastLB = -2.0; lastRB = -2.0; }
    if (fabs(lb - lastLB) <= 0.25 && fabs(rb - lastRB) <= 0.25) return;
    lastLB = lb; lastRB = rb;
    fn();
}
static void DMWatchBarOverHidingApp(void) {   // every tick
    DMBarRevealTick(DMBarFrontBundle());   // (a bar shown by a gesture over such an app: whether it goes, and the pointer watched)
    DMBarOverHidingApply();
    DMSyncDockMenuBarState();
}
MSBD_MENU_BAR_SHARED void DMBarOverHidingApply(void) {
    NSString *want = nil;
    NSString *fb = DMBarFrontBundle();
    if (DMBarRevealWants(fb)) want = fb;   // (shown by the pointer at the top edge or a swipe down from it: BarReveal.h)
    else if (fb.length && gHiddenBarProviders.count && !DMTestFlag("/tmp/msb-nogamebar") && DMActiveEngine() != DMEngineNone
        && ![gFullScreenActivatedBundle isEqualToString:fb]   // (the app was tapped: it has the focus)
        && DMFullScreenAppInFront() && DMVisibleWindowCount() > 0
        && DMDesiredWindowLevel() > kMilkyWayBackLevel + 0.01   // (the windows are in front of it, not behind)
        && !DMSwitcherVisible() && !gWindowsHiddenForLibrary) want = fb;
    if ([want ?: @"" isEqualToString:gBarOverHidingApp ?: @""]) return;
    NSString *old = gBarOverHidingApp;
    gBarOverHidingApp = [want copy];
    if (old.length) DMBarHiddenChanged(old);
    if (want.length) DMBarHiddenChanged(want);
}
%group GameStatusBar
%hook SBDeviceApplicationSceneStatusBarStateProvider_Base
- (BOOL)statusBarHidden {
    BOOL hidden = %orig;
    return DMBarHiddenAnswer(self, hidden);
}
%end
%end

// ===== end menu bar module sections =====
MSBD_INTERNAL void MSBDMenuBarContextMenusInit(BOOL stockBar) {
    if (objc_getClass("_UIContextMenuCell")) %init(MacContextMenus);
    {   // (iPadOS 15: the same symbol / picture sizing under that version's method names)
        Class cv = objc_getClass("_UIContextMenuCellContentView");
        if (cv && ![cv instancesRespondToSelector:NSSelectorFromString(@"_iconSymbolConfigurationForCurrentTraitsUsingBoldFont:")]
            && [cv instancesRespondToSelector:NSSelectorFromString(@"_symbolConfigurationForCurrentTraitsUsingBoldFont:")]
            && [cv instancesRespondToSelector:NSSelectorFromString(@"setTrailingImage:")]) %init(MacContextMenus15);
    }
    {   // (1.7.5 item 5: the Dock's menus centred over their icon with the Mac's arrow -- where UIKit's layout arbiter is as on 15.6.1 and 18.5)
        Class arb = objc_getClass("_UIContextMenuLayoutArbiter"), mv = objc_getClass("_UIContextMenuView");
        Method m = arb ? class_getInstanceMethod(arb, NSSelectorFromString(@"computedLayoutWithInput:")) : NULL;
        const char *enc = m ? method_getTypeEncoding(m) : NULL;
        if (mv && enc && !strcmp(enc, "@24@0:8@16")) %init(DockMenuArrow);
        else DMLog(@"[ctxarrow] UIKit's context menu layout is not as expected here: the Dock's menus keep UIKit's place, without an arrow");
    }
    if (objc_getClass("UIPreviewTarget") && !DMTestFlag("/tmp/msb-nopreviewguard")) %init(PreviewTargetGuard);
    if (objc_getClass("SBDeviceApplicationSceneStatusBarStateProvider_Base") && !stockBar) %init(GameStatusBar);   // (our bar over games: not with the stock one)
}
MSBD_INTERNAL void MSBDMenu_DMDockNotePositionResetForBarSync(void) { DMDockNotePositionResetForBarSync(); }
MSBD_INTERNAL void MSBDMenu_DMWatchBarOverHidingApp(void) { DMWatchBarOverHidingApp(); }
