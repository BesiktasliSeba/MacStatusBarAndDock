// MSBDMenuBarSize.x -- the menu bar module (M04), one of its unit files: Menu Bar Size: the UIKit 15/16 and STUI 17/18 providers, battery, scene
// bars, manager, scene frames, grabber, proud lock. Moved out of MSBDMenuBar.x unchanged in 1.8.9.8 (behaviour as in 1.8.9.7); what the module's
// files share is in MSBDMenuBarInternal.h.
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
static CGFloat DMTopLimit(void);
static id DMBarSizeAerialWindowSettings(id scene, id settings);
static BOOL DMRefitTopWanted(int part);
static void DMRefitTopDone(int part);
static BOOL DMBarSizeOwns(Class c, BOOL classMethod, const char *name, const char *types);
static void DMBarSizeSceneFramesInit(BOOL atRequest);
static void DMBarSizeInstall(int want, BOOL late);
static BOOL DMRefitTopWanted(int part);   // (1.7.2 item 9: windows placed with the old 24 pt top, re-fitted once -- near DMTopLimit)
static void DMRefitTopDone(int part);
// ===== Menu Bar Size (1.7.3; Settings > Status Bar > Menu Bar Size, common/MenuBarSize.h) =========================================================
// The root of a taller menu bar: iOS's own bar, made taller in SpringBoard. A bar's look comes from its visual provider, picked per screen
// (+[_UIStatusBarVisualProvider_Pad visualProviderSubclassForScreen:visualProviderInfo:]): _Pad on Home-button iPads, _RoundedPad on Face ID iPads
// (or their _ForcedCellular / _ForcedNoCell subclasses), _ExternalPad -- a _Pad subclass -- on a TV. iPadOS 17 moved SpringBoard's bars to
// SystemStatusUI, whose STUIStatusBarVisualProvider_* classes have the same shape (17's headers; UIKit's stay, for apps). The provider gives:
//  - +height: every bar's height (+[_UIStatusBar intrinsicContentSizeForTargetScreen:...], read on 15.6.1) and, through SpringBoard's own bar, the
//    height SpringBoard writes into every app's scene (-[SBDeviceApplicationSceneHandle _defaultStatusBarHeights]) -- where an app takes its status
//    bar's height and its top safe area from, so a full-screen app's content starts under the taller bar with no code in the app;
//  - +baselineOffset (where the text sits), -normalFont / -clockFont (12 pt Medium), -styleAttributesForStyle: (the icons' scale).
// At Medium and Large these are the size's (MenuBarSize.h), a TV's provider (_ExternalPad) included since 1.8.4.3 (item 10a: the TV's bar follows
// Menu Bar Size, its text, icons and height with our items, so it lines up). Nothing is hooked at Small. A family is hooked only when every method is there, its own, with the types read (15.6.1's UIKit, 17's
// headers); the size is in force only when the family of SpringBoard's own bars went on (DMSBUseSTUI), else everything stays Small, ours included.
static __thread int gDMBarFontDepth = 0;   // (a font asked for inside another font hook -- -clockFont made from -normalFont -- is left to the outer one)
// 1.8.7 (per display): the size a provider's bar takes (MenuBarSize.h MSBDMenuBarSizeOfProvider): a TV's provider -- _ExternalPad of either family, a
// _Pad subclass (S6, 18.5: STUIStatusBarVisualProvider_ExternalPad; 15 / 16: UIKit's _UIStatusBarVisualProvider_ExternalPad) -- the TV's own size,
// held from its connect (DMTVBarSizeNow); every other provider the iPad's; nothing hooked, Small. So the iPad at Small with the hooks in (for a TV of its
// own size) gets iOS's own numbers.
static Class gDMBarExternalPad[2];   // (each hooked family's TV provider, DMBarSizeInstall)
static int DMBarSizeOfClass(Class c) {
    if (!c || !gDMBarHooksIn) return MSBDMenuBarSmall;
    BOOL ext = MSBDMenuBarAskIsExternal((gDMBarExternalPad[0] && [c isSubclassOfClass:gDMBarExternalPad[0]]) || (gDMBarExternalPad[1] && [c isSubclassOfClass:gDMBarExternalPad[1]]), gDMBarAskExternal > 0);
    return MSBDMenuBarSizeOfProvider(1, ext, gDMBarSize, ext ? DMTVBarSizeNow() : gDMBarSize);
}
static BOOL DMBarSizeClass(Class c) {   // a provider whose bar takes a size above Small: the iPad's by the iPad's size, a TV's by the TV's (1.8.4.3 item 10a; 1.8.7)
    return DMBarSizeOfClass(c) != MSBDMenuBarSmall;
}
static BOOL DMBarSizeFontWanted(id provider) { return !gDMBarFontDepth && DMBarSizeClass(object_getClass(provider)); }
// A provider's +height: its bar's size's, except while SpringBoard works out the settings of a scene that is not under the bar (a window:
// DMBarSizeSceneIsWindow below), which keeps iOS's own.
static double DMBarSizeHeightFor(Class c, double stock) { return DMBarSizeClass(c) && !gDMBarStockDepth ? MSBDMenuBarSizeHeight(DMBarSizeOfClass(c), stock) : stock; }
// iOS's bar text at its bar's size's scale (the font itself kept: its weight, its digits). Never twice: a font at the size's text already (13.5 / 15 pt;
// iOS's own is 12) is one made from the hooked -normalFont and kept by iOS -- a -clockFont built from it once, say -- and goes back as it is.
static id DMBarSizeFont(id provider, id f) {
    if (![f isKindOfClass:[UIFont class]]) return f;
    CGFloat pt = ((UIFont *)f).pointSize, k = MSBDMenuBarSizeScale(DMBarSizeOfClass(object_getClass(provider)));
    if (pt >= kMSBDMenuBarStockText * k - 0.01) return f;
    return [(UIFont *)f fontWithSize:pt * k];
}
static const void *kBarSizeScaledKey = &kBarSizeScaledKey;
static id DMBarSizeAttributes(id provider, id attrs) {   // iOS's icons at the size's scale: the style attributes' -iconScale (type-checked), each object once
    if (!attrs || !DMBarSizeClass(object_getClass(provider)) || objc_getAssociatedObject(attrs, kBarSizeScaledKey)) return attrs;
    SEL gs = NSSelectorFromString(@"iconScale"), ss = NSSelectorFromString(@"setIconScale:");
    Method g = class_getInstanceMethod(object_getClass(attrs), gs), s = class_getInstanceMethod(object_getClass(attrs), ss);
    if (!g || !s || strcmp(method_getTypeEncoding(g) ?: "", "d16@0:8") || strcmp(method_getTypeEncoding(s) ?: "", "v24@0:8d16")) {
        static BOOL told = NO;
        if (!told) { told = YES; DMLog([NSString stringWithFormat:@"[barsize] %@ has no icon scale as read (%s / %s): iOS's icons keep their size", NSStringFromClass(object_getClass(attrs)), g ? method_getTypeEncoding(g) : "-", s ? method_getTypeEncoding(s) : "-"]); }
        return attrs;
    }
    double v = ((double (*)(id, SEL))objc_msgSend)(attrs, gs);
    if (!(v > 0.0) || !isfinite(v)) return attrs;
    ((void (*)(id, SEL, double))objc_msgSend)(attrs, ss, v * MSBDMenuBarSizeScale(DMBarSizeOfClass(object_getClass(provider))));
    objc_setAssociatedObject(attrs, kBarSizeScaledKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return attrs;
}
%group MenuBarSizeUIKit
%hook _UIStatusBarVisualProvider_Pad
+ (double)height {
    double h = %orig;
#if DEBUG
    DMDSBarHTrace(self, h, DMBarSizeHeightFor(self, h));   // (R6: who asks, DisplaySpike.h dispbarh_trace / _watch_)
#endif
    return DMBarSizeHeightFor(self, h);
}
+ (double)baselineOffset {
    double b = %orig;
    return MSBDMenuBarSizeBaseline(DMBarSizeOfClass(self), b);
}
- (id)normalFont {
    if (!DMBarSizeFontWanted(self)) return %orig;
    id f = nil;
    gDMBarFontDepth++;
    @try {
        f = %orig;
    } @finally {
        gDMBarFontDepth--;
    }
    return DMBarSizeFont(self, f);
}
- (id)styleAttributesForStyle:(long long)style {
    id a = %orig;
    return DMBarSizeAttributes(self, a);
}
%end
%hook _UIStatusBarVisualProvider_RoundedPad
+ (double)height {
    double h = %orig;
#if DEBUG
    DMDSBarHTrace(self, h, DMBarSizeHeightFor(self, h));   // (R6: who asks, DisplaySpike.h dispbarh_trace / _watch_)
#endif
    return DMBarSizeHeightFor(self, h);
}
+ (double)baselineOffset {
    double b = %orig;
    return MSBDMenuBarSizeBaseline(DMBarSizeOfClass(self), b);
}
%end
%end
%group MenuBarSizeUIKitClock
%hook _UIStatusBarVisualProvider_Pad
- (id)clockFont {
    if (!DMBarSizeFontWanted(self)) return %orig;
    id f = nil;
    gDMBarFontDepth++;
    @try {
        f = %orig;
    } @finally {
        gDMBarFontDepth--;
    }
    return DMBarSizeFont(self, f);
}
%end
%end
%group MenuBarSizeSTUI
%hook STUIStatusBarVisualProvider_Pad
+ (double)height {
    double h = %orig;
#if DEBUG
    DMDSBarHTrace(self, h, DMBarSizeHeightFor(self, h));   // (R6: who asks, DisplaySpike.h dispbarh_trace / _watch_)
#endif
    return DMBarSizeHeightFor(self, h);
}
+ (double)baselineOffset {
    double b = %orig;
    return MSBDMenuBarSizeBaseline(DMBarSizeOfClass(self), b);
}
- (id)normalFont {
    if (!DMBarSizeFontWanted(self)) return %orig;
    id f = nil;
    gDMBarFontDepth++;
    @try {
        f = %orig;
    } @finally {
        gDMBarFontDepth--;
    }
    return DMBarSizeFont(self, f);
}
- (id)styleAttributesForStyle:(long long)style {
    id a = %orig;
    return DMBarSizeAttributes(self, a);
}
%end
%hook STUIStatusBarVisualProvider_RoundedPad
+ (double)height {
    double h = %orig;
#if DEBUG
    DMDSBarHTrace(self, h, DMBarSizeHeightFor(self, h));   // (R6: who asks, DisplaySpike.h dispbarh_trace / _watch_)
#endif
    return DMBarSizeHeightFor(self, h);
}
+ (double)baselineOffset {
    double b = %orig;
    return MSBDMenuBarSizeBaseline(DMBarSizeOfClass(self), b);
}
%end
%end
%group MenuBarSizeSTUIClock
%hook STUIStatusBarVisualProvider_Pad
- (id)clockFont {
    if (!DMBarSizeFontWanted(self)) return %orig;
    id f = nil;
    gDMBarFontDepth++;
    @try {
        f = %orig;
    } @finally {
        gDMBarFontDepth--;
    }
    return DMBarSizeFont(self, f);
}
%end
%end
// iOS's battery at the size (1.7.3 item 14). iOS's other icons in the bar are images it draws at the style attributes' icon scale (DMBarSizeAttributes),
// but the battery is measured from a fixed size category: the iPad's provider asks for icon size 14 (-styleAttributesForStyle:, the same on 15.6.1,
// 16.7.7, 17.5.1 and 18.5; 15 with its own 1.16 icon scale for Apple's expanded bar), the battery's -applyStyleAttributes: takes that (and isRounded,
// 16+), never the icon scale, and a bar's battery (internal size category 0) works every measure out from it: _UIBatteryView's
// -_batterySizeForTraitCollection:, -_pinSizeForTraitCollection:, -_lineWidthAndInterspaceForTraitCollection:, -_outsideCornerRadiusForTraitCollection:
// and -_insideCornerRadiusForTraitCollection: ask its class's +_batterySizeForIconSize: & co., and its charging bolt is a fixed path scaled by
// -_batteryBoltScaleFactorMultiplier (the category's height over category 1's). So at Medium and Large the battery stayed 24 x 12 pt (26.5 with its pin)
// while the bar, its text, the percentage and the other icons grew (R1 on 18.5, R2 on 16.7.7 and 17.5.1; 15.6.1 takes the same path, its methods of the
// same types). The bar's battery item makes two: the battery (_UIBatteryView, 17+ STUIStatusBarBatteryView: shape layers) and a static one
// (_UIStaticBatteryView, 17+ STUIStatusBarStaticBatteryView: the same measures drawn into images) -- 18.5's iPad bar shows the static one (A12Z,
// battinfo). Everything else of either comes from those six (read on 16.7.7, 17.5.1 and 18.5): its intrinsic size (by which the bar places and centres
// it, as now), its body rect and outline, the pin, the fill, the bolt's size and place (the body's centre). Both batteries of a battery item whose bar
// takes the size (DMBarSizeSizedProvider) are marked with the size's scale, and those six are x that scale for them: 30 x 15 pt (33.125 with its pin), a
// 1.25 pt outline at Large; 27 x 13.5, 1.125 at Medium (MenuBarSize.h MSBDMenuBarBatteryScale). The percentage beside it is another view, a label in
// the bar's font, already at the size: left alone. Any other battery (a TV's bar, BigSurCenter's) is not marked and stays as it is. Small: nothing
// hooked.
@class _UIBatteryView, _UIStatusBarBatteryItem;
static Class gDMBarSizedPad[2];   // (the providers' Pad class of each family that took the size, UIKit's and SystemStatusUI's: DMBarSizeInit)
static BOOL DMBarSizeSizedProvider(Class c) {   // a provider whose bar took a size: one of those families (RoundedPad, the forced ones and a TV's _ExternalPad are subclasses; each at its own bar's size, 1.8.7)
    if (!DMBarSizeClass(c)) return NO;
    return (gDMBarSizedPad[0] && [c isSubclassOfClass:gDMBarSizedPad[0]]) || (gDMBarSizedPad[1] && [c isSubclassOfClass:gDMBarSizedPad[1]]);
}
static const void *kBarSizeBatteryKey = &kBarSizeBatteryKey;
static double DMBarSizeBatteryScale(id battery) {
    NSNumber *k = objc_getAssociatedObject(battery, kBarSizeBatteryKey);
    return k ? k.doubleValue : 1.0;
}
static id DMBarSizeObjectOf(id o, const char *name) {   // a getter's object, its types read (@16@0:8), else nil
    SEL s = sel_registerName(name);
    Method m = o ? class_getInstanceMethod(object_getClass(o), s) : NULL;
    return m && !strcmp(method_getTypeEncoding(m) ?: "", "@16@0:8") ? ((id (*)(id, SEL))objc_msgSend)(o, s) : nil;
}
static void DMBarSizeBatteryMade(id item) {   // (after a battery item made a battery: both of its batteries marked when its bar's provider took the size)
    id vp = DMBarSizeObjectOf(DMBarSizeObjectOf(item, "statusBar"), "visualProvider");
    double k = MSBDMenuBarBatteryScale(vp ? DMBarSizeOfClass(object_getClass(vp)) : MSBDMenuBarSmall, vp && DMBarSizeSizedProvider(object_getClass(vp)));
    const char *const names[2] = { "_batteryView", "_staticBatteryView" };   // (the ivars, not the getters: they make one when it is nil)
    for (int i = 0; i < 2; i++) {
        Ivar iv = class_getInstanceVariable(object_getClass(item), names[i]);
        id battery = iv && (ivar_getTypeEncoding(iv) ?: "")[0] == '@' ? object_getIvar(item, iv) : nil;
        if (battery && k != 1.0) objc_setAssociatedObject(battery, kBarSizeBatteryKey, @(k), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    static NSMutableSet *told;   // (each kind of bar once)
    NSString *kind = vp ? NSStringFromClass(object_getClass(vp)) : @"no provider";
    if (!told) told = [NSMutableSet set];
    if ([told containsObject:kind]) return;
    [told addObject:kind];
    DMLog([NSString stringWithFormat:@"[barsize] iOS's battery made for a bar of %@: %@", kind, k != 1.0 ? [NSString stringWithFormat:@"x %.3f", k] : @"as it is"]);
}
%group MenuBarSizeBattery
%hook _UIBatteryView
- (CGSize)_batterySizeForTraitCollection:(id)traits {
    CGSize s = %orig;
    double k = DMBarSizeBatteryScale(self);
    return CGSizeMake(s.width * k, s.height * k);
}
- (CGSize)_pinSizeForTraitCollection:(id)traits {
    CGSize s = %orig;
    double k = DMBarSizeBatteryScale(self);
    return CGSizeMake(s.width * k, s.height * k);
}
- (double)_lineWidthAndInterspaceForTraitCollection:(id)traits {
    double w = %orig;
    return w * DMBarSizeBatteryScale(self);
}
- (double)_outsideCornerRadiusForTraitCollection:(id)traits {
    double r = %orig;
    return r * DMBarSizeBatteryScale(self);
}
- (double)_insideCornerRadiusForTraitCollection:(id)traits {
    double r = %orig;
    return r * DMBarSizeBatteryScale(self);
}
%end
%end
%group MenuBarSizeBatteryBolt   // (the bar battery's own class: 15 / 16 _UIBatteryView, 17+ STUIStatusBarBatteryView, which has its own)
%hook _UIBatteryView
- (double)_batteryBoltScaleFactorMultiplier {
    double m = %orig;
    return m * DMBarSizeBatteryScale(self);
}
%end
%end
%group MenuBarSizeBatteryStaticBolt   // (17+: STUIStatusBarStaticBatteryView has its own too; 15 / 16's static battery takes _UIBatteryView's)
%hook _UIBatteryView
- (double)_batteryBoltScaleFactorMultiplier {
    double m = %orig;
    return m * DMBarSizeBatteryScale(self);
}
%end
%end
%group MenuBarSizeBatteryItem   // (the bar's battery item: 15 / 16 UIKit's _UIStatusBarBatteryItem, 17+ SystemStatusUI's STUIStatusBarBatteryItem)
%hook _UIStatusBarBatteryItem
- (void)_create_batteryView {
    %orig;
    DMBarSizeBatteryMade(self);
}
- (void)_create_staticBatteryView {
    %orig;
    DMBarSizeBatteryMade(self);
}
%end
%end
#if MSBD_BATT_CHARGE
// The battery's -setChargingState: (BatteryMenu.h, the plug during a hold): a battery we keep at state 0 takes iOS's state as its own and stays at 0.
// Hooked on _UIBatteryView and on each of its subclasses that has its own (17+ STUIStatusBarBatteryView and its static one may), the first time a
// hold is seen; each one's original kept apart.
#define DM_BATT_HOLD_CLASSES 4
static void (*o_BattHoldSet[DM_BATT_HOLD_CLASSES])(id, SEL, long long);
#define DM_BATT_HOLD_IMP(i) static void DMBattHoldSet##i(id self, SEL _cmd, long long state) { DMBattHoldTakes(self, &state); o_BattHoldSet[i](self, _cmd, state); }
DM_BATT_HOLD_IMP(0) DM_BATT_HOLD_IMP(1) DM_BATT_HOLD_IMP(2) DM_BATT_HOLD_IMP(3)
static void DMBattHoldHookInit(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    static const char *const names[DM_BATT_HOLD_CLASSES] = { "_UIBatteryView", "_UIStaticBatteryView", "STUIStatusBarBatteryView", "STUIStatusBarStaticBatteryView" };
    IMP imps[DM_BATT_HOLD_CLASSES] = { (IMP)DMBattHoldSet0, (IMP)DMBattHoldSet1, (IMP)DMBattHoldSet2, (IMP)DMBattHoldSet3 };
    SEL sel = NSSelectorFromString(@"setChargingState:");
    NSMutableArray *hooked = [NSMutableArray array];
    for (int i = 0; i < DM_BATT_HOLD_CLASSES; i++) {
        Class c = objc_getClass(names[i]);
        Method m = c ? class_getInstanceMethod(c, sel) : NULL;
        if (!m) continue;
        Class sup = class_getSuperclass(c);
        Method sm = sup ? class_getInstanceMethod(sup, sel) : NULL;
        if (sm && method_getImplementation(sm) == method_getImplementation(m)) continue;   // (inherited: the superclass's hook covers it)
        if (strcmp(method_getTypeEncoding(m) ?: "", "v24@0:8q16")) { DMLog([NSString stringWithFormat:@"[battplug] %s -setChargingState: is %s, not as read: not hooked", names[i], method_getTypeEncoding(m) ?: "?"]); continue; }
        MSHookMessageEx(c, sel, imps[i], (IMP *)&o_BattHoldSet[i]);
        [hooked addObject:@(names[i])];
    }
    DMLog([NSString stringWithFormat:@"[battplug] the battery's charging state kept during a hold: %@", hooked.count ? [hooked componentsJoinedByString:@", "] : @"nothing hooked"]);
}
#endif
// The battery's hooks, all or none (a battery with some of its measures scaled would be drawn wrong), on the family of SpringBoard's own bars.
static BOOL DMBarSizeOwns(Class c, BOOL classMethod, const char *name, const char *types);
static void DMBarSizeBatteryInit(BOOL stui) {
    Class view = objc_getClass("_UIBatteryView"), bolt = stui ? objc_getClass("STUIStatusBarBatteryView") : view, item = objc_getClass(stui ? "STUIStatusBarBatteryItem" : "_UIStatusBarBatteryItem");
    Class still = objc_getClass(stui ? "STUIStatusBarStaticBatteryView" : "_UIStaticBatteryView");   // (the static battery)
    const char *size = "{CGSize=dd}24@0:8@16", *measure = "d24@0:8@16";
    Ivar bv = item ? class_getInstanceVariable(item, "_batteryView") : NULL, sv = item ? class_getInstanceVariable(item, "_staticBatteryView") : NULL;
    BOOL stillBolt = DMBarSizeOwns(still, NO, "_batteryBoltScaleFactorMultiplier", "d16@0:8");   // (its own on 17+; on 15 / 16 _UIBatteryView's, hooked as the bolt's)
    BOOL all = view && bolt && item && still && [bolt isSubclassOfClass:view] && [still isSubclassOfClass:view] && (stillBolt || [still isSubclassOfClass:bolt])
        && DMBarSizeOwns(view, NO, "_batterySizeForTraitCollection:", size) && DMBarSizeOwns(view, NO, "_pinSizeForTraitCollection:", size)
        && DMBarSizeOwns(view, NO, "_lineWidthAndInterspaceForTraitCollection:", measure) && DMBarSizeOwns(view, NO, "_outsideCornerRadiusForTraitCollection:", measure)
        && DMBarSizeOwns(view, NO, "_insideCornerRadiusForTraitCollection:", measure) && DMBarSizeOwns(bolt, NO, "_batteryBoltScaleFactorMultiplier", "d16@0:8")
        && DMBarSizeOwns(item, NO, "_create_batteryView", "v16@0:8") && DMBarSizeOwns(item, NO, "_create_staticBatteryView", "v16@0:8")
        && bv && (ivar_getTypeEncoding(bv) ?: "")[0] == '@' && sv && (ivar_getTypeEncoding(sv) ?: "")[0] == '@';
    if (!all) {
        DMLog([NSString stringWithFormat:@"[barsize] iOS's battery: %s / %s / %s not as read -- it keeps its size", item ? class_getName(item) : "-", bolt ? class_getName(bolt) : "-", still ? class_getName(still) : "-"]);
        return;
    }
    %init(MenuBarSizeBattery, _UIBatteryView = view);
    %init(MenuBarSizeBatteryBolt, _UIBatteryView = bolt);
    if (stillBolt) %init(MenuBarSizeBatteryStaticBolt, _UIBatteryView = still);
    %init(MenuBarSizeBatteryItem, _UIStatusBarBatteryItem = item);
    DMLog([NSString stringWithFormat:@"[barsize] iOS's battery follows the size: x %.3f (%s's battery and static battery, their bolts' scale from %s and %s)", MSBDMenuBarSizeScale(gDMBarSize),
           class_getName(item), class_getName(bolt), class_getName(stillBolt ? still : bolt)]);
}
// A scene that does not reach the top edge of its screen -- a window (Stage Manager's, another engine's), Slide Over -- is not under the bar: it keeps
// iOS's own status bar height, as at Small. SpringBoard hands every app scene the bar's height at each scene request (-[SBDeviceApplicationSceneHandle
// _modifyApplicationSceneSettings:fromRequestContext:entity:] -> _populateSettingsWithDefaultStatusBarHeight:, read on 15.6.1; the same on 18.5) and
// an app takes its top safe area from it, in a window too: Clock's content sat 13 pt lower inside its Stage Manager window at Large (its settings'
// defaultStatusBarHeight 37; A12Z). So such a scene's settings are worked out with the providers' own +height (gDMBarStockDepth); a scene under the
// bar -- full screen, Split View: the screen's whole height -- takes the size's. Told in the scene's own coordinate space (MenuBarSize.h
// MSBDSceneShortfall): its settings' -bounds, the frame's size turned to its orientation (18.5, landscape: a right-half window, frame {{82.5, 686},
// {880.5, 680}}, is 680 x 880.5 there, on a display 1366 x 1024 in that space: 143.5 pt short of its height). Not the frame's origin: an Aerial window's
// scene on 15 has it on the screen, not in the display's portrait space (M1: App Store's {{406, 249.8}, {512, 788}} was read as on the top edge).
@class SBDeviceApplicationSceneHandle, CSTeachableMomentsContainerView;
// (1: a window, not under the bar; 0: under the bar; -1: not known -- no frame or display yet, not as read. *mainOut: the scene is on the iPad's own
//  display -- 1.8.7: a TV's scene goes by the TV's bar)
static int DMBarSizeSceneWindowStateOn(id settings, int *mainOut) {
    if (mainOut) *mainOut = 1;
    if (!gDMBarHooksIn || !settings) return -1;
    SEL bs = @selector(bounds), os = @selector(interfaceOrientation), ds = NSSelectorFromString(@"displayConfiguration");
    Class sc = object_getClass(settings);
    Method sbm = class_getInstanceMethod(sc, bs), om = class_getInstanceMethod(sc, os), dm = class_getInstanceMethod(sc, ds);
    if (!sbm || !om || !dm || strncmp(method_getTypeEncoding(sbm) ?: "", "{CGRect=", 8) || strcmp(method_getTypeEncoding(om) ?: "", "q16@0:8") || (method_getTypeEncoding(dm) ?: "")[0] != '@') return -1;
    id disp = ((id (*)(id, SEL))objc_msgSend)(settings, ds);
    SEL ms = NSSelectorFromString(@"isMainDisplay");
    Method mm = disp ? class_getInstanceMethod(object_getClass(disp), ms) : NULL, bm = disp ? class_getInstanceMethod(object_getClass(disp), bs) : NULL;
    if (!mm || !bm || strcmp(method_getTypeEncoding(mm) ?: "", "B16@0:8") || strncmp(method_getTypeEncoding(bm) ?: "", "{CGRect=", 8)) return -1;
    // (a TV's scene is told the same way since its bar takes a size too, 1.8.4.3 item 10a: a window there keeps iOS's own height)
    if (mainOut) *mainOut = ((BOOL (*)(id, SEL))objc_msgSend)(disp, ms) ? 1 : 0;
    CGRect own = ((CGRect (*)(id, SEL))objc_msgSend)(settings, bs), b = ((CGRect (*)(id, SEL))objc_msgSend)(disp, bs);
    if (CGRectIsEmpty(own) || CGRectIsEmpty(b)) return -1;   // (no frame yet: as under the bar; the next request decides again)
    long o = ((long (*)(id, SEL))objc_msgSend)(settings, os);
    return MSBDSceneIsWindow(MSBDSceneShortfall(own.size.height, b.size.width, b.size.height, o)) ? 1 : 0;
}
static int DMBarSizeSceneWindowState(id settings) { return DMBarSizeSceneWindowStateOn(settings, NULL); }
static BOOL DMBarSizeSceneIsWindow(id settings) { return DMBarSizeSceneWindowState(settings) == 1; }
// A scene that becomes a window after its request, or comes back up under the bar, without a new one: Zetsu brings an app in under the bar and makes
// it a window afterwards, so its windows kept the size's height -- Clock's and Tips's content 17 pt lower inside their windows at Large (iPad 2, 16.7.7,
// R2 device pass; Stage Manager and Aerial ask with the window's frame). When a scene's frame is set its default status bar height follows the same
// rule (DMBarSizeSceneWindowState); only a height SpringBoard gave -- iOS's own or the size's -- is changed (an iPhone app's fixed one is left).
// 1.8.7: by the scene's display -- the iPad's bar (iOS's own height and the iPad's size's), or a TV's (iOS's 24 and the TV's own size's).
static void DMBarSizeSceneFrameSet(id settings) {
    if (!gDMBarHooksIn) return;
    SEL gs = NSSelectorFromString(@"defaultStatusBarHeightForOrientation:"), ss = NSSelectorFromString(@"setDefaultStatusBarHeight:forOrientation:");
    Class sc = object_getClass(settings);
    Method gm = class_getInstanceMethod(sc, gs), sm = class_getInstanceMethod(sc, ss);
    if (!gm || !sm || strcmp(method_getTypeEncoding(gm) ?: "", "d24@0:8q16") || strcmp(method_getTypeEncoding(sm) ?: "", "v32@0:8d16q24")) return;   // (no app scene's)
    int onMain = 1, state = DMBarSizeSceneWindowStateOn(settings, &onMain);
    if (state < 0) return;
    double stock = onMain ? gDMMenuBarStockH : kMSBDMenuBarDefault, sized = onMain ? gDMMenuBarH : DMTVBarHeight();
    if (!(stock > 0) || !(sized > stock + 0.25)) return;   // (that bar at iOS's own height: nothing to change)
    double want = state == 1 ? stock : sized, from = state == 1 ? sized : stock;
    int changed = 0;
    for (long o = 1; o <= 4; o++) {
        double h = ((double (*)(id, SEL, long))objc_msgSend)(settings, gs, o);
        if (fabs(h - from) < 0.25) { ((void (*)(id, SEL, double, long))objc_msgSend)(settings, ss, want, o); changed++; }
    }
#if DEBUG
    if (changed && DMTestFlag("/tmp/macstatusbar-debug")) {
        CGRect f = [settings respondsToSelector:@selector(frame)] ? ((CGRect (*)(id, SEL))objc_msgSend)(settings, @selector(frame)) : CGRectNull;
        CGRect own = ((CGRect (*)(id, SEL))objc_msgSend)(settings, @selector(bounds));   // (DMBarSizeSceneWindowState read it, types checked)
        DMLog([NSString stringWithFormat:@"[barsize] a scene's frame set %@: its status bar height %.1f -> %.1f (%d orientations; frame %@, its own %@, orientation %ld)",
               state == 1 ? @"to a window, not under the bar" : @"under the bar", from, want, changed, NSStringFromCGRect(f), NSStringFromCGSize(own.size),
               ((long (*)(id, SEL))objc_msgSend)(settings, @selector(interfaceOrientation))]);
    }
#else
    (void)changed;   // (only the debug log reads it: release builds treat a variable set but not used as an error)
#endif
}
static void DMBarSizeSceneNote(id handle, id settings, BOOL window) {   // (debug log: a scene's height when it changes, and a frame that changed inside the request)
#if DEBUG
    static const void *kBarSizeSceneKey = &kBarSizeSceneKey;
    double given = -1;
    SEL hs = NSSelectorFromString(@"defaultStatusBarHeightForOrientation:"), os = @selector(interfaceOrientation);
    Method hm = settings ? class_getInstanceMethod(object_getClass(settings), hs) : NULL;
    if (hm && !strcmp(method_getTypeEncoding(hm) ?: "", "d24@0:8q16") && [settings respondsToSelector:os])
        given = ((double (*)(id, SEL, long))objc_msgSend)(settings, hs, ((long (*)(id, SEL))objc_msgSend)(settings, os));
    NSNumber *was = objc_getAssociatedObject(handle, kBarSizeSceneKey);
    BOOL after = DMBarSizeSceneIsWindow(settings);
    if (was && fabs(was.doubleValue - given) < 0.25 && after == window) return;
    objc_setAssociatedObject(handle, kBarSizeSceneKey, @(given), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    id who = [handle respondsToSelector:NSSelectorFromString(@"sceneIdentifier")] ? DMCall(handle, @"sceneIdentifier") : nil;
    DMLog([NSString stringWithFormat:@"[barsize] %@: %@ -- status bar height %.1f%@", who ?: @"a scene", window ? @"a window, not under the bar: iOS's own" : @"under the bar: the size's", given,
           after == window ? @"" : [NSString stringWithFormat:@" (its frame changed inside the request: a window at its start %d, after it %d)", window, after]]);
#endif
}
// 1.8.7 (Menu Bar Size per display, R6): what sizes a TV's bar. With the TV's own size other than the iPad's, its text, items and menus took the TV's but
// its bar stayed the iPad's height (37 pt at the TV's Small: Small text in a Large bar, a 28 pt Apple logo, 1.8.4.3's misalignment; A12Z 18.5, d10-d12).
// Read on d14 (DisplaySpike.h dispbarh_trace): SpringBoard makes each window scene's bar in -[SBWindowSceneStatusBarManager initWithScene:] at the height
// its manager answers, UIKit's -[UIStatusBarManager defaultStatusBarHeight] (its -statusBarHeight and SpringBoard's -statusBarFrame, which the reuse
// pool and layouts ask, come to the same, as does -defaultStatusBarHeightInOrientation:). UIKit works that out with no screen:
// +[STUIStatusBar_Wrapper _heightForStyle:orientation:forStatusBarFrame:inWindow:isAzulBLinked:] -> +[STUIStatusBar intrinsicContentSizeForTargetScreen:
// orientation:onLockScreen:isAzulBLinked:] -> the main screen's provider, +[STUIStatusBarVisualProvider_RoundedPad height] -- the iPad's, at the iPad's
// size -- while the bar's own provider (STUIStatusBarVisualProvider_ExternalPad) gives its text and items. (Which is also why iOS's own TV bar is 24 pt
// at Small though the TV's provider says 20.) None of the frame methods d11 / d12 hooked is where the height comes from. So the manager of a scene on
// another display asks with that display's size (gDMBarAskExternal, DMBarSizeOfClass): iOS's own height at Small, 30 / 37 at Medium / Large, the same
// rule as the iPad's bar. iOS asks when the scene connects, so a TV's size applies at its next connect or a respring (design section 5). With the TV at
// the iPad's size every answer is the one before.
// The same question without a screen is asked by the bar SpringBoard lays over a full-screen app (Stage Manager's full screen, the green button):
// -[SBDeviceApplicationSceneViewController _layoutStatusBar] sizes it with +[UIStatusBar heightForStyle:orientation:] (8.2 on d15: a TV window at full
// screen showed a 24 pt bar under the TV's 37 pt one, the iPad at Small), so a scene view controller on another display lays its bar out the same way.
static BOOL DMBarSizeManagerOnOtherDisplay(id mgr) {   // (a status bar manager of a window scene on another display than the iPad's: main thread, types read)
    if (!gDMBarHooksIn || ![NSThread isMainThread]) return NO;
    id ws = DMBarSizeObjectOf(mgr, "windowScene");
    if (![ws isKindOfClass:[UIWindowScene class]]) return NO;
    UIScreen *s = ((UIWindowScene *)ws).screen, *main = [UIScreen mainScreen];
    return s && main && s != main;
}
static void DMBarSizeManagerTold(double h) {
    static double told = -1;
    if (fabs(told - h) < 0.25) return;
    told = h;
    DMLog([NSString stringWithFormat:@"[barsize] a TV's status bar: %.1f pt tall, asked by its scene's status bar manager at the TV's Menu Bar Size (%@)", h,
           DMTVBarSizeNow() == MSBDMenuBarLarge ? @"Large" : DMTVBarSizeNow() == MSBDMenuBarMedium ? @"Medium" : @"Small"]);
}
%group MenuBarSizeSceneBar
%hook SBDeviceApplicationSceneViewController
- (void)_layoutStatusBar {
    UIView *v = [NSThread isMainThread] ? [(UIViewController *)self viewIfLoaded] : nil;
    BOOL tv = gDMBarHooksIn && DMExternalScreenOf(v) != nil;
    if (tv) gDMBarAskExternal++;
    @try {
        %orig;
    } @finally {
        if (tv) gDMBarAskExternal--;
    }
}
%end
%end
%group MenuBarSizeManager
%hook UIStatusBarManager
- (double)defaultStatusBarHeight {
    if (!DMBarSizeManagerOnOtherDisplay(self)) return %orig;
    double h = 0;
    gDMBarAskExternal++;
    @try {
        h = %orig;
    } @finally {
        gDMBarAskExternal--;
    }
    DMBarSizeManagerTold(h);
    return h;
}
- (double)defaultStatusBarHeightInOrientation:(long long)o {
    if (!DMBarSizeManagerOnOtherDisplay(self)) return %orig;
    double h = 0;
    gDMBarAskExternal++;
    @try {
        h = %orig;
    } @finally {
        gDMBarAskExternal--;
    }
    DMBarSizeManagerTold(h);
    return h;
}
%end
%end
%group MenuBarSizeSceneFrames
%hook FBSMutableSceneSettings
- (void)setFrame:(CGRect)frame {
    %orig;
    DMBarSizeSceneFrameSet(self);
}
%end
%end
// Aerial's windows (15 / 16): Aerial gives a window its frame in its own scene updates, after SpringBoard's request made the scene's settings for the
// full screen with the size's height -- the request's frame is the full screen, so DMBarSizeSceneIsWindow sees no window there, and Settings' content
// sat 13 pt lower inside its Aerial window at Large (M1). So where the window's frame reaches the app (FBScene's -updateSettings:..., after our frame
// veto and the full-frame guard): the window-sized frame of an Aerial window's own scene gets iOS's own status bar height, every orientation. Full
// screen keeps the size's; Zetsu's and MilkyWay4's window scenes are full-screen sized by design and go through as they are.
static id DMBarSizeAerialWindowSettings(id scene, id settings) {
    if (gDMBarSize == MSBDMenuBarSmall || !(gDMMenuBarStockH > 0) || DMActiveEngine() != DMEngineAerial || !settings) return settings;
    SEL fs = @selector(frame), hs = NSSelectorFromString(@"defaultStatusBarHeightForOrientation:"), ss = NSSelectorFromString(@"setDefaultStatusBarHeight:forOrientation:");
    Method fm = class_getInstanceMethod(object_getClass(settings), fs), hm = class_getInstanceMethod(object_getClass(settings), hs);
    if (!fm || !hm || strncmp(method_getTypeEncoding(fm) ?: "", "{CGRect=", 8) || strcmp(method_getTypeEncoding(hm) ?: "", "d24@0:8q16")) return settings;
    CGRect f = ((CGRect (*)(id, SEL))objc_msgSend)(settings, fs);
    if (DMSceneFrameIsCanvas(f) || !(f.size.width >= 50.0) || !(f.size.height >= 50.0)) return settings;   // (full screen, or no frame yet)
    NSString *sid = nil; @try { sid = [scene valueForKey:@"identifier"]; } @catch (id e) {}
    if (![sid isKindOfClass:[NSString class]] || ![sid hasPrefix:@"sceneID:"]) return settings;
    NSString *windowed = nil;
    for (UIView *st in DMAerialStagesAll()) { NSString *b = DMStageBundle(st); if (b.length && [sid containsString:b]) { windowed = b; break; } }
    if (!windowed || !DMSceneIsStageScene(scene, windowed)) return settings;
    BOOL differs = NO;
    for (long o = 1; o <= 4 && !differs; o++) differs = fabs(((double (*)(id, SEL, long))objc_msgSend)(settings, hs, o) - gDMMenuBarStockH) > 0.25;
    if (!differs) return settings;
    id copy = [settings respondsToSelector:@selector(mutableCopy)] ? [settings mutableCopy] : nil;
    Method sm = copy ? class_getInstanceMethod(object_getClass(copy), ss) : NULL;
    if (!sm || strcmp(method_getTypeEncoding(sm) ?: "", "v32@0:8d16q24")) return settings;
    for (long o = 1; o <= 4; o++) ((void (*)(id, SEL, double, long))objc_msgSend)(copy, ss, gDMMenuBarStockH, o);
    static int told = 0;
    if (told < 8) { told++; DMLog([NSString stringWithFormat:@"[barsize] %@: an Aerial window (frame %@): iOS's own status bar height %.1f", windowed, NSStringFromCGRect(f), gDMMenuBarStockH]); }
    return copy;
}
static int gDMBarSizeFramesHooked = 0;   // (the later frame rule's hook: 0 not yet, 1 on, -1 not as read -- DMBarSizeSceneFramesInit below)
static void DMBarSizeSceneFramesInit(BOOL atRequest);
%group MenuBarSizeScenes
%hook SBDeviceApplicationSceneHandle
- (void)_modifyApplicationSceneSettings:(id)settings fromRequestContext:(id)context entity:(id)entity {
    if (!gDMBarSizeFramesHooked) DMBarSizeSceneFramesInit(YES);   // (a request carries a scene settings object: from now on its -setFrame: is there)
    BOOL window = DMBarSizeSceneIsWindow(settings);
    if (window) gDMBarStockDepth++;
    @try {
        %orig;
    } @finally {
        if (window) gDMBarStockDepth--;
    }
    DMBarSizeSceneNote(self, settings, window);
}
%end
%end
// The Lock Screen's Control Center grabber (18: CSTeachableMomentsContainerView) takes its top from a fixed value per device (UIScreen's reference
// bounds and SBDisplayMetrics in -_layoutControlCenterGrabberAndGlyph -- like Control Center's own top), not from the bar it sits under: at Large it
// stayed at 26, inside the 37 pt bar (A12Z; under the 24 pt bar it is 2 pt below it). Its top goes down by what the size added to the bar (13 pt at
// Large, 6 at Medium) on the iPad's own screen; a top given relative to something else is left as it is.
static double DMBarSizeGrabberShift(UIView *v) {
    if (v.window && v.window.screen != [UIScreen mainScreen]) return 0.0;
    return MSBDMenuBarGrabberShift(gDMBarSize, gDMMenuBarH, gDMMenuBarStockH);
}
%group MenuBarSizeGrabber
%hook CSTeachableMomentsContainerView
- (CGPoint)_grabberCenterForContainerBounds:(CGRect)bounds grabberTop:(double)top grabberTopIsRelative:(BOOL)relative grabberSize:(CGSize)size isSpaceConstrained:(BOOL *)constrained {
    double shift = relative ? 0.0 : DMBarSizeGrabberShift((UIView *)self);
    CGPoint c = %orig(bounds, top + shift, relative, size, constrained);
    static double lastTop = -1, lastShift = -1;
    if (fabs(top - lastTop) > 0.25 || fabs(shift - lastShift) > 0.25) {
        lastTop = top; lastShift = shift;
        DMLog([NSString stringWithFormat:@"[barsize] the Lock Screen's grabber: iOS's top %.1f%@, %.1f pt lower for the bar -> centre %@", top, relative ? @" (relative: left)" : @"", shift, NSStringFromCGPoint(c)]);
    }
    return c;
}
%end
%end
// The Lock Screen's padlock (Face ID iPads: SBUIProudLockIconView, the coversheet's top) has its place from the same fixed per-device top as the
// grabber, made for iOS's own bar: at Large the 37 pt bar covered its shackle (KT 14 Nov, A12Z 18.5, 1.8.7.2). Its picture goes down by what the size
// added to the bar (MSBDMenuBarGrabberShift: 13 pt at Large, 6 at Medium, nothing at Small) on the iPad's own screen -- drawn lower through its
// layer's sublayer transform, so iPadOS's own layout, its Face ID animations (the pearl glyph, the camera-covered glyph, the coaching view, all inside
// it) and its frames stay as iOS made them; set again at each of its layouts, idempotent.
static void DMBarSizeProudLockApply(UIView *v) {
    double shift = (v.window && v.window.screen != [UIScreen mainScreen]) ? 0.0 : MSBDMenuBarGrabberShift(gDMBarSize, gDMMenuBarH, gDMMenuBarStockH);
    CATransform3D want = shift > 0.25 ? CATransform3DMakeTranslation(0, shift, 0) : CATransform3DIdentity;
    if (CATransform3DEqualToTransform(v.layer.sublayerTransform, want)) return;
    v.layer.sublayerTransform = want;
    DMLog([NSString stringWithFormat:@"[barsize] the Lock Screen's padlock: %.1f pt lower for the bar", shift]);
}
%group MenuBarSizeProudLock
%hook SBUIProudLockIconView
- (void)layoutSubviews {
    %orig;
    DMBarSizeProudLockApply((UIView *)self);
}
%end
%end
static BOOL DMBarSizeOwns(Class c, BOOL classMethod, const char *name, const char *types);
static void DMBarSizeProudLockInit(void) {   // (the padlock's class, SpringBoardUI's: looked for once a second, up to 30 s, as the grabber's; iPadOS 15-18)
    static int tries = 0;
    Class pl = objc_getClass("SBUIProudLockIconView");
    if (pl) {
        if (DMBarSizeOwns(pl, NO, "layoutSubviews", "v16@0:8")) { %init(MenuBarSizeProudLock, SBUIProudLockIconView = pl); DMLog(@"[barsize] the Lock Screen's padlock follows the bar's height"); }
        else DMLog(@"[barsize] the Lock Screen's padlock: no -layoutSubviews of its own here -- left where iOS puts it");
        return;
    }
    if (++tries < 30) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), dispatch_get_main_queue(), ^{ DMBarSizeProudLockInit(); });
    else DMLog(@"[barsize] the Lock Screen's padlock: no SBUIProudLockIconView here (no Face ID) -- nothing to move");
}
static void DMBarSizeGrabberInit(void) {   // (CoverSheet's class may load after us: looked for once a second, up to 30 s, as LockStatusBar.x does)
    static int tries = 0;
    Class c = objc_getClass("CSTeachableMomentsContainerView");
    if (c) {
        if (DMBarSizeOwns(c, NO, "_grabberCenterForContainerBounds:grabberTop:grabberTopIsRelative:grabberSize:isSpaceConstrained:", "{CGPoint=dd}84@0:8{CGRect={CGPoint=dd}{CGSize=dd}}16d48B56{CGSize=dd}60o^B76")) {
            %init(MenuBarSizeGrabber, CSTeachableMomentsContainerView = c);
            DMLog(@"[barsize] the Lock Screen's Control Center grabber follows the bar's height");
        } else DMLog(@"[barsize] the Lock Screen's Control Center grabber: its layout is not as read -- left where iOS puts it");
        return;
    }
    if (++tries < 30) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), dispatch_get_main_queue(), ^{ DMBarSizeGrabberInit(); });
    else DMLog(@"[barsize] the Lock Screen's Control Center grabber: no CSTeachableMomentsContainerView here -- left where iOS puts it");
}
// (a scene made a window, or full screen, after its request: DMBarSizeSceneFrameSet. 16: FBSMutableSceneSettings's own -setFrame:, there from the start;
//  17+: FBSSceneSettings's, which FrontBoardServices adds to the class when the first scene settings object is made -- its 24 own methods become 46
//  then, -setFrame: among them (17.5.1 and 18.5, read in a process of our own) --, after SpringBoard's start (~2.5 s in on 17.5.1): not there at %ctor.
//  Every scene request carries such an object, so the request hook (MenuBarSizeScenes) looks again before it runs one, until the setter is hooked: a
//  frame set after a scene's request is caught however long the start took. Looked for at the start and at requests only, never on a timer.)
static BOOL gDMBarSizeScenesOn = NO;   // (MenuBarSizeScenes went on: requests will look for the setter)
static void DMBarSizeSceneFramesInit(BOOL atRequest) {
    if (gDMBarSizeFramesHooked) return;
    const char *t = "v48@0:8{CGRect={CGPoint=dd}{CGSize=dd}}16";
    Class frames = objc_getClass("FBSMutableSceneSettings");
    if (!DMBarSizeOwns(frames, NO, "setFrame:", t)) frames = objc_getClass("FBSSceneSettings");   // (17+: the base class's own setter)
    if (DMBarSizeOwns(frames, NO, "setFrame:", t)) {
        %init(MenuBarSizeSceneFrames, FBSMutableSceneSettings = frames);
        gDMBarSizeFramesHooked = 1;
        DMLog([NSString stringWithFormat:@"[barsize] a scene's frame set later moves it to iOS's own status bar height or the size's too (-[%@ setFrame:], %@)", NSStringFromClass(frames),
               atRequest ? @"at the first scene request" : @"at the start"]);
        return;
    }
    if (!atRequest) {
        DMLog(gDMBarSizeScenesOn ? @"[barsize] a scene's frame set later: -setFrame: not set up yet -- hooked at the first scene request"
                                 : @"[barsize] a scene's frame set later: -setFrame: not set up yet and no scene request hook -- left to the requests");
        return;
    }
    gDMBarSizeFramesHooked = -1;
    DMLog(@"[barsize] a scene's frame set later: no -setFrame: of FBSMutableSceneSettings / FBSSceneSettings as read at the first scene request -- left to the requests");
}
static BOOL DMBarSizeOwns(Class c, BOOL classMethod, const char *name, const char *types) {   // c itself (not a superclass) has the method, with these types
    if (!c) return NO;
    unsigned n = 0; BOOL ok = NO;
    Method *ms = class_copyMethodList(classMethod ? object_getClass((id)c) : c, &n);
    SEL s = sel_registerName(name);
    for (unsigned i = 0; i < n && !ok; i++) if (method_getName(ms[i]) == s) ok = !strcmp(method_getTypeEncoding(ms[i]) ?: "", types);
    free(ms);
    return ok;
}
static int DMBarSizeStored(void) {   // Settings > Status Bar > Menu Bar Size, as stored (MenuBarSize.h: a number; the crash guard's false and anything else, Small)
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR(kMSBDMenuBarSizeKey), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    double d = 0.0; int isNumber = 0;
    if (v) { if (CFGetTypeID(v) == CFNumberGetTypeID()) isNumber = CFNumberGetValue((CFNumberRef)v, kCFNumberDoubleType, &d); CFRelease(v); }
    return MSBDMenuBarSizeFrom(isNumber, d);
}
// 1.8.7: is any remembered display's own Menu Bar Size above Small (the displays domain read once; its master switch off: none)?
static BOOL DMBarSizeDisplaysAboveSmall(void) {
    CFStringRef dom = CFSTR(MSBD_DISP_DOMAIN);
    CFPreferencesSynchronize(dom, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);   // (Settings writes it from its own process: the domain as it is now)
    NSDictionary *all = CFBridgingRelease(CFPreferencesCopyMultiple(NULL, dom, kCFPreferencesCurrentUser, kCFPreferencesAnyHost));
    if (![all isKindOfClass:[NSDictionary class]]) return NO;
    id master = all[@MSBD_DISP_MASTER_KEY];
    if ([master isKindOfClass:[NSNumber class]] && ![master boolValue]) return NO;
    for (NSString *flat in all) {
        if (![flat isKindOfClass:[NSString class]] || !MSBDDispFlatIs(flat.UTF8String, "msb", kMSBDMenuBarSizeKey)) continue;
        id v = all[flat];
        BOOL number = [v isKindOfClass:[NSNumber class]] && CFGetTypeID((__bridge CFTypeRef)v) != CFBooleanGetTypeID();   // (a switch's value is no size: the rule refuses it)
        if (MSBDMenuBarSizeFrom(number, number ? [v doubleValue] : 0.0) != MSBDMenuBarSmall) return YES;
    }
    return NO;
}
// 1.8.7: a TV's Menu Bar Size, taken when it connects -- at the first ask after it (its bar is made then) -- and held until it goes
// (MenuBarSize.h MSBDMenuBarTVSizeAtConnect): its own (msb menuBarSize in the displays domain, read as the iPad's stored value is), else the iPad's in
// force. Forgotten on every connect and disconnect (DMBarSizeInstall). No display connected: the iPad's, not taken.
static int gDMTVBarSize = -1;
MSBD_MENU_BAR_SHARED NSString *DMTVBarDisplayKey(void) {   // (the connected external display: iPadOS drives one at a time)
    for (UIScreen *s in DMDispScreens()) { NSString *k = DMDispKeyOfScreen(s); if (k) return k; }
    return nil;
}
MSBD_MENU_BAR_SHARED int DMTVBarSizeNow(void) {
    if (gDMTVBarSize >= 0) return gDMTVBarSize;
    if (!gDMBarHooksIn) return MSBDMenuBarSmall;   // (nothing hooked: iOS's own bar; a hook-in later takes a connected TV as Small, DMBarSizeInstall)
    if (![NSThread isMainThread]) return gDMBarSize;
    NSString *key = DMTVBarDisplayKey();
    if (!key) return gDMBarSize;
    DMDispReload();   // (the displays domain as it is now: its cache may not be there yet this early after the start)
    // (its own only as the rule takes it: a number 0-2; a switch, a text or a number out of range reads as not set -- the iPad's, logged once by the layer)
    double n = DMDispNumForKey(key, "msb", kMSBDMenuBarSizeKey, -1.0, 0.0, 2.0);
    BOOL hasOwn = n >= 0.0;
    int own = MSBDMenuBarSizeFrom(hasOwn, n);
    gDMTVBarSize = MSBDMenuBarTVSizeAtConnect(1, hasOwn, own, gDMBarSize);
    DM_FEATURE_MARK("menubar-size-tv");
    DMLog([NSString stringWithFormat:@"[barsize] %@: Menu Bar Size %@ (%@), held until it disconnects", key, gDMTVBarSize == MSBDMenuBarLarge ? @"Large" : gDMTVBarSize == MSBDMenuBarMedium ? @"Medium" : @"Small",
           hasOwn ? @"its own" : @"the iPad's"]);
    return gDMTVBarSize;
}
// Before SpringBoard makes its first bar (%ctor): the stored size, and iOS's providers hooked when it or any display's own size is not Small (1.8.7).
// Read once: a change of the iPad's applies after a respring. With nothing hooked, a display's size first set above Small hooks them at that moment
// (its post of the displays domain), for that display's next connect.
static void DMBarSizeInstall(int want, BOOL late);
static void DMBarSizeInit(void) {
    int want = DMBarSizeStored();
    BOOL displays = DMBarSizeDisplaysAboveSmall();
    if (!MSBDMenuBarHooksWanted(want, displays)) {
        DMLog(@"[barsize] Menu Bar Size: Small, no display's own above it (iOS's bar as it is, nothing hooked)");
        static int token;
        notify_register_dispatch(MSBD_DISP_NOTIFY, &token, dispatch_get_main_queue(), ^(int t) {
            if (gDMBarHooksIn || !DMBarSizeDisplaysAboveSmall()) return;
            DMBarSizeInstall(MSBDMenuBarSmall, YES);   // (the iPad's in force stays Small until a respring)
            notify_cancel(t);
        });
        return;
    }
    DMBarSizeInstall(want, NO);
}
static void DMBarSizeInstall(int want, BOOL late) {
    if (gDMBarHooksIn) return;
    NSString *name = want == MSBDMenuBarLarge ? @"Large" : want == MSBDMenuBarMedium ? @"Medium" : @"Small (a display's own above it)";
    if (late && DMTVBarDisplayKey()) gDMTVBarSize = MSBDMenuBarSmall;   // (a TV connected now has a bar made with nothing hooked: Small until it goes)
    gDMBarSize = want;   // (before the hooks go on: they act from their first call)
    gDMBarHooksIn = YES;
    BOOL stui = DMSBUseSTUI(), went[2] = { NO, NO }, clock[2] = { NO, NO };
    const char *const names[2][2] = { { "_UIStatusBarVisualProvider_Pad", "_UIStatusBarVisualProvider_RoundedPad" }, { "STUIStatusBarVisualProvider_Pad", "STUIStatusBarVisualProvider_RoundedPad" } };
    for (int f = 0; f < 2; f++) {
        if (f == 1 && !stui) continue;   // (SystemStatusUI's bars: iPadOS 17+, DMSBUseSTUI)
        Class pad = objc_getClass(names[f][0]), rounded = objc_getClass(names[f][1]);
        BOOL all = pad && rounded && [rounded isSubclassOfClass:pad]
            && DMBarSizeOwns(pad, YES, "height", "d16@0:8") && DMBarSizeOwns(pad, YES, "baselineOffset", "d16@0:8")
            && DMBarSizeOwns(rounded, YES, "height", "d16@0:8") && DMBarSizeOwns(rounded, YES, "baselineOffset", "d16@0:8")
            && DMBarSizeOwns(pad, NO, "normalFont", "@16@0:8") && DMBarSizeOwns(pad, NO, "styleAttributesForStyle:", "@24@0:8q16");
        if (!all) { DMLog([NSString stringWithFormat:@"[barsize] %s / %s are not as read: not hooked", names[f][0], names[f][1]]); continue; }
        if (f == 0) %init(MenuBarSizeUIKit, _UIStatusBarVisualProvider_Pad = pad, _UIStatusBarVisualProvider_RoundedPad = rounded);
        else %init(MenuBarSizeSTUI, STUIStatusBarVisualProvider_Pad = pad, STUIStatusBarVisualProvider_RoundedPad = rounded);
        went[f] = YES;
        gDMBarSizedPad[f] = pad;
        Class ext = objc_getClass(f == 0 ? "_UIStatusBarVisualProvider_ExternalPad" : "STUIStatusBarVisualProvider_ExternalPad");   // (a TV's: S6)
        gDMBarExternalPad[f] = ext && [ext isSubclassOfClass:pad] ? ext : Nil;
        if (DMBarSizeOwns(pad, NO, "clockFont", "@16@0:8")) {   // (the time's own font, where the provider has one: 17's headers; 15.6.1 read only -normalFont)
            if (f == 0) %init(MenuBarSizeUIKitClock, _UIStatusBarVisualProvider_Pad = pad);
            else %init(MenuBarSizeSTUIClock, STUIStatusBarVisualProvider_Pad = pad);
            clock[f] = YES;
        }
    }
    if (!(stui ? went[1] : went[0])) {
        gDMBarSize = MSBDMenuBarSmall;   // (SpringBoard's own bars could not take it: Small, ours included -- anything hooked above stays inert)
        gDMBarHooksIn = NO;
        gDMBarSizedPad[0] = gDMBarSizedPad[1] = Nil;
        gDMBarExternalPad[0] = gDMBarExternalPad[1] = Nil;
        DMLog([NSString stringWithFormat:@"[barsize] Menu Bar Size %@ NOT in force: iOS's %@ providers are not as read -- the bar stays Small", name, stui ? @"SystemStatusUI" : @"UIKit"]);
        return;
    }
    DM_FEATURE_MARK("menubar-size");
    DMLog([NSString stringWithFormat:@"[barsize] Menu Bar Size %@%@: iOS's bar %.0f pt, its text and icons x %.3f, baseline %.0f (UIKit's providers %@%@%@; a TV's provider %@)", name,
           late ? @" (hooked now: a display's own size was set above Small)" : @"", MSBDMenuBarSizeHeight(want, 24.0), MSBDMenuBarSizeScale(want), MSBDMenuBarSizeBaseline(want, 16.0),
           went[0] ? @"hooked" : @"NOT hooked", clock[0] ? @" with the clock font" : @"",
           stui ? [NSString stringWithFormat:@"; SystemStatusUI's %@%@", went[1] ? @"hooked" : @"NOT hooked", clock[1] ? @" with the clock font" : @""] : @"",
           gDMBarExternalPad[stui ? 1 : 0] ? NSStringFromClass(gDMBarExternalPad[stui ? 1 : 0]) : @"NOT found (a TV's bar then takes the iPad's size)"]);
    // (a TV's size is taken anew when a display connects or goes: iOS makes its bar then)
    for (NSString *n in @[UIScreenDidConnectNotification, UIScreenDidDisconnectNotification])
        [[NSNotificationCenter defaultCenter] addObserverForName:n object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *note) {
            if (gDMTVBarSize >= 0) DMLog([NSString stringWithFormat:@"[barsize] %@: a TV's Menu Bar Size taken again at its next bar", note.name]);
            gDMTVBarSize = -1;
        }];
    DMBarSizeBatteryInit(stui);   // (iOS's battery at the size: its measures come from a size category, not the icon scale)
    Class handle = objc_getClass("SBDeviceApplicationSceneHandle");   // (windows keep iOS's own status bar height: DMBarSizeSceneIsWindow)
    if (DMBarSizeOwns(handle, NO, "_modifyApplicationSceneSettings:fromRequestContext:entity:", "v40@0:8@16@24@32")) {
        %init(MenuBarSizeScenes, SBDeviceApplicationSceneHandle = handle);
        gDMBarSizeScenesOn = YES;
        DMLog(@"[barsize] windows' scenes keep iOS's own status bar height; scenes under the bar take the size's");
    } else DMLog(@"[barsize] windows' scenes NOT kept at iOS's own status bar height: -_modifyApplicationSceneSettings:fromRequestContext:entity: is not as read");
    DMBarSizeSceneFramesInit(NO);
    DMBarSizeGrabberInit();
    DMBarSizeProudLockInit();
    Class sbmc = objc_getClass("UIStatusBarManager");   // (a TV's bar at the TV's own size: the height its scene's manager answers, R6)
    if (DMBarSizeOwns(sbmc, NO, "defaultStatusBarHeight", "d16@0:8") && DMBarSizeOwns(sbmc, NO, "defaultStatusBarHeightInOrientation:", "d24@0:8q16")) {
        %init(MenuBarSizeManager, UIStatusBarManager = sbmc);
        DMLog(@"[barsize] a TV's status bar takes the TV's own size (its scene's status bar manager hooked)");
    } else DMLog(@"[barsize] a TV's status bar: UIStatusBarManager's height methods are not as read -- it keeps the iPad's provider's height");
    Class svc = objc_getClass("SBDeviceApplicationSceneViewController");   // (... and the bar over a full-screen app on a TV, R6 8.2)
    if (DMBarSizeOwns(svc, NO, "_layoutStatusBar", "v16@0:8")) {
        %init(MenuBarSizeSceneBar, SBDeviceApplicationSceneViewController = svc);
        DMLog(@"[barsize] the bar over a full-screen app on a TV takes the TV's own size");
    } else DMLog(@"[barsize] the bar over a full-screen app on a TV: -[SBDeviceApplicationSceneViewController _layoutStatusBar] is not as read -- it keeps the iPad's provider's height");
}
// 1.7.2 item 9: windows placed before 1.7.1 on a Home-button iPad kept the 24 pt bar's top and showed a 4 pt band of wallpaper under the 20 pt bar
// until they were moved (17.5, KT's Clock window). They are re-fitted ONCE (common/MenuBarHeight.h MSBDMenuBarRefitTop), each set of windows by the
// engine that brings it back, and the pref windowTopRefit remembers it: bit 1 the saved windows of Aerial / Zetsu / MilkyWay4 (DMRestoreStep), bit 2
// Stage Manager's stages (DMSMRefitOldTopTick). A window moved there by the user afterwards is the user's place. Only once the bar is known and is
// shorter than 24 pt: Face ID iPads never had the band.
static int gDMRefitTopDone = -1;   // (the pref's bits, read once)
static BOOL DMRefitTopWanted(int part) {
    if (!(gDMMenuBarH > 0) || gDMMenuBarH >= kMSBDMenuBarDefault - 0.25) return NO;
    if (gDMRefitTopDone < 0) {
        int done = 0;
        CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("windowTopRefit"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        if (v) { if (CFGetTypeID(v) == CFNumberGetTypeID()) CFNumberGetValue((CFNumberRef)v, kCFNumberIntType, &done); CFRelease(v); }
        gDMRefitTopDone = done;
    }
    return !(gDMRefitTopDone & part);
}
static void DMRefitTopDone(int part) {
    if (!DMRefitTopWanted(part)) return;
    gDMRefitTopDone |= part;
    int done = gDMRefitTopDone;
    CFNumberRef n = CFNumberCreate(NULL, kCFNumberIntType, &done);
    CFPreferencesSetValue(CFSTR("windowTopRefit"), n, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFRelease(n);
    DMLog([NSString stringWithFormat:@"[menubar] windows placed with the 24 pt bar's top: %@ re-fitted (once)", part == 2 ? @"Stage Manager's" : @"the saved windows'"]);
}
#include "../common/BarAutoHide.h"   // (1.8.7 row 14: Automatically Hide and Show the Menu Bar per display, plain C, Mac-tested)
// (tiles and the window clamps of every engine -- our Stage Manager engine's desktop and stage top too, 1.8.8.4: right under the menu bar -- 24 on a
//  24 pt bar --, or the top edge while it hides itself: BarAutoHide.h MSBDBarAHWindowTop)
static CGFloat DMTopLimit(void) { return MSBDBarAHWindowTop(MSBDMenuBarTopLimit(DMMenuBarHeight()), DMAutoHideLayout()); }
MSBD_MENU_BAR_SHARED BOOL gSBHidden = NO;                    // the bar is hidden right now (the iPad's: 1.8.7, another display's is gDMTVBarAH)
// 1.8.7 row 14: the connected TV's own auto-hide state (iPadOS drives one external display at a time) -- on while its own setting (the iPad's until changed
// for it) is on and a pointer is attached; its bar copies only; no window moves (Stage Manager's top keeps the bar's room). DMAutoHideTVTick, below.
MSBD_MENU_BAR_SHARED MSBDBarAHState gDMTVBarAH;
MSBD_MENU_BAR_SHARED NSString *gDMTVBarAHKey;   // (the display that state is for: another display, or none, starts it afresh)
MSBD_MENU_BAR_SHARED BOOL gDMTVStripIn = NO;    // (the pointer is on the TV's top-edge strip)
MSBD_MENU_BAR_SHARED BOOL DMAutoHidePointerOnTV(void) { return gDMTVStripIn || gDMTVBarAH.pointerIn; }   // (on a TV's bar or strip: the iPad's zone is not read, MSBDBarAHIPadZone)
MSBD_MENU_BAR_SHARED void DMAutoHideTVPointer(BOOL inside, CGPoint at, CGSize bar);
MSBD_MENU_BAR_SHARED BOOL gSBPointerInBar = NO;              // the pointer is over the bar (hover)
MSBD_MENU_BAR_SHARED CFTimeInterval gSBLastExit = 0, gSBRevealedAt = 0, gSBTurnAt = -10;
MSBD_MENU_BAR_SHARED const void *kSBShiftKey = &kSBShiftKey, *kSBHoverKey = &kSBHoverKey, *kSBShiftTyKey = &kSBShiftTyKey, *kSBShiftFrameKey = &kSBShiftFrameKey;   // (shift: how far we moved it; ty: the transform we left)
// Each status bar copy's UIStatusBar_Modern. Hidden, its CONTENT is moved up with the layer's sublayerTransform: SpringBoard and our own layout keep
// setting the bar views' frames (a view transform was undone at once: seen), but nothing touches a sublayer transform. UIKit's hit-testing ignores it,
// so a hidden bar also stops taking touches (userInteractionEnabled off) -- a tap at the top edge then reaches what is below.
// (1.8.7 row 14: by display -- 0 the iPad's own copies, 1 another display's, 2 all. The iPad's machine moves only the iPad's.)
MSBD_MENU_BAR_SHARED NSArray<UIView *> *DMStatusBarsToMoveOn(int which) {
    NSMutableArray *out = [NSMutableArray array];
    for (UIView *fg in gCopies.allObjects) {
        UIView *modern = fg.superview.superview;
        if (!modern || !([NSStringFromClass([modern class]) hasPrefix:@"UIStatusBar"] || (DMSBUseSTUI() && DMSBIs(NSStringFromClass([modern class]), "UIStatusBar_Modern")))) modern = fg.superview;
        if (!modern || !modern.window || [out containsObject:modern]) continue;
        BOOL other = DMExternalScreenOf(modern) != nil;
        if ((which == 0 && other) || (which == 1 && !other)) continue;
        [out addObject:modern];
    }
    return out;
}
MSBD_MENU_BAR_SHARED NSArray<UIView *> *DMStatusBarsToMove(void) { return DMStatusBarsToMoveOn(0); }
MSBD_MENU_BAR_SHARED void DMStatusBarApplyOffset(UIView *b, CGFloat dy, BOOL animated) {
    CATransform3D want = CATransform3DMakeTranslation(0, dy, 0);
    if (CATransform3DEqualToTransform(b.layer.sublayerTransform, want)) return;
    if (animated) {
        CABasicAnimation *a = [CABasicAnimation animationWithKeyPath:@"sublayerTransform"];
        a.fromValue = [NSValue valueWithCATransform3D:(b.layer.presentationLayer ?: b.layer).sublayerTransform];
        a.toValue = [NSValue valueWithCATransform3D:want];
        a.duration = 0.25; a.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
        [b.layer addAnimation:a forKey:@"msbAutoHide"];
    }
    [CATransaction begin]; [CATransaction setDisableActions:YES]; b.layer.sublayerTransform = want; [CATransaction commit];
    b.userInteractionEnabled = dy == 0;
}
@implementation DMStatusBarHover
+ (instancetype)shared { static DMStatusBarHover *h; static dispatch_once_t once; dispatch_once(&once, ^{ h = [DMStatusBarHover new]; }); return h; }
- (void)hover:(UIHoverGestureRecognizer *)g {
    BOOL inside = g.state == UIGestureRecognizerStateBegan || g.state == UIGestureRecognizerStateChanged;
    if (DMExternalScreenOf(g.view)) { DMAutoHideTVPointer(inside, [g locationInView:g.view], g.view.bounds.size); return; }   // (1.8.7 row 14: a TV's copy -- that display's state)
    if (inside != gSBPointerInBar) { gSBPointerInBar = inside; if (!inside) gSBLastExit = CACurrentMediaTime(); }
    DMPtrHoverSeen(g, NO);   // (1.8.7: the iPad's own place, PointerRegion.h -- its region in backboardd's space while another display shares the pointer)
}
@end
// The iPad's top-edge strip (DMAutoHideTouchStrip) while the bar is hidden: a hover on it is the pointer at the iPad's own top edge (1.8.7, PointerRegion.h:
// with another display above, its region is learned from it, and until then it brings the bar itself, as the TV's strip does).
@implementation DMPtrStripHover
- (void)hover:(UIHoverGestureRecognizer *)g { DMPtrHoverSeen(g, NO); }
@end
// A window moved down with the bar keeps our translation only while nobody else moves it. When a drag or resize of it starts (the pointer or a finger
// moves on its title bar or handle -- SpringBoard only ever sees those touches, the app's own content goes to the app), the translation is turned
// into a real position first (same place on screen), so the engine's drag works on a plain frame; that window then stays where it was put.
MSBD_MENU_BAR_SHARED const void *kSBBakeKey = &kSBBakeKey;
MSBD_MENU_BAR_SHARED void DMAutoHideSetTitleShift(UIView *st, CGFloat want, BOOL animated);
MSBD_MENU_BAR_SHARED void DMAutoHideDropBakeRecognizer(UIView *st) {
    UIGestureRecognizer *r = objc_getAssociatedObject(st, kSBBakeKey);
    if (!r) return;
    objc_setAssociatedObject(st, kSBBakeKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    dispatch_async(dispatch_get_main_queue(), ^{ [r.view removeGestureRecognizer:r]; });   // (not from inside its own touch handling)
}
static void DMAutoHideBake(UIView *st, NSString *why) {
    DMAutoHideDropBakeRecognizer(st);
    CGFloat tshift = DMAutoHideTitleShiftOf(st);
    if (tshift > 0) {   // step 2: the window moves down to its slid title bar (under the finger), which goes back into it
        DMAutoHideSetTitleShift(st, 0, NO);
        [UIView performWithoutAnimation:^{ st.center = CGPointMake(st.center.x, st.center.y + tshift); }];
        NSArray *zs = objc_getAssociatedObject(st, kZetsuBarStartKey);   // (our Zetsu title-bar drag already started: it goes on from the moved window)
        if (zs.count == 2) objc_setAssociatedObject(st, kZetsuBarStartKey, @[[NSValue valueWithCGRect:CGRectOffset([zs[0] CGRectValue], 0, tshift)], zs[1]], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        DMLog([NSString stringWithFormat:@"[autohide] %@: moved down to its title bar (%@)", DMStageBundle(st), why]);
        return;
    }
    CGFloat shift = [objc_getAssociatedObject(st, kSBShiftKey) doubleValue];
    if (shift == 0) return;
    objc_setAssociatedObject(st, kSBShiftKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(st, kSBShiftTyKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(st, kSBShiftFrameKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (fabs(st.transform.ty) < 0.5) return;   // (already gone: its engine reset the transform)
    [st.layer removeAnimationForKey:@"transform"];
    [UIView performWithoutAnimation:^{
        st.transform = CGAffineTransformTranslate(st.transform, 0, -shift);
        st.center = CGPointMake(st.center.x, st.center.y + shift);
    }];
    DMLog([NSString stringWithFormat:@"[autohide] %@: the status bar's move made its own (%@)", DMStageBundle(st), why]);
}
MSBD_MENU_BAR_SHARED void DMAutoHideUnshift(UIView *st) {   // (before something places the window afresh: the translation just goes)
    DMAutoHideDropBakeRecognizer(st);
    CGFloat shift = [objc_getAssociatedObject(st, kSBShiftKey) doubleValue];
    if (shift == 0) return;
    objc_setAssociatedObject(st, kSBShiftKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(st, kSBShiftTyKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(st, kSBShiftFrameKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (fabs(st.transform.ty - shift) > 0.5 && fabs(st.transform.ty) < 0.5) return;   // (already gone: the engine reset it)
    [UIView performWithoutAnimation:^{ st.transform = CGAffineTransformTranslate(st.transform, 0, -shift); }];
}
// B107: a press rests on a window the shown bar moved down, or on a title bar slid down with it (Aerial's, Zetsu's and MilkyWay4's here, our Stage Manager
// engine's its own): the bar stays until it is let go or its drag begins, which takes the move over (DMAutoHideBake, DMAutoHideSMBake). It hid 0.7 s
// after the pointer left it, button held or not: the title bar slid away from under the pointer and the drag carried the window the bar's height off.
MSBD_MENU_BAR_SHARED BOOL DMAutoHidePressHolds(void) {
    for (UIView *st in DMAerialStages()) {
        DMShiftBakeRecognizer *r = objc_getAssociatedObject(st, kSBBakeKey);
        UITouch *t = r.down;
        if (t && t.phase != UITouchPhaseEnded && t.phase != UITouchPhaseCancelled) return YES;
    }
    return DMAutoHideSMPressHolds();
}
@implementation DMShiftBakeRecognizer
- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event { self.down = touches.anyObject; self.start = [touches.anyObject locationInView:nil]; }
- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    CGPoint p = [touches.anyObject locationInView:nil];
    if (hypot(p.x - self.start.x, p.y - self.start.y) < 2.0) return;
    if (self.view) DMAutoHideBake(self.view, @"a drag or resize started");
    self.state = UIGestureRecognizerStateFailed;
}
- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event { self.state = UIGestureRecognizerStateFailed; }
- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event { self.state = UIGestureRecognizerStateFailed; }
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)a shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)b { return YES; }
@end
// ===== end menu bar module sections =====
MSBD_INTERNAL id MSBDMenu_DMBarSizeAerialWindowSettings(id scene, id settings) { return DMBarSizeAerialWindowSettings(scene, settings); }
#if DEBUG
MSBD_INTERNAL double MSBDMenu_DMBarSizeBatteryScale(id battery) { return DMBarSizeBatteryScale(battery); }
#endif
MSBD_INTERNAL void MSBDMenu_DMBarSizeInit(void) { DMBarSizeInit(); }
#if DEBUG
MSBD_INTERNAL id MSBDMenu_DMBarSizeObjectOf(id o, const char *name) { return DMBarSizeObjectOf(o, name); }
#endif
#if MSBD_BATT_CHARGE
MSBD_INTERNAL void MSBDMenu_DMBattHoldHookInit(void) { DMBattHoldHookInit(); }
#endif
MSBD_INTERNAL void MSBDMenu_DMRefitTopDone(int part) { DMRefitTopDone(part); }
MSBD_INTERNAL BOOL MSBDMenu_DMRefitTopWanted(int part) { return DMRefitTopWanted(part); }
MSBD_INTERNAL int MSBDMenu_DMTVBarSizeNow(void) { return DMTVBarSizeNow(); }
MSBD_INTERNAL CGFloat MSBDMenu_DMTopLimit(void) { return DMTopLimit(); }
