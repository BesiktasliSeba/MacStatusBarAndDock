// FEATURE: desktop-notes
// MSBDDesktopNotes.m -- Desktop Icons, Volumes, Sticky Notes, Desktop Picture, and Fix View to First Page (Wave 1 Batch A, M12).
// Extracted from DesktopCorner.h, DesktopVolumes.h, Desktop.h, DesktopNotes.h, DesktopWallpaper.h, and LockFirstPage.h
// (with pure C11 / Foundation rules DesktopPlace.h, DesktopNames.h, DesktopHold.h, DesktopRename.h in ../common/).
// Linked into MacStatusBarCore.dylib via statusbar/Makefile; initialized from StatusBar.x's single central %ctor.

#import "MSBDDesktopNotes.h"
#import <ImageIO/ImageIO.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/message.h>
#import <objc/runtime.h>
#include <ctype.h>
#include <dlfcn.h>
#include <errno.h>
#include <fcntl.h>
#include <math.h>
#include <notify.h>
#include <stdarg.h>
#include <sys/mount.h>
#include <sys/param.h>
#include <sys/stat.h>
#include <sys/xattr.h>
#include <time.h>
#include <unistd.h>

#if __has_include(<substrate.h>)
#include <substrate.h>
#else
extern void MSHookMessageEx(Class _class, SEL message, IMP hook, IMP *old);
#endif

// DMLog / DMTestFlag: MSBDCoreInternal.h's, as StatusBar.x (debug: the debug log and the /tmp test flags; release: never evaluated / 0) (87: one definition for every module)

#include "../common/OneHand.h"
#include "../common/AXText.h"
#include "../common/Composing.h"   // (an input method's own keys)
#include "../common/CommandKey.h"   // (which key a Command letter means in the layout in use, 770)
#include "../common/ShownWords.h"   // (our names as shown, apart from the keys)
#include "../common/BarBackground.h"
#include "../common/CrashGuard.h"
#include "../common/CrashStep.h"
#include "../common/DesktopAppCorner.h"
#include "../common/DesktopArrows.h"
#include "../common/DesktopCheck.h"
#include "../common/DesktopHold.h"
#include "../common/DesktopIconSize.h"
#include "../common/DesktopNames.h"
#include "../common/DesktopPlace.h"
#include "../common/DesktopRename.h"
#include "../common/DesktopSettle.h"
#include "../common/DesktopVolumes.h"
#include "../common/DesktopWallpaper.h"
#include "../common/DockSide.h"
#include "../common/FocusLock.h"
#include "../common/GuidedAccess.h"
#include "../common/IconTheme.h"
#include "../common/LockFirstPageRule.h"
#include "../common/PixelGrid.h"
#include "../common/PreviewStep.h"
#include "../common/SmoothDrag.h"
#include "../common/StickyNotes.h"
#include "../common/TVDesktopRule.h"   // (which desktop shows an icon or a note, with an external display: plain C, tools/test-tvdesktop.sh)
#include "KeyboardDock.h"

#ifndef DM_FEATURE_MARK
#define DM_FEATURE_MARK(name) do { static const char *const dmFeatureMark = "msbd-feature:" name; __asm__ volatile("" :: "r"(dmFeatureMark)); } while (0)
#endif

#ifndef MSB
#define MSB(x) x
#endif

// (Finder.h's own constant, through its bridge: the desktop place attribute the icons carry to the Trash is one name in both TUs)
#define kFinderDesktopPlaceAttr (MSBDCoreDeskFinderDesktopPlaceAttr())

#ifndef kFinderTrash
#define kFinderTrash (@"/var/mobile/.Trash")
#endif

// ---- Local macro aliases to MSBDCore* / MSBDCoreDesk* bridges (emits 0 duplicate _DM* symbols in .dSYM) ----
#define gDMInCtor (MSBDIsInCtor())
#if DEBUG   // (as StatusBar.x: the /tmp/msb-ctorskip bisect switch exists in debug builds only)
#define DMCtorSkip MSBDCtorSkip
#else
#define DMCtorSkip(step) 0
#endif
#define DMCall MSBDCall
#define DMSBManager MSBDSBManager
#define DMNativeDesktop MSBDNativeDesktop
#define gNativeLayer (MSBDNativeLayerWindow())
#define gNativeWindows (MSBDCoreNativeWindows())
#if MSBD_EXT15
MSBD_INTERNAL NSArray<DMNativeWindow *> *MSBDNativeWindowsEverywhere(void);   // (MSBDNativeWindowFinder.m: with the ones on an external display)
#define gNativeWindowsEverywhere (MSBDNativeWindowsEverywhere())
#else
#define gNativeWindowsEverywhere gNativeWindows
#endif
#define gNativeActive (MSBDCoreNativeActiveWindow())
#define gFinderOn (MSBDCoreIsFinderOn())
#define gOverlay (MSBDCoreOverlayView())
#define DMAllWindows MSBDCoreAllWindows
#define DMActiveApp MSBDCoreActiveApp
#define DMFullScreenAppInFront MSBDCoreFullScreenAppInFront
#define DMSwitcherVisible MSBDCoreSwitcherVisible
#define DMMenuHost MSBDCoreMenuHost
#define DMCloseThen MSBDCoreCloseThen
#define DMCloseOverlay MSBDCoreCloseOverlay
#define DMPresentMenu MSBDCorePresentMenu
#define DMTitleTapWithMenuOpen MSBDCoreTitleTapWithMenuOpen
#define DMSMEngine MSBDCoreSMEngine
#define DMStageMinimized MSBDCoreStageMinimized
#define DMFinderOnMyIPad MSBDCoreFinderOnMyIPad
#define DMFinderOpen MSBDCoreFinderOpen
#define DMFinderNorm MSBDCoreFinderNorm

#define DMAerialStages MSBDCoreDeskAerialStages
#define DMAnyContextMenuVC MSBDCoreDeskAnyContextMenuVC
#define DMBarWindowTextOn MSBDCoreDeskBarWindowTextOn
#define DMCCPanelLeavesDesktop MSBDCoreDeskCCPanelLeavesDesktop
#define DMCollectClassNames MSBDCoreDeskCollectClassNames
#define DMControlCenterActive MSBDCoreDeskControlCenterActive
#define DMCoverSheetShown MSBDCoreDeskCoverSheetShown
#define DMDockSideNow MSBDCoreDeskDockSideNow
#define DMExternalScreenOf MSBDCoreDeskExternalScreenOf
#define DMFocusLock18OK MSBDCoreDeskFocusLock18OK
#define DMHardwareKeyboardAttached MSBDCoreDeskHardwareKeyboardAttached
#define DMIsZetsuWindow MSBDCoreDeskIsZetsuWindow
#define DMKeyboardFocusController MSBDCoreDeskKeyboardFocusController
#define DMKeyboardHostIsContainer MSBDCoreDeskKeyboardHostIsContainer
#define DMMakeResizeGrip MSBDCoreDeskMakeResizeGrip
#define DMResizeGripColor MSBDCoreDeskResizeGripColor
#define DMNewOS MSBDCoreDeskNewOS
#define DMProxyForBundle MSBDCoreDeskProxyForBundle
#define DMSBTextInputTypingBut MSBDCoreDeskSBTextInputTypingBut
#define DMSMAttrsFullScreen MSBDCoreDeskSMAttrsFullScreen
#define DMSMFrontIsFullScreen MSBDCoreDeskSMFrontIsFullScreen
#define DMSMIdentityOfScreen MSBDCoreDeskSMIdentityOfScreen
#define DMSMOpenWindowFrames MSBDCoreDeskSMOpenWindowFrames
#define DMSMSigOfMethod MSBDCoreDeskSMSigOfMethod
#define DMSMExpect MSBDCoreDeskSMExpect
#define DMSMSigObj MSBDCoreDeskSMSigObj
#define DMSMSigTime MSBDCoreDeskSMSigTime
#define DMSMStageItemsMap MSBDCoreDeskSMStageItemsMap
#define DMSnapInvalidate MSBDCoreDeskSnapInvalidate
#define DMSyncWindowFade MSBDCoreDeskSyncWindowFade
#define DMTopLimit MSBDCoreDeskTopLimit
#define DMWaitForOwnMenus MSBDCoreDeskWaitForOwnMenus
#define gDMWatcherStarted (MSBDCoreDeskWatcherStarted())
#define gHomeMenuOpen (*MSBDCoreDeskHomeMenuOpenPtr())
#define gMenuRotator (MSBDCoreDeskMenuRotator())
#define gEnvMode (MSBDCoreDeskEnvMode())
#define kViewButtonKey (MSBDCoreDeskViewButtonKey())
#define kViewLabelKey (MSBDCoreDeskViewLabelKey())
#define kViewPillKey (MSBDCoreDeskViewPillKey())
#define kMenuWindowLevel (MSBDCoreDeskMenuWindowLevel())


#define DMMSWIsOpen MSBDCoreDeskMSWIsOpen
#define gMSWOn (MSBDCoreDeskMSWOn())
#define DMMSWStockOnce MSBDCoreDeskMSWStockOnce
#define DMMSWOurWallChanged MSBDCoreDeskMSWOurWallChanged
#define DMRStripHomeAreaBeside MSBDCoreDeskRStripHomeAreaBeside
#define DMRStripHomeBandOn MSBDCoreDeskRStripHomeBandOn

#define DMNativeResized MSBDCoreDeskNativeResized
#define DMPointOnOwnKeyboard MSBDCoreDeskPointOnOwnKeyboard
#define DMViewNearlyScreen MSBDCoreDeskViewNearlyScreen
#define DMTextViewEditKey MSBDCoreDeskTextViewEditKey
#define DMDesktopDrawFolder MSBDCoreDeskDrawFolder
#define gNativeFocusLock (MSBDCoreDeskNativeFocusLock())
#define gOwnKeyboardFrame (*MSBDCoreDeskOwnKeyboardFramePtr())

#define DMDriveCanEject MSBDCoreDeskDriveCanEject
#define DMDriveEject MSBDCoreDeskDriveEject
#define DMDriveEjecting MSBDCoreDeskDriveEjecting
#define DMDriveIconStyleStored MSBDCoreDeskDriveIconStyleStored
#define DMDrivePicturesForget MSBDCoreDeskDrivePicturesForget
#define DMDrivePicture MSBDCoreDeskDrivePicture

#define DMFDCopies MSBDCoreDeskFDCopies
#define DMFDDropInto MSBDCoreDeskFDDropInto
#define DMFDFinish MSBDCoreDeskFDFinish
#define DMFDFromFinderWindow MSBDCoreDeskFDFromFinderWindow
#define DMFDPlaceTile MSBDCoreDeskFDPlaceTile
#define DMFDRecMove MSBDCoreDeskFDRecMove
#define gFD (MSBDCoreDeskFDCurrent())

#define DMFinderAliasArrow MSBDCoreDeskFinderAliasArrow
#define DMFinderCanChange MSBDCoreDeskFinderCanChange
#define DMFinderCanWriteInto MSBDCoreDeskFinderCanWriteInto
#define DMFinderDesktopFolder MSBDCoreDeskFinderDesktopFolder
#define DMFinderDragBegin MSBDCoreDeskFinderDragBegin
#define DMFinderDragMove MSBDCoreDeskFinderDragMove
#define DMFinderDragEnd MSBDCoreDeskFinderDragEnd
#define DMFinderDriveInfo MSBDCoreDeskFinderDriveInfo
#define DMFinderDriveKind MSBDCoreDeskFinderDriveKind
#define DMFinderDrives MSBDCoreDeskFinderDrives
#define DMFinderError MSBDCoreDeskFinderError
#define DMFinderFileQueue MSBDCoreDeskFinderFileQueue
#define DMFinderFreeName MSBDCoreDeskFinderFreeName
#define DMFinderIcon MSBDCoreDeskFinderIcon
#define DMFinderIconWithAlias MSBDCoreDeskFinderIconWithAlias
#define DMFinderList MSBDCoreDeskFinderList
#define DMFinderLooseSheet MSBDCoreDeskFinderLooseSheet
#define DMFinderMenuPanel MSBDCoreDeskFinderMenuPanel
#define DMFinderInstallAction MSBDCoreDeskFinderInstallAction
#define DMFinderOpenWithMenu MSBDCoreDeskFinderOpenWithMenu
#define DMFinderCompressRows MSBDCoreDeskFinderCompressRows
#define DMFinderOps MSBDCoreDeskFinderOps
#define DMFinderOrigin MSBDCoreDeskFinderOrigin
#define DMFinderPrepareTrash MSBDCoreDeskFinderPrepareTrash
#define DMFinderPushUndo MSBDCoreDeskFinderPushUndo
#define DMFinderReal MSBDCoreDeskFinderReal
#define DMFinderRefreshFolders MSBDCoreDeskFinderRefreshFolders
#define DMFinderRemove MSBDCoreDeskFinderRemove
#define DMFinderSetDesktopPlace MSBDCoreDeskFinderSetDesktopPlace
#define DMFinderSetOrigin MSBDCoreDeskFinderSetOrigin
#define DMFinderShareApps MSBDCoreDeskFinderShareApps
#define DMFinderShareTo MSBDCoreDeskFinderShareTo
#define DMFinderShowMenuIn MSBDCoreDeskFinderShowMenuIn
#define DMFinderTaken MSBDCoreDeskFinderTaken
#define DMFinderThumb MSBDCoreDeskFinderThumb
#define DMQuickLookOpen MSBDCoreDeskQuickLookOpen
#define DMQuickLookOpenFrom MSBDCoreDeskQuickLookOpenFrom
#define MSBDCrashSkipped MSBDCoreDeskCrashSkipped
#define MSBDDiagEnabled MSBDCoreDeskDiagEnabled
#define MSBDDiagWrite MSBDCoreDeskDiagWrite
#define gCopies (MSBDCoreDeskBarCopiesTable())
#define gAllBarCopies (MSBDCoreDeskAllBarCopiesTable())
#define gFinderAppIconGen (*MSBDCoreDeskFinderAppIconGenPtr())
#define gFinderDesktopPlaceFor (*MSBDCoreDeskFinderPlaceForPtr())
#define gFinderDesktopFoldersChanged (*MSBDCoreDeskFinderFoldersChangedPtr())

// Per-display desktop registry (builtin primary slot gDesktop + external display map)
static DMDesktop *gDesktop;
static NSMutableDictionary<NSString *, DMDesktop *> *gDesktopsByDisplay;

// ==== DesktopCorner (merged from statusbar/DesktopCorner.h) ====
// DesktopCorner.h -- the corners of the desktop's app icons (1.7.9 item 4, KT 2 Nov), included into Desktop.h: Settings > Desktop > App Icon
// Corner Radius (common/DesktopAppCorner.h: the stored fraction, what Settings shows, the reading of a theme's mask -- plain C, Mac-tested).
//  - Never set: the desktop's app icons are as they always were (the app's icon as the Home Screen shows it, an icon theme's included: Finder.h
//    DMFinderIcon). SpringBoard publishes that shape for Settings' slider to start from: an icon theme engine's mask, read from what the engine
//    makes of an opaque square handed to SpringBoard's own app icon chain as an app's own icon (an app icon of our own, common/IconTheme.h: the
//    engine shapes it as every app it has no theme picture for -- SnowBoard: its corner radius, its mask), else iPadOS's own corner for the Home
//    Screen's icon size (SpringBoard's SBIconImageInfo). On iPadOS 18 where the chain is off (the probe did not pass) or an engine shapes the
//    pictures SpringBoard asks IconServices for (FrostBoard 0.0.1~beta5: ISIcon's) rather than an icon of ours, the shape is read from the Home
//    Screen's own app icons as SpringBoard draws them; one that shows iPadOS's own mask means no engine shapes them.
//  - Set: the app's own picture before any mask -- SpringBoard's own app icon for that app (-unmaskedIconImageWithInfo:, which an icon theme
//    engine answers with its theme's picture: SnowBoard 1.5.37 hands back the theme's square PNG as it is, 256 px on iPadOS 15.6.1), else the .app's
//    own icon files -- with the user's corner. Where SpringBoard's picture does not show what the Home Screen shows (SnowBoard themes the live
//    Clock apart: SpringBoard's is Apple's), the Home Screen's own picture, masked as it is. A theme's picture with a painted frame (a tile inside
//    a band the engine's mask cuts away: KT's iOSX) is trimmed to its tile (KT 2 Nov): our square shows only as much of the tile as stays inside
//    the tile's own shape at that corner, so neither the band nor its edge ever shows (common/DesktopAppCorner.h MSBDPaintedTileFind /
//    MSBDTileWindow). Only an engine's pictures are read so (where an engine shapes the app icons: the probe says so, or on iPadOS 18 the Home
//    Screen's own app icons); without an engine, and for the .app's own files, the picture is drawn whole.
// The shape is common/DesktopAppCorner.h's (MSBDDesktopCornerPathCreate): iPadOS's own corner, smoothed into the sides, up to an exact circle --
// KT's SnowBoard mask reads as 0.39 of the side with it, 0.2 to 0.4 px from it at 120 to 240 px.
// A theme engine's refresh (SnowBoard's refreshComplete) reads the shape again and draws the desktop's app icons again, set or not.

static double gDesktopAppCorner = -1;   // (Settings' corner, a fraction of the side; -1 never set: the Home Screen's shape, as always)
static NSUInteger gDesktopCornerGen;    // (+1 when an icon theme engine refreshed its pictures: everything below is asked again -- and Finder's
                                        //  app icons, Finder.h gFinderAppIconGen)
#if DEBUG
static int gDesktopCornerForce;   // (tests: 1 the .app's own files only, 2 no picture before the mask -- the Home Screen's picture, rounder only)
#endif

// One drawing for every corner: ours, and the model a theme's mask is measured against (the same shape, the same rasteriser). A picture (upright in
// a UIKit context; `from`: the part of it that fills the square, in fractions of its size -- all of it, or a theme's tile) or a colour in a square
// of `side` with the corner, at the context's origin.
static void DMDesktopCornerRender(CGContextRef c, CGFloat side, double fraction, UIImage *picture, CGRect from, CGColorRef fill) {
    if (!c || !(side > 0)) return;
    CGPathRef shape = MSBDDesktopCornerPathCreate(side, fraction);
    CGContextSaveGState(c);
    CGContextAddPath(c, shape);
    CGContextClip(c);
    if (picture && from.size.width > 0 && from.size.height > 0) {
        CGFloat kx = side / from.size.width, ky = side / from.size.height;
        UIGraphicsPushContext(c);
        [picture drawInRect:CGRectMake(-from.origin.x * kx, -from.origin.y * ky, kx, ky)];
        UIGraphicsPopContext();
    } else if (!picture) { CGContextSetFillColorWithColor(c, fill); CGContextFillRect(c, CGRectMake(0, 0, side, side)); }
    CGContextRestoreGState(c);
    CGPathRelease(shape);
}
#define kDMDesktopWhole CGRectMake(0, 0, 1, 1)
static void DMDesktopCornerModel(void *ctx, double fraction, int n, unsigned char *alpha) {
    memset(alpha, 0, (size_t)n * n);
    CGContextRef c = CGBitmapContextCreate(alpha, n, n, 8, n, NULL, (CGBitmapInfo)kCGImageAlphaOnly);
    if (!c) return;
    DMDesktopCornerRender(c, n, fraction, nil, kDMDesktopWhole, [UIColor blackColor].CGColor);
    CGContextRelease(c);
}
// A picture's alpha, drawn into n x n.
static BOOL DMDesktopPictureAlpha(UIImage *img, int n, unsigned char *alpha) {
    CGImageRef cg = img.CGImage;
    if (!cg || n < 8) return NO;
    memset(alpha, 0, (size_t)n * n);
    CGContextRef c = CGBitmapContextCreate(alpha, n, n, 8, n, NULL, (CGBitmapInfo)kCGImageAlphaOnly);
    if (!c) return NO;
    CGContextSetInterpolationQuality(c, kCGInterpolationHigh);
    CGContextDrawImage(c, CGRectMake(0, 0, n, n), cg);
    CGContextRelease(c);
    return YES;
}

// ---- the Home Screen's shape -------------------------------------------------------------------------------------------------------------------
// The Home Screen's app icon size, scale and corner as SpringBoard lays its icons out (SBIconImageInfo; read on 15.6.1 / 18.5 with this shape):
// page 1's list layout, the list itself, an app icon view of it -- whichever answers first with a sane value.
static BOOL DMDesktopInfoSane(MSBDIconImageInfo i) {
    return i.size.width > 20.0 && i.size.width < 400.0 && fabs(i.size.width - i.size.height) < 1.0 && i.scale >= 1.0 && i.scale <= 4.0
        && isfinite(i.continuousCornerRadius) && i.continuousCornerRadius >= 0.0 && i.continuousCornerRadius <= i.size.width / 2.0;
}
static BOOL DMDesktopAskIconInfo(id obj, MSBDIconImageInfo *out) {
    SEL s = NSSelectorFromString(@"iconImageInfo");
    Method m = obj ? class_getInstanceMethod([obj class], s) : NULL;
    if (!m || !MSBDIconTypesAre(method_getTypeEncoding(m), @"" kMSBDIconImageInfoType "@:")) return NO;
    MSBDIconImageInfo i = ((MSBDIconImageInfo (*)(id, SEL))objc_msgSend)(obj, s);
    if (!DMDesktopInfoSane(i)) return NO;
    *out = i;
    return YES;
}
static NSString *DMDesktopHomeIconInfo(UIView *list, UIView *iconView, CGFloat measured, MSBDIconImageInfo *out) {
    if (DMDesktopAskIconInfo(DMCall(list, @"layout"), out)) return @"the list's layout";
    if (DMDesktopAskIconInfo(list, out)) return @"the list";
    if (DMDesktopAskIconInfo(iconView, out)) return @"an icon view";
    if (!(measured > 20.0)) return nil;
    MSBDIconImageInfo i = { CGSizeMake(measured, measured), [UIScreen mainScreen].scale, MSBDDesktopCornerRadius(MSBD_DESKTOP_CORNER_IPADOS, measured) };
    *out = i;
    return @"the picture's size (iPadOS's usual corner)";
}

// The app icon of our own the shape is read with (common/IconTheme.h's app icon class and data source, iPadOS 15-18 where the icon theme path is on):
// its own picture is an opaque square -- masked with SpringBoard's corner when SpringBoard asks for the masked one (no engine shapes app icons),
// whole when an engine asks for the unmasked one to shape it itself.
static int gDesktopProbeAsked;      // (bits: 1 the masked picture was asked, 2 the unmasked one)
static BOOL gDesktopProbeEngine;    // (the last answer: an engine's cached picture asks for nothing)
static UIImage *DMDesktopCornerProbe(MSBDIconImageInfo info, BOOL *engine) {
    static id probe, source;
    if (!MSBDIconThemeReady()) return nil;
    if (!probe) {
        NSString *pid = @"com.besiktasliseba.macstatusbar.cornerprobe";
        id icon = ((id (*)(id, SEL, id, id))objc_msgSend)([MSBDIconThemableClass() alloc], @selector(initWithLeafIdentifier:applicationBundleID:), pid, pid);
        source = MSBDIconAttachSource(icon, MSBDIconItemCount, ^UIImage *(CGSize size, CGFloat scale, CGFloat radius, BOOL masked) {
            gDesktopProbeAsked |= masked ? 1 : 2;
            UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat preferredFormat];
            fmt.scale = scale; fmt.opaque = NO;
            return [[[UIGraphicsImageRenderer alloc] initWithSize:size format:fmt] imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
                DMDesktopCornerRender(ctx.CGContext, size.width, masked && size.width > 0 ? radius / size.width : 0.0, nil, kDMDesktopWhole, [UIColor whiteColor].CGColor);
            }];
        });
        if (!icon || !source) { source = nil; return nil; }
        probe = icon;
    }
    gDesktopProbeAsked = 0;
    UIImage *img = nil;
    @try { img = ((UIImage *(*)(id, SEL, MSBDIconImageInfo))objc_msgSend)(probe, @selector(iconImageWithInfo:), info); } @catch (NSException *e) { img = nil; }
    if (![img isKindOfClass:[UIImage class]] || !img.CGImage) return nil;
    if (gDesktopProbeAsked) gDesktopProbeEngine = (gDesktopProbeAsked & 2) != 0;
    *engine = gDesktopProbeEngine;
    return img;
}
// The shape read, its source, and the Home Screen's icon info and theme refresh it was read for (read again when either changes).
static double gDesktopThemeCorner = -1; static BOOL gDesktopThemeCustom; static NSString *gDesktopThemeFrom;
static MSBDIconImageInfo gDesktopThemeInfo; static NSUInteger gDesktopThemeGen = NSUIntegerMax;
static double DMDesktopReadEngineMask(UIImage *pic, double *gapOut) {
    int n = (int)lround(MIN(pic.size.width, pic.size.height) * pic.scale);
    n = MAX(32, MIN(256, n));
    unsigned char *a = calloc((size_t)n * n, 1), *s = calloc((size_t)n * n, 1);
    double f = -1, gap = 1e9;
    if (a && s && DMDesktopPictureAlpha(pic, n, a)) f = MSBDCornerFit(a, n, DMDesktopCornerModel, NULL, s, &gap);
    free(a); free(s);
    if (gapOut) *gapOut = gap;
    return f;
}
// The Home Screen's own app icons as SpringBoard draws them, where no app icon of our own can be read (iPadOS 18): the first app icons of its
// pages in their order (SpringBoard's icon model, the root folder's icons: page 1 can be the desktop's empty page, iPadOS 18.5), an app's icon
// only (no folder, no widget), each one's picture at the Home Screen's own size and corner (-[SBIcon iconImageWithInfo:]: what the Home Screen
// shows, an engine's mask over its theme's picture included), its mask read as the probe's. The readings go into r (their number returned),
// a line of them into said.
static int DMDesktopReadHomeApps(MSBDIconImageInfo info, MSBDCornerReading *r, int max, NSMutableString *said) {
    id icons = DMCall(DMCall(DMCall(DMCall(DMSBManager("SBIconController"), @"iconManager"), @"iconModel"), @"rootFolder"), @"icons");
    if (![icons isKindOfClass:[NSArray class]]) return 0;
    SEL isApp = @selector(isApplicationIcon), image = @selector(iconImageWithInfo:);
    int n = 0;
    for (id icon in (NSArray *)icons) {
        if (n >= max) break;
        Method ma = class_getInstanceMethod([icon class], isApp), mi = class_getInstanceMethod([icon class], image);
        if (!ma || !MSBDIconTypesAre(method_getTypeEncoding(ma), @"B@:") || !((BOOL (*)(id, SEL))objc_msgSend)(icon, isApp)) continue;
        if (!mi || !MSBDIconTypesAre(method_getTypeEncoding(mi), MSBDIconImageMethodTypes())) continue;
        UIImage *img = nil;
        @try { img = ((UIImage *(*)(id, SEL, MSBDIconImageInfo))objc_msgSend)(icon, image, info); } @catch (NSException *e) { img = nil; }
        if (![img isKindOfClass:[UIImage class]] || !img.CGImage || fabs(img.size.width - img.size.height) > 0.5 || img.size.width < 20.0) continue;
        double gap = 1e9, f = DMDesktopReadEngineMask(img, &gap);
        if (f < 0) continue;
        r[n].fraction = f; r[n].gap = gap; n++;
        [said appendFormat:@"%@%.3f (%.2f px)", n > 1 ? @", " : @"", f, gap];
    }
    return n;
}
// The app icons through UIImage's lookup (+[UIImage _applicationIconImageForBundleIdentifier:format:scale:]): on iPadOS 18 when an engine
// masks app icons in the UIImage lookup while SBIcon still renders stock, read the same Home Screen apps' lookup pictures so About, Force Quit,
// Today notifications and desktop tile trimming still follow the engine's shape without touching any Home Screen icon view.
static int DMDesktopReadAppLookup(MSBDIconImageInfo info, MSBDCornerReading *r, int max, NSMutableString *said) {
    SEL imgSel = NSSelectorFromString(@"_applicationIconImageForBundleIdentifier:format:scale:");
    if (![UIImage respondsToSelector:imgSel]) return 0;
    id icons = DMCall(DMCall(DMCall(DMCall(DMSBManager("SBIconController"), @"iconManager"), @"iconModel"), @"rootFolder"), @"icons");
    if (![icons isKindOfClass:[NSArray class]]) return 0;
    SEL isApp = @selector(isApplicationIcon), bidSel = @selector(applicationBundleID);
    int n = 0;
    for (id icon in (NSArray *)icons) {
        if (n >= max) break;
        Method ma = class_getInstanceMethod([icon class], isApp), mb = class_getInstanceMethod([icon class], bidSel);
        if (!ma || !MSBDIconTypesAre(method_getTypeEncoding(ma), @"B@:") || !((BOOL (*)(id, SEL))objc_msgSend)(icon, isApp)) continue;
        if (!mb || !MSBDIconTypesAre(method_getTypeEncoding(mb), @"@@:")) continue;
        id bid = ((id (*)(id, SEL))objc_msgSend)(icon, bidSel);
        if (![bid isKindOfClass:[NSString class]] || ![(NSString *)bid length]) continue;
        UIImage *img = nil;
        @try { img = ((UIImage *(*)(id, SEL, id, int, CGFloat))objc_msgSend)([UIImage class], imgSel, bid, 2, info.scale); } @catch (NSException *e) { img = nil; }
        if (![img isKindOfClass:[UIImage class]] || !img.CGImage || fabs(img.size.width - img.size.height) > 0.5 || img.size.width < 20.0) continue;
        double gap = 1e9, f = DMDesktopReadEngineMask(img, &gap);
        if (f < 0) continue;
        r[n].fraction = f; r[n].gap = gap; n++;
        [said appendFormat:@"%@%.3f (%.2f px)", n > 1 ? @", " : @"", f, gap];
    }
    return n;
}
static BOOL gDesktopHomeEngine;   // (iPadOS 18: the Home Screen's own app icons show an engine's shape, not iPadOS's -- what the probe tells elsewhere)
static BOOL DMDesktopEngineShapes(void) { return gDesktopProbeEngine || gDesktopHomeEngine; }   // (an engine shapes the app icons: its pictures may have a painted frame)
static void DMDesktopThemeCornerRead(MSBDIconImageInfo home, NSString *infoFrom) {
    if (gDesktopThemeGen == gDesktopCornerGen && gDesktopThemeCorner >= 0 && fabs(gDesktopThemeInfo.size.width - home.size.width) < 0.01
        && fabs(gDesktopThemeInfo.continuousCornerRadius - home.continuousCornerRadius) < 0.01) return;
    gDesktopThemeGen = gDesktopCornerGen; gDesktopThemeInfo = home;
    CFTimeInterval t0 = CACurrentMediaTime();
    double f = home.continuousCornerRadius / home.size.width, gap = 0;
    BOOL custom = NO, engine = NO, readHome = NO;
    NSString *from = @"iPadOS's own corner", *read = @", no reading picture (no icon theme path)";
    UIImage *pic = DMDesktopCornerProbe(home, &engine);
    if (pic && engine) {
        double fit = DMDesktopReadEngineMask(pic, &gap);
        if (fit >= 0) { f = fit; custom = MSBDCornerIsCustom(gap); from = custom ? @"an icon theme's own shape (the nearest rounded square)" : @"an icon theme's mask"; }
        else from = @"iPadOS's own corner (the theme's mask could not be read)";
    } else if (!pic || [NSProcessInfo processInfo].operatingSystemVersion.majorVersion >= 18) {   // (no app icon of our own, or iPadOS 18 where an engine shapes IconServices or UIImage rather than the probe)
        readHome = YES;
        MSBDCornerReading r[7]; NSMutableString *said = [NSMutableString string];
        int n = DMDesktopReadHomeApps(home, r, 7, said);
        MSBDCornerReading m = MSBDCornerMedian(r, n);
        static BOOL toldNone, readOnce;
        if (!n) {   // (no app icon to read yet: what was read before stays -- SpringBoard's corner until then --, read again at the next look)
            gDesktopThemeGen = NSUIntegerMax;
            if (toldNone || readOnce) return;
            toldNone = YES; from = @"iPadOS's own corner (no app icon of the Home Screen read yet)";
        } else {
            readOnce = YES;
            if (MSBDCornerIsSpringBoards(m, f)) {
                MSBDCornerReading r2[7]; NSMutableString *said2 = [NSMutableString string];
                int n2 = DMDesktopReadAppLookup(home, r2, 7, said2);
                MSBDCornerReading m2 = MSBDCornerMedian(r2, n2);
                if (n2 && !MSBDCornerIsSpringBoards(m2, f)) {
                    f = m2.fraction; gap = m2.gap; custom = MSBDCornerIsCustom(gap); engine = YES;
                    from = custom ? @"an icon theme's own shape (the nearest rounded square)" : @"an icon theme's mask";
                    said = said2; n = n2;
                } else {
                    from = @"iPadOS's own corner (the Home Screen's app icons show iPadOS's mask)";
                }
            } else { f = m.fraction; gap = m.gap; custom = MSBDCornerIsCustom(gap); engine = YES; from = custom ? @"an icon theme's own shape (the nearest rounded square)" : @"an icon theme's mask"; }
            gDesktopHomeEngine = engine;
        }
        read = n ? [NSString stringWithFormat:@", read from %d of the Home Screen's app icons (the median of %@)", n, said] : @", no Home Screen app icon to read";
    }
    gDesktopThemeCorner = f; gDesktopThemeCustom = custom; gDesktopThemeFrom = from;
    static int token = NOTIFY_TOKEN_INVALID;
    if (token != NOTIFY_TOKEN_INVALID || notify_register_check(MSBD_DESKTOP_THEMECORNER_STATE, &token) == NOTIFY_STATUS_OK) notify_set_state(token, MSBDDesktopThemeCornerStateEx(f, custom, engine));
    DMLog([NSString stringWithFormat:@"[desktop] the Home Screen's app icon shape: corner %.4f of the side (%.2f of %.1f pt), %@ -- icon info from %@%@ (%.1f ms)", f, f * home.size.width,
           home.size.width, from, infoFrom, (!readHome && pic) ? [NSString stringWithFormat:@", read %@ (outline gap %.2f px)", engine ? @"from the engine's picture" : @"without an engine", gap] : read,
           (CACurrentMediaTime() - t0) * 1000.0]);
}
// Publish the Home Screen's app icon shape even when Show Desktop Icons or Finder is off (so About, Force Quit and Today notifications still
// follow an active theme engine, and update on SnowBoard's refreshComplete without polling; never called from a constructor).
static void DMDesktopEnsureThemeCorner(void) {
    if (gDesktopThemeGen == gDesktopCornerGen && gDesktopThemeCorner >= 0) return;
    MSBDIconImageInfo home = gDesktopThemeCorner >= 0
        ? gDesktopThemeInfo
        : (MSBDIconImageInfo){ CGSizeMake(60.0, 60.0), [UIScreen mainScreen].scale, MSBDDesktopCornerRadius(MSBD_DESKTOP_CORNER_IPADOS, 60.0) };
    DMDesktopThemeCornerRead(home, gDesktopThemeCorner >= 0 ? @"the previous Home Screen icon info" : @"the usual app icon size (desktop off)");
}

// ---- the app's picture before any mask --------------------------------------------------------------------------------------------------------
static NSString *DMDesktopAppBundleID(NSString *appPath) {
    static NSCache *ids; if (!ids) ids = [NSCache new];
    id hit = [ids objectForKey:appPath];
    if (hit) return hit;
    NSDictionary *info = [NSDictionary dictionaryWithContentsOfFile:[appPath stringByAppendingPathComponent:@"Info.plist"]];
    NSString *bid = [info isKindOfClass:[NSDictionary class]] && [info[@"CFBundleIdentifier"] isKindOfClass:[NSString class]] ? info[@"CFBundleIdentifier"] : nil;
    if (bid) [ids setObject:bid forKey:appPath];   // (not when there is none yet: an .app being copied says it once its Info.plist has come)
    return bid;
}
// The .app's own icon files (its Info.plist's primary icon: CFBundleIcons~ipad / CFBundleIcons, the older CFBundleIconFiles / CFBundleIconFile):
// the largest square picture among the PNG files of its top folder named after them. What iPadOS masks itself.
static UIImage *DMDesktopAppBundleArtwork(NSString *appPath) {
    NSDictionary *info = [NSDictionary dictionaryWithContentsOfFile:[appPath stringByAppendingPathComponent:@"Info.plist"]];
    if (![info isKindOfClass:[NSDictionary class]]) return nil;
    NSMutableArray<NSString *> *names = [NSMutableArray array];
    void (^take)(id) = ^(id x) { if ([x isKindOfClass:[NSString class]] && [x length]) [names addObject:[x stringByDeletingPathExtension]]; };
    for (NSString *k in @[@"CFBundleIcons~ipad", @"CFBundleIcons"]) {
        NSDictionary *primary = [info[k] isKindOfClass:[NSDictionary class]] ? info[k][@"CFBundlePrimaryIcon"] : nil;
        if (![primary isKindOfClass:[NSDictionary class]]) continue;
        if ([primary[@"CFBundleIconFiles"] isKindOfClass:[NSArray class]]) for (id f in primary[@"CFBundleIconFiles"]) take(f);
        take(primary[@"CFBundleIconName"]);
    }
    if ([info[@"CFBundleIconFiles"] isKindOfClass:[NSArray class]]) for (id f in info[@"CFBundleIconFiles"]) take(f);
    take(info[@"CFBundleIconFile"]);
    if (!names.count) return nil;
    UIImage *best = nil;
    for (NSString *f in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:appPath error:nil]) {
        if (![f.pathExtension.lowercaseString isEqualToString:@"png"]) continue;
        BOOL named = NO;
        for (NSString *n in names) if ([f hasPrefix:n]) { named = YES; break; }
        if (!named) continue;
        UIImage *img = [UIImage imageWithContentsOfFile:[appPath stringByAppendingPathComponent:f]];
        if (!img.CGImage || fabs(img.size.width - img.size.height) > 0.5) continue;
        if (!best || img.size.width * img.scale > best.size.width * best.scale) best = img;
    }
    return best;
}
// A theme picture's painted tile (common/DesktopAppCorner.h MSBDPaintedTileFind), read from its pixels at their own size (up to 512 a side).
static MSBDPaintedTile DMDesktopTileOf(UIImage *img) {
    MSBDPaintedTile none = { 0, 0, 0, 1, 1, 0 };
    CGImageRef cg = img.CGImage;
    if (!cg || CGImageGetWidth(cg) != CGImageGetHeight(cg)) return none;
    int n = (int)MIN((size_t)512, CGImageGetWidth(cg));
    if (n < 64) return none;
    unsigned char *px = calloc((size_t)n * n * 4, 1);
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef c = px ? CGBitmapContextCreate(px, n, n, 8, n * 4, cs, (CGBitmapInfo)kCGImageAlphaPremultipliedLast) : NULL;
    MSBDPaintedTile t = none;
    if (c) {
        CGContextSetInterpolationQuality(c, kCGInterpolationHigh);
        CGContextDrawImage(c, CGRectMake(0, 0, n, n), cg);   // (the picture's top row is the bitmap's first)
        t = MSBDPaintedTileFind(px, n, n * 4);
        CGContextRelease(c);
    }
    CGColorSpaceRelease(cs);
    free(px);
    return t;
}
// Two pictures drawn n x n (premultiplied RGBA): what MSBDPictureDifference compares.
static BOOL DMDesktopPixels(UIImage *img, int n, unsigned char *px) {
    CGImageRef cg = img.CGImage;
    if (!cg) return NO;
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef c = CGBitmapContextCreate(px, n, n, 8, n * 4, cs, (CGBitmapInfo)kCGImageAlphaPremultipliedLast);
    CGColorSpaceRelease(cs);
    if (!c) return NO;
    memset(px, 0, (size_t)n * n * 4);
    CGContextSetInterpolationQuality(c, kCGInterpolationHigh);
    CGContextDrawImage(c, CGRectMake(0, 0, n, n), cg);
    CGContextRelease(c);
    return YES;
}
static double DMDesktopPictureDifference(UIImage *unmasked, UIImage *home) {
    enum { n = 48 };
    unsigned char a[n * n * 4], b[n * n * 4];
    if (!DMDesktopPixels(unmasked, n, a) || !DMDesktopPixels(home, n, b)) return 1.0;
    return MSBDPictureDifference(a, b, n);
}
// SpringBoard's own app icon for the app (the one the Home Screen and the App Library show, an icon theme engine's picture included), before its
// mask; else the .app's own files. nil: neither (the caller then rounds the Home Screen's picture, which can only get rounder). Asked once per app
// and theme refresh, at the largest Icon Size (one picture serves every size; SnowBoard hands back its theme's picture at its own size anyway).
// SpringBoard's picture must show what the Home Screen shows: where it does not (a live icon an engine themes apart, Clock), the Home Screen's
// own picture is the one, as its mask left it.
// tile: where an engine shapes the app icons and this is its picture, the tile painted in it (found or not); for any other picture, none.
static UIImage *DMDesktopAppArtwork(NSString *bid, NSString *appPath, CGFloat scale, NSString **from, MSBDPaintedTile *tile) {
    static NSCache *cache;
    if (!cache) { cache = [NSCache new]; cache.totalCostLimit = 8 << 20; }   // (bytes: a few apps on a desktop are 1 to 2 MB)
    int force = 0;
#if DEBUG
    force = gDesktopCornerForce;
#endif
    NSString *key = [NSString stringWithFormat:@"%@|%@|%.1f|%lu|%d|%d", bid ?: @"", appPath, scale, (unsigned long)gDesktopCornerGen, force, DMDesktopEngineShapes()];
    NSArray *hit = [cache objectForKey:key];
    if (hit) { if (from) *from = hit[1]; if (tile) [hit[2] getValue:tile]; return hit[0] == [NSNull null] ? nil : hit[0]; }
    UIImage *img = nil; NSString *src = @"none";
    if (bid.length && force == 0) {
        id model = DMCall(DMCall(DMSBManager("SBIconController"), @"iconManager"), @"iconModel");
        SEL byID = NSSelectorFromString(@"applicationIconForBundleIdentifier:");
        Method mb = model ? class_getInstanceMethod([model class], byID) : NULL;
        id icon = mb && MSBDIconTypesAre(method_getTypeEncoding(mb), @"@@:@") ? ((id (*)(id, SEL, id))objc_msgSend)(model, byID, bid) : nil;
        SEL um = NSSelectorFromString(@"unmaskedIconImageWithInfo:");
        Method mu = icon ? class_getInstanceMethod([icon class], um) : NULL;
        if (mu && MSBDIconTypesAre(method_getTypeEncoding(mu), MSBDIconImageMethodTypes())) {
            CGFloat side = MSBD_DESKTOP_ICON_MAX;
            MSBDIconImageInfo info = { CGSizeMake(side, side), scale, MSBDDesktopCornerRadius(MSBD_DESKTOP_CORNER_IPADOS, side) };
            id got = nil;
            @try { got = ((id (*)(id, SEL, MSBDIconImageInfo))objc_msgSend)(icon, um, info); } @catch (NSException *e) { got = nil; }
            if ([got isKindOfClass:[UIImage class]] && ((UIImage *)got).CGImage && ((UIImage *)got).size.width >= 4.0) { img = got; src = @"SpringBoard's app icon"; }
        }
    }
    if (img) {   // (what the Home Screen shows -- the desktop's own picture of the app while no corner is set, Finder.h DMFinderIcon)
        DMFinderItem *plain = [DMFinderItem new]; plain.path = appPath; plain.name = appPath.lastPathComponent; plain.dir = YES; plain.package = YES;
        UIImage *home = DMFinderIcon(plain, MSBD_DESKTOP_ICON_MAX);
        double diff = home ? DMDesktopPictureDifference(img, home) : 0;
        if (home && diff >= MSBD_DESKTOP_PICTURE_SAME) {
            DMLog([NSString stringWithFormat:@"[desktop] %@: SpringBoard's picture before the mask is not what the Home Screen shows (%.2f apart): the Home Screen's picture instead", bid, diff]);
            img = home; src = @"the Home Screen's picture";
        }
    }
    MSBDPaintedTile t = { 0, 0, 0, 1, 1, 0 };
    if (img && DMDesktopEngineShapes()) t = DMDesktopTileOf(img);   // (an engine's picture: a theme's tile in it is trimmed to)
    if (!img && force != 2) { img = DMDesktopAppBundleArtwork(appPath); if (img) src = @"the app's own icon files"; }
    NSUInteger cost = img ? (NSUInteger)(img.size.width * img.scale * img.size.height * img.scale * 4.0) : 64;
    [cache setObject:@[img ?: (id)[NSNull null], src, [NSValue valueWithBytes:&t objCType:@encode(MSBDPaintedTile)]] forKey:key cost:cost];
    if (from) *from = src;
    if (tile) *tile = t;
    return img;
}
// The part of a picture our square shows at a corner: its painted tile, as much of it as stays inside the tile's own shape there (1.5 px of the
// picture to spare all round), centred on the tile; the whole picture when it has none.
static CGRect DMDesktopTileWindow(MSBDPaintedTile t, double fraction, CGFloat picturePixels) {
    if (!t.found) return kDMDesktopWhole;
    double side = ((t.x1 - t.x0) + (t.y1 - t.y0)) / 2.0, cx = (t.x0 + t.x1) / 2.0, cy = (t.y0 + t.y1) / 2.0;
    double ws = side * MSBDTileWindow(t.fraction, fraction) - 3.0 / fmax(64.0, picturePixels);
    if (!(ws > 0.2)) return kDMDesktopWhole;
    return CGRectMake(cx - ws / 2.0, cy - ws / 2.0, ws, ws);
}

// ---- the desktop's app icon with the user's corner ---------------------------------------------------------------------------------------------
// An .app item with a bundle identifier, at a side (points) and a corner (a fraction of the side); nil when it is no app (the caller draws it as
// any item). Drawn each time it is asked (a new item, a new side, a new corner, a theme's refresh: well under a millisecond), so nothing is kept
// but the picture the icon shows.
static UIImage *DMDesktopAppCornerIcon(DMFinderItem *it, CGFloat side, double fraction) {
    if (![it.name hasSuffix:@".app"] || !(side >= 4.0) || fraction < 0) return nil;
    NSString *bid = DMDesktopAppBundleID(it.path);
    if (!bid.length) return nil;
    CGFloat scale = [UIScreen mainScreen].scale;
    NSString *from = nil;
    MSBDPaintedTile tile;
    UIImage *base = DMDesktopAppArtwork(bid, it.path, scale, &from, &tile);
    CGRect part = base ? DMDesktopTileWindow(tile, fraction, base.size.width * base.scale) : kDMDesktopWhole;
    if (!base) {   // (no picture before the mask: the Home Screen's picture -- its corner can only get rounder)
        DMFinderItem *plain = [DMFinderItem new]; plain.path = it.path; plain.name = it.name; plain.dir = YES; plain.package = YES;
        base = DMFinderIcon(plain, side);
        static BOOL told; if (!told && base) { told = YES; DMLog([NSString stringWithFormat:@"[desktop] %@: no app picture before its mask -- its corner rounds the Home Screen's picture", bid]); }
    }
    if (!base) return nil;
    DM_FEATURE_MARK("desktop-app-corner");
    UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat preferredFormat];
    fmt.scale = scale; fmt.opaque = NO;
    UIImage *pic = [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(side, side) format:fmt] imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        DMDesktopCornerRender(ctx.CGContext, side, fraction, base, part, NULL);
    }];
    return it.alias ? DMFinderAliasArrow(pic) : pic;
}

// Settings' corner (desktopAppIconCorner, read as Settings writes it): a fraction of the side on a 1 % step; -1 never set.
static double DMDesktopCornerPref(void) {
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR(MSBD_DESKTOP_CORNER_KEY), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    BOOL num = v && CFGetTypeID(v) == CFNumberGetTypeID();
    double f = MSBDDesktopCornerInForce(num, num ? [(__bridge NSNumber *)v doubleValue] : 0.0);
    if (v) CFRelease(v);
    return f;
}
// ==== end DesktopCorner ====

// ==== DesktopVolumes (merged from statusbar/DesktopVolumes.h) ====
// statusbar/DesktopVolumes.h -- External Disks and "iPad" startup-disk icons on the Mac desktop,
// Volume Get Info, multi-partition eject confirmation, and improper-unplug warning (1.8.9.2).
// Pure-C key/drop/unplug rules: common/DesktopVolumes.h (tested by tools/test-desktopvolumes.sh).

#define MSBD_VOL_EXT_PIECE  "desktopExternalDrives"
#define MSBD_VOL_IPAD_PIECE "desktopIPadDrive"

static BOOL gDesktopShowIPadDrive = YES;
static BOOL gDesktopShowExternalDrives = YES;
static NSMutableDictionary<NSString *, NSDictionary *> *gDeskVolPrevMounts = nil;
static NSMutableDictionary<NSString *, NSNumber *> *gDeskVolExpectedUnmounts = nil;

@interface DMDesktop (Volumes)
- (void)dm_volumesChanged;
@end

__attribute__((noinline)) static BOOL DMDeskIPadSkipped(void) {
    return MSBDCrashSkipped(MSBD_VOL_IPAD_PIECE) != 0;
}

__attribute__((noinline)) static BOOL DMDeskVolSkipped(void) {
    return MSBDCrashSkipped(MSBD_VOL_EXT_PIECE) != 0;
}

__attribute__((noinline)) static BOOL DMDeskIPadPrefOn(void) {
    if (DMDeskIPadSkipped()) return NO;
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("desktopShowIPadDrive"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    BOOL on = !v || (CFGetTypeID(v) == CFBooleanGetTypeID() ? CFBooleanGetValue(v) : (CFGetTypeID(v) == CFNumberGetTypeID() ? [(__bridge NSNumber *)v boolValue] : YES));
    if (v) CFRelease(v);
    return on;
}

__attribute__((noinline)) static BOOL DMDeskVolPrefOn(void) {
    if (DMDeskVolSkipped()) return NO;
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("desktopShowExternalDrives"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    BOOL on = !v || (CFGetTypeID(v) == CFBooleanGetTypeID() ? CFBooleanGetValue(v) : (CFGetTypeID(v) == CFNumberGetTypeID() ? [(__bridge NSNumber *)v boolValue] : YES));
    if (v) CFRelease(v);
    return on;
}

// The desktop's disk pictures: the iPad's internal disk, and each connected drive as an external disk or removable media, in the chosen Disk
// Icon Style (DriveStyle.h; one bounded cache with Finder's).
__attribute__((noinline)) static UIImage *DMDeskIPadIcon(CGFloat side) {
    if (side < 16.0) side = 64.0;
    return DMDrivePicture(MSBD_DRIVE_KIND_INTERNAL, side);
}

__attribute__((noinline)) static UIImage *DMDeskVolIcon(CGFloat side, NSString *mountPoint) {
    if (side < 16.0) side = 64.0;
    return DMDrivePicture(DMFinderDriveKind(mountPoint), side);
}

// Settings > Desktop > Disk Icon Style changed (read at each Finder settings post, DMDesktopApplyPref): the pictures of the other style are
// dropped, and the desktop's disks and every Finder window's sidebar are drawn again at once. Nothing is kept or watched while it stays.
__attribute__((noinline)) static void DMDriveIconStyleApply(void) {
    int style = DMDriveIconStyleStored();
    if (style == MSBDCoreDeskDriveIconStyleGet()) return;
    MSBDCoreDeskDriveIconStyleSet(style);
    DMDrivePicturesForget();
    DMLog([NSString stringWithFormat:@"[desktop] Disk Icon Style %@", style == MSBD_DRIVE_STYLE_CLASSIC ? @"Classic" : @"Modern"]);
    if (gDesktop) [gDesktop dm_volumesChanged];
    for (DMNativeWindow *w in [gNativeWindowsEverywhere copy]) if ([w isKindOfClass:[DMFinderWindow class]]) [(DMFinderWindow *)w dm_drivesChanged];
}

__attribute__((noinline)) static DMFinderItem *DMDeskIPadMakeItem(void) {
    if (!gDesktopShowIPadDrive || DMDeskIPadSkipped()) return nil;
    DMFinderItem *it = [DMFinderItem new];
    it.name = @MSBD_VOL_KEY_IPAD;
    it.path = @MSBD_VOL_KEY_IPAD;
    it.display = @"iPad";
    it.kind = @"Volume";
    it.dir = YES;
    return it;
}

__attribute__((noinline)) static NSArray<DMFinderItem *> *DMDeskVolMakeItems(void) {
    if (!gDesktopShowExternalDrives || DMDeskVolSkipped()) return @[];
    NSArray<NSDictionary *> *drives = DMFinderDrives();
    if (!drives.count) return @[];
    NSMutableArray<DMFinderItem *> *out = [NSMutableArray arrayWithCapacity:drives.count];
    NSMutableSet<NSString *> *usedKeys = [NSMutableSet set];
    for (NSDictionary *d in drives) {
        NSString *mp = d[@"p"], *from = d[@"from"], *title = d[@"t"];
        if (!mp.length) continue;
        uint64_t total = [d[@"total"] respondsToSelector:@selector(unsignedLongLongValue)] ? [d[@"total"] unsignedLongLongValue] : 0ULL;
        char keyBuf[160];
        if (!MSBDVolKeyForMount(0, mp.UTF8String, from.UTF8String, title.UTF8String, total, keyBuf, sizeof(keyBuf))) continue;
        NSString *k = @(keyBuf);
        if ([usedKeys containsObject:k]) k = [NSString stringWithFormat:@"%@:%lu", k, (unsigned long)usedKeys.count];
        [usedKeys addObject:k];
        DMFinderItem *it = [DMFinderItem new];
        it.name = k;
        it.path = mp;
        it.display = title.length ? title : mp.lastPathComponent;
        it.kind = @"Volume";
        it.dir = YES;
        it.locked = [d[@"ro"] boolValue];
        [out addObject:it];
    }
    return out;
}

// Records our own user-initiated ejects so surprise-unplug warnings stay quiet for clean ejects.
__attribute__((noinline)) static void DMDeskVolNoteExpectedEject(NSString *root) {
    if (!root.length) return;
    if (!gDeskVolExpectedUnmounts) gDeskVolExpectedUnmounts = [NSMutableDictionary dictionary];
    NSString *norm = DMFinderNorm(root);
    gDeskVolExpectedUnmounts[norm] = @(CACurrentMediaTime());
    NSDictionary *d = DMFinderDriveInfo(norm);
    char wd[32];
    if (d && MSBDVolWholeDisk([d[@"from"] UTF8String], wd, sizeof(wd))) {
        for (NSDictionary *other in DMFinderDrives()) {
            char owd[32];
            if (MSBDVolWholeDisk([other[@"from"] UTF8String], owd, sizeof(owd)) && strcmp(wd, owd) == 0 && [other[@"p"] length]) {
                gDeskVolExpectedUnmounts[other[@"p"]] = @(CACurrentMediaTime());
            }
        }
    }
}

__attribute__((noinline)) static BOOL DMDeskVolConfirmMultiPartitionEject(NSString *root, NSString *name, void (^proceed)(void)) {
    if (gDMInCtor) return NO;
    if (!root.length || !proceed || DMDeskVolSkipped()) return NO;
    NSArray<NSDictionary *> *drives = DMFinderDrives();
    if (drives.count <= 1) return NO;
    NSDictionary *target = DMFinderDriveInfo(DMFinderNorm(root));
    if (!target) return NO;
    const char *froms[32];
    int count = (int)MIN(drives.count, (NSUInteger)32);
    for (int i = 0; i < count; i++) froms[i] = [drives[i][@"from"] UTF8String];
    int siblings = MSBDVolSiblingCount([target[@"from"] UTF8String], froms, count);
    if (siblings <= 1) return NO;

    char targetDisk[32];
    if (!MSBDVolWholeDisk([target[@"from"] UTF8String], targetDisk, sizeof(targetDisk))) return NO;
    NSMutableArray<NSString *> *others = [NSMutableArray array];
    for (NSDictionary *d in drives) {
        if ([d[@"p"] isEqualToString:target[@"p"]]) continue;
        char od[32];
        if (MSBDVolWholeDisk([d[@"from"] UTF8String], od, sizeof(od)) && strcmp(od, targetDisk) == 0) {
            [others addObject:[NSString stringWithFormat:@"“%@”", d[@"t"] ?: @"Untitled"]];
        }
    }
    NSString *title = [NSString stringWithFormat:@"Eject All %d Volumes?", siblings];
    NSString *msg = [NSString stringWithFormat:@"The disk containing “%@” also has %@. Ejecting one volume will eject them all.", name ?: @"this volume", [others componentsJoinedByString:@", "]];
    DMFinderLooseSheet(title, msg, @"Eject All", NO, ^(NSString *unused) {
        (void)unused;
        DMDeskVolNoteExpectedEject(root);
        proceed();
    }, nil);
    return YES;
}

__attribute__((noinline)) static void DMDeskVolEjectStateChanged(void) {
    if (gDesktop) [gDesktop dm_volumesChanged];
}

__attribute__((noinline)) static void DMDeskVolDrivesChanged(NSArray<NSDictionary *> *drives, BOOL first) {
    if (!gDeskVolPrevMounts) gDeskVolPrevMounts = [NSMutableDictionary dictionary];
    NSMutableDictionary<NSString *, NSDictionary *> *nowMap = [NSMutableDictionary dictionary];
    for (NSDictionary *d in drives) {
        NSString *p = d[@"p"];
        if (p.length) nowMap[p] = d;
    }

    CFTimeInterval now = CACurrentMediaTime();
    for (NSString *k in [gDeskVolExpectedUnmounts.allKeys copy]) {
        if (now - [gDeskVolExpectedUnmounts[k] doubleValue] > 120.0) [gDeskVolExpectedUnmounts removeObjectForKey:k];
    }

    NSDictionary<NSString *, NSDictionary *> *prevMounts = [gDeskVolPrevMounts copy];
    gDeskVolPrevMounts = nowMap;
    if (gDMInCtor) return;

    if (!first && !DMDeskVolSkipped()) {
        NSMutableArray<NSString *> *improperNames = [NSMutableArray array];
        for (NSString *oldPath in prevMounts) {
            if (nowMap[oldPath]) continue;
            NSDictionary *prev = prevMounts[oldPath];
            NSNumber *expAt = gDeskVolExpectedUnmounts[oldPath];
            int wasOurs = (expAt && (now - expAt.doubleValue < 60.0)) ? 1 : 0;
            [gDeskVolExpectedUnmounts removeObjectForKey:oldPath];

            int wholePresent = 0;
            char wd[32];
            if (MSBDVolWholeDisk([prev[@"from"] UTF8String], wd, sizeof(wd)) && wd[0]) {
                char devPath[48];
                snprintf(devPath, sizeof(devPath), "/dev/%s", wd);
                wholePresent = (access(devPath, F_OK) == 0) ? 1 : 0;
            }
#if DEBUG
            if ([prev[@"type"] isEqualToString:@"fake"] && !DMTestFlag("/tmp/msb-fdrive-improper")) {
                wholePresent = 1;
            }
#endif
            if (MSBDVolSurpriseUnplugPolicy(wasOurs, wholePresent) == MSBD_UNMOUNT_WARN_IMPROPER &&
                !MSBDGuidedAccessActive() && !DMCoverSheetShown()) {
                NSString *vname = [prev[@"t"] length] ? prev[@"t"] : oldPath.lastPathComponent;
                DMLog([NSString stringWithFormat:@"[eject] surprise unplug of %@ (%@): queuing Disk Not Ejected Properly", vname, prev[@"from"] ?: @"?"]);
                [improperNames addObject:vname];
            }
        }
        if (improperNames.count > 0) {
            DM_FEATURE_MARK("drive-improper-eject-warning");
            NSString *firstVol = improperNames.firstObject;
            NSString *msg = improperNames.count == 1
                ? [NSString stringWithFormat:@"Eject “%@” before disconnecting or turning it off.", firstVol]
                : [NSString stringWithFormat:improperNames.count == 2 ? @"Eject “%@” and %lu other volume before disconnecting or turning them off." : @"Eject “%@” and %lu other volumes before disconnecting or turning them off.",
                   firstVol, (unsigned long)(improperNames.count - 1)];
            DMFinderLooseSheet(@"Disk Not Ejected Properly", msg, nil, NO, nil, nil);
        }
    }

    if (gDesktop) [gDesktop dm_volumesChanged];
}

// Asynchronous Volume Get Info (statfs + NSURLVolume capacity keys off the main thread; never walks directories).
__attribute__((noinline)) static BOOL DMDeskVolShowGetInfo(DMFinderItem *it, DMFinderWindow *win) {
    if (!it || !win) return NO;
    BOOL isIPad = [it.path isEqualToString:@MSBD_VOL_KEY_IPAD] || [it.name isEqualToString:@MSBD_VOL_KEY_IPAD];
    NSDictionary *drive = (!isIPad && it.dir) ? DMFinderDriveInfo(DMFinderReal(it.path)) : nil;
    if (!isIPad && !drive) return NO;

    NSString *queryPath = isIPad ? (DMFinderOnMyIPad() ?: @"/var/mobile") : drive[@"p"];
    NSString *displayTitle = isIPad ? @"iPad" : (drive[@"t"] ?: it.display ?: @"Volume");
    NSString *whereText = isIPad ? @"On My iPad" : DMFinderNorm(queryPath);
    __weak DMFinderWindow *wwin = win;

    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        struct statfs sfs;
        memset(&sfs, 0, sizeof(sfs));
        BOOL fsOK = statfs(queryPath.fileSystemRepresentation, &sfs) == 0;
        const char *fmtC = isIPad ? "APFS" : MSBDVolFormatDisplay(fsOK ? sfs.f_fstypename : [drive[@"type"] UTF8String],
                                                                  fsOK ? sfs.f_mntfromname : [drive[@"from"] UTF8String]);
        BOOL readOnly = !isIPad && ((fsOK && (sfs.f_flags & MNT_RDONLY) != 0) || [drive[@"ro"] boolValue]);

        uint64_t total = fsOK ? (uint64_t)sfs.f_blocks * (uint64_t)sfs.f_bsize : 0ULL;
        uint64_t avail = fsOK ? (uint64_t)sfs.f_bavail * (uint64_t)sfs.f_bsize : 0ULL;
        NSURL *u = [NSURL fileURLWithPath:queryPath];
        NSNumber *uTot = nil, *uAvail = nil;
        [u getResourceValue:&uTot forKey:NSURLVolumeTotalCapacityKey error:nil];
        if (isIPad) [u getResourceValue:&uAvail forKey:NSURLVolumeAvailableCapacityForImportantUsageKey error:nil];
        if (!uAvail) [u getResourceValue:&uAvail forKey:NSURLVolumeAvailableCapacityKey error:nil];
        if (uTot.unsignedLongLongValue > 0) total = uTot.unsignedLongLongValue;
        if (uAvail.unsignedLongLongValue > 0 && uAvail.unsignedLongLongValue <= total) avail = uAvail.unsignedLongLongValue;
        uint64_t used = total > avail ? (total - avail) : 0ULL;

        NSByteCountFormatter *bcf = [NSByteCountFormatter new];
        bcf.countStyle = NSByteCountFormatterCountStyleFile;
        NSString *totS = total > 0 ? [bcf stringFromByteCount:(long long)total] : @"--";
        NSString *avS = total > 0 ? [bcf stringFromByteCount:(long long)avail] : @"--";
        NSString *usS = total > 0 ? [bcf stringFromByteCount:(long long)used] : @"--";
        NSString *msg = [NSString stringWithFormat:@"Kind: Volume\nFormat: %s%@\nCapacity: %@\nAvailable: %@\nUsed: %@\nWhere: %@",
                         fmtC, readOnly ? @" (Read-only)" : @"", totS, avS, usS, whereText];

        dispatch_async(dispatch_get_main_queue(), ^{
            DMFinderWindow *w = wwin;
            if (!w) return;
            [w alertTitle:displayTitle message:msg field:nil action:@"Copy Path" destructive:NO then:^(NSString *x) {
                [UIPasteboard generalPasteboard].string = queryPath;
            }];
        });
    });
    return YES;
}
// ==== end DesktopVolumes ====

// ==== Desktop (merged from statusbar/Desktop.h) ====
// Desktop.h -- the Mac desktop on the Home Screen (2026-10-03), included into StatusBar.x after Finder.h.
// The files of the folder "Desktop" in On My iPad (DMFinderDesktopFolder) are icons on the Home Screen's FIRST page, like a Mac's desktop behind
// its windows:
//  - The view lives inside page 1's icon list (SBIconListView), behind the app icons: it scrolls away with the page, is never on another page,
//    in the App Library or the Today View, and app windows and full-screen apps cover it as they cover the Home Screen. Jiggle mode: hidden.
//  - Free placement: an icon goes where it is dropped, kept by name in our own plist (com.besiktasliseba.macstatusbar.desktop), as a fraction of
//    the page's free area (so a turn keeps the arrangement). Icons never leave the page's area (below the menu bar, above the Dock) and never
//    cover an app icon or widget: dropped on one, an icon slides to the nearest free spot. New icons take the next free spot from the top right,
//    as on a Mac; with no free spot left, further icons are stacked on the last free one (DesktopPlace.h). A rename -- here, in Finder or in
//    the Files app -- keeps the place (the file's inode is followed).
//  - Mac actions: tap / click selects, double tap / double click opens (a folder in a Finder window, a file as Finder opens it), a held finger or
//    a right click opens our menu over the windows (Open, Quick Look, Get Info, Rename, Hide Name, Duplicate, Share, Move to Trash; on the empty
//    desktop: New Folder, New Text File, Clean Up, Show in Finder, Edit Home Screen), a pointer drag on the empty desktop selects with a
//    rectangle, the keys of a Mac's desktop while it was clicked last.
//  - Names: an icon's own Hide Name, or every name (Settings > Hide Desktop Icon Names) -- the icon keeps its place (DesktopNames.h).
//  - Every file change is Finder's (DMFinderOps: the policy -- only the user's own places --, Undo); every drag is Finder's own drag (into
//    Finder windows, onto folders here, the Dock's Downloads stack, app windows; and from them onto the desktop).
//  - Sticky notes (1.8.8.1, DesktopNotes.h): New Sticky Note in the empty desktop's menu; a note lies on page 1 under the icons, a tap types in it
//    (1.8.8.2 F36: or on another Home Screen page, in a layer of its own at the back of that page's icon list).
//    Every branch here is a one-line call into a -dm_note... method, so a crash in note code is the notes' own (Show Sticky Notes), not the desktop's.
// One DMDesktop is one desktop -- its folder, its places, its view -- so a later Spaces feature can keep one per desktop.
#define kDesktopDomain CFSTR("com.besiktasliseba.macstatusbar.desktop")
#include "../common/DesktopCheck.h"   // (iPadOS 17+: the check's verdict, read by Settings -- DMDesktopNewOSReady)
#include "../common/DesktopPlace.h"   // (where the icons go: the free spots, the grid, no room -- plain C, tested on the Mac)
#include "KeyboardDock.h"   // (when the Dock goes under our own on-screen keyboard -- plain C, tested on the Mac: tools/test-kbdock.sh)
#include "../common/DesktopRename.h"  // (the window a name is typed in: its level and the field's place -- plain C, tested on the Mac: tools/test-deskrename.sh)
#include "../common/DesktopNames.h"   // (which icons show their name: the record kept by name -- Foundation only, tested on the Mac: tools/test-desktopnames.sh)
#include "../common/DesktopHold.h"    // (a hold's menu, and whose a touch is: decided once -- plain C, tested on the Mac: tools/test-desktophold.sh)
#include "../common/DesktopArrows.h"   // (the arrow keys move the selection, 1.8.4.2)
#include "../common/DesktopSettle.h"   // (an item still arriving is listed again until it has settled, 1.8.4.2)
#include "../common/DesktopIconSize.h"   // (Settings > Desktop > Icon Size, 1.7.5: the side in force and the cell -- plain C, tools/test-desktopiconsize.sh)
#include "../common/StickyNotes.h"   // (1.8.8.2 B74: MSBDStickyTypingAt, when the desktop's typing ends at a layout transition; tools/test-typingends.sh)
#include "../common/SmoothDrag.h"    // (1.8.9.2: smooth lift catch-up on desktop icon drags)

// Finite geometry checks for desktop views: rejects CGRectNull, CGRectInfinite (DBL_MAX), NaN, infinities, and empty or out-of-range rects.
static inline BOOL DMDesktopRectFinite(CGRect r) {
    return !CGRectIsNull(r) && !CGRectIsInfinite(r)
        && isfinite(r.origin.x) && isfinite(r.origin.y) && isfinite(r.size.width) && isfinite(r.size.height)
        && fabs(r.origin.x) <= 1e6 && fabs(r.origin.y) <= 1e6 && r.size.width >= 0.0 && r.size.height >= 0.0
        && r.size.width <= 1e6 && r.size.height <= 1e6;
}
static inline BOOL DMDesktopFrameOK(CGRect r) {
    return DMDesktopRectFinite(r) && !CGRectIsEmpty(r) && r.size.width > 0.0 && r.size.height > 0.0;
}

#ifndef MSBD_DMDESKTOP_DECLARED
@interface DMDesktopItemView : UIView
@property (nonatomic, strong) DMFinderItem *item;
@property (nonatomic, strong) UIImageView *icon;
@property (nonatomic, strong) UIView *back, *labelBack;   // (the selection: a dark rounded square behind the icon, a blue capsule behind the name)
@property (nonatomic, strong) UILabel *label;
@property (nonatomic) BOOL selected, dropTarget;
@property (nonatomic) BOOL nameHidden;   // (its name not shown -- its own Hide Name, or Settings' for every icon: DesktopNames.h; the icon keeps its place)
@property (nonatomic) CGFloat side;
@property (nonatomic, strong) UIColor *textColor;   // (the name's colour when not selected: the Home Screen's label colour)
- (void)dm_setDropHover:(BOOL)on;   // (Finder's drag over a folder here, Finder.h DMFDIconHover)
@end
#endif
static void DMDesktopAXOpen(DMDesktopItemView *v);   // (below, with DMDesktop)
@implementation DMDesktopItemView
// Assistive features (1.3.7, audit M-3): an icon is one element -- its name, its kind ("Folder", "PDF document"), a button, selected when it is in the
// desktop's selection --; using it opens it, as a double tap does (a single tap only selects, which VoiceOver's double tap would otherwise do).
- (BOOL)isAccessibilityElement { return YES; }
- (NSString *)accessibilityLabel { return self.item.display.length ? self.item.display : self.label.text; }
- (NSString *)accessibilityValue { return MSBDAXItemValue(self.item.kind, nil, nil); }
- (UIAccessibilityTraits)accessibilityTraits { return UIAccessibilityTraitButton | (self.selected ? UIAccessibilityTraitSelected : 0); }
- (BOOL)accessibilityActivate { DM_FEATURE_MARK("ax-desktop-icons"); DMDesktopAXOpen(self); return YES; }
- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    _back = [UIView new]; _back.backgroundColor = [UIColor colorWithWhite:0 alpha:0.28]; _back.layer.cornerRadius = 8.0; _back.layer.cornerCurve = kCACornerCurveContinuous; _back.hidden = YES;
    _icon = [UIImageView new]; _icon.contentMode = UIViewContentModeScaleAspectFit; _icon.accessibilityIgnoresInvertColors = YES;   // (Smart Invert leaves pictures as they are, like Apple's own icons: 1.3.3, audit L-3)
    _labelBack = [UIView new]; _labelBack.backgroundColor = [UIColor systemBlueColor]; _labelBack.hidden = YES;
    _label = [UILabel new]; _label.textAlignment = NSTextAlignmentCenter; _label.lineBreakMode = NSLineBreakByTruncatingTail; _label.numberOfLines = 1;
    for (UIView *v in @[_back, _icon, _labelBack, _label]) { v.userInteractionEnabled = NO; [self addSubview:v]; }
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat sc = MSBDScreenScaleForView(self);
    CGFloat w = self.bounds.size.width, s = self.side;
    if (!(isfinite(w) && isfinite(s) && w > 4.0 && s > 0.0)) return;
    CGRect icf = MSBDPixelSnapRect(CGRectMake((w - s) / 2.0, 2.0, s, s), sc);
    CGRect bkf = MSBDPixelSnapRect(CGRectInset(icf, -4.0, -4.0), sc);
    if (DMDesktopFrameOK(icf)) _icon.frame = icf;
    if (DMDesktopFrameOK(bkf)) _back.frame = bkf;
    CGFloat lh = ceil(_label.font.lineHeight) + 2.0;
    CGFloat fitW = [_label sizeThatFits:CGSizeMake(CGFLOAT_MAX, lh)].width;
    CGFloat tw = MIN(w - 2.0, (isfinite(fitW) ? ceil(fitW) : 0.0) + 10.0);
    CGRect lbf = MSBDPixelSnapRect(CGRectMake(1.0, CGRectGetMaxY(_icon.frame) + 4.0, w - 2.0, lh), sc);
    CGRect lbb = MSBDPixelSnapRect(CGRectMake((w - tw) / 2.0, _label.frame.origin.y, tw, lh), sc);
    if (DMDesktopFrameOK(lbf)) _label.frame = lbf;
    if (DMDesktopFrameOK(lbb)) _labelBack.frame = lbb;
    if (isfinite(lh) && lh > 0.0) _labelBack.layer.cornerRadius = lh / 2.0;
}
- (void)setSelected:(BOOL)sel { _selected = sel; [self dm_look]; }
- (void)setNameHidden:(BOOL)h { if (h == _nameHidden) return; _nameHidden = h; [self dm_look]; }
- (void)dm_setDropHover:(BOOL)on { _dropTarget = on; [self dm_look]; }
- (void)dm_look {   // (selected, or a folder taking a drag: as a Mac's desktop shows it)
    BOOL lit = _selected || _dropTarget;
    _back.hidden = !lit;
    _label.hidden = _nameHidden;   // (the name only: the frame, and so the icon's place and its touch area, stay; VoiceOver reads the name still)
    _labelBack.hidden = !_selected || _nameHidden;
    _label.layer.shadowOpacity = _selected ? 0.0 : 1.0;
    _label.textColor = _selected ? [UIColor whiteColor] : (_textColor ?: [UIColor whiteColor]);
}
@end

// A pointer's click, whatever type its touch has: here a mouse / trackpad click reaches SpringBoard as a DIRECT touch (type 0, from the pointer's
// own HID sender, iPadOS 15.6.1 3 Oct) -- held to a finger's rule (hold first) a click-drag on the empty desktop never drew the rectangle. The event says it:
// a pressed button in -[UIEvent buttonMask] (pointer events only), or the touch's own -_isPointerTouch.
static NSInteger DMDesktopButtons(UIEvent *e) { if (@available(iOS 13.4, *)) return (NSInteger)e.buttonMask; return 0; }
static BOOL DMDesktopHIDFromPointer(UIEvent *e) {   // (the touch's raw HID event carries a pointer event as a child: type 17, see DMHIDTouchDesc)
    static CFArrayRef (*kids)(void *); static uint32_t (*type)(void *); static dispatch_once_t once;
    dispatch_once(&once, ^{ void *iokit = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY); kids = dlsym(iokit, "IOHIDEventGetChildren"); type = dlsym(iokit, "IOHIDEventGetType"); });
    SEL hs = NSSelectorFromString(@"_hidEvent");
    void *h = e && [e respondsToSelector:hs] ? ((void *(*)(id, SEL))objc_msgSend)(e, hs) : NULL;
    if (!h || !kids || !type) return NO;
    CFArrayRef k = kids(h);
    for (CFIndex i = 0; k && i < CFArrayGetCount(k) && i < 8; i++) if (type((void *)CFArrayGetValueAtIndex(k, i)) == 17) return YES;
    return NO;
}
static BOOL DMDesktopPointerTouch(UITouch *t, UIEvent *e) {
    if (t.type == UITouchTypeIndirectPointer || DMDesktopButtons(e) != 0 || DMDesktopHIDFromPointer(e)) return YES;
    SEL s = NSSelectorFromString(@"_isPointerTouch");
    BOOL p = NO; @try { if ([t respondsToSelector:s]) p = ((BOOL (*)(id, SEL))objc_msgSend)(t, s); } @catch (NSException *x) {}
    return p;
}
static BOOL gDesktopOn = YES;   // (Settings > Desktop > Show Desktop Icons; with Finder on. On the Status Bar page until 1.7.5, same key)
static BOOL gDesktopHideNames = NO;   // (Settings > Desktop > Hide Desktop Icon Names: every icon without its name, DesktopNames.h)
static double gDesktopIconSize = 0;   // (Settings > Desktop > Icon Size, 1.7.5: points, 0 = never set -- the Home Screen's size, as always)
static BOOL gDesktopNotesOn = YES;    // (Settings > Desktop > Show Sticky Notes, 1.8.8.1: on unless set; with the desktop on -- DesktopNotes.h)
// (for the untested-iPadOS diagnostics, DMDesktopDiag: what the last measure read from the Home Screen -- 1 the names' font, 2 their colours,
//  4 an app icon view to read them from, 8 the picture size from an icon view -- and where the folders' picture came from: 4 drawn, the folder
//  icon of 1.4 (1-3 were the Files app's Home Screen icon, iOS's own Files icon, none, before it was drawn))
static int gDesktopLookRead, gDesktopFolderFrom;
#ifndef MSBD_DMDESKTOP_DECLARED
@interface DMDesktop : UIView <UIGestureRecognizerDelegate, UITextFieldDelegate, UIContextMenuInteractionDelegate, DMQuickLookBrowser>
@property (nonatomic, copy) NSString *folder;
- (instancetype)initWithFolder:(NSString *)folder;
- (void)dm_tick;
- (void)dm_detach;
- (void)dm_teardown;
- (BOOL)dm_shownAt:(CGPoint)sp;
- (DMDesktopItemView *)dm_itemViewAtScreen:(CGPoint)sp;
- (void)dm_takeDrop:(DMFDrag *)d at:(CGPoint)sp into:(NSString *)dest ontoFolder:(BOOL)ontoFolder;
- (void)dm_touchBegan:(UITouch *)t;
- (void)dm_event:(UIEvent *)e;
- (BOOL)dm_touchIsOursFor:(UIGestureRecognizer *)g;
- (void)dm_touchGivenAwayFor:(UIGestureRecognizer *)g;
- (BOOL)dm_hasKeys;
- (BOOL)dm_ownsKeys;
- (void)dm_setHasKeys:(BOOL)has;
- (BOOL)dm_handleKey:(UIKey *)key;
- (void)dm_made:(NSArray<NSString *> *)paths;
- (void)dm_fitRenameField;
- (NSString *)dm_placeStringFor:(NSString *)path;
- (void)dm_applyNames;   // (each icon's name shown or not, after Settings' Hide Desktop Icon Names or an icon's own Hide Name changed)
- (void)dm_iconSizeChanged;   // (Settings' Icon Size changed -- live, while its slider is dragged: the icons, their cells and the grid follow)
- (void)dm_appIconsRedraw;    // (the app icons' pictures again: Settings' App Icon Corner Radius changed -- live, while its slider is dragged)
- (void)dm_themeRefreshed;    // (a theme engine refreshed its pictures: the Home Screen's shape read again, the app icons drawn again)
- (NSString *)dm_diagLine;   // (untested iPadOS diagnostics, DMDesktopDiag: where it sits and what it found there; names and numbers only)
- (void)dm_axOpen:(DMDesktopItemView *)v;
- (void)dm_foldersChanged:(NSSet<NSString *> *)folders;
- (void)dm_followPage;   // (its frame: its page of the screen, wherever page 1's list lies -- DMDesktopPageFrameIn)
- (BOOL)dm_typingNow;    // (1.8.8.1: a name is edited, or a sticky note is typed in -- DMDesktopTypingNow)
- (void)dm_typingEnd:(NSString *)why;   // (... and that ends: a rename keeps the typed name, as a click elsewhere does -- DMDesktopTypingEnd)
#if DEBUG
- (void)dm_debug:(NSString *)spec;
#endif
@end
#endif
// Sticky notes on the desktop (1.8.8.1): their state and every method of theirs, DesktopNotes.h (the crash map's stickyNotes target)
@class DMNotesState;
@interface DMDesktop (Notes) <UITextViewDelegate>
- (void)dm_noteInit;
- (void)dm_noteTick;
- (void)dm_noteLayoutIn:(CGRect)area;
- (void)dm_noteTakeInto:(DMPlacer *)pl;
- (void)dm_noteStoreChanged;
- (UIView *)dm_noteHitAt:(CGPoint)p;
- (BOOL)dm_noteAtScreen:(CGPoint)sp;
- (UIAction *)dm_noteNewRowAt:(CGPoint)sp;
- (void)dm_noteTap:(UITapGestureRecognizer *)g;
- (BOOL)dm_noteAXActivate:(UIView *)v;
- (BOOL)dm_noteActive;
- (void)dm_noteEnd:(NSString *)why;
- (void)dm_noteFit;
- (BOOL)dm_noteGripAt:(CGPoint)sp;
- (BOOL)dm_noteKey:(UIKey *)key;
- (void)dm_noteTouchBegan:(UITouch *)t;
- (void)dm_notePrefChanged;
- (BOOL)dm_noteTrackBegin:(UIView *)at at:(CGPoint)sp;
- (BOOL)dm_noteTracked;
- (double)dm_noteHoldToMove;
- (void)dm_noteBarFirstMove:(UITouch *)t;
- (void)dm_noteHoldCueFor:(UITouch *)t;
- (void)dm_noteTakeTouch:(UITouch *)t;
- (void)dm_noteTapDown:(UITouch *)t;
- (void)dm_noteRenameEnd:(BOOL)keep refocus:(BOOL)refocus;
- (void)dm_notePagesOff;
- (void)dm_noteMarkPagesDirty;
- (BOOL)dm_notePageShownFor:(NSString *)key;
- (BOOL)dm_noteLiftAt:(CGPoint)sp;
- (void)dm_noteDragTo:(CGPoint)sp;
- (void)dm_noteDropAt:(CGPoint)sp;
- (BOOL)dm_noteHoldMenuFor:(UITouch *)t;
- (BOOL)dm_noteOwnsMenu:(UIContextMenuInteraction *)i;
- (UIContextMenuConfiguration *)dm_noteConfigFor:(UIContextMenuInteraction *)i at:(CGPoint)loc;
- (NSString *)dm_noteDiag;
#if DEBUG
- (void)dm_noteDebug:(NSString *)arg;
#endif
@end
static BOOL DMStickyPref(void);   // (DesktopNotes.h: Show Sticky Notes, read with the desktop's other switches)
// For the Dock (dock/Dock.x, found with dlsym): a gesture of the Home Screen's asks to begin -- is its touch the desktop's? (-dm_touchIsOursFor:)
__attribute__((visibility("default"))) BOOL MSBDDesktopTouchIsOurs(UIGestureRecognizer *g) { return gDesktop && g && [gDesktop dm_touchIsOursFor:g]; }
// For the native windows (NativeWindow.h, 1.7.8): the desktop is Finder's -- a touch on it keeps them active and in front, and it has the keys while
// it was clicked last; a native window made active takes them back.
static BOOL DMDesktopShownAtScreen(CGPoint sp) { return gDesktop && [gDesktop dm_shownAt:sp]; }
static CGFloat DMDesktopWindowLevel(void) { return gDesktop.window ? gDesktop.window.windowLevel : -2.0; }
static BOOL DMDesktopHasKeysNow(void) { return gDesktop && [gDesktop dm_hasKeys]; }
// (a sticky note being typed in ends then too, whether the desktop had the keys or not: with the keyboard's hide key it stays typed in without them,
//  the check's item 7)
static BOOL gDesktopKeysToNative;   // (the keys go to a native window being made active: not asked for an app's window, 385)
static void DMDesktopYieldKeys(void) { [gDesktop dm_noteEnd:@"a native window was made active"]; if (gDesktop && [gDesktop dm_ownsKeys]) { gDesktopKeysToNative = YES; [gDesktop dm_setHasKeys:NO]; gDesktopKeysToNative = NO; } }
// ... and the Dock's swipe down fired for that touch: the desktop lets it go (decided once per touch, DesktopHold.h -- 1.7.8).
__attribute__((visibility("default"))) void MSBDDesktopTouchGivenAway(UIGestureRecognizer *g) { if (gDesktop && g) [gDesktop dm_touchGivenAwayFor:g]; }
// ... and the Dock at a screen side moved the Home Screen's pages (Settings > Dock > Position, 1.8.2): the desktop stays on its page of the screen, in the same
// animation (DMDesktopPageFrameIn).
__attribute__((visibility("default"))) void MSBDDesktopFollowPage(void) { [gDesktop dm_followPage]; }

// SpringBoard's keyboard focus while a name is edited on the desktop (the Home Screen has no keyboard of its own), as the Dock's Downloads search
// takes it: given back when the editing ends.
static id gDesktopFocusLock;
static void DMKeyboardDockWatch(void);
static void DMDesktopTypingWatch(void);   // (below: SpringBoard's layout transitions end the typing for Spotlight and full screen, 1.8.8.2 B74)
#if MSBD_EXT15
// (a name or a note typed in on an external display -- MSBDDesktopDisplay.h, at this file's end: its desktop's own holder and its own focus lock)
static BOOL gDDTyping;
static UIView *MSBDDisplayDesktopTypeHost(void);
static BOOL MSBDDisplayDesktopFocus(BOOL take);
static BOOL MSBDDisplayDesktopNoteActivate(UIView *v);
#endif
static void DMDesktopFocus(BOOL take) {
    if (take) { DMKeyboardDockWatch(); DMDesktopTypingWatch(); }
#if MSBD_EXT15
    if (DM_DISPDESK && MSBDDisplayDesktopFocus(take)) return;
#endif
    if (!take) { id l = gDesktopFocusLock; gDesktopFocusLock = nil; MSBDFocusUnlock(l); return; }
    if (gDesktopFocusLock) return;
    NSString *how = nil;
    gDesktopFocusLock = MSBDFocusLock(gDesktop.window.windowScene, @"MacStatusBar Desktop", &how);   // (common/FocusLock.h: 15, 16/17, 18)
    DMLog([NSString stringWithFormat:@"[desktop] keyboard focus to SpringBoard while a name is edited: %@%@", gDesktopFocusLock ? NSStringFromClass([gDesktopFocusLock class]) : @"no lock", how ? [NSString stringWithFormat:@" (the %@ call)", how] : @""]);
}

// SpringBoard's keyboard focus while the desktop has the keys (an icon clicked or selected, a selection drawn, an icon's menu) and an app is in front:
// the hardware keys go to the app that has the keyboard focus, so Space -- Quick Look on the selected icon -- reached the app instead (it paused
// the music of an app with a window open, KT, 1.7.2 item 14). Taken the way Finder's windows take it (common/FocusLock.h), only with a hardware
// keyboard (no keys to route without one: an app's own on-screen keyboard is left alone), given back when the desktop loses the keys -- a touch
// elsewhere, another app coming to the front (Cmd-Tab, Spotlight, a link), the desktop going away. With no app in front SpringBoard has the keys
// anyway. Not the lock for a name being edited (gDesktopFocusLock: our own on-screen keyboard goes with that one).
static id gDesktopKeysLock;
static NSString *gDesktopKeysFront;   // (the app in front when it was taken: another one in front gives it back)
static NSString *gDesktopKeysHeld;    // (given back for the Lock Screen or the Cover Sheet: the app in front then, @"" for none; nil: nothing to take again)
// (no app active does not mean SpringBoard has the keys: after Home with a Zetsu window on the desktop, iPadOS 15.6.1, nothing is active and the window's scene keeps the
//  focus, "external scene with focus": the arrows and Space reached it, not the desktop)
static BOOL DMDesktopCoveredAt(CGPoint sp);   // (below: a window of any engine covers the point)
static BOOL DMDesktopKeysElsewhere(void) {
    id kfc = DMKeyboardFocusController();
    SEL s = NSSelectorFromString(@"externalSceneWithFocus");
    return kfc && [kfc respondsToSelector:s] && ((id (*)(id, SEL))objc_msgSend)(kfc, s) != nil;
}
static void DMDesktopKeysFocus(BOOL take) {
    if (!take) {
        id l = gDesktopKeysLock; gDesktopKeysLock = nil; gDesktopKeysFront = nil;
        if (l) {
            MSBDFocusUnlock(l); DMLog(@"[desktop] keyboard focus given back to the apps (the desktop no longer has the keys)");
            // (and to the window in front: with the lock gone SpringBoard's focus could stay with SpringBoard itself -- a click in the front
            //  window met the lock -- and the keys went on to the Home Screen behind the windows, 385; FrontWindowKeys.h)
            if (!gDesktopKeysToNative) MSBDCoreDeskFrontWindowTakesKeys(@"the desktop gave its keys back");
        }
        return;
    }
    NSString *front = [DMActiveApp() bundleIdentifier];
    if (MSBDKeysLocked()) { if (!gDesktopKeysHeld) gDesktopKeysHeld = front ?: @""; return; }   // (behind the Lock Screen or the Cover Sheet: with the screen, DMDesktopKeysForLock)
    if (gDesktopKeysLock || !DMHardwareKeyboardAttached() || (!front.length && !DMDesktopKeysElsewhere())) return;
    DM_FEATURE_MARK("desktop-keys-focus");
    NSString *how = nil;
    gDesktopKeysLock = MSBDFocusLock(gDesktop.window.windowScene, @"MacStatusBar Desktop selection", &how);
    gDesktopKeysFront = gDesktopKeysLock ? (front ?: @"") : nil;   // (@"": taken with no app active, DMDesktopKeysElsewhere; an app coming to the front still gives it back)
    DMLog([NSString stringWithFormat:@"[desktop] keyboard focus to SpringBoard while the desktop has the keys: %@%@", gDesktopKeysLock ? NSStringFromClass([gDesktopKeysLock class]) : @"no lock", how ? [NSString stringWithFormat:@" (the %@ call)", how] : @""]);
}
// The Lock Screen or the Cover Sheet comes and goes (common/LockedKeys.h, 1.9.5.2): a name or a sticky note being typed ends, its typing kept, as a click
// elsewhere ends it, and the focus the selection took is given back; the selection stays, and has the keys again with the screen while the same app
// is in front.
__attribute__((noinline)) static void DMDesktopKeysForLock(BOOL locked) {
    if (!gDesktop) { gDesktopKeysHeld = nil; return; }
    if (locked && !DMTestFlag("/tmp/msb-lockkeys-nogive")) {
        [gDesktop dm_typingEnd:@"the Lock Screen or the Cover Sheet shows"];
        if (!gDesktopKeysLock) return;
        DMLog(@"[lockkeys] the Lock Screen or the Cover Sheet shows: the desktop gives the keyboard back");
        gDesktopKeysHeld = gDesktopKeysFront ?: @"";
        id l = gDesktopKeysLock; gDesktopKeysLock = nil; gDesktopKeysFront = nil;
        MSBDFocusUnlock(l);
        return;
    }
    NSString *front = gDesktopKeysHeld; gDesktopKeysHeld = nil;
    if (!front) return;
    if ([gDesktop dm_ownsKeys] && [[DMActiveApp() bundleIdentifier] ?: @"" isEqualToString:front]) { DMDesktopKeysFocus(YES); return; }
    if ([gDesktop dm_ownsKeys]) [gDesktop dm_setHasKeys:NO];
    MSBDCoreDeskFrontWindowTakesKeys(@"the desktop had given its keys back for the Lock Screen");   // (as when it gives them back otherwise, 385)
}

// The Dock's window under the Home Screen's, for as long as any reason holds (a desktop menu is up, our own on-screen keyboard is up); its own
// level back when the last one goes, unless SpringBoard changed it meanwhile.
static NSMutableSet<NSString *> *gDockUnderReasons;
static __weak UIWindow *gDockLowered; static CGFloat gDockLevelWas, gDockLevelLow;
static BOOL DMDesktopDockIsUnder(void) { return gDockUnderReasons.count > 0; }   // (the status bar's tick keeps the Dock's floor aside meanwhile)
static void DMDesktopDockUnder(NSString *reason, BOOL on, CGFloat low) {
    static NSMutableDictionary<NSString *, NSNumber *> *reasonLevels;
    if (!gDockUnderReasons) gDockUnderReasons = [NSMutableSet set];
    if (!reasonLevels) reasonLevels = [NSMutableDictionary dictionary];
    if (on) { [gDockUnderReasons addObject:reason]; reasonLevels[reason] = @(low); }
    else { [gDockUnderReasons removeObject:reason]; [reasonLevels removeObjectForKey:reason]; }
    if (gDockUnderReasons.count) {
        double lvls[16]; int n = 0;
        for (NSString *r in gDockUnderReasons) { NSNumber *v = reasonLevels[r]; if (v && n < 16) lvls[n++] = v.doubleValue; }
        CGFloat want = n > 0 ? (CGFloat)MSBDDockUnderLowest(lvls, n) : low;
        // (the Dock part's floor first steps aside -- the Dock above an engine window over it, dock/Dock.x: its level hook turned this -3 into its
        //  1034 when the tick had not yet said a keyboard is up, and the Dock then stayed over our on-screen keyboard, its bottom row covered: Zetsu,
        //  a window over the Dock, Finder's search, Show Keyboard, iPadOS 15.6.1, 1.6.0. The tick keeps it aside while a reason holds: DMDesktopDockIsUnder)
        { static void (*reassert)(BOOL) = NULL; if (!reassert) reassert = (void (*)(BOOL))dlsym(RTLD_DEFAULT, "DMDockReassertLevel"); if (reassert && !DMTestFlag("/tmp/msb-dockunder-old")) reassert(YES); }
        if (gDockLowered) {
            if (fabs(gDockLevelLow - want) > 0.01 && fabs(gDockLowered.windowLevel - gDockLevelLow) < 0.01) { gDockLevelLow = want; gDockLowered.windowLevel = want; }
            return;
        }
        for (UIWindow *w in DMAllWindows()) if ([NSStringFromClass([w class]) isEqualToString:@"SBFloatingDockWindow"] && !w.hidden && w.windowLevel > want && (w.screen ?: [UIScreen mainScreen]) == [UIScreen mainScreen]) {   // (the iPad's: a display's Dock went down instead, and the iPad's stayed over our keyboard, 646)
            gDockLowered = w; gDockLevelWas = w.windowLevel; gDockLevelLow = want; w.windowLevel = want;
            DMLog([NSString stringWithFormat:@"[desktop] %@: the Dock's window from level %.1f to %.1f", reason, gDockLevelWas, want]);
            break;
        }
        return;
    }
    UIWindow *w = gDockLowered; gDockLowered = nil;
    if (w && fabs(w.windowLevel - gDockLevelLow) < 0.01) { w.windowLevel = gDockLevelWas; DMLog([NSString stringWithFormat:@"[desktop] %@ gone: the Dock's window back to level %.0f", reason, gDockLevelWas]); }
}
// One owner for the Dock window's level (1.8.8.2): the Dock part's Downloads panel puts back the level it saved when it opened as it closes
// (dock/Downloads.m -restoreHostWindowIfIdle, found with dlsym). While a reason here holds that window under the Home Screen, the level the panel
// gives back is the one it returns to when the last reason goes: kept here (YES), the window stays under. Set by the panel at once, it put the
// Dock back over our on-screen keyboard after Rename from the stack's item menu (25 over the keyboard's 8: its bottom row covered, iPadOS 16.7.7).
// NO: not held here (the panel sets it itself, as before).
__attribute__((visibility("default"))) BOOL MSBDDockLevelAfterKeyboard(UIWindow *w, CGFloat level) {
    if (!w || w != gDockLowered || fabs(w.windowLevel - gDockLevelLow) >= 0.01 || !DMDesktopDockIsUnder()) return NO;
    DMLog([NSString stringWithFormat:@"[desktop] the Downloads panel closed while the Dock is under the Home Screen (%@): it stays at %.0f, back to %.0f (not %.0f) when that ends",
        [gDockUnderReasons.allObjects componentsJoinedByString:@", "], gDockLevelLow, level, gDockLevelWas]);
    gDockLevelWas = level;
    return YES;
}
// A context menu in this window, open or still closing (UIKit's container stays until its close has played).
static BOOL DMDesktopMenuShown(UIWindow *w) {
    if (!w) return NO;
    NSMutableArray *names = [NSMutableArray array];
    DMCollectClassNames(w, 0, names);
    return [names containsObject:@"_UIContextMenuContainerView"];
}
// SpringBoard's own keyboard (a text window, Finder's fields, a name edited on the desktop) is put just above the window being typed in, so for
// our windows -- the Home Screen's (-2), the native windows' (6 when active) -- it was UNDER the Dock (25): the Dock's icons covered the
// keyboard's bottom row, its space bar included (iPadOS 16.7.7, measured with winlist: keyboard windows at 7 / 8). When an app shows its
// keyboard, the Dock goes away (Stage Manager hides the in-app Dock for it; a full-screen app has no Dock); for ours the Dock goes under the
// Home Screen while a docked on-screen keyboard is up for one of our fields (SpringBoard holding the keyboard focus for them, gNativeFocusLock /
// gDesktopFocusLock), and comes back as it hides. A hardware keyboard's bar, a floating or a split keyboard leave the Dock alone.
// What the keyboard announces is not enough on iPadOS 18: "Show Keyboard" from a hardware keyboard's bar menu announces a 3 pt keyboard with
// will-show and then grows it to the full one with a frame change alone (seen once) or with no notification at all (seen once): SpringBoard's
// own fields get their keyboard from the remote keyboard window, and the Dock stayed over its bottom row (iPadOS 18.5, 1.6.0). So the keyboard is
// also looked for where it is drawn: a host view in SpringBoard's keyboard windows across the whole width, down to the bottom edge, taller than
// 150 pt (DMDockedKeyboardShown) -- after every notification, again while the keyboard settles, and every 0.5 s while the Dock is under it.
MSBD_INTERNAL BOOL MSBDCC_DMBannerTyping(void);   // (MSBDControlCenterToday.x: a reply typed in a Mac banner)
static BOOL DMDesktopOwnKeyboard(void) { return gNativeFocusLock != nil || gDesktopFocusLock != nil || MSBDCC_DMBannerTyping(); }
static NSString *DMDesktopPlaceFor(NSString *path);
static void DMDesktopFoldersChanged(NSSet<NSString *> *folders);
static void DMDesktopKeyboardMoved(void);  // (a name being edited stays above it: -dm_fitRenameField)
static CGRect DMDockedKeyboardShown(BOOL *sawHost) {   // (screen points; empty when no docked keyboard shows. sawHost: any keyboard host on screen)
    Class host = objc_getClass("UIInputSetHostView");
    UIScreen *screen = [UIScreen mainScreen];
    CGRect bounds = screen.bounds, best = CGRectZero;
    if (sawHost) *sawHost = NO;
    if (!host) return best;
    for (UIWindow *w in DMAllWindows()) {
        if (w.hidden || w.alpha < 0.01 || (w.screen ?: screen) != screen) continue;   // (a display's keyboard is not the iPad's)
        NSString *c = NSStringFromClass([w class]);
        if (![c containsString:@"RemoteKeyboard"] && ![c containsString:@"TextEffects"]) continue;
        id<UICoordinateSpace> scr = (w.screen ?: screen).coordinateSpace;
        NSMutableArray<UIView *> *todo = [NSMutableArray arrayWithObject:w];
        while (todo.count) {
            UIView *v = todo.lastObject; [todo removeLastObject];
            for (UIView *sub in v.subviews) {
                if (sub.hidden || sub.alpha < 0.01) continue;
                if (![sub isKindOfClass:host] || DMKeyboardHostIsContainer(sub)) { [todo addObject:sub]; continue; }   // (a container: looked into)
                CGRect r = CGRectIntersection([sub convertRect:sub.bounds toCoordinateSpace:scr], bounds);
                if (CGRectIsNull(r) || r.size.height < 1.0) continue;
                if (sawHost) *sawHost = YES;
                if (MSBDKeyboardRectDocked(r, bounds.size) && r.size.height > best.size.height) best = r;
            }
        }
    }
    return best;
}
static BOOL gKeyboardNotedDocked = NO;
static CFTimeInterval gKeyboardNotedAt = 0;
static CGRect gOwnKeyboardNoted;   // (the frame the last notification gave, screen points; zero when none)
static NSTimer *gKeyboardDockTimer;
// The field being typed in is in the Dock's own window (the key window: the Downloads panel's search field, dock/Downloads.m, makes it key): the
// keyboard is the Dock's, put above that window, so the Dock does not go under it -- it did (our keyboard rule, with SpringBoard holding the keys
// for an active Finder window), and the panel with its results dropped under the windows while its search typed (iPadOS 16.7.7, 1.8.8.2).
static BOOL DMKeyboardForTheDock(void) {
    for (UIWindow *w in DMAllWindows()) if (w.isKeyWindow && !w.hidden && (w.screen ?: [UIScreen mainScreen]) == [UIScreen mainScreen] && [NSStringFromClass([w class]) isEqualToString:@"SBFloatingDockWindow"]) return YES;   // (the iPad's Dock: each display has its own key window)
    return NO;
}
static void DMKeyboardDockDecide(NSString *what) {
    BOOL own = DMDesktopOwnKeyboard(), sawHost = NO;
    CGRect shown = own ? DMDockedKeyboardShown(&sawHost) : CGRectZero;
    BOOL forDock = own && DMKeyboardForTheDock();
    BOOL under = MSBDKeyboardDockUnder(own && !forDock, !CGRectIsEmpty(shown), sawHost, gKeyboardNotedDocked, CACurrentMediaTime() - gKeyboardNotedAt);   // (KeyboardDock.h)
    BOOL was = [gDockUnderReasons containsObject:@"keyboard"];
    int dockSide = DMDockSideNow([UIScreen mainScreen].bounds.size);
    BOOL nativeFocus = gNativeFocusLock != nil && gNativeLayer && !gNativeLayer.hidden;
    CGFloat dockLow = (CGFloat)MSBDKeyboardOwnDockLevel(dockSide, nativeFocus, nativeFocus ? gNativeLayer.windowLevel : -2.0);
    DMDesktopDockUnder(@"keyboard", under, dockLow);   // (-3 at bottom; 5.5 / 25 at left or right so a side Dock never hides under the wallpaper)
    // (gOwnKeyboardFrame: our DOCKED keyboard only -- the drawn one, else the announced one while it counts. A hardware keyboard's bar (18: a
    //  71.5 pt strip as wide as the screen, clear but for its button) and 18's 3 pt placeholder leave it empty, as 15 does for the bar: a tap in
    //  that strip on an app window or the Dock is not one on our keyboard -- NativeWindow.h's DMPointOnOwnKeyboard then asks only the keyboard
    //  windows' narrow views, the bar's button and menu.)
    CGRect frame = !own ? CGRectZero : (!CGRectIsEmpty(shown) ? shown : (under ? gOwnKeyboardNoted : CGRectZero));
    if (!CGRectEqualToRect(frame, gOwnKeyboardFrame)) { gOwnKeyboardFrame = frame; DMDesktopKeyboardMoved(); }
    if (under != was) DMLog([NSString stringWithFormat:@"[kbdock] %@: the Dock %@ (keyboard drawn %@, announced docked %d)%@", what, under ? @"goes under our keyboard" : @"is back", NSStringFromCGRect(shown), gKeyboardNotedDocked,
        forDock ? @": the field typed in is the Dock's own (the Downloads panel's search)" : @""]);
    if (under && !gKeyboardDockTimer) {   // (while it is under: checked every 0.5 s)
        gKeyboardDockTimer = [NSTimer scheduledTimerWithTimeInterval:0.5 repeats:YES block:^(NSTimer *t) { DMKeyboardDockDecide(@"check"); }];
    } else if (!under && gKeyboardDockTimer) { [gKeyboardDockTimer invalidate]; gKeyboardDockTimer = nil; }
}
static void DMKeyboardDockNote(NSNotification *n, NSString *what) {
    NSValue *v = n.userInfo[UIKeyboardFrameEndUserInfoKey];
    CGRect f = [v isKindOfClass:[NSValue class]] ? v.CGRectValue : CGRectZero;
    // (SpringBoard is told the frame in the screen's fixed, portrait space: in landscape it read {360, 0, 408, 1024} on iPadOS 16.7.7)
    UIScreen *screen = [UIScreen mainScreen]; CGSize scr = screen.bounds.size;
    CGRect g = [screen.fixedCoordinateSpace convertRect:f toCoordinateSpace:screen.coordinateSpace];
    if (MSBDKeyboardNoteForeignScene(f, g, scr)) {
        if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[kbdock] %@: foreign-scene end %@ (screen %@) ignored", what, NSStringFromCGRect(f), NSStringFromCGRect(g)]);
        return;
    }
    gKeyboardNotedDocked = MSBDKeyboardNoteDocked(f, g, scr); gKeyboardNotedAt = CACurrentMediaTime();   // (KeyboardDock.h)
    CGRect onScreen = MSBDKeyboardNoteOnScreen(f, g, scr);
    gOwnKeyboardNoted = DMDesktopOwnKeyboard() ? onScreen : CGRectZero;
    if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[kbdock] %@: end %@ (screen %@), docked %d, ours %d", what, NSStringFromCGRect(f), NSStringFromCGRect(g), gKeyboardNotedDocked, DMDesktopOwnKeyboard()]);
    DMKeyboardDockDecide(what);
    for (NSNumber *after in @[@0.25, @0.6, @1.2])   // (the keyboard's own animation: the drawn keyboard settles after the notification)
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(after.doubleValue * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMKeyboardDockDecide(@"settled"); });
}
static void DMKeyboardDockWatch(void);
#if DEBUG
MSBD_INTERNAL void DMKeyboardDockWatchFlag(void) { DMKeyboardDockWatch(); }   // (debug trigger kbnotes)
#endif
static void DMKeyboardDockWatch(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
        [nc addObserverForName:UIKeyboardWillShowNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) { DMKeyboardDockNote(n, @"will show"); }];
        [nc addObserverForName:UIKeyboardWillChangeFrameNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) { DMKeyboardDockNote(n, @"frame change"); }];
#if DEBUG
        for (NSString *name in @[UIKeyboardDidChangeFrameNotification, UIKeyboardDidShowNotification, UIKeyboardDidHideNotification])
            [nc addObserverForName:name object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
                if (!DMTestFlag("/tmp/macstatusbar-debug")) return;
                NSValue *b = n.userInfo[UIKeyboardFrameBeginUserInfoKey], *e = n.userInfo[UIKeyboardFrameEndUserInfoKey];
                DMLog([NSString stringWithFormat:@"[kbdock] %@: begin %@ end %@, ours %d, local %@", [n.name stringByReplacingOccurrencesOfString:@"UIKeyboard" withString:@""], b ? NSStringFromCGRect(b.CGRectValue) : @"-", e ? NSStringFromCGRect(e.CGRectValue) : @"-", DMDesktopOwnKeyboard(), n.userInfo[UIKeyboardIsLocalUserInfoKey] ?: @"-"]);
            }];
#endif
        [nc addObserverForName:UIKeyboardWillHideNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
            if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[kbdock] will hide: end %@, ours %d", NSStringFromCGRect([n.userInfo[UIKeyboardFrameEndUserInfoKey] CGRectValue]), DMDesktopOwnKeyboard()]);
            gKeyboardNotedDocked = NO; gKeyboardNotedAt = CACurrentMediaTime();
            gOwnKeyboardNoted = CGRectZero;
            DMKeyboardDockDecide(@"will hide");   // (the drawn keyboard still counts while it goes: the checks after it give the Dock back)
            for (NSNumber *after in @[@0.25, @0.6, @1.2])
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(after.doubleValue * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMKeyboardDockDecide(@"settled"); });
        }];
    });
}

// ---- the window a name is typed in (1.6.0); the desktop's typing window, a name's or a sticky note's (1.8.8.1) ----
// UIKit puts SpringBoard's keyboard windows just above the window that holds the field being typed in (DesktopRename.h). The desktop is in the
// Home Screen's window (-2), under every app window and under the Dock, so a name edited there had its keyboard behind Stage Manager's windows
// (iPadOS 16.7.7: the text effects window at -1, the keyboard's at 0, the windows at 5) and a hardware keyboard's bar under the Dock, its keyboard
// button under the Downloads icon (iPadOS 15.6.1); the engines' window layer (1033) covered it the same way. Finder's fields are in our native layer,
// above the app windows while Finder is active, so their keyboard was in view. So while a name is edited its field is in a window of its own, at
// the very place under its icon, just above the app windows, the Dock and our native windows: the keyboard UIKit puts above that window is above
// all of them. Only the field takes touches there; everything else falls through to what is below, where a touch ends the editing as before.
// Without that window (its class missing) the field stays in the desktop, as before 1.6.0.
static UIWindow *gDesktopRenameWindow;
static UIView *gDesktopRenameRotator;   // (the field's container, turned to how the window lies on the screen: its points are the screen's)
// (1.8.8.1: every view of its own takes the touch -- the field and its parts, a sticky note being typed in and its grips, and what UIKit draws in
//  this window for them: the edit menu (Select All, Paste), the loupe. Only the field took it before, so a tap on that menu fell through to the
//  window below and ended the typing before the menu acted (sticky-notes.md Feasibility 2b). Never the window, its container, or a view about as
//  big as the screen -- UIKit's menu containers stay until their close has played: one would take every touch on the screen while the window
//  shows, the check's item 4 -- NativeWindow.h DMViewNearlyScreen)
static UIView *DMDesktopRenameHitTest(UIWindow *self, SEL _cmd, CGPoint p, UIEvent *e) {
    struct objc_super sup = { self, [self superclass] };
    UIView *hit = ((id (*)(struct objc_super *, SEL, CGPoint, UIEvent *))objc_msgSendSuper)(&sup, _cmd, p, e);
    if (!hit || hit == self || hit == gDesktopRenameRotator || DMViewNearlyScreen(hit)) return nil;
    return hit;
}
static BOOL DMDesktopRenameYes(id self, SEL _cmd) { return YES; }   // (it has to be able to become the key window, or the field never gets the keys)
// UIKit's edit menu over what is typed in this window follows it through a turn (1.8.8.2, seen on iPadOS 17.5.1: a desktop rename's Cut | Copy | AutoFill
// stayed where the field had been before the turn, pointing at nothing, while the field followed). In an app UIKit hides its edit menu and shows it
// again around its window's rotation; SpringBoard's scene never turns, our container does (DMDesktopRenameFit), so UIKit is never told. iPadOS 16
// and later: every edit menu interaction on the view being typed in, inside it or around it (UIEditMenuInteraction: UIKit's text interaction shows
// its menu with one) is asked to place its menu again, -updateVisibleMenuPositionAnimated:, which asks the text for its selection's place now and
// does nothing when no menu shows; iPadOS 15: UIMenuController's menu, when it shows, shown again from the selection's place. Looked up by name and
// shape (no hook, no new private call). Returns how many were asked.
// iPadOS 15 (1.8.8.3): UIKit hides UIMenuController's menu as the screen turns, before the typing window is told of the turn (15.6.1: never visible
// by the time it was followed, so it was never shown again and the field turned without it). When the typing window was last told of a turn
// (DMDesktopRenameTurned), and when that menu last began to hide while the typing window typed (its notification, DMDesktopEditMenuWatch).
// Once per turn (review 1.8.8.3): the turn the follow has shown the menu for (its told time) -- a close after that is the user's (a tap, a key
// typed) and is never undone by the follow 0.4 s on.
static CFTimeInterval gDesktopTurnToldAt = 0, gDesktopEditMenuHidAt = 0, gDesktopEditMenuTurnDone = 0;
__attribute__((noinline)) static int DMDesktopEditMenuFollow(UIView *typing) {
    if (!typing) return 0;
    Class emi = objc_getClass("UIEditMenuInteraction");
    if (emi) {
        SEL up = sel_registerName("updateVisibleMenuPositionAnimated:");
        Method m = class_getInstanceMethod(emi, up);
        NSMutableString *shape = [NSMutableString string];   // (the types without the frame offsets: "v@:B", a BOOL; "v@:c" where BOOL is a char, an Intel Mac)
        for (const char *t = m ? method_getTypeEncoding(m) : NULL; t && *t; t++) if (!isdigit((unsigned char)*t)) [shape appendFormat:@"%c", *t];
        if (![shape isEqualToString:@"v@:B"] && ![shape isEqualToString:@"v@:c"]) return 0;
        NSMutableArray<UIView *> *views = [NSMutableArray arrayWithObject:typing];
        for (UIView *a = typing.superview; a && ![a isKindOfClass:[UIWindow class]]; a = a.superview) [views addObject:a];
        int asked = 0;
        for (NSUInteger k = 0; k < views.count && k < 96; k++) {
            UIView *v = views[k];
            for (id i in v.interactions) if ([i isKindOfClass:emi]) { ((void (*)(id, SEL, BOOL))objc_msgSend)(i, up, NO); asked++; }
            if (v == typing || [v isDescendantOfView:typing]) [views addObjectsFromArray:v.subviews];
        }
        return asked;
    }
    UIMenuController *mc = [UIMenuController sharedMenuController];   // (iPadOS 15)
    // (shown, or hidden by this turn -- from 1 s before the typing window was told of it, within 1.5 s of that --: shown at the selection's place now)
    CFTimeInterval now = CACurrentMediaTime();
    BOOL thisTurn = gDesktopTurnToldAt > 0 && now - gDesktopTurnToldAt < 1.5;
    BOOL shown = mc.isMenuVisible, hidByTurn = !shown && thisTurn && gDesktopEditMenuTurnDone != gDesktopTurnToldAt && gDesktopEditMenuHidAt > 0 && gDesktopEditMenuHidAt >= gDesktopTurnToldAt - 1.0;
    if ((!shown && !hidByTurn) || ![typing conformsToProtocol:@protocol(UITextInput)]) return 0;
    id<UITextInput> text = (id<UITextInput>)typing;
    UITextRange *sel = text.selectedTextRange;
    if (!sel) return 0;
    CGRect r = sel.isEmpty ? [text caretRectForPosition:sel.start] : [text firstRectForRange:sel];
    UIView *from = [text respondsToSelector:@selector(textInputView)] ? text.textInputView : typing;
    if (!from || CGRectIsNull(r) || !isfinite(r.origin.x) || !isfinite(r.origin.y) || !isfinite(r.size.width) || !isfinite(r.size.height)) return 0;
    if (shown) [mc hideMenu];
    gDesktopEditMenuHidAt = 0;   // (a hide is undone once: the next turn's hide is its own)
    if (thisTurn) gDesktopEditMenuTurnDone = gDesktopTurnToldAt;   // (shown for this turn: a close after this is the user's, review 1.8.8.3)
    [mc showMenuFromView:from rect:r];
    return 1;
}
// (iPadOS 15, the typing window made: UIMenuController's menu beginning to hide while it types is noted for DMDesktopEditMenuFollow -- once)
static UIView *DMDesktopRenameTyping(void);
static void DMDesktopEditMenuWatch(void) {
    static dispatch_once_t once;
    if (objc_getClass("UIEditMenuInteraction")) return;   // (16 and later: the edit menu interactions follow, above)
    dispatch_once(&once, ^{
        [[NSNotificationCenter defaultCenter] addObserverForName:UIMenuControllerWillHideMenuNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
            if (DMDesktopRenameTyping()) gDesktopEditMenuHidAt = CACurrentMediaTime();
        }];
    });
}
// What is being typed in the typing window (a name's field, a note's text or its name): the first responder in it, or nil.
static UIView *DMDesktopRenameTyping(void) {
    UIWindow *w = gDesktopRenameWindow;
    if (!w || w.hidden) return nil;
    NSMutableArray<UIView *> *todo = [NSMutableArray arrayWithObject:w];
    for (NSUInteger k = 0; k < todo.count && k < 400; k++) { UIView *v = todo[k]; if (v.isFirstResponder) return v; [todo addObjectsFromArray:v.subviews]; }
    return nil;
}
static void DMDesktopRenameMenuFollow(void) {
    int asked = DMDesktopEditMenuFollow(DMDesktopRenameTyping());
    if (asked && DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[desktop] the edit menu asked to follow the field through the turn (%d)", asked]);
}
// SpringBoard's orientation window keeps its portrait bounds on iPadOS 16 while the scene is turned, and turns itself once it is the key window
// (our native layer and menu window do the same): the container is turned to how the window really lies on the screen, measured every time.
static void DMDesktopRenameFit(void) {
    UIWindow *w = gDesktopRenameWindow; UIView *r = gDesktopRenameRotator;
    if (!w || !r || w.hidden) return;
    CGSize screen = [UIScreen mainScreen].bounds.size, win = w.bounds.size;
    id<UICoordinateSpace> scr = [UIScreen mainScreen].coordinateSpace;
    CGPoint o = [w convertPoint:CGPointZero toCoordinateSpace:scr], x = [w convertPoint:CGPointMake(100, 0) toCoordinateSpace:scr];
    CGFloat angle = hypot(x.x - o.x, x.y - o.y) > 50.0 ? -round(atan2(x.y - o.y, x.x - o.x) / M_PI_2) * M_PI_2 : 0.0;
    BOOL turned = fabs(angle) > 0.01;
    CGAffineTransform t = turned ? CGAffineTransformMakeRotation(angle) : CGAffineTransformIdentity;
    CGRect b = CGRectMake(0, 0, turned ? screen.width : win.width, turned ? screen.height : win.height);
    if (!CGAffineTransformEqualToTransform(r.transform, t) || !CGRectEqualToRect(r.bounds, b)) {
        r.transform = CGAffineTransformIdentity; r.bounds = b; r.center = CGPointMake(win.width / 2.0, win.height / 2.0); r.transform = t;
        DMLog([NSString stringWithFormat:@"[desktop] rename window turned: container %@ angle %.0f (window %@, screen %@)", NSStringFromCGRect(b), angle * 180.0 / M_PI, NSStringFromCGSize(win), NSStringFromCGSize(screen)]);
        // (the field follows below; UIKit's edit menu over it once it has, and again after the turn's own animations: DMDesktopEditMenuFollow)
        dispatch_async(dispatch_get_main_queue(), ^{ DMDesktopRenameMenuFollow(); });
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMDesktopRenameMenuFollow(); });
    }
    [gDesktop dm_fitRenameField];
}
static void DMDesktopRenameLayout(UIWindow *self, SEL _cmd) {
    struct objc_super sup = { self, [self superclass] };
    ((void (*)(struct objc_super *, SEL))objc_msgSendSuper)(&sup, _cmd);
    DMDesktopRenameFit();
}
// A turn while a name or a note is typed (1.8.8.2): SpringBoard tells each of its orientation windows that shows of every turn of its interface
// (-[SBMainScreenActiveInterfaceOrientationWindow activeInterfaceOrientationDidChangeToOrientation:willAnimateWithDuration:fromOrientation:], read
// in the 17.6.1 and 18.2 decompiles: the window adds itself as SpringBoard's active orientation observer when it shows). The typing window can
// keep its bounds through a turn (iPadOS 16.7.7: {768, 1024} both ways), and then its own layout pass, the only place the container was fitted,
// did not come: the field and a note followed to their place but their text was drawn sideways (17.5.1 on its turn to landscape, 16.7.7 to
// portrait). The container is fitted again at the turn itself, after SpringBoard's own handling, again on the next main-queue turn (the screen's
// space turned by then) and in the window's next layout pass.
static NSString *DMDesktopTurnArgs(Method m) {   // (the call's argument and return types as one string, "v@:qdq" for SpringBoard's; nil: no method)
    if (!m) return nil;
    NSMutableString *t = [NSMutableString string];
    char *r = method_copyReturnType(m); [t appendString:r ? @(r) : @"?"]; free(r);
    for (unsigned i = 0; i < method_getNumberOfArguments(m); i++) { char *a = method_copyArgumentType(m, i); [t appendString:a ? @(a) : @"?"]; free(a); }
    return t;
}
#if DEBUG
static void DMDesktopTurnDockNote(NSString *when) {   // (debug: how iPadOS's Dock window lies at a turn while the desktop types -- B82's second part, read on the device)
    if (!DMTestFlag("/tmp/macstatusbar-debug")) return;
    SEL wio = NSSelectorFromString(@"_windowInterfaceOrientation"), dis = NSSelectorFromString(@"isDisablingInterfaceOrientationChanges"), aio = NSSelectorFromString(@"activeInterfaceOrientation");
    id app = [UIApplication sharedApplication];
    NSMutableString *o = [NSMutableString stringWithFormat:@"[desktop] at the turn (%@): SpringBoard's orientation %ld, screen %@", when,
        [app respondsToSelector:aio] ? ((long (*)(id, SEL))objc_msgSend)(app, aio) : -1L, NSStringFromCGSize([UIScreen mainScreen].bounds.size)];
    for (UIWindow *w in DMAllWindows()) {
        if (![NSStringFromClass([w class]) containsString:@"FloatingDock"]) continue;
        [o appendFormat:@"; %@ level %.0f hidden %d bounds %@ orientation %ld disabling %d", NSStringFromClass([w class]), w.windowLevel, w.hidden, NSStringFromCGSize(w.bounds.size),
            [w respondsToSelector:wio] ? ((long (*)(id, SEL))objc_msgSend)(w, wio) : -1L, [w respondsToSelector:dis] ? ((BOOL (*)(id, SEL))objc_msgSend)(w, dis) : -1];
    }
    DMLog(o);
}
#endif
static void DMDesktopRenameTurned(UIWindow *self, SEL _cmd, long long to, double duration, long long from) {
    struct objc_super sup = { self, [self superclass] };
    ((void (*)(struct objc_super *, SEL, long long, double, long long))objc_msgSendSuper)(&sup, _cmd, to, duration, from);
    if (self != gDesktopRenameWindow || self.hidden) return;
    gDesktopTurnToldAt = CACurrentMediaTime();   // (iPadOS 15: UIKit's edit menu, hidden by this turn, is shown again: DMDesktopEditMenuFollow)
    DMLog([NSString stringWithFormat:@"[desktop] the typing window is told of the turn %lld -> %lld (window %@): its container fitted again", from, to, NSStringFromCGSize(self.bounds.size)]);
    DMDesktopRenameFit();
    [self setNeedsLayout];
#if DEBUG
    DMDesktopTurnDockNote(@"told");
#endif
    dispatch_async(dispatch_get_main_queue(), ^{
        DMDesktopRenameFit();
#if DEBUG
        DMDesktopTurnDockNote(@"after");
#endif
    });
}
// Just above every window the keyboard must not be under: the Dock, the engines' app windows (Stage Manager's switcher window, Aerial's and
// MilkyWay's layer, Zetsu's windows), our native layer while it shows -- whatever level each has right now.
static CGFloat DMDesktopRenameLevel(void) {
    CGFloat levels[32]; int n = 0;
    for (UIWindow *w in DMAllWindows()) {
        if (n >= 32) break;
        if (w.hidden || w == gDesktopRenameWindow) continue;
        NSString *c = NSStringFromClass([w class]);
        if (w == gNativeLayer || [c isEqualToString:@"SBFloatingDockWindow"] || [c isEqualToString:@"SBMainSwitcherWindow"] || [c isEqualToString:@"AerialWindow"]
            || [c isEqualToString:@"AXPassthroughWindow"] || [c containsString:@"MilkyWay"] || DMIsZetsuWindow(w)) levels[n++] = w.windowLevel;
    }
    return MSBDRenameHostLevel(levels, n, kMenuWindowLevel);
}
// The typing window can be had here: made already, or its class and initializer are there (a sticky note needs it: New Sticky Note is greyed without).
static BOOL DMDesktopTypingWindowCan(void) {
#if DEBUG
    if (DMTestFlag("/tmp/msb-rename-in-desktop")) return NO;   // (debug: the field in the desktop, as before 1.6.0 -- for comparisons)
#endif
    if (gDesktopRenameWindow) return YES;
    Class base = objc_getClass("SBMainScreenActiveInterfaceOrientationWindow");
    return base && [base instancesRespondToSelector:NSSelectorFromString(@"initWithRole:debugName:")];
}
// The container the field goes in, its window shown at its level; nil: no such window here (the field then stays in the desktop).
static UIView *DMDesktopRenameHost(void) {
#if MSBD_EXT15
    if (DM_DISPDESK && gDDTyping) return MSBDDisplayDesktopTypeHost();
#endif
    if (!DMDesktopTypingWindowCan()) { DMLog(@"[desktop] rename window: the window class or initializer is missing (the field stays in the desktop)"); return nil; }
    if (!gDesktopRenameWindow) {
        @try {
            Class base = objc_getClass("SBMainScreenActiveInterfaceOrientationWindow");
            SEL initRole = NSSelectorFromString(@"initWithRole:debugName:");
            Class sub = objc_getClass("MSBDesktopRenameWindow");
            if (!sub) {
                sub = objc_allocateClassPair(base, "MSBDesktopRenameWindow", 0);
                if (!sub) return nil;
                class_addMethod(sub, @selector(hitTest:withEvent:), (IMP)DMDesktopRenameHitTest, "@@:{CGPoint=dd}@");
                class_addMethod(sub, @selector(canBecomeKeyWindow), (IMP)DMDesktopRenameYes, "B@:");
                class_addMethod(sub, NSSelectorFromString(@"_canBecomeKeyWindow"), (IMP)DMDesktopRenameYes, "B@:");
                class_addMethod(sub, @selector(layoutSubviews), (IMP)DMDesktopRenameLayout, "v@:");
                SEL turnSel = NSSelectorFromString(@"activeInterfaceOrientationDidChangeToOrientation:willAnimateWithDuration:fromOrientation:");
                Method turn = class_getInstanceMethod(base, turnSel);
                NSString *turnArgs = DMDesktopTurnArgs(turn);
                if ([turnArgs isEqualToString:@"v@:qdq"]) class_addMethod(sub, turnSel, (IMP)DMDesktopRenameTurned, method_getTypeEncoding(turn));
                else DMLog([NSString stringWithFormat:@"[desktop] rename window: SpringBoard's turn call is %@ here: fitted in its own layout pass only", turnArgs ?: @"missing"]);
                objc_registerClassPair(sub);
            }
            UIWindow *w = ((id (*)(id, SEL, id, id))objc_msgSend)([sub alloc], initRole, @"SBFTraitsParticipantRoleRecordingIndicator", @"MacStatusBarDesktopRename");
            if (!w) return nil;
            w.backgroundColor = [UIColor clearColor];
            w.hidden = YES;
            UIView *r = [UIView new]; r.backgroundColor = [UIColor clearColor];
            [w addSubview:r];
            gDesktopRenameRotator = r; gDesktopRenameWindow = w;
            DMDesktopEditMenuWatch();   // (iPadOS 15: a turn's hide of UIKit's edit menu is undone, 1.8.8.3)
            DMSnapInvalidate();
            DMLog([NSString stringWithFormat:@"[desktop] rename window made: %@ frame %@", NSStringFromClass([w class]), NSStringFromCGRect(w.frame)]);
        } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[desktop] rename window failed: %@", e]); return nil; }
    }
    DM_FEATURE_MARK("desktop-rename-window");
    UIWindow *w = gDesktopRenameWindow;
    CGFloat level = DMDesktopRenameLevel();
    if (fabs(w.windowLevel - level) > 0.01) w.windowLevel = level;
    if (w.hidden) w.hidden = NO;
    if (gDesktopRenameRotator.superview != w) [w addSubview:gDesktopRenameRotator];
    DMDesktopRenameFit();
    DMLog([NSString stringWithFormat:@"[desktop] the name is typed in its own window at level %.1f (above the apps, the Dock and our windows)", level]);
    return gDesktopRenameRotator;
}
static void DMDesktopRenameHostDone(void) {
    UIWindow *w = gDesktopRenameWindow;
    if (w && !w.hidden) w.hidden = YES;
}
// ---- the desktop's typing (1.8.8.1: a name edited on the desktop, or a sticky note typed in -- one or the other, in that one window) ----
static BOOL DMDesktopTypingNow(void);   // (below: a name or a note is being typed)
static BOOL DMStickyGripAt(CGPoint sp);   // (DesktopNotes.h: one of the note's resize grips is at that screen point)
// Is this SCREEN point what the typing window shows: the name's field (4 pt around it too, as before 1.8.8.1), the note being typed in with its
// grips, the edit menu or loupe UIKit draws in that window? Only on the iPad's screen, where that window is: a touch on the TV at the same numbers
// is not the typing's (the check's item 6).
__attribute__((noinline)) static BOOL DMDesktopTypingWindowTakes(CGPoint sp, UIScreen *screen) {
    UIWindow *w = gDesktopRenameWindow;
    if (!w || w.hidden || w.alpha < 0.01 || (screen && screen != [UIScreen mainScreen]) || !DMDesktopTypingNow()) return NO;
    id<UICoordinateSpace> scr = [UIScreen mainScreen].coordinateSpace;
    for (UIView *v in gDesktopRenameRotator.subviews)
        if ([v isKindOfClass:[UITextField class]] && !v.hidden && CGRectContainsPoint(CGRectInset([v convertRect:v.bounds toCoordinateSpace:scr], -4.0, -4.0), sp)) return YES;
    UIView *hit = nil;
    @try { hit = [w hitTest:[w convertPoint:sp fromCoordinateSpace:scr] withEvent:nil]; } @catch (NSException *e) { hit = nil; }
    return hit != nil;   // (the window answers only for its own views: DMDesktopRenameHitTest)
}
// The touch at this SCREEN point is the desktop's typing: on what its window shows (above), or a key of our own on-screen keyboard and what the
// keyboard's windows draw (its edit menu, dictation, emoji: NativeWindow.h DMPointOnOwnKeyboard). Asked where a touch begins: the desktop
// (-dm_touchBegan:) and the native windows (DMNativeTouchBegan): there a caret tap or a key over an active Finder window made Finder active, which
// took the keys and ended the typing (sticky-notes.md Feasibility 2a).
__attribute__((noinline)) static BOOL DMDesktopTypingTakes(CGPoint sp, UIScreen *screen) {
    if (!DMDesktopTypingNow() || (screen && screen != [UIScreen mainScreen])) return NO;
    return DMDesktopTypingWindowTakes(sp, screen) || DMPointOnOwnKeyboard(sp);
}
// A touch on the typing window's views, for SpringBoard's system gestures (StatusBar.x, DMNativeSysGestures). Stage Manager's window gestures see
// every touch through the system gesture window and only ask what window card lies under the finger: a tap on the field brought the app window
// under it forward (iPadOS 16.7.7, 1.6.0) -- they leave such a touch alone, as one on a native window; by the window's own hit test, so a tap on
// the edit menu drawn there is spared too (the check's item 3). Our keyboard's keys are not counted here: only the tap-to-front gesture leaves
// them (DMSMTapToFrontOnOwnKeyboard), the Home and App Switcher swipes from the bottom edge stay. *onGrip: on a sticky note's resize grip (the
// screen-edge pulls leave that drag to the note).
__attribute__((noinline)) static BOOL DMDesktopTypingTouch(UITouch *t, BOOL *onGrip) {
    if (onGrip) *onGrip = NO;
    if (!t || !DMDesktopTypingNow()) return NO;
    UIScreen *screen = t.window.screen ?: [UIScreen mainScreen];
    CGPoint p = t.window ? [t.window convertPoint:[t locationInView:t.window] toCoordinateSpace:screen.coordinateSpace] : [t locationInView:nil];
    if (!DMDesktopTypingWindowTakes(p, screen)) return NO;
    if (onGrip) *onGrip = DMStickyGripAt(p);
    return YES;
}
#if MSBD_EXT15
// The desktop of an external display (MSBDDesktopDisplay.h, included at this file's end): what this desktop asks it, and tells it.
static NSArray<DMFinderItem *> *MSBDDisplayDesktopLeaveOut(DMDesktop *asks, NSArray<DMFinderItem *> *items, NSDictionary *inodes);
static BOOL MSBDDisplayDesktopMade(NSArray<NSString *> *paths);
static void MSBDDisplayDesktopMenuRows(DMDesktop *asks, DMDesktopItemView *v, NSArray<DMFinderItem *> *sel, CGPoint sp, NSMutableArray *top, NSMutableArray *end);
static BOOL MSBDDisplayDesktopHas(NSString *name);
static void MSBDDisplayDesktopHiddenKept(DMDesktop *asks, NSSet<NSString *> *hidden, NSMutableSet<NSString *> *keep);
static void MSBDDisplayDesktopVolumes(DMDesktop *from);
static void MSBDDisplayDesktopNotes(void);
static void MSBDDisplayDesktopLookSoon(void);
static void MSBDDisplayDesktopTheme(void);
static void MSBDDisplayDesktopViewMenuFrom(UIView *button);
static BOOL MSBDDisplayDesktopViewMenu(BOOL *hasItems);
static BOOL MSBDDisplayDesktopCleanUp(BOOL onDisplay);
#if DEBUG
static void MSBDDisplayDesktopDebug(NSString *arg);
#endif
// (with the feature the instance variables are in a class extension, for this library only: the display's desktop is a subclass and reads them)
@interface DMDesktop ()
#else
@implementation DMDesktop
#endif
{   // (one brace for both, here and below: tools/ctornouikit-walk.py reads the file as text)
#if MSBD_EXT15
@package
#endif
    __weak UIView *_list;                                  // page 1's icon list (SBIconListView), our superview
    NSArray<DMFinderItem *> *_items, *_volItems;
    NSMutableDictionary<NSString *, DMDesktopItemView *> *_views;   // by name
    NSMutableDictionary<NSString *, NSArray<NSNumber *> *> *_places; // by name: @[fx, fy], the icon's centre as a fraction of the free area
    NSMutableSet<NSString *> *_hiddenNames;                // by name: the icons whose own Hide Name was chosen (DesktopNames.h)
    NSDictionary<NSString *, NSNumber *> *_inodes;         // by name, from the last listing (a rename keeps the place)
    NSSet<NSString *> *_fresh;                             // names new in the last listing
    NSMutableSet<NSString *> *_back;                       // names back from the Trash in the last listing (placed last)
    NSMutableOrderedSet<NSString *> *_sel;                 // selected paths
    dispatch_source_t _watch; BOOL _watchPending, _listing, _relist;
    NSSet<NSString *> *_noBundle; NSMutableSet<NSString *> *_drawnNoBundle; NSMutableDictionary<NSString *, NSNumber *> *_noBundleSince; NSMutableDictionary<NSString *, NSDictionary *> *_writing; BOOL _arrivingPending;   // (items still arriving: common/DesktopSettle.h)
    CGFloat _side, _cellW, _cellH; UIFont *_font; UIColor *_textColor, *_shadowColor;
    UIImage *_folderImage; CGFloat _folderImageSide;
    NSString *_iconSig; CFTimeInterval _sigAt, _listAt;
    BOOL _placeDirty; CGRect _placedArea; CGSize _placedCell; NSInteger _piled;   // (a layout pass only when what it depends on changed, see -dm_placeAgain)
    CGRect _areaSeen; CFTimeInterval _areaSeenAt;   // (the free area as last seen by the tick, and since when: a pass once it has settled, 1.8.8.2)
    BOOL _syncPending; NSUInteger _saveGen;
    BOOL _folderMissing, _listFailed; dev_t _watchDev; ino_t _watchIno; CFTimeInterval _watchCheckedAt;   // (the folder watched: which one, see -dm_tick)
    BOOL _editing, _hasKeys, _renameNew;
    NSString *_lastTapPath; CFTimeInterval _lastTapAt; BOOL _lastTapPointer;
    // an icon lifted by a drag (see -dm_event:)
    DMDesktopItemView *_armed; BOOL _lifted;
    NSArray<DMDesktopItemView *> *_dragViews; CGPoint _dragGrab, _dragTrueGrab, _dragLiftAt, _dragLiftBefore; double _dragLiftCaught; CGRect _dragUnion;
    DMFDrag *_drag;   // (Finder's drag that lift started: what its drop did, -dm_dragEnded)
    // the selection rectangle on the empty desktop: a pointer's drag, or a finger held 0.35 s and then moved
    UIView *_band; CGPoint _bandStart; NSOrderedSet<NSString *> *_bandBase;
    // a finger on the desktop, followed from SpringBoard's events (-dm_event:): held, then moved -- an icon's drag, or the rectangle
    __weak UITouch *_track; __weak DMDesktopItemView *_trackView; CGPoint _trackDown, _trackLast; CFTimeInterval _trackAt; int _trackMode; BOOL _trackPointer;   // (1 drag, 2 rectangle)
    __weak UITouch *_pressTouch;   // (the touch of the press followed last, kept past its end: the desktop tap that ends it is matched by it, 1.8.8.2)
    CFTimeInterval _touchBeganAt;  // (when any touch last began in SpringBoard: a note's bar tapped once types after the double tap's time only if none did, 1.8.8.2)
    CGPoint _trackRest; CFTimeInterval _trackRestAt;   // (where the finger last came to rest, and since when: -dm_holdCheck: opens no menu under a finger on its way)
    BOOL _trackSecondary;   // (the press is a pointer's secondary click: its menu is ours, over the windows -- see -contextMenuInteraction:configurationForMenuAtLocation:)
    BOOL _holdMenu;         // (a finger's hold opened our menu for this press, -dm_holdCheck:: a move now closes it and drags)
    BOOL _trackMoved;       // (this press went past its drag distance, whoever took it then: a tap it ends in never types in a sticky note, 1.8.8.2 B78)
    CFTimeInterval _ownMenuAt;   // (the press -- its _trackAt -- a pointer's menu of ours was opened for: once per press)
    NSInteger _trackFinger; NSTimeInterval _trackStamp;   // (the finger behind it, and the time of the last report of it used: see DMDesktopTouchFinger)
    MSBDTouchOwner _trackOwner;   // (whose the press is, decided once: the desktop's, or given away to the Dock's swipe down -- DesktopHold.h)
    // Haptic Touch menus (UIKit's, in our Mac look like the app icons' -- StatusBar.x's context menu theme): on each icon, and on the empty desktop
    UIContextMenuInteraction *_bgMenu; UIView *_bgAnchor;
    NSHashTable<UIGestureRecognizer *> *_menuGRs;           // (the menus' own gestures: never held up or cancelled by ours)
    __weak UIContextMenuInteraction *_menuOpen;
    __weak UIContextMenuInteraction *_menuClosing; CFTimeInterval _menuClosingAt;   // (a menu whose close is still playing, since when: -dm_menuLetsGo:)
    // icons that arrive soon after a drop or New Folder: placed where it happened
    CGPoint _arrivePoint; CFTimeInterval _arriveUntil; NSInteger _arriveLeft;
    NSArray<NSString *> *_selectWhenListed; NSString *_renameWhenListed;
    UITextField *_renameField; NSString *_renamePath; __weak UIWindow *_keyBefore; CGRect _renameHome;   // (_renameHome: screen points)
    BOOL _renamePlaced;   // (the field had its first place: later moves are animated)
    DMNotesState *_notes;   // (1.8.8.1: the sticky notes on this desktop -- DesktopNotes.h)
}
#if MSBD_EXT15
@end
@implementation DMDesktop
#endif
- (instancetype)initWithFolder:(NSString *)folder {
    if (!(self = [super initWithFrame:CGRectZero])) return nil;
    DM_FEATURE_MARK("desktop-icons");
    _folder = [folder copy];
    _views = [NSMutableDictionary dictionary]; _sel = [NSMutableOrderedSet orderedSet];
    self.backgroundColor = [UIColor clearColor];
    self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    CFPreferencesAppSynchronize(kDesktopDomain);
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("places"), kDesktopDomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    NSDictionary *stored = v ? CFBridgingRelease(v) : nil;
    _places = [NSMutableDictionary dictionary];
    if ([stored isKindOfClass:[NSDictionary class]]) for (NSString *k in stored) { NSArray *p = stored[k]; if ([k isKindOfClass:[NSString class]] && [p isKindOfClass:[NSArray class]] && p.count == 2) _places[k] = p; }
    CFPropertyListRef hn = CFPreferencesCopyValue(CFSTR("hiddenNames"), kDesktopDomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    _hiddenNames = DMNamesHiddenFromStored(hn ? CFBridgingRelease(hn) : nil);   // (the icons whose own Hide Name was chosen, by name)
    // icons: tap / double tap, a finger's hold-and-move (drag; holding still opens the Haptic Touch menu), a pointer's drag
    _menuGRs = [NSHashTable weakObjectsHashTable];
    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(dm_tap:)];
    tap.delegate = self; tap.name = @"dm.desktop.tap";
    if (@available(iOS 13.4, *)) tap.buttonMaskRequired = UIEventButtonMaskPrimary;
    [self addGestureRecognizer:tap];
    // (a finger's hold-and-move is followed from SpringBoard's events, -dm_event: -- a long press of ours could never begin next to UIKit's menu)
    // the empty desktop (gestures on the icon list itself, only for touches on its empty space): the selection rectangle -- a pointer's drag, or a
    // finger held 0.35 s and moved (a quicker swipe still turns the page) -- and its Haptic Touch menu (a held finger, or a right click)
    _bgMenu = [[UIContextMenuInteraction alloc] initWithDelegate:self];
    [self dm_noteInit];   // (its sticky notes' layer, under every icon; the store asked for)
    [self dm_volumesChanged];
    [self dm_watch];
    [self dm_list];
    return self;
}

// ---- where it is: page 1 of the Home Screen ----
// The desktop covers its page of the screen: the list's own bounds, or, where the list lies off its page (the Dock at a screen side moves each page's icon list
// away from it, dock/Dock.x DMDockSideHomeFrame), the page's place in the list -- so the files keep to the screen, and to the Dock's own rule, as ever.
// Worked out from `bounds`, `center`, and the scroll view's `bounds` and `contentOffset`, never through `list.frame` or `-convertRect:...` (`frame` and view
// conversions are undefined and become non-finite or CGRectInfinite when a 3D page-scroll tweak applies a perspective transform to `list.layer`).
static inline CGRect DMDesktopUntransformedFrameInSuperview(UIView *v) {
    if (!v) return CGRectZero;
    CGRect b = v.bounds;
    CGPoint c = v.center;
    if (!DMDesktopFrameOK(b) || !isfinite(c.x) || !isfinite(c.y) || fabs(c.x) > 1e6 || fabs(c.y) > 1e6) return CGRectZero;
    CGPoint a = v.layer ? v.layer.anchorPoint : CGPointMake(0.5, 0.5);
    CGFloat ax = (isfinite(a.x) && a.x >= 0.0 && a.x <= 1.0) ? a.x : 0.5;
    CGFloat ay = (isfinite(a.y) && a.y >= 0.0 && a.y <= 1.0) ? a.y : 0.5;
    CGRect r = CGRectMake(c.x - b.size.width * ax, c.y - b.size.height * ay, b.size.width, b.size.height);
    return DMDesktopFrameOK(r) ? r : CGRectZero;
}
static CGRect DMDesktopPageFrameIn(UIView *list) {
    if (!list) return CGRectZero;
    CGRect lb = list.bounds;
    if (!DMDesktopFrameOK(lb)) return CGRectZero;
    UIView *scroll = list.superview;
    if (![scroll isKindOfClass:[UIScrollView class]]) return lb;
    CGRect sb = scroll.bounds;
    CGFloat pw = sb.size.width;
    if (!DMDesktopFrameOK(sb) || !(pw >= 100.0)) return lb;
    CGRect lf = DMDesktopUntransformedFrameInSuperview(list);
    if (!DMDesktopFrameOK(lf)) return lb;
    CGPoint co = [(UIScrollView *)scroll contentOffset];
    CGFloat off = (isfinite(co.x) && fabs(co.x) <= 1e6) ? co.x : sb.origin.x;
    CGFloat lx = lf.origin.x;
    if (list.layer && !CATransform3DIsIdentity(list.layer.transform) && fabs(lx - off) < 1.0) {
        CGRect pinned = CGRectMake(lb.origin.x, lb.origin.y, pw, lb.size.height);
        return DMDesktopFrameOK(pinned) ? pinned : lb;
    }
    CGFloat px = round(lx / pw) * pw;
    CGRect r = CGRectMake(lb.origin.x + (px - lx), lb.origin.y, pw, lb.size.height);
    return DMDesktopFrameOK(r) ? r : lb;
}
// Page 1's icon list: the root folder view's own first icon list (-iconListViewAtIndex:0; the Today View page, when it is a page, is no icon list).
// Where that is not answered, the icon list (SBIconListView) in the root folder's scroll view (SBIconScrollView) nearest the start: the leftmost, the
// rightmost in a right-to-left language, where iPadOS lays the pages out from the right (iPadOS 16.7.7, Hebrew: page 1 at x 3072, page 4 at x 768 -- before
// 1.3.3 the desktop went on the last page there). Found once, checked on every tick (cheap), looked for again when it is gone.
// (SBIconController through DMSBManager: +sharedInstance on 15/16, as before; iPadOS 17+ only once SpringBoard has made it, +sharedInstanceIfExists
//  -- nil until then, and the next tick looks again)
static UIView *DMDesktopFindPageOne(void) {
    id ic = DMSBManager("SBIconController");
    UIViewController *rfc = DMCall(DMCall(ic, @"iconManager"), @"rootFolderController");
    if (![rfc isKindOfClass:[UIViewController class]] || !rfc.isViewLoaded) return nil;
    Class sc = objc_getClass("SBIconScrollView"), lc = objc_getClass("SBIconListView");
    if (!sc || !lc) return nil;
    {
        SEL rootView = NSSelectorFromString(@"rootFolderView"), folderView = NSSelectorFromString(@"folderView"), atIndex = NSSelectorFromString(@"iconListViewAtIndex:");
        id rfv = [rfc respondsToSelector:rootView] ? ((id (*)(id, SEL))objc_msgSend)(rfc, rootView) : [rfc respondsToSelector:folderView] ? ((id (*)(id, SEL))objc_msgSend)(rfc, folderView) : nil;
        UIView *first = [rfv respondsToSelector:atIndex] ? ((id (*)(id, SEL, unsigned long long))objc_msgSend)(rfv, atIndex, 0) : nil;
        if ([first isKindOfClass:lc] && !first.hidden && [first.superview isKindOfClass:sc]) return first;
    }
    NSMutableArray *todo = [NSMutableArray arrayWithObject:rfc.view];
    UIView *scroll = nil;
    for (int depth = 0; depth < 8 && todo.count && !scroll; depth++) {
        NSMutableArray *next = [NSMutableArray array];
        for (UIView *v in todo) { if ([v isKindOfClass:sc]) { scroll = v; break; } [next addObjectsFromArray:v.subviews]; }
        todo = next;
    }
    UIView *first = nil;
    BOOL rtl = scroll.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft;
    for (UIView *l in scroll.subviews) {
        if (![l isKindOfClass:lc] || l.hidden) continue;
        CGRect lf = DMDesktopUntransformedFrameInSuperview(l), ff = first ? DMDesktopUntransformedFrameInSuperview(first) : CGRectZero;
        if (!DMDesktopFrameOK(lf)) continue;
        if (!first || !DMDesktopFrameOK(ff) || (rtl ? lf.origin.x > ff.origin.x : lf.origin.x < ff.origin.x)) first = l;
    }
    return first;
}
static BOOL DMDesktopEditing(void) {
    id im = DMCall(DMSBManager("SBIconController"), @"iconManager");
    return [im respondsToSelector:@selector(isEditing)] && ((BOOL (*)(id, SEL))objc_msgSend)(im, @selector(isEditing));
}
// The empty desktop's Edit Home Screen (its menu, 1.7.2 item 15): jiggle mode through the icon manager's own switch, -[SBHIconManager setEditing:],
// only where it is there with the type it was checked to have (v20@0:8B16) -- else the row is left out.
static id DMDesktopHomeEditor(void) {
    id im = DMCall(DMSBManager("SBIconController"), @"iconManager");
    Method m = im ? class_getInstanceMethod([im class], @selector(setEditing:)) : NULL;
    return m && !strcmp(method_getTypeEncoding(m) ?: "", "v20@0:8B16") ? im : nil;
}
static void DMDesktopEditHomeScreen(void) {
    id im = DMDesktopHomeEditor();
    if (!im) return;
    DM_FEATURE_MARK("desktop-edit-home");
    DMLog(@"[desktop] Edit Home Screen (the empty desktop's menu)");
    ((void (*)(id, SEL, BOOL))objc_msgSend)(im, @selector(setEditing:), YES);
}
- (void)dm_detach {
    [self dm_noteEnd:@"the desktop was taken off its page"];
    [self dm_notePagesOff];   // (1.8.8.2 F36: the notes' layers on other pages go with it, put back by the next tick)
    [self dm_endRename:NO];
    [self dm_setHasKeys:NO];
    if (_bgMenu.view) { [_menuOpen dismissMenu]; [_bgMenu.view removeInteraction:_bgMenu]; }
    [self removeFromSuperview];
    _list = nil;
}
// Gone for good (Show Desktop Icons or Finder off): the folder's watch is cancelled -- a source released without it keeps its descriptor and its
// kernel event -- and the Dock is never left under the Home Screen for a menu of ours.
- (void)dm_teardown {
    [self dm_detach];
    if (_watch) { dispatch_source_cancel(_watch); _watch = nil; }
    DMDesktopDockUnder(@"menu", NO, 0);
}
- (void)dealloc { if (_watch) dispatch_source_cancel(_watch); }
- (void)dm_tick {
    if (gDesktopKeysLock && ![[DMActiveApp() bundleIdentifier] ?: @"" isEqualToString:gDesktopKeysFront]) {   // (another app came to the front: the keys are its)
        DMLog(@"[desktop] another app came to the front: the desktop's keys go");
        [self dm_setHasKeys:NO];
    }
    // (no app active and the desktop has the keys, but no lock yet: a window's scene took the focus back after the lock was asked for -- Quick Look closed
    //  and SpringBoard's focus went to the Zetsu window a moment later, review 1.8.4.2 pass 2 L1; DMDesktopKeysFocus returns at once when nothing is to be taken)
    if (_hasKeys && !gDesktopKeysLock && !DMActiveApp()) DMDesktopKeysFocus(YES);
    UIView *list = _list;
    BOOL ok = list && self.superview == list && list.window && list.superview;
    if (ok) {   // (still page 1: no list further left in the same scroll view -- a page was added, moved or hidden)
        static CFTimeInterval checked; if (CACurrentMediaTime() - checked > 2.0) { checked = CACurrentMediaTime();
            CGRect lf = DMDesktopUntransformedFrameInSuperview(list);
            if (DMDesktopFrameOK(lf)) for (UIView *o in list.superview.subviews) if (o != list && [o isKindOfClass:[list class]] && !o.hidden) {
                CGRect of = DMDesktopUntransformedFrameInSuperview(o);
                if (DMDesktopFrameOK(of) && of.origin.x < lf.origin.x) ok = NO;
            }
        }
    }
    if (!ok) {
        UIView *found = DMDesktopFindPageOne();
        if (found && found != list) {
            [self dm_detach];
            _list = found;
            if (DMDesktopFrameOK(DMDesktopPageFrameIn(found))) self.frame = DMDesktopPageFrameIn(found);
            [found insertSubview:self atIndex:0];   // (behind the app icons and widgets)
            [self dm_addMenu:_bgMenu to:found];
            _iconSig = nil;
            DMLog([NSString stringWithFormat:@"[desktop] on page 1 (%@ %@), %lu icons", NSStringFromClass([found class]), NSStringFromCGRect(found.bounds), (unsigned long)_items.count]);
            [self dm_placeAgain];
        }
        if (!found) { [self dm_noteTick]; return; }   // (1.8.8.1: page 1 torn down -- a full-screen window under the Stage Manager engine: a note being typed in ends)
    }
    // (jiggle mode: the desktop steps aside, the Home Screen is being arranged; the same while a Guided Access session keeps the iPad in one app --
    //  the files would open in other apps, and Guided Access does not know our icons: 1.3.7, audit M-7)
    BOOL guided = MSBDGuidedAccessActive();
    BOOL editing = DMDesktopEditing() || guided;
    if (editing != _editing) {
        _editing = editing;
        [self dm_noteMarkPagesDirty];
        if (editing) { [self dm_endRename:YES]; [_sel removeAllObjects]; [self dm_showSelection]; }
        self.userInteractionEnabled = !editing;
        for (UIGestureRecognizer *m in _menuGRs) if (m.view == _list) m.enabled = !editing;   // (jiggle mode: the empty page's long press is the Home Screen's again)
        [UIView animateWithDuration:0.2 animations:^{ self.alpha = editing ? 0.0 : 1.0; }];
        static BOOL asideForGuided = NO; if (editing) asideForGuided = guided;   // (the reason it began, for the line that says it ended)
        DMLog([NSString stringWithFormat:@"[desktop] %@ %@: icons %@", asideForGuided ? @"Guided Access" : @"stepping aside (Home Screen editing)", editing ? @"began" : @"ended", editing ? @"hidden" : @"back"]);
    }
    // (never left under the Home Screen for a menu that is gone: a close whose completion never came -- an interaction taken off its view while its
    //  menu closed, -dm_detach -- kept the Dock's window low until the next desktop menu closed; the same safety as the Home Screen icon menus')
    if (!_menuOpen && self.window && [gDockUnderReasons containsObject:@"menu"] && !(_menuClosing && CACurrentMediaTime() - _menuClosingAt < 1.0)
        && !DMDesktopMenuShown(self.window)) { DMDesktopDockUnder(@"menu", NO, 0); DMLog(@"[desktop] a menu went without its close finishing: the Dock back (safety reset)"); }
    [self dm_followPage];
    if (CACurrentMediaTime() - _sigAt > 1.0) {   // (an app icon or widget added, moved or removed on page 1: icons that would be under it move)
        _sigAt = CACurrentMediaTime();
        NSString *sig = [self dm_iconSignature];
        if (![sig isEqualToString:_iconSig]) { _iconSig = sig; [self dm_placeAgain]; }
        // (the free area changed and held -- the Dock measured after a respring, a taller Dock seen --: the pass that depends on it, page 1's notes
        //  and the icons, as another page's notes already follow it; 1.8.8.2, seen on iPadOS 17.5.1, common/StickyNotes.h MSBDStickyAreaSettled)
        if (MSBDStickyAreaSettled([self dm_area], &_areaSeen, &_areaSeenAt, _sigAt, _placedArea) && !_placeDirty) {
            _placeDirty = YES;
            DMLog([NSString stringWithFormat:@"[desktop] the free area settled at %@ (the last pass had %@): laid out again", NSStringFromCGRect(_areaSeen), NSStringFromCGRect(_placedArea)]);
        }
    }
    if (_placeDirty && !_editing && [self dm_pageShowing]) [self setNeedsLayout];   // (a pass held back while page 1 wasn't showing, or in jiggle mode)
    if (CACurrentMediaTime() - _watchCheckedAt > 2.0) {   // (the folder made again -- by the Files app, after it was removed elsewhere: watched and read again)
        _watchCheckedAt = CACurrentMediaTime();
        struct stat st;
        if (lstat(_folder.fileSystemRepresentation, &st) == 0 && S_ISDIR(st.st_mode) && (st.st_dev != _watchDev || st.st_ino != _watchIno)) {
            DMLog(@"[desktop] the Desktop folder is there again: watched and read again");
            [self dm_watch]; [self dm_list];
            _watchDev = st.st_dev; _watchIno = st.st_ino;   // (tried for this folder: not again every 2 s if it can't be watched)
        }
    }
    [self dm_noteTick];   // (a note being typed in: the ways that end it, the window's level; a store not readable yet)
}
- (void)setFrame:(CGRect)frame {
    if (!DMDesktopFrameOK(frame)) {
        if (CGRectIsEmpty(self.bounds) && DMDesktopRectFinite(frame)) [super setFrame:CGRectZero];
        return;
    }
    [super setFrame:frame];
}
- (void)dm_followPage {
    if (!_list || self.superview != _list) return;
    UIView *scroll = _list.superview;
    if ([scroll isKindOfClass:[UIScrollView class]] && _list.layer && !CATransform3DIsIdentity(_list.layer.transform) && DMDesktopFrameOK(self.frame)) {
        CGRect sb = scroll.bounds, lf = DMDesktopUntransformedFrameInSuperview(_list);
        CGPoint co = [(UIScrollView *)scroll contentOffset];
        CGFloat pw = sb.size.width, off = (isfinite(co.x) && fabs(co.x) <= 1e6) ? co.x : sb.origin.x;
        if (pw >= 100.0 && DMDesktopFrameOK(lf) && fabs(lf.origin.x - off) < 1.0) return;
    }
    CGRect f = DMDesktopPageFrameIn(_list);
    if (DMDesktopFrameOK(f) && !CGRectEqualToRect(self.frame, f)) self.frame = f;
}
- (NSArray<NSValue *> *)dm_occupied { return [self dm_occupiedIn:_list into:self]; }   // page 1's app icons, folders and widgets (icon views), a little larger: never under a desktop icon
// (any Home Screen page's, in any view's space: a page's sticky notes keep clear of that page's own, 1.8.8.2 F36)
- (NSArray<NSValue *> *)dm_occupiedIn:(UIView *)list into:(UIView *)space {
    NSMutableArray *a = [NSMutableArray array];
    if (!list || !space) return a;
    Class iv = objc_getClass("SBIconView");   // (not the list's invisible focus guides: they pushed icons off where they were dropped)
    for (UIView *v in list.subviews) if (v != self && !v.hidden && v.alpha > 0.01 && v.bounds.size.width > 8.0 && ((iv && [v isKindOfClass:iv]) || [NSStringFromClass([v class]) containsString:@"Widget"]))
        [a addObject:[NSValue valueWithCGRect:CGRectInset([list convertRect:v.frame toView:space], -4.0, -4.0)]];   // (in the desktop's own space: the page's)
    // the page dots (SpringBoard's scroll accessory, above the Dock): it is above the desktop and takes the touches there -- an icon placed on it
    // could not be pressed, a long press started the Home Screen's editing instead (iPadOS 16.7.7 landscape, dots at {444, 622, 136.5, 40})
    UIView *root = list.superview;
    while (root && ![NSStringFromClass([root class]) containsString:@"RootFolderView"]) root = root.superview;
    NSMutableArray<UIView *> *todo = root ? [NSMutableArray arrayWithArray:root.subviews] : [NSMutableArray array];
    for (NSUInteger k = 0; k < todo.count && k < 60; k++) {
        UIView *x = todo[k];
        if (x.hidden || x.alpha < 0.01) continue;
        if ([NSStringFromClass([x class]) containsString:@"ScrollAccessoryView"]) { if (x.bounds.size.width > 8.0) [a addObject:[NSValue valueWithCGRect:CGRectInset([x convertRect:x.bounds toView:space], -4.0, -4.0)]]; continue; }
        if (![x isKindOfClass:[UIScrollView class]]) [todo addObjectsFromArray:x.subviews];   // (not into the pages themselves)
    }
    return a;
}
- (NSString *)dm_iconSignature {
    NSMutableString *s = [NSMutableString stringWithFormat:@"%.0fx%.0f|", _list.bounds.size.width, _list.bounds.size.height];
    for (NSValue *r in [self dm_occupied]) { CGRect f = r.CGRectValue; [s appendFormat:@"%.0f,%.0f,%.0f,%.0f;", f.origin.x, f.origin.y, f.size.width, f.size.height]; }
    return s;
}
// The free area: the page minus the menu bar and the Dock (the native windows' desktop, which is the screen's: page 1 fills the screen).
// (a desktop not on its page yet -- made while page 1 is not there, its bounds still zero -- has an empty free area at its middle, never CGRectNull:
//  CGRectInset of a zero rect is CGRectNull, an infinite origin, and the sticky notes made then got frames that are not finite, 1.8.8.2)
// (1.8.8.4: and beside the Recent Windows Strip's band while the Home Screen keeps it, RecentStrip.h: the files and notes are shown beside it; their
//  saved places stay shares of the area without it, -dm_placesArea:, so nothing is rewritten and with the band gone they are back exactly)
- (CGRect)dm_area { return DMRStripHomeAreaBeside([self dm_areaBeforeStrip]); }
- (CGRect)dm_areaBeforeStrip {
    CGRect d = DMNativeDesktop(), b = self.bounds;
    CGRect a = CGRectIntersection(CGRectInset(d, 6.0, 4.0), b);
    if (!CGRectIsNull(a) && a.size.height >= 100.0) return a;
    CGRect in = CGRectInset(b, 6.0, 30.0);
    return CGRectIsNull(in) ? CGRectMake(CGRectGetMidX(b), CGRectGetMidY(b), 0, 0) : in;
}

// ---- looks: the Home Screen's own icon size and label ----
- (void)dm_measure {
    UIView *sample = nil;
    Class iv = objc_getClass("SBIconView");
    CGFloat best = 0;
    for (UIView *v in _list.subviews) {   // (an app icon's picture: the smallest square one -- a widget's is larger; it sits inside a container or two)
        if (!iv || ![v isKindOfClass:iv]) continue;
        NSMutableArray *q = [NSMutableArray arrayWithArray:v.subviews];
        for (NSUInteger k = 0; k < q.count && k < 40; k++) {
            UIView *c = q[k];
            if (![NSStringFromClass([c class]) containsString:@"IconImageView"]) { [q addObjectsFromArray:c.subviews]; continue; }
            CGSize z = c.bounds.size;
            if (fabs(z.width - z.height) < 1.0 && z.width > 20.0 && (!best || z.width < best)) { best = z.width; sample = v; }
            break;
        }
    }
    if (!best) { SEL s = NSSelectorFromString(@"iconImageSize"); if ([_list respondsToSelector:s]) best = ((CGSize (*)(id, SEL))objc_msgSend)(_list, s).width; }
    // (1.7.5: Settings' Icon Size when it was set, else the Home Screen's own size as always; the Home Screen's size is published for Settings' slider)
    _side = MSBDDesktopIconSide(gDesktopIconSize > 0, gDesktopIconSize, best, _side);
    if (best > 20.0) {
        static int homeToken = 0; static unsigned long long published = 0;
        unsigned long long st = MSBDDesktopHomeSideState(best);
        if (st != published && (homeToken || notify_register_check(MSBD_DESKTOP_HOMESIDE_STATE, &homeToken) == NOTIFY_STATUS_OK)) { notify_set_state(homeToken, st); published = st; }
    }
    UIFont *font = nil; UIColor *text = nil, *shadow = nil;
    @try {   // (the app names' own font and legibility colours, from an app icon of the page -- they follow the wallpaper, as the names do;
             //  asked from the icon view, not its label: with the names hidden the label has no parameters, iPadOS 15.6.1 3 Oct)
        id f = DMCall(sample, @"displayedLabelFont") ?: DMCall(sample, @"labelFont");
        id params = DMCall(sample, @"_labelImageParameters") ?: DMCall(DMCall(sample, @"labelView"), @"imageParameters");
        if (![f isKindOfClass:[UIFont class]]) f = DMCall(params, @"font");
        if ([f isKindOfClass:[UIFont class]]) font = f;
        SEL legSel = NSSelectorFromString(@"_legibilitySettingsWithParameters:");
        id leg = params && [sample respondsToSelector:legSel] ? ((id (*)(id, SEL, id))objc_msgSend)(sample, legSel, params) : DMCall(DMCall(sample, @"labelView"), @"legibilitySettings");
        id pc = DMCall(leg, @"primaryColor"); if ([pc isKindOfClass:[UIColor class]]) text = pc;
        id sc = DMCall(leg, @"shadowColor"); if ([sc isKindOfClass:[UIColor class]]) shadow = sc;
    } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[desktop] the app names' look could not be read: %@", e.reason]); }
    { static BOOL told; if (!told && sample) { told = YES; DMLog([NSString stringWithFormat:@"[desktop] the app names' look: font %@, colours %@", font ? @"read" : @"not readable (a stand-in)", text ? @"read" : @"stand-ins"]); } }
    if (sample) gDesktopLookRead = (font ? 1 : 0) | (text ? 2 : 0) | 4 | (best > 20.0 ? 8 : 0);
    {   // (1.7.9 item 4: the Home Screen's app icon shape, where Settings' App Icon Corner Radius starts -- read again when it can have changed)
        MSBDIconImageInfo home; NSString *from = DMDesktopHomeIconInfo(_list, sample, best, &home);
        BOOL engine = gDesktopHomeEngine;
        if (from) DMDesktopThemeCornerRead(home, from);
        if (gDesktopHomeEngine != engine && gDesktopAppCorner >= 0) [self dm_appIconsRedraw];   // (18: the Home Screen's icons were read after these were drawn)
    }
    _font = font ?: _font ?: [UIFont systemFontOfSize:12.0 weight:UIFontWeightMedium];
    _textColor = text ?: _textColor ?: [UIColor whiteColor];
    _shadowColor = shadow ?: _shadowColor ?: [UIColor colorWithWhite:0 alpha:0.5];
    double cw = 0, ch = 0; MSBDDesktopIconCell(_side, _font.lineHeight, &cw, &ch);   // (grid spacing and the name's width follow the icon: DesktopIconSize.h)
    _cellW = cw; _cellH = ch;
}
// Settings' Icon Size changed (1.7.5 item 4; one notification per 4 pt step while its slider is dragged): the new side at once -- cells, grid
// spacing and the names' width with it; the placing pass that the new cell brings keeps every stored place (an icon that no longer fits where it is
// goes to the nearest free spot for now, its place kept for when it fits again). The pictures scale meanwhile and are drawn again at the new size
// once the slider rests (0.3 s).
- (void)dm_iconSizeChanged {
    CGFloat before = _side;
    [self dm_measure];
    if (fabs(_side - before) < 0.01) return;
    DM_FEATURE_MARK("desktop-icon-size");
    DMLog([NSString stringWithFormat:@"[desktop] icon size %.1f -> %.1f pt (cell %.0f x %.0f)", before, _side, _cellW, _cellH]);
    for (DMDesktopItemView *v in _views.allValues) { v.side = _side; [v setNeedsLayout]; }
    [self dm_placeAgain];
    static NSUInteger gen = 0; NSUInteger mine = ++gen;
    __weak DMDesktop *ws = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        DMDesktop *s = ws; if (!s || mine != gen) return;
        for (DMFinderItem *it in [s dm_allItems]) { DMDesktopItemView *v = s->_views[it.name]; if (v) v.icon.image = [s dm_imageFor:it view:v] ?: v.icon.image; }
    });
}
// The app icons drawn again (1.7.9 item 4): Settings' App Icon Corner Radius changed (one notification per 1 % step while its slider is dragged --
// each picture is the app's picture before its mask, kept, with the new corner) or a theme engine refreshed its pictures. Folders and files stay.
- (void)dm_appIconsRedraw {
    NSUInteger n = 0;
    for (DMFinderItem *it in _items) {
        if (![it.name hasSuffix:@".app"]) continue;
        DMDesktopItemView *v = _views[it.name];
        if (!v) continue;
        v.icon.image = [self dm_imageFor:it view:v] ?: v.icon.image;
        n++;
    }
    DMLog([NSString stringWithFormat:@"[desktop] app icons drawn again (%lu): corner %@", (unsigned long)n, gDesktopAppCorner >= 0 ? [NSString stringWithFormat:@"%.2f of the side", gDesktopAppCorner] : @"the Home Screen's"]);
}
- (void)dm_themeRefreshed {
    [self dm_measure];   // (the Home Screen's shape: read again, DesktopCorner.h -- gDesktopCornerGen moved on)
    [self dm_appIconsRedraw];
}
// A folder's icon on the desktop: the macOS folder, drawn the same on every iPad (not the Files app's icon, which a theme or iOS itself changes) --
// MacFolder.h DMDesktopDrawFolder, the picture Finder's folders are drawn with too (1.8.7.4 round 2)
- (UIImage *)dm_folderImage {   // (made once per icon size)
    if (_folderImage && fabs(_folderImageSide - _side) < 0.5) return _folderImage;
    CGFloat s = _side;
    UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(s, s)];
    _folderImage = [r imageWithActions:^(UIGraphicsImageRendererContext *ctx) { DMDesktopDrawFolder(ctx.CGContext, s); }];
    _folderImageSide = s;
    gDesktopFolderFrom = 4;   // (drawn: for the untested-iPadOS diagnostics, DMDesktopDiag)
    return _folderImage;
}
- (UIImage *)dm_imageFor:(DMFinderItem *)it view:(DMDesktopItemView *)v {
    if ([it.name isEqualToString:@MSBD_VOL_KEY_IPAD]) return DMDeskIPadIcon(_side);
    if (MSBDVolIsExternalKey(it.name.UTF8String)) return DMDeskVolIcon(_side, it.path);
    if (it.dir && !it.package && ![it.name hasSuffix:@".app"]) return [self dm_folderImage];
    // (an app, once Settings' App Icon Corner Radius was moved: its picture with that corner -- never set, the Home Screen's look below, as always)
    if (gDesktopAppCorner >= 0) { UIImage *corner = DMDesktopAppCornerIcon(it, _side, gDesktopAppCorner); if (corner) return corner; }
    __weak DMDesktopItemView *wv = v; DMFinderItem *wit = it; CGFloat side = _side;
    UIImage *thumb = DMFinderThumb(it, side, ^{ DMDesktopItemView *x = wv; if (x && x.item == wit) x.icon.image = DMFinderThumb(wit, side, nil) ?: x.icon.image; });
    return thumb ?: DMFinderIconWithAlias(it, side);
}

// ---- the folder: listed, watched ----
- (void)dm_watch {
    if (_watch) { dispatch_source_cancel(_watch); _watch = nil; }
    int fd = open(_folder.fileSystemRepresentation, O_EVTONLY);
    if (fd < 0) return;
    struct stat st; if (fstat(fd, &st) == 0) { _watchDev = st.st_dev; _watchIno = st.st_ino; }
    dispatch_source_t src = dispatch_source_create(DISPATCH_SOURCE_TYPE_VNODE, (uintptr_t)fd, DISPATCH_VNODE_WRITE | DISPATCH_VNODE_DELETE | DISPATCH_VNODE_RENAME | DISPATCH_VNODE_LINK | DISPATCH_VNODE_EXTEND, dispatch_get_main_queue());
    if (!src) { close(fd); return; }
    __weak DMDesktop *ws = self;
    dispatch_source_set_event_handler(src, ^{   // (live: a change made by Finder, the Files app or any app shows at once; several in a row are read once)
        DMDesktop *s = ws; if (!s || s->_watchPending) return;
        s->_watchPending = YES;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            DMDesktop *s2 = ws; if (!s2) return;
            s2->_watchPending = NO;
            if (![[NSFileManager defaultManager] fileExistsAtPath:s2.folder]) { DMLog(@"[desktop] the Desktop folder is gone"); s2->_watchDev = 0; s2->_watchIno = 0; [s2 dm_watch]; }   // (watched again when it is back, -dm_tick)
            [s2 dm_list];
        });
    });
    dispatch_source_set_cancel_handler(src, ^{ close(fd); });
    dispatch_resume(src);
    _watch = src;
}
- (void)dm_list {
    if (_listing) { _relist = YES; return; }
    _listing = YES;
    NSString *folder = _folder;
    __weak DMDesktop *ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        struct stat fst; BOOL missing = lstat(folder.fileSystemRepresentation, &fst) != 0 || !S_ISDIR(fst.st_mode);
        NSArray<DMFinderItem *> *listed = missing ? nil : DMFinderList(folder, NO, NULL), *items = listed ?: @[];
        BOOL failed = !missing && !listed;   // (the folder there but not read: not taken for an empty desktop by the Hide Name record)
        NSMutableDictionary *inodes = [NSMutableDictionary dictionary], *returned = [NSMutableDictionary dictionary];
        NSMutableSet *noBundle = [NSMutableSet set];   // (a copied .app listed before its Info.plist has come: common/DesktopSettle.h)
        for (DMFinderItem *it in items) {
            if ([it.name hasSuffix:@".app"] && ![[NSDictionary dictionaryWithContentsOfFile:[it.path stringByAppendingPathComponent:@"Info.plist"]][@"CFBundleIdentifier"] isKindOfClass:[NSString class]]) [noBundle addObject:it.name];
            struct stat st; if (lstat(it.path.fileSystemRepresentation, &st) == 0) inodes[it.name] = @((unsigned long long)st.st_ino);
            char buf[64]; ssize_t n = getxattr(it.path.fileSystemRepresentation, kFinderDesktopPlaceAttr, buf, sizeof buf - 1, 0, XATTR_NOFOLLOW);   // (back from the Trash)
            if (n > 0) { buf[n] = 0; NSArray *q = [[NSString stringWithUTF8String:buf] componentsSeparatedByString:@","];
                if (q.count == 2) returned[it.name] = @[@(MAX(0.0, MIN(1.0, [q[0] doubleValue]))), @(MAX(0.0, MIN(1.0, [q[1] doubleValue])))]; }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            DMDesktop *s = ws; if (!s) return;
            s->_listing = NO;
            // (a Haptic Touch menu up or fading: its icon must stay in the window until it is gone -- UIKit raises otherwise, see
            //  DMWaitForContextMenu; the folder is read again then. SpringBoard's own app icon menus don't count: their icons are not ours)
            if (DMWaitForOwnMenus(@"desktop-list", ^{ [ws dm_list]; })) return;
            if (missing != s->_folderMissing) DMLog(missing ? @"[desktop] the Desktop folder is missing: no icons, their places kept" : @"[desktop] the Desktop folder is back");
            s->_folderMissing = missing; s->_listFailed = failed;
            s->_noBundle = noBundle;
            [s dm_setItems:items inodes:inodes returned:returned];
            if (s->_relist) { s->_relist = NO; [s dm_list]; }
        });
    });
}
- (NSArray<DMFinderItem *> *)dm_allItems {
    if (!_volItems.count) return _items ?: @[];
    if (!_items.count) return _volItems;
    return [_volItems arrayByAddingObjectsFromArray:_items];
}
- (void)dm_volumesChanged {
    if (DMWaitForOwnMenus(@"desktop-volumes", ^{ [self dm_volumesChanged]; })) return;
    NSMutableArray<DMFinderItem *> *vols = [NSMutableArray array];
    DMFinderItem *ipad = DMDeskIPadMakeItem();
    if (ipad) [vols addObject:ipad];
    [vols addObjectsFromArray:DMDeskVolMakeItems()];
    _volItems = vols;
    NSSet<NSString *> *volKeys = [NSSet setWithArray:[vols valueForKey:@"name"]];
    NSSet<NSString *> *volPaths = [NSSet setWithArray:[vols valueForKey:@"path"]];
    NSSet<NSString *> *filePaths = [NSSet setWithArray:[_items valueForKey:@"path"] ?: @[]];
    for (NSString *n in [_views allKeys]) {
        if (MSBDVolIsNonFileKey(n.UTF8String) && ![volKeys containsObject:n]) {
            [_views[n] removeFromSuperview];
            [_views removeObjectForKey:n];
        }
    }
    for (NSString *p in [[_sel array] copy]) {   // (a copy: an ordered set's array is the set itself)
        if (![volPaths containsObject:p] && ![filePaths containsObject:p]) [_sel removeObject:p];
    }
    [self dm_measure];
    for (DMFinderItem *it in vols) {
        DMDesktopItemView *v = _views[it.name];
        if (!v) {
            v = [[DMDesktopItemView alloc] initWithFrame:CGRectMake(0, 0, _cellW, _cellH)];
            _views[it.name] = v;
            [self addSubview:v];
            [self dm_addMenu:[[UIContextMenuInteraction alloc] initWithDelegate:self] to:v];
        }
        v.item = it; v.side = _side;
        v.label.font = _font; v.label.text = it.display;
        v.textColor = _textColor;
        v.label.layer.shadowColor = _shadowColor.CGColor; v.label.layer.shadowOffset = CGSizeMake(0, 1); v.label.layer.shadowRadius = 2.0;
        v.icon.image = [self dm_imageFor:it view:v];
        v.selected = [_sel containsObject:it.path];
        v.nameHidden = !DMNameShows(_hiddenNames, it.name, gDesktopHideNames);
        CGFloat wantAlpha = (MSBDVolIsExternalKey(it.name.UTF8String) && DMDriveEjecting(it.path)) ? 0.55 : 1.0;
        if (![_dragViews containsObject:v] && fabs(v.alpha - wantAlpha) > 0.01) v.alpha = wantAlpha;
    }
    _placeDirty = YES;
    [self setNeedsLayout];
#if MSBD_EXT15
    if (DM_DISPDESK) MSBDDisplayDesktopVolumes(self);   // (every desktop shows the drives)
#endif
}
- (void)dm_setItems:(NSArray<DMFinderItem *> *)items inodes:(NSDictionary *)inodes returned:(NSDictionary *)returned {
#if MSBD_EXT15
    if (DM_DISPDESK) items = MSBDDisplayDesktopLeaveOut(self, items, inodes);   // (an icon is on one desktop: what a display's desktop shows is left out here, TVDesktopRule.h)
#endif
    NSSet *names = [NSSet setWithArray:[items valueForKey:@"name"]];
    // (a rename, wherever it was made: the same file -- its inode -- under a new name keeps its place)
    NSMutableDictionary *byInode = [NSMutableDictionary dictionary];
    for (NSString *old in _inodes) if (![names containsObject:old] && _places[old]) byInode[_inodes[old]] = old;
    BOOL changed = NO;
    for (DMFinderItem *it in items) {
        if (_places[it.name] || !inodes[it.name]) continue;
        NSString *old = byInode[inodes[it.name]];
        if (old) { _places[it.name] = _places[old]; [_places removeObjectForKey:old]; changed = YES; DMLog(@"[desktop] a renamed icon keeps its place"); }
    }
    NSSet *before = [NSSet setWithArray:[_items valueForKey:@"name"] ?: @[]];
    NSMutableSet *fresh = [NSMutableSet set]; for (NSString *n in names) if (_items && ![before containsObject:n]) [fresh addObject:n];
    // (back from the Trash -- Undo, Put Back --: the place it had when it went, or the nearest free spot to it; the note is removed)
    for (NSString *n in returned) {
        if (![names containsObject:n]) continue;
        _places[n] = returned[n]; [fresh removeObject:n]; changed = YES;
        if (!_back) _back = [NSMutableSet set];
        [_back addObject:n];   // (placed after the icons already there: its old spot only if still free)
        NSString *path = [_folder stringByAppendingPathComponent:n];
        dispatch_async(DMFinderFileQueue(), ^{ removexattr(path.fileSystemRepresentation, kFinderDesktopPlaceAttr, XATTR_NOFOLLOW); });
        DMLog(@"[desktop] an icon back from the Trash takes its old place");
    }
    _fresh = fresh;   // (new since the last listing: a drop's icons go where it was dropped, even where an old place was kept for the name)
    // (an icon's own Hide Name: a rename made elsewhere keeps it -- the same inode under a new name --, an item gone from the desktop is forgotten;
    //  a listing that failed forgets nothing; slash-prefixed volume keys are preserved across file listings)
    NSMutableSet<NSString *> *volHidden = [NSMutableSet set];
    for (NSString *hk in _hiddenNames) if (MSBDVolIsNonFileKey(hk.UTF8String)) [volHidden addObject:hk];
#if MSBD_EXT15
    MSBDDisplayDesktopHiddenKept(self, _hiddenNames, volHidden);   // (and those of icons that are on a display now)
#endif
    BOOL namesDirty = DMNamesHiddenFollowListing(_hiddenNames, names, inodes, _inodes, _folderMissing || _listFailed);
    for (NSString *hk in volHidden) [_hiddenNames addObject:hk];
    if (namesDirty) [self dm_saveNames];
    _inodes = inodes;
    _items = items;
    for (NSString *n in [_views allKeys]) if (!MSBDVolIsNonFileKey(n.UTF8String) && ![names containsObject:n]) { [_views[n] removeFromSuperview]; [_views removeObjectForKey:n]; }
    NSSet *paths = [NSSet setWithArray:[items valueForKey:@"path"]];
    NSSet *volPaths = [NSSet setWithArray:[_volItems valueForKey:@"path"] ?: @[]];
    for (NSString *p in [[_sel array] copy]) if (![paths containsObject:p] && ![volPaths containsObject:p]) [_sel removeObject:p];
    if (_selectWhenListed.count) {   // (after a drop, New Folder, Undo: what was made is the selection, as on a Mac)
        NSMutableArray *got = [NSMutableArray array]; for (NSString *p in _selectWhenListed) if ([paths containsObject:p]) [got addObject:p];
        if (got.count) { _selectWhenListed = nil; [_sel removeAllObjects]; [_sel addObjectsFromArray:got]; }
    }
    if (changed || ![before isEqualToSet:names]) [self dm_savePlaces];   // (renames, arrivals and removals kept at once: a respring finds them)
    [self dm_measure];
    for (DMFinderItem *it in items) {
        DMDesktopItemView *v = _views[it.name];
        if (!v) {
            v = [[DMDesktopItemView alloc] initWithFrame:CGRectMake(0, 0, _cellW, _cellH)]; _views[it.name] = v; [self addSubview:v];
            [self dm_addMenu:[[UIContextMenuInteraction alloc] initWithDelegate:self] to:v];
            v.alpha = 0; [UIView animateWithDuration:0.2 animations:^{ v.alpha = 1; }];
        }
        BOOL newItem = v.item == nil || ![v.item.path isEqualToString:it.path] || ![v.item.date isEqual:it.date];
        BOOL noBundle = [_noBundle containsObject:it.name];
        if (!noBundle && [_drawnNoBundle containsObject:it.name]) { newItem = YES; [_drawnNoBundle removeObject:it.name]; DMLog(@"[desktop] an app listed while it was being copied: its picture drawn again"); }
        if (noBundle) { if (!_drawnNoBundle) _drawnNoBundle = [NSMutableSet set]; [_drawnNoBundle addObject:it.name]; }
        v.item = it; v.side = _side;
        v.label.font = _font; v.label.text = it.display;
        v.textColor = _textColor;
        v.label.layer.shadowColor = _shadowColor.CGColor; v.label.layer.shadowOffset = CGSizeMake(0, 1); v.label.layer.shadowRadius = 2.0;
        if (newItem || !v.icon.image) v.icon.image = [self dm_imageFor:it view:v];
        v.selected = [_sel containsObject:it.path];
        v.nameHidden = !DMNameShows(_hiddenNames, it.name, gDesktopHideNames);
    }
    _placeDirty = YES;
    [self setNeedsLayout];
    [self layoutIfNeeded];
    if (_renameWhenListed && _views[_renameWhenListed.lastPathComponent]) { NSString *r = _renameWhenListed; _renameWhenListed = nil; [self dm_beginRename:r]; }
    [self dm_listAgainWhileArriving];
}
// An item still being written is listed again until it has settled: the listing that finds its new date or its Info.plist draws its picture
// (common/DesktopSettle.h says why nothing else would). No listing at all once nothing is arriving.
- (void)dm_listAgainWhileArriving {
    NSTimeInterval now = [NSDate date].timeIntervalSince1970;   // (against the items' dates; how long things have lasted: a clock that can't be set back)
    CFTimeInterval mono = CACurrentMediaTime();
    if (!_writing) _writing = [NSMutableDictionary dictionary];
    if (!_noBundleSince) _noBundleSince = [NSMutableDictionary dictionary];
    NSSet *names = [NSSet setWithArray:[_items valueForKey:@"name"] ?: @[]];
    for (NSString *n in [_noBundleSince allKeys]) if (![_noBundle containsObject:n] || ![names containsObject:n]) [_noBundleSince removeObjectForKey:n];
    for (NSString *n in [_drawnNoBundle copy]) if (![names containsObject:n]) [_drawnNoBundle removeObject:n];
    for (NSString *n in [_writing allKeys]) if (![names containsObject:n] || mono - [_writing[n][@"l"] doubleValue] > MSBD_SETTLE_WRITE_FORGET) [_writing removeObjectForKey:n];
    BOOL arriving = NO;
    for (DMFinderItem *it in _items) {
        BOOL app = [it.name hasSuffix:@".app"], whole = ![_noBundle containsObject:it.name];
        if (app && !whole && !_noBundleSince[it.name]) _noBundleSince[it.name] = @(mono);
        double date = it.date.timeIntervalSince1970, writtenFor = 0; BOOL grew = NO;
        if (MSBDDesktopRecentlyWritten(now, date)) {   // (how long this item has been written to, and whether it's still growing: a document that autosaves stops counting, a download doesn't)
            NSDictionary *w = _writing[it.name];
            writtenFor = w ? mono - [w[@"t"] doubleValue] : 0;
            grew = w && it.size > [w[@"s"] unsignedLongLongValue];
            _writing[it.name] = @{@"t": w ? w[@"t"] : @(mono), @"s": @(it.size), @"l": @(mono)};
        }
        NSNumber *since = _noBundleSince[it.name];
        if (MSBDDesktopStillArriving(now, date, app, whole, since ? mono - since.doubleValue : 0, writtenFor, grew)) arriving = YES;
    }
    if (!arriving || _arrivingPending) return;
    _arrivingPending = YES;
    __weak DMDesktop *ws = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(MSBD_SETTLE_EVERY * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        DMDesktop *s = ws; if (!s) return;
        s->_arrivingPending = NO;
        [s dm_list];
    });
}
// Finder finished a move or copy that touched these folders: a long copy can settle after the listings above have stopped.
- (void)dm_foldersChanged:(NSSet<NSString *> *)folders { if ([folders containsObject:DMFinderNorm(_folder)] || [folders containsObject:DMFinderReal(_folder)]) [self dm_list]; }

// ---- placing the icons (DesktopPlace.h) ----
// One placer per pass, made once from page 1's app icons, widgets and page dots (and, outside a layout pass, the icons that stay put).
- (void)dm_placer:(DMPlacer *)pl area:(CGRect)area {
    NSArray<NSValue *> *occ = [self dm_occupied];
    CGRect *r = malloc(sizeof(CGRect) * MAX(1, occ.count));
    for (NSUInteger k = 0; k < occ.count; k++) r[k] = occ[k].CGRectValue;
    // (a right-to-left language: placed as a Mac does then, new icons from the top left -- the Home Screen's own icons start at the right there)
    DMPlacerInitDir(pl, area, _cellW, _cellH, r, (int)occ.count, self.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft);
    free(r);
    [self dm_noteTakeInto:pl];   // (icons keep clear of the sticky notes: soft rects, DesktopPlace.h nHard)
}
// A saved place is a share of this. With the Dock at a screen side (Settings > Dock > Position): the area as it would be with the Dock at the bottom, so the desktop's icons
// stay where they are (KT 5 Nov), and one that would lie under the Dock goes to the nearest free spot (the placer keeps to -dm_area); back at the bottom it returns.
- (CGRect)dm_placesArea:(CGRect)a {
    if (DMRStripHomeBandOn()) a = [self dm_areaBeforeStrip];   // (the Recent Windows Strip's band: places are shares of the area without it, 1.8.8.4)
    CGSize scr = [UIScreen mainScreen].bounds.size;
    if (!DMDockSideNow(scr)) return a;
    static double (*atBottom)(void) = NULL;
    if (!atBottom) atBottom = (double (*)(void))dlsym(RTLD_DEFAULT, "MSBDDockHeightAtBottom");
    double h = atBottom ? atBottom() : -1.0;
    if (!(h > 0.0)) return a;
    CGFloat top = DMTopLimit();
    CGRect r = CGRectIntersection(CGRectInset(CGRectMake(0, top, scr.width, scr.height - h - kMSBDDockSideGap - top), 6.0, 4.0), self.bounds);
    return CGRectIsNull(r) || r.size.height < 100.0 ? a : r;
}
- (CGPoint)dm_pointFor:(NSArray<NSNumber *> *)f area:(CGRect)a { a = [self dm_placesArea:a]; return CGPointMake(a.origin.x + f[0].doubleValue * a.size.width, a.origin.y + f[1].doubleValue * a.size.height); }
- (NSArray<NSNumber *> *)dm_fractionFor:(CGPoint)c area:(CGRect)a { a = [self dm_placesArea:a]; return @[@(MAX(0.0, MIN(1.0, (c.x - a.origin.x) / MAX(1.0, a.size.width)))), @(MAX(0.0, MIN(1.0, (c.y - a.origin.y) / MAX(1.0, a.size.height))))]; }
// The icons are placed again when something a pass depends on changed -- the files, page 1's app icons and widgets, the page's size, an icon's
// size, a drag that ended --, not on every layout UIKit asks for (adding the selection rectangle, the rename field or a menu's anchor lays the
// view out too). Never while the Home Screen is being arranged (the icons are hidden) or while page 1 isn't showing: then when it shows again
// (-dm_tick). Several changes in a row are one pass (UIKit's own coalescing of -setNeedsLayout).
- (void)dm_placeAgain { _placeDirty = YES; [self setNeedsLayout]; }
- (BOOL)dm_pageShowing {
    UIView *list = _list, *scroll = list.superview;
    if (!list.window || !scroll || !DMDesktopFrameOK(scroll.bounds)) return NO;
    CGRect lf = DMDesktopUntransformedFrameInSuperview(list);
    return DMDesktopFrameOK(lf) && CGRectIntersectsRect(lf, scroll.bounds);
}
- (void)layoutSubviews {
    [super layoutSubviews];
    [self dm_followPage];   // (a turn or a moved list: still its page of the screen before anything is placed)
    if (!_list || (!_items && !_volItems)) return;
    CGRect area = [self dm_area];
    if (!_placeDirty && CGRectEqualToRect(area, _placedArea) && _placedCell.width == _cellW && _placedCell.height == _cellH) return;
    if (_editing || ![self dm_pageShowing]) { _placeDirty = YES; return; }
    _placeDirty = NO; _placedArea = area; _placedCell = CGSizeMake(_cellW, _cellH);
    [self dm_noteLayoutIn:area];   // (the sticky notes first: the icons keep clear of them)
    DMPlacer pl; [self dm_placer:&pl area:area];
    BOOL save = NO; NSInteger piled = 0;
    // ("iPad" startup disk and mounted external volumes claim top-right spots first unless manually placed, matching macOS Finder desktop)
    for (DMFinderItem *vit in _volItems) {
        DMDesktopItemView *vv = _views[vit.name];
        if (!vv) continue;
        vv.bounds = CGRectMake(0, 0, _cellW, _cellH); vv.side = _side;
        CGPoint vc; int vfits = 1;
        NSArray *vf = _places[vit.name];
        if (vf) vc = DMPlacerPlaceNear(&pl, [self dm_pointFor:vf area:area], &vfits);
        else {
            vc = DMPlacerPlaceNext(&pl, &vfits);
            if (vfits) { _places[vit.name] = [self dm_fractionFor:vc area:area]; save = YES; }
        }
        if (!vfits) piled++;
        if (![_dragViews containsObject:vv]) {
            vv.center = MSBDPixelSnapCenterForSize(vc, CGSizeMake(_cellW, _cellH), MSBDScreenScaleForView(self));
            CGFloat wantA = (MSBDVolIsExternalKey(vit.name.UTF8String) && DMDriveEjecting(vit.path)) ? 0.55 : 1.0;
            if (fabs(vv.alpha - wantA) > 0.01) vv.alpha = wantA;
            [vv setNeedsLayout];
        }
    }
    // (placed icons first, in name order -- the same result every time --, then the new ones: next to a drop, or the next free spot)
    NSMutableArray<DMFinderItem *> *placed = [NSMutableArray array], *fresh = [NSMutableArray array];
    BOOL arriving = _arriveLeft > 0 && CACurrentMediaTime() < _arriveUntil, cleared = NO;
    for (DMFinderItem *it in _items) [_places[it.name] && !(arriving && [_fresh containsObject:it.name]) ? placed : fresh addObject:it];
    _fresh = nil;
    NSMutableArray<DMFinderItem *> *back = [NSMutableArray array];   // (back from the Trash: after the icons that stayed, which keep their spots)
    for (DMFinderItem *it in [placed copy]) if ([_back containsObject:it.name]) { [placed removeObject:it]; [back addObject:it]; }
    _back = nil;
    [placed addObjectsFromArray:back];
    for (DMFinderItem *it in [placed arrayByAddingObjectsFromArray:fresh]) {
        DMDesktopItemView *v = _views[it.name];
        if (!v) continue;
        v.bounds = CGRectMake(0, 0, _cellW, _cellH); v.side = _side;
        CGPoint c; int fits = 1;
        NSArray *f = [fresh containsObject:it] ? nil : _places[it.name];
        if (f) {
            c = DMPlacerPlaceNear(&pl, [self dm_pointFor:f area:area], &fits);
            if (fits && [back containsObject:it]) { _places[it.name] = [self dm_fractionFor:c area:area]; save = YES; }   // (where it really went is its place now)
        } else {
            c = arriving ? DMPlacerPlaceNear(&pl, _arrivePoint, &fits) : DMPlacerPlaceNext(&pl, &fits);
            if (arriving) { if (!cleared) { cleared = YES; [_sel removeAllObjects]; [self dm_showSelection]; } [_sel addObject:it.path]; v.selected = YES; }   // (dropped here: the selection, as on a Mac)
            if (arriving && --_arriveLeft <= 0) arriving = NO;
            if (fits) { _places[it.name] = [self dm_fractionFor:c area:area]; save = YES; }   // (in the pile: no place, a free spot as soon as there is one)
        }
        if (!fits) piled++;
        if ([_dragViews containsObject:v]) continue;   // (being dragged: stays put; its spot is taken all the same)
        v.center = MSBDPixelSnapCenterForSize(c, CGSizeMake(_cellW, _cellH), MSBDScreenScaleForView(self));
        [v setNeedsLayout];
    }
    DMPlacerFree(&pl);
    if (piled != _piled) { _piled = piled; DMLog([NSString stringWithFormat:@"[desktop] %ld icon(s) found no free spot on page 1: stacked on the last free one", (long)piled]); }
    if (save) [self dm_savePlaces];
}
- (NSString *)dm_placeStringFor:(NSString *)path {   // ("fx,fy": where an item of the desktop is, for Move to Trash; nil if it isn't one)
    if (![DMFinderReal(path.stringByDeletingLastPathComponent) isEqualToString:DMFinderReal(_folder)]) return nil;
    NSArray *f = _places[path.lastPathComponent];
    return f.count == 2 ? [NSString stringWithFormat:@"%.5f,%.5f", [f[0] doubleValue], [f[1] doubleValue]] : nil;
}
- (void)dm_savePlaces {
    NSSet *names = [NSSet setWithArray:[_items valueForKey:@"name"] ?: @[]];
    NSSet *volKeys = [NSSet setWithArray:[_volItems valueForKey:@"name"] ?: @[]];
    // (gone from the desktop: forgotten, as on a Mac -- not while the folder itself is missing or could not be listed (1.9.5: one failed listing is an empty
    //  desktop, and every place was forgotten), and never unplugged volume keys up to MSBD_VOL_MAX_SAVED_PLACES)
    if (!_folderMissing && !_listFailed) {
        NSMutableArray<NSString *> *unpluggedVols = [NSMutableArray array];
        for (NSString *n in [_places allKeys]) {
            if (MSBDVolIsNonFileKey(n.UTF8String)) {
                if (MSBDVolIsExternalKey(n.UTF8String) && ![volKeys containsObject:n]) [unpluggedVols addObject:n];
                continue;
            }
#if MSBD_EXT15
            if (MSBDDisplayDesktopHas(n)) continue;   // (it is on a display, not gone: its place here waits for it, whether or not that display ever comes back)
#endif
            if (_items && ![names containsObject:n]) [_places removeObjectForKey:n];
        }
        if (unpluggedVols.count > MSBD_VOL_MAX_SAVED_PLACES) {
            [unpluggedVols sortUsingSelector:@selector(compare:)];
            while (unpluggedVols.count > MSBD_VOL_MAX_SAVED_PLACES) {
                [_places removeObjectForKey:unpluggedVols.firstObject];
                [unpluggedVols removeObjectAtIndex:0];
            }
        }
    }
    CFPreferencesSetValue(CFSTR("places"), (__bridge CFPropertyListRef)[_places copy], kDesktopDomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    _saveGen++;
    if (!_syncPending) { _syncPending = YES; [self dm_syncPlaces]; }   // (written out off the main thread, once for a burst of saves)
}
- (void)dm_syncPlaces {
    NSUInteger gen = _saveGen; __weak DMDesktop *ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        CFPreferencesSynchronize(kDesktopDomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        dispatch_async(dispatch_get_main_queue(), ^{
            DMDesktop *s = ws; if (!s) return;
            if (s->_saveGen != gen) [s dm_syncPlaces]; else s->_syncPending = NO;   // (saved again meanwhile: once more)
        });
    });
}

// The icons' own Hide Name, kept with the places (written out off the main thread with them, -dm_syncPlaces).
- (void)dm_saveNames {
    CFPreferencesSetValue(CFSTR("hiddenNames"), (__bridge CFPropertyListRef)DMNamesHiddenToStore(_hiddenNames), kDesktopDomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    _saveGen++;
    if (!_syncPending) { _syncPending = YES; [self dm_syncPlaces]; }
}
- (void)dm_applyNames { for (NSString *n in _views) _views[n].nameHidden = !DMNameShows(_hiddenNames, n, gDesktopHideNames); }
// The menu's Hide Name / Show Name: for these icons (the selection, or the icon held), every one hidden or every one shown.
- (void)dm_setNamesHidden:(BOOL)hide for:(NSArray<NSString *> *)names {
    if (!DMNamesHiddenSet(_hiddenNames, names, hide)) return;
    DM_FEATURE_MARK("desktop-hide-name");
    DMLog([NSString stringWithFormat:@"[desktop] %lu icon name(s) %@", (unsigned long)names.count, hide ? @"hidden" : @"shown again"]);
    [self dm_saveNames];
    [self dm_applyNames];
}

// ---- touches ----
- (UIView *)hitTest:(CGPoint)p withEvent:(UIEvent *)e {   // (only the icons take touches: the empty desktop is the Home Screen's)
    if (self.hidden || self.alpha < 0.01 || !self.userInteractionEnabled) return nil;
    if (_renameField && _renameField.superview == self && CGRectContainsPoint(CGRectInset(_renameField.frame, -4, -4), p))   // (the field in the desktop: no window of its own)
        return [_renameField hitTest:[self convertPoint:p toView:_renameField] withEvent:e] ?: _renameField;
    for (UIView *v in [self.subviews reverseObjectEnumerator]) if ([v isKindOfClass:[DMDesktopItemView class]] && !v.hidden && v.alpha > 0.01 && CGRectContainsPoint(v.frame, p)) return v;
    return [self dm_noteHitAt:p];   // (a sticky note, under the icons)
}
- (DMDesktopItemView *)dm_viewAt:(CGPoint)p {
    for (UIView *v in [self.subviews reverseObjectEnumerator]) if ([v isKindOfClass:[DMDesktopItemView class]] && !v.hidden && CGRectContainsPoint(v.frame, p)) return (DMDesktopItemView *)v;
    return nil;
}
- (DMDesktopItemView *)dm_itemViewAtScreen:(CGPoint)sp { return [self dm_viewAt:[self convertPoint:sp fromCoordinateSpace:(self.window.screen ?: [UIScreen mainScreen]).coordinateSpace]]; }
- (CGPoint)dm_screen:(CGPoint)p { return [self convertPoint:p toCoordinateSpace:(self.window.screen ?: [UIScreen mainScreen]).coordinateSpace]; }
// Is the desktop what is under this screen point (page 1 showing there, in its free area, nothing of the Home Screen's own over it)?
- (BOOL)dm_shownAt:(CGPoint)sp {
    if (!_list || !self.window || self.window.hidden || self.hidden || self.alpha < 0.01 || !self.userInteractionEnabled) return NO;
    CGPoint p = [self convertPoint:sp fromCoordinateSpace:(self.window.screen ?: [UIScreen mainScreen]).coordinateSpace];
    if (!CGRectContainsPoint([self dm_area], p)) return NO;
    UIView *h = [self.window hitTest:[self.window convertPoint:sp fromCoordinateSpace:(self.window.screen ?: [UIScreen mainScreen]).coordinateSpace] withEvent:nil];
    return h && ([h isDescendantOfView:_list] || [self isDescendantOfView:h]);   // (page 1 there -- its empty space, an icon of ours, or an app icon
}                                                                                 //  or widget, which the drop slides away from -- not a folder or the App Library over it)
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldReceiveTouch:(UITouch *)t {
    if ([g.name isEqualToString:@"dm.desktop.tap"] || [g.name isEqualToString:@"dm.note.tap"]) { _lastTapPointer = DMDesktopPointerTouch(t, nil); [self dm_noteTapDown:t]; }   // (a click: a Mac's click rules, not a finger's; the press a note's tap judges)
    return YES;
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)a shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)b { return YES; }
- (UIKeyModifierFlags)dm_flags:(UIGestureRecognizer *)g { if (@available(iOS 13.4, *)) return g.modifierFlags; return 0; }
- (void)dm_select:(NSArray<NSString *> *)paths { [_sel removeAllObjects]; [_sel addObjectsFromArray:paths]; [self dm_showSelection]; }
- (void)dm_showSelection {
    for (NSString *n in _views) { DMDesktopItemView *v = _views[n]; v.selected = [_sel containsObject:v.item.path]; }
    // (nothing selected any more -- Esc, a click that deselects -- while an app is in front: the keys go back to it at once, DMDesktopKeysFocus)
    if (!_sel.count && gDesktopKeysLock && !_band && !_renameField) [self dm_setHasKeys:NO];
}
- (NSArray<DMFinderItem *> *)dm_selectedItems { NSMutableArray *a = [NSMutableArray array]; for (DMFinderItem *it in [self dm_allItems]) if ([_sel containsObject:it.path]) [a addObject:it]; return a; }
- (void)dm_tap:(UITapGestureRecognizer *)g {
    DMDesktopItemView *v = [self dm_viewAt:[g locationInView:self]];
    if (!v) { [self dm_noteTap:g]; return; }   // (a sticky note: typed in)
    // (VoiceOver: a tap that reaches an icon is VoiceOver's double tap -- a finger's own touches are VoiceOver's -- and that means "open". It comes
    //  as a tap, not through accessibilityActivate, since SpringBoard's accessibility finds Home Screen icons through its icon model, which ours are
    //  not part of; read as a tap it only selected the icon: logic test 6 Oct, both iPads)
    if (UIAccessibilityIsVoiceOverRunning()) { [self dm_axOpen:v]; return; }
#if MSBD_EXT15
    [self dm_clickOn:v flags:[self dm_flags:g] pointer:_lastTapPointer || ({ BOOL b = NO; if (@available(iOS 13.4, *)) b = g.buttonMask != 0; b; })];
}
// A click or a tap on an icon, whatever brought it (the tap's gesture here; the display's cursor, MSBDDesktopDisplay.h): the selection by a Mac's
// rules for a pointer, a finger's for a finger; the second one within 0.45 s opens.
- (void)dm_clickOn:(DMDesktopItemView *)v flags:(UIKeyModifierFlags)m pointer:(BOOL)pointer {
    [self dm_endRename:YES];
    [self dm_setHasKeys:YES];
#else
    [self dm_endRename:YES];
    [self dm_setHasKeys:YES];
    UIKeyModifierFlags m = [self dm_flags:g];
#endif
    NSString *p = v.item.path;
    CFTimeInterval now = CACurrentMediaTime();
    BOOL twice = [_lastTapPath isEqualToString:p] && now - _lastTapAt < 0.45;
    _lastTapPath = twice ? nil : p; _lastTapAt = now;
    if (twice) { if (![_sel containsObject:p]) [_sel addObject:p]; [self dm_showSelection]; DMLog(@"[desktop] double tap: open"); [self dm_openItems:@[v.item]]; return; }
    if (m & UIKeyModifierCommand) { if ([_sel containsObject:p]) [_sel removeObject:p]; else [_sel addObject:p]; }   // (Command-click: one more, or one less)
    else if (m & UIKeyModifierShift) [_sel addObject:p];                                                                // (Shift-click: one more)
#if MSBD_EXT15
    else if (!pointer && _sel.count && !([_sel containsObject:p] && _sel.count == 1))   // (a finger, while a selection exists: adds or removes)
#else
    else if (!(_lastTapPointer || ({ BOOL b = NO; if (@available(iOS 13.4, *)) b = g.buttonMask != 0; b; })) && _sel.count && !([_sel containsObject:p] && _sel.count == 1))   // (a finger, while a selection exists: adds or removes)
#endif
    {
        if ([_sel containsObject:p]) [_sel removeObject:p]; else [_sel addObject:p];
    }
    else { [_sel removeAllObjects]; [_sel addObject:p]; }                                                          // (a plain click / first tap: only it)
    [self dm_showSelection];
}
// A menu interaction's own gestures, noted when it is added (they are the ones the view did not have before): ours never hold them up.
- (void)dm_addMenu:(UIContextMenuInteraction *)i to:(UIView *)v {
    NSArray *before = [v.gestureRecognizers copy] ?: @[];
    [v addInteraction:i];
    for (UIGestureRecognizer *g in v.gestureRecognizers) if (![before containsObject:g]) [_menuGRs addObject:g];
}
// A Haptic Touch menu that has not opened yet must never open over a drag or a selection rectangle. Switching its gestures off and on does not stop
// UIKit's own presentation on iPadOS 15 (iPadOS 15.6.1, 3 Oct: a finger held 0.72 s, just short of the menu's time, then moved; the icon lifted, the menu
// opened 40 ms later over the drag, and the finger's lift chose the row under it -- Move to Trash). Taking the interaction off its view is what
// calls that press off in UIKit; it goes straight back on for the next press. v: the icon's view, or nil for the empty desktop's menu.
- (void)dm_menuLetsGo:(UIView *)v {
    UIContextMenuInteraction *mi = nil;
    if (v) { for (id<UIInteraction> x in v.interactions) if ([x isKindOfClass:[UIContextMenuInteraction class]]) { mi = (UIContextMenuInteraction *)x; break; } }
    else mi = _bgMenu;
    UIView *host = mi.view;
    if (!mi || !host || mi == _menuOpen) return;
    // (its menu still closing -- a pointer drag can start at once after the click that closed it: no press of it can be pending then, and taking it
    //  off its view could cut UIKit's close short, whose completion is what puts the Dock back, 1.3.1 logic test; bounded: a close never lasts 1 s)
    if (mi == _menuClosing && CACurrentMediaTime() - _menuClosingAt < 1.0 && DMDesktopMenuShown(self.window)) return;   // (its close really still playing)
    [host removeInteraction:mi];
    [self dm_addMenu:mi to:host];
}
- (void)dm_liftAt:(CGPoint)sp held:(DMDesktopItemView *)held option:(BOOL)option {
    DM_FEATURE_MARK("desktop-drag");
    _lifted = YES;
    held.transform = CGAffineTransformIdentity;
    NSMutableArray<DMDesktopItemView *> *views = [NSMutableArray array];
    for (DMFinderItem *it in [self dm_selectedItems]) { DMDesktopItemView *v = _views[it.name]; if (v) [views addObject:v]; }
    if (![views containsObject:held]) views = [NSMutableArray arrayWithObject:held];
    CGRect u = CGRectNull; for (UIView *v in views) if (DMDesktopFrameOK(v.frame)) u = CGRectUnion(u, v.frame);
    if (!DMDesktopFrameOK(u)) { _lifted = NO; return; }
    UIView *pic = [[UIView alloc] initWithFrame:CGRectMake(0, 0, u.size.width, u.size.height)];   // (the icons themselves ride on the finger, as on a Mac)
    for (UIView *v in views) { UIView *snap = [v snapshotViewAfterScreenUpdates:NO]; if (!snap) continue; CGRect sf = CGRectOffset(v.frame, -u.origin.x, -u.origin.y); if (DMDesktopFrameOK(sf)) snap.frame = sf; [pic addSubview:snap]; }
    pic.alpha = 0.85;
    id<UICoordinateSpace> scr = (self.window.screen ?: [UIScreen mainScreen]).coordinateSpace;
    CGPoint lp = [self convertPoint:sp fromCoordinateSpace:scr];
    CGPoint downLp = _track ? [self convertPoint:_trackDown fromCoordinateSpace:scr] : lp;
    _dragTrueGrab = CGPointMake(downLp.x - CGRectGetMidX(u), downLp.y - CGRectGetMidY(u));
    _dragLiftBefore = CGPointMake(lp.x - downLp.x, lp.y - downLp.y);
    _dragGrab = CGPointMake(_dragTrueGrab.x + _dragLiftBefore.x, _dragTrueGrab.y + _dragLiftBefore.y);
    _dragUnion = u;
    _dragLiftAt = sp; _dragLiftCaught = _track ? 0.0 : 1.0;
    _dragViews = views;
    MSBDCoreDeskFDSetCustomTile(pic, _dragGrab);
    NSMutableArray *items = [NSMutableArray array]; for (DMDesktopItemView *v in views) [items addObject:v.item];
    DMFinderOps().path = _folder;
    DMFinderDragBegin(DMFinderOps(), items, sp);
    _drag = gFD;
    for (UIView *v in views) v.alpha = 0.35;   // (ghosts stay where they were until the drop)
    DMLog([NSString stringWithFormat:@"[desktop] %lu icon(s) lifted", (unsigned long)views.count]);
}
- (void)dm_smoothSyncGrabAt:(CGPoint)sp ended:(BOOL)ended {
    id<UICoordinateSpace> scr = (self.window.screen ?: [UIScreen mainScreen]).coordinateSpace;
    CGPoint lp = [self convertPoint:sp fromCoordinateSpace:scr];
    CGPoint liftLp = [self convertPoint:_dragLiftAt fromCoordinateSpace:scr];
    double gx = _dragGrab.x, gy = _dragGrab.y;
    MSBDSmoothDesktopGrab(_dragTrueGrab.x, _dragTrueGrab.y, _dragLiftBefore.x, _dragLiftBefore.y,
                          lp.x - liftLp.x, lp.y - liftLp.y, &_dragLiftCaught, ended, &gx, &gy);
    _dragGrab = CGPointMake(gx, gy);
    if (_drag && _drag == gFD) {
        gFD.grab = _dragGrab;
        if (ended && !gFD.finished) DMFDPlaceTile(gFD, sp);
    }
}
// The drag is over: its icons, dimmed where they were, come back -- unless the drop moved them off the desktop (into a folder, the Trash): then they
// stay out of sight until the folder's listing takes them away, as on a Mac. They came back at full strength where they had been picked up for the
// moment that took (0.7 s, iPadOS 15.6.1), as if the drop had not been taken (1.7.7 item 6). Still here a moment later (the move refused, a question first): back.
- (void)dm_dragEnded {
    NSArray *views = _dragViews; _dragViews = nil; _lifted = NO;
    BOOL gone = _drag.movedAway; _drag = nil;
    if (gone) {
        for (UIView *v in views) v.alpha = 0.0;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            for (UIView *v in views) if (v.superview && v.alpha < 0.01) [UIView animateWithDuration:0.15 animations:^{ v.alpha = 1.0; }];
        });
    } else for (UIView *v in views) [UIView animateWithDuration:0.15 animations:^{ v.alpha = 1.0; }];
    [self dm_placeAgain];
}
// A drop on the desktop (Finder.h DMFinderDragEnd): icons already on it move to the drop point; anything else comes into the folder by Finder's
// rules (moved, or copied with Option / from a read-only place) and its icons appear where it was dropped.
- (void)dm_takeDrop:(DMFDrag *)d at:(CGPoint)sp into:(NSString *)dest ontoFolder:(BOOL)ontoFolder {
    DM_FEATURE_MARK("desktop-drop");
    BOOL copy = DMFDCopies(d, dest), here = !ontoFolder && !copy;
    NSString *real = DMFinderReal(_folder);
    BOOL hasVolIcon = NO, allDesktopViews = (d.items.count > 0);
    for (DMFinderItem *it in d.items) {
        int kind = [it.name isEqualToString:@MSBD_VOL_KEY_IPAD] ? MSBD_DESKTOP_KIND_IPAD : (MSBDVolIsExternalKey(it.name.UTF8String) ? MSBD_DESKTOP_KIND_VOLUME : MSBD_DESKTOP_KIND_FILE);
        if (MSBDVolEmptyDesktopDropAction(kind) == MSBD_DROP_MOVE_ICON_ONLY) hasVolIcon = YES;
        if (!_views[it.name]) allDesktopViews = NO;
        if (kind == MSBD_DESKTOP_KIND_FILE && ![DMFinderReal(it.path.stringByDeletingLastPathComponent) isEqualToString:real]) here = NO;
    }
    if (!ontoFolder && hasVolIcon) {
        if (allDesktopViews) here = YES;
        else { DMFDFinish(d, NO); return; }   // (never copy or move an entire volume or startup disk onto the desktop)
    } else if (ontoFolder && hasVolIcon) {
        DMFDFinish(d, NO);
        return;
    }
    CGPoint p = [self convertPoint:sp fromCoordinateSpace:(self.window.screen ?: [UIScreen mainScreen]).coordinateSpace];
    if (here) {   // (moved on the desktop: new places, nothing changes on the disk)
        // The drop lands where it is let go, as on a Mac: the icons are at once where their picture is, and the picture goes without the shrink of a
        // drop into a folder -- they glided over from where they had been picked up, under a picture shrinking away, so even with the picture on the
        // finger the icon still moved at the drop (1.7.7 item 6). Only an icon whose spot is taken (another icon, an app icon) then slides to the
        // nearest free one.
        UIView *tile = _dragViews ? d.tile : nil;
        CGPoint uc = CGPointMake(p.x - (_dragViews ? _dragGrab.x : 0), p.y - (_dragViews ? _dragGrab.y : 0));   // (the picture's new centre)
        if (tile.superview) {   // (where the picture really is: kept on the screen at its edges, DMFDPlaceTile)
            id<UICoordinateSpace> scr = (self.window.screen ?: [UIScreen mainScreen]).coordinateSpace;
            uc = [self convertPoint:tile.superview == gMenuRotator ? tile.center : [tile.superview convertPoint:tile.center toCoordinateSpace:scr] fromCoordinateSpace:scr];
        }
        tile.hidden = YES;
        DMFDFinish(d, YES);
        CGRect area = [self dm_area];
        DMPlacer pl; [self dm_placer:&pl area:area];
        NSSet *moving = [NSSet setWithArray:[d.items valueForKey:@"name"]];
        for (NSString *n in _views) if (![moving containsObject:n]) DMPlacerTake(&pl, _views[n].frame);
        NSInteger k = 0;
        for (DMFinderItem *it in d.items) {
            DMDesktopItemView *v = _views[it.name];
            if (!v) continue;
            CGPoint want = _dragViews ? CGPointMake(uc.x + v.center.x - CGRectGetMidX(_dragUnion), uc.y + v.center.y - CGRectGetMidY(_dragUnion)) : CGPointMake(p.x, p.y + k * (_cellH + 6.0));
            int fits = 1; CGPoint c = DMPlacerPlaceNear(&pl, want, &fits);
            if (!fits) { k++; continue; }   // (no room anywhere: it stays where it was)
            _places[it.name] = [self dm_fractionFor:c area:area];
            CGPoint cs = MSBDPixelSnapCenterForSize(c, CGSizeMake(_cellW, _cellH), MSBDScreenScaleForView(self));
            if (tile) [UIView performWithoutAnimation:^{ v.center = want; v.alpha = 1.0; }];
            [UIView animateWithDuration:0.2 animations:^{ v.center = cs; }];
            k++;
        }
        DMPlacerFree(&pl);
        [self dm_savePlaces];
        DMLog([NSString stringWithFormat:@"[desktop] %ld icon(s) moved on the desktop", (long)k]);
        return;
    }
    if (!ontoFolder) { _arrivePoint = p; _arriveUntil = CACurrentMediaTime() + 6.0; _arriveLeft = (NSInteger)d.items.count; }
    DMFinderOps().path = _folder;
    DMFDDropInto(d, dest, DMFDFromFinderWindow(d) ? d.from : DMFinderOps(), ontoFolder ? @"a folder on the desktop" : @"the desktop");
}

// ---- the selection rectangle on the empty desktop: a pointer's drag, or a finger held 0.35 s and then moved ----
// (a translucent fill and a border, as Finder's; the icons it touches are selected as it grows; Command / Shift add to the selection)
- (void)dm_bandBeginAt:(CGPoint)p add:(BOOL)add {
    DM_FEATURE_MARK("desktop-selection-rectangle");
    _bandStart = p;
    _bandBase = add ? [_sel copy] : [NSOrderedSet orderedSet];
    _band = [UIView new]; _band.userInteractionEnabled = NO;
    _band.backgroundColor = [[UIColor whiteColor] colorWithAlphaComponent:0.15];
    _band.layer.borderColor = [[UIColor whiteColor] colorWithAlphaComponent:0.6].CGColor; _band.layer.borderWidth = 1.0;
    [self addSubview:_band];
    [self dm_setHasKeys:YES];
}
- (void)dm_bandTo:(CGPoint)p {
    if (!_band || !isfinite(p.x) || !isfinite(p.y) || !isfinite(_bandStart.x) || !isfinite(_bandStart.y)) return;
    CGRect r = CGRectMake(MIN(p.x, _bandStart.x), MIN(p.y, _bandStart.y), fabs(p.x - _bandStart.x), fabs(p.y - _bandStart.y));
    if (DMDesktopFrameOK(r)) _band.frame = r;
    NSMutableOrderedSet *sel = [_bandBase mutableCopy] ?: [NSMutableOrderedSet orderedSet];
    for (NSString *n in _views) if (CGRectIntersectsRect(r, _views[n].frame)) [sel addObject:_views[n].item.path];
    [_sel removeAllObjects]; [_sel unionOrderedSet:sel]; [self dm_showSelection];
}
- (void)dm_bandEnd {
    if (!_band) return;
    [_band removeFromSuperview]; _band = nil; _bandBase = nil;
    if (!_sel.count && gDesktopKeysLock && !_renameField) [self dm_setHasKeys:NO];   // (a rectangle over nothing: the keys go back to the app in front)
    DMLog([NSString stringWithFormat:@"[desktop] selection rectangle: %lu selected", (unsigned long)_sel.count]);
}
- (void)dm_touchBegan:(UITouch *)t {   // (any touch elsewhere -- not on a desktop icon -- ends the desktop's selection and keys, as a click elsewhere does)
    if (t.type == UITouchTypeIndirect) return;
    [self dm_noteTouchBegan:t];   // (a sticky note being typed in ends for a touch anywhere but on it -- an icon, another note too)
    UIView *v = t.view;
    if (v && ([v isDescendantOfView:self] || v == self)) return;
    if (_renameField && v && [v isDescendantOfView:_renameField]) return;   // (on the name being edited, in its own window: the caret, a selection)
    if (gOverlay && [v isDescendantOfView:gOverlay]) return;   // (our own menu: its row acts on the selection)
    if (DMAnyContextMenuVC(NULL) || _band) return;              // (a Haptic Touch menu: its rows act on the selection; the rectangle being drawn)
    // (judged by where it is on the screen: SpringBoard's system gesture window sees every touch first, with a view of its own -- a press on a
    //  selected icon cleared the selection before the press began, iPadOS 15.6.1 3 Oct)
    CGPoint sp = t.window ? [t.window convertPoint:[t locationInView:nil] toCoordinateSpace:t.window.screen.coordinateSpace] : [t locationInView:nil];
    if (_renameField && DMDesktopTypingTakes(sp, t.window.screen)) return;   // (typing the new name: the field, the edit menu over it, our on-screen keyboard)
    if ([NSStringFromClass([t.window class]) isEqualToString:@"_UISystemGestureWindow"] || (gOverlay && gOverlay.window == t.window)) {
        if ([self dm_shownAt:sp] && !DMDesktopCoveredAt(sp) && [self dm_itemViewAtScreen:sp]) return;   // (not an icon hidden under a window: a click into that window's
                                                                                                         //  app takes the keys from the desktop, review 1.8.4.2 pass 2 L2)
        if (gOverlay) return;
        if (_renameField && _renameField.window && CGRectContainsPoint(CGRectInset([_renameField convertRect:_renameField.bounds toCoordinateSpace:(_renameField.window.screen ?: [UIScreen mainScreen]).coordinateSpace], -4, -4), sp)) return;
    }
    if (_renameField) [self dm_endRename:YES];
    [self dm_setHasKeys:NO];
    if (_sel.count && !_band) { [_sel removeAllObjects]; [self dm_showSelection]; }
}
// ---- actions (Finder's) ----
- (void)dm_openItems:(NSArray<DMFinderItem *> *)items newWindow:(BOOL)newWindow {
    for (DMFinderItem *it in items) {
        if ([it.name isEqualToString:@MSBD_VOL_KEY_IPAD]) {
            NSString *dest = DMFinderOnMyIPad() ?: @"/var/mobile/Documents";
            DMFinderOpen(dest, newWindow || items.count > 1);
            continue;
        }
        if (MSBDVolIsExternalKey(it.name.UTF8String)) {
            if (DMDriveEjecting(it.path)) continue;
            DMFinderOpen(it.path, newWindow || items.count > 1);
            continue;
        }
        if (it.dir && !it.package && ![it.name hasSuffix:@".app"]) DMFinderOpen(it.path, newWindow || items.count > 1);   // (a folder: in Finder)
        else { DMFinderOps().path = _folder; [(DMFinderWindow *)DMFinderOps() open:it]; }   // (a file: as Finder opens it -- Quick Look)
    }
}
- (void)dm_openItems:(NSArray<DMFinderItem *> *)items { [self dm_openItems:items newWindow:NO]; }
- (void)dm_axOpen:(DMDesktopItemView *)v {   // (an assistive feature used an icon: it becomes the selection and opens, as a double tap does)
    if (!v.item || _editing || !self.userInteractionEnabled) return;
    [self dm_endRename:YES];
    [_sel removeAllObjects]; [_sel addObject:v.item.path]; [self dm_showSelection];
    DMLog(@"[desktop] icon opened by an assistive feature");
    [self dm_openItems:@[v.item]];
}
- (void)dm_trash:(NSArray<DMFinderItem *> *)items {
    NSMutableArray<DMFinderItem *> *mut = [NSMutableArray array];
    for (DMFinderItem *x in items) if (MSBDVolKeyAllowsFileMutation(x.name.UTF8String)) [mut addObject:x];
    if (!mut.count) return;
    DMFinderOps().path = _folder; [DMFinderOps() dm_trashItems:[mut valueForKey:@"path"]];
}
- (void)dm_arriveAt:(CGPoint)p count:(NSInteger)n { _arrivePoint = p; _arriveUntil = CACurrentMediaTime() + 6.0; _arriveLeft = n; }   // (self's coordinates)
- (void)dm_duplicate:(NSArray<DMFinderItem *> *)items {   // (the copies appear next to the originals and become the selection, as on a Mac)
    NSMutableArray<DMFinderItem *> *mut = [NSMutableArray array];
    for (DMFinderItem *x in items) if (MSBDVolKeyAllowsFileMutation(x.name.UTF8String)) [mut addObject:x];
    if (!mut.count) return;
    DMDesktopItemView *v = _views[mut.firstObject.name];
    if (v) [self dm_arriveAt:v.center count:(NSInteger)mut.count];
    DMFinderOps().path = _folder; [DMFinderOps() dm_duplicateItems:[mut valueForKey:@"path"]];
}
- (void)dm_newFolderAt:(CGPoint)sp {
    DMFinderWindow *ops = DMFinderOps();
    ops.path = _folder;
    [self dm_arriveAt:[self convertPoint:sp fromCoordinateSpace:(self.window.screen ?: [UIScreen mainScreen]).coordinateSpace] count:1];
    _renameNew = YES;
    [ops newFolder];
}
- (void)dm_newTextFileAt:(CGPoint)sp {   // (at the pressed spot, or the nearest free one; selected and named in place)
    DMFinderWindow *ops = DMFinderOps();
    ops.path = _folder;
    [self dm_arriveAt:[self convertPoint:sp fromCoordinateSpace:(self.window.screen ?: [UIScreen mainScreen]).coordinateSpace] count:1];
    _renameNew = YES;
    [ops dm_newTextFile];
}
- (void)dm_made:(NSArray<NSString *> *)paths {   // (DMFinderOpsHost: what an operation made here becomes the selection; a new folder is named at once)
    _selectWhenListed = [paths copy];
    if (_renameNew && paths.count == 1) _renameWhenListed = paths.firstObject;
    _renameNew = NO;
}
// Clean Up: every icon into the grid of free spots, from the top right (the top left in a right-to-left language), in the order they are now
// (column by column), never over an app icon or widget -- as a Mac's desktop Clean Up.
- (void)dm_cleanUp {
    DM_FEATURE_MARK("desktop-clean-up");
    CGRect area = [self dm_area];
    DMPlacer pl; [self dm_placer:&pl area:area];
    BOOL rtl = self.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft;   // (mirrored: columns left to right)
    NSArray<DMDesktopItemView *> *views = [[_views allValues] sortedArrayUsingComparator:^NSComparisonResult(DMDesktopItemView *a, DMDesktopItemView *b) {
        CGFloat ca = round(a.center.x / 40.0), cb = round(b.center.x / 40.0);   // (columns right to left, then top to bottom)
        if (rtl) { ca = -ca; cb = -cb; }
        if (ca != cb) return ca > cb ? NSOrderedAscending : NSOrderedDescending;
        return a.center.y < b.center.y ? NSOrderedAscending : a.center.y > b.center.y ? NSOrderedDescending : NSOrderedSame;
    }];
    for (DMDesktopItemView *v in views) {
        int fits = 1; CGPoint c = DMPlacerPlaceNext(&pl, &fits);
        if (fits) _places[v.item.name] = [self dm_fractionFor:c area:area]; else [_places removeObjectForKey:v.item.name];   // (no room: the pile, no place)
        CGPoint cs = MSBDPixelSnapCenterForSize(c, CGSizeMake(_cellW, _cellH), MSBDScreenScaleForView(self));
        [UIView animateWithDuration:0.25 animations:^{ v.center = cs; }];
    }
    DMPlacerFree(&pl);
    [self dm_savePlaces];
    DMLog([NSString stringWithFormat:@"[desktop] Clean Up: %lu icons", (unsigned long)views.count]);
}
// The Haptic Touch menus (a held finger, or a right click), in the order a Mac's desktop has them; for several selected icons they act on all.
- (UIMenu *)dm_menuFor:(DMDesktopItemView *)v at:(CGPoint)sp {
    DM_FEATURE_MARK("desktop-menus");
    __weak DMDesktop *ws = self;
    UIAction *(^A)(NSString *, NSString *, void (^)(void)) = ^UIAction *(NSString *t, NSString *img, void (^h)(void)) { return [UIAction actionWithTitle:t image:img ? [UIImage systemImageNamed:img] : nil identifier:nil handler:^(UIAction *a) { h(); }]; };
    NSMutableArray *top = [NSMutableArray array], *end = [NSMutableArray array];
    DMFinderWindow *ops = DMFinderOps();
    NSString *folder = _folder;
    if (v) {
        NSArray<DMFinderItem *> *sel = [self dm_selectedItems];
        if (![sel containsObject:v.item]) sel = @[v.item];
        BOOL many = sel.count > 1, canChange = YES, dirs = YES, allVolumes = YES;
        NSMutableArray<DMFinderItem *> *ejectable = [NSMutableArray array];
        BOOL canEj = DMDriveCanEject();
        for (DMFinderItem *x in sel) {
            BOOL isVol = MSBDVolIsNonFileKey(x.name.UTF8String) != 0;
            allVolumes = allVolumes && isVol;
            canChange = canChange && !isVol && DMFinderCanChange(x.path);
            dirs = dirs && x.dir && !x.package && ![x.name hasSuffix:@".app"];
            if (MSBDVolKeyAllowsEject(x.name.UTF8String, canEj ? 1 : 0)) [ejectable addObject:x];
        }
        if (allVolumes) {
            [top addObject:A(@"Open", nil, ^{ [ws dm_openItems:sel newWindow:NO]; })];
            [top addObject:A(@"Open in New Window", @"macwindow.badge.plus", ^{ [ws dm_openItems:sel newWindow:YES]; })];
            [top addObject:A(@"Get Info", @"info.circle", ^{ for (DMFinderItem *x in sel) [ops getInfo:x]; })];
            {
                NSArray<NSString *> *names = [sel valueForKey:@"name"];
                BOOL hidden = gDesktopHideNames || DMNamesHiddenEvery(_hiddenNames, names);
                UIAction *hn = A(hidden ? (many ? @"Show Names" : @"Show Name") : (many ? @"Hide Names" : @"Hide Name"), hidden ? @"text.below.photo" : @"photo", ^{ [ws dm_setNamesHidden:!hidden for:names]; });
                if (gDesktopHideNames) hn.attributes = UIMenuElementAttributesDisabled;
                [top addObject:hn];
            }
            if (ejectable.count) {
                NSString *ejTitle = ejectable.count == 1 ? [NSString stringWithFormat:@"Eject “%@”", ejectable.firstObject.display] : [NSString stringWithFormat:@"Eject %lu Disks", (unsigned long)ejectable.count];
                UIAction *ej = A(ejTitle, @"eject", ^{
                    for (DMFinderItem *x in ejectable) if (!DMDriveEjecting(x.path)) DMDriveEject(x.path, x.display);
                });
                BOOL allBusy = YES;
                for (DMFinderItem *x in ejectable) if (!DMDriveEjecting(x.path)) allBusy = NO;
                if (allBusy) ej.attributes = UIMenuElementAttributesDisabled;
                [end addObject:ej];
            }
        } else {
            NSMutableArray<DMFinderItem *> *fileSel = [NSMutableArray array];
            for (DMFinderItem *x in sel) if (!MSBDVolIsNonFileKey(x.name.UTF8String)) [fileSel addObject:x];
            [top addObject:A(@"Open", nil, ^{ [ws dm_openItems:sel newWindow:NO]; })];
            UIMenu *openWith = many ? nil : DMFinderOpenWithMenu(v.item, ops, nil);   // (one file: the apps that open it, as Finder's menu, 1.8.8.1 B67)
            if (openWith) [top addObject:openWith];
            UIAction *install = many ? nil : DMFinderInstallAction(v.item, ops, nil);   // (an .ipa, 1.9.4)
            if (install) [top addObject:install];
            if (dirs) [top addObject:A(@"Open in New Window", @"macwindow.badge.plus", ^{ [ws dm_openItems:sel newWindow:YES]; })];
            if (fileSel.count) [top addObject:A(@"Quick Look", @"eye", ^{ DMQuickLookOpen(fileSel.firstObject.path); })];
            [top addObject:A(@"Get Info", @"info.circle", ^{ for (DMFinderItem *x in sel) [ops getInfo:x]; })];
            if (!many) { UIAction *rn = A(@"Rename", @"pencil", ^{ [ws dm_beginRename:v.item.path]; }); if (!canChange) rn.attributes = UIMenuElementAttributesDisabled; [top addObject:rn]; }
            {   // (Hide Name / Show Name, 1.7.2 item 16: these icons' own, kept by name -- DesktopNames.h; greyed while Settings hides every name)
                NSArray<NSString *> *names = [sel valueForKey:@"name"];
                BOOL hidden = gDesktopHideNames || DMNamesHiddenEvery(_hiddenNames, names);
                UIAction *hn = A(hidden ? (many ? @"Show Names" : @"Show Name") : (many ? @"Hide Names" : @"Hide Name"), hidden ? @"text.below.photo" : @"photo", ^{ [ws dm_setNamesHidden:!hidden for:names]; });
                if (gDesktopHideNames) hn.attributes = UIMenuElementAttributesDisabled;
                [top addObject:hn];
            }
            UIAction *du = A(@"Duplicate", @"plus.square.on.square", ^{ [ws dm_duplicate:fileSel]; }); if (!fileSel.count || !DMFinderCanWriteInto(folder)) du.attributes = UIMenuElementAttributesDisabled; [top addObject:du];
            if (fileSel.count) [top addObjectsFromArray:DMFinderCompressRows(fileSel, ops)];   // (FinderArchive.h)
            NSMutableArray *targets = [NSMutableArray array];   // (Finder's Share: handed to the app the way a drop on its window is -- a folder as a zip)
            if (fileSel.count) for (NSString *b in DMFinderShareApps()) [targets addObject:[UIAction actionWithTitle:DMCall(DMProxyForBundle(b), @"localizedName") ?: b image:nil identifier:nil handler:^(UIAction *x) { DMFinderShareTo(fileSel, b, DMFinderOps()); }]];
            UIMenu *share = [UIMenu menuWithTitle:@"Share…" image:[UIImage systemImageNamed:@"square.and.arrow.up"] identifier:nil options:0 children:targets];
            if (targets.count) [top addObject:share];
            else { UIAction *none = A(@"Share…", @"square.and.arrow.up", ^{}); none.attributes = UIMenuElementAttributesDisabled; [top addObject:none]; }
            if (ejectable.count) {
                NSString *ejTitle = ejectable.count == 1 ? [NSString stringWithFormat:@"Eject “%@”", ejectable.firstObject.display] : [NSString stringWithFormat:@"Eject %lu Disks", (unsigned long)ejectable.count];
                [end addObject:A(ejTitle, @"eject", ^{ for (DMFinderItem *x in ejectable) if (!DMDriveEjecting(x.path)) DMDriveEject(x.path, x.display); })];
            }
            UIAction *t = A(many ? [NSString stringWithFormat:@"Move %lu Items to Trash", (unsigned long)sel.count] : @"Move to Trash", @"trash", ^{ [ws dm_trash:sel]; });
            t.attributes = canChange ? UIMenuElementAttributesDestructive : UIMenuElementAttributesDisabled;
            [end addObject:t];
        }
    } else {
        UIAction *nf = A(@"New Folder", @"folder.badge.plus", ^{ [ws dm_newFolderAt:sp]; }); if (!DMFinderCanWriteInto(folder)) nf.attributes = UIMenuElementAttributesDisabled; [top addObject:nf];
        UIAction *nt = A(@"New Text File", @"doc.badge.plus", ^{ [ws dm_newTextFileAt:sp]; }); if (!DMFinderCanWriteInto(folder)) nt.attributes = UIMenuElementAttributesDisabled; [top addObject:nt];
        UIAction *sn = [self dm_noteNewRowAt:sp]; if (sn) [top addObject:sn];   // (New Sticky Note, 1.8.8.1: not there while Show Sticky Notes is off)
        [top addObject:A(@"Clean Up", @"square.grid.3x3", ^{ [ws dm_cleanUp]; })];
        [top addObject:A(@"Show in Finder", @"folder", ^{ DMFinderOpen(folder, NO); })];
        // (the Home Screen's own hold on its empty space started jiggle mode; on the desktop the hold opens this menu, so arranging the Home
        //  Screen is a row of it -- iPadOS's own icon menus have the same "Edit Home Screen"; the desktop steps aside meanwhile, -dm_tick)
        if (DMDesktopHomeEditor()) [end addObject:[UIAction actionWithTitle:@"Edit Home Screen" image:[UIImage systemImageNamed:@"apps.ipad"] identifier:kMSBDRowEditHome handler:^(UIAction *x) { DMDesktopEditHomeScreen(); }]];   // (DesktopDisplay.h finds it by its identifier)
    }
#if MSBD_EXT15
    // (asked also while the feature is off: the notes made on a display are never shown on the iPad by themselves, -dm_noteOwn, so the way to them has
    //  to be there whenever there is such a note. ROOT CAUSE of notes nobody could reach after the switch went off or another engine came: only the
    //  running feature asked for the row. Without a display's desktop and without such a note it adds nothing.)
    MSBDDisplayDesktopMenuRows(self, v, v ? ([[self dm_selectedItems] containsObject:v.item] ? [self dm_selectedItems] : @[v.item]) : @[], sp, top, end);   // (Move to the display / to the iPad; the notes on other displays)
#endif
    NSMutableArray *groups = [NSMutableArray array];
    for (NSArray *g in @[top, end]) if (g.count) [groups addObject:[UIMenu menuWithTitle:@"" image:nil identifier:nil options:UIMenuOptionsDisplayInline children:g]];
    return [UIMenu menuWithTitle:@"" children:groups];
}
// A finger held still on an icon or the empty desktop: our menu opens there (DMFinderShowMenuIn, in the menu window over everything), as on
// Finder's windows. UIKit's Haptic Touch menu lived in the Home Screen's window, under the app windows, so every window faded away while it was up
// and came back after (KT: a preview opening from the desktop must leave the windows where they are, 1.7.2 item 15). The press's other
// gestures let go at that moment (the Home Screen's own hold never starts jiggle mode under the menu); a move after it closes the menu and drags.
// A pointer's click held still: the same, after the same time (1.7.7 item 6b). It used to open at UIKit's first ask for a menu, which comes 0.16 s
// into a click (UIKit's own click-and-hold menu shows 0.74 s in, iPadOS 15.6.1), so a click that went on into a drag a moment later opened the menu
// first: a selection rectangle drawn over the empty desktop's menu, and that menu left open after it (KT).
static const double kDMDesktopHoldMenu = 0.45;
// A pointer's click held still waits as long as UIKit's own click-and-hold menu (0.74 s): a click that pauses before a drag or a selection
// rectangle has that long to start moving, and a secondary click opens the menu at once (KT, 2 Nov: the longer time, 1.7.8).
static const double kDMDesktopHoldMenuPointer = 0.75;
// How long a finger is held before a move is the desktop's -- an icon's drag, the empty desktop's selection rectangle -- rather than a swipe the page
// takes (-dm_event:); the Dock's swipe down asks by the same rule (-dm_touchIsOursFor:).
static inline double DMDesktopHoldToTake(BOOL onIcon) { return onIcon ? 0.3 : 0.35; }
// A finger is at rest once it has stayed within 4 pt for 0.1 s (-dm_event: notes where, -dm_holdCheck: asks): a held finger's own wobble stays
// within that, a drag under way leaves it (40 pt a second or faster).
static const double kDMDesktopRestRadius = 4.0, kDMDesktopRestTime = 0.1;
// Which menu a finger's hold opens (1.7.2 item 15, KT's choice: ours). YES: our Mac menu over the windows -- the same rows as before (Open, Quick
// Look, Get Info, Rename, Hide Name, Duplicate, Share, Move to Trash; on the empty desktop New Folder, New Text File, Clean Up, Show in Finder and
// Edit Home Screen), without the lifted preview: a preview is Quick Look's (Space, or the menu's row). NO would be iPadOS's Haptic Touch menu with
// its preview, in the Home Screen's window (the windows fade while it is up). A pointer's secondary click always opens ours.
// Debug builds: the file /tmp/msb-desktop-fingermenu turns the other way on for a try.
static const BOOL kDMDesktopFingerOwnMenu = YES;
static BOOL DMDesktopFingerOwnMenu(void) {
#if DEBUG
    if (access("/tmp/msb-desktop-fingermenu", F_OK) == 0) return !kDMDesktopFingerOwnMenu;
#endif
    return kDMDesktopFingerOwnMenu;
}
// A pointer's primary press on one of our icons, a sticky note or page 1's empty desktop (DesktopHold.h MSBDDesktopPointerPressOurs, -dm_event:):
// the desktop's from the touch-down, so the Dock's swipe down and Spotlight's pull are refused (-dm_touchIsOursFor:), and every other gesture on
// it lets go now, the Home Screen's own click-and-hold among them, and once more on the next turn of the main queue (UIKit gives a touch its
// gestures around SpringBoard's -sendEvent:: which comes first is UIKit's). Our own (dm.) gestures keep it: the click, the double click.
- (void)dm_pointerPressTake:(UITouch *)t {
    if (!t || t != _track || !_trackPointer || _trackSecondary) return;
    _trackOwner = MSBDTouchDesktop;
    [self dm_noteTakeTouch:t];
    if ([self dm_noteTracked]) DM_FEATURE_MARK("sticky-note-pointer-press"); else DM_FEATURE_MARK("desktop-pointer-press");
    __weak DMDesktop *ws = self; __weak UITouch *wt = t; CFTimeInterval at = _trackAt;
    dispatch_async(dispatch_get_main_queue(), ^{
        DMDesktop *s = ws; UITouch *x = wt;
        if (s && x && s->_track == x && s->_trackAt == at && x.phase != UITouchPhaseEnded && x.phase != UITouchPhaseCancelled) [s dm_noteTakeTouch:x];
    });
}
- (void)dm_holdCheck:(UITouch *)t since:(CFTimeInterval)at {
    if (!t || t != _track || _trackAt != at || _trackMode || _lifted || _band || _editing || _holdMenu || !self.userInteractionEnabled || !self.window) return;
    if (t.phase == UITouchPhaseEnded || t.phase == UITouchPhaseCancelled) return;
    if (_trackOwner == MSBDTouchGivenAway) return;   // (the Dock's swipe down took this touch: no menu from it, DesktopHold.h)
    CFTimeInterval now = CACurrentMediaTime();
    MSBDHoldStep step = MSBDDesktopHoldStep(now - at, now - _trackRestAt, hypot(_trackLast.x - _trackDown.x, _trackLast.y - _trackDown.y), _trackPointer, kDMDesktopRestTime);
    if (step == MSBDHoldNone) return;   // (moved: a drag's, as -dm_event: tells them -- or past the looks' cap)
    // Moving now, short of a drag's distance: on its way into the rectangle or a drag, so no menu yet (1.7.7 fix round, both iPads: a finger that
    // began to move 0.42 s in had the menu opened under it at 0.45 s, closed again by the rectangle two frames later). The press is ours all the
    // same -- held this long, a move is the desktop's --, so its other gestures let go now (the Home Screen's own hold started jiggle mode under a
    // finger that came to rest a moment later), and it is looked at again in a moment: a finger that comes to rest gets its menu. One that keeps
    // wobbling in place (never 0.1 s within 4 pt) but stays within a drag's distance gets it at 1 s all the same: a hold (DesktopHold.h, 1.7.8 --
    // until then it got no menu and, its gestures let go, no jiggle mode either).
    if (step == MSBDHoldWait) {
        _trackOwner = MSBDTouchDesktop;
        for (UIGestureRecognizer *o in [t.gestureRecognizers copy]) if (![o.name hasPrefix:@"dm."] && o.enabled) { o.enabled = NO; o.enabled = YES; }
        __weak DMDesktop *ws = self; __weak UITouch *wt = t;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.05 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [ws dm_holdCheck:wt since:at]; });
        return;
    }
    if (now - _trackRestAt < kDMDesktopRestTime) {
        DM_FEATURE_MARK("desktop-hold-wobble");
        DMLog([NSString stringWithFormat:@"[desktop] a finger held %.2f s within a drag's distance, never at rest: a hold all the same", now - at]);
    }
    _trackOwner = MSBDTouchDesktop;
    if ([self dm_noteHoldMenuFor:t]) return;   // (a sticky note held still: its own menu)
    DMDesktopItemView *v = _trackView;
    if (v) {
        if (!v.window || !v.item) return;
        if (![_sel containsObject:v.item.path]) [self dm_select:@[v.item.path]];
        [self dm_setHasKeys:YES];
    } else {
        if (![self dm_shownAt:_trackDown]) return;
        [_sel removeAllObjects]; [self dm_showSelection];
    }
    UIMenu *menu = [self dm_menuFor:v at:_trackDown];
    UIView *host = DMMenuHost();
    if (!menu || !host) return;
    for (UIGestureRecognizer *o in [t.gestureRecognizers copy]) if (![o.name hasPrefix:@"dm."] && o.enabled) { o.enabled = NO; o.enabled = YES; }   // (the press is ours now)
    _holdMenu = YES;
    DM_FEATURE_MARK("desktop-own-menu");
    DMLog([NSString stringWithFormat:@"[desktop] %@ held still: %@ menu over the windows", _trackPointer ? @"a click" : @"a finger", v ? @"an icon's" : @"the desktop's"]);
    DMFinderShowMenuIn(host, menu, _trackDown);
}
- (UIContextMenuConfiguration *)contextMenuInteraction:(UIContextMenuInteraction *)i configurationForMenuAtLocation:(CGPoint)loc {
    if (_lifted || _trackMode || _band || _editing || !self.userInteractionEnabled) return nil;
    // (a finger, or a pointer's primary click: held still, it opens our menu from our own hold check, -dm_holdCheck: -- UIKit asks here early in a
    //  click, long before a hold, kDMDesktopHoldMenu)
    if (_track && !_trackSecondary && DMDesktopFingerOwnMenu()) return nil;
    if ([self dm_noteOwnsMenu:i]) return [self dm_noteConfigFor:i at:loc];   // (a sticky note's: a right click opens its menu of ours, UIKit's never)
    CGPoint sp = [i.view convertPoint:loc toCoordinateSpace:(self.window.screen ?: [UIScreen mainScreen]).coordinateSpace];
    DMDesktopItemView *v = nil;
    // A pointer's secondary click: the menu is ours, in the menu window over everything (DMFinderShowMenuIn, as Finder's windows show theirs), and
    // the windows stay. UIKit's menu lives in the Home Screen's window, under the app windows, so for it the windows fade away while it is up
    // ("[lights] Home Screen icon menu"): with an app open, Quick Look or Open chosen from a desktop icon's menu made every window go and come back
    // (KT, 1.7.2 item 15). A finger's hold and a click held still: the same menu of ours (DMDesktopFingerOwnMenu, -dm_holdCheck:).
    if (_trackSecondary && _trackPointer && _track && CACurrentMediaTime() - _trackAt < 1.0) {
        if (_ownMenuAt == _trackAt) return nil;   // (asked again for the same press: its menu is up already)
        _trackSecondary = NO;
        DMDesktopItemView *at = i == _bgMenu ? nil : (DMDesktopItemView *)i.view;
        if (i == _bgMenu) {
            UIView *h = [_list hitTest:[_list convertPoint:loc fromView:i.view] withEvent:nil];
            if (h != _list || ![self dm_shownAt:sp]) return nil;
            [_sel removeAllObjects]; [self dm_showSelection];
        } else {
            if (![at isKindOfClass:[DMDesktopItemView class]] || !at.item) return nil;
            if (![_sel containsObject:at.item.path]) [self dm_select:@[at.item.path]];
            [self dm_setHasKeys:YES];
        }
        UIMenu *menu = [self dm_menuFor:at at:sp];
        UIView *host = DMMenuHost();
        DM_FEATURE_MARK("desktop-own-menu");
        DMLog([NSString stringWithFormat:@"[desktop] secondary click: %@ menu over the windows", at ? @"an icon's" : @"the desktop's"]);
        _ownMenuAt = _trackAt;
        CFTimeInterval press = _trackAt; __weak DMDesktop *ws = self;
        dispatch_async(dispatch_get_main_queue(), ^{   // (after UIKit is done with this press)
            // (not for a press that went on into a drag meanwhile -- its moves can come in before this turn of the main queue: the menu then opened
            //  over the drag, and nothing closed it after)
            DMDesktop *s = ws;
            if (!s || s->_trackAt != press || s->_trackMode || s->_lifted || s->_band) { DMLog(@"[desktop] the press went on into a drag before its menu opened: no menu"); return; }
            DMFinderShowMenuIn(host, menu, sp);
        });
        return nil;
    }
    if (i == _bgMenu) {   // (the empty desktop only: an app icon, a widget or one of our icons has its own menu)
        UIView *h = [_list hitTest:[_list convertPoint:loc fromView:i.view] withEvent:nil];
        if (h != _list || ![self dm_shownAt:sp]) return nil;
        if (!_bgAnchor) { _bgAnchor = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 2, 2)]; _bgAnchor.userInteractionEnabled = NO; _bgAnchor.backgroundColor = [UIColor clearColor]; }
        _bgAnchor.center = [self convertPoint:loc fromView:i.view];
        if (_bgAnchor.superview != self) [self addSubview:_bgAnchor];
        [_sel removeAllObjects]; [self dm_showSelection];
    } else {
        v = (DMDesktopItemView *)i.view;
        if (![v isKindOfClass:[DMDesktopItemView class]] || !v.item) return nil;
        if (![_sel containsObject:v.item.path]) [self dm_select:@[v.item.path]];   // (as a Mac's right click: the icon is selected, unless it is part of the selection)
        [self dm_setHasKeys:YES];
    }
    __weak DMDesktop *ws = self; __weak DMDesktopItemView *wv = v;
    return [UIContextMenuConfiguration configurationWithIdentifier:v ? v.item.path : @"desktop" previewProvider:nil actionProvider:^UIMenu *(NSArray *suggested) {
        DMDesktop *s = ws; if (!s) return nil;
        return [s dm_menuFor:wv at:sp];
    }];
}
- (UITargetedPreview *)dm_previewFor:(UIContextMenuInteraction *)i {
    UIPreviewParameters *pp = [UIPreviewParameters new];
    pp.backgroundColor = [UIColor clearColor];
    if (i == _bgMenu) return _bgAnchor.window ? [[UITargetedPreview alloc] initWithView:_bgAnchor parameters:pp] : nil;
    DMDesktopItemView *v = (DMDesktopItemView *)i.view;
    if (!v.window) return nil;
    [v layoutIfNeeded];
    CGRect shape = CGRectInset(v.icon.frame, -6.0, -6.0);
    if (!v.nameHidden) shape = CGRectUnion(shape, v.labelBack.frame);
    pp.visiblePath = [UIBezierPath bezierPathWithRoundedRect:shape cornerRadius:10.0];   // (the icon and its name lift, like an app icon; no name: the icon)
    return [[UITargetedPreview alloc] initWithView:v parameters:pp];
}
- (UITargetedPreview *)contextMenuInteraction:(UIContextMenuInteraction *)i previewForHighlightingMenuWithConfiguration:(UIContextMenuConfiguration *)c { return [self dm_previewFor:i]; }
- (UITargetedPreview *)contextMenuInteraction:(UIContextMenuInteraction *)i previewForDismissingMenuWithConfiguration:(UIContextMenuConfiguration *)c { return [self dm_previewFor:i]; }
// While a Home Screen icon's menu is open SpringBoard puts the Dock's window under the Home Screen's (a window level assertion on its floating
// Dock controller: level -3 instead of 25, measured with winlist), so the menu -- in the Home Screen's window -- is above the Dock. Ours are not
// icon menus, so no such assertion is taken: a desktop icon's menu near the Dock opened behind it (owner, iPadOS 15.6.1 3 Oct). The same level is set here
// while our menu is up, and the Dock's own level comes back when it has gone (unless SpringBoard changed it meanwhile). No assertion object is
// made: creating SpringBoard's private Dock assertions crashed it before (dock/Downloads.m).
- (void)dm_dockUnderMenu:(BOOL)under { DMDesktopDockUnder(@"menu", under, self.window.windowLevel - 1.0); }
- (void)contextMenuInteraction:(UIContextMenuInteraction *)i willDisplayMenuForConfiguration:(UIContextMenuConfiguration *)c animator:(id<UIContextMenuInteractionAnimating>)a {
    _menuOpen = i;
    [self dm_dockUnderMenu:YES];
    DMDesktopItemView *v = i == _bgMenu ? nil : (DMDesktopItemView *)i.view;
    v.transform = CGAffineTransformIdentity;   // (a finger still down that moves on now: the menu goes and the icon is dragged, -dm_event:)
    DMLog([NSString stringWithFormat:@"[desktop] Haptic Touch menu: %@", v ? @"an icon's" : @"the desktop's"]);
}
- (void)contextMenuInteraction:(UIContextMenuInteraction *)i willEndForConfiguration:(UIContextMenuConfiguration *)c animator:(id<UIContextMenuInteractionAnimating>)a {
    if (_menuOpen == i) _menuOpen = nil;
    // (the menu stops counting as a Home Screen menu over everything now that it is going, not when its fade has ended: a window its own row
    //  opened -- Quick Look -- became active and the next tick sent it away for the still-fading menu, so it showed grey and took no keys)
    if (gHomeMenuOpen) { gHomeMenuOpen = NO; DMLog(@"[desktop] menu going: no longer a Home Screen menu over the windows"); DMSyncWindowFade(); }
    __weak DMDesktop *wd = self; __weak UIContextMenuInteraction *wi = i;
    if (a) {
        _menuClosing = i; _menuClosingAt = CACurrentMediaTime();   // (its close plays until the completion: -dm_menuLetsGo: leaves it alone meanwhile)
        [a addCompletion:^{ DMDesktop *d = wd; if (d && d->_menuClosing == wi) d->_menuClosing = nil; if (!d || !d->_menuOpen) DMDesktopDockUnder(@"menu", NO, 0); }];
    } else [self dm_dockUnderMenu:NO];   // (the desktop gone meanwhile: the Dock back all the same)
    if (i == _bgMenu) { UIView *anchor = _bgAnchor; if (a) [a addCompletion:^{ [anchor removeFromSuperview]; }]; else [anchor removeFromSuperview]; }
}
// Which finger a touch is (-[UITouch _pathIndex], the same for every window's copy of one finger), or -1.
static NSInteger DMDesktopTouchFinger(UITouch *t) {
    SEL s = NSSelectorFromString(@"_pathIndex");
    if (![t respondsToSelector:s]) return -1;
    @try { return (NSInteger)((char (*)(id, SEL))objc_msgSend)(t, s); } @catch (NSException *x) { return -1; }
}
// SpringBoard's events (-[SpringBoard sendEvent:]): a finger on the desktop, followed. Held still (0.3 s on an icon, 0.35 s on the empty desktop --
// or until the Haptic Touch menu opened) and then moved: it is ours -- every other gesture on that touch lets go (the page never turns, the menu
// closes) and an icon is dragged, or the empty desktop's selection rectangle is drawn. Moved sooner: a swipe, the page's. Our own long press
// could never begin: UIKit's menu on the same spot makes every other long press wait for it (iPadOS 15.6.1 3 Oct).
- (void)dm_event:(UIEvent *)e {
    // The finger being followed can stop coming in the Home Screen's window: held long enough, the empty desktop's Haptic Touch menu takes its
    // touch, and once that menu has gone UIKit sends that touch nowhere any more -- only the system gesture window's copy of the same finger keeps
    // coming (iPadOS 16.7.7, 3 Oct: the finger's rectangle stopped growing 0.65 s in, until the finger lifted). Then that copy is followed instead.
    UITouch *copy = nil;
    if ((_track || _trackMode) && _trackFinger >= 0 && (!_track || _track.timestamp <= _trackStamp)) {   // (_track is weak: UIKit may have let it go)
        for (UITouch *o in e.allTouches)
            if (o != _track && (o.type == UITouchTypeDirect || o.type == UITouchTypePencil) && o.phase != UITouchPhaseBegan && o.timestamp > _trackStamp && DMDesktopTouchFinger(o) == _trackFinger) { copy = o; break; }   // (never a new finger: its Began is its own)
    }
    for (UITouch *t in e.allTouches) {
        if (t.type != UITouchTypeDirect && t.type != UITouchTypePencil && t.type != UITouchTypeIndirectPointer) continue;   // (a finger, the Pencil, 693, or a pointer's click)
        if (t.phase == UITouchPhaseBegan) {
            _touchBeganAt = CACurrentMediaTime();
            BOOL pointer = DMDesktopPointerTouch(t, e);
#if DEBUG
            // (every touch that begins in the Home Screen's window, for the pointer's path: how it arrives -- type, buttons, the private pointer
            //  flag, radius --, where, and what the desktop does with it)
            if (t.window == self.window && DMTestFlag("/tmp/macstatusbar-debug")) {
                SEL ip = NSSelectorFromString(@"_isPointerTouch"); BOOL flag = NO; @try { if ([t respondsToSelector:ip]) flag = ((BOOL (*)(id, SEL))objc_msgSend)(t, ip); } @catch (NSException *x) {}
                DMLog([NSString stringWithFormat:@"[desktop] touch began: type %ld, pointer %d (buttons %ld, _isPointerTouch %d), radius %.1f, view %@, at %@; tracking %d lifted %d band %d editing %d",
                    (long)t.type, pointer, (long)DMDesktopButtons(e), flag, t.majorRadius, t.view ? NSStringFromClass([t.view class]) : @"nil",
                    NSStringFromCGPoint([t locationInView:nil]), _track != nil, _lifted, _band != nil, _editing]);
            }
#endif
            if (_trackMode && t != _track) {
                // The finger followed was lost without an end -- neither copy reported one. A new finger touching down tells: iOS gives a lost
                // finger's number to the next one (that one's copy must never end the old drag: its lift would drop the files where it tapped), or
                // another finger lands on the desktop while the followed one has said nothing for half a second (a second finger while the first
                // still moves leaves it alone). Its rectangle or drag ends without a drop, and the new touch is taken as usual.
                NSInteger f = DMDesktopTouchFinger(t);
                BOOL reused = f >= 0 && f == _trackFinger;
                BOOL silent = !_track && t.window == self.window && t.timestamp - _trackStamp > 0.5;
                if (reused || silent) {
                    int mode = _trackMode; _trackMode = 0; _trackView = nil; _track = nil;
                    if (mode == 1) { _armed = nil; if (_drag && _drag == gFD) DMFinderDragEnd(_trackLast, NO, NO); [self dm_dragEnded]; } else if (mode == 2) [self dm_bandEnd];
                    else if (mode == 3) [self dm_noteDropAt:_trackLast];   // (a sticky note: let go where it was last seen)
                }
            }
            if (_track || _trackMode || _lifted || _band || _editing || !self.userInteractionEnabled || t.window != self.window) continue;
            CGPoint sp = [t.window convertPoint:[t locationInView:nil] toCoordinateSpace:t.window.screen.coordinateSpace];
            // (by place, not only by the touch's view: a pointer's click on the empty page came with no view at all, iPadOS 15.6.1 3 Oct)
            UIView *at = t.view ?: [self.window hitTest:[self.window convertPoint:sp fromCoordinateSpace:(self.window.screen ?: [UIScreen mainScreen]).coordinateSpace] withEvent:nil];
            BOOL onIcon = at && [at isKindOfClass:[DMDesktopItemView class]] && [at isDescendantOfView:self];
            BOOL onNote = !onIcon && [self dm_noteTrackBegin:at at:sp];   // (a sticky note: followed as an icon is -- held then moved, it is dragged; its top bar at once)
            if (!onIcon && !onNote && at != _list) continue;
            if (!onIcon && !onNote && ![self dm_shownAt:sp]) continue;
            _track = t; _pressTouch = t; _trackView = onIcon ? (DMDesktopItemView *)at : nil; _trackDown = sp; _trackLast = sp; _trackAt = CACurrentMediaTime(); _trackMode = 0;
            _trackRest = sp; _trackRestAt = _trackAt;
            _trackFinger = DMDesktopTouchFinger(t); _trackStamp = t.timestamp;
            _trackPointer = pointer; _trackOwner = MSBDTouchUndecided;
            _trackSecondary = pointer && (DMDesktopButtons(e) & UIEventButtonMaskSecondary) != 0;
            _holdMenu = NO; _trackMoved = NO;
            if (onNote) [self dm_noteHoldCueFor:t];   // (1.8.8.2 B78: a finger held still on a note's paper: it lifts at 0.2 s, the cue that a move drags it)
            if (MSBDDesktopPointerPressOurs(pointer, _trackSecondary, onNote, DMDesktopFingerOwnMenu())) [self dm_pointerPressTake:t];   // (a pointer's primary press: the desktop's from the touch down, no Home Screen editing: DesktopHold.h)
            if (DMDesktopFingerOwnMenu() && !_trackSecondary) {   // (a finger, or a click, held still: our menu, -dm_holdCheck:)
                __weak DMDesktop *ws = self; __weak UITouch *wt = t; CFTimeInterval at = _trackAt;
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((pointer ? kDMDesktopHoldMenuPointer : kDMDesktopHoldMenu) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [ws dm_holdCheck:wt since:at]; });
            }
            continue;
        }
        if (t != _track && t != copy) continue;
        if (t == _track && copy) continue;   // (no news of it in this event: its copy speaks for it)
        _trackStamp = MAX(_trackStamp, t.timestamp);
        // (the touch's own window can be gone once UIKit's menu took it: then where it was last seen counts)
        CGPoint sp = t.window ? [t.window convertPoint:[t locationInView:nil] toCoordinateSpace:(t.window.screen ?: [UIScreen mainScreen]).coordinateSpace] : _trackLast;
        _trackLast = sp;
        if (hypot(sp.x - _trackRest.x, sp.y - _trackRest.y) > kDMDesktopRestRadius) { _trackRest = sp; _trackRestAt = CACurrentMediaTime(); }   // (on its way: -dm_holdCheck:)
        BOOL option = NO; if (@available(iOS 13.4, *)) option = (e.modifierFlags & UIKeyModifierAlternate) != 0;
        option = option || DMTestFlag("/tmp/msb-fdrag-option");
        if (t.phase == UITouchPhaseMoved || t.phase == UITouchPhaseStationary) {
            if (t.phase == UITouchPhaseStationary) continue;
            if (!_trackMode) {
                [self dm_noteBarFirstMove:t];   // (1.8.8.2 B78: a press on a note's top bar is the note's from its first move: the page never turns from there)
                if (hypot(sp.x - _trackDown.x, sp.y - _trackDown.y) <= (_trackPointer ? 4.0 : 10.0)) continue;
                _trackMoved = YES;   // (1.8.8.2 B78: past a drag's distance -- a drag, a swipe given to the page, a press the Dock took: never a note's typing)
                CFTimeInterval held = CACurrentMediaTime() - _trackAt;
                if (_trackOwner == MSBDTouchGivenAway) {   // (the Dock's swipe down fired for it first: its App Library, never our rectangle under it too)
                    DMLog([NSString stringWithFormat:@"[desktop] moved %.2f s after touching down, but the swipe down took this touch: left to it", held]);
                    _track = nil; continue;
                }
                // (a finger that moved at once: a swipe -- the page turns. A pointer drags an icon or draws the rectangle at once, as on a Mac)
                if (!_trackPointer && held < ([self dm_noteTracked] ? [self dm_noteHoldToMove] : DMDesktopHoldToTake(_trackView != nil)) && !_menuOpen) {
#if DEBUG
                    if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[desktop] moved %.2f s after touching down, as a finger: a swipe, left to the page", held]);
#endif
                    _track = nil; continue;
                }
                _trackOwner = MSBDTouchDesktop;   // (the desktop's from here: a Home Screen gesture that asks now is refused, DesktopHold.h)
                // (our menu of this hold goes: the finger moved on, it drags -- out of sight at once, not fading over the drag's first frames: 1.7.7 fix
                //  round, the menu must never show once a move has started)
                if (_holdMenu) { _holdMenu = NO; gOverlay.alpha = 0.0; DMCloseOverlay(); }
                BOOL menuUp = _menuOpen != nil;
                [_menuOpen dismissMenu];   // (an open menu closes the way UIKit closes it; one not open yet never opens: its gestures let go below)
                for (UIGestureRecognizer *o in [t.gestureRecognizers copy]) if (![o.name hasPrefix:@"dm."] && o.enabled && !(menuUp && [_menuGRs containsObject:o])) { o.enabled = NO; o.enabled = YES; }   // (it is ours now)
                if (!menuUp) [self dm_menuLetsGo:_trackView];   // (and the menu of this press, not open yet, is called off in UIKit itself)
                for (UIView *v = self.superview; v; v = v.superview) if ([v isKindOfClass:[UIScrollView class]]) { UIPanGestureRecognizer *pan = ((UIScrollView *)v).panGestureRecognizer; pan.enabled = NO; pan.enabled = YES; }
                DMDesktopItemView *v = _trackView;
                if ([self dm_noteTracked]) {   // (a sticky note held, then moved: track mode 3, it follows the finger -- never Finder's file drag)
                    if (![self dm_noteLiftAt:sp]) { _track = nil; continue; }
                    _trackMode = 3;
                } else if (v && v.window) {
                    _trackMode = 1; [self dm_setHasKeys:YES];
                    if (![_sel containsObject:v.item.path]) [self dm_select:@[v.item.path]];
                    DMLog([NSString stringWithFormat:@"[desktop] %@ on an icon%@: the icon lifts", _trackPointer ? @"a pointer drag" : [NSString stringWithFormat:@"a finger held %.2f s and moved", held], menuUp ? @" (its menu goes)" : @""]);
                    _armed = v;
                    [self dm_liftAt:sp held:v option:option];
                } else if (!v) {
                    _trackMode = 2;
                    DMLog([NSString stringWithFormat:@"[desktop] %@ on the empty desktop: the selection rectangle", _trackPointer ? @"a pointer drag" : [NSString stringWithFormat:@"a finger held %.2f s and moved", held]]);
                    BOOL add = NO; if (@available(iOS 13.4, *)) add = (e.modifierFlags & (UIKeyModifierCommand | UIKeyModifierShift)) != 0;
                    [self dm_bandBeginAt:[self convertPoint:_trackDown fromCoordinateSpace:(self.window.screen ?: [UIScreen mainScreen]).coordinateSpace] add:add];
                } else { _track = nil; continue; }
            }
            if (_trackMode == 1) {
                [self dm_smoothSyncGrabAt:sp ended:NO];
#if DEBUG
                CFTimeInterval t0 = CACurrentMediaTime(); if (_drag && _drag == gFD) DMFinderDragMove(sp, option); DMFDRecMove(CACurrentMediaTime() - t0);   // (/tmp/msb-dragrec: each move's time)
#else
                if (_drag && _drag == gFD) DMFinderDragMove(sp, option);   // (still its own, not one another finger began since: NativeWindowFinder.m DMFDIs)
#endif
            }
            else if (_trackMode == 2) [self dm_bandTo:[self convertPoint:sp fromCoordinateSpace:(self.window.screen ?: [UIScreen mainScreen]).coordinateSpace]];
            else if (_trackMode == 3) [self dm_noteDragTo:sp];
        } else if (t.phase == UITouchPhaseEnded || t.phase == UITouchPhaseCancelled) {
            int mode = _trackMode;
            _track = nil; _trackView = nil; _trackMode = 0; _holdMenu = NO;   // (a menu the hold opened stays: a row is tapped next)
            if (mode == 1) {
                _armed = nil;
                BOOL drop = (t.phase == UITouchPhaseEnded);
                if (drop) [self dm_smoothSyncGrabAt:sp ended:YES];
                if (_drag && _drag == gFD) DMFinderDragEnd(sp, drop, option);
                [self dm_dragEnded];
            }
            else if (mode == 2) [self dm_bandEnd];
            else if (mode == 3) [self dm_noteDropAt:sp];
        }
    }
}
// A gesture of the Home Screen's asks to begin (dock/Dock.x: the search view's -- the Dock's swipe down that opens the App Library, Spotlight's pull):
// is its touch the desktop's? The finger followed above once held long enough that a move is the desktop's, a pointer's press at once, and one already
// dragging, drawing the rectangle or holding its menu. UIKit's pans begin a few points before -dm_event: takes a move (10 pt), so the swipe down was
// decided first: a finger held 0.35-0.45 s and then moved down drew the rectangle and opened the App Library too (1.7.7 fix round, both iPads; held
// longer, the hold's menu had already made the other gestures let go).
// Decided once per touch (DesktopHold.h, 1.7.8; the fix-round review's N1): the first "ours" sticks, and a touch the swipe down took
// (-dm_touchGivenAwayFor:) is never the desktop's after -- asked separately, the pan's early "not yet" and the move's later "ours" both acted on
// one finger, the App Library under the rectangle.
- (BOOL)dm_touchIsOursFor:(UIGestureRecognizer *)g {
    UITouch *t = _track;
    if (!t || ![t.gestureRecognizers containsObject:g]) return NO;
    return MSBDDesktopTouchOursAnswer(&_trackOwner, _trackMode != 0, _holdMenu, _trackPointer, CACurrentMediaTime() - _trackAt, [self dm_noteTracked] ? [self dm_noteHoldToMove] : DMDesktopHoldToTake(_trackView != nil));
}
- (void)dm_touchGivenAwayFor:(UIGestureRecognizer *)g {
    UITouch *t = _track;
    if (!t || ![t.gestureRecognizers containsObject:g]) return;
    MSBDDesktopTouchGiveAway(&_trackOwner);
    if (_trackOwner == MSBDTouchGivenAway) { DM_FEATURE_MARK("desktop-touch-given-away"); DMLog(@"[desktop] the swipe down took this touch: the desktop lets it go"); }
}
// ---- rename in place ----
- (void)dm_beginRename:(NSString *)path {
    if ([path isEqualToString:@MSBD_VOL_KEY_IPAD] || DMFinderDriveInfo(DMFinderReal(path)) != nil) return;
    DM_FEATURE_MARK("desktop-rename");
    [self dm_noteEnd:@"a name is edited"];   // (1.8.8.1: one or the other in the typing window -- a new folder's name a moment after a tap on a note ends the note first)
    [self dm_endRename:YES];
    DMDesktopItemView *v = _views[path.lastPathComponent];
    if (!v || !DMFinderCanChange(path)) return;
    [self dm_select:@[path]];
    UITextField *tf = [[UITextField alloc] initWithFrame:CGRectZero];
    tf.font = _font ?: [UIFont systemFontOfSize:12.0]; tf.textAlignment = NSTextAlignmentCenter;
    tf.backgroundColor = [UIColor systemBackgroundColor]; tf.textColor = [UIColor labelColor];
    tf.layer.borderColor = [[UIColor systemBlueColor] colorWithAlphaComponent:0.8].CGColor; tf.layer.borderWidth = 1.5; tf.layer.cornerRadius = 3.0;
    tf.autocorrectionType = UITextAutocorrectionTypeNo; tf.autocapitalizationType = UITextAutocapitalizationTypeNone; tf.spellCheckingType = UITextSpellCheckingTypeNo;
    tf.smartQuotesType = UITextSmartQuotesTypeNo; tf.smartDashesType = UITextSmartDashesTypeNo; tf.returnKeyType = UIReturnKeyDone;
    tf.text = v.item.name; tf.delegate = self;
    // (a name edited on the desktop is the desktop's: its window is the key window and the field has the typing; an active native window stays
    //  active and in front, as a touch on the desktop leaves it (1.7.8). SpringBoard's own key handling comes before the field's: there the desktop
    //  goes first while it renames (-dm_hasKeys), so Return ends the rename and never reaches Finder -- it did, 1.6.0 parity pass on 17.5 / 16.7.7)
    UIWindow *key = nil; for (UIWindow *w in self.window.windowScene.windows) if (w.isKeyWindow) key = w;
    _keyBefore = key;
    // (in a window of its own above the app windows and the Dock, so its keyboard is above them too: DMDesktopRenameHost)
    _renameField = tf; _renamePath = path; _renamePlaced = NO;
    UIView *host = DMDesktopRenameHost(), *parent = host ?: (UIView *)self;
    [parent addSubview:tf];
    [self dm_fitRenameField];   // (its place under the icon, in the host's points)
    DMDesktopFocus(YES);
    UIWindow *typeIn = host ? gDesktopRenameWindow : self.window;
    if (!typeIn.isKeyWindow) [typeIn makeKeyWindow];
    [tf becomeFirstResponder];
    NSString *base = (!v.item.dir && v.item.name.pathExtension.length && v.item.name.stringByDeletingPathExtension.length) ? v.item.name.stringByDeletingPathExtension : v.item.name;
    UITextPosition *start = tf.beginningOfDocument, *end = [tf positionFromPosition:start offset:(NSInteger)base.length];
    if (end) tf.selectedTextRange = [tf textRangeFromPosition:start toPosition:end];
    [self dm_fitRenameField];
    DMLog([NSString stringWithFormat:@"[desktop] rename in place (first responder %d, %@)", tf.isFirstResponder, host ? [NSString stringWithFormat:@"its own window at %.1f", gDesktopRenameWindow.windowLevel] : @"in the desktop"]);
}
// The on-screen keyboard covers the lower part of the screen: a name edited there (an icon low on the desktop, a New Text File made where the
// finger was) stood hidden under it (iPadOS 16.7.7, landscape). The field moves up above the keyboard while it is up, and back under its icon after.
// Its place is worked out in screen points from its icon each time (the icons move with a turn) and put into whatever holds the field.
- (void)dm_fitRenameField {
    [self dm_noteFit];   // (a sticky note being typed in: lifted over the keyboard, fitted again after a turn)
    UITextField *tf = _renameField;
    UIView *host = tf.superview;
    if (!tf || !host) return;
    DMDesktopItemView *v = _views[_renamePath.lastPathComponent];
    if (v && v.window) {   // (under its icon, as wide as its name and at least 140 points)
        CGRect lf = [v convertRect:v.label.frame toView:self];
        CGRect own = CGRectMake(CGRectGetMidX(lf) - MAX(lf.size.width, 140.0) / 2.0, lf.origin.y - 2.0, MAX(lf.size.width, 140.0), lf.size.height + 4.0);
        _renameHome = [self convertRect:own toCoordinateSpace:(self.window.screen ?: [UIScreen mainScreen]).coordinateSpace];
    }
    CGRect f = MSBDRenameFieldFrame(_renameHome, gOwnKeyboardFrame);   // (DesktopRename.h; both in screen points)
    CGRect local = [host convertRect:f fromCoordinateSpace:(host.window.screen ?: [UIScreen mainScreen]).coordinateSpace];
    if (!DMDesktopFrameOK(local)) return;
    CGRect now = tf.frame;
    if (_renamePlaced && fabs(now.origin.x - local.origin.x) < 0.5 && fabs(now.origin.y - local.origin.y) < 0.5 && fabs(now.size.width - local.size.width) < 0.5 && fabs(now.size.height - local.size.height) < 0.5) return;
    if (!_renamePlaced) { _renamePlaced = YES; if (DMDesktopFrameOK(local)) tf.frame = local; return; }
    [UIView animateWithDuration:0.2 animations:^{ if (DMDesktopFrameOK(local)) tf.frame = local; }];
    DMLog([NSString stringWithFormat:@"[desktop] rename field %@ (keyboard %@, field on the screen %@)", CGRectEqualToRect(f, _renameHome) ? @"under its icon" : @"above the keyboard", NSStringFromCGRect(gOwnKeyboardFrame), NSStringFromCGRect(f)]);
}
- (void)dm_endRename:(BOOL)commit {
    UITextField *tf = _renameField; NSString *path = _renamePath;
    if (!tf) return;
    _renameField = nil; _renamePath = nil;
    NSString *t = [tf.text stringByTrimmingCharactersInSet:[NSCharacterSet newlineCharacterSet]];
    BOOL hosted = tf.window && tf.window == gDesktopRenameWindow;
    [tf resignFirstResponder]; [tf removeFromSuperview];
    DMDesktopFocus(NO);
    DMDesktopRenameHostDone();
    UIWindow *before = _keyBefore; _keyBefore = nil;
    if (before && before != self.window && before != gDesktopRenameWindow && !before.hidden) [before makeKeyWindow];
    else if (hosted && self.window && !self.window.hidden && !self.window.isKeyWindow) [self.window makeKeyWindow];   // (the keys where the old way left them)
    if (commit && t.length && ![t isEqualToString:path.lastPathComponent]) {
        NSArray *f = _places[path.lastPathComponent]; if (f && !_places[t]) _places[t] = f;   // (the new name takes the place at once)
        if (DMNamesHiddenRenaming(_hiddenNames, path.lastPathComponent, t, [NSSet setWithArray:[_items valueForKey:@"name"] ?: @[]])) [self dm_saveNames];   // (and its hidden name)
        _selectWhenListed = @[[path.stringByDeletingLastPathComponent stringByAppendingPathComponent:t]];   // (and stays selected, as on a Mac)
        DMFinderOps().path = _folder;
        [DMFinderOps() dm_renameItem:path to:t];
    }
    DMLog([NSString stringWithFormat:@"[desktop] rename in place ended: %@", commit ? @"kept the typing" : @"name kept"]);
}
- (BOOL)textFieldShouldReturn:(UITextField *)tf { if (tf == _renameField) { [self dm_endRename:YES]; return NO; } return YES; }
- (void)textFieldDidEndEditing:(UITextField *)tf { if (tf == _renameField) [self dm_endRename:YES]; }

// ---- keys (a hardware keyboard, while the desktop was clicked last) ----
// A text field of SpringBoard's has the typing -- the App Library's search, Spotlight's, the Dock's Downloads search: the first responder of the
// key window, a text input (`except`: the desktop's own rename field). Its keys are its own, never the desktop's (1.7.4 item 19: Cmd-A typed in the
// App Library's search field selected every desktop item, the desktop having the keys with nothing in front of it).
static BOOL DMSBTextFieldTyping(UIResponder *except) {
    if (DMTestFlag("/tmp/msb-desktop-textkeys")) return NO;   // (debug: as before 1.7.4)
    return DMSBTextInputTypingBut(gDesktopRenameWindow, except);   // (StatusBar.x's walk; the desktop's own typing window never counts, 1.8.8.1)
}
// (the desktop has the keys when it was clicked last, or when nothing is in front of it: no Finder window active, no app in front -- and no text
//  field of SpringBoard's typing, DMSBTextFieldTyping)
- (BOOL)dm_hasKeys { return (_hasKeys || _renameField || [self dm_noteActive] || (!gNativeActive && !DMActiveApp())) && self.window && self.userInteractionEnabled && !_editing && !DMSBTextFieldTyping(_renameField); }
- (void)dm_setHasKeys:(BOOL)has { _hasKeys = has; DMDesktopKeysFocus(has); }   // (and SpringBoard's keyboard focus with them, DMDesktopKeysFocus)
- (BOOL)dm_ownsKeys { return _hasKeys; }   // (clicked last: given back when a native window is made active, DMDesktopYieldKeys)
- (BOOL)dm_typingNow { return _renameField != nil || [self dm_noteActive]; }
- (void)dm_typingEnd:(NSString *)why {
    [self dm_noteEnd:why];   // (a sticky note: saved)
    if (!_renameField) return;
    DMLog([NSString stringWithFormat:@"[desktop] the desktop's typing ends: %@", why]);
    [self dm_endRename:YES];
}
// ---- the arrow keys and Quick Look on the desktop (1.8.4.2, KT 9 Nov; the rule: common/DesktopArrows.h) ------------------------------------
- (NSArray<DMDesktopItemView *> *)dm_arrowViews {   // (the icons that are there to move to, in reading order: not one being dragged or hidden)
    NSMutableArray<DMDesktopItemView *> *shown = [NSMutableArray array];
    for (DMFinderItem *it in [self dm_allItems]) { DMDesktopItemView *v = _views[it.name]; if (v && !v.hidden && v.alpha > 0.45 && ![_dragViews containsObject:v]) [shown addObject:v]; }
    long n = (long)shown.count;
    if (n < 2) return shown;
    double *x = malloc(sizeof(double) * n), *y = malloc(sizeof(double) * n); long *o = malloc(sizeof(long) * n);
    for (long i = 0; i < n; i++) { x[i] = shown[i].center.x; y[i] = shown[i].center.y; }
    MSBDDesktopReadingOrder(x, y, n, _cellH, o);
    NSMutableArray<DMDesktopItemView *> *ordered = [NSMutableArray arrayWithCapacity:n];
    for (long i = 0; i < n; i++) [ordered addObject:shown[o[i]]];
    free(x); free(y); free(o);
    return ordered;
}
// One step from the icon selected last: that icon alone is the selection then, and an open Quick Look follows it. The path now selected, nil if it stayed.
- (NSString *)dm_stepSelection:(int)move {
    if (_editing || _renameField) return nil;
    NSArray<DMDesktopItemView *> *views = [self dm_arrowViews];
    long n = (long)views.count, from = -1;
    if (!n) return nil;
    NSString *last = _sel.lastObject;
    for (long i = 0; last && i < n; i++) if ([views[i].item.path isEqualToString:last]) { from = i; break; }
    long to = -1;
    if (move == MSBD_STEP_SWIPE_NEXT || move == MSBD_STEP_SWIPE_PREV) to = MSBDPreviewStep(move, 0, 1, from, n);
    else {
        double *x = malloc(sizeof(double) * n), *y = malloc(sizeof(double) * n);
        for (long i = 0; i < n; i++) { x[i] = views[i].center.x; y[i] = views[i].center.y; }
        to = MSBDDesktopArrowTarget(move, x, y, n, from, _cellW, _cellH);
        free(x); free(y);
    }
    if (to < 0 || to >= n || (to == from && _sel.count == 1)) return nil;
    NSString *p = views[to].item.path;
    [self dm_select:@[p]];
    [[self dm_quickLookWindow] dm_follow:p];
    return p;
}
// (YES only when the selection moved: otherwise the key goes on as it did before the desktop had arrows; nothing under the Cover Sheet or the App Switcher, whose keys these are)
- (BOOL)dm_arrow:(int)move { DM_FEATURE_MARK("desktop-arrow-keys"); if (DMCoverSheetShown() || DMSwitcherVisible()) return NO; return [self dm_stepSelection:move] != nil; }
- (DMQuickLookWindow *)dm_quickLookWindow {
    for (DMNativeWindow *w in gNativeWindowsEverywhere) if ([w isKindOfClass:[DMQuickLookWindow class]] && ((DMQuickLookWindow *)w).browser == (id)self && !w.hidden) return (DMQuickLookWindow *)w;
    return nil;
}
// Space: Quick Look on the selected icon; Space again while it is open closes it, as in Finder.
- (void)dm_quickLookSelected:(NSArray<DMFinderItem *> *)sel {
    DMQuickLookWindow *q = [self dm_quickLookWindow];
    if (q) { [q close]; return; }
    DMFinderItem *it = nil;
    for (DMFinderItem *x in sel) {
        if (MSBDVolIsNonFileKey(x.name.UTF8String)) continue;
        if (!it || [x.path isEqualToString:_sel.lastObject]) it = x;
    }
    if (it) DMQuickLookOpenFrom(it.path, self);
}
// (DMQuickLookBrowser: Quick Look opened from the desktop moves through its icons as from a Finder window, and hands the keys back when closed by a key)
- (NSString *)dm_previewStep:(int)move { return [self dm_stepSelection:move]; }
- (void)dm_previewSelect:(NSString *)path { if (_views[path.lastPathComponent]) [self dm_select:@[path]]; }
- (NSArray<NSString *> *)dm_previewPaths {   // (files and documents, in reading order; never a folder, volume or an app, as Finder's)
    NSMutableArray *a = [NSMutableArray array];
    for (DMDesktopItemView *v in [self dm_arrowViews]) { DMFinderItem *it = v.item; if (!MSBDVolIsNonFileKey(it.name.UTF8String) && (!it.dir || (it.package && ![it.name.pathExtension.lowercaseString isEqualToString:@"app"])) && !it.cloud && !it.app) [a addObject:it.path]; }
    return a;
}
- (void)dm_previewClosed { [self dm_setHasKeys:YES]; }
- (BOOL)dm_handleKey:(UIKey *)key {
    UIKeyModifierFlags m = key.modifierFlags & (UIKeyModifierCommand | UIKeyModifierShift | UIKeyModifierAlternate | UIKeyModifierControl);
    BOOL cmd = m == UIKeyModifierCommand, cmdShift = m == (UIKeyModifierCommand | UIKeyModifierShift), none = m == 0;
    long c = MSBDCommandKeyOf(key, (long)key.keyCode, (m & UIKeyModifierCommand) != 0);
    if ([self dm_noteActive]) return [self dm_noteKey:key];   // (a sticky note being typed in: Esc, its Command editing keys; the rest is typed)
    if (_renameField) {
        if (MSBDComposing(_renameField)) return NO;   // (an input method's word: its own keys, Composing.h)
        if (c == UIKeyboardHIDUsageKeyboardEscape && none) { [self dm_endRename:NO]; return YES; }
        if (c == UIKeyboardHIDUsageKeyboardReturnOrEnter && none) { [self dm_endRename:YES]; return YES; }
        return NO;   // (Command-A stays without effect here: nobody asks on the desktop when a name loses its ending, a Finder window does)
    }
    NSArray<DMFinderItem *> *sel = [self dm_selectedItems];
    DMFinderWindow *ops = DMFinderOps();
    switch (c) {
        case UIKeyboardHIDUsageKeyboardSpacebar: if (none && sel.count) { [self dm_quickLookSelected:sel]; return YES; } break;
        case UIKeyboardHIDUsageKeyboardReturnOrEnter: if (none && sel.count == 1) { [self dm_beginRename:sel.firstObject.path]; return YES; } break;
        case UIKeyboardHIDUsageKeyboardO: if (cmd && sel.count) { [self dm_openItems:sel]; return YES; } break;
        case UIKeyboardHIDUsageKeyboardDownArrow: if (cmd && sel.count) { [self dm_openItems:sel]; return YES; } if (none) return [self dm_arrow:MSBD_STEP_DOWN]; break;
        case UIKeyboardHIDUsageKeyboardUpArrow: if (none) return [self dm_arrow:MSBD_STEP_UP]; break;
        case UIKeyboardHIDUsageKeyboardLeftArrow: if (none) return [self dm_arrow:MSBD_STEP_LEFT]; break;
        case UIKeyboardHIDUsageKeyboardRightArrow: if (none) return [self dm_arrow:MSBD_STEP_RIGHT]; break;
        case UIKeyboardHIDUsageKeyboardDeleteOrBackspace: if (cmd && sel.count) { [self dm_trash:sel]; return YES; } break;
        case UIKeyboardHIDUsageKeyboardE: if (cmd && sel.count && DMDriveCanEject()) {
            BOOL any = NO;
            for (DMFinderItem *x in sel) if (MSBDVolKeyAllowsEject(x.name.UTF8String, 1)) { any = YES; if (!DMDriveEjecting(x.path)) DMDriveEject(x.path, x.display); }
            if (any) return YES;
        } break;
        case UIKeyboardHIDUsageKeyboardI: if (cmd && sel.count) { for (DMFinderItem *x in sel) [ops getInfo:x]; return YES; } break;
        case UIKeyboardHIDUsageKeyboardZ: if (cmd && [ops dm_canUndo]) { ops.path = _folder; [ops dm_undo]; return YES; } break;
        case UIKeyboardHIDUsageKeyboardA: if (cmd) { [self dm_select:[[self dm_allItems] valueForKey:@"path"]]; return YES; } break;
        case UIKeyboardHIDUsageKeyboardC: if (cmd && sel.count) {
            NSMutableArray<NSString *> *cp = [NSMutableArray array];
            for (DMFinderItem *x in sel) if (!MSBDVolIsNonFileKey(x.name.UTF8String)) [cp addObject:x.path];
            if (cp.count) MSBDCoreDeskSetFinderClipboard(cp);
            return YES;
        } break;
        case UIKeyboardHIDUsageKeyboardN: if (cmdShift) { [self dm_newFolderAt:[self dm_screen:CGPointMake(CGRectGetMidX(self.bounds), CGRectGetMidY(self.bounds))]]; return YES; } break;
        case UIKeyboardHIDUsageKeyboardD: if (cmdShift) { DMFinderOpen(_folder, YES); return YES; } break;
        case UIKeyboardHIDUsageKeyboardEscape: if (none && sel.count) { [self dm_select:@[]]; return YES; } break;
        default: break;
    }
    return NO;
}

// One line for the untested-iPadOS diagnostics (DMDesktopDiag): page 1's list (class, size), whether page 1 shows, jiggle mode, how many of our
// icons, and what lies on the page (app icons / widgets kept free, the list's focus guides, the page dots) -- the facts that tell, from a report,
// whether the Home Screen still has the shape this desktop expects. Names and numbers only (no file names).
- (NSString *)dm_diagLine {
    UIView *list = _list;
    NSUInteger icons = 0, widgets = 0, guides = 0;
    Class iv = objc_getClass("SBIconView"), fg = objc_getClass("SBHFocusGuideView");
    for (UIView *v in list.subviews) {
        if (v == self) continue;
        if (iv && [v isKindOfClass:iv]) { if ([NSStringFromClass([v class]) containsString:@"Widget"]) widgets++; else icons++; }
        else if ([NSStringFromClass([v class]) containsString:@"Widget"]) widgets++;
        else if (fg && [v isKindOfClass:fg]) guides++;
    }
    NSUInteger occupied = [self dm_occupied].count;
    return [NSString stringWithFormat:@"page1 %@ %.0fx%.0f shown %d editing %d alpha %.1f; items %lu; on page: icons %lu widgets %lu guides %lu, kept free %lu%@",
            list ? NSStringFromClass([list class]) : @"none", list.bounds.size.width, list.bounds.size.height, [self dm_pageShowing], _editing, self.alpha,
            (unsigned long)_items.count, (unsigned long)icons, (unsigned long)widgets, (unsigned long)guides, (unsigned long)occupied, [self dm_noteDiag]];
}

#if DEBUG
// desk_<what>[:<arg>] (StatusBar.x trigger): the desktop's state and actions for tests -- names only of the test items.
- (void)dm_debug:(NSString *)spec {
    NSRange r = [spec rangeOfString:@":"];
    NSString *act = r.location == NSNotFound ? spec : [spec substringToIndex:r.location], *arg = r.location == NSNotFound ? nil : [spec substringFromIndex:r.location + 1];
    DMDesktopItemView *v = arg ? _views[arg] : nil;
    if ([act isEqualToString:@"state"]) {
        DMLog([NSString stringWithFormat:@"[desktop] test state: list %@ %@, items %lu, side %.1f cell %.0fx%.0f font %@ %.1f, editing %d, alpha %.2f, area %@, selected %lu, keys %d",
               _list ? NSStringFromClass([_list class]) : @"none", NSStringFromCGRect(_list.frame), (unsigned long)_items.count, _side, _cellW, _cellH, _font.fontName, _font.pointSize, _editing, self.alpha,
               NSStringFromCGRect([self dm_area]), (unsigned long)_sel.count, _hasKeys]);
        for (NSString *n in _views) if ([n hasPrefix:@"MSB"]) DMLog([NSString stringWithFormat:@"[desktop] test icon %@ at %@ (screen %@) selected %d", n, NSStringFromCGRect(_views[n].frame), NSStringFromCGPoint([self dm_screen:_views[n].center]), _views[n].selected]);
        NSUInteger hits = 0; for (NSValue *o in [self dm_occupied]) for (NSString *n in _views) if (CGRectIntersectsRect(o.CGRectValue, _views[n].frame)) hits++;
        DMLog([NSString stringWithFormat:@"[desktop] test occupied: %lu icon views", (unsigned long)[self dm_occupied].count]);
        DMLog([NSString stringWithFormat:@"[desktop] test: %lu icon(s) over an app icon or widget", (unsigned long)hits]);
    }
    else if ([act isEqualToString:@"select"] && v) [self dm_select:@[v.item.path]];
    else if ([act isEqualToString:@"selectall"]) [self dm_select:[_items valueForKey:@"path"]];
    else if ([act isEqualToString:@"edit"]) {   // edit:<0|1>: the Home Screen's jiggle mode on / off (the icon manager's own switch)
        id im = DMCall(DMSBManager("SBIconController"), @"iconManager");
        if ([im respondsToSelector:@selector(setEditing:)]) ((void (*)(id, SEL, BOOL))objc_msgSend)(im, @selector(setEditing:), [arg boolValue]);
    }
    else if ([act isEqualToString:@"open"] && v) [self dm_openItems:@[v.item]];
    else if ([act isEqualToString:@"menutitles"]) {   // menutitles[:<name>]: the menu's rows for that icon (with the selection), or the empty desktop's
        UIMenu *m = [self dm_menuFor:v at:CGPointZero]; NSMutableArray *t = [NSMutableArray array];
        for (UIMenuElement *g in m.children) { if ([g isKindOfClass:[UIMenu class]]) { for (UIMenuElement *x in ((UIMenu *)g).children) [t addObject:[NSString stringWithFormat:@"%@%@", x.title, [x isKindOfClass:[UIAction class]] && (((UIAction *)x).attributes & UIMenuElementAttributesDisabled) ? @" (off)" : [x isKindOfClass:[UIAction class]] && (((UIAction *)x).attributes & UIMenuElementAttributesDestructive) ? @" (red)" : @""]]; [t addObject:@"|"]; } }
        DMLog([NSString stringWithFormat:@"[desktop] test menu: %@", [t componentsJoinedByString:@" "]]); }
    else if ([act isEqualToString:@"hidename"] && v) [self dm_setNamesHidden:!DMNamesHiddenEvery(_hiddenNames, @[v.item.name]) for:@[v.item.name]];   // hidename:<name>: its Hide / Show Name
    else if ([act isEqualToString:@"names"]) {   // names: the record (test items only) and each test icon's name: shown or hidden, its frame, VoiceOver's label
        NSMutableArray *rec = [NSMutableArray array]; for (NSString *n in DMNamesHiddenToStore(_hiddenNames)) [rec addObject:[n hasPrefix:@"MSB"] ? n : @"(other)"];
        DMLog([NSString stringWithFormat:@"[desktop] test names: record [%@], every name hidden %d", [rec componentsJoinedByString:@", "], gDesktopHideNames]);
        for (NSString *n in _views) if ([n hasPrefix:@"MSB"]) { DMDesktopItemView *x = _views[n];
            DMLog([NSString stringWithFormat:@"[desktop] test name %@: hidden %d (label %d, capsule %d), frame %@, ax \"%@\"", n, x.nameHidden, x.label.hidden, x.labelBack.hidden, NSStringFromCGRect(x.frame), x.accessibilityLabel]); }
    }
    else if ([act isEqualToString:@"cleanup"]) [self dm_cleanUp];
    else if ([act isEqualToString:@"dup"] && v) [self dm_duplicate:@[v.item]];
    else if ([act isEqualToString:@"rename"] && v) [self dm_beginRename:v.item.path];
    else if ([act isEqualToString:@"renameto"]) { NSArray *q = [arg componentsSeparatedByString:@"|"]; DMDesktopItemView *x = q.count == 2 ? _views[q[0]] : nil; if (x) { DMFinderOps().path = _folder; [DMFinderOps() dm_renameItem:x.item.path to:q[1]]; } }
    else if ([act isEqualToString:@"trash"] && v) [self dm_trash:@[v.item]];
    else if ([act isEqualToString:@"newfolder"]) [self dm_newFolderAt:[self dm_screen:CGPointMake(CGRectGetMidX(self.bounds), CGRectGetMidY(self.bounds))]];
    else if ([act isEqualToString:@"newtext"]) { NSArray *q = [arg componentsSeparatedByString:@","];   // newtext[:<x>,<y>]: New Text File at that screen point
        [self dm_newTextFileAt:q.count == 2 ? CGPointMake([q[0] doubleValue], [q[1] doubleValue]) : [self dm_screen:CGPointMake(CGRectGetMidX(self.bounds), CGRectGetMidY(self.bounds))]]; }
    else if ([act isEqualToString:@"undo"]) { DMFinderOps().path = _folder; [DMFinderOps() dm_undo]; }
    else if ([act isEqualToString:@"endrename"]) [self dm_endRename:[arg isEqualToString:@"1"]];
    else if ([act isEqualToString:@"type"] && _renameField) _renameField.text = arg;
    else if ([act isEqualToString:@"place"]) { NSArray *q = [arg componentsSeparatedByString:@","]; DMDesktopItemView *x = q.count == 3 ? _views[q[0]] : nil;   // place:<name>,<x>,<y>: as if dropped there (screen point)
        if (x) { CGRect area = [self dm_area]; CGPoint p = [self convertPoint:CGPointMake([q[1] doubleValue], [q[2] doubleValue]) fromCoordinateSpace:(self.window.screen ?: [UIScreen mainScreen]).coordinateSpace];
                 DMPlacer pl; [self dm_placer:&pl area:area]; for (NSString *n in _views) if (_views[n] != x) DMPlacerTake(&pl, _views[n].frame);
                 int fits = 1; CGPoint c = DMPlacerPlaceNear(&pl, p, &fits); DMPlacerFree(&pl);
                 if (fits) _places[x.item.name] = [self dm_fractionFor:c area:area];
                 [self dm_savePlaces]; [self dm_placeAgain]; } }
    else if ([act isEqualToString:@"folderimage"]) { _folderImage = nil; [self dm_list]; }
    else if ([act isEqualToString:@"note"]) [self dm_noteDebug:arg ?: @"state"];   // note:<what>[,<args>]: the sticky notes (DesktopNotes.h)
#if MSBD_EXT15
    else if ([act isEqualToString:@"display"]) MSBDDisplayDesktopDebug(arg ?: @"state");   // display:<what>[,<args>]: the desktop on an external display (MSBDDesktopDisplay.h)
#endif
    // ---- the app icons' corners (1.7.9 item 4, DesktopCorner.h) ----
    else if ([act isEqualToString:@"corner"]) {   // corner: the corner in force, the Home Screen's shape read and where from, each app icon's picture source
        DMLog([NSString stringWithFormat:@"[desktop] test corner: set %.4f, home %.4f custom %d (%@), info %.1f pt x%.0f r %.2f, gen %lu, force %d, side %.1f, engine: probe %d, Home Screen's icons %d",
               gDesktopAppCorner, gDesktopThemeCorner, gDesktopThemeCustom, gDesktopThemeFrom, gDesktopThemeInfo.size.width, gDesktopThemeInfo.scale,
               gDesktopThemeInfo.continuousCornerRadius, (unsigned long)gDesktopCornerGen, gDesktopCornerForce, _side, gDesktopProbeEngine, gDesktopHomeEngine]);
        for (DMFinderItem *it in _items) if ([it.name hasSuffix:@".app"]) { NSString *from = nil; MSBDPaintedTile t; UIImage *a = DMDesktopAppArtwork(DMDesktopAppBundleID(it.path), it.path, [UIScreen mainScreen].scale, &from, &t);
            CGRect part = a ? DMDesktopTileWindow(t, gDesktopAppCorner >= 0 ? gDesktopAppCorner : gDesktopThemeCorner, a.size.width * a.scale) : kDMDesktopWhole;
            DMLog([NSString stringWithFormat:@"[desktop] test corner app %@ (%@): picture before the mask from %@ %@, shown %@; painted tile %@, part shown %@", [it.name hasPrefix:@"MSB"] || [it.name hasPrefix:@"Tips"] ? it.name : @"(other)",
                   DMDesktopAppBundleID(it.path) ? @"has id" : @"no id", from, a ? NSStringFromCGSize(a.size) : @"-", NSStringFromCGSize(_views[it.name].icon.image.size),
                   t.found ? [NSString stringWithFormat:@"%.3f %.3f %.3f %.3f corner %.3f", t.x0, t.y0, t.x1, t.y1, t.fraction] : @"none", NSStringFromCGRect(part)]); }
    }
    else if ([act isEqualToString:@"cornerprobe"]) {   // cornerprobe[:<side>]: the Home Screen's shape as read at that side (the Home Screen's by default) -> /tmp/msb-cornerprobe.png
        MSBDIconImageInfo i = gDesktopThemeInfo;
        if (arg.doubleValue > 8) { double k = i.size.width > 0 ? i.continuousCornerRadius / i.size.width : MSBD_DESKTOP_CORNER_IPADOS; i.size = CGSizeMake(arg.doubleValue, arg.doubleValue); i.continuousCornerRadius = k * arg.doubleValue; }
        if (i.scale < 1) i.scale = [UIScreen mainScreen].scale;
        BOOL engine = NO; UIImage *p = DMDesktopCornerProbe(i, &engine); double gap = 0, f = p ? DMDesktopReadEngineMask(p, &gap) : -1;
        BOOL ok = p && [UIImagePNGRepresentation(p) writeToFile:@"/tmp/msb-cornerprobe.png" atomically:NO];
        DMLog([NSString stringWithFormat:@"[desktop] test cornerprobe at %.1f pt (x%.0f, SpringBoard's corner %.2f): picture %@ %@, engine %d, asked %d, fit %.4f (radius %.2f pt) gap %.3f px custom %d, png %d",
               i.size.width, i.scale, i.continuousCornerRadius, p ? NSStringFromCGSize(p.size) : @"none", p ? [NSString stringWithFormat:@"x%.0f", p.scale] : @"", engine, gDesktopProbeAsked, f, f * i.size.width, gap, MSBDCornerIsCustom(gap), ok]);
    }
    else if ([act isEqualToString:@"cornerart"] && v) {   // cornerart:<name>: that app's pictures -> /tmp/msb-corner-{art,home,shown}.png (before the mask, the Home Screen's, shown)
        NSString *from = nil; NSString *bid = DMDesktopAppBundleID(v.item.path); MSBDPaintedTile t;
        UIImage *a = DMDesktopAppArtwork(bid, v.item.path, [UIScreen mainScreen].scale, &from, &t), *h = DMFinderIcon(v.item, _side), *s = v.icon.image;
        BOOL w1 = a && [UIImagePNGRepresentation(a) writeToFile:@"/tmp/msb-corner-art.png" atomically:NO], w2 = h && [UIImagePNGRepresentation(h) writeToFile:@"/tmp/msb-corner-home.png" atomically:NO];
        BOOL w3 = s && [UIImagePNGRepresentation(s) writeToFile:@"/tmp/msb-corner-shown.png" atomically:NO];
        double gap = 0, f = h ? DMDesktopReadEngineMask(h, &gap) : -1;
        DMLog([NSString stringWithFormat:@"[desktop] test cornerart: before the mask from %@ %@ x%.0f; Home Screen's %@ x%.0f (its corner %.4f gap %.3f px); shown %@ x%.0f; png %d %d %d",
               from, a ? NSStringFromCGSize(a.size) : @"-", a.scale, h ? NSStringFromCGSize(h.size) : @"-", h.scale, f, gap, s ? NSStringFromCGSize(s.size) : @"-", s.scale, w1, w2, w3]);
    }
    else if ([act isEqualToString:@"cornerab"] && v) {   // cornerab:<name>: that app at square, 0.2, the theme's and a circle, the whole picture over the painted tile -> /tmp/msb-corner-ab.png
        NSString *from = nil; MSBDPaintedTile t; CGFloat sc = [UIScreen mainScreen].scale, n = 96;
        UIImage *a = DMDesktopAppArtwork(DMDesktopAppBundleID(v.item.path), v.item.path, sc, &from, &t), *h = DMFinderIcon(v.item, n);
        double theme = gDesktopThemeCorner >= 0 ? gDesktopThemeCorner : MSBD_DESKTOP_CORNER_IPADOS;
        UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat preferredFormat]; fmt.scale = sc; fmt.opaque = NO;
        UIImage *ab = !a ? nil : [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(5 * (n + 8), 2 * (n + 8)) format:fmt] imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
            double rs[4] = { 0, 0.2, theme, 0.5 };
            [[UIColor colorWithWhite:0.5 alpha:1] setFill]; UIRectFill(CGRectMake(0, 0, 5 * (n + 8), 2 * (n + 8)));
            [h drawInRect:CGRectMake(4 * (n + 8), 0, n, n)];   // (the Home Screen's look: what never set shows)
            for (int row = 0; row < 2; row++) for (int k = 0; k < 4; k++) {
                CGContextSaveGState(ctx.CGContext); CGContextTranslateCTM(ctx.CGContext, k * (n + 8), row * (n + 8));
                DMDesktopCornerRender(ctx.CGContext, n, rs[k], a, row ? DMDesktopTileWindow(t, rs[k], a.size.width * a.scale) : kDMDesktopWhole, NULL);
                CGContextRestoreGState(ctx.CGContext);
            }
        }];
        BOOL ok = ab && [UIImagePNGRepresentation(ab) writeToFile:@"/tmp/msb-corner-ab.png" atomically:NO];
        DMLog([NSString stringWithFormat:@"[desktop] test cornerab: from %@, painted tile %@, corners 0 / 0.2 / %.3f / 0.5, png %d", from,
               t.found ? [NSString stringWithFormat:@"%.3f %.3f %.3f %.3f corner %.3f", t.x0, t.y0, t.x1, t.y1, t.fraction] : @"none", theme, ok]);
    }
    else if ([act isEqualToString:@"cornerstrip"]) {   // cornerstrip: our corner from 0 to 0.5 by 0.05, 128 px each -> /tmp/msb-cornerstrip.png; each one's filled share
        int n = 128; unsigned char *a = calloc((size_t)n * n, 1); NSMutableString *areas = [NSMutableString string];
        UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat preferredFormat]; fmt.scale = 1; fmt.opaque = NO;
        UIImage *strip = [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(11 * (n + 8), n) format:fmt] imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
            for (int k = 0; k <= 10; k++) { CGContextSaveGState(ctx.CGContext); CGContextTranslateCTM(ctx.CGContext, k * (n + 8), 0);
                DMDesktopCornerRender(ctx.CGContext, n, k * 0.05, nil, kDMDesktopWhole, [UIColor blackColor].CGColor); CGContextRestoreGState(ctx.CGContext); }
        }];
        for (int k = 0; k <= 50; k++) { DMDesktopCornerModel(NULL, k * 0.01, n, a); unsigned long s = 0; for (int i = 0; i < n * n; i++) s += a[i]; [areas appendFormat:@"%d:%.4f ", k, s / 255.0 / (n * n)]; }
        free(a);
        BOOL ok = [UIImagePNGRepresentation(strip) writeToFile:@"/tmp/msb-cornerstrip.png" atomically:NO];
        DMLog([NSString stringWithFormat:@"[desktop] test cornerstrip png %d, filled share by corner (percent): %@", ok, areas]);
    }
    else if ([act isEqualToString:@"cornerforce"]) { gDesktopCornerForce = arg.intValue; [self dm_appIconsRedraw]; }   // cornerforce:<0|1|2>: auto, the .app's files only, none (rounder only)
    else if ([act isEqualToString:@"cornerrefresh"]) { gDesktopCornerGen++; gFinderAppIconGen++; [self dm_themeRefreshed]; }   // cornerrefresh: as after a theme engine's refresh
    else if ([act isEqualToString:@"at"]) {   // at:<x>,<y>: what the desktop's drop test sees at that screen point
        NSArray *q = [arg componentsSeparatedByString:@","]; if (q.count != 2) return;
        CGPoint sp = CGPointMake([q[0] doubleValue], [q[1] doubleValue]);
        UIView *h = [self.window hitTest:[self.window convertPoint:sp fromCoordinateSpace:(self.window.screen ?: [UIScreen mainScreen]).coordinateSpace] withEvent:nil];
        NSMutableString *chain = [NSMutableString string]; for (UIView *x = h; x && chain.length < 400; x = x.superview) [chain appendFormat:@"%@ < ", NSStringFromClass([x class])];
        CGPoint p = [self convertPoint:sp fromCoordinateSpace:(self.window.screen ?: [UIScreen mainScreen]).coordinateSpace];
        DMLog([NSString stringWithFormat:@"[desktop] test at %@: local %@ in area %d, shown %d, hit %@", NSStringFromCGPoint(sp), NSStringFromCGPoint(p), CGRectContainsPoint([self dm_area], p), [self dm_shownAt:sp], chain]);
    }
    else if ([act isEqualToString:@"files"]) {   // where the Files app's icon view is
        Class iv = objc_getClass("SBIconView");
        for (UIWindow *w in DMAllWindows()) { NSMutableArray *todo = [NSMutableArray arrayWithObject:w];
            while (todo.count) { UIView *x = todo.lastObject; [todo removeLastObject]; [todo addObjectsFromArray:x.subviews];
                if (iv && [x isKindOfClass:iv]) { id bid = nil; @try { bid = DMCall(DMCall(x, @"icon"), @"applicationBundleID"); } @catch (NSException *e) {}
                    if ([bid isEqual:@"com.apple.DocumentsApp"]) { NSMutableString *ch = [NSMutableString string]; for (UIView *y = x.superview; y && ch.length < 500; y = y.superview) [ch appendFormat:@"%@%@ < ", NSStringFromClass([y class]), y.hidden ? @"(hidden)" : @""];
                        DMLog([NSString stringWithFormat:@"[desktop] test: Files icon view in %@: %@", NSStringFromClass([w class]), ch]); } } } }
        { id im = DMCall(DMSBManager("SBIconController"), @"iconManager"); unsigned n = 0; Method *ms = class_copyMethodList([im class], &n); NSMutableArray *hits = [NSMutableArray array];
          for (unsigned i = 0; i < n; i++) { NSString *m = NSStringFromSelector(method_getName(ms[i])); if ([m containsString:@"iconViewFor"] || [m containsString:@"IconViewFor"]) [hits addObject:m]; } free(ms);
          DMLog([NSString stringWithFormat:@"[desktop] test: icon manager %@: %@", NSStringFromClass([im class]), [hits componentsJoinedByString:@" "]]); }
        id label = nil; for (UIView *x in _list.subviews) if ([x isKindOfClass:iv]) { label = DMCall(x, @"labelView"); break; }
        DMLog([NSString stringWithFormat:@"[desktop] test: label view %@, params %@", label ? NSStringFromClass([label class]) : @"none", DMCall(label, @"imageParameters") ? NSStringFromClass([DMCall(label, @"imageParameters") class]) : @"none"]);
        for (NSString *cn in @[@"SBIconView", @"SBIconLegibilityLabelView", @"SBIconLabelImageParameters", @"SBIconLabelImageParametersBuilder"]) {   // (which methods name the label's font)
            Class c = objc_getClass(cn.UTF8String); if (!c) { DMLog([NSString stringWithFormat:@"[desktop] test: no class %@", cn]); continue; }
            unsigned n = 0; Method *ms = class_copyMethodList(c, &n); NSMutableArray *hits = [NSMutableArray array];
            for (unsigned i = 0; i < n; i++) { NSString *m = NSStringFromSelector(method_getName(ms[i])); if ([m.lowercaseString containsString:@"font"] || [m.lowercaseString containsString:@"param"] || [m.lowercaseString containsString:@"legib"]) [hits addObject:m]; }
            free(ms);
            DMLog([NSString stringWithFormat:@"[desktop] test: %@: %@", cn, [hits componentsJoinedByString:@" "]]);
        }
    }
}
#endif
@end

// ---- for Finder.h's drag ----
// A window of any engine covers the point (its title bar too): the desktop under it is not where a drop lands. -dm_shownAt: asks only the Home
// Screen's own window, so a drop onto a window whose app could not be found under the finger -- a Zetsu window, any window's title bar -- went
// to the desktop (a file moved there, iPadOS 16.7.7, 24 Oct 2026).
static BOOL DMDesktopCoveredAt(CGPoint sp) {
    id<UICoordinateSpace> screen = [UIScreen mainScreen].coordinateSpace;
    for (UIView *st in DMAerialStages()) {
        if (st.hidden || st.alpha < 0.1 || DMStageMinimized(st) || (![st isKindOfClass:[UIWindow class]] && !st.window)) continue;   // (a Zetsu window is a UIWindow itself)
        if (CGRectContainsPoint([st convertRect:st.bounds toCoordinateSpace:screen], sp)) return YES;
    }
    if (DMSMEngine()) { NSDictionary<NSString *, NSValue *> *f = DMSMOpenWindowFrames(); for (NSString *k in f) if (CGRectContainsPoint(f[k].CGRectValue, sp)) return YES; }
    return NO;
}
static NSString *DMDesktopFolderAt(CGPoint sp, UIView **icon) {
    if (icon) *icon = nil;
    DMDesktop *dk = gDesktop;
    if (!dk || ![dk dm_shownAt:sp]) return nil;
    if (DMDesktopCoveredAt(sp)) { DM_FEATURE_MARK("desktop-drop-not-under-windows"); return nil; }
    DMDesktopItemView *v = [dk dm_itemViewAtScreen:sp];
    if (v && v.alpha > 0.5 && [v.item.name isEqualToString:@MSBD_VOL_KEY_IPAD]) {
        if (icon) *icon = v;
        return DMFinderOnMyIPad() ?: dk.folder;
    }
    if (v && v.alpha > 0.5 && MSBDVolIsExternalKey(v.item.name.UTF8String)) {
        if (icon) *icon = v;
        return DMDriveEjecting(v.item.path) ? @"/var/empty" : v.item.path;
    }
    if (v && v.alpha > 0.5 && v.item.dir && !v.item.locked && !v.item.package && ![v.item.name hasSuffix:@".app"]) { if (icon) *icon = v; return v.item.path; }
    return dk.folder;
}
static void DMDesktopTakeDrop(DMFDrag *d, CGPoint sp, NSString *dest, BOOL ontoFolderIcon) {
    if (gDesktop) [gDesktop dm_takeDrop:d at:sp into:dest ontoFolder:ontoFolderIcon];
    else DMFDDropInto(d, dest, DMFDFromFinderWindow(d) ? d.from : DMFinderOps(), @"the desktop");
}

// ---- switched on and off ----
// Settings > Desktop > Show Desktop Icons (desktopIcons, on unless set; with Finder on). iPadOS 17+: the same switch, and the desktop goes up
// only once its check of the Home Screen parts it uses has passed (DMDesktopNewOSReady, in DMDesktopTick). 18+ (1.6.0, 18.5): also only where
// SpringBoard's typed keyboard focus lock is there for its rename (StatusBar.x DMFocusLock18OK).
static BOOL DMDesktopPrefOn(void) {
    if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion >= 18 && !DMFocusLock18OK()) return NO;
    CFPreferencesAppSynchronize(MSB_DOMAIN);
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("desktopIcons"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    BOOL on = !v || (CFGetTypeID(v) == CFBooleanGetTypeID() ? CFBooleanGetValue(v) : (CFGetTypeID(v) == CFNumberGetTypeID() ? [(__bridge NSNumber *)v boolValue] : YES));
    if (v) CFRelease(v);
    return on;
}
// Settings > Desktop > Hide Desktop Icon Names (desktopHideNames, off unless set; 1.7.2 item 16): every icon without its name, at once.
static BOOL DMDesktopHideNamesPref(void) {
    CFPreferencesAppSynchronize(MSB_DOMAIN);
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("desktopHideNames"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    BOOL on = v && (CFGetTypeID(v) == CFBooleanGetTypeID() ? CFBooleanGetValue(v) : (CFGetTypeID(v) == CFNumberGetTypeID() && [(__bridge NSNumber *)v boolValue]));
    if (v) CFRelease(v);
    return on;
}
// Settings > Desktop > Icon Size (desktopIconSize, 1.7.5 item 4): points, snapped to the slider's 4 pt steps; 0 = never set (the Home Screen's size).
static double DMDesktopIconSizePref(void) {
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR(MSBD_DESKTOP_ICON_KEY), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    double size = v && CFGetTypeID(v) == CFNumberGetTypeID() ? MSBDDesktopIconSnap([(__bridge NSNumber *)v doubleValue]) : 0;
    if (v) CFRelease(v);
    return size;
}
// A theme engine's refresh (1.7.9 item 4: SnowBoard posts refreshComplete after any change of its themes, their order, a per-app choice): the
// Home Screen's shape is read again (Settings' slider starts there), and the desktop's app icons are drawn again -- with the theme's new look
// while the corner was never set; the picture before the mask with the user's own corner otherwise (the corner itself stays as the user set it).
static void DMDesktopCornerWatch(void) {
    static int token = NOTIFY_TOKEN_INVALID;
    static BOOL watching = NO;
    if (watching) return;
    watching = YES;
    notify_register_dispatch(kMSBDIconThemeSnowBoardRefreshed, &token, dispatch_get_main_queue(), ^(int t) {
        gDesktopCornerGen++; gFinderAppIconGen++;
        DMLog([NSString stringWithFormat:@"[desktop] an icon theme engine refreshed its pictures (%lu): the Home Screen's shape is read again, the app icons drawn again", (unsigned long)gDesktopCornerGen]);
        if (gDesktop) [gDesktop dm_themeRefreshed];
        else DMDesktopEnsureThemeCorner();
        for (DMDesktop *dk in [gDesktopsByDisplay.allValues copy]) [dk dm_themeRefreshed];
#if MSBD_EXT15
        if (DM_DISPDESK) MSBDDisplayDesktopTheme();   // (... and the desktop on an external display)
#endif
    });
}
static void DMDesktopApplyPref(void) {
#if MSBD_EXT15
    if (DM_DISPDESK) MSBDDisplayDesktopLookSoon();   // (a display's desktop: the same settings, once this pass has read them)
#endif
    gDesktopOn = DMDesktopPrefOn();
    BOOL notes = DMStickyPref();   // (Show Sticky Notes, 1.8.8.1: hides them and their menu row; nothing is deleted)
    if (notes != gDesktopNotesOn) { gDesktopNotesOn = notes; DMLog([NSString stringWithFormat:@"[desktop] Show Sticky Notes %@", notes ? @"on" : @"off"]); [gDesktop dm_notePrefChanged]; }
    DMDriveIconStyleApply();   // (Disk Icon Style, 1.8.9.3: the desktop's disks and Finder's sidebar drawn again when it changes)
    BOOL showIPad = DMDeskIPadPrefOn(), showExt = DMDeskVolPrefOn();
    if (showIPad != gDesktopShowIPadDrive || showExt != gDesktopShowExternalDrives) {
        gDesktopShowIPadDrive = showIPad;
        gDesktopShowExternalDrives = showExt;
        [gDesktop dm_volumesChanged];
    }
    BOOL hide = DMDesktopHideNamesPref();
    double size = DMDesktopIconSizePref();
    double corner = DMDesktopCornerPref();
    DMLog([NSString stringWithFormat:@"[desktop] Show Desktop Icons %@, Hide Desktop Icon Names %@, Icon Size %@, App Icon Corner Radius %@", gDesktopOn ? @"on" : @"off", hide ? @"on" : @"off",
           size > 0 ? [NSString stringWithFormat:@"%.0f pt", size] : @"the Home Screen's", corner >= 0 ? [NSString stringWithFormat:@"%.2f of the side", corner] : @"the Home Screen's"]);
    DMDesktopCornerWatch();
    if (size != gDesktopIconSize) { gDesktopIconSize = size; [gDesktop dm_iconSizeChanged]; }
    if (corner != gDesktopAppCorner) { gDesktopAppCorner = corner; if (corner >= 0) DM_FEATURE_MARK("desktop-app-corner-set"); [gDesktop dm_appIconsRedraw]; }
    if (hide == gDesktopHideNames) return;
    gDesktopHideNames = hide;
    if (hide) DM_FEATURE_MARK("desktop-hide-names");
    [gDesktop dm_applyNames];
}
// SpringBoard's focus guides (SBHFocusGuideView: invisible strips beside the Home Screen's icon rows, there for keyboard focus) lie in front of
// the desktop and took the touch from a desktop icon they cross: a tap on that part of the icon did nothing (iPadOS 16.7.7, 3 Oct: a 12 pt strip down
// the left column in portrait). Over a desktop icon they let the touch through; everywhere else they answer as before.
static UIView *(*gFocusGuideHitTestOrig)(id, SEL, CGPoint, UIEvent *);
// It must never hit-test a window itself: that comes back here (-dm_shownAt: hit-tests the Home Screen's window, whose focus guides answer through
// this very method -- endless, SpringBoard crashed on a touch, iPadOS 16.7.7 3 Oct, 1.3 logic re-check). Only the desktop's own icon frames are asked,
// and a call made while one is already running goes straight to the original.
static UIView *DMFocusGuideHitTest(id self, SEL _cmd, CGPoint p, UIEvent *e) {
    static BOOL inside = NO;
    DMDesktop *dk = gDesktop;
    if (!inside && dk && dk.window && !dk.window.hidden && !dk.hidden && dk.alpha > 0.01 && dk.userInteractionEnabled) {
        inside = YES;
        UIView *v = (UIView *)self;
        CGPoint sp = [v convertPoint:p toCoordinateSpace:(v.window.screen ?: [UIScreen mainScreen]).coordinateSpace];
        BOOL over = [dk dm_itemViewAtScreen:sp] != nil || [dk dm_noteAtScreen:sp];   // (a sticky note too, 1.8.8.1)
        inside = NO;
        if (over) return nil;
    }
    return gFocusGuideHitTestOrig ? gFocusGuideHitTestOrig(self, _cmd, p, e) : nil;
}
static void DMDesktopHookFocusGuides(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    Class c = objc_getClass("SBHFocusGuideView");
    Method m = c ? class_getInstanceMethod(c, @selector(hitTest:withEvent:)) : NULL;
    if (!m) return;
    // (its own method, or the one it inherits: added on the class so only focus guides change)
    if (class_addMethod(c, @selector(hitTest:withEvent:), (IMP)DMFocusGuideHitTest, method_getTypeEncoding(m))) gFocusGuideHitTestOrig = (void *)method_getImplementation(m);
    else gFocusGuideHitTestOrig = (void *)method_setImplementation(m, (IMP)DMFocusGuideHitTest);
}
// ---- iPadOS 17+ (untested versions, "Enable Anyway"; 2026-10-03) ----
// 1.3 left the desktop off on 17+ only because it had not been tried there. Every class and method it uses was checked against iPadOS 17.0.3's
// runtime headers and 17.6.1's SpringBoardHome (also 18.2's): the same shapes as on 16 -- page 1 is the leftmost SBIconListView in the root
// folder's SBIconScrollView, the list itself only acts on the icon views added to it (-didAddSubview:), the focus guides still inherit UIView's hit
// test, the names' font and legibility come from the icon view as on 16. On the iPad it is checked again, once, when the desktop is first wanted
// (SpringBoard is up by then; runtime lookups only -- nothing is messaged or made): the parts it cannot do without, and the extras that only cost
// a look (a stand-in font or colour, the focus-guide fix; the folders' picture is drawn and needs nothing of SpringBoard's). A part it needs
// missing: the desktop stays off, Settings leaves its switch out on this iPadOS build (common/DesktopCheck.h) and the diagnostics say which part
// (Report a Problem). 15/16: never asked.
typedef struct { const char *cls, *sel; BOOL meta, must; } DMDesktopNeed;
static const DMDesktopNeed kDMDesktopNeeds[] = {
    {"SBIconController", "sharedInstance", YES, YES}, {"SBIconController", "iconManager", NO, YES},
    {"SBHIconManager", "rootFolderController", NO, YES}, {"SBHIconManager", "isEditing", NO, YES},
    {"SBIconScrollView", NULL, NO, YES}, {"SBIconListView", NULL, NO, YES}, {"SBIconView", "icon", NO, YES},
    {"SBIconView", "displayedLabelFont", NO, NO}, {"SBIconView", "_labelImageParameters", NO, NO}, {"SBIconView", "_legibilitySettingsWithParameters:", NO, NO},
    {"SBIconListView", "iconImageSize", NO, NO},
    {"SBHFocusGuideView", NULL, NO, NO}, {"SBFolderScrollAccessoryView", NULL, NO, NO},
};
static int gDesktopCheck = -1;                         // (17+: 1 ready, 0 a part it needs is missing, -1 not checked yet)
static NSString *gDesktopCheckWhy, *gDesktopCheckSoft;  // (17+: the parts it needs that are missing; the extras that are missing)
static BOOL DMDesktopNewOSReady(void) {
    if (gDesktopCheck >= 0) return gDesktopCheck == 1;
    NSMutableArray *hard = [NSMutableArray array], *soft = [NSMutableArray array];
    for (size_t i = 0; i < sizeof(kDMDesktopNeeds) / sizeof(kDMDesktopNeeds[0]); i++) {
        const DMDesktopNeed *n = &kDMDesktopNeeds[i];
        Class c = objc_getClass(n->cls);
        if (c && (!n->sel || class_respondsToSelector(n->meta ? object_getClass(c) : c, sel_registerName(n->sel)))) continue;   // (no +initialize run)
        [n->must ? hard : soft addObject:n->sel ? [NSString stringWithFormat:@"%s[%s %s]", n->meta ? "+" : "-", n->cls, n->sel] : @(n->cls)];
    }
    gDesktopCheck = hard.count ? 0 : 1;
    gDesktopCheckWhy = hard.count ? [hard componentsJoinedByString:@", "] : nil;
    gDesktopCheckSoft = soft.count ? [soft componentsJoinedByString:@", "] : nil;
    DMLog([NSString stringWithFormat:@"[desktop] iPadOS %ld: %@%@", (long)[NSProcessInfo processInfo].operatingSystemVersion.majorVersion,
           hard.count ? [@"not on, missing " stringByAppendingString:gDesktopCheckWhy] : @"the Home Screen has everything the desktop needs",
           soft.count ? [@"; extras missing " stringByAppendingString:gDesktopCheckSoft] : @""]);
    // (the verdict for Settings, per iPadOS build, as the Stage Manager engine's: written once per start)
    NSMutableDictionary *v = [NSMutableDictionary dictionary];
    v[@"build"] = MSBDOSBuild() ?: @"";
    v[@"ok"] = @(gDesktopCheck == 1);
    if (gDesktopCheckWhy) v[@"reason"] = gDesktopCheckWhy;
    CFPreferencesSetValue(MSBD_DESKTOP_CHECK_KEY, (__bridge CFPropertyListRef)v, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    return gDesktopCheck == 1;
}
// The "Finder" record of the untested-iPadOS diagnostics (common/Diag.h; 17+ with Enable Anyway): the desktop's check and where it sits, and the
// native windows' layer (Finder's windows, the text window, the desktop's menus' keyboard). At most every 10 s, written only when it changed.
// Names and numbers only: no file or folder names, no app names.
static void DMDesktopDiag(void) {
    if (!MSBDDiagEnabled()) return;
    static CFTimeInterval last = -100; if (CACurrentMediaTime() - last < 10.0) return; last = CACurrentMediaTime();
    NSMutableString *t = [NSMutableString string];
    [t appendFormat:@"desktop: check %@%@%@; finder %d switch %d folder %d\n", gDesktopCheck < 0 ? @"not run" : gDesktopCheck ? @"ok" : @"failed",
        gDesktopCheckWhy ? [@", missing " stringByAppendingString:gDesktopCheckWhy] : @"", gDesktopCheckSoft ? [@"; extras missing " stringByAppendingString:gDesktopCheckSoft] : @"",
        gFinderOn, gDesktopOn, DMFinderDesktopFolder(NO) != nil];
    if (gDesktop) [t appendFormat:@"%@; look %d folder icon %d guides %d rename lock %@\n", [gDesktop dm_diagLine], gDesktopLookRead, gDesktopFolderFrom,
        gFocusGuideHitTestOrig != NULL, gDesktopFocusLock ? NSStringFromClass([gDesktopFocusLock class]) : @"-"];
    UIWindow *l = gNativeLayer;
    [t appendFormat:@"windows: layer %@ level %.1f scene %d key %d, %lu open, active %d, focus lock %@", l ? NSStringFromClass([l class]) : @"none", l.windowLevel,
        l.windowScene != nil, l.isKeyWindow, (unsigned long)gNativeWindows.count, gNativeActive != nil, gNativeFocusLock ? NSStringFromClass([gNativeFocusLock class]) : @"-"];
    MSBDDiagWrite(@"Finder", t);
}
// Every tick (DMNativeTick): made when wanted (and its folder with it), kept on page 1, gone when switched off.
static void DMDesktopTick(void) {
    DMDesktopDiag();
    BOOL want = gFinderOn && gDesktopOn && !DMCtorSkip("desktop");
    if (want && DMNewOS() && !DMDesktopNewOSReady()) want = NO;   // (iPadOS 17+: only with every Home Screen part it needs, checked once)
    if (!want) {
        if (gDesktop) { [gDesktop dm_teardown]; gDesktop = nil; DMLog(@"[desktop] off: icons removed"); }
        static MSBDCornerAsk ask;   // (no app icon to read: not at every tick)
        if (gDesktopThemeGen != gDesktopCornerGen && MSBDCornerAskDue(&ask, gDesktopCornerGen, CACurrentMediaTime())) DMDesktopEnsureThemeCorner();
        return;
    }
    if (!gDesktop) {
        static CFTimeInterval tried; if (CACurrentMediaTime() - tried < 5.0) return; tried = CACurrentMediaTime();
        NSString *folder = DMFinderDesktopFolder(YES);
        if (!folder) return;
        gDesktop = [[DMDesktop alloc] initWithFolder:folder];
#if MSBD_EXT15
        if (DM_DISPDESK) MSBDDisplayDesktopLookSoon();   // (a display's desktop takes its look from this one)
#endif
        DMDesktopHookFocusGuides();
        gFinderDesktopPlaceFor = DMDesktopPlaceFor;
        gFinderDesktopFoldersChanged = DMDesktopFoldersChanged;
        DMFinderOpsHost *ops = (DMFinderOpsHost *)DMFinderOps();
        ops.path = folder;
        __weak DMDesktop *wd = gDesktop;
        ops.madeItems = ^(NSArray<NSString *> *paths) {
#if MSBD_EXT15
            if (DM_DISPDESK && MSBDDisplayDesktopMade(paths)) return;   // (made from a display's desktop: its to select and to name)
#endif
            [wd dm_made:paths];
        };
    }
    [gDesktop dm_tick];
}
// ---- the desktop right after a respring (1.3.6) ----
// The desktop was made by the 0.2 s watcher's tick (DMNativeTick), which starts 8 s after SpringBoard does (with the windows' restore): page 1's
// app icons had been on screen for seconds before the desktop's came. From the start a light look -- every 0.1 s, the windows only: no SpringBoard
// object is asked for or made -- waits for page 1's icon list in the Home Screen's window; the desktop is then made and put there at once (the
// tick's own call, DMDesktopTick), the same moment as the app icons. It stops once the desktop is there (or after 20 s: the watcher's tick goes on
// trying as before). debug /tmp/msb-desk-late: the old timing (only the moment page 1 shows is logged), to compare.
static NSTimer *gDeskEarlyTimer;
static CFTimeInterval gDeskEarlyStart = 0;
static BOOL DMDesktopPageOneOnScreen(void) {   // (an icon list laid out in the Home Screen's scroll view, in a window)
    Class sc = objc_getClass("SBIconScrollView"), lc = objc_getClass("SBIconListView");
    if (!sc || !lc) return NO;
    for (UIWindow *w in DMAllWindows()) {
        if (![NSStringFromClass([w class]) isEqualToString:@"SBHomeScreenWindow"]) continue;
        NSMutableArray *todo = [NSMutableArray arrayWithObject:w];
        for (int depth = 0; depth < 12 && todo.count; depth++) {
            NSMutableArray *next = [NSMutableArray array];
            for (UIView *v in todo) {
                if ([v isKindOfClass:sc]) { for (UIView *l in v.subviews) if ([l isKindOfClass:lc] && !l.hidden && l.window && !CGRectIsEmpty(l.bounds)) return YES; continue; }
                [next addObjectsFromArray:v.subviews];
            }
            todo = next;
        }
    }
    return NO;
}
static void DMDesktopEarlyStop(NSString *why) {
    [gDeskEarlyTimer invalidate];
    gDeskEarlyTimer = nil;
    DMLog([NSString stringWithFormat:@"[desktop] start-up look stopped %.2f s after it began: %@", CACurrentMediaTime() - gDeskEarlyStart, why]);
}
static void DMDesktopEarlyTick(void) {
    static BOOL pageSeen = NO, upLogged = NO;
    CFTimeInterval since = CACurrentMediaTime() - gDeskEarlyStart;
    if (gDesktop.window) {   // (kept in place -- page 1 may still be laid out again while SpringBoard starts -- until the watcher's tick takes over)
        if (!upLogged) { upLogged = YES; DMLog([NSString stringWithFormat:@"[desktop] icons up %.2f s after the start-up look began", since]); }
        if (gDMWatcherStarted || since > 20.0) { DMDesktopEarlyStop(@"the desktop is on page 1, the watcher keeps it there"); return; }
        DMDesktopTick();
        return;
    }
    if (since > 20.0) { DMDesktopEarlyStop(@"page 1 not found yet (the watcher goes on)"); return; }
    if (!gFinderOn || !gDesktopOn || DMCtorSkip("desktop")) { DMDesktopEarlyStop(@"Show Desktop Icons or Finder is off"); return; }
    if (!DMDesktopPageOneOnScreen()) return;
    BOOL late = NO;
#if DEBUG
    late = DMTestFlag("/tmp/msb-desk-late");
#endif
    if (!pageSeen) { pageSeen = YES; DMLog([NSString stringWithFormat:@"[desktop] page 1 of the Home Screen is on screen %.2f s after the start-up look began%@", since, late ? @" (debug /tmp/msb-desk-late: the desktop waits for the watcher, as before)" : @": the desktop now"]); }
    if (late) { DMDesktopEarlyStop(@"debug /tmp/msb-desk-late"); return; }
    DM_FEATURE_MARK("desktop-at-start");
    DMDesktopTick();   // (made and put on page 1 -- or tried again on the next look)
}
// From the start (MacStatusBar's %ctor, on the first main-queue turn): only while Show Desktop Icons and Finder are on.
static void DMDesktopStartEarly(void) {
    if (gDeskEarlyTimer || gDesktop || !gFinderOn || !gDesktopOn || DMCtorSkip("desktop")) return;
    gDeskEarlyStart = CACurrentMediaTime();
    gDeskEarlyTimer = [NSTimer timerWithTimeInterval:0.1 repeats:YES block:^(NSTimer *t) { DMDesktopEarlyTick(); }];
    [[NSRunLoop mainRunLoop] addTimer:gDeskEarlyTimer forMode:NSRunLoopCommonModes];
}
static void DMDesktopKeyboardMoved(void) { [gDesktop dm_fitRenameField]; }
// The desktop types: a name is edited, or a sticky note is typed in (1.8.8.1). Asked by the window engines' keyboard gate (StatusBar.x: no app
// window takes the keys meanwhile), Stage Manager's focus hand-off (SMSpotKeyboard.h: the stage's front window is not handed them), the touch tests
// above. Kept out of line: their callers are Finder's and the engines' code, and inlined there a crash in them would turn those off.
__attribute__((noinline)) static BOOL DMDesktopTypingNow(void) { return gDesktop && [gDesktop dm_typingNow]; }
// ... and it ends now: the Mac Switcher opens or switches desktops (its layer is above the typing window: the keyboard would be under it).
__attribute__((noinline)) static void DMDesktopTypingEnd(NSString *why) { if (gDesktop) [gDesktop dm_typingEnd:why]; }
// ... and it ends as iPadOS's App Switcher comes (1.8.8.3), as the Mac Switcher's open ends it (MacSwitcher.h DMMSWOpenNow): SpringBoard's switcher
// transition event to environment mode 2 (StatusBar.x's -setToEnvironmentMode: hook, in every setup, the one that closes our menus for it: a gesture,
// the Home button's double press, Show App Switcher). The switcher's cards are drawn in its own window, and the typing window, kept just above that
// window's level (DMDesktopRenameLevel), stayed over the cards with its keyboard until Home (16.7.7: a sticky note's name being typed, Show App
// Switcher). Not while the Mac Switcher shows (its open ended the typing), nor while it is on and iPadOS's switcher was not asked for from the Apple
// menu (such an event is the Mac Switcher's gesture then, whose open ends it: DMSwitcherEnvCloseMenus's rule). On the main queue's next turn, never
// inside SpringBoard's transition. The note tick ends it too while the App Switcher shows, whichever way it came (-dm_noteTick).
__attribute__((noinline)) static void DMDesktopTypingSwitcherEvent(long long mode) {
    if (mode != 2) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!DMDesktopTypingNow() || DMMSWIsOpen() || (gMSWOn && !DMMSWStockOnce())) return;
        DM_FEATURE_MARK("desktop-typing-ends-app-switcher");
        DMDesktopTypingEnd(@"the App Switcher opens");
    });
}
// ... and it ends at a layout transition SpringBoard begins (1.8.8.2, B74): Spotlight being presented, or the iPad's own display going to a
// full-screen window or app (common/StickyNotes.h MSBDStickyTypingAt has the rule and why). Neither has a touch of its own when it comes from the
// keyboard (Cmd-Space, Globe-F, a shortcut) or from a request, and neither changes the app in front, so the tick never saw them: the editor and
// the keyboard stayed over a full-screen app until Home, and Spotlight got the keys while the note stayed typed in (seen on iPadOS
// 17.5.1). Every such change begins in -[SBLayoutStateTransitionCoordinator beginTransitionForWorkspaceTransaction:] on iPadOS 15 to 18 (18.5:
// the overlay's presentation asks it before the overlay is shown; Zetsu hooks it too, seen on 15.6.1). Each read of SpringBoard's objects is checked,
// selector and type encoding: one missing or of another shape reads as nothing, and the typing goes on as in 1.8.8.1 (the tick, the touches).
static id DMDesktopTypingGet(id o, const char *name) {
    SEL s = sel_registerName(name);
    if (!o || ![o respondsToSelector:s] || ![DMSMSigOfMethod(class_getInstanceMethod(object_getClass(o), s)) isEqualToString:DMSMSigObj()]) return nil;
    return ((id (*)(id, SEL))objc_msgSend)(o, s);
}
// The decision, out of line (the desktop's, as the other DMDesktopTyping helpers): asked only while the desktop types, after SpringBoard's own begin.
__attribute__((noinline)) static void DMDesktopTypingAtTransition(id tx) {
#if DEBUG
    if (DMTestFlag("/tmp/msb-typing-notransition")) return;   // (debug: as 1.8.8.1, for a before and after on the device)
#endif
    id req = DMDesktopTypingGet(tx, "transitionRequest");
    // (Spotlight being presented: the overlay presentation's transaction, its overlay Spotlight's; the dismissal is another class and ends nothing)
    Class present = objc_getClass("SBTransientOverlayPresentWorkspaceTransaction"), spotlight = objc_getClass("SBSpotlightTransientOverlayViewController");
    BOOL spot = NO;
    if (present && spotlight && [tx isKindOfClass:present])
        spot = [DMDesktopTypingGet(DMDesktopTypingGet(DMDesktopTypingGet(req, "transientOverlayContext"), "transientOverlay"), "viewController") isKindOfClass:spotlight];
    // (where the request takes its display: SpringBoard's mode there, and with our Stage Manager engine whether its stage holds a full-screen window)
    id state = DMDesktopTypingGet(DMDesktopTypingGet(req, "applicationContext"), "layoutState");
    SEL em = sel_registerName("unlockedEnvironmentMode");
    BOOL read = state && [state respondsToSelector:em] && [DMSMSigOfMethod(class_getInstanceMethod(object_getClass(state), em)) isEqualToString:DMSMSigTime()];
    long long mode = read ? ((long long (*)(id, SEL))objc_msgSend)(state, em) : 0;
    // (the iPad's own display: the request names none, or the iPad's own cannot be read; iPadOS 15 has no other display's transitions)
    id where = DMDesktopTypingGet(req, "displayIdentity"), mine = where ? DMSMIdentityOfScreen([UIScreen mainScreen]) : nil;
    BOOL onIPad = !where || !mine || [where isEqual:mine];
    BOOL sm = DMSMEngine(), full = NO;
    if (read && mode == 3 && onIPad && sm) {
        NSDictionary *map = DMSMStageItemsMap(DMDesktopTypingGet(state, "appLayout"));
        for (id it in map) if (DMSMAttrsFullScreen(map[it])) { full = YES; break; }
    }
    MSBDStickyTypingEnd end = MSBDStickyTypingAt(spot, read, onIPad, mode, sm, full);
    DMLog([NSString stringWithFormat:@"[desktop] a layout transition begins while the desktop types (%@): Spotlight %d, mode %@, the iPad's %d, Stage Manager %d, a full-screen window %d: %@",
           tx ? NSStringFromClass([tx class]) : @"no transaction", spot, read ? [NSString stringWithFormat:@"%lld", mode] : @"not read", onIPad, sm, full, end ? MSBDStickyTypingWhy(end) : @"the typing goes on"]);
    if (end == MSBDStickyTypingGoesOn) return;
    DM_FEATURE_MARK("desktop-typing-ends-at-transition");
    DMDesktopTypingEnd(MSBDStickyTypingWhy(end));
}
// The pass-through: SpringBoard's own begin first, then the decision, only while the desktop types. Transparent for the crash guard
// (tools/crashmap-rules.txt): once in, it is on every layout transition's stack, and a crash in SpringBoard's or another tweak's code under it
// (Zetsu posts from its own hook of this method) is not the desktop's.
static void (*o_DMDesktopTypingPass)(id, SEL, id);
static void DMDesktopTypingPass(id self, SEL _cmd, id tx) {
    o_DMDesktopTypingPass(self, _cmd, tx);
    if (DMDesktopTypingNow()) DMDesktopTypingAtTransition(tx);
}
// Put in with the first typing (DMDesktopFocus taking the lock, for a note or a name): nobody who never types gets the hook. Once, kept.
static void DMDesktopTypingWatch(void) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    Class c = objc_getClass("SBLayoutStateTransitionCoordinator");
    SEL s = sel_registerName("beginTransitionForWorkspaceTransaction:");
    Method m = c ? class_getInstanceMethod(c, s) : NULL;
    if (!m || ![DMSMSigOfMethod(m) isEqualToString:DMSMExpect(@encode(void), @encode(id), NULL)]) {
        DMLog([NSString stringWithFormat:@"[desktop] SpringBoard's layout transitions begin with %s here: the typing ends by the touches and the tick only (not for Spotlight or full screen with no touch)", m ? method_getTypeEncoding(m) : "no such method"]);
        return;
    }
    MSHookMessageEx(c, s, (IMP)DMDesktopTypingPass, (IMP *)&o_DMDesktopTypingPass);
    DM_FEATURE_MARK("desktop-typing-transition-watch");
    DMLog(o_DMDesktopTypingPass ? @"[desktop] the typing ends when Spotlight opens or the iPad's display goes full screen: SpringBoard's layout transitions are watched"
                                : @"[desktop] the layout transition hook did not go in: the typing ends by the touches and the tick only");
}
static void DMDesktopAXOpen(DMDesktopItemView *v) { DMDesktop *d = (DMDesktop *)v.superview; if ([d isKindOfClass:[DMDesktop class]]) [d dm_axOpen:v]; }
static void DMDesktopFoldersChanged(NSSet<NSString *> *folders) { [gDesktop dm_foldersChanged:folders]; }   // (Finder.h DMFinderRefreshFolders)
static NSString *DMDesktopPlaceFor(NSString *path) { return [gDesktop dm_placeStringFor:path]; }   // (Finder.h gFinderDesktopPlaceFor)
// ==== end Desktop ====

// ==== DesktopNotes (merged from statusbar/DesktopNotes.h) ====
// DesktopNotes.h -- Sticky Notes on the desktop (1.8.8.1, sticky-notes.md Design v2 with the check's fixes 1-7), included at the end of Desktop.h.
// The rules (colours, frames, the store's read rule, the caps) are common/StickyNotes.h, tested on the Mac (tools/test-stickynotes.sh).
//  - A note lives on Home Screen page 1, in a layer of the desktop's under every icon: behind the app windows, the app icons, widgets and page dots
//    (it keeps clear of them, they take its touches), on every Mac Switcher desktop, hidden in jiggle mode and Guided Access with the desktop.
//    1.8.8.2 F36: or on another Home Screen page (its "page" key: iPadOS's own page id), in a layer of that page's (DMNotesPageView, made only for a
//    page that holds notes), clear of that page's icons; dragged to the screen's side and held there, it turns the page and goes along; its menu's
//    Move to Page takes it there with no drag, the Home Screen turning to that page. A removed page's notes show on page 1, their key kept; a
//    hidden page's notes hide with it and are back when it is shown again (KT 22 Nov).
//    Desktop icons keep clear of notes (DesktopPlace.h's soft rects) and keep their saved places for when the note moves away.
//  - The empty desktop's menu has New Sticky Note. A tap on a note types in it: it lifts into the desktop's typing window (Desktop.h, the one a name
//    is typed in), above the windows and the Dock, with the keyboard, both bottom-corner resize grips (the windows' maths, NativeWindow.h
//    DMNativeResized) and the Command editing keys (TextWindow.h DMTextViewEditKey). A touch elsewhere, Esc, the screen going off, a lock, the Cover
//    Sheet, another app in front, a native window made active, the Mac Switcher, jiggle mode, page 1 going and the switches end the typing; every
//    way saves, gives back the focus lock and the key window, and shows the note at its own place. The keyboard's hide key leaves it active.
//  - Idle, a finger held 0.3 s then moved drags it like an icon (a pointer at once); held still, or a right click, opens its menu: Color, Move to
//    Trash. (1.8.8.2 B78: its top bar is the handle -- a press there drags at once, also while it is typed in; elsewhere a finger is held 0.2 s,
//    the note lifting to show it; a press that moved never types.) The bar shows the note's name (1.8.8.2 F37: its own, else its text's first line,
//    else "Sticky Note"): a double click or tap on the bar, or Rename in its menu, edits it in the bar. With text, Move to Trash makes "<its name>.txt" in Finder's Trash (0600, data protection class C; 1.8.8.1: "Sticky Note.txt"); Put Back and Undo make it a note again.
//  - The store is SpringBoard's own file on the Data volume, NSHomeDirectory()/Library/Application Support/MacStatusBarAndDock/StickyNotes.plist
//    (folder 0700, file 0600, class C): never CFPreferences, never /var/jb, never On My iPad. It is never written before a read worked or found no
//    file, never over a newer release's store (StickyNotes.h MSBDStickyStoreRead).
//  - Privacy: a note's text is never logged, put in a record, a key, a name, a title or a message. Logs carry a note's short id, counts and lengths.
//    The views never print it: DMNoteView keeps it in an ivar (no -text, which UIView's description reads), DMNoteTextView's descriptions give its
//    length only (UIKit's print "text = '...'", sticky-notes.md Design v2 1.3).
//  - Crash guard: everything here is the stickyNotes target (tools/crashmap-rules.txt: DMSticky..., MSBDSticky..., these classes, this file) -- a
//    crash in note code turns Show Sticky Notes off, never the whole desktop. So every C function here is out of line and named DMSticky..., never
//    DMDesktop... (the desktop's rule) nor DMNote... (DMNoteAppExit and others of that name are not the notes').

// ---- the store: one per SpringBoard, apart from the desktop view (Finder's Put Back works with the desktop off). Main thread, its file on a queue ----
static NSMutableArray<NSMutableDictionary *> *gNotes;   // (the notes shown, in stacking order: last on top)
static NSArray *gNotesKept;                              // (stored past the cap of 30: written back as they were)
static MSBDStickyStatus gNotesStatus = MSBDStickyUnread;
static BOOL gNotesRead, gNotesReading;
static CFTimeInterval gNotesTriedAt;
static BOOL gNotesUnsaved;                              // (the last write failed, a full disk: what the desktop shows is not in the file. Written again every 20 s, and at our Respring)
static NSUInteger gNotesGen, gNotesWrittenGen;          // (every change: a save waits for its own generation to be the last, DMStickyChanged; the last one written)
static NSMutableArray<void (^)(void)> *gNotesWaiting;   // (asked while a read is on its way)
__attribute__((noinline)) static dispatch_queue_t DMStickyQueue(void) {
    static dispatch_queue_t q; static dispatch_once_t once;
    dispatch_once(&once, ^{ q = dispatch_queue_create("com.besiktasliseba.stickynotes", DISPATCH_QUEUE_SERIAL); });
    return q;
}
__attribute__((noinline)) static NSString *DMStickyFolder(void) { return [NSHomeDirectory() stringByAppendingPathComponent:@"Library/Application Support/MacStatusBarAndDock"]; }
__attribute__((noinline)) static NSString *DMStickyPath(void) { return [DMStickyFolder() stringByAppendingPathComponent:@"StickyNotes.plist"]; }
__attribute__((noinline)) static NSMutableDictionary *DMStickyEntry(NSString *noteId) {
    if (!noteId) return nil;
    for (NSMutableDictionary *e in gNotes) if ([e[@"id"] isEqualToString:noteId]) return e;
    return nil;
}
// A read refused by data protection (before the first unlock after a reboot with a passcode), by permissions, or by anything but "no file": the
// store is not readable yet. Read once, off the main thread, with no link followed and nothing over 8 MB taken (30 full notes are under 2 MB).
__attribute__((noinline)) static NSData *DMStickyReadFile(NSString *path, int *err) {
    *err = 0;
#if DEBUG
    if (DMTestFlag("/tmp/msb-notes-unreadable")) { *err = EPERM; return nil; }   // (debug: as before the first unlock -- device row F12)
#endif
    int fd = open(path.fileSystemRepresentation, O_RDONLY | O_NOFOLLOW | O_CLOEXEC);
    if (fd < 0) { *err = errno; return nil; }
    struct stat st;
    if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size > 8 * 1024 * 1024) { *err = 0; close(fd); return [NSData data]; }   // (no store: put aside)
    NSMutableData *d = [NSMutableData dataWithLength:(NSUInteger)st.st_size];
    ssize_t got = 0;
    while (got < st.st_size) { ssize_t n = read(fd, (char *)d.mutableBytes + got, (size_t)(st.st_size - got)); if (n <= 0) break; got += n; }
    int e = got == st.st_size ? 0 : errno ?: EIO;
    close(fd);
    if (e) { *err = e; return nil; }
    return d;
}
// A file that is not a store goes aside, never overwritten (StickyNotes-unreadable.plist, then "... 2"...): NO when it could not be moved -- the
// store is then left alone as unreadable.
__attribute__((noinline)) static BOOL DMStickyPutAside(NSString *path) {
    NSString *dir = path.stringByDeletingLastPathComponent;
    for (int n = 1; n < 1000; n++) {
        NSString *to = [dir stringByAppendingPathComponent:MSBDStickyAsideName(n)];
        struct stat st; if (lstat(to.fileSystemRepresentation, &st) == 0) continue;
        return rename(path.fileSystemRepresentation, to.fileSystemRepresentation) == 0;
    }
    return NO;
}
static void DMStickyStoreChangedForDesktop(void);   // (below: the desktop shows the notes as they are now)
static void DMStickyTrash(NSMutableDictionary *e);   // (below, with Put Back)
// The store read (once; again while not readable yet): `done` runs on the main thread when it has been tried.
__attribute__((noinline)) static void DMStickyLoad(void (^done)(void)) {
    if (gNotesRead && gNotesStatus != MSBDStickyUnread) { if (done) done(); return; }
    if (!gNotesWaiting) gNotesWaiting = [NSMutableArray array];
    if (done) [gNotesWaiting addObject:[done copy]];
    if (gNotesReading) return;
    gNotesReading = YES; gNotesTriedAt = CACurrentMediaTime();
    dispatch_async(DMStickyQueue(), ^{
        NSString *path = DMStickyPath();
        int err = 0; NSData *data = DMStickyReadFile(path, &err);
        NSMutableArray *shown = [NSMutableArray array], *kept = [NSMutableArray array]; int skipped = 0;
        MSBDStickyStatus st = MSBDStickyStoreRead(data, err, shown, kept, &skipped);
        if (st == MSBDStickyAside && !DMStickyPutAside(path)) st = MSBDStickyUnread;   // (it could not be put aside: never written over)
        dispatch_async(dispatch_get_main_queue(), ^{
            gNotesReading = NO; gNotesRead = YES; gNotesStatus = st;
            gNotes = MSBDStickyWritable(st) ? shown : [NSMutableArray array];
            gNotesKept = MSBDStickyWritable(st) ? kept : nil;
            DMLog([NSString stringWithFormat:@"[notes] the store read: %@ (errno %d), %lu note(s), %lu kept past the cap, %d entr%@ skipped", MSBDStickyStatusName(st), err,
                   (unsigned long)gNotes.count, (unsigned long)gNotesKept.count, skipped, skipped == 1 ? @"y" : @"ies"]);
            NSArray *waiting = gNotesWaiting; gNotesWaiting = nil;
            for (void (^b)(void) in waiting) b();
            DMStickyStoreChangedForDesktop();
        });
    });
}
// The whole store written on the queue: a temp file made 0600 with data protection class C (readable after the first unlock, while locked too),
// then rename(2) over the old one. The folder is made 0700.
__attribute__((noinline)) static BOOL DMStickyWriteFile(NSData *data) {
    if (!data) return NO;
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *dir = DMStickyFolder(), *path = DMStickyPath(), *tmp = [dir stringByAppendingPathComponent:@".StickyNotes.plist.new"];
    struct stat st;
    if (lstat(dir.fileSystemRepresentation, &st) != 0) [fm createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions: @0700} error:nil];
    if (lstat(dir.fileSystemRepresentation, &st) != 0 || !S_ISDIR(st.st_mode)) return NO;   // (never through a link)
    if ((st.st_mode & 0777) != 0700) chmod(dir.fileSystemRepresentation, 0700);
    unlink(tmp.fileSystemRepresentation);
    BOOL ok = [fm createFileAtPath:tmp contents:data attributes:@{NSFilePosixPermissions: @0600, NSFileProtectionKey: NSFileProtectionCompleteUntilFirstUserAuthentication}];
    if (ok) ok = rename(tmp.fileSystemRepresentation, path.fileSystemRepresentation) == 0;
    if (!ok) unlink(tmp.fileSystemRepresentation);
    return ok;
}
// Now: the notes as they are, written (on the queue, after any write before it). `then` on the main thread with whether it was written.
__attribute__((noinline)) static void DMStickyWriteNow(void (^then)(BOOL ok)) {
    if (!gNotesRead || !MSBDStickyWritable(gNotesStatus)) { if (then) then(NO); return; }   // (never before a read worked, never over an unread or newer store)
    NSData *data = MSBDStickyStoreBuild(gNotes, gNotesKept);   // (a copy made here, on the main thread: the queue never sees the notes change under it)
    gNotesWrittenGen = gNotesGen;
    NSUInteger n = gNotes.count, gen = gNotesGen;
    dispatch_async(DMStickyQueue(), ^{
        BOOL ok = DMStickyWriteFile(data);
        dispatch_async(dispatch_get_main_queue(), ^{
            gNotesUnsaved = !ok;   // (it counted as written: nothing tried again when there was room, not even our Respring, and the notes were gone after it)
            if (!ok) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(20.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (gNotesUnsaved && gen == gNotesGen) DMStickyWriteNow(nil); });
            if (ok && gNotesStatus != MSBDStickyOK) gNotesStatus = MSBDStickyOK;
            DMLog([NSString stringWithFormat:@"[notes] the store written: %@ (%lu note(s), %lu bytes)", ok ? @"yes" : @"FAILED", (unsigned long)n, (unsigned long)data.length]);
            if (then) then(ok);
        });
    });
}
// A change to save: after `delay` seconds without another (the text 1 s after typing stops, a look, place or size 0.3 s; 0 at the end of typing).
__attribute__((noinline)) static void DMStickyChanged(double delay) {
    if (!gNotesRead || !MSBDStickyWritable(gNotesStatus)) return;
    NSUInteger gen = ++gNotesGen;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (gen == gNotesGen) DMStickyWriteNow(nil); });
}

// ---- the geometry the notes give their views (1.8.8.2) ----
// Every frame, centre, transform and inset the notes' code sets goes through these, and every view it makes gets its frame through DMStickyFrame
// (CGRectZero aside): a value with a NaN or an infinity in it (StickyNotes.h MSBDStickyRectOK, MSBDStickyPointOK, MSBDStickyTransformOK) is refused,
// the view left as it was. A DEBUG build says so in its log, naming the value and the site (an assertion: the device rows look for that line); it
// never raises: a raise here stopped SpringBoard (Safe Mode) and the device pass with it, for a value the release build only skips -- such as the
// notes made while the desktop was not on its page yet, before -dm_area gave it a finite area (1.8.8.2's review). (1.8.8.2's test build: a name
// field made from a bar not laid out yet had an infinite origin, and UIKit's selection grabbers over it got a NaN position; SpringBoard raised
// inside UIKit, far from the cause.)
__attribute__((noinline)) static void DMStickyGeometryRefused(const char *site, NSString *value) {
#if DEBUG
    DMLog([NSString stringWithFormat:@"[notes] ASSERTION: a geometry that is not finite (%@) refused at %s", value, site]);
#else
    (void)site; (void)value;
#endif
}
__attribute__((noinline)) static void DMStickySetFrame(UIView *v, CGRect f, const char *site) { if (MSBDStickyRectOK(f)) v.frame = f; else DMStickyGeometryRefused(site, NSStringFromCGRect(f)); }
__attribute__((noinline)) static CGRect DMStickyFrame(CGRect f, const char *site) { if (MSBDStickyRectOK(f)) return f; DMStickyGeometryRefused(site, NSStringFromCGRect(f)); return CGRectZero; }   // (a view made with a frame)
__attribute__((noinline)) static void DMStickySetCenter(UIView *v, CGPoint c, const char *site) { if (MSBDStickyPointOK(c)) v.center = c; else DMStickyGeometryRefused(site, NSStringFromCGPoint(c)); }
__attribute__((noinline)) static void DMStickySetTransform(UIView *v, CGAffineTransform t, const char *site) { if (MSBDStickyTransformOK(t)) v.transform = t; else DMStickyGeometryRefused(site, NSStringFromCGAffineTransform(t)); }
__attribute__((noinline)) static void DMStickySetBottomInset(UIScrollView *v, CGFloat bottom, const char *site) {
    if (!isfinite(bottom)) { DMStickyGeometryRefused(site, [NSString stringWithFormat:@"bottom inset %f", bottom]); return; }
    UIEdgeInsets i = v.contentInset; i.bottom = bottom; v.contentInset = i;
}

// ---- the views ----
__attribute__((noinline)) static UIColor *DMStickyColor(int i, BOOL band) {
    int k = i >= 0 && i < MSBD_NOTE_COLORS ? i : 0; CGFloat r, g, b;
    MSBDStickyRGB(band ? kMSBDStickyColors[k].band : kMSBDStickyColors[k].body, &r, &g, &b);
    return [UIColor colorWithRed:r green:g blue:b alpha:1];
}
__attribute__((noinline)) static UIColor *DMStickyInk(void) { return [UIColor colorWithRed:0x1E / 255.0 green:0x1E / 255.0 blue:0x1E / 255.0 alpha:1]; }   // (near black on every colour, both appearances)
__attribute__((noinline)) static UIFont *DMStickyFont(void) { return [UIFont systemFontOfSize:16.0]; }
static const CGFloat kDMNoteCorner = 4.0, kDMNoteSide = 8.0, kDMNoteUnderBand = 6.0, kDMNoteGrip = 22.0;
// The name in a note's top bar (1.8.8.2 F37): 12 pt semibold in the ink at 75 %, centred, cut with an ellipsis -- the same on every colour (all six
// bars are light) and in Dark mode (a note is paper, as on a Mac).
__attribute__((noinline)) static UIFont *DMStickyNameFont(void) { return [UIFont systemFontOfSize:12.0 weight:UIFontWeightSemibold]; }
__attribute__((noinline)) static void DMStickyDrawName(NSString *name, CGRect bar) {
    if (!name.length || bar.size.width < 24.0) return;
    NSMutableParagraphStyle *ps = [NSMutableParagraphStyle new]; ps.alignment = NSTextAlignmentCenter; ps.lineBreakMode = NSLineBreakByTruncatingTail;
    UIFont *f = DMStickyNameFont();
    CGFloat lh = ceil(f.lineHeight);
    CGRect r = CGRectMake(bar.origin.x + 8.0, bar.origin.y + floor((bar.size.height - lh) / 2.0), bar.size.width - 16.0, lh);
    [name drawInRect:r withAttributes:@{NSFontAttributeName: f, NSForegroundColorAttributeName: [DMStickyInk() colorWithAlphaComponent:0.75], NSParagraphStyleAttributeName: ps}];
}
// The idle note: drawn, not a text view (one UITextView only, the note being typed in: memory, and no UIKit description that prints its text).
@interface DMNoteView : UIView
@property (nonatomic, copy) NSString *noteId;
@property (nonatomic) int colorIndex;
- (void)dm_setBody:(NSString *)body;
- (void)dm_setName:(NSString *)name;   // (the name its bar shows, 1.8.8.2 F37)
- (NSUInteger)dm_bodyLength;
@end
@implementation DMNoteView { NSString *_body, *_name; }   // (ivars: no method named text -- UIView's own description reads one)
- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    self.opaque = NO; self.backgroundColor = [UIColor clearColor]; self.contentMode = UIViewContentModeRedraw;
    self.layer.shadowColor = [UIColor blackColor].CGColor; self.layer.shadowOpacity = 0.25; self.layer.shadowRadius = 6.0; self.layer.shadowOffset = CGSizeMake(0, 3);
    self.isAccessibilityElement = YES;
    _body = @"";
    return self;
}
- (void)dm_setBody:(NSString *)body { NSString *b = MSBDStickyTextCut(body, MSBD_NOTE_TEXT_MAX); if ([b isEqualToString:_body]) return; _body = b; [self setNeedsDisplay]; }
- (void)dm_setName:(NSString *)name { if ([name isEqualToString:_name] || (!name && !_name)) return; _name = [name copy]; [self setNeedsDisplay]; }
- (NSUInteger)dm_bodyLength { return _body.length; }
- (void)setColorIndex:(int)i { if (i == _colorIndex) return; _colorIndex = i; [self setNeedsDisplay]; }
- (void)layoutSubviews { [super layoutSubviews]; self.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:self.bounds cornerRadius:kDMNoteCorner].CGPath; }
- (void)drawRect:(CGRect)rect {
    CGRect b = self.bounds;
    UIBezierPath *paper = [UIBezierPath bezierPathWithRoundedRect:b cornerRadius:kDMNoteCorner];
    [DMStickyColor(_colorIndex, NO) setFill]; [paper fill];
    CGContextRef c = UIGraphicsGetCurrentContext();
    CGContextSaveGState(c); [paper addClip];
    [DMStickyColor(_colorIndex, YES) setFill]; UIRectFill(MSBDStickyBarRect(b));   // (the top bar, 1.8.8.2 B78)
    CGContextRestoreGState(c);
    DMStickyDrawName(_name, MSBDStickyBarRect(b));
    if (!_body.length) return;
    NSString *shown = _body.length > MSBD_NOTE_DRAW_MAX ? MSBDStickyTextCut(_body, MSBD_NOTE_DRAW_MAX) : _body;   // (cut off at the bottom, no scrolling)
    NSMutableParagraphStyle *ps = [NSMutableParagraphStyle new]; ps.lineBreakMode = NSLineBreakByWordWrapping;
    CGRect tr = CGRectMake(kDMNoteSide, MSBD_NOTE_BAR + kDMNoteUnderBand, b.size.width - 2 * kDMNoteSide, b.size.height - MSBD_NOTE_BAR - 2 * kDMNoteUnderBand);
    CGContextSaveGState(c); UIRectClip(tr);
    [shown drawWithRect:tr options:NSStringDrawingUsesLineFragmentOrigin attributes:@{NSFontAttributeName: DMStickyFont(), NSForegroundColorAttributeName: DMStickyInk(), NSParagraphStyleAttributeName: ps} context:nil];
    CGContextRestoreGState(c);
}
// (assistive features: one element -- "Sticky Note, Yellow", never its text; its value is the text, which VoiceOver has to read; using it types in it)
- (NSString *)accessibilityLabel { return [@"Sticky Note, " stringByAppendingString:MSBDStickyColorShown(_colorIndex)]; }
- (NSString *)accessibilityValue { return _body; }
- (UIAccessibilityTraits)accessibilityTraits { return UIAccessibilityTraitButton; }
- (BOOL)accessibilityActivate {   // (one of its notes, on any page: -dm_noteAXActivate:; else one of an external display's)
    DMDesktop *d = gDesktop;
    if (d && [d dm_noteAXActivate:self]) return YES;
#if MSBD_EXT15
    if (DM_DISPDESK && MSBDDisplayDesktopNoteActivate(self)) return YES;
#endif
    return NO;
}
- (NSString *)description { return [NSString stringWithFormat:@"<%@: %p; %lu characters>", NSStringFromClass([self class]), self, (unsigned long)_body.length]; }
- (NSString *)debugDescription { return [self description]; }
@end
// The note's text view while it is typed in: UIKit's descriptions of a text view print its text, so these give its length only.
@interface DMNoteTextView : UITextView
@end
@implementation DMNoteTextView
- (NSString *)description { return [NSString stringWithFormat:@"<%@: %p; %lu characters>", NSStringFromClass([self class]), self, (unsigned long)self.text.length]; }
- (NSString *)debugDescription { return [self description]; }
@end
// The top bar of the note being typed in (1.8.8.2 B78 / F37): the band's colour, the name drawn (an ivar, as the idle note's), the move pan on it.
// The field its name is edited in is laid out by the bar itself, from its own bounds (StickyNotes.h MSBDStickyNameFieldRect), never autoresized
// from a frame made before the bar had one.
@interface DMNoteBar : UIView
@property (nonatomic) BOOL nameHidden;
@property (nonatomic, weak) UITextField *field;
- (void)dm_setName:(NSString *)name;
@end
@implementation DMNoteBar { NSString *_name; }
- (instancetype)initWithFrame:(CGRect)frame { if (!(self = [super initWithFrame:frame])) return nil; self.opaque = NO; self.contentMode = UIViewContentModeRedraw; return self; }
- (void)layoutSubviews { [super layoutSubviews]; UITextField *f = _field; if (f.superview == self) DMStickySetFrame(f, MSBDStickyNameFieldRect(self.bounds), "the name field in its bar"); }
- (void)dm_setName:(NSString *)name { if ([name isEqualToString:_name] || (!name && !_name)) return; _name = [name copy]; [self setNeedsDisplay]; }
- (void)setNameHidden:(BOOL)h { if (h == _nameHidden) return; _nameHidden = h; [self setNeedsDisplay]; }
- (void)drawRect:(CGRect)rect { if (!_nameHidden) DMStickyDrawName(_name, self.bounds); }
- (NSString *)description { return [NSString stringWithFormat:@"<%@: %p; %lu characters>", NSStringFromClass([self class]), self, (unsigned long)_name.length]; }
- (NSString *)debugDescription { return [self description]; }
@end
// The field a note's name is edited in, over its bar (1.8.8.2 F37): UIKit's descriptions of a text field print its text, so these give its length.
@interface DMNoteNameField : UITextField
@end
@implementation DMNoteNameField
- (NSString *)description { return [NSString stringWithFormat:@"<%@: %p; %lu characters>", NSStringFromClass([self class]), self, (unsigned long)self.text.length]; }
- (NSString *)debugDescription { return [self description]; }
@end
// The note being typed in, in the desktop's typing window: the paper, its top bar, the one text view, and two resize grips at the bottom corners as
// our windows have (NativeWindow.h: the pill turned 45 degrees, half outside the paper, 22 pt hot areas, pans named "dm.note.resize"). The bar moves
// it (1.8.8.2 B78: a pan named "dm.note.move", as the windows' title bar; the typing, the caret and the keyboard stay).
@interface DMNoteEditor : UIView <UIGestureRecognizerDelegate>
@property (nonatomic, copy) NSString *noteId;
@property (nonatomic, strong) DMNoteTextView *textView;
@property (nonatomic, strong) DMNoteBar *band;
@property (nonatomic, strong) UIView *gripL, *gripR;
@property (nonatomic, strong) UIPanGestureRecognizer *movePan;
@property (nonatomic, strong) UITapGestureRecognizer *barTap;   // (a tap on the bar: twice, its name is edited -- 1.8.8.2 F37)
@property (nonatomic) BOOL placed;
- (instancetype)initWithFrame:(CGRect)frame color:(int)color text:(NSString *)text name:(NSString *)name target:(id)target;
- (CGPoint)dm_smoothMove:(UIPanGestureRecognizer *)g inView:(UIView *)host;
- (CGPoint)dm_smoothResize:(UIPanGestureRecognizer *)g inView:(UIView *)host;
@end
@implementation DMNoteEditor { MSBDSmoothDrag _moveDrag, _resizeDrag; __weak UITouch *_moveDownTouch, *_resizeDownTouch; }
- (instancetype)initWithFrame:(CGRect)frame color:(int)color text:(NSString *)text name:(NSString *)name target:(id)target {
    if (!(self = [super initWithFrame:frame])) return nil;
    self.backgroundColor = DMStickyColor(color, NO);
    self.layer.cornerRadius = kDMNoteCorner; self.layer.cornerCurve = kCACornerCurveContinuous;
    self.layer.shadowColor = [UIColor blackColor].CGColor; self.layer.shadowOpacity = 0.35; self.layer.shadowRadius = 18.0; self.layer.shadowOffset = CGSizeMake(0, 10);   // (the native windows' shadow: lifted)
    _band = [DMNoteBar new]; _band.backgroundColor = DMStickyColor(color, YES); [_band dm_setName:name];
    _band.layer.cornerRadius = kDMNoteCorner; _band.layer.maskedCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner;
    _movePan = [[UIPanGestureRecognizer alloc] initWithTarget:target action:@selector(dm_noteMove:)];
    _movePan.name = @"dm.note.move"; _movePan.maximumNumberOfTouches = 1; _movePan.delegate = self;
    [_band addGestureRecognizer:_movePan];
    _barTap = [[UITapGestureRecognizer alloc] initWithTarget:target action:@selector(dm_noteBarTap:)];
    _barTap.name = @"dm.note.bartap";
    [_band addGestureRecognizer:_barTap];
    [self addSubview:_band];
    _textView = [[DMNoteTextView alloc] initWithFrame:CGRectZero];
    _textView.backgroundColor = [UIColor clearColor];
    _textView.font = DMStickyFont(); _textView.textColor = DMStickyInk(); _textView.tintColor = DMStickyInk();
    _textView.textContainerInset = UIEdgeInsetsMake(kDMNoteUnderBand, kDMNoteSide, kDMNoteUnderBand, kDMNoteSide);
    _textView.textContainer.lineFragmentPadding = 0;   // (where the idle note draws it: no jump between the two)
    _textView.keyboardAppearance = UIKeyboardAppearanceLight;
    _textView.text = text ?: @"";
    _textView.accessibilityLabel = [@"Sticky Note, " stringByAppendingString:MSBDStickyColorShown(color)];
    [self addSubview:_textView];
    for (int side = 0; side < 2; side++) {
        UIView *g = DMMakeResizeGrip();
        DMStickySetTransform(g, CGAffineTransformMakeRotation(side == 0 ? -M_PI_4 : M_PI_4), "a grip's turn");
        g.backgroundColor = DMResizeGripColor(NO);   // (the paper is always light)
        UIView *hot = [[UIView alloc] initWithFrame:DMStickyFrame(CGRectMake(0, 0, kDMNoteGrip, kDMNoteGrip), "a grip's hot area")];
        hot.tag = side;
        [hot addSubview:g]; DMStickySetCenter(g, CGPointMake(kDMNoteGrip / 2.0, kDMNoteGrip / 2.0), "a grip in its hot area");
        UIPanGestureRecognizer *rs = [[UIPanGestureRecognizer alloc] initWithTarget:target action:@selector(dm_noteResize:)];
        rs.name = @"dm.note.resize"; rs.maximumNumberOfTouches = 1; rs.delegate = self;
        [hot addGestureRecognizer:rs];
        [self addSubview:hot];
        if (side == 0) _gripL = hot; else _gripR = hot;
    }
    return self;
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldReceiveTouch:(UITouch *)t {
    UIView *host = self.superview;
    if (!host || !t) return YES;
    if (g == _movePan) {
        UITouch *had = _moveDownTouch;
        if (!had || had == t || had.phase == UITouchPhaseEnded || had.phase == UITouchPhaseCancelled) { MSBDSmoothDragClearDown(&_moveDrag); _moveDownTouch = t; }
        CGPoint p = [t locationInView:host];
        MSBDSmoothDragNoteDown(&_moveDrag, (uintptr_t)(__bridge void *)t, t.timestamp, p.x, p.y);
    } else if ([g.name isEqualToString:@"dm.note.resize"]) {
        UITouch *had = _resizeDownTouch;
        if (!had || had == t || had.phase == UITouchPhaseEnded || had.phase == UITouchPhaseCancelled) { MSBDSmoothDragClearDown(&_resizeDrag); _resizeDownTouch = t; }
        CGPoint p = [t locationInView:host];
        MSBDSmoothDragNoteDown(&_resizeDrag, (uintptr_t)(__bridge void *)t, t.timestamp, p.x, p.y);
    }
    return YES;
}
- (CGPoint)dm_smoothStep:(MSBDSmoothDrag *)sd touch:(UITouch *)dt pan:(UIPanGestureRecognizer *)g inView:(UIView *)host {
    BOOL dtLive = dt && dt.phase != UITouchPhaseEnded && dt.phase != UITouchPhaseCancelled;
    CGPoint p = [g locationInView:host], raw = [g translationInView:host];
    BOOL end = g.state != UIGestureRecognizerStateBegan && g.state != UIGestureRecognizerStateChanged;
    if (g.state == UIGestureRecognizerStateBegan)
        MSBDSmoothDragBegin(sd, dtLive ? (uintptr_t)(__bridge void *)dt : 0, dtLive ? dt.timestamp : CACurrentMediaTime(), p.x, p.y, (int)g.numberOfTouches);
    double dx = raw.x, dy = raw.y;
    MSBDSmoothDragStep(sd, g.numberOfTouches == 1, p.x, p.y, raw.x, raw.y, end, &dx, &dy);
    return CGPointMake(dx, dy);
}
- (CGPoint)dm_smoothMove:(UIPanGestureRecognizer *)g inView:(UIView *)host { return [self dm_smoothStep:&_moveDrag touch:_moveDownTouch pan:g inView:host]; }
- (CGPoint)dm_smoothResize:(UIPanGestureRecognizer *)g inView:(UIView *)host { return [self dm_smoothStep:&_resizeDrag touch:_resizeDownTouch pan:g inView:host]; }
- (void)layoutSubviews {
    [super layoutSubviews];
    CGRect b = self.bounds;
    self.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:b cornerRadius:kDMNoteCorner].CGPath;
    DMStickySetFrame(_band, MSBDStickyBarRect(b), "the editor's bar");
    DMStickySetFrame(_textView, CGRectMake(0, MSBD_NOTE_BAR, b.size.width, MAX(0.0, b.size.height - MSBD_NOTE_BAR)), "the editor's text");
    DMStickySetFrame(_gripL, CGRectMake(-kDMNoteGrip / 2.0 + 6.0, b.size.height - kDMNoteGrip / 2.0 - 6.0, kDMNoteGrip, kDMNoteGrip), "the editor's left grip");
    DMStickySetFrame(_gripR, CGRectMake(b.size.width - kDMNoteGrip / 2.0 - 6.0, b.size.height - kDMNoteGrip / 2.0 - 6.0, kDMNoteGrip, kDMNoteGrip), "the editor's right grip");
}
// (the grips' halves outside the paper take their touches too, as a native window's: NativeWindow.h -dm_takesPoint:, the check's item 5)
- (BOOL)pointInside:(CGPoint)q withEvent:(UIEvent *)e { return CGRectContainsPoint(self.bounds, q) || (!_gripL.hidden && CGRectContainsPoint(_gripL.frame, q)) || (!_gripR.hidden && CGRectContainsPoint(_gripR.frame, q)); }
- (NSString *)description { return [NSString stringWithFormat:@"<%@: %p; %lu characters>", NSStringFromClass([self class]), self, (unsigned long)_textView.text.length]; }
- (NSString *)debugDescription { return [self description]; }
@end
// A Home Screen page's own layer of notes (1.8.8.2 F36): at the back of that page's icon list, its page's frame; only a note takes a touch here (the
// page's empty space and its app icons stay iPadOS's). Its tap is "dm.note.tap", judged as the desktop's.
@interface DMNotesPageView : UIView
@property (nonatomic, copy) NSString *pageId;
@end
@implementation DMNotesPageView
- (UIView *)hitTest:(CGPoint)p withEvent:(UIEvent *)e {
    if (self.hidden || self.alpha < 0.01 || !self.userInteractionEnabled) return nil;
    for (UIView *v in [self.subviews reverseObjectEnumerator]) if ([v isKindOfClass:[DMNoteView class]] && !v.hidden && v.alpha > 0.01 && CGRectContainsPoint(v.frame, p)) return v;
    return nil;
}
@end
// The desktop's notes: their layer, their views, the note under a press, the note being typed in. Its name's field's delegate (1.8.8.2 F37).
@interface DMNotesState : NSObject <UITextFieldDelegate>
@property (nonatomic, weak) DMDesktop *desk;
@property (nonatomic, strong) UIView *layer;
@property (nonatomic, strong) NSMutableDictionary<NSString *, DMNoteView *> *views;
@property (nonatomic, weak) DMNoteView *track;          // (the note a press on the desktop began on, -dm_event:)
@property (nonatomic) BOOL trackBar;                    // (... on its top bar: the note's from the touch down, 1.8.8.2 B78)
@property (nonatomic, weak) DMNoteView *cued;           // (lifted as a held finger's cue, 0.2 s in: back when the press ends without a drag)
@property (nonatomic, weak) UITouch *tapTouch;          // (the desktop tap's touch: the press it ends is the one -dm_event: followed when it is that touch)
@property (nonatomic) CFTimeInterval tapDownAt;         // (... when it went down)
@property (nonatomic) CGPoint tapDown;                  // (... and where, screen points)
@property (nonatomic, weak) DMNoteView *dragging;       // (... held and moved: it follows the finger, over the icons)
@property (nonatomic) CGPoint grab, liftAt, liftBefore;
@property (nonatomic) double liftCaught;
@property (nonatomic) BOOL liftDropping;
- (void)dm_markPagesDirty;
- (BOOL)dm_pagesNeedSyncShown:(BOOL)shown gen:(NSUInteger)gen scroll:(UIScrollView *)scroll area:(CGRect)area;
@property (nonatomic, strong) DMNoteEditor *editor;     // (the note being typed in)
@property (nonatomic, copy) NSString *editFront;        // (the app in front when its typing began: another one ends it)
@property (nonatomic, weak) UIWindow *keyBefore;
@property (nonatomic) CGRect home, resizeStart;         // (screen points: the note's own place; the editor's frame as a resize began)
@property (nonatomic) BOOL resizing;                    // (a grip or the bar is being pulled: the keyboard's moves leave the editor where the finger has it)
@property (nonatomic, strong) DMNoteNameField *nameField;   // (the note's name being edited in its bar, 1.8.8.2 F37)
@property (nonatomic, copy) NSString *barTapId;         // (... and the last tap on a note's bar: which note, when -- a second soon after edits the name)
@property (nonatomic) CFTimeInterval barTapAt;
// (1.8.8.2 F36: the Home Screen's pages as last read -- page 1 first -- and the layers of the pages that hold notes; a drag's turns at the screen's side)
@property (nonatomic, copy) NSArray<NSString *> *pageIds;      // (nil: other pages off -- one page, or ids not readable here)
@property (nonatomic, copy) NSSet<NSString *> *hiddenIds;      // (the hidden pages' ids, nil when not readable: their notes hide with them)
@property (nonatomic, copy) NSArray<UIView *> *pageLists;
@property (nonatomic, strong) NSMutableDictionary<NSString *, DMNotesPageView *> *pageLayers;
@property (nonatomic, strong) NSMutableDictionary<NSString *, NSString *> *pageLaidOut;   // (each page layer's last layout: what it depended on)
@property (nonatomic, weak) UIView *dragFrom;                  // (the layer a dragged note came from)
@property (nonatomic, strong) DMNoteView *rider;               // (its picture in our menu window, under the finger, once a page turned)
@property (nonatomic) int edgeSide, edgeTurns;
@property (nonatomic) long turnedTo;                           // (the page this drag's last turn went to, page 1 is 0; -1 none: where it lands)
@property (nonatomic) CFTimeInterval edgeSince;
@property (nonatomic) BOOL edgeTicking;
@end
@implementation DMNotesState { MSBDPagesSyncState _pagesSync; }
- (void)dm_markPagesDirty { MSBDPagesMarkDirty(&_pagesSync); }
- (BOOL)dm_pagesNeedSyncShown:(BOOL)shown gen:(NSUInteger)gen scroll:(UIScrollView *)scroll area:(CGRect)area {
    CGPoint off = scroll ? scroll.contentOffset : CGPointZero;
    CGSize csz = scroll ? scroll.contentSize : CGSizeZero;
    return MSBDPagesNeedSync(&_pagesSync, shown ? 1 : 0, (uint64_t)gen, (uintptr_t)(__bridge void *)scroll, scroll ? (uint64_t)scroll.subviews.count : 0,
                             area.origin.x, area.origin.y, area.size.width, area.size.height, off.x, off.y, csz.width, csz.height);
}
- (BOOL)textFieldShouldReturn:(UITextField *)tf { if (tf == _nameField) [_desk dm_noteRenameEnd:YES refocus:YES]; return NO; }   // (Return keeps the name)
- (void)textFieldDidEndEditing:(UITextField *)tf { if (tf == _nameField) [_desk dm_noteRenameEnd:YES refocus:NO]; }   // (a tap in the text, or the typing's end: kept)
@end

__attribute__((noinline)) static BOOL DMStickyPref(void) {   // (Settings > Desktop > Show Sticky Notes, stickyNotes: on unless set; Desktop.h DMDesktopApplyPref)
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("stickyNotes"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    BOOL on = !v || (CFGetTypeID(v) == CFBooleanGetTypeID() ? CFBooleanGetValue(v) : (CFGetTypeID(v) == CFNumberGetTypeID() ? [(__bridge NSNumber *)v boolValue] : YES));
    if (v) CFRelease(v);
    return on;
}
__attribute__((noinline)) static BOOL DMStickyShown(void) { return gDesktopNotesOn && gNotesRead && MSBDStickyWritable(gNotesStatus); }
// Is the typing window there to be made (its class and initializer)? Without it a note shows, but cannot be typed in (New Sticky Note greyed).
__attribute__((noinline)) static BOOL DMStickyCanType(void) { return DMDesktopTypingWindowCan(); }
// A touch's place on its screen (its window's point in the screen's space), where it is now.
__attribute__((noinline)) static CGPoint DMStickyTouchAt(UITouch *t) {
    UIWindow *w = t.window;
    return w ? [w convertPoint:[t locationInView:nil] toCoordinateSpace:(w.screen ?: [UIScreen mainScreen]).coordinateSpace] : [t locationInView:nil];
}
// A note's look lifted (the dragged shadow: a drag, or a held finger's cue) or at rest, eased over 0.12 s.
__attribute__((noinline)) static void DMStickyLiftLook(UIView *v, BOOL lifted) {
    CALayer *l = v.layer;
    float op = lifted ? 0.35f : 0.25f; CGFloat rad = lifted ? 18.0 : 6.0; CGSize off = CGSizeMake(0, lifted ? 10.0 : 3.0);
    if (l.shadowOpacity == op && l.shadowRadius == rad && CGSizeEqualToSize(l.shadowOffset, off)) return;
    CABasicAnimation *a = [CABasicAnimation animationWithKeyPath:@"shadowOpacity"]; a.fromValue = @(l.presentationLayer ? l.presentationLayer.shadowOpacity : l.shadowOpacity); a.toValue = @(op);
    CABasicAnimation *b = [CABasicAnimation animationWithKeyPath:@"shadowRadius"]; b.fromValue = @(l.shadowRadius); b.toValue = @(rad);
    CABasicAnimation *c = [CABasicAnimation animationWithKeyPath:@"shadowOffset"]; c.fromValue = [NSValue valueWithCGSize:l.shadowOffset]; c.toValue = [NSValue valueWithCGSize:off];
    CAAnimationGroup *g = [CAAnimationGroup animation]; g.animations = @[a, b, c]; g.duration = 0.12;
    l.shadowOpacity = op; l.shadowRadius = rad; l.shadowOffset = off;
    [l addAnimation:g forKey:@"dm.note.lift"];
}
// -dm_noteResize:'s stop at the page's app icons, widgets and page dots (StickyNotes.h MSBDStickyResizeClear, the note's minimum), in one space.
__attribute__((noinline)) static CGRect DMStickyResizeClear(CGRect start, CGRect want, int tag, NSArray<NSValue *> *occ) {
    CGRect *r = malloc(sizeof(CGRect) * MAX(1, occ.count));
    for (NSUInteger k = 0; k < occ.count; k++) r[k] = occ[k].CGRectValue;
    CGRect f = MSBDStickyResizeClear(start, want, tag, CGSizeMake(MSBD_NOTE_MIN_W, MSBD_NOTE_MIN_H), r, (int)occ.count);
    free(r);
    return f;
}

// Where a note is shown on its page (StickyNotes.h MSBDStickyPlaceClearFit, 1.8.8.2): the nearest clear frame of its size, else smaller where it is
// (B72's rule: the sides that meet the icons pulled in), else the smallest at the nearest clear place. Before, a note with no clear frame of its size
// on its page (the Dock moved to a side, the icons moved into it) stayed under the icons. *anchor: the frame of its own size the place came from.
__attribute__((noinline)) static CGRect DMStickyPlaceFit(CGRect f, CGRect area, const CGRect *r, int n, CGRect *anchor, NSString *noteId) {
    CGRect a, out = MSBDStickyPlaceClearFit(f, area, r, n, CGSizeMake(MSBD_NOTE_MIN_W, MSBD_NOTE_MIN_H), MSBD_NOTE_CLEAR_TESTS, &a);
    if (anchor) *anchor = a;
    if (out.size.width < a.size.width - 0.5 || out.size.height < a.size.height - 0.5) {
        DM_FEATURE_MARK("sticky-note-fit");
        DMLog([NSString stringWithFormat:@"[notes] note %@: no clear place of its size (%.0f x %.0f) on its page: shown %@ (its size kept)", MSBDStickyShortId(noteId), a.size.width, a.size.height, NSStringFromCGRect(out)]);
    }
    return out;
}
// A note let go, moved or sent to a page: its frame at its own stored size centred where it was put (a note shown smaller is placed as itself).
__attribute__((noinline)) static CGRect DMStickyAtItsSize(NSDictionary *e, CGRect put, CGRect area) {
    if (!e) return MSBDStickyClampInside(put, area);
    return MSBDStickyFrameAt(area, CGPointMake(CGRectGetMidX(put), CGRectGetMidY(put)), CGSizeMake([e[@"w"] doubleValue], [e[@"h"] doubleValue]));
}
// A SpringBoard getter the notes' pages read (1.8.8.2 F36): called only where the object answers it as a getter of an object (no argument, the
// return type "@"); any other shape on some iPadOS gives nil -- other pages off, or a hidden page's notes on page 1 -- never a value read as an object.
__attribute__((noinline)) static id DMStickyObjGet(id obj, NSString *name) {
    SEL s = NSSelectorFromString(name);
    NSMethodSignature *g = obj && [obj respondsToSelector:s] ? [obj methodSignatureForSelector:s] : nil;
    if (!g || g.numberOfArguments != 2 || strcmp(g.methodReturnType ?: "", "@")) return nil;
    return ((id (*)(id, SEL))objc_msgSend)(obj, s);
}
// A Home Screen page's id (1.8.8.2 F36): its icon list's model's -uniqueIdentifier, read only where both answer as object getters (DMStickyObjGet)
// and it is a string of a key's length.
__attribute__((noinline)) static NSString *DMStickyPageIdOfList(UIView *list) {
    id u = nil;
    @try { u = DMStickyObjGet(DMStickyObjGet(list, @"model"), @"uniqueIdentifier"); } @catch (NSException *x) { u = nil; }
    return MSBDStickyPageKey(u) ? u : nil;
}
// The ids of the Home Screen's hidden pages (Edit Pages): the root folder's own lists (-folder, -lists, object getters: DMStickyObjGet) whose
// -isHidden answers YES, each id read as a page's is; nil where the folder, its lists or a list's -isHidden (no argument, a BOOL) is not there in that
// shape -- then a hidden page's notes show on page 1 as a removed page's do.
__attribute__((noinline)) static NSSet<NSString *> *DMStickyHiddenPageIds(void) {
    id rfc = DMCall(DMCall(DMSBManager("SBIconController"), @"iconManager"), @"rootFolderController");
    id lists = nil;
    @try { lists = DMStickyObjGet(DMStickyObjGet(rfc, @"folder"), @"lists"); } @catch (NSException *x) { return nil; }
    if (![lists isKindOfClass:[NSArray class]]) return nil;
    NSMutableSet *ids = [NSMutableSet set];
    SEL hs = NSSelectorFromString(@"isHidden");
    @try {
        for (id m in (NSArray *)lists) {
            NSMethodSignature *g = [m respondsToSelector:hs] ? [m methodSignatureForSelector:hs] : nil;
            if (!g || g.numberOfArguments != 2 || (strcmp(g.methodReturnType, "B") && strcmp(g.methodReturnType, "c"))) return nil;
            if (!((BOOL (*)(id, SEL))objc_msgSend)(m, hs)) continue;
            id u = DMStickyObjGet(m, @"uniqueIdentifier");
            if (MSBDStickyPageKey(u)) [ids addObject:u];
        }
    } @catch (NSException *x) { return nil; }
    return ids;
}
// The root folder's own page turn (SpringBoard sends -setCurrentPageIndex:animated: to it itself), only where it and its page indexes answer with the
// argument and return types checked here (q, B; q) -- else nil: a dragged note never turns a page.
__attribute__((noinline)) static id DMStickyRootFolder(void) {
    id rfc = DMCall(DMCall(DMSBManager("SBIconController"), @"iconManager"), @"rootFolderController");
    if (!rfc) return nil;
    for (NSString *g in @[@"currentPageIndex", @"firstIconPageIndex", @"lastIconPageIndex"]) {
        NSMethodSignature *m = [rfc respondsToSelector:NSSelectorFromString(g)] ? [rfc methodSignatureForSelector:NSSelectorFromString(g)] : nil;
        if (!m || m.numberOfArguments != 2 || strcmp(m.methodReturnType, "q")) return nil;
    }
    SEL t = NSSelectorFromString(@"setCurrentPageIndex:animated:");
    NSMethodSignature *m = [rfc respondsToSelector:t] ? [rfc methodSignatureForSelector:t] : nil;
    if (!m || m.numberOfArguments != 4 || strcmp([m getArgumentTypeAtIndex:2], "q") || strcmp([m getArgumentTypeAtIndex:3], "B")) return nil;
    return rfc;
}
__attribute__((noinline)) static long DMStickyFolderIndex(id rfc, NSString *sel) { return rfc ? (long)((long long (*)(id, SEL))objc_msgSend)(rfc, NSSelectorFromString(sel)) : -1; }
__attribute__((noinline)) static void DMStickyTurnTo(id rfc, long page) { if (rfc) ((void (*)(id, SEL, long long, BOOL))objc_msgSend)(rfc, NSSelectorFromString(@"setCurrentPageIndex:animated:"), page, YES); }
typedef void (*DMStickyOrigLayoutFn)(id, SEL);
static DMStickyOrigLayoutFn o_StickyListLayout = NULL;
static BOOL gStickyListHooked = NO, gStickyHasOtherPages = NO;
__attribute__((noinline)) static void DMStickyListLayout(UIView *self, SEL _cmd) {
    if (o_StickyListLayout) o_StickyListLayout(self, _cmd);
    if (gStickyHasOtherPages && gDesktop) [gDesktop dm_noteMarkPagesDirty];
}
__attribute__((noinline)) static void DMStickyWatchListLayout(void) {
    if (gStickyListHooked) return;
    gStickyListHooked = YES;
    Class lc = objc_getClass("SBIconListView");
    Method m = lc ? class_getInstanceMethod(lc, @selector(layoutSubviews)) : NULL;
    if (!m) return;
    NSMethodSignature *sig = [lc instanceMethodSignatureForSelector:@selector(layoutSubviews)];
    if (!sig || sig.numberOfArguments != 2 || strcmp(sig.methodReturnType ?: "", "v")) return;
    MSHookMessageEx(lc, @selector(layoutSubviews), (IMP)DMStickyListLayout, (IMP *)&o_StickyListLayout);
}
@implementation DMDesktop (Notes)
- (void)dm_noteMarkPagesDirty { [_notes dm_markPagesDirty]; }
- (void)dm_noteInit {
    _notes = [DMNotesState new];
    _notes.desk = self;
    _notes.views = [NSMutableDictionary dictionary];
    _notes.pageLayers = [NSMutableDictionary dictionary]; _notes.pageLaidOut = [NSMutableDictionary dictionary];
    UIView *layer = [[UIView alloc] initWithFrame:DMStickyFrame(self.bounds, "page 1's layer of notes")];
    layer.backgroundColor = [UIColor clearColor];
    layer.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    layer.hidden = !gDesktopNotesOn;
    _notes.layer = layer;
    [self insertSubview:layer atIndex:0];   // (under every icon: an icon on a note stays in reach, the pile too -- DesktopPlace.h nHard)
    if (gDesktopNotesOn) DMStickyLoad(nil);
    // (a desktop made again in this SpringBoard -- Show Desktop Icons or Finder off and on -- finds the store read already: its notes are shown on it
    //  once it is up, as the read's own pass did for the desktop before it)
    __weak DMDesktop *ws = self;
    if (gNotesRead) dispatch_async(dispatch_get_main_queue(), ^{ [ws dm_noteStoreChanged]; });
}
// ---- shown on page 1 ----
// The notes' frames for this pass: each inside the free area at its own size and place, then clear of the app icons, widgets and page dots.
- (void)dm_noteLayoutIn:(CGRect)area {
    if (!_notes) return;
    _notes.layer.hidden = !DMStickyShown();
    if (_notes.layer.hidden) return;
    NSArray<NSValue *> *occ = [self dm_occupied];
    CGRect *r = malloc(sizeof(CGRect) * MAX(1, occ.count));
    for (NSUInteger k = 0; k < occ.count; k++) r[k] = occ[k].CGRectValue;
    for (NSDictionary *e in gNotes) {
        DMNoteView *v = _notes.views[e[@"id"]];
        if (!v || v == _notes.dragging || v.superview != _notes.layer) continue;   // (page 1's notes: another page's lay out in their own layer, 1.8.8.2 F36)
        CGRect f = MSBDStickyFrameAt(area, [self dm_pointFor:@[e[@"x"], e[@"y"]] area:area], CGSizeMake([e[@"w"] doubleValue], [e[@"h"] doubleValue]));
        f = MSBDPixelSnapRect(DMStickyPlaceFit(f, area, r, (int)occ.count, NULL, v.noteId), MSBDScreenScaleForView(self));
        if (!CGRectEqualToRect(v.frame, f)) DMStickySetFrame(v, f, "a note laid out on page 1");
    }
    free(r);
    if (_notes.editor) [self dm_noteFit];   // (its own place moved: a turn, the Dock, More Space)
}
// Icons keep clear of the notes (soft rects: DesktopPlace.h nHard), the one being typed in too (its place is kept for it).
- (void)dm_noteTakeInto:(DMPlacer *)pl {
    if (!_notes || _notes.layer.hidden) return;
    for (DMNoteView *v in _notes.views.allValues) if (v.superview == _notes.layer && v != _notes.dragging) DMPlacerTake(pl, v.frame);   // (page 1's only, 1.8.8.2 F36)
}
#if MSBD_EXT15
// The notes this desktop shows: the iPad's are the ones that name no display (common/TVDesktopRule.h; the display's desktop has its own answer).
// None names one: the store's own array, as before.
- (NSArray<NSDictionary *> *)dm_noteOwn {
    NSMutableArray *mine = nil;
    for (NSDictionary *e in gNotes) if (MSBDTVDeskNoteDisplay(e)) { mine = [NSMutableArray array]; break; }
    if (!mine) return gNotes;
    for (NSDictionary *e in gNotes) if (!MSBDTVDeskNoteDisplay(e)) [mine addObject:e];
    return mine;
}
- (void)dm_noteStampNew:(NSMutableDictionary *)e {}   // (a new note's own keys before it is stored: the display's desktop names its display)
#endif
// The views made, removed and drawn as the store has the notes; then a layout pass (the icons step aside).
- (void)dm_noteStoreChanged {
    if (!_notes) return;
    BOOL shown = DMStickyShown();
    _notes.layer.hidden = !shown;
    [self dm_noteReadPages];   // (1.8.8.2 F36: which page each note shows on)
    NSMutableSet *ids = [NSMutableSet set];
#if MSBD_EXT15
    for (NSDictionary *e in shown ? [self dm_noteOwn] : @[])   // (this desktop's notes: a note that lives on a display is that display's only)
#else
    for (NSDictionary *e in shown ? gNotes : @[])
#endif
    {
        NSString *noteId = e[@"id"]; [ids addObject:noteId];
        DMNoteView *v = _notes.views[noteId];
        if (!v) {
            CGRect area = [self dm_area];
            v = [[DMNoteView alloc] initWithFrame:DMStickyFrame(MSBDStickyFrameAt(area, [self dm_pointFor:@[e[@"x"], e[@"y"]] area:area], CGSizeMake([e[@"w"] doubleValue], [e[@"h"] doubleValue])), "a note made")];
            v.noteId = noteId;
            _notes.views[noteId] = v;
            [self dm_notePlace:v of:e];
            [self dm_addMenu:[[UIContextMenuInteraction alloc] initWithDelegate:self] to:v];   // (a right click: its menu, -contextMenuInteraction:configurationForMenuAtLocation:)
        }
        v.colorIndex = MSBDStickyColorIndex(e[@"color"]);
        if (!(_notes.editor && [_notes.editor.noteId isEqualToString:noteId])) { [v dm_setBody:e[@"text"]]; [v dm_setName:MSBDStickyNameShown(e[@"name"], e[@"text"])]; v.hidden = _notes.rider && v == _notes.dragging; }   // (riding to another page: its picture shows)
        [self dm_notePlace:v of:e];   // (its page's layer: page 1's when its page is not shown now; none while its page is hidden)
        if (v != _notes.dragging && v.superview) [v.superview bringSubviewToFront:v];   // (the stacking order: last on top)
    }
    NSMutableArray *gone = [NSMutableArray array];
    for (NSString *noteId in _notes.views) if (![ids containsObject:noteId]) [gone addObject:noteId];
    if (_notes.editor && [gone containsObject:_notes.editor.noteId]) { [self dm_noteEnd:@"the note went"]; return; }   // (that ends here again)
    for (NSString *noteId in gone) { [_notes.views[noteId] removeFromSuperview]; [_notes.views removeObjectForKey:noteId]; }
    [_notes.pageLaidOut removeAllObjects];   // (every other page's layer lays out again)
    [_notes dm_markPagesDirty];
    [self dm_notePagesTick];
    [self dm_placeAgain];
}
// ---- other Home Screen pages (1.8.8.2 F36) ----
// The pages as they are now: the icon lists in page 1's scroll view (SBIconListView, shown), in page order -- the leftmost first, the rightmost in a
// right-to-left layout --, each with iPadOS's own id. Page 1 must be the desktop's list and every page must give its id, else other pages are off.
- (void)dm_noteReadPages {
    UIView *list = _list, *scroll = list.superview;
    Class lc = objc_getClass("SBIconListView");
    NSMutableArray<UIView *> *lists = [NSMutableArray array]; NSMutableArray<NSString *> *ids = [NSMutableArray array];
    BOOL ok = list && lc && [scroll isKindOfClass:[UIScrollView class]];
    if (ok) {
        for (UIView *l in scroll.subviews) if ([l isKindOfClass:lc] && !l.hidden) [lists addObject:l];
        BOOL rtl = scroll.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft;
        [lists sortUsingComparator:^NSComparisonResult(UIView *a, UIView *b) { CGFloat x = a.frame.origin.x, y = b.frame.origin.x; return x == y ? NSOrderedSame : ((x < y) != rtl) ? NSOrderedAscending : NSOrderedDescending; }];
        if (lists.firstObject != list || lists.count < 2) ok = NO;
        for (UIView *l in ok ? lists : @[]) { NSString *i = DMStickyPageIdOfList(l); if (!i || [ids containsObject:i]) { ok = NO; break; } [ids addObject:i]; }
    }
    _notes.pageIds = ok ? ids : nil;
    _notes.pageLists = ok ? lists : (list ? @[list] : @[]);
    _notes.hiddenIds = list ? DMStickyHiddenPageIds() : nil;   // (a hidden page's notes hide with it, KT 22 Nov)
}
- (NSUInteger)dm_notePageOf:(NSDictionary *)e { return MSBDStickyPageOrHidden(e[@"page"], _notes.pageIds, _notes.hiddenIds); }   // (MSBD_NOTE_PAGE_HIDDEN: shown nowhere now)
// Where a note's view lies: its page's layer, or none while its page is hidden (it hides with the page's icons, back with them).
- (void)dm_notePlace:(DMNoteView *)v of:(NSDictionary *)e {
    if (!v || v == _notes.dragging) return;
    NSUInteger page = [self dm_notePageOf:e];
    if (page == MSBD_NOTE_PAGE_HIDDEN) { if (v.superview) { [v removeFromSuperview]; DMLog([NSString stringWithFormat:@"[notes] note %@ hides with its hidden Home Screen page", MSBDStickyShortId(v.noteId)]); } return; }
    UIView *home = [self dm_noteLayerFor:page make:YES];
    if (v.superview != home) { [home addSubview:v]; DMStickySetFrame(v, MSBDStickyFrameAt([self dm_area], [self dm_pointFor:@[e[@"x"], e[@"y"]] area:[self dm_area]], CGSizeMake([e[@"w"] doubleValue], [e[@"h"] doubleValue])), "a note into its page's layer"); }
}
- (NSUInteger)dm_notePageOfLayer:(UIView *)layer {
    if (![layer isKindOfClass:[DMNotesPageView class]]) return 0;
    NSUInteger k = [_notes.pageIds indexOfObject:((DMNotesPageView *)layer).pageId ?: @""];
    return k == NSNotFound ? 0 : k;
}
// (Put Back: a note goes back to its page only while that page is shown; else page 1 -- never into a hidden page, out of sight)
- (BOOL)dm_notePageShownFor:(NSString *)key { [self dm_noteReadPages]; NSUInteger p = MSBDStickyPageOrHidden(key, _notes.pageIds, _notes.hiddenIds); return p != MSBD_NOTE_PAGE_HIDDEN && p > 0; }
- (UIView *)dm_noteListOfPage:(NSUInteger)page { return page > 0 && page < _notes.pageLists.count && _notes.pageIds ? _notes.pageLists[page] : _list; }
// The layer a page's notes lie in: page 1's is the desktop's; another page's is made (make) at the back of its icon list, framed as its page.
- (UIView *)dm_noteLayerFor:(NSUInteger)page make:(BOOL)make {
    if (page == 0 || page >= _notes.pageIds.count) return _notes.layer;
    NSString *pid = _notes.pageIds[page];
    DMNotesPageView *l = _notes.pageLayers[pid];
    if (!l && make) {
        l = [[DMNotesPageView alloc] initWithFrame:CGRectZero];
        l.pageId = pid; l.backgroundColor = [UIColor clearColor];
        UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(dm_noteTap:)];
        tap.delegate = self; tap.name = @"dm.note.tap";
        if (@available(iOS 13.4, *)) tap.buttonMaskRequired = UIEventButtonMaskPrimary;
        [l addGestureRecognizer:tap];
        _notes.pageLayers[pid] = l;
        DM_FEATURE_MARK("sticky-note-page");
        DMLog([NSString stringWithFormat:@"[notes] a layer of notes made for Home Screen page %lu (%@)", (unsigned long)page + 1, MSBDStickyShortId(pid)]);
    }
    UIView *list = _notes.pageLists[page];
    if (l && l.superview != list) { [list insertSubview:l atIndex:0]; DMStickySetFrame(l, DMDesktopPageFrameIn(list), "a page's layer of notes"); }
    return l ?: _notes.layer;
}
// The page shown now: the root folder's own index where it answers (it changes at a turn's start), else the page that fills most of the scroll view.
- (NSUInteger)dm_notePageNow {
    if (!_notes.pageIds) return 0;
    id rfc = DMStickyRootFolder();
    long first = DMStickyFolderIndex(rfc, @"firstIconPageIndex"), now = DMStickyFolderIndex(rfc, @"currentPageIndex") - first;
    if (rfc && now >= 0 && now < (long)_notes.pageLists.count) return (NSUInteger)now;
    UIScrollView *scroll = (UIScrollView *)_list.superview; NSUInteger best = 0; CGFloat most = -1;
    for (NSUInteger i = 0; i < _notes.pageLists.count; i++) { CGRect r = CGRectIntersection([_notes.pageLists[i] convertRect:_notes.pageLists[i].bounds toView:scroll], scroll.bounds); CGFloat a = CGRectIsNull(r) ? 0 : r.size.width * r.size.height; if (a > most) { most = a; best = i; } }
    return best;
}
- (BOOL)dm_notePageShowing:(NSUInteger)page {
    UIView *list = [self dm_noteListOfPage:page], *scroll = list.superview;
    return list.window && scroll && CGRectIntersectsRect([list convertRect:list.bounds toView:scroll], scroll.bounds);
}
// A page layer's notes laid out in it: each inside the free area at its own size and place, clear of that page's app icons, widgets and page dots.
- (void)dm_noteLayoutPage:(NSUInteger)page layer:(UIView *)layer {
    CGRect area = [self dm_area];
    NSArray<NSValue *> *occ = [self dm_occupiedIn:[self dm_noteListOfPage:page] into:layer];
    CGRect *r = malloc(sizeof(CGRect) * MAX(1, occ.count));
    for (NSUInteger k = 0; k < occ.count; k++) r[k] = occ[k].CGRectValue;
    for (NSDictionary *e in gNotes) {
        DMNoteView *v = _notes.views[e[@"id"]];
        if (!v || v == _notes.dragging || v.superview != layer) continue;
        CGRect f = MSBDStickyFrameAt(area, [self dm_pointFor:@[e[@"x"], e[@"y"]] area:area], CGSizeMake([e[@"w"] doubleValue], [e[@"h"] doubleValue]));
        f = MSBDPixelSnapRect(DMStickyPlaceFit(f, area, r, (int)occ.count, NULL, v.noteId), MSBDScreenScaleForView(layer));
        if (!CGRectEqualToRect(v.frame, f)) DMStickySetFrame(v, f, "a note laid out on its page");
    }
    free(r);
}
// Each tick (and after a store change): the pages read again where a note needs them; a layer whose page went is emptied into page 1's and goes, one
// with no note goes; the rest are put back in their lists (SpringBoard makes lists again), shown as the notes are (never in jiggle mode), and laid
// out again when what they depend on changed (the area, their page's icons, their notes) while their page shows.
- (void)dm_notePagesTick {
    BOOL wanted = _notes.pageLayers.count > 0;
    if (!wanted) for (NSDictionary *e in gNotes) if (MSBDStickyPageIdOf(e[@"page"])) { wanted = YES; break; }
    gStickyHasOtherPages = wanted;
    if (!wanted) return;
    DMStickyWatchListLayout();
    UIScrollView * fastScroll = [_list.superview isKindOfClass:[UIScrollView class]] ? (UIScrollView *)_list.superview : nil;
    if (!_notes.dragging && ![_notes dm_pagesNeedSyncShown:(DMStickyShown() && !_editing) gen:gNotesGen scroll:fastScroll area:[self dm_area]]) return;
    NSArray *before = _notes.pageIds; NSSet *hiddenBefore = _notes.hiddenIds;
    [self dm_noteReadPages];
    BOOL moved = !(before == _notes.pageIds || [before isEqualToArray:_notes.pageIds]) || !(hiddenBefore == _notes.hiddenIds || [hiddenBefore isEqualToSet:_notes.hiddenIds]);
    BOOL shown = DMStickyShown() && !_editing;
    for (NSString *pid in [_notes.pageLayers allKeys]) {
        DMNotesPageView *l = _notes.pageLayers[pid];
        NSUInteger page = [_notes.pageIds indexOfObject:pid];
        BOOL empty = YES; for (UIView *v in l.subviews) if ([v isKindOfClass:[DMNoteView class]] && v != _notes.dragging) { empty = NO; break; }
        if (page == NSNotFound || page == 0 || empty) {   // (its page went, hides, is page 1 now, or holds no note: its notes placed by the rule, the layer goes)
            for (UIView *v in [l.subviews copy]) if ([v isKindOfClass:[DMNoteView class]] && v != _notes.dragging) {
                NSDictionary *e = DMStickyEntry(((DMNoteView *)v).noteId);
                if (e) [self dm_notePlace:(DMNoteView *)v of:e];
                if (v.superview == l) [_notes.layer addSubview:v];   // (never left in a layer that goes)
            }
            if (l != _notes.dragFrom || !_notes.dragging) { [l removeFromSuperview]; [_notes.pageLayers removeObjectForKey:pid]; [_notes.pageLaidOut removeObjectForKey:pid]; moved = YES; }
            continue;
        }
        UIView *list = _notes.pageLists[page];
        if (l.superview != list) { [list insertSubview:l atIndex:0]; [_notes.pageLaidOut removeObjectForKey:pid]; }
        CGRect fr = DMDesktopPageFrameIn(list); if (!CGRectEqualToRect(l.frame, fr)) DMStickySetFrame(l, fr, "a page's layer of notes, its page");
        if (l.hidden != !shown) l.hidden = !shown;
        if (!shown || ![self dm_notePageShowing:page]) continue;
        NSMutableString *sig = [NSMutableString stringWithFormat:@"%@|%lu|", NSStringFromCGRect([self dm_area]), (unsigned long)gNotesGen];
        for (NSValue *r in [self dm_occupiedIn:list into:l]) { CGRect f = r.CGRectValue; [sig appendFormat:@"%.0f,%.0f,%.0f,%.0f;", f.origin.x, f.origin.y, f.size.width, f.size.height]; }
        if ([_notes.pageLaidOut[pid] isEqualToString:sig]) continue;
        _notes.pageLaidOut[pid] = sig;
        [self dm_noteLayoutPage:page layer:l];
        if (_notes.editor && [self dm_notePageOfLayer:[self dm_noteLayerOfEditor]] == page) [self dm_noteFit];
    }
    if (moved) { for (NSDictionary *e in gNotes) [self dm_notePlace:_notes.views[e[@"id"]] of:e]; [_notes.pageLaidOut removeAllObjects]; [self dm_placeAgain]; }
}
- (void)dm_notePagesOff {   // (the desktop leaves its page: every other page's layer goes with it; the next tick puts them back)
    for (DMNotesPageView *l in _notes.pageLayers.allValues) [l removeFromSuperview];
    [_notes.pageLaidOut removeAllObjects];
    [_notes dm_markPagesDirty];
}
- (UIView *)dm_noteHitAt:(CGPoint)p {   // (-hitTest:withEvent:, after the icons: they lie over the notes)
    if (!_notes || _notes.layer.hidden) return nil;
    for (UIView *v in [_notes.layer.subviews reverseObjectEnumerator]) if ([v isKindOfClass:[DMNoteView class]] && !v.hidden && v.alpha > 0.01 && CGRectContainsPoint(v.frame, p)) return v;
    return nil;
}
- (BOOL)dm_noteAtScreen:(CGPoint)sp {   // (page 1's, or another page's layer: 1.8.8.2 F36)
    id<UICoordinateSpace> scr = (self.window.screen ?: [UIScreen mainScreen]).coordinateSpace;
    if ([self dm_noteHitAt:[self convertPoint:sp fromCoordinateSpace:scr]]) return YES;
    for (DMNotesPageView *l in _notes.pageLayers.allValues) if (l.window && [l hitTest:[l convertPoint:sp fromCoordinateSpace:scr] withEvent:nil]) return YES;
    return NO;
}
// ---- New Sticky Note (the empty desktop's menu): at the pressed spot, Yellow, 220 x 180, clear of the app icons; typed in at once ----
- (UIAction *)dm_noteNewRowAt:(CGPoint)sp {
    if (!gDesktopNotesOn) return nil;   // (Show Sticky Notes off: no row)
    __weak DMDesktop *ws = self;
    UIAction *a = [UIAction actionWithTitle:@"New Sticky Note" image:[UIImage systemImageNamed:@"note.text.badge.plus"] identifier:nil handler:^(UIAction *x) { [ws dm_noteNewAt:sp]; }];
    if (!gNotesRead || !MSBDStickyWritable(gNotesStatus) || gNotes.count >= MSBD_NOTES_MAX || !DMStickyCanType()) a.attributes = UIMenuElementAttributesDisabled;   // (30 notes, a store not readable yet or newer, no typing window)
    return a;
}
- (void)dm_noteNewAt:(CGPoint)sp {
    if (!DMStickyShown() || gNotes.count >= MSBD_NOTES_MAX || !DMStickyCanType()) return;
    DM_FEATURE_MARK("sticky-note-new");
    CGRect area = [self dm_area];
    NSArray<NSValue *> *occ = [self dm_occupied];
    CGRect *r = malloc(sizeof(CGRect) * MAX(1, occ.count));
    for (NSUInteger k = 0; k < occ.count; k++) r[k] = occ[k].CGRectValue;
    CGRect f = MSBDStickyNewFrame([self convertPoint:sp fromCoordinateSpace:(self.window.screen ?: [UIScreen mainScreen]).coordinateSpace], area, r, (int)occ.count);
    free(r);
    NSArray *c = [self dm_fractionFor:CGPointMake(CGRectGetMidX(f), CGRectGetMidY(f)) area:area];
    NSMutableDictionary *e = [@{@"id": [NSUUID UUID].UUIDString, @"color": @"Yellow", @"x": c[0], @"y": c[1], @"w": @(MSBD_NOTE_W), @"h": @(MSBD_NOTE_H), @"text": @""} mutableCopy];
#if MSBD_EXT15
    [self dm_noteStampNew:e];
#endif
    [gNotes addObject:e];
    DMStickyChanged(0.3);
    [self dm_noteStoreChanged];
    [self layoutIfNeeded];
    DMLog([NSString stringWithFormat:@"[notes] New Sticky Note %@ at %@ (%lu notes)", MSBDStickyShortId(e[@"id"]), NSStringFromCGRect(f), (unsigned long)gNotes.count]);
    [self dm_noteBegin:_notes.views[e[@"id"]] at:CGPointMake(NAN, NAN)];
}
// ---- a tap: the note is typed in, the caret where the finger touched (at the end below the text; on the bar at the end) ----
// (1.8.8.2 B78: only a press that never went past its drag distance, by -dm_event:'s own note of that press -- _trackMoved -- and by the distance
//  from where the tap's touch went down to where it lifted, held less than the menu's time, no menu of ours up: StickyNotes.h MSBDStickyPressTypes)
// (UIKit asks this before SpringBoard's -sendEvent: has the touch: -dm_event: has not seen it yet, so the press is matched by the touch itself at the tap)
- (void)dm_noteTapDown:(UITouch *)t {   // (the desktop tap's -gestureRecognizer:shouldReceiveTouch:, as its touch goes down)
    if (!_notes) return;
    _notes.tapTouch = t; _notes.tapDownAt = CACurrentMediaTime();
    _notes.tapDown = DMStickyTouchAt(t);
}
- (void)dm_noteTap:(UITapGestureRecognizer *)g {
    BOOL other = [g.view isKindOfClass:[DMNotesPageView class]];   // (another page's layer's tap, 1.8.8.2 F36)
    CGPoint p = [g locationInView:other ? g.view : self];
    DMNoteView *v = (DMNoteView *)(other ? [g.view hitTest:p withEvent:nil] : [self dm_noteHitAt:p]);
    if (![v isKindOfClass:[DMNoteView class]] || _editing) return;
    CGPoint up = other ? [g.view convertPoint:p toCoordinateSpace:(self.window.screen ?: [UIScreen mainScreen]).coordinateSpace] : [self dm_screen:p];
    UITouch *tt = _notes.tapTouch;
    BOOL samePress = tt != nil && tt == _pressTouch;   // (the press -dm_event: followed last is this tap's own: the same touch)
    CGPoint lift = tt ? DMStickyTouchAt(tt) : up;      // (where the tap's touch is now, at the tap: where it lifted -- the tap's own location is where it went down)
    BOOL moved = MSBDStickyTapMoved(samePress, _trackMoved, hypot(_trackLast.x - _trackDown.x, _trackLast.y - _trackDown.y), hypot(lift.x - _notes.tapDown.x, lift.y - _notes.tapDown.y), _lastTapPointer ? 4.0 : 10.0);
    double held = CACurrentMediaTime() - _notes.tapDownAt;
    if (!MSBDStickyPressTypes(moved, gOverlay != nil, held, _lastTapPointer ? kDMDesktopHoldMenuPointer : kDMDesktopHoldMenu)) {
        DMLog([NSString stringWithFormat:@"[notes] a %@ on note %@ that %@: not typed in", _lastTapPointer ? @"click" : @"tap", MSBDStickyShortId(v.noteId),
               moved ? @"moved past a drag's distance" : gOverlay ? @"came with a menu of ours up" : [NSString stringWithFormat:@"was held %.2f s", held]]);
        return;
    }
    if (MSBDStickyOnBar(v.frame, [v.superview convertPoint:p fromView:other ? g.view : self])) { [self dm_noteIdleBarTap:v]; return; }   // (its bar: twice edits its name, 1.8.8.2 F37)
    [self dm_noteBegin:v at:up];
}
- (BOOL)dm_noteAXActivate:(UIView *)v {
    if (![v isKindOfClass:[DMNoteView class]] || _notes.views[((DMNoteView *)v).noteId ?: @""] != v || !v.window || _editing || !self.userInteractionEnabled) return NO;
    [self dm_noteBegin:(DMNoteView *)v at:CGPointMake(NAN, NAN)];
    return YES;
}
// ---- the typing ----
- (BOOL)dm_noteActive { return _notes.editor != nil; }
- (void)dm_noteBegin:(DMNoteView *)nv at:(CGPoint)sp {
    if (!nv || !nv.window || _editing || !DMStickyShown()) return;
    NSMutableDictionary *e = DMStickyEntry(nv.noteId);
    if (!e) return;
    if (_notes.editor) [self dm_noteEnd:@"another note is typed in"];
    [self dm_endRename:YES];   // (one or the other in the typing window)
    if (_sel.count) [self dm_select:@[]];   // (the icon selection clears)
    UIView *host = DMDesktopRenameHost();
    if (!host) { DMLog(@"[notes] no typing window here: the note shows but is not typed in"); return; }
    DM_FEATURE_MARK("sticky-note-typing");
    [gNotes removeObjectIdenticalTo:e]; [gNotes addObject:e];   // (typed in: on top)
    [nv.superview bringSubviewToFront:nv];   // (in its page's layer, 1.8.8.2 F36)
    id<UICoordinateSpace> scr = (self.window.screen ?: [UIScreen mainScreen]).coordinateSpace;
    CGRect home = [nv convertRect:nv.bounds toCoordinateSpace:scr];
    DMNoteEditor *ed = [[DMNoteEditor alloc] initWithFrame:DMStickyFrame([host convertRect:home fromCoordinateSpace:scr], "the editor made") color:MSBDStickyColorIndex(e[@"color"]) text:e[@"text"] name:MSBDStickyNameShown(e[@"name"], e[@"text"]) target:self];
    ed.noteId = nv.noteId;
    ed.textView.delegate = self;
    [host addSubview:ed];
    _notes.editor = ed; _notes.home = home;
    _notes.editFront = [DMActiveApp() bundleIdentifier] ?: @"";
    nv.hidden = YES;
    UIWindow *key = nil; for (UIWindow *w in self.window.windowScene.windows) if (w.isKeyWindow) key = w;
    _notes.keyBefore = key;
    DMDesktopFocus(YES);   // (the rename's lock: SpringBoard's on-screen keyboard comes with it, over the windows and the Dock)
    if (!gDesktopRenameWindow.isKeyWindow) [gDesktopRenameWindow makeKeyWindow];
    [ed.textView becomeFirstResponder];
    UITextPosition *pos = nil;
    if (isfinite(sp.x) && isfinite(sp.y)) pos = [ed.textView closestPositionToPoint:[ed.textView convertPoint:sp fromCoordinateSpace:scr]];
    if (!pos) pos = [e[@"text"] length] ? ed.textView.endOfDocument : ed.textView.beginningOfDocument;
    ed.textView.selectedTextRange = [ed.textView textRangeFromPosition:pos toPosition:pos];
    [self dm_noteFit];
    DMLog([NSString stringWithFormat:@"[notes] note %@ typed in (%lu characters; its window at %.1f, first responder %d)", MSBDStickyShortId(ed.noteId), (unsigned long)[e[@"text"] length], gDesktopRenameWindow.windowLevel, ed.textView.isFirstResponder]);
}
// Every way the typing ends (Design v2 2k) does the same: the text saved, the focus lock and the key window given back, the note shown at its own place.
- (void)dm_noteEnd:(NSString *)why {
    DMNoteEditor *ed = _notes.editor;
    if (!ed) return;
    [self dm_noteRenameEnd:YES refocus:NO];   // (its name being edited: kept, as a click elsewhere keeps it -- 1.8.8.2 F37)
    _notes.editor = nil; _notes.resizing = NO;
    NSMutableDictionary *e = DMStickyEntry(ed.noteId);
    NSString *text = MSBDStickyTextCut(ed.textView.text, MSBD_NOTE_TEXT_MAX);
    if (e) e[@"text"] = text;
    if (ed.textView.isFirstResponder) [ed.textView resignFirstResponder];
    ed.textView.delegate = nil;
    [ed removeFromSuperview];
    DMDesktopFocus(NO);
    if (!_renameField) DMDesktopRenameHostDone();
    UIWindow *before = _notes.keyBefore; _notes.keyBefore = nil;
    if (before && before != self.window && before != gDesktopRenameWindow && !before.hidden) [before makeKeyWindow];
    else if (self.window && !self.window.hidden && !self.window.isKeyWindow) [self.window makeKeyWindow];
    DMStickyChanged(0);
    DMLog([NSString stringWithFormat:@"[notes] note %@: the typing ended (%@), %lu characters", MSBDStickyShortId(ed.noteId), why, (unsigned long)text.length]);
    [self dm_noteStoreChanged];
}
- (void)textViewDidChange:(UITextView *)tv {
    if (tv != _notes.editor.textView) return;
    NSMutableDictionary *e = DMStickyEntry(_notes.editor.noteId);
    if (e) e[@"text"] = MSBDStickyTextCut(tv.text, MSBD_NOTE_TEXT_MAX);
    if (e) [_notes.editor.band dm_setName:MSBDStickyNameShown(e[@"name"], e[@"text"])];   // (a note with no name of its own is named after its first line)
    DMStickyChanged(1.0);   // (a second after the typing stops, as TextEdit saves)
}
// (a paste or a typed text past the cap is cut to fit, never inside a character)
- (BOOL)textView:(UITextView *)tv shouldChangeTextInRange:(NSRange)range replacementText:(NSString *)text {
    if (tv != _notes.editor.textView) return YES;
    NSUInteger keep = tv.text.length >= range.length ? tv.text.length - range.length : 0;
    if (keep + text.length <= MSBD_NOTE_TEXT_MAX) return YES;
    NSString *cut = MSBDStickyTextCut(text, keep < MSBD_NOTE_TEXT_MAX ? MSBD_NOTE_TEXT_MAX - keep : 0);
    UITextPosition *a = [tv positionFromPosition:tv.beginningOfDocument offset:(NSInteger)range.location], *b = a ? [tv positionFromPosition:a offset:(NSInteger)range.length] : nil;
    if (cut.length && a && b) [tv replaceRange:[tv textRangeFromPosition:a toPosition:b] withText:cut];
    DMLog([NSString stringWithFormat:@"[notes] a text of %lu characters cut to %lu: the note holds %d at most", (unsigned long)text.length, (unsigned long)cut.length, MSBD_NOTE_TEXT_MAX]);
    return NO;
}
// (the keyboard's hide key: the keyboard goes, the note stays typed in with its grips -- a tap in the text brings the keyboard back)
- (void)textViewDidEndEditing:(UITextView *)tv { if (tv == _notes.editor.textView) DMLog(@"[notes] the keyboard went: the note stays typed in"); }
// The keyboard: a docked on-screen one lifts the note 8 pt above it (never above the free area's top; a note too tall gets an inset with the caret
// in view), back when it goes; the grips hide while it is lifted. Asked when the keyboard moves and the window turns (-dm_fitRenameField).
- (void)dm_noteFit {
    DMNoteEditor *ed = _notes.editor;
    UIView *host = ed.superview;
    if (!ed || !host || _notes.resizing) return;
    id<UICoordinateSpace> scr = (self.window.screen ?: [UIScreen mainScreen]).coordinateSpace;
    DMNoteView *nv = _notes.views[ed.noteId];
    if (nv.superview && self.window) _notes.home = [nv convertRect:nv.bounds toCoordinateSpace:scr];   // (its own place: laid out, hidden while typed in)
    CGFloat inset = 0;
    UIView *lay = nv.superview ?: self;   // (its page's layer: the screen through it, 1.8.8.2 F36)
    CGRect area = self.window && lay.window ? [lay convertRect:[self dm_area] toCoordinateSpace:scr] : _notes.home;
    CGRect f = MSBDStickyLift(_notes.home, gOwnKeyboardFrame, CGRectGetMinY(area), &inset);
    BOOL lifted = !CGRectEqualToRect(f, _notes.home);
    ed.gripL.hidden = lifted; ed.gripR.hidden = lifted; ed.movePan.enabled = !lifted;   // (lifted over the keyboard: no resize, no move -- 1.8.8.2 B78)
    ed.barTap.enabled = !lifted; ed.band.nameHidden = lifted || _notes.nameField != nil;   // (... and no name in its bar, 1.8.8.2 F37: a name being edited keeps its field)
    DMStickySetBottomInset(ed.textView, inset, "the text's inset over the keyboard");
    if (inset > 0) [ed.textView scrollRangeToVisible:ed.textView.selectedRange];
    CGRect local = [host convertRect:f fromCoordinateSpace:(host.window.screen ?: [UIScreen mainScreen]).coordinateSpace];
    if (CGRectEqualToRect(ed.frame, local)) return;
    if (!ed.placed) { ed.placed = YES; DMStickySetFrame(ed, local, "the editor placed"); return; }
    [UIView animateWithDuration:0.2 animations:^{ DMStickySetFrame(ed, local, "the editor lifted or back"); }];
    DMLog([NSString stringWithFormat:@"[notes] note %@ %@ (keyboard %@)", MSBDStickyShortId(ed.noteId), lifted ? @"lifted above the keyboard" : @"at its own place", NSStringFromCGRect(gOwnKeyboardFrame)]);
}
// A bottom corner's grip: the windows' maths (NativeWindow.h DMNativeResized: the left grip keeps the right edge, the minimum, never wider than the
// free area or past its bottom), then kept inside the area (the check's item 14). Kept as the note's own size and place when the finger lifts.
// (inside YES: the moving side stops at the area's side, so the other side stays where it is; 1.8.8.2 B72, the left grip pulled past the area's
//  left side grew the note to the right)
// (and it stops where the note would meet the page's app icons, widgets or page dots, DMStickyResizeClear: the layout keeps every note clear of
//  them, so a note grown over them was moved at the let go, carrying its size -- its other side moved, or it jumped up off the page dots)
static __weak UIGestureRecognizer *gNoteHand;   // (the pull that has the note being typed in: OneHand.h; one note is, at a time)
- (void)dm_noteResize:(UIPanGestureRecognizer *)g {
    DMNoteEditor *ed = _notes.editor;
    UIView *host = ed.superview;
    if (!ed || !host || g.view.superview != ed || !MSBDOneHand(g, &gNoteHand)) return;
    id<UICoordinateSpace> scr = (host.window.screen ?: [UIScreen mainScreen]).coordinateSpace;
    if (g.state == UIGestureRecognizerStateBegan) { _notes.resizeStart = ed.frame; _notes.resizing = YES; DM_FEATURE_MARK("sticky-note-resize"); }
    UIView *lay = [self dm_noteLayerOfEditor];   // (its page's layer, 1.8.8.2 F36)
    CGRect desk = [host convertRect:[lay convertRect:[self dm_area] toCoordinateSpace:(self.window.screen ?: [UIScreen mainScreen]).coordinateSpace] fromCoordinateSpace:scr];
    CGPoint tr = [ed dm_smoothResize:g inView:host];
    CGRect f = MSBDStickyClampInside(DMNativeResized(_notes.resizeStart, tr, (int)g.view.tag, CGSizeMake(MSBD_NOTE_MIN_W, MSBD_NOTE_MIN_H), desk, YES), desk);
    f = DMStickyResizeClear(_notes.resizeStart, f, (int)g.view.tag, [self dm_noteOccupiedIn:host]);
    DMStickySetFrame(ed, f, "the editor resized");
    if (g.state != UIGestureRecognizerStateEnded && g.state != UIGestureRecognizerStateCancelled && g.state != UIGestureRecognizerStateFailed) return;
    _notes.resizing = NO;
    NSMutableDictionary *e = DMStickyEntry(ed.noteId);
    if (!e || !self.window) return;
    CGRect mine = [lay convertRect:[host convertRect:f toCoordinateSpace:scr] fromCoordinateSpace:(self.window.screen ?: [UIScreen mainScreen]).coordinateSpace];
    NSArray *c = [self dm_fractionFor:CGPointMake(CGRectGetMidX(mine), CGRectGetMidY(mine)) area:[self dm_area]];
    e[@"x"] = c[0]; e[@"y"] = c[1]; e[@"w"] = @(mine.size.width); e[@"h"] = @(mine.size.height);   // (the frame as shown: a rounded size moved a side, B72)
    DMStickyChanged(0.3);
    DMLog([NSString stringWithFormat:@"[notes] note %@ resized to %.0f x %.0f", MSBDStickyShortId(ed.noteId), mine.size.width, mine.size.height]);
    [_notes.pageLaidOut removeAllObjects]; [_notes dm_markPagesDirty]; [self dm_notePagesTick];   // (another page's: laid out again there)
    [self dm_placeAgain]; [self layoutIfNeeded];   // (its own place again, kept clear; the icons step aside)
}
// The top bar of the note being typed in, pulled (1.8.8.2 B78): the editor follows inside the free area, the typing, the caret and the keyboard stay;
// let go, the note's place is stored as a drop stores it (clear of the app icons, the centre's share, on top) and the editor goes to that place.
- (void)dm_noteMove:(UIPanGestureRecognizer *)g {
    DMNoteEditor *ed = _notes.editor;
    UIView *host = ed.superview;
    if (!ed || !host || g.view.superview != ed || !MSBDOneHand(g, &gNoteHand)) return;
    id<UICoordinateSpace> scr = (host.window.screen ?: [UIScreen mainScreen]).coordinateSpace;
    if (g.state == UIGestureRecognizerStateBegan) { _notes.resizeStart = ed.frame; _notes.resizing = YES; DM_FEATURE_MARK("sticky-note-move-typing"); }
    UIView *lay = [self dm_noteLayerOfEditor];   // (its page's layer, 1.8.8.2 F36)
    CGRect desk = [host convertRect:[lay convertRect:[self dm_area] toCoordinateSpace:(self.window.screen ?: [UIScreen mainScreen]).coordinateSpace] fromCoordinateSpace:scr];
    CGPoint d = [ed dm_smoothMove:g inView:host];
    CGRect f = MSBDStickyClampInside(CGRectOffset(_notes.resizeStart, d.x, d.y), desk);
    DMStickySetFrame(ed, f, "the editor moved by its bar");
    if (g.state != UIGestureRecognizerStateEnded && g.state != UIGestureRecognizerStateCancelled && g.state != UIGestureRecognizerStateFailed) return;
    _notes.resizing = NO;
    NSMutableDictionary *e = DMStickyEntry(ed.noteId);
    if (!e || !self.window) return;
    CGRect area = [self dm_area], mine = [lay convertRect:[host convertRect:f toCoordinateSpace:scr] fromCoordinateSpace:(self.window.screen ?: [UIScreen mainScreen]).coordinateSpace];
    NSArray<NSValue *> *occ = [self dm_occupiedIn:[self dm_noteListOfPage:[self dm_notePageOfLayer:lay]] into:lay];
    CGRect *r = malloc(sizeof(CGRect) * MAX(1, occ.count));
    for (NSUInteger k = 0; k < occ.count; k++) r[k] = occ[k].CGRectValue;
    CGRect anchor, placed = DMStickyPlaceFit(DMStickyAtItsSize(e, mine, area), area, r, (int)occ.count, &anchor, ed.noteId);
    free(r);
    NSArray *c = [self dm_fractionFor:CGPointMake(CGRectGetMidX(anchor), CGRectGetMidY(anchor)) area:area];   // (its own size's frame: the next layout gives the same)
    e[@"x"] = c[0]; e[@"y"] = c[1];
    [gNotes removeObjectIdenticalTo:e]; [gNotes addObject:e];   // (moved: on top)
    DMStickyChanged(0.3);
    DMLog([NSString stringWithFormat:@"[notes] note %@ moved by its bar while typed in, to %@ (first responder %d)", MSBDStickyShortId(ed.noteId), NSStringFromCGRect(placed), ed.textView.isFirstResponder]);
    [_notes.pageLaidOut removeAllObjects]; [_notes dm_markPagesDirty]; [self dm_notePagesTick];   // (another page's: laid out again there)
    [self dm_placeAgain]; [self layoutIfNeeded];   // (its own place again; the editor goes there, -dm_noteFit)
}
// The rects the note being typed in keeps clear of (its page's app icons, widgets and page dots: -dm_occupiedIn:into:, as the layout's), in another
// view's space (the typing window's).
- (NSArray<NSValue *> *)dm_noteOccupiedIn:(UIView *)host {
    NSMutableArray<NSValue *> *a = [NSMutableArray array];
    UIView *lay = [self dm_noteLayerOfEditor];
    if (!self.window || !host.window || !lay.window) return a;
    id<UICoordinateSpace> mine = (self.window.screen ?: [UIScreen mainScreen]).coordinateSpace, theirs = (host.window.screen ?: [UIScreen mainScreen]).coordinateSpace;
    for (NSValue *r in [self dm_occupiedIn:[self dm_noteListOfPage:[self dm_notePageOfLayer:lay]] into:lay]) [a addObject:[NSValue valueWithCGRect:[host convertRect:[lay convertRect:r.CGRectValue toCoordinateSpace:mine] fromCoordinateSpace:theirs]]];
    return a;
}
- (UIView *)dm_noteLayerOfEditor { DMNoteView *nv = _notes.views[_notes.editor.noteId ?: @""]; return nv.superview && nv.superview != self ? nv.superview : _notes.layer; }
- (BOOL)dm_noteGripAt:(CGPoint)sp {
    DMNoteEditor *ed = _notes.editor;
    if (!ed.window) return NO;
    id<UICoordinateSpace> scr = (ed.window.screen ?: [UIScreen mainScreen]).coordinateSpace;
    for (UIView *g in @[ed.gripL, ed.gripR]) if (!g.hidden && CGRectContainsPoint([g convertRect:g.bounds toCoordinateSpace:scr], sp)) return YES;
    return ed.movePan.enabled && CGRectContainsPoint([ed.band convertRect:ed.band.bounds toCoordinateSpace:scr], sp);   // (its bar: a move, 1.8.8.2 B78)
}
// Keys while a note is typed in (the desktop has them first, -dm_hasKeys): Esc ends; the Command editing keys are the note's own; Return and every
// other key go on to the text view (NO: SpringBoard's own handling types them). Nothing reaches an active Finder or TextEdit window.
- (BOOL)dm_noteKey:(UIKey *)key {
    UIKeyModifierFlags m = key.modifierFlags & (UIKeyModifierCommand | UIKeyModifierShift | UIKeyModifierAlternate | UIKeyModifierControl);
    if (_notes.nameField) {   // (its name being edited, 1.8.8.2 F37: Esc keeps the old one, back to the text; Return and the rest are the field's)
        if (key.keyCode == UIKeyboardHIDUsageKeyboardEscape && m == 0 && !MSBDComposing(_notes.nameField)) { [self dm_noteRenameEnd:NO refocus:YES]; return YES; }
        return NO;
    }
    DMNoteTextView *tv = _notes.editor.textView;
    if (key.keyCode == UIKeyboardHIDUsageKeyboardEscape && m == 0 && !MSBDComposing(tv)) { [self dm_noteEnd:@"Esc"]; return YES; }
    return tv.isFirstResponder && DMTextViewEditKey(tv, key, YES);
}
// A touch that begins anywhere but on the note being typed in (its window's views, the edit menu, our keyboard), our menu or a context menu ends it.
- (void)dm_noteTouchBegan:(UITouch *)t {
    if (!_notes.editor) return;
    UIView *v = t.view;
    if (gOverlay && v && [v isDescendantOfView:gOverlay]) return;
    if (DMAnyContextMenuVC(NULL)) return;
    UIScreen *screen = t.window.screen;
    CGPoint sp = t.window ? [t.window convertPoint:[t locationInView:nil] toCoordinateSpace:(screen ?: [UIScreen mainScreen]).coordinateSpace] : [t locationInView:nil];
    if (DMDesktopTypingTakes(sp, screen)) return;
    [self dm_noteEnd:@"a touch elsewhere"];
}
// Every tick: the typing ends when jiggle mode, Guided Access or the switch take the notes away, page 1 goes, another app comes to the front or
// another text field takes the typing; the typing window's level is checked again (a note is typed in for minutes, the check's item 11). A store
// not readable yet is tried again every 5 s.
- (void)dm_noteTick {
    if (!_notes) return;
    if (gDesktopNotesOn && gNotesRead && gNotesStatus == MSBDStickyUnread && !gNotesReading && CACurrentMediaTime() - gNotesTriedAt > 5.0) DMStickyLoad(nil);
    [self dm_notePagesTick];   // (1.8.8.2 F36: the layers of the other pages' notes)
    // (1.8.8.3: iPadOS's App Switcher up -- its transition event seen and a switcher showing --: the typing ends, a note's, its name's or a desktop
    //  name's, whichever way the switcher came; its event ends it as it comes, Desktop.h DMDesktopTypingSwitcherEvent. The typing window, kept just
    //  above the switcher's window, lay over the App Switcher's cards: never raised over them here)
    if (gEnvMode == 2 && [self dm_typingNow] && DMSwitcherVisible()) { [self dm_typingEnd:@"the App Switcher is up"]; return; }
    if (!_notes.editor) return;
    NSString *why = nil;
    if (_editing) why = @"jiggle mode or Guided Access";
    else if (!DMStickyShown()) why = @"Show Sticky Notes is off";
    else if (![self dm_notePageShowing:[self dm_notePageOfLayer:[self dm_noteLayerOfEditor]]]) why = @"its page no longer shows";   // (1.8.8.2 F36: page 1's, or another's)
    else if (![[DMActiveApp() bundleIdentifier] ?: @"" isEqualToString:_notes.editFront ?: @""]) why = @"another app came to the front";
    else if (DMSBTextInputTypingBut(gDesktopRenameWindow, nil)) why = @"another text field has the typing";
    if (why) { [self dm_noteEnd:why]; return; }
    UIWindow *w = gDesktopRenameWindow;
    CGFloat level = DMDesktopRenameLevel();
    if (w && fabs(w.windowLevel - level) > 0.01) { DMLog([NSString stringWithFormat:@"[notes] the typing window to level %.1f (was %.1f)", level, w.windowLevel]); w.windowLevel = level; }
}
- (void)dm_notePrefChanged {
    if (!_notes) return;
    if (!gDesktopNotesOn) [self dm_noteEnd:@"Show Sticky Notes is off"];
    else DMStickyLoad(nil);
    [self dm_noteStoreChanged];
}
// ---- held, then moved: the note follows the finger (a pointer at once), over the icons, and is let go clear of the app icons ----
- (BOOL)dm_noteTrackBegin:(UIView *)at at:(CGPoint)sp {
    DMNoteView *v = [at isKindOfClass:[DMNoteView class]] && _notes.views[((DMNoteView *)at).noteId ?: @""] == at && !at.hidden ? (DMNoteView *)at : nil;   // (one of ours, on any page: 1.8.8.2 F36)
    if (_notes) { _notes.track = v; _notes.trackBar = v && MSBDStickyOnBar(v.frame, [v.superview convertPoint:sp fromCoordinateSpace:(self.window.screen ?: [UIScreen mainScreen]).coordinateSpace]); }
    return v != nil;
}
// How long a finger is held on the note followed before a move drags it (-dm_event:, and the Dock's swipe down by the same rule): 0 on its top bar,
// 0.2 s elsewhere (1.8.8.2 B78; an icon 0.3 s, the empty desktop 0.35 s, Desktop.h DMDesktopHoldToTake).
- (double)dm_noteHoldToMove { return MSBDStickyHoldToMove(_notes.trackBar); }
// A press on a note's top bar that moves (before its drag distance): the note's from here -- every other gesture on its touch lets go, the page's
// scroll too, so a swipe that starts on the bar never turns the page; it drags once past the drag distance.
- (void)dm_noteBarFirstMove:(UITouch *)t {
    if (![self dm_noteTracked] || !_notes.trackBar || _trackOwner != MSBDTouchUndecided || _trackSecondary || !t) return;
    _trackOwner = MSBDTouchDesktop;
    [self dm_noteTakeTouch:t];
    DM_FEATURE_MARK("sticky-note-bar-press");
    DMLog([NSString stringWithFormat:@"[notes] a %@ on note %@'s bar moved: the note's, not the page's", _trackPointer ? @"pointer" : @"finger", MSBDStickyShortId(_notes.track.noteId)]);
}
// A press that is the note's (or the desktop's: a pointer's press, Desktop.h -dm_pointerPressTake:): every other gesture on its touch lets go (the
// Home Screen's own long press among them) and the page's scroll too.
- (void)dm_noteTakeTouch:(UITouch *)t {
    for (UIGestureRecognizer *o in [t.gestureRecognizers copy]) if (![o.name hasPrefix:@"dm."] && o.enabled) { o.enabled = NO; o.enabled = YES; }
    for (UIView *v = self.superview; v; v = v.superview) if ([v isKindOfClass:[UIScrollView class]]) { UIPanGestureRecognizer *pan = ((UIScrollView *)v).panGestureRecognizer; pan.enabled = NO; pan.enabled = YES; }
}
// A finger held still on a note's paper: at 0.2 s the note lifts (the dragged shadow), so the finger sees a move will drag it; back when the press
// ends without a drag (the drop puts the look back after one).
- (void)dm_noteHoldCueFor:(UITouch *)t {
    if (!_notes.track || _notes.trackBar || _trackPointer || !t) return;
    __weak DMDesktop *ws = self; __weak UITouch *wt = t; CFTimeInterval at = _trackAt;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(MSBD_NOTE_HOLD_TO_MOVE * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [ws dm_noteCueCheck:wt since:at]; });
}
- (void)dm_noteCueCheck:(UITouch *)t since:(CFTimeInterval)at {
    BOOL on = t && t == _track && _trackAt == at && t.phase != UITouchPhaseEnded && t.phase != UITouchPhaseCancelled;
    __weak DMDesktop *ws = self; __weak UITouch *wt = t;
    void (^again)(void) = ^{ dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.05 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [ws dm_noteCueCheck:wt since:at]; }); };
    DMNoteView *c = _notes.cued;
    if (c) {
        if (c == _notes.dragging) { _notes.cued = nil; return; }   // (it went on into a drag: the drop puts the look back)
        if (on) { again(); return; }
        _notes.cued = nil; DMStickyLiftLook(c, NO);
        return;
    }
    DMNoteView *v = _notes.track;
    if (!on || !v || !v.window || v.hidden || _trackMode || _lifted || hypot(_trackLast.x - _trackDown.x, _trackLast.y - _trackDown.y) > 10.0) return;
    _notes.cued = v; DMStickyLiftLook(v, YES);
    DM_FEATURE_MARK("sticky-note-hold-cue");
    again();
}
- (BOOL)dm_noteTracked { return _notes.track != nil && _trackView == nil; }
- (BOOL)dm_noteLiftAt:(CGPoint)sp {
    DMNoteView *v = _notes.track;
    if (!v || !v.window || v.hidden || !DMStickyShown()) return NO;
    DM_FEATURE_MARK("sticky-note-drag");
    if (_sel.count) [self dm_select:@[]];
    UIView *from = v.superview;   // (its page's layer: page 1's in the desktop, another page's in its list, 1.8.8.2 F36)
    CGPoint p = [from convertPoint:sp fromCoordinateSpace:(self.window.screen ?: [UIScreen mainScreen]).coordinateSpace];
    _notes.grab = CGPointMake(p.x - v.frame.origin.x, p.y - v.frame.origin.y);
    _notes.liftAt = sp; _notes.liftBefore = _track ? CGPointMake(sp.x - _trackDown.x, sp.y - _trackDown.y) : CGPointZero; _notes.liftCaught = _track ? 0.0 : 1.0; _notes.liftDropping = NO;
    _notes.dragging = v; _notes.dragFrom = from; _notes.edgeSide = 0; _notes.edgeTurns = 0; _notes.turnedTo = -1;
    if (from == _notes.layer) [self addSubview:v]; else [from bringSubviewToFront:v];   // (over the icons while it is dragged)
    if (_notes.cued == v) _notes.cued = nil; else DMStickyLiftLook(v, YES);
    DMLog([NSString stringWithFormat:@"[notes] note %@ lifted (%@)", MSBDStickyShortId(v.noteId), _trackPointer ? @"a pointer drag" : @"a finger held and moved"]);
    return YES;
}
- (void)dm_noteDragTo:(CGPoint)sp {
    DMNoteView *v = _notes.dragging;
    if (!v) return;
    id<UICoordinateSpace> scr = (self.window.screen ?: [UIScreen mainScreen]).coordinateSpace;
    DMNoteView *rd = _notes.rider;
    UIView *in = rd ? rd.superview : v.superview;   // (a page turned: its picture in our menu window, screen space)
    if (!in) return;
    double sx = sp.x, sy = sp.y, lc = _notes.liftCaught;
    MSBDSmoothLiftPoint(sp.x, sp.y, _notes.liftAt.x, _notes.liftAt.y, _notes.liftBefore.x, _notes.liftBefore.y, &lc, _notes.liftDropping, &sx, &sy);
    _notes.liftCaught = lc;
    CGPoint p = [in convertPoint:CGPointMake(sx, sy) fromCoordinateSpace:scr];
    CGRect f = (rd ?: v).frame; f.origin = CGPointMake(p.x - _notes.grab.x, p.y - _notes.grab.y);
    // (a page at rest covers the screen, so the free area in a page's space is the area on the screen: the rider is kept to it as the note is)
    CGRect area = rd ? [in convertRect:[self dm_area] fromCoordinateSpace:scr] : [self dm_area];
    DMStickySetFrame(rd ?: v, MSBDStickyClampInside(f, area), "a dragged note");
    [self dm_noteEdgeAt:sp];
}
// ---- to another page (1.8.8.2 F36): the finger kept at the screen's side turns the page; from the first turn the note rides in our menu window ----
- (void)dm_noteEdgeAt:(CGPoint)sp {
    int side = 0;
    if (_notes.pageIds.count >= 2 && _notes.dragging && !_editing) {
        CGRect ab = [self dm_area];   // (as on the screen: a page at rest covers it)
        side = MSBDStickyEdgeSide(sp.x, (self.window.screen ?: [UIScreen mainScreen]).bounds.size.width, CGRectGetMinX(ab), CGRectGetMaxX(ab));
    }
    if (side != _notes.edgeSide) { _notes.edgeSide = side; _notes.edgeSince = CACurrentMediaTime(); _notes.edgeTurns = 0; }
    if (!side || _notes.edgeTicking) return;
    _notes.edgeTicking = YES;
    __weak DMDesktop *ws = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [ws dm_noteEdgeTick]; });
}
- (void)dm_noteEdgeTick {
    _notes.edgeTicking = NO;
    if (!_notes.dragging || !_notes.edgeSide || _editing) return;
    if (MSBDStickyEdgeTurnDue(CACurrentMediaTime() - _notes.edgeSince, _notes.edgeTurns)) {
        id rfc = DMStickyRootFolder();
        UIView *scroll = _list.superview;
        long first = DMStickyFolderIndex(rfc, @"firstIconPageIndex"), last = DMStickyFolderIndex(rfc, @"lastIconPageIndex"), cur = DMStickyFolderIndex(rfc, @"currentPageIndex");
        long to = rfc ? MSBDStickyTurnTarget(cur, _notes.edgeSide, scroll.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft, first, last) : -1;
        _notes.edgeSince = CACurrentMediaTime();
        if (to >= 0 && [self dm_noteRide]) {
            _notes.edgeTurns++;
            DM_FEATURE_MARK("sticky-note-page-turn");
            DMLog([NSString stringWithFormat:@"[notes] note %@ held at the screen's %@ side: Home Screen page %ld to %ld", MSBDStickyShortId(_notes.dragging.noteId), _notes.edgeSide < 0 ? @"left" : @"right", cur - first + 1, to - first + 1]);
            DMStickyTurnTo(rfc, to);
            _notes.turnedTo = to - first;   // (the page it lands on if let go now, whatever iPadOS's index says mid slide: MSBDStickyDropPage)
        }
    }
    _notes.edgeTicking = YES;
    __weak DMDesktop *ws = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [ws dm_noteEdgeTick]; });
}
// The dragged note's picture into our menu window (screen space, over the pages as they slide), the note itself hidden in its layer until let go.
- (BOOL)dm_noteRide {
    if (_notes.rider) return YES;
    DMNoteView *v = _notes.dragging;
    NSMutableDictionary *e = DMStickyEntry(v.noteId);
    UIView *host = DMMenuHost();
    if (!v || !e || !host || !v.superview) return NO;
    id<UICoordinateSpace> scr = (self.window.screen ?: [UIScreen mainScreen]).coordinateSpace;
    DMNoteView *rd = [[DMNoteView alloc] initWithFrame:DMStickyFrame([host convertRect:[v.superview convertRect:v.frame toCoordinateSpace:scr] fromCoordinateSpace:scr], "a dragged note's picture")];
    rd.colorIndex = v.colorIndex; [rd dm_setBody:e[@"text"]]; [rd dm_setName:MSBDStickyNameShown(e[@"name"], e[@"text"])];
    rd.userInteractionEnabled = NO; rd.isAccessibilityElement = NO;
    DMStickyLiftLook(rd, YES);
    [host addSubview:rd];
    _notes.rider = rd; v.hidden = YES;
    return YES;
}
- (void)dm_noteDropAt:(CGPoint)sp {
    DMNoteView *v = _notes.dragging;
    _notes.track = nil;
    if (!v) return;
    _notes.liftDropping = YES;
    [self dm_noteDragTo:sp];
    _notes.liftDropping = NO;
    _notes.dragging = nil; _notes.edgeSide = 0;
    id<UICoordinateSpace> scr = (self.window.screen ?: [UIScreen mainScreen]).coordinateSpace;
    // (the page it lands on: once a page turned, the page the last turn went to, the one shown when the slide ends -- also let go mid slide,
    //  where iPadOS's own index still answers the page being left (seen on iPadOS 17.5.1); else the one it came from -- 1.8.8.2 F36)
    DMNoteView *rd = _notes.rider; _notes.rider = nil;
    UIView *from = _notes.dragFrom ?: _notes.layer; _notes.dragFrom = nil;
    long turnedTo = _notes.turnedTo; _notes.turnedTo = -1;
    NSUInteger page = rd ? MSBDStickyDropPage(turnedTo, [self dm_notePageNow], _notes.pageLists.count) : [self dm_notePageOfLayer:from];
    UIView *layer = rd ? [self dm_noteLayerFor:page make:YES] : from;
    CGRect area = [self dm_area], start = v.frame;
    if (rd) {   // (where the finger has its picture on the screen, on the page as it is at rest -- mid slide its layer is not where it will be)
        CGRect sf = rd.superview ? [rd.superview convertRect:rd.frame toCoordinateSpace:scr] : v.frame;
        CGRect pb = [layer convertRect:layer.bounds toCoordinateSpace:scr];
        start = CGRectOffset([layer convertRect:sf fromCoordinateSpace:scr], CGRectGetMinX(pb), CGRectGetMinY(pb));
        [rd removeFromSuperview]; v.hidden = NO;
    }
    NSArray<NSValue *> *occ = layer == _notes.layer ? [self dm_occupied] : [self dm_occupiedIn:[self dm_noteListOfPage:page] into:layer];
    CGRect *r = malloc(sizeof(CGRect) * MAX(1, occ.count));
    for (NSUInteger k = 0; k < occ.count; k++) r[k] = occ[k].CGRectValue;
    NSMutableDictionary *e = DMStickyEntry(v.noteId);
    CGRect anchor, f = DMStickyPlaceFit(DMStickyAtItsSize(e, start, area), area, r, (int)occ.count, &anchor, v.noteId);
    free(r);
    if (e) {
        NSArray *c = [self dm_fractionFor:CGPointMake(CGRectGetMidX(anchor), CGRectGetMidY(anchor)) area:area];   // (its own size's frame: the next layout gives the same)
        e[@"x"] = c[0]; e[@"y"] = c[1];
        NSString *key = page > 0 && page < _notes.pageIds.count ? MSBDStickyPageKey(_notes.pageIds[page]) : nil;   // (page 1: no key)
        if (key) e[@"page"] = key; else [e removeObjectForKey:@"page"];
        [gNotes removeObjectIdenticalTo:e]; [gNotes addObject:e];   // (moved: on top)
        DMStickyChanged(0.3);
    }
    [layer addSubview:v];   // (back under the icons, on its page)
    DMStickySetFrame(v, start, "a note let go");
    DMStickyLiftLook(v, NO);
    [UIView animateWithDuration:0.2 animations:^{ DMStickySetFrame(v, f, "a note let go, placed"); }];
    DMLog([NSString stringWithFormat:@"[notes] note %@ let go at %@ on Home Screen page %lu", MSBDStickyShortId(v.noteId), NSStringFromCGRect(f), (unsigned long)page + 1]);
    [_notes.pageLaidOut removeAllObjects];
    [_notes dm_markPagesDirty];
    [self dm_placeAgain];   // (the icons step aside, keeping their places)
}
// ---- its menu: Color, Move to Trash (a finger held still, a click held, a right click) ----
- (UIMenu *)dm_noteMenuFor:(DMNoteView *)v {
    NSMutableDictionary *e = DMStickyEntry(v.noteId);
    if (!e) return nil;
    __weak DMDesktop *ws = self; NSString *noteId = v.noteId;
    NSMutableArray *colors = [NSMutableArray array];
    int now = MSBDStickyColorIndex(e[@"color"]);
    for (int i = 0; i < MSBD_NOTE_COLORS; i++) {
        UIAction *a = [UIAction actionWithTitle:MSBDStickyColorShown(i) image:nil identifier:nil handler:^(UIAction *x) { [ws dm_noteSetColor:i of:noteId]; }];
        if (i == now) a.state = UIMenuElementStateOn;
        [colors addObject:a];
    }
    UIMenu *color = [UIMenu menuWithTitle:@"Color" image:[UIImage systemImageNamed:@"paintpalette"] identifier:nil options:0 children:colors];
    UIAction *rename = [UIAction actionWithTitle:@"Rename" image:[UIImage systemImageNamed:@"pencil"] identifier:kMSBDRowNoteRename handler:^(UIAction *x) { [ws dm_noteRename:noteId]; }];   // (1.8.8.2 F37)
    if (!DMStickyCanType()) rename.attributes = UIMenuElementAttributesDisabled;
    NSMutableArray *first = [NSMutableArray arrayWithObjects:color, rename, nil];
    [self dm_noteReadPages];
    if (_notes.pageIds.count >= 2) {   // (Move to Page, 1.8.8.2 F36: the Home Screen's pages, its own ticked; there with no drag)
        NSMutableArray *pages = [NSMutableArray array]; NSUInteger here = [self dm_notePageOf:e];
        for (NSUInteger i = 0; i < _notes.pageIds.count; i++) {
            UIAction *a = [UIAction actionWithTitle:[NSString stringWithFormat:@"Page %lu", (unsigned long)i + 1] image:nil identifier:nil handler:^(UIAction *x) { [ws dm_noteToPage:i of:noteId]; }];
            if (i == here) a.state = UIMenuElementStateOn;
            [pages addObject:a];
        }
        [first addObject:[UIMenu menuWithTitle:@"Move to Page" image:[UIImage systemImageNamed:@"rectangle.on.rectangle"] identifier:nil options:0 children:pages]];
    }
    UIAction *trash = [UIAction actionWithTitle:@"Move to Trash" image:[UIImage systemImageNamed:@"trash"] identifier:nil handler:^(UIAction *x) { [ws dm_noteTrash:noteId]; }];
    trash.attributes = UIMenuElementAttributesDestructive;
    return [UIMenu menuWithTitle:@"" children:@[[UIMenu menuWithTitle:@"" image:nil identifier:nil options:UIMenuOptionsDisplayInline children:first],
                                                [UIMenu menuWithTitle:@"" image:nil identifier:nil options:UIMenuOptionsDisplayInline children:@[trash]]]];
}
- (BOOL)dm_noteHoldMenuFor:(UITouch *)t {
    DMNoteView *v = [self dm_noteTracked] ? _notes.track : nil;
    if (!v) return NO;
    if (!v.window || v.hidden) return YES;
    UIMenu *menu = [self dm_noteMenuFor:v];
    UIView *host = DMMenuHost();
    if (!menu || !host) return YES;
    if (_sel.count) [self dm_select:@[]];
    for (UIGestureRecognizer *o in [t.gestureRecognizers copy]) if (![o.name hasPrefix:@"dm."] && o.enabled) { o.enabled = NO; o.enabled = YES; }   // (the press is ours now)
    _holdMenu = YES;
    DM_FEATURE_MARK("sticky-note-menu");
    DMLog([NSString stringWithFormat:@"[notes] %@ held still on note %@: its menu over the windows", _trackPointer ? @"a click" : @"a finger", MSBDStickyShortId(v.noteId)]);
    DMFinderShowMenuIn(host, menu, _trackDown);
    return YES;
}
- (BOOL)dm_noteOwnsMenu:(UIContextMenuInteraction *)i { return [i.view isKindOfClass:[DMNoteView class]]; }
// ---- its name (1.8.8.2 F37): edited in a field over its bar, inside its typing (begun first for an idle note) ----
- (void)dm_noteRename:(NSString *)noteId {
    NSMutableDictionary *e = DMStickyEntry(noteId);
    if (!e || _editing || !DMStickyShown()) return;
    if (![_notes.editor.noteId isEqualToString:noteId]) { DMNoteView *v = _notes.views[noteId]; if (!v) return; [self dm_noteBegin:v at:CGPointMake(NAN, NAN)]; }
    DMNoteEditor *ed = _notes.editor;
    if (!ed || ![ed.noteId isEqualToString:noteId] || _notes.nameField) return;
    DM_FEATURE_MARK("sticky-note-rename");
    // (the editor laid out first, so its bar has its frame: an idle note's editor was made a moment ago, in -dm_noteBegin:, and its bar's bounds were
    //  still zero -- a field made from them had an infinite origin, and the on-screen keyboard's selection grabbers over it a NaN position)
    [ed layoutIfNeeded];
    DMNoteNameField *tf = [[DMNoteNameField alloc] initWithFrame:DMStickyFrame(MSBDStickyNameFieldRect(ed.band.bounds), "the name field made")];   // (the bar lays it out from then on)
    tf.font = DMStickyNameFont(); tf.textAlignment = NSTextAlignmentCenter; tf.textColor = DMStickyInk(); tf.tintColor = DMStickyInk();
    tf.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.6]; tf.layer.cornerRadius = 4.0; tf.borderStyle = UITextBorderStyleNone;
    tf.returnKeyType = UIReturnKeyDone; tf.keyboardAppearance = UIKeyboardAppearanceLight;
    tf.text = MSBDStickyNameShown(e[@"name"], ed.textView.text ?: e[@"text"]);
    tf.delegate = _notes;
    _notes.nameField = tf;
    ed.band.nameHidden = YES;
    ed.band.field = tf; [ed.band addSubview:tf];
    [tf becomeFirstResponder];
    [tf selectAll:nil];
    DMLog([NSString stringWithFormat:@"[notes] note %@: its name is edited in its bar (%lu characters, first responder %d)", MSBDStickyShortId(noteId), (unsigned long)tf.text.length, tf.isFirstResponder]);
}
// keep: the name typed is the note's own (empty: back to the default); not: as it was. refocus: the note's text has the typing again.
- (void)dm_noteRenameEnd:(BOOL)keep refocus:(BOOL)refocus {
    DMNoteNameField *tf = _notes.nameField;
    if (!tf) return;
    _notes.nameField = nil; tf.delegate = nil;
    DMNoteEditor *ed = _notes.editor;
    NSMutableDictionary *e = DMStickyEntry(ed.noteId);
    if (keep && e) {
        NSString *typed = MSBDStickyNameClean(tf.text), *own = MSBDStickyNameClean(e[@"name"]), *text = ed.textView.text ?: e[@"text"];
        NSString *now = !typed ? nil : [typed isEqualToString:MSBDStickyNameShown(own, text)] ? own : typed;   // (unchanged: as it was; empty: the default)
        if (!(now == own || [now isEqualToString:own])) {
            if (now) e[@"name"] = now; else [e removeObjectForKey:@"name"];
            DMStickyChanged(0.3);
            NSUInteger len = MSBDStickyNameShown(now, text).length;
            DMLog([NSString stringWithFormat:@"[notes] note %@ %@ (%lu characters)", MSBDStickyShortId(ed.noteId), now ? @"renamed" : @"named after its text again", (unsigned long)len]);
        }
    }
    if (tf.isFirstResponder) [tf resignFirstResponder];
    [tf removeFromSuperview]; if (ed.band.field == tf) ed.band.field = nil;
    if (ed) { [ed.band dm_setName:MSBDStickyNameShown(e[@"name"], ed.textView.text ?: e[@"text"])]; ed.band.nameHidden = NO; }
    if (refocus && ed.superview && !ed.textView.isFirstResponder) [ed.textView becomeFirstResponder];
    if (ed) [self dm_noteFit];
}
// A tap on the bar of the note being typed in: the second one soon after the first edits its name.
- (void)dm_noteBarTap:(UITapGestureRecognizer *)g {
    DMNoteEditor *ed = _notes.editor;
    if (!ed || g.view != ed.band || _notes.nameField) return;
    CFTimeInterval now = CACurrentMediaTime();
    BOOL twice = MSBDStickyBarTwice(_notes.barTapId, ed.noteId, now - _notes.barTapAt);
    _notes.barTapId = twice ? nil : ed.noteId; _notes.barTapAt = now;
    if (twice) [self dm_noteRename:ed.noteId];
}
// A tap (or click) on an idle note's bar (1.8.8.2): the second one soon after the first edits its name (Rename's path: its typing begins with the
// field up); the first does not begin the typing at once (with the on-screen keyboard the note is lifted and its bar's taps are off, so a second tap
// never reached a bar): when the double tap's time is over, it begins as a bar tap's did (the caret at the end), unless something came between
// (StickyNotes.h MSBDStickyBarOnceTypes).
- (void)dm_noteIdleBarTap:(DMNoteView *)v {
    CFTimeInterval now = CACurrentMediaTime();
    if (MSBDStickyBarTwice(_notes.barTapId, v.noteId, now - _notes.barTapAt)) {
        _notes.barTapId = nil;
        DMLog([NSString stringWithFormat:@"[notes] note %@: its bar tapped twice: its name is edited", MSBDStickyShortId(v.noteId)]);
        [self dm_noteRename:v.noteId];
        return;
    }
    _notes.barTapId = v.noteId; _notes.barTapAt = now;
    NSString *noteId = v.noteId, *front = [DMActiveApp() bundleIdentifier] ?: @"";
    __weak DMDesktop *ws = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(MSBD_NOTE_BAR_TWICE * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [ws dm_noteBarOnce:noteId at:now front:front]; });
}
- (void)dm_noteBarOnce:(NSString *)noteId at:(CFTimeInterval)at front:(NSString *)front {
    BOOL mine = _notes.barTapAt == at && [_notes.barTapId isEqualToString:noteId];
    if (mine) _notes.barTapId = nil;
    if (!MSBDStickyBarOnceTypes(mine, _touchBeganAt > at, [[DMActiveApp() bundleIdentifier] ?: @"" isEqualToString:front], _notes.editor != nil)) {
        if (mine) DMLog([NSString stringWithFormat:@"[notes] note %@: its bar tapped once, then something else came: not typed in", MSBDStickyShortId(noteId)]);
        return;
    }
    DMNoteView *v = _notes.views[noteId ?: @""];
    if (v) [self dm_noteBegin:v at:CGPointMake(NAN, NAN)];
}
// A note's own menu interaction (a pointer's right click): our menu over the windows, as an icon's (-contextMenuInteraction:...); UIKit's never.
- (UIContextMenuConfiguration *)dm_noteConfigFor:(UIContextMenuInteraction *)i at:(CGPoint)loc {
    DMNoteView *v = (DMNoteView *)i.view;
    if (!(_trackSecondary && _trackPointer && _track && CACurrentMediaTime() - _trackAt < 1.0) || _ownMenuAt == _trackAt || !v.window || v.hidden) return nil;
    _trackSecondary = NO; _ownMenuAt = _trackAt;
    CGPoint sp = [i.view convertPoint:loc toCoordinateSpace:(self.window.screen ?: [UIScreen mainScreen]).coordinateSpace];
    CFTimeInterval press = _trackAt; __weak DMDesktop *ws = self; __weak DMNoteView *wv = v;
    dispatch_async(dispatch_get_main_queue(), ^{   // (after UIKit is done with this press; not for one gone on into a drag meanwhile)
        DMDesktop *s = ws; DMNoteView *x = wv;
        if (!s || !x || s->_trackAt != press || s->_trackMode || s->_lifted || s->_band) return;
        UIMenu *menu = [s dm_noteMenuFor:x];
        UIView *host = DMMenuHost();
        if (!menu || !host) return;
        DM_FEATURE_MARK("sticky-note-menu");
        DMLog([NSString stringWithFormat:@"[notes] secondary click on note %@: its menu over the windows", MSBDStickyShortId(x.noteId)]);
        DMFinderShowMenuIn(host, menu, sp);
    });
    return nil;
}
// Move to Page (1.8.8.2 F36): the note goes to that page at the same spot (every page is the screen's size), or the nearest free place there, and
// the Home Screen turns to that page with it (KT 22 Nov), the edge drag's turn: the root folder's own checked call, MSBDStickyPageTurnIndex's page.
- (void)dm_noteToPage:(NSUInteger)page of:(NSString *)noteId {
    NSMutableDictionary *e = DMStickyEntry(noteId); DMNoteView *v = _notes.views[noteId ?: @""];
    [self dm_noteReadPages];
    if (!e || !v || v == _notes.dragging || page >= _notes.pageIds.count || page == [self dm_notePageOf:e]) return;
    if ([_notes.editor.noteId isEqualToString:noteId]) [self dm_noteEnd:@"Move to Page"];
    UIView *layer = [self dm_noteLayerFor:page make:YES];
    CGRect area = [self dm_area];
    NSArray<NSValue *> *occ = layer == _notes.layer ? [self dm_occupied] : [self dm_occupiedIn:[self dm_noteListOfPage:page] into:layer];
    CGRect *r = malloc(sizeof(CGRect) * MAX(1, occ.count));
    for (NSUInteger k = 0; k < occ.count; k++) r[k] = occ[k].CGRectValue;
    CGRect anchor, f = DMStickyPlaceFit(DMStickyAtItsSize(e, v.frame, area), area, r, (int)occ.count, &anchor, noteId);
    free(r);
    DM_FEATURE_MARK("sticky-note-move-to-page");
    NSArray *c = [self dm_fractionFor:CGPointMake(CGRectGetMidX(anchor), CGRectGetMidY(anchor)) area:area];   // (its own size's frame: the next layout gives the same)
    e[@"x"] = c[0]; e[@"y"] = c[1];
    NSString *key = page > 0 ? MSBDStickyPageKey(_notes.pageIds[page]) : nil;
    if (key) e[@"page"] = key; else [e removeObjectForKey:@"page"];
    [gNotes removeObjectIdenticalTo:e]; [gNotes addObject:e];   // (on top there)
    DMStickyChanged(0.3);
    [layer addSubview:v]; DMStickySetFrame(v, f, "a note moved to a page");
    DMLog([NSString stringWithFormat:@"[notes] note %@ moved to Home Screen page %lu (Move to Page) at %@", MSBDStickyShortId(noteId), (unsigned long)page + 1, NSStringFromCGRect(f)]);
    [_notes.pageLaidOut removeAllObjects];
    [_notes dm_markPagesDirty];
    [self dm_notePagesTick];
    [self dm_placeAgain];
    [self dm_noteShowPage:page];
}
// The Home Screen turned to one of the pages read (Move to Page): the root folder's own -setCurrentPageIndex:animated:, never in jiggle mode.
- (void)dm_noteShowPage:(NSUInteger)page {
    id rfc = _editing ? nil : DMStickyRootFolder();
    long first = DMStickyFolderIndex(rfc, @"firstIconPageIndex"), last = DMStickyFolderIndex(rfc, @"lastIconPageIndex"), cur = DMStickyFolderIndex(rfc, @"currentPageIndex");
    long to = rfc ? MSBDStickyPageTurnIndex((long)page, (long)_notes.pageLists.count, first, last) : -1;
    if (to < 0 || to == cur) { if (rfc && to < 0) DMLog([NSString stringWithFormat:@"[notes] Move to Page: the Home Screen not turned (the folder's pages %ld to %ld, %lu read)", first, last, (unsigned long)_notes.pageLists.count]); return; }
    DMLog([NSString stringWithFormat:@"[notes] Move to Page: Home Screen page %ld to %ld", cur - first + 1, to - first + 1]);
    DMStickyTurnTo(rfc, to);
}
- (void)dm_noteSetColor:(int)i of:(NSString *)noteId {
    NSMutableDictionary *e = DMStickyEntry(noteId);
    if (!e || [e[@"color"] isEqualToString:MSBDStickyColorName(i)]) return;
    DM_FEATURE_MARK("sticky-note-color");
    e[@"color"] = MSBDStickyColorName(i);
    DMStickyChanged(0.3);
    DMLog([NSString stringWithFormat:@"[notes] note %@ is %@ now", MSBDStickyShortId(noteId), MSBDStickyColorName(i)]);
    [self dm_noteStoreChanged];
}
// Move to Trash: an empty note just goes; one with text becomes "<its name>.txt" in Finder's Trash (DMStickyTrash, 1.8.8.2 F37) with Put Back and Undo.
- (void)dm_noteTrash:(NSString *)noteId {
    if ([_notes.editor.noteId isEqualToString:noteId]) [self dm_noteEnd:@"Move to Trash"];
    NSMutableDictionary *e = DMStickyEntry(noteId);
    if (!e) return;
    DM_FEATURE_MARK("sticky-note-trash");
    if (![e[@"text"] length]) {
        [gNotes removeObjectIdenticalTo:e];
        DMStickyChanged(0);
        DMLog([NSString stringWithFormat:@"[notes] note %@ went (empty: no Trash file)", MSBDStickyShortId(noteId)]);
        [self dm_noteStoreChanged];
        return;
    }
    DMStickyTrash(e);
}
- (NSString *)dm_noteDiag { return _notes ? [NSString stringWithFormat:@"; notes %lu, store %@, editing %d, switch %d, pages %@ (layers %lu, turn %d)", (unsigned long)gNotes.count, gNotesRead ? MSBDStickyStatusName(gNotesStatus) : @"not read", _notes.editor != nil, gDesktopNotesOn,
                                                     _notes.pageIds ? [NSString stringWithFormat:@"%lu", (unsigned long)_notes.pageIds.count] : @"off", (unsigned long)_notes.pageLayers.count, DMStickyRootFolder() != nil] : @""; }
#if DEBUG
// desk_note:<what>[,<args>] (debug builds only, through desk_): the notes' state and actions for the device rows. Text is printed only for notes whose
// text starts with MSB-TEST, and typed only when it does.
- (void)dm_noteDebug:(NSString *)arg {
    NSArray<NSString *> *q = [arg componentsSeparatedByString:@","];
    NSString *what = q.firstObject ?: @"state";
    NSMutableDictionary *(^byShort)(NSString *) = ^NSMutableDictionary *(NSString *s) { for (NSMutableDictionary *e in gNotes) if ([MSBDStickyShortId(e[@"id"]) isEqualToString:s]) return e; return nil; };
    id<UICoordinateSpace> scr = (self.window.screen ?: [UIScreen mainScreen]).coordinateSpace;
    if ([what isEqualToString:@"state"]) {
        DMLog([NSString stringWithFormat:@"[notes] test state: switch %d, store %@, %lu notes (%lu kept), editing %@, typing window %@ level %.1f key %d, keyboard %@, can type %d",
               gDesktopNotesOn, gNotesRead ? MSBDStickyStatusName(gNotesStatus) : @"not read", (unsigned long)gNotes.count, (unsigned long)gNotesKept.count,
               _notes.editor ? MSBDStickyShortId(_notes.editor.noteId) : @"-", gDesktopRenameWindow ? NSStringFromClass([gDesktopRenameWindow class]) : @"none", gDesktopRenameWindow.windowLevel,
               gDesktopRenameWindow.isKeyWindow, NSStringFromCGRect(gOwnKeyboardFrame), DMStickyCanType()]);
        for (NSDictionary *e in gNotes) {
            DMNoteView *v = _notes.views[e[@"id"]]; NSString *t = e[@"text"];
            NSString *nm = MSBDStickyNameShown(e[@"name"], t);
            DMLog([NSString stringWithFormat:@"[notes] test note %@ %@ at %@ (screen %@) stored %@x%@ at %.3f,%.3f, %lu characters%@%@%@", MSBDStickyShortId(e[@"id"]), e[@"color"],
                   v ? NSStringFromCGRect(v.frame) : @"-", v.window ? NSStringFromCGRect([v convertRect:v.bounds toCoordinateSpace:scr]) : @"-", e[@"w"], e[@"h"], [e[@"x"] doubleValue], [e[@"y"] doubleValue],
                   (unsigned long)t.length, v.hidden ? @", hidden" : @"", e[@"name"] ? @", own name" : @"",
                   [t hasPrefix:@"MSB-TEST"] && ([nm hasPrefix:@"MSB-TEST"] || [nm isEqualToString:MSBD_NOTE_DEFAULT_NAME]) ? [NSString stringWithFormat:@", name \"%@\", text %@", nm, t] : @""]);
        }
        if (_notes.editor) { DMNoteEditor *ed = _notes.editor;
            DMLog([NSString stringWithFormat:@"[notes] test editor %@ at %@ (screen %@), first responder %d, grips %d %d, inset %.1f, %lu characters", MSBDStickyShortId(ed.noteId), NSStringFromCGRect(ed.frame),
                   NSStringFromCGRect([ed convertRect:ed.bounds toCoordinateSpace:scr]), ed.textView.isFirstResponder, !ed.gripL.hidden, !ed.gripR.hidden, ed.textView.contentInset.bottom, (unsigned long)ed.textView.text.length]); }
    }
    else if ([what isEqualToString:@"new"]) [self dm_noteNewAt:q.count == 3 ? CGPointMake(q[1].doubleValue, q[2].doubleValue) : [self dm_screen:CGPointMake(CGRectGetMidX(self.bounds), CGRectGetMidY(self.bounds))]];
    else if ([what isEqualToString:@"begin"] && q.count == 2) { NSMutableDictionary *e = byShort(q[1]); DMNoteView *v = e ? _notes.views[e[@"id"]] : nil; if (v) [self dm_noteBegin:v at:CGPointMake(NAN, NAN)]; }
    else if ([what isEqualToString:@"type"] && q.count >= 2) { NSString *t = [[q subarrayWithRange:NSMakeRange(1, q.count - 1)] componentsJoinedByString:@","];
        if ([t hasPrefix:@"MSB-TEST"] && _notes.editor.textView) [_notes.editor.textView insertText:t]; else DMLog(@"[notes] test: type only MSB-TEST text, into a note being typed in"); }
    else if ([what isEqualToString:@"end"]) [self dm_noteEnd:@"desk_note:end"];
    else if ([what isEqualToString:@"color"] && q.count == 3) { NSMutableDictionary *e = byShort(q[1]); if (e) [self dm_noteSetColor:MSBDStickyColorIndex(q[2]) of:e[@"id"]]; }
    else if ([what isEqualToString:@"trash"] && q.count == 2) { NSMutableDictionary *e = byShort(q[1]); if (e) [self dm_noteTrash:e[@"id"]]; }
    else if ([what isEqualToString:@"move"] && q.count == 4) { NSMutableDictionary *e = byShort(q[1]); DMNoteView *v = e ? _notes.views[e[@"id"]] : nil;   // move,<id>,<x>,<y>: as if dragged to that screen point (its middle)
        if (v) { _notes.track = v; _trackView = nil; CGPoint at = [self dm_screen:CGPointMake(CGRectGetMidX(v.frame), CGRectGetMidY(v.frame))]; if ([self dm_noteLiftAt:at]) [self dm_noteDropAt:CGPointMake(q[2].doubleValue, q[3].doubleValue)]; } }
    else if ([what isEqualToString:@"menu"] && q.count == 2) { NSMutableDictionary *e = byShort(q[1]); UIMenu *m = e ? [self dm_noteMenuFor:_notes.views[e[@"id"]]] : nil; NSMutableArray *t = [NSMutableArray array];
        for (UIMenuElement *g in m.children) for (UIMenuElement *x in ((UIMenu *)g).children) {
            if ([x isKindOfClass:[UIMenu class]]) { NSMutableArray *s = [NSMutableArray array]; for (UIAction *a in ((UIMenu *)x).children) [s addObject:[NSString stringWithFormat:@"%@%@", a.title, a.state == UIMenuElementStateOn ? @" (on)" : @""]]; [t addObject:[NSString stringWithFormat:@"%@ > %@", x.title, [s componentsJoinedByString:@" / "]]]; }
            else [t addObject:[NSString stringWithFormat:@"%@%@", x.title, (((UIAction *)x).attributes & UIMenuElementAttributesDestructive) ? @" (red)" : @""]]; }
        DMLog([NSString stringWithFormat:@"[notes] test menu: %@", [t componentsJoinedByString:@" | "]]); }
    else if ([what isEqualToString:@"pages"]) {   // pages: the Home Screen's pages as read (short ids), which hold notes, their layers, the turn (1.8.8.2 F36)
        [self dm_noteReadPages];
        NSMutableArray *t = [NSMutableArray array];
        for (NSUInteger i = 0; i < _notes.pageLists.count; i++) {
            NSString *pid = i < _notes.pageIds.count ? _notes.pageIds[i] : nil; NSUInteger n = 0;
            for (NSDictionary *e in gNotes) if ([self dm_notePageOf:e] == i) n++;
            DMNotesPageView *l = pid ? _notes.pageLayers[pid] : nil;
            [t addObject:[NSString stringWithFormat:@"%lu %@ %lu note(s)%@%@", (unsigned long)i + 1, pid ? MSBDStickyShortId(pid) : @"-", (unsigned long)n, l ? (l.superview == _notes.pageLists[i] ? @" layer" : @" layer off its list") : @"", [self dm_notePageShowing:i] ? @" shown" : @""]];
        }
        NSUInteger hid = 0; for (NSDictionary *e in gNotes) if ([self dm_notePageOf:e] == MSBD_NOTE_PAGE_HIDDEN) hid++;
        DMLog([NSString stringWithFormat:@"[notes] test pages: %@; ids %d, hidden pages %@ (%lu note(s) hidden with them), now %lu, turn %d, kept off page 1: %@", [t componentsJoinedByString:@" | "], _notes.pageIds != nil,
               _notes.hiddenIds ? [NSString stringWithFormat:@"%lu", (unsigned long)_notes.hiddenIds.count] : @"not readable", (unsigned long)hid, (unsigned long)[self dm_notePageNow] + 1, DMStickyRootFolder() != nil,
               [[gNotes filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(NSDictionary *e, id b) { return MSBDStickyPageIdOf(e[@"page"]) && [self dm_notePageOf:e] == 0; }]] count] ? @"some (their page not shown)" : @"none"]);
    }
    else if ([what isEqualToString:@"topage"] && q.count == 3) { NSMutableDictionary *e = byShort(q[1]); NSInteger n = q[2].integerValue; if (e && n >= 1) [self dm_noteToPage:(NSUInteger)(n - 1) of:e[@"id"]]; }   // topage,<id>,<n>: Move to Page n
    else if ([what isEqualToString:@"rename"] && q.count >= 2) { NSMutableDictionary *e = byShort(q[1]);   // rename,<id>: its name edited in its bar; rename,<id>,<MSB-TEST name>: set
        if (e && q.count == 2) [self dm_noteRename:e[@"id"]];
        else if (e) { NSString *n = [[q subarrayWithRange:NSMakeRange(2, q.count - 2)] componentsJoinedByString:@","];
            if ([n hasPrefix:@"MSB-TEST"]) { e[@"name"] = MSBDStickyNameClean(n); DMStickyChanged(0.3); [self dm_noteStoreChanged]; } else DMLog(@"[notes] test: only an MSB-TEST name"); } }
    else if ([what isEqualToString:@"purge"]) {   // purge: every note whose text starts with MSB-TEST, and every such sticky note file in Finder's Trash (never Empty Trash)
        NSUInteger n = 0;
        for (NSMutableDictionary *e in [gNotes copy]) if ([e[@"text"] hasPrefix:@"MSB-TEST"] || ![e[@"text"] length]) { if ([_notes.editor.noteId isEqualToString:e[@"id"]]) [self dm_noteEnd:@"desk_note:purge"]; [gNotes removeObjectIdenticalTo:e]; n++; }
        if (n) { DMStickyChanged(0); [self dm_noteStoreChanged]; }
        dispatch_async(DMFinderFileQueue(), ^{
            NSUInteger k = 0;
            for (NSString *f in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:kFinderTrash error:nil]) @autoreleasepool {
                if (![f hasSuffix:@".txt"]) continue;
                NSString *p = [kFinderTrash stringByAppendingPathComponent:f];
                if (![DMFinderOrigin(p) isEqualToString:MSBD_NOTE_TRASH_ORIGIN]) continue;   // (a sticky note's file only: named after the note since 1.8.8.2)
                NSString *t = [NSString stringWithContentsOfFile:p encoding:NSUTF8StringEncoding error:nil];
                if ([t hasPrefix:@"MSB-TEST"] && !DMFinderRemove(p)) k++;
            }
            dispatch_async(dispatch_get_main_queue(), ^{ DMFinderRefreshFolders([NSSet setWithObject:kFinderTrash]); DMLog([NSString stringWithFormat:@"[notes] test purge: %lu test note(s) and %lu Trash file(s) removed", (unsigned long)n, (unsigned long)k]); });
        });
    }
    else if ([what isEqualToString:@"file"]) {   // file: the store's folder and file -- modes, owner, data protection class (device row F12)
        NSString *dir = DMStickyFolder(), *path = DMStickyPath();
        NSDictionary *da = [[NSFileManager defaultManager] attributesOfItemAtPath:dir error:nil], *fa = [[NSFileManager defaultManager] attributesOfItemAtPath:path error:nil];
        DMLog([NSString stringWithFormat:@"[notes] test file: folder %@ %lo %@, file %@ %lo %@ %@ %llu bytes", da ? @"there" : @"missing", [da[NSFilePosixPermissions] unsignedLongValue], da[NSFileOwnerAccountName] ?: @"-",
               fa ? @"there" : @"missing", [fa[NSFilePosixPermissions] unsignedLongValue], fa[NSFileOwnerAccountName] ?: @"-", fa[NSFileProtectionKey] ?: @"-", [fa[NSFileSize] unsignedLongLongValue]]);
    }
    else DMLog([NSString stringWithFormat:@"[notes] test: unknown desk_note:%@", what]);
}
#endif
@end
// ---- Move to Trash, Put Back and Undo (Finder.h's Trash: its file queue, its origin and place attributes, its Undo list) ----
// The Trash file: named after the note's name (1.8.8.2 F37, StickyNotes.h MSBDStickyTrashFileName: "<its name>.txt", numbered when taken; before,
// always "Sticky Note.txt"), the text as UTF-8, written to a hidden temp name in the Trash 0600 with class C and renamed in. Its origin is a marker
// (MSBD_NOTE_TRASH_ORIGIN, never a path), its place the icons' "fx,fy", its look "1 <color> <w> <h>" (MSBD_NOTE_TRASH_ATTR), and a note's own name
// MSBD_NOTE_TRASH_NAME_ATTR (none for a note named after its text). The note leaves the store only once the file is there.
__attribute__((noinline)) static void DMStickyTrash(NSMutableDictionary *e) {
    NSString *noteId = e[@"id"], *text = e[@"text"] ?: @"", *place = [NSString stringWithFormat:@"%.5f,%.5f", [e[@"x"] doubleValue], [e[@"y"] doubleValue]];
    NSString *look = MSBDStickyTrashAttr(e[@"color"], [e[@"w"] doubleValue], [e[@"h"] doubleValue]);
    NSString *fileName = MSBDStickyTrashFileName(MSBDStickyNameShown(e[@"name"], text)), *own = MSBDStickyNameClean(e[@"name"]), *pageKey = MSBDStickyPageRead(e[@"page"]);
    NSData *data = [text dataUsingEncoding:NSUTF8StringEncoding];
    dispatch_async(DMFinderFileQueue(), ^{
        NSError *err = DMFinderPrepareTrash(kFinderTrash);
        NSString *dst = nil;
        if (!err) {
            dst = DMFinderFreeName(kFinderTrash, fileName, @"");
            NSString *tmp = [kFinderTrash stringByAppendingPathComponent:[NSString stringWithFormat:@".sticky-note-%@.new", [NSUUID UUID].UUIDString]];
            BOOL ok = [[NSFileManager defaultManager] createFileAtPath:tmp contents:data attributes:@{NSFilePosixPermissions: @0600, NSFileProtectionKey: NSFileProtectionCompleteUntilFirstUserAuthentication}];
            if (ok) {
                DMFinderSetOrigin(tmp, MSBD_NOTE_TRASH_ORIGIN);
                DMFinderSetDesktopPlace(tmp, place);
                ok = setxattr(tmp.fileSystemRepresentation, MSBD_NOTE_TRASH_ATTR, look.UTF8String, strlen(look.UTF8String), 0, XATTR_NOFOLLOW) == 0;
                if (ok && own) ok = setxattr(tmp.fileSystemRepresentation, MSBD_NOTE_TRASH_NAME_ATTR, own.UTF8String, strlen(own.UTF8String), 0, XATTR_NOFOLLOW) == 0;
                if (ok && pageKey) ok = setxattr(tmp.fileSystemRepresentation, MSBD_NOTE_TRASH_PAGE_ATTR, pageKey.UTF8String, strlen(pageKey.UTF8String), 0, XATTR_NOFOLLOW) == 0;   // (its page, 1.8.8.2 F36)
            }
            if (ok) ok = rename(tmp.fileSystemRepresentation, dst.fileSystemRepresentation) == 0;
            if (!ok) { unlink(tmp.fileSystemRepresentation); err = DMFinderError(@"The sticky note couldn't be moved to the Trash."); }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            if (err) { DMLog(@"[notes] Move to Trash: the Trash file could not be made, the note stays"); [DMFinderOps() fail:err what:@"Move to Trash"]; return; }
            NSMutableDictionary *now = DMStickyEntry(noteId);
            if (now) [gNotes removeObjectIdenticalTo:now];
            DMStickyChanged(0);
            DMFinderPushUndo(@"notetrash", @"Move to Trash", @[@[MSBD_NOTE_TRASH_ORIGIN, DMFinderNorm(dst)]]);
            DMFinderRefreshFolders([NSSet setWithObject:kFinderTrash]);
            DMLog([NSString stringWithFormat:@"[notes] note %@ moved to the Trash (%lu characters)", MSBDStickyShortId(noteId), (unsigned long)text.length]);
            DMStickyStoreChangedForDesktop();
        });
    });
}
// Put Back (Finder's Trash, dm_run's putback) and Undo of a Move to Trash: the file becomes a note again -- its colour, place and size, a new id, on
// top -- and the file goes once the store is written (DMFinderRemove: only ever inside the Trash). Refused, with the reason, while Show Sticky Notes is
// off (the check's item 13), while the store is not readable or is a newer one's, and at 30 notes. `done` on the main thread.
__attribute__((noinline)) static void DMStickyPutBack(NSString *path, void (^done)(NSError *e)) {
    void (^fail)(NSString *) = ^(NSString *why) { DMLog(@"[notes] Put Back refused"); if (done) done(DMFinderError(why)); };
    if (!gDesktopNotesOn) { fail(@"Turn on Show Sticky Notes in Settings > Desktop to put this sticky note back."); return; }
    DMStickyLoad(^{
        if (!MSBDStickyWritable(gNotesStatus)) { fail(gNotesStatus == MSBDStickyNewer ? @"The sticky notes were saved by a newer version of MacStatusBar&Dock." : @"The sticky notes can't be read yet. Try again in a moment."); return; }
        if (gNotes.count >= MSBD_NOTES_MAX) { fail([NSString stringWithFormat:@"There are already %d sticky notes. Move one to the Trash first.", MSBD_NOTES_MAX]); return; }
        dispatch_async(DMStickyQueue(), ^{
            int err = 0; NSData *d = DMStickyReadFile(path, &err);
            NSString *text = d ? [[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding] : nil;
            char buf[128]; ssize_t n = getxattr(path.fileSystemRepresentation, MSBD_NOTE_TRASH_ATTR, buf, sizeof buf - 1, 0, XATTR_NOFOLLOW);
            NSString *look = n > 0 ? [[NSString alloc] initWithBytes:buf length:(NSUInteger)n encoding:NSUTF8StringEncoding] : nil;
            n = getxattr(path.fileSystemRepresentation, kFinderDesktopPlaceAttr, buf, sizeof buf - 1, 0, XATTR_NOFOLLOW);
            NSString *place = n > 0 ? [[NSString alloc] initWithBytes:buf length:(NSUInteger)n encoding:NSUTF8StringEncoding] : nil;
            char nb[1024]; ssize_t nn = getxattr(path.fileSystemRepresentation, MSBD_NOTE_TRASH_NAME_ATTR, nb, sizeof nb - 1, 0, XATTR_NOFOLLOW);   // (its own name, 1.8.8.2 F37)
            NSString *ownName = nn > 0 ? MSBDStickyNameClean([[NSString alloc] initWithBytes:nb length:(NSUInteger)nn encoding:NSUTF8StringEncoding]) : nil;
            nn = getxattr(path.fileSystemRepresentation, MSBD_NOTE_TRASH_PAGE_ATTR, nb, sizeof nb - 1, 0, XATTR_NOFOLLOW);   // (its page, 1.8.8.2 F36: shown on page 1 while that page is not)
            NSString *pageKey = nn > 0 ? MSBDStickyPageRead([[NSString alloc] initWithBytes:nb length:(NSUInteger)nn encoding:NSUTF8StringEncoding]) : nil;
            dispatch_async(dispatch_get_main_queue(), ^{
                if (!text) { fail(@"The sticky note can't be read."); return; }
                if (gNotes.count >= MSBD_NOTES_MAX) { fail([NSString stringWithFormat:@"There are already %d sticky notes. Move one to the Trash first.", MSBD_NOTES_MAX]); return; }
                NSString *color = @"Yellow"; double w = MSBD_NOTE_W, h = MSBD_NOTE_H, fx = 0.5, fy = 0.5;
                MSBDStickyTrashAttrRead(look, &color, &w, &h);
                MSBDStickyPlaceRead(place, &fx, &fy);
                NSMutableDictionary *e = [@{@"id": [NSUUID UUID].UUIDString, @"color": color, @"x": @(fx), @"y": @(fy), @"w": @(w), @"h": @(h), @"text": MSBDStickyTextCut(text, MSBD_NOTE_TEXT_MAX)} mutableCopy];
                if (ownName) e[@"name"] = ownName;
                if (pageKey && [gDesktop dm_notePageShownFor:pageKey]) e[@"page"] = pageKey;   // (its page shown now: there; else page 1)
                [gNotes addObject:e];
                DMStickyWriteNow(^(BOOL ok) {
                    if (!ok) { [gNotes removeObjectIdenticalTo:e]; DMStickyStoreChangedForDesktop(); fail(@"The sticky note couldn't be saved."); return; }
                    DM_FEATURE_MARK("sticky-note-put-back");
                    DMLog([NSString stringWithFormat:@"[notes] a note put back from the Trash as %@ (%lu characters)", MSBDStickyShortId(e[@"id"]), (unsigned long)[e[@"text"] length]]);
                    DMStickyStoreChangedForDesktop();
                    dispatch_async(DMFinderFileQueue(), ^{
                        NSError *re = DMFinderRemove(path);
                        dispatch_async(dispatch_get_main_queue(), ^{ if (re) DMLog(@"[notes] the put-back note's Trash file could not be removed"); DMFinderRefreshFolders([NSSet setWithObject:kFinderTrash]); if (done) done(nil); });
                    });
                });
            });
        });
    });
}
__attribute__((noinline)) static NSString *DMStickyOrigin(NSString *origin) { return [origin isEqualToString:MSBD_NOTE_TRASH_ORIGIN] ? origin : nil; }
// Undo of a Move to Trash (Finder's Undo list, kind "notetrash"): each note put back; one no longer in the Trash is passed over, as Finder's Undo does.
__attribute__((noinline)) static void DMStickyUndoTrash(NSArray<NSArray<NSString *> *> *pairs, DMFinderWindow *window) {
    for (NSArray<NSString *> *pr in pairs) {
        if (pr.count != 2 || !DMStickyOrigin(pr[0]) || !DMFinderTaken(pr[1])) continue;
        __weak DMFinderWindow *ww = window;
        DMStickyPutBack(pr[1], ^(NSError *e) { if (e) [ww fail:e what:@"Undo Move to Trash"]; });
    }
}
// Our Respring: the note being typed in and the store written before SpringBoard goes (waited for, on its queue).
__attribute__((noinline)) static void DMStickyFlush(void) {
    if (gDesktop) [gDesktop dm_noteEnd:@"our Respring"];
    if (!gNotesRead) return;   // (never read: nothing of ours to write, and no file made for someone who never used a note)
    if ((gNotesGen != gNotesWrittenGen || gNotesUnsaved) && MSBDStickyWritable(gNotesStatus)) { gNotesGen++; DMStickyWriteNow(nil); }   // (a change not written yet: now -- a save waiting is this one)
    dispatch_sync(DMStickyQueue(), ^{});   // (and every write on its way finished)
}
// The screen going off, a lock, the Cover Sheet coming down (StatusBar.x): the typing ends, saved.
__attribute__((noinline)) static void DMStickyEnd(NSString *why) { if (gDesktop) [gDesktop dm_noteEnd:why]; }
#if MSBD_EXT15
__attribute__((noinline)) static void DMStickyStoreChangedForDesktop(void) { [gDesktop dm_noteStoreChanged]; if (DM_DISPDESK) MSBDDisplayDesktopNotes(); }   // (a display's desktop shows its own notes)
#else
__attribute__((noinline)) static void DMStickyStoreChangedForDesktop(void) { [gDesktop dm_noteStoreChanged]; }
#endif
#if DEBUG   // axdump (StatusBar.x, debug): a note's value is its text -- only its length is printed. nil: not a note's view.
__attribute__((noinline)) static NSString *DMStickyAXDumpValue(UIView *v) {
    if ([v isKindOfClass:[DMNoteView class]]) return [NSString stringWithFormat:@"(%lu characters)", (unsigned long)[(DMNoteView *)v dm_bodyLength]];
    if ([v isKindOfClass:[DMNoteTextView class]]) return [NSString stringWithFormat:@"(%lu characters)", (unsigned long)((DMNoteTextView *)v).text.length];
    return nil;
}
#endif   // (Desktop.h's typing touch, for the screen-edge pulls: one of the note's resize grips, or its top bar, at that screen point)
__attribute__((noinline)) static BOOL DMStickyGripAt(CGPoint sp) { return gDesktop && [gDesktop dm_noteGripAt:sp]; }
// ==== end DesktopNotes ====

// ==== DesktopWallpaper (merged from statusbar/DesktopWallpaper.h) ====
// DesktopWallpaper.h -- Settings > Desktop > Desktop Picture in SpringBoard (1.8.6, KT 9-10 Nov), included into StatusBar.x after Desktop.h.
// The rules (which paths, which part of the picture, which of iPadOS's wallpapers are stills) are common/DesktopWallpaper.h's, tested on the Mac.
//
// Where iPadOS draws the Home Screen's wallpaper (iPad 17.5.1, 10 Nov, read in SpringBoard): SBWallpaperController's window (_wallpaperWindow,
// _SBWallpaperSecureWindow, level -3, right under SBHomeScreenWindow at -2) holds PosterBoard's wallpaper view controller, and in it one view per
// variant: PBUIPosterLockViewController's (the Lock Screen's) and PBUIPosterHomeViewController's (the Home Screen's), each the full screen, each with
// its own snapshot, live poster and blur/dim views. iPadOS fades, scales and blurs these as the Lock Screen, the Home Screen, an app's launch, the
// App Switcher and Stage Manager's floor want (the floor's wallpaper scale, SMDesktop.h).
// iPadOS 15/16 (read from their headers, not yet on a device): the same controller, its window _SBWallpaperWindow, the variants as SBFWallpaperView
// views (_homescreenWallpaperView, _lockscreenWallpaperView), or ONE shared view (_sharedWallpaperView) when both variants show the same picture.
//
// Pictures: a Mac Wallpapers file (On My iPad > MacStatusBar&Dock > Wallpapers), iPadOS's own still wallpaper (read from /Library/Wallpaper),
// or the copy of a picture from Photos -- whichever path Settings stored (common/DesktopWallpaper.h says which places are allowed).
// Ours: one picture view (DMWPPlane) put in as the LAST subview of the Home Screen variant's own view, so it is above Apple's Home Screen wallpaper
// and below everything else, and every effect iPadOS gives that wallpaper is given to ours with it (the Lock Screen's fade, an app's zoom, blurs).
// The wallpaper's window does not turn with the iPad (17.5.1: it stays in the screen's portrait bounds; PosterBoard turns its poster inside it).
// Ours is laid out each tick as the interface is (DMWPFollowTurn: the screen's interface space mapped into the host), so it is upright and of the
// interface's shape -- seen on the 17.5 (w01: in landscape the picture stayed portrait, on its side).
// Only page 1 shows it: its alpha follows the icon scroll view's position against page 1's place (1 on page 1, 0 one page away; a page turn
// crossfades into iPadOS's own wallpaper, which the next pages keep). With the shared view (15/16), it also shows only while the Home Screen is the
// active variant (SBWallpaperController -activeVariant 1).
// Nothing of Apple's is changed: no wallpaper file, setting or view property is written; ours is added and removed, nothing else.
// Memory: one decoded picture per screen, at the screen's own pixels, only of the part shown (MSBDWallpaperPart); decoded again off the main
// thread when the screen turns (a portrait and a landscape part differ) or the appearance changes and the picture has a dark version. None set: no
// view, no picture, nothing watched.
// Per screen: the iPad's own screen (gWPPlane, page 1 only) and an external display (gWPTVPlane, KT 10 Nov: the picture on every display, as a
// Mac does). 18.5 draws a TV's wallpaper in its own view controller, SBExternalDisplayWallpaperViewController (SpringBoard, its wallpaperContainerView),
// in a window on the TV's screen: ours goes in as its container's last subview, so it is above iPadOS's picture there and below the TV's windows.
// The TV has no Home Screen pages: shown whenever a picture is chosen. Decoded once at the TV's own pixels (its mode, not the larger render size of
// a 4K TV at @2x); gone with the TV, picture and all. Where no such controller exists (15/16 without Stage Manager's TV desktop), nothing is drawn.
// Right after a respring (1.8.9.7, KT 8 Dec: "make it appear immediately after respring as a part of the desktop instead of fading in later"): the
// picture was put in by the 0.2 s watcher's tick, which starts 8 s after SpringBoard does, then decoded off the main thread -- iPadOS's own
// wallpaper showed for 8-10 s first. And on 15/16's shared view the lock check read com.apple.springboard.lockstate, which stays 1 after a respring
// that skips the Lock Screen (Skip Lock Screen After Respring, as common/AlertQueue.h found for alerts): there ours stayed hidden until the iPad was
// locked and unlocked (iPadOS 15.6.1, 8 Dec). Now: from the start a look at every run loop pass (DMWPStartEarly, the windows only until SpringBoard's
// wallpaper window is up) puts the picture in, from the decoded copy the last decode left (common/DesktopPictureCache.h: mapped, no decode), so
// it is there in SpringBoard's first frame with its wallpaper; the lock check asks SpringBoard's own lock state; the first show is never faded.
// That look starts when MacStatusBar is loaded, not on the main queue's first turn (1.8.9.8): on 15.6.1 UIKit commits SpringBoard's first frame
// itself as the main run loop is first entered, before the main queue is served, so a look started from the main queue came one commit too late.
#include "../common/DesktopPictureCache.h"
#ifndef MSBD_WP_TOP_DEFINED
#define MSBD_WP_TOP_DEFINED 1
typedef struct { double darkest[3], lightest[3]; } MSBDWPTop;
#endif
#define DMWP_BAR_STRIP_PT 32.0   // (the top strip measured for the menu bar: its height and a little more, in points)

@interface DMWPPlane : UIImageView
@property (nonatomic, copy) NSString *shownPath;   // (the file decoded now)
@property (nonatomic) CGSize shownFor;             // (the screen size in points it was decoded for)
@property (nonatomic) BOOL decoding;
@property (nonatomic, copy) NSString *failedPath;  // (a picture that could not be read, for failedFor's shape: not tried again until the choice,
@property (nonatomic) CGSize failedFor;            //  the file or the screen's shape changes -- review 1.8.6 M2)
@property (nonatomic) BOOL sharedVariant;          // (15/16's shared view: also gated by the active variant)
@property (nonatomic) BOOL topRead;                // (the picture's top strip, under the menu bar, as decoded: its darkest and lightest part, sRGB --
@property (nonatomic) MSBDWPTop top;               //  common/BarBackground.h MSBDBarTopStrip; the bar's text over it, StatusBar.x DMBarTextDarkFor)
@property (nonatomic) BOOL shownOnce;              // (it has been shown: only a later return is faded, never the first show -- 1.8.9.7)
@end
static void DMWPPlaneLaidOut(DMWPPlane *p);
@implementation DMWPPlane
- (void)layoutSubviews { [super layoutSubviews]; DMWPPlaneLaidOut(self); }
- (UIView *)hitTest:(CGPoint)p withEvent:(UIEvent *)e { return nil; }   // (a picture: touches go where they went before)
@end

static NSString *gWPLight, *gWPDark;   // (the paths in force: nil = None)
static NSString *gWPSig;               // (the files in force as they are: path, size and date of each -- a file replaced under the same name is
                                       //  shown anew when the choice is made again, review 1.8.6 L8)
static BOOL gWPRead = NO;
static DMWPPlane *gWPPlane;            // (the iPad's own screen)
static DMWPPlane *gWPTVPlane;          // (an external display's desktop: KT 10 Nov)
static __weak UIView *gWPTVHost;        // (the TV wallpaper view controller's container it is in)
static NSString *gWPTVNote;             // (where it went on the TV, or why not: logged once per change)
static __weak UIView *gWPHost;          // (the Home Screen variant's view it is in)
static __weak id gWPVariantOwner;       // (15/16's shared view: the object whose ivar held it, asked for the active variant too -- review 1.8.6 item 1)
static __weak UIScrollView *gWPScroll;  // (the Home Screen's icon scroll view, watched)
static __weak UIView *gWPPageOne;       // (page 1's icon list in it)
static NSString *gWPHostNote;           // (where it went, or why not: the log says it once per change)

static NSString *DMWPReadPath(const char *key) {
    CFPropertyListRef v = CFPreferencesCopyValue((__bridge CFStringRef)@(key), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    NSString *s = v && CFGetTypeID(v) == CFStringGetTypeID() ? [(__bridge NSString *)v copy] : nil;
    if (v) CFRelease(v);
    return MSBDWallpaperPathAllowed(s) ? s : nil;   // (anything else -- the crash guard's "none", a path outside our three places -- is None)
}
static void DMWPRemoveTV(NSString *why) {
    if (!gWPTVPlane) return;
    [gWPTVPlane removeFromSuperview];
    gWPTVPlane.image = nil;
    gWPTVPlane = nil;
    gWPTVNote = nil;
    DMLog([NSString stringWithFormat:@"[wallpaper] desktop picture on the external display removed (%@)", why]);
}
static void DMWPRemove(NSString *why) {
    DMWPRemoveTV(why);
    if (!gWPPlane) return;
    [gWPPlane removeFromSuperview];
    gWPPlane.image = nil;
    gWPPlane = nil;
    gWPHostNote = nil;
    DMMSWOurWallChanged();
    DMLog([NSString stringWithFormat:@"[wallpaper] desktop picture removed (%@)", why]);
}
static NSString *DMWPFileSig(NSString *p) {
    if (!p) return @"-";
    NSDictionary *a = [[NSFileManager defaultManager] attributesOfItemAtPath:p error:nil];
    return [NSString stringWithFormat:@"%@|%llu|%.0f", p, [a fileSize], [[a fileModificationDate] timeIntervalSince1970]];
}
static void DMWPCacheForget(void);
static void DMWPApplyPref(void) {
    CFPreferencesAppSynchronize(MSB_DOMAIN);
    NSString *light = DMWPReadPath(kMSBDWallpaperPathKey), *dark = light ? DMWPReadPath(kMSBDWallpaperDarkKey) : nil;
    NSString *sig = light ? [NSString stringWithFormat:@"%@ %@", DMWPFileSig(light), DMWPFileSig(dark)] : nil;
    BOOL changed = !gWPRead || !((sig == gWPSig) || [sig isEqualToString:gWPSig]), first = !gWPRead;
    gWPRead = YES;
    if (!changed) return;
    if (!light || !first) DMWPCacheForget();   // (None, another choice or a chosen file changed: no decoded copy of it stays -- 1.8.9.7)
    gWPLight = light; gWPDark = dark; gWPSig = sig;
    DMLog([NSString stringWithFormat:@"[wallpaper] Desktop Picture: %@%@", light ? light.lastPathComponent : @"None", dark ? [NSString stringWithFormat:@" (dark: %@)", dark.lastPathComponent] : @""]);
    if (!light) { DMWPRemove(@"None"); return; }
    DM_FEATURE_MARK("desktop-picture");
    gWPPlane.shownPath = nil; gWPPlane.failedPath = nil;   // (a new picture, or the same file changed: decoded at the next tick)
    gWPTVPlane.shownPath = nil; gWPTVPlane.failedPath = nil;
}

// ---- where: the Home Screen variant's view ----
static UIWindow *DMWPWallpaperWindow(id *controllerOut) {
    id c = DMSBManager("SBWallpaperController");   // (17+: only once SpringBoard has made it, +sharedInstanceIfExists -- asked from the start now, 1.8.9.7)
    if (controllerOut) *controllerOut = c;
    Ivar iv = c ? class_getInstanceVariable([c class], "_wallpaperWindow") : NULL;
    id w = iv ? object_getIvar(c, iv) : nil;
    return [w isKindOfClass:[UIWindow class]] ? w : nil;
}
// The view of a view controller of this class name in the window (17+: PBUIPosterHomeViewController), breadth first, a few levels down.
static UIView *DMWPViewOfController(UIView *root, NSString *name) {
    NSMutableArray *todo = [NSMutableArray arrayWithObject:root];
    for (int depth = 0; depth < 8 && todo.count; depth++) {
        NSMutableArray *next = [NSMutableArray array];
        for (UIView *v in todo) {
            UIResponder *r = v.nextResponder;
            if ([r isKindOfClass:[UIViewController class]] && [NSStringFromClass([r class]) isEqualToString:name] && ((UIViewController *)r).view == v) return v;
            if (v != gWPPlane) [next addObjectsFromArray:v.subviews];
        }
        todo = next;
    }
    return nil;
}
static UIView *DMWPFindHost(BOOL *shared, NSString **note) {
    *shared = NO;
    id c = nil;
    UIWindow *w = DMWPWallpaperWindow(&c);
    if (!w) { *note = @"no wallpaper window (SBWallpaperController _wallpaperWindow)"; return nil; }
    if (w.screen && w.screen != [UIScreen mainScreen]) { *note = @"the wallpaper window is not on the iPad's own screen: not drawn"; return nil; }   // (page 1 is the iPad's: review 1.8.6 L11)
    UIView *home = DMWPViewOfController(w, @"PBUIPosterHomeViewController");   // (17+: PosterBoard's Home Screen variant)
    if (home) { *note = [NSString stringWithFormat:@"in the Home Screen variant's view (%@ > PBUIPosterHomeViewController)", NSStringFromClass([w class])]; return home; }
    for (id owner in @[c ?: [NSNull null], w.rootViewController ?: [NSNull null]]) {   // (15/16: the controller's or its view controller's variant views)
        if (owner == [NSNull null]) continue;
        for (NSString *name in @[@"_homescreenWallpaperView", @"_sharedWallpaperView"]) {
            Ivar iv = class_getInstanceVariable([owner class], name.UTF8String);
            const char *ty = iv ? ivar_getTypeEncoding(iv) : NULL;
            id v = iv && ty && ty[0] == '@' ? object_getIvar(owner, iv) : nil;
            if (![v isKindOfClass:[UIView class]] || !((UIView *)v).window) continue;
            *shared = [name isEqualToString:@"_sharedWallpaperView"];
            gWPVariantOwner = owner;
            *note = [NSString stringWithFormat:@"in %@ (%@ of %@)%@", NSStringFromClass([v class]), name, NSStringFromClass([owner class]), *shared ? @", shown only while the Home Screen is the active variant" : @""];
            return v;
        }
    }
    *note = [NSString stringWithFormat:@"no Home Screen variant view found in %@ (nothing drawn)", NSStringFromClass([w class])];
    return nil;
}

// ---- the interface's shape and turn ----
// The interface's shape and turn in the host: UIKit's own mapping of the screen's interface space (UIScreen.coordinateSpace: the screen as the
// interface is turned now) into the host view -- the identity where the host's window turns with the interface, a quarter or half turn where it
// does not (17.5.1). Ours gets the interface's size, centred on the screen's centre, turned by that mapping.
static void DMWPFollowTurn(DMWPPlane *p, UIView *host) {
    UIScreen *sc = host.window.screen ?: [UIScreen mainScreen];
    id<UICoordinateSpace> ui = sc.coordinateSpace;
    CGSize size = ui.bounds.size;
    CGPoint o = [host convertPoint:CGPointZero fromCoordinateSpace:ui];
    CGPoint ex = [host convertPoint:CGPointMake(1, 0) fromCoordinateSpace:ui], ey = [host convertPoint:CGPointMake(0, 1) fromCoordinateSpace:ui];
    CGAffineTransform t = CGAffineTransformMake(round(ex.x - o.x), round(ex.y - o.y), round(ey.x - o.x), round(ey.y - o.y), 0, 0);   // (quarter turns: whole numbers)
    if (fabs(t.a * t.d - t.b * t.c) != 1.0) t = CGAffineTransformIdentity;   // (not a turn: the host as it is)
    CGPoint c = [host convertPoint:CGPointMake(size.width / 2.0, size.height / 2.0) fromCoordinateSpace:ui];
    NSString *src = @"UIKit's mapping";
    BOOL hostTall = host.bounds.size.height > host.bounds.size.width, uiTall = size.height > size.width;
    if (CGAffineTransformIsIdentity(t) && hostTall != uiTall) {
        // (UIKit maps the screen as if the host's window turned, but its shape says it did not: PosterBoard's turned poster view says the turn --
        //  its layer's transform --, else the interface's orientation does)
        src = nil;
        Class tc = objc_getClass("_BSUIOrientationTransformedContentView");
        NSMutableArray *todo = [NSMutableArray arrayWithObject:host];
        for (int depth = 0; depth < 5 && todo.count && !src; depth++) {
            NSMutableArray *next = [NSMutableArray array];
            for (UIView *v in todo) {
                if (tc && [v isKindOfClass:tc]) {
                    CGAffineTransform lt = CATransform3DGetAffineTransform(v.layer.transform);
                    lt = CGAffineTransformMake(round(lt.a), round(lt.b), round(lt.c), round(lt.d), 0, 0);
                    if (fabs(lt.a * lt.d - lt.b * lt.c) == 1.0 && !CGAffineTransformIsIdentity(lt)) { t = lt; src = @"PosterBoard's turned poster"; }
                    break;
                }
                if (v != p) [next addObjectsFromArray:v.subviews];
            }
            todo = next;
        }
        if (!src) {
            SEL aio = NSSelectorFromString(@"activeInterfaceOrientation");   // (SpringBoard's, as StatusBar.x reads it)
            long io = [[UIApplication sharedApplication] respondsToSelector:aio] ? ((long (*)(id, SEL))objc_msgSend)([UIApplication sharedApplication], aio) : UIInterfaceOrientationPortrait;
            double ang = io == UIInterfaceOrientationLandscapeLeft ? M_PI_2 : io == UIInterfaceOrientationLandscapeRight ? -M_PI_2 : io == UIInterfaceOrientationPortraitUpsideDown ? M_PI : 0;
#if DEBUG
            if (DMTestFlag("/tmp/msb-wp-flip")) ang = -ang;
#endif
            t = CGAffineTransformMakeRotation(ang);
            t = CGAffineTransformMake(round(t.a), round(t.b), round(t.c), round(t.d), 0, 0);
            src = [NSString stringWithFormat:@"the interface's orientation %ld", io];
        }
        c = CGPointMake(CGRectGetMidX(host.bounds), CGRectGetMidY(host.bounds));
    }
    if (CGSizeEqualToSize(p.bounds.size, size) && CGAffineTransformEqualToTransform(p.transform, t) && fabs(p.center.x - c.x) < 0.5 && fabs(p.center.y - c.y) < 0.5) return;
    p.transform = CGAffineTransformIdentity;
    p.bounds = CGRectMake(0, 0, size.width, size.height);
    p.center = c;
    p.transform = t;
    DMLog([NSString stringWithFormat:@"[wallpaper] desktop picture laid out as the interface is: %.0fx%.0f pt, turn [%.0f %.0f %.0f %.0f] (%@), centre %.0f,%.0f in the host %@",
           size.width, size.height, t.a, t.b, t.c, t.d, src, c.x, c.y, NSStringFromCGRect(host.bounds)]);
#if DEBUG
    if (DMTestFlag("/tmp/msb-wp-tree")) {   // (debug: the host's views, for the turn's study)
        NSMutableString *o2 = [NSMutableString stringWithString:@"[wallpaper] host tree:"];
        NSMutableArray *todo = [NSMutableArray arrayWithObject:@[host, @0]];
        while (todo.count && o2.length < 20000) {
            NSArray *e = todo.lastObject; [todo removeLastObject];
            UIView *v = e[0]; int d = [e[1] intValue];
            CATransform3D lt = v.layer.transform, st = v.layer.sublayerTransform;
            [o2 appendFormat:@"\n%*s%@ b%@ c%@ t[%.2f %.2f %.2f %.2f] lt[%.2f %.2f] st[%.2f %.2f] h%d a%.2f", d * 2, "", NSStringFromClass([v class]), NSStringFromCGRect(v.bounds), NSStringFromCGPoint(v.center),
                v.transform.a, v.transform.b, v.transform.c, v.transform.d, lt.m11, lt.m12, st.m11, st.m12, v.hidden, v.alpha];
            if (d < 6 && v != p) for (UIView *s2 in v.subviews.reverseObjectEnumerator) [todo addObject:@[s2, @(d + 1)]];
        }
        DMLog(o2);
    }
#endif
}

// ---- page 1 ----
@interface DMWPScrollWatch : NSObject
@end
static void DMWPUpdateAlpha(void);
@implementation DMWPScrollWatch
- (void)observeValueForKeyPath:(NSString *)k ofObject:(id)o change:(NSDictionary *)c context:(void *)ctx { DMWPUpdateAlpha(); }
@end
static DMWPScrollWatch *gWPWatch;
static void DMWPWatchScroll(UIScrollView *sc) {
    UIScrollView *old = gWPScroll;
    if (old == sc) return;
    if (!gWPWatch) gWPWatch = [DMWPScrollWatch new];
    if (old) @try { [old removeObserver:gWPWatch forKeyPath:@"contentOffset"]; } @catch (NSException *e) {}
    gWPScroll = sc;
    if (sc) [sc addObserver:gWPWatch forKeyPath:@"contentOffset" options:0 context:NULL];
}
// How much of page 1 is on screen: 1 on it, 0 a page (or more) away; the scroll view's own position, as the page turn moves it.
static double DMWPPageOneShown(void) {
    UIView *list = gWPPageOne;
    UIScrollView *sc = gWPScroll;
    if (!list || !sc || list.superview != sc) return 1.0;   // (not found yet: page 1, where the Home Screen opens)
    CGFloat pw = sc.bounds.size.width;
    if (pw < 100.0) return 1.0;
    CGFloat pageX = round(list.frame.origin.x / pw) * pw;
    double away = fabs(sc.contentOffset.x - pageX) / pw;
    return MAX(0.0, MIN(1.0, 1.0 - away));
}
// 15/16's shared view (one view for the Lock Screen and the Home Screen): ours shows only while the Home Screen is the active variant. Asked of the
// wallpaper controller, then of the object that held the view, as -activeVariant or -variant; nothing answers, or the iPad is locked or its
// screen blank: not shown (review 1.8.6 item 1: fail closed -- the Lock Screen must never show our picture).
// Locked: SpringBoard's own UI lock state (-[SBLockScreenManager isUILocked]) once it may be asked. com.apple.springboard.lockstate stays 1 after a
// respring that skips the Lock Screen (common/AlertQueue.h has the same rule for alerts): read alone, it kept ours hidden on an unlocked Home Screen
// until a lock and unlock (iPadOS 15.6.1, 1.8.9.6, 8 Dec). While SpringBoard is still starting (before the watcher's first tick nothing of SpringBoard's
// is asked that it may not have made yet -- issue #1), the Cover Sheet's own window says it: there and shown = locked. The raw state only where
// neither can be read. (1.8.9.7)
static BOOL DMWPLockedNow(uint64_t raw) {
    if (gDMWatcherStarted) {
        id lm = DMSBManager("SBLockScreenManager");
        SEL s = NSSelectorFromString(@"isUILocked");
        return [lm respondsToSelector:s] ? ((BOOL (*)(id, SEL))objc_msgSend)(lm, s) : raw != 0;
    }
    Class cw = objc_getClass("SBCoverSheetWindow");
    if (!cw) return raw != 0;
    for (UIWindow *w in DMAllWindows())
        if ([w isKindOfClass:cw] && !w.hidden && w.alpha > 0.01 && (!w.screen || w.screen == [UIScreen mainScreen])) return YES;
    return NO;
}
static BOOL DMWPSharedHomeNow(void) {
    static int lockTok = 0, blankTok = 0;
    if (!lockTok) notify_register_check("com.apple.springboard.lockstate", &lockTok);
    if (!blankTok) notify_register_check("com.apple.springboard.hasBlankedScreen", &blankTok);
    uint64_t locked = 0, blank = 0;
    if (lockTok) notify_get_state(lockTok, &locked);
    if (blankTok) notify_get_state(blankTok, &blank);
    if (blank || DMWPLockedNow(locked)) return NO;
    id c = nil; DMWPWallpaperWindow(&c);
    for (id o in @[c ?: [NSNull null], gWPVariantOwner ?: [NSNull null]]) {
        if (o == [NSNull null]) continue;
        for (NSString *name in @[@"activeVariant", @"variant"]) {
            SEL sel = NSSelectorFromString(name);
            if ([o respondsToSelector:sel]) return ((long long (*)(id, SEL))objc_msgSend)(o, sel) == 1;
        }
    }
    static BOOL said; if (!said) { said = YES; DMLog(@"[wallpaper] the shared wallpaper view's active variant can't be read here: the desktop picture is not shown (the Lock Screen shares that view)"); }
    return NO;
}
static void DMWPUpdateAlpha(void) {
    if (gWPTVPlane) { double ta = gWPTVPlane.image ? 1.0 : 0.0; if (fabs(gWPTVPlane.alpha - ta) > 0.001) gWPTVPlane.alpha = ta; }   // (no pages on a TV)
    DMWPPlane *p = gWPPlane;
    if (!p) return;
    double a = p.image ? DMWPPageOneShown() : 0.0;
    if (p.sharedVariant && !DMWPSharedHomeNow()) a = 0.0;   // (15/16, one view for both variants: the Lock Screen keeps its own picture)
    if (fabs(p.alpha - a) <= 0.001) return;
    if (p.sharedVariant && p.shownOnce && p.alpha < 0.01 && a > 0.5) [UIView animateWithDuration:0.3 animations:^{ p.alpha = a; }];   // (back after an unlock: faded in, iPadOS 15.6.1;
    else p.alpha = a;                                                                                                                  //  the first show never: 1.8.9.7)
    if (a > 0.5) p.shownOnce = YES;
}
// The lock and the screen going blank hide it at once in the shared view, not at the next tick (the tick is parked while the screen is blank, so a
// wake would show the Lock Screen with ours until it ran: iPadOS 15.6.1).
static void DMWPWatchLock(void) {
    static BOOL on; if (on) return; on = YES;
    int t1 = 0, t2 = 0;
    notify_register_dispatch("com.apple.springboard.lockstate", &t1, dispatch_get_main_queue(), ^(int t) { DMWPUpdateAlpha(); });
    notify_register_dispatch("com.apple.springboard.hasBlankedScreen", &t2, dispatch_get_main_queue(), ^(int t) { DMWPUpdateAlpha(); });
}

// ---- the picture: decoded off the main thread, the part this screen shows, at its pixels ----
static CGImageRef DMWPDecode(NSString *path, CGSize points, CGFloat scale) CF_RETURNS_RETAINED {
    NSURL *url = [NSURL fileURLWithPath:path];
    CGImageSourceRef src = CGImageSourceCreateWithURL((__bridge CFURLRef)url, NULL);
    if (!src) return NULL;
    size_t at = CGImageSourceGetPrimaryImageIndex(src);   // (a Mac's dynamic wallpaper (HEIC) holds several pictures: its primary one)
    NSDictionary *props = CFBridgingRelease(CGImageSourceCopyPropertiesAtIndex(src, at, NULL));
    double iw = [props[(id)kCGImagePropertyPixelWidth] doubleValue], ih = [props[(id)kCGImagePropertyPixelHeight] doubleValue];
    int orient = [props[(id)kCGImagePropertyOrientation] intValue];
    if (orient >= 5 && orient <= 8) { double t = iw; iw = ih; ih = t; }   // (the picture as it is seen: its orientation applied below too)
    double spw = points.width * scale, sph = points.height * scale;
    CGRect part = MSBDWallpaperPart(path, iw, ih, spw, sph);   // (Fill Screen, or inside iPadOS's turnable circle)
    CGSize out = MSBDWallpaperDecodeSize(part, spw, sph);
    if (iw <= 0 || ih <= 0 || out.width < 1 || out.height < 1) { CFRelease(src); return NULL; }
    double k = out.width / part.size.width;   // (the whole picture at this factor: the part then comes out at the screen's pixels)
    double budget = 2.0 * spw * sph;          // (but never more than twice the screen's pixels decoded: a panorama on a portrait screen would be decoded
    if (iw * k * ih * k > budget) k = sqrt(budget / (iw * ih));   //  nearly whole, ~120 MB in SpringBoard -- its slice is then a little softer, review 1.8.6 M3)
    NSDictionary *opt = @{(id)kCGImageSourceCreateThumbnailFromImageAlways: @YES, (id)kCGImageSourceCreateThumbnailWithTransform: @YES,
                          (id)kCGImageSourceThumbnailMaxPixelSize: @(ceil(MAX(iw, ih) * k)), (id)kCGImageSourceShouldCacheImmediately: @YES};
    CGImageRef whole = CGImageSourceCreateThumbnailAtIndex(src, at, (__bridge CFDictionaryRef)opt);
    CFRelease(src);
    if (!whole) return NULL;
    double fx = CGImageGetWidth(whole) / iw, fy = CGImageGetHeight(whole) / ih;   // (the factor ImageIO really used)
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(NULL, (size_t)out.width, (size_t)out.height, 8, 0, cs, kCGImageAlphaNoneSkipFirst | kCGBitmapByteOrder32Little);
    CGColorSpaceRelease(cs);
    if (!ctx) { CGImageRelease(whole); return NULL; }
    CGContextSetInterpolationQuality(ctx, kCGInterpolationHigh);
    // (the part's top-left at the context's top-left; Core Graphics counts y from the bottom)
    CGFloat wx = part.origin.x * fx, wy = part.origin.y * fy, ww = CGImageGetWidth(whole), wh = CGImageGetHeight(whole);
    double sx = out.width / (part.size.width * fx), sy = out.height / (part.size.height * fy);
    CGContextDrawImage(ctx, CGRectMake(-wx * sx, -(wh - wy - part.size.height * fy) * sy, ww * sx, wh * sy), whole);
    CGImageRelease(whole);
    CGImageRef img = CGBitmapContextCreateImage(ctx);
    CGContextRelease(ctx);
    return img;
}
static BOOL DMWPDarkNow(UIView *v) {   // (the iPad's Light / Dark appearance: its own screen's, which every window follows -- a TV's picture too)
    return [UIScreen mainScreen].traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
}
static BOOL DMWPSameShape(CGSize a, CGSize b) { return a.width > 0 && b.width > 0 && b.height > 0 && fabs(a.width / a.height - b.width / b.height) < 0.02; }
// The picture to show now: the dark one in Dark appearance when there is one and it could be read, else the light one.
static NSString *DMWPWantedPath(DMWPPlane *p) {
    if (gWPDark && DMWPDarkNow(p) && !([p.failedPath isEqualToString:gWPDark] && DMWPSameShape(p.bounds.size, p.failedFor))) return gWPDark;
    return gWPLight;
}
// The decoded copies (common/DesktopPictureCache.h) are written and removed on one queue of their own, in order: a removal (another choice, None)
// is never overtaken by the write of a decode from before it.
static dispatch_queue_t DMWPCacheQueue(void) {
    static dispatch_queue_t q; static dispatch_once_t once;
    dispatch_once(&once, ^{ q = dispatch_queue_create("com.besiktasliseba.macstatusbar.desktoppicture", dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_BACKGROUND, 0)); });
    return q;
}
static void DMWPCacheForget(void) { dispatch_async(DMWPCacheQueue(), ^{ DMWPCacheRemoveAll(DMWP_CACHE_DIR); }); }
// The iPad's own screen: the decoded copy of this picture for this screen, when a decode left one -- shown at once, mapped, nothing decoded.
static BOOL DMWPCacheTake(DMWPPlane *p, NSString *path, NSString *key, CGSize pts, CGFloat scale) {
    CFTimeInterval t0 = CACurrentMediaTime();
    double sc = 0; CGSize forPts = CGSizeZero; BOOL topRead = NO; MSBDWPTop top = { { 0, 0, 0 }, { 0, 0, 0 } };
    CGImageRef img = DMWPCacheRead(DMWPCacheFile(DMWP_CACHE_DIR, pts), key, &sc, &forPts, &topRead, top.darkest, top.lightest);
    if (!img) return NO;
    DM_FEATURE_MARK("desktop-picture-copy");
    p.image = [UIImage imageWithCGImage:img scale:scale orientation:UIImageOrientationUp];
    p.shownPath = path; p.shownFor = pts; p.top = top; p.topRead = topRead;
    DMLog([NSString stringWithFormat:@"[wallpaper] %@ for %.0fx%.0f pt at @%.2gx from its decoded copy: %zux%zu px, nothing decoded (%.1f ms)", path.lastPathComponent, pts.width, pts.height, scale,
           CGImageGetWidth(img), CGImageGetHeight(img), (CACurrentMediaTime() - t0) * 1000.0]);
    CGImageRelease(img);
    DMMSWOurWallChanged();
    DMWPUpdateAlpha();
    return YES;
}
static void DMWPDecodeIfNeeded(DMWPPlane *p) {
    if (!p || p.decoding || !gWPLight) return;
    CGSize pts = p.bounds.size;
    if (pts.width < 100.0 || pts.height < 100.0) return;
    NSString *path = DMWPWantedPath(p);
    if ([p.failedPath isEqualToString:path] && DMWPSameShape(pts, p.failedFor)) return;   // (could not be read: not again at every tick, M2)
    if ([p.shownPath isEqualToString:path] && DMWPSameShape(pts, p.shownFor) && p.image) return;
    p.decoding = YES;
    UIScreen *scr = p.window.screen ?: [UIScreen mainScreen];
    CGFloat scale = scr.scale ?: [UIScreen mainScreen].scale;
    if (scr != [UIScreen mainScreen]) {   // (a TV: its own pixels, not the render size -- a 4K TV at 2560x1440 pt is drawn at 2x, 5120 px, and sent out at
        //  its 3840 x 2160 mode; UIScreen's currentMode says the render size there, the display's own mode the TV's -- iPadOS 18.5, 10 Nov, d01)
        CGFloat px = 0;
        id disp = [scr respondsToSelector:NSSelectorFromString(@"_display")] ? DMCall(scr, @"_display") : nil;
        id mode = disp ? DMCall(disp, @"currentMode") : nil;
        SEL ws = NSSelectorFromString(@"width"), hs = NSSelectorFromString(@"height");
        if ([mode respondsToSelector:ws] && [mode respondsToSelector:hs]) px = MAX(((long (*)(id, SEL))objc_msgSend)(mode, ws), ((long (*)(id, SEL))objc_msgSend)(mode, hs));
        if (px <= 0 && scr.currentMode) px = MAX(scr.currentMode.size.width, scr.currentMode.size.height);
        CGFloat pt = MAX(scr.bounds.size.width, scr.bounds.size.height);
        if (pt > 0 && px > 0 && px / pt > 0.5 && px / pt < scale) scale = px / pt;
    }
    NSString *cacheKey = p == gWPPlane && scr == [UIScreen mainScreen] ? DMWPCacheKey(DMWPFileSig(path), pts, scale) : nil;   // (the iPad's own screen, 1.8.9.7)
    if (cacheKey && DMWPCacheTake(p, path, cacheKey, pts, scale)) { p.decoding = NO; return; }
    __weak DMWPPlane *wp = p;
    CFTimeInterval t0 = CACurrentMediaTime();
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        CGImageRef img = DMWPDecode(path, pts, scale);
        MSBDWPTop top = { { 0, 0, 0 }, { 0, 0, 0 } };
        BOOL topRead = img && MSBDBarTopStrip(img, DMWP_BAR_STRIP_PT * scale, top.darkest, top.lightest);   // (what the menu bar is over: once per decode)
        dispatch_async(dispatch_get_main_queue(), ^{
            DMWPPlane *q = wp;
            if (q) {
                q.decoding = NO;
                if (img && (q == gWPPlane || q == gWPTVPlane) && [path isEqualToString:DMWPWantedPath(q)]) {
                    q.image = [UIImage imageWithCGImage:img scale:scale orientation:UIImageOrientationUp];
                    q.shownPath = path; q.shownFor = pts; q.top = top; q.topRead = topRead;
                    if (q == gWPPlane) DMMSWOurWallChanged();
                    DMLog([NSString stringWithFormat:@"[wallpaper] %@ decoded for %@%.0fx%.0f pt at @%.2gx: %zux%zu px (%.0f ms)", path.lastPathComponent, q == gWPTVPlane ? @"the external display, " : @"", pts.width, pts.height, scale,
                           CGImageGetWidth(img), CGImageGetHeight(img), (CACurrentMediaTime() - t0) * 1000.0]);
                    DMWPUpdateAlpha();
                    if (cacheKey && q == gWPPlane) {   // (its decoded copy for the next SpringBoard, written once per decode: 1.8.9.7)
                        CGImageRef keep = CGImageRetain(img);
                        dispatch_async(DMWPCacheQueue(), ^{
                            BOOL ok = DMWPCacheWrite(DMWPCacheFile(DMWP_CACHE_DIR, pts), cacheKey, keep, scale, pts, topRead, top.darkest, top.lightest);
                            CGImageRelease(keep);
                            dispatch_async(dispatch_get_main_queue(), ^{ DMLog([NSString stringWithFormat:@"[wallpaper] its decoded copy for the next start %@", ok ? @"written" : @"could not be written"]); });
                        });
                    }
                } else if (!img && (q == gWPPlane || q == gWPTVPlane)) {
                    q.failedPath = path; q.failedFor = pts;   // (not tried again until the choice, the file or the screen's shape changes: M2)
                    BOOL darkFails = [path isEqualToString:gWPDark];
                    if (!darkFails) { q.image = nil; q.shownPath = nil; DMWPUpdateAlpha(); if (q == gWPPlane) DMMSWOurWallChanged(); }   // (no picture before it left on screen: iPadOS's shows, L1)
                    DMLog([NSString stringWithFormat:@"[wallpaper] %@ could not be read: %@", path.lastPathComponent, darkFails ? @"the light picture is shown in Dark appearance" : @"nothing drawn"]);
                }
            }
            if (img) CGImageRelease(img);
        });
    });
}
static void DMWPPlaneLaidOut(DMWPPlane *p) { if (p == gWPPlane || p == gWPTVPlane) DMWPDecodeIfNeeded(p); }

// ---- an external display's desktop (18.5: SBExternalDisplayWallpaperViewController in a window on the TV's screen) ----
static UIView *DMWPFindTVHost(NSString **note) {
    NSMutableArray *seen = [NSMutableArray array];
    for (UIScene *sc in [UIApplication sharedApplication].connectedScenes) {
        if (![sc isKindOfClass:[UIWindowScene class]]) continue;
        for (UIWindow *w in ((UIWindowScene *)sc).windows) {
            if (!w.screen || w.screen == [UIScreen mainScreen]) continue;
            UIView *v = DMWPViewOfController(w, @"SBExternalDisplayWallpaperViewController");
            if (!v) { if (seen.count < 12) [seen addObject:NSStringFromClass([w class])]; continue; }
            UIResponder *vc = v.nextResponder;
            SEL cs = NSSelectorFromString(@"wallpaperContainerView");
            id c = [vc respondsToSelector:cs] ? ((id (*)(id, SEL))objc_msgSend)(vc, cs) : nil;
            UIView *host = [c isKindOfClass:[UIView class]] && ((UIView *)c).window == w ? c : v;
            *note = [NSString stringWithFormat:@"on the external display: in %@ (%@ > SBExternalDisplayWallpaperViewController%@)", NSStringFromClass([host class]), NSStringFromClass([w class]), host == v ? @"" : @" > wallpaperContainerView"];
            return host;
        }
    }
    *note = seen.count ? [NSString stringWithFormat:@"on the external display: no wallpaper view controller in its windows (%@): not drawn there", [seen componentsJoinedByString:@", "]] : nil;
    return nil;
}
static void DMWPTVTick(void) {
    UIView *host = gWPTVHost;
    if (!gWPTVPlane || gWPTVPlane.superview != host || !host || !host.window) {
        static CFTimeInterval tried; if (CACurrentMediaTime() - tried < 1.0) return; tried = CACurrentMediaTime();
        NSString *note = nil;
        host = DMWPFindTVHost(&note);
        if (note && ![note isEqualToString:gWPTVNote]) { gWPTVNote = note; DMLog([NSString stringWithFormat:@"[wallpaper] desktop picture %@", note]); }
        if (!host) { if (gWPTVPlane) DMWPRemoveTV(@"no external display desktop now"); return; }   // (the TV gone: its picture freed)
        if (!gWPTVPlane) {
            gWPTVPlane = [[DMWPPlane alloc] initWithFrame:host.bounds];
            gWPTVPlane.contentMode = UIViewContentModeScaleAspectFill;
            gWPTVPlane.clipsToBounds = YES;
            gWPTVPlane.userInteractionEnabled = NO;
            gWPTVPlane.accessibilityIgnoresInvertColors = YES;
            gWPTVPlane.alpha = 0.0;
        }
        gWPTVHost = host;
        [host addSubview:gWPTVPlane];
    }
    if (host.subviews.lastObject != gWPTVPlane) [host bringSubviewToFront:gWPTVPlane];
    if (!CGAffineTransformIsIdentity(gWPTVPlane.transform)) gWPTVPlane.transform = CGAffineTransformIdentity;
    if (!CGRectEqualToRect(gWPTVPlane.frame, host.bounds)) gWPTVPlane.frame = host.bounds;   // (a TV doesn't turn: its desktop's own bounds)
    DMWPDecodeIfNeeded(gWPTVPlane);
}

// ---- the desktop the Mac Switcher shows (1.8.7.5 SWITCHERWALL) ----
// The Mac Switcher's background and its desktops drawn from their parts take the desktop's wallpaper (MacSwitcher.h DMMSWWallpaperBackground,
// DMMSWWallLazy). With our Desktop Picture drawn on the iPad's own screen, the desktop shows ours, not iPadOS's wallpaper under it: our picture
// view, once its picture is decoded (the light or dark one in force, the part this screen shows). Otherwise (None, not decoded yet or unreadable,
// no place found for it): nil, and iPadOS's wallpaper, which is then what the desktop shows. (Before, the switcher read iPadOS's wallpaper only,
// since the Desktop Picture came in 1.8.6: the 17.5's Mac Switcher showed iPadOS's picture over a desktop showing ours, 15 Nov.)
// Its alpha is not asked: the switcher shows desktops, and every desktop is the Home Screen's page 1 (MacSwitcher.h), which shows ours. Opened from
// another page (ours faded out there, iPadOS's wallpaper on screen), its desktops are still page 1, with ours (1.8.7.5 round 1, the review's note).
static UIImageView *DMWPDesktopPictureView(void) {
    DMWPPlane *p = gWPPlane;
    return p.image.CGImage && p.window && p.superview == gWPHost ? p : nil;   // (the view is there only while a picture is set: DMWPApplyPref, DMWPTick)
}

// ---- what the menu bar is over (1.8.7.5 round 1, the review of WHITEBAR) ----
// Our Desktop Picture is what a bar is over: its screen's picture drawn now (decoded, in its place, its window showing, on page 1 -- alpha over
// half), and on the iPad's own screen no full-screen app in front and nothing over the desktop (iPadOS's Control Center, the Cover Sheet, the App
// Switcher: their own material is behind a bar there) -- the desktop is behind the bar: the Home Screen, or windows on it. Then iPadOS's text is
// for its own wallpaper, which ours hides: the bar's text goes by the picture's top strip (StatusBar.x DMBarTextDarkFor). Else NO.
// Our own Control Center (Control Center Style Mac) is a panel under the bar with nothing behind it: the desktop stays behind the bar while it is
// open (CCPanel.h DMCCPanelLeavesDesktop); only a module of it opened expanded brings Control Center's material. Control Center counted whatever
// showed it: the text turned iPadOS's white on a light bar while our panel was open (1.8.7.5, CCMAC, iPadOS 16.7.7's check of 1.8.7.5~a01).
static BOOL DMWPBarBackdrop(UIView *fg, MSBDWPTop *top) {
    UIScreen *scr = fg.window.screen;
    BOOL tv = scr && scr != [UIScreen mainScreen];
    DMWPPlane *p = tv ? gWPTVPlane : gWPPlane;
    UIView *host = tv ? gWPTVHost : gWPHost;
    if (!p || !p.image || !p.topRead || !host || p.superview != host || !p.window || p.window.hidden || p.alpha < 0.5) return NO;
    if (!tv && (DMSMEngine() ? DMSMFrontIsFullScreen() : DMFullScreenAppInFront())) return NO;
    if (!tv && ((DMControlCenterActive() && !DMCCPanelLeavesDesktop()) || DMCoverSheetShown() || DMSwitcherVisible())) return NO;
    if (top) *top = p.top;
    return YES;
}
// The bars follow a change of it at once (a page turn, an app going full screen or back, another picture decoded, None), not at their next layout:
// asked every tick (DMNativeTick, right after DMWPTick, whichever way that tick ended). So does the screen's own bar over a full-screen window of
// the Stage Manager engine, for that window's text (StatusBar.x DMBarWindowTextOn: a window going full screen in a stage with others or back, its
// app's other style), with our picture or without one (1.8.7.6 FULLBAR).
static void DMWPBarBackdropTick(void) {
    static int was = -1;
    static const void *wasImage, *wasTVImage;
    static UIColor *wasInk, *wasTVInk;
    UIView *bar = nil, *tvBar = nil;
    for (UIView *fg in gAllBarCopies.allObjects) {
        UIScreen *scr = fg.window.screen;
        if (!scr) continue;
        if (scr == [UIScreen mainScreen]) { if (!bar) bar = fg; } else if (!tvBar) tvBar = fg;
    }
    int now = (bar && DMWPBarBackdrop(bar, NULL) ? 1 : 0) | (tvBar && DMWPBarBackdrop(tvBar, NULL) ? 2 : 0);
    const void *image = (__bridge const void *)gWPPlane.image, *tvImage = (__bridge const void *)gWPTVPlane.image;
    UIColor *ink = bar ? DMBarWindowTextOn(bar.window.screen, NULL) : nil, *tvInk = tvBar ? DMBarWindowTextOn(tvBar.window.screen, NULL) : nil;
    if (now == was && (!(now & 1) || image == wasImage) && (!(now & 2) || tvImage == wasTVImage) && (ink == wasInk || [ink isEqual:wasInk]) && (tvInk == wasTVInk || [tvInk isEqual:wasTVInk])) return;
    was = now; wasImage = image; wasTVImage = tvImage; wasInk = ink; wasTVInk = tvInk;
    for (UIView *fg in gAllBarCopies.allObjects) [fg setNeedsLayout];
}

// ---- every tick (DMNativeTick, 0.2 s): in place while set, gone when not ----
static BOOL gWPEarly = NO;   // (the start-up look runs the tick: its place is looked for at every pass, not once a second -- DMWPStartEarly)
static void DMWPTick(void) {
    if (!gWPRead) DMWPApplyPref();
    if (!gWPLight || DMCtorSkip("wallpaper")) { if (gWPPlane || gWPTVPlane) DMWPRemove(@"off"); DMWPWatchScroll(nil); return; }
    DMWPTVTick();      // (an external display's desktop: the same picture, KT 10 Nov)
    UIView *host = gWPHost;
    if (!gWPPlane || gWPPlane.superview != host || !host || !host.window) {
        static CFTimeInterval tried; if (!gWPEarly && CACurrentMediaTime() - tried < 1.0) return; tried = CACurrentMediaTime();
        BOOL shared = NO; NSString *note = nil;
        host = DMWPFindHost(&shared, &note);
        if (![note isEqualToString:gWPHostNote]) { gWPHostNote = note; DMLog([NSString stringWithFormat:@"[wallpaper] desktop picture %@", note]); }
        if (!host) return;
        if (!gWPPlane) {
            gWPPlane = [[DMWPPlane alloc] initWithFrame:host.bounds];
            gWPPlane.contentMode = UIViewContentModeScaleAspectFill;   // (while a turned screen's part is decoded, the last one fills the screen)
            gWPPlane.clipsToBounds = YES;
            gWPPlane.userInteractionEnabled = NO;
            gWPPlane.accessibilityIgnoresInvertColors = YES;   // (a picture: Smart Invert leaves it, as it leaves the wallpaper)
            gWPPlane.alpha = 0.0;
        }
        gWPPlane.sharedVariant = shared;
        if (shared) DMWPWatchLock();
        gWPHost = host;
        [host addSubview:gWPPlane];
    }
    if (host.subviews.lastObject != gWPPlane) [host bringSubviewToFront:gWPPlane];   // (a view iPadOS adds to its variant later goes under ours)
    DMWPFollowTurn(gWPPlane, host);   // (the interface's shape and turn, as PosterBoard's poster has them)
    {   // (page 1's list and its scroll view: kept, looked for again when gone, as the desktop does -- Desktop.h DMDesktopFindPageOne)
        UIView *list = gWPPageOne;
        static CFTimeInterval checked;
        if (!list || !list.window || ![list.superview isKindOfClass:[UIScrollView class]] || CACurrentMediaTime() - checked > 2.0) {
            checked = CACurrentMediaTime();
            // (while SpringBoard starts, its icon controller only once page 1's icon list is in a window -- the desktop's start-up look's rule;
            //  until then ours counts as on page 1, where the Home Screen opens)
            UIView *found = gDMWatcherStarted || DMDesktopPageOneOnScreen() ? DMDesktopFindPageOne() : nil;
            if (found) { gWPPageOne = found; DMWPWatchScroll((UIScrollView *)found.superview); }
        }
    }
    DMWPDecodeIfNeeded(gWPPlane);
    DMWPUpdateAlpha();
}

// ---- right after a respring: in SpringBoard's first frame (1.8.9.7, KT 8 Dec) ----
// From the start (MacStatusBar's %ctor, when it is loaded: MSBDWallpaperStartAtLoad), while a picture is chosen: as the main run loop is entered and
// at every pass of it, right before Core Animation commits (so in the same frame as SpringBoard's own wallpaper window), the tick runs until the
// picture is in its place; from then every 0.1 s, as the watcher's tick would, until that tick takes over (it starts 8 s after SpringBoard) -- or 20 s.
// The entry counts (1.8.9.8): on 15.6.1 SpringBoard makes its wallpaper window while it launches, before its main run loop first runs, and UIKit
// commits that first frame itself at the run loop's first entry (a +[CATransaction flush] in a block the run loop performs, before the main queue
// is served). The look used to start on the main queue's first turn, right after that commit, and the main thread then stayed busy ~0.45 s before
// the next one: iPadOS's own wallpaper showed for ~0.5 s (iPadOS 15.6.1, 9 Dec, debug trace). An observer added at load runs at that entry,
// before the flush.
// Nothing of SpringBoard's is asked before its wallpaper window is in the window list (the windows only: issue #1). The picture itself comes from
// its decoded copy (DMWPCacheTake), so it is there at once; without one it is decoded as before, from this moment rather than 8 s later.
static CFRunLoopObserverRef gWPEarlyObs;
static CFTimeInterval gWPEarlyStart = 0, gWPEarlyLast = 0;
static BOOL DMWPWallpaperWindowUp(void) {   // (SpringBoard's wallpaper window on the iPad's own screen: common/DesktopPictureCache.h DMWPIsWallpaperWindowClass)
    for (UIWindow *w in DMAllWindows())
        if (DMWPIsWallpaperWindowClass(NSStringFromClass([w class])) && (!w.screen || w.screen == [UIScreen mainScreen])) return YES;
    return NO;
}
static void DMWPEarlyStop(NSString *why) {
    if (!gWPEarlyObs) return;
    CFRunLoopRemoveObserver(CFRunLoopGetMain(), gWPEarlyObs, kCFRunLoopCommonModes);
    CFRelease(gWPEarlyObs);
    gWPEarlyObs = NULL;
    DMLog([NSString stringWithFormat:@"[wallpaper] start-up look stopped %.2f s after it began: %@", CACurrentMediaTime() - gWPEarlyStart, why]);
}
static void DMWPEarlyPass(CFRunLoopActivity act) {   // (act: the run loop's activity it runs at, 0 when called directly -- for the log)
    CFTimeInterval now = CACurrentMediaTime();
    if (gDMWatcherStarted || now - gWPEarlyStart > 20.0) { DMWPEarlyStop(gDMWatcherStarted ? @"the watcher's tick keeps it" : @"20 s"); return; }
    BOOL inPlace = gWPPlane && gWPHost && gWPPlane.superview == gWPHost && gWPPlane.window;
    if (inPlace && now - gWPEarlyLast < 0.1) return;   // (in its place: kept there every 0.1 s, as the watcher's tick would)
    if (!inPlace && ![UIApplication sharedApplication]) return;   // (a run of the main run loop before UIApplication exists, the observer being added at load: nothing asked)
    if (!inPlace && !DMWPWallpaperWindowUp()) return;   // (SpringBoard's wallpaper window not made yet: nothing of SpringBoard's asked)
    gWPEarlyLast = now;
    BOOL had = gWPPlane.image != nil;
    gWPEarly = YES;
    DMWPTick();
    gWPEarly = NO;
    if (!had && gWPPlane.image) DMLog([NSString stringWithFormat:@"[wallpaper] desktop picture in place %.2f s after the start-up look began, %@ (alpha %.2f)", now - gWPEarlyStart,
                                          act == kCFRunLoopEntry ? @"as the main run loop is entered" : act ? @"before a commit" : @"at once", gWPPlane.alpha]);
    if (!gWPLight) DMWPEarlyStop(@"Desktop Picture is None");
}
// The look's observer (one): as the main run loop is entered and before every commit, in every mode. Its handler runs only then, never inside
// dyld's loading (tools/ctornouikit-walk.py).
static BOOL DMWPEarlyWatch(void) {
    DM_FEATURE_MARK("desktop-picture-at-start");
    gWPEarlyObs = CFRunLoopObserverCreateWithHandler(kCFAllocatorDefault, kCFRunLoopEntry | kCFRunLoopBeforeWaiting | kCFRunLoopExit, true, 1990000,   // (Core Animation commits at 2000000)
                                                     ^(CFRunLoopObserverRef o, CFRunLoopActivity a) { DMWPEarlyPass(a); });
    if (!gWPEarlyObs) return NO;
    CFRunLoopAddObserver(CFRunLoopGetMain(), gWPEarlyObs, kCFRunLoopCommonModes);
    return YES;
}
// From MacStatusBar's %ctor (MSBDWallpaperStartAtLoad), inside dyld's loading, before SpringBoard's main run loop has run: only the setting's value
// is read (is a picture chosen at all) and the observer added -- nothing else looked at, not even the windows. The choice is read in full
// (DMWPApplyPref, in DMWPTick) at the observer's first look, at the run loop's first entry.
static BOOL DMWPChosenAtLoad(void) {
    CFPreferencesAppSynchronize(MSB_DOMAIN);
    CFPropertyListRef v = CFPreferencesCopyValue((__bridge CFStringRef)@(kMSBDWallpaperPathKey), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    BOOL chosen = v && CFGetTypeID(v) == CFStringGetTypeID() && [(__bridge NSString *)v isAbsolutePath];   // (None, the crash guard's "none": not)
    if (v) CFRelease(v);
    return chosen;
}
static void DMWPStartAtLoad(void) {
    if (gWPEarlyObs || gWPEarlyStart > 0 || DMCtorSkip("wallpaper")) return;
    gWPEarlyStart = CACurrentMediaTime();
    if (DMWPChosenAtLoad()) DMWPEarlyWatch();   // (None: nothing made, nothing watched)
}
// The main queue's first turn (MSBDDesktopStartEarly), where the start at load did not happen: the choice read and a look at once.
// (out of line: the bridge below calls it, and the crash map must find its code as the Desktop Picture's, not as the desktop's icons')
__attribute__((noinline)) static void DMWPStartEarly(void) {
    if (gWPEarlyObs || gWPEarlyStart > 0 || DMCtorSkip("wallpaper")) return;
    gWPEarlyStart = CACurrentMediaTime();
    DMWPApplyPref();
    if (!gWPLight) return;   // (None: nothing made, nothing watched)
    if (DMWPEarlyWatch()) DMWPEarlyPass(0);
}
// ==== end DesktopWallpaper ====

// ==== LockFirstPage (merged from statusbar/LockFirstPage.h) ====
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
// Whether UIKit's own scroll event drives this pan (a pointer's scroll), asked as Dock.x's Swipe Down asks it: -[UIGestureRecognizer
// _activeEventOfType:] with UIEventTypeScroll (10), its type encoding checked first. Where it cannot be asked, the pan is taken as a finger's
// (the rule as before 1.8.9.6); the scroll clamp below holds page 1 either way.
__attribute__((noinline)) static BOOL DMLockFirstPagePanIsPointerScroll(UIGestureRecognizer *gr) {
    SEL ae = NSSelectorFromString(@"_activeEventOfType:");
    Method m = gr ? class_getInstanceMethod(object_getClass(gr), ae) : NULL;
    int askable = m && !strcmp(method_getTypeEncoding(m) ?: "", "@24@0:8q16");
    id scroll = askable ? ((id (*)(id, SEL, long long))objc_msgSend)(gr, ae, 10) : nil;
    return MSBDLockFirstPagePanIsPointerScroll(askable, scroll != nil) != 0;
}
__attribute__((noinline)) static BOOL DMLockFirstPageShouldBlockScrollGesture(UIScrollView *sv, UIGestureRecognizer *gr) {
    if (!gLockFirstPage || !sv || !gr || gr != sv.panGestureRecognizer) return NO;
    UIView *fv = DMLockFirstPageOwnerRootView(sv);
    if (!DMLockFirstPageActiveForRootView(fv)) return NO;
    double page1X = 0.0; int rtl = 0;
    if (!DMLockFirstPageMetricsForRootView(fv, sv, &page1X, &rtl)) return NO;
    UIPanGestureRecognizer *pan = (UIPanGestureRecognizer *)gr;
    CGPoint tr = [pan translationInView:sv];
    CGPoint vel = [pan velocityInView:sv];
    int today = DMLockFirstPageTodayOnHomeScreen(fv) ? 1 : 0;
    if (DMLockFirstPagePanIsPointerScroll(pan)) {   // (1.8.9.6: a mouse wheel or a trackpad's two fingers, no finger on the pan)
        if (MSBDLockFirstPageBlockPointerScrollBegin(sv.contentOffset.x, page1X, rtl, tr.x, tr.y, vel.x, vel.y, today)) {
            DM_FEATURE_MARK("lock-first-page-pointer-scroll");
            return YES;
        }
        return NO;
    }
    if (MSBDLockFirstPageBlockPanBegin(sv.contentOffset.x, page1X, rtl, tr.x, tr.y, vel.x, vel.y, today)) {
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

// The Home Screen's own paging scroll view: the root folder view's scrollView, or an SBIconScrollView where that cannot be asked (never another
// scroll view the root folder view is the delegate of).
static BOOL DMLockFirstPageIsPagingScrollView(UIView *fv, UIScrollView *sv) {
    if (fv && [fv respondsToSelector:NSSelectorFromString(@"scrollView")]) {
        id own = DMCall(fv, @"scrollView");
        if (own) return own == sv;
    }
    return gLFPIconScrollViewClass && [sv isKindOfClass:gLFPIconScrollViewClass];
}

// Every move of the Home Screen's paging scroll view toward page 2+ is held at page 1, whatever drives it. Up to 1.8.9.5 only a finger's (tracking,
// dragging, decelerating): an animated move with no finger on it passed (iPadOS 16.7.7: one mouse wheel click slid page 1 away). The Today View's
// side stays free; the set below calls this once more, at page 1 then (nothing to do).
__attribute__((noinline)) static void DMLockFirstPageClampScroll(UIView *fv, UIScrollView *sv) {
    if (!sv || !DMLockFirstPageActiveForRootView(fv) || !DMLockFirstPageIsPagingScrollView(fv, sv)) return;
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
        SEL pcSel = NSSelectorFromString(@"pageControl");
        id pc = [fv respondsToSelector:pcSel] ? DMCall(fv, @"pageControl") : nil;
        if ([pc isKindOfClass:[UIPageControl class]] && ((UIPageControl *)pc).currentPage != 0) {
            ((UIPageControl *)pc).currentPage = 0;
        }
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

// Whether Fix View to First Page holds the Home Screen this view is on, now (1.8.9.6). The Dock's Swipe
// Down asks it, through MSBDLockFirstPageHoldsHome, for a pointer's scroll down on the Home Screen's search view (dock/Dock.x, dock/SwipeDownRule.h):
// held, page 1 is a fixed desktop and a mouse wheel or a trackpad's two fingers open no App Library there. The Home Screen is the root folder view the
// view sits in, else the Home Screen's own root folder view when the view shares its window; held = on, and neither jiggle mode, page management, an
// icon drag nor an external screen (DMLockFirstPageActiveForRootView, as for every other Fix View rule). No view, or switched off: NO.
__attribute__((noinline)) static BOOL DMLockFirstPageHoldsHomeOf(UIView *v) {
    if (!gLockFirstPage || !v) return NO;
    UIView *fv = nil;
    for (UIView *p = v.superview; p && !fv; p = p.superview) if (gLFPRootFolderViewClass && [p isKindOfClass:gLFPRootFolderViewClass]) fv = p;
    if (!fv) {
        UIView *home = DMLockFirstPageMainRootFolderView();
        if (home && v.window && home.window == v.window) fv = home;
    }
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
    DMLockFirstPageClampScroll(self, sv);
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
#undef MSBD_LOCK_FIRST_PAGE_MENU_ROW
#define MSBD_LOCK_FIRST_PAGE_MENU_ROW(items, btn) DMLockFirstPagePrependMenuRow((items), (btn))

// A View menu of the app in front (309, KT 17 Dec: Fix View to First Page with anything in front, as the desktop's and Finder's View menus have
// it): the app's own View rows, then a divider and Fix View to First Page at the end, as a Mac adds its own View items (Enter Full Screen) after
// an app's; a View menu of ours (no View of the app's: AppMenuRules.h MSBDAppMenuOursView) shows it alone. The iPad's bar only: the Home Screen it
// keeps is the iPad's, so another display's bar shows the app's rows as they are (as Finder's View menu there, DMLockFirstPagePrependMenuRow).
__attribute__((noinline)) static NSArray *DMLockFirstPageViewMenuRows(NSArray *appRows, UIButton *btn) {
    if (DMExternalScreenOf(btn) != nil) return appRows ?: @[];
#if MSBD_EXT15 && !defined(MSBD_LOCK_FIRST_PAGE_SIM)
    if (DM_EXT15 && MSBExt15IsTVView(btn)) return appRows ?: @[];   // (the iPadOS 15 TV desktop's bar: the Home Screen the row keeps is the iPad's)
#endif
    NSMutableArray *items = [NSMutableArray arrayWithArray:appRows ?: @[]];
    while (items.count && items.lastObject == [NSNull null]) [items removeLastObject];
    NSUInteger appCount = items.count;
    DMRow *r = [[DMRow alloc] initWithTitle:@MSBD_LOCK_FIRST_PAGE_TITLE enabled:YES handler:DMCloseThen(^{
        DMLockFirstPageSetFromMenu(!gLockFirstPage);
    })];
    r.checked = gLockFirstPage;
    if (items.count) [items addObject:[NSNull null]];
    [items addObject:r];
    DMLog([NSString stringWithFormat:@"[lockpage] View menu: Fix View to First Page (%@) %@", gLockFirstPage ? @"on" : @"off",
           appCount ? [NSString stringWithFormat:@"after the app's %lu rows", (unsigned long)appCount] : @"alone (View of ours)"]);   // (counts, not the rows: user content)
    return items;
}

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
#if MSBD_EXT15
    // (opened on an external display's bar: the rows are for that display's desktop -- its icons, its Clean Up; the Home Screen is the iPad's)
    BOOL theirs = NO, onDisplay = DM_DISPDESK && MSBDDisplayDesktopViewMenu(&theirs);
    if (onDisplay) hasItems = ready && gDesktopOn && theirs;
#endif
    int count = MSBDDesktopViewBuildRows(ready ? 1 : 0, gDesktopOn ? 1 : 0, hasItems ? 1 : 0, gDesktopHideNames ? 1 : 0, gDesktopNotesOn ? 1 : 0, ids, 16);
    NSMutableArray *items = [NSMutableArray array];
    for (int i = 0; i < count && i < 16; i++) {
        int idv = ids[i];
#if MSBD_EXT15
        if (onDisplay && (idv == kMSBDDesktopViewFixFirstPage || (idv == kMSBDDesktopViewDivider && !items.count))) continue;
#endif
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
#if MSBD_EXT15
                if (DM_DISPDESK && MSBDDisplayDesktopCleanUp(onDisplay)) return;
#endif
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
#if MSBD_EXT15
                if (onDisplay && MSBDDeskHideIcons()) return;   // (a display with a switch of its own: the iPad keeps its icons)
#endif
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
#if MSBD_EXT15
    if (DM_DISPDESK) MSBDDisplayDesktopViewMenuFrom(btn);
#endif
    DMPresentMenu(btn, kViewLabelKey, kViewPillKey, DMFinderDesktopViewBuildMenuItems());
#if MSBD_EXT15
    if (DM_DISPDESK) MSBDDisplayDesktopViewMenuFrom(nil);
#endif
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
// ==== end LockFirstPage ====

// ==== M12 Module Entry Points & Explicit Seams ====
MSBD_INTERNAL DMDesktop *MSBDDesktopForDisplay(NSString *displayKey) {
    if (!displayKey.length || [displayKey isEqualToString:@"builtin"]) return gDesktop;
    return gDesktopsByDisplay[displayKey];
}

MSBD_INTERNAL void MSBDDesktopSetForDisplay(NSString *displayKey, DMDesktop *desktop) {
    if (!displayKey.length || [displayKey isEqualToString:@"builtin"]) {
        gDesktop = desktop;
        return;
    }
    if (!gDesktopsByDisplay) gDesktopsByDisplay = [NSMutableDictionary dictionary];
    if (desktop) gDesktopsByDisplay[displayKey] = desktop;
    else [gDesktopsByDisplay removeObjectForKey:displayKey];
}

MSBD_INTERNAL void MSBDDockLevelSetReason(NSString *reason, BOOL on, CGFloat low) {
    if (!reason.length) return;
    DMDesktopDockUnder(reason, on, low);
}

MSBD_INTERNAL BOOL MSBDDockLevelHasReason(NSString *reason) {
    return reason.length > 0 && [gDockUnderReasons containsObject:reason];
}

MSBD_INTERNAL BOOL MSBDDockLevelIsActive(void) {
    return DMDesktopDockIsUnder();
}

MSBD_INTERNAL void MSBDDesktopStartEarly(void) { DMWPStartEarly(); DMDesktopStartEarly(); }   // (the Desktop Picture, then the icons: both in the first frames -- 1.8.9.7;
                                                                                              //  the picture's look has normally begun at load already, 1.8.9.8)
MSBD_INTERNAL void MSBDDesktopApplyPref(void) { DMDesktopApplyPref(); }
MSBD_INTERNAL void MSBDDesktopApplyPrefs(const void *prefs) { (void)prefs; DMDesktopApplyPref(); }
MSBD_INTERNAL void MSBDDesktopAreaChanged(NSString *displayKey) { [MSBDDesktopForDisplay(displayKey) setNeedsLayout]; }
MSBD_INTERNAL void MSBDDesktopTick(void) { DMDesktopTick(); }
MSBD_INTERNAL UIView *MSBDDesktopFindPageOne(void) { return DMDesktopFindPageOne(); }

MSBD_INTERNAL BOOL MSBDDesktopIsTyping(void) { return DMDesktopTypingNow(); }
MSBD_INTERNAL void MSBDDesktopEndTyping(NSString *why) { DMDesktopTypingEnd(why); }
MSBD_INTERNAL void MSBDDesktopTypingSwitcherEvent(long long mode) { DMDesktopTypingSwitcherEvent(mode); }
MSBD_INTERNAL BOOL MSBDDesktopTypingTakes(CGPoint sp, UIScreen *screen) { return DMDesktopTypingTakes(sp, screen); }
MSBD_INTERNAL BOOL MSBDDesktopTypingTouch(UITouch *t, BOOL *onGrip) { return DMDesktopTypingTouch(t, onGrip); }

MSBD_INTERNAL BOOL MSBDDesktopShownAtScreen(CGPoint sp) { return DMDesktopShownAtScreen(sp); }
MSBD_INTERNAL CGFloat MSBDDesktopWindowLevel(void) { return DMDesktopWindowLevel(); }
MSBD_INTERNAL BOOL MSBDDesktopHasKeysNow(void) { return DMDesktopHasKeysNow(); }
MSBD_INTERNAL void MSBDDesktopYieldKeys(void) { DMDesktopYieldKeys(); }
MSBD_INTERNAL void MSBDDesktopKeysForLock(BOOL locked) { DMDesktopKeysForLock(locked); }
MSBD_INTERNAL BOOL MSBDDesktopOwnKeyboard(void) { return DMDesktopOwnKeyboard(); }
MSBD_INTERNAL BOOL MSBDDesktopPointerTouch(UITouch *t, UIEvent *e) { return DMDesktopPointerTouch(t, e); }
MSBD_INTERNAL NSString *MSBDDesktopFolderAt(CGPoint sp, UIView **icon) { return DMDesktopFolderAt(sp, icon); }
MSBD_INTERNAL void MSBDDesktopTakeDrop(DMFDrag *d, CGPoint sp, NSString *dest, BOOL ontoFolderIcon) { DMDesktopTakeDrop(d, sp, dest, ontoFolderIcon); }
MSBD_INTERNAL void MSBDKeyboardDockWatch(void) { DMKeyboardDockWatch(); }

MSBD_INTERNAL void MSBDDeskVolDrivesChanged(NSArray<NSDictionary *> *drives, BOOL first) { DMDeskVolDrivesChanged(drives, first); }
MSBD_INTERNAL BOOL MSBDDeskVolShowGetInfo(DMFinderItem *it, DMFinderWindow *win) { return DMDeskVolShowGetInfo(it, win); }
MSBD_INTERNAL void MSBDDeskVolNoteExpectedEject(NSString *root) { DMDeskVolNoteExpectedEject(root); }
MSBD_INTERNAL BOOL MSBDDeskVolConfirmMultiPartitionEject(NSString *root, NSString *name, void (^proceed)(void)) { return DMDeskVolConfirmMultiPartitionEject(root, name, proceed); }
MSBD_INTERNAL void MSBDDeskVolEjectStateChanged(void) { DMDeskVolEjectStateChanged(); }

MSBD_INTERNAL void MSBDStickyNotesApplyPref(void) {
    BOOL notes = DMStickyPref();
    if (notes != gDesktopNotesOn) {
        gDesktopNotesOn = notes;
        [MSBDDesktopForDisplay(nil) dm_notePrefChanged];
    }
}
MSBD_INTERNAL void MSBDStickyEnd(NSString *why) { DMStickyEnd(why); }
MSBD_INTERNAL void MSBDStickyFlush(void) { DMStickyFlush(); }
MSBD_INTERNAL void MSBDStickyPutBack(NSString *path, void (^done)(NSError *e)) { DMStickyPutBack(path, done); }
MSBD_INTERNAL void MSBDStickyUndoTrash(NSArray<NSArray<NSString *> *> *pairs, DMFinderWindow *window) { DMStickyUndoTrash(pairs, window); }

MSBD_INTERNAL void MSBDWallpaperApplyPref(void) { DMWPApplyPref(); }
MSBD_INTERNAL void MSBDWallpaperTick(void) { DMWPTick(); }
MSBD_INTERNAL void MSBDWallpaperStartAtLoad(void) { DMWPStartAtLoad(); }   // (MacStatusBar's %ctor: the Desktop Picture's start-up look, 1.8.9.8)
MSBD_INTERNAL void MSBDWallpaperBarBackdropTick(void) { DMWPBarBackdropTick(); }
MSBD_INTERNAL BOOL MSBDWallpaperBarBackdrop(UIView *fg, MSBDWPTop *top) { return DMWPBarBackdrop(fg, top); }
MSBD_INTERNAL UIImageView *MSBDWallpaperDesktopPictureView(void) { return DMWPDesktopPictureView(); }
MSBD_INTERNAL BOOL MSBDWallpaperIsDarkOn(NSString *displayKey) {
    DMWPPlane *p = (!displayKey.length || [displayKey isEqualToString:@"builtin"]) ? gWPPlane : gWPTVPlane;
    return DMWPDarkNow(p);
}

MSBD_INTERNAL void MSBDLockFirstPageApplyPref(void) { DMLockFirstPageApplyPref(); }
// The Dock's Swipe Down asks it for a pointer's scroll down (dock/Dock.x, found with dlsym; 1.8.9.6): Fix View to First Page holds that Home Screen.
__attribute__((visibility("default"))) BOOL MSBDLockFirstPageHoldsHome(UIView *v) { return DMLockFirstPageHoldsHomeOf(v); }
MSBD_INTERNAL void MSBDLockFirstPagePrependMenuRow(NSMutableArray *items, UIButton *btn) { DMLockFirstPagePrependMenuRow(items, btn); }
MSBD_INTERNAL NSArray *MSBDLockFirstPageViewMenuRows(NSArray *appRows, UIButton *btn) { return DMLockFirstPageViewMenuRows(appRows, btn); }   // (309: the app menus' View, AppMenus.h)
MSBD_INTERNAL void MSBDFinderDesktopViewMenuOpen(UIButton *btn) { DMFinderDesktopViewMenuOpen(btn); }

#if MSBD_EXT15
#include "MSBDDesktopDisplay.h"   // (the desktop's icons and sticky notes on an external display: this file's classes, on that display)
#endif

#if DEBUG
MSBD_INTERNAL NSString *MSBDStickyAXDumpValue(UIView *v) { return DMStickyAXDumpValue(v); }
MSBD_INTERNAL BOOL MSBDLockFirstPageTrigger(NSString *cmd) { return DMLockFirstPageTrigger(cmd); }
#endif
