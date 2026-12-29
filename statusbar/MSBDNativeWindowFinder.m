// FEATURE: finder-native
// MSBDNativeWindowFinder.m -- Shared DMNativeWindow chrome, Finder, Quick Look, TextEdit, Drive Eject/Style, Dock Trash & iCleaner (Wave 1 M11).

#import "MSBDNativeWindowFinder.h"
#import <UIKit/UIGestureRecognizerSubclass.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import <dlfcn.h>
#import <mach-o/dyld.h>
#import <notify.h>
#import <sys/sysctl.h>
#import <sys/time.h>

#if TARGET_OS_MACCATALYST || defined(MSBD_MAC_UNIT_TEST)
static inline void MSHookMessageEx(Class cls, SEL sel, IMP hook, IMP *old) {
    if (!cls || !sel || !hook) return;
    Method m = class_getInstanceMethod(cls, sel);
    if (!m) return;
    IMP prev = method_setImplementation(m, hook);
    if (old) *old = prev;
}
#else
#include <substrate.h>
#endif

#include "../common/Composing.h"   // (an input method's own keys)
#include "../common/CommandKey.h"   // (which key a Command letter means in the layout in use, 770)
#include "../common/OneHand.h"   // (one hand moves a window at a time)
#include "../common/IdlePulse.h"   // (once a second by the clock, not by counting ticks: MSBDIdleEvery)
#include "../common/VersionGate.h"
#include "../common/CrashGuard.h"
#include "../common/CrashStep.h"
#ifdef MSBD_M11_UNIT_TEST
extern int (*gMSBDTestGuardActionFn)(void);
extern const char *gMSBDTestGuardRecordPath;
extern void (*gMSBDTestDrawFolderObserver)(void);
extern void (*gMSBDTestNativeFocusFn)(BOOL take);
extern id (*gMSBDTestICleanReadFn)(void);
extern void (*gMSBDTestICleanWriteFn)(NSDictionary *rec);
extern double (*gMSBDTestICleanNowFn)(void);
extern BOOL (*gMSBDTestICleanCrashFn)(double since);
extern void (*gMSBDTestICleanPanelFn)(int state, NSString *text, BOOL offerRespring);
extern int gMSBDTestICleanPid;
extern int (*gMSBDTestClonefileFn)(const char *src, const char *dst, uint32_t flags);
extern BOOL (*gMSBDTestCoordinatedFn)(NSString *path);
extern void (*gMSBDTestCopiedFn)(void);
extern int gMSBDTestWrittenOut;
extern int gMSBDTestJobs;
extern void (*gMSBDTestShowMenuFn)(UIMenu *menu, CGPoint sp);
extern int gMSBDTestDriveCanEject;
extern BOOL gMSBDTestFinderAlwaysWritable;
extern BOOL gMSBDTestDisableOpenWith;
extern BOOL gMSBDTestSkipOpenWithIndex;
extern BOOL gMSBDTestIdentitySort;
extern NSArray<DMFinderItem *> *(*gMSBDTestFinderListFn)(NSString *path, BOOL hidden, NSError **err);
extern DMFinderItem *(*gMSBDTestFinderItemForFn)(NSString *path);
extern UIImage *(*gMSBDTestFinderThumbFn)(DMFinderItem *it, CGFloat side, void (^done)(void));
extern NSArray<NSDictionary *> *(*gMSBDTestDriveTargetsFn)(DMFinderWindow *f);
extern void (*gMSBDTestDriveEjectWinFn)(DMFinderWindow *f);
#undef MSBD_GUARD_RECORD
#define MSBD_GUARD_RECORD (gMSBDTestGuardRecordPath ? gMSBDTestGuardRecordPath : "/var/mobile/Library/Preferences/com.besiktasliseba.macstatusbar.guard.txt")
#define MSBDStepGuardAction() (gMSBDTestGuardActionFn ? gMSBDTestGuardActionFn() : 0)
#endif
#include "../common/UpdateCheck.h"
#include "../common/AlertQueue.h"
#include "../common/MacPointerActive.h"
#include "../common/ReduceMotion.h"
#include "../common/LightFeel.h"   // (the red light's dot for unsaved changes)
#include "../common/GuidedAccess.h"
#include "../common/AXText.h"
#include "../common/ShownWords.h"   // (our names as shown, apart from the keys)
#include "../common/FocusLock.h"
#include "../common/LockedKeys.h"   // (whose a hardware key is while the Lock Screen or the Cover Sheet shows)
#include "../common/AppBridgeRoute.h"
#include "../common/FinderFolders.h"
#include "../common/HiddenApps.h"   // (D54: the hidden apps, one rule)
#include "../common/ScrollTurn.h"
#include "../common/NativeTurn.h"
#include "../common/MenuBarHeight.h"
#include "../common/MenuBarSize.h"
#include "../common/PixelGrid.h"
#include "../common/DockSide.h"
#include "../common/DisplayPrefs.h"
#import "MSBDGenie.h"
#import "MSBDTilePlace.h"
#include "../common/ZoomStill.h"   // (MSBD_FB06_SHIPPED: our windows' minimize and restore move as the app windows' do, FB06 part A)
#include "TitleBarRule.h"
#include "WindowSnap.h"
#include "../common/AppIconFormat.h"   // (E33: an app's icon from the small size when it is shown at 29 pt or less)
#include "../common/FinderSideCell.h"   // (Finder's sidebar rows: one icon slot, one name edge -- 220)

@interface LSApplicationWorkspace : NSObject
+ (instancetype)defaultWorkspace;
- (BOOL)openSensitiveURL:(NSURL *)url withOptions:(NSDictionary *)options;
- (BOOL)openApplicationWithBundleID:(NSString *)bundleID;
@end

@interface DMDesktopItemView : UIView
@property (nonatomic, strong) DMFinderItem *item;
@end
// (crash map: code that came from files other than Finder.h, NativeWindow.h, TextWindow.h and DriveEject.h is in "// ==== SECTION: <old file> ===="
//  blocks: tools/make-crashmap.py maps it by its old file name, so a crash there switches off what it switched off before the move)
static BOOL gNativeAway = NO;
static BOOL gFinderOn = NO;
static NSInteger gDMOurPasteChangeCount = -1;
static _Atomic int gDMNativeScrollTurn = 0, gDMNativePinnedScrollTurn = 0;
// ==== SECTION: StatusBar.x ====
static void DMNoteOwnPasteboardCopy(void) {
    @try { gDMOurPasteChangeCount = [UIPasteboard generalPasteboard].changeCount; } @catch (id e) {}
}
// ==== END SECTION: StatusBar.x ====
// ---- Bridges to Core / Desktop / Window subsystems via MSBDCoreInternal.h ----
#define gDMInCtor MSBDIsInCtor()
#define DMCtorSkip(step) MSBDCtorSkip(step)
#define kLightGroupKey MSBDCoreLightGroupKey()
#define kOverlayEscapeKey MSBDCoreOverlayEscapeKey()
#define gOverlay MSBDCoreOverlayView()
#define gMenuWindow MSBDCoreMenuWindow()
#define gMenuRotator MSBDCoreMenuRotator()
#define gDockMenuOpen MSBDCoreIsDockMenuOpen()
#define gDockMenuWindow MSBDCoreDockMenuWindow()
#define gHomeFolder (*MSBDCoreHomeFolderStatePtr())
#define gWindowsHiddenForLibrary MSBDCoreWindowsHiddenForLibrary()
#define gDesktop MSBDCoreDesktopView()

static inline id DMCall(id obj, NSString *name) { return MSBDCall(obj, name); }
static inline SBApplication *DMFrontApp(void) { return MSBDFrontApp(); }
static inline void DMOpenApp(NSString *bundleID) { MSBDOpenApp(bundleID); }
static inline void DMAXScreenChanged(id element) { MSBDCoreAXScreenChanged(element); }
static inline SBApplication *DMActiveApp(void) { return MSBDCoreActiveApp(); }
static inline NSArray<UIView *> *DMAerialStages(void) { return MSBDCoreAerialStages(); }
static inline NSArray<UIWindow *> *DMAllWindows(void) { return MSBDCoreAllWindows(); }
static inline BOOL DMAppInstalled(NSString *bundleID) { return MSBDCoreAppInstalled(bundleID); }
static inline NSString *DMBoolStr(id obj, NSString *name) { return MSBDCoreBoolStr(obj, name); }
static inline NSString *DMBundleOfSceneID(id scene) { return MSBDCoreBundleOfSceneID(scene); }
static inline void DMCloseOverlay(void) { MSBDCoreCloseOverlay(); }
static inline dispatch_block_t DMCloseThen(dispatch_block_t action) { return MSBDCoreCloseThen(action); }
static inline void DMDeliverURLToWindow(NSString *bundleID, NSURL *url, int attempt) { MSBDCoreDeliverURLToWindow(bundleID, url, attempt); }
static inline UIButton *DMDialogButton(NSString *title, BOOL bold, UIColor *color, CGRect frame, dispatch_block_t action) { return MSBDCoreDialogButton(title, bold, color, frame, action); }
static inline int DMDockSideNow(CGSize screen) { return MSBDWin_DMDockSideNow(screen); }
static inline CGRect DMDockSideKept(CGRect window, unsigned how) { return MSBDCoreDockSideKept(window, how); }
static inline UIWindow *DMExtMenuWindowFor(UIView *fg) { return MSBDCoreExtMenuWindowFor(fg); }
static inline id DMFindJailbreakFolderIcon(NSString **nameOut) { return MSBDCoreFindJailbreakFolderIcon(nameOut); }
static inline NSString *DMFinderICleanAfterBlocker(void) { return MSBDCoreFinderICleanAfterBlocker(); }
static inline id DMFrontBoardSceneForBundle(NSString *bundleID) { return MSBDCoreFrontBoardSceneForBundle(bundleID); }
static inline BOOL DMGARefuses(NSString *what) { return MSBDCoreGARefuses(what); }
static inline BOOL DMHasHomeIcon(NSString *bundleID) { return MSBDCoreHasHomeIcon(bundleID); }
static inline void DMHomeFolderMovedOn(NSString *what) { MSBDCoreHomeFolderMovedOn(what); }
static inline BOOL DMHomeFolderOpenNow(void) { return MSBDCoreHomeFolderOpenNow(); }
static inline BOOL DMIsZetsuWindow(id v) { return MSBDCoreIsZetsuWindow(v); }
static inline BOOL DMKeyboardHostIsContainer(UIView *v) { return MSBDCoreKeyboardHostIsContainer(v); }
static inline CGRect DMLayoutFrameInArea(NSString *name, CGRect u, CGSize screen) { return MSBDCoreLayoutFrameInArea(name, u, screen); }
static inline DMLightGroup *DMLightGroupAttach(UIView *container, NSArray<UIControl *> *buttons, NSArray<UIView *> *dots, NSString *(^bundle)(void)) { return MSBDCoreLightGroupAttach(container, buttons, dots, bundle); }
static inline void DMLightGroupsRefresh(void) { MSBDCoreLightGroupsRefresh(); }
static inline UIVisualEffectView *DMMakeBlur(CGFloat radius) { return MSBDCoreMakeBlur(radius); }
static inline UIView *DMMakeFitPanel(NSArray *items, CGFloat room) { return MSBDCoreMakeFitPanel(items, room); }
static inline UIView *DMMakeLightDot(NSInteger i, BOOL inward, UIImageView **glyphOut) { return MSBDCoreMakeLightDot(i, inward, glyphOut); }
static inline UIControl *DMMakeOverlay(UIView *host, CGFloat dimAlpha) { return MSBDCoreMakeOverlay(host, dimAlpha); }
static inline UIView *DMMakeResizeGrip(void) { return MSBDCoreMakeResizeGrip(); }
static inline CGFloat DMMenuBarHeight(void) { return MSBDCoreMenuBarHeight(); }
static inline UIView *DMMenuHost(void) { return MSBDCoreMenuHost(); }
static inline void DMNativeHooksInit(void) { MSBDCoreNativeHooksInit(); }
static inline void DMNativeMenuBarChanged(void) { MSBDCoreNativeMenuBarChanged(); }
static inline void DMDesktopApplyPref(void) { MSBDCoreDesktopApplyPref(); }
static inline void DMLockFirstPageApplyPref(void) { MSBDCoreLockFirstPageApplyPref(); }
static inline void DMOpenHomeFolder(id icon, NSString *what) { MSBDCoreOpenHomeFolder(icon, what); }
static inline void DMOpenSettingsLink(NSString *link) { MSBDCoreOpenSettingsLink(link); }
static inline double DMProcessAge(void) { return MSBDCoreProcessAge(); }
static inline id DMProxyForBundle(NSString *bundleID) { return MSBDCoreProxyForBundle(bundleID); }
static inline void DMResignWindowedKeyboards(NSString *exceptBundle) { MSBDCoreResignWindowedKeyboards(exceptBundle); }
static inline UIColor *DMResizeGripColor(BOOL dark) { return MSBDCoreResizeGripColor(dark); }
static inline void DMRespringChecked(void) { MSBDCoreRespringChecked(); }
static inline void DMRespringCheckedOr(dispatch_block_t first, dispatch_block_t otherwise) { MSBDCoreRespringCheckedOr(first, otherwise); }
static inline int DMRingerMutedState(void) { return MSBDCoreRingerMutedState(); }
static inline BOOL DMSBIsBarWindowName(NSString *name) { return MSBDCoreSBIsBarWindowName(name); }
static inline BOOL DMSMEngine(void) { return MSBDCoreSMEngine(); }
static inline NSArray<NSString *> *DMSMWindowBundles(void) { return MSBDCoreSMWindowBundles(); }
static inline id DMSceneForBundle(NSString *bundleID) { return MSBDCoreSceneForBundle(bundleID); }
static inline void DMScrollTurnWindowClass(Class sub) { MSBDCoreScrollTurnWindowClass(sub); }
static inline void DMShowConfirm(UIView *host, NSString *title, NSString *message, NSString *confirmTitle, BOOL destructive, dispatch_block_t confirm) { MSBDCoreShowConfirm(host, title, message, confirmTitle, destructive, confirm); }
static inline void DMSnapInvalidate(void) { MSBDCoreSnapInvalidate(); }
static inline NSString *DMStageBundle(UIView *stage) { return MSBDCoreStageBundle(stage); }
static inline BOOL DMStageMinimized(UIView *stage) { return MSBDCoreStageMinimized(stage); }
static inline CGRect DMUsableArea(void) { return MSBDCoreUsableArea(); }
static inline id DMZetsuController(UIWindow *w) { return MSBDCoreZetsuController(w); }
static inline NSString *DMZetsuWindowBundle(UIWindow *w) { return MSBDCoreZetsuWindowBundle(w); }

static inline void DMAMCmdTabAppsForward(void) { MSBDCoreAMCmdTabAppsForward(); }
static inline BOOL DMDesktopShownAtScreen(CGPoint sp) { return MSBDCoreDesktopShownAtScreen(sp); }
static inline CGFloat DMDesktopWindowLevel(void) { return MSBDCoreDesktopWindowLevel(); }
static inline BOOL DMDesktopHasKeysNow(void) { return MSBDCoreDesktopHasKeysNow(); }
static inline void DMDesktopYieldKeys(void) { MSBDCoreDesktopYieldKeys(); }
static inline BOOL DMDesktopTypingTakes(CGPoint sp, UIScreen *screen) { return MSBDCoreDesktopTypingTakes(sp, screen); }
static inline void DMKeyboardDockWatch(void) { MSBDCoreKeyboardDockWatch(); }
static inline NSString *DMDesktopFolderAt(CGPoint sp, UIView **icon) { return MSBDCoreDesktopFolderAt(sp, icon); }
static inline void DMDesktopTakeDrop(DMFDrag *d, CGPoint sp, NSString *dest, BOOL ontoFolderIcon) { MSBDCoreDesktopTakeDrop(d, sp, dest, ontoFolderIcon); }
static inline void DMDeskVolNoteExpectedEject(NSString *root) { MSBDCoreDeskVolNoteExpectedEject(root); }
static inline BOOL DMDeskVolConfirmMultiPartitionEject(NSString *root, NSString *name, void (^proceed)(void)) { return MSBDCoreDeskVolConfirmMultiPartitionEject(root, name, proceed); }
static inline void DMDeskVolEjectStateChanged(void) { MSBDCoreDeskVolEjectStateChanged(); }
static inline void DMDeskVolDrivesChanged(NSArray<NSDictionary *> *drives, BOOL first) { MSBDCoreDeskVolDrivesChanged(drives, first); }
static inline BOOL DMDeskVolShowGetInfo(DMFinderItem *it, DMFinderWindow *win) { return MSBDCoreDeskVolShowGetInfo(it, win); }
static inline void DMStickyPutBack(NSString *path, void (^done)(NSError *e)) { MSBDCoreStickyPutBack(path, done); }
static inline void DMStickyUndoTrash(NSArray<NSArray<NSString *> *> *pairs, DMFinderWindow *window) { MSBDCoreStickyUndoTrash(pairs, window); }
static inline NSArray<UIScreen *> *DMDispScreens(void) { return MSBDCoreDispScreens(); }
static inline void DMDispReload(void) { MSBDCoreDispReload(); }
static inline CGRect DMRStripNativeFlight(DMNativeWindow *w, BOOL into) { return MSBDCoreRStripNativeFlight(w, into); }
static inline void DMRStripNativeLanded(DMNativeWindow *w) { MSBDCoreRStripNativeLanded(w); }
static inline BOOL DMRStripWindowDrag(UIView *win, UIGestureRecognizer *g, UIGestureRecognizerState state) { return MSBDCoreRStripWindowDrag(win, g, state); }
static inline BOOL DMSMDeskIsFaded(void) { return MSBDCoreSMDeskIsFaded(); }
static inline void DMTitleTapAttach(UIView *bar, int kind) { MSBDCoreTitleTapAttach(bar, kind); }
static inline void DMTitleRecordMovedView(UIView *v) { MSBDCoreTitleRecordMovedView(v); }
static inline void DMTitleRecordFollowDesktopView(UIView *v, CGRect wasFrame, CGRect newFrame) { MSBDCoreTitleRecordFollowDesktopView(v, wasFrame, newFrame); }
static inline void DMTitleRecordNativeTo(DMNativeWindow *w, CGRect to) { MSBDCoreTitleRecordNativeTo(w, to); }
static inline void DMPinSyncBarButton(UIView *bar, NSString *pinKey, BOOL lightsOnRight, BOOL activeLook) { MSBDCorePinSyncBarButton(bar, pinKey, lightsOnRight, activeLook); }
static inline BOOL DMWindowPinBlocksUnpinnedNativePoint(UIWindow *layer, CGPoint layerPoint) { return MSBDCoreWindowPinBlocksUnpinnedNativePoint(layer, layerPoint); }
static inline void DMWindowPinSyncNative(void) { MSBDCoreWindowPinSyncNative(); }

static inline BOOL DMDispBool(UIScreen *s, const char *part, const char *key, BOOL ipad) {
    return MSBDCoreDispBool(s, part, key, ipad);
}

static BOOL DMTextWindowOpen(NSString *path, dispatch_block_t otherwise);
static BOOL DMDriveCanEject(void);
static BOOL DMDriveEjecting(NSString *root);
static void DMDriveEject(NSString *root, NSString *name);
static void DMDriveEjectFromWindow(DMFinderWindow *f);
static NSArray<NSDictionary *> *DMDriveEjectTargets(DMFinderWindow *f);
static void DMDockTrashInit(void);
static void DMFDTrashHover(DMFDrag *d, UIView *bin);
static void DMFDTrashTakeDrop(DMFDrag *d);
static UIView *DMFDTrashIconAt(CGPoint sp);
static BOOL DMFDTrashDragEjects(DMFDrag *d);
static void DMFDTrashSetEject(BOOL on);


// ---- MacFolder ----
#include "MacFolder.h"   // (shared with the Dock: dock/Downloads.m draws the same folder in its Mac-style stacks)

// ==== SECTION: DriveStyle ====
// statusbar/DriveStyle.h -- Settings > Desktop > Disk Icon Style (1.8.9.3): the disk pictures every surface shows (the
// desktop, Finder's sidebar and icons, Get Info, the Classic About This iPad's Storage), Modern (macOS Tahoe, default) or
// Classic (macOS Sequoia and earlier), and which picture a connected drive gets: removable media (USB sticks, SD cards)
// or an external disk, decided as a Mac decides it (common/DriveIconStyle.h; the pictures: common/DriveIconDraw.h).
#import <UIKit/UIKit.h>
#import <IOKit/IOKitLib.h>   // (a drive's medium: removable or not, DMDriveMediumRemovable; IOKit is linked)
#include "../common/DriveIconStyle.h"
#include "../common/DriveIconDraw.h"
#include "../common/DesktopVolumes.h"     // (MSBDVolWholeDisk: a mount's whole disk)
#include "../common/StandardRenderer.h"   // (the pictures use sRGB colours only: 32-bit renderers)

static int gDriveIconStyle = MSBD_DRIVE_STYLE_MODERN;   // (read at each Finder settings post: DMDriveIconStyleApply, DesktopVolumes.h)

// The stored choice: "classic" or anything else (never set included) = Modern.
static int DMDriveIconStyleStored(void) {
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR(MSBD_DRIVE_STYLE_KEY), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    char buf[16] = { 0 };
    if (v && CFGetTypeID(v) == CFStringGetTypeID()) CFStringGetCString((CFStringRef)v, buf, sizeof buf, kCFStringEncodingUTF8);
    if (v) CFRelease(v);
    return MSBDDriveStyleFromPref(buf[0] ? buf : NULL);
}

// The pictures made so far, kept per kind, style and side (the desktop's size, the sidebar's 18 pt, Finder's list and
// icon sizes). Bounded; emptied when the style changes, so only the shown style is kept.
static NSCache *DMDrivePictures(void) {
    static NSCache *pictures; static dispatch_once_t once;
    dispatch_once(&once, ^{ pictures = [NSCache new]; pictures.countLimit = 16; });
    return pictures;
}
static void DMDrivePicturesForget(void) { [DMDrivePictures() removeAllObjects]; }

// A disk picture of a kind (MSBD_DRIVE_KIND_*) in a style, side x side points at the screen's scale.
__attribute__((noinline)) static UIImage *DMDrivePictureInStyle(int kind, CGFloat side, int style) {
    if (!(side >= 12.0)) side = 64.0;
    NSNumber *key = @(MSBDDriveIconCacheKey(kind, style, side));
    UIImage *hit = [DMDrivePictures() objectForKey:key];
    if (hit) return hit;
    UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(side, side) format:MSBDStandardRendererFormat(0.0, NO)];
    UIImage *made = [[r imageWithActions:^(UIGraphicsImageRendererContext *ctx) { MSBDDriveIconDraw(ctx.CGContext, side, kind, style); }]
                     imageWithRenderingMode:UIImageRenderingModeAlwaysOriginal];
    if (made) [DMDrivePictures() setObject:made forKey:key];
    return made;
}
// ... in the chosen style (the desktop and Finder: gDriveIconStyle follows the setting, DesktopVolumes.h DMDriveIconStyleApply).
static UIImage *DMDrivePicture(int kind, CGFloat side) { return DMDrivePictureInStyle(kind, side, gDriveIconStyle); }

// Whether a mounted drive's medium is removable, read as a Mac reads it for its disk picture: the whole disk's media
// object's "Removable" (USB sticks and SD cards in a reader: yes; USB SSDs and hard disks: no). 1 / 0; -1 when it cannot
// be read (no whole disk in the mount's source, no media object): the external disk picture, as macOS shows it.
__attribute__((noinline)) static int DMDriveMediumRemovable(NSString *from) {
    char whole[32];
    if (!from.length || !MSBDVolWholeDisk(from.UTF8String, whole, sizeof whole)) return -1;
    CFMutableDictionaryRef match = IOBSDNameMatching(MACH_PORT_NULL, 0, whole);
    if (!match) return -1;
    io_service_t media = IOServiceGetMatchingService(MACH_PORT_NULL, match);   // (takes the dictionary)
    if (!media) return -1;
    CFTypeRef v = IORegistryEntryCreateCFProperty(media, CFSTR("Removable"), kCFAllocatorDefault, 0);
    IOObjectRelease(media);
    int removable = -1;
    if (v) {
        if (CFGetTypeID(v) == CFBooleanGetTypeID()) removable = CFBooleanGetValue((CFBooleanRef)v) ? 1 : 0;
        CFRelease(v);
    }
    return removable;
}
// ==== END SECTION: DriveStyle ====
// ==== SECTION: FinderApps ====
// FinderApps.h -- Finder's Applications place (the sidebar's row, /var/containers/Bundle/Application) shows each installed app as the app itself
// (1.7.6 item 2, KT). Each app is installed in a bundle container named by a UUID (<UUID>/Tips.app beside the installer's own files:
// iTunesMetadata.plist, BundleMetadata.plist, SC_Info). The row is that .app -- its path, its name --, so everything done with the row is done with
// the app, as a Mac's /Applications shows Clock.app: dragged onto the desktop, the Dock's Downloads stack or into a folder, copied and pasted,
// handed to another app, its Get Info. Until 1.7.6 the row only LOOKED like the app (its icon and name) while its path stayed the container: a
// drag to the desktop copied the UUID folder, a folder with the .app inside, which had to be opened to drag the .app out (KT, all four iPads).
// The copy is the user's own (an APFS clone of the bundle on the same volume); removing it never touches the installed app, which stays where
// it is (the Applications place is read only: an app is always copied out, never moved). Foundation and POSIX only: Finder.h runs it,
// tools/test-finderapps.m checks it on the Mac.
#import <Foundation/Foundation.h>
#include <sys/stat.h>

// The app in a bundle container: the full path of its .app -- a real folder (not a link, not a file) named "<something>.app", not a hidden
// one --, or nil when there is none (an empty or half-removed container). A container holds one; were there more, the first by name (the same
// one every time). Read without following links, so a row never leads out of the container.
static NSString *DMFinderBundleApp(NSString *container) {
    if (!container.length) return nil;
    NSArray<NSString *> *names = [[[NSFileManager defaultManager] contentsOfDirectoryAtPath:container error:nil] sortedArrayUsingSelector:@selector(compare:)];
    for (NSString *f in names) {
        if (f.length <= 4 || [f hasPrefix:@"."] || ![f.pathExtension isEqualToString:@"app"]) continue;
        NSString *p = [container stringByAppendingPathComponent:f];
        struct stat st;
        if (lstat(p.fileSystemRepresentation, &st) == 0 && S_ISDIR(st.st_mode)) return p;
    }
    return nil;
}
// ==== END SECTION: FinderApps ====
// ==== SECTION: FinderIPA ====
// FinderIPA.h -- an app shared from Finder, or handed to another app, goes as an .ipa (1.7.7 item 7, KT: "it'd be nice if we can share an ipa
// like that"): a zip whose root is Payload/<Name>.app, the bundle as installed with its files' permissions, named "<App name> <version>.ipa".
// Finder's own hand-over makes it (Finder.h DMFDStageItem), written straight from the bundle by DMFinderIPAWrite below (Foundation's zip, which a
// folder gets, refuses a symbolic link and dropped such an app), under a folder's size rules (asks above 200 MB, refused above 2 GB). Only
// the bundle goes: the app's data (its Documents, its data container) is never part of it, nor the installer's files beside the bundle
// (iTunesMetadata.plist, BundleMetadata.plist). An App Store app's main executable is FairPlay-encrypted for the Apple ID that got it (its license
// is the bundle's SC_Info): the copy opens only on iPads signed in with that Apple ID, and Finder says so before it hands one over
// (DMFinderIPAEncrypted reads the executable's load commands, read only; nothing is ever decrypted). Foundation, UniformTypeIdentifiers, zlib, POSIX
// and the Mach-O headers only: Finder.h runs it,
// tools/test-finderipa.m checks it on the Mac.
#import <Foundation/Foundation.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#include <mach-o/loader.h>
#include <mach-o/fat.h>
#include <libkern/OSByteOrder.h>
#include <sys/stat.h>
#include <fcntl.h>
#include <unistd.h>
#include <string.h>

// The .ipa's file name: "<App name> <version>.ipa", or "<App name>.ipa" when the app has no version. Spaces around either are trimmed, "/" (the one
// character a file name can't hold) becomes "-", a control character a space, and a leading "." goes (never a hidden file). A name too long for a
// file name (255 bytes) is shortened at a character's end; the version and ".ipa" stay whole (a version that long is left out).
static NSString *DMFinderIPAFileName(NSString *appName, NSString *version) {
    NSString *(^clean)(id) = ^NSString *(id s) {
        if (![s isKindOfClass:[NSString class]]) return @"";
        NSMutableString *m = [[(NSString *)s stringByReplacingOccurrencesOfString:@"/" withString:@"-"] mutableCopy];
        for (NSUInteger i = 0; i < m.length; i++) {   // (C0 / C1 controls only: a joiner -- an emoji family's, Persian's ZWNJ -- is part of the name)
            unichar c = [m characterAtIndex:i];
            if (c < 0x20 || (c >= 0x7F && c <= 0x9F)) [m replaceCharactersInRange:NSMakeRange(i, 1) withString:@" "];
        }
        NSString *t = [m stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        while ([t hasPrefix:@"."]) t = [[t substringFromIndex:1] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        return t;
    };
    NSString *n = clean(appName), *v = clean(version);
    if (!n.length) n = @"App";
    NSString *tail = v.length && strlen(v.UTF8String) <= 64 ? [NSString stringWithFormat:@" %@.ipa", v] : @".ipa";
    if (n.length > 255) n = [n substringToIndex:[n rangeOfComposedCharacterSequenceAtIndex:255].location];   // (no more characters than bytes allowed)
    while (n.length > 1 && strlen(n.UTF8String) + strlen(tail.UTF8String) > 255) n = [n substringToIndex:[n rangeOfComposedCharacterSequenceAtIndex:n.length - 1].location];
    return [(n.length ? n : @"App") stringByAppendingString:tail];
}
// The app's name for it: the name the iPad shows (`shown`: LaunchServices' name, when the app's bundle id is installed), else its Info.plist's
// display name or bundle name, else the .app folder's own name ("MobileTimer.app" is Clock: the display name comes first).
static NSString *DMFinderIPAAppName(NSDictionary *info, NSString *appPath, NSString *shown) {
    NSDictionary *i = [info isKindOfClass:[NSDictionary class]] ? info : nil;
    for (id n in @[shown ?: @"", i[@"CFBundleDisplayName"] ?: @"", i[@"CFBundleName"] ?: @""])
        if ([n isKindOfClass:[NSString class]] && [n stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]].length) return n;
    return appPath.lastPathComponent.stringByDeletingPathExtension;
}
// Its version: CFBundleShortVersionString (a number in the plist read as one), or nil -- the name then has none (Clock on 16.7.7 has none).
static NSString *DMFinderIPAVersion(NSDictionary *info) {
    id v = [info isKindOfClass:[NSDictionary class]] ? info[@"CFBundleShortVersionString"] : nil;
    if ([v isKindOfClass:[NSNumber class]]) v = [v stringValue];
    return [v isKindOfClass:[NSString class]] && [v stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]].length ? v : nil;
}
// The types an .ipa is offered as, its own first: Apple's ipa type when this system declares it (else what ".ipa" is here), then a zip named .ipa
// -- an .ipa is a zip archive. Both .ipa types are bare data on 16.7.7 (Apple's, and Filza's, which ".ipa" gives there), and Files takes only
// documents and archives, naming the file after the type it takes: offered as public.zip-archive it saved "Tips 9.0.zip". This one is UTType's own
// dynamic type for the extension ipa conforming to public.zip-archive (extension and conformance in its identifier: the same in every process);
// where a declared .ipa type is a zip already, that one, and the list is one type.
static NSArray<NSString *> *DMFinderIPATypes(void) {
    UTType *ipa = [UTType typeWithIdentifier:@"com.apple.itunes.ipa"];
    NSString *own = (ipa.isDeclared ? ipa : [UTType typeWithFilenameExtension:@"ipa"]).identifier ?: UTTypeData.identifier;
    NSString *zip = [UTType typeWithTag:@"ipa" tagClass:UTTagClassFilenameExtension conformingToType:UTTypeZIP].identifier ?: UTTypeZIP.identifier;
    return [own isEqualToString:zip] ? @[own] : @[own, zip];
}
// Where the app sits in the .ipa: Payload/<its own folder name> (the bundle's name as installed: Payload/MobileTimer.app).
static NSString *DMFinderIPAPayloadPath(NSString *appPath) { return [@"Payload" stringByAppendingPathComponent:appPath.lastPathComponent]; }
// Where an item is staged in the app's folder (Finder.h DMFDStageItem): <dir>/<name>, or with " 2", " 3" ... before its extension while that name is
// there already -- two items of one name, as two copies of an app make one .ipa name: "Tips 9.0 2.ipa". Anything there counts, a dangling link too
// (lstat). After " 99" the last one tried comes back: its copy then fails and says why.
static NSString *DMFinderStagedPath(NSString *dir, NSString *name) {
    NSString *dst = [dir stringByAppendingPathComponent:name];
    struct stat st;
    for (int n = 2; lstat(dst.fileSystemRepresentation, &st) == 0 && n < 100; n++)
        dst = [dir stringByAppendingPathComponent:[NSString stringWithFormat:@"%@ %d%@", name.stringByDeletingPathExtension, n, name.pathExtension.length ? [@"." stringByAppendingString:name.pathExtension] : @""]];
    return dst;
}
// ---- the .ipa's zip (1.9.4) -----------------------------------------------------------------------------------------------------------------
// Written here, straight from the bundle, file by file: Foundation's zip refuses a symbolic link anywhere in a folder (macOS 15 and iOS 16.7.7
// alike), so an app with one could not be shared at all, and it needed the bundle laid out in a Payload folder first (a whole second copy when the
// app is on another volume). Everything in the bundle goes as it is -- its extensions, watch app, licence files, empty folders, permissions, links as
// links (never followed) -- and nothing else: iTunesMetadata.plist (it holds the buyer's e-mail address) lies beside the bundle, and one lying at
// the bundle's top is left out too. A file that can't be read ends it with a reason: an .ipa with a hole in it would only fail on the other iPad.
// Sizes and checksums are in front of each file's data as well as in the directory (no data descriptors), as every installer reads them.
#include <fts.h>
#include <zlib.h>
#include <errno.h>
#include <time.h>
__asm__(".linker_option \"-lz\"");   // (the system's zlib, for every build of this file: the tweak's and the Mac tests')
typedef struct { int fd; uint64_t at; BOOL bad; } DMFinderZipOut;
static void DMFinderZipPut(DMFinderZipOut *z, const void *p, size_t n) {
    const uint8_t *b = p;
    while (n && !z->bad) { ssize_t w = write(z->fd, b, n); if (w < 0 && errno == EINTR) continue; if (w <= 0) { z->bad = YES; return; } b += w; n -= (size_t)w; z->at += (uint64_t)w; }
}
static void DMFinderZip16(NSMutableData *d, uint32_t v) { uint8_t b[2] = {(uint8_t)v, (uint8_t)(v >> 8)}; [d appendBytes:b length:2]; }
static void DMFinderZip32(NSMutableData *d, uint64_t v) { DMFinderZip16(d, (uint32_t)v & 0xFFFF); DMFinderZip16(d, (uint32_t)(v >> 16) & 0xFFFF); }
static void DMFinderZip64(NSMutableData *d, uint64_t v) { DMFinderZip32(d, v & 0xFFFFFFFF); DMFinderZip32(d, v >> 32); }
// The part a file's own header and its directory entry share: version, flags (names are UTF-8), method, time, checksum, sizes, the name's length.
static void DMFinderZipFields(NSMutableData *d, int method, time_t when, uint32_t crc, uint64_t csize, uint64_t usize, size_t name) {
    struct tm t; memset(&t, 0, sizeof t); localtime_r(&when, &t);
    int y = MIN(MAX(t.tm_year - 80, 0), 127);
    DMFinderZip16(d, 20); DMFinderZip16(d, 0x0800); DMFinderZip16(d, (uint32_t)method);
    DMFinderZip16(d, (uint32_t)(t.tm_hour << 11 | t.tm_min << 5 | t.tm_sec / 2)); DMFinderZip16(d, (uint32_t)(y << 9 | (t.tm_mon + 1) << 5 | MAX(t.tm_mday, 1)));
    DMFinderZip32(d, crc); DMFinderZip32(d, csize); DMFinderZip32(d, usize); DMFinderZip16(d, (uint32_t)name); DMFinderZip16(d, 0);
}
static int DMFinderZipOrder(const FTSENT **a, const FTSENT **b) { return strcmp((*a)->fts_name, (*b)->fts_name); }
// One file's bytes, deflated, behind a header that is filled in afterwards. NO when it can't be read or written.
static BOOL DMFinderZipFile(DMFinderZipOut *z, const char *path, uint32_t *crc, uint64_t *csize, uint64_t *usize, BOOL (*stopped)(void *), void *ctx) {
    int in = open(path, O_RDONLY | O_CLOEXEC | O_NOFOLLOW);
    if (in < 0) return NO;
    enum { kDMFZChunk = 256 * 1024 };
    NSMutableData *ib = [NSMutableData dataWithLength:kDMFZChunk], *ob = [NSMutableData dataWithLength:kDMFZChunk];
    z_stream s; memset(&s, 0, sizeof s);
    BOOL ok = deflateInit2(&s, Z_DEFAULT_COMPRESSION, Z_DEFLATED, -MAX_WBITS, 8, Z_DEFAULT_STRATEGY) == Z_OK, more = ok;
    uint64_t from = z->at;
    *crc = (uint32_t)crc32(0, NULL, 0); *usize = 0;
    while (ok && more) {
        ssize_t n = read(in, ib.mutableBytes, kDMFZChunk);
        if (n < 0 && errno == EINTR) continue;
        if (n < 0 || (stopped && stopped(ctx))) { ok = NO; break; }
        more = n > 0;
        *crc = (uint32_t)crc32(*crc, ib.bytes, (uInt)n); *usize += (uint64_t)n;
        s.next_in = ib.mutableBytes; s.avail_in = (uInt)n;
        int r;
        do { s.next_out = ob.mutableBytes; s.avail_out = kDMFZChunk; r = deflate(&s, more ? Z_NO_FLUSH : Z_FINISH);
             DMFinderZipPut(z, ob.bytes, kDMFZChunk - s.avail_out); } while (s.avail_out == 0 && r != Z_STREAM_ERROR && !z->bad);
        if (r == Z_STREAM_ERROR || z->bad) ok = NO;
    }
    deflateEnd(&s); close(in);
    *csize = z->at - from;
    return ok;
}
// The whole .ipa at `zip` (a new file; removed again when it can't be finished): YES, or NO with *why. stopped(ctx), when given, ends it early.
static BOOL DMFinderIPAWrite(NSString *appPath, NSString *zip, BOOL (*stopped)(void *), void *ctx, NSString **why) {
    NSString *app = appPath.stringByStandardizingPath, *root = DMFinderIPAPayloadPath(app), *bad = nil;
    struct stat top;
    if (stat(app.fileSystemRepresentation, &top) != 0 || !S_ISDIR(top.st_mode)) { if (why) *why = @"the app isn't there"; return NO; }
    DMFinderZipOut z = {open(zip.fileSystemRepresentation, O_CREAT | O_EXCL | O_RDWR | O_CLOEXEC, 0644), 0, NO};
    if (z.fd < 0) { if (why) *why = @(strerror(errno)); return NO; }
    NSMutableData *dir = [NSMutableData data]; uint64_t entries = 0;
    char *const roots[] = {(char *)app.fileSystemRepresentation, NULL};
    size_t skip = strlen(roots[0]);
    FTS *f = fts_open(roots, FTS_PHYSICAL | FTS_NOCHDIR, DMFinderZipOrder);
    FTSENT *e;
    if (!f) bad = @(strerror(errno));
    while (!bad && (errno = 0, (e = fts_read(f)) != NULL)) @autoreleasepool {
        if (e->fts_info == FTS_DP) continue;
        const char *rel = e->fts_path + skip;
        if (!strcasecmp(rel, "/iTunesMetadata.plist")) continue;   // (the buyer's e-mail address: never handed on)
        BOOL isDir = e->fts_info == FTS_D, link = e->fts_info == FTS_SL || e->fts_info == FTS_SLNONE;
        if (!isDir && !link && e->fts_info != FTS_F) { bad = [NSString stringWithFormat:@"“%@” can't be read", rel[0] ? @(rel + 1) : app.lastPathComponent]; break; }
        NSMutableData *name = [[root dataUsingEncoding:NSUTF8StringEncoding] mutableCopy];
        [name appendBytes:rel length:strlen(rel)]; if (isDir) [name appendBytes:"/" length:1];
        if (name.length > 0xFFFF) { bad = @"a file name in it is too long"; break; }
        const struct stat *st = e->fts_statp;
        int method = !isDir && !link && st->st_size > 0 ? 8 : 0;
        uint32_t crc = 0; uint64_t csize = 0, usize = 0, at = z.at;
        NSMutableData *h = [NSMutableData dataWithBytes:"PK\3\4" length:4];
        DMFinderZipFields(h, method, st->st_mtimespec.tv_sec, 0, 0, 0, name.length); [h appendData:name];
        DMFinderZipPut(&z, h.bytes, h.length);
        if (link) {
            char to[PATH_MAX]; ssize_t n = readlink(e->fts_accpath, to, sizeof to);
            if (n <= 0) { bad = [NSString stringWithFormat:@"“%@” can't be read", @(rel + 1)]; break; }
            crc = (uint32_t)crc32(crc32(0, NULL, 0), (const Bytef *)to, (uInt)n); csize = usize = (uint64_t)n;
            DMFinderZipPut(&z, to, (size_t)n);
        } else if (method && !DMFinderZipFile(&z, e->fts_accpath, &crc, &csize, &usize, stopped, ctx)) {
            bad = stopped && stopped(ctx) ? @"cancelled" : z.bad ? @"there isn't enough free space, or the disk can't be written" : [NSString stringWithFormat:@"“%@” can't be read", @(rel + 1)];
            break;
        }
        if (z.bad) { bad = @"there isn't enough free space, or the disk can't be written"; break; }
        if (z.at > 0xFFFFFFFFULL || usize > 0xFFFFFFFFULL) { bad = @"it is too large for an .ipa"; break; }
        if (usize) {   // (what the data turned out to be, into its header)
            NSMutableData *p = [NSMutableData data]; DMFinderZip32(p, crc); DMFinderZip32(p, csize); DMFinderZip32(p, usize);
            if (pwrite(z.fd, p.bytes, p.length, (off_t)(at + 14)) != (ssize_t)p.length) { bad = @"the disk can't be written"; break; }
        }
        [dir appendBytes:"PK\1\2" length:4]; DMFinderZip16(dir, 3 << 8 | 20);   // (made on Unix: the permissions and links below count)
        DMFinderZipFields(dir, method, st->st_mtimespec.tv_sec, crc, csize, usize, name.length);
        DMFinderZip16(dir, 0); DMFinderZip16(dir, 0); DMFinderZip16(dir, 0); DMFinderZip32(dir, (uint64_t)st->st_mode << 16 | (isDir ? 0x10 : 0)); DMFinderZip32(dir, at);
        [dir appendData:name]; entries++;
    }
    if (!bad && errno) bad = @(strerror(errno));
    if (f) fts_close(f);
    if (!bad) {
        uint64_t at = z.at, size = dir.length; BOOL many = entries > 0xFFFE || at + size > 0xFFFFFFFEULL;
        if (many) {   // (more files than the short record can count: the long one in front of it)
            uint64_t rec = at + size;
            [dir appendBytes:"PK\6\6" length:4]; DMFinderZip64(dir, 44); DMFinderZip16(dir, 3 << 8 | 45); DMFinderZip16(dir, 45); DMFinderZip32(dir, 0); DMFinderZip32(dir, 0);
            DMFinderZip64(dir, entries); DMFinderZip64(dir, entries); DMFinderZip64(dir, size); DMFinderZip64(dir, at);
            [dir appendBytes:"PK\6\7" length:4]; DMFinderZip32(dir, 0); DMFinderZip64(dir, rec); DMFinderZip32(dir, 1);
        }
        uint32_t n = many ? 0xFFFF : (uint32_t)entries;
        [dir appendBytes:"PK\5\6" length:4]; DMFinderZip16(dir, 0); DMFinderZip16(dir, 0); DMFinderZip16(dir, n); DMFinderZip16(dir, n);
        DMFinderZip32(dir, many ? 0xFFFFFFFF : size); DMFinderZip32(dir, many ? 0xFFFFFFFF : at); DMFinderZip16(dir, 0);
        DMFinderZipPut(&z, dir.bytes, dir.length);
        if (z.bad) bad = @"there isn't enough free space, or the disk can't be written";
    }
    if (close(z.fd) != 0 && !bad) bad = @(strerror(errno));
    if (bad) { unlink(zip.fileSystemRepresentation); if (why) *why = bad; }
    return bad == nil;
}

// ---- FairPlay -------------------------------------------------------------------------------------------------------------------------------
// An App Store app's executable carries an encryption load command (LC_ENCRYPTION_INFO_64; LC_ENCRYPTION_INFO in a 32-bit one) whose cryptid is
// not 0 while its code is encrypted for the buyer. One Mach-O image at `off`: 1 encrypted, 0 not, -1 not one Finder can read (the load commands
// are checked against the image's own sizes; only they are read).
static int DMFinderMachOImageEncrypted(int fd, uint64_t off, uint64_t fileSize) {
    struct mach_header_64 h;   // (a 32-bit header is its first 28 bytes: ncmds and sizeofcmds at the same places)
    if (off >= fileSize || pread(fd, &h, sizeof(uint32_t), (off_t)off) != (ssize_t)sizeof(uint32_t)) return -1;
    BOOL swap = h.magic == MH_CIGAM || h.magic == MH_CIGAM_64, is64 = h.magic == MH_MAGIC_64 || h.magic == MH_CIGAM_64;
    if (!is64 && h.magic != MH_MAGIC && h.magic != MH_CIGAM) return -1;
    size_t hs = is64 ? sizeof(struct mach_header_64) : sizeof(struct mach_header);
    if (pread(fd, &h, hs, (off_t)off) != (ssize_t)hs) return -1;
    uint32_t ncmds = swap ? OSSwapInt32(h.ncmds) : h.ncmds, size = swap ? OSSwapInt32(h.sizeofcmds) : h.sizeofcmds;
    if (size > 16 * 1024 * 1024 || off + hs + size > fileSize || (uint64_t)ncmds * sizeof(struct load_command) > size) return -1;   // (each command takes 8 bytes at least)
    NSMutableData *buf = [NSMutableData dataWithLength:size];
    if (size && pread(fd, buf.mutableBytes, size, (off_t)(off + hs)) != (ssize_t)size) return -1;
    const uint8_t *p = buf.bytes;
    uint32_t at = 0;
    for (uint32_t i = 0; i < ncmds; i++) {
        struct load_command lc;
        if ((uint64_t)at + sizeof lc > size) return -1;
        memcpy(&lc, p + at, sizeof lc);
        uint32_t cmd = swap ? OSSwapInt32(lc.cmd) : lc.cmd, cs = swap ? OSSwapInt32(lc.cmdsize) : lc.cmdsize;
        if (cs < sizeof lc || (uint64_t)at + cs > size) return -1;
        if (cmd == LC_ENCRYPTION_INFO || cmd == LC_ENCRYPTION_INFO_64) {
            struct encryption_info_command e;   // (the 64-bit one adds only padding after cryptid)
            if (cs < sizeof e) return -1;
            memcpy(&e, p + at, sizeof e);
            if ((swap ? OSSwapInt32(e.cryptid) : e.cryptid) != 0) return 1;
        }
        at += cs;
    }
    return 0;
}
// A file: one image, or a fat file's every slice (encrypted when any slice is). 1 / 0 / -1 as above; the file is only opened for reading.
static int DMFinderMachOEncrypted(NSString *path) {
    int fd = open(path.fileSystemRepresentation, O_RDONLY | O_CLOEXEC);
    if (fd < 0) return -1;
    struct stat st; uint32_t magic = 0; int r = -1;
    if (fstat(fd, &st) == 0 && S_ISREG(st.st_mode) && pread(fd, &magic, sizeof magic, 0) == (ssize_t)sizeof magic) {
        uint32_t be = OSSwapBigToHostInt32(magic);
        if (be == FAT_MAGIC || be == FAT_MAGIC_64) {
            struct fat_header fh;
            uint32_t n = pread(fd, &fh, sizeof fh, 0) == (ssize_t)sizeof fh ? OSSwapBigToHostInt32(fh.nfat_arch) : 0;
            BOOL bad = n == 0 || n > 64, enc = NO;
            for (uint32_t i = 0; i < n && n <= 64 && !enc; i++) {   // (a bad slice doesn't end the look: another may still be encrypted)
                uint64_t off = UINT64_MAX;
                if (be == FAT_MAGIC_64) { struct fat_arch_64 a; if (pread(fd, &a, sizeof a, (off_t)(sizeof fh + i * sizeof a)) == (ssize_t)sizeof a) off = OSSwapBigToHostInt64(a.offset); }
                else { struct fat_arch a; if (pread(fd, &a, sizeof a, (off_t)(sizeof fh + i * sizeof a)) == (ssize_t)sizeof a) off = OSSwapBigToHostInt32(a.offset); }
                int s = DMFinderMachOImageEncrypted(fd, off, (uint64_t)st.st_size);
                if (s < 0) bad = YES; else if (s == 1) enc = YES;
            }
            r = enc ? 1 : bad ? -1 : 0;
        } else r = DMFinderMachOImageEncrypted(fd, 0, (uint64_t)st.st_size);
    }
    close(fd);
    return r;
}
// An app's main executable (its Info.plist's CFBundleExecutable, a name inside the bundle): 1 FairPlay-encrypted, 0 not, -1 unknown.
static int DMFinderIPAEncrypted(NSString *appPath) {
    NSDictionary *info = [NSDictionary dictionaryWithContentsOfFile:[appPath stringByAppendingPathComponent:@"Info.plist"]];
    NSString *exe = info[@"CFBundleExecutable"];
    if (![exe isKindOfClass:[NSString class]] || !exe.length || [exe containsString:@"/"] || [exe isEqualToString:@".."]) return -1;
    return DMFinderMachOEncrypted([appPath stringByAppendingPathComponent:exe]);
}
// ==== END SECTION: FinderIPA ====
// ==== SECTION: FinderInstall ====
// An .ipa opened in Finder is installed (1.9.4, KT 22 Dec: an app shared from one iPad "could not be opened in a way that could be sideloaded" on the
// other). Two ways, by what the file is:
//  - an App Store app, encrypted for its buyer: iPadOS's own installer takes it, the one that installs an .ipa sent by AirDrop. The file goes to
//    it untouched; Apple's signature and licence are checked by iPadOS as always, and the app opens only with the Apple ID that got it.
//    Nothing is decrypted, no check is switched off, no licence is made or changed.
//  - a newer iPadOS or another iPad model needed: said, and Install Anyway offered (KT 23 Dec: the user decides).
//  - an app that isn't encrypted: TrollStore, as Open With hands it over.
// What can be known before is said before: the file's own Info.plist is read out of the zip (it is somebody else's file: every size and offset is
// checked against it, what is unpacked is capped) and compared with this iPad -- lowest iPadOS, the list of iPad models the copy is for, the
// version that is installed. Foundation, zlib and POSIX only in this section: tools/test-finderinstall.m runs it on the Mac.
static const uint64_t kDMFinderZipDirMax = 64ULL << 20, kDMFinderPlistMax = 8ULL << 20, kDMFinderExeHead = 32ULL << 20;
typedef struct { const uint8_t *name; size_t nameLen; uint32_t method, flags; uint64_t csize, usize, local; } DMFinderZipEntry;
static uint32_t DMFinderLE16(const uint8_t *p) { return (uint32_t)p[0] | (uint32_t)p[1] << 8; }
static uint32_t DMFinderLE32(const uint8_t *p) { return DMFinderLE16(p) | DMFinderLE16(p + 2) << 16; }
static uint64_t DMFinderLE64(const uint8_t *p) { return DMFinderLE32(p) | (uint64_t)DMFinderLE32(p + 4) << 32; }
static NSMutableData *DMFinderReadAt(int fd, uint64_t size, uint64_t at, uint64_t n) {   // (exactly n bytes, or nil)
    if (at > size || n > size - at || n > kDMFinderZipDirMax) return nil;
    NSMutableData *d = [NSMutableData dataWithLength:(NSUInteger)n]; size_t got = 0;
    while (got < n) { ssize_t r = pread(fd, (uint8_t *)d.mutableBytes + got, (size_t)n - got, (off_t)(at + got)); if (r < 0 && errno == EINTR) continue; if (r <= 0) return nil; got += (size_t)r; }
    return d;
}
// The zip's directory (its list of files), or nil: not a zip, cut off, or larger than any app's.
static NSData *DMFinderZipDirectory(int fd, uint64_t size) {
    uint64_t n = MIN(size, 22ULL + 0xFFFF);
    NSData *tail = n >= 22 ? DMFinderReadAt(fd, size, size - n, n) : nil;
    const uint8_t *b = tail.bytes;
    for (int64_t i = (int64_t)n - 22; b && i >= 0; i--) {
        const uint8_t *e = b + i;
        if (memcmp(e, "PK\5\6", 4) || i + 22 + (int64_t)DMFinderLE16(e + 20) > (int64_t)n) continue;
        uint64_t count = DMFinderLE16(e + 10), len = DMFinderLE32(e + 12), at = DMFinderLE32(e + 16), end = size - n + (uint64_t)i;
        if (count == 0xFFFF || len == 0xFFFFFFFF || at == 0xFFFFFFFF) {
            NSData *l = end >= 20 ? DMFinderReadAt(fd, size, end - 20, 20) : nil;
            if (l && !memcmp(l.bytes, "PK\6\7", 4)) {
                NSData *r = DMFinderReadAt(fd, size, DMFinderLE64((const uint8_t *)l.bytes + 8), 56);
                if (!r || memcmp(r.bytes, "PK\6\6", 4)) return nil;
                len = DMFinderLE64((const uint8_t *)r.bytes + 40); at = DMFinderLE64((const uint8_t *)r.bytes + 48);
            }
        }
        return len >= 46 ? DMFinderReadAt(fd, size, at, len) : nil;
    }
    return nil;
}
// The next file in the directory: NO at its end, or at the first record that doesn't fit.
static BOOL DMFinderZipNext(NSData *dir, uint64_t *at, DMFinderZipEntry *e) {
    const uint8_t *b = (const uint8_t *)dir.bytes + *at; uint64_t left = dir.length - MIN(*at, dir.length);
    if (left < 46 || memcmp(b, "PK\1\2", 4)) return NO;
    size_t n = DMFinderLE16(b + 28), x = DMFinderLE16(b + 30), c = DMFinderLE16(b + 32);
    if (left < 46 + n + x + c) return NO;
    *e = (DMFinderZipEntry){b + 46, n, DMFinderLE16(b + 10), DMFinderLE16(b + 8), DMFinderLE32(b + 20), DMFinderLE32(b + 24), DMFinderLE32(b + 42)};
    const uint8_t *p = b + 46 + n, *stop = p + x;
    while (stop - p >= 4) {   // (the long sizes of a large file)
        uint32_t id = DMFinderLE16(p), l = DMFinderLE16(p + 2); const uint8_t *v = p + 4;
        if ((ptrdiff_t)l > stop - v) break;
        if (id == 1) {
            uint64_t *const want[] = {&e->usize, &e->csize, &e->local};
            for (int i = 0; i < 3; i++) if (*want[i] == 0xFFFFFFFF && v + 8 <= p + 4 + l) { *want[i] = DMFinderLE64(v); v += 8; }
        }
        p += 4 + l;
    }
    *at += 46 + n + x + c;
    return YES;
}
static BOOL DMFinderZipFind(NSData *dir, NSString *name, DMFinderZipEntry *e) {
    const char *w = name.UTF8String; size_t n = strlen(w); uint64_t at = 0;
    while (DMFinderZipNext(dir, &at, e)) if (e->nameLen == n && !memcmp(e->name, w, n)) return YES;
    return NO;
}
// The first `max` bytes of one file in the zip (all of it when it is shorter), or nil when it can't be unpacked.
static NSData *DMFinderZipHead(int fd, uint64_t size, const DMFinderZipEntry *e, uint64_t max) {
    NSData *h = DMFinderReadAt(fd, size, e->local, 30);
    if (!h || memcmp(h.bytes, "PK\3\4", 4) || (e->flags & 1) || (e->method != 0 && e->method != 8)) return nil;   // (bit 0: a zip with a password)
    uint64_t from = e->local + 30 + DMFinderLE16((const uint8_t *)h.bytes + 26) + DMFinderLE16((const uint8_t *)h.bytes + 28);
    if (from > size || e->csize > size - from) return nil;
    uint64_t want = MIN(e->usize, max);
    if (e->method == 0) return DMFinderReadAt(fd, size, from, MIN(want, e->csize));
    NSMutableData *out = [NSMutableData dataWithLength:(NSUInteger)want];
    z_stream s; memset(&s, 0, sizeof s);
    if (inflateInit2(&s, -MAX_WBITS) != Z_OK) return nil;
    s.next_out = out.mutableBytes; s.avail_out = (uInt)want;
    int r = Z_OK; uint64_t at = from, end = from + e->csize;
    while (r == Z_OK && s.avail_out && at < end) @autoreleasepool {
        NSMutableData *in = DMFinderReadAt(fd, size, at, MIN(end - at, 256ULL * 1024));
        if (!in) break;
        at += in.length; s.next_in = in.mutableBytes; s.avail_in = (uInt)in.length;
        r = inflate(&s, Z_NO_FLUSH);
    }
    BOOL full = s.avail_out == 0;
    inflateEnd(&s);
    return full ? out : nil;
}
// What an .ipa holds, read without unpacking it: @{info: its app's Info.plist, app: the .app's name, bytes: the file's size, unpacked: the app's,
// store: encrypted by the App Store, licence: its licence files are there}, or nil -- not an app a device could install.
static NSDictionary *DMFinderIPARead(NSString *path) {
    int fd = open(path.fileSystemRepresentation, O_RDONLY | O_CLOEXEC);
    struct stat st;
    if (fd < 0) return nil;
    if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode)) { close(fd); return nil; }
    uint64_t size = (uint64_t)st.st_size, at = 0, unpacked = 0;
    NSData *dir = DMFinderZipDirectory(fd, size); DMFinderZipEntry e;
    NSString *app = nil; BOOL two = NO, licence = NO;
    while (dir && DMFinderZipNext(dir, &at, &e)) {
        unpacked = e.usize > UINT64_MAX - unpacked ? UINT64_MAX : unpacked + e.usize;
        if (e.nameLen < 13 || memcmp(e.name, "Payload/", 8)) continue;
        const uint8_t *n = e.name + 8, *slash = memchr(n, '/', e.nameLen - 8);
        if (!slash || slash - n < 5 || memcmp(slash - 4, ".app", 4)) continue;
        NSString *a = [[NSString alloc] initWithBytes:n length:(NSUInteger)(slash - n) encoding:NSUTF8StringEncoding];
        if (!a) continue;
        if (!app) app = a; else if (![app isEqualToString:a]) two = YES;
        size_t rest = e.nameLen - 8 - (size_t)(slash - n);   // ("/SC_Info/<name>.sinf")
        if (rest > 14 && !memcmp(slash, "/SC_Info/", 9) && !memcmp(slash + rest - 5, ".sinf", 5)) licence = YES;
    }
    NSString *root = app && !two ? [@"Payload" stringByAppendingPathComponent:app] : nil;
    NSData *plist = root && DMFinderZipFind(dir, [root stringByAppendingPathComponent:@"Info.plist"], &e) && e.usize <= kDMFinderPlistMax ? DMFinderZipHead(fd, size, &e, kDMFinderPlistMax) : nil;
    NSDictionary *info = plist ? [NSPropertyListSerialization propertyListWithData:plist options:NSPropertyListImmutable format:NULL error:NULL] : nil;
    NSString *exe = [info isKindOfClass:[NSDictionary class]] ? info[@"CFBundleExecutable"] : nil;
    int enc = -1;
    if ([exe isKindOfClass:[NSString class]] && exe.length && ![exe containsString:@"/"] && DMFinderZipFind(dir, [root stringByAppendingPathComponent:exe], &e)) @autoreleasepool {
        // (its load commands are at its start: that much of it goes into a nameless file as long as the whole, for the same check a bundle gets)
        NSData *head = DMFinderZipHead(fd, size, &e, kDMFinderExeHead);
        NSString *t = [NSTemporaryDirectory() stringByAppendingPathComponent:[@"msb-ipa-" stringByAppendingString:NSUUID.UUID.UUIDString]];
        if (head && [head writeToFile:t atomically:NO] && truncate(t.fileSystemRepresentation, (off_t)MIN(e.usize, (uint64_t)INT64_MAX)) == 0) enc = DMFinderMachOEncrypted(t);
        unlink(t.fileSystemRepresentation);
    }
    close(fd);
    id bid = [info isKindOfClass:[NSDictionary class]] ? info[@"CFBundleIdentifier"] : nil;
    if (![bid isKindOfClass:[NSString class]] || ![(NSString *)bid length]) return nil;
    return @{@"info": info, @"app": app, @"bytes": @(size), @"unpacked": @(unpacked), @"store": @(enc == 1 || (enc < 0 && licence)), @"licence": @(licence)};
}
// Two versions, number by number ("1.10" is newer than "1.9", "18.0" is 18): -1, 0, 1.
static int DMFinderVersionCompare(NSString *a, NSString *b) {
    NSArray *x = [a componentsSeparatedByString:@"."], *y = [b componentsSeparatedByString:@"."];
    for (NSUInteger i = 0; i < MAX(x.count, y.count); i++) {
        long long p = i < x.count ? [x[i] longLongValue] : 0, q = i < y.count ? [y[i] longLongValue] : 0;
        if (p != q) return p < q ? -1 : 1;
    }
    return 0;
}
static NSString *DMFinderPlainVersion(NSString *v) { while ([v hasSuffix:@".0"]) v = [v substringToIndex:v.length - 2]; return v; }   // ("18.0" reads 18)
static NSString *DMFinderInfoString(NSDictionary *info, NSString *key) { id v = [info isKindOfClass:[NSDictionary class]] ? info[key] : nil; if ([v isKindOfClass:[NSNumber class]]) v = [v stringValue]; return [v isKindOfClass:[NSString class]] && [v length] ? v : nil; }
// The lowest iPadOS an app runs on, as its Info.plist says it; nil when it doesn't.
static NSString *DMFinderIPAMinimum(NSDictionary *info) { NSString *v = DMFinderInfoString(info, @"MinimumOSVersion"); return v ? DMFinderPlainVersion(v) : nil; }
// Why this iPad can't run it, in one or two plain sentences; nil when nothing speaks against it. `device`: @{os: "15.6.1", models: the names an app's
// device list may call this iPad by (empty: not known, not checked), free: bytes free}. The same three things iPadOS's installer refuses by.
// `anyway`: the two that Install Anyway passes over (the iPadOS version, the model) are left out.
static NSString *DMFinderInstallRefusalBut(NSDictionary *ipa, NSDictionary *device, BOOL anyway) {
    NSDictionary *info = ipa[@"info"];
    NSString *min = DMFinderIPAMinimum(info), *os = device[@"os"];
    id platforms = info[@"CFBundleSupportedPlatforms"], family = info[@"UIDeviceFamily"], list = info[@"UISupportedDevices"] ?: info[@"SupportedDevices"];
    if ([platforms isKindOfClass:[NSArray class]] && [platforms count] && ![platforms containsObject:@"iPhoneOS"]) return @"This app isn't made for iPad.";
    if ([family isKindOfClass:[NSNumber class]]) family = @[family];
    if ([family isKindOfClass:[NSArray class]] && [family count]) {
        BOOL fits = NO; for (id f in family) if ([f respondsToSelector:@selector(intValue)] && ([f intValue] == 1 || [f intValue] == 2)) fits = YES;
        if (!fits) return @"This app isn't made for iPad.";
    }
    if (!anyway && min && os.length && DMFinderVersionCompare(os, min) < 0) return [NSString stringWithFormat:@"It needs iPadOS %@ or later. This iPad has %@.", min, os];
    NSArray *models = device[@"models"];
    if (!anyway && [list isKindOfClass:[NSArray class]] && [list count] && models.count && ![[NSSet setWithArray:list] intersectsSet:[NSSet setWithArray:models]])
        return @"This copy is made for other iPad models.";
    if ([ipa[@"store"] boolValue] && ![ipa[@"licence"] boolValue]) return @"This copy has no App Store licence in it, so it couldn't open.";
    unsigned long long need = [ipa[@"unpacked"] unsignedLongLongValue], room = [device[@"free"] unsignedLongLongValue], spare = 500ULL * 1024 * 1024;
    if (device[@"free"] && (need > room || room - need < [ipa[@"bytes"] unsignedLongLongValue] + spare)) return @"There isn't enough free space on this iPad.";
    return nil;
}
static NSString *DMFinderInstallRefusal(NSDictionary *ipa, NSDictionary *device) { return DMFinderInstallRefusalBut(ipa, device, NO); }
// Install Anyway's question, in place of the usual one, when only the iPadOS version or the model speaks against the app: @{t, m}; else nil.
static NSDictionary *DMFinderInstallAnywayQuestion(NSDictionary *ipa, NSDictionary *device, NSString *name, NSDictionary *have) {
    NSString *no = DMFinderInstallRefusalBut(ipa, device, NO);
    if (!no || DMFinderInstallRefusalBut(ipa, device, YES)) return nil;
    NSMutableArray *m = [NSMutableArray arrayWithObject:[no stringByAppendingString:@" It may not open, or close at once."]];
    if (have) [m addObject:[NSString stringWithFormat:@"It replaces %@, which this iPad can run. The app's data stays.", DMFinderIPAVersion(have) ? [@"version " stringByAppendingString:DMFinderIPAVersion(have)] : @"the version you have"]];
    if ([ipa[@"store"] boolValue]) [m addObject:@"From the App Store: it opens only with the Apple ID that got it."];
    [m addObject:@"This is only for this one install."];
    return @{@"t": [NSString stringWithFormat:@"Install “%@” anyway?", name], @"m": [m componentsJoinedByString:@"\n"]};
}
// The question before the installer runs: @{t: title, m: message}. `have`: the Info.plist of the same app as it is installed now, or nil.
static NSDictionary *DMFinderInstallQuestion(NSDictionary *ipa, NSString *name, NSDictionary *have) {
    NSString *v = DMFinderIPAVersion(ipa[@"info"]), *old = DMFinderIPAVersion(have), *size = [NSByteCountFormatter stringFromByteCount:[ipa[@"bytes"] longLongValue] countStyle:NSByteCountFormatterCountStyleFile];
    NSMutableArray *m = [NSMutableArray arrayWithObject:v ? [NSString stringWithFormat:@"Version %@, %@", v, size] : size];
    NSString *t = [NSString stringWithFormat:@"Install “%@”?", name];
    if (have) {
        int c = v && old ? DMFinderVersionCompare(v, old) : 0;
        if (c < 0) { t = [NSString stringWithFormat:@"Install an older version of “%@”?", name]; [m addObject:[NSString stringWithFormat:@"This iPad has version %@. The app's data stays, but an older version may not be able to read it.", old]]; }
        else if (c > 0) [m addObject:[NSString stringWithFormat:@"It replaces version %@. The app's data stays.", old]];
        else { t = [NSString stringWithFormat:@"Install “%@” again?", name]; [m addObject:@"This iPad has the same version."]; }
    }
    [m addObject:@"From the App Store: it opens only with the Apple ID that got it."];
    return @{@"t": t, @"m": [m componentsJoinedByString:@"\n"]};
}
// What iPadOS's installer said, in plain words where its reason is known (the names it gives its errors), else its own words.
static NSString *DMFinderInstallReason(NSError *err) {
    NSString *own = nil, *worded = nil;
    static NSString *const known[][2] = {
        {@"DeviceOSVersionTooLow", @"The app needs a newer iPadOS than this iPad has."},
        {@"ApplicationVerificationFailed", @"iPadOS couldn't verify the app: this copy is damaged or was changed."},
        {@"MismatchedApplicationIdentifierEntitlement", @"The same app from another source is on this iPad. Delete that one first."},
        {@"InvalidSupportedDevices", @"This copy isn't for this iPad model."},
        {@"DeviceNotSupportedByThinning", @"This copy isn't for this iPad model."},
        {@"PackageExtractionFailed", @"The file is damaged or incomplete."},
        {@"PackageInspectionFailed", @"The file is damaged or incomplete."},
    };
    NSError *e = err;
    for (int i = 0; i < 8 && [e isKindOfClass:[NSError class]]; i++) {
        id legacy = e.userInfo[@"LegacyErrorString"];
        for (size_t k = 0; k < sizeof known / sizeof known[0]; k++) if ([legacy isKindOfClass:[NSString class]] && [legacy isEqualToString:known[k][0]]) return known[k][1];
        if (!worded && [e.domain containsString:@"UserPresentable"]) worded = e.localizedFailureReason ?: e.localizedRecoverySuggestion;   // (iPadOS's own words for a person)
        if (e.localizedDescription.length) own = e.localizedDescription;   // (the innermost one says the most)
        e = e.userInfo[NSUnderlyingErrorKey];
    }
    if (worded.length) own = worded;
    if (own.length > 240) own = [[own substringToIndex:[own rangeOfComposedCharacterSequenceAtIndex:240].location] stringByAppendingString:@"…"];
    return own ?: @"iPadOS gave no reason.";
}
// What is said before an app is shared: @{t: title, m: lines}, or nil when there is nothing to say. `apps`: one @{enc: 1 / 0 / -1, min: its lowest
// iPadOS or ""} each. The one place where an app that can't run on the other iPad can still be kept from being sent for nothing.
static NSDictionary *DMFinderShareNote(NSArray<NSDictionary *> *apps) {
    NSUInteger store = 0, other = 0, n = apps.count; NSString *min = nil;
    for (NSDictionary *a in apps) {
        if ([a[@"enc"] intValue] == 1) store++; else if ([a[@"enc"] intValue] == 0) other++;
        NSString *v = a[@"min"]; if ([v length] && (!min || DMFinderVersionCompare(v, min) > 0)) min = v;
    }
    if (!store && !other) return nil;
    BOOL one = n == 1;
    NSString *needs = !min ? nil : [NSString stringWithFormat:one ? @"The other iPad needs iPadOS %@ or later." : @"The other iPad needs iPadOS %@ or later for all of them.", min];
    NSString *t, *rule;
    if (store) {
        t = one ? @"This app is from the App Store." : store == n ? @"These apps are from the App Store." : store == 1 ? @"One of these apps is from the App Store." : [NSString stringWithFormat:@"%lu of these apps are from the App Store.", (unsigned long)store];
        rule = store == 1 ? @"It only opens on your own iPads, signed in with the same Apple ID.\nThe file has your name in it." : @"They only open on your own iPads, signed in with the same Apple ID.\nThe files have your name in them.";   // (the App Store's licence files in the app, SC_Info: they hold the buyer's name)
    } else {
        t = one ? @"This app isn't from the App Store." : @"These apps aren't from the App Store.";
        rule = one ? @"The other iPad needs TrollStore to install it." : @"The other iPad needs TrollStore to install them.";
    }
    return @{@"t": t, @"m": needs ? [NSString stringWithFormat:@"%@\n%@", needs, rule] : rule};
}
// ==== END SECTION: FinderInstall ====
// ==== SECTION: FinderOpenWith ====
// FinderOpenWith.h -- Open With, as a Mac's Finder has it (1.8.8.1 B67, KT 21 Nov: "ipa's etc should be able to be opened in trollstore"): which
// apps open a file, read from the apps' own Info.plists, and where the copy handed to the chosen app goes. The file goes as iOS's own Open In hands
// one over (a copy in the app's Documents/Inbox, the file itself never), and the app opens the way its Dock icon opens it: a window when apps open
// as windows (Finder.h DMFinderOpenWith). Foundation only: Finder.h runs it, tools/test-finderopenwith.m checks it on the Mac.
#import <Foundation/Foundation.h>
#include <string.h>

// Catch-all types: an app that opens any file at all (Files, a file manager) is not offered for every file -- a Mac keeps those under Other...
// (No blocks in this file: a block's symbol (___DMFinder...) is not Finder's by the crash map's symbol rule -- every function here is a DMFinder... one.)
static BOOL DMFinderOpenWithCatchAll(NSString *type) {
    if (![type isKindOfClass:[NSString class]] || !type.length) return YES;
    static const char *const all[] = {"public.item", "public.data", "public.content", "public.composite-content", "public.directory", "public.folder", "*"};
    const char *t = type.lowercaseString.UTF8String;
    for (size_t i = 0; t && i < sizeof all / sizeof all[0]; i++) if (!strcmp(t, all[i])) return YES;
    return NO;
}
// LSHandlerRank as LaunchServices reads it: Owner 3, Default 2 (also when none is given), Alternate 1, None 0 (the app does not open that type).
static int DMFinderOpenWithRankOf(id rank) {
    if (![rank isKindOfClass:[NSString class]]) return 2;
    NSString *r = [(NSString *)rank lowercaseString];
    return [r isEqualToString:@"owner"] ? 3 : [r isEqualToString:@"alternate"] ? 1 : [r isEqualToString:@"none"] ? 0 : 2;
}
// The best claim an app's Info.plist makes on a file, 0 for none. `ext`: the file's extension; `types`: every type this system declares with that
// extension and each one's parents (an .ipa is Apple's ipa type and, on iPadOS 16, Filza's too: which one ".ipa" alone gives depends on the order
// the apps were installed, FinderIPA.h -- TrollStore claims Apple's). A document type (CFBundleDocumentTypes) claims the file by one of its types
// (LSItemContentTypes, case does not matter) or, an older app's, by the extension itself (CFBundleTypeExtensions); a catch-all claims nothing here.
static int DMFinderOpenWithRank(NSDictionary *info, NSString *ext, NSArray<NSString *> *types) {
    id docs = [info isKindOfClass:[NSDictionary class]] ? info[@"CFBundleDocumentTypes"] : nil;
    if (![docs isKindOfClass:[NSArray class]]) return 0;
    NSString *e = [ext isKindOfClass:[NSString class]] ? ext.lowercaseString : @"";
    NSMutableSet<NSString *> *want = [NSMutableSet set];
    for (id t in [types isKindOfClass:[NSArray class]] ? types : @[]) if ([t isKindOfClass:[NSString class]] && !DMFinderOpenWithCatchAll(t)) [want addObject:[(NSString *)t lowercaseString]];
    int best = 0;
    for (id d in (NSArray *)docs) {
        if (![d isKindOfClass:[NSDictionary class]]) continue;
        BOOL claims = NO;
        id its = d[@"LSItemContentTypes"];
        if ([its isKindOfClass:[NSArray class]]) for (id t in (NSArray *)its) if ([t isKindOfClass:[NSString class]] && [want containsObject:[(NSString *)t lowercaseString]]) claims = YES;
        id exts = d[@"CFBundleTypeExtensions"];
        if (!claims && e.length && ![e isEqualToString:@"*"] && [exts isKindOfClass:[NSArray class]])
            for (id x in (NSArray *)exts) if ([x isKindOfClass:[NSString class]] && [[(NSString *)x lowercaseString] isEqualToString:e]) claims = YES;
        if (!claims) continue;
        int r = DMFinderOpenWithRankOf(d[@"LSHandlerRank"]);
        if (r > best) best = r;
    }
    return best;
}
// (the list's order: an owner before the others, then by name, then by bundle id)
static NSInteger DMFinderOpenWithCompare(NSDictionary *x, NSDictionary *y, void *context) {
    BOOL ox = [x[@"r"] intValue] >= 3, oy = [y[@"r"] intValue] >= 3;
    if (ox != oy) return ox ? NSOrderedAscending : NSOrderedDescending;
    NSComparisonResult c = [x[@"t"] localizedStandardCompare:y[@"t"]];
    return c != NSOrderedSame ? c : [x[@"b"] compare:y[@"b"]];
}
// The Open With list from the apps that claim the file (@{b: bundle id, t: name, r: its rank}): the owners first (a Mac's default app heads its
// list), then the others, each by name; one row per app, none without a bundle id or a claim.
static NSArray<NSDictionary *> *DMFinderOpenWithOrder(NSArray<NSDictionary *> *apps) {
    NSMutableArray<NSDictionary *> *out = [NSMutableArray array];
    NSMutableSet<NSString *> *seen = [NSMutableSet set];
    for (id a in [apps isKindOfClass:[NSArray class]] ? apps : @[]) {
        if (![a isKindOfClass:[NSDictionary class]]) continue;
        NSString *b = a[@"b"]; id r = a[@"r"];
        if (![b isKindOfClass:[NSString class]] || !b.length || ![r respondsToSelector:@selector(intValue)] || [r intValue] <= 0 || [seen containsObject:b]) continue;
        [seen addObject:b];
        NSString *t = [a[@"t"] isKindOfClass:[NSString class]] && [a[@"t"] length] ? a[@"t"] : b;
        [out addObject:@{@"b": b, @"t": t, @"r": @([r intValue] >= 3 ? 3 : [r intValue])}];
    }
    [out sortUsingFunction:DMFinderOpenWithCompare context:NULL];
    return out;
}
// Where the copy goes: the app's Documents/Inbox in its data container, where iOS's own Open In puts a file it hands an app -- the app may move or
// delete it there (TrollStore deletes it once it is installed or the install cancelled). A data container is .../Containers/Data/Application/<id>;
// anything else is none: LaunchServices names the user's home (/var/mobile) for an app that has no container of its own (the jailbreak's apps), and
// its Documents is nobody's Inbox. No container: `fallback` (Finder's own folder for that app, in SpringBoard's tmp). Never the file's own folder:
// only a copy is handed over.
static NSString *DMFinderOpenWithInbox(NSString *container, NSString *fallback) {
    NSString *c = [container isKindOfClass:[NSString class]] && [container hasPrefix:@"/"] ? container.stringByStandardizingPath : nil;
    NSString *id_ = c.lastPathComponent;
    if (c && id_.length && ![id_ isEqualToString:@"/"] && ![id_ isEqualToString:@"Application"] && [c.stringByDeletingLastPathComponent hasSuffix:@"/Containers/Data/Application"])
        return [[c stringByAppendingPathComponent:@"Documents"] stringByAppendingPathComponent:@"Inbox"];
    return fallback;
}
// ==== END SECTION: FinderOpenWith ====
// ---- NativeWindow ----
// NativeWindow.h -- our own Mac windows, drawn and run inside SpringBoard (2026-09-30), included into StatusBar.x.
#include "../common/SmoothDrag.h"
// The first native window is Finder (Finder.h). A native window is not an app and not a window engine's window: it looks and behaves the
// same whichever engine runs (Stage Manager, Aerial, MilkyWay, Zetsu, or none), and it is always a window.
//  - All native windows live in ONE layer window (MSBNativeLayer, SpringBoard's own active-interface-orientation window class, like our menu
//    window), each a view with a title bar, traffic lights and resize grips. Touches outside them fall through to what is below.
//  - The layer has two places, like a Mac's window order reduced to what SpringBoard allows: while a native window is active it sits just above
//    the engine's app windows (below our menu bar, and below the Dock with Stage Manager, as on a Mac); a touch in an app window or on the Home
//    Screen makes it inactive and the layer drops behind every app, just above the Home Screen.
//  - While one is active the menu bar shows its app's name and menus (DMNativeActiveApp), as if it were the front app.

@class DMNativeWindow;
static NSMutableArray<DMNativeWindow *> *gNativeWindows;   // front last
static DMNativeWindow *gNativeActive;                      // the active one (lights colored, menu bar shows its menus), or nil
static NSString *gNativeFrontAtActivation;                 // the app in front when a native window became active (DMNativeTick: a DIFFERENT app coming
static CFTimeInterval gNativeActivatedAt;                  //  to the front makes the native windows inactive)
static UIWindow *gNativeLayer;
static const CGFloat kNWGrip = 22.0;    // the resize corners' touch size

static void DMNativeApplyLevel(void);
static CGRect DMNativeDesktop(void);
static void DMNativeHooksInit(void);   // (StatusBar.x, after its hook groups: the touch and key hooks every native window needs, installed by -show)
// The crash guard turned Finder off for crashes in the native windows' code, and its note is still up: the crash map counts that code as Finder's
// (tools/crashmap-rules.txt: NativeWindow.h, the DMNative... functions, the DMNativeHooks group), so the guard's step for it is Finder's switch. Its
// record names that switch: a step 1b "feature" line, or a step 1 "switch" line (Finder turned on just before the crashes). The note goes with Turn
// Back On or a later change on the pages (CrashStep.h).
static BOOL DMNativeGuardTookFinder(void) {
    CFPreferencesAppSynchronize(CFSTR(MSBD_GATE_DOMAIN));   // (the note is written by the loader and cleared by Settings: other processes)
    return MSBDStepGuardAction() != 0 && MSBDGuardRecordNames(MSBD_GUARD_RECORD, "com.besiktasliseba.macstatusbar", "finderEnabled");
}
// A native window that is not Finder's (Activity Monitor, Display Settings) may be made. Not while the crash guard has Finder off for the native
// windows' code (above): showing one installs that code's hooks (DMNativeHooksInit), and a crash there again would find Finder's switch already off,
// so the guard's next step would take the whole status bar. Finder switched back on lifts it (1.8.7.4, audit M12 of 1.8.7.2).
static BOOL DMNativeMayOpen(NSString *what) {
    if (gFinderOn || !DMNativeGuardTookFinder()) return YES;
    DMLog([NSString stringWithFormat:@"[native] %@ not opened: the crash guard turned Finder off for a crash in the native windows' code", what]);
    return NO;
}
@implementation UIResponder (DMNativeFirst)
+ (BOOL)dm_currentFirstResponderIsIn:(UIWindow *)w {
    UIResponder *r = nil;
    @try { r = [w valueForKey:@"firstResponder"]; } @catch (id e) {}
    return [r isKindOfClass:[UITextField class]] || [r isKindOfClass:[UITextView class]];
}
@end
static void DMNativeMenuBarChanged(void);

// A sheet, like a Mac's: a panel dropping from under the title bar over the dimmed window (UIKit alerts presented on the layer would not turn
// with the Home Screen, see DMNativeUpdateRotation). field: the text of a text field in it, or nil for none. then: the action's handler.
static void DMTitleRecordNativeTo(DMNativeWindow *w, CGRect to);   // (WindowKeys.h: the title bar's frame from before, in step with -zoom too)

// ---- the layer ------------------------------------------------------------------------------------------------------------------------------
// The layer's root controller: first responder while a native window is active, so a hardware keyboard's shortcuts reach that window
// (its -dm_keyCommands, sent on to it by -forwardingTargetForSelector:).
static DMNativeKeyView *gNativeKeys;
static BOOL DMDesktopHasKeysNow(void);   // (Desktop.h: the desktop -- Finder's -- was clicked last, or a name is edited on it)
@implementation DMNativeKeyView
- (BOOL)canBecomeFirstResponder { return YES; }
- (NSArray<UIKeyCommand *> *)keyCommands {
    id w = gNativeActive;
    if (MSBDKeysLocked()) return @[];   // (behind the Lock Screen or the Cover Sheet: none, 1.9.5.2)
    if (DMDesktopHasKeysNow()) return @[];   // (the desktop's keys meanwhile, 1.7.8: a native window's shortcut -- Command-Delete -- must not act on its own selection)
    return [w respondsToSelector:@selector(dm_keyCommands)] ? ((NSArray *(*)(id, SEL))objc_msgSend)(w, @selector(dm_keyCommands)) : @[];
}
- (id)forwardingTargetForSelector:(SEL)sel { return [gNativeActive respondsToSelector:sel] ? gNativeActive : [super forwardingTargetForSelector:sel]; }
- (BOOL)respondsToSelector:(SEL)sel { return [super respondsToSelector:sel] || (NSStringFromSelector(sel).length > 6 && [NSStringFromSelector(sel) hasPrefix:@"dm_key"] && [gNativeActive respondsToSelector:sel]); }
@end
// SpringBoard holds the keyboard focus while a native window is active (normally the front app has it), and gives it back when it is not
// (common/FocusLock.h: -lockFocusToSpringBoardWindowScene:forReason: on iPadOS 16/17, -lockFocusToSpringBoardForReason: on 15, the typed
// -focusLockSpringBoardWindowScene:forReason: on 18).
static id gNativeFocusLock;
static void DMKeyboardDockWatch(void);   // (Desktop.h: the Dock goes under while our own on-screen keyboard is up)
static void DMNativeFocus(BOOL take) {
#ifdef MSBD_M11_UNIT_TEST
    if (gMSBDTestNativeFocusFn) { gMSBDTestNativeFocusFn(take); return; }
#endif
    if (!take) {
        id l = gNativeFocusLock; gNativeFocusLock = nil;
        if (!l) return;
        MSBDFocusUnlock(l);
        DMLog(@"[native] keyboard focus given back to the apps");
        return;
    }
    if (gNativeFocusLock) return;
    DM_FEATURE_MARK("native-focus-lock");
    DMKeyboardDockWatch();
    NSString *how = nil;
    gNativeFocusLock = MSBDFocusLock(gNativeLayer.windowScene, @"MacStatusBar Finder", &how);
    DMLog([NSString stringWithFormat:@"[native] keyboard focus to SpringBoard: %@%@", gNativeFocusLock ? NSStringFromClass([gNativeFocusLock class]) : @"no lock", how ? [NSString stringWithFormat:@" (the %@ call)", how] : @""]);
}
static BOOL DMNativeYes(id self, SEL _cmd) { return YES; }
#include "../common/EditMenuRule.h"
static void DMNativeUpdateRotation(void);
static void DMNativeRelayoutForTurn(void);
static BOOL DMViewNearlyScreen(UIView *v);
static void DMNativeSyncTextEffectsLevel(void);
static UIView *gNativeRotator;
static UIWindow *gNativePinnedLayer;
static UIView *gNativePinnedRotator;

static void DMNativeKeepUIKitOverlaysInFront(UIWindow *layer) {
    if (!layer) return;
    NSArray<UIView *> *parents = layer.rootViewController.view ? @[layer, layer.rootViewController.view] : @[layer];
    for (UIView *parent in parents) {
        NSArray<UIView *> *subs = [parent.subviews copy];
        for (UIView *sub in subs) {
            if (sub == gNativeRotator || sub == gNativePinnedRotator || sub == gNativeKeys || sub == layer.rootViewController.view) continue;
            const char *cn = class_getName([sub class]);
            if (MSBDNativeIsOverlayClass(cn)) [parent bringSubviewToFront:sub];
        }
    }
}

static UIView *DMNativeOverlayHitInLayer(UIWindow *layer, CGPoint p, UIEvent *e) {
    if (!layer || gNativeAway) return nil;
    NSArray<UIView *> *parents = layer.rootViewController.view ? @[layer, layer.rootViewController.view] : @[layer];
    for (UIView *parent in parents) {
        for (UIView *sub in [parent.subviews reverseObjectEnumerator]) {
            if (sub == gNativeRotator || sub == gNativePinnedRotator || sub == gNativeKeys || sub == layer.rootViewController.view) continue;
            if (sub.hidden || sub.alpha < 0.01 || !sub.userInteractionEnabled) continue;
            if (!MSBDNativeIsOverlayClass(class_getName([sub class]))) continue;
            CGPoint q = [layer convertPoint:p toView:sub];
            UIView *hit = [sub hitTest:q withEvent:e];
            if (hit && hit != sub && !DMViewNearlyScreen(hit)) return hit;
            if (hit == sub && !DMViewNearlyScreen(sub)) return hit;
        }
    }
    return nil;
}

// (the layer's own layout pass: the system turns the window inside its rotation animation, so the container and the windows follow in the same
//  animation, at once -- not on the next timer tick)
static void DMNativeLayerLayout(UIWindow *self, SEL _cmd) {
    struct objc_super sup = { self, [self superclass] };
    ((void (*)(struct objc_super *, SEL))objc_msgSendSuper)(&sup, _cmd);
    DMNativeUpdateRotation();
    DMNativeRelayoutForTurn();
    DMNativeKeepUIKitOverlaysInFront(self);
}
static BOOL DMWindowPinBlocksUnpinnedNativePoint(UIWindow *layer, CGPoint layerPoint);
static id DMNativeLayerHitTest(UIWindow *self, SEL _cmd, CGPoint p, UIEvent *e) {
    if (gOverlay && gOverlay.superview && [gOverlay isDescendantOfView:self]) {   // (a Finder item menu is open: its catch-all takes every touch, closing it)
        struct objc_super sup = { self, [self superclass] };
        return ((id (*)(struct objc_super *, SEL, CGPoint, UIEvent *))objc_msgSendSuper)(&sup, _cmd, p, e);
    }
    if (self.rootViewController.presentedViewController) {   // (a Quick Look panel, an alert, a share sheet: modal, it takes every touch)
        struct objc_super sup = { self, [self superclass] };
        id hit = ((id (*)(struct objc_super *, SEL, CGPoint, UIEvent *))objc_msgSendSuper)(&sup, _cmd, p, e);
        if (DMTestFlag("/tmp/macstatusbar-debug") && e) DMLog([NSString stringWithFormat:@"[native] presented: hit at %@ -> %@", NSStringFromCGPoint(p), NSStringFromClass([hit class])]);
        return hit;
    }
    // (never in the menu bar's strip: a window whose top sits at the desktop's top grew its touch area 11 pt up over the menu bar on every side,
    //  and on iPadOS 15 the menu bar (UIStatusBarWindow, 999) is below the active layer -- the lower half of the menu titles and status items did
    //  nothing, iPadOS 15 30 Sep. Only the two bottom resize grips reach outside a window now.)
    CGPoint sp = [self convertPoint:p toCoordinateSpace:self.screen.coordinateSpace];
    if (sp.y < CGRectGetMinY(DMNativeDesktop())) return nil;
    // (faded out of the way of the App Library, an icon menu, the App Switcher or Guided Access, DMNativeTick: no window takes a touch -- the windows'
    //  own hit test let them go then, but the window under the point was still returned below, and the layer, over the Home Screen's window, took
    //  every App Library tap over a native window: iPadOS 16 16.7.7, iPadOS 15 15.6.1, 1.7.7 fix round)
    if (gNativeAway) return nil;
    if (DMWindowPinBlocksUnpinnedNativePoint(self, p)) return nil;
    UIView *overlayHit = DMNativeOverlayHitInLayer(self, p, e);
    if (overlayHit) return overlayHit;
    for (DMNativeWindow *w in [gNativeWindows reverseObjectEnumerator]) {
        if (w.hidden || ![w isDescendantOfView:self]) continue;
        CGPoint q = [self convertPoint:p toView:w];
        if ([w dm_takesPoint:q]) {
            struct objc_super sup = { self, [self superclass] };
            UIView *hit = ((id (*)(struct objc_super *, SEL, CGPoint, UIEvent *))objc_msgSendSuper)(&sup, _cmd, p, e);
            return hit ?: w;
        }
    }
    return nil;   // (outside every native window: the touch goes to whatever is below)
}
static UIWindow *DMNativeLayer(void) {
    if (gNativeLayer) return gNativeLayer;
    @try {
        Class base = objc_getClass("SBMainScreenActiveInterfaceOrientationWindow");
        SEL initRole = NSSelectorFromString(@"initWithRole:debugName:");
        if (!base || ![base instancesRespondToSelector:initRole]) { DMLog(@"[native] the window class or initializer is missing"); return nil; }
        Class sub = objc_getClass("MSBNativeLayer");
        if (!sub) {
            sub = objc_allocateClassPair(base, "MSBNativeLayer", 0);
            class_addMethod(sub, @selector(hitTest:withEvent:), (IMP)DMNativeLayerHitTest, "@@:{CGPoint=dd}@");
            // (it has to be able to become the key window, or a text field in a native window never gets the keys: SpringBoard's
            //  orientation-window class refused, the layer stayed non-key while Search was first responder)
            class_addMethod(sub, @selector(canBecomeKeyWindow), (IMP)DMNativeYes, "B@:");
            class_addMethod(sub, @selector(layoutSubviews), (IMP)DMNativeLayerLayout, "v@:");
            class_addMethod(sub, NSSelectorFromString(@"_canBecomeKeyWindow"), (IMP)DMNativeYes, "B@:");
            DMScrollTurnWindowClass(sub);   // (a trackpad's scroll in a turned window: UIKit is told the orientation it is shown in, StatusBar.x)
            objc_registerClassPair(sub);
        }
        UIWindow *w = ((id (*)(id, SEL, id, id))objc_msgSend)([sub alloc], initRole, @"SBFTraitsParticipantRoleRecordingIndicator", @"MacStatusBarNativeWindows");
        w.backgroundColor = [UIColor clearColor];
        w.windowLevel = kNWBackLevel;
        w.hidden = YES;
        w.overrideUserInterfaceStyle = [UIScreen mainScreen].traitCollection.userInterfaceStyle;   // (followed from here on: MSBDNativeStyleFollow)
        if (!w.rootViewController) w.rootViewController = [UIViewController new];   // (a presenter for alerts and share sheets)
        w.rootViewController.view.backgroundColor = [UIColor clearColor];
        gNativeKeys = [[DMNativeKeyView alloc] initWithFrame:CGRectMake(0, 0, 1, 1)];   // (the keyboard's first responder while a native window is active)
        gNativeKeys.userInteractionEnabled = NO;
        [(w.rootViewController.view ?: w) addSubview:gNativeKeys];
        w.rootViewController.view.backgroundColor = [UIColor clearColor];
        gNativeLayer = w;
        DMSnapInvalidate();
        DMLog([NSString stringWithFormat:@"[native] layer window made: %@ frame %@", NSStringFromClass([w class]), NSStringFromCGRect(w.frame)]);
    } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[native] layer window failed: %@", e]); }
    return gNativeLayer;
}
// SpringBoard can hold a window of its class dark after the iPad went light: our menus, dialogs and panels take the iPad's appearance on the watcher's tick
// (DMOverlayStyleFollow), and since 702 the layers of our own windows with them. Finder, the text window and Activity Monitor stayed as they were made.
MSBD_INTERNAL void MSBDNativeStyleFollow(UIUserInterfaceStyle now) {
    BOOL changed = NO;
    for (int i = 0; i < 2; i++) {
        UIWindow *l = i ? gNativePinnedLayer : gNativeLayer;
        if (l && l.overrideUserInterfaceStyle != now) { l.overrideUserInterfaceStyle = now; changed = YES; }
    }
    if (!changed) return;
    for (DMNativeWindow *w in [gNativeWindows copy]) [w setNeedsLayout];   // (the corner grips' colour is taken there)
    DMLog([NSString stringWithFormat:@"[native] our windows follow the appearance (%@)", now == UIUserInterfaceStyleDark ? @"dark" : @"light"]);
}
// The windows live in a container with the screen's shape, turned with the screen. On iPadOS 16 SpringBoard's orientation window keeps its
// portrait bounds while the scene is turned (our menu window has the same, see DMMenuHost): content put in it directly stayed portrait when the
// Home Screen turned. The container is turned to how the layer really lies on the screen (UIKit's own conversion), like the menus' rotator.
// Each layer is measured BY ITSELF (common/NativeTurn.h): on 16 such a window keeps the shape it was made or last shown in, so the native
// windows' layer and the pinned windows' layer can lie differently at the same moment (made in landscape: 1024 x 768 in portrait; made hidden:
// 768 x 1024 in landscape -- iPadOS 16.7.7). The pinned layer's container was given the native layer's turn and size, and a pinned Finder or
// Trash window was drawn a quarter or half turn off wherever the two lay differently (GitHub #22, 1.8.9.5).
// (only measured while the layer is on screen: a hidden window keeps stale bounds -- iPadOS 15 turns this window class itself once it
//  shows, and a turn worked out while hidden launched Finder sideways on iPadOS 15)
static BOOL DMNativeTurnRotator(UIWindow *l, UIView *rot, _Atomic int *scrollTurn, CGFloat *outAngle) {
    if (!l || !rot || l.hidden) return NO;
    CGSize screen = [UIScreen mainScreen].bounds.size, win = l.bounds.size;
    id<UICoordinateSpace> scr = [UIScreen mainScreen].coordinateSpace;
    CGPoint o = [l convertPoint:CGPointZero toCoordinateSpace:scr], x = [l convertPoint:CGPointMake(100, 0) toCoordinateSpace:scr];
    MSBDNativeRotator g = MSBDNativeRotatorFor(win.width, win.height, screen.width, screen.height, o.x, o.y, x.x, x.y);
    CGAffineTransform t = fabs(g.angle) > 0.01 ? CGAffineTransformMakeRotation(g.angle) : CGAffineTransformIdentity;
    if (scrollTurn) atomic_store(scrollTurn, MSBDScrollTurnOrientation(g.angle));   // (a trackpad's scroll in the windows is turned as they are shown: DMScrollDeltaToFixed)
    if (outAngle) *outAngle = g.angle;
    CGRect b = CGRectMake(0, 0, g.bw, g.bh);
    CGPoint c = CGPointMake(g.cx, g.cy);
    if (CGAffineTransformEqualToTransform(rot.transform, t) && CGRectEqualToRect(rot.bounds, b) && hypot(rot.center.x - c.x, rot.center.y - c.y) < 0.5) return NO;
    rot.transform = CGAffineTransformIdentity;
    rot.bounds = b;
    rot.center = c;
    rot.transform = t;
    return YES;
}
static void DMNativeUpdateRotation(void) {
    CGFloat angle = 0;
    if (DMNativeTurnRotator(gNativePinnedLayer, gNativePinnedRotator, &gDMNativePinnedScrollTurn, &angle))
        DMLog([NSString stringWithFormat:@"[native] turned: pinned container %@ angle %.0f (pinned layer %@, screen %@)", NSStringFromCGRect(gNativePinnedRotator.bounds), angle * 180.0 / M_PI,
               NSStringFromCGSize(gNativePinnedLayer.bounds.size), NSStringFromCGSize([UIScreen mainScreen].bounds.size)]);
    if (DMNativeTurnRotator(gNativeLayer, gNativeRotator, &gDMNativeScrollTurn, &angle))
        DMLog([NSString stringWithFormat:@"[native] turned: container %@ angle %.0f (layer %@, screen %@)", NSStringFromCGRect(gNativeRotator.bounds), angle * 180.0 / M_PI,
               NSStringFromCGSize(gNativeLayer.bounds.size), NSStringFromCGSize([UIScreen mainScreen].bounds.size)]);
}
static UIView *DMNativeHost(void) {
    UIWindow *l = DMNativeLayer(); if (!l) return nil;
    UIView *root = l.rootViewController.view ?: l;
    if (!gNativeRotator) { gNativeRotator = [UIView new]; gNativeRotator.backgroundColor = [UIColor clearColor]; }
    if (gNativeRotator.superview != root) [root addSubview:gNativeRotator];
    DMNativeUpdateRotation();
    return gNativeRotator;
}
// Where the app windows are right now: the highest level any engine's app window uses (Stage Manager's switcher window 5, Aerial / MilkyWay
// window layer, Zetsu's own windows). The active native window sits just above; our menu bar (1040) stays above everything.
static CGFloat DMNativeFrontLevel(void) {
    CGFloat top = 5.0;
    for (UIWindow *w in DMAllWindows()) {
        if (w.hidden || w == gNativeLayer || w.windowLevel >= kMenuWindowLevel - 1.0) continue;
        NSString *c = NSStringFromClass([w class]);
        // (AXPassthroughWindow: MilkyWay4's window layer on iPadOS 15, 1033 -- left out, an active Finder stood at 6, behind every MilkyWay4 window and
        //  the Dock, its window not to be seen while the menu bar said Finder: iPadOS 15 15.6.1, 1.6.0, there since the first native window. The Dock's
        //  floor, the desktop's rename window and the Mac Switcher already count it.)
        if ([c isEqualToString:@"AerialWindow"] || [c containsString:@"MilkyWay"] || [c isEqualToString:@"AXPassthroughWindow"] || DMIsZetsuWindow(w)) top = MAX(top, w.windowLevel);
    }
    CGFloat want = MIN(top + 1.0, kMenuWindowLevel - 2.0);
    // (a status bar menu or dialog is open: the native windows stand just below the window it is shown in, like the engines' windows -- on
    //  iPadOS 15 menus open in the status bar's own window (999), under an active Finder (1034): the menu was hidden behind Finder, iPadOS 15 30 Sep)
    UIWindow *menuHost = gOverlay.window;
    if (menuHost && menuHost != gNativeLayer) want = MIN(want, menuHost.windowLevel - 0.5);
    // (a Dock icon's menu, open: just under the Dock's window that holds it, as the engines' windows go under the Dock then (kBelowDockLevel) --
    //  an active native window stood at 1034 on Aerial, over the Dock's window (25), and Activity Monitor's own Dock menu opened behind its window:
    //  its rows and a tap beside it went to the window, iPadOS 15 15.6.1, 1.7.7 RC. Over it now, the Dock's window takes every touch it answers while the
    //  menu is open (its hit test keeps them, 1.7.7 fix round).)
    UIWindow *dockMenuHost = gDockMenuOpen ? gDockMenuWindow : nil;
    if (dockMenuHost && dockMenuHost != gNativeLayer) want = MIN(want, dockMenuHost.windowLevel - 0.5);
    return want;
}
static void DMFinderPublishWindowCount(void);
static void DMWindowPinSyncNative(void);
static void DMNativeApplyLevel(void) {
    DMFinderPublishWindowCount();   // (the Dock's Finder dot: a window opened, closed or minimized passes here)
    if (!gNativeLayer) return;
    BOOL any = NO; for (DMNativeWindow *w in gNativeWindows) if (!w.hidden) any = YES;
    gNativeLayer.hidden = !any;
    CGFloat want = gNativeActive ? DMNativeFrontLevel() : kNWBackLevel;
    if (fabs(gNativeLayer.windowLevel - want) > 0.01) {
        gNativeLayer.windowLevel = want;
        DMLog([NSString stringWithFormat:@"[native] layer at level %.1f (%@)", want, gNativeActive ? [@"active: " stringByAppendingString:gNativeActive.title ?: @"?"] : @"inactive"]);
    }
    DMWindowPinSyncNative();
    DMNativeSyncTextEffectsLevel();
}
static void DMNativeFollowActiveEditMenu(void);
static NSMapTable<UIWindow *, NSArray<NSNumber *> *> *gNativeTextEffectsSaved;
static void DMNativeSyncTextEffectsLevel(void) {
    UIWindow *hostLayer = gNativeActive.window ?: gNativeLayer;
    BOOL active = gNativeActive != nil && !gNativeActive.hidden;
    BOOL hidden = !hostLayer || hostLayer.hidden;
    if (!gNativeTextEffectsSaved) gNativeTextEffectsSaved = [NSMapTable weakToStrongObjectsMapTable];
    if (!active || gNativeAway || hidden) {
        for (UIWindow *tew in [[gNativeTextEffectsSaved keyEnumerator] allObjects]) {
            NSArray<NSNumber *> *pair = [gNativeTextEffectsSaved objectForKey:tew];
            if (pair.count == 2 && fabs(tew.windowLevel - pair[1].doubleValue) < 0.05) {
                tew.windowLevel = pair[0].doubleValue;
            }
        }
        [gNativeTextEffectsSaved removeAllObjects];
        return;
    }
    static dispatch_once_t obsOnce;
    dispatch_once(&obsOnce, ^{
        for (NSNotificationName nn in @[UIWindowDidBecomeVisibleNotification, UIKeyboardWillShowNotification, UIKeyboardDidShowNotification]) {
            [[NSNotificationCenter defaultCenter] addObserverForName:nn object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
                if (gNativeActive && !gNativeAway) DMNativeFollowActiveEditMenu();
            }];
        }
    });
    UIScreen *mainScr = [UIScreen mainScreen];
    for (UIWindow *w in DMAllWindows()) {
        if (w.hidden || (w.screen ?: mainScr) != mainScr) continue;
        NSString *cn = NSStringFromClass([w class]);
        if (![cn containsString:@"TextEffects"]) continue;
        NSArray<NSNumber *> *saved = [gNativeTextEffectsSaved objectForKey:w];
        double baseLevel = saved.count == 2 ? saved[0].doubleValue : w.windowLevel;
        double raised = baseLevel;
        if (MSBDNativeTextEffectsLevel(true, gNativeAway, false, hostLayer.windowLevel, kMenuWindowLevel, baseLevel, &raised)) {
            if (fabs(w.windowLevel - raised) > 0.01) w.windowLevel = raised;
            [gNativeTextEffectsSaved setObject:@[@(baseLevel), @(raised)] forKey:w];
        } else if (saved.count == 2) {
            if (fabs(w.windowLevel - saved[1].doubleValue) < 0.05) w.windowLevel = baseLevel;
            [gNativeTextEffectsSaved removeObjectForKey:w];
        }
    }
}

__attribute__((unused)) static UIResponder *DMNativeActiveTypingResponder(DMNativeWindow *nw) {
    if (!nw || nw.hidden) return nil;
    UIWindow *hostLayer = nw.window ?: gNativeLayer;
    UIResponder *fr = nil;
    @try { fr = hostLayer ? [hostLayer valueForKey:@"firstResponder"] : nil; } @catch (id e) { fr = nil; }
    if ([fr isKindOfClass:[UIView class]] && [(UIView *)fr isDescendantOfView:nw]) return fr;
    NSMutableArray<UIView *> *q = [NSMutableArray arrayWithObject:nw];
    int visited = 0;
    while (q.count && visited < 8192) {
        UIView *v = q.firstObject; [q removeObjectAtIndex:0];
        visited++;
        if (v.isFirstResponder) return v;
        if (!v.hidden) [q addObjectsFromArray:v.subviews];
    }
    return nil;
}

static void DMNativeFollowActiveEditMenu(void) {
    if (!gNativeActive || gNativeActive.hidden || gNativeAway) { DMNativeSyncTextEffectsLevel(); return; }
    UIWindow *hostLayer = gNativeActive.window ?: gNativeLayer;
    if (hostLayer) DMNativeKeepUIKitOverlaysInFront(hostLayer);
    DMNativeSyncTextEffectsLevel();
}

// The native window that acts as the front app for the menu bar, or nil.
static DMNativeWindow *DMNativeActiveApp(void) { return (gNativeActive && !gNativeActive.hidden && !gNativeLayer.hidden) ? gNativeActive : nil; }
static BOOL DMNativeAnyActive(void) { return DMNativeActiveApp() != nil; }   // (StatusBar.x's Command-Tab hooks)
// Traffic lights: each native window's lights stand for it alone ("native:<address>"), and while one is active that is the active window for every
// set of lights (DMActiveBundleForLights) -- exactly one colored set on the screen, as on a Mac.
static NSString *DMNativeLightsTokenFor(DMNativeWindow *w) { return w ? [NSString stringWithFormat:@"native:%p", w] : nil; }
static NSString *DMNativeLightsToken(void) { return DMNativeLightsTokenFor(DMNativeActiveApp()); }
static void DMDesktopYieldKeys(void);   // (Desktop.h)
static void DMAMCmdTabAppsForward(void);   // (ActMonDock.h: the apps have the screen again, for Command-Tab's order, 1.7.8)
// The active window has the keys: SpringBoard holds the keyboard focus, the layer is the key window, and our key view its first responder -- unless
// something is presented over the windows, or a text field of this window has the typing.
#include "../common/WindowPin.h"
#if MSBD_EXT15
// Our own windows on an external display (MSBDNativeWindowDisplay.h, at this file's end): a window shown there is never one of the iPad's.
static BOOL MSBDDisplayWinIs(DMNativeWindow *w);
static BOOL MSBDDisplayWinIsActive(DMNativeWindow *w);
static BOOL MSBDDisplayWinSetActive(DMNativeWindow *w);
static BOOL MSBDDisplayWinShow(DMNativeWindow *w);
static BOOL MSBDDisplayWinClosed(DMNativeWindow *w);
static BOOL MSBDDisplayWinMinimize(DMNativeWindow *w, BOOL now);
static int MSBDDisplayWinEnter(DMNativeWindow *w);
static void MSBDDisplayWinLeave(int *entered);
static BOOL MSBDDisplayWinTileDrag(DMNativeWindow *w, UIGestureRecognizer *g, CGRect before);
static BOOL MSBDDisplayWinDesk(CGRect *out);
static DMNativeWindow *MSBDDisplayFinderFront(void);
static BOOL MSBDDisplayFinderDockTapped(void);
static UIView *MSBDDisplayWinMenuHost(void);
static BOOL MSBDDisplayWinSecondary(UIView *in);
@class DMFDrag;
static UIView *MSBDDisplayDragHost(DMFDrag *d);
static BOOL MSBDDisplayDragMove(DMFDrag *d, CGPoint sp, BOOL option);
static BOOL MSBDDisplayDragEnd(DMFDrag *d, CGPoint sp, BOOL drop, BOOL option);
static NSArray<DMNativeWindow *> *MSBDDisplayWinsWith(NSArray<DMNativeWindow *> *ipads);
#endif
// Every window of ours, wherever it is shown: the iPad's and the ones on an external display. For what has to reach a window by what it shows -- a
// folder's size, a drive that went, Quick Look of a file, Finder switched off. ROOT CAUSE of a Finder window on the display whose folder sizes and
// Get Info never filled in, and of a second window for a file that was open there: those loops went through the iPad's list, in which such a window
// never is. The iPad's own stacking, places, desktops and Dock keep to gNativeWindows.
static NSArray<DMNativeWindow *> *DMNativeWindowsEverywhere(void) {
#if MSBD_EXT15
    return MSBDDisplayWinsWith(gNativeWindows);
#else
    return [gNativeWindows copy];
#endif
}
MSBD_INTERNAL NSArray<DMNativeWindow *> *MSBDNativeWindowsEverywhere(void);   // (the desktop's: MSBDDesktopNotes.m)
MSBD_INTERNAL NSArray<DMNativeWindow *> *MSBDNativeWindowsEverywhere(void) { return DMNativeWindowsEverywhere(); }
static BOOL gNativeKeysHeld;                   // (given back for the Lock Screen or the Cover Sheet, to be taken again: DMNativeKeysForLock)
static __weak UIResponder *gNativeTypingWas;   // (... and the text field or view the typing was in)
static void DMNativeTakeKeys(DMNativeWindow *w) {
    if (MSBDKeysLocked()) { gNativeKeysHeld = YES; return; }   // (made active behind the Lock Screen or the Cover Sheet: the keys come with the screen, 1.9.5.2)
    DMNativeFocus(YES);
    // (typing goes to the active window only: a text field / view of this window keeps its own host layer -- gNativePinnedLayer when pinned, else
    //  gNativeLayer -- as keyWindow; otherwise gNativeLayer is keyWindow and gNativeKeys takes first responder for hardware shortcuts)
    UIWindow *host = w.window ?: gNativeLayer;
    UIResponder *fr = nil; @try { fr = host ? [host valueForKey:@"firstResponder"] : nil; } @catch (id e) {}
    BOOL typingHere = host && [UIResponder dm_currentFirstResponderIsIn:host] && [fr isKindOfClass:[UIView class]] && [(UIView *)fr isDescendantOfView:w];
    BOOL modalUp = gNativeLayer.rootViewController.presentedViewController != nil || (gNativePinnedLayer && gNativePinnedLayer.rootViewController.presentedViewController != nil);
    MSBDPinNativeKeyFocus kf = MSBDPinDecideNativeKeyFocus(typingHere ? 1 : 0, modalUp ? 1 : 0);
    if (kf.hostLayerTakesKey) {
        if (!host.isKeyWindow) [host makeKeyWindow];
    } else {
        if (!gNativeLayer.isKeyWindow) [gNativeLayer makeKeyWindow];
        if (kf.keyCatcherTakesFirstResponder && !gNativeKeys.isFirstResponder) [gNativeKeys becomeFirstResponder];
    }
}
static void DMNativeSetActive(DMNativeWindow *w) {
#if MSBD_EXT15
    if (DM_DISPDESK && w && MSBDDisplayWinSetActive(w)) return;   // (a window on an external display: that display's active one, never the iPad's)
#endif
    if (!w) DMNativeFocus(NO);   // (no native window active: the keyboard goes back to the apps, whatever the path here)
    if (w && w != gNativeActive) DMHomeFolderMovedOn(@"a native window was made active");   // (a folder the windows stepped aside for no longer counts, StatusBar.x)
    // (a native window made active -- touched, opened, brought forward -- has the keys again, not the desktop that was clicked meanwhile, 1.7.8)
    if (w) DMDesktopYieldKeys();
    if (w == gNativeActive) { if (w) DMNativeTakeKeys(w); DMNativeApplyLevel(); return; }
    DMNativeWindow *was = gNativeActive;
    gNativeActive = w;
    if (was) { [was endEditing:YES]; [was setNeedsLayout]; if (was.onActiveChanged) was.onActiveChanged(was, NO); }
    if (w && !was) { gNativeFrontAtActivation = [DMActiveApp() bundleIdentifier] ?: @""; gNativeActivatedAt = CACurrentMediaTime(); }
    if (w) {
        [gNativeWindows removeObjectIdenticalTo:w]; [gNativeWindows addObject:w];
        [w.superview bringSubviewToFront:w];
        [w setNeedsLayout]; if (w.onActiveChanged) w.onActiveChanged(w, YES);
        DMNativeTakeKeys(w);
    } else {
        if ([gNativeLayer isKeyWindow]) [gNativeLayer endEditing:YES];
        if (gNativePinnedLayer && [gNativePinnedLayer isKeyWindow]) [gNativePinnedLayer endEditing:YES];
        [gNativeKeys resignFirstResponder];
        DMNativeFocus(NO);
    }
    DMNativeApplyLevel();
    DMNativeMenuBarChanged();
    DMLightGroupsRefresh();   // (the lights: this window's colored, every other window's grey)
    if (!w) DMAMCmdTabAppsForward();   // (the apps have the screen again: Command-Tab's order looks at the app in front only once they settled)
}
// The Lock Screen or the Cover Sheet comes and goes (common/LockedKeys.h, 1.9.5.2). The active window stays the active one -- it is still in front when
// the screen is back -- but holds nothing of the keyboard meanwhile: SpringBoard's focus, the typing in its field and the catcher of its shortcuts
// are given back, and come back with the screen, the typing into the same field while that is still shown.
static UIResponder *DMNativeTypingIn(DMNativeWindow *w) {
    UIWindow *host = w.window ?: gNativeLayer;
    if (!w || !host || ![UIResponder dm_currentFirstResponderIsIn:host]) return nil;
    UIResponder *fr = nil; @try { fr = [host valueForKey:@"firstResponder"]; } @catch (id e) {}
    return [fr isKindOfClass:[UIView class]] && [(UIView *)fr isDescendantOfView:w] ? fr : nil;
}
static void DMNativeKeysForLock(BOOL locked) {
    if (!gNativeKeysHeld && (!locked || !gNativeActive)) return;
    if (DMTestFlag("/tmp/msb-lockkeys-nogive")) locked = NO;   // (debug: only the presses are refused)
    DMNativeWindow *w = locked ? gNativeActive : DMNativeActiveApp();
    UIResponder *typing = locked ? DMNativeTypingIn(w) : nil;
    NSString *front = locked ? nil : [DMActiveApp() bundleIdentifier];
    BOOL otherApp = front.length && gNativeFrontAtActivation && ![front isEqualToString:gNativeFrontAtActivation];
    switch (MSBDLockKeysStepFor(locked, gNativeKeysHeld, w != nil, typing || gNativeFocusLock || gNativeKeys.isFirstResponder, otherApp)) {
        case kMSBDLockKeysGive:
            DM_FEATURE_MARK("native-keys-lock");
            DMLog([NSString stringWithFormat:@"[lockkeys] the Lock Screen or the Cover Sheet shows: %@ gives the keyboard back (typing in %@)", NSStringFromClass([w class]), typing ? NSStringFromClass([typing class]) : @"nothing"]);
            gNativeKeysHeld = YES;
            if (typing) gNativeTypingWas = typing;
            [w endEditing:YES];
            [gNativeLayer endEditing:YES];
            [gNativePinnedLayer endEditing:YES];
            [gNativeKeys resignFirstResponder];   // (after the fields: a rename's end hands it the keys)
            DMNativeFocus(NO);
            break;
        case kMSBDLockKeysTake: {
            gNativeKeysHeld = NO;
            UIView *back = (UIView *)gNativeTypingWas; gNativeTypingWas = nil;
            BOOL shown = back.window != nil && [back isDescendantOfView:w] && !DMDesktopHasKeysNow() && !gNativeLayer.rootViewController.presentedViewController;
            for (UIView *v = back; v && shown; v = v.superview) if (v.hidden || v.alpha < 0.01) shown = NO;
            DMLog([NSString stringWithFormat:@"[lockkeys] the screen is back: %@ has the keyboard again (typing in %@)", NSStringFromClass([w class]), shown ? NSStringFromClass([back class]) : @"nothing"]);
            DMNativeTakeKeys(w);
            if (shown) { if (!back.window.isKeyWindow) [back.window makeKeyWindow]; [back becomeFirstResponder]; }   // (after the focus, as a tap in the field)
            break;
        }
        case kMSBDLockKeysForget: gNativeKeysHeld = NO; gNativeTypingWas = nil; break;
        case kMSBDLockKeysWait: case kMSBDLockKeysNothing: break;
    }
}
// An app comes forward by another way than a touch (Command-Tab's pick): the native windows step back behind the app windows, as an app icon's tap
// makes them (the front-app watcher can't see the app that was already in front behind them come forward).
#include "../common/WindowOrder.h"
static void DMNativeStepBack(NSString *why) {
#if MSBD_EXT15
    if (DM_DISPDESK) { MSBDDisplayWinStepBack(why); MSBDDeskKeys(NO); }   // (and the ones on an external display; the keyboard there is no longer SpringBoard's)
#endif
    if (!gNativeActive) return;
    DMLog([NSString stringWithFormat:@"[native] %@: native windows inactive", why]);
    DMNativeSetActive(nil);
}
// 1.8.9.1 (B127): Window > Bring All to Front for our native windows (Finder, TextEdit): all visible native windows come forward, and any smaller
// visible native window completely covered by a larger one rises above it in relative order instead of being re-buried by [active activate].
static void DMNativeBringAllToFront(DMNativeWindow *active) {
    NSArray<DMNativeWindow *> *snap = [gNativeWindows copy];
    int n = (int)MIN(snap.count, (NSUInteger)64), apps[64], order[64];
    CGRect frames[64]; bool shown[64];
    for (int i = 0; i < n; i++) {
        DMNativeWindow *x = snap[i];
        shown[i] = !x.hidden && x.superview != nil;
        frames[i] = shown[i] ? x.frame : CGRectNull;
        apps[i] = shown[i] ? 1 : 0;
    }
    if (active && !active.hidden) [active activate];
    int m = MSBDOrderBringAllToFront(apps, frames, shown, n, 1, order);
    DMNativeWindow *top = nil;
    for (int i = 0; i < m; i++) {
        if (!shown[order[i]]) continue;
        DMNativeWindow *x = snap[order[i]];
        [gNativeWindows removeObjectIdenticalTo:x]; [gNativeWindows addObject:x];
        [x.superview bringSubviewToFront:x];
        top = x;
    }
    if (top && top != gNativeActive) DMNativeSetActive(top);
}
// SpringBoard saw a touch begin (-[SpringBoard sendEvent:]): in a native window it becomes active; in an app window or on the Home Screen the
// native windows become inactive. Touches on our menu bar, menus, the Dock or the system's own overlays change nothing (Finder's menus are used
// from the menu bar while Finder stays active).
// A window above the native layer that really takes a touch there (our menus, the Dock, an alert) -- not SpringBoard's full-screen helpers that
// answer every hit test (the keyboard's text-effects windows, the system gesture window, the status bar, Stage Manager's pass-through views).
// (p is a point of the iPad's: a window of another display that has something at the same numbers covers nothing here, 646. An uncovered Finder window did
//  not take a click or a scroll there, and stayed active when the app beside it was clicked)
static BOOL DMOnIPadScreen(UIWindow *w) { UIScreen *s = w.screen; return !s || s == [UIScreen mainScreen]; }
static UIWindow *DMNativeWindowTaking(CGPoint p, CGFloat aboveLevel) {
    for (UIWindow *w in DMAllWindows()) {
        if (w.hidden || w == gNativeLayer || w.windowLevel <= aboveLevel || w.alpha < 0.01 || !DMOnIPadScreen(w)) continue;
        NSString *c = NSStringFromClass([w class]);
        if (DMSBIsBarWindowName(c) || [c isEqualToString:@"_UISystemGestureWindow"] || [c containsString:@"Recording"] || [c containsString:@"TextEffects"]
            || [c containsString:@"RemoteKeyboard"] || [c containsString:@"InputWindow"]) continue;
        UIView *h = [w hitTest:[w convertPoint:p fromCoordinateSpace:w.screen.coordinateSpace] withEvent:nil];   // (p: the SCREEN's point)
        if (!h || h == w || h == w.rootViewController.view || [NSStringFromClass([h class]) containsString:@"PassThrough"] || [NSStringFromClass([h class]) isEqualToString:@"SBFluidSwitcherContentView"]) continue;
        return w;
    }
    return nil;
}
// The native window a touch at this SCREEN point is for, or nil: a visible native window there that nothing above it takes (while inactive the
// layer sits behind the apps: an app window over it keeps its touches). A panel or sheet up over Finder: the active window (modal, every touch).
static BOOL gNativeLastHitChrome;   // (the last DMNativeWindowAtScreenPoint answer was on a window's title bar or resize corner)
static DMNativeWindow *DMNativeWindowAtScreenPoint(CGPoint p) {
    gNativeLastHitChrome = NO;
    if (!gNativeLayer || gNativeLayer.hidden || gNativeAway || !gNativeWindows.count || gNativeRotator.alpha < 0.01) return nil;
    CGPoint lp = [gNativeLayer convertPoint:p fromCoordinateSpace:gNativeLayer.screen.coordinateSpace];
    UIView *hit = DMNativeLayerHitTest(gNativeLayer, @selector(hitTest:withEvent:), lp, nil);
    BOOL hitPinned = NO;
    if (gNativePinnedLayer && !gNativePinnedLayer.hidden) {
        CGPoint pp = [gNativePinnedLayer convertPoint:p fromCoordinateSpace:gNativePinnedLayer.screen.coordinateSpace];
        UIView *ph = DMNativeLayerHitTest(gNativePinnedLayer, @selector(hitTest:withEvent:), pp, nil);
        if (ph) { hit = ph; hitPinned = YES; }
    }
    if (!hit) return nil;
    for (UIView *v = hit; v; v = v.superview) if ([v isKindOfClass:[DMNativeWindow class]]) { gNativeLastHitChrome = [(DMNativeWindow *)v dm_isChrome:hit]; break; }
    if (!hitPinned && !gNativeActive && DMNativeWindowTaking(p, gNativeLayer.windowLevel)) return nil;
    for (UIView *v = hit; v; v = v.superview) if ([v isKindOfClass:[DMNativeWindow class]]) return (DMNativeWindow *)v;
    return gNativeActive;
}
// The same for a touch SpringBoard's system gestures see (-[SBFluidSwitcherGestureManager gestureRecognizer:shouldReceiveTouch:]): its screen
// point from the touch's own window (the system gesture window is portrait on iPadOS 16 in landscape). Asked once per recogniser for the same
// touch: the answer is kept for that touch.
static DMNativeWindow *DMNativeWindowForTouch(UITouch *t, BOOL *onChrome) {
    static __weak UITouch *lastTouch; static NSTimeInterval lastStamp; static __weak DMNativeWindow *lastWin; static BOOL lastChrome;
    if (onChrome) *onChrome = NO;
    if (!t) return nil;
    if (t == lastTouch && t.timestamp == lastStamp) { if (onChrome) *onChrome = lastChrome; return lastWin; }
    UIScreen *screen = t.window.screen ?: [UIScreen mainScreen];
    if (screen != [UIScreen mainScreen]) return nil;   // (native windows are on the iPad's screen only)
    CGPoint p = t.window ? [t.window convertPoint:[t locationInView:t.window] toCoordinateSpace:screen.coordinateSpace] : [t locationInView:nil];
    DMNativeWindow *w = DMNativeWindowAtScreenPoint(p);
    lastTouch = t; lastStamp = t.timestamp; lastWin = w; lastChrome = w && gNativeLastHitChrome;
    if (onChrome) *onChrome = lastChrome;
    return w;
}
// Is this SCREEN point on SpringBoard's own keyboard (shown for one of our fields)? Its windows answer hit tests over the whole screen, so only the
// keyboard's own visible part counts (UIInputSetHostView, the view the keyboard is shown in). A key press must not count as a click outside:
// it sent a native window back, and ended a name being edited on the desktop -- the keyboard went away with the first key (iPadOS 16, iPadOS 16).
// (only while it is really up: gOwnKeyboardFrame, from the keyboard's own show / hide notifications -- the host view keeps its frame and stays
//  unhidden after the keyboard went, and a later tap there on an app window left Finder active in front of it)
// iPadOS 18 also keeps host views as big as the whole screen in both keyboard windows (18.5, a hardware keyboard: one of {0, 0, 1366, 1024} in
// UITextEffectsWindow and in UIRemoteKeyboardWindow, next to the keyboard's own {0, 952.5, 1366, 509}): no keyboard covers the whole screen, so
// such a view is a container, looked into, never the keyboard -- every tap counted as one on the keyboard, and a tap on an app window left a
// typing Finder or TextEdit window active in front of it (iPadOS 18, 1.6.0). Looked into as a level of its own (four levels, as before, below it).
// Also what the keyboard window itself shows at the point (its hit test; the window and views as big as the screen are no answer -- they take
// every point): the keyboard's own menu (18's "Show Keyboard / Show Emoji" from the bar of a hardware keyboard, a _UIContextMenuContainerView in
// UITextEffectsWindow, not in any host: a tap on it sent Finder back and the keyboard went, iPadOS 18 18.5), a key of a keyboard drawn straight in a
// host as big as the screen (1.6.0 code review: the floating keyboard).
// Each keyboard window's own root, UIInputSetContainerView, is a UIInputSetHostView too (a subclass) and is never the keyboard either: as big as its
// window, it took every point for one on the keyboard (15-17 before 1.6.0); a text effects window of another scene has one of {1024, 512}, which
// lies over the left half of the screen once converted (iPadOS 16, 16.7.7) -- a tap on an app window there left Finder active. Looked into, like a
// host as big as the screen (StatusBar.x DMKeyboardHostIsContainer).
// With no docked on-screen keyboard up (gOwnKeyboardFrame empty: a hardware keyboard's bar only -- {0, 834, 0, 0} on 15.6.1 --, or the floating
// keyboard -- {0, 0, 0, 0}) only the keyboard window's own hit test is asked, and only a view narrower than the screen counts: the bar's buttons
// and pill, the bar's menu ("Keyboard Settings... / Show Keyboard / Show Emoji", a stack view in UIRemoteKeyboardWindow on 15), the floating
// keyboard's keys (its layout view, 320 x 216). Before, nothing counted then: a tap on "Show Keyboard" sent Finder back, its search field lost the
// typing and no keyboard came, and a key of the floating keyboard did the same (iPadOS 15 15.6.1, 1.6.0 parity check; also in 1.5.2; 18's hardware
// keyboard has a 3 pt frame, so a8c29de's hit test already ran there). The bar's own view (TUISystemInputAssistantView) is as wide as the screen
// and clear, and a touch on its clear part goes on to the window below (iPadOS 15: a tap at {30, 800} reached the Home Screen), so a hit that wide is no
// answer without a docked keyboard.
static CGRect gOwnKeyboardFrame;           // (our own keyboard on the screen, screen points; zero when none -- Desktop.h's keyboard watch)
// A view about as big as the screen is a container, never a keyboard or a menu: none of them is 90% of the screen's width and 75% of its height.
// (The keyboard windows' hits here; the desktop's typing window's own hit test too, Desktop.h DMDesktopRenameHitTest: UIKit's menu containers there.)
static BOOL DMViewNearlyScreen(UIView *v) {
    CGSize b = v.bounds.size, s = [UIScreen mainScreen].bounds.size;
    CGFloat sw = MAX(s.width, s.height), sh = MIN(s.width, s.height);
    return (b.width >= sw * 0.9 && b.height >= sh * 0.75) || (b.height >= sw * 0.9 && b.width >= sh * 0.75);
}
static UIView *DMKeyboardWindowHit(UIWindow *w, CGPoint wp) {   // (what a keyboard window shows at that point of its own: a view of its own there, else nil)
    UIView *hit = nil;
    @try { hit = [w hitTest:wp withEvent:nil]; } @catch (NSException *e) { hit = nil; }
    if (!hit || hit == w || hit.hidden || hit.alpha < 0.01 || DMKeyboardHostIsContainer(hit) || hit.bounds.size.height <= 1.0 || hit.bounds.size.width <= 1.0) return nil;
    if (DMViewNearlyScreen(hit)) return nil;   // (nearly the whole screen is a container too)
    return hit;
}
// (screen: whose, p in its points. Whether a keyboard is up is only watched on the iPad's; on another display, where a banner's reply can be typed, a host
//  as tall as a docked keyboard says it: a hardware keyboard's bar is no key of ours, 706)
static BOOL DMPointOnKeyboardOf(CGPoint p, UIScreen *screen) {
    BOOL pad = screen == [UIScreen mainScreen];
    BOOL keyboardUp = pad && !CGRectIsEmpty(gOwnKeyboardFrame);   // (no: a hardware keyboard's bar, or the floating keyboard -- see above)
    Class host = objc_getClass("UIInputSetHostView");
    if (!host) return NO;
    for (UIWindow *w in DMAllWindows()) {
        if (w.hidden || w.alpha < 0.01 || (w.screen ?: [UIScreen mainScreen]) != screen) continue;
        NSString *c = NSStringFromClass([w class]);
        if (![c containsString:@"RemoteKeyboard"] && ![c containsString:@"TextEffects"]) continue;
        id<UICoordinateSpace> scr = (w.screen ?: [UIScreen mainScreen]).coordinateSpace;
        UIView *shown = DMKeyboardWindowHit(w, [w convertPoint:p fromCoordinateSpace:scr]);
        if (shown && (keyboardUp || [shown convertRect:shown.bounds toCoordinateSpace:scr].size.width < scr.bounds.size.width * 0.9)) return YES;
        if (pad && !keyboardUp) continue;   // (the hosts keep their frames when no keyboard is up: only while it is)
        // (each view with the levels still to look into below it: four from the window, as before 1.6.0; a container takes none)
        NSMutableArray<UIView *> *todo = [NSMutableArray arrayWithObject:w];
        NSMutableArray<NSNumber *> *left = [NSMutableArray arrayWithObject:@4];
        while (todo.count) {
            UIView *v = todo.lastObject; int n = left.lastObject.intValue;
            [todo removeLastObject]; [left removeLastObject];
            if (n <= 0) continue;
            for (UIView *sub in v.subviews) {
                if (sub.hidden || sub.alpha < 0.01) continue;
                if ([sub isKindOfClass:host]) {
                    CGPoint lp = [sub convertPoint:p fromCoordinateSpace:scr];
                    if (DMKeyboardHostIsContainer(sub)) { [todo addObject:sub]; [left addObject:@(n)]; continue; }   // (the window's root, or the whole screen: a container)
                    if (sub.bounds.size.height > (pad ? 1.0 : 150.0) && CGRectContainsPoint(sub.bounds, lp)) return YES;
                } else { [todo addObject:sub]; [left addObject:@(n - 1)]; }
            }
        }
    }
    return NO;
}
static BOOL DMPointOnOwnKeyboard(CGPoint p) {   // (the iPad's)
    return DMPointOnKeyboardOf(p, [UIScreen mainScreen]);
}
// The last press that brought a native window forward, and the window in front before it. A drag that press starts (an item of a Finder window
// that was behind) sends the window back behind the one that was in front, as a Mac's Finder drags from an inactive window without activating
// it: brought forward at the press, the source covered the window the item was dragged to, and the drop landed in the source's own folder
// ("nothing to do") -- two overlapping Finder windows, iPadOS 18 18.5, 25 Oct. The window still comes forward for a press that is not a drag.
static __weak DMNativeWindow *gNativeRaisedFrom, *gNativeRaisedTo;
static CFTimeInterval gNativeRaisedAt;
static BOOL DMNativeUndoRaise(DMNativeWindow *source) {
    DMNativeWindow *back = gNativeRaisedFrom;
    if (!source || source != gNativeRaisedTo || !back || back.hidden || CACurrentMediaTime() - gNativeRaisedAt > 3.0) return NO;
    gNativeRaisedTo = nil;
    DMNativeSetActive(back);
    return YES;
}
// A pointer's secondary click on a native window (1.8.8.1, B63): a mouse's right button, a trackpad's two-finger click, or its two-finger tap with
// Tap to Click. It reaches SpringBoard as a DIRECT touch (type 0: SpringBoard does not opt into indirect input) whose event has the secondary
// button, and UIKit gives that touch to one kind of recognizer only, a context menu interaction's own: every other recognizer allows the primary
// button alone, whatever its buttonMaskRequired says (UIKit 18.7, the Mac's copy: -[UIGestureRecognizer _defaultAllowedMouseButtons] is 1, and 3
// only for its contextual menu recognizer). Finder's own secondary-click taps (Indirect Pointer touches only, the secondary button) so never saw
// one, and its menus did not open.
// A window's menu opens from its context menu interaction's ask for a configuration instead, which comes as the button goes down; a finger's
// press and a primary click are asked about too, so SpringBoard's -sendEvent: notes here each press that begins on the layer, with its buttons.
static __weak UITouch *gNativePressTouch;
static NSInteger gNativePressButtons;
static BOOL gNativePressTaken;
__attribute__((noinline)) static void DMNativeNotePress(UIEvent *e) {   // (a symbol of its own, as DMNativeTouchBegan: a crash here is Finder's)
    for (UITouch *t in e.allTouches) {
        if (gNativePinnedLayer && t.window == gNativePinnedLayer && t.phase == UITouchPhaseBegan) goto note_it;
        if (t.phase != UITouchPhaseBegan || !gNativeLayer || t.window != gNativeLayer) continue;   // (not the system gestures' copy of it)
    note_it:;
        NSInteger b = 0;
        if (@available(iOS 13.4, *)) b = (NSInteger)e.buttonMask;
        gNativePressTouch = t; gNativePressButtons = b; gNativePressTaken = NO;
        return;
    }
}
// (a mouse's or a trackpad's click reaches SpringBoard as a direct touch too: its buttons tell, or UIKit's own word)
static BOOL DMNativePointerPress(UITouch *t) {
    if (t && t == gNativePressTouch && gNativePressButtons) return YES;
    SEL s = NSSelectorFromString(@"_isPointerTouch"); BOOL p = NO;
    @try { if ([t respondsToSelector:s]) p = ((BOOL (*)(id, SEL))objc_msgSend)(t, s); } @catch (NSException *x) {}
    return p;
}
// YES, once, when the press now down in that view (or a view in it) began with the secondary button: its menu is the caller's to open. A finger
// (no button), a primary click, a press that has ended, or one elsewhere: NO.
static BOOL DMNativeTakeSecondaryPress(UIView *in) {
#if MSBD_EXT15
    if (DM_DISPDESK && MSBDDisplayWinSecondary(in)) return YES;   // (a secondary click of an external display's cursor in a window there)
#endif
    UITouch *t = gNativePressTouch;
    if (!t || !in || gNativePressTaken || !(gNativePressButtons & UIEventButtonMaskSecondary)) return NO;
    if (t.phase == UITouchPhaseEnded || t.phase == UITouchPhaseCancelled) return NO;
    UIView *hit = t.view;   // (the view it came down on; a pointer's press can come with none: then by its place)
    BOOL inside = hit ? [hit isDescendantOfView:in] : (t.window && t.window == in.window && [in pointInside:[t locationInView:in] withEvent:nil]);
    if (!inside) return NO;
    gNativePressTaken = YES;
    return YES;
}
static BOOL DMDesktopShownAtScreen(CGPoint sp);   // (Desktop.h: the desktop shows at that screen point -- Finder's, on the Home Screen's first page)
static BOOL DMDesktopTypingTakes(CGPoint sp, UIScreen *screen);   // (Desktop.h: the desktop types -- a name, a sticky note -- and the point is its typing's)
static CGFloat DMDesktopWindowLevel(void);          // (Desktop.h: the level of the Home Screen's window the desktop is in)
#if MSBD_EXT15
static void DMNativeTouchElsewhere(UITouch *t) { if (!DM_EXT15 && gNativeActive && t.type != UITouchTypeIndirect && !MSBDSceneDeskChromeTouch(t)) DMNativeSetActive(nil); }   // (on an external display)
#endif
__attribute__((noinline)) static void DMNativeTouchBegan(UITouch *t) {   // (kept a symbol of its own: the crash guard names it -- tools/test-crashstep.sh)
    if (!gNativeLayer || (gNativeLayer.hidden && (!gNativePinnedLayer || gNativePinnedLayer.hidden)) || !gNativeWindows.count) return;
    DM_FEATURE_MARK("native-touch-activation");
#if MSBD_EXT15
    // (a touch on an external display is never on the iPad's windows: its point is that display's. ROOT CAUSE of a click on the TV that made the iPad's
    //  Finder window at the same place the active one, iPadOS 16 to 18: the point was hit-tested against the iPad's windows. A click in an app there makes
    //  the iPad's windows inactive, one on its bar or its Dock does not)
    if (t.window.screen && t.window.screen != [UIScreen mainScreen]) { DMNativeTouchElsewhere(t); return; }
#endif
    // (only a finger (direct) or a pointer click (indirect pointer) decides which window is active, as on a Mac: a trackpad's scroll / movement
    //  arrives as an INDIRECT touch (type 1) -- one of those, 288 ms after a Dock tap and away from the Dock, sent Finder back, iPadOS 15 30 Sep 13:49)
    if (t.type == UITouchTypeIndirect) return;

    if (gNativeLayer.rootViewController.presentedViewController) {   // (something presented over Finder: it keeps Finder active)
#if DEBUG
        if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[native] touch: %@ presented over the native windows, nothing changes", NSStringFromClass([gNativeLayer.rootViewController.presentedViewController class])]);
#endif
        return;
    }
    // (every point here is the SCREEN's: a touch's window point is in THAT window's space -- on iPadOS 15 in landscape the system gesture
    //  window is still portrait, and a tap on Finder's sidebar came as {640, 1091}: it missed Finder and went through to the window behind, iPadOS 15 30 Sep)
    CGPoint wp = [t locationInView:nil];
    CGPoint p = t.window ? [t.window convertPoint:wp toCoordinateSpace:t.window.screen.coordinateSpace] : wp;
    // (1.8.8.1: the desktop types -- a name, a sticky note -- and the touch is its typing's: what its typing window shows there (the field, the note
    //  with its grips, UIKit's edit menu) or our own keyboard. Nothing is made active: a caret tap or a grip's pull over an active Finder window made
    //  that window active, which took the keys and ended the typing -- sticky-notes.md Feasibility 2a, a key of our keyboard over Finder too)
    if (DMDesktopTypingTakes(p, t.window.screen)) return;
    // (1.8.8.3: a key of our own on-screen keyboard -- any field of ours: Finder's, the Dock's Downloads panel's search, Wi-Fi's -- is a key press,
    //  never a click on the native window under the keyboard, active or not. With a Finder window active and the Downloads panel's search typed in,
    //  the hit test below found the Finder window under the key and made it active again, which took the keys from the panel's field and closed the
    //  keyboard at its first key (iPadOS 16.7.7). Before, only a key over no native window counted (the check that was further down).)
    if (DMPointOnOwnKeyboard(p)) {
#if DEBUG
        if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[native] touch at %@: on our own keyboard (%@), no window made active", NSStringFromCGPoint(p), NSStringFromCGRect(gOwnKeyboardFrame)]);
#endif
        return;
    }
    // (1.8.8.2: a menu or dialog of ours open on this screen takes the touch -- a row picked, or the menu closed --, also where it lies over a Finder
    //  window: that window was made active first, by the hit test below, before the "a menu or dialog is open" check further down (a tap on Window >
    //  Left Half over a second Finder window brought that window forward). Finder's own menus and sheets in the native layer are its windows'.)
    UIWindow *overlayHost = gOverlay.window;
    if (overlayHost && overlayHost != gNativeLayer && (overlayHost.screen ?: [UIScreen mainScreen]) == (t.window.screen ?: [UIScreen mainScreen])) {
#if DEBUG
        if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[native] touch at %@: a menu or dialog is open over the native windows (%@ in %@), nothing changes", NSStringFromCGPoint(p), NSStringFromClass([gOverlay class]), NSStringFromClass([overlayHost class])]);
#endif
        return;
    }
    CGPoint lp = [gNativeLayer convertPoint:p fromCoordinateSpace:gNativeLayer.screen.coordinateSpace];
    UIView *hit = DMNativeLayerHitTest(gNativeLayer, @selector(hitTest:withEvent:), lp, nil);
    BOOL hitPinned = NO;
    if (gNativePinnedLayer && !gNativePinnedLayer.hidden) {
        CGPoint pp = [gNativePinnedLayer convertPoint:p fromCoordinateSpace:gNativePinnedLayer.screen.coordinateSpace];
        UIView *ph = DMNativeLayerHitTest(gNativePinnedLayer, @selector(hitTest:withEvent:), pp, nil);
        if (ph) { hit = ph; hitPinned = YES; }
    }
#if DEBUG
    if (hit && !gNativeActive && DMTestFlag("/tmp/macstatusbar-debug")) { UIWindow *cov = DMNativeWindowTaking(p, gNativeLayer.windowLevel);
        DMLog([NSString stringWithFormat:@"[native] touch at %@ on an inactive native window (touch window %@, layer level %.1f): %@", NSStringFromCGPoint(p), NSStringFromClass([t.window class]), gNativeLayer.windowLevel,
               cov ? [NSString stringWithFormat:@"covered by %@ (%.1f) -> %@", NSStringFromClass([cov class]), cov.windowLevel, NSStringFromClass([[cov hitTest:[cov convertPoint:p fromCoordinateSpace:cov.screen.coordinateSpace] withEvent:nil] class])] : @"not covered"]); }
#endif
#if DEBUG
    if (gNativeActive && DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[native] touch began at %@ (window %@ point %@): hit %@", NSStringFromCGPoint(p), NSStringFromClass([t.window class]), NSStringFromCGPoint(wp), hit ? NSStringFromClass([hit class]) : @"none"]);
#endif
    if (hit && !hitPinned && !gNativeActive && DMNativeWindowTaking(p, gNativeLayer.windowLevel)) hit = nil;   // (behind the apps: an app window above covers it there)
    // (the system gestures' copy of a touch on an inactive native window comes first: raising the layer now put it above the window the touch was
    //  already routed to, and UIKit then never offered the touch to it -- the first touch only activated Finder, iPadOS 16 30 Sep. The touch itself
    //  follows, let through to the layer by the switcher window (SBMainSwitcherWindow's hit test), and activates the window then.)
    if (hit && !gNativeActive && [NSStringFromClass([t.window class]) isEqualToString:@"_UISystemGestureWindow"]) return;
    if (hit) {
        for (UIView *v = hit; v; v = v.superview) if ([v isKindOfClass:[DMNativeWindow class]]) {
            DMNativeWindow *was = gNativeActive;   // (a press that brings a window forward: which one was in front -- a drag it starts sends it back, DMNativeUndoRaise)
            if (was && was != v && !was.hidden) { gNativeRaisedFrom = was; gNativeRaisedTo = (DMNativeWindow *)v; gNativeRaisedAt = CACurrentMediaTime(); }
            else if (CACurrentMediaTime() - gNativeRaisedAt > 0.3) gNativeRaisedTo = nil;   // (the same touch comes twice -- the system gestures' copy first: that keeps it)
            DMNativeSetActive((DMNativeWindow *)v);
            return;
        }
        return;
    }
    if (!gNativeActive) return;
    // (the menu bar: judged on the SCREEN's coordinates -- the touch's window point is in that window's own space, which on iPadOS 15 in landscape
    //  is still portrait: the top of the screen came as {833, 66}, and a tap on the menu bar's "Finder" title sent Finder back, iPadOS 15 30 Sep 14:04)
    if (p.y < MSBDMenuBarTouchBand(DMMenuBarHeight())) return;   // (the bar and 2 pt under it: 26 on a 24 pt bar, 22 on a Home-button iPad's 20 pt one)
    if (gOverlay) {     // (a menu or dialog is open: that touch is its -- choosing a row, or closing it -- not a click on another window)
#if DEBUG
        if (DMTestFlag("/tmp/macstatusbar-debug")) DMLog([NSString stringWithFormat:@"[native] touch at %@: a menu or dialog is open (%@ in %@), nothing changes", NSStringFromCGPoint(p), NSStringFromClass([gOverlay class]), NSStringFromClass([gOverlay.window class])]);
#endif
        return;
    }
    if (CACurrentMediaTime() - gNativeActivatedAt < 0.5) {   // (the rest of the tap that made it active -- a Dock icon tap is recognised as its touch ends)
        DMLog([NSString stringWithFormat:@"[native] a touch %.0f ms after activation at %@ (type %ld): not a new click, Finder stays active", (CACurrentMediaTime() - gNativeActivatedAt) * 1000.0, NSStringFromCGPoint(p), (long)t.type]);
        return;
    }
    UIWindow *taker = DMNativeWindowTaking(p, gNativeLayer.windowLevel);   // (our menus, the Dock, alerts: Finder stays active)
    // (the desktop's own chrome keeps Finder active at ANY level: with Aerial the active layer sits at 1034, above the Dock's window (25), so the
    //  Dock was never "above" it -- a tap on the Dock's Finder icon made Finder active and the same touch sent it back, iPadOS 15 30 Sep 13:27)
    if (!taker) for (UIWindow *w in DMAllWindows()) {
        if (w.hidden || w == gNativeLayer || w == gNativePinnedLayer || w.alpha < 0.01 || !DMOnIPadScreen(w)) continue;
        NSString *c = NSStringFromClass([w class]);
        if (![c isEqualToString:@"SBFloatingDockWindow"] && ![c hasPrefix:@"MSB"]) continue;
        UIView *h = [w hitTest:[w convertPoint:p fromCoordinateSpace:w.screen.coordinateSpace] withEvent:nil];
        if (h && h != w && h != w.rootViewController.view) { taker = w; break; }
    }
    if (taker) { DMLog([NSString stringWithFormat:@"[native] a touch outside Finder went to %@: Finder stays active", NSStringFromClass([taker class])]); return; }
    // The desktop is Finder's, as on a Mac (1.7.8; the 1.7.7 regression's bug 4): a touch on it -- an icon or its empty space, where no app window
    // lies over it -- keeps the native windows active and in front of the app windows. It sent them behind them, so a desktop icon dragged to a
    // Finder window that had been in front of an app window found it gone (17.5, every engine). The desktop takes the keyboard instead, while it
    // has the keys (an icon clicked, a selection, a name edited: SpringBoard's -pressesBegan:, -[DMNativeKeyView keyCommands]); a touch on a native
    // window gives them back to it (DMNativeSetActive). Typing in a native window's field ends, as a click elsewhere ends it.
    if (DMDesktopShownAtScreen(p) && !DMNativeWindowTaking(p, DMDesktopWindowLevel())) {
        DM_FEATURE_MARK("native-desktop-keeps-active");
        if (gNativePinnedLayer && [gNativePinnedLayer isKeyWindow]) { [gNativePinnedLayer endEditing:YES]; [gNativeLayer makeKeyWindow]; }
        if ([gNativeLayer isKeyWindow]) { [gNativeLayer endEditing:YES]; if (!gNativeLayer.rootViewController.presentedViewController && !gNativeKeys.isFirstResponder) [gNativeKeys becomeFirstResponder]; }
        DMLog([NSString stringWithFormat:@"[native] a touch on the desktop at %@ (Finder's): the native windows stay active and in front", NSStringFromCGPoint(p)]);
        return;
    }
    DMLog([NSString stringWithFormat:@"[native] a touch outside at %@ (type %ld, window %@, view %@): native windows inactive", NSStringFromCGPoint(p), (long)t.type, NSStringFromClass([t.window class]), NSStringFromClass([t.view class])]);
    DMNativeSetActive(nil);
}

// ---- the window ---------------------------------------------------------------------------------------------------------------------------
// The front window of ours that is on the screen, for when the active one goes: none in the Dock and none on its way there (646. Only the last of the list was
// looked at: with a window in the Dock there, the others that were still open went behind the apps, and one that was just flying away became active).
static DMNativeWindow *DMNativeTopShown(void) {
    DMNativeWindow *last = nil;
    for (DMNativeWindow *w in gNativeWindows.reverseObjectEnumerator) if (!w.hidden && !w.dm_wasMinimized) { if (!w.dm_comesLast) return w; last = last ?: w; }
    return last;
}
// What a job in the background has to show, ask or say comes when nobody expects it: on top of our windows, but the active one stays that, an app the user is
// in stays in front, and what is being typed goes on -- until somebody touches it. (Making a window active ends the typing in the one before: a password or
// a new name was cut off a second after the job began, and at its end a Finder window came in front of the app one was writing in)
static BOOL gNativeQuiet;
static void DMNativeQuietly(BOOL quiet, dispatch_block_t go) { BOOL was = gNativeQuiet; gNativeQuiet = quiet; go(); gNativeQuiet = was; }
static BOOL DMNativeInUse(DMNativeWindow *w) {   // (the active window of the display it stands on)
#if MSBD_EXT15
    if (DM_DISPDESK && MSBDDisplayWinIsActive(w)) return YES;
#endif
    return w && gNativeActive == w;
}
static UIView *DMNativeTypedIn(DMNativeWindow *w) {   // (its text field or text that has the typing, one of a sheet aside)
    NSMutableArray<UIView *> *q = [NSMutableArray array]; if (w) [q addObject:w];
    while (q.count) {
        UIView *v = q.firstObject; [q removeObjectAtIndex:0];
        if (([v isKindOfClass:[UITextField class]] || [v isKindOfClass:[UITextView class]]) && v.isFirstResponder) return v;
        if (![v isKindOfClass:[DMNativeSheet class]]) [q addObjectsFromArray:v.subviews];
    }
    return nil;
}
@implementation DMNativeWindow {
    UIVisualEffectView *_chrome;
    UIView *_titleBar, *_content, *_lights;
    NSArray<UIView *> *_dots;
    UILabel *_titleLabel;
    UIView *_gripL, *_gripR;
    CGRect _panStart; __weak UIGestureRecognizer *_hand;   // (the title bar's or a corner's pull that has it: OneHand.h)
    MSBDSmoothDrag _moveDrag, _resizeDrag;
    __weak UITouch *_moveDownTouch, *_resizeDownTouch;
    UIPanGestureRecognizer *_backgroundMove;   // (174: movableByWindowBackground's pan, on the window itself; nil until it is wanted)
}
- (UIView *)titleBar { return _titleBar; }
- (UIView *)contentView { return _content; }
- (UIView *)dm_titleArea { return nil; }
- (BOOL)dm_comesLast { return NO; }
- (instancetype)initWithTitle:(NSString *)title frame:(CGRect)frame {
    CGFloat sc = MSBDScreenScaleForWindow(gNativeLayer);
    self = [super initWithFrame:MSBDPixelSnapRect(frame, sc)];
    if (!self) return nil;
    _title = [title copy];
    _resizable = YES; _minimizable = YES;   // (174: every window so far; About This iPad is neither)
    _appName = @"Finder";
    _minSize = CGSizeMake(420.0, 260.0);
    _titleBarHeight = kNWTitleH; _showsTitle = YES;
    _restoreFrame = CGRectNull;
    self.layer.shadowColor = [UIColor blackColor].CGColor;
    self.layer.shadowOpacity = 0.35;
    self.layer.shadowRadius = 18.0;
    self.layer.shadowOffset = CGSizeMake(0, 10);
    _chrome = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThickMaterial]];
    _chrome.layer.cornerRadius = kNWCorner; _chrome.layer.cornerCurve = kCACornerCurveContinuous;
    _chrome.clipsToBounds = YES;
    _chrome.layer.borderWidth = MSBDPixelHairline(sc);
    _chrome.layer.borderColor = [UIColor colorWithWhite:0.5 alpha:0.35].CGColor;
    [self addSubview:_chrome];
    _content = [UIView new];
    _content.backgroundColor = [UIColor systemBackgroundColor];
    _content.clipsToBounds = YES;
    [_chrome.contentView addSubview:_content];
    _titleBar = [UIView new];
    [_chrome.contentView addSubview:_titleBar];
    _titleLabel = [UILabel new];
    _titleLabel.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightSemibold];
    _titleLabel.textColor = [UIColor labelColor];
    _titleLabel.textAlignment = NSTextAlignmentCenter;
    _titleLabel.text = title;
    _titleLabel.accessibilityTraits = UIAccessibilityTraitHeader;   // (the window's name: a heading for assistive features, 1.3.7 audit M-3)
    [_titleBar addSubview:_titleLabel];
    // traffic lights: our shared dots (hover / press symbols through the shared light group)
    _lights = [UIView new];
    NSMutableArray *buttons = [NSMutableArray array], *dots = [NSMutableArray array];
    for (NSInteger i = 0; i < 3; i++) {
        UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
        b.tag = i;
        UIView *dot = DMMakeLightDot(i, NO, NULL);
        dot.userInteractionEnabled = NO;
        [b addSubview:dot];
        [b addTarget:self action:@selector(dm_light:) forControlEvents:UIControlEventTouchUpInside];
        [_lights addSubview:b];
        [buttons addObject:b]; [dots addObject:dot];
    }
    _dots = dots;
    __weak DMNativeWindow *weakSelf = self;
    ((UIButton *)buttons[2]).accessibilityLabel = @"Zoom";   // (green zooms our windows; red and yellow are named by the light group)
    DMLightGroupAttach(_lights, buttons, dots, ^NSString *{ return DMNativeLightsTokenFor(weakSelf); });
    [_titleBar addSubview:_lights];
    UIPanGestureRecognizer *move = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(dm_move:)];
    move.maximumNumberOfTouches = 1;
    move.delegate = self;
    [_titleBar addGestureRecognizer:move];
    DMTitleTapAttach(_titleBar, kDMTitleNative);   // (a double tap: Settings > Windows & Multitasking > Double-Tap a Title Bar to -- Zoom unless changed, as before: TitleBarTap.h)
    for (int side = 0; side < 2; side++) {   // resize grips: both bottom corners, as in our other windows
        UIView *g = DMMakeResizeGrip();
        g.transform = CGAffineTransformMakeRotation(side == 0 ? -M_PI_4 : M_PI_4);
        UIView *hot = [UIView new];
        hot.tag = side;
        [hot addSubview:g];
        g.center = CGPointMake(kNWGrip / 2.0, kNWGrip / 2.0);
        UIPanGestureRecognizer *rs = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(dm_resize:)];
        rs.maximumNumberOfTouches = 1;
        rs.delegate = self;
        [hot addGestureRecognizer:rs];
        [self addSubview:hot];
        if (side == 0) _gripL = hot; else _gripR = hot;
    }
    return self;
}
- (void)setTitle:(NSString *)title { _title = [title copy]; _titleLabel.text = title; }
- (void)setDocumentEdited:(BOOL)edited {   // (a dark dot in the red light while there are changes that are not saved: LightFeel.h)
    UIView *red = _dots.firstObject, *mark = [red viewWithTag:kMSBDLightEditedTag];
    _documentEdited = edited;
    if (!edited) { [mark removeFromSuperview]; return; }
    if (mark || !red) return;
    mark = [[UIView alloc] initWithFrame:CGRectMake((red.bounds.size.width - kMSBDLightEditedDot) / 2.0, (red.bounds.size.height - kMSBDLightEditedDot) / 2.0, kMSBDLightEditedDot, kMSBDLightEditedDot)];
    mark.tag = kMSBDLightEditedTag;
    mark.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.62];   // (as the symbols)
    mark.layer.cornerRadius = kMSBDLightEditedDot / 2.0;
    mark.layer.allowsEdgeAntialiasing = YES;
    mark.userInteractionEnabled = NO;
    [red addSubview:mark];
    [(DMLightGroup *)objc_getAssociatedObject(_lights, kLightGroupKey) apply];   // (the x shown now: the dot waits under it)
}
- (BOOL)dm_isChrome:(UIView *)v { return v && ([v isDescendantOfView:_titleBar] || [v isDescendantOfView:_gripL] || [v isDescendantOfView:_gripR]); }
- (BOOL)dm_takesPoint:(CGPoint)q { return CGRectContainsPoint(self.bounds, q) || (!_gripL.hidden && CGRectContainsPoint(_gripL.frame, q)) || (!_gripR.hidden && CGRectContainsPoint(_gripR.frame, q)); }
- (BOOL)pointInside:(CGPoint)q withEvent:(UIEvent *)e { return [self dm_takesPoint:q]; }   // (so the grips' parts outside the window get their touches)
- (void)layoutSubviews {
    [super layoutSubviews];
    CGRect b = self.bounds;
    _chrome.frame = b;
    self.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:b cornerRadius:kNWCorner].CGPath;
    CGFloat th = self.titleBarHeight;
    _titleBar.frame = CGRectMake(0, 0, b.size.width, th);
    _content.frame = self.fullSizeContent ? b : CGRectMake(0, th, b.size.width, b.size.height - th);
    [_chrome.contentView bringSubviewToFront:_titleBar];
    _lights.frame = CGRectMake(8.0, 0, kLightCell * 3.0, th);
    // (each light's own dot, kept from -init, centred in its button's cell -- never found as the button's first subview: with an assistive feature
    //  running, UIKit puts a view of its own first in the red and yellow buttons when the light group reads their labels, so their dots stayed at
    //  the top left of their cells as made, 4 pt left of and 20 pt above where they belong; green, its label set first, was right -- GitHub #11,
    //  Finder's Trash on 16.3.1, seen on iPadOS 15 with Full Keyboard Access on)
    for (UIView *dot in _dots) {
        UIView *btn = dot.superview;
        btn.frame = CGRectMake(btn.tag * kLightCell, 0, kLightCell, th);
        dot.center = CGPointMake(kLightCell / 2.0, th / 2.0);
    }
    [_titleBar bringSubviewToFront:_lights];
    _titleLabel.hidden = !self.showsTitle;
    BOOL active = (self == gNativeActive);
#if MSBD_EXT15
    BOOL onDisplay = DM_DISPDESK && MSBDDisplayWinIs(self);   // (on an external display: that display's active window; no pin there)
    if (onDisplay) active = MSBDDisplayWinIsActive(self);
#endif
    [(DMLightGroup *)objc_getAssociatedObject(_lights, kLightGroupKey) apply];   // (colored only while this window is the active one, see DMNativeLightsToken)
    _titleLabel.frame = CGRectMake(kLightCell * 3.0 + 16.0, 0, b.size.width - 2.0 * (kLightCell * 3.0 + 16.0), th);
    _titleLabel.alpha = active ? 1.0 : 0.55;
#if MSBD_EXT15
    if (!onDisplay)
#endif
    DMPinSyncBarButton(_titleBar, [NSString stringWithFormat:@"native:%p", self], NO, active);
    _gripL.frame = CGRectMake(-kNWGrip / 2.0 + 6.0, b.size.height - kNWGrip / 2.0 - 6.0, kNWGrip, kNWGrip);
    _gripR.frame = CGRectMake(b.size.width - kNWGrip / 2.0 - 6.0, b.size.height - kNWGrip / 2.0 - 6.0, kNWGrip, kNWGrip);
    for (UIView *g in @[_gripL, _gripR]) { UIView *grip = g.subviews.firstObject; grip.backgroundColor = DMResizeGripColor(self.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark); }
    // (174: a window of a fixed size has no grips -- hidden, they take no touch and dm_takesPoint leaves them out --; one that draws its own frame
    //  shows none of ours)
    BOOL noGrips = !self.resizable || self.drawsOwnFrame;
    if (_gripL.hidden != noGrips) { _gripL.hidden = noGrips; _gripR.hidden = noGrips; }
    if (_chrome.hidden != self.drawsOwnFrame) _chrome.hidden = self.drawsOwnFrame;
}
- (void)setDrawsOwnFrame:(BOOL)own {
    _drawsOwnFrame = own;
    self.layer.shadowOpacity = own ? 0.0 : 0.35;   // (its own shadow is the subclass's)
    [self setNeedsLayout];
}
- (void)setResizable:(BOOL)resizable { _resizable = resizable; [self setNeedsLayout]; }
// (174) A pan anywhere on the window moves it, as a Mac window movable by its background (macOS's About This Mac): the title bar's move, from a
// pan on the window itself; -gestureRecognizer:shouldReceiveTouch: leaves a control, a text view and content that scrolls to themselves.
- (void)setMovableByWindowBackground:(BOOL)movable {
    _movableByWindowBackground = movable;
    if (movable && !_backgroundMove) {
        _backgroundMove = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(dm_move:)];
        _backgroundMove.maximumNumberOfTouches = 1;
        _backgroundMove.delegate = self;
        [self addGestureRecognizer:_backgroundMove];
    }
    _backgroundMove.enabled = movable;
}
- (void)dm_light:(UIButton *)b {
    if (DMGARefuses(@"window traffic light")) return;   // (Guided Access: also when an assistive feature presses it -- the windows are away then anyway)
    if (b.tag == 0) [self close];
    else if (b.tag == 1) [self minimize];
    else [self zoom];
}
// The desktop a native window may use: under the menu bar, above the Dock (the same area the Window menu's layouts use).
static CGRect DMNativeDesktop(void) {
#if MSBD_EXT15
    if (DM_DISPDESK) { CGRect onDisplay; if (MSBDDisplayWinDesk(&onDisplay)) return onDisplay; }   // (asked for a window on an external display: that display's free area)
#endif
    CGRect u = DMUsableArea();
    CGRect d = CGRectIsEmpty(u) ? CGRectInset([UIScreen mainScreen].bounds, 0, 30) : u;
    return MSBDPixelSnapRect(d, MSBDScreenScaleForWindow(gNativeLayer));
}
static CGRect DMNativeClamp(CGRect f, CGSize minSize) {
    CGRect d = DMNativeDesktop();
    f.size.width = MIN(MAX(f.size.width, minSize.width), d.size.width);
    f.size.height = MIN(MAX(f.size.height, minSize.height), d.size.height);
    f.origin.y = MAX(CGRectGetMinY(d), MIN(f.origin.y, CGRectGetMaxY(d) - 40.0));   // (the title bar always reachable)
    f.origin.x = MAX(CGRectGetMinX(d) - f.size.width + 80.0, MIN(f.origin.x, CGRectGetMaxX(d) - 80.0));
    return f;
}
static BOOL DMRStripWindowDrag(UIView *win, UIGestureRecognizer *g, UIGestureRecognizerState state);   // (RecentStrip.h: the Recent Windows Strip steps aside for a drag over it)
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldReceiveTouch:(UITouch *)t {
    UIView *sup = self.superview;
    if (!sup || !t) return YES;
    if (g.view == _titleBar) {
        for (UIView *v = t.view; v && v != _titleBar; v = v.superview) if ([v isKindOfClass:[UIControl class]]) return NO;
        UITouch *had = _moveDownTouch;
        if (!had || had == t || had.phase == UITouchPhaseEnded || had.phase == UITouchPhaseCancelled) { MSBDSmoothDragClearDown(&_moveDrag); _moveDownTouch = t; }
        CGPoint p = [t locationInView:sup];
        MSBDSmoothDragNoteDown(&_moveDrag, (uintptr_t)(__bridge void *)t, t.timestamp, p.x, p.y);
    } else if (g == _backgroundMove) {   // (174: the window's background; its title area always, content that scrolls never -- AboutWindowMove.h)
        if (!self.movableByWindowBackground) return NO;
        UIView *title = [self dm_titleArea];
        BOOL inTitle = title && [t.view isDescendantOfView:title], onControl = NO, onText = NO, onScroll = NO;
        for (UIView *v = t.view; v && v != self; v = v.superview) {
            if ([v isKindOfClass:[UIControl class]]) onControl = YES;
            else if ([v isKindOfClass:[UITextView class]]) onText = YES;
            else if ([v isKindOfClass:[UIScrollView class]]) {
                UIScrollView *s = (UIScrollView *)v;
                if (s.scrollEnabled && (s.contentSize.height > s.bounds.size.height + 0.5 || s.contentSize.width > s.bounds.size.width + 0.5)) onScroll = YES;
            }
        }
        if (!MSBDOwnWindowBackgroundMoves(inTitle, onControl, onText, onScroll)) return NO;
        UITouch *had = _moveDownTouch;
        if (!had || had == t || had.phase == UITouchPhaseEnded || had.phase == UITouchPhaseCancelled) { MSBDSmoothDragClearDown(&_moveDrag); _moveDownTouch = t; }
        CGPoint p = [t locationInView:sup];
        MSBDSmoothDragNoteDown(&_moveDrag, (uintptr_t)(__bridge void *)t, t.timestamp, p.x, p.y);
    } else if (g.view == _gripL || g.view == _gripR) {
        if (!self.resizable) return NO;   // (174: a window of a fixed size has no resize: its grips are hidden too)
        UITouch *had = _resizeDownTouch;
        if (!had || had == t || had.phase == UITouchPhaseEnded || had.phase == UITouchPhaseCancelled) { MSBDSmoothDragClearDown(&_resizeDrag); _resizeDownTouch = t; }
        CGPoint p = [t locationInView:sup];
        MSBDSmoothDragNoteDown(&_resizeDrag, (uintptr_t)(__bridge void *)t, t.timestamp, p.x, p.y);
    }
    return YES;
}
// Put away under the finger (Command-M, its yellow light by another finger): the pull ends there. It went on moving a window that was no longer seen, and could
// still put it into a tile (693).
- (BOOL)dm_putAwayUnder:(UIPanGestureRecognizer *)g {
    if (!self.dm_wasMinimized && !self.hidden) return NO;
    if (_hand != g) return YES;
    _hand = nil;
    if (!DMRStripWindowDrag(self, g, UIGestureRecognizerStateCancelled)) (void)MSBDTileDrag(self, g, UIGestureRecognizerStateCancelled, MSBD_TILE_NOWHERE, _panStart);
    return YES;
}
- (void)dm_move:(UIPanGestureRecognizer *)g {
    UIView *sup = self.superview;
    if (!sup || !MSBDOneHand(g, &_hand) || [self dm_putAwayUnder:g]) return;
#if MSBD_EXT15
    __attribute__((cleanup(MSBDDisplayWinLeave))) int onDisplay = DM_DISPDESK ? MSBDDisplayWinEnter(self) : 0;   // (on an external display: that display's desktop until this returns)
#endif
    UITouch *dt = _moveDownTouch;
    BOOL dtLive = dt && dt.phase != UITouchPhaseEnded && dt.phase != UITouchPhaseCancelled;
    CGPoint p = [g locationInView:sup], raw = [g translationInView:sup];
    BOOL end = g.state != UIGestureRecognizerStateBegan && g.state != UIGestureRecognizerStateChanged;
    if (g.state == UIGestureRecognizerStateBegan) {
        _panStart = self.frame;
        DMNativeSetActive(self);
        MSBDSmoothDragBegin(&_moveDrag, dtLive ? (uintptr_t)(__bridge void *)dt : 0, dtLive ? dt.timestamp : CACurrentMediaTime(), p.x, p.y, (int)g.numberOfTouches);
    }
    double dx = raw.x, dy = raw.y;
    MSBDSmoothDragStep(&_moveDrag, g.numberOfTouches == 1, p.x, p.y, raw.x, raw.y, end, &dx, &dy);
    CGPoint d = CGPointMake(dx, dy);
    CGRect f = _panStart; f.origin.x += d.x; f.origin.y += d.y;
    CGRect clamped = DMNativeClamp(f, self.minSize);
    if (end) clamped = MSBDPixelSnapRect(clamped, MSBDScreenScaleForView(self));
    self.frame = clamped;
#if MSBD_EXT15
    if (onDisplay) { if (MSBDDisplayWinTileDrag(self, g, _panStart)) return; if (g.state == UIGestureRecognizerStateEnded) { self.restoreFrame = CGRectNull; self.layoutName = nil; } return; }   // (the Recent Windows Strip and a side Dock are the iPad's)
#endif
    // (the Recent Windows Strip, 1.8.8.4: over its cards it steps aside at once; let go at its edge, the window goes in and comes back where it was)
    if (DMRStripWindowDrag(self, g, g.state) || MSBDTileDrag(self, g, g.state, MSBD_TILE_NOWHERE, _panStart)) return;   // (572: or let go at the screen's edge)
    if (g.state == UIGestureRecognizerStateEnded) { self.restoreFrame = CGRectNull; self.layoutName = nil; DMTitleRecordMovedView(self); [self dm_keepOutOfSideDock:MSBDSnapMove]; }   // (moved by hand: no way back of the title bar's from before it, P4-1)
}
// (Settings > Dock > Position: let go under a Dock at a screen side it comes out of it, as an engine's window does: DMDockSideKept. On the bottom nothing changes.)
- (void)dm_keepOutOfSideDock:(unsigned)how {
    CGRect kept = MSBDPixelSnapRect(DMDockSideKept(self.frame, how), MSBDScreenScaleForView(self));
    if (CGRectEqualToRect(kept, self.frame)) return;
    MSBAnimate(0.25, 0, 1.0, UIViewAnimationOptionCurveEaseOut, ^{ self.frame = kept; }, nil);
}
// A resize by a bottom corner (tag 0 left: the right edge stays; 1 right): never below the minimum size, never wider than the desktop, never past
// its bottom (a window dragged low got 40 pt tall -- its content laid out with negative heights; the left grip made it 4760 pt wide).
// inside (a sticky note, DesktopNotes.h): the moving side also stops at the desktop's side it goes to, before the left grip sets origin.x, so the
// other side never moves (1.8.8.2 B72: a note's left grip pulled past its free area's left side grew the note to the right once it was moved back
// inside the area; its right grip the same way to the left). A window passes NO: its moving side may pass a side while it is dragged, as an engine's
// window's may, and comes out from under a side Dock at let go (-dm_keepOutOfSideDock:, the engines' DMDockSideKept); its other side never moves.
static CGRect DMNativeResized(CGRect start, CGPoint d, int tag, CGSize minSize, CGRect desk, BOOL inside) {
    CGRect f = start;
    CGFloat right = CGRectGetMaxX(start);
    if (tag == 0) f.size.width -= d.x; else f.size.width += d.x;
    CGFloat most = desk.size.width;
    if (inside) most = MIN(most, tag == 0 ? right - CGRectGetMinX(desk) : CGRectGetMaxX(desk) - CGRectGetMinX(start));
    f.size.width = MAX(minSize.width, MIN(f.size.width, most));
    if (tag == 0) f.origin.x = right - f.size.width;
    f.size.height = MAX(minSize.height, MIN(start.size.height + d.y, CGRectGetMaxY(desk) - f.origin.y));
    if (CGRectGetMaxY(f) > CGRectGetMaxY(desk)) f.origin.y = MAX(CGRectGetMinY(desk), CGRectGetMaxY(desk) - f.size.height);   // (too low for the minimum: it moves up)
    return f;
}
- (void)dm_resize:(UIPanGestureRecognizer *)g {
    UIView *sup = self.superview;
    if (!sup || !MSBDOneHand(g, &_hand) || [self dm_putAwayUnder:g]) return;
#if MSBD_EXT15
    __attribute__((cleanup(MSBDDisplayWinLeave))) int onDisplay = DM_DISPDESK ? MSBDDisplayWinEnter(self) : 0;
#endif
    UITouch *dt = _resizeDownTouch;
    BOOL dtLive = dt && dt.phase != UITouchPhaseEnded && dt.phase != UITouchPhaseCancelled;
    CGPoint p = [g locationInView:sup], raw = [g translationInView:sup];
    BOOL end = g.state != UIGestureRecognizerStateBegan && g.state != UIGestureRecognizerStateChanged;
    if (g.state == UIGestureRecognizerStateBegan) {
        _panStart = self.frame;
        DMNativeSetActive(self);
        MSBDSmoothDragBegin(&_resizeDrag, dtLive ? (uintptr_t)(__bridge void *)dt : 0, dtLive ? dt.timestamp : CACurrentMediaTime(), p.x, p.y, (int)g.numberOfTouches);
    }
    double dx = raw.x, dy = raw.y;
    MSBDSmoothDragStep(&_resizeDrag, g.numberOfTouches == 1, p.x, p.y, raw.x, raw.y, end, &dx, &dy);
    CGPoint d = CGPointMake(dx, dy);
    CGRect rf = DMNativeResized(_panStart, d, (int)g.view.tag, self.minSize, DMNativeDesktop(), NO);
    if (end) rf = MSBDPixelSnapRect(rf, MSBDScreenScaleForView(self));
    self.frame = rf;
#if MSBD_EXT15
    if (onDisplay) { if (g.state == UIGestureRecognizerStateEnded) { self.restoreFrame = CGRectNull; self.layoutName = nil; } return; }
#endif
    if (g.state == UIGestureRecognizerStateEnded) { self.restoreFrame = CGRectNull; self.layoutName = nil; DMTitleRecordMovedView(self); [self dm_keepOutOfSideDock:(g.view.tag == 0 ? MSBDSnapLeft : MSBDSnapRight) | MSBDSnapBottom]; }   // (as a move)
}
static CGRect DMRStripNativeFlight(DMNativeWindow *w, BOOL into);   // (RecentStrip.h: the Recent Windows Strip's card a window flies into or comes out of)
static void DMRStripNativeLanded(DMNativeWindow *w);
- (void)show {
#if MSBD_EXT15
    if (DM_DISPDESK && MSBDDisplayWinShow(self)) return;   // (asked for on an external display: it is shown there)
#endif
    UIView *host = DMNativeHost();
    if (!host) return;
    DMNativeHooksInit();   // (its touches and keys, before it takes the keyboard -- whichever native window comes first, Finder on or off: audit M12)
    if (!gNativeWindows) gNativeWindows = [NSMutableArray array];
    if (![gNativeWindows containsObject:self]) [gNativeWindows addObject:self];
    if (self.superview != host) [host addSubview:self];
    self.hidden = NO;
    if (gNativeLayer.hidden) { gNativeLayer.hidden = NO; [gNativeLayer layoutIfNeeded]; }
    DMNativeUpdateRotation();   // (now that the layer is on screen: its real turn)
    self.frame = DMNativeClamp(self.frame, self.minSize);
    if (gNativeQuiet && gNativeActive != self) {
        [gNativeWindows removeObjectIdenticalTo:self]; [gNativeWindows addObject:self]; [host bringSubviewToFront:self];
        [self setNeedsLayout]; DMNativeApplyLevel(); DMLightGroupsRefresh();
    } else DMNativeSetActive(self);
#if MSBD_EXT15
    if (DM_EXT15) MSBExt15OwnWindowShown(self.appName);   // (opened from a menu on the iPadOS 15 TV desktop: the TV says that it opens on the iPad)
#endif
    // (back from the Dock: grows out of Finder's icon -- or out of its app's card in the Recent Windows Strip when that card is on the screen, 1.8.8.4)
    BOOL back = self.dm_wasMinimized || MSBDGenieFlies(self);   // (or still on its way in with the Genie Effect: turned round)
    CGRect strip = back ? DMRStripNativeFlight(self, NO) : CGRectNull;
    CGRect target = (back && !MSBReduceMotion()) ? (CGRectIsNull(strip) || !gNativeRotator ? DMNativeDockTarget() : [gNativeRotator convertRect:strip fromCoordinateSpace:[UIScreen mainScreen].coordinateSpace]) : CGRectNull;
    self.dm_wasMinimized = NO;
    self.userInteractionEnabled = YES;
    BOOL genie = !CGRectIsNull(target) && CGRectIsNull(strip) && MSBDGenieOut(self, target, DMDockSideNow(gNativeRotator.bounds.size), gNativeRotator, nil);   // (the Genie Effect: MSBDGenie.h)
    if (!genie) MSBDGenieCut(self);   // (its way in ends here, whatever brings it back: its end finds a window that is shown)
    if (genie) {
        self.transform = CGAffineTransformIdentity; self.alpha = 1.0;
    } else if (!CGRectIsNull(target) && MSBD_FB06_SHIPPED) {
        // (FB06 part A: as an app window comes back out of the Dock -- MSBDLegacyEngines.x DMRestoreAnimate --: 0.36 s, cubic, the picture fading in
        //  over the first 40 %. It began at 0.2 alpha with a spring of its own, 0.32 s)
        DM_FEATURE_MARK("native-restore-flight");
        self.transform = [self dm_transformToRect:target]; self.alpha = 0.0;
        [UIView animateKeyframesWithDuration:0.36 delay:0 options:UIViewKeyframeAnimationOptionCalculationModeCubic animations:^{
            [UIView addKeyframeWithRelativeStartTime:0.0 relativeDuration:1.0 animations:^{ self.transform = CGAffineTransformIdentity; }];
            [UIView addKeyframeWithRelativeStartTime:0.0 relativeDuration:0.4 animations:^{ self.alpha = 1; }];
        } completion:nil];
    } else if (!CGRectIsNull(target)) {
        self.transform = [self dm_transformToRect:target]; self.alpha = 0.2;
        [UIView animateWithDuration:0.32 delay:0 usingSpringWithDamping:0.92 initialSpringVelocity:0 options:UIViewAnimationOptionCurveEaseOut animations:^{ self.alpha = 1; self.transform = CGAffineTransformIdentity; } completion:nil];
    } else {
        self.alpha = 0; self.transform = CGAffineTransformMakeScale(0.96, 0.96);
        MSBAnimate(0.18, 0, 0, UIViewAnimationOptionCurveEaseOut, ^{ self.alpha = 1; self.transform = CGAffineTransformIdentity; }, nil);
    }
}
- (void)activate { DMNativeSetActive(self); }
- (void)close {
    for (UIView *v in [self.subviews copy]) if ([v isKindOfClass:NSClassFromString(@"DMNativeSheet")]) [(id)v performSelector:@selector(dm_cancel)];   // (a sheet's handlers let go of the window: it was kept alive)
    MSBDGenieCut(self);   // (on its way in or out: that ends now -- its end came after the window was gone and made another one active)
    if (self.onClose) self.onClose(self);
    [gNativeWindows removeObjectIdenticalTo:self];
    // (gNativeActive is NOT cleared here: DMNativeSetActive below must see the change, or it returned early and never gave the keyboard back --
    //  apps could not be typed in after a Finder window was closed, iPadOS 16 30 Sep 12:41)
    MSBAnimate(0.15, 0, 0, UIViewAnimationOptionCurveEaseOut, ^{ self.alpha = 0; self.transform = CGAffineTransformMakeScale(0.96, 0.96); }, ^(BOOL f) { [self removeFromSuperview]; });
#if MSBD_EXT15
    if (DM_DISPDESK && MSBDDisplayWinClosed(self)) return;   // (it was on an external display: the next window there is that display's active one)
#endif
    if (gNativeQuiet) { DMNativeApplyLevel(); return; }   // (it was not the active one, and went by itself)
    DMNativeSetActive(DMNativeTopShown());
    DMNativeApplyLevel();
}
// Where the Dock's Finder icon is, in the native layer's container (dock/FinderIcon.m's view, found by its class): minimize shrinks into it and
// the window grows back out of it, like a Mac's Dock. CGRectNull when the Dock has no Finder icon.
static CGRect DMNativeDockIconOn(UIScreen *screen) {   // (in that screen's points; each display has a Dock of its own)
    Class c = NSClassFromString(@"DMFinderIconView");
    if (!c) return CGRectNull;
    for (UIWindow *w in DMAllWindows()) {
        if (w.hidden || (w.screen ?: [UIScreen mainScreen]) != screen || ![NSStringFromClass([w class]) isEqualToString:@"SBFloatingDockWindow"]) continue;
        NSMutableArray *todo = [NSMutableArray arrayWithObject:w];
        while (todo.count) {
            UIView *v = todo.lastObject; [todo removeLastObject];
            if ([v isKindOfClass:c] && !v.hidden && v.window) return [v convertRect:v.bounds toCoordinateSpace:v.window.screen.coordinateSpace];
            [todo addObjectsFromArray:v.subviews];
        }
    }
    return CGRectNull;
}
static CGRect DMNativeDockTarget(void) {
    CGRect scr = gNativeRotator ? DMNativeDockIconOn([UIScreen mainScreen]) : CGRectNull;
    return CGRectIsNull(scr) ? scr : [gNativeRotator convertRect:scr fromCoordinateSpace:[UIScreen mainScreen].coordinateSpace];
}
- (CGAffineTransform)dm_transformToRect:(CGRect)r {
    CGRect f = self.frame;
    CGFloat k = MAX(0.02, MIN(r.size.width / MAX(f.size.width, 1.0), r.size.height / MAX(f.size.height, 1.0)));
    CGAffineTransform t = CGAffineTransformMakeTranslation(CGRectGetMidX(r) - CGRectGetMidX(f), CGRectGetMidY(r) - CGRectGetMidY(f));
    return CGAffineTransformScale(t, k, k);
}
- (void)minimize {   // (put away into the Dock's Finder icon; the icon / the Window menu / File > New Finder Window bring it back)
#if MSBD_EXT15
    if (DM_DISPDESK && MSBDDisplayWinMinimize(self, NO)) return;   // (on an external display: into that display's Dock)
#endif
    // (174: one that can not be minimized stays as it is, whichever way it was asked -- its yellow light, Command-M, the Window menu, Move to Strip,
    //  Minimize All Windows, Home Minimizes Windows: every one of them comes here)
    if (!self.minimizable) { DMLog([NSString stringWithFormat:@"[native] %@: minimize asked, this window has none", self.title ?: @"a window"]); return; }
    if (self.dm_wasMinimized && MSBDGenieFlies(self)) return;   // (asked for again on its way into the Dock: Minimize All Windows, Home)
    // (into its app's card in the Recent Windows Strip while that is on, 1.8.8.4: RecentStrip.h; else the Dock's Finder icon as before)
    CGRect strip = DMRStripNativeFlight(self, YES);
    CGRect target = CGRectIsNull(strip) || !gNativeRotator ? DMNativeDockTarget() : [gNativeRotator convertRect:strip fromCoordinateSpace:[UIScreen mainScreen].coordinateSpace];
    if (!CGRectIsNull(target) && !MSBReduceMotion()) {
        self.userInteractionEnabled = NO;
        self.dm_wasMinimized = YES;   // (from here on: the Dock's Finder icon brings it back also while it is on its way)
        CGAffineTransform t = [self dm_transformToRect:target];
        void (^landed)(BOOL) = ^(BOOL f) {
            if (!self.dm_wasMinimized) { DMRStripNativeLanded(self); return; }   // (shown again meanwhile: it stays)
            self.transform = CGAffineTransformIdentity; self.alpha = 1; self.userInteractionEnabled = YES;
            [self dm_minimizeNow];
            DMRStripNativeLanded(self);
        };
        if (CGRectIsNull(strip) && MSBDGenieIn(self, target, DMDockSideNow(gNativeRotator.bounds.size), gNativeRotator, ^(BOOL f) { if (f) landed(YES); else self.userInteractionEnabled = YES; })) {   // (the Genie Effect; turned round: shown again)
        } else if (MSBD_FB06_SHIPPED) {
            // (FB06 part A: as an app window goes into the Dock -- MSBDLegacyEngines.x DMMinimizeAnimate --: 0.36 s, cubic, the picture fading out
            //  over the last 40 %, so it is gone when it lands. It shrank to 0.2 alpha in 0.32 s and was then hidden at once: a pop at the icon)
            DM_FEATURE_MARK("native-minimize-flight");
            [UIView animateKeyframesWithDuration:0.36 delay:0 options:UIViewKeyframeAnimationOptionCalculationModeCubic | UIViewKeyframeAnimationOptionBeginFromCurrentState animations:^{
                [UIView addKeyframeWithRelativeStartTime:0.0 relativeDuration:1.0 animations:^{ self.transform = t; }];
                [UIView addKeyframeWithRelativeStartTime:0.6 relativeDuration:0.4 animations:^{ self.alpha = 0.0; }];
            } completion:landed];
        } else [UIView animateWithDuration:0.32 delay:0 options:UIViewAnimationOptionCurveEaseIn animations:^{ self.transform = t; self.alpha = 0.2; } completion:landed];
        DMNativeSetActive(DMNativeTopShown());
        return;
    }
    [self dm_minimizeNow];
    DMRStripNativeLanded(self);
}
- (void)dm_minimizeNow {
#if MSBD_EXT15
    if (DM_DISPDESK && MSBDDisplayWinMinimize(self, YES)) return;
#endif
    if (!self.minimizable) return;   // (174: as -minimize)
    MSBDGenieCut(self);
    self.dm_wasMinimized = YES;
    self.hidden = YES;
    DMNativeSetActive(DMNativeTopShown());
    DMNativeApplyLevel();
}
// (a placement of ours like the Window menu's: the title bar's frame from before follows it -- zoomed from elsewhere, that frame is the way back;
//  back from the zoom, none -- WindowKeys.h DMTitleRecordNativeTo, review 1.8.3 L1)
- (void)zoom {
    if (!self.resizable) { DMLog([NSString stringWithFormat:@"[native] %@: zoom asked, this window keeps its size", self.title ?: @"a window"]); return; }   // (174: green, the Window menu, the title double-tap)
    self.layoutName = nil;
#if MSBD_EXT15
    __attribute__((cleanup(MSBDDisplayWinLeave), unused)) int onDisplay = DM_DISPDESK ? MSBDDisplayWinEnter(self) : 0;   // (on an external display: that display's desktop is filled)
#endif
    if (!CGRectIsNull(self.restoreFrame)) {
        CGRect r = DMNativeClamp(self.restoreFrame, self.minSize);
        self.restoreFrame = CGRectNull;
        DMTitleRecordNativeTo(self, r);
        MSBAnimate(0.2, 0, 0, UIViewAnimationOptionCurveEaseOut, ^{ self.frame = r; }, nil);
        return;
    }
    self.restoreFrame = self.frame;
    CGRect d = CGRectInset(DMNativeDesktop(), 4.0, 4.0);
    DMTitleRecordNativeTo(self, d);
    MSBAnimate(0.2, 0, 0, UIViewAnimationOptionCurveEaseOut, ^{ self.frame = d; }, nil);
}
@end
// Esc with a native window in front and nothing of its own to cancel: the keys are SpringBoard's then, so the app windows can't see it -- they are
// asked to put their typing away instead (MacAppBridge's resign notification: the app that was in front when the native window came forward, and
// with Aerial every window), the same Esc-ends-typing the app does itself when it has the keys.
static void DMNativeEscToApps(void) {
    NSMutableSet *bundles = [NSMutableSet set];
    if (gNativeFrontAtActivation.length) [bundles addObject:gNativeFrontAtActivation];
    NSString *front = [DMActiveApp() bundleIdentifier]; if (front.length) [bundles addObject:front];
    for (NSString *b in bundles) DMBridgeSend(b, MSBDABChanResign, 0, nil, nil, nil);   // (scene action on the client scene: AppBridgeRoute.h)
    DMResignWindowedKeyboards(nil);
    DMLog([NSString stringWithFormat:@"[native] Esc: the app windows are asked to put their typing away (%@)", [bundles.allObjects componentsJoinedByString:@", "]]);
}
// A hardware key reached SpringBoard (-[SpringBoard pressesBegan:withEvent:]): the active native window has it first -- its own keys
// (-dm_handleKey:: Finder, TextEdit, Quick Look), else the keys every window has (DMNativeWindowKeys: Activity Monitor; 1.7.3 item 13 -- Command-W
// closed nothing there, it has no keys of its own).
static BOOL DMNativeWindowKeys(DMNativeWindow *w, UIKey *key);
static BOOL DMNativeTypingElsewhere(void) {   // (a text input of SpringBoard's or ours that is in none of these windows)
    return MSBDTypingInput(^BOOL(UIResponder *r) {
        for (UIView *v = [r isKindOfClass:[UIView class]] ? (UIView *)r : nil; v; v = v.superview) if ([v isKindOfClass:[DMNativeWindow class]]) return YES;
        return NO;
    }) != nil;
}
__attribute__((noinline)) static BOOL DMNativeHandlePress(UIPress *p) {   // (kept a symbol of its own: inlined into the transparent pressesBegan: hook, a crash here would have no owner)
    DM_FEATURE_MARK("native-keys");
    id w = DMNativeActiveApp();
    if (!w || !p.key) return NO;
    if (!MSBDOwnWindowTakesKey(gOverlay != nil, p.key.keyCode == UIKeyboardHIDUsageKeyboardEscape, (p.key.modifierFlags & UIKeyModifierCommand) != 0, DMNativeTypingElsewhere())) return NO;   // (174: an open menu's Esc; 696 -- AboutWindowMove.h)
    BOOL own = [w respondsToSelector:@selector(dm_handleKey:)], asks = [w isKindOfClass:[DMNativeWindow class]] && [(DMNativeWindow *)w hasSheet];   // (asks: a sheet is up, and it may be a password's: its keys are never written down)
    BOOL done = own ? ((BOOL (*)(id, SEL, id))objc_msgSend)(w, @selector(dm_handleKey:), p.key) : DMNativeWindowKeys(w, p.key);
    if (done && !asks) DMLog([NSString stringWithFormat:@"[native] key 0x%02lx (modifiers 0x%lx) handled by %@%@", (long)p.key.keyCode, (long)p.key.modifierFlags, [w title], own ? @"" : @" (the window keys)"]);
    return done;
}

// ---- sheets -------------------------------------------------------------------------------------------------------------------------------
@implementation DMNativeSheet
// Assistive features (1.3.7, audit M-3): while the sheet is up they stay in it (accessibilityViewIsModal, set when it is made), and their escape
// gesture is Cancel -- or the action, when that is the sheet's only button -- as Esc is.
- (BOOL)accessibilityPerformEscape { [self dm_done:self.axSingle]; return YES; }
- (void)dm_done:(BOOL)ok {
    void (^h)(NSString *) = ok ? self.then : nil; NSString *text = self.field.text;
    if (self.field.secureTextEntry) self.field.text = @"";   // (a password doesn't stay in the field)
    void (^c)(void) = ok ? nil : self.cancelled;
    self.then = nil; self.cancelled = nil;
    if (c) c();
    [self.field resignFirstResponder];
    UIResponder *back = self.restoreFocus; self.restoreFocus = nil;
    MSBAnimate(0.15, 0, 0, UIViewAnimationOptionCurveEaseIn, ^{ self.alpha = 0; self.panel.transform = CGAffineTransformMakeTranslation(0, -20); }, ^(BOOL f) { [self removeFromSuperview]; });
    if (h) h(text);
    // (Search typed on after a sheet over it, 30 Sep: the typing goes back -- after the sheet's own action, only into the ACTIVE native window, and
    //  only if the field and everything around it is still shown; logic test L3)
    if ([back isKindOfClass:[UIView class]] && ((UIView *)back).window) {
        BOOL shown = YES; DMNativeWindow *owner = nil;
        for (UIView *v = (UIView *)back; v; v = v.superview) { if (v.hidden || v.alpha < 0.01) shown = NO; if (!owner && [v isKindOfClass:[DMNativeWindow class]]) owner = (DMNativeWindow *)v; }
        BOOL otherSheet = NO; for (UIView *v in owner.subviews) if ([v isKindOfClass:[DMNativeSheet class]] && v != self) otherSheet = YES;   // (a sheet opened by the action keeps its own field)
        if (shown && owner && owner == gNativeActive && !otherSheet && !back.isFirstResponder) {
            UIWindow *bh = ((UIView *)back).window ?: gNativeLayer;
            if (bh && !bh.isKeyWindow) [bh makeKeyWindow];
            [back becomeFirstResponder];
        }
    }
}
- (void)dm_ok { [self dm_done:YES]; }
- (void)dm_cancel { [self dm_done:NO]; }
- (BOOL)textFieldShouldReturn:(UITextField *)tf { [self dm_done:YES]; return NO; }
@end
static UITextField *DMSheetTypes(DMNativeSheet *sh) {   // (the one of its text fields that has the typing)
    if (!sh.field || sh.field.isFirstResponder) return sh.field;
    for (UIView *v in sh.field.superview.subviews) if ([v isKindOfClass:[UITextField class]] && v.isFirstResponder) return (UITextField *)v;
    return nil;
}
// The keys every native window has, as on a Mac (for a window with no keys of its own: Activity Monitor): Command-W closes it and Command-M puts it
// in the Dock, as the Window menu shows; with a sheet up, the sheet's: Return its action, Esc Cancel (Esc only while its text field has the typing),
// and nothing else reaches the window behind it -- the system's own Command shortcuts are never swallowed.
static BOOL DMNativeWindowKeys(DMNativeWindow *w, UIKey *key) {
    UIKeyModifierFlags m = key.modifierFlags & (UIKeyModifierCommand | UIKeyModifierShift | UIKeyModifierAlternate | UIKeyModifierControl);
    long c = MSBDCommandKeyOf(key, (long)key.keyCode, (m & UIKeyModifierCommand) != 0);
    if (!w || gNativeLayer.rootViewController.presentedViewController) return NO;
    DMNativeSheet *sh = nil; for (UIView *v in w.subviews) if ([v isKindOfClass:[DMNativeSheet class]]) sh = (DMNativeSheet *)v;
    if (sh) {
        if (m & (UIKeyModifierCommand | UIKeyModifierControl) || MSBDComposing(sh.field)) return NO;
        BOOL esc = c == UIKeyboardHIDUsageKeyboardEscape && m == 0;
        if (DMSheetTypes(sh)) { if (esc && !MSBDComposing(DMSheetTypes(sh))) { [sh dm_cancel]; return YES; } return NO; }
        if (c == UIKeyboardHIDUsageKeyboardReturnOrEnter && m == 0) { [sh dm_ok]; return YES; }
        if (esc) { [sh dm_cancel]; return YES; }
        return NO;
    }
    if (m == UIKeyModifierCommand && c == UIKeyboardHIDUsageKeyboardW) { DM_FEATURE_MARK("native-window-keys"); [w close]; return YES; }
    if (m == UIKeyModifierCommand && c == UIKeyboardHIDUsageKeyboardM) { [w minimize]; return YES; }
    return NO;
}
@implementation DMNativeWindow (Sheet)
- (BOOL)hasSheet { for (UIView *v in self.subviews) if ([v isKindOfClass:[DMNativeSheet class]]) return YES; return NO; }
- (void)sheetTitle:(NSString *)title message:(NSString *)message field:(NSString *)field action:(NSString *)action destructive:(BOOL)destructive then:(void (^)(NSString *text))then {
    [self sheetTitle:title message:message field:field action:action destructive:destructive then:then cancel:nil];
}
- (void)sheetTitle:(NSString *)title message:(NSString *)message field:(NSString *)field action:(NSString *)action destructive:(BOOL)destructive then:(void (^)(NSString *text))then cancel:(void (^)(void))onCancel {
    for (UIView *v in [self.subviews copy]) if ([v isKindOfClass:[DMNativeSheet class]]) { [(DMNativeSheet *)v dm_done:NO]; [v removeFromSuperview]; }   // (a sheet replaced: the old one counts as cancelled)
    DMNativeSheet *sh = [[DMNativeSheet alloc] initWithFrame:CGRectMake(0, self.titleBarHeight, self.bounds.size.width, self.bounds.size.height - self.titleBarHeight)];
    sh.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    sh.backgroundColor = [UIColor colorWithWhite:0 alpha:0.18];
    sh.then = then; sh.cancelled = onCancel;
    BOOL quiet = gNativeQuiet && !DMNativeInUse(self);
    sh.restoreFocus = DMNativeTypedIn(self);   // (the text field that has the typing now, if any: it gets it back when the sheet goes)
    CGFloat w = MIN(380.0, self.bounds.size.width - 40.0);
    UIVisualEffectView *panel = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThickMaterial]];
    panel.layer.cornerRadius = 12.0; panel.layer.cornerCurve = kCACornerCurveContinuous; panel.clipsToBounds = YES;
    panel.layer.borderWidth = 0.5; panel.layer.borderColor = [UIColor colorWithWhite:0.5 alpha:0.35].CGColor;
    UIView *c = panel.contentView;
    CGFloat y = 18.0;
    UILabel *t = [UILabel new]; t.text = title; t.font = [UIFont systemFontOfSize:14.0 weight:UIFontWeightSemibold]; t.numberOfLines = 0; t.textAlignment = NSTextAlignmentCenter;
    t.accessibilityTraits = UIAccessibilityTraitHeader;
    t.frame = CGRectMake(18, y, w - 36, 0); [t sizeToFit]; t.frame = CGRectMake(18, y, w - 36, t.frame.size.height); [c addSubview:t]; y = CGRectGetMaxY(t.frame) + 8.0;
    if (message.length) {
        UILabel *m = [UILabel new]; m.text = message; m.font = [UIFont systemFontOfSize:12.0]; m.textColor = [UIColor secondaryLabelColor]; m.numberOfLines = 0; m.textAlignment = NSTextAlignmentCenter;
        m.frame = CGRectMake(18, y, w - 36, 0); [m sizeToFit]; m.frame = CGRectMake(18, y, w - 36, m.frame.size.height); [c addSubview:m]; y = CGRectGetMaxY(m.frame) + 10.0;
    }
    if (field) {
        UITextField *f = [UITextField new]; f.text = field; f.borderStyle = UITextBorderStyleRoundedRect; f.font = [UIFont systemFontOfSize:13.0];
        f.clearButtonMode = UITextFieldViewModeWhileEditing; f.autocorrectionType = UITextAutocorrectionTypeNo; f.autocapitalizationType = UITextAutocapitalizationTypeNone;
        f.returnKeyType = UIReturnKeyDone; f.delegate = sh;
        f.frame = CGRectMake(18, y, w - 36, 28); [c addSubview:f]; y += 40.0;
        sh.field = f;
    }
    CGFloat bw = (w - 18 * 2 - 10) / 2.0;
    UIButton *cancel = [UIButton buttonWithType:UIButtonTypeSystem]; [cancel setTitle:@"Cancel" forState:UIControlStateNormal];
    UIButton *ok = [UIButton buttonWithType:UIButtonTypeSystem]; [ok setTitle:action.length ? action : @"OK" forState:UIControlStateNormal];
    for (UIButton *b in @[cancel, ok]) { b.titleLabel.font = [UIFont systemFontOfSize:13.0 weight:b == ok ? UIFontWeightSemibold : UIFontWeightRegular]; b.layer.cornerRadius = 6.0; b.clipsToBounds = YES; [c addSubview:b]; }
    cancel.backgroundColor = [UIColor tertiarySystemFillColor]; [cancel setTitleColor:[UIColor labelColor] forState:UIControlStateNormal];
    cancel.tag = 71; ok.tag = 72;   // (FinderEdit.h: a sheet with other words on them, or more in it)
    ok.backgroundColor = destructive ? [UIColor systemRedColor] : [UIColor systemBlueColor]; [ok setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    if (!action.length) { cancel.hidden = YES;   // (no action of its own: OK alone, whatever OK is called)
        sh.axSingle = YES; ok.frame = CGRectMake(w - 18 - bw, y, bw, 28); }
    else { cancel.frame = CGRectMake(18, y, bw, 28); ok.frame = CGRectMake(18 + bw + 10, y, bw, 28); }
    [cancel addTarget:sh action:@selector(dm_cancel) forControlEvents:UIControlEventTouchUpInside];
    [ok addTarget:sh action:@selector(dm_ok) forControlEvents:UIControlEventTouchUpInside];
    y += 28.0 + 16.0;
    panel.frame = CGRectMake((sh.bounds.size.width - w) / 2.0, 0, w, y);
    panel.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
    sh.panel = panel;
    [sh addSubview:panel];
    sh.accessibilityViewIsModal = YES;
    [self addSubview:sh];
    if (!quiet) DMNativeSetActive(self);
    if (!sh.field && !quiet) DMAXScreenChanged(t);   // (the question is read first; with a text field, the typing focus takes VoiceOver there by itself)
    sh.alpha = 0; panel.transform = CGAffineTransformMakeTranslation(0, -panel.bounds.size.height);
    MSBAnimate(0.22, 0, 0.9, UIViewAnimationOptionCurveEaseOut, ^{ sh.alpha = 1; panel.transform = CGAffineTransformIdentity; }, nil);
    if (sh.field && !quiet) { UIWindow *shHost = sh.field.window ?: gNativeLayer; if (shHost && !shHost.isKeyWindow) [shHost makeKeyWindow]; [sh.field becomeFirstResponder]; [sh.field selectAll:nil]; }
}
@end
// The layer turned with the iPad: every native window kept inside the new desktop -- at once (in the rotation's own animation), and once more
// when the turn has settled: the usable desktop (above the Dock, which moves after the turn) was still the old one's height at first (a Left
// Half window in portrait was only 745 pt tall, iPadOS 15 30 Sep).
static void DMTitleRecordFollowDesktopView(UIView *v, CGRect wasFrame, CGRect newFrame);
static void DMNativeLayoutOneForDesktop(DMNativeWindow *w, CGRect desk) {   // (one window; also one of another Mac Switcher desktop when the Dock moves, MacSwitcher.h)
    CGRect was = w.frame;
    if (!CGRectIsNull(w.restoreFrame)) { CGRect d = CGRectInset(desk, 4.0, 4.0); DMTitleRecordFollowDesktopView(w, was, d); w.frame = d; return; }   // (zoomed: fills the new desktop)
    if (w.layoutName) {   // (put in a layout from the Window menu -- Right Half...: laid out again for the new desktop, like the engines' tiles)
        CGRect f = DMLayoutFrameInArea(w.layoutName, desk, [UIScreen mainScreen].bounds.size);
        if (!CGRectIsNull(f) && !CGRectIsEmpty(f)) { DMTitleRecordFollowDesktopView(w, was, f); w.frame = f; return; }
    }
    CGRect f = DMNativeClamp(w.frame, w.minSize);   // (anywhere else: kept whole on the new desktop when it fits -- a turn left windows mostly off screen)
    f.origin.x = MAX(CGRectGetMinX(desk), MIN(f.origin.x, CGRectGetMaxX(desk) - f.size.width));
    f.origin.y = MAX(CGRectGetMinY(desk), MIN(f.origin.y, CGRectGetMaxY(desk) - f.size.height));
    DMTitleRecordFollowDesktopView(w, was, f);
    w.frame = f;
}
static void DMNativeLayoutForDesktop(BOOL log) {
    CGRect desk = DMNativeDesktop();
    for (DMNativeWindow *w in [gNativeWindows copy]) { if (log) MSBDGenieCut(w); DMNativeLayoutOneForDesktop(w, desk); }   // (log: the iPad turned -- a flight toward the Dock's old place ends)
    if (log && gNativeWindows.count) DMLog([NSString stringWithFormat:@"[native] turned: %lu window(s) laid out for the new desktop %@", (unsigned long)gNativeWindows.count, NSStringFromCGRect(desk)]);
}
static void DMNativeRelayoutForTurn(void) {
    static CGSize last;
    CGSize now = gNativeRotator.bounds.size;
    if (CGSizeEqualToSize(now, last)) return;
    last = now;
    DMNativeLayoutForDesktop(YES);
    static int pass = 0; int mine = ++pass;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.7 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (mine != pass || !CGSizeEqualToSize(gNativeRotator.bounds.size, now)) return;   // (another turn since)
        DMNativeLayoutForDesktop(YES);
    });
}

// ---- Finder & ICleanerPanel ----
// Finder.h -- a Mac Finder window for the iPad's files (2026-09-30), our first native window (NativeWindow.h), included into StatusBar.x.
// Files the iPad keeps anywhere SpringBoard can read: On My iPad, iCloud Drive, each app's Documents, the apps themselves, the whole file system.
// Sidebar (Favorites / Locations), a toolbar (back / forward, the folder's name, List / Icons, Search), a list or an icon grid, Quick Look for
// files, and the file actions of a Mac's Finder from a long-press (a right-click with a pointer): Open, Quick Look, Get Info, Rename, Duplicate,
// Copy / Paste, Move to Trash, Copy Path, Share, New Folder. Nothing is ever deleted at once: Move to Trash moves the item to the Finder's Trash
// (/var/mobile/.Trash), and only Empty Trash (with a question) deletes. Folders the iPad keeps closed to SpringBoard show a lock, not an error.
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <ImageIO/ImageIO.h>
#import <PDFKit/PDFKit.h>   // (declarations only: PDFKit, AVKit and AVFoundation are opened at their first use, not linked -- SpringBoard
#import <AVKit/AVKit.h>     //  loaded them at every start for a window most people open rarely; see DMFinderClass)
#import <QuickLook/QuickLook.h>   // (the same for QuickLook, 1.8.4.2: Quick Look's own viewer for the files ours don't show, DMQuickLookWindow)
#include <sys/clonefile.h>
#include "../common/PreviewDecode.h"   // (1.8.9.7: Quick Look's picture decoded at the window's pixels, not always 2048)
#include <sys/xattr.h>
#include <sys/stat.h>
#include <copyfile.h>
#include <os/lock.h>
#include <sys/mount.h>
#include <sys/event.h>
#include <dirent.h>
#import <AudioToolbox/AudioToolbox.h>   // (the "Trash emptied" sound, DMTrashEmptiedSound)
#import "../common/InstallAnyway.h"     // (Install Anyway for an .ipa, 1.9.4: the request to the root helper and its answer)
#include "../common/HandInto.h"          // (a copy into an app's own folder, never through a link)
#include "../common/LinkAt.h"
#import "../common/DriveEject.h"        // (a drive's name, MSBDDriveName: its volume's label, not the folder it is mounted on -- 1.7.3)
#include "../common/FolderSize.h"   // (a folder's size: the walk, its caps, kept or not, what the list shows -- tools/test-foldersize.sh; 1.8.4.2)
#include "../common/PreviewPick.h"  // (Quick Look: our own viewer or iPadOS's for a file -- tools/test-previewpick.sh; 1.8.4.2)
#include "../common/PreviewStep.h"  // (Quick Look: the arrows and swipes move through the Finder window's items -- tools/test-previewstep.sh; 1.8.4.2)
#include "../common/FinderSort.h"   // (sorting: the keys, the headers' clicks, the order -- tools/test-findersort.sh; 1.8.4.2)
#include "../common/DesktopVolumes.h"   // (volume item keys "/ipad" and "/volume/<mnt>": non-file drag/share/copy guards; 1.8.9.2)

static NSString *const kFinderLiveFiles = @"/var/mobile/Library/LiveFiles";   // (external drives: <LiveFiles>/<provider>/<volume>, see DMFinderDrives)
static NSString *const kFinderICloud = @"/var/mobile/Library/Mobile Documents/com~apple~CloudDocs";
// A class of a framework Finder needs only for some files (PDFKit, AVKit, AVFoundation): the framework is opened the first time.
static Class DMFinderClass(NSString *name) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        for (NSString *f in @[@"PDFKit", @"AVFoundation", @"AVKit"]) dlopen([NSString stringWithFormat:@"/System/Library/Frameworks/%@.framework/%@", f, f].UTF8String, RTLD_LAZY);
    });
    return NSClassFromString(name);
}
// Quick Look's viewer (QLPreviewController), opened apart from those the first time a file is shown in it (1.8.4.2 item 2): a PDF's thumbnail
// opens PDFKit, it never loads QuickLook into SpringBoard. Opened, not linked, for the same reason (the Makefile leaves it out).
static Class DMFinderQLClass(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        if (!dlopen("/System/Library/Frameworks/QuickLook.framework/QuickLook", RTLD_LAZY)) DMLog(@"[quicklook] QuickLook.framework could not be opened: our own viewers only");
    });
    return NSClassFromString(@"QLPreviewController");
}

// ---- paths ------------------------------------------------------------------------------------------------------------------------------------
// One spelling for every comparison and classification: /private/var/... is /var/... (NSFileManager and realpath hand out either), no trailing
// slash. (Dropping a file into its own folder once renamed it: the two spellings compared as different folders, iPad 2 30 Sep.)
static NSString *DMFinderNorm(NSString *p) {
    if (!p.length) return p;
    NSString *s = p.stringByStandardizingPath;
    if ([s isEqualToString:@"/private/var"] || [s hasPrefix:@"/private/var/"]) s = [s substringFromIndex:8];
    while (s.length > 1 && [s hasSuffix:@"/"]) s = [s substringToIndex:s.length - 1];
    return s;
}
// The real place of a path (links followed), normalised; a path that does not exist yet: its deepest existing folder, resolved, plus the rest.
// The jailbreak's files keep their /var/jb spelling (it is a link into the preboot volume).
static NSString *DMFinderReal(NSString *p) {
    if (!p.length) return p;
    static NSString *jbReal; static dispatch_once_t once;
    dispatch_once(&once, ^{ char b[PATH_MAX]; if (realpath("/var/jb", b)) jbReal = DMFinderNorm([NSString stringWithUTF8String:b]); });
    char buf[PATH_MAX];
    NSString *out = nil;
    if (realpath(p.fileSystemRepresentation, buf)) out = DMFinderNorm([NSString stringWithUTF8String:buf]);
    else {
        NSString *n = DMFinderNorm(p);   // (not there (yet): "..", "." and "//" are resolved from the text first -- a ".." must never be kept)
        if (![n isEqualToString:p]) return DMFinderReal(n);
        NSString *parent = p.stringByDeletingLastPathComponent;
        if (!parent.length || [parent isEqualToString:p]) return DMFinderNorm(p);
        out = [DMFinderReal(parent) stringByAppendingPathComponent:p.lastPathComponent];
    }
    if (jbReal.length && ([out isEqualToString:jbReal] || [out hasPrefix:[jbReal stringByAppendingString:@"/"]])) out = [@"/var/jb" stringByAppendingString:[out substringFromIndex:jbReal.length]];
    return out;
}
// An item's own real place: its folder resolved, its name kept (an alias is the link itself, not what it points at).
static NSString *DMFinderRealItem(NSString *p) {
    NSString *parent = p.stringByDeletingLastPathComponent, *own = p.lastPathComponent;
    if ([own isEqualToString:@".."] || [own isEqualToString:@"."]) return DMFinderReal(p);   // (no item in that folder: the one above it, or the folder itself)
    return parent.length && ![parent isEqualToString:p] ? [DMFinderReal(parent) stringByAppendingPathComponent:p.lastPathComponent] : DMFinderReal(p);
}
static BOOL DMFinderInside(NSString *p, NSString *root) {   // p is root or inside it (both normalised)
    if (!p.length || !root.length) return NO;
    return [p isEqualToString:root] || [p hasPrefix:[root isEqualToString:@"/"] ? root : [root stringByAppendingString:@"/"]];
}
// A folder is the item itself or inside it: a move or copy there would put the item into itself (a Paste of a folder into its own subfolder
// copied it into itself level after level). Both sides resolved, so an alias or the /private spelling can't slip past.
static BOOL DMFinderIntoItself(NSString *item, NSString *destDir) {
    return DMFinderInside(DMFinderReal(destDir), DMFinderRealItem(item));
}

// ---- external drives ------------------------------------------------------------------------------------------------------------------------
// iPadOS mounts a USB drive's volumes through UserFS under LiveFiles: "fat://disk2s1/NO NAME on /private/var/mobile/Library/LiveFiles/
// com.apple.filesystems.userfsd/NO NAME (lifs, ..., mounted by mobile)" (M1, iPadOS 15.6.1). A drive is a volume the MOUNT TABLE (getfsstat) has
// exactly at <LiveFiles>/<provider>/<volume>, from a local disk ("<scheme>://diskN...", or /dev/diskN): any provider folder, not only userfsd, and
// a folder there that is not itself a mount point is never one (a leftover folder named like a volume stays read-only). Network shares
// (smb://...) are not drives. Read from any thread; the list is kept for half a second (the policy asks it for every check).
static os_unfair_lock gFinderDrivesLock = OS_UNFAIR_LOCK_INIT;
static NSArray<NSDictionary *> *gFinderDrivesCache; static CFTimeInterval gFinderDrivesAt = -100;
#ifdef MSBD_M11_UNIT_TEST
static NSArray<NSDictionary *> *gMSBDTestFakeDrives;
#endif
// A drive's name: its volume's own label (common/DriveEject.h MSBDDriveName) -- 18's FSKit mounts a drive on a folder named by a UUID, which
// Finder showed instead of "NO NAME" (1.7.2 item 21). The label is read once per mount, kept by the mount's identity (its fsid and folder), and
// never on the main thread: the read may ask the drive's file system server (UserFS / FSKit), and a slow drive must not hold SpringBoard -- a look
// from the main thread names the drive as before for that moment and reads the label on a queue; the drives are looked at again once it is in.
// A read that fails is tried again on later looks, three times at most. Each mount point's last name is remembered too, for the words about a
// drive that has gone ("The drive “NO NAME” was disconnected.").
static NSMutableDictionary *gFinderDriveLabels;   // "fsid:folder" -> the label (NSString, "" for none), or NSNumber: the failed reads so far
static NSMutableSet<NSString *> *gFinderDriveLabelsReading;   // (keys whose label a queue reads now)
static NSMutableDictionary<NSString *, NSString *> *gFinderDriveNames;   // mount point -> the name it had
static void DMFinderDrivesCheck(NSString *why);
static NSString *DMFinderDriveLabelRead(NSString *key, NSString *mountPoint, int failed) {   // (any thread but the main one)
    NSString *label = MSBDDriveVolumeLabel(mountPoint.fileSystemRepresentation);
    os_unfair_lock_lock(&gFinderDrivesLock);
    if (!gFinderDriveLabels || gFinderDriveLabels.count > 64) gFinderDriveLabels = [NSMutableDictionary dictionary];
    gFinderDriveLabels[key] = label ?: @(failed + 1);
    [gFinderDriveLabelsReading removeObject:key];
    os_unfair_lock_unlock(&gFinderDrivesLock);
    return label;
}
static NSString *DMFinderDriveLabel(const struct statfs *fs) {
    NSString *key = [NSString stringWithFormat:@"%08x:%08x:%s", (unsigned)fs->f_fsid.val[0], (unsigned)fs->f_fsid.val[1], fs->f_mntonname];
    NSString *mountPoint = [NSString stringWithUTF8String:fs->f_mntonname];
    os_unfair_lock_lock(&gFinderDrivesLock);
    id have = gFinderDriveLabels[key];
    BOOL reading = [gFinderDriveLabelsReading containsObject:key];
    os_unfair_lock_unlock(&gFinderDrivesLock);
    if ([have isKindOfClass:[NSString class]]) return [have length] ? have : nil;
    int failed = [have isKindOfClass:[NSNumber class]] ? [have intValue] : 0;
    if (failed >= 3 || !mountPoint) return nil;
    if (![NSThread isMainThread]) return DMFinderDriveLabelRead(key, mountPoint, failed);
    if (reading) return nil;
    os_unfair_lock_lock(&gFinderDrivesLock);
    if (!gFinderDriveLabelsReading) gFinderDriveLabelsReading = [NSMutableSet set];
    [gFinderDriveLabelsReading addObject:key];
    os_unfair_lock_unlock(&gFinderDrivesLock);
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        DMFinderDriveLabelRead(key, mountPoint, failed);
        dispatch_async(dispatch_get_main_queue(), ^{ DMFinderDrivesCheck(@"a drive's name read"); });   // (the sidebar and the windows follow)
    });
    return nil;
}
static BOOL DMFinderFromLocalDisk(NSString *from) {   // "fat://disk2s1/NO NAME", "exfat://disk3s1/X", "/dev/disk4s1" (one rule: common/DriveStorage.h)
    return [from isKindOfClass:NSString.class] && from.UTF8String && MSBDDSIsLocalDiskSource(from.UTF8String);
}
// A mounted drive's medium removable or not (DriveStyle.h DMDriveMediumRemovable), read once per mount -- its source and file system id: a disk
// name is used again by the next drive plugged in. 1 / 0 / -1 (unknown: the external disk picture).
static NSMutableDictionary<NSString *, NSNumber *> *gFinderDriveRemovable;
static int DMFinderDriveRemovable(NSString *from, const struct statfs *fs) {
    NSString *key = [NSString stringWithFormat:@"%@|%08x:%08x", from, (unsigned)fs->f_fsid.val[0], (unsigned)fs->f_fsid.val[1]];
    os_unfair_lock_lock(&gFinderDrivesLock);
    NSNumber *have = gFinderDriveRemovable[key];
    os_unfair_lock_unlock(&gFinderDrivesLock);
    if (have) return have.intValue;
    int removable = DMDriveMediumRemovable(from);
    os_unfair_lock_lock(&gFinderDrivesLock);
    if (!gFinderDriveRemovable || gFinderDriveRemovable.count > 32) gFinderDriveRemovable = [NSMutableDictionary dictionary];
    gFinderDriveRemovable[key] = @(removable);
    os_unfair_lock_unlock(&gFinderDrivesLock);
    return removable;
}
static NSArray<NSDictionary *> *DMFinderDrivesScan(void) {   // @[{t: volume name, p: mount point (normalised), fat: FAT12/16/32, from, type, rem: removable 1/0/-1}]
    int n = getfsstat(NULL, 0, MNT_NOWAIT);
    if (n <= 0) return @[];
    n += 8;
    struct statfs *fs = calloc((size_t)n, sizeof *fs);
    if (!fs) return @[];
    n = getfsstat(fs, (int)(n * sizeof *fs), MNT_NOWAIT);
    NSMutableArray *out = [NSMutableArray array];
    NSString *lf = DMFinderNorm(kFinderLiveFiles);
    for (int i = 0; i < n; i++) {
        NSString *on = DMFinderNorm([NSString stringWithUTF8String:fs[i].f_mntonname] ?: @"");
        if (![on hasPrefix:[lf stringByAppendingString:@"/"]]) continue;
        NSArray *rest = [[on substringFromIndex:lf.length + 1] pathComponents];
        NSString *from = [NSString stringWithUTF8String:fs[i].f_mntfromname] ?: @"", *type = [NSString stringWithUTF8String:fs[i].f_fstypename] ?: @"";
        if (rest.count != 2 || !DMFinderFromLocalDisk(from)) continue;
#if DEBUG
        if (DMTestFlag("/tmp/msb-fdrive-hide")) continue;   // (tests: the drives look unplugged -- the windows' unplug handling, without touching the drive)
#endif
        NSString *scheme = [from containsString:@"://"] ? [from substringToIndex:[from rangeOfString:@"://"].location].lowercaseString : @"";
        BOOL fat = [@[@"fat", @"msdos", @"vfat", @"fat32"] containsObject:scheme] || [type isEqualToString:@"msdos"];   // (exFAT: "exfat", no 4 GB limit)
        BOOL ro = (fs[i].f_flags & MNT_RDONLY) != 0;
        unsigned long long total = (unsigned long long)fs[i].f_blocks * (unsigned long long)fs[i].f_bsize;
        unsigned long long avail = (unsigned long long)fs[i].f_bavail * (unsigned long long)fs[i].f_bsize;
        NSString *name = MSBDDriveName(on, from, DMFinderDriveLabel(&fs[i])) ?: on.lastPathComponent;
        int rem = DMFinderDriveRemovable(from, &fs[i]);
        [out addObject:@{@"t": name, @"p": on, @"fat": @(fat), @"from": from, @"type": type, @"ro": @(ro), @"total": @(total), @"avail": @(avail), @"rem": @(rem)}];
    }
    free(fs);
#if DEBUG
    // (tests without a real drive, 1.7.0's Trash: the folder named in /tmp/msb-fdrive-fake is listed as a connected drive -- the sidebar shows it, a
    //  drag of it turns the Dock's Trash into Eject, its .Trashes/501 is its Trash -- outside LiveFiles, so nothing of the system's is touched)
    if (DMTestFlag("/tmp/msb-fdrive-fake")) {
        // (its second line, if any, is the drive's label -- a folder named like 18's UUID mount, shown by that name: 1.7.3)
        NSArray<NSString *> *lines = [[[NSString stringWithContentsOfFile:@"/tmp/msb-fdrive-fake" encoding:NSUTF8StringEncoding error:nil] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] componentsSeparatedByString:@"\n"];
        NSString *fp = [lines.firstObject stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        NSString *label = lines.count > 1 ? [lines[1] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] : nil;
        BOOL isDir = NO;
        if (fp.length > 1 && [[NSFileManager defaultManager] fileExistsAtPath:fp isDirectory:&isDir] && isDir)
            [out addObject:@{@"t": MSBDDriveName(fp, @"fake://disk99s1", label) ?: fp.lastPathComponent, @"p": DMFinderNorm(fp), @"fat": @NO, @"from": @"fake://disk99s1", @"type": @"fake",
                             @"rem": @(DMTestFlag("/tmp/msb-fdrive-removable") ? 1 : -1)}];   // (tests: the fake drive as removable media, Disk Icon Style)
    }
#endif
    [out sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) { return [a[@"t"] localizedStandardCompare:b[@"t"]]; }];
    os_unfair_lock_lock(&gFinderDrivesLock);
    if (!gFinderDriveNames || gFinderDriveNames.count > 64) gFinderDriveNames = [NSMutableDictionary dictionary];
    for (NSDictionary *d in out) gFinderDriveNames[d[@"p"]] = d[@"t"];
    os_unfair_lock_unlock(&gFinderDrivesLock);
    return out;
}
// What Finder calls the drive mounted at `root` (normalised): its name now, or the one it had while it was connected; else the folder's name.
static NSString *DMFinderDriveNameFor(NSString *root) {
    os_unfair_lock_lock(&gFinderDrivesLock);
    NSString *n = gFinderDriveNames[root];
    os_unfair_lock_unlock(&gFinderDrivesLock);
    return n ?: root.lastPathComponent;
}
static NSArray<NSDictionary *> *DMFinderDrives(void) {
#ifdef MSBD_M11_UNIT_TEST
    if (gMSBDTestFakeDrives) return gMSBDTestFakeDrives;
#endif
    os_unfair_lock_lock(&gFinderDrivesLock);
    NSArray *have = gFinderDrivesCache; BOOL fresh = have && CACurrentMediaTime() - gFinderDrivesAt < 0.5;
    os_unfair_lock_unlock(&gFinderDrivesLock);
    if (fresh) return have;
    NSArray *now = DMFinderDrivesScan();
    os_unfair_lock_lock(&gFinderDrivesLock);
    gFinderDrivesCache = now; gFinderDrivesAt = CACurrentMediaTime();
    os_unfair_lock_unlock(&gFinderDrivesLock);
    return now;
}
static void DMFinderDrivesForget(void) { os_unfair_lock_lock(&gFinderDrivesLock); gFinderDrivesCache = nil; os_unfair_lock_unlock(&gFinderDrivesLock); }
// The drive a REAL path is on (its mount point), or nil.
static NSString *DMFinderDriveRoot(NSString *real) {
#if DEBUG
    if (DMTestFlag("/tmp/msb-fdrive-fake")) for (NSDictionary *d in DMFinderDrives()) if ([d[@"type"] isEqualToString:@"fake"] && DMFinderInside(real, d[@"p"])) return d[@"p"];
#endif
    if (!DMFinderInside(real, DMFinderNorm(kFinderLiveFiles))) return nil;
    for (NSDictionary *d in DMFinderDrives()) if (DMFinderInside(real, d[@"p"])) return d[@"p"];
    return nil;
}
static NSDictionary *DMFinderDriveInfo(NSString *root) { for (NSDictionary *d in DMFinderDrives()) if ([d[@"p"] isEqualToString:root]) return d; return nil; }
// A drive's Trash, as a Mac keeps it: <volume>/.Trashes/<uid> (501, mobile). Items moved to the Trash on a drive stay on it (a rename, instant).
static NSString *DMFinderDriveTrash(NSString *root) { return [root stringByAppendingPathComponent:[NSString stringWithFormat:@".Trashes/%u", getuid()]]; }
static NSArray<NSString *> *DMFinderDriveTrashes(void) { NSMutableArray *a = [NSMutableArray array]; for (NSDictionary *d in DMFinderDrives()) [a addObject:DMFinderDriveTrash(d[@"p"])]; return a; }
// A REAL path inside a drive's Trash folder (or that folder itself): the drive's own Trash -- the item's folder resolved, as for Finder's Trash.
static NSString *DMFinderDriveTrashOf(NSString *real) {
    NSString *root = DMFinderDriveRoot(real);
    if (!root) return nil;
    NSString *t = DMFinderDriveTrash(root);
    return DMFinderInside(real, t) ? t : nil;
}
// A drive's Trash is a real folder of its own (no link: Empty Trash must never erase where a link points).
static BOOL DMFinderDriveTrashIsSound(NSString *t) {
    struct stat st;
    // (not there yet: fine only if .Trashes is itself missing or a real folder ON the drive -- a .Trashes that is a link let a crafted drive
    //  have the trash made somewhere else, logic test 1.2.3)
    if (lstat(t.fileSystemRepresentation, &st) != 0) {
        if (errno != ENOENT) return NO;
        NSString *parent = t.stringByDeletingLastPathComponent;
        struct stat pst;
        if (lstat(parent.fileSystemRepresentation, &pst) != 0) return errno == ENOENT;
        return S_ISDIR(pst.st_mode) && [DMFinderReal(parent) isEqualToString:parent];
    }
    struct stat pst;   // (.Trashes, its folder, a real folder too)
    if (lstat(t.stringByDeletingLastPathComponent.fileSystemRepresentation, &pst) != 0 || !S_ISDIR(pst.st_mode)) return NO;
    return S_ISDIR(st.st_mode) && [DMFinderReal(t) isEqualToString:t];
}
// Files over 4 GB can't be stored on a FAT32 drive (its size field is 32 bits): the first such file in src (a file, or anything in a folder).
static const unsigned long long kFinderFATMax = 0xFFFFFFFFULL;
static BOOL DMFinderStopAsked(_Atomic int *cancelPtr);
static NSString *DMFinderTooBigForFAT(NSString *src) {
    struct stat st;
    if (lstat(src.fileSystemRepresentation, &st) != 0) return nil;
    if (!S_ISDIR(st.st_mode)) return S_ISREG(st.st_mode) && (unsigned long long)st.st_size > kFinderFATMax ? src.lastPathComponent : nil;
    NSDirectoryEnumerator *en = [[NSFileManager defaultManager] enumeratorAtURL:[NSURL fileURLWithPath:src] includingPropertiesForKeys:@[NSURLFileSizeKey, NSURLIsRegularFileKey] options:0 errorHandler:nil];
    for (NSURL *u in en) {
        if (DMFinderStopAsked(NULL)) return nil;   // (its x: the copy that follows stops by itself)
        NSNumber *reg = nil, *size = nil; [u getResourceValue:&reg forKey:NSURLIsRegularFileKey error:nil]; [u getResourceValue:&size forKey:NSURLFileSizeKey error:nil];
        if (reg.boolValue && size.unsignedLongLongValue > kFinderFATMax) return u.lastPathComponent;
    }
    return nil;
}
// The FAT drive a folder is on (its info), or nil: the 4 GB rule applies there.
static NSDictionary *DMFinderFATDriveOf(NSString *dir) { NSString *root = DMFinderDriveRoot(DMFinderReal(dir)); NSDictionary *d = root ? DMFinderDriveInfo(root) : nil; return [d[@"fat"] boolValue] ? d : nil; }

// ---- places ---------------------------------------------------------------------------------------------------------------------------------
// On My iPad: the File Provider storage of the app group group.com.apple.FileProvider.LocalStorage (its container's metadata names it).
static NSString *DMFinderOnMyIPad(void) {
    static NSString *found; static CFAbsoluteTime triedAt; static os_unfair_lock lock = OS_UNFAIR_LOCK_INIT;
    os_unfair_lock_lock(&lock);
    CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();   // (not there yet, early after a boot or before Files was ever opened: tried again after 30 s, as MSBDWallpaperOnMyIPad does. Up to 1.9.5.2 not before the next respring, 708)
    if (!found && (triedAt <= 0 || fabs(now - triedAt) >= 30.0)) {
        triedAt = now;
        NSString *root = @"/var/mobile/Containers/Shared/AppGroup";
        for (NSString *uuid in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:root error:nil]) {
            NSString *dir = [root stringByAppendingPathComponent:uuid];
            NSDictionary *meta = [NSDictionary dictionaryWithContentsOfFile:[dir stringByAppendingPathComponent:@".com.apple.mobile_container_manager.metadata.plist"]];
            if ([meta[@"MCMMetadataIdentifier"] isEqual:@"group.com.apple.FileProvider.LocalStorage"]) { found = [dir stringByAppendingPathComponent:@"File Provider Storage"]; break; }
        }
    }
    NSString *at = found;
    os_unfair_lock_unlock(&lock);
    return at;
}
// A data container's app, for folder names that are only a UUID (Containers/Data/Application/<UUID>, Bundle/Application/<UUID>): its name and
// its bundle id. Asked from the listing's background queue and from the main thread at once (two windows loading, Back / Forward): the cache
// is behind a lock (a plain dictionary shared between threads could crash SpringBoard).
static os_unfair_lock gFinderNamesLock = OS_UNFAIR_LOCK_INIT;
static NSArray<NSString *> *DMFinderContainerInfo(NSString *path) {   // @[name, bundle id] ("" when unknown)
    static NSMutableDictionary<NSString *, NSArray *> *cache;
    os_unfair_lock_lock(&gFinderNamesLock);
    if (!cache) cache = [NSMutableDictionary dictionary];
    NSArray *hit = cache[path];
    os_unfair_lock_unlock(&gFinderNamesLock);
    if (hit) return hit;
    NSString *name = @"", *bid = @"";
    NSDictionary *meta = [NSDictionary dictionaryWithContentsOfFile:[path stringByAppendingPathComponent:@".com.apple.mobile_container_manager.metadata.plist"]];
    NSString *mid = meta[@"MCMMetadataIdentifier"];
    if ([mid isKindOfClass:[NSString class]]) {
        bid = mid;
        NSString *n = DMCall(DMProxyForBundle(mid), @"localizedName");
        name = n.length ? n : mid;
    } else {   // (an app bundle folder: the .app inside)
        for (NSString *f in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:path error:nil]) if ([f hasSuffix:@".app"]) {
            name = [f stringByDeletingPathExtension];
            NSString *b = [NSDictionary dictionaryWithContentsOfFile:[[path stringByAppendingPathComponent:f] stringByAppendingPathComponent:@"Info.plist"]][@"CFBundleIdentifier"];
            if ([b isKindOfClass:[NSString class]]) bid = b;
            break;
        }
    }
    NSArray *info = @[name, bid];
    os_unfair_lock_lock(&gFinderNamesLock);
    cache[path] = info;
    os_unfair_lock_unlock(&gFinderNamesLock);
    return info;
}
static NSString *DMFinderContainerName(NSString *path) { NSString *n = DMFinderContainerInfo(path)[0]; return n.length ? n : nil; }
// The apps no list of ours shows: hidden with iPadOS 18's Hide and Require Face ID or with AppHider (common/HiddenApps.h, the one rule). Finder does not
// show their bundles or data containers either (they would give the hidden apps away by name). Any thread.
static NSSet<NSString *> *DMFinderHiddenApps(void) { return MSBDHiddenApps(); }
// ---- On My iPad's app folders (1.7.2) ----
// The Files app's On My iPad is its own storage (DMFinderOnMyIPad) plus a folder for each app that shares its Documents folder with Files, mixed in
// by name. Files' own rules (iPadOS 18.5, read from FileProvider): an app shares it when its Info.plist turns on LSSupportsOpeningDocumentsInPlace
// together with UIFileSharingEnabled, or UISupportsDocumentBrowser (-[FPDAppMonitor _appMetadataIfMonitoringIsNeeded:], Apple's documented rule
// since iOS 11); the folder is <the app's data container>/Documents, named as Files names it -- the name of the app's iCloud container when its
// Info.plist gives one (+[FPAppMetadata _localizedCustomDisplayNameForAppProxy:], asked when it is there), else the app's name --, one app per name
// (FPAppRegistry keeps one app per display name); and an app's folder shows once the app has put something in it (a pristine container is not
// user-visible, -[FPAppRegistry _isAppLibrary:appMetadata:userVisible:]; on the A12Z, 18.5: of three sharing apps Files shows the one with a file in
// its Documents, not the two whose Documents are empty). Apps hidden with AppHider are left out, as in App Documents. @[{p: the Documents folder
// (normalised), t: its name, b: the app, e: @YES when it is empty (not shown, still watched: the folder appears when the app puts a file there)}],
// sorted by name. Read from any thread (LaunchServices), kept for 3 s.
static os_unfair_lock gFinderAppFoldersLock = OS_UNFAIR_LOCK_INIT;
static NSArray<NSDictionary *> *DMFinderAppFoldersScan(void) {
    NSMutableArray *out = [NSMutableArray array];
    NSArray *proxies = DMCall(DMCall(objc_getClass("LSApplicationWorkspace"), @"defaultWorkspace"), @"allInstalledApplications");
    if (![proxies isKindOfClass:[NSArray class]]) return out;
    NSSet *hiddenApps = DMFinderHiddenApps();
    SEL infoKey = NSSelectorFromString(@"objectForInfoDictionaryKey:ofClass:");
    SEL sharing = NSSelectorFromString(@"fileSharingEnabled");
    Class meta = objc_getClass("FPAppMetadata");
    SEL custom = NSSelectorFromString(@"_localizedCustomDisplayNameForAppProxy:");
    BOOL askCustom = meta && [meta respondsToSelector:custom];
    BOOL (^infoBool)(id, NSString *) = ^BOOL(id proxy, NSString *key) {
        id v = [proxy respondsToSelector:infoKey] ? ((id (*)(id, SEL, id, Class))objc_msgSend)(proxy, infoKey, key, [NSNumber class]) : nil;
        return [v isKindOfClass:[NSNumber class]] && [v boolValue];
    };
    // (LSSupportsOpeningDocumentsInPlace is a flag LaunchServices keeps, not served from the Info.plist copy (18.5: nil there for every app): asked
    //  as Files asks it, -supportsOpenInPlace -- of the proxy where it answers itself, else of the app's record (18.5: only LSApplicationRecord
    //  has it); the plist key only where neither does)
    SEL inPlace = NSSelectorFromString(@"supportsOpenInPlace");
    BOOL (^openInPlace)(id) = ^BOOL(id proxy) {
        if ([proxy respondsToSelector:inPlace]) return ((BOOL (*)(id, SEL))objc_msgSend)(proxy, inPlace);
        id rec = DMCall(proxy, @"correspondingApplicationRecord");
        if (rec && [rec respondsToSelector:inPlace]) return ((BOOL (*)(id, SEL))objc_msgSend)(rec, inPlace);
        return infoBool(proxy, @"LSSupportsOpeningDocumentsInPlace");
    };
    NSMutableDictionary<NSString *, NSDictionary *> *byName = [NSMutableDictionary dictionary];
    for (id proxy in proxies) {
        BOOL share = [proxy respondsToSelector:sharing] && ((BOOL (*)(id, SEL))objc_msgSend)(proxy, sharing);
        if (!((share && openInPlace(proxy)) || infoBool(proxy, @"UISupportsDocumentBrowser"))) continue;
        NSString *bid = DMCall(proxy, @"bundleIdentifier");
        NSURL *data = DMCall(proxy, @"dataContainerURL");
        if (![bid isKindOfClass:[NSString class]] || ![data isKindOfClass:[NSURL class]] || [hiddenApps containsObject:bid]) continue;
        NSString *docs = DMFinderNorm([data.path stringByAppendingPathComponent:@"Documents"]);
        struct stat st; if (lstat(docs.fileSystemRepresentation, &st) != 0 || !S_ISDIR(st.st_mode)) continue;   // (no folder there, or a link: nothing to show)
        NSString *name = nil;
        if (askCustom) { id c = ((id (*)(id, SEL, id))objc_msgSend)((id)meta, custom, proxy); if ([c isKindOfClass:[NSString class]] && [c length]) name = c; }
        if (!name.length) { id n = DMCall(proxy, @"localizedName"); name = [n isKindOfClass:[NSString class]] && [n length] ? n : bid; }
        BOOL empty = YES;
        DIR *d = opendir(docs.fileSystemRepresentation);
        if (d) { struct dirent *e; while ((e = readdir(d))) if (strcmp(e->d_name, ".") && strcmp(e->d_name, "..")) { empty = NO; break; } closedir(d); }
        NSDictionary *f = @{@"p": docs, @"t": name, @"b": bid, @"e": @(empty)};
        NSDictionary *had = byName[name];   // (two apps with one name: one folder, as in Files -- the one with something in it, else the first by bundle id)
        if (!had || ([had[@"e"] boolValue] && !empty) || ([had[@"e"] boolValue] == empty && [bid compare:had[@"b"]] == NSOrderedAscending)) byName[name] = f;
    }
    [out addObjectsFromArray:byName.allValues];
    [out sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) { return [a[@"t"] localizedStandardCompare:b[@"t"]]; }];
    return out;
}
static NSArray<NSDictionary *> *gFinderAppFoldersCache; static CFTimeInterval gFinderAppFoldersAt = -100;
static NSArray<NSDictionary *> *DMFinderAppFolders(void) {
    os_unfair_lock_lock(&gFinderAppFoldersLock);
    NSArray *have = gFinderAppFoldersCache; BOOL fresh = have && CACurrentMediaTime() - gFinderAppFoldersAt < 3.0;
    os_unfair_lock_unlock(&gFinderAppFoldersLock);
    if (fresh) return have;
    DM_FEATURE_MARK("finder-app-folders");
    NSArray *now = DMFinderAppFoldersScan();
    os_unfair_lock_lock(&gFinderAppFoldersLock);
    gFinderAppFoldersCache = now; gFinderAppFoldersAt = CACurrentMediaTime();
    os_unfair_lock_unlock(&gFinderAppFoldersLock);
    return now;
}
// The app folder (as On My iPad lists it) this path is, from the list kept last -- never read here (the main thread asks: a window's title, Up).
static NSDictionary *DMFinderAppFolderAt(NSString *path) {
    os_unfair_lock_lock(&gFinderAppFoldersLock);
    NSArray *have = gFinderAppFoldersCache;
    os_unfair_lock_unlock(&gFinderAppFoldersLock);
    NSString *n = DMFinderNorm(path);
    for (NSDictionary *f in have) if (![f[@"e"] boolValue] && [f[@"p"] isEqualToString:n]) return f;
    return nil;
}
// The desktop's folder: "Desktop" in On My iPad (the Files app's own storage, one of the user's places), made when it is missing and `make` is set
// (as SpringBoard, the user's own: the Files app shows it like a folder made there). nil when On My iPad isn't there or it can't be made.
static NSString *DMFinderDesktopFolder(BOOL make) {
    NSString *mine = DMFinderOnMyIPad();
    if (!mine) return nil;
    NSString *d = DMFinderNorm([mine stringByAppendingPathComponent:kMSBDFolderDesktop]);
    struct stat st;
    if (lstat(d.fileSystemRepresentation, &st) == 0) return S_ISDIR(st.st_mode) ? d : nil;   // (a file or a link named Desktop: not used, never replaced)
    if (!make) return nil;
    DM_FEATURE_MARK("finder-desktop-folder");
    NSError *e = nil;
    if (![[NSFileManager defaultManager] createDirectoryAtPath:d withIntermediateDirectories:NO attributes:nil error:&e]) { DMLog([NSString stringWithFormat:@"[desktop] the Desktop folder could not be made: %@", e.localizedDescription]); return nil; }
    DMLog(@"[desktop] the Desktop folder was made in On My iPad");
    return d;
}
static NSArray<NSDictionary *> *DMFinderSidebar(void) {
    NSMutableArray *favs = [NSMutableArray array], *locs = [NSMutableArray array];
    NSString *desk = DMFinderDesktopFolder(YES);   // (Desktop first, as on a Mac: the folder whose files the Home Screen's first page shows, Desktop.h)
    if (desk) [favs addObject:@{@"t": @"Desktop", @"p": desk, @"i": @"menubar.dock.rectangle", @"desktop": @YES}];
    NSString *mine = DMFinderOnMyIPad();
    if (mine) [favs addObject:@{@"t": @"On My iPad", @"p": mine, @"i": @"ipad"}];
    NSString *icloud = @"/var/mobile/Library/Mobile Documents/com~apple~CloudDocs";
    if ([[NSFileManager defaultManager] fileExistsAtPath:icloud]) {
        [favs addObject:@{@"t": @"iCloud Drive", @"p": icloud, @"i": @"icloud"}];
        NSString *dl = [icloud stringByAppendingPathComponent:@"Downloads"];
        if ([[NSFileManager defaultManager] fileExistsAtPath:dl]) [favs addObject:@{@"t": @"Downloads", @"p": dl, @"i": @"arrow.down.circle"}];
    }
    [favs addObject:@{@"t": @"Documents", @"p": @"/var/mobile/Documents", @"i": @"doc"}];
    [favs addObject:@{@"t": @"App Documents", @"p": @"/var/mobile/Containers/Data/Application", @"i": @"folder.badge.person.crop"}];
    [favs addObject:@{@"t": @"Applications", @"p": @"/var/containers/Bundle/Application", @"i": @"square.grid.3x3"}];
    [locs addObject:@{@"t": @"Home", @"p": @"/var/mobile", @"i": @"house"}];
    [locs addObject:@{@"t": @"iPad", @"p": @"/", @"i": @"internaldrive"}];
    for (NSDictionary *d in DMFinderDrives()) [locs addObject:@{@"t": d[@"t"], @"p": d[@"p"], @"i": @"externaldrive", @"drive": @YES}];   // (connected drives, live)
    if ([[NSFileManager defaultManager] fileExistsAtPath:@"/var/jb"]) [locs addObject:@{@"t": @"Jailbreak", @"id": kMSBDPlaceJailbreak, @"p": @"/var/jb", @"i": @"lock.open"}];
    [locs addObject:@{@"t": @"Trash", @"id": kMSBDPlaceTrash, @"p": kFinderTrash, @"i": @"trash"}];
    return @[@{@"h": @"Favorites", @"rows": favs}, @{@"h": @"Locations", @"rows": locs}];
}
// ICleanerPanel.h -- iCleaner in Finder (1.8.5 item 1): Finder's side. A sidebar row "iCleaner" under Locations, only while the official iCleaner
// Pro is installed (com.exile90.icleanerpro, its program where its package puts it), opens a panel of ours in a Mac's style: Clean, Clean and
// Respring, Respring, Close; while iCleaner works, a spinner; then the space freed. The clean itself is the root helper's run of iCleaner's own
// command line (common/ICleaner.h): asked, never spawned from SpringBoard. The respring is ours (Respring in the Apple menu, DMRespringChecked).
// Nothing of iCleaner's is drawn or changed here: no artwork of its, no setting of its; what a clean removes is the user's choice in iCleaner.
#import "../common/ICleaner.h"

// The official iCleaner Pro is installed: its package (dpkg's status, read once per change) and its program.
static BOOL DMICleanAvailable(void) {
    struct stat st;
    if (lstat(kMSBDICleanBinary, &st) != 0 || !S_ISREG(st.st_mode)) return NO;
    NSArray<NSString *> *w = [MSBDPackageField(kMSBDICleanPackage, @"Status") componentsSeparatedByString:@" "];
    return w.count == 3 && [@[@"install", @"hold"] containsObject:w[0]] && [w[1] isEqualToString:@"ok"] && [w[2] isEqualToString:@"installed"];
}
// Finder's sidebar for a window: the places (DMFinderSidebar, which the Go menu lists too), and iCleaner's row at the end of Locations. A row of
// "tool" kind has no path: it is no place to go, drop onto or list in Go.
static NSArray<NSDictionary *> *DMFinderSidebarForWindow(void) {
    NSArray<NSDictionary *> *s = DMFinderSidebar();
    if (!DMICleanAvailable() || !s.count) return s;
    NSMutableArray *m = [s mutableCopy];
    NSMutableDictionary *last = [m.lastObject mutableCopy];
    last[@"rows"] = [last[@"rows"] arrayByAddingObject:@{@"t": @"iCleaner", @"i": @"sparkles", @"tool": @"iclean"}];
    m[m.count - 1] = last;
    return m;
}

static BOOL gICleanBusy = NO;
static dispatch_queue_t DMICleanQueue(void) {
    static dispatch_queue_t q; static dispatch_once_t once;
    dispatch_once(&once, ^{ q = dispatch_queue_create("msbd.finder.iclean", DISPATCH_QUEUE_SERIAL); });
    return q;
}
static NSString *DMICleanReadAnswer(NSString *rid) {   // (only root's own file in root's folder, only the answer with our request's id)
    struct stat st;
    if (lstat(kMSBDICleanAnswerFile, &st) != 0 || !S_ISREG(st.st_mode) || st.st_uid != 0 || st.st_size > 4096) return nil;
    return MSBDEjectAnswerLine([NSData dataWithContentsOfFile:@kMSBDICleanAnswerFile], rid);
}
// Asks the root helper for a clean and waits for its answer (a background queue): the answer line, or Finder's own error line.
static NSString *DMICleanAsk(void) {
    if (!MSBDEjectHelperRunning()) return kMSBDICleanNoHelperLine;
    NSString *rid = MSBDEjectNewRequestID();
    __block NSString *answer = nil;
    dispatch_semaphore_t got = dispatch_semaphore_create(0);
    dispatch_queue_t q = dispatch_queue_create("msbd.finder.iclean.answer", DISPATCH_QUEUE_SERIAL);
    int token = 0;
    notify_register_dispatch(kMSBDICleanAnswerName, &token, q, ^(int t) {   // (before the request: its answer can't be missed)
        if (answer) return;
        NSString *line = DMICleanReadAnswer(rid);
        if (line) { answer = line; dispatch_semaphore_signal(got); }
    });
    NSDictionary *req = @{ @"id": rid, @"action": @"clean", @"at": @([[NSDate date] timeIntervalSince1970]) };
    if (!MSBDAskedPut(kMSBDAskIClean, (__bridge CFDictionaryRef)req)) { if (token) notify_cancel(token); return @MSBDAskedNotPut; }
    notify_post(kMSBDICleanRequestName);
    NSString *polled = nil;   // (the answer file is looked at every second too: a lost post costs a second, not the whole wait)
    for (CFAbsoluteTime until = CFAbsoluteTimeGetCurrent() + kMSBDICleanWait; !polled && CFAbsoluteTimeGetCurrent() < until; ) {
        if (dispatch_semaphore_wait(got, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC))) == 0) break;
        polled = DMICleanReadAnswer(rid);
    }
    if (token) notify_cancel(token);
    __block NSString *line = nil;
    dispatch_sync(q, ^{ line = answer; });
    if (line || polled) return line ?: polled;
    // (no answer in time: our request is taken back if the helper never read it)
    MSBDAskedTakeBack(kMSBDAskIClean, (__bridge CFStringRef)rid);
    return kMSBDICleanNoAnswerLine;
}

// ---- the panel --------------------------------------------------------------------------------------------------------------------------------
// One dialog of ours over everything (as Finder's questions outside a window): a symbol of ours, the title, a line on what it does, then the
// buttons stacked as in a Mac's alert. Its states: ready (Clean, Clean and Respring, Respring, Close), working (a spinner, nothing to press: a
// clean isn't stopped halfway), done (the result; Respring when iCleaner says one is needed, and Done) or failed (iCleaner's own words; OK).
static void DMICleanShowPanel(int state, NSString *text, BOOL offerRespring);
__attribute__((noinline)) static void DMFinderICleanRespring(NSString *line);   // (Clean and Respring: the result kept, then our respring; below)
static void DMICleanRun(BOOL thenRespring) {
    if (gICleanBusy) return;
    gICleanBusy = YES;
    DM_FEATURE_MARK("finder-icleaner-clean");
    DMLog([NSString stringWithFormat:@"[iclean] clean%@: asking MacStatusBar&Dock's helper", thenRespring ? @" and respring" : @""]);
    DMICleanShowPanel(1, nil, NO);
    dispatch_async(DMICleanQueue(), ^{
        NSString *line = DMICleanAsk();
        dispatch_async(dispatch_get_main_queue(), ^{
            gICleanBusy = NO;
            DMLog([NSString stringWithFormat:@"[iclean] answer: \"%@\"", line]);
            NSString *freed = nil, *err = nil; long long deleted = -1; BOOL respring = NO;
            if (!MSBDICleanParseAnswer(line, &freed, &deleted, &respring, &err)) {
                // (Finder stopped waiting but iCleaner goes on, never stopped halfway: no failure, the plain panel with Done)
                DMICleanShowPanel([line isEqualToString:kMSBDICleanNoAnswerLine] ? 2 : 3, MSBDShownHelperText(err), NO);
                return;
            }
            if (thenRespring) { DMCloseOverlay(); DMFinderICleanRespring(line); return; }   // (the result shown once SpringBoard is back, 1.8.8.1)
            DMICleanShowPanel(2, MSBDICleanResultText(freed, deleted), respring);
        });
    });
}
static void DMICleanShowPanel(int state, NSString *text, BOOL offerRespring) {
#ifdef MSBD_M11_UNIT_TEST
    if (gMSBDTestICleanPanelFn) { gMSBDTestICleanPanelFn(state, text, offerRespring); return; }
#endif
    UIView *host = DMMenuHost();
    if (!host) { DMLog(@"[iclean] no place for the panel"); return; }
    if (gOverlay) DMCloseOverlay();
    UIControl *o = DMMakeOverlay(host, 0.30);
    const CGFloat W = 300.0, pad = 20.0, buttonH = 44.0;
    UIVisualEffectView *box = DMMakeBlur(14.0);
    CGFloat y = 20.0;
    UIImageView *sym = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:state == 3 ? @"exclamationmark.triangle.fill" : @"sparkles" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:30.0 weight:UIImageSymbolWeightRegular]]];
    sym.tintColor = state == 3 ? [UIColor systemOrangeColor] : [UIColor systemBlueColor];
    sym.contentMode = UIViewContentModeCenter;
    sym.frame = CGRectMake((W - 44.0) / 2.0, y, 44.0, 44.0); [box.contentView addSubview:sym]; y += 44.0 + 10.0;
    UILabel *t = [UILabel new];
    t.text = state == 3 ? @"iCleaner Couldn’t Clean" : @"iCleaner"; t.font = [UIFont systemFontOfSize:17.0 weight:UIFontWeightSemibold]; t.textColor = [UIColor labelColor];
    t.textAlignment = NSTextAlignmentCenter; t.numberOfLines = 0; t.accessibilityTraits = UIAccessibilityTraitHeader;
    CGSize ts = [t sizeThatFits:CGSizeMake(W - 2 * pad, CGFLOAT_MAX)];
    t.frame = CGRectMake(pad, y, W - 2 * pad, ts.height); [box.contentView addSubview:t]; y += ts.height + 6.0;
    NSString *msg = state == 0 ? @"Removes what you chose in iCleaner’s settings, such as caches, temporary files and logs, and packages nothing needs if you turned that on in iCleaner."
                  : state == 1 ? @"Cleaning… This can take a minute."
                  : state == 2 ? (offerRespring ? [text stringByAppendingString:@" A respring is needed for some of the changes."] : text)
                  : (text.length ? text : @"Try again in a moment.");
    UILabel *m = [UILabel new];
    m.text = msg; m.font = [UIFont systemFontOfSize:13.0]; m.textColor = [UIColor secondaryLabelColor]; m.textAlignment = NSTextAlignmentCenter; m.numberOfLines = 0;
    CGSize ms = [m sizeThatFits:CGSizeMake(W - 2 * pad, CGFLOAT_MAX)];
    m.frame = CGRectMake(pad, y, W - 2 * pad, ms.height); [box.contentView addSubview:m]; y += ms.height + 16.0;
    NSMutableArray<NSArray *> *buttons = [NSMutableArray array];   // (title, bold, action)
    void (^close)(void) = ^{ DMCloseOverlay(); };
    if (state == 0) {
        [buttons addObject:@[@"Clean", @YES, ^{ DMICleanRun(NO); }]];
        [buttons addObject:@[@"Clean and Respring", @NO, ^{ DMICleanRun(YES); }]];
        [buttons addObject:@[@"Respring", @NO, ^{ DMCloseOverlay(); DMRespringChecked(); }]];
        [buttons addObject:@[@"Close", @NO, close]];
    } else if (state == 1) {
        UIActivityIndicatorView *spin = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
        spin.center = CGPointMake(W / 2.0, y + 12.0); [spin startAnimating]; [box.contentView addSubview:spin]; y += 24.0 + 16.0;
    } else if (state == 2) {
        if (offerRespring) [buttons addObject:@[@"Respring", @YES, ^{ DMCloseOverlay(); DMRespringChecked(); }]];
        [buttons addObject:@[@"Done", @(!offerRespring), close]];
    } else [buttons addObject:@[@"OK", @YES, close]];
    for (NSArray *b in buttons) {
        UIView *line = [[UIView alloc] initWithFrame:CGRectMake(0, y, W, 0.5)]; line.backgroundColor = [UIColor separatorColor]; [box.contentView addSubview:line];
        [box.contentView addSubview:DMDialogButton(b[0], [b[1] boolValue], [UIColor systemBlueColor], CGRectMake(0, y, W, buttonH), b[2])];
        y += buttonH;
    }
    box.frame = CGRectMake(0, 0, W, y);
    box.center = CGPointMake(CGRectGetMidX(o.bounds), CGRectGetMidY(o.bounds));
    box.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin | UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleBottomMargin;
    // (the escape gesture and Esc: Close in the ready state, Done / OK after; nothing while it cleans)
    if (state != 1) objc_setAssociatedObject(o, kOverlayEscapeKey, close, OBJC_ASSOCIATION_COPY_NONATOMIC);
    [o addSubview:box];
    box.alpha = 0.0;
    [UIView animateWithDuration:0.12 animations:^{ box.alpha = 1.0; }];
    DMLog([NSString stringWithFormat:@"[iclean] panel: %@", state == 0 ? @"ready" : state == 1 ? @"cleaning" : state == 2 ? [NSString stringWithFormat:@"done (%@%@)", text, offerRespring ? @", respring offered" : @""] : [NSString stringWithFormat:@"failed (%@)", text]]);
}
// The sidebar row's tap: the panel, or (while a clean runs) the spinner again.
static void DMICleanOpenPanel(void) {
    if (!DMICleanAvailable()) return;
    DMICleanShowPanel(gICleanBusy ? 1 : 0, nil, NO);
}

// ---- Clean and Respring: the result after the respring (1.8.8.1, common/ICleaner.h) -----------------------------------------------------------
// Clean and Respring resprang as soon as iCleaner answered: what it freed was never seen. The answer is kept in our preferences just before our
// respring is asked (DMFinderICleanKeep), taken by the SpringBoard that respring starts at its first tick (DMFinderICleanLook: the record removed at
// once, never seen twice), and shown in this panel as after a Clean, once: when the iPad is unlocked with nothing else up (DMFinderICleanAfterTick,
// StatusBar.x DMFinderICleanAfterBlocker), never over the Lock Screen, on the iPad's own screen (DMMenuHost) whatever is on a TV. Not shown: after
// 10 min, with Finder off (nothing of this runs then), or after a SpringBoard crash since the respring (MSBDICleanCrashSince). A respring that is
// not done after all (the VPN warning's Cancel) shows it here instead, with the panel's Respring button when iCleaner says one is needed.
// Only DMFinderICleanStoreRead / StoreWrite, the clocks, the crash look and the blocker reach outside: the Mac test (tools/test-icleanafter.sh) runs
// the rest as it is, with those stood in for.
static NSString *gICleanAfterLine = nil;   // the answer line to show, once (taken from our preferences, or held when no respring was done)
static double gICleanAfterAt = 0;          // when its respring was asked (seconds since 1970)
static BOOL gICleanAfterResprung = NO;     // it is the result of the respring that started this SpringBoard (no Respring offered with it)
static BOOL gICleanAfterLooked = NO;       // this SpringBoard took its look at the kept record (its first tick)
static double gICleanAfterAskedAt = 0;     // this SpringBoard kept a record for its own respring then: looked at again if that respring is late
static NSString *DMFinderICleanAfterBlocker(void);   // (StatusBar.x, with the notices: why not now -- locked, covered, a menu, another alert...; nil: now)
static id DMFinderICleanStoreRead(void) {
#ifdef MSBD_M11_UNIT_TEST
    if (gMSBDTestICleanReadFn) return gMSBDTestICleanReadFn();
#endif
    CFStringRef dom = CFSTR(kMSBDEjectDomain);
    CFPreferencesSynchronize(dom, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    return CFBridgingRelease(CFPreferencesCopyValue(CFSTR(kMSBDICleanAfterKey), dom, kCFPreferencesCurrentUser, kCFPreferencesAnyHost));
}
static void DMFinderICleanStoreWrite(NSDictionary *rec) {   // (nil: removed)
#ifdef MSBD_M11_UNIT_TEST
    if (gMSBDTestICleanWriteFn) { gMSBDTestICleanWriteFn(rec); return; }
#endif
    CFStringRef dom = CFSTR(kMSBDEjectDomain);
    CFPreferencesSetValue(CFSTR(kMSBDICleanAfterKey), (__bridge CFPropertyListRef)rec, dom, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(dom, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
}
static double DMFinderICleanNow(void) { return [[NSDate date] timeIntervalSince1970]; }
#ifdef MSBD_M11_UNIT_TEST
#define DMFinderICleanNow() (gMSBDTestICleanNowFn ? gMSBDTestICleanNowFn() : DMFinderICleanNow())
#define getpid() (gMSBDTestICleanPid ? gMSBDTestICleanPid : getpid())
#endif
static double DMFinderICleanStarted(void) { return DMFinderICleanNow() - DMProcessAge(); }   // (when this SpringBoard started)
static BOOL DMFinderICleanCrashSince(double since) {   // (debug builds: /tmp/msb-iclean-fakecrash stands for a crash report, with no crash)
#ifdef MSBD_M11_UNIT_TEST
    if (gMSBDTestICleanCrashFn) return gMSBDTestICleanCrashFn(since);
#endif
    char name[256];
    if (DMTestFlag("/tmp/msb-iclean-fakecrash")) { DMLog(@"[iclean] debug: /tmp/msb-iclean-fakecrash read as a SpringBoard crash"); return YES; }
    if (!MSBDICleanCrashSince(MSBD_GUARD_REPORTS, since, name, sizeof(name))) return NO;
    DMLog([NSString stringWithFormat:@"[iclean] after the respring: crash report %s", name]);
    return YES;
}
// Just before our respring is asked: the answer kept for the SpringBoard it starts.
__attribute__((noinline)) static void DMFinderICleanKeep(NSString *line) {
    double now = DMFinderICleanNow();
    NSDictionary *rec = MSBDICleanAfterRecord(line, now, getpid());
    if (!rec) return;
    DMFinderICleanStoreWrite(rec);
    gICleanAfterAskedAt = now;
    DMLog(@"[iclean] the result kept for after the respring");
}
// The respring not done after all: the result shown here, once it can be.
__attribute__((noinline)) static void DMFinderICleanHold(NSString *line) {
    gICleanAfterLine = line; gICleanAfterAt = DMFinderICleanNow(); gICleanAfterResprung = NO;
    DMLog(@"[iclean] no respring after all: the result is shown here");
}
// Clean and Respring after a clean that worked: our respring, as Respring in the Apple menu does it (its VPN warning first), the answer kept just
// before it is asked.
__attribute__((noinline)) static void DMFinderICleanRespring(NSString *line) {
    NSString *l = [line copy];
    DMRespringCheckedOr(^{ DMFinderICleanKeep(l); }, ^{ DMFinderICleanHold(l); });
}
// A look at the kept record: at this SpringBoard's first tick, and once more in the SpringBoard that kept one when its respring is late.
__attribute__((noinline)) static void DMFinderICleanLook(NSString *when) {
    id rec = DMFinderICleanStoreRead();
    if (!rec) return;
    NSString *line = nil, *why = nil; double at = 0;
    MSBDICleanAfter what = MSBDICleanAfterLook(rec, getpid(), DMFinderICleanStarted(), DMFinderICleanNow(), &line, &at, &why);
    if (what == kMSBDICleanAfterNone || what == kMSBDICleanAfterWait) return;
    DMFinderICleanStoreWrite(nil);   // (taken or dropped: gone at once, so no SpringBoard sees it again)
    if (what == kMSBDICleanAfterDrop) { DMLog([NSString stringWithFormat:@"[iclean] after the respring (%@): the kept result dropped, %@", when, why]); return; }
    gICleanAfterLine = line; gICleanAfterAt = at; gICleanAfterResprung = what == kMSBDICleanAfterShow;
    DMLog([NSString stringWithFormat:@"[iclean] after the respring (%@): the kept result taken%@, shown when it can be", when, why ? [@", " stringByAppendingString:why] : @""]);
}
// The tick's part (StatusBar.x DMTickBody, every 0.25 s, once a second at rest): the looks, then the result shown once it can be, once a second.
__attribute__((noinline)) static void DMFinderICleanAfterTick(void) {
    if (!gFinderOn) {   // (Finder's own: nothing of it runs with Finder off, by the user or by the crash guard; a result held is dropped)
        if (gICleanAfterLine) { gICleanAfterLine = nil; DMLog(@"[iclean] after the respring: the result dropped, Finder is off"); }
        return;
    }
    if (!gICleanAfterLooked) { gICleanAfterLooked = YES; DMFinderICleanLook(@"SpringBoard up"); }
    else if (gICleanAfterAskedAt > 0 && DMFinderICleanNow() - gICleanAfterAskedAt >= kMSBDICleanAfterLate) { gICleanAfterAskedAt = 0; DMFinderICleanLook(@"the respring is late"); }
    if (!gICleanAfterLine) return;
    static double looked = -1.0;
    if (!MSBDIdleEvery(&looked, DMFinderICleanNow(), 0.85)) return;
    if (!MSBDICleanAfterDue(DMFinderICleanNow(), gICleanAfterAt)) { gICleanAfterLine = nil; DMLog(@"[iclean] after the respring: the result dropped, not shown within 10 minutes"); return; }
    NSString *blocker = DMFinderICleanAfterBlocker();
    static NSString *logged = nil;
    if (blocker) { if (![blocker isEqualToString:logged]) { logged = blocker; DMLog([NSString stringWithFormat:@"[iclean] after the respring: waiting, %@", blocker]); } return; }
    logged = nil;
    NSString *line = gICleanAfterLine;
    BOOL resprung = gICleanAfterResprung;
    gICleanAfterLine = nil;   // (let go as it is shown: never twice)
    if (resprung && DMFinderICleanCrashSince(gICleanAfterAt)) { DMLog(@"[iclean] after the respring: the result dropped, SpringBoard crashed since the respring"); return; }
    DM_FEATURE_MARK("finder-icleaner-after-respring");
    NSString *freed = nil, *err = nil; long long deleted = -1; BOOL respring = NO;
    if (MSBDICleanParseAnswer(line, &freed, &deleted, &respring, &err)) DMICleanShowPanel(2, MSBDICleanResultText(freed, deleted), respring && !resprung);
    else DMICleanShowPanel(3, err, NO);
    DMLog([NSString stringWithFormat:@"[iclean] after the respring: the result shown%@", resprung ? @"" : @" (no respring was done)"]);
}
#ifdef MSBD_M11_UNIT_TEST
#undef DMFinderICleanNow
#undef getpid
#endif


// ---- where Finder may change things -----------------------------------------------------------------------------------------------------------
// SpringBoard runs unsandboxed: without a rule, a drag that drifted onto a folder could move /var/mobile/Library (Safe Mode, a respring loop).
// One policy for every write -- move, rename, trash, delete, new folder, paste, drop, duplicate --, like a Mac keeping the system's files out of a
// normal user's reach: Finder changes files ONLY inside the user's own places (On My iPad, Documents, iCloud Drive with its Downloads and the
// apps' iCloud folders, each app's Documents folder, Finder's Trash). Everywhere else it only reads: browsing and copying OUT stay possible,
// every write is refused with a short sheet ("... can't be changed"), and no sheet can override it. Default deny: a path is free only when its
// real place (links followed, /private/var spelled /var, ".." resolved) lies inside one of those places, so an alias, another spelling or a
// case difference can only ever make Finder more careful, never less. Also refused: items owned by root, folders Finder can't write to.
//  - free: inside the user's places;
//  - a connected drive (DMFinderDrives): everything INSIDE the mounted volume is free too -- the drive is the user's own, as on a Mac. Only
//    inside it: the volume's own folder (the mount point), its .Trashes structure, LiveFiles and every provider folder stay read-only, and the
//    real place decides (an alias on the drive pointing at the iPad's system is the system);
//  - critical: the places themselves and the folders above them, the desktop's folder (On My iPad's Desktop, as on a Mac), containers, app
//    bundles (named apart only for tests and messages);
//  - system: everything else outside the user's places. Critical and system are both read-only.
typedef NS_ENUM(int, DMFinderZone) { DMFinderZoneFree = 0, DMFinderZoneSystem = 1, DMFinderZoneCritical = 2 };
static NSArray<NSString *> *DMFinderFreeRoots(void) {
    static NSArray *roots; static os_unfair_lock lock = OS_UNFAIR_LOCK_INIT;
    os_unfair_lock_lock(&lock); NSArray *have = roots; os_unfair_lock_unlock(&lock); if (have) return have;
    NSString *mine = DMFinderOnMyIPad(); NSArray *a = @[kFinderICloud, @"/var/mobile/Documents", kFinderTrash]; if (!mine) return a;   // (kept once On My iPad is there: before, it stayed Read Only until the next respring)
    a = [a arrayByAddingObject:DMFinderNorm(mine)];
    os_unfair_lock_lock(&lock); roots = a; os_unfair_lock_unlock(&lock);
    return a;
}
static BOOL DMFinderIsContainerDir(NSString *p) {   // a container folder: <...>/Containers/<Data|Bundle|Shared>/<kind>/<UUID>, /var/containers/...
    NSString *name = p.lastPathComponent, *parent = p.stringByDeletingLastPathComponent;
    return name.length == 36 && [name characterAtIndex:8] == '-' && ([parent hasPrefix:@"/var/mobile/Containers/"] || [parent hasPrefix:@"/var/containers/"]);
}
// What an operation may do with an ITEM at path p (moving it away, renaming it, trashing it). p: DMFinderRealItem of it.
static DMFinderZone DMFinderItemZone(NSString *p) {
    if (!p.length || [p isEqualToString:@"/"]) return DMFinderZoneCritical;
    for (NSDictionary *d in DMFinderDrives()) {   // (a connected drive: inside it free; the volume itself, the folders above it, its Trash folders not)
        NSString *r = d[@"p"], *t = DMFinderDriveTrash(r);
        if (DMFinderInside(r, p)) return DMFinderZoneCritical;
        if (!DMFinderInside(p, r)) continue;
        if (DMFinderInside(p, t.stringByDeletingLastPathComponent) && (!DMFinderInside(p, t) || [p isEqualToString:t])) return DMFinderZoneCritical;   // (.Trashes, other users' Trash)
        return DMFinderZoneFree;
    }
    // (the desktop's folder, On My iPad's Desktop, as a Mac's: it can't be trashed, renamed or moved -- the Home Screen's first page shows it --,
    //  what is in it is free; any spelling of its name, the file system ignores case)
    NSString *mine = DMFinderOnMyIPad();
    if (mine && [p caseInsensitiveCompare:[DMFinderNorm(mine) stringByAppendingPathComponent:kMSBDFolderDesktop]] == NSOrderedSame) return DMFinderZoneCritical;
    for (NSString *r in DMFinderFreeRoots()) {
        if (DMFinderInside(r, p)) return DMFinderZoneCritical;    // (a place itself, or a folder above one)
        if (DMFinderInside(p, r)) return DMFinderZoneFree;
    }
    // an app's own Documents (Containers/Data/Application/<UUID>/Documents/...) and the apps' iCloud folders (Mobile Documents/<app>/Documents/...)
    NSArray *c = p.pathComponents;   // ("/", "var", "mobile", "Containers", "Data", "Application", <UUID>, "Documents", ...)
    if (c.count > 8 && [p hasPrefix:@"/var/mobile/Containers/Data/Application/"] && [c[7] isEqualToString:@"Documents"]) return DMFinderZoneFree;
    if (c.count > 7 && [p hasPrefix:@"/var/mobile/Library/Mobile Documents/"] && [c[6] isEqualToString:@"Documents"]) return DMFinderZoneFree;
    if (c.count <= 4) return DMFinderZoneCritical;   // (/var/x/y: /var/mobile/Library, /var/jb/usr, /var/containers/Bundle, ...)
    NSString *parent = p.stringByDeletingLastPathComponent;
    if ([parent isEqualToString:@"/var/mobile/Library"] || ([parent hasPrefix:@"/var/jb"] && c.count <= 5)) return DMFinderZoneCritical;
    if (DMFinderIsContainerDir(p) || DMFinderIsContainerDir(parent)) return DMFinderZoneCritical;   // (a container, or its Documents / Library / tmp)
    if ([p.pathExtension isEqualToString:@"app"] || [p containsString:@".app/"]) return DMFinderZoneCritical;
    return DMFinderZoneSystem;
}
// What an operation may do INTO a folder (a move, copy, paste, new copy there): free inside the user's places, else a system location.
static DMFinderZone DMFinderDestZone(NSString *dir) {
    NSString *d = DMFinderReal(dir);
    for (NSString *r in DMFinderFreeRoots()) if (DMFinderInside(d, r)) return DMFinderZoneFree;
    if (DMFinderDriveRoot(d)) return DMFinderZoneFree;   // (inside a connected drive, its own folder included)
    NSArray *c = d.pathComponents;
    if (c.count > 7 && [d hasPrefix:@"/var/mobile/Containers/Data/Application/"] && [c[7] isEqualToString:@"Documents"]) return DMFinderZoneFree;
    if (c.count > 6 && [d hasPrefix:@"/var/mobile/Library/Mobile Documents/"] && [c[6] isEqualToString:@"Documents"]) return DMFinderZoneFree;
    return DMFinderZoneSystem;
}
// iCloud Drive and On My iPad are File Provider storage: every write there goes through NSFileCoordinator, as the Files app's own do (a raw
// rename bypassed the sync daemon: iCloud saw a deletion on every device).
static BOOL DMFinderInICloud(NSString *p) { return DMFinderInside(DMFinderNorm(p), @"/var/mobile/Library/Mobile Documents"); }
static BOOL DMFinderCoordinated(NSString *p) {
    NSString *n = DMFinderNorm(p), *mine = DMFinderOnMyIPad();
    return DMFinderInICloud(n) || (mine && DMFinderInside(n, DMFinderNorm(mine)));
}
// (the item's own place, its folder resolved: an alias in the Trash is in the Trash -- it was Delete Immediately refused "not in the Trash" for a
//  link pointing outside, and Command-Delete moved it within the Trash; a folder path is the same either way)
// (a drive's Trash, <volume>/.Trashes/501, is Finder's Trash too: its items are shown in the Trash, deleted by Empty Trash / Delete Immediately)
static BOOL DMFinderInOwnTrash(NSString *p) { NSString *r = DMFinderRealItem(p); return DMFinderInside(r, kFinderTrash) || DMFinderDriveTrashOf(r) != nil; }
// Finder may change this item (move it away, rename it, trash it): in the user's places, not owned by root, its folder writable.
static BOOL DMFinderCanChange(NSString *path) {
#ifdef MSBD_M11_UNIT_TEST
    if (gMSBDTestFinderAlwaysWritable) return YES;
#endif
    if (!path.length) return NO;
    NSString *r = DMFinderRealItem(path);
    if (DMFinderItemZone(r) != DMFinderZoneFree) return NO;
    struct stat st; if (lstat(r.fileSystemRepresentation, &st) == 0 && st.st_uid == 0) return NO;
    return access(r.stringByDeletingLastPathComponent.fileSystemRepresentation, W_OK) == 0;
}
// Finder may write into this folder (a new folder, a paste, a drop, a duplicate, a move's target): in the user's places, not the Trash (only
// Move to Trash puts things there), not owned by root, writable.
static BOOL DMFinderCanWriteInto(NSString *dir) {
#ifdef MSBD_M11_UNIT_TEST
    if (gMSBDTestFinderAlwaysWritable) return YES;
#endif
    if (!dir.length || DMFinderDestZone(dir) != DMFinderZoneFree) return NO;
    NSString *r = DMFinderReal(dir);
    if (DMFinderInside(r, kFinderTrash) || DMFinderInside(r, [kFinderICloud stringByAppendingPathComponent:@".Trash"])) return NO;
    NSString *drive = DMFinderDriveRoot(r);   // (a drive's .Trashes, every user's: only Move to Trash puts things there)
    if (drive && DMFinderInside(r, [drive stringByAppendingPathComponent:@".Trashes"])) return NO;
    if (drive && [r isEqualToString:drive]) { NSDictionary *dv = DMFinderDriveInfo(drive); if (dv[@"ro"]) return ![dv[@"ro"] boolValue]; }
    struct stat st; if (lstat(r.fileSystemRepresentation, &st) == 0 && st.st_uid == 0) return NO;
    return access(r.fileSystemRepresentation, W_OK) == 0;
}
static unsigned long long DMFinderFreeSpace(NSString *dir) {
    NSDictionary *a = [[NSFileManager defaultManager] attributesOfFileSystemForPath:DMFinderReal(dir) error:nil];
    return a ? [a[NSFileSystemFreeSize] unsignedLongLongValue] : ULLONG_MAX;
}

// ---- items ----------------------------------------------------------------------------------------------------------------------------------
@implementation DMFinderItem
@end
// 1.9.0 WA5 (statusbar/MSBDWebAppDock.m; rules common/WebAppRecord.h): web apps in Finder under layout A -- the record's apps in Applications, the
// "Web App" kind (Get Info too), and an alias (never a bundle copy) when one is put on the desktop or into a folder.
__attribute__((visibility("hidden"))) NSString *MSBDWebAppIDAtPath(NSString *path, BOOL *alias);
__attribute__((visibility("hidden"))) NSArray<NSDictionary *> *MSBDWebAppRecordApps(void);
__attribute__((visibility("hidden"))) BOOL MSBDWebAppAliasFor(NSString *src, NSString **target, NSString **aliasName);
#include "../common/ArchiveRule.h"
static NSString *DMFinderKind(NSString *path, BOOL dir) {
    if (dir && [path.pathExtension isEqualToString:@"app"] && MSBDWebAppIDAtPath(path, NULL)) return @"Web App";   // (the app or its alias: it stands for the app)
    NSDictionary *la = [[NSFileManager defaultManager] attributesOfItemAtPath:path error:nil];
    if ([la[NSFileType] isEqual:NSFileTypeSymbolicLink]) return dir ? @"Alias (folder)" : @"Alias";
    if (dir) return [path.pathExtension isEqualToString:@"app"] ? @"Application" : @"Folder";
    const char *ak = MSBD_ARCHIVES_SHIPPED ? MSBDArchKind(path.lastPathComponent.UTF8String) : NULL; if (ak) return @(ak);
    UTType *t = [UTType typeWithFilenameExtension:path.pathExtension];
    return t.localizedDescription ?: (path.pathExtension.length ? [path.pathExtension.uppercaseString stringByAppendingString:@" file"] : @"Document");
}
// An iCloud placeholder's real name: ".Report.pdf.icloud" -> "Report.pdf" (nil: not a placeholder).
static NSString *DMFinderStubName(NSString *name) {
    if (name.length > 8 && [name hasPrefix:@"."] && [name hasSuffix:@".icloud"]) return [name substringWithRange:NSMakeRange(1, name.length - 8)];
    return nil;
}
static NSArray<DMFinderItem *> *DMFinderList(NSString *path, BOOL hidden, NSError **err) {
#ifdef MSBD_M11_UNIT_TEST
    if (gMSBDTestFinderListFn) return gMSBDTestFinderListFn(path, hidden, err);
#endif
    NSArray *keys = @[NSURLIsDirectoryKey, NSURLFileSizeKey, NSURLContentModificationDateKey, NSURLIsPackageKey, NSURLIsSymbolicLinkKey, NSURLCreationDateKey, NSURLAddedToDirectoryDateKey];
    path = DMFinderNorm(path);
    BOOL icloud = DMFinderInICloud(path);   // (iCloud Drive: the placeholders of files not downloaded are hidden files -- shown by their real names)
    NSDirectoryEnumerationOptions o = hidden || icloud ? 0 : NSDirectoryEnumerationSkipsHiddenFiles;
    // (a folder reached through a link -- the sidebar's Jailbreak place /var/jb is one, an alias folder another -- is listed at the place it points
    //  to: the listing does not follow a link as its last part ("Not a directory"), and those folders showed "The iPad doesn't let Finder open
    //  this folder". The items keep the path the window shows; every rule looks at their real place anyway.)
    struct stat lst; char rb[PATH_MAX]; NSString *real = path;   // (realpath itself: DMFinderReal spells the jailbreak's files /var/jb again)
    if (lstat(path.fileSystemRepresentation, &lst) == 0 && S_ISLNK(lst.st_mode) && realpath(path.fileSystemRepresentation, rb)) real = [NSString stringWithUTF8String:rb] ?: path;
    NSArray<NSURL *> *urls = [[NSFileManager defaultManager] contentsOfDirectoryAtURL:[NSURL fileURLWithPath:real] includingPropertiesForKeys:keys options:o error:err];
    if (!urls) return nil;
    NSString *rn = DMFinderReal(path);
    BOOL containers = [rn hasPrefix:@"/var/mobile/Containers/"] || [rn isEqualToString:@"/var/containers/Bundle/Application"];
    NSSet *hiddenApps = containers ? DMFinderHiddenApps() : nil;
    // (a drive's top folder: Windows' system folders are hidden files there, as a Mac's Finder shows the drive; dot files -- .Spotlight-V100,
    //  .Trashes, .fseventsd, "._" AppleDouble files -- are hidden files everywhere)
    BOOL driveTop = !hidden && [DMFinderDriveRoot(rn) isEqualToString:rn];
    BOOL inLiveFiles = DMFinderInside(rn, DMFinderNorm(kFinderLiveFiles)) && !DMFinderDriveRoot(rn);   // (a provider's folder: its drives' own folders in it)
    NSMutableArray *out = [NSMutableArray arrayWithCapacity:urls.count];
    for (NSURL *u in urls) {
        if (driveTop && [@[@"System Volume Information", @"$RECYCLE.BIN", @"$Recycle.Bin", @"RECYCLER"] containsObject:u.lastPathComponent]) continue;
        NSString *stubName = icloud ? DMFinderStubName(u.lastPathComponent) : nil;
        if (icloud && !hidden && !stubName && [u.lastPathComponent hasPrefix:@"."]) continue;
        if (containers && u.lastPathComponent.length == 36 && hiddenApps.count && [hiddenApps containsObject:DMFinderContainerInfo(DMFinderNorm(u.path))[1]]) continue;
        NSDictionary *v = [u resourceValuesForKeys:keys error:nil];
        DMFinderItem *it = [DMFinderItem new];
        it.path = DMFinderNorm([path stringByAppendingPathComponent:u.lastPathComponent]); it.name = u.lastPathComponent;
        if (stubName) {   // (the placeholder is a small plist: the file's size is in it)
            NSDictionary *pl = [NSDictionary dictionaryWithContentsOfFile:it.path];
            it.cloud = YES; it.stub = it.path; it.name = stubName; it.path = [path stringByAppendingPathComponent:stubName];
            it.size = [pl[@"NSURLFileSizeKey"] unsignedLongLongValue]; it.date = v[NSURLContentModificationDateKey];
            it.created = v[NSURLCreationDateKey]; it.added = v[NSURLAddedToDirectoryDateKey];
            it.kind = DMFinderKind(it.path, NO); it.display = it.name;
            [out addObject:it];
            continue;
        }
        it.dir = [v[NSURLIsDirectoryKey] boolValue];
        it.alias = [v[NSURLIsSymbolicLinkKey] boolValue];
        if (it.alias) { BOOL d = NO; if ([[NSFileManager defaultManager] fileExistsAtPath:u.path isDirectory:&d]) it.dir = d; }   // (follows the link)
        it.package = [v[NSURLIsPackageKey] boolValue];
        it.size = [v[NSURLFileSizeKey] unsignedLongLongValue];
        it.date = v[NSURLContentModificationDateKey];
        it.created = v[NSURLCreationDateKey]; it.added = v[NSURLAddedToDirectoryDateKey];
        it.kind = DMFinderKind(it.path, it.dir);
        it.display = it.name;
        if (containers && it.dir && it.name.length == 36) { NSString *n = DMFinderContainerName(it.path); if (n) it.display = n; }
        if (inLiveFiles && it.dir) { NSDictionary *dv = DMFinderDriveInfo(it.path); if (dv) it.display = dv[@"t"]; }   // (a drive's folder: the drive's name, 1.7.3)
        if (it.dir && it.name.length == 36 && [rn isEqualToString:@"/var/containers/Bundle/Application"]) {   // (Applications: the app itself, as on a Mac)
            // (the row IS the .app -- its path and name --, not the bundle container around it: a drag onto the desktop, a copy, Get Info act on
            //  the app. FinderApps.h; the name shown stays the app's own, as above. 1.7.6 item 2: the container's UUID folder came out on the desktop)
            NSString *app = DMFinderBundleApp(it.path);
            if (app) { it.path = DMFinderNorm(app); it.name = app.lastPathComponent; it.app = it.path; it.kind = @"Application"; it.package = YES; }
        }
        if (it.dir) it.locked = access(it.path.fileSystemRepresentation, R_OK | X_OK) != 0;
        [out addObject:it];
    }
    if ([rn isEqualToString:@"/var/containers/Bundle/Application"]) for (NSDictionary *e in MSBDWebAppRecordApps()) {   // (1.9.0 WA5: the web apps too, as on a Mac)
        NSString *p = [e[@"path"] isKindOfClass:[NSString class]] ? e[@"path"] : nil;
        struct stat st;
        if (!p || ![e[@"name"] isKindOfClass:[NSString class]] || lstat(p.fileSystemRepresentation, &st) != 0 || !S_ISDIR(st.st_mode)) continue;   // (a real folder in its one place only)
        NSDictionary *v = [[NSURL fileURLWithPath:p] resourceValuesForKeys:@[NSURLContentModificationDateKey, NSURLCreationDateKey, NSURLAddedToDirectoryDateKey] error:nil];
        DMFinderItem *it = [DMFinderItem new];
        it.path = p; it.name = p.lastPathComponent; it.app = p; it.display = e[@"name"]; it.kind = @"Web App";
        it.dir = YES; it.package = YES; it.date = v[NSURLContentModificationDateKey]; it.created = v[NSURLCreationDateKey]; it.added = v[NSURLAddedToDirectoryDateKey];
        [out addObject:it];
    }
    NSString *mine = DMFinderOnMyIPad();
    if (mine && [rn isEqualToString:DMFinderReal(mine)]) {   // (On My iPad: the apps' shared Documents folders too, as the Files app lists them)
        for (NSDictionary *f in DMFinderAppFolders()) {
            if ([f[@"e"] boolValue]) continue;
            NSDictionary *v = [[NSURL fileURLWithPath:f[@"p"]] resourceValuesForKeys:@[NSURLContentModificationDateKey, NSURLCreationDateKey, NSURLAddedToDirectoryDateKey] error:nil];
            DMFinderItem *it = [DMFinderItem new];
            it.path = f[@"p"]; it.name = it.path.lastPathComponent; it.display = f[@"t"]; it.appFolder = f[@"b"];
            it.dir = YES; it.kind = @"Folder"; it.date = v[NSURLContentModificationDateKey];
            it.created = v[NSURLCreationDateKey]; it.added = v[NSURLAddedToDirectoryDateKey];
            it.locked = access(it.path.fileSystemRepresentation, R_OK | X_OK) != 0;
            [out addObject:it];
        }
    }
    if ([path isEqualToString:kFinderTrash])   // (the Trash shows the connected drives' Trashes too, as a Mac's does; each item keeps its place on the drive)
        for (NSString *t in DMFinderDriveTrashes()) { if (!DMFinderDriveTrashIsSound(t)) continue; NSArray *more = DMFinderList(t, hidden, NULL); if (more) [out addObjectsFromArray:more]; }
    // (by name, as Finder always listed: the window sorts it again by its folder's choice, DMFinderSorted -- with the place each item had in the
    //  folder's own listing (Sort By None) and its place by name kept on it, so that sort never compares names again)
    for (NSUInteger i = 0; i < out.count; i++) ((DMFinderItem *)out[i]).order = (NSInteger)i;
    [out sortUsingComparator:^NSComparisonResult(DMFinderItem *a, DMFinderItem *b) { return [a.display localizedStandardCompare:b.display]; }];
    for (NSUInteger i = 0; i < out.count; i++) ((DMFinderItem *)out[i]).nameRank = (NSInteger)i;
    return out;
}
// One item from its path, as a listing makes it (a drag that starts outside a Finder window: the Dock's Downloads stack), or nil when it is gone.
static DMFinderItem *DMFinderItemFor(NSString *path) {
#ifdef MSBD_M11_UNIT_TEST
    if (gMSBDTestFinderItemForFn) return gMSBDTestFinderItemForFn(path);
#endif
    path = DMFinderNorm(path);
    struct stat lst; if (!path.length || lstat(path.fileSystemRepresentation, &lst) != 0) return nil;
    NSURL *u = [NSURL fileURLWithPath:path];
    NSDictionary *v = [u resourceValuesForKeys:@[NSURLIsDirectoryKey, NSURLFileSizeKey, NSURLContentModificationDateKey, NSURLIsPackageKey] error:nil];
    DMFinderItem *it = [DMFinderItem new];
    it.path = path; it.name = path.lastPathComponent; it.display = it.name;
    it.alias = S_ISLNK(lst.st_mode);
    BOOL d = NO; it.dir = [[NSFileManager defaultManager] fileExistsAtPath:path isDirectory:&d] && d;   // (follows a link, as the listing does)
    it.package = [v[NSURLIsPackageKey] boolValue];
    it.size = [v[NSURLFileSizeKey] unsignedLongLongValue];
    it.date = v[NSURLContentModificationDateKey];
    it.kind = DMFinderKind(path, it.dir);
    if (it.dir) it.locked = access(path.fileSystemRepresentation, R_OK | X_OK) != 0;
    NSDictionary *drive = it.dir ? DMFinderDriveInfo(path) : nil;   // (a drive's own folder -- dragged from the sidebar: the drive's name, 1.7.3)
    if (drive) it.display = drive[@"t"];
    return it;
}
static UIImage *DMFinderIcon(DMFinderItem *it, CGFloat side);
static NSUInteger gFinderAppIconGen;   // (+1 when an icon theme engine refreshed its pictures, DesktopCorner.h: apps' icons are asked again)
static UIImage *DMFinderAppIcon(DMFinderItem *it, CGFloat side) {
    if (!it.app) return nil;
    DMFinderItem *a = [DMFinderItem new]; a.path = it.app; a.name = it.app.lastPathComponent; a.dir = YES;
    return DMFinderIcon(a, side);
}
// A folder's picture: the macOS folder of the desktop's folders (MacFolder.h DMDesktopDrawFolder), at the icon's side and the screen's scale (the
// renderer's own format, as the desktop's -dm_folderImage: the same pixels), made once per side -- the list and the icons ask for it for every row
// and icon they lay out. (iPadOS's folder.fill before: its tab is cut off from the front by a clear line across the top, KT 14 Nov.)
static UIImage *DMFinderFolderPicture(CGFloat side) {
    static NSCache *pictures; static dispatch_once_t once;
    dispatch_once(&once, ^{ pictures = [NSCache new]; });
    UIImage *hit = [pictures objectForKey:@(side)]; if (hit) return hit;
    UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(side, side)];
    UIImage *made = [r imageWithActions:^(UIGraphicsImageRendererContext *ctx) { DMDesktopDrawFolder(ctx.CGContext, side); }];
    if (made) [pictures setObject:made forKey:@(side)];
    DMLog([NSString stringWithFormat:@"[finder] folder picture made: %.1f pt at %.0fx, the desktop's macOS folder", side, made.scale]);
    return made;
}
// A connected drive's picture kind: removable media or an external disk (DriveStyle.h), by its mount point.
static int DMFinderDriveKind(NSString *mountPoint) {
    NSDictionary *d = mountPoint.length ? DMFinderDriveInfo(mountPoint) : nil;
    return MSBDDriveKindFor(0, d[@"rem"] ? [d[@"rem"] intValue] : -1);
}
static UIImage *DMFinderIcon(DMFinderItem *it, CGFloat side) {
    if ([it.name isEqualToString:@MSBD_VOL_KEY_IPAD]) return DMDrivePicture(MSBD_DRIVE_KIND_INTERNAL, side);
    if (MSBDVolIsExternalKey(it.name.UTF8String)) return DMDrivePicture(DMFinderDriveKind(it.path), side);
    if (it.app) { UIImage *ai = DMFinderAppIcon(it, side); if (ai) return ai; }
    UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:side * 0.8 weight:UIImageSymbolWeightRegular];
    if (it.appFolder.length && !it.locked) {   // (an app's folder in On My iPad: the folder with the app's icon on its front, as the Files app draws it; made once per app and size)
        static NSCache *appFolderIcons; if (!appFolderIcons) appFolderIcons = [NSCache new];
        NSString *ck = [NSString stringWithFormat:@"%@|%.0f|%lu", it.appFolder, side, (unsigned long)gFinderAppIconGen];   // (and again after a theme's refresh)
        UIImage *hit = [appFolderIcons objectForKey:ck]; if (hit) return hit;
        UIImage *folder = DMFinderFolderPicture(side);
        UIImage *app = MSBDAppIconImage(it.appFolder, side * 92.0 / 256.0, [UIScreen mainScreen].scale);   // (drawn 92 of the folder's 256 wide, below)
        if (folder && app) {
            UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:folder.size];
            UIImage *both = [r imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
                [folder drawAtPoint:CGPointZero];
                // (centred on the folder's front -- 26..235 x 68..213.5 of MacFolder.h's 256 grid --, 92 of 256 wide: clear of its edges and folds)
                CGFloat k = folder.size.width / 256.0, a = 92.0 * k;
                CGRect box = CGRectMake(130.5 * k - a / 2.0, 140.75 * k - a / 2.0, a, a);
                [[UIBezierPath bezierPathWithRoundedRect:box cornerRadius:a * 0.225] addClip];
                [app drawInRect:box];
            }];
            [appFolderIcons setObject:both forKey:ck];
            return both;
        }
    }
    NSString *own = it.alias ? DMFinderReal(it.path) : it.path;   // (an alias shows its original's icon, as on a Mac: "a.txt alias" has no ending of its own)
    BOOL isApp = [own.lastPathComponent hasSuffix:@".app"];
    if (it.dir && !isApp) {   // (a folder: the macOS folder, as on the desktop; one Finder can't open: the lock)
        if (!it.locked) return DMFinderFolderPicture(side);
        return [[UIImage systemImageNamed:@"lock.fill" withConfiguration:cfg] imageWithTintColor:[UIColor systemGrayColor] renderingMode:UIImageRenderingModeAlwaysOriginal];
    }
    if (isApp) {   // an app: its own icon (read once per app and size: the Applications folder asked for each row, every scroll)
        static NSCache *appIcons; if (!appIcons) appIcons = [NSCache new];
        NSString *ck = [NSString stringWithFormat:@"%@|%.0f|%lu", own, side, (unsigned long)gFinderAppIconGen];   // (and again after a theme's refresh)
        UIImage *cached = [appIcons objectForKey:ck]; if (cached) return cached;
        NSDictionary *info = [NSDictionary dictionaryWithContentsOfFile:[own stringByAppendingPathComponent:@"Info.plist"]];
        NSString *bid = info[@"CFBundleIdentifier"];
        if (bid) { UIImage *i = MSBDAppIconImage(bid, side, [UIScreen mainScreen].scale); if (i) { [appIcons setObject:i forKey:ck]; return i; } }   // (the list's 18 pt rows: the small size)
    }
    // (a file type's icon: the same for every file with that extension, made once per size -- a big folder asked for it per row)
    static NSCache *typeIcons; if (!typeIcons) typeIcons = [NSCache new];
    NSString *key = [NSString stringWithFormat:@"%@|%.0f", own.pathExtension.lowercaseString, side];
    UIImage *hit = [typeIcons objectForKey:key]; if (hit) return hit;
    UIDocumentInteractionController *dic = [UIDocumentInteractionController interactionControllerWithURL:[NSURL fileURLWithPath:own]];
    UIImage *best = nil;
    for (UIImage *i in dic.icons) if (!best || fabs(i.size.width - side) < fabs(best.size.width - side)) best = i;
    best = best ?: [UIImage systemImageNamed:@"doc" withConfiguration:cfg];
    if (best) [typeIcons setObject:best forKey:key];
    return best;
}
static NSCache *gFinderThumbs;
static BOOL DMFinderThumbable(DMFinderItem *it) {
    if (it.dir || it.cloud || it.size > 80 * 1024 * 1024) return NO;
    UTType *t = [UTType typeWithFilenameExtension:it.path.pathExtension];
    return [t conformsToType:UTTypeImage] || [t conformsToType:UTTypePDF];
}
static NSString *DMFinderThumbKey(DMFinderItem *it, CGFloat side) { return [NSString stringWithFormat:@"%@|%.0f|%.0f", it.path, it.date.timeIntervalSince1970, side]; }
// Thumbnails are made two at a time (a folder of big photos scrolled fast started dozens of decodes at once: threads and memory), and a row that
// scrolls away before its turn cancels its thumbnail (DMFinderThumbCancel, from the list's "did end displaying").
static NSOperationQueue *DMFinderThumbQueue(void) {
    static NSOperationQueue *q; static dispatch_once_t once;
    dispatch_once(&once, ^{ q = [NSOperationQueue new]; q.maxConcurrentOperationCount = 2; q.qualityOfService = NSQualityOfServiceUtility; q.name = @"com.besiktasliseba.finder.thumbs"; });
    return q;
}
static NSMutableDictionary<NSString *, NSOperation *> *gFinderThumbOps;   // (main thread only)
// The thumbnail if it is made already; otherwise it is made in the background and `done` runs on the main queue once it is there.
static UIImage *DMFinderThumb(DMFinderItem *it, CGFloat side, void (^done)(void)) {
#ifdef MSBD_M11_UNIT_TEST
    if (gMSBDTestFinderThumbFn) return gMSBDTestFinderThumbFn(it, side, done);
#endif
    if (!DMFinderThumbable(it)) return nil;
    if (!gFinderThumbs) { gFinderThumbs = [NSCache new]; gFinderThumbs.countLimit = 400; }
    if (!gFinderThumbOps) gFinderThumbOps = [NSMutableDictionary dictionary];
    NSString *key = DMFinderThumbKey(it, side);
    id hit = [gFinderThumbs objectForKey:key];
    if ([hit isKindOfClass:[UIImage class]]) return hit;
    if (hit || gFinderThumbOps[key]) return nil;   // (being made, or could not be made)
    NSString *path = it.path; CGFloat px = side * [UIScreen mainScreen].scale, scale = [UIScreen mainScreen].scale;
    NSBlockOperation *op = [NSBlockOperation new];
    __weak NSBlockOperation *wop = op;
    [op addExecutionBlock:^{
        if (wop.isCancelled) return;
        UIImage *img = nil;
        if ([[UTType typeWithFilenameExtension:path.pathExtension] conformsToType:UTTypePDF]) {
            id doc = [[DMFinderClass(@"PDFDocument") alloc] initWithURL:[NSURL fileURLWithPath:path]];
            id pg = [doc pageCount] ? [doc pageAtIndex:0] : nil;
            img = pg ? [pg thumbnailOfSize:CGSizeMake(px, px) forBox:kPDFDisplayBoxCropBox] : nil;
        } else {
            CGImageSourceRef src = CGImageSourceCreateWithURL((__bridge CFURLRef)[NSURL fileURLWithPath:path], (__bridge CFDictionaryRef)@{(id)kCGImageSourceShouldCache: @NO});
            CGImageRef cg = src ? CGImageSourceCreateThumbnailAtIndex(src, 0, (__bridge CFDictionaryRef)@{(id)kCGImageSourceCreateThumbnailFromImageAlways: @YES, (id)kCGImageSourceThumbnailMaxPixelSize: @(px), (id)kCGImageSourceCreateThumbnailWithTransform: @YES}) : NULL;
            if (cg) { img = [UIImage imageWithCGImage:cg scale:scale orientation:UIImageOrientationUp]; CGImageRelease(cg); }
            if (src) CFRelease(src);
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            [gFinderThumbOps removeObjectForKey:key];
            if (img) { [gFinderThumbs setObject:img forKey:key]; if (done) done(); }
            else [gFinderThumbs setObject:[NSNull null] forKey:key];   // (could not be made: not asked again)
        });
    }];
    gFinderThumbOps[key] = op;
    [DMFinderThumbQueue() addOperation:op];
    return nil;
}
static void DMFinderThumbCancel(DMFinderItem *it, CGFloat side) {
    if (!it || !gFinderThumbOps) return;
    NSString *key = DMFinderThumbKey(it, side);
    NSOperation *op = gFinderThumbOps[key];
    if (op && !op.isExecuting) { [op cancel]; [gFinderThumbOps removeObjectForKey:key]; }
}
// A picture with an alias's arrow in its corner (an item that is a link).
static UIImage *DMFinderAliasArrow(UIImage *base) {
    if (!base) return nil;
    UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:base.size];
    return [r imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        [base drawAtPoint:CGPointZero];
        CGFloat a = base.size.width * 0.38;
        UIImage *arrow = [[UIImage systemImageNamed:@"arrow.up.forward.square.fill"] imageWithTintColor:[UIColor blackColor] renderingMode:UIImageRenderingModeAlwaysOriginal];
        [[UIColor whiteColor] setFill]; [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(1, base.size.height - a - 1, a, a) cornerRadius:a * 0.2] fill];
        [arrow drawInRect:CGRectMake(1, base.size.height - a - 1, a, a)];
    }];
}
static UIImage *DMFinderIconWithAlias(DMFinderItem *it, CGFloat side) {
    UIImage *base = DMFinderIcon(it, side);
    return it.alias ? DMFinderAliasArrow(base) : base;
}
// The list's columns for its width, like a Mac's list view keeping Name and dropping the others that no longer fit: x of Date, Size, Kind
// (a negative x: that column is hidden) and the Name column's width.
typedef struct { CGFloat date, size, kind, nameW; } DMFinderCols;
static DMFinderCols DMFinderColumns(CGFloat w) {
    DMFinderCols c = { -1, -1, -1, w - 52.0 };
    CGFloat right = w - 4.0;
    if (w >= 300) { c.kind = right - 86.0; right = c.kind; }
    if (w >= 360) { c.size = right - 64.0; right = c.size; }
    if (w >= 460) { c.date = right - 176.0; right = c.date; }
    c.nameW = right - 44.0 - 6.0;
    return c;
}
// ---- folder sizes (1.8.4.2 item 1) ------------------------------------------------------------------------------------------------------------
// A folder's size in the list's Size column and in Get Info, as a Mac's Finder with Calculate all sizes: "--" until it is worked out, then the
// size (Get Info: "Calculating…" meanwhile). The rules and the walk are common/FolderSize.h (Mac-tested, tools/test-foldersize.sh): no links
// followed, the folder's own volume only, a cap of entries and seconds. Here the scheduling, all of it on the main thread except the walk:
//  - one folder at a time, on a queue of its own, at utility priority (the root, /var/jb or a slow drive never hold SpringBoard or each other
//    for longer than the cap); the rows the list shows ask (a row scrolled away before its turn is dropped from the line), Get Info goes first;
//  - kept per folder with the folder's date (gFinderSizes); every listing of a window checks its rows' kept sizes again with one stat each, on the
//    queue, and walks only a folder whose date changed (or whose size is older than kMSBDFolderSizeMaxAge);
//  - a window's folders are dropped from the line, and its walk under way stopped, when it closes or shows another folder (DMFinderSizeCancel).
// The icon view shows no sizes, as on a Mac (only the list asks).
static NSMutableDictionary<NSString *, NSDictionary *> *gFinderSizes;   // folder -> {b: bytes, s: MSBD_FS_*, d: its date (stat), at: when}
static const void *kFinderCellSizePathKey = &kFinderCellSizePathKey;   // (a list row's folder, as it was given to the cell: a row's number means another folder after a re-sort)
static NSMutableSet<NSString *> *gFinderSizeLineKeys;   // (one "window|folder" per entry of the line: a big folder sorted by size asks thousands of times)
static NSMutableArray<NSDictionary *> *gFinderSizeLine;   // waiting: {p: folder, o: the window that asked (identity only), i: from Get Info}
static NSString *gFinderSizeWalking; static const void *gFinderSizeWalkingOwner;
static volatile int gFinderSizeStop;   // (the walk under way stops at its next entry)
static NSString *DMFinderSizeText(DMFinderItem *it, BOOL info) {
    if (!it.dir) return [NSByteCountFormatter stringFromByteCount:(long long)it.size countStyle:NSByteCountFormatterCountStyleFile];
    NSDictionary *kept = it.path ? gFinderSizes[it.path] : nil;
    int show = MSBDFolderSizeShow(MSBDFolderSizeWanted(it.dir, it.alias, it.locked, it.cloud), kept ? [kept[@"s"] intValue] : MSBD_FS_NONE, info);
    if (show == MSBD_FS_SHOW_BYTES) return [NSByteCountFormatter stringFromByteCount:[kept[@"b"] longLongValue] countStyle:NSByteCountFormatterCountStyleFile];
    return show == MSBD_FS_SHOW_CALCULATING ? @"Calculating…" : @"--";
}
static NSString *DMFinderSize(DMFinderItem *it) { return DMFinderSizeText(it, NO); }
static void DMFinderSizeDone(NSString *path, int state, const void *owner);   // (the Finder windows show it: below, after DMFinderWindow)
static NSSet<NSString *> *DMFinderShownFolders(void);   // (every path an open Finder window lists: below, after DMFinderWindow)
// Past the limit the oldest sizes go, never one a window lists: a window sorted by size reads all of its folders' (common/FolderSize.h).
static void DMFinderSizesMakeRoom(void) {
    static long trimAt = MSBD_FS_KEPT_LIMIT;
    if ((long)gFinderSizes.count <= trimAt) return;
    NSSet<NSString *> *shown = DMFinderShownFolders();
    NSMutableArray<NSString *> *removable = [NSMutableArray array];
    for (NSString *p in gFinderSizes) if (![shown containsObject:p]) [removable addObject:p];
    NSDictionary *sizes = gFinderSizes;
    [removable sortUsingComparator:^NSComparisonResult(NSString *a, NSString *b) { return [sizes[a][@"at"] compare:sizes[b][@"at"]]; }];
    long drop = MSBDFolderSizeEvictCount((long)gFinderSizes.count, (long)removable.count);
    [gFinderSizes removeObjectsForKeys:[removable subarrayWithRange:NSMakeRange(0, (NSUInteger)drop)]];
    trimAt = MSBDFolderSizeNextTrim((long)gFinderSizes.count);
}
static NSString *DMFinderSizeLineKey(NSDictionary *ask) { return [NSString stringWithFormat:@"%p|%@", [ask[@"o"] pointerValue], ask[@"p"]]; }
static void DMFinderSizeNext(void) {
    if (gFinderSizeWalking || !gFinderSizeLine.count) return;
    static dispatch_queue_t q; if (!q) q = dispatch_queue_create("com.besiktasliseba.finder.foldersizes", dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_UTILITY, 0));
    NSDictionary *next = gFinderSizeLine.firstObject; [gFinderSizeLine removeObjectAtIndex:0]; [gFinderSizeLineKeys removeObject:DMFinderSizeLineKey(next)];
    NSString *path = next[@"p"];
    gFinderSizeWalking = path; gFinderSizeWalkingOwner = [next[@"o"] pointerValue]; gFinderSizeStop = 0;
    NSDictionary *kept = gFinderSizes[path];
    dispatch_async(q, ^{
        struct stat st; BOOL there = lstat(path.fileSystemRepresentation, &st) == 0 && S_ISDIR(st.st_mode);
        double date = there ? (double)st.st_mtimespec.tv_sec + (double)st.st_mtimespec.tv_nsec / 1e9 : 0, now = CFAbsoluteTimeGetCurrent();
        NSDictionary *got = kept;
        if (!there) got = @{@"b": @0, @"s": @(MSBD_FS_UNREADABLE), @"d": @0, @"at": @(now)};
        else if (!MSBDFolderSizeFresh(kept != nil, [kept[@"d"] doubleValue], date, [kept[@"at"] doubleValue], now, kMSBDFolderSizeMaxAge)) {
            MSBDFolderSizeResult r = MSBDFolderSizeWalk(path.fileSystemRepresentation, 0, 0, &gFinderSizeStop);
            got = @{@"b": @(r.bytes), @"s": @(r.state), @"d": @(date), @"at": @(now), @"n": @(r.entries), @"t": @(CFAbsoluteTimeGetCurrent() - now)};
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            const void *owner = gFinderSizeWalkingOwner;
            gFinderSizeWalking = nil; gFinderSizeWalkingOwner = NULL;
            int state = [got[@"s"] intValue];
            if (state == MSBD_FS_CAPPED && got != kept) DMLog([NSString stringWithFormat:@"[finder] folder size: capped after %@ entries (%.1f s), shown as Calculating", got[@"n"], [got[@"t"] doubleValue]]);
            if (state != MSBD_FS_CANCELLED && got != kept) {
                if (!gFinderSizes) gFinderSizes = [NSMutableDictionary dictionary];
                gFinderSizes[path] = got;
                DMFinderSizesMakeRoom();
            }
            DMFinderSizeDone(path, state, owner);
            DMFinderSizeNext();
        });
    });
}
// A folder's size wanted (main thread): by a list row (info NO) or Get Info (info YES, first in line). Once per folder in the line.
static void DMFinderSizeAsk(NSString *path, id owner, BOOL info) {
    if (!path.length) return;
    DM_FEATURE_MARK("finder-folder-sizes");
    if (!gFinderSizeLine) { gFinderSizeLine = [NSMutableArray array]; gFinderSizeLineKeys = [NSMutableSet set]; }
    if ([gFinderSizeWalking isEqualToString:path] && !gFinderSizeStop) return;   // (a walk being stopped: asked again, it comes after it)
    NSDictionary *ask = @{@"p": path, @"o": [NSValue valueWithPointer:(__bridge const void *)owner], @"i": @(info)};
    // (once per folder and window: another window's ask may leave the line -- its row scrolled away -- and this one must stay; a second walk of
    //  the same folder is one stat, the first one's size being kept)
    NSString *key = DMFinderSizeLineKey(ask);
    if ([gFinderSizeLineKeys containsObject:key]) for (NSUInteger k = 0; k < gFinderSizeLine.count; k++) if ([gFinderSizeLine[k][@"p"] isEqualToString:path] && [gFinderSizeLine[k][@"o"] pointerValue] == (__bridge const void *)owner) {
        if (!info) return;
        [gFinderSizeLine removeObjectAtIndex:k]; break;   // (Get Info asks for one already in line: it goes first now)
    }
    [gFinderSizeLineKeys addObject:key];
    if (info) [gFinderSizeLine insertObject:ask atIndex:0]; else [gFinderSizeLine addObject:ask];
    DMFinderSizeNext();
}
// A window's asks dropped: all of them (path nil: it closes or shows another folder -- its walk under way stops too), or a row's that scrolled
// away (Get Info's stay).
// Sorting by size left: the rest of the window's folders leave the line (Get Info's stay, a walk under way stops and its row or sheet asks again).
static void DMFinderSizeCancelRows(id owner) {
    const void *o = (__bridge const void *)owner;
    NSIndexSet *drop = [gFinderSizeLine indexesOfObjectsPassingTest:^BOOL(NSDictionary *a, NSUInteger i, BOOL *stop) { return [a[@"o"] pointerValue] == o && ![a[@"i"] boolValue]; }];
    if (drop.count) { for (NSDictionary *a in [gFinderSizeLine objectsAtIndexes:drop]) [gFinderSizeLineKeys removeObject:DMFinderSizeLineKey(a)]; [gFinderSizeLine removeObjectsAtIndexes:drop]; }
    if (gFinderSizeWalking && gFinderSizeWalkingOwner == o) gFinderSizeStop = 1;
}
static void DMFinderSizeCancel(id owner, NSString *path) {
    const void *o = (__bridge const void *)owner;
    NSIndexSet *drop = [gFinderSizeLine indexesOfObjectsPassingTest:^BOOL(NSDictionary *a, NSUInteger i, BOOL *stop) {
        return [a[@"o"] pointerValue] == o && (path ? ([a[@"p"] isEqualToString:path] && ![a[@"i"] boolValue]) : YES);
    }];
    if (drop.count) { for (NSDictionary *a in [gFinderSizeLine objectsAtIndexes:drop]) [gFinderSizeLineKeys removeObject:DMFinderSizeLineKey(a)]; [gFinderSizeLine removeObjectsAtIndexes:drop]; }
    if (!path && gFinderSizeWalking && gFinderSizeWalkingOwner == o) gFinderSizeStop = 1;
}
// ---- sorting (1.8.4.2 item 4) ----------------------------------------------------------------------------------------------------------------
// As a Mac's Finder: a list column's header sorts by it (again: the other way round, a chevron in it); View > Sort By (the menu bar's View menu,
// and the window's own menu on empty space) for the icons too. The rules: common/FinderSort.h (Mac-tested, tools/test-findersort.sh). The choice
// is kept per folder, as Finder's view options are (com.besiktasliseba.macstatusbar finderSortViews: folder -> {s: "modified-", t: when}; Name A
// to Z, the default, is not stored), and Keep Folders on Top is Finder's setting (Settings > Finder, finderFoldersOnTop, off as on a Mac).
// Sorting by size uses the folder sizes (above): every folder of the window is worked out, and the order follows as they come in.
static NSMutableDictionary<NSString *, NSDictionary *> *gFinderSortViews;
static BOOL gFinderFoldersOnTop, gFinderSortRead;
static void DMFinderSortReadPrefs(void) {
    CFPreferencesAppSynchronize(MSB_DOMAIN);
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("finderFoldersOnTop"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    gFinderFoldersOnTop = v && ((CFGetTypeID(v) == CFBooleanGetTypeID() && CFBooleanGetValue(v)) || (CFGetTypeID(v) == CFNumberGetTypeID() && [(__bridge NSNumber *)v boolValue]));
    if (v) CFRelease(v);
    if (!gFinderSortRead) {   // (the folders' choices: read once -- only this SpringBoard writes them)
        CFPropertyListRef s = CFPreferencesCopyValue(CFSTR("finderSortViews"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        NSDictionary *d = (__bridge_transfer id)s;
        gFinderSortViews = [d isKindOfClass:[NSDictionary class]] ? [d mutableCopy] : [NSMutableDictionary dictionary];
    }
    gFinderSortRead = YES;
}
static MSBDSortChoice DMFinderSortFor(NSString *folder) {
    if (!gFinderSortRead) DMFinderSortReadPrefs();
    NSDictionary *e = folder.length ? gFinderSortViews[folder] : nil;
    NSString *s = [e isKindOfClass:[NSDictionary class]] && [e[@"s"] isKindOfClass:[NSString class]] ? e[@"s"] : nil;
    return MSBDSortRead(s.UTF8String);
}
static void DMFinderSortKeep(NSString *folder, MSBDSortChoice c) {
    if (!folder.length) return;
    if (!gFinderSortRead) DMFinderSortReadPrefs();
    char buf[32];
    if (MSBDSortIsDefault(c) || !MSBDSortStore(c, buf, sizeof buf)) [gFinderSortViews removeObjectForKey:folder];
    else gFinderSortViews[folder] = @{@"s": [NSString stringWithUTF8String:buf] ?: @"name", @"t": @(CFAbsoluteTimeGetCurrent())};
    if (gFinderSortViews.count > 400) {   // (the 100 folders sorted longest ago forget it)
        NSArray *old = [gFinderSortViews keysSortedByValueUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) { return [a[@"t"] compare:b[@"t"]]; }];
        [gFinderSortViews removeObjectsForKeys:[old subarrayWithRange:NSMakeRange(0, 100)]];
    }
    CFPreferencesSetValue(CFSTR("finderSortViews"), gFinderSortViews.count ? (__bridge CFPropertyListRef)[gFinderSortViews copy] : NULL, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
}
// A folder's size as Size sorts it: known only once worked out (a file's is its own).
static BOOL DMFinderSortSize(DMFinderItem *it, unsigned long long *bytes) {
    if (!it.dir) { *bytes = it.size; return YES; }
    NSDictionary *kept = it.path ? gFinderSizes[it.path] : nil;
    if (!kept || !MSBDFolderSizeWanted(it.dir, it.alias, it.locked, it.cloud) || [kept[@"s"] intValue] != MSBD_FS_DONE) return NO;
    *bytes = [kept[@"b"] unsignedLongLongValue];
    return YES;
}
// The items in the order a choice gives (main thread: names come ranked from the listing, kinds are ranked here -- a few dozen at most).
static NSArray<DMFinderItem *> *DMFinderSorted(NSArray<DMFinderItem *> *items, MSBDSortChoice c) {
#ifdef MSBD_M11_UNIT_TEST
    if (gMSBDTestIdentitySort) return items ?: @[];
#endif
    if (!gFinderSortRead) DMFinderSortReadPrefs();
    long n = (long)items.count;
    if (n < 2) return items ?: @[];
    NSArray *kinds = [[[NSSet setWithArray:[items valueForKey:@"kind"]] allObjects] sortedArrayUsingComparator:^NSComparisonResult(id a, id b) {
        return [a isKindOfClass:[NSString class]] && [b isKindOfClass:[NSString class]] ? [(NSString *)a localizedStandardCompare:b] : NSOrderedSame;
    }];
    NSMutableDictionary *kindRank = [NSMutableDictionary dictionary];
    for (NSUInteger k = 0; k < kinds.count; k++) kindRank[kinds[k]] = @(k);
    MSBDSortItem *s = (MSBDSortItem *)calloc((size_t)n, sizeof(MSBDSortItem));
    long *order = (long *)malloc((size_t)n * sizeof(long));
    if (!s || !order) { free(s); free(order); return items; }
    for (long i = 0; i < n; i++) {
        DMFinderItem *it = items[(NSUInteger)i];
        s[i].index = (long)it.order; s[i].nameRank = (long)it.nameRank;
        s[i].kindRank = it.kind ? [kindRank[it.kind] longValue] : -1;
        s[i].folder = it.dir && !it.package;
        s[i].hasModified = it.date != nil; s[i].modified = it.date.timeIntervalSinceReferenceDate;
        s[i].hasCreated = it.created != nil; s[i].created = it.created.timeIntervalSinceReferenceDate;
        s[i].hasAdded = it.added != nil; s[i].added = it.added.timeIntervalSinceReferenceDate;
        unsigned long long b = 0; s[i].hasSize = DMFinderSortSize(it, &b); s[i].size = b;
    }
    NSMutableArray *out = [NSMutableArray arrayWithCapacity:(NSUInteger)n];
    if (MSBDSortOrder(s, n, c, gFinderFoldersOnTop, order)) for (long i = 0; i < n; i++) [out addObject:items[(NSUInteger)order[i]]];
    else [out addObjectsFromArray:items];
    free(s); free(order);
    return out;
}
static void DMFinderSortChanged(void);   // (Keep Folders on Top changed in Settings: every Finder window sorts again -- after DMFinderWindow)
static NSString *DMFinderDate(NSDate *d) {
    static NSDateFormatter *f; if (!f) { f = [NSDateFormatter new]; f.dateStyle = NSDateFormatterMediumStyle; f.timeStyle = NSDateFormatterShortStyle; f.doesRelativeDateFormatting = YES; }
    return d ? [f stringFromDate:d] : @"--";
}
// Taken, also by a link that points nowhere (fileExistsAtPath follows links: a dangling link's name looked free and the move then failed).
static BOOL DMFinderTaken(NSString *p) { struct stat st; return lstat(p.fileSystemRepresentation, &st) == 0; }
// A name split the Mac way for "name copy.ext": a folder keeps its dots ("Photos.2024" -> "Photos.2024 2"; packages like .app split);
// double extensions stay whole ("archive.tar.gz" -> "archive copy.tar.gz").
static void DMFinderSplitName(NSString *name, BOOL dir, NSString **base, NSString **ext) {
    static NSSet *packages, *inner;
    if (!packages) { packages = [NSSet setWithArray:@[@"app", @"appex", @"bundle", @"framework", @"plugin", @"pages", @"numbers", @"key", @"rtfd", @"playground"]];
                     inner = [NSSet setWithArray:@[@"tar"]]; }
    NSString *e = name.pathExtension.lowercaseString;
    if (!e.length || ([name hasPrefix:@"."] && [name rangeOfString:@"." options:0 range:NSMakeRange(1, name.length - 1)].location == NSNotFound) || (dir && ![packages containsObject:e])) { *base = name; *ext = @""; return; }
    NSString *b = name.stringByDeletingPathExtension, *x = name.pathExtension;
    if ([inner containsObject:b.pathExtension.lowercaseString] && b.stringByDeletingPathExtension.length) { x = [b.pathExtension stringByAppendingPathExtension:x]; b = b.stringByDeletingPathExtension; }
    *base = b; *ext = x;
}
// a free name next to the original: "name copy.ext", "name copy 2.ext"; "name 2" for the Trash
static NSString *DMFinderFreeName(NSString *dir, NSString *name, NSString *suffix) {
    struct stat st; BOOL isDir = lstat([dir stringByAppendingPathComponent:name].fileSystemRepresentation, &st) == 0 && S_ISDIR(st.st_mode);
    NSString *base = nil, *ext = nil; DMFinderSplitName(name, isDir, &base, &ext);
    NSString *try = name; int n = 1;
    while (DMFinderTaken([dir stringByAppendingPathComponent:try])) {
        NSString *b = n == 1 && suffix.length ? [base stringByAppendingFormat:@" %@", suffix] : [base stringByAppendingFormat:@" %@%d", suffix.length ? [suffix stringByAppendingString:@" "] : @"", n + (suffix.length ? 0 : 1)];
        if (n > 999) b = [base stringByAppendingFormat:@" %@", [NSUUID UUID].UUIDString];   // (never a taken name)
        try = ext.length ? [b stringByAppendingFormat:@".%@", ext] : b; n++;
    }
    return [dir stringByAppendingPathComponent:try];
}


// ---- Quick Look: our own window ------------------------------------------------------------------------------------------------------------
// Apple's QLPreviewController shows its content from another process (QuickLookUIService); inside SpringBoard's windows the touches for it went
// nowhere (a tap on its Done button reached no window at all), so it could not even be closed. Our own Quick Look is a native window, like a
// Mac's Quick Look window, that shows what a Finder needs in-process: pictures, text (plists -- binary ones too --, JSON, logs, scripts, code),
// PDFs (PDFKit), audio and video (AVKit). Anything else shows its icon, kind and size, with Share.
// 1.8.4.2 (item 2): what ours doesn't show -- Office, iWork, RTF, HTML, CSV, USDZ... -- is shown by Apple's QLPreviewController after all, not
// presented but embedded in this window (a child view controller, -dm_quickLookView:): the window, its keys and its close are ours, so it can
// always be closed. Which viewer for a file: common/PreviewPick.h (Mac-tested).
@class DMFinderWindow;
static DMFinderWindow *DMFinderFront(void);
static BOOL DMFinderIsArchive(NSString *path);                                    // (FinderArchive.h)
static BOOL DMFinderArchiveTap(NSString *path, DMFinderWindow *w);
static UIView *DMArchiveViewFor(NSString *path, DMNativeWindow *w);
static void DMArchiveViewGone(UIView *v);                                          // (any view: when it is an archive's, its reading ends)
static NSArray<UIMenuElement *> *DMFinderCompressRows(NSArray<DMFinderItem *> *items, DMFinderWindow *w);
static BOOL DMFinderCanCompress(NSArray<DMFinderItem *> *items);
static void DMFinderCompress(NSArray<NSString *> *paths, DMFinderWindow *w);
// 1.8.4.2 (item 3): the Finder window a Quick Look window was opened from, which it moves through as Space-preview on a Mac (common/PreviewStep.h).
static BOOL DMQLIsText(NSString *path, UTType *t) {
    struct stat st; if (stat(path.fileSystemRepresentation, &st) != 0 || !S_ISREG(st.st_mode)) return NO;   // (a FIFO or a device: never read)
    if ([t conformsToType:UTTypeText] || [t conformsToType:UTTypePropertyList] || [t conformsToType:UTTypeJSON] || [t conformsToType:UTTypeXML] || [t conformsToType:UTTypeSourceCode]) return YES;
    NSSet *ext = [NSSet setWithArray:@[@"log", @"conf", @"cfg", @"ini", @"sh", @"strings", @"md", @"yml", @"yaml", @"entitlements", @"control", @"list", @"txt", @"x", @"xm", @"h", @"m", @"c"]];
    if ([ext containsObject:path.pathExtension.lowercaseString]) return YES;
    if (path.pathExtension.length) return NO;
    NSDictionary *a = [[NSFileManager defaultManager] attributesOfItemAtPath:path error:nil];   // (no extension: text when small and valid UTF-8)
    if ([a fileSize] > 512 * 1024) return NO;
    NSData *d = [NSData dataWithContentsOfFile:path];
    return d && [[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding] != nil;
}
// The text Quick Look shows for a file: at most 512 KB of it (a binary plist as its XML), read off the main thread.
static const NSUInteger kQLTextCap = 512 * 1024;
static NSString *DMQLText(NSString *path) {
    NSData *data = [NSData dataWithContentsOfFile:path options:NSDataReadingMappedIfSafe error:nil];
    BOOL cut = NO;
    if (data.length >= 6 && memcmp(data.bytes, "bplist", 6) == 0 && data.length <= 8 * 1024 * 1024) {   // (a binary plist: shown as its XML)
        id plist = [NSPropertyListSerialization propertyListWithData:data options:0 format:NULL error:nil];
        NSData *xml = plist ? [NSPropertyListSerialization dataWithPropertyList:plist format:NSPropertyListXMLFormat_v1_0 options:0 error:nil] : nil;
        if (xml) data = xml;
    }
    if (data.length > kQLTextCap) { data = [data subdataWithRange:NSMakeRange(0, kQLTextCap)]; cut = YES; }
    NSString *text = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
    for (NSUInteger k = 1; !text && cut && k <= 3 && data.length > k; k++) text = [[NSString alloc] initWithData:[data subdataWithRange:NSMakeRange(0, data.length - k)] encoding:NSUTF8StringEncoding];   // (cut inside a character)
    if (!text) text = [[NSString alloc] initWithData:data encoding:NSISOLatin1StringEncoding];
    if (cut && text) text = [text stringByAppendingString:@"\n\n… (only the first 512 KB are shown)"];
    return text ?: @"";
}
// PDF pages in our windows: PDFKit draws a page sharp only in the tiles it takes for visible, and it works that out in two spaces it expects to be
// the same -- the PDF view's own area in its window ("root view" bounds, the window's points x the screen scale) and each page's rect carried up its
// layers to the top of the layer tree (-[PDFView convertRectToRootView:fromPageLayer:], and back, -convertRootViewRect:toPageLayer:). In an app the
// window's layer is that top. Our windows live in SpringBoard's turning window (MSBNativeLayer), whose layer sits under SpringBoard's own turned
// layers: the page came up a quarter turn round, so only the part where the two overlapped was taken for visible (page 1 of a 680 pt Quick Look
// window: 416 of 595 pt, the rest stayed blurred) and the tile on that border was drawn and dropped again every 0.1 s -- the text flickering
// there 5 times a second (1.7.3 item 2; KT's PDF on the A12Z 18.5, a test PDF on the M1 15.6.1: frame bursts and PDFKit's own numbers). For a PDF
// view in our layer the two conversions now stop at the window, as in an app; every other PDF view is left to PDFKit.
static CGRect (*o_DMQLToRoot)(id, SEL, CGRect, id);
static CGRect (*o_DMQLFromRoot)(id, SEL, CGRect, id);
static BOOL DMQLPDFInOurWindow(UIView *pdfView, CALayer *pageLayer, CGFloat *scale) {
    if (!gNativeLayer || pdfView.window != gNativeLayer || ![pageLayer isKindOfClass:[CALayer class]] || DMTestFlag("/tmp/msb-qlrootoff")) return NO;   // (debug: PDFKit's own, for comparison)
    SEL s = NSSelectorFromString(@"mainScreenScale");   // (PDFKit's own scale for these rects; the window's screen otherwise)
    *scale = [pdfView respondsToSelector:s] ? ((CGFloat (*)(id, SEL))objc_msgSend)(pdfView, s) : (pdfView.window.screen ?: [UIScreen mainScreen]).scale;
    if (!(*scale > 0.0)) *scale = 1.0;
    return YES;
}
static CGRect DMQLToRoot(id self, SEL _cmd, CGRect r, id pageLayer) {
    CGFloat k = 1.0;
    if (!DMQLPDFInOurWindow(self, pageLayer, &k)) return o_DMQLToRoot(self, _cmd, r, pageLayer);
    CGRect w = [(CALayer *)pageLayer convertRect:r toLayer:((UIView *)self).window.layer];
    return CGRectMake(w.origin.x * k, w.origin.y * k, w.size.width * k, w.size.height * k);
}
static CGRect DMQLFromRoot(id self, SEL _cmd, CGRect r, id pageLayer) {
    CGFloat k = 1.0;
    if (!DMQLPDFInOurWindow(self, pageLayer, &k)) return o_DMQLFromRoot(self, _cmd, r, pageLayer);
    return [(CALayer *)pageLayer convertRect:CGRectMake(r.origin.x / k, r.origin.y / k, r.size.width / k, r.size.height / k) fromLayer:((UIView *)self).window.layer];
}
static void DMQLPDFGeometryHook(void) {   // (once PDFKit is loaded: at the first PDF shown in Quick Look)
    static BOOL done = NO;
    if (done) return;
    done = YES;
    Class c = DMFinderClass(@"PDFView");
    SEL to = NSSelectorFromString(@"convertRectToRootView:fromPageLayer:"), from = NSSelectorFromString(@"convertRootViewRect:toPageLayer:");
    Method mt = c ? class_getInstanceMethod(c, to) : NULL, mf = c ? class_getInstanceMethod(c, from) : NULL;
    const char *want = "{CGRect={CGPoint=dd}{CGSize=dd}}56@0:8{CGRect={CGPoint=dd}{CGSize=dd}}16@48";
    if (!mt || !mf || strcmp(method_getTypeEncoding(mt), want) || strcmp(method_getTypeEncoding(mf), want)) {
        DMLog([NSString stringWithFormat:@"[quicklook] PDFKit's page geometry: %s / %s, not as expected: PDF pages stay as PDFKit draws them", mt ? method_getTypeEncoding(mt) : "not there", mf ? method_getTypeEncoding(mf) : "not there"]);
        return;
    }
    MSHookMessageEx(c, to, (IMP)DMQLToRoot, (IMP *)&o_DMQLToRoot);
    MSHookMessageEx(c, from, (IMP)DMQLFromRoot, (IMP *)&o_DMQLFromRoot);
    DMLog(@"[quicklook] PDF pages in our windows: PDFKit's visible part measured in the window");
}
// What MSBDPreviewPick decides by (common/PreviewPick.h): what the file is, and whether Quick Look can show it. A link is looked at through
// (an alias to a file previews the file); a package (iWork's folders, .rtfd) is a file here, an app is not.
static unsigned DMQLFlags(NSString *path, UTType *t, unsigned extra) {   // (extra: MSBD_PVF_UNREADABLE, once ImageIO has tried)
    struct stat st; BOOL dir = stat(path.fileSystemRepresentation, &st) == 0 && S_ISDIR(st.st_mode);
    NSNumber *pkg = nil; if (dir) [[NSURL fileURLWithPath:path] getResourceValue:&pkg forKey:NSURLIsPackageKey error:nil];
    if (dir && (!pkg.boolValue || [path.pathExtension.lowercaseString isEqualToString:@"app"])) return MSBD_PVF_DIR;
    unsigned f = extra;
    if ([t conformsToType:UTTypeImage]) f |= MSBD_PVF_IMAGE;
    if ([t conformsToType:UTTypePDF]) f |= MSBD_PVF_PDF;
    if ([t conformsToType:UTTypeAudiovisualContent]) f |= MSBD_PVF_MEDIA;
    if (!dir && DMQLIsText(path, t)) f |= MSBD_PVF_TEXT;
    if (MSBDPreviewRichExt(path.pathExtension.UTF8String)) f |= MSBD_PVF_RICH;
#if DEBUG
    if (DMTestFlag("/tmp/msb-qloff")) f |= MSBD_PVF_QL_OFF;   // (debug: our own viewers only, as before 1.8.4.2)
    if (DMTestFlag("/tmp/msb-qlall")) f |= MSBD_PVF_QL_ALL;   // (debug: Quick Look for all it can show, to compare)
#endif
    if (f & MSBD_PVF_QL_OFF) return f;
    // (asked only when it may be shown in it: QuickLook stays out of SpringBoard for pictures, PDFs, media and text)
    BOOL mayUse = (f & (MSBD_PVF_RICH | MSBD_PVF_QL_ALL | MSBD_PVF_UNREADABLE)) || !(f & (MSBD_PVF_IMAGE | MSBD_PVF_PDF | MSBD_PVF_MEDIA | MSBD_PVF_TEXT));
    Class qc = mayUse ? DMFinderQLClass() : Nil;
    if (qc && [qc respondsToSelector:@selector(canPreviewItem:)] && [qc canPreviewItem:[NSURL fileURLWithPath:path]]) f |= MSBD_PVF_QL;
    return f;
}
@implementation DMQuickLookWindow {
    AVPlayer *_player;
    QLPreviewController *_ql;     // (Quick Look's viewer: a child of the layer's root view controller while this window has it, its view in our content)
    NSArray<NSURL *> *_qlItems;   // (what it pages through, QLPreviewControllerDataSource)
    int _shown;                   // (the viewer showing, MSBD_PV_*)
    double _imgPx; unsigned _imgGen;   // (a picture: the long edge it was decoded at, and which decode is the latest -- PreviewDecode.h)
    BOOL _qlObserved, _qlSetting; CFTimeInterval _qlPagedAt;   // (Quick Look paging by itself: watched, the Finder's selection follows, -dm_quickLookPaged)
}
static char kDMQLIndexContext;
static NSString *const kDMQLSwipe = @"com.besiktasliseba.quicklook.swipe";
- (instancetype)initWithFile:(NSString *)path { return [self initWithFile:path browser:nil]; }
// A picture decoded at px on its long edge (a background queue; at most 2048, so a big photo never loads whole).
static UIImage *DMQLDecode(NSString *path, double px) {
    CGImageSourceRef src = CGImageSourceCreateWithURL((__bridge CFURLRef)[NSURL fileURLWithPath:path], NULL);
    CGImageRef cg = src ? CGImageSourceCreateThumbnailAtIndex(src, 0, (__bridge CFDictionaryRef)@{(id)kCGImageSourceCreateThumbnailFromImageAlways: @YES, (id)kCGImageSourceThumbnailMaxPixelSize: @(px), (id)kCGImageSourceCreateThumbnailWithTransform: @YES}) : NULL;
    UIImage *img = cg ? [UIImage imageWithCGImage:cg] : nil;
    if (cg) CGImageRelease(cg);
    if (src) CFRelease(src);
    return img;
}
// The pixels the picture's view can show now: its longer side at its screen's scale (PreviewDecode.h).
- (double)dm_imageWantPx {
    CGSize b = self.contentView.bounds.size;
    if (b.width <= 0 || b.height <= 0) b = self.bounds.size;
    UIScreen *sc = self.window.screen ?: [UIScreen mainScreen];
    return MSBDPreviewDecodePx(b.width, b.height, sc.scale);
}
// The window settled larger than the picture was decoded for: decoded again at its size (the latest decode wins).
- (void)dm_imageRedecode {
    UIImageView *iv = (UIImageView *)[self.contentView viewWithTag:100];
    double want = [self dm_imageWantPx];
    if ([DMNativeWindowsEverywhere() indexOfObjectIdenticalTo:self] == NSNotFound) return;   // (closed while the resize settled: nothing decoded for it)
    if (_shown != MSBD_PV_IMAGE || ![iv isKindOfClass:[UIImageView class]] || !MSBDPreviewRedecode(_imgPx, want)) return;
    NSString *path = _file; unsigned gen = ++_imgGen; _imgPx = want;
    __weak DMQuickLookWindow *ws = self;
    DMLog([NSString stringWithFormat:@"[quicklook] the window grew: the picture decoded again at %.0f px", want]);
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        UIImage *img = DMQLDecode(path, want);
        dispatch_async(dispatch_get_main_queue(), ^{
            DMQuickLookWindow *s = ws;
            if (!img || !s || s->_imgGen != gen || ![s.file isEqualToString:path] || [s.contentView viewWithTag:100] != iv) return;
            iv.image = img; s->_imgPx = MSBDPreviewDecodedPx(want, MAX(img.size.width * img.scale, img.size.height * img.scale));
        });
    });
}
- (instancetype)initWithFile:(NSString *)path browser:(id<DMQuickLookBrowser>)browser {
    CGRect d = DMNativeDesktop();
    CGFloat w = MIN(680.0, d.size.width - 60.0), h = MIN(560.0, d.size.height - 40.0);
    self = [super initWithTitle:path.lastPathComponent frame:CGRectMake(CGRectGetMidX(d) - w / 2.0, CGRectGetMidY(d) - h / 2.0, w, h)];
    if (!self) return nil;
    self.browser = browser;
    self.appName = @"Finder";
    self.minSize = CGSizeMake(300.0, 220.0);
    for (NSNumber *dir in @[@(UISwipeGestureRecognizerDirectionLeft), @(UISwipeGestureRecognizerDirectionRight)]) {   // (item 3: a swipe moves to the next / last item)
        UISwipeGestureRecognizer *s = [[UISwipeGestureRecognizer alloc] initWithTarget:self action:@selector(dm_swipe:)];
        s.direction = dir.unsignedIntegerValue; s.name = kDMQLSwipe; s.delegate = self; s.cancelsTouchesInView = NO;
        [self.contentView addGestureRecognizer:s];
    }
    [self dm_show:path];
    return self;
}
- (void)dealloc { if (_qlObserved) { @try { [_ql removeObserver:self forKeyPath:@"currentPreviewItemIndex" context:&kDMQLIndexContext]; } @catch (NSException *e) {} } }
// ---- moving between items (1.8.4.2 item 3): the arrows (-dm_handleKey:) and swipes move the Finder window's selection, the preview follows it
- (BOOL)dm_step:(int)move {
    id<DMQuickLookBrowser> b = self.browser;
    if (!b) return NO;   // (opened from a menu, or its Finder window closed: nothing to move through)
    NSString *to = [b dm_previewStep:move];   // (the Finder window selects it, and shows it here: -dm_follow:)
    if (to) DMLog([NSString stringWithFormat:@"[quicklook] moved (%d) to another item", move]);
    return YES;
}
// The Finder window's selection is now this item (an arrow here, or a click, an arrow or a search there): shown in its viewer.
- (void)dm_follow:(NSString *)path {
    if (!path.length || [path isEqualToString:_file]) return;
    [self dm_show:path];
}
// A swipe: never in the way of a scroll -- not over a control (a video's scrubber), not where the content scrolls sideways (a zoomed PDF).
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldReceiveTouch:(UITouch *)t {
    if (![g.name isEqualToString:kDMQLSwipe]) return YES;
    for (UIView *v = t.view; v && v != self.contentView; v = v.superview) {
        if ([v isKindOfClass:[UIControl class]]) return NO;
        if ([v isKindOfClass:[UIScrollView class]]) { UIScrollView *s = (UIScrollView *)v; if (s.contentSize.width > s.bounds.size.width + 1.0) return NO; }
    }
    return YES;
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)o { return [g.name isEqualToString:kDMQLSwipe]; }
- (void)dm_swipe:(UISwipeGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateEnded) return;
    int move = g.direction == UISwipeGestureRecognizerDirectionLeft ? MSBD_STEP_SWIPE_NEXT : MSBD_STEP_SWIPE_PREV;
    if (_shown != MSBD_PV_QUICKLOOK) { [self dm_step:move]; return; }
    // (Quick Look's viewer pages by a swipe itself where its touches reach it: ours waits a moment and moves only if it didn't -- never twice)
    //  (its index read now and again then: a page that settles late, or that changes its index without telling KVO, is seen either way)
    CFTimeInterval at = CACurrentMediaTime();
    NSInteger was = _ql.currentPreviewItemIndex;
    __weak DMQuickLookWindow *ws = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        DMQuickLookWindow *s = ws; if (!s || s->_qlPagedAt >= at - 0.2) return;
        if (s->_ql && s->_shown == MSBD_PV_QUICKLOOK && s->_ql.currentPreviewItemIndex != was) { [s dm_quickLookPaged]; return; }
        [s dm_step:move];
    });
}
- (void)observeValueForKeyPath:(NSString *)kp ofObject:(id)o change:(NSDictionary *)change context:(void *)ctx {
    if (ctx != &kDMQLIndexContext) { [super observeValueForKeyPath:kp ofObject:o change:change context:ctx]; return; }
    if (_qlSetting) return;   // (our own move)
    __weak DMQuickLookWindow *ws = self;
    dispatch_async(dispatch_get_main_queue(), ^{ [ws dm_quickLookPaged]; });
}
- (void)dm_quickLookPaged {   // (Quick Look's viewer paged to another item by itself: the window and the Finder's selection follow)
    if (!_ql || _shown != MSBD_PV_QUICKLOOK) return;
    NSInteger i = _ql.currentPreviewItemIndex;
    if (i < 0 || i >= (NSInteger)_qlItems.count) return;
    NSString *p = DMFinderNorm(_qlItems[(NSUInteger)i].path);
    if (!p.length || [p isEqualToString:_file]) return;
    _qlPagedAt = CACurrentMediaTime();
    _file = [p copy]; self.title = p.lastPathComponent;
    [self.browser dm_previewSelect:p];
}
// Quick Look's viewer in this window: a child view controller of the layer's root view controller (never presented: a presented one took every
// touch, NativeWindow.h), its view in our content, as Files and Mail embed it. Where its file is drawn by QuickLookUIService, the touches for
// that part may not reach it in SpringBoard's windows (see above); the window itself -- closing, moving, the keys (-dm_handleKey:) -- is ours.
- (UIView *)dm_quickLookView:(NSString *)path {
    Class qc = DMFinderQLClass();
    UIViewController *root = gNativeLayer.rootViewController;
    if (!qc || !root) return nil;
    NSURL *u = [NSURL fileURLWithPath:path isDirectory:NO];
    // (item 3: the Finder window's files in its order, Quick Look's multi-item data source -- its own paging goes through them too; built again whenever
    //  the window's files or their order changed since, a file added, gone, renamed or a re-sort: review 1.8.4.2 pass 2 L4. Never asked of nil: nil
    //  answers 0, so the first file left the list empty and Quick Look said "No file to preview")
    NSMutableArray<NSURL *> *a = [NSMutableArray array];
    for (NSString *p in [self.browser dm_previewPaths] ?: @[]) [a addObject:[NSURL fileURLWithPath:p isDirectory:NO]];   // (files only: no folder is ever paged to)
    if (![a containsObject:u]) a = [NSMutableArray arrayWithObject:u];
    NSUInteger i = [a indexOfObject:u];
    if (!_qlItems || ![_qlItems isEqualToArray:a]) {
        _qlItems = a;
        _qlSetting = YES; [_ql reloadData]; _qlSetting = NO;
    }
    if (!_ql) {
        @try {
            _ql = [qc new];
            _ql.dataSource = self;
            [root addChildViewController:_ql];
            _ql.view.frame = self.contentView.bounds;
            [self.contentView addSubview:_ql.view];
            [_ql didMoveToParentViewController:root];
            [_ql addObserver:self forKeyPath:@"currentPreviewItemIndex" options:NSKeyValueObservingOptionNew context:&kDMQLIndexContext];
            _qlObserved = YES;
            DMLog(@"[quicklook] Quick Look's viewer in our window");
        } @catch (NSException *e) {
            DMLog([NSString stringWithFormat:@"[quicklook] Quick Look's viewer could not be shown: %@", e.reason]);
            [self dm_quickLookRemove];
            return nil;
        }
    }
    _qlSetting = YES;
    if (_ql.currentPreviewItemIndex != (NSInteger)i) _ql.currentPreviewItemIndex = (NSInteger)i;
    _qlSetting = NO;
    _ql.view.hidden = NO;
    return _ql.view;
}
- (void)dm_quickLookRemove {
    if (!_ql) return;
    if (_qlObserved) { @try { [_ql removeObserver:self forKeyPath:@"currentPreviewItemIndex" context:&kDMQLIndexContext]; } @catch (NSException *e) {} _qlObserved = NO; }
    [_ql willMoveToParentViewController:nil];
    [_ql.view removeFromSuperview];
    [_ql removeFromParentViewController];
    _ql.dataSource = nil; _ql = nil;
}
- (NSInteger)numberOfPreviewItemsInPreviewController:(QLPreviewController *)c { return (NSInteger)_qlItems.count; }
- (id<QLPreviewItem>)previewController:(QLPreviewController *)c previewItemAtIndex:(NSInteger)i {
    return i >= 0 && i < (NSInteger)_qlItems.count ? _qlItems[i] : [NSURL fileURLWithPath:_file ?: @"/"];
}
// The file shown, in the viewer MSBDPreviewPick chooses (common/PreviewPick.h). Shown again with another file (item 3: the selection moved),
// the window keeps its place and size; what showed before goes (a playing video stops), Quick Look's viewer stays for the next one.
- (void)dm_show:(NSString *)path extra:(unsigned)extra {
    [_player pause]; _player = nil;
    DMFinderSizeCancel(self, nil);   // (the folder shown before: its size no longer wanted here)
    objc_setAssociatedObject(self, @selector(initWithFile:), nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    for (UIView *o in [self.contentView.subviews copy]) {
        if (o.tag != 100) continue;
        DMArchiveViewGone(o);
        if (o == _ql.view) { o.hidden = YES; o.tag = 0; } else [o removeFromSuperview];
    }
    _file = [path copy];
    self.title = path.lastPathComponent;
    UIView *c = self.contentView;
    UTType *t = [UTType typeWithFilenameExtension:path.pathExtension];
    unsigned flags = DMQLFlags(path, t, extra);
    int pick = MSBDPreviewPick(flags);
    __weak DMQuickLookWindow *ws = self;
    UIView *v = nil;
    BOOL arch = DMFinderIsArchive(path);
    if (arch && pick == MSBD_PV_QUICKLOOK && MSBDArchOpensElsewhere(path.lastPathComponent.UTF8String)) v = [self dm_quickLookView:path];   // (a comic book whose app shows it itself: that, as before)
    if (v) {
    } else if (arch) { v = DMArchiveViewFor(path, self); pick = MSBD_PV_TEXT; }   // (what is in an archive: FinderArchive.h)
    else if (pick == MSBD_PV_QUICKLOOK) { v = [self dm_quickLookView:path]; if (!v) pick = MSBDPreviewPick((flags & ~MSBD_PVF_QL) | MSBD_PVF_QL_OFF); }
    if (v) {   // (Quick Look's viewer)
    } else if (pick == MSBD_PV_IMAGE) {
        UIImageView *iv = [UIImageView new]; iv.contentMode = UIViewContentModeScaleAspectFit; iv.backgroundColor = [UIColor systemBackgroundColor]; iv.accessibilityIgnoresInvertColors = YES;
        iv.isAccessibilityElement = YES; iv.accessibilityLabel = path.lastPathComponent; iv.accessibilityTraits = UIAccessibilityTraitImage;   // (1.3.7, audit M-3)
        double px = [self dm_imageWantPx]; unsigned gen = ++_imgGen; _imgPx = px;   // (at the window's pixels, at most 2048: PreviewDecode.h)
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{   // (a thumbnail of at most 2048 px: a big photo never loads whole)
            UIImage *img = DMQLDecode(path, px);
            dispatch_async(dispatch_get_main_queue(), ^{
                DMQuickLookWindow *w = ws;
                if (w && w->_imgGen != gen && img) return;   // (a later decode of a larger window is on its way: it wins)
                iv.image = img;
                if (w && img) { w->_imgPx = MSBDPreviewDecodedPx(px, MAX(img.size.width * img.scale, img.size.height * img.scale)); [w setNeedsLayout]; }
                DMQuickLookWindow *s = ws;   // (a picture ImageIO can't read -- SVG, some RAW --: Quick Look's viewer, when it can show it)
                if (!img && s && [s.file isEqualToString:path] && [s.contentView viewWithTag:100] == iv) [s dm_show:path extra:MSBD_PVF_UNREADABLE];
            });
        });
        v = iv;
    } else if (pick == MSBD_PV_PDF && DMFinderClass(@"PDFView")) {   // (the document is opened in the background, then shown)
        DMQLPDFGeometryHook();   // (its visible part measured in our window, see there)
        PDFView *pv = [DMFinderClass(@"PDFView") new]; pv.autoScales = YES;
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            id doc = [[DMFinderClass(@"PDFDocument") alloc] initWithURL:[NSURL fileURLWithPath:path]];
            dispatch_async(dispatch_get_main_queue(), ^{ pv.document = doc; });
        });
        v = pv;
    } else if (pick == MSBD_PV_MEDIA && DMFinderClass(@"AVPlayerViewController")) {
        AVPlayerViewController *pvc = [DMFinderClass(@"AVPlayerViewController") new];
        _player = [DMFinderClass(@"AVPlayer") playerWithURL:[NSURL fileURLWithPath:path]];
        pvc.player = _player;
        objc_setAssociatedObject(self, @selector(initWithFile:), pvc, OBJC_ASSOCIATION_RETAIN_NONATOMIC);   // (kept alive with the window)
        v = pvc.view;
    } else if (pick == MSBD_PV_TEXT) {   // (read in the background, at most 512 KB: a 4 MB log parsed on the main thread held SpringBoard)
        UITextView *tv = [UITextView new]; tv.editable = NO;
        tv.font = [UIFont monospacedSystemFontOfSize:12.0 weight:UIFontWeightRegular];
        tv.textContainerInset = UIEdgeInsetsMake(10, 8, 10, 8);
        tv.text = @"";
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            NSString *text = DMQLText(path);
            dispatch_async(dispatch_get_main_queue(), ^{ tv.text = text; });
        });
        v = tv;
    } else {   // (no preview: the icon, the kind and the size, like a Mac's Quick Look for a file it can't show -- a folder too, with its size)
        UIView *box = [UIView new]; box.backgroundColor = [UIColor systemBackgroundColor];
        DMFinderItem *it = DMFinderItemFor(path);
        if (!it) { it = [DMFinderItem new]; it.path = path; it.name = path.lastPathComponent; it.display = it.name; it.kind = DMFinderKind(path, NO); }
        UIImageView *iv = [[UIImageView alloc] initWithImage:DMFinderIconWithAlias(it, 128.0)]; iv.contentMode = UIViewContentModeScaleAspectFit; iv.tag = 1; iv.accessibilityIgnoresInvertColors = YES;
        UILabel *l = [UILabel new]; l.numberOfLines = 0; l.textAlignment = NSTextAlignmentCenter; l.tag = 2;
        l.text = [NSString stringWithFormat:@"%@\n%@ – %@", it.display ?: it.name, it.kind, DMFinderSizeText(it, YES)]; l.font = [UIFont systemFontOfSize:13.0];
        [box addSubview:iv]; [box addSubview:l];
        if (it.dir && MSBDFolderSizeWanted(it.dir, it.alias, it.locked, it.cloud)) DMFinderSizeAsk(it.path, self, YES);   // (-dm_folderSizeDone:state: shows it)
        v = box;
    }
    _shown = v == _ql.view ? MSBD_PV_QUICKLOOK : pick;
    v.tag = 100;
    if (v.superview != c) [c addSubview:v];
    [self setNeedsLayout];
}
- (void)dm_show:(NSString *)path { [self dm_show:path extra:0]; }
// A folder's size is in (DMFinderSizeDone): the folder shown here says it.
- (void)dm_folderSizeDone:(NSString *)path state:(int)state {
    if (_shown != MSBD_PV_INFO || ![path isEqualToString:DMFinderNorm(_file)]) return;
    if (state == MSBD_FS_CANCELLED) { DMFinderSizeAsk(path, self, YES); return; }
    DMFinderItem *it = DMFinderItemFor(path);
    UILabel *l = [[self.contentView viewWithTag:100] viewWithTag:2];
    if (it && [l isKindOfClass:[UILabel class]]) l.text = [NSString stringWithFormat:@"%@\n%@ – %@", it.display ?: it.name, it.kind, DMFinderSizeText(it, YES)];
}
- (void)layoutSubviews {
    [super layoutSubviews];
    UIView *v = [self.contentView viewWithTag:100];
    v.frame = self.contentView.bounds;
    if (_ql.view && _ql.view != v) _ql.view.frame = self.contentView.bounds;
    UIView *iv = _shown == MSBD_PV_INFO ? [v viewWithTag:1] : nil, *l = _shown == MSBD_PV_INFO ? [v viewWithTag:2] : nil;   // (only our info view: Quick Look's or PDFKit's views may use these tags)
    if (iv && l) { CGRect b = v.bounds; iv.frame = CGRectMake(CGRectGetMidX(b) - 64, CGRectGetMidY(b) - 110, 128, 128); l.frame = CGRectMake(20, CGRectGetMidY(b) + 30, b.size.width - 40, 60); }
    if (_shown == MSBD_PV_IMAGE && MSBDPreviewRedecode(_imgPx, [self dm_imageWantPx])) {   // (grown: decoded again once the resize settles)
        [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(dm_imageRedecode) object:nil];
        [self performSelector:@selector(dm_imageRedecode) withObject:nil afterDelay:0.25];
    }
}
- (void)close { [_player pause]; _player = nil; DMFinderSizeCancel(self, nil); DMArchiveViewGone([self.contentView viewWithTag:100]); [self dm_quickLookRemove]; [super close]; }
- (BOOL)dm_handleKey:(UIKey *)key {   // (Space, Esc or Command-W close it again, as on a Mac; the arrows move through the Finder window's items)
    UIKeyModifierFlags m = key.modifierFlags & (UIKeyModifierCommand | UIKeyModifierShift | UIKeyModifierAlternate | UIKeyModifierControl);
    long c = MSBDCommandKeyOf(key, (long)key.keyCode, (m & UIKeyModifierCommand) != 0);
    if ((m == 0 && (c == UIKeyboardHIDUsageKeyboardSpacebar || c == UIKeyboardHIDUsageKeyboardEscape)) || (m == UIKeyModifierCommand && c == UIKeyboardHIDUsageKeyboardW)) {
        id<DMQuickLookBrowser> b = self.browser;   // (back to the window it was opened from, as on a Mac -- the desktop is no window: it takes the keys back)
        DMNativeWindow *f = [(id)b isKindOfClass:[DMNativeWindow class]] ? (DMNativeWindow *)b : b ? nil : (DMNativeWindow *)DMFinderFront();
        [self close];
        if (f && !f.hidden) [f activate];
        else if ([(id)b respondsToSelector:@selector(dm_previewClosed)]) [b dm_previewClosed];
        return YES;
    }
    if (m == 0) {
        int move = c == UIKeyboardHIDUsageKeyboardUpArrow ? MSBD_STEP_UP : c == UIKeyboardHIDUsageKeyboardDownArrow ? MSBD_STEP_DOWN
                 : c == UIKeyboardHIDUsageKeyboardLeftArrow ? MSBD_STEP_LEFT : c == UIKeyboardHIDUsageKeyboardRightArrow ? MSBD_STEP_RIGHT : 0;
        if (move) return [self dm_step:move];
    }
    return NO;
}
@end
#if DEBUG
// qlprobe (debug, read-only): what PDFKit takes for the visible part of each page of every Quick Look PDF window, against the screen as it is.
static void DMQuickLookProbe(void) {
    for (DMNativeWindow *w in gNativeWindows) {
        if (![w isKindOfClass:[DMQuickLookWindow class]]) continue;
        UIView *pv = [w.contentView viewWithTag:100];
        if (![pv isKindOfClass:DMFinderClass(@"PDFView")]) continue;
        CGRect msb = [pv respondsToSelector:NSSelectorFromString(@"mainScreenBounds")] ? ((CGRect (*)(id, SEL))objc_msgSend)(pv, NSSelectorFromString(@"mainScreenBounds")) : CGRectNull;
        UIScreen *scr = pv.window.screen ?: [UIScreen mainScreen];
        DMLog([NSString stringWithFormat:@"[qlprobe] %@: window %@ bounds %@ (layer %@), PDFView in window %@ in screen %@; mainScreenBounds %@; screen bounds %@ fixed %@ native %@; scene space %@",
               w.title, NSStringFromCGRect(w.frame), NSStringFromCGRect(pv.window.bounds), NSStringFromClass([pv.window class]), NSStringFromCGRect([pv convertRect:pv.bounds toView:nil]),
               NSStringFromCGRect([pv convertRect:pv.bounds toCoordinateSpace:scr.coordinateSpace]), NSStringFromCGRect(msb), NSStringFromCGRect(scr.bounds),
               NSStringFromCGRect(scr.fixedCoordinateSpace.bounds), NSStringFromCGRect(scr.nativeBounds), NSStringFromCGRect(pv.window.windowScene.coordinateSpace.bounds)]);
        NSMutableArray<UIView *> *todo = [NSMutableArray arrayWithObject:pv];
        for (NSUInteger k = 0; k < todo.count && k < 400; k++) {
            UIView *v = todo[k];
            [todo addObjectsFromArray:v.subviews];
            if (![NSStringFromClass([v class]) isEqualToString:@"PDFPageView"]) continue;
            SEL vis = NSSelectorFromString(@"visibleRectForPageView:");
            CGRect r = [pv respondsToSelector:vis] ? ((CGRect (*)(id, SEL, id))objc_msgSend)(pv, vis, v) : CGRectNull;
            DMLog([NSString stringWithFormat:@"[qlprobe]   page view %@ in window %@: PDFKit's visible part %@ (in the window %@)", NSStringFromCGRect(v.frame),
                   NSStringFromCGRect([v convertRect:v.bounds toView:nil]), NSStringFromCGRect(r), CGRectIsNull(r) ? @"-" : NSStringFromCGRect([v convertRect:r toView:nil])]);
            CALayer *pl = [v respondsToSelector:NSSelectorFromString(@"pageLayer")] ? ((id (*)(id, SEL))objc_msgSend)(v, NSSelectorFromString(@"pageLayer")) : nil;
            SEL plv = NSSelectorFromString(@"_pageLayerVisibleRect"), toRoot = NSSelectorFromString(@"convertRectToRootView:fromPageLayer:");
            CGRect plr = [pl respondsToSelector:plv] ? ((CGRect (*)(id, SEL))objc_msgSend)(pl, plv) : CGRectNull;
            CGRect inRoot = pl && [pv respondsToSelector:toRoot] ? ((CGRect (*)(id, SEL, CGRect, id))objc_msgSend)(pv, toRoot, pl.bounds, pl) : CGRectNull;
            NSMutableString *tiles = [NSMutableString string];
            for (CALayer *t in pl.sublayers) {
                SEL rvf = NSSelectorFromString(@"rootViewFrame");
                [tiles appendFormat:@" %@%@%@", NSStringFromClass([t class]), NSStringFromCGRect(t.frame), [t respondsToSelector:rvf] ? [@" root " stringByAppendingString:NSStringFromCGRect(((CGRect (*)(id, SEL))objc_msgSend)(t, rvf))] : @""];
            }
            CGRect pdfkits = pl && o_DMQLToRoot ? o_DMQLToRoot(pv, toRoot, pl.bounds, pl) : CGRectNull;   // (PDFKit's own answer, under our hook)
            CALayer *top = pl; while (top.superlayer) top = top.superlayer;
            DMLog([NSString stringWithFormat:@"[qlprobe]     page layer %@ bounds %@: its visible rect %@, its bounds in the root view %@ (PDFKit's own %@; in the top layer %@ of %@, in the window's layer %@; the window's layer under %@); layers:%@",
                   pl ? NSStringFromClass([pl class]) : @"none", NSStringFromCGRect(pl.bounds), NSStringFromCGRect(plr), NSStringFromCGRect(inRoot), NSStringFromCGRect(pdfkits),
                   NSStringFromCGRect([pl convertRect:pl.bounds toLayer:nil]), top ? NSStringFromClass([top class]) : @"-", NSStringFromCGRect([pl convertRect:pl.bounds toLayer:pv.window.layer]),
                   pv.window.layer.superlayer ? NSStringFromClass([pv.window.layer.superlayer class]) : @"nothing", tiles]);
        }
        SEL rvb = NSSelectorFromString(@"rootViewBounds"), erb = NSSelectorFromString(@"extendedRootViewBounds");
        DMLog([NSString stringWithFormat:@"[qlprobe]   root view bounds %@, extended %@", [pv respondsToSelector:rvb] ? NSStringFromCGRect(((CGRect (*)(id, SEL))objc_msgSend)(pv, rvb)) : @"-",
               [pv respondsToSelector:erb] ? NSStringFromCGRect(((CGRect (*)(id, SEL))objc_msgSend)(pv, erb)) : @"-"]);
    }
}
#endif
// Quick Look for a file; from a Finder window (browser), the one Quick Look window of that Finder window shows it (item 3: it moves with the selection).
static void DMQuickLookOpenFrom(NSString *path, id<DMQuickLookBrowser> browser) {
    DM_FEATURE_MARK("finder-quick-look");
    for (DMNativeWindow *w in DMNativeWindowsEverywhere()) {
        if (![w isKindOfClass:[DMQuickLookWindow class]]) continue;
        DMQuickLookWindow *q = (DMQuickLookWindow *)w;
        if (!(browser && q.browser == browser) && ![q.file isEqualToString:path]) continue;
        if (browser) q.browser = browser;
        [q dm_follow:path];
        [w show];
        return;
    }
    [[[DMQuickLookWindow alloc] initWithFile:path browser:browser] show];
}
static void DMQuickLookOpen(NSString *path) { DMQuickLookOpenFrom(path, nil); }

// ---- the "Trash emptied" sound (1.7.2) --------------------------------------------------------------------------------------------------------
// Played once Empty Trash really erased something: Finder's Empty button, its File menu and the Dock's Trash all end in -emptyTrash. Apple's macOS
// sound can't be shipped, so one of the iPad's own system sounds plays (kDMTrashEmptiedSound; the candidates for KT: Swish, Mail's sent whoosh,
// the tweet swoop -- all in /System/Library/Audio/UISounds on 15 to 18). As a system sound it follows the ringer: silent while the iPad is muted
// (Control Center's bell, our Tab key) and at the ringer's volume, as the keyboard clicks are. A sound file that isn't there plays nothing.
static NSString *const kDMTrashEmptiedSound = @"/System/Library/Audio/UISounds/Swish.caf";
static int DMRingerMutedState(void);   // (StatusBar.x, where the mute icon reads it: 1 muted, 0 not, -1 unknown)
static void DMTrashEmptiedSound(void) {
    static SystemSoundID sid = 0; static BOOL made = NO;
    if (DMRingerMutedState() == 1) { DMLog(@"[trash] emptied: the ringer is muted, no sound"); return; }
    if (!made) {
        made = YES;
        NSURL *u = [NSURL fileURLWithPath:kDMTrashEmptiedSound];
        OSStatus st = [[NSFileManager defaultManager] fileExistsAtPath:u.path] ? AudioServicesCreateSystemSoundID((__bridge CFURLRef)u, &sid) : -1;
        if (st != noErr) { sid = 0; DMLog([NSString stringWithFormat:@"[trash] the emptied sound %@ can't be played (%d)", kDMTrashEmptiedSound.lastPathComponent, (int)st]); }
    }
    if (!sid) return;
    DM_FEATURE_MARK("finder-trash-sound");
    CFTimeInterval t0 = CACurrentMediaTime();
    AudioServicesPlaySystemSoundWithCompletion(sid, ^{   // (the system's word that it played it: in the log, with how long it took)
        dispatch_async(dispatch_get_main_queue(), ^{ DMLog([NSString stringWithFormat:@"[trash] emptied: %@ played (%.0f ms)", kDMTrashEmptiedSound.lastPathComponent, (CACurrentMediaTime() - t0) * 1000.0]); });
    });
}
static NSUInteger DMDockTrashCountNow(void);   // (DockTrash.h: what Finder's Trash holds, every drive's Trash too, hidden items counted -- what Empty erases)

// ---- the window -----------------------------------------------------------------------------------------------------------------------------
static NSString *DMFDFolderIn(DMFinderWindow *w, CGPoint sp) { return [w dm_folderAtScreenPoint:sp]; }
static DMFinderWindow *DMFinderTell(DMFinderWindow *w);   // (that window while it can be seen, else DMFinderOps)
static DMFinderWindow *DMFinderOps(void);   // (Finder's file operations for drops outside a Finder window, see DMFinderOpsHost)
static BOOL DMTextWindowOpen(NSString *path, dispatch_block_t otherwise);   // (TextWindow.h: a plain text file opens in a TextEdit-style window)
static void DMFinderOpen(NSString *path, BOOL newWindow);

// ---- dragging files (our own drag, see -dm_dragPress:) --------------------------------------------------------------------------------------
// Targets: a Finder window (the folder under the point, else its own folder) -> the items are moved there, like a drag between folders on a Mac
// (copied with Option held, or when either side is a system location); an app's window -> the files are handed to the app: MacAppBridge in the
// app builds a real drag item and drives the app's own UIDropInteraction at the point (com.besiktasliseba.appbridge.tvtap.<hash> kind 6 over /
// 7 drop / 8 left; the app answers com.besiktasliseba.appbridge.report kind 10 with its proposal, kind 11 with the result).
//  - Exactly the window under the finger: the drop names the app's SCENE (its identifier, in the descriptor tmp/msb-drop.plist in the app's
//    container) and the app looks only in that scene -- with several windows of one app (Aerial keeps several Notes scenes in the foreground) a
//    drop once went into another, hidden note (M1 30 Sep).
//  - Nothing is copied while the finger only passes over apps: the descriptor names the files' types; the files are staged only when dropped,
//    off the main thread, as APFS clones (instant, independent of the original: a hard link let an app editing in place change the user's file)
//    in a folder of their own per drag (tmp/msb-drop/<token>), a real copy only across volumes and only up to a size cap. Every staged copy is
//    removed a minute after the app answered.
//  - A folder goes to an app as a zip, made only when it is dropped on an app (never for a move between Finder windows), after counting it
//    (a big one asks first, a huge one is refused), and deleted once staged.
//  - Every message carries a sequence number (bits 56-63: the app never runs one drop twice) and every drag a token (the app's answers name it:
//    an answer for an earlier drag can't finish this one, and an earlier drag's picture never stays behind).
// The picture on the finger shows a green "+" where the drop copies or is taken and a "no" sign where it is not.
@implementation DMFDrag
@end
static DMFDrag *gFD;          // the drag under way, or the last one while it waits for its app's answer
// Drop into Nested Folders (1.9.0, 261): the cascading folder menu of a drag resting on a folder -- section DropCascade.h after DMFinderDragEnd,
// the model common/DropCascade.h. Its share of the drag: a move or a release on its menus, the spring on a folder, the end of the drag.
#include "../common/DropCascade.h"
static BOOL DMNCShowing(void);
static BOOL DMNCSpring(DMFDrag *d, UIView *icon, NSString *dir, CGPoint sp, int kind);
static BOOL DMNCDragMove(DMFDrag *d, CGPoint sp, BOOL option);
static BOOL DMNCDragEnd(DMFDrag *d, CGPoint sp, BOOL drop, BOOL option);
static void DMNCDragFinished(DMFDrag *d);
static CGFloat gFDTileScale = 1.0;   // (the picture's scale over those menus: DMFDPlaceTile keeps the finger on the same spot of it)
// (the drag under way has its picture in the menu window: the window stays shown for it when a menu goes -- StatusBar.x, DMCloseOverlay)
static BOOL DMFDPictureInMenuWindow(void) { return (gFD && !gFD.finished && gFD.tile && gMenuWindow && gFD.tile.window == gMenuWindow) || DMNCShowing(); }   // (261: or the nested folder menus)
// The Dock's Trash as a drop target (1.7.0, statusbar/DockTrash.h, after this file): the bin under a point, its look while a drag is over it, the
// drop itself (Move to Trash, or the drives ejected), and the Eject sign for a drag of drives.
static UIView *DMFDTrashIconAt(CGPoint sp);
static void DMFDTrashHover(DMFDrag *d, UIView *bin);
static void DMFDTrashTakeDrop(DMFDrag *d);
static void DMFDTrashSetEject(BOOL on);
static BOOL DMFDTrashDragEjects(DMFDrag *d);
static void DMDockTrashInit(void);
static void DMDockTrashDrivesChanged(void);
static void DMDeskVolDrivesChanged(NSArray<NSDictionary *> *drives, BOOL first);
static BOOL DMDeskVolShowGetInfo(DMFinderItem *it, DMFinderWindow *win);
// A connected drive's eject (1.7.3, statusbar/DriveEject.h, after this file): the sidebar's Eject button and a drive's menus, File > Eject, Command-E.
static BOOL DMDriveCanEject(void);
static BOOL DMDriveEjecting(NSString *root);
static void DMDriveEject(NSString *root, NSString *name);
static void DMDriveEjectFromWindow(DMFinderWindow *f);
static NSArray<NSDictionary *> *DMDriveEjectTargets(DMFinderWindow *f);
static NSString *DMDriveEjectTitle(NSArray<NSDictionary *> *targets);
static CGRect gFDFromRect;    // (the held row / icon on screen: the tile grows out of it instead of appearing under the finger)
static UIView *gFDCustomTile; static CGPoint gFDCustomGrab;   // (the next drag's picture, when its source draws its own: the desktop's icons, Desktop.h)
static uint16_t gFDTokens;
static const unsigned long long kFDCopyCap = 1024ULL * 1024 * 1024;        // a real copy (not a clone) to an app: at most 1 GB
static const unsigned long long kFDZipAsk = 200ULL * 1024 * 1024, kFDZipCap = 2048ULL * 1024 * 1024;   // a folder: asks above 200 MB, refused above 2 GB
static NSString *DMBundleOfSceneID(id scene);
static NSString *DMFDSceneIdent(id scene) { NSString *i = nil; @try { i = [scene valueForKey:@"identifier"]; } @catch (id e) {} return [i isKindOfClass:[NSString class]] ? i : nil; }
static id DMFDSceneOfView(UIView *v) { id scene = nil; for (NSString *k in @[@"scene", @"_scene"]) { @try { scene = [v valueForKey:k]; } @catch (id e) {} if (scene) break; } return scene; }
// The screen a drag is on; its point is in that screen's points. The iPad's, but for one out of the Downloads stack of a display's own Dock. The Dock's
// icons and the apps' windows are asked on that screen alone (660): with a display connected, a file let go on the iPad went to the app or the Trash that
// stood at the same numbers on the display, and the iPad's Downloads stack took nothing when the display's was found first.
static __weak UIScreen *gFDScreen;   // (nil: the iPad's)
static BOOL DMFDOnItsScreen(UIWindow *w) { UIScreen *ipad = [UIScreen mainScreen]; return (w.screen ?: ipad) == (gFDScreen ?: ipad); }
// Finder's windows, the Home Screen's desktop and the nested folder menus stand on the iPad: a drag on a display never reaches them (672). A file out of
// the display's Downloads stack let go there moved into the iPad's folder at the same numbers, also when an app of the display was under it.
static BOOL DMFDOnIPad(void) { return DMFDOnItsScreen(nil); }
// The app whose window is on top at a screen point, that point in the app's scene (points), and that scene's identifier: the topmost scene
// picture (a _UIScenePresentationView / scene layer host) under it, over every window but ours, the status bar, the keyboard and the gesture window.
static NSString *DMFDAppAt(CGPoint sp, CGPoint *scenePoint, NSString **sceneIdent) {
    NSArray *wins = [DMAllWindows() sortedArrayUsingComparator:^NSComparisonResult(UIWindow *a, UIWindow *b) { return a.windowLevel > b.windowLevel ? NSOrderedAscending : a.windowLevel < b.windowLevel ? NSOrderedDescending : NSOrderedSame; }];
    for (UIWindow *w in wins) {
        if (w.hidden || w.alpha < 0.01 || w == gNativeLayer || !DMFDOnItsScreen(w)) continue;
        NSString *wc = NSStringFromClass([w class]);
        if ([wc containsString:@"StatusBar"] || [wc containsString:@"TextEffects"] || [wc containsString:@"SystemGesture"] || [wc containsString:@"Keyboard"] || [wc hasPrefix:@"MSB"] || [wc containsString:@"FloatingDock"]) continue;
        CGPoint wp = [w convertPoint:sp fromCoordinateSpace:w.screen.coordinateSpace];
        if (![w pointInside:wp withEvent:nil]) continue;
        if (DMIsZetsuWindow(w)) {   // (a Zetsu window shows its app through a context layer host, not a scene view: its content is the app)
            // (seen with a real drag, iPad 2, Zetsu 1.6.6, 24 Oct 2026: a file from the Downloads stack dropped onto a Zetsu window was not handed to
            //  its app -- no scene view found -- and fell through to the desktop, which took it: the file moved to the desktop)
            if (DMStageMinimized(w)) continue;
            NSString *zb = DMZetsuWindowBundle((UIWindow *)w);
            UIView *host = nil; @try { host = [DMZetsuController((UIWindow *)w) valueForKey:@"hosts"]; } @catch (id e) {}
            UIView *content = [host isKindOfClass:[UIView class]] ? host.subviews.firstObject : nil;
            if (!zb.length || !content) continue;
            CGPoint cp = [content convertPoint:sp fromCoordinateSpace:w.screen.coordinateSpace];   // (in the app's own points: the content may be scaled)
            if (![content pointInside:cp withEvent:nil]) return nil;   // (its title bar: over a window, not an app -- and not the desktop either)
            id scene = DMSceneForBundle(zb);
            if (scenePoint) *scenePoint = cp;
            if (sceneIdent) *sceneIdent = scene ? DMFDSceneIdent(scene) : nil;
            DM_FEATURE_MARK("finder-drop-zetsu-window");
            return zb;
        }
        // (front-most first: a view's later subviews are above it)
        NSMutableArray *stack = [NSMutableArray arrayWithObject:w];
        UIView *found = nil;
        while (stack.count && !found) {
            UIView *v = stack.lastObject; [stack removeLastObject];
            if (v.hidden || v.alpha < 0.01) continue;
            NSString *cn = NSStringFromClass([v class]);
            if ([cn isEqualToString:@"_UIScenePresentationView"] || [cn isEqualToString:@"_UISceneLayerHostContainerView"]) {
                CGPoint p = [v convertPoint:sp fromCoordinateSpace:w.screen.coordinateSpace];
                if ([v pointInside:p withEvent:nil]) { found = v; if (scenePoint) *scenePoint = p; }
                continue;
            }
            for (UIView *c in v.subviews) [stack addObject:c];   // (pushed in order: the last subview is popped first)
        }
        if (!found) continue;
        id scene = DMFDSceneOfView(found);
        NSString *bundle = scene ? DMBundleOfSceneID(scene) : nil;
        if (bundle.length && ![bundle isEqualToString:@"com.apple.springboard"] && ![bundle containsString:@"keyboard"]) { if (sceneIdent) *sceneIdent = DMFDSceneIdent(scene); return bundle; }
    }
    return nil;
}
static BOOL DMFinderAppRefusesFiles(NSString *b) { return [b isEqualToString:@"com.apple.mobilesafari"]; }   // (see DMFinderAppTakesFiles)
static NSURL *DMFDContainer(NSString *bundle) {
    id proxy = DMProxyForBundle(bundle);
    id url = [proxy respondsToSelector:NSSelectorFromString(@"dataContainerURL")] ? [proxy valueForKey:@"dataContainerURL"] : nil;
    return [url isKindOfClass:[NSURL class]] ? url : nil;
}
// An app -- an Applications row, any .app folder -- goes as an .ipa (FinderIPA.h, 1.7.7): "<App name> <version>.ipa", the name the iPad shows for
// it (LaunchServices', when its bundle id is installed: also for a copy of it), else its Info.plist's. A folder goes as a zip, a file as it is.
static BOOL DMFDIsApp(DMFinderItem *it) { return it.dir && (it.app.length || [it.name hasSuffix:@".app"]); }
static NSString *DMFDIPAName(DMFinderItem *it) {
    NSString *app = DMFinderReal(it.path);
    NSDictionary *info = [NSDictionary dictionaryWithContentsOfFile:[app stringByAppendingPathComponent:@"Info.plist"]];
    NSString *bid = [info[@"CFBundleIdentifier"] isKindOfClass:[NSString class]] ? info[@"CFBundleIdentifier"] : nil;
    NSString *shown = bid.length && DMAppInstalled(bid) ? DMCall(DMProxyForBundle(bid), @"localizedName") : nil;
    return DMFinderIPAFileName(DMFinderIPAAppName(info, app, shown), DMFinderIPAVersion(info));
}
static NSString *DMFDHandName(DMFinderItem *it) { return DMFDIsApp(it) ? DMFDIPAName(it) : it.dir ? [it.name stringByAppendingPathExtension:@"zip"] : it.name; }
static NSString *DMFDUTI(DMFinderItem *it) {
    if (DMFDIsApp(it)) return DMFinderIPATypes().firstObject;   // (Apple's type for an .ipa when this iPad knows it; else what ".ipa" is here -- on the iPad 2, Filza's)
    if (it.dir) return UTTypeZIP.identifier;
    NSString *real = DMFinderReal(it.path);
    UTType *t = [UTType typeWithFilenameExtension:real.pathExtension];
    return t.identifier ?: UTTypeData.identifier;
}
// Every type the item is offered as, its own first: an .ipa also as a zip named .ipa (FinderIPA.h DMFinderIPATypes) -- Files refused the .ipa's own
// bare-data types and named a plain zip "Tips 9.0.zip" (iPad 2 1.7.7).
static NSArray<NSString *> *DMFDUTIs(DMFinderItem *it) { return DMFDIsApp(it) ? DMFinderIPATypes() : @[DMFDUTI(it)]; }
// The descriptor for the app: which drag (token), which of its windows (scene), and the files -- their names and types while the finger passes
// over (hover), their staged paths once dropped (ready). Sent inside each drop scene action (DMFDSend, common/AppBridgeRoute.h).
static BOOL DMFDDescribe(DMFDrag *d, NSString *bundle, NSString *scene, NSArray<NSDictionary *> *staged) {
    NSURL *c = DMFDContainer(bundle);
    if (!c) { DMLog([NSString stringWithFormat:@"[finder] drag: no data container for %@", bundle]); return NO; }
    NSMutableArray *items = [NSMutableArray array];
    if (staged) [items addObjectsFromArray:staged];
    else for (DMFinderItem *it in d.items) [items addObject:@{@"name": DMFDHandName(it), @"uti": DMFDUTI(it), @"utis": DMFDUTIs(it)}];
    NSMutableDictionary *desc = [@{@"token": @(d.token), @"items": items, @"ready": @(staged != nil)} mutableCopy];
    if (scene.length) desc[@"scene"] = scene;
    if (d.share) desc[@"share"] = @YES;
    if (staged.count) { desc[@"path"] = staged[0][@"path"]; desc[@"name"] = staged[0][@"name"]; }   // (the single-file form older readers know)
    NSData *data = [NSPropertyListSerialization dataWithPropertyList:desc format:NSPropertyListBinaryFormat_v1_0 options:0 error:nil];
    if (!data.length || data.length > MSBD_AB_MAX_DATA) { DMLog([NSString stringWithFormat:@"[finder] drag: no descriptor for %@ (%lu bytes)", bundle, (unsigned long)data.length]); return NO; }
    d.desc = data;
    if (!d.containers) d.containers = [NSMutableSet set];
    [d.containers addObject:c.path];
    d.describedFor = [NSString stringWithFormat:@"%@|%@|%d", bundle, scene ?: @"", staged != nil];
    return YES;
}
static void DMFDAnswer(DMFDrag *sent, NSString *bundle, NSArray<NSNumber *> *reports);
static void DMFDSend(DMFDrag *d, NSString *bundle, CGPoint p, int kind) {
    NSData *desc = kind == MSBDABDropLeft || ![d.app isEqualToString:bundle] ? nil : d.desc;
    id scene = nil;
    if (d.scene.length && [d.app isEqualToString:bundle]) {
        id mgr = DMCall(objc_getClass("FBSceneManager"), @"sharedInstance"); SEL byID = NSSelectorFromString(@"sceneWithIdentifier:");
        @try { scene = [mgr respondsToSelector:byID] ? ((id (*)(id, SEL, id))objc_msgSend)(mgr, byID, d.scene) : nil; } @catch (id e) { scene = nil; }
    }
    if (!DMBridgeSceneOK(scene, bundle)) scene = DMBridgeScene(bundle);
    __weak DMFDrag *wd = d; NSString *b = [bundle copy];
    DMBridgeSendTo(scene, bundle, MSBDABChanFinderDrop, MSBDABDropWord(p.x, p.y, kind), desc, nil, ^(NSArray<NSNumber *> *reports, NSData *x) { (void)x; DMFDAnswer(wd, b, reports); });
}
static void DMFDBadge(DMFDrag *d, int proposal) {   // -1 none, 0/1 no, 2 copy, 3 move
    NSString *sym = proposal >= 2 ? @"plus.circle.fill" : proposal >= 0 ? @"nosign" : nil;
    d.badge.hidden = !sym;
    if (sym) { d.badge.image = [UIImage systemImageNamed:sym]; d.badge.tintColor = proposal >= 2 ? [UIColor systemGreenColor] : [UIColor systemGrayColor]; }
}
static void DMFDAnswer(DMFDrag *sent, NSString *bundle, NSArray<NSNumber *> *reports) {
    for (NSNumber *r in reports) {
        uint32_t kind = MSBDABReportKind(r.unsignedLongLongValue), value = MSBDABReportValue(r.unsignedLongLongValue);
        DMFDrag *d = gFD;
        if (!d || d != sent || ![d.app isEqualToString:bundle] || ((value >> 12) & 0xFFF) != d.token) continue;
        if (kind == MSBDABRepProposal) { d.proposal = (int)(value & 0xFF); DMFDBadge(d, d.proposal); }
        else if (kind == MSBDABRepDropped && d.answered) { void (^a)(BOOL) = d.answered; d.answered = nil; a((value & 1) != 0); }
    }
}
// Where the picture rides: a drag from a Finder window in the native layer, as always (above the app windows while Finder is active); a drag that
// starts anywhere else -- the Dock's Downloads stack, the desktop -- in our menu window, above every window and the Dock (the native layer may be
// behind the apps then, just above the Home Screen). The menu window lets every touch through unless a menu's catch-all is in it.
@class DMFinderOpsHost;
static BOOL DMFDFromFinderWindow(DMFDrag *d) { return d.from && ![d.from isKindOfClass:NSClassFromString(@"DMFinderOpsHost")]; }
// The menu window takes touches only through its own catch-all (DMMenuWindowHitTest), but for the render server a touch over it is SpringBoard's
// while its layer is flagged to hit-test as opaque (DMMakeOverlay sets that for a menu, and it stayed set): with the picture up, taps meant for
// the apps below went to SpringBoard -- up to ~2 s after a hand-over, while the picture waited for the app's answer. So for a picture the flag is
// cleared (the next menu sets it again), the picture itself is never hit-tested, and it leaves the menu window the moment it is dropped.
static void DMFDHitTestsOpaque(CALayer *layer, BOOL opaque) {
    SEL s = NSSelectorFromString(@"setHitTestsAsOpaque:");
    if ([layer respondsToSelector:s]) ((void (*)(id, SEL, BOOL))objc_msgSend)(layer, s, opaque);
}
static UIView *DMFDTileHost(DMFDrag *d) {
#if MSBD_EXT15
    if (DM_DISPDESK) { UIView *onDisplay = MSBDDisplayDragHost(d); if (onDisplay) return onDisplay; }   // (out of a window on an external display: its picture rides there)
#endif
    if (DMFDFromFinderWindow(d)) return gNativeRotator;
    UIView *host = DMMenuHost();
    if (host && gMenuWindow.hidden) gMenuWindow.hidden = NO;
    if (!gOverlay) DMFDHitTestsOpaque(gMenuWindow.layer, NO);
    return host;
}
static void DMFDNoTouches(UIView *tile) {   // (the picture: no hit testing of its own, in UIKit or in the render server)
    tile.userInteractionEnabled = NO;
    SEL s = NSSelectorFromString(@"setAllowsHitTesting:");
    if ([tile.layer respondsToSelector:s]) ((void (*)(id, SEL, BOOL))objc_msgSend)(tile.layer, s, NO);
    DMFDHitTestsOpaque(tile.layer, NO);
}
// The dropped picture leaves the menu window at once (a hand-over to an app goes on without it): the window is hidden again unless a menu is in it.
static void DMFDReleasePicture(DMFDrag *d) {
    UIView *tile = d.tile;
    if (!tile || tile.window != gMenuWindow) return;
    d.tile = nil; d.badge = nil;
    [UIView animateWithDuration:0.15 animations:^{ tile.alpha = 0; tile.transform = CGAffineTransformMakeScale(0.6, 0.6); } completion:^(BOOL f) { [tile removeFromSuperview]; }];
    if (!gOverlay && gMenuWindow && !DMFDPictureInMenuWindow()) gMenuWindow.hidden = YES;
    DMLog(@"[finder] drop: the picture leaves the menu window at once (the window is hidden again)");
}
static CGPoint DMFDHostPoint(UIView *host, CGPoint sp) {
    if (host == gMenuRotator) return sp;   // (its space is the screen's, see DMMenuHost)
    return [host convertPoint:sp fromCoordinateSpace:(host.window.screen ?: [UIScreen mainScreen]).coordinateSpace];
}
static void DMFDPlaceTile(DMFDrag *d, CGPoint sp);
// A drag from a Finder window rides in the native layer, which is under the Dock: over the Dock's own drop targets (the Downloads stack, the Trash)
// its picture moves into our menu window, above the Dock, for the rest of the drag -- as on a Mac, a dragged item never goes under the Dock (it
// did: the picture was hidden by the Dock while the bin or the stack lit up, 17.5, 1.7.0).
static void DMFDTileAboveDock(DMFDrag *d, CGPoint sp) {
    UIView *tile = d.tile;
    if (!tile || !DMFDFromFinderWindow(d) || (gMenuWindow && tile.window == gMenuWindow)) return;
    UIView *host = DMMenuHost();
    if (!host) return;
    if (gMenuWindow.hidden) gMenuWindow.hidden = NO;
    if (!gOverlay) DMFDHitTestsOpaque(gMenuWindow.layer, NO);
    [tile removeFromSuperview];
    [host addSubview:tile];
    DMFDNoTouches(tile);
    DMFDPlaceTile(d, sp);
    DMLog(@"[finder] drag: over the Dock -- its picture rides above the Dock now");
}
static void DMFDPlaceTile(DMFDrag *d, CGPoint sp) {
    UIView *host = d.tile.superview;
    if (!d.tile || !host) return;
    CGPoint p = DMFDHostPoint(host, sp);
    CGSize t = d.tile.bounds.size, b = host.bounds.size;
    CGFloat s = gFDTileScale > 0.0 ? gFDTileScale : 1.0;   // (shrunk over the nested folder menus: the same spot of it under the finger)
    CGFloat x = p.x + (t.width / 2.0 - 16.0) * s, y = p.y + (t.height / 2.0 - 16.0) * s;
    if (d.hasGrab) { x = p.x - d.grab.x * s; y = p.y - d.grab.y * s; }
    // (over the Dock's Trash or Downloads stack the picture goes up above the finger: the icon under it stays in sight while it lights up -- the
    //  picture covered the bin, Eject sign and all, 17.5 1.7.0)
    if (d.overDock) y = p.y - t.height / 2.0 - 34.0;
    if (b.width > t.width + 8.0) x = MIN(x, b.width - t.width / 2.0 - 4.0);   // (kept on the screen: at the Dock's right end -- the Downloads stack -- it was cut off)
    if (b.height > t.height + 8.0) y = MIN(y, b.height - t.height / 2.0 - 4.0);
    d.tile.center = CGPointMake(x, y);
}
// The Dock's Downloads stack as a drop target (dock/Downloads.m's icon, found by its class like Finder's own Dock icon): its view when the point
// is on it and it takes drops (it names its folder), else nil.
static UIView *DMFDDownloadsIconAt(CGPoint sp) {
    Class c = NSClassFromString(@"DMDownloadsIconView");
    if (!c || ![c instancesRespondToSelector:NSSelectorFromString(@"dm_dropFolder")]) return nil;
    for (UIWindow *w in DMAllWindows()) {
        if (w.hidden || w.alpha < 0.01 || !DMFDOnItsScreen(w) || ![NSStringFromClass([w class]) isEqualToString:@"SBFloatingDockWindow"]) continue;
        NSMutableArray *todo = [NSMutableArray arrayWithObject:w];
        while (todo.count) {
            UIView *v = todo.lastObject; [todo removeLastObject];
            if (v.hidden || v.alpha < 0.01) continue;
            if ([v isKindOfClass:c]) {
                CGRect r = CGRectInset([v convertRect:v.bounds toCoordinateSpace:w.screen.coordinateSpace], -4.0, -4.0);
                return CGRectContainsPoint(r, sp) ? v : nil;
            }
            [todo addObjectsFromArray:v.subviews];
        }
    }
    return nil;
}
static NSString *DMFDIconFolder(UIView *icon) {
    NSString *f = nil;
    @try { f = ((id (*)(id, SEL))objc_msgSend)(icon, NSSelectorFromString(@"dm_dropFolder")); } @catch (NSException *e) {}
    return [f isKindOfClass:[NSString class]] && f.length ? f : nil;
}
static void DMFDIconHover(DMFDrag *d, UIView *icon) {   // (the stack lights up while a drag is over it, like a Mac's Dock folder)
    if (d.hoverIcon == icon) return;
    UIView *was = d.hoverIcon;
    SEL lit = NSSelectorFromString(@"dm_setDropHover:");
    if (was && [was respondsToSelector:lit]) ((void (*)(id, SEL, BOOL))objc_msgSend)(was, lit, NO);
    d.hoverIcon = icon; d.iconAt = CACurrentMediaTime(); d.iconSprung = NO; d.iconTimed = NO;
    if (icon && [icon respondsToSelector:lit]) ((void (*)(id, SEL, BOOL))objc_msgSend)(icon, lit, YES);
}
// Staged copies are removed a minute after the app answered (it may still be loading the file then), large ones (over 20 MB) after ten: an app that
// reads the file only when it is sent (a message with a 130 MB .ipa) had it taken away under it (1.9.4). Anything a respring left behind goes at the
// next start (DMFDSweep).
static long long DMFDFolderSize(NSString *path, unsigned long long stop);
static long long DMFDFolderSizeUntil(NSString *path, unsigned long long stop, _Atomic int *asked);
static void DMFDCleanLater(DMFDrag *d) {
    NSSet *containers = [d.containers copy]; uint16_t token = d.token;
    if (!containers.count) return;
    dispatch_queue_t q = dispatch_get_global_queue(QOS_CLASS_UTILITY, 0);
    dispatch_async(q, ^{
        long long most = 0; const long long large = 20LL * 1024 * 1024;
        for (NSString *c in containers) most = MAX(most, DMFDFolderSize([c stringByAppendingPathComponent:[NSString stringWithFormat:@"tmp/msb-drop/%u", token]], (unsigned long long)large));
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((most > large ? 600 : 60) * NSEC_PER_SEC)), q, ^{
            for (NSString *c in containers) {
                int tmp = MSBDWayInto(c.fileSystemRepresentation, "tmp", 0), all = tmp < 0 ? -1 : MSBDWayInto(c.fileSystemRepresentation, "tmp/msb-drop", 0);
                if (all >= 0) { MSBDHandClear(all, [NSString stringWithFormat:@"%u", token].UTF8String, 0); close(all); unlinkat(tmp, "msb-drop", AT_REMOVEDIR); }   // (the last: only an empty one goes)
                if (tmp >= 0) close(tmp);
            }
        });
    });
}
static void DMFDSweep(void) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(30 * NSEC_PER_SEC)), dispatch_get_global_queue(QOS_CLASS_BACKGROUND, 0), ^{
        NSFileManager *fm = [NSFileManager defaultManager]; NSString *root = @"/var/mobile/Containers/Data/Application"; int n = 0;
        for (NSString *u in [fm contentsOfDirectoryAtPath:root error:nil]) {
            int tmp = MSBDWayInto([root stringByAppendingPathComponent:u].fileSystemRepresentation, "tmp", 0); if (tmp < 0) continue;
            if (MSBDHandClear(tmp, "msb-drop", 0) == 0) n++;
            unlinkat(tmp, "msb-drop.plist", 0); close(tmp);
        }
        for (NSString *n in @[@"msb-finder-drag", @"msb-finder-install"]) [fm removeItemAtPath:[NSTemporaryDirectory() stringByAppendingPathComponent:n] error:nil];
        if (n) DMLog([NSString stringWithFormat:@"[finder] drag: %d staged folders left from before were removed", n]);
    });
}
#if DEBUG
// /tmp/msb-dragrec (debug, 1.7.7 item 6): a drag's picture looked at every display frame -- shown or not, where it is, the gap since the frame
// before (a late frame: the main thread held up) -- and each move's time on the main thread; one line when the drag ends (the frames too with
// /tmp/msb-dragrec-frames).
@interface DMFDRec : NSObject
@property (nonatomic, strong) CADisplayLink *link;
@property (nonatomic, strong) NSMutableArray<NSString *> *rows;
@property (nonatomic) CFTimeInterval t0, lastFrame, moveSum, moveMax, gapMax;
@property (nonatomic) NSInteger moves, frames, hidden, late;
@end
@implementation DMFDRec
- (void)tick:(CADisplayLink *)l {
    UIView *tile = gFD.tile;
    CFTimeInterval now = CACurrentMediaTime(), gap = _lastFrame ? now - _lastFrame : 0; _lastFrame = now;
    _frames++; if (gap > _gapMax) _gapMax = gap; if (gap > 0.0125) _late++;   // (late: more than a 120 Hz frame, 8.3 ms, and some slack)
    BOOL shown = tile.window && !tile.window.hidden && tile.alpha > 0.01;
    if (!shown) _hidden++;
    CGPoint at = CGPointZero;
    if (tile.superview) { CALayer *p = tile.layer.presentationLayer ?: tile.layer; at = tile.superview == gMenuRotator ? p.position : [tile.superview convertPoint:p.position toCoordinateSpace:(tile.window.screen ?: [UIScreen mainScreen]).coordinateSpace]; }
    if (_rows.count < 600) [_rows addObject:[NSString stringWithFormat:@"%.1f %@ %.0f,%.0f gap %.1f", (now - _t0) * 1000.0, shown ? @"shown" : @"HIDDEN", at.x, at.y, gap * 1000.0]];
}
@end
static DMFDRec *gFDRec;
static void DMFDRecStart(void) {
    [gFDRec.link invalidate]; gFDRec = nil;
    if (!DMTestFlag("/tmp/msb-dragrec")) return;
    DMFDRec *r = [DMFDRec new]; r.rows = [NSMutableArray array]; r.t0 = CACurrentMediaTime();
    r.link = [CADisplayLink displayLinkWithTarget:r selector:@selector(tick:)];
    if (@available(iOS 15.0, *)) r.link.preferredFrameRateRange = CAFrameRateRangeMake(60, 120, 120);
    [r.link addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
    gFDRec = r;
}
static void DMFDRecMove(CFTimeInterval took) { DMFDRec *r = gFDRec; if (!r) return; r.moves++; r.moveSum += took; if (took > r.moveMax) r.moveMax = took; }
static void DMFDRecStop(void) {
    DMFDRec *r = gFDRec; if (!r) return;
    gFDRec = nil; [r.link invalidate];
    DMLog([NSString stringWithFormat:@"[dragrec] %ld frames in %.0f ms (%ld with the picture hidden, %ld late, longest gap %.1f ms), %ld moves (mean %.2f ms, max %.2f ms)", (long)r.frames, (CACurrentMediaTime() - r.t0) * 1000.0, (long)r.hidden, (long)r.late, r.gapMax * 1000.0, (long)r.moves, r.moves ? r.moveSum / r.moves * 1000.0 : 0.0, r.moveMax * 1000.0]);
    if (DMTestFlag("/tmp/msb-dragrec-frames")) DMLog([NSString stringWithFormat:@"[dragrec] frames:\n%@", [r.rows componentsJoinedByString:@"\n"]]);
}
#endif
static void DMFDFinish(DMFDrag *d, BOOL ok) {
    if (!d || d.finished) return;
    DMNCDragFinished(d);   // (261: the nested folder menus go with it, unless a drop into them is showing where it went)
#if DEBUG
    if (gFD == d) DMFDRecStop();
#endif
    d.finished = YES; d.cancelled = YES; [d.zipper cancel];
    DMFDIconHover(d, nil);
    if (d.ejectShown) { d.ejectShown = NO; DMFDTrashSetEject(NO); }   // (the Dock's Trash is the Trash again)
    UIView *tile = d.tile; d.tile = nil; d.badge = nil;
    BOOL inMenuWindow = tile.window && tile.window == gMenuWindow;
    [UIView animateWithDuration:ok ? 0.18 : 0.25 animations:^{ tile.alpha = 0; tile.transform = CGAffineTransformMakeScale(ok ? 0.4 : 0.8, ok ? 0.4 : 0.8); } completion:^(BOOL f) {
        [tile removeFromSuperview];
        if (inMenuWindow && !gOverlay && gMenuWindow && !DMFDPictureInMenuWindow()) gMenuWindow.hidden = YES;   // (shown for the picture only: hidden again, as after a menu)
    }];
    d.answered = nil;
    DMFDCleanLater(d);
    if (gFD == d) gFD = nil;
}
static void DMFDBusy(DMFDrag *d, NSString *what) {   // (the picture waits at the drop point while the files are made ready)
    UILabel *l = [d.tile viewWithTag:2]; if (what && l) l.text = what;
    if (d.tile && ![d.tile viewWithTag:3]) {
        UIActivityIndicatorView *sp = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
        sp.tag = 3; sp.center = CGPointMake(d.tile.bounds.size.width - 18.0, d.tile.bounds.size.height / 2.0); [sp startAnimating]; [d.tile addSubview:sp];
    }
}
// Is Finder's one drag still the one this press, this stack or this desktop began? A second finger that lifts something else ends the first drag (its item
// stays where it is) and takes over; the first finger went on moving what is not its own, and its lift dropped it: the wrong file moved or in the
// Trash, the wrong drive ejected (693).
static BOOL DMFDIs(DMFDrag *mine) { return mine && mine == gFD; }
// A hand-over starts only from a path without a link in it, neither the item nor a folder on its way: the kernel is then asked for exactly that path, link
// by link refused, and nothing else can go. (the case of a name may differ: the same place)
static BOOL DMFinderIsLink(NSString *p) { struct stat st; return (lstat(DMFinderRealItem(p).fileSystemRepresentation, &st) == 0 && S_ISLNK(st.st_mode)) || [DMFinderReal(p) compare:DMFinderNorm(p) options:NSCaseInsensitiveSearch] != NSOrderedSame; }
// An alias for an app: what the app would get is its original, which can lie anywhere and which nobody sees in the alias. So its name and folder are said
// first, and only that very file goes (word: the button).
static void DMFinderAskOriginal(NSString *path, NSString *bundle, NSString *word, DMFinderWindow *w, void (^go)(NSString *original)) {
    NSString *own = path.lastPathComponent, *to = DMFinderReal(path), *way = DMFinderRealItem(path), *app = DMCall(DMProxyForBundle(bundle), @"localizedName") ?: bundle, *folder = to.stringByDeletingLastPathComponent; struct stat st;
    if (lstat(to.fileSystemRepresentation, &st) != 0 || S_ISLNK(st.st_mode)) { [w sheetTitle:[NSString stringWithFormat:@"The original of “%@” can't be found.", own] message:nil field:nil action:nil destructive:NO then:^(NSString *t) {}]; return; }
    if ([folder hasPrefix:@"/private/"]) folder = [folder substringFromIndex:8];
    BOOL itself = lstat(way.fileSystemRepresentation, &st) == 0 && S_ISLNK(st.st_mode);   // (else a folder on its way is one)
    [w sheetTitle:itself ? [NSString stringWithFormat:@"“%@” is an alias of “%@”.", own, to.lastPathComponent] : [NSString stringWithFormat:@"“%@” is in a folder that is an alias.", own] message:[NSString stringWithFormat:@"%@ will get the original, which is in %@.", app, folder] field:nil action:word destructive:NO then:^(NSString *t) { go(to); }];
}
static void DMFinderDragBegin(DMFinderWindow *from, NSArray<DMFinderItem *> *items, CGPoint sp) {
    DM_FEATURE_MARK("finder-drag");
    if (DMNativeUndoRaise(from)) DMLog(@"[finder] drag from a window its press brought forward: the window in front before is in front again");   // (NativeWindow.h)
    if (gFD) DMFDFinish(gFD, NO);   // (an earlier drag still waiting for its app: its picture goes now, it never stays behind)
    DMFDrag *d = [DMFDrag new];
    d.items = items; d.from = from; d.proposal = -1; d.trashKind = -1;
    gFDTokens = (uint16_t)(gFDTokens % 4095 + 1); d.token = gFDTokens;
    gFD = d; gFDScreen = nil;   // (a display's own: MSBDFinderDragBeginPaths, right after)
#if DEBUG
    DMFDRecStart();
#endif
    if (DMFDTrashDragEjects(d)) { d.ejectShown = YES; DMFDTrashSetEject(YES); }   // (a drag of drives: the Dock's Trash shows Eject, as on a Mac)
    DMFinderItem *it = items.firstObject;
    UIView *custom = gFDCustomTile; gFDCustomTile = nil;
    UIView *tile = custom ?: [[UIView alloc] initWithFrame:CGRectMake(0, 0, 210, 44)];
    tile.userInteractionEnabled = NO;
    if (custom) {   // (the source's own picture -- the desktop's icons, lifted where they are: no growing in, it is already under the finger)
        d.grab = gFDCustomGrab; d.hasGrab = YES;
        d.badge = [[UIImageView alloc] initWithFrame:CGRectMake(-8, -8, 22, 22)]; d.badge.hidden = YES; [tile addSubview:d.badge];
        d.tile = tile;
        [DMFDTileHost(d) addSubview:tile];
        DMFDNoTouches(tile);
        DMFDPlaceTile(d, sp);
        gFDFromRect = CGRectZero;
        [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight] impactOccurred];
        DMLog([NSString stringWithFormat:@"[finder] our drag began: %@ (%@), %lu item(s), token %u, its own picture", it.kind, it.dir ? @"folder" : @"file", (unsigned long)items.count, d.token]);
        return;
    }
    tile.backgroundColor = [[UIColor systemBackgroundColor] colorWithAlphaComponent:0.85];
    tile.layer.cornerRadius = 10.0; tile.layer.borderWidth = 0.5; tile.layer.borderColor = [UIColor separatorColor].CGColor;
    tile.layer.shadowColor = [UIColor blackColor].CGColor; tile.layer.shadowOpacity = 0.3; tile.layer.shadowRadius = 10; tile.layer.shadowOffset = CGSizeMake(0, 4);
    UIImageView *icon = [[UIImageView alloc] initWithFrame:CGRectMake(8, 6, 32, 32)]; icon.contentMode = UIViewContentModeScaleAspectFit; icon.accessibilityIgnoresInvertColors = YES;
    icon.image = DMFinderIcon(it, 32.0); [tile addSubview:icon];
    UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(46, 0, 156, 44)]; l.tag = 2;
    l.text = items.count > 1 ? [NSString stringWithFormat:@"%lu items", (unsigned long)items.count] : it.display;
    l.font = [UIFont systemFontOfSize:13.0]; l.lineBreakMode = NSLineBreakByTruncatingMiddle; [tile addSubview:l];
    d.badge = [[UIImageView alloc] initWithFrame:CGRectMake(-8, -8, 22, 22)]; d.badge.hidden = YES; [tile addSubview:d.badge];
    d.tile = tile;
    UIView *host = DMFDTileHost(d);
    [host addSubview:tile];
    DMFDNoTouches(tile);
    DMFDPlaceTile(d, sp);
    if (!CGRectIsEmpty(gFDFromRect) && host) {   // (it comes out of the held row / icon and glides to the finger: the pick-up is seen, not guessed)
        CGPoint f = DMFDHostPoint(host, CGPointMake(CGRectGetMidX(gFDFromRect), CGRectGetMidY(gFDFromRect)));
        CGFloat k = MAX(0.5, MIN(1.3, gFDFromRect.size.height / tile.bounds.size.height));
        tile.transform = CGAffineTransformScale(CGAffineTransformMakeTranslation(f.x - tile.center.x, f.y - tile.center.y), k, k);
        tile.alpha = 0.6;
        if (MSBReduceMotion()) { tile.transform = CGAffineTransformIdentity; tile.alpha = 0; }   // (Reduce Motion: it fades in under the finger, no glide -- 1.3.3, audit L-5)
        MSBAnimate(0.28, 0, 0.8, UIViewAnimationOptionAllowUserInteraction, ^{ tile.transform = CGAffineTransformIdentity; tile.alpha = 1; }, nil);
    } else {
        tile.transform = MSBReduceMotion() ? CGAffineTransformIdentity : CGAffineTransformMakeScale(0.6, 0.6); tile.alpha = 0;
        [UIView animateWithDuration:0.15 animations:^{ tile.transform = CGAffineTransformIdentity; tile.alpha = 1; }];
    }
    gFDFromRect = CGRectZero;
    UIImpactFeedbackGenerator *haptic = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight]; [haptic impactOccurred];
    DMLog([NSString stringWithFormat:@"[finder] our drag began: %@ (%@), %lu item(s), token %u", it.kind, it.dir ? @"folder" : @"file", (unsigned long)items.count, d.token]);
}
// The Finder window under a screen point (front-most first), or nil.
static DMFinderWindow *DMFDFinderAt(CGPoint sp) {
    if (!DMFDOnIPad()) return nil;
    // (the window under the finger as the screen stacks them: front to back in the layer's own order. The list of windows is kept in activation
    //  order, which is not always the stacking -- a drop where two Finder windows overlap went into the one behind, iPad 2, 24 Oct 2026)
    UIView *host = DMNativeHost();
    NSArray *order = host.subviews.count ? host.subviews : gNativeWindows;
    DMFinderWindow *hit = nil;
    for (UIView *w in [order reverseObjectEnumerator]) {
        if (w.hidden || ![w isKindOfClass:NSClassFromString(@"DMFinderWindow")]) continue;
        CGPoint p = [w convertPoint:sp fromCoordinateSpace:w.window.screen.coordinateSpace];
        if ([w pointInside:p withEvent:nil]) { hit = (DMFinderWindow *)w; break; }
    }
    // (an inactive Finder window sits behind every app -- the native layer at its back level, under even a full-screen app: where an app is
    //  under the finger too, the app is the one in front and takes the drop. A drop from the Downloads stack onto a Tips window went into the
    //  Finder window hidden behind it, iPad 2, 24 Oct 2026)
    if (hit && gNativeLayer.windowLevel < 0.0 && DMFDAppAt(sp, NULL, NULL)) return nil;
    return hit;
}
// A Finder-to-Finder drop copies instead of moving with Option held, or when an item is outside the user's own places (read only there: it is
// copied out, never moved). Onto the Trash it is always Move to Trash.
static BOOL DMFDCopies(DMFDrag *d, NSString *dest) {
    if ([DMFinderReal(dest) isEqualToString:kFinderTrash]) return NO;
    if (d.option) return YES;
    for (DMFinderItem *it in d.items) if (!DMFinderCanChange(it.path)) return YES;
    // (to another volume -- the iPad and a drive, or two drives --: a copy, as a Mac's Finder does; the original stays where it was)
    NSString *to = DMFinderDriveRoot(DMFinderReal(dest)) ?: @"";
    for (DMFinderItem *it in d.items) if (![(DMFinderDriveRoot(DMFinderRealItem(it.path)) ?: @"") isEqualToString:to]) return YES;
    return NO;
}
static BOOL DMFDMayDrop(DMFDrag *d, NSString *dest, BOOL copy) {   // (the policy, for the badge: into the user's places only; onto the Trash only what may be trashed)
    for (DMFinderItem *it in d.items) if (MSBDVolIsNonFileKey(it.name.UTF8String)) return NO;
    if ([DMFinderReal(dest) isEqualToString:kFinderTrash]) { for (DMFinderItem *it in d.items) if (!DMFinderCanChange(it.path)) return NO; return !copy; }
    for (DMFinderItem *it in d.items) if (it.cloud) return NO;
    return DMFinderCanWriteInto(dest);
}
static BOOL DMFDNothingToDo(DMFDrag *d, NSString *dest, BOOL copy) {   // every item already there (a move), or into itself
    NSString *rd = DMFinderReal(dest);
    for (DMFinderItem *it in d.items) {
        if (DMFinderIntoItself(it.path, dest)) return YES;
        if (copy || ![DMFinderReal(it.path.stringByDeletingLastPathComponent) isEqualToString:rd]) return NO;
    }
    return YES;
}
// The badge for a drop into that folder (checked once per folder and Option state); YES when an item would go into itself.
static BOOL DMFDCheckDest(DMFDrag *d, NSString *dest, BOOL option) {
    if (![d.checkedDest isEqualToString:dest ?: @""] || d.checkedOption != option) {
        BOOL copy = DMFDCopies(d, dest), none = DMFDNothingToDo(d, dest, copy), into = NO;
        for (DMFinderItem *it in d.items) if (DMFinderIntoItself(it.path, dest)) { into = YES; break; }
        d.checkedDest = dest ?: @""; d.checkedOption = option; d.checkedInto = into;
        d.checkedBadge = into || !DMFDMayDrop(d, dest, copy) ? 0 : none ? -1 : copy ? 2 : -1;
    }
    DMFDBadge(d, d.checkedBadge);
    return d.checkedInto;
}
// The desktop (Desktop.h) as a drop target: the folder a drop at that screen point goes into -- a folder icon there (*icon), or the desktop's
// own folder -- or nil where the desktop isn't under the point; and the drop itself (repositions icons moved on the desktop, places dropped ones).
static NSString *DMDesktopFolderAt(CGPoint sp, UIView **icon);
static NSString *DMFDDesktopAt(CGPoint sp, UIView **icon) { return DMFDOnIPad() ? DMDesktopFolderAt(sp, icon) : nil; }
static void DMDesktopTakeDrop(DMFDrag *d, CGPoint sp, NSString *dest, BOOL ontoFolderIcon);
// Resting a second on a folder outside a Finder window -- the Dock's Downloads stack, a folder icon on the desktop -- opens it in a new Finder
// window (spring-loaded), and the drag goes on into it. Timed, not only checked on the next move: a finger resting still sends no more moves.
static void DMFDSpringIcon(DMFDrag *d, UIView *icon, NSString *dir, NSString *what) {
    if (d.iconSprung || d.iconTimed || !icon || !dir.length) return;
    d.iconTimed = YES;
    CFTimeInterval at = d.iconAt; __weak DMFDrag *wd = d; __weak UIView *wicon = icon;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.05 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        DMFDrag *dd = wd;
        if (!dd || dd.finished || dd != gFD || dd.iconSprung || dd.iconAt != at || !wicon || dd.hoverIcon != wicon) return;
        dd.iconSprung = YES;
        DMLog([NSString stringWithFormat:@"[finder] drag: rested on %@ -- its folder opens in a Finder window (spring-loaded)", what]);
        DMFinderOpen(dir, YES);
        if (dd.tile.superview) [dd.tile.superview bringSubviewToFront:dd.tile];   // (the new window must not cover the picture)
        [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight] impactOccurred];
    });
}
__attribute__((noinline)) static void DMFinderDragMove(CGPoint sp, BOOL option) {   // (kept a symbol of its own: the crash guard names it)
    DMFDrag *d = gFD;
    if (!d || d.finished || !d.tile) return;
    d.option = option;
    DMFDPlaceTile(d, sp);
    if (DMNCDragMove(d, sp, option)) return;   // (261: on the nested folder menus of a folder it rested on -- they are in front of everything)
#if MSBD_EXT15
    if (DM_DISPDESK && MSBDDisplayDragMove(d, sp, option)) return;   // (a drag on an external display: what it is over is asked there, never of the iPad's Dock, desktop and windows)
#endif
    // (over the Dock's Trash: it lights up and takes the drop -- Move to Trash, or Eject for drives; it never opens a window under a resting drag)
    UIView *bin = DMFDTrashIconAt(sp);
    if (bin) {
        DM_FEATURE_MARK("finder-drag-dock-trash");
        if (d.app) { DMFDSend(d, d.app, CGPointZero, 8); d.app = nil; d.scene = nil; }
        d.springFolder = nil;
        if (!d.overDock) { d.overDock = YES; DMFDPlaceTile(d, sp); }
        DMFDTileAboveDock(d, sp);
        DMFDTrashHover(d, bin);
        return;
    }
    // (over the Dock's Downloads stack: its folder takes it, like a folder in the Dock on a Mac; resting on it a second opens that folder)
    UIView *icon = DMFDDownloadsIconAt(sp);
    NSString *iconDir = icon ? DMFDIconFolder(icon) : nil;
    if (iconDir) {
        DM_FEATURE_MARK("finder-drag-downloads-stack");
        if (!d.overDock) { d.overDock = YES; DMFDPlaceTile(d, sp); }
        DMFDTileAboveDock(d, sp);
        DMFDIconHover(d, icon);
        if (d.app) { DMFDSend(d, d.app, CGPointZero, 8); d.app = nil; d.scene = nil; }
        d.springFolder = nil;
        DMFDCheckDest(d, iconDir, option);
        if (!DMNCSpring(d, icon, iconDir, sp, 2)) DMFDSpringIcon(d, icon, iconDir, @"the Downloads stack");   // (261: its folder menu, with the switch on)
        return;
    }
    if (d.overDock) { d.overDock = NO; DMFDPlaceTile(d, sp); }   // (off the Dock's targets: the picture at the finger again)
    DMFinderWindow *fw = DMFDFinderAt(sp);
    if (fw) {   // (over a Finder window: its folder takes it, unless that is where the items already are, or an item itself)
        DMFDIconHover(d, nil);
        NSString *dest = DMFDFolderIn(fw, sp);
        if (d.app) { DMFDSend(d, d.app, CGPointZero, 8); d.app = nil; d.scene = nil; }
        BOOL into = DMFDCheckDest(d, dest, option);
        // spring-loaded folders: RESTING on a folder for a second opens it in that window, as on a Mac (a slow pass over a row or a sidebar place
        // opened it: the finger has to stay within 24 pt); the Trash place never opens (it is a drop target)
        if (!into && dest.length && ![DMFinderNorm(dest) isEqualToString:DMFinderNorm(fw.path)] && ![DMFinderReal(dest) isEqualToString:kFinderTrash]) {
            void (^spring)(void) = ^{
                DMLog([NSString stringWithFormat:@"[finder] drag: spring-loaded folder opened (%@)", dest.lastPathComponent]);
                d.springFolder = nil;
                [fw go:dest];
                [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight] impactOccurred];
            };
            if (![dest isEqualToString:d.springFolder] || d.springWindow != fw || hypot(sp.x - d.springPoint.x, sp.y - d.springPoint.y) > 24.0) {
                d.springFolder = dest; d.springWindow = fw; d.springAt = CACurrentMediaTime(); d.springPoint = sp;
                // (a finger or pointer resting perfectly still sends no more moves: the second is also timed, not only checked on the next move --
                //  a still rest on a folder never opened it, iPad 2 30 Sep)
                CFTimeInterval at = d.springAt; __weak DMFDrag *wd = d; __weak DMFinderWindow *wfw = fw;
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.05 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                    DMFDrag *dd = wd;
                    if (dd && !dd.finished && dd == gFD && dd.springAt == at && [dd.springFolder isEqualToString:dest] && dd.springWindow == wfw && wfw) spring();
                });
            }
            else if (CACurrentMediaTime() - d.springAt > 1.0) spring();
        } else d.springFolder = nil;
        return;
    }
    d.springFolder = nil;
    CGPoint scene = CGPointZero; NSString *sceneId = nil;
    NSString *app = DMFDAppAt(sp, &scene, &sceneId);
    // (no app window there: the desktop, when the Home Screen's first page is under the point -- a folder icon on it takes the drop, else the
    //  desktop's own folder; icons already on the desktop just move)
    UIView *deskIcon = nil;
    NSString *deskDir = app ? nil : DMFDDesktopAt(sp, &deskIcon);
    DMFDIconHover(d, deskIcon);
    if (deskDir) {
        if (d.app) { DMFDSend(d, d.app, CGPointZero, 8); d.app = nil; d.scene = nil; }
        DMFDCheckDest(d, deskDir, option);
        if (deskIcon && !DMNCSpring(d, deskIcon, deskDir, sp, 1)) DMFDSpringIcon(d, deskIcon, deskDir, @"a folder on the desktop");   // (261: its folder menu, with the switch on)
        return;
    }
    d.checkedDest = nil;
    if (app && DMFinderAppRefusesFiles(app)) app = nil;
    if (![app ?: @"" isEqualToString:d.app ?: @""] || ![sceneId ?: @"" isEqualToString:d.scene ?: @""]) {
        if (d.app) DMFDSend(d, d.app, CGPointZero, 8);
        d.app = app; d.scene = sceneId; d.proposal = -1; DMFDBadge(d, app ? 0 : -1);
    }
    if (!app || CACurrentMediaTime() - d.queryAt < 0.08) return;
    d.queryAt = CACurrentMediaTime();
    NSString *key = [NSString stringWithFormat:@"%@|%@|0", app, sceneId ?: @""];
    if ([d.describedFor isEqualToString:[key stringByAppendingString:@"|x"]]) return;   // (this app can't be handed anything -- no data container: asked once)
    if (![d.describedFor isEqualToString:key] && !DMFDDescribe(d, app, sceneId, nil)) { d.describedFor = [key stringByAppendingString:@"|x"]; DMFDBadge(d, 0); return; }
    DMFDSend(d, app, scene, 6);
}
// A folder's size, counted up to `stop` bytes (a huge tree is not walked to the end): -1 when it can't be read.
static long long DMFDFolderSize(NSString *path, unsigned long long stop) { return DMFDFolderSizeUntil(path, stop, NULL); }
static long long DMFDFolderSizeUntil(NSString *path, unsigned long long stop, _Atomic int *asked) {   // (asked: not zero once nobody wants it any more)
    NSDirectoryEnumerator *en = [[NSFileManager defaultManager] enumeratorAtURL:[NSURL fileURLWithPath:path] includingPropertiesForKeys:@[NSURLFileSizeKey] options:0 errorHandler:nil];
    if (!en) return -1;
    unsigned long long total = 0;
    for (NSURL *u in en) { NSNumber *n = nil; [u getResourceValue:&n forKey:NSURLFileSizeKey error:nil]; total += n.unsignedLongLongValue; if (total > stop || (asked && atomic_load(asked))) break; }
    return (long long)total;
}
static dispatch_queue_t DMFDStageQueue(void) {
    static dispatch_queue_t q; static dispatch_once_t once;
    dispatch_once(&once, ^{ q = dispatch_queue_create("com.besiktasliseba.finder.stage", DISPATCH_QUEUE_SERIAL); });
    return q;
}
// One item into the app's container (on the stage queue): an APFS clone, else (another volume) a real copy up to the cap. A folder: zipped
// first, in SpringBoard's tmp, the zip removed once staged. An app: its .ipa, written straight from the bundle (FinderIPA.h DMFinderIPAWrite: links
// and all). Returns the descriptor entry, or nil with *why.
static NSError *DMFinderStepError(int err, NSString *p);
static int DMFinderRemoveAt(int up, const char *leaf, BOOL ours);
static BOOL DMFDStopped(void *d) { return ((__bridge DMFDrag *)d).cancelled; }
static NSDictionary *DMFDStageItem(DMFDrag *d, DMFinderItem *it, NSString *dir, int way, NSString **why) {   // (way: dir, held open)
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *src = DMFinderNorm(it.path), *zip = nil, *name = DMFDHandName(it);
    if (DMFinderIsLink(src)) { *why = [NSString stringWithFormat:@"“%@” is an alias, or in a folder that is one. Hand over the original from its own folder.", it.name]; return nil; }
    const unsigned long long reserve = 200ULL * 1024 * 1024;   // (the iPad is never filled up for a hand-over: a full disk upsets the whole system)
    if (it.dir) {
        BOOL app = DMFDIsApp(it);
        NSString *zdir = [[NSTemporaryDirectory() stringByAppendingPathComponent:@"msb-finder-drag"] stringByAppendingPathComponent:[NSString stringWithFormat:@"%u", d.token]];
        [fm createDirectoryAtPath:zdir withIntermediateDirectories:YES attributes:nil error:nil];
        unsigned long long room = DMFinderFreeSpace(zdir);
        long long size = DMFDFolderSize(src, room);
        if (size < 0 || (unsigned long long)size + reserve > room) { [fm removeItemAtPath:zdir error:nil]; *why = [NSString stringWithFormat:@"There isn't enough free space to compress “%@”.", it.name]; return nil; }
        zip = [zdir stringByAppendingPathComponent:name];
        // (a folder is read name by name for as long as the zip takes: what is zipped is an instant copy of our own. By its name only where there can be no
        //  such copy: on another volume, or an app iPadOS installed -- no app can put anything there)
        NSString *inner = [zdir stringByAppendingPathComponent:@"in"]; mkdir(inner.fileSystemRepresentation, 0700);
        int in = open(inner.fileSystemRepresentation, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC); __block int k = EIO;
        if (app && [src hasPrefix:@"/var/containers/Bundle/"]) k = EXDEV;
        else if (in >= 0 && DMFinderCoordinated(src)) [[[NSFileCoordinator alloc] initWithFilePresenter:nil] coordinateReadingItemAtURL:[NSURL fileURLWithPath:src] options:0 error:nil byAccessor:^(NSURL *u) { k = MSBDHandFolder(src.fileSystemRepresentation, in); }];
        else if (in >= 0) k = MSBDHandFolder(src.fileSystemRepresentation, in);
        void (^clear)(void) = ^{ if (in < 0) return; DMFinderRemoveAt(in, src.lastPathComponent.fileSystemRepresentation, YES); close(in); };
        NSString *from = k ? src : [inner stringByAppendingPathComponent:src.lastPathComponent];
        if (k && k != EXDEV && k != ENOTSUP) { clear(); [fm removeItemAtPath:zdir error:nil]; *why = DMFinderStepError(k, src).localizedDescription; return nil; }
        __block BOOL ok = NO; NSError *err = nil; NSString *bad = nil;
        if (app) ok = DMFinderIPAWrite(from, zip, DMFDStopped, (__bridge void *)d, &bad);
        else {
            NSFileCoordinator *fc = [[NSFileCoordinator alloc] initWithFilePresenter:nil]; d.zipper = fc;
            [fc coordinateReadingItemAtURL:[NSURL fileURLWithPath:from] options:NSFileCoordinatorReadingForUploading error:&err byAccessor:^(NSURL *z) {
                if (!d.cancelled) ok = [fm copyItemAtURL:z toURL:[NSURL fileURLWithPath:zip] error:nil]; }];
            d.zipper = nil;
        }
        clear();
        if (!ok || d.cancelled) { [fm removeItemAtPath:zdir error:nil]; *why = d.cancelled ? @"cancelled" : [NSString stringWithFormat:@"%@ could not be compressed (%@)", app ? @"The app" : @"the folder", bad ?: err.localizedDescription ?: @"?"]; return nil; }
        if (app) DMLog([NSString stringWithFormat:@"[finder] .ipa of %@: Payload/%@, %lld bytes in, %llu zipped", it.name, src.lastPathComponent, size, [[fm attributesOfItemAtPath:zip error:nil] fileSize]]);
        src = zip;
    }
    NSString *dst = DMFinderStagedPath(dir, name);   // (a name there already gets " 2", " 3" ...: two copies of an app make one .ipa name, "Tips 9.0 2.ipa" -- FinderIPA.h)
    name = dst.lastPathComponent;
    int file = MSBDHandOpen(src.fileSystemRepresentation); struct stat st = { 0 };
    BOOL ok = file >= 0 && MSBDHandPut(file, way, name.fileSystemRepresentation, 1) == 0;
    if (file < 0) *why = [NSString stringWithFormat:@"“%@” is no longer where it was.", it.name];
    else if (!ok) {   // (another volume -- the jailbreak's files --, or no clone support: a real copy, within the cap)
        unsigned long long size = fstat(file, &st) == 0 ? (unsigned long long)st.st_size : 0;
        if (size > kFDCopyCap) *why = [NSString stringWithFormat:@"“%@” is too large to hand over (%@)", name, [NSByteCountFormatter stringFromByteCount:(long long)size countStyle:NSByteCountFormatterCountStyleFile]];
        else if (size + reserve > DMFinderFreeSpace(dir)) *why = [NSString stringWithFormat:@"There isn't enough free space to hand over “%@”.", name];
        else { int e = MSBDHandPut(file, way, name.fileSystemRepresentation, 0); ok = e == 0; if (!ok) *why = DMFinderStepError(e, dst).localizedDescription ?: @"the copy failed"; }
    }
    if (file >= 0) close(file);
    if (zip) [fm removeItemAtPath:zip.stringByDeletingLastPathComponent error:nil];
    if (!ok) return nil;
    return @{@"path": dst, @"name": name, @"uti": DMFDUTI(it), @"utis": DMFDUTIs(it)};
}
// Before folders or apps are handed over (a drop, or Share before it opens the app: the app's window would cover the question): the folders are
// counted -- a huge one is refused, a big one asks first --, and an app gets its note: the iPadOS it needs, and whose iPad it opens on
// (DMFinderShareNote): one sheet at most, the note inside the size question when there is one. go() runs when it may go on, stop(why) when not
// ("cancelled": the user said no). Nothing runs once the drag is over -- neither: what they hold goes with them (so they never hold themselves,
// DMFinderShareTo; a stop here would also end a drop that the next drag's app may be in, DMFDSend's 8).
static void DMFDAskFirst(DMFDrag *d, DMFinderWindow *w, void (^go)(void), void (^stop)(NSString *why)) {
    NSArray *paths = [d.items valueForKey:@"path"];
    NSMutableArray<NSString *> *apps = [NSMutableArray array]; BOOL onlyApps = YES;
    for (DMFinderItem *it in d.items) if (it.dir) { if (DMFDIsApp(it)) [apps addObject:DMFinderReal(it.path)]; else onlyApps = NO; }
    dispatch_async(DMFDStageQueue(), ^{
        unsigned long long total = 0; BOOL unreadable = NO;
        for (NSString *p in paths) { BOOL isDir = NO; [[NSFileManager defaultManager] fileExistsAtPath:p isDirectory:&isDir]; if (!isDir) continue;
                                     long long s = DMFDFolderSize(p, kFDZipCap + 1); if (s < 0) unreadable = YES; else total += (unsigned long long)s; }
        NSMutableArray *facts = [NSMutableArray array];   // (each app's executable's load commands, read only, and the lowest iPadOS it runs on)
        for (NSString *a in apps) [facts addObject:@{@"enc": @(DMFinderIPAEncrypted(a)), @"min": DMFinderIPAMinimum([NSDictionary dictionaryWithContentsOfFile:[a stringByAppendingPathComponent:@"Info.plist"]]) ?: @""}];
        NSDictionary *note = DMFinderShareNote(facts);
        dispatch_async(dispatch_get_main_queue(), ^{
            if (d.finished) return;
            NSString *size = [NSByteCountFormatter stringFromByteCount:(long long)total countStyle:NSByteCountFormatterCountStyleFile];
            NSString *cap = [NSByteCountFormatter stringFromByteCount:(long long)kFDZipCap countStyle:NSByteCountFormatterCountStyleFile];
            if (unreadable) { stop(onlyApps ? @"The app can't be read." : @"The folder can't be read."); return; }
            if (total > kFDZipCap) { stop(onlyApps ? [NSString stringWithFormat:@"The app is too large to hand over as an .ipa (more than %@).", cap] : [NSString stringWithFormat:@"The folder is too large to compress and hand over (more than %@).", cap]); return; }
            if (total <= kFDZipAsk && !note) { go(); return; }
            if (total <= kFDZipAsk) { [w sheetTitle:note[@"t"] message:note[@"m"] field:nil action:@"Continue" destructive:NO then:^(NSString *t) { go(); } cancel:^{ stop(@"cancelled"); }]; return; }
            NSString *how = !onlyApps ? @"The folder is handed to the app as a zip file, made first." : apps.count == 1 ? @"The app is handed over as an .ipa file, made first." : @"The apps are handed over as .ipa files, made first.";
            [w sheetTitle:[NSString stringWithFormat:@"Compress %@ to hand it over?", size] message:note ? [NSString stringWithFormat:@"%@\n%@\n%@", how, note[@"t"], note[@"m"]] : how field:nil action:@"Compress" destructive:NO
                     then:^(NSString *t) { go(); } cancel:^{ stop(@"cancelled"); }];
        });
    });
}
// The drop on an app's window (a drag, or Share): the files are made ready off the main thread, then the app is told to drop them at the point
// in that scene. done(ok) runs once the app answered (NO: not taken, no answer, or nothing could be handed over).
// (words for the log and for this code, never shown: a reason that is one of them brings no sheet)
#define kDMFDWhyCancelled   @"cancelled"
#define kDMFDWhyNoContainer @"the app has no data container"
#define kDMFDWhyNoWrite     @"the app's container can't be written"
static BOOL DMFDWhyOfTheApp(NSString *why) { return [why isEqualToString:kDMFDWhyNoContainer] || [why isEqualToString:kDMFDWhyNoWrite]; }
static void DMFDHandOver(DMFDrag *d, NSString *bundle, NSString *scene, CGPoint pt, DMFinderWindow *w, NSTimeInterval wait, void (^done)(BOOL ok)) {
    if (!d.share && d.items.count == 1 && DMFinderIsLink(d.items[0].path)) {   // (an alias: asked about as Open With and Share do. This drag ends; with a yes the original is dropped at the same place)
        __weak DMFinderWindow *ws = w; NSString *path = d.items[0].path;
        DMFDSend(d, bundle, CGPointZero, 8); DMFDFinish(d, NO); if (done) done(NO);
        DMFinderAskOriginal(path, bundle, @"Hand Over Original", w, ^(NSString *original) {
            DMFinderItem *it = DMFinderItemFor(original); if (!it) return;
            if (gFD) DMFDFinish(gFD, NO);
            DMFDrag *n = [DMFDrag new]; n.items = @[it]; n.from = ws; n.proposal = -1; n.app = bundle; n.scene = scene;
            gFDTokens = (uint16_t)(gFDTokens % 4095 + 1); n.token = gFDTokens; gFD = n;
            if (!DMFDDescribe(n, bundle, scene, nil)) { DMFDFinish(n, NO); return; }
            DMFDSend(n, bundle, pt, 6);
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (DMFDIs(n)) DMFDHandOver(n, bundle, scene, pt, DMFinderTell(ws), 2.5, nil); });   // (another drag has begun: this one is over)
        });
        return;
    }
    d.app = bundle; d.scene = scene;
    DMFDReleasePicture(d);   // (independent of the app's answer: nothing of ours stays over the app)
    void (^fail)(NSString *) = ^(NSString *why) {   // (a sheet only for what the user can act on: too large, not downloaded; an app that takes no files just doesn't, as on a Mac)
        DMLog([NSString stringWithFormat:@"[finder] drop into %@: not handed over (%@)", bundle, why]);
        DMFDSend(d, bundle, CGPointZero, 8);
        d.told = why.length && !DMFDWhyOfTheApp(why);
        if (d.told && ![why isEqualToString:kDMFDWhyCancelled]) [w sheetTitle:@"The item couldn't be handed over" message:why field:nil action:nil destructive:NO then:^(NSString *t) {}];
        DMFDFinish(d, NO); if (done) done(NO);
    };
    for (DMFinderItem *it in d.items) if (it.cloud) { fail([NSString stringWithFormat:@"“%@” is in iCloud and not downloaded yet. Open it first to download it.", it.name]); return; }
    NSURL *c = DMFDContainer(bundle);
    if (!c) { fail(kDMFDWhyNoContainer); return; }
    NSString *dir = [c.path stringByAppendingPathComponent:[NSString stringWithFormat:@"tmp/msb-drop/%u", d.token]];
    if (!d.containers) d.containers = [NSMutableSet set];
    [d.containers addObject:c.path];
    BOOL folders = NO; for (DMFinderItem *it in d.items) if (it.dir) folders = YES;
    void (^stage)(void) = ^{
        DMFDBusy(d, folders ? @"Compressing…" : nil);   // (once it is made, not while a question is up: an App Store app's drop asks first)
        dispatch_async(DMFDStageQueue(), ^{
            NSMutableArray *staged = [NSMutableArray array]; NSString *why = nil;
            int way = MSBDWayInto(c.path.fileSystemRepresentation, [NSString stringWithFormat:@"tmp/msb-drop/%u", d.token].UTF8String, 1); if (way < 0) why = kDMFDWhyNoWrite;
            if (way >= 0) for (DMFinderItem *it in d.items) @autoreleasepool {
                if (d.cancelled) { why = kDMFDWhyCancelled; break; }
                NSDictionary *e = DMFDStageItem(d, it, dir, way, &why);
                if (!e) break;
                [staged addObject:e];
            }
            if (way >= 0) close(way);
            dispatch_async(dispatch_get_main_queue(), ^{
                if (d.finished) return;
                if (staged.count < d.items.count) { fail(why ?: @"?"); return; }
                if (!DMFDDescribe(d, bundle, scene, staged)) { fail(kDMFDWhyNoWrite); return; }
                __block BOOL answered = NO; __weak DMFDrag *wd = d;
                d.answered = ^(BOOL ok) { answered = YES; DMLog([NSString stringWithFormat:@"[finder] drop into %@: %@", bundle, ok ? @"taken" : @"not taken"]); DMFDFinish(wd, ok); if (done) done(ok); };
                DMFDSend(d, bundle, pt, 7);
                DMLog([NSString stringWithFormat:@"[finder] drop into %@ (scene %@): %lu item(s) staged, token %u", bundle, scene.length ? @"named" : @"unknown", (unsigned long)staged.count, d.token]);
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(wait * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{   // (no answer: the app has no MacAppBridge)
                    if (answered || d.finished) return;
                    DMLog([NSString stringWithFormat:@"[finder] drop into %@: no answer (the app is not reachable)", bundle]);
                    DMFDFinish(d, NO); if (done) done(NO);
                });
            });
        });
    };
    if (!folders || d.asked) { stage(); return; }
    DMFDAskFirst(d, w, stage, fail);   // (a folder or an app: counted first, asked about when it must be)
}
// A drop into a folder (a Finder window's, the Dock's Downloads stack, the desktop): moved there, or copied (Option, or from a read-only place),
// through `host`'s file operations -- the policy, Undo, and its sheets for what goes wrong.
static void DMFDDropInto(DMFDrag *d, NSString *dest, DMFinderWindow *host, NSString *where) {
    BOOL copy = DMFDCopies(d, dest);
    if (!dest.length || DMFDNothingToDo(d, dest, copy)) { DMLog(@"[finder] drop: nothing to do there (already in that folder, or into itself)"); DMFDFinish(d, NO); return; }
    if (!DMFDMayDrop(d, dest, copy)) { DMLog(@"[finder] drop: refused (the folder, or an item, is outside the user's places)"); DMFDFinish(d, NO); return; }   // (the "no" badge showed it: the picture just goes back)
    if (!host) { DMLog(@"[finder] drop: no Finder to do it"); DMFDFinish(d, NO); return; }
    DMLog([NSString stringWithFormat:@"[finder] drop: %@ into %@", copy ? @"copied" : @"moved", where]);
    d.movedAway = !copy;
    DMFDFinish(d, YES);
    [host dm_moveItems:[d.items valueForKey:@"path"] to:dest copy:copy];
}
static void DMFinderDragEnd(CGPoint sp, BOOL drop, BOOL option) {
    DMFDrag *d = gFD;
    if (!d || d.finished || !d.tile || d.answered) return;
#if MSBD_EXT15
    if (DM_DISPDESK && MSBDDisplayDragEnd(d, sp, drop, option)) return;   // (a drag on an external display ends there)
#endif
    d.option = option;
    if (DMNCDragEnd(d, sp, drop, option)) return;   // (261: let go on the nested folder menus: into the folder there)
    if (!drop) { if (d.app) DMFDSend(d, d.app, CGPointZero, 8); DMFDFinish(d, NO); return; }
    if (DMFDTrashIconAt(sp)) { if (d.app) DMFDSend(d, d.app, CGPointZero, 8); DMFDTrashTakeDrop(d); return; }   // (the Dock's Trash, DockTrash.h)
    UIView *icon = DMFDDownloadsIconAt(sp);
    NSString *iconDir = icon ? DMFDIconFolder(icon) : nil;
    if (iconDir) { DMFDDropInto(d, iconDir, DMFDFromFinderWindow(d) ? d.from : DMFinderOps(), @"the Dock's Downloads stack"); return; }
    DMFinderWindow *fw = DMFDFinderAt(sp);
    if (fw) { DMFDDropInto(d, DMFDFolderIn(fw, sp), fw, [NSString stringWithFormat:@"a Finder folder (%@)", fw.title]); return; }
    CGPoint scene = CGPointZero; NSString *sceneId = nil;
    NSString *app = DMFDAppAt(sp, &scene, &sceneId);
    if (!app) {   // (the desktop: a folder icon there, or the desktop itself)
        UIView *deskIcon = nil;
        NSString *deskDir = DMFDDesktopAt(sp, &deskIcon);
        if (deskDir) { if (d.app) DMFDSend(d, d.app, CGPointZero, 8); DMDesktopTakeDrop(d, sp, deskDir, deskIcon != nil); return; }
    }
    if (app && DMFinderAppRefusesFiles(app)) { DMLog(@"[finder] drop: Safari doesn't take files (it would open them as a local page)"); app = nil; }
    if (!app) { DMLog(@"[finder] drop: nothing takes it here"); if (d.app) DMFDSend(d, d.app, CGPointZero, 8); DMFDFinish(d, NO); return; }
    for (DMFinderItem *it in d.items) if (MSBDVolIsNonFileKey(it.name.UTF8String)) {
        if (d.app) DMFDSend(d, d.app, CGPointZero, 8);
        DMFDFinish(d, NO);
        return;
    }
    if (d.app && (![d.app isEqualToString:app] || ![d.scene ?: @"" isEqualToString:sceneId ?: @""])) DMFDSend(d, d.app, CGPointZero, 8);
    DMFDHandOver(d, app, sceneId, scene, d.from, 2.0, nil);
}
// ==== SECTION: DropCascade.h ====
// Drop into Nested Folders (1.9.0, brief 261, KT 14 Dec; design page F261-drop-into-nested-folders.md; the model, plain C:
// common/DropCascade.h, tools/test-dropcascade.sh). A drag resting on a folder -- a desktop folder or drive, the Dock's Downloads stack -- opens a
// menu of the folders inside it beside the icon (macOS's spring-loading, as cascading menus): resting on a subfolder opens its column, the deepest
// column shows its files with the slot the item lands in, a release drops into the folder under it by the drop's own rules (DMDesktopTakeDrop /
// DMFDDropInto: move, Option = copy, read-only = copy, a name taken: both kept, numbered, Undo). Our menus' look (DMMakeBlur panel, DMRow's blue, Menu Bar Size's
// rows and text) in the appearance every menu of ours takes (DMSystemInterfaceStyle), followed live (the watcher's tick). Nothing at rest: the
// listing, the views and the one timer exist only while a drag rests on a folder with the switch on, and go with it.
MSBD_INTERNAL UIUserInterfaceStyle MSBDCCCore_DMSystemInterfaceStyle(void);   // (StatusBar.x: DMSystemInterfaceStyle, the appearance of every menu of ours)

@interface DMNCListing : NSObject
@property (nonatomic, copy) NSString *path;
@property (nonatomic, strong) NSArray<NSString *> *folders;    // the subfolders' names, Finder's name order (the first MSBD_NC_ROWS_MAX)
@property (nonatomic, strong) NSArray<NSNumber *> *locked;     // ... one Finder can't open
@property (nonatomic, strong) NSArray<NSString *> *files;      // the newest files' names (8 at most), newest first
@property (nonatomic, strong) NSArray<NSDate *> *fileDates;
@property (nonatomic) NSUInteger fileCount, folderCount, read; // (of the items read; read: files and folders)
@property (nonatomic) BOOL done, failed, readInPart;           // (readInPart: it stopped at MSBD_NC_LIST_MAX items, more are there)
@property (atomic) BOOL cancelled;                             // (the drag left it: the listing stops; set on the main thread, read on the queue)
@property (nonatomic, strong) NSMutableArray *waiters;          // (asked while in flight: each told once when it lands, main thread)
@property (nonatomic) CFTimeInterval took;
@end
@implementation DMNCListing
@end
@interface DMNCRowView : UIView
@property (nonatomic, strong) UIView *fill;
@property (nonatomic, strong) UIImageView *icon, *chevron;
@property (nonatomic, strong) UILabel *name, *date;
@property (nonatomic) NSInteger row;
@property (nonatomic) NSUInteger boundKey;   // (what it shows now: bound again only when that changes)
@end
@implementation DMNCRowView
@end
@interface DMNCColumnView : UIView
@property (nonatomic, strong) UIVisualEffectView *panel;
@property (nonatomic, strong) UIView *clip;
@property (nonatomic, strong) NSMutableArray<DMNCRowView *> *pool;
@property (nonatomic, strong) UIImageView *upArrow, *downArrow;
@property (nonatomic, strong) DMNCListing *listing;
@property (nonatomic, copy) NSString *folder;
@property (nonatomic, strong) NSData *kinds;   // (one MSBD_NC_ROW_* per row: the model reads it)
@property (nonatomic) NSInteger rows;
@property (nonatomic) BOOL files, slotShown, slotFilled;
@property (nonatomic) CGFloat filesTop;          // (a files column: its frame's top on the screen, the slot shown below it)
@property (nonatomic, copy) NSString *slotTitle;  // (the dropped item's name, or "N items": kept for the feedback, the drag is over by then)
@property (nonatomic, strong) UIImage *slotIcon;
@end
@implementation DMNCColumnView
@end

static MSBDNC gNC;                                   // the model (common/DropCascade.h)
static __weak DMFDrag *gNCDrag;                      // the drag it is for
static __weak UIView *gNCAnchor;                     // the folder icon
static NSString *gNCAnchorDir;                       // ... its folder
static int gNCAnchorKind;                            // 1: on the desktop (a folder, a drive), 2: the Dock's Downloads stack
static UIView *gNCRoot;                              // the menus' container in the menu window (nil: nothing shown)
static NSMutableArray<DMNCColumnView *> *gNCCols;
static NSMutableDictionary<NSString *, DMNCListing *> *gNCCache;   // this drag's listings (gone with it)
static NSTimer *gNCTimer; static CFTimeInterval gNCTimerAt, gNCLastTick;
static BOOL gNCDropping;                             // a drop's feedback is showing; the menus fade after it
static CGSize gNCHostSize;
#if DEBUG
static int gNCForce = -1;                            // (ncas_force: the switch for tests, in memory; -1: the setting)
static volatile int gNCSlowListMs;                   // (ncas_slowlist:<ms>: every listing waits this long first -- a slow drive, for tests; 0: off)
static unsigned long gNCTicks, gNCListed, gNCStopped; // (ncas_state: timer ticks, listings landed, listings stopped by a cancel -- since SpringBoard's start)
#endif

static BOOL DMNCSwitchOn(void) {
    if (!MSBD_DROP_CASCADE_SHIPPED) return NO;
#if DEBUG
    if (gNCForce >= 0) return gNCForce == 1;
#endif
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR(MSBD_DROP_CASCADE_KEY), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    int stored = !v ? MSBD_NC_PREF_NONE : CFGetTypeID(v) == CFBooleanGetTypeID() ? MSBD_NC_PREF_BOOL : CFGetTypeID(v) == CFNumberGetTypeID() ? MSBD_NC_PREF_NUMBER : MSBD_NC_PREF_OTHER;
    int truth = stored == MSBD_NC_PREF_BOOL ? CFBooleanGetValue((CFBooleanRef)v) : stored == MSBD_NC_PREF_NUMBER ? [(__bridge NSNumber *)v boolValue] : 0;
    if (v) CFRelease(v);
    return MSBDNCSwitchFrom(stored, truth);   // (never set: on, 261b)
}
static BOOL DMNCShowing(void) { return gNCRoot != nil; }
static CGFloat DMNCRowH(void) { return MAX(22.0, MSBDCoreMenuRowH()); }
static CGFloat DMNCTextPt(void) { return MAX(12.0, MSBDCoreMenuTextPt()); }
static const CGFloat kDMNCPad = 6.0;
static MSBDNCRect DMNCR(CGRect r) { MSBDNCRect m = { r.origin.x, r.origin.y, r.size.width, r.size.height }; return m; }
static CGRect DMNCCG(MSBDNCRect r) { return CGRectMake(r.x, r.y, r.w, r.h); }
static CGRect DMNCScreenRect(UIView *v) { return v.window ? [v convertRect:v.bounds toCoordinateSpace:(v.window.screen ?: [UIScreen mainScreen]).coordinateSpace] : CGRectNull; }
static CGRect DMNCToHost(UIView *host, CGRect r) { return host == gMenuRotator ? r : [host convertRect:r fromCoordinateSpace:(host.window.screen ?: [UIScreen mainScreen]).coordinateSpace]; }

// ---- the listing (off the main thread, once per folder and drag) ----
static dispatch_queue_t DMNCQueue(void) {
    static dispatch_queue_t q; static dispatch_once_t once;
    dispatch_once(&once, ^{ q = dispatch_queue_create("com.besiktasliseba.finder.nestedfolders", dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_USER_INITIATED, 0)); });
    return q;
}
// A folder as Finder shows it (hidden files left out, a bundle is a file, a link to a folder is a folder, a folder Finder can't open is locked):
// its subfolders by name, and its newest files (8) by date. Names only stay in memory for this drag; nothing is logged but counts.
// Bounded (261c, review 269 261-R3): read item by item (an enumerator, one autorelease pool per 256 items: no list of every item), MSBD_NC_LIST_MAX
// items at most (readInPart: "More items" last), the newest files kept by a fixed-size insert (MSBDNCKeepTop: no list of all files, no sort of
// them), the first MSBD_NC_ROWS_MAX subfolders by name kept; and it stops within 256 items, or before it starts, once its drag has left it
// (cancelled: DMNCCancelListings). Runs on DMNCQueue; fills l, which the main thread marks done when it lands (DMNCFetch).
static void DMNCList(DMNCListing *l) {
    CFTimeInterval t0 = CACurrentMediaTime();
#if DEBUG
    for (int w = gNCSlowListMs; w > 0 && !l.cancelled; w -= 10) usleep(10000);   // (ncas_slowlist: a slow drive, cancellable as a real read)
#endif
    NSArray *keys = @[NSURLIsDirectoryKey, NSURLIsPackageKey, NSURLIsSymbolicLinkKey, NSURLContentModificationDateKey];
    NSString *path = l.path, *real = path; char rb[PATH_MAX];
    if (realpath(path.fileSystemRepresentation, rb)) real = [NSString stringWithUTF8String:rb] ?: path;
    __block BOOL unreadable = NO;
    NSDirectoryEnumerator<NSURL *> *en = l.cancelled ? nil : [[NSFileManager defaultManager] enumeratorAtURL:[NSURL fileURLWithPath:real isDirectory:YES] includingPropertiesForKeys:keys
        options:NSDirectoryEnumerationSkipsSubdirectoryDescendants | NSDirectoryEnumerationSkipsPackageDescendants | NSDirectoryEnumerationSkipsHiddenFiles
        errorHandler:^BOOL(NSURL *u, NSError *e) { unreadable = YES; return YES; }];
    NSMutableArray<NSString *> *folders = [NSMutableArray array];
    NSMutableArray<NSArray *> *newest = [NSMutableArray array];   // ([name, date], newest first, MSBD_NC_FILES_SHOWN at most)
    double dates[MSBD_NC_FILES_SHOWN]; int ids[MSBD_NC_FILES_SHOWN], kept = 0;
    NSUInteger read = 0, fileCount = 0; BOOL inPart = NO, end = !en;
    while (!end && !l.cancelled) {
        @autoreleasepool {
            for (int i = 0; i < 256; i++) {
                NSURL *u = [en nextObject];
                if (!u) { end = YES; break; }
                if (read >= MSBD_NC_LIST_MAX) { inPart = YES; end = YES; break; }   // (one more is there: the cap, what was read is shown)
                read++;
                NSDictionary *v = [u resourceValuesForKeys:keys error:nil];
                NSString *name = u.lastPathComponent;
                BOOL dir = [v[NSURLIsDirectoryKey] boolValue];
                if ([v[NSURLIsSymbolicLinkKey] boolValue]) { BOOL d = NO; dir = [[NSFileManager defaultManager] fileExistsAtPath:u.path isDirectory:&d] && d; }
                if (dir && ([v[NSURLIsPackageKey] boolValue] || [name hasSuffix:@".app"])) dir = NO;   // (a bundle is a file, as in Finder)
                if (dir) { [folders addObject:name]; continue; }
                fileCount++;
                NSDate *date = v[NSURLContentModificationDateKey] ?: [NSDate distantPast];
                int at = MSBDNCKeepTop(dates, ids, &kept, MSBD_NC_FILES_SHOWN, date.timeIntervalSinceReferenceDate, (int)MIN(fileCount, (NSUInteger)INT_MAX));
                if (at >= 0) { [newest insertObject:@[name, date] atIndex:(NSUInteger)at]; if (newest.count > MSBD_NC_FILES_SHOWN) [newest removeLastObject]; }
            }
        }
    }
    l.read = read;
    if (l.cancelled) { l.took = CACurrentMediaTime() - t0; return; }
    if (unreadable && !read) { l.failed = YES; l.folders = @[]; l.locked = @[]; l.files = @[]; l.fileDates = @[]; l.took = CACurrentMediaTime() - t0; return; }
    [folders sortUsingSelector:@selector(localizedStandardCompare:)];   // (Finder's name order)
    l.folderCount = folders.count;
    if (folders.count > MSBD_NC_ROWS_MAX) [folders removeObjectsInRange:NSMakeRange(MSBD_NC_ROWS_MAX, folders.count - MSBD_NC_ROWS_MAX)];   // ("N more folders")
    NSMutableArray<NSNumber *> *locked = [NSMutableArray arrayWithCapacity:folders.count];
    for (NSString *f in folders) [locked addObject:@(access([real stringByAppendingPathComponent:f].fileSystemRepresentation, R_OK | X_OK) != 0)];
    l.fileCount = fileCount; l.readInPart = inPart;
    if (!folders.count && !inPart) {   // (only a folder without subfolders shows its files: the newest first; read in part, they would not be its newest)
        NSMutableArray *names = [NSMutableArray array], *ds = [NSMutableArray array];
        for (NSArray *f in newest) { [names addObject:f[0]]; [ds addObject:f[1]]; }
        l.files = names; l.fileDates = ds;
    } else { l.files = @[]; l.fileDates = @[]; }
    l.folders = folders; l.locked = locked; l.took = CACurrentMediaTime() - t0;
}
static DMNCListing *DMNCCached(NSString *path) { DMNCListing *l = path ? gNCCache[path] : nil; return l.done ? l : nil; }
// A folder's listing for this drag: at once when it is there; else when it lands. A second ask while it is in flight waits with the first (its
// waiters, each told once when it lands: no queue hop per ask -- review 269 261-R1).
static void DMNCFetch(NSString *path, void (^done)(DMNCListing *l)) {
    if (!path.length) return;
    if (!gNCCache) gNCCache = [NSMutableDictionary dictionary];
    DMNCListing *have = gNCCache[path];
    if (have.done) { if (done) done(have); return; }
    if (have) { if (done) [have.waiters addObject:[done copy]]; return; }
    DMNCListing *l = [DMNCListing new]; l.path = path; l.waiters = [NSMutableArray array];
    if (done) [l.waiters addObject:[done copy]];
    gNCCache[path] = l;
    NSMutableDictionary *cache = gNCCache;   // (a later drag's cache is another one: an answer for this drag never lands in it)
    dispatch_async(DMNCQueue(), ^{
        DMNCList(l);
        dispatch_async(dispatch_get_main_queue(), ^{
            if (l.cancelled) {   // (the drag left it: dropped, nobody told; a read that had begun is logged)
#if DEBUG
                gNCStopped++;
#endif
                if (l.read || l.took > 0.005) DMLog([NSString stringWithFormat:@"[nestedfolders] a listing stopped: the drag left it (%lu items read, %.1f ms)", (unsigned long)l.read, l.took * 1000.0]);
                return;
            }
            if (cache != gNCCache || gNCCache[path] != l) return;
            l.done = YES;
#if DEBUG
            gNCListed++;
#endif
            DMLog([NSString stringWithFormat:@"[nestedfolders] listed a folder: %lu subfolders (%lu shown), %lu files, %lu items read%@ in %.1f ms (off the main thread)%@", (unsigned long)l.folderCount,
                   (unsigned long)l.folders.count, (unsigned long)l.fileCount, (unsigned long)l.read, l.readInPart ? @" (the cap: more are there)" : @"", l.took * 1000.0, l.failed ? @", can't be read" : @""]);
            NSArray *w = l.waiters; l.waiters = nil;
            for (void (^b)(DMNCListing *) in w) b(l);
        });
    });
}
// Cancel on leave (261c): every listing still in flight but `keep` (the folder still wanted: the lit row's) is stopped and leaves this drag's
// cache -- one running stops within 256 items, a queued one before it starts --, so a big or slow folder the drag has left costs nothing more
// and does not hold up the next listing. Its waiters are dropped (nobody waits for it any more).
static void DMNCCancelListings(NSString *keep) {
    for (NSString *p in gNCCache.allKeys) {
        DMNCListing *l = gNCCache[p];
        if (l.done || (keep && [p isEqualToString:keep])) continue;
        l.cancelled = YES; l.waiters = nil;
        [gNCCache removeObjectForKey:p];
    }
}

// ---- a column ----
static NSString *DMNCFolderOf(int k) { return k >= 0 && k < (int)gNCCols.count ? gNCCols[k].folder : nil; }
static NSString *DMNCRowFolder(int k, int r) {
    DMNCColumnView *c = k >= 0 && k < (int)gNCCols.count ? gNCCols[k] : nil;
    if (!c || c.files || r < 0 || r >= (int)c.listing.folders.count) return nil;
    return [c.folder stringByAppendingPathComponent:c.listing.folders[r]];
}
// Rows and their kinds: subfolders (dimmed: one Finder can't open, the dragged folder or one inside it), "N more folders" or "More items" last
// when the listing's bounds left some out; a folder without subfolders: its slot, then its newest files and "N more", "More items" or "Empty".
static NSData *DMNCKinds(DMNCListing *l, NSString *folder, DMFDrag *d, NSInteger *rows, BOOL *files) {
    NSMutableData *k = [NSMutableData data];
    if (l.folders.count) {
        *files = NO;
        // (a dragged folder can't go into itself: its own row is dimmed, and every row when the column is inside it -- one look per item)
        BOOL allOff = NO; NSMutableSet<NSString *> *off = [NSMutableSet set]; NSString *rf = DMFinderReal(folder);
        for (DMFinderItem *it in d.items) {
            if (!it.dir) continue;
            if (DMFinderIntoItself(it.path, folder)) allOff = YES;
            else if ([DMFinderReal(it.path.stringByDeletingLastPathComponent) isEqualToString:rf]) [off addObject:it.path.lastPathComponent];
        }
        for (NSUInteger i = 0; i < l.folders.count; i++) {
            unsigned char kind = allOff || [l.locked[i] boolValue] || (off.count && [off containsObject:l.folders[i]]) ? MSBD_NC_ROW_OFF : MSBD_NC_ROW_FOLDER;
            [k appendBytes:&kind length:1];
        }
        unsigned char m = MSBD_NC_ROW_MORE;   // ("N more folders", or "More items": a plain row, a release on it drops into this column's folder)
        if (MSBDNCMoreRow(0, l.readInPart, l.folders.count, l.folderCount) != MSBD_NC_MORE_NONE) [k appendBytes:&m length:1];
    } else {
        *files = YES;
        unsigned char s = MSBD_NC_ROW_SLOT, f = MSBD_NC_ROW_FILE, m = MSBD_NC_ROW_MORE;
        [k appendBytes:&s length:1];
        for (NSUInteger i = 0; i < l.files.count; i++) [k appendBytes:&f length:1];
        if (MSBDNCMoreRow(1, l.readInPart, l.files.count, l.fileCount) != MSBD_NC_MORE_NONE) [k appendBytes:&m length:1];   // ("N more", "More items", or "Empty")
    }
    *rows = (NSInteger)k.length;
    return k;
}
static UIFont *DMNCFont(void) { return [UIFont systemFontOfSize:DMNCTextPt()]; }
static UIFont *DMNCDateFont(void) { return [UIFont systemFontOfSize:DMNCTextPt() - 2.0]; }
static CGFloat DMNCIconSide(void) { return round(DMNCRowH() * 0.62); }
static NSString *DMNCDateText(NSDate *d) {
    static NSDateFormatter *day, *time, *year; static dispatch_once_t once;
    dispatch_once(&once, ^{
        day = [NSDateFormatter new]; day.dateFormat = [NSDateFormatter dateFormatFromTemplate:@"dMMM" options:0 locale:[NSLocale currentLocale]];
        year = [NSDateFormatter new]; year.dateFormat = [NSDateFormatter dateFormatFromTemplate:@"dMMMyy" options:0 locale:[NSLocale currentLocale]];
        time = [NSDateFormatter new]; time.dateStyle = NSDateFormatterNoStyle; time.timeStyle = NSDateFormatterShortStyle;
    });
    NSCalendar *cal = [NSCalendar currentCalendar];
    if ([cal isDateInToday:d]) return [time stringFromDate:d];
    return [cal component:NSCalendarUnitYear fromDate:d] == [cal component:NSCalendarUnitYear fromDate:[NSDate date]] ? [day stringFromDate:d] : [year stringFromDate:d];
}
static NSString *DMNCDraggedTitle(DMFDrag *d) {
    if (d.items.count != 1) return [NSString stringWithFormat:@"%lu items", (unsigned long)d.items.count];
    DMFinderItem *it = d.items.firstObject; return it.display.length ? it.display : it.name;
}
// What a column's last row says (MSBDNCMoreRow: "N more", "N more folders", "More items", "Empty").
static NSString *DMNCMoreText(DMNCListing *l, BOOL files) {
    unsigned long shown = files ? l.files.count : l.folders.count, total = files ? l.fileCount : l.folderCount;
    switch (MSBDNCMoreRow(files, l.readInPart, shown, total)) {
        case MSBD_NC_MORE_ITEMS: return @"More items";
        case MSBD_NC_MORE_EMPTY: return @"Empty";
        case MSBD_NC_MORE_COUNT: return files ? [NSString stringWithFormat:@"%lu more", total - shown] : total - shown == 1 ? @"1 more folder" : [NSString stringWithFormat:@"%lu more folders", total - shown];
        default: return @"";
    }
}
// The width for these names (the 40 longest measured, picked in one pass: a column of a thousand rows is neither measured name by name nor
// sorted on the main thread), within macOS's menu widths.
static CGFloat DMNCWidth(DMNCListing *l, BOOL files) {
    NSArray<NSString *> *names = files ? l.files : l.folders;
    double lens[40]; int idx[40], have = 0;
    for (NSUInteger i = 0; i < names.count && i < (NSUInteger)INT_MAX; i++) MSBDNCKeepTop(lens, idx, &have, 40, (double)names[i].length, (int)i);
    NSDictionary *at = @{NSFontAttributeName: DMNCFont()};
    CGFloat w = 0; for (int i = 0; i < have; i++) w = MAX(w, ceil([names[(NSUInteger)idx[i]] sizeWithAttributes:at].width));
    if (files) w = MAX(w, 120.0);
    CGFloat k = DMNCTextPt() / 14.0;
    CGFloat right = files ? 10.0 + ceil([@"30 Sept 26" sizeWithAttributes:@{NSFontAttributeName: DMNCDateFont()}].width) : 10.0 + 10.0 * k;
    return MIN(300.0 * k, MAX(170.0 * k, 12.0 + DMNCIconSide() + 7.0 + w + right + 14.0));
}
static DMNCRowView *DMNCMakeRow(CGFloat w) {
    CGFloat rh = DMNCRowH(), side = DMNCIconSide();
    DMNCRowView *v = [[DMNCRowView alloc] initWithFrame:CGRectMake(0, 0, w, rh)];
    v.userInteractionEnabled = NO; v.row = -1;
    v.fill = [[UIView alloc] initWithFrame:CGRectInset(v.bounds, 5.0, 0.0)];
    v.fill.layer.cornerRadius = 5.0; v.fill.layer.cornerCurve = kCACornerCurveContinuous;
    [v addSubview:v.fill];
    v.icon = [[UIImageView alloc] initWithFrame:CGRectMake(12.0, (rh - side) / 2.0, side, side)];
    v.icon.contentMode = UIViewContentModeScaleAspectFit;
    [v addSubview:v.icon];
    v.chevron = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"chevron.right" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:DMNCTextPt() * 0.72 weight:UIImageSymbolWeightSemibold]]];
    v.chevron.contentMode = UIViewContentModeCenter;
    v.chevron.frame = CGRectMake(w - 14.0 - 10.0, 0, 10.0, rh);
    [v addSubview:v.chevron];
    v.name = [[UILabel alloc] initWithFrame:CGRectZero]; v.name.font = DMNCFont(); v.name.lineBreakMode = NSLineBreakByTruncatingMiddle;
    [v addSubview:v.name];
    v.date = [[UILabel alloc] initWithFrame:CGRectZero]; v.date.font = DMNCDateFont(); v.date.textAlignment = NSTextAlignmentRight;
    [v addSubview:v.date];
    return v;
}
static UIColor *DMNCPathFill(void) {   // (the open path's rows: a muted fill, as macOS keeps a submenu's parent item lit)
    return [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *tc) {
        return tc.userInterfaceStyle == UIUserInterfaceStyleDark ? [UIColor colorWithWhite:1.0 alpha:0.16] : [UIColor colorWithWhite:0.0 alpha:0.10];
    }];
}
// One row of column k shown in a pooled view: its picture, name, date or chevron, and its look (lit, on the path, plain, dimmed).
static void DMNCBindRow(DMNCColumnView *c, int k, DMNCRowView *v, NSInteger r) {
    DMNCListing *l = c.listing;
    int kind = r >= 0 && r < c.rows ? ((const unsigned char *)c.kinds.bytes)[r] : -1;
    CGFloat w = v.bounds.size.width, rh = v.bounds.size.height, side = DMNCIconSide();
    int look = kind == MSBD_NC_ROW_SLOT ? 0 : MSBDNCRowLook(&gNC, k, (int)r);
    BOOL slotFill = kind == MSBD_NC_ROW_SLOT && c.slotFilled, slotLit = kind == MSBD_NC_ROW_SLOT && !c.slotFilled && c.slotShown;
    NSUInteger key = ((NSUInteger)(r + 1) << 12) | ((NSUInteger)(look + 1) << 8) | ((NSUInteger)slotFill << 6) | ((NSUInteger)slotLit << 5) | ((NSUInteger)c.slotShown << 4)
                   | ((NSUInteger)(gNCRoot.overrideUserInterfaceStyle == UIUserInterfaceStyleDark) << 3);
    if (v.row == r && v.boundKey == key) return;   // (nothing it shows changed: a move over the same rows costs nothing here)
    v.row = r; v.boundKey = key;
    v.hidden = kind < 0 || (kind == MSBD_NC_ROW_SLOT && !c.slotShown && !c.slotFilled);
    v.fill.backgroundColor = look == 2 || slotFill ? [UIColor systemBlueColor] : look == 1 ? DMNCPathFill() : [UIColor clearColor];
    v.fill.layer.borderWidth = slotLit ? 1.5 : 0.0;
    v.fill.layer.borderColor = [[UIColor systemBlueColor] resolvedColorWithTraitCollection:gNCRoot.traitCollection].CGColor;
    BOOL lit = look == 2 || slotFill;
    UIColor *text = look < 0 ? [UIColor tertiaryLabelColor] : lit ? [UIColor whiteColor] : [UIColor labelColor];
    v.name.textColor = text;
    v.date.textColor = lit ? [UIColor colorWithWhite:1.0 alpha:0.85] : [UIColor secondaryLabelColor];
    v.chevron.tintColor = look < 0 ? [UIColor tertiaryLabelColor] : lit ? [UIColor whiteColor] : [UIColor secondaryLabelColor];
    v.icon.alpha = look < 0 ? 0.45 : 1.0;
    v.chevron.hidden = c.files || kind != MSBD_NC_ROW_FOLDER || k + 1 >= MSBD_NC_MAXCOLS;
    v.date.hidden = !c.files || kind == MSBD_NC_ROW_MORE;
    CGFloat left = 12.0 + side + 7.0, right = c.files ? 10.0 + 64.0 : 14.0 + 10.0 + 6.0;
    v.name.frame = CGRectMake(left, 0, w - left - right, rh);
    v.date.frame = CGRectMake(w - 14.0 - 64.0, 0, 64.0, rh);
    v.icon.hidden = kind == MSBD_NC_ROW_MORE;
    if (kind == MSBD_NC_ROW_FOLDER || kind == MSBD_NC_ROW_OFF) {
        BOOL locked = r < (NSInteger)l.locked.count && [l.locked[r] boolValue];
        v.icon.image = locked ? [UIImage systemImageNamed:@"lock.fill"] : DMFinderFolderPicture(side);
        v.icon.tintColor = [UIColor systemGrayColor];
        v.name.text = r < (NSInteger)l.folders.count ? l.folders[r] : @"";
    } else if (kind == MSBD_NC_ROW_FILE) {
        NSInteger i = r - 1;
        NSString *n = i >= 0 && i < (NSInteger)l.files.count ? l.files[i] : @"";
        DMFinderItem *it = [DMFinderItem new]; it.name = n; it.path = [c.folder stringByAppendingPathComponent:n];
        v.icon.image = DMFinderIcon(it, side);
        v.name.text = n;
        v.date.text = i >= 0 && i < (NSInteger)l.fileDates.count ? DMNCDateText(l.fileDates[i]) : @"";
    } else if (kind == MSBD_NC_ROW_MORE) {
        v.name.text = DMNCMoreText(l, c.files);
        v.name.textColor = [UIColor tertiaryLabelColor];
        v.name.frame = CGRectMake(12.0, 0, w - 24.0, rh);
        v.hidden = v.hidden || (c.files && MSBDNCMoreRow(1, l.readInPart, l.files.count, l.fileCount) == MSBD_NC_MORE_EMPTY && (c.slotShown || c.slotFilled));   // ("Empty" gives way to the slot)
    } else if (kind == MSBD_NC_ROW_SLOT) {
        v.icon.image = slotFill ? c.slotIcon : nil;
        v.name.text = slotFill ? (c.slotTitle ?: @"") : @"";
        v.date.text = slotFill ? @"Now" : @"";
        v.date.hidden = !slotFill;
    }
}
// The rows on screen bound to the pool (a column of thousands keeps only its visible rows as views), the scroll arrows, the slot.
static void DMNCLayoutColumn(int k) {
    if (k < 0 || k >= (int)gNCCols.count || k >= gNC.depth) return;
    DMNCColumnView *c = gNCCols[k]; MSBDNCCol *m = &gNC.col[k];
    CGFloat rh = DMNCRowH(), w = c.bounds.size.width;
    CGFloat shift = c.files && !(c.slotShown || c.slotFilled) ? rh : 0.0;   // (a files column without its slot: the slot row is above the top)
    CGFloat scroll = c.files ? shift : m->scroll;
    NSInteger first = MAX(0, (NSInteger)floor((scroll - kDMNCPad) / rh)), last = MIN(c.rows - 1, (NSInteger)ceil((scroll + c.bounds.size.height) / rh));
    NSInteger need = MAX(0, last - first + 1);
    while ((NSInteger)c.pool.count < need) { DMNCRowView *v = DMNCMakeRow(w); [c.clip addSubview:v]; [c.pool addObject:v]; }
    for (NSInteger i = 0; i < (NSInteger)c.pool.count; i++) {
        DMNCRowView *v = c.pool[i];
        if (i >= need) { v.hidden = YES; v.row = -1; v.boundKey = 0; continue; }
        NSInteger r = first + i;
        v.frame = CGRectMake(0, kDMNCPad + r * rh - scroll, w, rh);
        DMNCBindRow(c, k, v, r);
    }
    BOOL scrolls = MSBDNCScrolls(m);
    c.upArrow.hidden = !scrolls || m->scroll <= 0.0;
    c.downArrow.hidden = !scrolls || m->scroll >= m->contentH - m->frame.h - 0.5;
}
static UIImageView *DMNCArrow(NSString *sym, CGRect f) {
    UIImageView *a = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:sym withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:10.0 weight:UIImageSymbolWeightBold]]];
    a.frame = f; a.contentMode = UIViewContentModeCenter; a.tintColor = [UIColor secondaryLabelColor]; a.hidden = YES;
    return a;
}
static DMNCColumnView *DMNCMakeColumn(int k, UIView *host) {
    MSBDNCCol *m = &gNC.col[k];
    CGRect f = DMNCToHost(host, DMNCCG(m->frame));
    DMNCColumnView *c = [[DMNCColumnView alloc] initWithFrame:f];
    c.userInteractionEnabled = NO;
    c.layer.shadowColor = [UIColor blackColor].CGColor; c.layer.shadowOpacity = 0.35; c.layer.shadowRadius = 16.0; c.layer.shadowOffset = CGSizeMake(0, 8);
    c.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:c.bounds cornerRadius:10.0].CGPath;
    c.panel = DMMakeBlur(10.0);   // (our menus' panel: the system material, light or dark with the appearance)
    c.panel.frame = c.bounds; c.panel.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [c addSubview:c.panel];
    c.clip = [[UIView alloc] initWithFrame:c.bounds]; c.clip.clipsToBounds = YES; c.clip.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [c.panel.contentView addSubview:c.clip];
    c.pool = [NSMutableArray array];
    c.upArrow = DMNCArrow(@"chevron.up", CGRectMake(0, 0, f.size.width, kMSBDNCScrollZone));
    c.downArrow = DMNCArrow(@"chevron.down", CGRectMake(0, f.size.height - kMSBDNCScrollZone, f.size.width, kMSBDNCScrollZone));
    c.downArrow.autoresizingMask = UIViewAutoresizingFlexibleTopMargin;
    [c.panel.contentView addSubview:c.upArrow]; [c.panel.contentView addSubview:c.downArrow];
    DMFDNoTouches(c);
    return c;
}
// A files column's frame for its slot shown or not (the column grows by a row at its bottom when the slot comes, as in KT's reference).
static void DMNCFitFilesColumn(int k) {
    DMNCColumnView *c = gNCCols[k]; MSBDNCCol *m = &gNC.col[k];
    CGFloat rh = DMNCRowH();
    NSInteger shown = c.rows - (c.slotShown || c.slotFilled ? 0 : 1);
    CGFloat h = MIN(gNC.area.h, kDMNCPad * 2.0 + rh * MAX((NSInteger)1, shown));
    CGFloat y = MSBDNCClamp(c.filesTop, gNC.area.y, gNC.area.y + gNC.area.h - h);
    if (fabs(m->frame.h - h) < 0.5 && fabs(m->frame.y - y) < 0.5) return;
    m->frame.h = h; m->frame.y = y; m->contentH = h;
    UIView *host = gNCRoot.superview;
    CGRect f = DMNCToHost(host, DMNCCG(m->frame));
    [UIView animateWithDuration:0.12 animations:^{ c.frame = f; }];
    c.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, f.size.width, f.size.height) cornerRadius:10.0].CGPath;
}

// ---- the look of everything shown ----
static void DMNCRefresh(void) {
    if (!gNCRoot) return;
    UIUserInterfaceStyle st = MSBDCCCore_DMSystemInterfaceStyle();
    if (gNCRoot.overrideUserInterfaceStyle != st) {
        gNCRoot.overrideUserInterfaceStyle = st;
        DMLog([NSString stringWithFormat:@"[nestedfolders] the menus follow the appearance (%@)", st == UIUserInterfaceStyleDark ? @"dark" : @"light"]);
    }
    for (int k = 0; k < (int)gNCCols.count && k < gNC.depth; k++) {
        DMNCColumnView *c = gNCCols[k];
        if (c.files && !c.slotFilled) {
            BOOL want = MSBDNCSlotLit(&gNC, k);
            if (want != c.slotShown) { c.slotShown = want; DMNCFitFilesColumn(k); }
        }
        DMNCLayoutColumn(k);
    }
}
// The drag's picture shrinks to about a row's height over the menus (it would cover the rows) and grows back off them.
static void DMNCTileScale(DMFDrag *d, CGPoint sp, BOOL small) {
    UIView *tile = d.tile;
    if (!tile) return;
    CGFloat side = MAX(tile.bounds.size.width, tile.bounds.size.height);
    CGFloat s = small && side > 1.0 ? MIN(1.0, DMNCRowH() * 1.6 / side) : 1.0;
    if (fabs(s - gFDTileScale) < 0.01) return;
    gFDTileScale = s;
    [UIView animateWithDuration:0.15 delay:0 options:UIViewAnimationOptionBeginFromCurrentState animations:^{ tile.transform = CGAffineTransformMakeScale(s, s); DMFDPlaceTile(d, sp); } completion:nil];
}
// A drag from a Finder window has its picture in the native layer, under our menu window: it moves up, above the menus (as over the Dock).
static void DMNCTileAbove(DMFDrag *d, UIView *host, CGPoint sp) {
    UIView *tile = d.tile;
    if (!tile || tile.superview == host) return;
    [tile removeFromSuperview];
    [host addSubview:tile];
    DMFDNoTouches(tile);
    DMFDPlaceTile(d, sp);
}

// ---- open, close, the timer ----
static void DMNCSchedule(void);
static void DMNCClose(BOOL fade, NSString *why) {
    [gNCTimer invalidate]; gNCTimer = nil; gNCTimerAt = 0;
    DMNCCancelListings(nil);   // (cancel on leave: what is still being read for these menus stops; what was read stays for this drag)
    BOOL wasOpen = gNC.state == MSBD_NC_OPEN;
    CGPoint last = CGPointMake(gNC.lastX, gNC.lastY);
    MSBDNCReset(&gNC);
    gNCDropping = NO;
    UIView *root = gNCRoot; gNCRoot = nil; gNCCols = nil;
    DMFDrag *d = gNCDrag;
    if (d && !d.finished) DMNCTileScale(d, last, NO);
    if (!root) return;
    if (wasOpen || why) DMLog([NSString stringWithFormat:@"[nestedfolders] the menus close (%@)", why ?: @"-"]);
    void (^gone)(void) = ^{
        [root removeFromSuperview];
        if (!gOverlay && gMenuWindow && !DMFDPictureInMenuWindow()) gMenuWindow.hidden = YES;   // (shown for the menus or the picture only)
    };
    if (!fade) { gone(); return; }
    [UIView animateWithDuration:0.15 animations:^{ root.alpha = 0.0; } completion:^(BOOL f) { gone(); }];
}
static void DMNCTimerFired(void);
// The one timer, set for the model's next due time only (MSBDNCDue: none while still, none while a listing is awaited -- its arrival ticks).
static void DMNCSchedule(void) {
    double due = MSBDNCDue(&gNC, CACurrentMediaTime(), DMNCCached(gNCAnchorDir) != nil);
    if (due < 0.0) { [gNCTimer invalidate]; gNCTimer = nil; gNCTimerAt = 0; return; }
    CFTimeInterval at = CACurrentMediaTime() + due;
    if (gNCTimer && fabs(at - gNCTimerAt) < 0.004) return;
    [gNCTimer invalidate];
    gNCTimerAt = at;
    gNCTimer = [NSTimer timerWithTimeInterval:MAX(0.001, due) repeats:NO block:^(NSTimer *t) { if (t == gNCTimer) { gNCTimer = nil; gNCTimerAt = 0; DMNCTimerFired(); } }];
    [[NSRunLoop mainRunLoop] addTimer:gNCTimer forMode:NSRunLoopCommonModes];
}
static UIView *DMNCRootIn(UIView *host) {
    if (gNCRoot && gNCRoot.superview == host) return gNCRoot;
    [gNCRoot removeFromSuperview];
    gNCRoot = [[UIView alloc] initWithFrame:host.bounds];
    gNCRoot.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    gNCRoot.userInteractionEnabled = NO;
    gNCRoot.overrideUserInterfaceStyle = MSBDCCCore_DMSystemInterfaceStyle();   // (every menu of ours: Settings > Display & Brightness)
    DMFDNoTouches(gNCRoot);
    DMFDrag *d = gNCDrag;
    if (d.tile.superview == host) [host insertSubview:gNCRoot belowSubview:d.tile]; else [host addSubview:gNCRoot];
    gNCHostSize = host.bounds.size;
    gNCCols = [NSMutableArray array];
    return gNCRoot;
}
static void DMNCAddColumn(int k, DMNCListing *l, NSString *folder, NSData *kinds, NSInteger rows, BOOL files) {
    UIView *host = gNCRoot.superview;
    while ((int)gNCCols.count > k) { [gNCCols.lastObject removeFromSuperview]; [gNCCols removeLastObject]; }
    DMNCColumnView *c = DMNCMakeColumn(k, host);
    c.listing = l; c.folder = folder; c.kinds = kinds; c.rows = rows; c.files = files;
    [gNCRoot addSubview:c];
    [gNCCols addObject:c];
    if (files) {   // (without its slot until the point is in it: a row shorter)
        c.filesTop = gNC.col[k].frame.y; DMNCFitFilesColumn(k);
        CGRect f = DMNCToHost(host, DMNCCG(gNC.col[k].frame));
        [c.layer removeAllAnimations]; c.frame = f;
        c.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, f.size.width, f.size.height) cornerRadius:10.0].CGPath;
    }
}
static void DMNCOpenFirstNow(void) {
    DMFDrag *d = gNCDrag; DMNCListing *l = DMNCCached(gNCAnchorDir);
    UIView *anchor = gNCAnchor, *host = DMMenuHost();
    if (!d || d.finished || !l || !anchor.window || !host) { DMNCClose(NO, @"the folder or the drag is gone"); return; }
    if (gMenuWindow.hidden) gMenuWindow.hidden = NO;
    if (!gOverlay) DMFDHitTestsOpaque(gMenuWindow.layer, NO);
    CGPoint sp = CGPointMake(gNC.lastX, gNC.lastY);
    DMNCTileAbove(d, host, sp);
    // (the anchor and the room on the screen now: a turn or a Dock that moved since the hover began counts)
    gNC.anchor = DMNCR(CGRectInset(DMNCScreenRect(anchor), -4.0, -4.0));
    CGRect area = CGRectInset(DMUsableArea(), 4.0, 4.0);
    gNC.area = DMNCR(area);
    NSInteger rows = 0; BOOL files = NO;
    NSData *kinds = DMNCKinds(l, gNCAnchorDir, d, &rows, &files);
    CGFloat w = DMNCWidth(l, files), rh = DMNCRowH();
    MSBDNCOpenFirst(&gNC, w, MSBDNCColHeight(kDMNCPad, rh, (int)rows), kDMNCPad, rh, (int)rows, files, kinds.bytes);
    DMNCRootIn(host);
    DMNCAddColumn(0, l, gNCAnchorDir, kinds, rows, files);
    DM_FEATURE_MARK("finder-drag-nested-folders");
    [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight] impactOccurred];
    DMLog([NSString stringWithFormat:@"[nestedfolders] the menu opens beside the folder (%@, %ld rows, %@ of it, column %@)", gNCAnchorKind == 2 ? @"the Downloads stack" : @"a desktop icon",
           (long)rows, files ? @"files" : @"subfolders", NSStringFromCGRect(DMNCCG(gNC.col[0].frame))]);
    DMNCRefresh();
}
static void DMNCOpenChildNow(int k, int r) {
    NSString *folder = DMNCRowFolder(k, r);
    DMFDrag *d = gNCDrag;
    if (!folder || !d || d.finished) { gNC.pendCol = gNC.pendRow = -1; gNC.pendWait = 0; return; }
    DMNCListing *l = DMNCCached(folder);
    if (!l) {   // (not listed yet: no tick until it is -- MSBDNCWaitList --; its arrival opens the column if the row still waits for it)
        MSBDNCWaitList(&gNC);
        DMNCFetch(folder, ^(DMNCListing *x) { if (MSBDNCListed(&gNC, k, r)) DMNCTimerFired(); });
        return;
    }
    NSInteger rows = 0; BOOL files = NO;
    NSData *kinds = DMNCKinds(l, folder, d, &rows, &files);
    CGFloat w = DMNCWidth(l, files), rh = DMNCRowH();
    if (!MSBDNCOpenChild(&gNC, k, r, w, MSBDNCColHeight(kDMNCPad, rh, (int)rows), kDMNCPad, rh, (int)rows, files, kinds.bytes)) { gNC.pendCol = gNC.pendRow = -1; gNC.pendWait = 0; return; }
    DMNCAddColumn(k + 1, l, folder, kinds, rows, files);
    DMLog([NSString stringWithFormat:@"[nestedfolders] column %d opens (%ld rows, %@)", k + 1, (long)rows, files ? @"files" : @"subfolders"]);
    DMNCRefresh();
}
static void DMNCTimerFired(void) {
    DMFDrag *d = gNCDrag;
    if (!d || d.finished || gNCDropping) return;
#if DEBUG
    gNCTicks++;
#endif
    // (dt: the scroll step's time since the last tick, two frames' at most: nothing ticks while still, so the first step after a rest is no jump)
    CFTimeInterval now = CACurrentMediaTime(), dt = gNCLastTick > 0 ? MIN(1.0 / 30.0, now - gNCLastTick) : 1.0 / 60.0;
    gNCLastTick = now;
    int k = -1, r = -1;
    int act = MSBDNCTick(&gNC, now, DMNCCached(gNCAnchorDir) != nil, dt, &k, &r);
    if (act == MSBD_NC_DO_OPEN_FIRST) DMNCOpenFirstNow();
    else if (act == MSBD_NC_DO_OPEN_CHILD) DMNCOpenChildNow(k, r);
    else if (act == MSBD_NC_DO_CLOSE) {   // (the drag stayed off them kMSBDNCLeaveDelay: closed; its point is taken again -- resting on another
        CGPoint p = CGPointMake(gNC.lastX, gNC.lastY);   //  folder, that folder arms now: a still finger sends no move)
        DMNCClose(YES, @"the drag moved away from it");
        if (d == gFD && !d.finished) DMFinderDragMove(p, d.option);
        return;
    }
    else if (act == MSBD_NC_DO_SCROLLED) DMNCLayoutColumn(gNC.inCol);
    if (act != MSBD_NC_DO_SCROLLED) DMNCRefresh();
    DMNCSchedule();
}

// ---- from the drag (DMFinderDragMove / DMFinderDragEnd / DMFDFinish) ----
// Resting on a folder (instead of DMFDSpringIcon's Finder window, with the switch on): armed. NO when this icon has no menu (the switch off, the
// desktop's iPad icon -- On My iPad lists the apps' folders as Finder's own table does --, a drive being ejected): the window spring then.
static BOOL DMNCSpring(DMFDrag *d, UIView *icon, NSString *dir, CGPoint sp, int kind) {
    if (!icon || !dir.length || !DMFDOnIPad() || !DMNCSwitchOn()) return NO;
    if (kind == 1) {
        DMDesktopItemView *v = [icon isKindOfClass:[DMDesktopItemView class]] ? (DMDesktopItemView *)icon : nil;
        if (!v || [v.item.name isEqualToString:@MSBD_VOL_KEY_IPAD] || [dir isEqualToString:@"/var/empty"]) return NO;
    }
    if (gNC.state != MSBD_NC_IDLE && gNCAnchor == icon && gNCDrag == d) return YES;   // (armed or open for it already)
    if (gNC.state == MSBD_NC_OPEN && gNCDrag == d) return YES;   // (over another folder while the menus are open: off them, they wait out the
                                                                 //  leave delay as anywhere else -- passing over it on the way back kept them)
    if (gNC.state != MSBD_NC_IDLE || gNCRoot) DMNCClose(YES, @"another folder");
    gNCDrag = d; gNCAnchor = icon; gNCAnchorDir = dir; gNCAnchorKind = kind; gNCLastTick = 0;
    MSBDNCArm(&gNC, DMNCR(CGRectInset(DMNCScreenRect(icon), -4.0, -4.0)), DMNCR(CGRectInset(DMUsableArea(), 4.0, 4.0)), CACurrentMediaTime());
    MSBDNCMove(&gNC, sp.x, sp.y, CACurrentMediaTime());
    DMNCFetch(dir, ^(DMNCListing *l) { if (gNC.state == MSBD_NC_ARMED && gNCDrag == d) DMNCTimerFired(); });   // (listed while the delay runs)
    DMNCSchedule();
    return YES;
}
// A move of the drag. YES: the menus took it (on a column, in the gaps, on the folder while open); NO: the drag's own rules go on (and an armed
// folder the point left is disarmed).
static BOOL DMNCDragMove(DMFDrag *d, CGPoint sp, BOOL option) {
    if (gNC.state == MSBD_NC_IDLE || gNCDropping) return NO;
    if (d != gNCDrag) { DMNCClose(NO, @"another drag"); return NO; }
    CFTimeInterval now = CACurrentMediaTime();
    if (gNC.state == MSBD_NC_ARMED) {
        MSBDNCMove(&gNC, sp.x, sp.y, now);
        if (gNC.inCol != -2) { MSBDNCReset(&gNC); DMNCCancelListings(nil); DMNCSchedule(); }   // (off the folder before its menu: nothing opens, its listing stops)
        return NO;
    }
    if (gNCRoot && !CGSizeEqualToSize(gNCRoot.superview.bounds.size, gNCHostSize)) { DMNCClose(NO, @"the screen turned"); return NO; }
    int wasHot = gNC.hotCol * 1000 + gNC.hotRow;
    MSBDNCMove(&gNC, sp.x, sp.y, now);
    int col = -1, row = -1, hit = MSBDNCHit(&gNC, sp.x, sp.y, &col, &row);
    if (gNC.hotCol * 1000 + gNC.hotRow != wasHot) {   // (another row lit: its folder is read before its delay ends; a row left stops being read)
        NSString *p = gNC.hotCol >= 0 ? DMNCRowFolder(gNC.hotCol, gNC.hotRow) : nil;
        DMNCCancelListings(p);
        if (p) DMNCFetch(p, nil);
    }
    DMNCTileScale(d, sp, hit == MSBD_NC_HIT_COL);
    DMNCRefresh();
    DMNCSchedule();
    if (hit == MSBD_NC_HIT_OUT) return NO;   // (away: the drag's own rules for the point while the menus wait kMSBDNCLeaveDelay)
    if (d.app) { DMFDSend(d, d.app, CGPointZero, 8); d.app = nil; d.scene = nil; }
    d.springFolder = nil;
    UIView *anchor = gNCAnchor;
    if (anchor) DMFDIconHover(d, anchor);   // (the folder stays lit while its menu is in use)
    if (hit == MSBD_NC_HIT_ANCHOR) { DMFDCheckDest(d, gNCAnchorDir, option); return YES; }
    if (hit == MSBD_NC_HIT_COL) {
        int k = -1, r = -1, t = MSBDNCTarget(&gNC, sp.x, sp.y, &k, &r);
        if (t == MSBD_NC_DROP_REFUSED) { d.checkedDest = nil; DMFDBadge(d, 0); }
        else { NSString *dest = t == MSBD_NC_DROP_ROW ? DMNCRowFolder(k, r) : DMNCFolderOf(k); if (dest) DMFDCheckDest(d, dest, option); }
    }
    return YES;
}
// The drop's feedback, then the menus fade: the slot takes the item's name and "Now" (a files column), or the row it went into blinks.
static void DMNCDropFeedback(int t, int k, int r, BOOL ok) {
    gNCDropping = YES;
    [gNCTimer invalidate]; gNCTimer = nil; gNCTimerAt = 0;
    if (ok && t == MSBD_NC_DROP_COLUMN && k >= 0 && k < (int)gNCCols.count && gNCCols[k].files) {
        DMNCColumnView *c = gNCCols[k]; DMFDrag *d = gNCDrag; DMFinderItem *first = d.items.firstObject;
        c.slotTitle = d ? DMNCDraggedTitle(d) : @""; c.slotIcon = first ? DMFinderIcon(first, DMNCIconSide()) : nil;
        c.slotFilled = YES; DMNCFitFilesColumn(k); DMNCLayoutColumn(k);
    } else if (ok && t == MSBD_NC_DROP_ROW && k >= 0 && k < (int)gNCCols.count) {
        DMNCColumnView *c = gNCCols[k];
        for (DMNCRowView *v in c.pool) if (v.row == r) {   // (the picked row's blink, MenuFeel.h's: off, then on)
            v.boundKey = 0; v.fill.backgroundColor = [UIColor clearColor]; v.name.textColor = [UIColor labelColor];
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.06 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ v.fill.backgroundColor = [UIColor systemBlueColor]; v.name.textColor = [UIColor whiteColor]; });
        }
    }
    UIView *root = gNCRoot;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((ok ? 0.45 : 0.05) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (gNCRoot != root) return;
        gNCDropping = NO;
        MSBDNCReset(&gNC); gNCRoot = nil; gNCCols = nil;
        [UIView animateWithDuration:0.2 animations:^{ root.alpha = 0.0; } completion:^(BOOL f) {
            [root removeFromSuperview];
            if (!gOverlay && gMenuWindow && !DMFDPictureInMenuWindow()) gMenuWindow.hidden = YES;
        }];
    });
}
// The release. YES: the menus took it (dropped into a folder of theirs, or refused there); NO: the drag's own rules (on the folder icon: into it,
// as before; anywhere else: what is there).
static BOOL DMNCDragEnd(DMFDrag *d, CGPoint sp, BOOL drop, BOOL option) {
    if (gNC.state == MSBD_NC_IDLE && !gNCRoot) return NO;
    if (d != gNCDrag || !drop || gNC.state != MSBD_NC_OPEN) { DMNCClose(gNC.state == MSBD_NC_OPEN, drop ? nil : @"the drag was let go"); return NO; }
    int k = -1, r = -1, t = MSBDNCTarget(&gNC, sp.x, sp.y, &k, &r);
    if (t == MSBD_NC_DROP_NOT_OURS || t == MSBD_NC_DROP_ANCHOR) { DMNCClose(YES, t == MSBD_NC_DROP_ANCHOR ? @"released on the folder: into it, as before" : @"released away from it"); return NO; }
    if (t == MSBD_NC_DROP_REFUSED) {
        DMLog(@"[nestedfolders] released on the dragged folder itself: refused (the picture goes back)");
        DMNCClose(YES, @"refused"); DMFDFinish(d, NO); return YES;
    }
    NSString *dest = t == MSBD_NC_DROP_ROW ? DMNCRowFolder(k, r) : DMNCFolderOf(k);
    if (!dest) { DMNCClose(YES, @"no folder there"); return NO; }
    d.option = option;
    BOOL copy = DMFDCopies(d, dest), ok = !DMFDNothingToDo(d, dest, copy) && DMFDMayDrop(d, dest, copy);
    DMLog([NSString stringWithFormat:@"[nestedfolders] released on %@ of column %d (level %d below the folder): %@", t == MSBD_NC_DROP_ROW ? @"a subfolder row" : @"the column", k, t == MSBD_NC_DROP_ROW ? k + 1 : k, ok ? (copy ? @"copied there" : @"moved there") : @"nothing to do there or not allowed"]);
    DMNCDropFeedback(t, k, r, ok);
    if (ok && d.tile) d.tile.hidden = YES;   // (the slot or the row shows where it went)
    if (gNCAnchorKind == 1) { if (d.app) DMFDSend(d, d.app, CGPointZero, 8); DMDesktopTakeDrop(d, sp, dest, YES); }
    else DMFDDropInto(d, dest, DMFDFromFinderWindow(d) ? d.from : DMFinderOps(), @"a folder in the Downloads stack's menu");
    return YES;
}
// The drag is over (any way): the menus go at once unless a drop's feedback is showing; the listings go with the drag.
static void DMNCDragFinished(DMFDrag *d) {
    gFDTileScale = 1.0;
    if (d != gNCDrag) return;
    if (!gNCDropping && (gNC.state != MSBD_NC_IDLE || gNCRoot)) DMNCClose(NO, @"the drag ended");
    DMNCCancelListings(nil);   // (also after a drop: nothing goes on being read for a drag that is over)
    gNCCache = nil; gNCDrag = nil; gNCAnchor = nil; gNCAnchorDir = nil;
}
// The watcher's tick (MSBDCoreInit.x, next to DMOverlayStyleFollow): a Light / Dark switch while the menus are open, at once. Nothing open: nothing.
MSBD_INTERNAL void MSBDFinderDropCascadeStyleFollow(void) { if (gNCRoot) DMNCRefresh(); }

#if DEBUG
// ncas_<what> (debug): a real drag through Finder's own code (no touches injected on the Home Screen), stepped to the menus' rows by name, so a
// device pass can watch every state. ncas_state | ncas_force:<-1|0|1> | ncas_lift:<desktop item>[,<another>] | ncas_paths:<path>[,<path>] |
// ncas_to:<where>|<ms> (where: icon:<desktop item>, stack, row:<col>:<n>, name:<col>:<folder name>, pad:<col>, files:<col>, xy:<x>,<y>, away, free) |
// ncas_opt:<0|1> | ncas_drop | ncas_cancel | ncas_bench:<folder> | ncas_closefolder:<folder> (its Finder windows only) |
// ncas_slowlist:<ms> (261c: every listing waits that long first, a slow drive; 0: off)
static CGPoint gNCTestAt; static BOOL gNCTestDesk, gNCTestOpt;
static DMDesktopItemView *DMNCTestDeskItem(NSString *name) {
    NSMutableArray *todo = gDesktop ? [NSMutableArray arrayWithObject:gDesktop] : [NSMutableArray array];
    while (todo.count) { UIView *x = todo.lastObject; [todo removeLastObject]; if ([x isKindOfClass:[DMDesktopItemView class]] && [((DMDesktopItemView *)x).item.name isEqualToString:name]) return (DMDesktopItemView *)x; [todo addObjectsFromArray:x.subviews]; }
    return nil;
}
static BOOL DMNCTestPoint(NSString *where, CGPoint *out) {
    NSArray *q = [where componentsSeparatedByString:@":"];
    NSString *kind = q.firstObject;
    if ([kind isEqualToString:@"icon"] && q.count >= 2) { DMDesktopItemView *v = DMNCTestDeskItem([[q subarrayWithRange:NSMakeRange(1, q.count - 1)] componentsJoinedByString:@":"]); if (!v) return NO; CGRect r = DMNCScreenRect(v); *out = CGPointMake(CGRectGetMidX(r), CGRectGetMinY(r) + r.size.height * 0.35); return YES; }
    if ([kind isEqualToString:@"stack"]) {
        Class c = NSClassFromString(@"DMDownloadsIconView");
        for (UIWindow *w in DMAllWindows()) { if (![NSStringFromClass([w class]) isEqualToString:@"SBFloatingDockWindow"] || w.hidden) continue;
            NSMutableArray *todo = [NSMutableArray arrayWithObject:w];
            while (todo.count) { UIView *v = todo.lastObject; [todo removeLastObject]; if (c && [v isKindOfClass:c] && !v.hidden) { CGRect r = DMNCScreenRect(v); *out = CGPointMake(CGRectGetMidX(r), CGRectGetMidY(r)); return YES; } [todo addObjectsFromArray:v.subviews]; } }
        return NO;
    }
    if ([kind isEqualToString:@"away"]) {   // (the area's corner farthest from the folder that is on no menu)
        CGRect a = CGRectInset(DMUsableArea(), 60, 60); CGPoint best = CGPointZero; double far = -1;
        CGPoint cs[4] = { {CGRectGetMinX(a), CGRectGetMinY(a)}, {CGRectGetMaxX(a), CGRectGetMinY(a)}, {CGRectGetMinX(a), CGRectGetMaxY(a)}, {CGRectGetMaxX(a), CGRectGetMaxY(a)} };
        for (int i = 0; i < 4; i++) { if (gNC.state == MSBD_NC_OPEN && MSBDNCHit(&gNC, cs[i].x, cs[i].y, NULL, NULL) != MSBD_NC_HIT_OUT) continue;
            double dd = hypot(cs[i].x - (gNC.anchor.x + gNC.anchor.w / 2), cs[i].y - (gNC.anchor.y + gNC.anchor.h / 2)); if (dd > far) { far = dd; best = cs[i]; } }
        if (far < 0) return NO;
        *out = best; return YES;
    }
    if ([kind isEqualToString:@"free"]) {   // (an empty spot of the desktop -- no app window, no icon within 40 pt, off the menus --, the farthest from the folder:
                                             //  a test that lets go or rests there never drops into, or opens, anything but its own data)
        CGRect a = CGRectInset(DMUsableArea(), 50, 50); CGPoint best = CGPointZero; double far = -1;
        SEL at = NSSelectorFromString(@"dm_itemViewAtScreen:");
        for (int i = 0; i <= 8; i++) for (int j = 0; j <= 6; j++) {
            CGPoint p = CGPointMake(CGRectGetMinX(a) + a.size.width * i / 8.0, CGRectGetMinY(a) + a.size.height * j / 6.0);
            if (gNC.state == MSBD_NC_OPEN && MSBDNCHit(&gNC, p.x, p.y, NULL, NULL) != MSBD_NC_HIT_OUT) continue;
            BOOL clear = gDesktop && [gDesktop respondsToSelector:at];
            for (int o = 0; o < 9 && clear; o++) {
                CGPoint t = CGPointMake(p.x + (o % 3 - 1) * 40.0, p.y + (o / 3 - 1) * 40.0);
                UIView *icon = nil; CGPoint sc; NSString *sid = nil;
                if (DMFDAppAt(t, &sc, &sid) || !DMDesktopFolderAt(t, &icon) || icon || ((UIView *(*)(id, SEL, CGPoint))objc_msgSend)(gDesktop, at, t)) clear = NO;
            }
            if (!clear) continue;
            double dd = hypot(p.x - (gNC.anchor.x + gNC.anchor.w / 2), p.y - (gNC.anchor.y + gNC.anchor.h / 2)); if (dd > far) { far = dd; best = p; }
        }
        if (far < 0) return NO;
        *out = best; return YES;
    }
    if ([kind isEqualToString:@"xy"] && q.count >= 2) { NSArray *xy = [q[1] componentsSeparatedByString:@","]; if (xy.count != 2) return NO; *out = CGPointMake([xy[0] doubleValue], [xy[1] doubleValue]); return YES; }
    int k = q.count >= 2 ? [q[1] intValue] : -1;
    if (k < 0 || k >= gNC.depth) return NO;
    MSBDNCCol *c = &gNC.col[k];
    CGFloat x = c->frame.x + c->frame.w * 0.45;
    if ([kind isEqualToString:@"pad"]) { *out = CGPointMake(x, c->frame.y + 2.0); return YES; }
    if ([kind isEqualToString:@"files"]) { *out = CGPointMake(x, c->frame.y + c->frame.h * 0.6); return YES; }
    int r = -1;
    if ([kind isEqualToString:@"row"] && q.count >= 3) r = [q[2] intValue];
    if ([kind isEqualToString:@"name"] && q.count >= 3 && k < (int)gNCCols.count) { NSString *n = [[q subarrayWithRange:NSMakeRange(2, q.count - 2)] componentsJoinedByString:@":"]; NSUInteger i = [gNCCols[k].listing.folders indexOfObject:n]; r = i == NSNotFound ? -1 : (int)i; }
    if (r < 0 || r >= c->rows) return NO;
    double top = MSBDNCRowTop(c, r);
    if (top < c->frame.y || top + c->rowH > c->frame.y + c->frame.h) { c->scroll = MSBDNCClamp(r * c->rowH - c->frame.h / 2.0, 0.0, c->contentH - c->frame.h); DMNCLayoutColumn(k); top = MSBDNCRowTop(c, r); }
    *out = CGPointMake(x, top + c->rowH / 2.0);
    return YES;
}
static void DMNCTest(NSString *spec) {
    NSRange colon = [spec rangeOfString:@":"];
    NSString *act = colon.location == NSNotFound ? spec : [spec substringToIndex:colon.location], *arg = colon.location == NSNotFound ? @"" : [spec substringFromIndex:colon.location + 1];
    DMFDrag *d = gFD;
    if ([act isEqualToString:@"state"]) {
        NSMutableString *cols = [NSMutableString string];
        for (int k = 0; k < gNC.depth; k++) [cols appendFormat:@" [%d: %@, %d rows%@, open row %d, scroll %.0f]", k, NSStringFromCGRect(DMNCCG(gNC.col[k].frame)), gNC.col[k].rows, gNC.col[k].files ? @" files" : @"", gNC.col[k].openRow, gNC.col[k].scroll];
        NSUInteger inFlight = 0; for (DMNCListing *l in gNCCache.allValues) if (!l.done) inFlight++;
        DMLog([NSString stringWithFormat:@"[ncas] state %d (switch %d, force %d), depth %d, lit %d/%d, in %d, leaving %d, timer %@, style %@, shown %d, menu window %@, drag %@, picture scale %.2f, listings %lu, in flight %lu, waiting %d, ticks %lu, listed %lu, stopped %lu, slow %d%@",
               gNC.state, DMNCSwitchOn(), gNCForce, gNC.depth, gNC.hotCol, gNC.hotRow, gNC.inCol, gNC.leaveAt > 0, gNCTimer ? @"set" : @"none",
               !gNCRoot ? @"-" : gNCRoot.overrideUserInterfaceStyle == UIUserInterfaceStyleDark ? @"dark" : @"light", gNCRoot != nil, gMenuWindow.hidden ? @"hidden" : @"shown",
               d ? (d.finished ? @"finished" : @"on") : @"none", gFDTileScale, (unsigned long)gNCCache.count, (unsigned long)inFlight, gNC.pendWait, gNCTicks, gNCListed, gNCStopped, gNCSlowListMs, cols]);
        return;
    }
    if ([act isEqualToString:@"force"]) { gNCForce = [arg intValue]; DMLog([NSString stringWithFormat:@"[ncas] switch forced to %d for tests (-1: the setting)", gNCForce]); return; }
    if ([act isEqualToString:@"slowlist"]) { gNCSlowListMs = MAX(0, MIN(60000, [arg intValue])); DMLog([NSString stringWithFormat:@"[ncas] every listing waits %d ms first (a slow drive, for tests; 0: off)", gNCSlowListMs]); return; }
    if ([act isEqualToString:@"opt"]) { gNCTestOpt = [arg boolValue]; return; }
    if ([act isEqualToString:@"closefolder"]) {   // (the Finder windows showing exactly that folder -- a test's own, opened by the old spring --, closed; no other)
        NSString *want = DMFinderReal(arg); int n = 0;
        for (DMNativeWindow *w in [gNativeWindows copy]) if ([w isKindOfClass:[DMFinderWindow class]] && [DMFinderReal(((DMFinderWindow *)w).path) isEqualToString:want]) { [w close]; n++; }
        DMLog([NSString stringWithFormat:@"[ncas] closefolder: %d Finder window(s) of that folder closed", n]);
        return;
    }
    if ([act isEqualToString:@"lift"]) {
        NSArray *names = [arg componentsSeparatedByString:@","];
        DMDesktopItemView *v = DMNCTestDeskItem(names.firstObject);
        if (!v || !gDesktop) { DMLog(@"[ncas] lift: no such desktop item"); return; }
        NSMutableArray *paths = [NSMutableArray array]; for (NSString *n in names) { DMDesktopItemView *x = DMNCTestDeskItem(n); if (x) [paths addObject:x.item.path]; }
        CGRect r = DMNCScreenRect(v); gNCTestAt = CGPointMake(CGRectGetMidX(r), CGRectGetMidY(r)); gNCTestDesk = YES;
        ((void (*)(id, SEL, id))objc_msgSend)(gDesktop, NSSelectorFromString(@"dm_select:"), paths);
        ((void (*)(id, SEL, CGPoint, id, BOOL))objc_msgSend)(gDesktop, NSSelectorFromString(@"dm_liftAt:held:option:"), gNCTestAt, v, NO);
        DMLog([NSString stringWithFormat:@"[ncas] lifted %lu desktop item(s) at %@: drag %@", (unsigned long)paths.count, NSStringFromCGPoint(gNCTestAt), gFD && !gFD.finished ? @"on" : @"NOT started"]);
        return;
    }
    if ([act isEqualToString:@"paths"]) {
        CGRect a = DMUsableArea(); gNCTestAt = CGPointMake(CGRectGetMidX(a), CGRectGetMidY(a)); gNCTestDesk = NO;
        BOOL ok = MSBDFinderDragBeginPaths([arg componentsSeparatedByString:@","], gNCTestAt, CGRectZero, nil);
        DMLog([NSString stringWithFormat:@"[ncas] drag of paths from %@: %@", NSStringFromCGPoint(gNCTestAt), ok ? @"on" : @"NOT started"]);
        return;
    }
    if ([act isEqualToString:@"to"]) {
        NSArray *q = [arg componentsSeparatedByString:@"|"];
        CGPoint end;
        if (!d || d.finished || !DMNCTestPoint(q.firstObject, &end)) { DMLog([NSString stringWithFormat:@"[ncas] to: %@", d && !d.finished ? @"no such place" : @"no drag"]); return; }
        double ms = q.count > 1 ? MAX(16.0, [q[1] doubleValue]) : 300.0;
        int steps = MAX(1, (int)(ms / 16.0));
        CGPoint start = gNCTestAt;
        gNCTestAt = end;
        for (int i = 1; i <= steps; i++) {
            CGFloat t = (CGFloat)i / steps, e = t * t * (3.0 - 2.0 * t);
            CGPoint p = CGPointMake(start.x + (end.x - start.x) * e, start.y + (end.y - start.y) * e);
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(i * 16.0 * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{ CFTimeInterval t0 = CACurrentMediaTime(); DMFinderDragMove(p, gNCTestOpt); DMFDRecMove(CACurrentMediaTime() - t0); });
        }
        DMLog([NSString stringWithFormat:@"[ncas] to %@ at %@ over %.0f ms", [q.firstObject componentsSeparatedByString:@":"].firstObject, NSStringFromCGPoint(end), ms]);
        return;
    }
    if ([act isEqualToString:@"drop"] || [act isEqualToString:@"cancel"]) {
        if (!d || d.finished) { DMLog(@"[ncas] drop: no drag"); return; }
        BOOL drop = [act isEqualToString:@"drop"];
        int k = -1, r = -1, t = MSBDNCTarget(&gNC, gNCTestAt.x, gNCTestAt.y, &k, &r);
        DMLog([NSString stringWithFormat:@"[ncas] %@ at %@: the menus' answer %d (column %d row %d)", drop ? @"drop" : @"let go", NSStringFromCGPoint(gNCTestAt), t, k, r]);
        DMFinderDragEnd(gNCTestAt, drop, gNCTestOpt);
        if (gNCTestDesk) ((void (*)(id, SEL))objc_msgSend)(gDesktop, NSSelectorFromString(@"dm_dragEnded"));
        return;
    }
    if ([act isEqualToString:@"bench"]) {   // (a folder's listing off the main thread, then its column made on it: the main thread's share)
        NSString *path = arg;
        DMNCListing *l = [DMNCListing new]; l.path = path;
        dispatch_async(DMNCQueue(), ^{
            DMNCList(l);
            dispatch_async(dispatch_get_main_queue(), ^{
                l.done = YES;
                CFTimeInterval t0 = CACurrentMediaTime();
                NSInteger rows = 0; BOOL files = NO; DMFDrag *dd = [DMFDrag new];
                NSData *kinds = DMNCKinds(l, path, dd, &rows, &files);
                CGFloat w = DMNCWidth(l, files);
                CFTimeInterval t1 = CACurrentMediaTime();
                MSBDNC save = gNC; MSBDNCArm(&gNC, DMNCR(CGRectMake(900, 60, 80, 90)), DMNCR(CGRectInset(DMUsableArea(), 4, 4)), t0);
                MSBDNCOpenFirst(&gNC, w, MSBDNCColHeight(kDMNCPad, DMNCRowH(), (int)rows), kDMNCPad, DMNCRowH(), (int)rows, files, kinds.bytes);
                UIView *host = DMMenuHost(); NSMutableArray *saveCols = gNCCols; UIView *saveRoot = gNCRoot; gNCCols = [NSMutableArray array];
                DMNCColumnView *c = DMNCMakeColumn(0, host); c.listing = l; c.folder = path; c.kinds = kinds; c.rows = rows; c.files = files; [gNCCols addObject:c];
                gNCRoot = [UIView new];
                DMNCLayoutColumn(0);
                CFTimeInterval t2 = CACurrentMediaTime();
                for (int i = 0; i < 60; i++) { gNC.col[0].scroll = MSBDNCClamp(gNC.col[0].scroll + 12.0 * DMNCRowH() / 60.0, 0, gNC.col[0].contentH - gNC.col[0].frame.h); DMNCLayoutColumn(0); }
                CFTimeInterval t3 = CACurrentMediaTime();
                DMLog([NSString stringWithFormat:@"[ncas] bench: listing %.1f ms off the main thread (%lu subfolders, %lu shown, %lu files, %lu items read%@); on the main thread: kinds + width %.1f ms, column %.1f ms (%lu row views for %ld rows, last row '%@'), 60 scroll steps %.1f ms (%.2f ms each)",
                       l.took * 1000.0, (unsigned long)l.folderCount, (unsigned long)l.folders.count, (unsigned long)l.fileCount, (unsigned long)l.read, l.readInPart ? @", the cap" : @"", (t1 - t0) * 1000.0, (t2 - t1) * 1000.0, (unsigned long)c.pool.count, (long)rows,
                       rows > 0 && ((const unsigned char *)kinds.bytes)[rows - 1] == MSBD_NC_ROW_MORE ? DMNCMoreText(l, files) : @"-", (t3 - t2) * 1000.0, (t3 - t2) * 1000.0 / 60.0]);
                gNC = save; gNCCols = saveCols; gNCRoot = saveRoot;
            });
        });
        return;
    }
    DMLog([NSString stringWithFormat:@"[ncas] unknown %@", act]);
}
MSBD_INTERNAL void MSBDFinderDropCascadeTest(NSString *spec) { DMNCTest(spec); }
#endif
// ==== END SECTION: DropCascade.h ====
#if DEBUG
// fdragto_<name>|<x>,<y> (debug): that item of the front Finder window dragged as a finger drags it -- lifted at the window's centre, moved in 12
// steps to that screen point, dropped there by the drop's own rules (the desktop, a folder on it, the Dock's Downloads stack, a Finder window, an app).
static void DMFinderTestDragTo(NSString *spec) {
    NSArray *q = [spec componentsSeparatedByString:@"|"], *xy = q.count == 2 ? [q[1] componentsSeparatedByString:@","] : nil;
    DMFinderWindow *f = DMFinderFront(); DMFinderItem *it = nil;
    for (DMFinderItem *x in (f && xy.count == 2 ? DMFinderList(f.path, NO, NULL) : @[])) if ([x.name isEqualToString:q[0]]) it = x;
    if (!it) { DMLog([NSString stringWithFormat:@"[finder] test drag to: %@", xy.count == 2 ? @"no front Finder window with that item" : @"want <name>|<x>,<y>"]); return; }
    CGPoint start = [f convertPoint:CGPointMake(CGRectGetMidX(f.bounds), CGRectGetMidY(f.bounds)) toCoordinateSpace:f.window.screen.coordinateSpace], end = CGPointMake([xy[0] doubleValue], [xy[1] doubleValue]);
    DMLog([NSString stringWithFormat:@"[finder] test drag to %@: %@ (path %@, kind %@)", NSStringFromCGPoint(end), it.name, it.path, it.kind]);
    DMFinderDragBegin(f, @[it], start);
    for (int k = 1; k <= 14; k++) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(k * 0.05 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        CGFloat t = MIN(1.0, k / 12.0);
        if (k < 14) DMFinderDragMove(CGPointMake(start.x + (end.x - start.x) * t, start.y + (end.y - start.y) * t), NO);
        else DMFinderDragEnd(end, YES, NO);
    });
}
#endif

// ---- Share (a Mac-style Share menu of our own) ----------------------------------------------------------------------------------------------
// The system share sheet cannot work from SpringBoard's windows (see the note at -getInfo:), so Share lists apps and hands the items to the chosen
// one the way a drag onto its window does: dropped in the middle of the app's window (the app opened first when it has none), through the app's
// own drop handling -- what the app then does with it is the app's own (Notes: into the open note).
static UIView *DMFDSceneViewOf(NSString *bundle, NSString **sceneIdent) {   // the app's front-most scene picture on screen (its window's content), or nil
    NSArray *wins = [DMAllWindows() sortedArrayUsingComparator:^NSComparisonResult(UIWindow *a, UIWindow *b) { return a.windowLevel > b.windowLevel ? NSOrderedAscending : a.windowLevel < b.windowLevel ? NSOrderedDescending : NSOrderedSame; }];
    for (UIWindow *w in wins) {
        if (w.hidden || w.alpha < 0.01 || w == gNativeLayer) continue;
        NSMutableArray *stack = [NSMutableArray arrayWithObject:w];
        while (stack.count) {
            UIView *v = stack.lastObject; [stack removeLastObject];
            if (v.hidden || v.alpha < 0.01) continue;
            NSString *cn = NSStringFromClass([v class]);
            if ([cn isEqualToString:@"_UIScenePresentationView"] || [cn isEqualToString:@"_UISceneLayerHostContainerView"]) {
                id scene = DMFDSceneOfView(v);
                if ([DMBundleOfSceneID(scene) isEqualToString:bundle] && v.bounds.size.width > 100) { if (sceneIdent) *sceneIdent = DMFDSceneIdent(scene); return v; }
                continue;
            }
            for (UIView *c in v.subviews) [stack addObject:c];   // (front-most first)
        }
    }
    return nil;
}
// Apps that take files: Notes, Mail, Messages and Files, and any app that says it opens documents (its Info.plist's document types / document
// browser). Share offered Clock, which can't take a file (iPad 2 30 Sep). Safari never: a file handed to it opened as a "local file" page it
// cannot show -- a drag over Safari's window is refused too (DMFinderAppRefusesFiles).
static BOOL DMFinderAppTakesFiles(NSString *b) {
    static NSMutableDictionary<NSString *, NSNumber *> *cache; static unsigned gen;
    if (!cache || gen != MSBDAppsGen()) { gen = MSBDAppsGen(); cache = [NSMutableDictionary dictionary]; }
    NSNumber *known = cache[b]; if (known) return known.boolValue;
    BOOL yes = NO;
    if ([@[@"com.apple.mobilenotes", @"com.apple.mobilemail", @"com.apple.MobileSMS", @"com.apple.DocumentsApp"] containsObject:b]) yes = YES;
    else if (!DMFinderAppRefusesFiles(b)) {
        id url = nil; @try { url = [DMProxyForBundle(b) valueForKey:@"bundleURL"]; } @catch (NSException *e) {}
        NSDictionary *info = [url isKindOfClass:[NSURL class]] ? [NSDictionary dictionaryWithContentsOfURL:[(NSURL *)url URLByAppendingPathComponent:@"Info.plist"]] : nil;
        id types = info[@"CFBundleDocumentTypes"];
        yes = ([types isKindOfClass:[NSArray class]] && [types count] > 0) || [info[@"UISupportsDocumentBrowser"] boolValue] || [info[@"LSSupportsOpeningDocumentsInPlace"] boolValue];
    }
    cache[b] = @(yes);
    return yes;
}
static NSArray<NSString *> *DMFinderShareApps(void) {
    NSMutableArray *out = [NSMutableArray array];
    NSSet *hidden = DMFinderHiddenApps();
    for (NSString *b in @[@"com.apple.mobilenotes", @"com.apple.mobilemail", @"com.apple.MobileSMS", @"com.apple.DocumentsApp"]) if (DMAppInstalled(b)) [out addObject:b];
    // (the apps with windows on screen: Stage Manager's, or the window engine's -- Aerial / MilkyWay / Zetsu)
    NSMutableArray *open = [NSMutableArray array];
    if (DMSMEngine()) [open addObjectsFromArray:DMSMWindowBundles()];
    else for (UIView *st in DMAerialStages()) { if (st.hidden || st.alpha < 0.01) continue; NSString *b = DMStageBundle(st); if (b.length) [open addObject:b]; }
    for (NSString *b in open) if (![out containsObject:b]) [out addObject:b];
    SBApplication *front = DMActiveApp(); NSString *fb = [front bundleIdentifier];
    if (fb.length && ![out containsObject:fb]) [out addObject:fb];
    [out filterUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(NSString *b, NSDictionary *x) { return ![hidden containsObject:b] && DMFinderAppTakesFiles(b); }]];
    return out;
}
static void DMFinderShareTo(NSArray<DMFinderItem *> *items, NSString *bundle, DMFinderWindow *from) {
    NSMutableArray<DMFinderItem *> *realItems = [NSMutableArray array];
    for (DMFinderItem *it in items) if (!MSBDVolIsNonFileKey(it.name.UTF8String)) [realItems addObject:it];
    if (!realItems.count) return;
    items = realItems;
    DM_FEATURE_MARK("finder-share-menu");
    __weak DMFinderWindow *wask = from;
    for (DMFinderItem *it in items) if (DMFinderIsLink(it.path)) {
        if (items.count > 1) [from sheetTitle:[NSString stringWithFormat:@"“%@” is an alias, or in a folder that is one.", it.name] message:@"Share it alone, or share the original from its own folder." field:nil action:nil destructive:NO then:^(NSString *t) {}];
        else DMFinderAskOriginal(it.path, bundle, @"Share Original", from, ^(NSString *original) { DMFinderItem *o = DMFinderItemFor(original); if (o) DMFinderShareTo(@[o], bundle, wask ?: DMFinderOps()); });
        return;
    }
    if (gFD) DMFDFinish(gFD, NO);
    DMFDrag *d = [DMFDrag new];
    d.items = items; d.from = from; d.proposal = -1; d.share = YES;
    gFDTokens = (uint16_t)(gFDTokens % 4095 + 1); d.token = gFDTokens;
    gFD = d;
    // (the wait for the app's window is held by its own pending retry only, and the window weakly: a retry that held itself kept this record, its
    //  items and the window for good whenever the share ended without its go or stop -- a drag begun while its folders were counted (DMFDAskFirst
    //  then runs neither), a question that went without an answer (the screen going off closes a question outside a window): the 1.7.7 code
    //  review's N1. A sheet in the window holds the first step; the window no longer holds itself through it.)
    __weak DMFinderWindow *wfrom = from;
    __block int tries = 0; __block __weak void (^again)(void) = nil;
    void (^a)(void) = ^{
        if (d.finished) return;
        NSString *sceneId = nil;
        UIView *v = DMFDSceneViewOf(bundle, &sceneId);
        if (!v) {
            if (tries == 0) DMOpenApp(bundle);
            if (++tries > 40) { DMLog([NSString stringWithFormat:@"[finder] share to %@: its window never appeared", bundle]); DMFDFinish(d, NO); return; }
            void (^n)(void) = again;   // (this very step: alive while it runs)
            if (n) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)), dispatch_get_main_queue(), n);
            return;
        }
        CGPoint mid = CGPointMake(CGRectGetMidX(v.bounds), CGRectGetMidY(v.bounds));
        d.app = bundle; d.scene = sceneId;
        if (!DMFDDescribe(d, bundle, sceneId, nil)) { DMFDFinish(d, NO); return; }
        DMFDSend(d, bundle, mid, 6);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            DMFDHandOver(d, bundle, sceneId, mid, wfrom, 2.5, ^(BOOL ok) {
                DMLog([NSString stringWithFormat:@"[finder] share to %@: %@", bundle, ok ? @"taken" : d.told ? @"stopped (said why)" : @"not taken"]);
                // (not when the hand-over stopped with its own word: this sheet replaced its "couldn't be handed over", or followed a Cancel)
                if (!ok && !d.told) [wfrom sheetTitle:[NSString stringWithFormat:@"%@ didn't take the file", DMCall(DMProxyForBundle(bundle), @"localizedName") ?: bundle] message:@"Open the place in the app where it should go (a note, a message, a folder), then share again or drag the file there." field:nil action:nil destructive:NO then:^(NSString *t) {}];
            });
        });
    };
    again = a;
    BOOL folders = NO; for (DMFinderItem *it in items) if (it.dir) folders = YES;
    if (!folders) { a(); return; }
    // (a folder or an app: counted, and an App Store app's line said, here over this window before the app opens -- its window would cover the
    //  question; the hand-over doesn't ask again)
    DMFDAskFirst(d, from, ^{ d.asked = YES; a(); }, ^(NSString *why) {
        DMLog([NSString stringWithFormat:@"[finder] share to %@: not handed over (%@)", bundle, why]);
        if (![why isEqualToString:kDMFDWhyCancelled]) [wfrom sheetTitle:@"The item couldn't be handed over" message:why field:nil action:nil destructive:NO then:^(NSString *t) {}];
        DMFDFinish(d, NO);
    });
}
// ---- Open With (1.8.8.1 B67) ----------------------------------------------------------------------------------------------------------------
// KT 21 Nov: "ipa's etc should be able to be opened in trollstore". A Mac's Open With: the apps that open the file, from their own Info.plists
// (FinderOpenWith.h); the one picked gets a copy as iOS's own Open In gives one (in its Documents/Inbox) and opens as its Dock icon opens it -- a
// window when apps open as windows, on every engine (DMOpenApp) --, and the copy's URL is handed to its window's scene as SpringBoard hands an app a
// link (DMDeliverURLToWindow: a UIOpenURLAction, the app's own way in for a file it opens: TrollStore's install question for an .ipa or .tipa). Share
// can't do it: its drop needs an app that takes drops (TrollStore takes none), and the system share sheet can't open from SpringBoard (-getInfo:).
static os_unfair_lock gFinderOpenWithLock = OS_UNFAIR_LOCK_INIT;
static NSArray<NSDictionary *> *gFinderOpenWithApps; static CFTimeInterval gFinderOpenWithAt = -100; static BOOL gFinderOpenWithBusy;
static dispatch_group_t gFinderOpenWithGroup;   // (the read in progress, for the first menu to wait on)
// The installed apps that have document types: @{b: bundle id, t: name, d: their CFBundleDocumentTypes}, read from each app's Info.plist on disk
// (SpringBoard reads every bundle), off the main thread (DMFinderOpenWithIndex): each app's plist let go before the next is read.
static NSArray<NSDictionary *> *DMFinderOpenWithScan(void) {
    NSMutableArray *out = [NSMutableArray array];
    NSArray *proxies = DMCall(DMCall(objc_getClass("LSApplicationWorkspace"), @"defaultWorkspace"), @"allInstalledApplications");
    if (![proxies isKindOfClass:[NSArray class]]) return out;
    for (id proxy in proxies) @autoreleasepool {
        NSString *bid = DMCall(proxy, @"bundleIdentifier");
        id url = nil; @try { url = [proxy valueForKey:@"bundleURL"]; } @catch (NSException *e) {}
        if (![bid isKindOfClass:[NSString class]] || !bid.length || ![url isKindOfClass:[NSURL class]]) continue;
        NSDictionary *info = [NSDictionary dictionaryWithContentsOfURL:[(NSURL *)url URLByAppendingPathComponent:@"Info.plist"]];
        id docs = [info isKindOfClass:[NSDictionary class]] ? info[@"CFBundleDocumentTypes"] : nil;
        if (![docs isKindOfClass:[NSArray class]] || ![(NSArray *)docs count]) continue;
        id n = DMCall(proxy, @"localizedName");
        [out addObject:@{@"b": bid, @"t": [n isKindOfClass:[NSString class]] && [(NSString *)n length] ? n : bid, @"d": docs}];
    }
    return out;
}
// What is kept, at most 30 s old: an older one is made again in the background while the menus go on with it. The read itself never runs on the
// main thread: the first menu (none made yet: after a respring, before any Finder window opened) waits for the one in progress at most 0.5 s and,
// later than that, goes without Open With this once -- a whole read on the main thread froze SpringBoard as long as LaunchServices took (79 ms on
// the M1 for 230 apps, seconds on an iPad short of memory: 1.7.3 item 12, ActMonDock.h), plus every app's Info.plist. A Finder window opening makes
// it ahead (DMFinderOpen), so a menu rarely waits.
static NSArray<NSDictionary *> *DMFinderOpenWithIndex(BOOL wait) {
#ifdef MSBD_M11_UNIT_TEST
    if (gMSBDTestSkipOpenWithIndex) return @[];
#endif
    os_unfair_lock_lock(&gFinderOpenWithLock);
    if (!gFinderOpenWithGroup) gFinderOpenWithGroup = dispatch_group_create();
    dispatch_group_t group = gFinderOpenWithGroup;
    NSArray *have = gFinderOpenWithApps;
    BOOL start = (!have || CACurrentMediaTime() - gFinderOpenWithAt > 30.0) && !gFinderOpenWithBusy;
    if (start) gFinderOpenWithBusy = YES;
    os_unfair_lock_unlock(&gFinderOpenWithLock);
    if (start) dispatch_group_async(group, dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSArray *now = DMFinderOpenWithScan();
        os_unfair_lock_lock(&gFinderOpenWithLock); gFinderOpenWithApps = now; gFinderOpenWithAt = CACurrentMediaTime(); gFinderOpenWithBusy = NO; os_unfair_lock_unlock(&gFinderOpenWithLock);
    });
    if (!have && wait) {
        if (dispatch_group_wait(group, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC))) != 0) {
            DMLog(@"[finder] open with: the apps' document types are still being read (0.5 s): this menu goes without Open With");
            return @[];
        }
        os_unfair_lock_lock(&gFinderOpenWithLock); have = gFinderOpenWithApps; os_unfair_lock_unlock(&gFinderOpenWithLock);
    }
    return have ?: @[];
}
// Every type this iPad declares with the extension, and each one's parents (FinderOpenWith.h: .ipa is Apple's type and, on the iPad 2, Filza's too).
static NSArray<NSString *> *DMFinderOpenWithTypes(NSString *ext) {
    NSMutableOrderedSet<NSString *> *out = [NSMutableOrderedSet orderedSet];
    if (!ext.length) return @[];
    NSArray<UTType *> *all = [UTType typesWithTag:ext tagClass:UTTagClassFilenameExtension conformingToType:nil];
    for (UTType *t in all) { if (t.identifier) [out addObject:t.identifier]; for (UTType *s in t.supertypes) if (s.identifier) [out addObject:s.identifier]; }
    return out.array;
}
// The apps that open a file (main thread): those whose document types claim it, by FinderOpenWith.h's order; never one hidden with AppHider, one
// without a Home Screen icon (a system service), SpringBoard, or Safari (a file handed to it opens as a page it can't show: DMFinderAppRefusesFiles).
static NSArray<NSDictionary *> *DMFinderOpenWithAppsFor(NSString *path) {
    NSString *ext = path.pathExtension;
    if (!ext.length) return @[];
    NSArray<NSString *> *types = DMFinderOpenWithTypes(ext);
    NSSet *hidden = DMFinderHiddenApps();
    NSMutableArray *found = [NSMutableArray array];
    for (NSDictionary *a in DMFinderOpenWithIndex(YES)) {
        NSString *b = a[@"b"];
        if ([hidden containsObject:b] || DMFinderAppRefusesFiles(b) || [b isEqualToString:@"com.apple.springboard"]) continue;
        int r = DMFinderOpenWithRank(@{@"CFBundleDocumentTypes": a[@"d"]}, ext, types);
        if (r > 0 && DMHasHomeIcon(b)) [found addObject:@{@"b": b, @"t": a[@"t"], @"r": @(r)}];
    }
    return DMFinderOpenWithOrder(found);
}
// The copy's URL to the app once it is up in front (DMDeliverURLToWindow then hands it to its window's scene when its content is there): waited for
// up to 60 s, every 0.25 s -- Fit to Window's question for a third window holds the app's launch until it is answered, on every engine, longer than
// that call's own 10 s. Never up: our copy goes again, nothing is handed over.
static void DMFinderOpenWithHandTo(NSString *bundle, NSString *dst, int attempt) {
    id scene = DMSceneForBundle(bundle) ?: DMFrontBoardSceneForBundle(bundle);
    id settings = scene ? DMCall(scene, @"settings") : nil;
    BOOL fg = [settings respondsToSelector:NSSelectorFromString(@"isForeground")] && ((BOOL (*)(id, SEL))objc_msgSend)(settings, NSSelectorFromString(@"isForeground"));
    if (fg) { DMDeliverURLToWindow(bundle, [NSURL fileURLWithPath:dst], 0); return; }
    if (attempt >= 240) {
        DMLog([NSString stringWithFormat:@"[finder] open with %@: the app never came up in front (60 s): its copy removed, nothing handed over", bundle]);
        NSString *dir = dst.stringByDeletingLastPathComponent, *top = dir.stringByDeletingLastPathComponent.stringByDeletingLastPathComponent;   // (the copy went the same way in)
        int way = MSBDWayInto(DMFinderReal(top).fileSystemRepresentation, [dir substringFromIndex:top.length].fileSystemRepresentation, 0); if (way >= 0) { MSBDHandClear(way, dst.lastPathComponent.fileSystemRepresentation, 0); close(way); }
        return;
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMFinderOpenWithHandTo(bundle, dst, attempt + 1); });
}
// The hand-over: a copy of the file in the app's Documents/Inbox (FinderOpenWith.h; a clone on the same volume, else a real copy within Share's cap,
// the iPad never filled), then the app opened as its Dock icon opens it and the copy's URL handed to its window's scene once it is up. A copy that
// can't be made says why in a sheet (over `w`: the window, or Finder's operations host for the desktop and the Dock), and nothing opens.
static void DMFinderOpenWith(NSString *path, NSString *bundle, DMFinderWindow *w) {
    DM_FEATURE_MARK("finder-open-with");
    if (!path.length || !bundle.length) return;
    __weak DMFinderWindow *ws = w;
    if (DMFinderIsLink(path)) { DMFinderAskOriginal(path, bundle, @"Open Original", w, ^(NSString *original) { DMFinderOpenWith(original, bundle, ws ?: DMFinderOps()); }); return; }
    NSString *src = DMFinderNorm(path), *name = path.lastPathComponent, *container = DMFDContainer(bundle).path;
    dispatch_async(DMFDStageQueue(), ^{
        NSString *fallback = [[NSTemporaryDirectory() stringByAppendingPathComponent:@"msb-finder-openwith"] stringByAppendingPathComponent:bundle];
        NSString *dir = DMFinderOpenWithInbox(container, fallback), *why = nil, *top = dir.stringByDeletingLastPathComponent.stringByDeletingLastPathComponent;   // (both are two folders down)
        int way = MSBDWayInto(DMFinderReal(top).fileSystemRepresentation, [dir substringFromIndex:top.length].fileSystemRepresentation, 1), file = MSBDHandOpen(src.fileSystemRepresentation); struct stat st = { 0 };
        NSString *dst = DMFinderStagedPath(dir, name); const char *leaf = dst.lastPathComponent.fileSystemRepresentation;
        BOOL ok = way >= 0 && file >= 0 && MSBDHandPut(file, way, leaf, 1) == 0;
        if (file < 0) why = @"It is no longer where it was.";
        else if (way < 0) why = @"The app’s own folder can’t be used.";
        else if (!ok) {   // (another volume -- a drive, the jailbreak's files --, or no clone support: a real copy, within the cap, 200 MB kept free)
            unsigned long long size = fstat(file, &st) == 0 ? (unsigned long long)st.st_size : 0;
            if (size > kFDCopyCap) why = [NSString stringWithFormat:@"It is too large to hand over (%@).", [NSByteCountFormatter stringFromByteCount:(long long)size countStyle:NSByteCountFormatterCountStyleFile]];
            else if (size + 200ULL * 1024 * 1024 > DMFinderFreeSpace(dir)) why = @"There isn't enough free space to hand it over.";
            else { int e = MSBDHandPut(file, way, leaf, 0); ok = e == 0; if (!ok) why = DMFinderStepError(e, dst).localizedDescription ?: @"The copy failed."; }
        }
        if (way >= 0) close(way);
        if (file >= 0) close(file);
        BOOL inbox = ![dir isEqualToString:fallback];
        dispatch_async(dispatch_get_main_queue(), ^{
            NSString *app = DMCall(DMProxyForBundle(bundle), @"localizedName") ?: bundle;
            if (!ok) {
                DMLog([NSString stringWithFormat:@"[finder] open with %@: no copy (%@)", bundle, why]);
                [ws sheetTitle:[NSString stringWithFormat:@"“%@” couldn't be opened in %@", name, app] message:why field:nil action:nil destructive:NO then:^(NSString *t) {}];
                return;
            }
            DMLog([NSString stringWithFormat:@"[finder] open with %@: a copy in its %@, the app opens as from its Dock icon", bundle, inbox ? @"Documents/Inbox" : @"folder in SpringBoard's tmp (no data container of its own)"]);
            DMOpenApp(bundle);
            DMFinderOpenWithHandTo(bundle, dst, 0);
        });
    });
}
// The Open With submenu for one file (not a folder, not an iCloud file still to download), the apps as above; nil when none opens it. before: what
// a row does first (the Dock's Downloads stack closes itself, as its other rows do), or nil. Finder's menu, the desktop's, the stack's item menu.
static UIMenu *DMFinderOpenWithMenu(DMFinderItem *it, DMFinderWindow *w, dispatch_block_t before) {
#ifdef MSBD_M11_UNIT_TEST
    if (gMSBDTestDisableOpenWith) return nil;
#endif
    if (!it || it.dir || it.cloud) return nil;
    NSArray<NSDictionary *> *apps = DMFinderOpenWithAppsFor(it.path);
    if (!apps.count) return nil;
    NSString *path = it.path; __weak DMFinderWindow *ws = w;
    dispatch_block_t first = [before copy];
    NSMutableArray *rows = [NSMutableArray array];
    for (NSDictionary *a in apps) { NSString *b = a[@"b"]; [rows addObject:[UIAction actionWithTitle:a[@"t"] image:nil identifier:nil handler:^(UIAction *x) { if (first) first(); DMFinderOpenWith(path, b, ws ?: DMFinderOps()); }]]; }
    return [UIMenu menuWithTitle:@"Open With" image:[UIImage systemImageNamed:@"arrow.up.forward.app"] identifier:nil options:0 children:rows];
}
// ---- Install (1.9.4) ------------------------------------------------------------------------------------------------------------------------
// An .ipa's double click, its menus' Install, the desktop's and the Dock's Downloads stack's: FinderInstall's reading and words, then the installer.
static BOOL DMFinderIsIPA(NSString *path) { return [path.pathExtension.lowercaseString isEqualToString:@"ipa"]; }
static NSString *gFinderInstalling;   // (the app iPadOS is installing for us now: one at a time; main thread)
// This iPad, as an app's Info.plist asks for it. The models: the names a copy's device list may use (iPadOS's own list, its installer's; when it
// can't be read, none -- then only the installer judges).
static NSDictionary *DMFinderInstallDevice(NSString *dir) {
    static CFTypeRef (*mg)(CFStringRef); static dispatch_once_t once;
    dispatch_once(&once, ^{ void *h = dlopen("/usr/lib/libMobileGestalt.dylib", RTLD_LAZY); if (h) mg = (CFTypeRef (*)(CFStringRef))dlsym(h, "MGCopyAnswer"); });
    CFTypeRef v = mg ? mg(CFSTR("CompatibleAppVariants")) : NULL;
    id models = v ? CFBridgingRelease(v) : nil;
    return @{@"os": [UIDevice currentDevice].systemVersion ?: @"", @"models": [models isKindOfClass:[NSArray class]] ? models : @[], @"free": @(DMFinderFreeSpace(dir))};
}
// (Screen Time or a profile that keeps apps from being installed keeps this from it too)
static BOOL DMFinderInstallAllowed(void) {
    id c = DMCall(objc_getClass("MCProfileConnection"), @"sharedConnection");
    SEL s = NSSelectorFromString(@"effectiveBoolValueForSetting:");
    for (NSString *k in @[@"allowAppInstallation", @"allowUIAppInstallation"]) if ([c respondsToSelector:s] && ((int (*)(id, SEL, id))objc_msgSend)(c, s, k) == 2) return NO;
    return YES;
}
static void DMFinderInstallEnd(NSString *name, NSString *dir, NSString *why, DMFinderWindow *w) {
    gFinderInstalling = nil;
    dispatch_async(DMFDStageQueue(), ^{ [[NSFileManager defaultManager] removeItemAtPath:dir error:nil]; });
    DMLog([NSString stringWithFormat:@"[finder] install: %@", why ?: @"done"]);
    if (why) [w sheetTitle:[NSString stringWithFormat:@"“%@” wasn't installed", name] message:why field:nil action:nil destructive:NO then:^(NSString *t) {}];
    else [w sheetTitle:[NSString stringWithFormat:@"“%@” is installed", name] message:@"It is on the Home Screen." field:nil action:nil destructive:NO then:^(NSString *t) {}];
}
// Install Anyway (common/InstallAnyway.h): the root helper asked for a permit for this one app and version ("permit"), or told that the install has
// ended ("done", not waited for). Off the main thread. The answer: "ok...", or why not.
static BOOL DMFinderInstallAnywayOn(void) {   // (Settings' switch, on unless set; no question at all in a build that does not offer it)
    if (!MSBD_INSTALL_ANYWAY_SHIPPED) return NO;
    CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR(kMSBDInstallSwitchKey), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    BOOL off = v && CFGetTypeID(v) == CFBooleanGetTypeID() && !CFBooleanGetValue((CFBooleanRef)v);
    if (v) CFRelease(v);
    return !off;
}
static NSString *DMFinderInstallAsk(NSString *op, NSDictionary *info) {
    if (!MSBDEjectHelperRunning()) return @"error: no helper";
    NSString *rid = MSBDEjectNewRequestID();
    NSDictionary *req = @{@"id": rid, @"op": op, @"app": DMFinderInfoString(info, @"CFBundleIdentifier") ?: @"", @"version": DMFinderInfoString(info, @"CFBundleVersion") ?: @"", @"at": @([[NSDate date] timeIntervalSince1970])};
    if (!MSBDAskedPut(kMSBDAskInstall, (__bridge CFDictionaryRef)req)) return @MSBDAskedNotPut;
    notify_post(kMSBDInstallRequestName);
    if ([op isEqualToString:@"done"]) return @"ok";
    for (CFAbsoluteTime until = CFAbsoluteTimeGetCurrent() + kMSBDInstallWait; CFAbsoluteTimeGetCurrent() < until; usleep(250000)) @autoreleasepool {
        struct stat st;   // (only root's own file, and only with our request's id)
        if (lstat(kMSBDInstallAnswerFile, &st) != 0 || !S_ISREG(st.st_mode) || st.st_uid != 0 || st.st_size > 4096) continue;
        NSString *line = MSBDEjectAnswerLine([NSData dataWithContentsOfFile:@kMSBDInstallAnswerFile], rid);
        if (line) return line;
    }
    MSBDAskedTakeBack(kMSBDAskInstall, (__bridge CFStringRef)rid);
    return @"error: no answer";
}
// iPadOS's own installer, given a copy of the file (a clone on the same volume): the user's file is never moved or used up. The installer shows the
// app's icon with its progress on the Home Screen; its answer comes when the app is in, or why not.
// `anyway`: the app's Info.plist when the user chose Install Anyway -- its permit first; without one nothing is installed --, else nil.
static void DMFinderInstallRun(NSString *path, NSString *name, DMFinderWindow *w, NSDictionary *anyway) {
    if (gFinderInstalling) { [w sheetTitle:[NSString stringWithFormat:@"“%@” is still being installed", gFinderInstalling] message:@"Try again when it is done." field:nil action:nil destructive:NO then:^(NSString *t) {}]; return; }
    DM_FEATURE_MARK("finder-install");
    gFinderInstalling = name;
    __weak DMFinderWindow *ws = w;
    [w sheetTitle:[NSString stringWithFormat:@"Installing “%@”…", name] message:@"iPadOS checks and installs it. You can go on working." field:nil action:nil destructive:NO then:^(NSString *t) {}];
    NSString *src = DMFinderReal(path), *dir = [[NSTemporaryDirectory() stringByAppendingPathComponent:@"msb-finder-install"] stringByAppendingPathComponent:NSUUID.UUID.UUIDString];
    __block BOOL ended = NO;
    void (^end)(NSString *) = ^(NSString *why) { if (ended) return; ended = YES; if (anyway) dispatch_async(DMFDStageQueue(), ^{ DMFinderInstallAsk(@"done", anyway); }); DMFinderInstallEnd(name, dir, why, ws ?: DMFinderOps()); };
    dispatch_async(DMFDStageQueue(), ^{
        NSFileManager *fm = [NSFileManager defaultManager]; NSError *e = nil;
        NSString *copy = [dir stringByAppendingPathComponent:@"App.ipa"];
        [fm createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
        BOOL ok = clonefile(src.fileSystemRepresentation, copy.fileSystemRepresentation, 0) == 0 || [fm copyItemAtPath:src toPath:copy error:&e];
        if (ok) chmod(copy.fileSystemRepresentation, 0644);
        NSString *line = ok && anyway ? DMFinderInstallAsk(@"permit", anyway) : @"ok", *off = MSBDInstallAnywayMessage(line);
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!ok) { end(e.localizedDescription ?: @"The file can't be read."); return; }
            if (off) { DMLog([@"[finder] install anyway: " stringByAppendingString:line]); end(off); return; }
            Class c = objc_getClass("IXAppInstallCoordinator");
            if (!c && dlopen("/System/Library/PrivateFrameworks/InstallCoordination.framework/InstallCoordination", RTLD_LAZY)) c = objc_getClass("IXAppInstallCoordinator");
            SEL s = NSSelectorFromString(@"installApplication:options:completion:");
            if (![c respondsToSelector:s]) { end(@"This iPadOS has no installer Finder can use."); return; }
            void (^answered)(id, id) = ^(id app, id err) { dispatch_async(dispatch_get_main_queue(), ^{ end([err isKindOfClass:[NSError class]] ? DMFinderInstallReason(err) : nil); }); };
            @try { ((void (*)(id, SEL, id, id, id))objc_msgSend)(c, s, [NSURL fileURLWithPath:copy], nil, answered); }
            @catch (NSException *x) { end(x.reason ?: @"The installer refused."); return; }
            DMLog(@"[finder] install: handed to iPadOS's installer");
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(900 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ end(@"iPadOS didn't finish within 15 minutes."); });
        });
    });
}
// An .ipa opened: read off the main thread, then the question, the reason why not, or TrollStore. NO when it isn't an .ipa (opened as any file).
static BOOL DMFinderInstallOpen(NSString *path, DMFinderWindow *w) {
    if (!gFinderOn || !DMFinderIsIPA(path)) return NO;
    __weak DMFinderWindow *ws = w; NSString *src = DMFinderReal(path);
    dispatch_async(DMFDStageQueue(), ^{
        NSDictionary *ipa = DMFinderIPARead(src), *device = DMFinderInstallDevice(NSTemporaryDirectory());
        NSString *no = ipa ? DMFinderInstallRefusal(ipa, device) : nil, *name = ipa ? DMFinderIPAAppName(ipa[@"info"], ipa[@"app"], nil) : path.lastPathComponent;
        dispatch_async(dispatch_get_main_queue(), ^{
            DMFinderWindow *to = ws ?: DMFinderOps();
            void (^say)(NSString *, NSString *) = ^(NSString *t, NSString *m) { [to sheetTitle:t message:m field:nil action:nil destructive:NO then:^(NSString *x) {}]; };
            if (!ipa) { say([NSString stringWithFormat:@"“%@” can't be installed", name], @"There is no app in this file, or the file is damaged or incomplete."); return; }
            NSString *cant = [NSString stringWithFormat:@"“%@” can't be installed on this iPad", name];
            DMLog([NSString stringWithFormat:@"[finder] install: an .ipa read (App Store %d), %@", [ipa[@"store"] boolValue], no ? @"not for this iPad" : @"fits this iPad"]);
            NSString *bid = ipa[@"info"][@"CFBundleIdentifier"]; NSURL *at = nil;
            if (DMAppInstalled(bid)) @try { at = [DMProxyForBundle(bid) valueForKey:@"bundleURL"]; } @catch (NSException *x) {}
            NSDictionary *have = [at isKindOfClass:[NSURL class]] ? [NSDictionary dictionaryWithContentsOfURL:[at URLByAppendingPathComponent:@"Info.plist"]] : nil;
            BOOL store = [ipa[@"store"] boolValue];
            NSDictionary *anyway = no && DMFinderInstallAnywayOn() ? DMFinderInstallAnywayQuestion(ipa, device, name, have) : nil;
            if (no && !anyway) { say(cant, no); return; }
            if (!DMFinderInstallAllowed()) { say(cant, @"Installing apps is turned off on this iPad (Screen Time or a profile)."); return; }
            if (!store) {   // (TrollStore asks its own question, with the app's name and version, and decides itself: nothing is passed over for it)
                NSString *troll = nil;
                for (NSDictionary *a in DMFinderOpenWithAppsFor(path)) if (!troll && [a[@"b"] hasPrefix:@"com.opa334.TrollStore"]) troll = a[@"b"];
                if (!troll) say(cant, @"It isn't from the App Store. Installing it needs TrollStore, which isn't on this iPad.");
                else if (!anyway) DMFinderOpenWith(path, troll, to);
                else [to sheetTitle:anyway[@"t"] message:anyway[@"m"] field:nil action:@"Install Anyway" destructive:NO then:^(NSString *x) { DMFinderOpenWith(path, troll, ws ?: DMFinderOps()); }];
                return;
            }
            NSDictionary *q = anyway ?: DMFinderInstallQuestion(ipa, name, have), *info = anyway ? ipa[@"info"] : nil;
            [to sheetTitle:q[@"t"] message:q[@"m"] field:nil action:anyway ? @"Install Anyway" : @"Install" destructive:NO then:^(NSString *x) { DMFinderInstallRun(path, name, ws ?: DMFinderOps(), info); }];
        });
    });
    return YES;
}
// The Install row for one file's menu, nil when it isn't an .ipa. before: as Open With's (the Downloads stack closes itself first).
static UIAction *DMFinderInstallAction(DMFinderItem *it, DMFinderWindow *w, dispatch_block_t before) {
    if (!it || it.dir || it.cloud || !DMFinderIsIPA(it.path)) return nil;
    NSString *path = it.path; __weak DMFinderWindow *ws = w; dispatch_block_t first = [before copy];
    return [UIAction actionWithTitle:@"Install…" image:[UIImage systemImageNamed:@"square.and.arrow.down"] identifier:nil handler:^(UIAction *x) { if (first) first(); DMFinderInstallOpen(path, ws ?: DMFinderOps()); }];
}
// ---- a Mac context menu in the native layer -----------------------------------------------------------------------------------------------
// A UIMenu drawn as our menus are (DMMakePanel rows over a catch-all that closes it): inline groups between divider lines, a submenu (Share) as a
// row with › that opens beside it, disabled actions greyed. An action runs after the menu has closed, as a menu bar row does.
static void DMFinderRunAction(UIAction *a) {
    void (^h)(UIAction *) = nil;
    @try { h = [a valueForKey:@"handler"]; } @catch (NSException *e) {}
    if (h) h(a); else DMLog([NSString stringWithFormat:@"[finder] menu: no handler for %@", a.title]);
}
static NSArray *DMFinderMenuRows(UIMenu *menu, UIControl *o);
static void DMFinderMenuPanel(UIControl *o, NSArray *rows, CGRect anchor, BOOL beside, NSInteger tag) {
    for (UIView *v in [o.subviews copy]) if (v.tag >= tag) [v removeFromSuperview];
    UIView *panel = DMMakeFitPanel(rows, o.bounds.size.height - 32.0);   // (as tall as fits between the clamps below at most: shorter rows, then it scrolls)
    panel.tag = tag;
    CGSize b = o.bounds.size; CGRect pf = panel.frame;
    if (beside) {   // (a submenu: to the right of its row, or to the left when there is no room)
        pf.origin = CGPointMake(CGRectGetMaxX(anchor) - 4.0, anchor.origin.y - kPanelPad);
        if (CGRectGetMaxX(pf) > b.width - 6.0) pf.origin.x = CGRectGetMinX(anchor) - pf.size.width + 4.0;
    } else {        // (at the finger / pointer, kept on the screen)
        pf.origin = CGPointMake(anchor.origin.x + 2.0, anchor.origin.y + 2.0);
        if (CGRectGetMaxX(pf) > b.width - 6.0) pf.origin.x = anchor.origin.x - pf.size.width - 2.0;
    }
    pf.origin.x = MAX(6.0, MIN(pf.origin.x, b.width - pf.size.width - 6.0));
    pf.origin.y = MAX(26.0, MIN(pf.origin.y, b.height - pf.size.height - 6.0));
    panel.frame = pf;
    [o addSubview:panel];
    panel.alpha = 0.0;
    [UIView animateWithDuration:0.10 animations:^{ panel.alpha = 1.0; }];
}
static NSArray *DMFinderMenuRows(UIMenu *menu, UIControl *o) {
    NSMutableArray *rows = [NSMutableArray array];
    for (UIMenuElement *e in menu.children) {
        if ([e isKindOfClass:[UIMenu class]] && (((UIMenu *)e).options & UIMenuOptionsDisplayInline)) {
            NSArray *sub = DMFinderMenuRows((UIMenu *)e, o);
            if (!sub.count) continue;
            if (rows.count) [rows addObject:[NSNull null]];
            [rows addObjectsFromArray:sub];
        } else if ([e isKindOfClass:[UIMenu class]]) {
            UIMenu *sm = (UIMenu *)e;
            __weak UIControl *wo = o; __block __weak DMRow *wr = nil;
            DMRow *r = [[DMRow alloc] initWithTitle:sm.title enabled:sm.children.count > 0 handler:^{
                UIControl *oo = wo; DMRow *row = wr; if (!oo || !row) return;
                DMFinderMenuPanel(oo, DMFinderMenuRows(sm, oo), [row convertRect:row.bounds toView:oo], YES, 2);
            }];
            r.hint = @"›"; wr = r;
            [rows addObject:r];
        } else if ([e isKindOfClass:[UIAction class]]) {
            UIAction *a = (UIAction *)e;
            DMRow *r = [[DMRow alloc] initWithTitle:a.title enabled:!(a.attributes & UIMenuElementAttributesDisabled) handler:DMCloseThen(^{ DMFinderRunAction(a); })];
            if (a.state == UIMenuElementStateOn) r.checked = YES;   // (a ticked action: Sort By's choice, 1.8.4.2)
            [rows addObject:r];
        }
    }
    return rows;
}
static void DMFinderShowMenuIn(UIView *host, UIMenu *menu, CGPoint screenPoint) {   // (host: the native layer's, or the menu window's for the desktop)
    if (!host || !menu) return;
    UIControl *o = DMMakeOverlay(host, 0.0);
    [o addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) { DMCloseOverlay(); }] forControlEvents:UIControlEventTouchUpInside];
    NSArray *rows = DMFinderMenuRows(menu, o);
    if (!rows.count) { DMCloseOverlay(); return; }
    // (the point is on the host's own screen: a window's -window is nil, so a window host is asked for its own -- the iPad's menu window is on the
    //  iPad's, a TV's menu window on the TV, where the Dock's Downloads stack opens its items' menus, 1.8.8.1; it read the iPad's for every window)
    UIScreen *scr = ([host isKindOfClass:[UIWindow class]] ? ((UIWindow *)host).screen : host.window.screen) ?: [UIScreen mainScreen];
    CGPoint p = host == gMenuRotator ? screenPoint : [host convertPoint:screenPoint fromCoordinateSpace:scr.coordinateSpace];
    DMFinderMenuPanel(o, rows, CGRectMake(p.x, p.y, 0, 0), NO, 1);
}
static void DMFinderShowMenu(UIMenu *menu, CGPoint screenPoint) {
#ifdef MSBD_M11_UNIT_TEST
    if (gMSBDTestShowMenuFn) { gMSBDTestShowMenuFn(menu, screenPoint); return; }
#endif
#if MSBD_EXT15
    if (DM_DISPDESK) { UIView *onDisplay = MSBDDisplayWinMenuHost(); if (onDisplay) { DMFinderShowMenuIn(onDisplay, menu, screenPoint); return; } }   // (asked in a window on an external display: there)
#endif
    DMFinderShowMenuIn(gNativeRotator, menu, screenPoint);
}
static NSMutableArray<NSString *> *gFinderClipboard;   // Copy / Paste of files between folders

// ---- file operations ------------------------------------------------------------------------------------------------------------------------
// They run off the main thread, on one serial queue (copying or deleting a big folder on SpringBoard's main thread could hold it long enough for
// the system watchdog to kill SpringBoard), coordinated where the files are File Provider storage (DMFinderCoordinated).
// The Trash: /var/mobile/.Trash; items from iCloud Drive go to iCloud Drive's own Trash instead (a move out of iCloud Drive would delete them
// from iCloud on every device), after a question. Each trashed item carries where it came from (an extended attribute), for Put Back.
static dispatch_queue_t DMFinderFileQueue(void) {
    static dispatch_queue_t q; static dispatch_once_t once;
    dispatch_once(&once, ^{ q = dispatch_queue_create("com.besiktasliseba.finder.files", DISPATCH_QUEUE_SERIAL); });
    return q;
}
static const char *const kFinderOriginAttr = "com.besiktasliseba.finder.origin";
static NSString *DMFinderICloudTrash(void) { return [kFinderICloud stringByAppendingPathComponent:@".Trash"]; }
static BOOL DMFinderInTrash(NSString *p) { NSString *n = DMFinderNorm(p); return DMFinderInside(n, kFinderTrash) || DMFinderInside(n, DMFinderICloudTrash()) || DMFinderDriveTrashOf(DMFinderRealItem(n)) != nil; }
// Where Move to Trash puts an item: a drive's own Trash for an item on a drive (it never leaves the drive), iCloud Drive's for iCloud, else Finder's.
static NSString *DMFinderTrashFor(NSString *p) {
    NSString *drive = DMFinderDriveRoot(DMFinderRealItem(p));
    if (drive) return DMFinderDriveTrash(drive);
    return DMFinderInICloud(p) ? DMFinderICloudTrash() : kFinderTrash;
}
// (an item in a drive's Trash notes where it came from relative to its volume -- "volume:/folder/name" --: the drive may be mounted under another
//  name next time, e.g. "NO NAME 1"; Put Back finds the place on the volume the item is on now)
static NSString *const kFinderVolumeOrigin = @"volume:";
static void DMFinderSetOrigin(NSString *p, NSString *origin) {
    NSString *drive = origin.length ? DMFinderDriveRoot(DMFinderRealItem(p)) : nil;
    NSString *ro = drive ? DMFinderRealItem(origin) : nil;
    if (drive && DMFinderInside(ro, drive) && ![ro isEqualToString:drive]) origin = [kFinderVolumeOrigin stringByAppendingString:[ro substringFromIndex:drive.length]];
    if (origin.length) setxattr(p.fileSystemRepresentation, kFinderOriginAttr, origin.UTF8String, strlen(origin.UTF8String), 0, XATTR_NOFOLLOW);
    else removexattr(p.fileSystemRepresentation, kFinderOriginAttr, XATTR_NOFOLLOW);
}
static NSString *DMFinderOrigin(NSString *p) {
    char buf[4096]; ssize_t n = getxattr(p.fileSystemRepresentation, kFinderOriginAttr, buf, sizeof buf - 1, 0, XATTR_NOFOLLOW);
    if (n <= 0) return nil;
    buf[n] = 0; NSString *o = [NSString stringWithUTF8String:buf];
    if (![o hasPrefix:kFinderVolumeOrigin]) return o;
    NSString *drive = DMFinderDriveRoot(DMFinderRealItem(p)), *rest = [o substringFromIndex:kFinderVolumeOrigin.length];
    return drive && [rest hasPrefix:@"/"] ? DMFinderNorm([drive stringByAppendingString:rest]) : nil;   // (".." is resolved: the policy checks where it really leads)
}
// An item moved to the Trash from the desktop carries its place there (an extended attribute, "fx,fy" as fractions of the desktop's free area):
// Undo and Put Back bring it to the same spot (Desktop.h reads and removes it when the item is listed again). Asked of the desktop on the main
// thread when the operation starts (gFinderDesktopPlaceFor, set by Desktop.h; nil: not on the desktop).
static NSString *(*gFinderDesktopPlaceFor)(NSString *path);
static void DMFinderSetDesktopPlace(NSString *p, NSString *place) {
    if (place.length) setxattr(p.fileSystemRepresentation, kFinderDesktopPlaceAttr, place.UTF8String, strlen(place.UTF8String), 0, XATTR_NOFOLLOW);
    else removexattr(p.fileSystemRepresentation, kFinderDesktopPlaceAttr, XATTR_NOFOLLOW);
}
static NSError *DMFinderError(NSString *text) { return [NSError errorWithDomain:@"Finder" code:1 userInfo:@{NSLocalizedDescriptionKey: text}]; }
// Downloads stack progress bridge (1.8.9.3, dock/DownloadProgress.h; resolved via dlsym -- zero cost when not copying into Downloads).
typedef int (*DMFinderDLWatchedFn)(const char *);
typedef uint64_t (*DMFinderDLBeginFn)(const char *, const char *, const char *, int64_t, _Atomic int *);
typedef void (*DMFinderDLUpdateFn)(uint64_t, int64_t, int64_t);
typedef void (*DMFinderDLEndFn)(uint64_t, int, const char *);
typedef void (*DMFinderDLICloudFn)(const char *);
static DMFinderDLWatchedFn gFinderDLWatched;
static DMFinderDLBeginFn gFinderDLBegin;
static DMFinderDLUpdateFn gFinderDLUpdate;
static DMFinderDLEndFn gFinderDLEnd;
static DMFinderDLICloudFn gFinderDLICloud;
static os_unfair_lock gFinderDLLock = OS_UNFAIR_LOCK_INIT;
static BOOL gFinderDLLooked;
static void DMFinderDLLook(void) {
    os_unfair_lock_lock(&gFinderDLLock);
    if (!gFinderDLLooked) {
        gFinderDLLooked = YES;
        gFinderDLWatched = (DMFinderDLWatchedFn)dlsym(RTLD_DEFAULT, "MSBDDownloadsIsWatchedPath");
        gFinderDLBegin = (DMFinderDLBeginFn)dlsym(RTLD_DEFAULT, "MSBDDownloadsFinderBegin");
        gFinderDLUpdate = (DMFinderDLUpdateFn)dlsym(RTLD_DEFAULT, "MSBDDownloadsFinderUpdate");
        gFinderDLEnd = (DMFinderDLEndFn)dlsym(RTLD_DEFAULT, "MSBDDownloadsFinderEnd");
        gFinderDLICloud = (DMFinderDLICloudFn)dlsym(RTLD_DEFAULT, "MSBDDownloadsNoteICloudStart");
    }
    os_unfair_lock_unlock(&gFinderDLLock);
}
static void DMFinderNoteICloudDownload(NSString *path) {
    if (!path.length) return;
    DMFinderDLLook();
    if (gFinderDLICloud && gFinderDLWatched && gFinderDLWatched(path.UTF8String)) gFinderDLICloud(path.UTF8String);
}
// SpringBoard goes in an orderly way (a respring, whoever asked for it, also at an update) while Finder copies (692): the copy stops as at its x, else the
// half of a file stood at the place it was copied to, under its real name.
static _Atomic int gFinderStop;
static BOOL DMFinderStopped(_Atomic int *cancelPtr) { return (cancelPtr && atomic_load(cancelPtr)) || atomic_load(&gFinderStop); }
static NSError *DMFinderCancelled(void) { return [NSError errorWithDomain:NSCocoaErrorDomain code:NSUserCancelledError userInfo:nil]; }
// Why a step failed, in iPadOS' own words where it has some.
static NSError *DMFinderStepError(int err, NSString *p) {
    NSInteger c = err == EEXIST ? NSFileWriteFileExistsError : err == EACCES || err == EPERM ? NSFileWriteNoPermissionError : err == EROFS ? NSFileWriteVolumeReadOnlyError : err == ENOSPC ? NSFileWriteOutOfSpaceError : err == ENOENT ? NSFileNoSuchFileError : 0;
    NSError *px = [NSError errorWithDomain:NSPOSIXErrorDomain code:err ?: EIO userInfo:nil];
    return c ? [NSError errorWithDomain:NSCocoaErrorDomain code:c userInfo:@{NSFilePathErrorKey: p ?: @"", NSUnderlyingErrorKey: px}] : px;
}
// An item by the folder it is in, and that folder held open from before the first step to the last one. A folder's name alone can lead somewhere else by
// then: whoever owns the folder can put a link in its place during a question or a long copy, and the items would land where that leads, or be taken from
// there. So the kernel says which folder was opened, that one is judged, and everything is made, moved and removed through it.
// (open for as long as anything keeps it, a pool too: a job of many items has a pool of its own for each. tools/filepool.py looks that no loop is without)
@interface DMFinderSpot : NSObject { @public int up; }
@property (nonatomic, copy) NSString *path;
@end
@implementation DMFinderSpot
- (void)dealloc { if (up >= 0) close(up); }
@end
static const char *DMFinderLeaf(DMFinderSpot *s) { return s.path.lastPathComponent.fileSystemRepresentation; }
static int DMFinderHold(NSString *folder, NSString **real) {   // (real: its path without a link in it. -1, errno: not there)
    int fd = open(folder.fileSystemRepresentation, O_RDONLY | O_DIRECTORY | O_CLOEXEC); if (fd < 0) return -1;
    char p[PATH_MAX] = ""; struct stat a, b;
    NSString *r = fcntl(fd, F_GETPATH, p) == 0 && p[0] ? @(p) : nil;
    if (!r && realpath(folder.fileSystemRepresentation, p) && fstat(fd, &a) == 0 && lstat(p, &b) == 0 && a.st_dev == b.st_dev && a.st_ino == b.st_ino) r = @(p);   // (a disk that can't say it)
    if (!r) { close(fd); errno = ENOENT; return -1; }
    *real = DMFinderNorm(r); return fd;
}
// The folders a job works in, each by its real path as it was at the click: what the click's rule judged (-dm_guard:, before any question), and that the
// steps are held to. gFinderClick: on the main thread, while what was asked for is on its way; gFinderWays: on the file queue, while the job runs.
static NSDictionary<NSString *, NSString *> *gFinderClick, *gFinderWays;
static NSDictionary<NSString *, NSString *> *DMFinderWaysOf(NSArray<NSString *> *items, NSString *dir) {
    NSMutableDictionary<NSString *, NSString *> *ways = [NSMutableDictionary dictionary];
    for (NSString *p in dir.length ? [items arrayByAddingObject:[dir stringByAppendingPathComponent:@"x"]] : items) {
        NSString *f = DMFinderNorm(p).stringByDeletingLastPathComponent, *real = gFinderClick[f ?: @""]; if (!f.length || ways[f]) continue;
        int fd = real ? -1 : DMFinderHold(f, &real); if (real) ways[f] = real;
        if (fd >= 0) close(fd);
    }
    return ways;
}
static void DMFinderClicked(NSDictionary<NSString *, NSString *> *click, dispatch_block_t go) { NSDictionary *was = gFinderClick; gFinderClick = click; go(); gFinderClick = was; }
static void DMFinderJob(NSArray<NSString *> *items, NSString *dir, dispatch_block_t work) {
    NSDictionary *ways = DMFinderWaysOf(items, dir);
    dispatch_async(DMFinderFileQueue(), ^{ gFinderWays = ways; work(); gFinderWays = nil; });
#ifdef MSBD_M11_UNIT_TEST
    gMSBDTestJobs++;
#endif
}
static BOOL DMFinderTrashNamed(NSString *f) { NSString *n = DMFinderNorm(f); return DMFinderInside(n, kFinderTrash) || DMFinderInside(n, DMFinderICloudTrash()) || DMFinderDriveTrashOf(n) != nil; }   // (asked for by its own path, not where a link led)
enum { DM_FROM, DM_TAKE, DM_INTO };   // (it is read; it will be changed or go away; it will be put there. Only what is meant for the Trash gets into it)
static DMFinderSpot *DMFinderSpotOf(NSString *p, int what, NSDictionary<NSString *, NSString *> *ways, NSError **e) {
    NSString *f = p.stringByDeletingLastPathComponent, *n = p.lastPathComponent, *real = nil, *was = ways[DMFinderNorm(f)];
    int fd = DMFinderHold(f, &real); if (fd < 0) { *e = DMFinderStepError(errno, p); return nil; }
    NSString *at = [real stringByAppendingPathComponent:n];
    BOOL same = !was || [was isEqualToString:real], may = what == DM_FROM || (what == DM_TAKE ? DMFinderCanChange(at) : DMFinderInTrash(real) ? DMFinderTrashNamed(f) : DMFinderCanWriteInto(real) || DMFinderCanChange(at));
    if (!same || !may) {
        close(fd); *e = DMFinderError(what == DM_INTO ? @"The items can’t be written there." : [NSString stringWithFormat:same ? @"“%@” is outside your own files now." : @"“%@” is no longer where it was.", n]);
        return nil;
    }
    DMFinderSpot *s = [DMFinderSpot new]; s->up = fd; s.path = p; return s;
}
static NSArray<NSString *> *DMFinderNamesIn(int fd) {   // (nil, errno: not all of them could be read)
    int fd2 = openat(fd, ".", O_RDONLY | O_DIRECTORY | O_CLOEXEC); DIR *d = fd2 >= 0 ? fdopendir(fd2) : NULL; if (!d) { int k = errno; if (fd2 >= 0) close(fd2); errno = k; return nil; }
    NSMutableArray *a = [NSMutableArray array]; int bad = 0; struct dirent *x;
    for (errno = 0; !bad && (x = readdir(d)); errno = 0) if (strcmp(x->d_name, ".") && strcmp(x->d_name, "..")) { NSString *n = @(x->d_name); if (n) [a addObject:n]; else bad = EILSEQ; }
    if (!bad) bad = errno;
    closedir(d); errno = bad; return bad ? nil : a;
}
// (every "._name" after its "name", in whatever order the disk tells them)
static NSArray<NSString *> *DMFinderTagsLast(NSArray<NSString *> *names) { return [names sortedArrayUsingComparator:^NSComparisonResult(NSString *x, NSString *y) { return (NSComparisonResult)([x hasPrefix:@"._"] - [y hasPrefix:@"._"]); }]; }
// An item and all that is in it, by its folder: 0 or errno. A link goes itself, another disk that is mounted in it stays. (ours: a copy's own half -- a
// folder nobody may write into has that permission once it is copied, and is opened up again)
static int DMFinderRemoveAt(int up, const char *leaf, BOOL ours) {
    struct stat st, in; if (fstatat(up, leaf, &st, AT_SYMLINK_NOFOLLOW) != 0) return errno;
    if (!S_ISDIR(st.st_mode)) return unlinkat(up, leaf, 0) == 0 ? 0 : errno;
    if (ours && (st.st_mode & 0700) != 0700) fchmodat(up, leaf, (st.st_mode & 07777) | 0700, AT_SYMLINK_NOFOLLOW);
    int fd = openat(up, leaf, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC), err = 0; if (fd < 0) return errno;
    if (fstat(fd, &in) != 0 || in.st_dev != st.st_dev || in.st_ino != st.st_ino || fstat(up, &st) != 0 || in.st_dev != st.st_dev) err = EBUSY;
    NSArray<NSString *> *kids = err ? nil : DMFinderNamesIn(fd); if (!kids && !err) err = errno;
    for (NSString *k in kids) @autoreleasepool { if ((err = DMFinderRemoveAt(fd, k.fileSystemRepresentation, ours)) == ENOENT) err = 0; if (err) break; }   // (gone already: a FAT32 or exFAT drive keeps a file's tags in "._name", and takes that away with it)
    if (!err) { kids = DMFinderNamesIn(fd); err = !kids ? errno : kids.count ? ENOTEMPTY : 0; }   // (what came just now stays: to the system a folder with nothing but "._" files in it counts as empty)
    close(fd);
    return err ?: unlinkat(up, leaf, AT_REMOVEDIR) == 0 ? 0 : errno;
}
// Cancellable copy of one file or directory tree: tries APFS clonefile(2) first (instant CoW on the same volume), then streams in 256 KB chunks
// checking cancelPtr at every step so clicking 'x' in the Downloads stack stops mid-file within < 1 ms and cleans up partial output.
// *made (may be NULL): dst is this call's own. The name was free when it was chosen, but a large folder is counted first, and what somebody else put
// there meanwhile -- a browser's download, the Files app -- is never copied into and never removed: a failed or stopped copy deleted it, for good.
#ifdef MSBD_M11_UNIT_TEST
#define DMFinderCoordinated(p) (gMSBDTestCoordinatedFn ? gMSBDTestCoordinatedFn((p)) : DMFinderCoordinated((p)))
#endif
// The row of the progress window the running job has (FinderProgress.h DMTask), on the file queue only; none: nobody watches and nothing is counted.
typedef struct { _Atomic int *stop; _Atomic unsigned long long *done; unsigned long long base; } DMFinderMeter;   // (base: what the job's items before this one took)
static DMFinderMeter gFinderMeter;
static BOOL DMFinderStopAsked(_Atomic int *cancelPtr) { return DMFinderStopped(cancelPtr) || (gFinderMeter.stop && atomic_load(gFinderMeter.stop)); }   // (a restart, the stack's x, the window's)
static void DMFinderCopied(uint64_t dlTok, int64_t done, int64_t total) {
#ifdef MSBD_M11_UNIT_TEST
    if (gMSBDTestCopiedFn) gMSBDTestCopiedFn();
#endif
    if (gFinderDLUpdate && dlTok) gFinderDLUpdate(dlTok, done, total);
    if (gFinderMeter.done) atomic_store(gFinderMeter.done, gFinderMeter.base + (unsigned long long)MAX(0LL, done));
}
// (made: a folder of this copy's own stands at dst now. Never one that was there already: a copy writes into nothing it did not make, and what it leaves
// half full it may only take away again when it is its own. A file or a link that fails leaves nothing.)
static int DMFinderClone(DMFinderSpot *s, DMFinderSpot *d) {
#ifdef MSBD_M11_UNIT_TEST
    if (gMSBDTestClonefileFn) { int r = gMSBDTestClonefileFn(s.path.fileSystemRepresentation, d.path.fileSystemRepresentation, 0); if (r != -2) return r; }   // (-2: the real one)
#endif
    return clonefileat(s->up, DMFinderLeaf(s), d->up, DMFinderLeaf(d), CLONE_NOFOLLOW);
}
static DMFinderSpot *DMFinderSpotIn(DMFinderSpot *top) {   // (that folder itself, held for what is in it; path: for now its own)
    int fd = openat(top->up, DMFinderLeaf(top), O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC); if (fd < 0) return nil;
    DMFinderSpot *s = [DMFinderSpot new]; s->up = fd; s.path = top.path; return s;
}
// What a move to another volume has copied: each item's path, kind, length and time as they were before it was read. Only that is taken away afterwards --
// a file that came, or was written to, while the copy ran is in no copy, and stays. (set only while such a move runs, on its own thread)
static _Thread_local CFMutableSetRef tFinderSeen;
static _Thread_local char tFinderBare[4 * NAME_MAX]; static _Thread_local BOOL tFinderBareTags;   // (the first "._name" a copy left out, or the first item whose tags did not get there)
static BOOL DMFinderDiskSays(int e) { return e == ENOSPC || e == EDQUOT || e == EIO || e == ENXIO || e == ENODEV || e == EROFS; }
// An item's permissions, dates and tags onto its copy: 0, the errno of a disk that is full or gone, or -1: it has not got them all. The call that copies them
// does not say when a drive refuses one, so they are looked at and tried once more. (The system's own notes about a file are not the user's: not counted.)
static int DMFinderTagsTo(int from, int to) {
    if (fcopyfile(from, to, NULL, COPYFILE_METADATA) != 0 && DMFinderDiskSays(errno)) return errno;
    ssize_t n = flistxattr(from, NULL, 0, 0); if (n <= 0) return 0;
    char *names = malloc((size_t)n); if (!names) return ENOMEM;
    int r = 0; n = flistxattr(from, names, (size_t)n, 0);
    for (const char *x = names; n > 0 && x < names + n && r <= 0; x += strlen(x) + 1) {
        BOOL fork = !strcmp(x, XATTR_RESOURCEFORK_NAME), info = !strcmp(x, XATTR_FINDERINFO_NAME);
        if (!strncmp(x, "com.apple.", 10) && !fork && !info && strncmp(x, "com.apple.metadata:", 19)) continue;
        ssize_t l = fgetxattr(from, x, NULL, 0, 0, 0); if (l < 0 || (l == 0 && fork) || fgetxattr(to, x, NULL, 0, 0, 0) == l) continue;
        if (l > 4 << 20) { r = r ?: -1; continue; }   // (never read into SpringBoard's memory: whoever makes a file can give it any size)
        void *v = malloc((size_t)l + 1); static const char none[32];
        if (!v || fgetxattr(from, x, v, (size_t)l, 0, 0) != l) r = r ?: -1;
        else if (!(info && l == 32 && !memcmp(v, none, 32)) && (fsetxattr(to, x, v, (size_t)l, 0, 0) != 0 || fgetxattr(to, x, NULL, 0, 0, 0) != l)) r = DMFinderDiskSays(errno) ? errno : -1;
        free(v);
    }
    free(names); return r;
}
static const void *DMFinderMark(NSString *path, const struct stat *st) {
    uint64_t h = 0xcbf29ce484222325ULL; const uint8_t *p = (const uint8_t *)path.UTF8String; for (; p && *p; p++) h = (h ^ *p) * 0x100000001b3ULL;
    uint64_t more[4] = { st->st_mode & S_IFMT, 0, 0, 0 }; if (!S_ISDIR(st->st_mode)) { more[1] = (uint64_t)st->st_size; more[2] = (uint64_t)st->st_mtimespec.tv_sec; more[3] = (uint64_t)st->st_mtimespec.tv_nsec; }
    p = (const uint8_t *)more; for (size_t i = 0; i < sizeof more; i++) h = (h ^ p[i]) * 0x100000001b3ULL;
    return (const void *)(uintptr_t)h;
}
static void DMFinderSaw(NSString *path, const struct stat *st) { if (tFinderSeen) CFSetAddValue(tFinderSeen, DMFinderMark(path, st)); }
static void DMFinderNotWhole(DMFinderSpot *s, const struct stat *st) {   // (its tags did not get there: a move leaves it where it is, and what was copied says so)
    if (tFinderSeen) CFSetRemoveValue(tFinderSeen, DMFinderMark(s.path, st));
    if (!tFinderBare[0]) { strlcpy(tFinderBare, DMFinderLeaf(s), sizeof tFinderBare); tFinderBareTags = YES; }
}
// Does this folder's volume keep a file's tags itself (yes; also when it gives no answer), or in a file beside it, "._name" (FAT32, exFAT)?
static BOOL DMFinderKeepsTags(int fd) {
    struct attrlist want = { .bitmapcount = ATTR_BIT_MAP_COUNT, .volattr = ATTR_VOL_INFO | ATTR_VOL_CAPABILITIES };
    struct { uint32_t length; vol_capabilities_attr_t can; } __attribute__((packed, aligned(4))) got; memset(&got, 0, sizeof got);
    if (fgetattrlist(fd, &want, &got, sizeof got, 0) != 0 || got.length < sizeof got) return YES;
    return !(got.can.valid[VOL_CAPABILITIES_INTERFACES] & VOL_CAP_INT_EXTENDED_ATTR) || (got.can.capabilities[VOL_CAPABILITIES_INTERFACES] & VOL_CAP_INT_EXTENDED_ATTR);
}
// Is this "._name" really a file's tags (AppleDouble's first four bytes)? A drive that has them there takes any file of such a name away with "name".
static BOOL DMFinderIsTags(DMFinderSpot *s) {
    uint8_t b[4] = { 0 }; int fd = openat(s->up, DMFinderLeaf(s), O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC); ssize_t n = fd < 0 ? -1 : read(fd, b, 4); if (fd >= 0) close(fd);
    return n == 4 && b[0] == 0 && b[1] == 5 && b[2] == 0x16 && b[3] == 7;
}
enum { DM_FINDER_LEVELS = 64 };   // (each level of a copy holds two folders open, and SpringBoard may only have so many)
static int DMFinderMakeLink(const char *target, DMFinderSpot *d);   // (0, or -1 and errno: common/LinkAt.h; FinderEdit.h)
static NSError *DMFinderCopyTree(DMFinderSpot *s, DMFinderSpot *d, uint64_t dlTok, int64_t *doneBytes, int64_t totalBytes, _Atomic int *cancelPtr, int level, BOOL *made) {
    if (DMFinderStopAsked(cancelPtr)) return DMFinderCancelled();
    struct stat st;
    if (fstatat(s->up, DMFinderLeaf(s), &st, AT_SYMLINK_NOFOLLOW) != 0) return DMFinderStepError(errno, s.path);
    if (S_ISLNK(st.st_mode)) {
        char lnk[PATH_MAX];
        ssize_t n = MSBDLinkRead(s->up, DMFinderLeaf(s), lnk, sizeof(lnk) - 1);
        if (n < 0) return DMFinderStepError(errno, s.path);
        lnk[n] = '\0';
        if (DMFinderMakeLink(lnk, d) != 0) return errno == EXDEV ? DMFinderError([NSString stringWithFormat:@"“%@” is a link, and this version of iPadOS can’t put one on another disk.", s.path.lastPathComponent]) : DMFinderStepError(errno, d.path);
        DMFinderSaw(s.path, &st);
        if (made) *made = YES;
        return nil;
    }
    if (S_ISDIR(st.st_mode)) {
        const struct stat own = st; DMFinderSaw(s.path, &st);
        if (!tFinderSeen && DMFinderClone(s, d) == 0) {
            if (made) *made = YES;
            if (doneBytes && totalBytes > 0) *doneBytes = totalBytes;
            DMFinderCopied(dlTok, doneBytes ? *doneBytes : 0, totalBytes);
            return nil;
        }
        if (level >= DM_FINDER_LEVELS) return DMFinderError([NSString stringWithFormat:@"There are more than %d folders inside one another.", DM_FINDER_LEVELS]);
        if (mkdirat(d->up, DMFinderLeaf(d), (st.st_mode & 07777) | 0700) != 0) return DMFinderStepError(errno, d.path);
        if (made) *made = YES;
        DMFinderSpot *from = DMFinderSpotIn(s); if (!from) return DMFinderStepError(errno, s.path);
        DMFinderSpot *to = DMFinderSpotIn(d); if (!to) return DMFinderStepError(errno, d.path);
        NSArray<NSString *> *kids = DMFinderNamesIn(from->up); if (!kids) return DMFinderStepError(errno, s.path);
        kids = DMFinderTagsLast(kids);
        for (NSString *k in kids) @autoreleasepool {   // (a folder in it is held open while it is copied)
            if (DMFinderStopAsked(cancelPtr)) return DMFinderCancelled();
            from.path = [s.path stringByAppendingPathComponent:k]; to.path = [d.path stringByAppendingPathComponent:k];
            // (such a "._name" is there already: the drive made it a moment ago, with the tags of the copy of "name". From a drive of the same kind it counts as
            //  copied: there too it is only the tags of "name". From a volume that keeps tags itself it is a file like any other: a move leaves it there and says so)
            if ([k hasPrefix:@"._"] && fstatat(to->up, DMFinderLeaf(to), &st, AT_SYMLINK_NOFOLLOW) == 0 && fstatat(from->up, DMFinderLeaf(from), &st, AT_SYMLINK_NOFOLLOW) == 0) {
                BOOL own = DMFinderKeepsTags(from->up), tags = DMFinderIsTags(from) || (!own && st.st_size == 0);   // (an empty one: a full drive leaves it so)
                if (!own && !tags && tFinderSeen) return DMFinderError([NSString stringWithFormat:@"“%@” can’t be moved there: on that drive this name belongs to “%@”. Nothing was moved.", k, [k substringFromIndex:2]]);   // (left behind, its words would go with "name")
                if (!own) DMFinderSaw(from.path, &st);
                if (!tags && !tFinderSeen && !tFinderBare[0]) strlcpy(tFinderBare, k.UTF8String, sizeof tFinderBare);
                if (doneBytes) *doneBytes += (int64_t)st.st_size;
                continue;
            }
            NSError *ce = DMFinderCopyTree(from, to, dlTok, doneBytes, totalBytes, cancelPtr, level + 1, NULL);
            if (ce) return ce;
        }
        int bare = DMFinderTagsTo(from->up, to->up);   // (its own permissions too: a folder nobody may write into gets them once it is full)
        if (bare < 0) DMFinderNotWhole(s, &own);
        return bare > 0 ? DMFinderStepError(bare, d.path) : nil;
    }
    if (!S_ISREG(st.st_mode)) return DMFinderStepError(ENOTSUP, s.path);   // (a pipe or a socket: reading one would wait for ever)
    if (DMFinderClone(s, d) == 0) {
        DMFinderSaw(s.path, &st);
        if (made) *made = YES;
        if (doneBytes) *doneBytes += (int64_t)st.st_size;
        DMFinderCopied(dlTok, doneBytes ? *doneBytes : (int64_t)st.st_size, totalBytes);
        return nil;
    }
    int inFd = openat(s->up, DMFinderLeaf(s), O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC);
    if (inFd < 0) return DMFinderStepError(errno, s.path);
    if (fstat(inFd, &st) != 0 || !S_ISREG(st.st_mode)) { close(inFd); return DMFinderStepError(ENOTSUP, s.path); }
    DMFinderSaw(s.path, &st);
    int outFd = openat(d->up, DMFinderLeaf(d), O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC, st.st_mode & 07777);
    if (outFd < 0) { int err = errno; close(inFd); return DMFinderStepError(err, d.path); }
    if (made) *made = YES;
    const size_t kChunk = 256 * 1024;
    uint8_t *buf = (uint8_t *)malloc(kChunk);
    int ioErr = buf ? 0 : ENOMEM; BOOL cancelled = NO;
    while (buf) {
        if (DMFinderStopAsked(cancelPtr)) { cancelled = YES; break; }
        ssize_t nr = read(inFd, buf, kChunk);
        if (nr < 0) { if (errno == EINTR) continue; ioErr = errno; break; }
        if (nr == 0) break;
        ssize_t off = 0;
        while (off < nr) {
            if (DMFinderStopAsked(cancelPtr)) { cancelled = YES; break; }
            ssize_t nw = write(outFd, buf + off, (size_t)(nr - off));
            if (nw < 0) { if (errno == EINTR) continue; ioErr = errno; break; }
            off += nw;
        }
        if (cancelled || ioErr) break;
        if (doneBytes) *doneBytes += (int64_t)nr;
        DMFinderCopied(dlTok, doneBytes ? *doneBytes : 0, totalBytes);
    }
    free(buf);
    int bare = cancelled || ioErr ? 0 : DMFinderTagsTo(inFd, outFd);
    if (bare > 0) ioErr = bare;
    if (bare < 0) DMFinderNotWhole(s, &st);
    close(outFd); close(inFd);
    if (cancelled || ioErr) unlinkat(d->up, DMFinderLeaf(d), 0);
    return cancelled ? DMFinderCancelled() : ioErr ? DMFinderStepError(ioErr, d.path) : nil;
}
static NSError *DMFinderCopyTreeTracked(DMFinderSpot *s, DMFinderSpot *d, uint64_t dlTok, int64_t *doneBytes, int64_t totalBytes, _Atomic int *cancelPtr) {
    BOOL made = NO; tFinderBare[0] = 0; tFinderBareTags = NO; NSError *e = DMFinderCopyTree(s, d, dlTok, doneBytes, totalBytes, cancelPtr, 0, &made);
    if (e && made) DMFinderRemoveAt(d->up, DMFinderLeaf(d), YES);
    if (!e && !tFinderSeen && tFinderBareTags) e = DMFinderError([NSString stringWithFormat:@"“%@” was copied, but without the tags of “%@”: this drive could not take them.", s.path.lastPathComponent, @(tFinderBare)]);
    else if (!e && !tFinderSeen && tFinderBare[0]) e = DMFinderError([NSString stringWithFormat:@"“%@” was copied without “%@”: on that drive this name belongs to “%@”.", s.path.lastPathComponent, @(tFinderBare), @(tFinderBare + 2)]);
    return e;
}
// An empty folder or file under a name that is free (ways: on the file queue the job's).
static BOOL DMFinderNew(NSString *p, BOOL folder, NSDictionary<NSString *, NSString *> *ways, NSError **e) {
    DMFinderSpot *d = DMFinderSpotOf(p, DM_INTO, ways, e); if (!d) return NO;
    int fd = folder ? mkdirat(d->up, DMFinderLeaf(d), 0777) : openat(d->up, DMFinderLeaf(d), O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC, 0666);
    if (fd < 0) { *e = DMFinderStepError(errno, p); return NO; }
    if (!folder) close(fd);
    DMFinderSpot *in = folder && ways ? DMFinderSpotIn(d) : nil; char r[PATH_MAX] = "";   // (what the job puts into it is held to it too)
    if (in && fcntl(in->up, F_GETPATH, r) == 0 && @(r).length) { NSMutableDictionary *m = [ways mutableCopy]; m[DMFinderNorm(p)] = DMFinderNorm(@(r)); gFinderWays = m; }
    return YES;
}
// A file's new contents: written beside it under a name of their own, then in its place at once, with what belongs to the file (permissions, tags).
// was: the window's own file, held open: another file that has taken its name meanwhile is not this one. (None left of it: replaced by an app's save.)
static int DMFinderSave(DMFinderSpot *s, NSData *data, int was) {   // (0 or errno; a file that is gone is not made again)
    const char *n = DMFinderLeaf(s), *part = [@".msbd-" stringByAppendingString:NSUUID.UUID.UUIDString].fileSystemRepresentation, *b = data.bytes; size_t left = data.length; struct stat st, my;
    int old = openat(s->up, n, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC), err = 0; if (old < 0) return errno;
    if (fstat(old, &st) == 0 && was >= 0 && fstat(was, &my) == 0 && my.st_nlink > 0 && (my.st_dev != st.st_dev || my.st_ino != st.st_ino)) { close(old); return ENOENT; }
    int fd = fstat(old, &st) == 0 && S_ISREG(st.st_mode) ? openat(s->up, part, O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC, 0600) : (errno = EINVAL, -1);
    if (fd < 0) { err = errno; close(old); return err; }
    fcopyfile(old, fd, NULL, COPYFILE_METADATA);   // (first: the time is the writing's)
    while (left && !err) { ssize_t w = write(fd, b, MIN(left, (size_t)1 << 20)); if (w >= 0) { b += w; left -= (size_t)w; } else if (errno != EINTR) err = errno; }
    futimens(fd, NULL);
    if (!err && fsync(fd) != 0 && errno != ENOTSUP && errno != EINVAL) err = errno;
#ifdef MSBD_M11_UNIT_TEST
    if (gMSBDTestCopiedFn) gMSBDTestCopiedFn();
#endif
    if (!err && (fstatat(s->up, n, &my, AT_SYMLINK_NOFOLLOW) != 0 || my.st_dev != st.st_dev || my.st_ino != st.st_ino)) err = ENOENT;   // (the writing can take long)
    if (!err && renameat(s->up, part, s->up, n) != 0) err = errno;
    if (err) unlinkat(s->up, part, 0);
    close(fd); close(old);
    return err;
}
// (a move to another volume, its copy whole: 0 or errno; left: how many items are not in it as they are now)
static int DMFinderTakeSeen(int up, const char *leaf, NSString *path, NSUInteger *left) {
    NSUInteger before = *left; struct stat st, in; if (fstatat(up, leaf, &st, AT_SYMLINK_NOFOLLOW) != 0) return errno == ENOENT ? 0 : errno;
    if (!CFSetContainsValue(tFinderSeen, DMFinderMark(path, &st))) { ++*left; return 0; }
    if (!S_ISDIR(st.st_mode)) return unlinkat(up, leaf, 0) == 0 ? 0 : errno;
    int fd = openat(up, leaf, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC), err = 0; if (fd < 0) return errno;
    if (fstat(fd, &in) != 0 || in.st_dev != st.st_dev || in.st_ino != st.st_ino || fstat(up, &st) != 0 || in.st_dev != st.st_dev) err = EBUSY;
    NSArray<NSString *> *kids = err ? nil : DMFinderNamesIn(fd); if (!kids && !err) err = errno;
    BOOL own = err || DMFinderKeepsTags(fd);
    for (NSString *k in DMFinderTagsLast(kids)) @autoreleasepool {
        if (!own && [k hasPrefix:@"._"] && fstatat(fd, [k substringFromIndex:2].fileSystemRepresentation, &in, AT_SYMLINK_NOFOLLOW) == 0) continue;   // (the tags of one that stays, stay with it)
        NSString *beside = own ? nil : [@"._" stringByAppendingString:k];   // (and what came under that name or changed, and is in no copy, would go with "name": both stay)
        if (beside && fstatat(fd, beside.fileSystemRepresentation, &in, AT_SYMLINK_NOFOLLOW) == 0 && !CFSetContainsValue(tFinderSeen, DMFinderMark([path stringByAppendingPathComponent:beside], &in))) { ++*left; continue; }
        if ((err = DMFinderTakeSeen(fd, k.fileSystemRepresentation, [path stringByAppendingPathComponent:k], left))) break;
    }
    // (a folder something stays in is never asked to go: to the system one with nothing but "._" files in it counts as empty, and it takes them away with it)
    if (!err && *left == before) { kids = DMFinderNamesIn(fd); if (!kids) err = errno; else if (kids.count) ++*left; }   // (something came just now)
    close(fd); if (err || *left != before) return err;
    if (unlinkat(up, leaf, AT_REMOVEDIR) == 0) return 0;
    if (errno != ENOTEMPTY && errno != EEXIST) return errno;
    ++*left; return 0;
}
// A copy on a drive, written out for good: 0, or the drive's word that it could not. (Another answer, of a drive that knows no such order too, is no such word.)
static int DMFinderWrittenOut(DMFinderSpot *d) {
    int e = 0;
#ifdef MSBD_M11_UNIT_TEST
    if (gMSBDTestWrittenOut >= 0) e = gMSBDTestWrittenOut; else
#endif
    if (DMFinderDriveRoot(DMFinderReal(d.path.stringByDeletingLastPathComponent)) && (e = fsync_volume_np(d->up, SYNC_VOLUME_FULLSYNC | SYNC_VOLUME_WAIT)) < 0) e = errno;   // (it returns the error itself and leaves errno alone)
    return e == EIO || e == ENXIO || e == ENODEV || e == ENOSPC || e == EROFS || e == EDEVERR ? e : 0;
}
// A move to another volume: a copy, whole, on a drive written to it for good, and only then the source goes. *whole: the copy stands, a stop comes too late.
static NSError *DMFinderCarry(DMFinderSpot *s, DMFinderSpot *d, uint64_t dlTok, int64_t *doneBytes, int64_t totalBytes, _Atomic int *cancelPtr, BOOL *whole) {
    CFMutableSetRef was = tFinderSeen; tFinderSeen = CFSetCreateMutable(NULL, 0, NULL); NSUInteger left = 0;
    NSError *e = DMFinderCopyTreeTracked(s, d, dlTok, doneBytes, totalBytes, cancelPtr);
    if (!e) {
        if (whole) *whole = YES;
#ifdef MSBD_M11_UNIT_TEST
        if (gMSBDTestCopiedFn) gMSBDTestCopiedFn();
#endif
        int out = DMFinderWrittenOut(d);
        struct stat there; if (!out && fstatat(d->up, DMFinderLeaf(d), &there, AT_SYMLINK_NOFOLLOW) != 0) out = errno;   // (a drive that was pulled out may answer anything: the copy itself is looked for)
        if (out) e = DMFinderError([NSString stringWithFormat:@"“%@” was copied, but the drive could not write it for good (%s). The original stayed where it was.", s.path.lastPathComponent, strerror(out)]);
        DMFinderSpot *beside = [DMFinderSpot new]; beside->up = fcntl(s->up, F_DUPFD_CLOEXEC, 0); beside.path = [s.path.stringByDeletingLastPathComponent stringByAppendingPathComponent:[@"._" stringByAppendingString:s.path.lastPathComponent]];
        if (!out && !DMFinderKeepsTags(s->up) && fstatat(s->up, DMFinderLeaf(beside), &there, AT_SYMLINK_NOFOLLOW) == 0 && there.st_size > 0 && !DMFinderIsTags(beside))   // (a file of the user's own: the drive would take it away too)
            return CFRelease(tFinderSeen), tFinderSeen = was, DMFinderError([NSString stringWithFormat:@"“%@” was copied, but the original stayed where it was: “%@” beside it would go with it.", s.path.lastPathComponent, beside.path.lastPathComponent]);
        int r = out ? 0 : DMFinderTakeSeen(s->up, DMFinderLeaf(s), s.path, &left);
        if (r) e = DMFinderStepError(r, s.path);
        else if (left && tFinderBareTags) e = DMFinderError([NSString stringWithFormat:@"“%@” was copied, but this drive could not take the tags of “%@”. The original with them stayed where it was.", s.path.lastPathComponent, @(tFinderBare)]);
        else if (left) e = DMFinderError([NSString stringWithFormat:@"“%@” was copied, but something in it was added or changed meanwhile. That stayed where it was.", s.path.lastPathComponent]);
    }
    CFRelease(tFinderSeen); tFinderSeen = was;
    return e;
}
// One item by two names: the same folder, and a disk that takes the two names for one (their case, or how an accent is put together). Such a rename is
// the file system's own: NSFileManager says the name is taken.
static NSString *DMFinderFileKey(NSString *p) { struct stat st; return p.length && lstat(p.fileSystemRepresentation, &st) == 0 ? [NSString stringWithFormat:@"%d:%llu", (int)st.st_dev, (unsigned long long)st.st_ino] : nil; }
static BOOL DMFinderSameItem(NSString *a, NSString *b) {
    return [a.lastPathComponent compare:b.lastPathComponent options:NSCaseInsensitiveSearch] == NSOrderedSame && [a.stringByDeletingLastPathComponent isEqualToString:b.stringByDeletingLastPathComponent] && [DMFinderFileKey(a) isEqualToString:DMFinderFileKey(b)];
}
// (never over anything that is there; it names no other volume, so a folder on one that is mounted inside the iPad's is copied)
static NSError *DMFinderMoveItem(DMFinderSpot *s, DMFinderSpot *d) {
    const char *a = DMFinderLeaf(s), *b = DMFinderLeaf(d); struct stat st;
#ifdef MSBD_M11_UNIT_TEST
    if (gMSBDTestCopiedFn) gMSBDTestCopiedFn();
#endif
    if (![s.path isEqualToString:d.path] && DMFinderSameItem(s.path, d.path)) return renameat(s->up, a, s->up, b) == 0 ? nil : DMFinderStepError(errno, d.path);
    if (renameatx_np(s->up, a, d->up, b, RENAME_EXCL) == 0) return nil;
    int err = errno;
    if ((err == ENOTSUP || err == EINVAL) && fstatat(d->up, b, &st, AT_SYMLINK_NOFOLLOW) != 0) { if (renameat(s->up, a, d->up, b) == 0) return nil; err = errno; }   // (a drive that knows no such rename)
    if (err != EXDEV) return DMFinderStepError(err, err == ENOENT ? s.path : d.path);
    return DMFinderCarry(s, d, 0, NULL, 0, NULL, NULL);
}
// One move or copy (dst: a free name, worked out on this queue). A move to another volume is a copy, whole, and only then the source goes: a stop between
// the two leaves the source.
static NSError *DMFinderTransfer(NSString *src, NSString *dst, BOOL copy, BOOL otherVolume) {
    NSError *no = nil, *ce = nil; __block NSError *e = nil;
    DMFinderSpot *s = DMFinderSpotOf(src, copy ? DM_FROM : DM_TAKE, gFinderWays, &no), *d = s ? DMFinderSpotOf(dst, DM_INTO, gFinderWays, &no) : nil; if (!d) return no;
    NSError *(^step)(void) = ^NSError *{ return copy ? DMFinderCopyTreeTracked(s, d, 0, NULL, 0, NULL) : otherVolume ? DMFinderCarry(s, d, 0, NULL, 0, NULL, NULL) : DMFinderMoveItem(s, d); };
    if (!DMFinderCoordinated(src) && !DMFinderCoordinated(dst)) return step();
    NSFileCoordinator *fc = [[NSFileCoordinator alloc] initWithFilePresenter:nil];
    NSURL *su = [NSURL fileURLWithPath:src], *du = [NSURL fileURLWithPath:dst];
    if (copy) [fc coordinateReadingItemAtURL:su options:0 writingItemAtURL:du options:NSFileCoordinatorWritingForReplacing error:&ce byAccessor:^(NSURL *r, NSURL *w) { e = step(); }];
    else [fc coordinateWritingItemAtURL:su options:NSFileCoordinatorWritingForMoving writingItemAtURL:du options:NSFileCoordinatorWritingForReplacing error:&ce byAccessor:^(NSURL *a, NSURL *b) { if (!(e = step())) [fc itemAtURL:a didMoveToURL:b]; }];
    return e ?: ce;
}
static BOOL DMFinderWasStopped(NSError *e) { return e && [e.domain isEqualToString:NSCocoaErrorDomain] && e.code == NSUserCancelledError; }
#ifndef MSBD_FINDER_OTHER_DISK
#define MSBD_FINDER_OTHER_DISK(a, b) ((a) != (b))   // (a Mac test, with one disk, sets its own)
#endif
static NSError *DMFinderTransferTracked(NSString *src, NSString *dst, BOOL copy, BOOL otherVolume) {
    if (!copy && !otherVolume) return DMFinderTransfer(src, dst, NO, NO);
    NSError *no = nil; DMFinderSpot *s = DMFinderSpotOf(src, copy ? DM_FROM : DM_TAKE, gFinderWays, &no), *d = s ? DMFinderSpotOf(dst, DM_INTO, gFinderWays, &no) : nil; if (!d) return no;   // (held from here on)
    DMFinderDLLook();
    // (watched: by the Downloads stack, or by the progress window for a copy to another volume -- within one volume a copy is a clone, done at once)
    BOOL watched = gFinderDLWatched && gFinderDLBegin && gFinderDLEnd && gFinderDLWatched(dst.UTF8String);
    struct stat st, to;
    if (!watched && !(gFinderMeter.done && fstatat(s->up, DMFinderLeaf(s), &st, AT_SYMLINK_NOFOLLOW) == 0 && fstat(d->up, &to) == 0 && MSBD_FINDER_OTHER_DISK(st.st_dev, to.st_dev)))
        return DMFinderTransfer(src, dst, copy, otherVolume);
    int64_t total = -1;   // (only the Downloads stack asks how much it is: DMFinderTaskSizes has counted it for the window already, and a folder is not walked twice)
    if (watched && lstat(src.fileSystemRepresentation, &st) == 0) {
        total = S_ISDIR(st.st_mode) ? (int64_t)MAX(0LL, DMFDFolderSizeUntil(src, INT64_MAX, gFinderMeter.stop)) : (int64_t)st.st_size;
    }
    // (the x's flag: a plain _Atomic int, never __block -- the Dock gets its address before any block exists, and a __block variable moves to
    //  the heap when Foundation copies the accessor block: the x then wrote the old stack slot. The blocks capture the pointer by value; the
    //  coordinate calls return after their accessor ran, and MSBDDownloadsFinderEnd drops the Dock's copy of the pointer before this returns.)
    _Atomic int cancelFlag = 0;
    _Atomic int *cancelPtr = &cancelFlag;
    __block int64_t doneBytes = 0;
    uint64_t dlTok = !watched ? 0 : gFinderDLBegin(dst.lastPathComponent.UTF8String, dst.stringByDeletingLastPathComponent.UTF8String, dst.UTF8String, total, cancelPtr);
    __block NSError *e = nil; NSError *ce = nil; __block BOOL whole = NO;
    if (!DMFinderCoordinated(src) && !DMFinderCoordinated(dst)) {
        e = copy ? DMFinderCopyTreeTracked(s, d, dlTok, &doneBytes, total, cancelPtr) : DMFinderCarry(s, d, dlTok, &doneBytes, total, cancelPtr, &whole);
    } else {
        NSFileCoordinator *fc = [[NSFileCoordinator alloc] initWithFilePresenter:nil];
        NSURL *su = [NSURL fileURLWithPath:src], *du = [NSURL fileURLWithPath:dst];
        if (copy) {
            [fc coordinateReadingItemAtURL:su options:0 writingItemAtURL:du options:NSFileCoordinatorWritingForReplacing error:&ce byAccessor:^(NSURL *r, NSURL *w) {
                e = DMFinderCopyTreeTracked(s, d, dlTok, &doneBytes, total, cancelPtr);
            }];
        } else {
            [fc coordinateWritingItemAtURL:su options:NSFileCoordinatorWritingForMoving writingItemAtURL:du options:NSFileCoordinatorWritingForReplacing error:&ce byAccessor:^(NSURL *a, NSURL *b) {
                BOOL there = NO; e = DMFinderCarry(s, d, dlTok, &doneBytes, total, cancelPtr, &there); whole = there;
                if (!e) [fc itemAtURL:a didMoveToURL:b];
            }];
        }
        if (!e && ce) e = ce;
    }
    // (the x counts until the copy is whole: after that the item stands there and the source is on its way out, so it is a move that was done, with its Undo)
    if (watched) gFinderDLEnd(dlTok, e && !whole ? 1 : 0, dst.UTF8String);
    return e;
}
#ifdef MSBD_M11_UNIT_TEST
#undef DMFinderCoordinated
#endif
// Finder's Trash is a real folder of its own: were /var/mobile/.Trash ever a link (another tool made it one), Move to Trash would move the user's
// files through it and Empty Trash would erase wherever it points. Then the Trash is not used at all.
static BOOL DMFinderTrashIsSound(void) {
    struct stat st;
    if (lstat(kFinderTrash.fileSystemRepresentation, &st) != 0) return errno == ENOENT;   // (not there yet: made as a folder when first needed)
    return S_ISDIR(st.st_mode) && [DMFinderReal(kFinderTrash) isEqualToString:kFinderTrash];
}
// The Trash folder t made ready for Move to Trash (Finder's own or a drive's is made when first needed, and must be a real folder): nil or why not.
static NSError *DMFinderPrepareTrash(NSString *t) {
    BOOL drive = DMFinderDriveTrashOf(t) != nil;
    if (!drive && ![t isEqualToString:kFinderTrash]) return [[NSFileManager defaultManager] fileExistsAtPath:t] ? nil : DMFinderError(@"iCloud Drive's Trash isn't on this iPad.");   // (kept by iCloud, never made here)
    if (drive ? !DMFinderDriveTrashIsSound(t) : !DMFinderTrashIsSound()) return DMFinderError(@"The Trash is not a folder of its own here.");
    if (drive) {   // (one level at a time with mkdir, each checked: never through a link -- logic test 1.2.3)
        NSString *parent = t.stringByDeletingLastPathComponent;
        struct stat pst;
        if (lstat(parent.fileSystemRepresentation, &pst) != 0) mkdir(parent.fileSystemRepresentation, 0755);
        if (lstat(parent.fileSystemRepresentation, &pst) != 0 || !S_ISDIR(pst.st_mode) || ![DMFinderReal(parent) isEqualToString:parent]) return DMFinderError(@"The Trash is not a folder of its own here.");
        struct stat tst;
        if (lstat(t.fileSystemRepresentation, &tst) != 0) mkdir(t.fileSystemRepresentation, 0700);
    } else [[NSFileManager defaultManager] createDirectoryAtPath:t withIntermediateDirectories:YES attributes:nil error:nil];
    if (drive ? !DMFinderDriveTrashIsSound(t) : !DMFinderTrashIsSound()) return DMFinderError(@"The Trash is not a folder of its own here.");
    return nil;
}
// A path on a drive that is no longer connected: inside LiveFiles at least as deep as a volume (<LiveFiles>/<provider>/<volume>...), and on no
// mounted drive. LiveFiles itself and a provider folder are not "a gone drive" (a window browsing them was sent away at every plug, logic test 1.2.3).
static BOOL DMFinderOnGoneDrive(NSString *p) {
    if (!p.length) return NO;
    NSString *n = DMFinderNorm(p), *lf = DMFinderNorm(kFinderLiveFiles);
    if (!DMFinderInside(n, lf) || n.pathComponents.count < lf.pathComponents.count + 2) return NO;
    return !DMFinderDriveRoot(DMFinderReal(p));
}
// After an error on a drive: was it unplugged meanwhile? Then that is the reason given (not the file system's own words).
static NSError *DMFinderDriveGoneError(NSError *e, NSArray<NSString *> *paths) {
    if (!e) return nil;
    DMFinderDrivesForget();
    for (NSString *p in paths) {
        if (!DMFinderInside(DMFinderNorm(p), DMFinderNorm(kFinderLiveFiles))) continue;
        NSArray *c = DMFinderNorm(p).pathComponents, *lf = DMFinderNorm(kFinderLiveFiles).pathComponents;
        if (c.count < lf.count + 2) continue;
        NSString *root = [NSString pathWithComponents:[c subarrayWithRange:NSMakeRange(0, lf.count + 2)]];
        if (!DMFinderDriveInfo(root)) return [NSError errorWithDomain:@"Finder" code:2 userInfo:@{NSLocalizedDescriptionKey: [NSString stringWithFormat:@"The drive “%@” was disconnected.", DMFinderDriveNameFor(root)]}];
    }
    return e;
}
static NSError *DMFinderRemove(NSString *p) {   // (deletes ONLY inside Finder's own Trash: Empty Trash and Delete Immediately, nothing else)
    // (the item's own place: an alias in the Trash is deleted itself -- never followed to what it points at, and never refused for pointing outside)
    NSString *r = DMFinderRealItem(p), *dt = DMFinderDriveTrashOf(r);   // (or a drive's Trash: <volume>/.Trashes/501, a real folder, not the folder itself)
    BOOL ok = dt ? DMFinderDriveTrashIsSound(dt) && ![r isEqualToString:dt] : DMFinderTrashIsSound() && DMFinderInside(r, kFinderTrash) && ![r isEqualToString:kFinderTrash];
    if (!ok) return DMFinderError([NSString stringWithFormat:@"“%@” is not in the Trash.", p.lastPathComponent]);
    NSFileManager *fm = [NSFileManager defaultManager];
    __block NSError *e = nil; NSError *ce = nil;
    if (!DMFinderCoordinated(p)) { [fm removeItemAtPath:p error:&e]; return e; }
    [[[NSFileCoordinator alloc] initWithFilePresenter:nil] coordinateWritingItemAtURL:[NSURL fileURLWithPath:p] options:NSFileCoordinatorWritingForDeleting error:&ce byAccessor:^(NSURL *u) { [fm removeItemAtURL:u error:&e]; }];
    return e ?: ce;
}
// Save Downloads To (F64; statusbar/MSBDDownloadPlace.m asks, on DMFinderFileQueue): one finished download into a folder, as Finder moves a file: the same
// places, the same room and FAT32 rules, a taken name gets " 2". The browser app's note has the names of both folders only, and where a name in an app's own
// folder leads the app can change at any moment: so both are held open before anything is judged, and the move goes through them.
#include "../common/DownloadPlace.h"
static NSError *DMFinderPlaceRoom(NSString *dir, NSString *into, BOOL large, unsigned long long bytes) {   // (another disk: its format's limit, its room. large: over 4 GB)
    if (large && DMFinderFATDriveOf(into)) return DMFinderError(@"It is larger than 4 GB. The drive is formatted as FAT32, which can’t store files larger than 4 GB.");
    return bytes + (DMFinderDriveRoot(into) ? 0 : 200ULL * 1024 * 1024) > DMFinderFreeSpace(into) ? DMFinderError([NSString stringWithFormat:@"There isn’t enough free space in “%@”.", dir.lastPathComponent]) : nil;
}
static NSError *DMFinderPlaceNone(NSString *dir) { return DMFinderError([NSString stringWithFormat:@"The folder “%@” isn’t there or can’t be written to.", dir.lastPathComponent ?: @""]); }
// The same questions for a file that only its app can see (its size, this folder). Returns the folder's own path, without a link in it, or nil and why.
static NSString *DMFinderMayPlace(NSString *dir, unsigned long long bytes, NSError **err) {
    NSString *into = nil; struct stat a, b; int fd = dir.length ? DMFinderHold(dir, &into) : -1;
    NSError *e = fd < 0 || fstat(fd, &b) != 0 || !DMFinderCanWriteInto(into) ? DMFinderPlaceNone(dir) : nil;
    if (!e && stat("/private/var/mobile", &a) == 0 && a.st_dev != b.st_dev) e = DMFinderPlaceRoom(dir, into, bytes > 4294967295ULL, bytes);
    if (fd >= 0) close(fd);
    if (e && err) *err = e;
    return e ? nil : into;
}
static int DMFinderPlaceName(int from, const char *a, int into, const char *b) {   // (0 or errno; never over anything that is there)
    struct stat st; if (renameatx_np(from, a, into, b, RENAME_EXCL) == 0) return 0;
    if (errno != ENOTSUP && errno != EINVAL) return errno;
    if (fstatat(into, b, &st, AT_SYMLINK_NOFOLLOW) == 0) return EEXIST;   // (a drive that knows no such rename)
    return renameat(from, a, into, b) == 0 ? 0 : errno;
}
// One try at one name: 0, EEXIST (taken meanwhile: the next one) or errno. At each moment there is one whole copy under a name the user can see: a rename, or,
// to another disk (*other) and where a rename is refused, a copy under a hidden name, written out, that gets its name when it is whole; then the first one goes.
// file: it has to be a plain file still, when it is there.
static int DMFinderPlaceStep(DMFinderSpot *s, DMFinderSpot *d, NSString *ident, BOOL file, BOOL *other, NSError **why) {
    const char *a = DMFinderLeaf(s), *b = DMFinderLeaf(d); struct stat st = { 0 }; int r;
    if (!*other) {
        if (!(r = DMFinderPlaceName(s->up, a, d->up, b))) {
#ifdef MSBD_M11_UNIT_TEST
            if (gMSBDTestCopiedFn) gMSBDTestCopiedFn();
#endif
            if (!file || (fstatat(d->up, b, &st, AT_SYMLINK_NOFOLLOW) == 0 && S_ISREG(st.st_mode))) return 0;
            if (DMFinderPlaceName(d->up, b, s->up, a) != 0 && S_ISLNK(st.st_mode)) unlinkat(d->up, b, 0);   // (its old name is taken again: an alias of the app's does not stay)
            return EINVAL;
        }
        if (r != EPERM && r != EACCES && r != EXDEV) return r;
        *other = YES;   // (a sandbox may allow both folders and still refuse a rename between them)
    }
    DMFinderSpot *h = [DMFinderSpot new]; h->up = fcntl(d->up, F_DUPFD_CLOEXEC, 0); if (h->up < 0) return errno;
    h.path = [d.path.stringByDeletingLastPathComponent stringByAppendingPathComponent:MSBDSaveToPartName(ident)]; const char *half = DMFinderLeaf(h);
    DMFinderRemoveAt(h->up, half, YES);   // (this download's own half from a try that was cut off)
    CFMutableSetRef was = tFinderSeen; tFinderSeen = CFSetCreateMutable(NULL, 0, NULL); NSUInteger left = 0;
    NSError *e = DMFinderCopyTreeTracked(s, h, 0, NULL, 0, NULL); r = e ? EIO : 0;
    if (!e) {
        int fd = openat(h->up, half, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC);
        r = fd < 0 || fstat(fd, &st) != 0 || fsync(fd) != 0 ? errno : file && !S_ISREG(st.st_mode) ? EINVAL : 0;
        if (fd >= 0) close(fd);
        if (!r) r = DMFinderWrittenOut(h);
        if (!r) r = DMFinderPlaceName(h->up, half, d->up, b);
        if (r) DMFinderRemoveAt(h->up, half, YES); else DMFinderTakeSeen(s->up, a, s.path, &left);   // (what can't go stays in Downloads: two of it, none lost)
    }
    CFRelease(tFinderSeen); tFinderSeen = was; *why = e;
    return r;
}
// box: the container of a web app or Reynard, whose file is in its own Downloads there (nil: Safari's, in the user's places). Returns where the file is now, or
// nil and why: then it is where it was.
static NSString *DMFinderPlaceDownload(NSString *src, NSString *dir, NSString *name, NSString *ident, NSString *box, NSError **err) {
    NSString *shown = name.length ? name : src.lastPathComponent, *from = nil, *into = nil, *made = nil;
    NSError *e = nil; struct stat a, b, f; DMFinderSpot *s = [DMFinderSpot new], *d = [DMFinderSpot new]; s.path = src;
    BOOL item = ![@[@"", @"/", @".", @".."] containsObject:src.lastPathComponent ?: @""];   // (these name a folder on the way, not an item in it)
    s->up = box ? MSBDWayInto(box.fileSystemRepresentation, kMSBDSaveToGeckoFolder.fileSystemRepresentation, 0) : DMFinderHold(src.stringByDeletingLastPathComponent, &from);
    d->up = dir.length ? DMFinderHold(dir, &into) : -1;
    BOOL may = item && s->up >= 0 && fstatat(s->up, DMFinderLeaf(s), &f, AT_SYMLINK_NOFOLLOW) == 0 && (box ? S_ISREG(f.st_mode) : DMFinderCanChange([from stringByAppendingPathComponent:src.lastPathComponent]));
    BOOL into1 = d->up >= 0 && fstat(d->up, &b) == 0, same = may && into1 && box && fstat(s->up, &a) == 0 && a.st_dev == b.st_dev && a.st_ino == b.st_ino;   // (a new name where it is)
    if (!may) e = DMFinderError(@"It can’t be moved from where it is.");
    else if (!into1 || !(same || DMFinderCanWriteInto(into))) e = DMFinderPlaceNone(dir);
    BOOL other = !e && f.st_dev != b.st_dev;
    if (other) e = DMFinderPlaceRoom(dir, into, DMFinderFATDriveOf(into) && DMFinderTooBigForFAT(src), S_ISDIR(f.st_mode) ? (unsigned long long)MAX(0LL, DMFDFolderSize(src, DMFinderFreeSpace(into))) : (unsigned long long)f.st_size);
    BOOL coordinated = DMFinderCoordinated(src) || DMFinderCoordinated(dir); __block BOOL copied = other;
    for (int n = 0; n < 8 && !made && !e; n++) {
        NSString *to = DMFinderFreeName(dir, shown, @""); NSURL *su = [NSURL fileURLWithPath:src], *du = [NSURL fileURLWithPath:to];
        __block int r = -1; __block NSError *why = nil; NSError *ce = nil; d.path = to;
        dispatch_block_t step = ^{ NSError *w = nil; r = DMFinderPlaceStep(s, d, ident, box != nil, &copied, &w); why = w; };
        NSFileCoordinator *fc = coordinated ? [[NSFileCoordinator alloc] initWithFilePresenter:nil] : nil;
        if (!fc) step();
        else [fc coordinateWritingItemAtURL:su options:NSFileCoordinatorWritingForMoving writingItemAtURL:du options:0 error:&ce byAccessor:^(NSURL *x, NSURL *y) { step(); if (!r) [fc itemAtURL:x didMoveToURL:y]; }];
        if (!r) made = to;
        else if (r != EEXIST || n == 7) e = why ?: r == EINVAL ? DMFinderError(@"It can’t be moved from where it is.") : r > 0 ? DMFinderStepError(r, to) : ce ?: DMFinderStepError(EIO, to);   // (-1: the coordinator gave no turn)
    }
    if (!made) e = DMFinderDriveGoneError(e, @[dir ?: @""]);
    DMLog([NSString stringWithFormat:@"[saveto] %@%@", made ? @"put in its place" : @"stays in Downloads: ", made ? (other ? @" (another volume)" : @"") : e.localizedDescription]);
    if (!made && err) *err = e;
    return made;
}
// Every Finder window showing one of these folders reads it again.
static void (*gFinderDesktopFoldersChanged)(NSSet<NSString *> *folders);   // (set by Desktop.h: the desktop reads its folder again too)
static void DMFinderRefreshFolders(NSSet<NSString *> *dirs) {
    NSMutableSet *want = [NSMutableSet set];
    for (NSString *d in dirs) { [want addObject:DMFinderNorm(d)]; [want addObject:DMFinderReal(d)]; if (DMFinderDriveTrashOf(DMFinderReal(d))) [want addObject:kFinderTrash]; }   // (a drive's Trash: the Trash shows it)
    if (gFinderDesktopFoldersChanged) gFinderDesktopFoldersChanged(want);
    for (DMNativeWindow *w in DMNativeWindowsEverywhere()) {   // (another display's too: the Trash and a drive there stayed as they were, 646)
        if (![w isKindOfClass:NSClassFromString(@"DMFinderWindow")]) continue;
        NSString *p = [(id)w path];
        if (p && ([want containsObject:DMFinderNorm(p)] || [want containsObject:DMFinderReal(p)])) [(id)w refresh];
    }
}
// Undo (Command-Z): the last operations, each with what undoes it -- moves, renames, Move to Trash and Put Back go back; copies, duplicates and
// new folders go to the Trash (as on a Mac). Delete Immediately and Empty Trash can't be undone (they say so first).
static NSMutableArray<NSDictionary *> *gFinderUndo;
static NSMutableArray<NSDictionary *> *gFinderRedo;   // (what Undo took back, for Redo -- FinderEdit.h; anything new empties it)
static BOOL gFinderRedoKeep;                          // (Redo itself: what is left stays)
static unsigned long gFinderUndoEpoch;                // (goes up with everything new: an Undo still at work then offers no Redo, it would come after what is new)
static BOOL gFinderCounted;                           // (what is pushed now had its place in that order when it began: a long copy, Undo pressed after it began)
static void DMFinderNewWork(void) { gFinderUndoEpoch++; }   // (a job begins; at its end DMFinderPushWork)
// One Undo or Redo at a time: the next one waits, else a second one takes its turn from lists the first has not written into yet, and steps are lost or
// change places. NO: `again` comes when the one before is over. Whoever got YES says DMFinderUndoOver at its end, on the main queue as well.
static BOOL gFinderUndoBusy; static NSMutableArray<dispatch_block_t> *gFinderUndoNext;
static BOOL DMFinderUndoTurn(dispatch_block_t again) {
    if (!gFinderUndoBusy) return gFinderUndoBusy = YES;
    if (!gFinderUndoNext) gFinderUndoNext = [NSMutableArray array];
    if (gFinderUndoNext.count < 30) [gFinderUndoNext addObject:[again copy]];
    return NO;
}
static void DMFinderUndoOver(void) {
    gFinderUndoBusy = NO; dispatch_block_t next = gFinderUndoNext.firstObject;
    if (next) { [gFinderUndoNext removeObjectAtIndex:0]; next(); }
}
// A sticky note in the Trash (1.8.8.1, DesktopNotes.h): its file's origin is a marker, never a path. Put Back and Undo make it a note again there --
// a Finder before 1.8.8.1 finds no folder for it and says so ("The folder ... is no longer there"), nothing moves.
#include "../common/StickyNotes.h"   // (MSBD_NOTE_TRASH_ORIGIN)
static void DMStickyPutBack(NSString *path, void (^done)(NSError *e));
static void DMStickyUndoTrash(NSArray<NSArray<NSString *> *> *pairs, DMFinderWindow *window);
static BOOL DMTextViewEditKey(UITextView *text, UIKey *key, BOOL editable);   // (TextEdit's Command editing keys, for a name being edited too)
static void DMFinderPushUndo(NSString *kind, NSString *what, NSArray<NSArray<NSString *> *> *pairs) {
    if (!pairs.count) return;
    if (!gFinderRedoKeep) [gFinderRedo removeAllObjects];
    if (!gFinderRedoKeep && !gFinderCounted) gFinderUndoEpoch++;
    if (!gFinderUndo) gFinderUndo = [NSMutableArray array];
    [gFinderUndo addObject:@{@"kind": kind, @"what": what, @"pairs": pairs}];
    if (gFinderUndo.count > 30) [gFinderUndo removeObjectAtIndex:0];
}
static void DMFinderPushWork(NSString *kind, NSString *what, NSArray<NSArray<NSString *> *> *pairs) { gFinderCounted = YES; DMFinderPushUndo(kind, what, pairs); gFinderCounted = NO; }
static NSString *DMFinderNames(NSArray<NSString *> *paths) {   // "“a.txt”", "“a.txt” and 2 more"
    NSString *first = [NSString stringWithFormat:@"“%@”", [paths.firstObject lastPathComponent] ?: @"?"];
    return paths.count > 1 ? [first stringByAppendingFormat:@" and %lu more", (unsigned long)paths.count - 1] : first;
}


static void DMFinderWatchDrives(void);
static void DMFinderDrivesCheck(NSString *why);
static void DMDriveGoneWindows(void);
#include "FinderProgress.h"
#define MSBD_FINDER_NAMES_IMPL 1
#include "../common/FinderNames.h"
#include "../common/SelectRule.h"
@interface DMFinderWindow (EditPrivate)   // (FinderEdit.h)
- (void)dm_askTaken:(NSArray<NSString *> *)paths into:(NSString *)dir copy:(BOOL)copy then:(void (^)(NSSet<NSString *> *replace))go;
- (BOOL)dm_editKey:(UIKey *)key flags:(UIKeyModifierFlags)m;
- (void)dm_arrow:(int)go shift:(BOOL)shift;
- (void)dm_renameAsked:(NSString *)path to:(NSString *)name;
- (void)dm_renamePairs:(NSArray<NSArray<NSString *> *> *)pairs as:(int)as;
- (BOOL)dm_isOnName:(CGPoint)p of:(DMFinderItem *)it;
- (void)dm_renameSoon:(NSString *)path;
- (void)dm_showOriginalOf:(DMFinderItem *)it;
- (BOOL)dm_typed:(NSString *)c;
@end
static BOOL DMFinderGoesBack(NSString *kind, NSString *src);
static void DMFinderClipboardFollow(NSArray<NSArray<NSString *> *> *pairs);
static NSArray<NSString *> *DMFinderSide(NSArray<NSArray<NSString *> *> *pairs, NSUInteger i);
// What a new item had replaced, out of the Trash again and in its place (Undo, or the new one could not come).
// Held to the same rules as every move of Finder's. nil: it stands there again. Else where it is instead, in words: in the Trash, gone from it, or back
// under another name. `which` (DMFinderFileKey) is the file itself: what Undo puts into the Trash takes the name of one that is gone from there.
static NSError *DMFinderReplacedBack(NSString *old, NSString *which, NSString *place, NSMutableSet *touched) {
    NSString *dir = place.stringByDeletingLastPathComponent, *name = place.lastPathComponent;
    [touched addObject:old.stringByDeletingLastPathComponent]; [touched addObject:dir];
    if (![DMFinderFileKey(old) isEqualToString:which ?: @""]) return DMFinderError([NSString stringWithFormat:DMFinderOnGoneDrive(old) ? @"The “%@” that was replaced is in the Trash of that drive." : @"The “%@” that was replaced is no longer in the Trash.", name]);
    NSString *to = DMFinderTaken(place) ? DMFinderFreeName(dir, name, @"") : place;
    NSError *e = !DMFinderCanChange(old) || !DMFinderCanWriteInto(dir) ? DMFinderError(@"That place is outside your own files now.") : DMFinderTransfer(old, to, NO, NO);
    if (e) return DMFinderError([NSString stringWithFormat:@"The “%@” that was replaced is still in the Trash. %@", name, e.localizedDescription ?: @""]);
    DMFinderSetOrigin(to, nil);
    return to == place ? nil : DMFinderError([NSString stringWithFormat:@"The “%@” that was replaced is back as “%@”: its name was taken.", name, to.lastPathComponent]);
}
// What went wrong, and what became of the items that had been replaced (one said, the others counted): never lost behind an earlier error.
static NSError *DMFinderWithStays(NSError *e, NSArray<NSString *> *stays) {
    if (!stays.count) return e;
    NSString *s = stays.count == 1 ? stays[0] : [stays[0] stringByAppendingFormat:@" %lu more that were replaced aren't in their places either.", (unsigned long)stays.count - 1];
    if (!e) return DMFinderError(s);
    NSMutableDictionary *info = [NSMutableDictionary dictionaryWithDictionary:e.userInfo ?: @{}]; info[NSLocalizedDescriptionKey] = [NSString stringWithFormat:@"%@ %@", e.localizedDescription, s];
    return [NSError errorWithDomain:e.domain code:e.code userInfo:info];
}
// The window an operation began in may be closed when it goes on (a question, a slow drive): the work is done all the same, and Finder's own object for work
// outside a window speaks for it. DMFinderTell: where a message can be seen -- not in a window that is minimized or on its way out.
static DMFinderWindow *DMFinderOr(DMFinderWindow *w) { return w ?: DMFinderOps(); }
static BOOL DMFinderSeen(DMNativeWindow *w) { return w && !w.hidden && w.superview && [DMNativeWindowsEverywhere() containsObject:w]; }   // (a display's windows too)
static DMFinderWindow *DMFinderTell(DMFinderWindow *w) { return DMFinderSeen(w) ? w : DMFinderOps(); }
static BOOL DMFinderShows(DMFinderWindow *w, NSString *dir) {   // (its folder is dir now; Finder's own object: the desktop)
    NSString *p = w == DMFinderOps() ? DMFinderDesktopFolder(NO) ?: w.path : w.path;
    return p.length && [DMFinderNorm(p) isEqualToString:DMFinderNorm(dir)];
}
// What a job made becomes the selection where one still looks at its folder, nowhere else.
static void DMFinderSelectMade(DMFinderWindow *w, NSArray<NSString *> *made) {
    NSMutableArray *here = [NSMutableArray array]; NSString *last = nil; BOOL shows = NO;
    if (w) for (NSString *m in made) { NSString *d = m.stringByDeletingLastPathComponent; if (![d isEqualToString:last]) { last = d; shows = DMFinderShows(w, d); } if (shows) [here addObject:m]; }
    if (here.count) [w dm_selectPathsWhenListed:here];
}
// Is there room for src where it goes, and can that drive hold it? nil, or why not. Asked before anything is written: never a half-written file on a drive.
static NSError *DMFinderFits(NSString *src, NSString *dst, BOOL copy, NSNumber *known) {
    NSString *name = src.lastPathComponent, *dir = dst.stringByDeletingLastPathComponent;
    NSDictionary *fat = DMFinderFATDriveOf(dir); NSString *big = fat ? DMFinderTooBigForFAT(src) : nil;
    if (big) {   // (FAT32 stores no file over 4 GB)
        DMLog(@"[finder] drive: refused, a file over 4 GB onto a FAT32 drive");
        return [NSError errorWithDomain:@"Finder" code:3 userInfo:@{@"title": [NSString stringWithFormat:@"“%@” can't be %@ to “%@”", name, copy ? @"copied" : @"moved", fat[@"t"]],
                 NSLocalizedDescriptionKey: [NSString stringWithFormat:@"%@ is larger than 4 GB. The drive is formatted as FAT32, which can't store files larger than 4 GB.", [big isEqualToString:name] ? @"It" : [NSString stringWithFormat:@"“%@” in it", big]]}];
    }
    struct stat st; BOOL isDir = lstat(src.fileSystemRepresentation, &st) == 0 && S_ISDIR(st.st_mode);
    unsigned long long room = DMFinderFreeSpace(dir), need = known ? known.unsignedLongLongValue : isDir ? (unsigned long long)MAX(0LL, DMFDFolderSizeUntil(src, room, gFinderMeter.stop)) : (unsigned long long)st.st_size;   // (known: measured for the bar already)
    // (the 200 MB margin protects the iPad's own storage; a drive may be filled to the brim -- a 1 KB copy onto a small stick was refused, logic test 1.2.3)
    unsigned long long margin = DMFinderDriveRoot(DMFinderReal(dir)) ? 0 : 200ULL * 1024 * 1024;
    return need + margin > room ? DMFinderError([NSString stringWithFormat:@"There isn't enough free space for “%@”.", name]) : nil;
}
static BOOL DMFinderOtherVolume(NSString *src, NSString *dir) { struct stat a, b; return lstat(src.fileSystemRepresentation, &a) == 0 && stat(dir.fileSystemRepresentation, &b) == 0 && MSBD_FINDER_OTHER_DISK(a.st_dev, b.st_dev); }
@implementation DMFinderWindow {
    UITableView *_sidebar, *_list;
    UICollectionView *_grid;
    UIView *_toolbar, *_toolbarBack, *_sideBack, *_pathBar;
    UIButton *_back, *_fwd, *_viewSwitch;
    UILabel *_folderLabel, *_status, *_empty;
    UIView *_header;
    UIView *_trashBar; UIButton *_emptyButton; NSUInteger _trashCount;   // (the Trash's own bar: Empty at its right, as on a Mac)
    DMFinderItem *_dragArmed; CGPoint _dragStart, _dragDown, _dragDownOffset; BOOL _dragLifted; __weak UIView *_dragCell; __weak DMFDrag *_dragOf;   // (_dragOf: Finder's one drag that this press began, DMFDIs)
    BOOL _fingerDown, _menuByHold, _pressActive; NSUInteger _pressSerial;   // (a finger's press: its menu opens from our hold, see -dm_dragPress:)
    DMFinderItem *_menuItem;          // (the item the menu being made is for, -dm_menuIn:at:of:)
    UISearchBar *_search;
    NSArray<NSDictionary *> *_places;
    NSArray<DMFinderItem *> *_all, *_items;
    NSMutableArray<NSString *> *_history; NSInteger _hpos;
    BOOL _icons, _hidden;
    NSString *_selected;   // (the selection's anchor: the item clicked last -- Shift-click selects from it)
    NSMutableOrderedSet<NSString *> *_sel;   // (the selected items' paths: one, several (Command / Shift click, Command-A, Select, a pointer's band) or none)
    NSString *_lastClickPath; CFTimeInterval _lastClickAt; BOOL _pressHappened, _selectMode; UIButton *_selectButton; NSString *_statusBase;
    UIView *_band; CGPoint _bandStart; NSOrderedSet<NSString *> *_bandBase;   // (a pointer's selection rectangle, from empty space)
    NSString *_lead, *_typed; CFTimeInterval _typedAt; NSUInteger _renameSoon;   // (FinderEdit.h: where Shift with the arrows has got to, the letters typed, the click that edits a name)
    UITextField *_renameField; NSString *_renamePath, *_renameWhenListed;   // (a name being edited in place, -dm_beginInlineRename:)
    NSArray<NSString *> *_selectWhenListed;
    dispatch_source_t _watch; BOOL _watchPending;   // (the open folder is watched: a change in it shows at once, whoever made it)
    NSMutableArray *_watchMore;   // (the Trash: the connected drives' Trashes are watched too; On My iPad: the apps' shared Documents folders)
    NSUInteger _watchApps;        // (how many app folders On My iPad's watch covers: watched again once the list knows more)
    unsigned long long _free;     // (the free space where the open folder is, for the status line; ULLONG_MAX: unknown)
    DMFinderItem *_sideDrive; CGPoint _sideStart; BOOL _sideLifted; __weak UIView *_sideCell; __weak DMFDrag *_sideOf;   // (a drive held in the sidebar, -dm_sideDragPress:)
    NSUInteger _sideSerial;   // (that hold's number: held still, its menu opens -- unless it moved or ended first)
    NSMutableSet<NSString *> *_sizeChecked;   // (folders whose kept size this listing has checked: a row asks again only after the next listing, DMFinderSizeAsk)
    NSMapTable<NSString *, UILabel *> *_infoSizes;   // (Get Info sheets waiting for a folder's size: their message, by the folder)
    NSMutableDictionary<NSString *, NSString *> *_infoTexts;   // (that message, with the size's place marked "\x01")
    MSBDSortChoice _sort;   // (this folder's sort, DMFinderSortFor; 1.8.4.2 item 4)
    NSDictionary<NSString *, NSNumber *> *_rowOfPath; NSArray *_rowOfPathItems;   // (path -> row of _items, made again when _items is another array: a size in costs no walk of the rows)
    NSMutableSet<NSString *> *_sizeArrived;   // (folders whose size came in since the last sort: they may move, so none is the place the view keeps)
    NSUInteger _sizeListing;   // (this window's listings: a background check of kept sizes for an older listing is dropped)
    BOOL _resortShownOnly;   // (a re-sort under the user: only the view on screen is reloaded, toggleView reloads both)
    BOOL _sortPending;      // (sizes came in while sorting by size: sorted again shortly, once for several)
}
- (instancetype)initWithTitle:(NSString *)title frame:(CGRect)frame {
    self = [super initWithTitle:title frame:frame];
    if (!self) return nil;
    self.minSize = CGSizeMake(520.0, 320.0);
    self.titleBarHeight = 52.0; self.fullSizeContent = YES; self.showsTitle = NO;   // (a Mac Finder: one unified toolbar, the sidebar up to the top)
    _history = [NSMutableArray array]; _hpos = -1;
    DMFinderWatchDrives();
    _places = DMFinderSidebarForWindow();
    UIView *c = self.contentView;
    c.backgroundColor = [UIColor clearColor];
    // sidebar (translucent, like a Mac's), under the title bar's traffic lights
    _sideBack = [UIView new];
    _sideBack.backgroundColor = [[UIColor secondarySystemBackgroundColor] colorWithAlphaComponent:0.55];
    [c addSubview:_sideBack];
    _sidebar = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    _sidebar.backgroundColor = [UIColor clearColor];
    _sidebar.separatorStyle = UITableViewCellSeparatorStyleNone;
    _sidebar.dataSource = self; _sidebar.delegate = self;
    _sidebar.rowHeight = 30.0; _sidebar.sectionHeaderHeight = 28.0;
    if (@available(iOS 15.0, *)) _sidebar.sectionHeaderTopPadding = 6.0;
    [c addSubview:_sidebar];
    _sidebar.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    // toolbar: back / forward, the folder's name, List / Icons, Search
    _toolbar = [UIView new];
    _toolbar.backgroundColor = [UIColor clearColor];
    [self.titleBar addSubview:_toolbar];
    _toolbarBack = [UIView new]; _toolbarBack.backgroundColor = [UIColor systemBackgroundColor];
    [c addSubview:_toolbarBack];
    UIImageSymbolConfiguration *tc = [UIImageSymbolConfiguration configurationWithPointSize:14.0 weight:UIImageSymbolWeightMedium];
    _back = [UIButton buttonWithType:UIButtonTypeSystem]; [_back setImage:[UIImage systemImageNamed:@"chevron.left" withConfiguration:tc] forState:UIControlStateNormal];
    _fwd = [UIButton buttonWithType:UIButtonTypeSystem]; [_fwd setImage:[UIImage systemImageNamed:@"chevron.right" withConfiguration:tc] forState:UIControlStateNormal];
    [_back addTarget:self action:@selector(goBack) forControlEvents:UIControlEventTouchUpInside];
    [_fwd addTarget:self action:@selector(goForward) forControlEvents:UIControlEventTouchUpInside];
    _back.accessibilityLabel = @"Back"; _fwd.accessibilityLabel = @"Forward";   // (symbols only on screen: 1.3.7, audit M-3)
    _folderLabel = [UILabel new]; _folderLabel.font = [UIFont systemFontOfSize:14.0 weight:UIFontWeightBold];
    _folderLabel.accessibilityTraits = UIAccessibilityTraitHeader;
    _viewSwitch = [UIButton buttonWithType:UIButtonTypeSystem];
    [_viewSwitch addTarget:self action:@selector(toggleView) forControlEvents:UIControlEventTouchUpInside];
    _search = [UISearchBar new]; _search.searchBarStyle = UISearchBarStyleMinimal; _search.placeholder = @"Search"; _search.delegate = self;
    _search.autocapitalizationType = UITextAutocapitalizationTypeNone; _search.autocorrectionType = UITextAutocorrectionTypeNo;   // (typed "filler 2" became "Filler 2")
    _search.spellCheckingType = UITextSpellCheckingTypeNo;
    _selectButton = [UIButton buttonWithType:UIButtonTypeSystem];   // (Select: taps then add / remove items, for several at once without a keyboard)
    _selectButton.titleLabel.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightMedium];
    [_selectButton setTitle:@"Select" forState:UIControlStateNormal];
    [_selectButton addTarget:self action:@selector(dm_toggleSelectMode) forControlEvents:UIControlEventTouchUpInside];
    _sel = [NSMutableOrderedSet orderedSet];
    for (UIView *v in @[_back, _fwd, _folderLabel, _viewSwitch, _selectButton, _search]) { v.tintColor = [UIColor secondaryLabelColor]; [_toolbar addSubview:v]; }
    // contents: a list or an icon grid
    _list = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    _list.dataSource = self; _list.delegate = self; _list.rowHeight = 26.0;
    _list.separatorStyle = UITableViewCellSeparatorStyleNone;
    [c addSubview:_list];
    _header = [UIView new]; _header.backgroundColor = [UIColor systemBackgroundColor];
    NSInteger hcol = 0;
    for (NSString *t in @[@"Name", @"Date Modified", @"Size", @"Kind"]) {
        UILabel *h = [UILabel new]; h.text = t; h.font = [UIFont systemFontOfSize:11.0 weight:UIFontWeightMedium]; h.textColor = [UIColor secondaryLabelColor];
        h.tag = 21 + hcol++;   // (column 0-3: MSBDSortColumnKey)
        [_header addSubview:h];
    }
    UIView *line = [UIView new]; line.backgroundColor = [UIColor separatorColor]; line.tag = 9; [_header addSubview:line];
    [c addSubview:_header];
    {   // (a click -- a tap -- on a column's header sorts by it; again, the other way round: 1.8.4.2 item 4)
        UITapGestureRecognizer *ht = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(dm_headerTap:)];
        ht.name = @"dm.finder.header";
        [_header addGestureRecognizer:ht];
    }
    _sort = kMSBDSortDefault;
    // The Trash's bar (1.7.2): a Mac's Finder has an Empty button at the top right of the Trash window, between the toolbar and the files. Empty
    // runs Finder's own Empty Trash (its question first); it is greyed while the Trash holds nothing (what Empty would erase: every drive's Trash
    // and hidden items too, counted as the folder is read). The folder's name stays in the toolbar alone (a "Trash" in the bar as well read as
    // "Trash" twice -- KT, 1.7.2 item 13).
    _trashBar = [UIView new]; _trashBar.backgroundColor = [UIColor secondarySystemBackgroundColor]; _trashBar.hidden = YES;
    _emptyButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [_emptyButton setTitle:@"Empty" forState:UIControlStateNormal];
    _emptyButton.titleLabel.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightMedium];
    [_emptyButton setTitleColor:[UIColor labelColor] forState:UIControlStateNormal];
    [_emptyButton setTitleColor:[UIColor tertiaryLabelColor] forState:UIControlStateDisabled];
    _emptyButton.backgroundColor = [UIColor tertiarySystemFillColor];
    _emptyButton.layer.cornerRadius = 5.0; _emptyButton.layer.cornerCurve = kCACornerCurveContinuous;
    _emptyButton.accessibilityLabel = @"Empty Trash";
    _emptyButton.enabled = NO;
    [_emptyButton addTarget:self action:@selector(dm_emptyPressed) forControlEvents:UIControlEventTouchUpInside];
    UIView *trashLine = [UIView new]; trashLine.backgroundColor = [UIColor separatorColor]; trashLine.tag = 9;
    for (UIView *v in @[_emptyButton, trashLine]) [_trashBar addSubview:v];
    [c addSubview:_trashBar];
    UICollectionViewFlowLayout *fl = [UICollectionViewFlowLayout new];
    fl.itemSize = CGSizeMake(96.0, 96.0); fl.minimumInteritemSpacing = 8.0; fl.minimumLineSpacing = 12.0; fl.sectionInset = UIEdgeInsetsMake(14, 14, 14, 14);
    _grid = [[UICollectionView alloc] initWithFrame:CGRectZero collectionViewLayout:fl];
    _grid.backgroundColor = [UIColor systemBackgroundColor];
    _grid.dataSource = self; _grid.delegate = self;
    [_grid registerClass:[UICollectionViewCell class] forCellWithReuseIdentifier:@"i"];
    [c addSubview:_grid];
    _list.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    if (@available(iOS 15.0, *)) _list.sectionHeaderTopPadding = 0;
    _grid.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    _status = [UILabel new]; _status.font = [UIFont systemFontOfSize:11.0]; _status.textColor = [UIColor secondaryLabelColor]; _status.textAlignment = NSTextAlignmentCenter;
    _status.backgroundColor = [UIColor systemBackgroundColor];
    [c addSubview:_status];
    _empty = [UILabel new]; _empty.font = [UIFont systemFontOfSize:13.0]; _empty.textColor = [UIColor tertiaryLabelColor]; _empty.textAlignment = NSTextAlignmentCenter; _empty.numberOfLines = 0;
    [c addSubview:_empty];
    // Clicks are ours (-dm_click:): the list's own selection stays out (willSelect / shouldSelect refuse it), so a Command- or Shift-click, a double
    // tap and Select mode work the same in the list and the icons, and the selection shows what -dm_selectedItems acts on.
    _list.allowsMultipleSelection = YES; _grid.allowsMultipleSelection = YES;
    for (UIView *v in @[_list, _grid]) {
        UITapGestureRecognizer *click = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(dm_click:)];
        click.name = @"dm.finder.click"; click.delegate = self; click.cancelsTouchesInView = NO;
        if (@available(iOS 13.4, *)) click.buttonMaskRequired = UIEventButtonMaskPrimary;
        [v addGestureRecognizer:click];
        UIPanGestureRecognizer *band = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(dm_band:)];   // (a pointer drag from empty space)
        band.name = @"dm.finder.band"; band.delegate = self; band.allowedTouchTypes = @[@(UITouchTypeIndirectPointer)];
        [v addGestureRecognizer:band];
    }
    // (the menu's items: -dm_menuIn:at:of:; shown by DMFinderShowMenu. A pointer's secondary click opens it through this interaction too, as UIKit
    //  gives that click to a context menu interaction only: -dm_secondaryClickIn:at:, 1.8.8.1)
    for (UIView *v in @[_list, _grid]) [v addInteraction:[[UIContextMenuInteraction alloc] initWithDelegate:self]];
    // Drag and drop: our own (DMFinderDrag, below). The system's drag service never delivered a drag that started in this SpringBoard window to
    // anything else -- not to another Finder window, not to an app (iPad 2 and M1, 30 Sep: the session began and ended, no drop target was ever
    // asked) -- so, like a Mac's window server, we carry the file: a long press lifts it, it follows the finger / pointer above every window,
    // and the window under it on release takes it (a Finder window: moved there; an app: handed to the app's own drop handling).
    // (press and MOVE lifts the item; press and hold without moving opens its menu -- the two used to fight: the menu's long press won and
    //  lifted the whole list as its preview, 30 Sep)
    for (UIView *v in @[_list, _grid]) {
        UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(dm_dragPress:)];
        lp.minimumPressDuration = 0.3;   // (a real hold: at 0.18 s a touch that started a scroll became a drag and moved a file, M1 30 Sep -- now a scroll
                                         //  under way never arms one; at 0.5 s the menu's own long press came at the same moment and took the touch)
        lp.allowableMovement = CGFLOAT_MAX;
        lp.delegate = self;
        lp.name = @"dm.finder.drag";
        [v addGestureRecognizer:lp];
    }
    {   // A drive in the sidebar can be dragged, as on a Mac -- onto the Dock's Trash, which turns into Eject for it (1.7.0, DockTrash.h); press and move
        UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(dm_sideDragPress:)];
        lp.minimumPressDuration = 0.3; lp.allowableMovement = CGFLOAT_MAX; lp.delegate = self;
        lp.name = @"dm.finder.sidedrag";
        [_sidebar addGestureRecognizer:lp];
        // (1.7.3: a drive's menu -- Open, Open in New Window, Get Info, Eject -- for a pointer's secondary click on its row too, through this
        //  context menu interaction, -dm_secondaryClickIn:at:; a finger's hold that stays still opens it from -dm_sideDragPress:)
        [_sidebar addInteraction:[[UIContextMenuInteraction alloc] initWithDelegate:self]];
    }
    [self updateViewSwitch];
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGRect b = self.contentView.bounds;
    CGFloat side = MIN(190.0, MAX(130.0, b.size.width * 0.3)), tb = self.titleBarHeight, st = 22.0;
    _sideBack.frame = CGRectMake(0, 0, side, b.size.height);
    _sidebar.frame = CGRectMake(0, tb - 8.0, side, b.size.height - tb + 8.0);
    CGFloat x = side;
    _toolbarBack.frame = CGRectMake(x, 0, b.size.width - x, tb);
    _toolbar.frame = CGRectMake(x, 0, b.size.width - x, tb);
    CGFloat cy = (tb - 32.0) / 2.0;
    _back.frame = CGRectMake(8, cy, 30, 32); _fwd.frame = CGRectMake(38, cy, 30, 32);
    CGFloat sw = MIN(190.0, _toolbar.bounds.size.width * 0.34);
    _search.frame = CGRectMake(_toolbar.bounds.size.width - sw - 6, (tb - 36.0) / 2.0, sw, 36);
    _viewSwitch.frame = CGRectMake(CGRectGetMinX(_search.frame) - 38, cy, 34, 32);
    _selectButton.frame = CGRectMake(CGRectGetMinX(_viewSwitch.frame) - 56, cy, 54, 32);
    _folderLabel.frame = CGRectMake(76, 0, CGRectGetMinX(_selectButton.frame) - 80, tb);
    BOOL trash = [self.path isEqualToString:kFinderTrash];
    CGFloat trashH = trash ? 32.0 : 0.0;
    _trashBar.hidden = !trash;
    if (trash) {
        _trashBar.frame = CGRectMake(x, tb, b.size.width - x, trashH);
        CGFloat bw = MAX(58.0, ceil([_emptyButton sizeThatFits:CGSizeMake(200, 22)].width) + 18.0);
        _emptyButton.frame = CGRectMake(_trashBar.bounds.size.width - bw - 10.0, (trashH - 22.0) / 2.0, bw, 22.0);
        for (UIView *v in _trashBar.subviews) if (v.tag == 9) v.frame = CGRectMake(0, trashH - 0.5, _trashBar.bounds.size.width, 0.5);
    }
    tb += trashH;   // (below the Trash's bar: the column headings, the list and the icons)
    CGFloat hh = _icons ? 0.0 : 22.0;
    _header.hidden = _icons;
    _header.frame = CGRectMake(x, tb, b.size.width - x, hh);
    { CGFloat w = _header.bounds.size.width; DMFinderCols cols = DMFinderColumns(w);
      NSArray *xs = @[@(44.0), @(cols.date), @(cols.size), @(cols.kind)];
      NSInteger i = 0;
      for (UIView *v in _header.subviews) {
          if (v.tag == 9) { v.frame = CGRectMake(0, hh - 0.5, w, 0.5); continue; }
          CGFloat x = [xs[i] doubleValue]; v.hidden = x < 0; v.frame = CGRectMake(MAX(x, 0), 0, i == 0 ? cols.nameW : (i == 1 ? 172.0 : (i == 2 ? 60.0 : 84.0)), hh); i++;   // (the cells' own widths: VoiceOver activates a header at its centre, which then lies in its column)
      } }
    CGRect area = CGRectMake(x, tb + hh, b.size.width - x, b.size.height - tb - hh - st);
    BOOL widthChanged = fabs(_list.frame.size.width - area.size.width) > 0.5;
    _list.frame = area;
    if (widthChanged) [self dm_reload:_list rows:nil];   // (the columns follow the width: cells laid out for the old one re-made, the selection shown again)
    _grid.frame = CGRectMake(x, tb, b.size.width - x, b.size.height - tb - st);
    _list.hidden = _icons; _grid.hidden = !_icons;
    _status.frame = CGRectMake(x, b.size.height - st, b.size.width - x, st);
    _empty.frame = CGRectInset(area, 20, 40);
    _back.enabled = _hpos > 0; _fwd.enabled = _hpos >= 0 && _hpos < (NSInteger)_history.count - 1;
}
- (void)updateViewSwitch {
    UIImageSymbolConfiguration *tc = [UIImageSymbolConfiguration configurationWithPointSize:14.0 weight:UIImageSymbolWeightMedium];
    [_viewSwitch setImage:[UIImage systemImageNamed:_icons ? @"list.bullet" : @"square.grid.2x2" withConfiguration:tc] forState:UIControlStateNormal];
    _viewSwitch.accessibilityLabel = _icons ? @"View as List" : @"View as Icons";   // (what it does, as its symbol shows)
}
- (void)toggleView { _icons = !_icons; [self updateViewSwitch]; [self setNeedsLayout]; [self reload]; }
- (void)go:(NSString *)path {
    if (!path.length) return;
    if (_hpos < (NSInteger)_history.count - 1) [_history removeObjectsInRange:NSMakeRange(_hpos + 1, _history.count - _hpos - 1)];
    [_history addObject:path]; _hpos = _history.count - 1;
    [self load:path];
}
- (void)goBack { if (_hpos > 0) { _hpos--; [self load:_history[_hpos]]; } }
- (void)goForward { if (_hpos < (NSInteger)_history.count - 1) { _hpos++; [self load:_history[_hpos]]; } }
- (void)goUp {   // (an app's folder in On My iPad: up is On My iPad, where it is shown -- as in the Files app)
    NSString *up = DMFinderAppFolderAt(self.path) && DMFinderOnMyIPad() ? DMFinderNorm(DMFinderOnMyIPad()) : self.path.stringByDeletingLastPathComponent;
    if (up.length && ![up isEqualToString:self.path]) [self go:up];
}
- (void)load:(NSString *)path {
    path = DMFinderNorm(path);
    if (![path isEqualToString:self.path]) DMFinderSizeCancel(self, nil);   // (another folder: the last one's sizes are no longer wanted)
    self.path = path;
    _sort = DMFinderSortFor(path); [self dm_showSort];   // (the folder's own sort, as its view options on a Mac)
    NSString *name = [path isEqualToString:@"/"] ? @"iPad" : path.lastPathComponent;
    for (NSDictionary *sec in _places) for (NSDictionary *r in sec[@"rows"]) if ([r[@"p"] isEqualToString:path]) name = r[@"t"];
    if ([path.stringByDeletingLastPathComponent hasSuffix:@"/Application"] && path.lastPathComponent.length == 36) name = DMFinderContainerName(path) ?: name;
    NSDictionary *appFolder = DMFinderAppFolderAt(path);   // (an app's folder in On My iPad: its name there, as the Files app shows it)
    if (appFolder) name = appFolder[@"t"];
    self.title = name; _folderLabel.text = name;
    [self dm_endRename:YES];
    _search.text = @""; _selected = nil; [_sel removeAllObjects]; _lastClickPath = nil;
    if ([path isEqualToString:kFinderTrash]) [[NSFileManager defaultManager] createDirectoryAtPath:kFinderTrash withIntermediateDirectories:YES attributes:nil error:nil];
    _trashCount = 0; _emptyButton.enabled = NO;   // (until the folder is read: -dm_list counts what the Trash holds)
    [self dm_watch:path];
    [self dm_list];
    [self setNeedsLayout];
    [_sidebar reloadData];
}
// (read the folder again in the background; the search and the selection stay -- a refresh after a file operation or a change seen by the watch)
- (void)dm_list {
    NSString *path = self.path; if (!path) return;
    BOOL hidden = _hidden;
    __weak DMFinderWindow *ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSError *err = nil;
        NSArray *items = DMFinderList(path, hidden, &err);
        unsigned long long free = items ? DMFinderFreeSpace(path) : ULLONG_MAX;
        NSUInteger inTrash = [path isEqualToString:kFinderTrash] ? DMDockTrashCountNow() : 0;   // (the Trash's Empty: hidden items and drives too)
        dispatch_async(dispatch_get_main_queue(), ^{
            DMFinderWindow *s = ws; if (!s || ![s.path isEqualToString:path]) return;
            s->_free = free;
            s->_trashCount = inTrash; s->_emptyButton.enabled = inTrash > 0;
            [s setItems:items error:err];
        });
    });
}
// The open folder is watched (a vnode source on it, like Apple's DirectoryMonitor): files added, removed or renamed there by an app, a drop,
// another window or Undo show without a refresh. Several changes in a row are read once.
- (void)dm_watch:(NSString *)path {
    if (_watch) { dispatch_source_cancel(_watch); _watch = nil; }
    for (dispatch_source_t m in _watchMore) dispatch_source_cancel(m);
    _watchMore = [NSMutableArray array];
    // (a drive unplugged: its folders' sources see REVOKE -- the open folder is then gone, see -dm_folderGone:)
    unsigned long mask = DISPATCH_VNODE_WRITE | DISPATCH_VNODE_DELETE | DISPATCH_VNODE_RENAME | DISPATCH_VNODE_LINK | DISPATCH_VNODE_EXTEND | DISPATCH_VNODE_REVOKE;
    __weak DMFinderWindow *ws = self;
    dispatch_source_t (^watch)(NSString *) = ^dispatch_source_t(NSString *dir) {
        int fd = dir.length ? open(dir.fileSystemRepresentation, O_EVTONLY) : -1;
        if (fd < 0) return nil;
        dispatch_source_t src = dispatch_source_create(DISPATCH_SOURCE_TYPE_VNODE, (uintptr_t)fd, mask, dispatch_get_main_queue());
        if (!src) { close(fd); return nil; }
        dispatch_source_set_event_handler(src, ^{
            DMFinderWindow *s = ws; if (!s || s->_watchPending) return;
            s->_watchPending = YES;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                DMFinderWindow *s2 = ws; if (!s2) return;
                s2->_watchPending = NO;
                if (![s2.path isEqualToString:path]) return;
                if (![[NSFileManager defaultManager] fileExistsAtPath:path]) { [s2 dm_folderGone]; return; }
                if (![dir isEqualToString:path]) [s2 dm_watch:path];   // (a drive's Trash changed: watched again -- it may have been made just now)
                [s2 dm_list];
            });
        });
        dispatch_source_set_cancel_handler(src, ^{ close(fd); });
        dispatch_resume(src);
        return src;
    };
    _watch = watch(path);
    _watchApps = 0;
    NSString *mine = DMFinderOnMyIPad();
    if (mine && [path isEqualToString:DMFinderNorm(mine)]) {   // (On My iPad: each app's shared Documents, empty ones too -- a folder shows as soon as its app puts a file there)
        os_unfair_lock_lock(&gFinderAppFoldersLock); NSArray *apps = gFinderAppFoldersCache; os_unfair_lock_unlock(&gFinderAppFoldersLock);
        for (NSDictionary *f in apps) { dispatch_source_t m = watch(f[@"p"]); if (m) [_watchMore addObject:m]; }
        _watchApps = apps.count;
    }
    if ([path isEqualToString:kFinderTrash]) {   // (the Trash: each connected drive's Trash, or its .Trashes / the volume while it isn't made yet)
        for (NSString *t in DMFinderDriveTrashes()) {
            NSString *w = t;
            while (w.length > 1 && ![[NSFileManager defaultManager] fileExistsAtPath:w]) w = w.stringByDeletingLastPathComponent;
            dispatch_source_t m = DMFinderDriveRoot(w) ? watch(w) : nil;
            if (m) [_watchMore addObject:m];
        }
    }
}
// The open folder is no longer there: its enclosing folder, as on a Mac -- or, when it was on a drive that is no longer connected, On My iPad (never
// the folders the drive was mounted in, never an error loop).
- (void)dm_folderGone {
    DMFinderDrivesForget();   // (the mount table now, not the list kept for half a second)
    NSString *path = self.path;
    if (DMFinderOnGoneDrive(path)) { [self dm_driveGone]; return; }
    DMLog(@"[finder] the open folder is gone: showing its enclosing folder");
    [self go:path.stringByDeletingLastPathComponent];
}
- (void)dm_driveGone {
    DMLog(@"[finder] drive: the folder shown was on a drive that is no longer connected: showing On My iPad");
    [self dm_endRename:NO];
    NSMutableArray *keep = [NSMutableArray array];   // (Back / Forward never lead to the drive's folders again)
    NSInteger pos = _hpos;
    for (NSInteger i = 0; i < (NSInteger)_history.count; i++) {
        NSString *h = _history[i];
        if (DMFinderOnGoneDrive(h)) { if (i <= _hpos) pos--; continue; }
        [keep addObject:h];
    }
    _history = keep; _hpos = MIN(MAX(pos, -1), (NSInteger)_history.count - 1);
    NSString *safe = DMFinderOnMyIPad() ?: @"/var/mobile/Documents";
    [self go:safe];
}
// The connected drives changed (DMFinderWatchDrives): the sidebar shows them; a window showing a drive that is gone goes to a safe place; the Trash
// is read again (its drive items come and go with their drives).
- (void)dm_drivesChanged {
    _places = DMFinderSidebarForWindow();
    [_sidebar reloadData];
    NSString *p = self.path;
    if (DMFinderOnGoneDrive(p)) { [self dm_driveGone]; return; }
    if ([p isEqualToString:kFinderTrash]) { [self dm_watch:p]; [self dm_list]; }
}
- (void)close { [self dm_endRename:NO]; DMFinderSizeCancel(self, nil); if (_watch) { dispatch_source_cancel(_watch); _watch = nil; } for (dispatch_source_t m in _watchMore) dispatch_source_cancel(m); _watchMore = nil; [super close]; }
- (void)setItems:(NSArray *)items error:(NSError *)err {
    // (the window has its size before a listing is shown in it: a new window's first listing can land before its first layout, when another native
    //  window is on the screen and -show laid nothing out, and the selection, the scroll to it and a pending rename were made in a list of no size,
    //  then the first layout's reload took the selection's highlight away: B73, 1.8.8.2)
    [self layoutIfNeeded];
    _all = DMFinderSorted(items ?: @[], _sort);   // (listed by name; shown in this folder's order, 1.8.4.2 item 4)
    if (!_sizeChecked) _sizeChecked = [NSMutableSet set];
    _sizeListing++;
    [_sizeChecked removeAllObjects];   // (each listing checks its folders' kept sizes again: a folder changed shows its new size)
    [self dm_sortSizesSoon];   // (sorted by size: every folder's size, after the rows on screen have asked for theirs)
    {   // (On My iPad: the listing has read the apps' folders -- the watch covers them all, and an app folder's window takes its name)
        NSString *mine = DMFinderOnMyIPad();
        os_unfair_lock_lock(&gFinderAppFoldersLock); NSUInteger apps = gFinderAppFoldersCache.count; os_unfair_lock_unlock(&gFinderAppFoldersLock);
        if (mine && [self.path isEqualToString:DMFinderNorm(mine)] && apps != _watchApps) [self dm_watch:self.path];
        NSDictionary *appFolder = DMFinderAppFolderAt(self.path);
        if (appFolder && ![_folderLabel.text isEqualToString:appFolder[@"t"]]) { self.title = appFolder[@"t"]; _folderLabel.text = appFolder[@"t"]; }
    }
    _empty.text = items ? (items.count ? nil : @"This folder is empty.") : [NSString stringWithFormat:@"The iPad doesn't let Finder open this folder.\n%@", err.localizedDescription ?: @""];
    NSSet *here = [NSSet setWithArray:[_all valueForKey:@"path"]];   // (selected items that are gone leave the selection)
    for (NSString *x in [[_sel array] copy]) if (![here containsObject:x]) [_sel removeObject:x];   // (a copy: an ordered set's array is the set itself, and with 17 or more selected the walk ran over its new end)
    if (_selected && ![here containsObject:_selected]) _selected = nil;
    if (_selectWhenListed.count) {   // (after Duplicate, a drop, Undo...: the new items become the selection, as on a Mac -- all of them)
        NSMutableArray *got = [NSMutableArray array];
        for (NSString *x in _selectWhenListed) if ([here containsObject:x]) [got addObject:x];
        if (got.count) { _selectWhenListed = nil; [_sel removeAllObjects]; [_sel addObjectsFromArray:got]; _selected = got.firstObject; }
    }
    [self applySearch];   // (it reloads, and the reload shows the selection)
    if (_selected) [self dm_scrollToPath:_selected];
    if (_renameWhenListed && [here containsObject:_renameWhenListed]) { NSString *r = _renameWhenListed; _renameWhenListed = nil; [self dm_beginInlineRename:r]; }
}
- (void)dm_selectPathsWhenListed:(NSArray<NSString *> *)paths { _selectWhenListed = [paths copy]; }
- (void)dm_renameWhenListed:(NSString *)path { _renameWhenListed = [path copy]; }   // (its name edited in place once the folder shows it: the Downloads stack's Rename, 1.8.8.1)
- (void)applySearch {
    NSString *q = _search.text;
    if (q.length) {
        NSMutableArray *m = [NSMutableArray array];
        for (DMFinderItem *it in _all) if ([it.display rangeOfString:q options:NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch].location != NSNotFound) [m addObject:it];
        _items = m;
    } else _items = _all;
    _empty.hidden = _empty.text == nil || q.length;
    NSString *avail = _free && _free != ULLONG_MAX ? [NSString stringWithFormat:@", %@ available", [NSByteCountFormatter stringFromByteCount:(long long)_free countStyle:NSByteCountFormatterCountStyleFile]] : @"";   // (as on a Mac: "12 items, 93 GB available")
    _status.text = [NSString stringWithFormat:_items.count == 1 ? @"%lu item%@%@%@" : @"%lu items%@%@%@", (unsigned long)_items.count, avail, q.length ? [NSString stringWithFormat:@" matching “%@”", q] : @"",
                    self.path && !DMFinderCanWriteInto(self.path) && !DMFinderInOwnTrash(self.path) ? @" — Read Only" : @""];   // (a place Finder doesn't change, like a Mac's status bar says)
    _statusBase = _status.text;
    [self reload];
}
- (void)reload { if (!_resortShownOnly || !_icons) [_list reloadData]; if (!_resortShownOnly || _icons) [_grid reloadData]; [self dm_showSelection]; }
- (void)refresh { [self dm_list]; }
- (void)searchBar:(UISearchBar *)sb textDidChange:(NSString *)t { [self applySearch]; }
- (void)searchBarSearchButtonClicked:(UISearchBar *)sb { [sb resignFirstResponder]; }
- (void)searchBarTextDidBeginEditing:(UISearchBar *)sb { UIWindow *host = self.window ?: gNativeLayer; if (host && !host.isKeyWindow) [host makeKeyWindow]; }

// sidebar + list (both tables)
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tv { return tv == _sidebar ? _places.count : 1; }
- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s { return tv == _sidebar ? [_places[s][@"rows"] count] : _items.count; }
- (UIView *)tableView:(UITableView *)tv viewForHeaderInSection:(NSInteger)s {
    if (tv != _sidebar) return nil;
    UILabel *l = [UILabel new]; l.text = [@"  " stringByAppendingString:_places[s][@"h"]]; l.accessibilityLabel = _places[s][@"h"];
    l.font = [UIFont systemFontOfSize:11.0 weight:UIFontWeightSemibold]; l.textColor = [UIColor tertiaryLabelColor];
    l.accessibilityTraits = UIAccessibilityTraitHeader;   // (the sidebar's sections: headings, 1.3.7 audit M-3)
    return l;
}
- (CGFloat)tableView:(UITableView *)tv heightForHeaderInSection:(NSInteger)s { return tv == _sidebar ? 26.0 : 0.0; }
- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    UITableViewCell *cell = [tv dequeueReusableCellWithIdentifier:tv == _sidebar ? @"s" : @"l"];
    if (!cell) cell = tv == _sidebar ? [[DMFinderSideCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"s"]   // (FinderSideCell.h: one icon slot, one name edge)
                                     : [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"l"];
    cell.backgroundColor = [UIColor clearColor];
    UIView *sel = [UIView new]; sel.backgroundColor = [[UIColor systemBlueColor] colorWithAlphaComponent:tv == _sidebar ? 0.18 : 0.9]; sel.layer.cornerRadius = 5.0;
    cell.selectedBackgroundView = sel;
    if (tv == _sidebar) {
        NSDictionary *r = _places[ip.section][@"rows"][ip.row];
        // (the icon and the name go in the cell's own views, placed by the row rule -- common/FinderSidebarRow.h --, never by UIKit's
        //  imageView / textLabel layout, which put a drive's picture 3 pt and its name 6 pt left of the symbol rows: 220)
        DMFinderSideCell *side = (DMFinderSideCell *)cell;
        NSString *sym = r[@"i"];
        UIImage *icon;
        if ([sym isEqualToString:@"internaldrive"] || [sym isEqualToString:@"externaldrive"]) {
            icon = DMDrivePicture([sym isEqualToString:@"externaldrive"] ? DMFinderDriveKind(r[@"p"]) : MSBD_DRIVE_KIND_INTERNAL, 18.0);
        } else {
            icon = [UIImage systemImageNamed:sym withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:13.0]];
        }
        [side dm_setIcon:icon name:r[@"t"]];
        side.dm_icon.tintColor = [UIColor systemBlueColor];
        BOOL here = [self.path isEqualToString:r[@"p"]];
        cell.backgroundColor = here ? [[UIColor labelColor] colorWithAlphaComponent:0.08] : [UIColor clearColor];
        // (assistive features: a place to go, one element -- a button, selected where this window is; its labels were read as text: 1.3.7)
        cell.isAccessibilityElement = YES; cell.accessibilityLabel = r[@"t"];
        cell.accessibilityTraits = UIAccessibilityTraitButton | (here ? UIAccessibilityTraitSelected : UIAccessibilityTraitNone);
        // A connected drive's Eject button at the row's end, as in a Mac's sidebar (1.7.3) -- a spinner while it is being ejected; VoiceOver: the
        // row's Eject action. Only where this iPadOS can eject (DriveEject.h DMDriveCanEject).
        cell.accessoryView = nil; cell.accessibilityCustomActions = nil;
        if ([r[@"drive"] boolValue] && DMDriveCanEject()) {
            NSString *root = r[@"p"], *name = r[@"t"];
            if (DMDriveEjecting(root)) {
                UIActivityIndicatorView *spin = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
                spin.transform = CGAffineTransformMakeScale(0.7, 0.7); [spin startAnimating];
                cell.accessoryView = spin;
                cell.accessibilityValue = @"Ejecting";
            } else {
                UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
                [b setImage:[UIImage systemImageNamed:@"eject.fill" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:10.0 weight:UIImageSymbolWeightSemibold]] forState:UIControlStateNormal];
                b.tintColor = [UIColor secondaryLabelColor];
                b.frame = CGRectMake(0, 0, 26.0, 26.0);
                b.accessibilityLabel = [NSString stringWithFormat:@"Eject “%@”", name];
                b.pointerInteractionEnabled = YES;
                [b addAction:[UIAction actionWithHandler:^(UIAction *a) { DMDriveEject(root, name); }] forControlEvents:UIControlEventTouchUpInside];
                cell.accessoryView = b;
                cell.accessibilityValue = nil;
                cell.accessibilityCustomActions = @[[[UIAccessibilityCustomAction alloc] initWithName:@"Eject" actionHandler:^BOOL(UIAccessibilityCustomAction *a) { DMDriveEject(root, name); return YES; }]];
            }
        } else cell.accessibilityValue = nil;
        return cell;
    }
    DMFinderItem *it = _items[ip.row];
    // (columns at the header's places: Name, Date Modified, Size, Kind)
    CGFloat w = tv.bounds.size.width;
    UIImageView *iv = [cell.contentView viewWithTag:10];
    if (!iv) {
        iv = [UIImageView new]; iv.tag = 10; iv.contentMode = UIViewContentModeScaleAspectFit; iv.accessibilityIgnoresInvertColors = YES; [cell.contentView addSubview:iv];   // (Smart Invert leaves pictures as they are, like Apple's own icons: 1.3.3, audit L-3)
        for (NSInteger t = 11; t <= 14; t++) { UILabel *l = [UILabel new]; l.tag = t; l.font = [UIFont systemFontOfSize:t == 11 ? 13.0 : 11.5]; l.lineBreakMode = NSLineBreakByTruncatingMiddle; l.highlightedTextColor = [UIColor colorWithWhite:1.0 alpha:0.9]; [cell.contentView addSubview:l]; }   // (a selected row's date, size and kind: light on the blue, as on a Mac)
    }
    CGFloat h = tv.rowHeight;
    iv.frame = CGRectMake(20, (h - 18) / 2.0, 18, 18);
    __weak UITableView *wtv = tv; __weak DMFinderWindow *ws = self;
    iv.image = DMFinderThumb(it, 18.0, ^{ UITableView *t = wtv; if (t && ip.row < [t numberOfRowsInSection:0]) [ws dm_reload:t rows:@[ip]]; }) ?: DMFinderIconWithAlias(it, 18.0);
    UILabel *n = [cell.contentView viewWithTag:11], *d = [cell.contentView viewWithTag:12], *z = [cell.contentView viewWithTag:13], *k = [cell.contentView viewWithTag:14];
    DMFinderCols cols = DMFinderColumns(w);
    n.frame = CGRectMake(44, 0, cols.nameW, h);
    d.frame = CGRectMake(cols.date, 0, 172, h); z.frame = CGRectMake(cols.size, 0, 60, h); k.frame = CGRectMake(cols.kind, 0, 84, h);
    d.hidden = cols.date < 0; z.hidden = cols.size < 0; k.hidden = cols.kind < 0;
    n.text = it.display; d.text = DMFinderDate(it.date); z.text = DMFinderSize(it); k.text = it.kind;
    objc_setAssociatedObject(cell, kFinderCellSizePathKey, it.dir ? it.path : nil, OBJC_ASSOCIATION_COPY_NONATOMIC);
    if (it.dir && cols.size >= 0 && MSBDFolderSizeWanted(it.dir, it.alias, it.locked, it.cloud) && ![_sizeChecked containsObject:it.path]) DMFinderSizeAsk(it.path, self, NO);   // (its size, in the background: DMFinderSizeAsk)
    n.textColor = it.locked ? [UIColor secondaryLabelColor] : [UIColor labelColor];
    n.highlightedTextColor = [UIColor colorWithWhite:1.0 alpha:it.locked ? 0.9 : 1.0];
    for (UILabel *l in @[d, z, k]) l.textColor = [UIColor secondaryLabelColor];
    cell.textLabel.text = nil; cell.detailTextLabel.text = nil; cell.imageView.image = nil;
    cell.backgroundColor = (ip.row % 2) ? [[UIColor labelColor] colorWithAlphaComponent:0.03] : [UIColor clearColor];
    [self dm_axItemCell:cell item:it];
    return cell;
}
- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
    if (tv == _sidebar) {
        [tv deselectRowAtIndexPath:ip animated:YES];
        NSDictionary *r = _places[ip.section][@"rows"][ip.row];
        if ([r[@"tool"] isEqualToString:@"iclean"]) { DMICleanOpenPanel(); return; }   // (iCleaner's row: its panel, no place to go)
        if (r[@"p"]) [self go:r[@"p"]];
        return;
    }
}
// (the list's and the icons' own selection by touch stays out: -dm_click: decides, -dm_showSelection shows it)
- (NSIndexPath *)tableView:(UITableView *)tv willSelectRowAtIndexPath:(NSIndexPath *)ip { return tv == _sidebar ? ip : nil; }
- (NSIndexPath *)tableView:(UITableView *)tv willDeselectRowAtIndexPath:(NSIndexPath *)ip { return tv == _sidebar ? ip : nil; }
- (BOOL)collectionView:(UICollectionView *)cv shouldSelectItemAtIndexPath:(NSIndexPath *)ip { return NO; }
- (BOOL)collectionView:(UICollectionView *)cv shouldDeselectItemAtIndexPath:(NSIndexPath *)ip { return NO; }
// A click in the results moves the keyboard to them, as on a Mac: typing in Search ends, the search stays (Cmd-Delete after a tap on a result
// deleted the search text instead of trashing the item, M1 30 Sep).
- (void)dm_endSearchTyping {
    if (![self dm_typingInSearch]) return;
    [_search.searchTextField resignFirstResponder]; [_search resignFirstResponder];
    if (gNativeActive == self && !gNativeLayer.rootViewController.presentedViewController) { if (!gNativeLayer.isKeyWindow) [gNativeLayer makeKeyWindow]; [gNativeKeys becomeFirstResponder]; }
}
- (void)tableView:(UITableView *)tv didEndDisplayingCell:(UITableViewCell *)cell forRowAtIndexPath:(NSIndexPath *)ip {
    if (tv == _list && ip.row < (NSInteger)_items.count) DMFinderThumbCancel(_items[ip.row], 18.0);   // (scrolled away before its thumbnail was made)
    if (tv == _list && _sort.key != MSBD_SORT_SIZE) {   // (or its size: out of the line -- unless the order needs it; the cell's own folder, and only if no row on screen still shows it)
        NSString *gone = objc_getAssociatedObject(cell, kFinderCellSizePathKey);
        BOOL shown = gone == nil;
        if (gone) for (UITableViewCell *c in _list.visibleCells) if (c != cell && [objc_getAssociatedObject(c, kFinderCellSizePathKey) isEqual:gone]) { shown = YES; break; }
        if (!shown) DMFinderSizeCancel(self, gone);
    }
}
- (void)collectionView:(UICollectionView *)cv didEndDisplayingCell:(UICollectionViewCell *)cell forItemAtIndexPath:(NSIndexPath *)ip {
    if (ip.item < (NSInteger)_items.count) DMFinderThumbCancel(_items[ip.item], 56.0);
}
// icons
- (NSInteger)collectionView:(UICollectionView *)cv numberOfItemsInSection:(NSInteger)s { return _items.count; }
- (UICollectionViewCell *)collectionView:(UICollectionView *)cv cellForItemAtIndexPath:(NSIndexPath *)ip {
    UICollectionViewCell *cell = [cv dequeueReusableCellWithReuseIdentifier:@"i" forIndexPath:ip];
    UIImageView *iv = [cell.contentView viewWithTag:1]; UILabel *l = [cell.contentView viewWithTag:2];
    if (!iv) {
        iv = [[UIImageView alloc] initWithFrame:CGRectMake(20, 4, 56, 56)]; iv.tag = 1; iv.contentMode = UIViewContentModeScaleAspectFit; iv.accessibilityIgnoresInvertColors = YES; [cell.contentView addSubview:iv];
        l = [[UILabel alloc] initWithFrame:CGRectMake(0, 62, 96, 32)]; l.tag = 2; l.font = [UIFont systemFontOfSize:11.0]; l.numberOfLines = 2; l.textAlignment = NSTextAlignmentCenter; l.lineBreakMode = NSLineBreakByTruncatingMiddle; [cell.contentView addSubview:l];
        UIView *sel = [UIView new]; sel.backgroundColor = [[UIColor systemBlueColor] colorWithAlphaComponent:0.25]; sel.layer.cornerRadius = 8.0; cell.selectedBackgroundView = sel;
    }
    DMFinderItem *it = _items[ip.item];
    __weak UICollectionView *wcv = cv; __weak DMFinderWindow *ws = self;
    iv.image = DMFinderThumb(it, 56.0, ^{ UICollectionView *c = wcv; if (c && ip.item < [c numberOfItemsInSection:0]) [ws dm_reload:c rows:@[ip]]; }) ?: DMFinderIconWithAlias(it, 56.0); l.text = it.display;
    l.textColor = it.locked ? [UIColor secondaryLabelColor] : [UIColor labelColor];
    [self dm_axItemCell:cell item:it];
    return cell;
}
// Assistive features (1.3.7, audit M-3): a list row or an icon is one element -- the name, then its kind, size and date --; selected is UIKit's own
// trait (the list's and the grid's selection follow ours, -dm_showSelection). Using it selects it, as a tap does; "Open" (an action, as on a Mac
// where opening is a double click or Command-O) opens it.
- (void)dm_axItemCell:(UIView *)cell item:(DMFinderItem *)it {
    cell.isAccessibilityElement = YES;
    cell.accessibilityLabel = it.display;
    cell.accessibilityValue = MSBDAXItemValue(it.kind, DMFinderSize(it), DMFinderDate(it.date));
    __weak DMFinderWindow *weakSelf = self; DMFinderItem *item = it;
    cell.accessibilityCustomActions = @[[[UIAccessibilityCustomAction alloc] initWithName:@"Open" actionHandler:^BOOL(UIAccessibilityCustomAction *a) {
        DMFinderWindow *w = weakSelf; if (!w) return NO;
        [w dm_setSelection:@[item.path] anchor:item.path];
        DMLog(@"[finder] item opened by an assistive feature");
        [w open:item];
        return YES;
    }]];
}
// ---- the selection ---------------------------------------------------------------------------------------------------------------------------
// A click (tap or pointer click, -dm_click:): on an item it selects only that item, and a second one on it within the double-click time opens it;
// with Command (or in Select mode) it adds or removes the item; with Shift it selects from the anchor to it; on empty space it clears the
// selection. Command-A selects all; a pointer drag from empty space draws a selection rectangle. Every action on "the selection" takes them all.
- (void)dm_setSelection:(NSArray<NSString *> *)paths anchor:(NSString *)anchor {
    _selectWhenListed = nil;   // (selected by hand meanwhile: what a job still wanted to select -- an archive unpacked for minutes -- no longer takes it away)
    [_sel removeAllObjects]; [_sel addObjectsFromArray:paths ?: @[]];
    _selected = anchor ?: _sel.lastObject; _lead = nil;
    [self dm_showSelection];
}
- (BOOL)dm_isSelected:(DMFinderItem *)it { return it && [_sel containsObject:it.path]; }
- (void)dm_showSelection {
    for (NSInteger i = 0; i < (NSInteger)_items.count; i++) { [self dm_showSelectionAt:i in:_list]; [self dm_showSelectionAt:i in:_grid]; }
    NSUInteger n = [self dm_selectedItems].count;
    _status.text = n > 1 ? [NSString stringWithFormat:@"%lu of %lu selected", (unsigned long)n, (unsigned long)_items.count] : _statusBase;
    if (n == 1) [[self dm_quickLookWindow] dm_follow:[self dm_selectedItem].path];   // (Quick Look open: it shows the item now selected, 1.8.4.2 item 3)
}
// What the list and the icons show as selected is UIKit's own selection, a copy of _sel, and UIKit drops it for every row it reloads (reloadData, a
// row's or an icon's reload). So each reload of them outside -reload goes through here: the whole view (rows nil) or those rows, then _sel shown
// again in what was reloaded. Before, a resize of the list and a thumbnail coming in left a selected item without its highlight, still selected
// for the keys and the menus (B73, 1.8.8.2).
- (void)dm_reload:(UIScrollView *)v rows:(NSArray<NSIndexPath *> *)rows {
    if (v == _list) { if (rows) [_list reloadRowsAtIndexPaths:rows withRowAnimation:UITableViewRowAnimationNone]; else [_list reloadData]; }
    else if (v == _grid) { if (rows) [_grid reloadItemsAtIndexPaths:rows]; else [_grid reloadData]; }
    else return;
    if (!_sel.count) return;   // (nothing selected: what was reloaded shows nothing selected, as it should)
    if (rows) { for (NSIndexPath *ip in rows) [self dm_showSelectionAt:ip.item in:v]; return; }
    for (NSInteger i = 0; i < (NSInteger)_items.count; i++) if ([_sel containsObject:_items[i].path]) [self dm_showSelectionAt:i in:v];   // (all of it reloaded: only the selected rows to show)
}
// Row i of the list, or icon i of the icons, shown selected or not as _sel says.
- (void)dm_showSelectionAt:(NSInteger)i in:(UIScrollView *)v {
    if (i < 0 || i >= (NSInteger)_items.count) return;
    BOOL on = [_sel containsObject:_items[i].path];
    if (v == _list && i < [_list numberOfRowsInSection:0]) {
        NSIndexPath *r = [NSIndexPath indexPathForRow:i inSection:0];
        if (on) [_list selectRowAtIndexPath:r animated:NO scrollPosition:UITableViewScrollPositionNone]; else [_list deselectRowAtIndexPath:r animated:NO];
    } else if (v == _grid && i < [_grid numberOfItemsInSection:0]) {
        NSIndexPath *c = [NSIndexPath indexPathForItem:i inSection:0];
        if (on) [_grid selectItemAtIndexPath:c animated:NO scrollPosition:UICollectionViewScrollPositionNone]; else [_grid deselectItemAtIndexPath:c animated:NO];
    }
}
// ---- Quick Look moving with the selection (1.8.4.2 item 3) ------------------------------------------------------------------------------------
// As Space-preview on a Mac: this window's Quick Look window shows the selected item, whatever moved the selection -- an arrow in Quick Look
// (-dm_previewStep:, common/PreviewStep.h), a swipe there, an arrow or a click here, Quick Look's own paging (-dm_previewSelect:).
- (DMQuickLookWindow *)dm_quickLookWindow {
    for (DMNativeWindow *w in DMNativeWindowsEverywhere()) if ([w isKindOfClass:[DMQuickLookWindow class]] && ((DMQuickLookWindow *)w).browser == (id)self && !w.hidden) return (DMQuickLookWindow *)w;
    return nil;
}
- (NSInteger)dm_gridColumns {   // (the icons in the grid's first row: Up and Down move by that many)
    NSInteger n = [_grid numberOfItemsInSection:0], cols = 0; CGFloat y0 = 0;
    for (NSInteger i = 0; i < n && i < 200; i++) {
        UICollectionViewLayoutAttributes *a = [_grid layoutAttributesForItemAtIndexPath:[NSIndexPath indexPathForItem:i inSection:0]];
        if (!a) break;
        if (i == 0) y0 = a.frame.origin.y; else if (fabs(a.frame.origin.y - y0) > 1.0) break;
        cols++;
    }
    return MAX(cols, (NSInteger)1);
}
- (NSString *)dm_previewStep:(int)move {
    NSInteger i = -1;
    for (NSInteger k = 0; _selected && k < (NSInteger)_items.count; k++) if ([_items[k].path isEqualToString:_selected]) { i = k; break; }
    long to = MSBDPreviewStep(move, _icons, _icons ? (long)[self dm_gridColumns] : 1, (long)i, (long)_items.count);
    if (to < 0 || to == i) return nil;
    NSString *p = _items[(NSUInteger)to].path;
    [self dm_setSelection:@[p] anchor:p];   // (the preview follows, -dm_showSelection)
    [self dm_scrollToPath:p];
    return p;
}
- (void)dm_previewSelect:(NSString *)path {
    for (DMFinderItem *it in _items) if ([it.path isEqualToString:path]) { [self dm_setSelection:@[path] anchor:path]; [self dm_scrollToPath:path]; return; }
}
- (NSArray<NSString *> *)dm_previewPaths {   // (Quick Look's own viewer pages through the files and documents (iWork's packages too), never a folder or an app)
    NSMutableArray *a = [NSMutableArray array];
    for (DMFinderItem *it in _items) if ((!it.dir || (it.package && ![it.name.pathExtension.lowercaseString isEqualToString:@"app"])) && !it.cloud && !it.app) [a addObject:it.path];
    return a;
}
- (void)dm_scrollToPath:(NSString *)path {
    for (NSInteger i = 0; i < (NSInteger)_items.count; i++) if ([_items[i].path isEqualToString:path]) {
        if (_icons) [_grid scrollToItemAtIndexPath:[NSIndexPath indexPathForItem:i inSection:0] atScrollPosition:UICollectionViewScrollPositionNone animated:NO];
        else [_list scrollToRowAtIndexPath:[NSIndexPath indexPathForRow:i inSection:0] atScrollPosition:UITableViewScrollPositionNone animated:NO];
        return;
    }
}
- (UIKeyModifierFlags)dm_clickFlags:(UIGestureRecognizer *)g {
    UIKeyModifierFlags m = 0;
    if (@available(iOS 13.4, *)) m = g.modifierFlags;
#if DEBUG
    if (DMTestFlag("/tmp/msb-fclick-cmd")) m |= UIKeyModifierCommand;     // (tests: a click with Command / Shift held, where the injected keys
    if (DMTestFlag("/tmp/msb-fclick-shift")) m |= UIKeyModifierShift;     //  and touches can't be sent together)
#endif
    return m;
}
- (void)dm_click:(UITapGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateEnded) return;
    if (_pressHappened) { _pressHappened = NO; return; }   // (the end of a hold -- its menu or its drag -- is not a click)
    if (_renameField && CGRectContainsPoint(_renameField.frame, [g locationInView:g.view])) return;   // (a click in the name being edited: the field's)
    [self dm_endRename:YES];   // (a click elsewhere: the new name is kept, as on a Mac)
    [self dm_endSearchTyping];
    _renameSoon++;
    DMFinderItem *it = [self itemAt:[g locationInView:g.view] in:g.view];
    UIKeyModifierFlags m = [self dm_clickFlags:g];
    BOOL cmd = (m & UIKeyModifierCommand) || _selectMode, shift = (m & UIKeyModifierShift) != 0;
    CFTimeInterval now = CACurrentMediaTime();
    if (!it) { if (!cmd && !shift) [self dm_setSelection:@[] anchor:nil]; _lastClickPath = nil; return; }
    NSInteger to = [_items indexOfObject:it], from = NSNotFound;
    for (NSInteger i = 0; _selected && i < (NSInteger)_items.count; i++) if ([_items[i].path isEqualToString:_selected]) from = i;
    if (shift && from != NSNotFound && to != NSNotFound) {   // (the range from the anchor is added to what is selected)
        NSMutableOrderedSet *s = [_sel mutableCopy];
        for (NSInteger i = MIN(from, to); i <= MAX(from, to); i++) [s addObject:_items[i].path];
        NSString *anchor = _selected;
        [self dm_setSelection:s.array anchor:anchor]; _lead = it.path;
    } else if (cmd) {
        NSMutableOrderedSet *s = [_sel mutableCopy];
        if ([s containsObject:it.path]) [s removeObject:it.path]; else [s addObject:it.path];
        [self dm_setSelection:s.array anchor:it.path];
    } else {
        BOOL again = [_lastClickPath isEqualToString:it.path] && now - _lastClickAt < 0.45;   // (a double click / double tap: Open, as on a Mac)
        BOOL name = !again && !_fingerDown && [_lastClickPath isEqualToString:it.path] && _sel.count == 1 && [_sel containsObject:it.path] && [self dm_isOnName:[g locationInView:g.view] of:it];   // (click, pause, click on its name)
        [self dm_setSelection:@[it.path] anchor:it.path];
        if (name) [self dm_renameSoon:it.path];
        if (again) { _lastClickPath = nil; DMLog([NSString stringWithFormat:@"[finder] double click: open %@", it.kind]); [self open:it]; return; }
    }
    _lastClickPath = it.path; _lastClickAt = now;
    if ([self dm_selectedItems].count > 1) DMLog([NSString stringWithFormat:@"[finder] selection: %lu items", (unsigned long)[self dm_selectedItems].count]);
}
- (void)dm_selectAll { NSArray *all = [_items valueForKey:@"path"]; [self dm_setSelection:all anchor:all.firstObject]; DMLog([NSString stringWithFormat:@"[finder] select all: %lu items", (unsigned long)all.count]); }
- (void)dm_toggleSelectMode {
    _selectMode = !_selectMode;
    [_selectButton setTitle:_selectMode ? @"Done" : @"Select" forState:UIControlStateNormal];
    _selectButton.tintColor = _selectMode ? [UIColor systemBlueColor] : [UIColor secondaryLabelColor];
    DMLog([NSString stringWithFormat:@"[finder] Select mode %@", _selectMode ? @"on" : @"off"]);
}
// A pointer's drag from empty space: a selection rectangle; the items it touches are selected (with Command / Shift, added to the selection).
- (void)dm_band:(UIPanGestureRecognizer *)g {
    UIScrollView *v = (UIScrollView *)g.view;
    CGPoint p = [g locationInView:v];
    if (g.state == UIGestureRecognizerStateBegan) {
        _bandStart = p;
        UIKeyModifierFlags m = [self dm_clickFlags:g];
        _bandBase = (m & (UIKeyModifierCommand | UIKeyModifierShift)) ? [_sel copy] : [NSOrderedSet orderedSet];
        if ([v isKindOfClass:[UIScrollView class]]) { v.panGestureRecognizer.enabled = NO; v.panGestureRecognizer.enabled = YES; }   // (the list does not scroll under the rectangle)
        _band = [UIView new]; _band.userInteractionEnabled = NO;
        _band.backgroundColor = [[UIColor systemBlueColor] colorWithAlphaComponent:0.15];
        _band.layer.borderColor = [[UIColor systemBlueColor] colorWithAlphaComponent:0.6].CGColor; _band.layer.borderWidth = 1.0;
        [v addSubview:_band];
    }
    CGRect r = CGRectMake(MIN(p.x, _bandStart.x), MIN(p.y, _bandStart.y), fabs(p.x - _bandStart.x), fabs(p.y - _bandStart.y));
    _band.frame = r;
    if (g.state == UIGestureRecognizerStateBegan || g.state == UIGestureRecognizerStateChanged) {
        NSMutableOrderedSet *s = [_bandBase mutableCopy] ?: [NSMutableOrderedSet orderedSet];
        for (NSInteger i = 0; i < (NSInteger)_items.count; i++) {
            CGRect f = v == _list ? [_list rectForRowAtIndexPath:[NSIndexPath indexPathForRow:i inSection:0]] : [_grid layoutAttributesForItemAtIndexPath:[NSIndexPath indexPathForItem:i inSection:0]].frame;
            if (v == _list) f.size.width = MIN(f.size.width, 44.0 + DMFinderColumns(_list.bounds.size.width).nameW);   // (a row counts by its name, as on a Mac)
            if (CGRectIntersectsRect(f, r)) [s addObject:_items[i].path];
        }
        [self dm_setSelection:s.array anchor:_selected];
        return;
    }
    [_band removeFromSuperview]; _band = nil; _bandBase = nil;
    DMLog([NSString stringWithFormat:@"[finder] selection rectangle: %lu items", (unsigned long)[self dm_selectedItems].count]);
}

// ---- actions --------------------------------------------------------------------------------------------------------------------------------
- (DMFinderItem *)dm_selectedItem {   // (the anchor when it is selected, else the first selected item)
    NSArray<DMFinderItem *> *all = [self dm_selectedItems];
    for (DMFinderItem *it in all) if ([it.path isEqualToString:_selected]) return it;
    return all.firstObject;
}
- (NSArray<DMFinderItem *> *)dm_selectedItems { NSMutableArray *a = [NSMutableArray array]; for (DMFinderItem *it in _items) if ([_sel containsObject:it.path]) [a addObject:it]; return a; }
- (NSArray<NSString *> *)dm_selectedPaths { return [[self dm_selectedItems] valueForKey:@"path"]; }
- (void)dm_newFolder { [self newFolder]; }
- (void)dm_openSelected { for (DMFinderItem *it in [self dm_selectedItems]) [self open:it]; }
- (void)dm_quickLookSelected {   // (Space: Quick Look; Space again, while it is open, closes it -- as on a Mac)
    DMQuickLookWindow *q = [self dm_quickLookWindow];
    if (q) { [q close]; [self activate]; return; }
    DMFinderItem *it = [self dm_selectedItem]; if (it) [self quickLook:it];
}
- (void)dm_infoSelected { for (DMFinderItem *it in [self dm_selectedItems]) [self getInfo:it]; }
- (void)dm_renameSelected { if ([self dm_selectedItems].count != 1) return; DMFinderItem *it = [self dm_selectedItem]; if (it) [self dm_rename:it]; }
- (void)dm_duplicateSelected { NSArray *p = [self dm_selectedPaths]; if (p.count) [self dm_duplicateItems:p]; }
- (BOOL)dm_canCompressSelected { return DMFinderCanCompress([self dm_selectedItems]); }
- (void)dm_compressSelected { if ([self dm_canCompressSelected]) DMFinderCompress([self dm_selectedPaths], self); }
- (void)dm_trashSelected {   // (Command-Delete: Move to Trash; in the Trash, Put Back -- as on a Mac)
    NSArray *p = [self dm_selectedPaths]; if (!p.count) return;
    if ([self.path isEqualToString:kFinderTrash] || DMFinderInTrash(self.path)) [self dm_putBackItems:p]; else [self dm_trashItems:p];
}
- (void)dm_setIcons:(BOOL)icons { if (_icons != icons) [self toggleView]; }
- (BOOL)dm_showsHidden { return _hidden; }
- (void)dm_toggleHidden { _hidden = !_hidden; [self refresh]; }
// ---- sorting (1.8.4.2 item 4: the rules are common/FinderSort.h; the choice kept per folder, DMFinderSortFor / DMFinderSortKeep) --------------
- (MSBDSortChoice)dm_sort { return _sort; }
- (void)dm_sortBy:(int)key { [self dm_setSort:MSBDSortPick(_sort, key)]; }
- (void)dm_sortAgain { [self dm_resortKeepingPlace:YES]; }
- (void)dm_addListedPathsTo:(NSMutableSet<NSString *> *)set { for (DMFinderItem *it in _all) if (it.path) [set addObject:it.path]; }
// A click on a column's header: its key, or the other way round (MSBDSortClick). The column is the rightmost header starting left of the click
// (the icons' room before Name is Name's).
- (void)dm_headerTap:(UITapGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateEnded || _icons) return;
    CGPoint p = [g locationInView:_header];
    NSInteger col = 0; CGFloat best = -1.0;
    for (NSInteger i = 0; i < 4; i++) {
        UIView *h = [_header viewWithTag:21 + i];
        if (!h || h.hidden) continue;
        CGFloat x = i == 0 ? 0.0 : h.frame.origin.x - 4.0;
        if (p.x >= x && x >= best) { best = x; col = i; }
    }
    [self dm_setSort:MSBDSortClick(_sort, MSBDSortColumnKey((int)col))];
}
// A new choice: kept for the folder, and every window showing that folder follows (a folder's view options, as on a Mac).
- (void)dm_setSort:(MSBDSortChoice)c {
    if (!MSBDSortValid(c) || !self.path) return;
    DMFinderSortKeep(self.path, c);
    DMLog([NSString stringWithFormat:@"[finder] sort by %s, %@", MSBDSortTitle(c.key), c.ascending ? @"ascending" : @"descending"]);
    NSArray<DMNativeWindow *> *all = DMNativeWindowsEverywhere();
    for (DMNativeWindow *w in all)
        if ([w isKindOfClass:[DMFinderWindow class]] && [((DMFinderWindow *)w).path isEqualToString:self.path]) [(DMFinderWindow *)w dm_applySort:c];
    if (![all containsObject:self]) [self dm_applySort:c];
}
- (void)dm_applySort:(MSBDSortChoice)c {
    BOOL leftSize = _sort.key == MSBD_SORT_SIZE && c.key != MSBD_SORT_SIZE;
    if (leftSize) DMFinderSizeCancelRows(self);   // (the whole window's folders were only wanted for that order; before the reload, whose rows ask again)
    _sort = c;
    [self dm_showSort];
    [self dm_resortKeepingPlace:NO];
    if (leftSize && !_icons) for (NSIndexPath *ip in _list.indexPathsForVisibleRows) if (ip.row < (NSInteger)_items.count) {   // (the same order: no reload to ask for the rows on screen)
        DMFinderItem *it = _items[ip.row];
        if (it.dir && DMFinderColumns(_list.bounds.size.width).size >= 0 && MSBDFolderSizeWanted(it.dir, it.alias, it.locked, it.cloud) && ![_sizeChecked containsObject:it.path]) DMFinderSizeAsk(it.path, self, NO);
    }
    [self dm_sortSizesSoon];
}
// The headers: the sorted column darker, with the chevron (up: ascending), as a Mac's list shows it.
- (void)dm_showSort {
    NSInteger on = MSBDSortChevronColumn(_sort);
    NSArray *titles = @[@"Name", @"Date Modified", @"Size", @"Kind"];
    for (NSInteger i = 0; i < 4; i++) {
        UILabel *h = (UILabel *)[_header viewWithTag:21 + i];
        if (![h isKindOfClass:[UILabel class]]) continue;
        BOOL active = i == on;
        UIFont *font = [UIFont systemFontOfSize:11.0 weight:active ? UIFontWeightSemibold : UIFontWeightMedium];
        NSDictionary *at = @{NSFontAttributeName: font, NSForegroundColorAttributeName: active ? [UIColor labelColor] : [UIColor secondaryLabelColor]};
        NSMutableAttributedString *s = [[NSMutableAttributedString alloc] initWithString:titles[i] attributes:at];
        if (active) {
            UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:8.0 weight:UIImageSymbolWeightBold];
            UIImage *chev = [[UIImage systemImageNamed:_sort.ascending ? @"chevron.up" : @"chevron.down" withConfiguration:cfg] imageWithTintColor:[UIColor secondaryLabelColor] renderingMode:UIImageRenderingModeAlwaysOriginal];
            if (chev) {
                [s appendAttributedString:[[NSAttributedString alloc] initWithString:@"  " attributes:at]];
                [s appendAttributedString:[NSAttributedString attributedStringWithAttachment:[NSTextAttachment textAttachmentWithImage:chev]]];
            }
        }
        h.attributedText = s;
        h.isAccessibilityElement = YES; h.accessibilityLabel = titles[i];
        h.accessibilityTraits = UIAccessibilityTraitButton | UIAccessibilityTraitHeader;
        h.accessibilityValue = active ? (_sort.ascending ? @"Sorted ascending" : @"Sorted descending") : nil;
    }
}
- (CGRect)dm_rectOfIndex:(NSInteger)i {
    if (_icons) return [_grid layoutAttributesForItemAtIndexPath:[NSIndexPath indexPathForItem:i inSection:0]].frame;
    return [_list rectForRowAtIndexPath:[NSIndexPath indexPathForRow:i inSection:0]];
}
// Sorted again. keep: the order changed under the user (sizes came in) -- the first item on screen stays where it is, so nothing jumps (at the
// very top, the top stays shown); the selection is by path, it stays. Not keep: the user chose another order -- the selection is scrolled to,
// else the top.
- (void)dm_resortKeepingPlace:(BOOL)keep {
    NSArray *sorted = DMFinderSorted(_all, _sort);
    if ([sorted isEqualToArray:_all]) { [_sizeArrived removeAllObjects]; return; }
    if (keep && (_renameField || _band || _dragLifted)) { [self dm_resortSoon]; return; }   // (a name being edited, a band or a drag under way: after it)
    UIScrollView *sv = _icons ? (UIScrollView *)_grid : (UIScrollView *)_list;
    if (keep && (sv.isTracking || sv.isDecelerating)) { [self dm_resortSoon]; return; }   // (never under a scroll)
    if (!keep) [self dm_endRename:YES];
    CGFloat top = -sv.adjustedContentInset.top;
    NSString *anchor = nil; CGFloat dy = 0;
    if (keep && sv.contentOffset.y > top + 1.0) {
        NSIndexPath *first = nil;
        for (NSIndexPath *ip in [(_icons ? _grid.indexPathsForVisibleItems : _list.indexPathsForVisibleRows) sortedArrayUsingSelector:@selector(compare:)])   // (the first on screen that stays where it is: one whose size just came in may be about to move far away, and the view would follow it)
            if (ip.item < (NSInteger)_items.count && ![_sizeArrived containsObject:_items[ip.item].path]) { first = ip; break; }
        if (first && first.item < (NSInteger)_items.count) { anchor = _items[first.item].path; dy = [self dm_rectOfIndex:first.item].origin.y - sv.contentOffset.y; }
    }
    _all = sorted;
    [_sizeArrived removeAllObjects];
    _resortShownOnly = keep;   // (sizes coming in, every 0.35 s at most: the view not on screen waits for toggleView)
    [self applySearch];   // (the search's results in the new order; it reloads and shows the selection)
    _resortShownOnly = NO;
    [sv layoutIfNeeded];
    if (anchor) {
        for (NSInteger i = 0; i < (NSInteger)_items.count; i++) if ([_items[i].path isEqualToString:anchor]) {
            CGFloat maxY = MAX(top, sv.contentSize.height - sv.bounds.size.height + sv.adjustedContentInset.bottom);
            sv.contentOffset = CGPointMake(sv.contentOffset.x, MIN(MAX([self dm_rectOfIndex:i].origin.y - dy, top), maxY));
            break;
        }
    } else if (!keep) {
        if (_selected) [self dm_scrollToPath:_selected]; else sv.contentOffset = CGPointMake(sv.contentOffset.x, top);
    }
}
- (void)dm_resortSoon {   // (several sizes in a row: one sort)
    if (_sortPending) return;
    _sortPending = YES;
    __weak DMFinderWindow *ws = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        DMFinderWindow *s = ws; if (!s) return;
        s->_sortPending = NO;
        [s dm_resortKeepingPlace:YES];   // (any order: Keep Folders on Top changed during a rename or a scroll too; nothing happens if it's the same)
    });
}
// Sorted by size: every folder's size is wanted, not only the rows on screen (as a Mac's Calculate all sizes); asked after the visible rows asked
// for theirs, so those come first.
- (void)dm_sortSizesSoon {
    if (_sort.key != MSBD_SORT_SIZE) return;
    __weak DMFinderWindow *ws = self; NSString *path = self.path;
    dispatch_async(dispatch_get_main_queue(), ^{
        DMFinderWindow *s = ws; if (!s || ![s.path isEqualToString:path] || s->_sort.key != MSBD_SORT_SIZE) return;
        // (a size kept is checked for the whole window in one background pass, one stat each and one hop back: only those not fresh go in the walking line)
        NSMutableDictionary<NSString *, NSDictionary *> *kept = [NSMutableDictionary dictionary];
        for (DMFinderItem *it in s->_all) {
            if (!it.dir || !MSBDFolderSizeWanted(it.dir, it.alias, it.locked, it.cloud) || [s->_sizeChecked containsObject:it.path]) continue;
            NSDictionary *k = gFinderSizes[it.path];
            if (k) kept[it.path] = k; else DMFinderSizeAsk(it.path, s, NO);
        }
        if (!kept.count) return;
        NSUInteger listing = s->_sizeListing;
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
            NSMutableSet<NSString *> *fresh = [NSMutableSet set]; NSMutableArray<NSString *> *stale = [NSMutableArray array];
            double now = CFAbsoluteTimeGetCurrent();
            for (NSString *p in kept) {
                struct stat st; NSDictionary *k = kept[p];
                BOOL there = lstat(p.fileSystemRepresentation, &st) == 0 && S_ISDIR(st.st_mode);
                double date = there ? (double)st.st_mtimespec.tv_sec + (double)st.st_mtimespec.tv_nsec / 1e9 : 0;
                if (there && MSBDFolderSizeFresh(1, [k[@"d"] doubleValue], date, [k[@"at"] doubleValue], now, kMSBDFolderSizeMaxAge)) [fresh addObject:p]; else [stale addObject:p];
            }
            dispatch_async(dispatch_get_main_queue(), ^{
                DMFinderWindow *w = ws; if (!w || w->_sizeListing != listing || w->_sort.key != MSBD_SORT_SIZE || ![w.path isEqualToString:path]) return;
                [w->_sizeChecked unionSet:fresh];
                for (NSString *p in stale) DMFinderSizeAsk(p, w, NO);
                if (fresh.count) [w dm_resortSoon];
            });
        });
    });
}
// Keys, with a hardware keyboard, while this window is the active one (the layer's first responder asks, NativeWindow.h): a Mac Finder's.
- (NSArray<UIKeyCommand *> *)dm_keyCommands {
    static NSArray *cmds; static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSMutableArray *a = [NSMutableArray array];
        void (^K)(NSString *, UIKeyModifierFlags, NSString *) = ^(NSString *in, UIKeyModifierFlags m, NSString *sel) {
            UIKeyCommand *k = [UIKeyCommand keyCommandWithInput:in modifierFlags:m action:NSSelectorFromString(sel)];
            if (@available(iOS 15.0, *)) k.wantsPriorityOverSystemBehavior = YES;
            [a addObject:k];
        };
        K(@"n", UIKeyModifierCommand, @"dm_keyNewWindow:"); K(@"n", UIKeyModifierCommand | UIKeyModifierShift, @"dm_keyNewFolder:");
        K(@"o", UIKeyModifierCommand, @"dm_keyOpen:"); K(UIKeyInputDownArrow, UIKeyModifierCommand, @"dm_keyOpen:"); K(@"\r", 0, @"dm_keyRename:");
        K(@"g", UIKeyModifierCommand | UIKeyModifierShift, @"dm_keyGoToFolder:"); K(@"d", UIKeyModifierCommand | UIKeyModifierShift, @"dm_keyDesktop:");
        K(@" ", 0, @"dm_keyQuickLook:"); K(@"y", UIKeyModifierCommand, @"dm_keyQuickLook:");
        K(@"i", UIKeyModifierCommand, @"dm_keyInfo:"); K(@"d", UIKeyModifierCommand, @"dm_keyDuplicate:");
        K(@"\b", UIKeyModifierCommand, @"dm_keyTrash:");
        K(@"[", UIKeyModifierCommand, @"dm_keyBack:"); K(@"]", UIKeyModifierCommand, @"dm_keyForward:"); K(UIKeyInputUpArrow, UIKeyModifierCommand, @"dm_keyUp:");
        K(@"1", UIKeyModifierCommand, @"dm_keyIcons:"); K(@"2", UIKeyModifierCommand, @"dm_keyList:");
        K(@".", UIKeyModifierCommand | UIKeyModifierShift, @"dm_keyHidden:");
        K(@"f", UIKeyModifierCommand, @"dm_keyFind:"); K(@"w", UIKeyModifierCommand, @"dm_keyClose:");
        K(UIKeyInputUpArrow, 0, @"dm_keyEdit:"); K(UIKeyInputDownArrow, 0, @"dm_keyEdit:"); K(UIKeyInputLeftArrow, 0, @"dm_keyEdit:"); K(UIKeyInputRightArrow, 0, @"dm_keyEdit:");
        K(@"c", UIKeyModifierCommand, @"dm_keyCopy:"); K(@"v", UIKeyModifierCommand, @"dm_keyPaste:"); K(@"z", UIKeyModifierCommand, @"dm_keyUndo:");
        K(@"a", UIKeyModifierCommand, @"dm_keySelectAll:");
        K(@"e", UIKeyModifierCommand, @"dm_keyEject:");   // (1.7.3: File > Eject)
        // (FinderEdit.h -dm_editInput:flags:)
        const UIKeyModifierFlags C = UIKeyModifierCommand, S = UIKeyModifierShift, O = UIKeyModifierAlternate, T = UIKeyModifierControl;
        for (NSString *in in @[@"z", @"h", @"o", @"i", @"a", @"c", @"\b"]) K(in, C | S, @"dm_keyEdit:");
        K(@"\b", C | S | O, @"dm_keyEdit:"); K(@"\b", C | O, @"dm_keyEdit:"); K(@"v", C | O, @"dm_keyEdit:"); K(@"l", C | O, @"dm_keyEdit:");
        K(@"n", C | T, @"dm_keyEdit:"); K(@"a", C | T, @"dm_keyEdit:"); K(@"r", C, @"dm_keyEdit:"); K(@"\t", 0, @"dm_keyEdit:"); K(@"\t", S, @"dm_keyEdit:");
        for (NSString *in in @[UIKeyInputUpArrow, UIKeyInputDownArrow, UIKeyInputLeftArrow, UIKeyInputRightArrow]) K(in, S, @"dm_keyEdit:");
        for (NSString *in in @[UIKeyInputUpArrow, UIKeyInputDownArrow]) { K(in, O, @"dm_keyEdit:"); K(in, O | S, @"dm_keyEdit:"); }
        for (NSString *in in @[UIKeyInputHome, UIKeyInputEnd, UIKeyInputPageUp, UIKeyInputPageDown]) K(in, 0, @"dm_keyEdit:");
        cmds = a;
    });
    return [self dm_typingInSearch] || [self hasSheet] || _renameField ? @[] : cmds;   // (typing in Search: the field has the keys; a sheet: nothing behind it acts)
}
// Typing in Search: the search bar's own text field holds the typing, not the bar (a check on the bar never matched: Esc did nothing, iPad 2 30 Sep)
- (BOOL)dm_typingInSearch { return _search.isFirstResponder || _search.searchTextField.isFirstResponder; }
// The keys straight from SpringBoard's press handling (DMNativeHandlePress): the same shortcuts as -dm_keyCommands, matched on the key itself.
- (BOOL)dm_handleKey:(UIKey *)key {
    DM_FEATURE_MARK("finder-keys");
    UIKeyModifierFlags m = key.modifierFlags & (UIKeyModifierCommand | UIKeyModifierShift | UIKeyModifierAlternate | UIKeyModifierControl);
    BOOL cmd = m == UIKeyModifierCommand, cmdShift = m == (UIKeyModifierCommand | UIKeyModifierShift), none = m == 0;
    BOOL esc = key.keyCode == UIKeyboardHIDUsageKeyboardEscape && none;
    if (gNativeLayer.rootViewController.presentedViewController) return NO;
    if (esc && gOverlay && gOverlay.superview == gNativeRotator) { DMCloseOverlay(); return YES; }   // (an item menu open: Esc closes it, as on a Mac)
    if ([self hasSheet]) {   // (a sheet first -- also one opened while Search had the typing: Return confirms it, Esc cancels it)
        DMNativeSheet *sh = nil; for (UIView *v in self.subviews) if ([v isKindOfClass:[DMNativeSheet class]]) sh = (DMNativeSheet *)v;
        if (m & (UIKeyModifierCommand | UIKeyModifierControl) || MSBDComposing(sh.field)) return NO;   // (Command-H, Command-Tab and the system's own shortcuts are not swallowed)
        if (DMSheetTypes(sh)) {
            if (esc && !MSBDComposing(DMSheetTypes(sh))) { [sh dm_cancel]; return YES; }
            return NO;
        }
        if (key.keyCode == UIKeyboardHIDUsageKeyboardReturnOrEnter && none) { [sh dm_ok]; return YES; }
        if (esc) { [sh dm_cancel]; return YES; }
        return YES;   // (nothing else reaches the window behind its sheet)
    }
    if (_renameField) {   // (a name being edited in place: its field has the keys, except Return (rename), Esc (keep the old name) and the Command editing keys)
        if (MSBDComposing(_renameField)) return NO;   // (an input method's word: its own keys, Composing.h)
        if (esc) { [self dm_endRename:NO]; return YES; }
        if (key.keyCode == UIKeyboardHIDUsageKeyboardReturnOrEnter && none) { [self dm_endRename:YES]; return YES; }
        return DMTextViewEditKey((UITextView *)(id)_renameField, key, YES);   // (Command-A takes the ending too, as on a Mac; C / X / V / Z: the name's, never the files' behind it)
    }
    if ([self dm_typingInSearch]) {   // (typing in Search: the field has the keys, except Esc -- it clears the search and ends the typing, as on a Mac -- and Command-W)
        if (esc && MSBDComposing(_search.searchTextField)) return NO;
        if (esc) { _search.text = @""; [self applySearch]; [self dm_endSearchTyping]; return YES; }
        long k = MSBDCommandKeyOf(key, (long)key.keyCode, (m & UIKeyModifierCommand) != 0);
        if (cmd && k == UIKeyboardHIDUsageKeyboardW) { [self close]; return YES; }
        // (the window's own Command shortcuts work while Search types, as on a Mac -- not the text ones: Command-A / C / V / X / Z, arrows, Delete)
        BOOL windowKey = (cmd && (k == UIKeyboardHIDUsageKeyboardN || k == UIKeyboardHIDUsageKeyboard1 || k == UIKeyboardHIDUsageKeyboard2 || k == UIKeyboardHIDUsageKeyboardOpenBracket
                                  || k == UIKeyboardHIDUsageKeyboardCloseBracket || k == UIKeyboardHIDUsageKeyboardM))
                      || (cmdShift && (k == UIKeyboardHIDUsageKeyboardG || k == UIKeyboardHIDUsageKeyboardD || k == UIKeyboardHIDUsageKeyboardN || k == UIKeyboardHIDUsageKeyboardPeriod));
        if (!windowKey) return NO;
    }
    _renameSoon++;   // (a key ends a click's wait for its rename)
    if ([self dm_editKey:key flags:m]) return YES;   // (FinderEdit.h: the arrows, Tab, typing to select, Redo, the Go keys, the Trash's...)
    switch (MSBDCommandKeyOf(key, (long)key.keyCode, (m & UIKeyModifierCommand) != 0)) {
        case UIKeyboardHIDUsageKeyboardN: if (cmd) { [self dm_keyNewWindow:nil]; return YES; } if (cmdShift) { [self newFolder]; return YES; } break;
        case UIKeyboardHIDUsageKeyboardO: if (cmd) { [self dm_openSelected]; return YES; } break;
        case UIKeyboardHIDUsageKeyboardReturnOrEnter: if (none) { [self dm_renameSelected]; return YES; } break;   // (Return renames, as on a Mac; Command-O / Command-Down open)
        case UIKeyboardHIDUsageKeyboardG: if (cmdShift) { [self dm_goToFolder]; return YES; } break;
        case UIKeyboardHIDUsageKeyboardSpacebar: if (none) { [self dm_quickLookSelected]; return YES; } break;
        case UIKeyboardHIDUsageKeyboardY: if (cmd) { [self dm_quickLookSelected]; return YES; } break;
        case UIKeyboardHIDUsageKeyboardI: if (cmd) { [self dm_infoSelected]; return YES; } break;
        case UIKeyboardHIDUsageKeyboardD: if (cmd) { [self dm_duplicateSelected]; return YES; } if (cmdShift) { [self dm_keyDesktop:nil]; return YES; } break;
        case UIKeyboardHIDUsageKeyboardDeleteOrBackspace: if (cmd) { [self dm_trashSelected]; return YES; } break;
        case UIKeyboardHIDUsageKeyboardOpenBracket: if (cmd) { [self goBack]; return YES; } break;
        case UIKeyboardHIDUsageKeyboardCloseBracket: if (cmd) { [self goForward]; return YES; } break;
        case UIKeyboardHIDUsageKeyboardUpArrow: if (cmd) { [self goUp]; return YES; } break;
        case UIKeyboardHIDUsageKeyboardDownArrow: if (cmd) { [self dm_openSelected]; return YES; } break;
        case UIKeyboardHIDUsageKeyboard1: if (cmd) { [self dm_setIcons:YES]; return YES; } break;
        case UIKeyboardHIDUsageKeyboard2: if (cmd) { [self dm_setIcons:NO]; return YES; } break;
        case UIKeyboardHIDUsageKeyboardPeriod: if (cmdShift) { [self dm_toggleHidden]; return YES; } break;
        case UIKeyboardHIDUsageKeyboardF: if (cmd) { [self dm_focusSearch]; return YES; } break;
        case UIKeyboardHIDUsageKeyboardW: if (cmd) { [self close]; return YES; } break;
        case UIKeyboardHIDUsageKeyboardM: if (cmd) { [self minimize]; return YES; } break;
        case UIKeyboardHIDUsageKeyboardC: if (cmd) { [self dm_keyCopy:nil]; return YES; } break;
        case UIKeyboardHIDUsageKeyboardEscape:
            if (none && _search.text.length) { _search.text = @""; [self applySearch]; return YES; }
            if (none) { DMNativeEscToApps(); return YES; }   // (nothing of Finder's to cancel: Esc ends the typing in the app window behind, as it does with that app in front)
            break;
        case UIKeyboardHIDUsageKeyboardV: if (cmd) { [self dm_keyPaste:nil]; return YES; } break;
        case UIKeyboardHIDUsageKeyboardZ: if (cmd) { [self dm_undo]; return YES; } break;
        case UIKeyboardHIDUsageKeyboardA: if (cmd) { [self dm_selectAll]; return YES; } break;
        case UIKeyboardHIDUsageKeyboardE: if (cmd) { DMDriveEjectFromWindow(self); return YES; } break;   // (File > Eject: the selected drives, or the one shown)
        default: break;
    }
    return NO;
}
- (void)dm_keyNewWindow:(id)k { DMFinderOpen(self.path, YES); }
- (void)dm_keyEject:(id)k { DMDriveEjectFromWindow(self); }
- (void)dm_keyNewFolder:(id)k { [self newFolder]; }
- (void)dm_keyOpen:(id)k { [self dm_openSelected]; }
- (void)dm_keyQuickLook:(id)k { [self dm_quickLookSelected]; }
- (void)dm_keyInfo:(id)k { [self dm_infoSelected]; }
- (void)dm_keyDuplicate:(id)k { [self dm_duplicateSelected]; }
- (void)dm_keyTrash:(id)k { [self dm_trashSelected]; }
- (void)dm_keyBack:(id)k { [self goBack]; }
- (void)dm_keyForward:(id)k { [self goForward]; }
- (void)dm_keyUp:(id)k { [self goUp]; }
- (void)dm_keyIcons:(id)k { [self dm_setIcons:YES]; }
- (void)dm_keyList:(id)k { [self dm_setIcons:NO]; }
- (void)dm_keyHidden:(id)k { [self dm_toggleHidden]; }
- (void)dm_keyFind:(id)k { [self dm_focusSearch]; }
- (void)dm_focusSearch {
    UIWindow *host = self.window ?: gNativeLayer;
    if (host && !host.isKeyWindow) [host makeKeyWindow];
    BOOL ok = [_search.searchTextField becomeFirstResponder];
    DMLog([NSString stringWithFormat:@"[finder] search focus: %d (layer key %d, can %d)", ok, host.isKeyWindow, _search.searchTextField.canBecomeFirstResponder]);
}
- (void)dm_keyClose:(id)k { [self close]; }
- (void)dm_keyCopy:(id)k { NSArray *p = [self dm_selectedPaths]; if (p.count) gFinderClipboard = [p mutableCopy]; }
- (void)dm_keyPaste:(id)k { if (gFinderClipboard.count) [self paste]; }
- (void)dm_keyUndo:(id)k { [self dm_undo]; }
- (void)dm_keySelectAll:(id)k { [self dm_selectAll]; }
- (void)dm_keyRename:(id)k { [self dm_renameSelected]; }
- (void)dm_keyGoToFolder:(id)k { [self dm_goToFolder]; }
- (void)dm_keyDesktop:(id)k { NSString *d = DMFinderDesktopFolder(YES); if (d) [self go:d]; }   // (Go > Desktop, Shift-Command-D)
- (void)dm_shareNamed:(NSString *)name {   // (debug trigger fshare_<name>[|<bundle>]: Share to that app, or the list of apps in the log)
    NSArray *parts = [name componentsSeparatedByString:@"|"];
    for (DMFinderItem *it in _items) if ([it.name isEqualToString:parts[0]]) {
        if (parts.count > 1) DMFinderShareTo(@[it], parts[1], self);
        else DMLog([NSString stringWithFormat:@"[finder] share: the menu would offer %@", [DMFinderShareApps() componentsJoinedByString:@", "]]);
        return;
    }
}
// (an app's folder in On My iPad by the name it shows: its folder's own name is Documents for every app)
- (void)dm_openNamed:(NSString *)name { for (DMFinderItem *it in _items) if ([it.name isEqualToString:name] || (it.appFolder && [it.display isEqualToString:name])) { [self open:it]; return; } }
- (void)dm_selectNamed:(NSString *)name { for (DMFinderItem *it in _items) if ([it.name isEqualToString:name] || (it.appFolder && [it.display isEqualToString:name])) { [self dm_setSelection:@[it.path] anchor:it.path]; return; } }
- (void)dm_toggleView { [self toggleView]; }
#if DEBUG
static void DMFinderCallsTry(void);   // (after FinderEdit.h)
// Test machinery (the fdo_ trigger): select:<name>, trash, putback, dup, copy, paste, undo, newfolder, rename:<new name>, move:<folder>,
// copyto:<folder>, delete, empty, sheetok, sheetcancel, hidden, sidegeom (the rows as laid out, 220). The same methods the menus, keys and drags call.
- (void)dm_debugDo:(NSString *)spec {
    NSRange c = [spec rangeOfString:@":"];
    NSString *act = c.location == NSNotFound ? spec : [spec substringToIndex:c.location], *arg = c.location == NSNotFound ? nil : [spec substringFromIndex:c.location + 1];
    NSArray *sel = [self dm_selectedPaths];
    DMLog([NSString stringWithFormat:@"[finder] test: %@ %@ (selected %@)", act, arg ?: @"", [[sel valueForKey:@"lastPathComponent"] componentsJoinedByString:@", "]]);
    if ([act isEqualToString:@"select"]) [self dm_selectNamed:arg];
    else if ([act isEqualToString:@"redo"]) [self dm_redo];
    else if ([act isEqualToString:@"calls"]) DMFinderCallsTry();   // (each new system call once: common/CallsTry.h)
    else if ([act isEqualToString:@"group"]) [self dm_groupSelected];
    else if ([act isEqualToString:@"alias"]) [self dm_makeAliases];
    else if ([act isEqualToString:@"original"]) [self dm_showOriginal];
    else if ([act isEqualToString:@"movehere"]) [self dm_moveHere];
    else if ([act isEqualToString:@"renamemany"]) [self dm_renameManySelected];
    else if ([act isEqualToString:@"compress"]) [self dm_compressSelected];
    else if ([act isEqualToString:@"typed"]) [self dm_typed:arg];
    else if ([act isEqualToString:@"opensel"]) [self dm_openSelected];
    else if ([act isEqualToString:@"selectmany"]) {   // selectmany:<name>|<name>...: those items selected together (1.7.7)
        NSArray *names = [arg componentsSeparatedByString:@"|"]; NSMutableArray *paths = [NSMutableArray array];
        for (DMFinderItem *it in _items) if ([names containsObject:it.name]) [paths addObject:it.path];
        [self dm_setSelection:paths anchor:paths.firstObject];
    }
    else if ([act isEqualToString:@"menu"]) {   // menu:<name>[|<row>/<row>]: that item's menu as a hold opens it (the selection kept when the item is in it): its rows logged, one run
        NSArray *q = [arg componentsSeparatedByString:@"|"]; NSUInteger i = [_items indexOfObjectPassingTest:^BOOL(DMFinderItem *x, NSUInteger n, BOOL *stop) { return [x.name isEqualToString:q[0]]; }];
        UIView *v = _list.hidden ? (UIView *)_grid : (UIView *)_list;
        CGRect r = i == NSNotFound ? CGRectNull : v == _list ? [_list rectForRowAtIndexPath:[NSIndexPath indexPathForRow:i inSection:0]] : [_grid layoutAttributesForItemAtIndexPath:[NSIndexPath indexPathForItem:i inSection:0]].frame;
        if (CGRectIsNull(r)) { DMLog([NSString stringWithFormat:@"[finder] test menu: no item %@", q[0]]); return; }
        if (![self dm_isSelected:_items[i]]) [self dm_setSelection:@[_items[i].path] anchor:_items[i].path];
        UIMenu *m = [self dm_menuIn:v at:CGPointMake(CGRectGetMidX(r), CGRectGetMidY(r)) of:_items[i]];
        __block UIAction *run = nil; NSArray *want = q.count > 1 ? [q[1] componentsSeparatedByString:@"/"] : nil;
        NSString *(^rows)(UIMenu *, NSUInteger); __block __weak NSString *(^weakRows)(UIMenu *, NSUInteger);   // (it walks its submenus: itself, weakly)
        weakRows = rows = ^NSString *(UIMenu *mm, NSUInteger depth) {
            NSMutableArray *t = [NSMutableArray array];
            for (UIMenuElement *e in mm.children) {
                BOOL inl = [e isKindOfClass:[UIMenu class]] && (((UIMenu *)e).options & UIMenuOptionsDisplayInline);
                BOOL on = depth < want.count && [e.title isEqualToString:want[depth]];
                if ([e isKindOfClass:[UIMenu class]]) [t addObject:inl ? weakRows((UIMenu *)e, depth) : [NSString stringWithFormat:@"%@ › [%@]", e.title, on || !want ? weakRows((UIMenu *)e, depth + 1) : @"…"]];
                else { UIAction *a = (UIAction *)e; [t addObject:[NSString stringWithFormat:@"%@%@", a.title, (a.attributes & UIMenuElementAttributesDisabled) ? @" (off)" : @""]]; if (on && depth + 1 == want.count) run = a; }
            }
            return [t componentsJoinedByString:depth || !mm.title.length ? @", " : @" | "];
        };
        NSMutableArray *groups = [NSMutableArray array]; for (UIMenuElement *g in m.children) [groups addObject:[g isKindOfClass:[UIMenu class]] ? rows((UIMenu *)g, 0) : g.title];
        DMLog([NSString stringWithFormat:@"[finder] test menu of %@ (%lu selected): %@", q[0], (unsigned long)[self dm_selectedItems].count, [groups componentsJoinedByString:@" | "]]);
        if (want) { DMLog([NSString stringWithFormat:@"[finder] test menu: %@ %@", q[1], run ? @"run" : @"not found"]); if (run) DMFinderRunAction(run); }
    }
    else if ([act isEqualToString:@"shareops"]) {   // shareops:<name>|<bundle>: Share as the desktop's menu does it (from Finder's operations host: its sheets over everything)
        NSArray *q = [arg componentsSeparatedByString:@"|"];
        for (DMFinderItem *it in _items) if (q.count == 2 && [it.name isEqualToString:q[0]]) { DMFinderShareTo(@[DMFinderItemFor(it.path) ?: it], q[1], DMFinderOps()); return; }
        DMLog(@"[finder] test shareops: want <name>|<bundle> of an item here");
    }
    else if ([act isEqualToString:@"ipainfo"]) {   // ipainfo:<name>: what Share hands over for that item (an app: its .ipa's name and type, FairPlay)
        for (DMFinderItem *it in _items) if ([it.name isEqualToString:arg]) {
            DMLog([NSString stringWithFormat:@"[finder] test ipainfo %@: app %d, hands over \"%@\" (%@), FairPlay %d, Payload/%@", it.name, DMFDIsApp(it), DMFDHandName(it), DMFDUTI(it),
                   DMFDIsApp(it) ? DMFinderIPAEncrypted(DMFinderReal(it.path)) : -2, DMFinderReal(it.path).lastPathComponent]);
            return;
        }
    }
    else if ([act isEqualToString:@"trash"]) [self dm_trashSelected];
    else if ([act isEqualToString:@"putback"]) [self dm_putBackItems:sel];
    else if ([act isEqualToString:@"dup"]) [self dm_duplicateSelected];
    else if ([act isEqualToString:@"copy"]) [self dm_keyCopy:nil];
    else if ([act isEqualToString:@"paste"]) [self dm_keyPaste:nil];
    else if ([act isEqualToString:@"undo"]) [self dm_undo];
    else if ([act isEqualToString:@"newfolder"]) [self newFolder];
    else if ([act isEqualToString:@"newtext"]) [self dm_newTextFile];
    else if ([act isEqualToString:@"rename"]) { if (sel.count) [self dm_renameItem:sel[0] to:arg]; }
    else if ([act isEqualToString:@"move"]) [self dm_moveItems:sel to:arg copy:NO];
    else if ([act isEqualToString:@"copyto"]) [self dm_moveItems:sel to:arg copy:YES];
    else if ([act isEqualToString:@"delete"]) [self dm_deleteItems:sel];
    else if ([act isEqualToString:@"empty"]) [self emptyTrash];
    else if ([act isEqualToString:@"emptybutton"]) {   // (the Trash bar's Empty, as a tap on it: greyed, it does nothing)
        DMLog([NSString stringWithFormat:@"[finder] test Empty button: bar %@, button %@ %@ (Trash holds %lu)", _trashBar.hidden ? @"hidden" : NSStringFromCGRect([_trashBar convertRect:_trashBar.bounds toCoordinateSpace:self.window.screen.coordinateSpace]),
               NSStringFromCGRect([_emptyButton convertRect:_emptyButton.bounds toCoordinateSpace:self.window.screen.coordinateSpace]), _emptyButton.enabled ? @"enabled" : @"greyed", (unsigned long)_trashCount]);
        if (!_trashBar.hidden && _emptyButton.enabled) [_emptyButton sendActionsForControlEvents:UIControlEventTouchUpInside];
    }
    else if ([act isEqualToString:@"hidden"]) [self dm_toggleHidden];
    else if ([act isEqualToString:@"sort"]) {   // sort:<name|kind|added|modified|created|size|none>[-]: that order (1.8.4.2), the first items logged
        if (arg.length) [self dm_setSort:MSBDSortRead(arg.UTF8String)];
        NSArray *first = [[_items valueForKey:@"name"] subarrayWithRange:NSMakeRange(0, MIN((NSUInteger)12, _items.count))];
        DMLog([NSString stringWithFormat:@"[finder] test sort: %s %@, folders on top %d: %@", MSBDSortTitle(_sort.key), _sort.ascending ? @"ascending" : @"descending", gFinderFoldersOnTop, [first componentsJoinedByString:@", "]]);
    }
    else if ([act isEqualToString:@"drives"]) {   // (the drives now, the sidebar's Locations, and the policy for this folder -- names of drives only)
        DMFinderDrivesForget();
        for (NSDictionary *d in DMFinderDrives()) DMLog([NSString stringWithFormat:@"[finder] test drive: %@ at %@ from %@ type %@ fat %@ trash %@", d[@"t"], d[@"p"], d[@"from"], d[@"type"], d[@"fat"], DMFinderDriveTrash(d[@"p"])]);
        NSMutableArray *locs = [NSMutableArray array]; for (NSDictionary *r in _places.lastObject[@"rows"]) [locs addObject:[NSString stringWithFormat:@"%@%@", r[@"t"], r[@"drive"] ? @"(drive)" : @""]];
        DMLog([NSString stringWithFormat:@"[finder] test sidebar Locations: %@; here writable %d", [locs componentsJoinedByString:@", "], [self dm_canWriteHere]]);
    }
    else if ([act isEqualToString:@"sidegeom"]) {   // sidegeom: the rows as laid out -- the sidebar's icon centres and name edges (one column, one edge: 220), the list's too
        double cMin = 1e9, cMax = -1e9, nMin = 1e9, nMax = -1e9; NSInteger rows = 0, drives = 0;
        for (NSInteger sec = 0; sec < (NSInteger)_places.count; sec++) for (NSInteger r = 0; r < [_sidebar numberOfRowsInSection:sec]; r++) {
            DMFinderSideCell *c = (DMFinderSideCell *)[_sidebar cellForRowAtIndexPath:[NSIndexPath indexPathForRow:r inSection:sec]];
            if (![c isKindOfClass:[DMFinderSideCell class]]) continue;   // (a row out of sight has no cell)
            NSDictionary *pl = _places[sec][@"rows"][r];
            CGRect ic = [c.dm_icon convertRect:c.dm_icon.bounds toView:_sidebar], nc = [c.dm_name convertRect:c.dm_name.bounds toView:_sidebar];
            double cx = CGRectGetMidX(ic), nx = CGRectGetMinX(nc);
            cMin = MIN(cMin, cx); cMax = MAX(cMax, cx); nMin = MIN(nMin, nx); nMax = MAX(nMax, nx); rows++;
            NSString *what = [pl[@"drive"] boolValue] ? [NSString stringWithFormat:@"drive %ld", (long)++drives] : pl[@"t"];   // (a connected drive by number, not its name)
            DMLog([NSString stringWithFormat:@"[finder] test sidegeom row %@ (%@ %.1fx%.1f): icon centre %.2f, name x %.2f", what, c.dm_icon.image.isSymbolImage ? @"symbol" : @"picture",
                   ic.size.width, ic.size.height, cx, nx]);
        }
        BOOL ok = rows > 0 && cMax - cMin <= 0.5 && nMax - nMin <= 0.01;
        DMLog([NSString stringWithFormat:@"[finder] test sidegeom sidebar: %ld rows, icon centres %.2f..%.2f (spread %.2f), names %.2f..%.2f (spread %.2f): %@", (long)rows, cMin, cMax, cMax - cMin, nMin, nMax, nMax - nMin, ok ? @"ONE COLUMN" : @"APART"]);
        double lcMin = 1e9, lcMax = -1e9, lnMin = 1e9, lnMax = -1e9; NSInteger lrows = 0;
        for (UITableViewCell *c in _list.visibleCells) {   // (the file list: rows by count only, never a file's name)
            UIView *iv = [c.contentView viewWithTag:10], *nl = [c.contentView viewWithTag:11];
            if (!iv || !nl) continue;
            double cx = CGRectGetMidX([iv convertRect:iv.bounds toView:_list]), nx = CGRectGetMinX([nl convertRect:nl.bounds toView:_list]);
            lcMin = MIN(lcMin, cx); lcMax = MAX(lcMax, cx); lnMin = MIN(lnMin, nx); lnMax = MAX(lnMax, nx); lrows++;
        }
        DMLog([NSString stringWithFormat:@"[finder] test sidegeom list: %ld rows, icon centres %.2f..%.2f, names %.2f..%.2f: %@", (long)lrows, lcMin, lcMax, lnMin, lnMax,
               lrows == 0 ? @"NO ROWS" : (lcMax - lcMin <= 0.5 && lnMax - lnMin <= 0.01 ? @"ONE COLUMN" : @"APART")]);
    }
    else if ([act isEqualToString:@"policy"]) {   // policy:<path>: what the policy says about a path (item may change / folder may be written into / in a Trash)
        DMLog([NSString stringWithFormat:@"[finder] test policy %@: change %d writeinto %d intrash %d owntrash %d zone %d dest %d", arg, DMFinderCanChange(arg), DMFinderCanWriteInto(arg), DMFinderInTrash(arg), DMFinderInOwnTrash(arg), DMFinderItemZone(DMFinderRealItem(arg)), DMFinderDestZone(arg)]);
    }
    else if ([act isEqualToString:@"appfolders"]) {   // (On My iPad's app folders as read now, and this window's items: app folders by name, the user's own by count)
        os_unfair_lock_lock(&gFinderAppFoldersLock); gFinderAppFoldersAt = -100; os_unfair_lock_unlock(&gFinderAppFoldersLock);
        CFTimeInterval t0 = CACurrentMediaTime(); NSArray *all = DMFinderAppFolders(); double ms = (CACurrentMediaTime() - t0) * 1000.0;
        NSMutableArray *a = [NSMutableArray array]; for (NSDictionary *f in all) [a addObject:[NSString stringWithFormat:@"%@ (%@%@)", f[@"t"], f[@"b"], [f[@"e"] boolValue] ? @", empty: not shown" : @""]];
        NSMutableArray *shown = [NSMutableArray array]; NSUInteger own = 0; for (DMFinderItem *it in _all) { if (it.appFolder) [shown addObject:[@"app:" stringByAppendingString:it.display]]; else { own++; [shown addObject:@"(own)"]; } }
        DMLog([NSString stringWithFormat:@"[finder] test app folders (read in %.1f ms): %@; this window (%@, title \"%@\"): %@ (%lu of the user's own)", ms, [a componentsJoinedByString:@"; "], self.path.lastPathComponent, _folderLabel.text, [shown componentsJoinedByString:@", "], (unsigned long)own]);
    }
    else if ([act isEqualToString:@"up"]) [self goUp];
    else if ([act isEqualToString:@"drivescheck"]) DMFinderDrivesCheck(@"test");   // (the check a mount event runs; with /tmp/msb-fdrive-hide the drives look unplugged)
    else if ([act isEqualToString:@"drivenames"]) {   // (1.7.3: where each drive's name comes from -- the label, the mount's source, the folder)
        for (NSDictionary *d in DMFinderDrives()) DMLog([NSString stringWithFormat:@"[finder] test drive name: \"%@\" (label %@, source %@, folder %@)", d[@"t"],
                                                         MSBDDriveVolumeLabel([d[@"p"] fileSystemRepresentation]) ?: @"none", d[@"from"], [d[@"p"] lastPathComponent]]);
    }
    else if ([act isEqualToString:@"ejectstate"]) {   // (1.7.3: can this iPadOS eject, is the helper there, what File > Eject would eject now)
        NSMutableArray *t = [NSMutableArray array]; for (NSDictionary *d in DMDriveEjectTargets(self)) [t addObject:d[@"t"]];
        NSMutableArray *rows = [NSMutableArray array];
        for (NSDictionary *r in _places.lastObject[@"rows"]) if ([r[@"drive"] boolValue]) {
            NSIndexPath *ip = [NSIndexPath indexPathForRow:[_places.lastObject[@"rows"] indexOfObject:r] inSection:_places.count - 1];
            UIView *acc = [_sidebar cellForRowAtIndexPath:ip].accessoryView;
            [rows addObject:[NSString stringWithFormat:@"%@: %@", r[@"t"], !acc ? @"no button" : [acc isKindOfClass:[UIButton class]] ? [NSString stringWithFormat:@"Eject button %@", NSStringFromCGRect([acc convertRect:acc.bounds toCoordinateSpace:self.window.screen.coordinateSpace])] : @"spinner"]];
        }
        DMLog([NSString stringWithFormat:@"[eject] test state: can eject %d, helper running %d, File > Eject \"%@\" for %@; sidebar %@", DMDriveCanEject(), MSBDEjectHelperRunning(),
               DMDriveEjectTitle(DMDriveEjectTargets(self)), t.count ? [t componentsJoinedByString:@", "] : @"nothing", rows.count ? [rows componentsJoinedByString:@"; "] : @"no drives"]);
    }
    else if ([act isEqualToString:@"eject"]) DMDriveEjectFromWindow(self);   // (1.7.3: File > Eject / Command-E on this window)
    else if ([act isEqualToString:@"sideeject"] || [act isEqualToString:@"sidemenu"]) {   // sideeject:<drive name> / sidemenu:<drive name>: its row's Eject button / its menu
        NSArray *rows = _places.lastObject[@"rows"]; NSUInteger i = [rows indexOfObjectPassingTest:^BOOL(NSDictionary *r, NSUInteger n, BOOL *stop) { return [r[@"drive"] boolValue] && [r[@"t"] isEqualToString:arg]; }];
        UITableViewCell *c = i == NSNotFound ? nil : [_sidebar cellForRowAtIndexPath:[NSIndexPath indexPathForRow:i inSection:_places.count - 1]];
        if (!c) DMLog([NSString stringWithFormat:@"[eject] test %@: no sidebar row for the drive \"%@\"", act, arg]);
        else if ([act isEqualToString:@"sidemenu"]) [self dm_sideMenuForDrive:rows[i][@"p"] at:[c convertPoint:CGPointMake(CGRectGetMidX(c.bounds), CGRectGetMidY(c.bounds)) toCoordinateSpace:self.window.screen.coordinateSpace]];
        else if ([c.accessoryView isKindOfClass:[UIButton class]]) { DMLog([NSString stringWithFormat:@"[eject] test: the sidebar's Eject button of \"%@\" pressed", arg]); [(UIButton *)c.accessoryView sendActionsForControlEvents:UIControlEventTouchUpInside]; }
        else DMLog([NSString stringWithFormat:@"[eject] test: \"%@\" has %@", arg, c.accessoryView ? @"a spinner (being ejected)" : @"no Eject button"]);
    }
    else if ([act isEqualToString:@"origin"]) { if (sel.count) DMLog([NSString stringWithFormat:@"[finder] test origin of %@: %@", [sel[0] lastPathComponent], DMFinderOrigin(sel[0]) ?: @"-"]); }
    else if ([act isEqualToString:@"closeothers"]) { for (DMNativeWindow *w in [gNativeWindows copy]) if (w != self) [w close]; }
    else if ([act isEqualToString:@"frame"]) { NSArray *n = [arg componentsSeparatedByString:@","]; if (n.count == 4) { self.layoutName = nil; self.restoreFrame = CGRectNull; self.frame = DMNativeClamp(CGRectMake([n[0] doubleValue], [n[1] doubleValue], [n[2] doubleValue], [n[3] doubleValue]), self.minSize); } }
    else if ([act isEqualToString:@"sheetok"] || [act isEqualToString:@"sheetcancel"]) {
        for (UIView *v in self.subviews) if ([v isKindOfClass:[DMNativeSheet class]]) {
            DMNativeSheet *sh = (DMNativeSheet *)v;
            UILabel *t = nil; for (UIView *x in sh.panel.subviews) for (UIView *y in x.subviews) if ([y isKindOfClass:[UILabel class]] && !t) t = (UILabel *)y;
            DMLog([NSString stringWithFormat:@"[finder] test: sheet \"%@\" -> %@", t.text, act]);
            if ([act isEqualToString:@"sheetok"]) [sh dm_ok]; else [sh dm_cancel];
        }
    }
    else if ([act isEqualToString:@"press"] || [act isEqualToString:@"say"]) {   // press:<title>: that button in the front sheet of any window of ours (none given: the sheet's words); say:<text>: into its field
        DMNativeSheet *sh = nil; for (DMNativeWindow *nw in gNativeWindows) for (UIView *v in nw.subviews) if ([v isKindOfClass:[DMNativeSheet class]] && !nw.hidden) sh = (DMNativeSheet *)v;
        NSMutableArray *words = [NSMutableArray array], *q = sh.panel ? [NSMutableArray arrayWithObject:sh.panel] : nil; UIButton *hit = nil;
        while (q.count) { UIView *v = q[0]; [q removeObjectAtIndex:0]; [q addObjectsFromArray:v.subviews];
            if ([v isKindOfClass:[UIButton class]]) { NSString *t = [[(UIButton *)v currentTitle] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet] ?: @""; [words addObject:[NSString stringWithFormat:@"[%@]", t]]; if ([t isEqualToString:arg]) hit = (UIButton *)v; }
            else if ([v isKindOfClass:[UILabel class]] && ![v.superview isKindOfClass:[UIButton class]] && [(UILabel *)v text].length) [words addObject:[(UILabel *)v text]]; }
        if ([act isEqualToString:@"say"]) { sh.field.text = arg; [sh.field sendActionsForControlEvents:UIControlEventEditingChanged]; }
        DMLog([NSString stringWithFormat:@"[finder] test: sheet %@: %@ -> %@", sh ? @"shown" : @"none", [words componentsJoinedByString:@" / "], [act isEqualToString:@"say"] ? @"typed" : hit ? @"pressed" : arg.length ? @"no such button" : @"read"]);
        [hit sendActionsForControlEvents:UIControlEventTouchUpInside];
    }
    else if ([act isEqualToString:@"state"]) {   // (every Finder window's state, front last, for the test log -- names only in the test folders)
        for (DMNativeWindow *nw in gNativeWindows) if ([nw isKindOfClass:[DMFinderWindow class]]) { DMFinderWindow *w = (DMFinderWindow *)nw;
            UILabel *t = nil; for (UIView *v in w.subviews) if ([v isKindOfClass:[DMNativeSheet class]]) for (UIView *x in ((DMNativeSheet *)v).panel.subviews) for (UIView *y in x.subviews) if ([y isKindOfClass:[UILabel class]] && !t) t = (UILabel *)y;
            DMLog([NSString stringWithFormat:@"[finder] test state%@: %@ items %lu read-only %d selected %@ undo '%@' sheet '%@' status '%@' active %d frame %@%@", w == self ? @" (front)" : @"", w.path.lastPathComponent, (unsigned long)w->_items.count, ![w dm_canWriteHere], w->_selected.lastPathComponent ?: @"-", [w dm_canUndo] ? [w dm_undoTitle] : @"-", [w hasSheet] ? t.text : @"-", w->_status.text, w == gNativeActive, NSStringFromCGRect(w.frame),
                   w->_trashBar.hidden ? @"" : [NSString stringWithFormat:@" trash bar: Empty %@ (%lu)", w->_emptyButton.enabled ? @"enabled" : @"greyed", (unsigned long)w->_trashCount]]); }
    }
}
#endif
- (void)dm_dump {
    DMLog([NSString stringWithFormat:@"[finder] dump: %@ -- icons %d, items %lu (%@), selected %@, search '%@' typing %d, undo %lu, sheet %d, frame %@",
           self.path, _icons, (unsigned long)_items.count, [[_items valueForKey:@"name"] componentsJoinedByString:@", "].length > 300 ? @"..." : [[_items valueForKey:@"name"] componentsJoinedByString:@", "],
           _selected.lastPathComponent ?: @"-", _search.text, [self dm_typingInSearch], (unsigned long)gFinderUndo.count, [self hasSheet], NSStringFromCGRect(self.frame)]);
}
- (void)open:(DMFinderItem *)it {
    if (it.cloud) { [self dm_download:it]; return; }
    if (it.app) { NSString *bid = [NSDictionary dictionaryWithContentsOfFile:[it.app stringByAppendingPathComponent:@"Info.plist"]][@"CFBundleIdentifier"]; if (bid) { DMOpenApp(bid); return; } }
    if (it.dir && ![it.name hasSuffix:@".app"]) { [self go:it.path]; return; }
    if ([it.name hasSuffix:@".app"]) {   // an app: open it
        NSString *bid = [NSDictionary dictionaryWithContentsOfFile:[it.path stringByAppendingPathComponent:@"Info.plist"]][@"CFBundleIdentifier"];
        if (bid) { DMOpenApp(bid); return; }
    }
    if (!it.dir && DMFinderInstallOpen(it.path, self)) return;   // (an .ipa: installed, 1.9.4)
    if (!it.dir && DMFinderArchiveTap(it.alias ? DMFinderReal(it.path) ?: it.path : it.path, self)) return;   // (a zip, rar, 7z, tar...: unpacked beside itself; of an alias: its original, there, and only if that is an archive by its own name)
    if (!it.dir && !it.cloud && DMTextWindowOpen(it.path, ^{ [self quickLook:it]; })) return;   // (plain text: TextEdit's window; anything else Quick Look)
    [self quickLook:it];
}
// An iCloud file that is not downloaded: iCloud is asked to download it (the folder watch shows it when it is there).
- (void)dm_download:(DMFinderItem *)it {
    NSError *e = nil;
    BOOL ok = [[NSFileManager defaultManager] startDownloadingUbiquitousItemAtURL:[NSURL fileURLWithPath:it.path] error:&e];
    DMLog([NSString stringWithFormat:@"[finder] iCloud download of a file: %@", ok ? @"started" : e.localizedDescription]);
    if (ok) { DMFinderNoteICloudDownload(it.path); _status.text = [NSString stringWithFormat:@"Downloading “%@” from iCloud…", it.name]; return; }
    [self sheetTitle:[NSString stringWithFormat:@"“%@” is in iCloud", it.name] message:@"It isn't downloaded to this iPad yet, and Finder can't download it. Open it once in the Files app to download it." field:nil action:nil destructive:NO then:^(NSString *t) {}];
}
- (void)quickLook:(DMFinderItem *)it { if (it.cloud) { [self dm_download:it]; return; } DMQuickLookOpenFrom(it.path, self); }
- (void)alertTitle:(NSString *)t message:(NSString *)m field:(NSString *)fieldText action:(NSString *)a destructive:(BOOL)d then:(void (^)(NSString *text))then {
    [self sheetTitle:t message:m field:fieldText action:a destructive:d then:then];   // (a sheet in the window, not a UIKit alert: see NativeWindow.h)
}
- (void)fileWork:(NSString *)what work:(NSError *(^)(void))work {
    __weak DMFinderWindow *ws = self;
    dispatch_async(DMFinderFileQueue(), ^{
        NSError *e = nil;
        @try { e = work(); } @catch (NSException *x) { e = [NSError errorWithDomain:@"Finder" code:1 userInfo:@{NSLocalizedDescriptionKey: x.reason ?: @"?"}]; }
        dispatch_async(dispatch_get_main_queue(), ^{ DMFinderWindow *s = ws; if (e) [s ?: DMFinderOps() fail:e what:what]; [s refresh]; });
    });
}
- (void)fail:(NSError *)e what:(NSString *)what {
    if (!e) return;
    NSString *title = [e.userInfo[@"title"] isKindOfClass:[NSString class]] ? e.userInfo[@"title"] : [NSString stringWithFormat:@"%@ didn't work", what];
    DMTaskSays(self, ^{ [self alertTitle:title message:e.localizedDescription field:nil action:nil destructive:NO then:^(NSString *t) {}]; });
}
// The protected-path policy, before an operation (verb: trash, move, copy, rename, duplicate, newfolder): outside the user's own places a sheet
// says no and nothing happens (no sheet can override it); an item into itself or an iCloud file not downloaded is refused too; iCloud Drive's
// Trash is asked about (it removes the item from iCloud Drive on every device); otherwise `go` runs at once.
- (void)dm_guard:(NSString *)verb paths:(NSArray<NSString *> *)paths into:(NSString *)dir then:(void (^)(void))go {
    DM_FEATURE_MARK("finder-file-safety");
    BOOL itemsMatter = [@[@"trash", @"move", @"rename"] containsObject:verb], destMatters = [@[@"move", @"copy", @"duplicate", @"newfolder", @"newfile"] containsObject:verb];
    NSString *verbPast = @{@"trash": @"moved to the Trash", @"move": @"moved", @"copy": @"copied", @"rename": @"renamed", @"duplicate": @"duplicated", @"newfolder": @"made", @"newfile": @"made"}[verb] ?: verb;
    NSString *own = @"Finder only changes your own files: On My iPad, Documents, iCloud Drive and each app's Documents folder. You can still copy from here into them.";
    BOOL icloudTrash = NO;
    NSDictionary *ways = DMFinderWaysOf(paths, dir); void (^asked)(void) = go; go = ^{ DMFinderClicked(ways, asked); };   // (noted first, then judged)
    for (NSString *p in paths) {
        if (!DMFinderTaken(p)) {
            NSString *stub = [p.stringByDeletingLastPathComponent stringByAppendingPathComponent:[NSString stringWithFormat:@".%@.icloud", p.lastPathComponent]];
            NSString *why = DMFinderTaken(stub) ? @"It is in iCloud and not downloaded to this iPad yet. Open it first to download it." : @"It is no longer there.";
            [self sheetTitle:[NSString stringWithFormat:@"“%@” can't be %@", p.lastPathComponent, verbPast] message:why field:nil action:nil destructive:NO then:^(NSString *t) {}];
            return;
        }
        if (dir && [@[@"move", @"copy"] containsObject:verb] && DMFinderIntoItself(p, dir)) {
            [self sheetTitle:[NSString stringWithFormat:@"“%@” can't be %@ into itself", p.lastPathComponent, verbPast] message:nil field:nil action:nil destructive:NO then:^(NSString *t) {}];
            return;
        }
        if (itemsMatter && !DMFinderCanChange(p)) {
            DMLog([NSString stringWithFormat:@"[finder] policy: %@ refused (outside the user's places)", verb]);
            NSDictionary *appFolder = DMFinderAppFolderAt(p);   // (an app's folder in On My iPad: named as it shows, and said why -- it is the app's, as in the Files app)
            if (appFolder) [self sheetTitle:[NSString stringWithFormat:@"“%@” can't be %@", appFolder[@"t"], verbPast] message:@"It is the app's own folder. What is in it can be changed." field:nil action:nil destructive:NO then:^(NSString *t) {}];
            else [self sheetTitle:[NSString stringWithFormat:@"“%@” can't be %@", p.lastPathComponent, verbPast] message:own field:nil action:nil destructive:NO then:^(NSString *t) {}];
            return;
        }
        if ([verb isEqualToString:@"trash"] && DMFinderInICloud(p)) icloudTrash = YES;
    }
    if (destMatters && !DMFinderCanWriteInto(dir)) {
        DMLog([NSString stringWithFormat:@"[finder] policy: %@ refused (the folder is outside the user's places)", verb]);
        NSString *title = [verb isEqualToString:@"newfolder"] ? [NSString stringWithFormat:@"A folder can't be made in “%@”", dir.lastPathComponent]
                        : [verb isEqualToString:@"newfile"] ? [NSString stringWithFormat:@"A file can't be made in “%@”", dir.lastPathComponent]
                        : [NSString stringWithFormat:@"%@ can't be %@ into “%@”", paths.count == 1 ? [NSString stringWithFormat:@"“%@”", [paths.firstObject lastPathComponent]] : @"Items", verbPast, dir.lastPathComponent];
        [self sheetTitle:title message:DMFinderInOwnTrash(dir) ? @"Only Move to Trash puts items into the Trash." : own field:nil action:nil destructive:NO then:^(NSString *t) {}];
        return;
    }
    if (icloudTrash) {
        if (![[NSFileManager defaultManager] fileExistsAtPath:DMFinderICloudTrash()]) {
            [self sheetTitle:[NSString stringWithFormat:@"%@ can't be moved to the Trash here", DMFinderNames(paths)] message:@"iCloud Drive's Trash isn't on this iPad. Use the Files app to delete iCloud Drive items." field:nil action:nil destructive:NO then:^(NSString *t) {}];
            return;
        }
        [self sheetTitle:[NSString stringWithFormat:@"Move %@ to the iCloud Drive Trash?", DMFinderNames(paths)] message:@"It is removed from iCloud Drive on all your devices. Undo (Command-Z) or Put Back brings it back."
                   field:nil action:@"Move to Trash" destructive:YES then:^(NSString *t) { go(); }];
        return;
    }
    go();
}
// Can this window change its folder / its selected items (menus grey out what can't be done here, as on a Mac for a read-only place)?
- (BOOL)dm_canWriteHere { return DMFinderCanWriteInto(self.path); }
- (BOOL)dm_canChangeSelection { NSArray *p = [self dm_selectedPaths]; if (!p.count) return NO; for (NSString *x in p) if (!DMFinderCanChange(x)) return NO; return YES; }
// The engine of the operations: kind move / copy / paste / duplicate / trash / putback on the file queue, then Undo, the windows showing the
// changed folders read them again, and this window selects what was made.
- (void)dm_run:(NSString *)kind what:(NSString *)what paths:(NSArray<NSString *> *)paths into:(NSString *)dir undoable:(BOOL)undoable { [self dm_run:kind what:what paths:paths into:dir undoable:undoable replace:nil]; }
// (replace: the items that take the place of the one with their name in dir -- that one goes to the Trash first and comes back if they can't come)
- (void)dm_run:(NSString *)kind what:(NSString *)what paths:(NSArray<NSString *> *)paths into:(NSString *)dir undoable:(BOOL)undoable replace:(NSSet<NSString *> *)replace {
    DM_FEATURE_MARK("finder-file-ops");
    __weak DMFinderWindow *ws = self;
    NSMutableDictionary<NSString *, NSString *> *deskPlaces = [NSMutableDictionary dictionary];   // (Move to Trash: where each item was on the desktop)
    if ([kind isEqualToString:@"trash"] && gFinderDesktopPlaceFor) for (NSString *src in paths) { NSString *pl = gFinderDesktopPlaceFor(src); if (pl) deskPlaces[src] = pl; }
    DMTask *task = DMFinderTaskFor(kind, paths, dir);
    if (undoable) DMFinderNewWork();
    DMFinderJob(paths, dir, ^{
        NSMutableArray *pairs = [NSMutableArray array]; NSMutableSet *touched = [NSMutableSet set]; NSError *first = nil;
        NSDictionary<NSString *, NSNumber *> *sizes = DMFinderTaskSizes(task, kind, paths, dir);   // (what goes to another volume, in bytes)
        gFinderMeter = (DMFinderMeter){ &task->stop, &task->done, 0 }; NSUInteger at = 0;
        NSMutableArray<NSString *> *notes = [NSMutableArray array];   // (sticky notes to put back as notes, after the loop)
        NSMutableSet<NSString *> *ours = [NSMutableSet set];   // (Replace: the files this job has put there)
        NSMutableArray<NSString *> *left = [NSMutableArray array];   // (Replace: what became of those that could not go back)
        NSFileManager *fm = [NSFileManager defaultManager];
        for (NSString *src in paths) @autoreleasepool {   // (each item's folders are held open while it goes: let go before the next, or a thousand files want more than iPadOS allows)
            if (at) { if (task.counts) atomic_store(&task->done, (unsigned long long)at); else { gFinderMeter.base += sizes[paths[at - 1]].unsignedLongLongValue; atomic_store(&task->done, gFinderMeter.base); } }
            at++;
            if (atomic_load(&task->stop)) break;   // (its x: what is done stays done, as on a Mac)
            NSString *dst = nil, *name = src.lastPathComponent, *old = nil; BOOL copy = NO; NSError *e = nil;
            NSString *waTarget = nil, *waName = nil;
            if (([kind isEqualToString:@"copy"] || [kind isEqualToString:@"paste"]) && MSBDWebAppAliasFor(src, &waTarget, &waName)) {
                // (1.9.0 WA5: a web app copied out -- Applications onto the desktop -- is an alias of it, named as the app: the bundle is rebuilt at
                //  each upgrade and its engine shared, a copy would be stale. Delete Web App removes the desktop's aliases, common/WebAppRecord.h)
                dst = DMFinderFreeName(dir, waName, @"");
                DMFinderSpot *spot = DMFinderSpotOf(dst, DM_INTO, gFinderWays, &e);
                if (!spot || DMFinderMakeLink(waTarget.fileSystemRepresentation, spot) != 0) e = DMFinderError([NSString stringWithFormat:@"“%@” can't be put there.", waName.stringByDeletingPathExtension]);
                else { [pairs addObject:@[DMFinderNorm(src), DMFinderNorm(dst)]]; [touched addObject:dir]; DMLog(@"[finder] a web app put there as its alias"); }
                if (e && !first) first = e;
                continue;
            }
            if ([kind isEqualToString:@"move"]) dst = DMFinderFreeName(dir, name, @"");
            else if ([kind isEqualToString:@"copy"] || [kind isEqualToString:@"paste"]) {
                BOOL sameFolder = [DMFinderReal(src.stringByDeletingLastPathComponent) isEqualToString:DMFinderReal(dir)];
                dst = DMFinderFreeName(dir, name, sameFolder || [kind isEqualToString:@"paste"] ? @"copy" : @""); copy = YES;
            } else if ([kind isEqualToString:@"duplicate"]) { dst = DMFinderFreeName(src.stringByDeletingLastPathComponent, name, @"copy"); copy = YES; }
            else if ([kind isEqualToString:@"trash"]) {
                NSString *t = DMFinderTrashFor(src);
                e = DMFinderPrepareTrash(t);
                if (!e) dst = DMFinderFreeName(t, name, @"");
            } else if ([kind isEqualToString:@"putback"]) {
                NSString *origin = DMFinderOrigin(src);
                if (!DMFinderCanChange(src)) e = DMFinderError([NSString stringWithFormat:@"“%@” can't be moved: it is outside your own files.", name]);   // (reached through an alias in the Trash)
                else if ([origin isEqualToString:MSBD_NOTE_TRASH_ORIGIN]) { [notes addObject:src]; continue; }   // (a sticky note: a note again, DesktopNotes.h)
                else if (!origin.length) e = DMFinderError([NSString stringWithFormat:@"Where “%@” came from isn't known.", name]);
                else if (![fm fileExistsAtPath:origin.stringByDeletingLastPathComponent]) e = DMFinderError([NSString stringWithFormat:@"The folder “%@” it came from is no longer there.", origin.stringByDeletingLastPathComponent.lastPathComponent]);
                else dst = DMFinderFreeName(origin.stringByDeletingLastPathComponent, origin.lastPathComponent, @"");
            }
            if (!e && dst && [kind isEqualToString:@"putback"] && !DMFinderCanWriteInto(dst.stringByDeletingLastPathComponent))   // (the origin is only a note on the item: it never leads outside the user's places)
                e = DMFinderError([NSString stringWithFormat:@"“%@” can't be put back there: that place is outside your own files.", name]);
            NSString *place = [replace containsObject:src] && !e && dst ? [dir stringByAppendingPathComponent:name] : nil;
            if (place && [ours containsObject:DMFinderFileKey(place) ?: @""]) place = nil;   // (never one this very job put there: two items of one name from two folders are both kept, also where a drive takes Note and note for one)
            if (place && DMFinderTaken(place) && DMFinderCanChange(place)) {   // (Replace: where the one it replaces will go)
                NSString *t = DMFinderTrashFor(place);
                e = DMFinderPrepareTrash(t);
                if (!e) { old = DMFinderFreeName(t, name, @""); dst = place; }
            }
            // (a move to another volume -- the iPad and a drive -- is a copy and a delete: it needs the room and the size rules of a copy)
            BOOL otherVolume = NO; NSString *which = nil;
            if (!e && dst && !copy && [@[@"move", @"putback"] containsObject:kind]) {
                otherVolume = DMFinderOtherVolume(src, dst.stringByDeletingLastPathComponent);
            }
            if (!e && dst && (copy || otherVolume)) e = DMFinderFits(src, dst, copy, sizes[src]);
            if (e) old = nil;   // (nothing was moved away yet)
            if (!e && old) { e = DMFinderTransfer(place, old, NO, NO); if (e) old = nil; else { DMFinderSetOrigin(old, DMFinderNorm(place)); which = DMFinderFileKey(old); } }
            if (!e && dst) e = DMFinderDriveGoneError(DMFinderTransferTracked(src, dst, copy, otherVolume), @[src, dst]);
            NSError *stays = e && old ? DMFinderReplacedBack(old, which, place, touched) : nil;
            if (stays) [left addObject:stays.localizedDescription];
            if (DMFinderWasStopped(e)) {
                [touched addObject:dst.stringByDeletingLastPathComponent];
                break;
            }
            if (!e && dst) {
                if ((copy || otherVolume) && DMFinderDriveRoot(DMFinderReal(dst.stringByDeletingLastPathComponent)) != nil) {
                    int sfd = open(dst.fileSystemRepresentation, O_RDONLY | O_NOFOLLOW | O_NONBLOCK);
                    if (sfd >= 0) { fsync(sfd); close(sfd); }
                }
                if ([kind isEqualToString:@"trash"]) { DMFinderSetOrigin(dst, DMFinderNorm(src)); DMFinderSetDesktopPlace(dst, deskPlaces[src]); }
                if ([kind isEqualToString:@"putback"]) DMFinderSetOrigin(dst, nil);
                [pairs addObject:old ? @[DMFinderNorm(src), DMFinderNorm(dst), DMFinderNorm(old)] : @[DMFinderNorm(src), DMFinderNorm(dst)]];
                if (old) [touched addObject:old.stringByDeletingLastPathComponent];
                if (replace.count) [ours addObject:DMFinderFileKey(dst) ?: @"-"];
                [touched addObject:src.stringByDeletingLastPathComponent]; [touched addObject:dst.stringByDeletingLastPathComponent];
            }
            if (e && !first) first = e;
        }
        gFinderMeter = (DMFinderMeter){ 0 };
        first = DMFinderWithStays(first, left);
        dispatch_async(dispatch_get_main_queue(), ^{
            DMTaskEnd(task);
            DMFinderWindow *s = ws;
            DMLog([NSString stringWithFormat:@"[finder] %@: %lu of %lu done%@", kind, (unsigned long)pairs.count, (unsigned long)paths.count, first ? [@", error: " stringByAppendingString:first.localizedDescription] : @""]);
            if (undoable) DMFinderPushWork(kind, what, pairs);
            if ([kind isEqualToString:@"move"]) DMFinderClipboardFollow(pairs);
            if (![kind isEqualToString:@"trash"]) DMFinderSelectMade(s, DMFinderSide(pairs, 1));
            DMFinderRefreshFolders(touched);
            if (first) [DMFinderTell(s) fail:first what:what];   // (its window may be closed by now)
            for (NSString *p in notes) DMStickyPutBack(p, ^(NSError *e) { if (e) [DMFinderTell(ws) fail:e what:what]; });
        });
    });
}
- (void)dm_moveItems:(NSArray<NSString *> *)paths to:(NSString *)dir copy:(BOOL)copy {
    NSMutableArray *todo = [NSMutableArray array];
    NSString *rd = DMFinderReal(dir);
    for (NSString *p in paths) if (copy || ![DMFinderReal(p.stringByDeletingLastPathComponent) isEqualToString:rd]) [todo addObject:p];   // (a move where it already is: nothing)
    if (!todo.count || !dir.length) return;
    if (!copy && [DMFinderReal(dir) isEqualToString:kFinderTrash]) { [self dm_trashItems:todo]; return; }   // (onto the Trash: Move to Trash, with Put Back)
    __weak DMFinderWindow *ws = self;
    [self dm_guard:copy ? @"copy" : @"move" paths:todo into:dir then:^{ [DMFinderOr(ws) dm_askTaken:todo into:dir copy:copy then:^(NSSet *replace) { [DMFinderOr(ws) dm_run:copy ? @"copy" : @"move" what:copy ? @"Copy" : @"Move" paths:todo into:dir undoable:YES replace:replace]; }]; }];
}
- (void)dm_trashItems:(NSArray<NSString *> *)paths {
    if (!paths.count) return;
    NSMutableArray *inTrash = [NSMutableArray array], *todo = [NSMutableArray array];
    for (NSString *p in paths) [DMFinderInOwnTrash(p) ? inTrash : todo addObject:p];
    if (inTrash.count) { [self dm_deleteItems:inTrash]; return; }   // (already in the Trash: Delete Immediately, asked first)
    __weak DMFinderWindow *ws = self;
    [self dm_guard:@"trash" paths:todo into:nil then:^{ [ws dm_run:@"trash" what:@"Move to Trash" paths:todo into:nil undoable:YES]; }];
}
- (void)dm_duplicateItems:(NSArray<NSString *> *)paths {
    if (!paths.count) return;
    __weak DMFinderWindow *ws = self;
    [self dm_guard:@"duplicate" paths:paths into:[paths.firstObject stringByDeletingLastPathComponent] then:^{ [ws dm_run:@"duplicate" what:@"Duplicate" paths:paths into:nil undoable:YES]; }];
}
- (void)dm_putBackItems:(NSArray<NSString *> *)paths {
    NSMutableArray *todo = [NSMutableArray array];
    for (NSString *p in paths) if (DMFinderInTrash(p)) [todo addObject:p];
    if (todo.count) [self dm_run:@"putback" what:@"Put Back" paths:todo into:nil undoable:YES];
}
- (void)dm_deleteItems:(NSArray<NSString *> *)paths {
    if (!paths.count) return;
    for (NSString *p in paths) if (!DMFinderInOwnTrash(p)) {   // (Delete Immediately exists only in Finder's own Trash)
        [self sheetTitle:[NSString stringWithFormat:@"“%@” can't be deleted here", p.lastPathComponent] message:@"Finder deletes items only from its own Trash. Items in iCloud Drive's Trash can be deleted in the Files app." field:nil action:nil destructive:NO then:^(NSString *t) {}];
        return;
    }
    __weak DMFinderWindow *ws = self;
    [self alertTitle:[NSString stringWithFormat:@"Delete %@ immediately?", DMFinderNames(paths)] message:@"You can't undo this action." field:nil action:@"Delete" destructive:YES then:^(NSString *t) {
        DMFinderWindow *s = ws; if (!s) return;   // (nobody would do it, and its row would stand there for ever)
        DMTask *task = DMFinderTaskFor(@"delete", paths, nil);
        [s fileWork:@"Delete" work:^NSError *{
            NSError *first = nil;
            DMFinderTaskCount(task, paths.count);
            for (NSString *p in paths) @autoreleasepool { if (atomic_load(&task->stop)) break; NSError *e = DMFinderRemove(p); if (e && !first) first = e; atomic_fetch_add(&task->done, 1); }
            dispatch_async(dispatch_get_main_queue(), ^{ DMTaskEnd(task); });
            return first;
        }];
    }];
}
- (void)dm_renameItem:(NSString *)path to:(NSString *)name {
    if (!name.length || [name isEqualToString:path.lastPathComponent] || [name isEqualToString:@"."] || [name isEqualToString:@".."]) return;
    if ([name containsString:@"/"]) {   // (a name, never a path: it was ignored without a word and the old name came back)
        [self sheetTitle:[NSString stringWithFormat:@"The name “%@” can't be used", name] message:@"A name can't contain “/”. Please choose another name." field:nil action:nil destructive:NO then:^(NSString *t) {}];
        return;
    }
    if ([name hasPrefix:@"."] && ![path.lastPathComponent hasPrefix:@"."]) {   // (a leading dot hides the item: it seemed gone. A Mac refuses it too)
        [self sheetTitle:@"You can't use a name that begins with a dot “.”" message:@"These names are reserved for the system. Please choose another name." field:nil action:nil destructive:NO then:^(NSString *t) {}];
        return;
    }
    NSString *dst = [path.stringByDeletingLastPathComponent stringByAppendingPathComponent:name];
    __weak DMFinderWindow *ws = self;
    [self dm_guard:@"rename" paths:@[path] into:nil then:^{
        if (DMFinderTaken(dst) && !DMFinderSameItem(path, dst)) {
            [DMFinderTell(ws) sheetTitle:[NSString stringWithFormat:@"The name “%@” is already taken", name] message:@"Please choose a different name." field:nil action:nil destructive:NO then:^(NSString *t) {}];
            return;
        }
        DMFinderNewWork();
        DMFinderJob(@[path], nil, ^{
            NSError *e = DMFinderDriveGoneError(DMFinderTransfer(path, dst, NO, NO), @[path]);
            dispatch_async(dispatch_get_main_queue(), ^{
                DMFinderWindow *s = ws;
                if (e) { [DMFinderTell(s) fail:e what:@"Rename"]; return; }
                DMFinderPushWork(@"rename", @"Rename", @[@[DMFinderNorm(path), DMFinderNorm(dst)]]);
                if ([s dm_selectedItem] && [[s dm_selectedItem].path isEqualToString:DMFinderNorm(path)]) [s dm_selectPathsWhenListed:@[DMFinderNorm(dst)]];
                DMFinderRefreshFolders([NSSet setWithObject:path.stringByDeletingLastPathComponent]);
            });
        });
    }];
}
- (void)dm_pasteInto:(NSString *)dir {
    NSArray *srcs = [gFinderClipboard copy];
    if (!srcs.count || !dir.length) return;
    __weak DMFinderWindow *ws = self;
    [self dm_guard:@"copy" paths:srcs into:dir then:^{ [DMFinderOr(ws) dm_askTaken:srcs into:dir copy:YES then:^(NSSet *replace) { [DMFinderOr(ws) dm_run:@"paste" what:@"Paste" paths:srcs into:dir undoable:YES replace:replace]; }]; }];
}
- (BOOL)dm_canUndo { return gFinderUndo.count > 0; }
- (NSString *)dm_undoTitle { NSString *w = gFinderUndo.lastObject[@"what"]; return w ? [@"Undo " stringByAppendingString:w] : @"Undo"; }
- (void)dm_undo {
    __weak DMFinderWindow *ws = self;
    if (!DMFinderUndoTurn(^{ [DMFinderOr(ws) dm_undo]; })) return;
    NSDictionary *u = gFinderUndo.lastObject;
    if (!u) { DMFinderUndoOver(); return; }
    [gFinderUndo removeLastObject];
    DM_FEATURE_MARK("finder-undo");
    NSString *kind = u[@"kind"]; NSArray *pairs = u[@"pairs"];
    if ([kind isEqualToString:@"notetrash"]) { DMStickyUndoTrash(pairs, self); DMFinderUndoOver(); return; }   // (a sticky note's Move to Trash: put back as a note, DesktopNotes.h)
    if ([kind isEqualToString:@"renames"]) { NSMutableArray *round = [NSMutableArray array]; for (NSArray *p in pairs) [round addObject:@[p[1], p[0]]]; [self dm_renamePairs:round as:1]; return; }   // (Rename N Items, FinderEdit.h; it says when it is over)
    unsigned long epoch = gFinderUndoEpoch;
    DMFinderJob([[DMFinderSide(pairs, 0) arrayByAddingObjectsFromArray:DMFinderSide(pairs, 1)] arrayByAddingObjectsFromArray:DMFinderSide([pairs filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"@count > 2"]], 2)], nil, ^{
        NSMutableSet *touched = [NSMutableSet set]; NSMutableArray *made = [NSMutableArray array], *redo = [NSMutableArray array]; NSMutableArray<NSString *> *left = [NSMutableArray array]; NSError *first = nil; NSUInteger n = 0;
        for (NSArray *pr in [pairs reverseObjectEnumerator]) @autoreleasepool {
            NSString *src = pr[0], *dst = pr[1]; NSError *e = nil; BOOL back = DMFinderGoesBack(kind, src);
            if (!DMFinderTaken(dst)) continue;   // (gone since: nothing to undo for it)
            // (what Undo moves is held to the same rule as every other move: a folder on its way that became an alias since can't lead it outside)
            if (!DMFinderCanChange(dst)) { if (!first) first = DMFinderError([NSString stringWithFormat:@"“%@” is outside your own files now.", dst.lastPathComponent]); continue; }
            NSString *to = nil, *which = pr.count > 2 ? DMFinderFileKey(pr[2]) : nil;   // (looked at before the new one gets there)
            if (back) {   // (it goes back where it was)
                if (![[NSFileManager defaultManager] fileExistsAtPath:src.stringByDeletingLastPathComponent]) { if (!first) first = DMFinderError([NSString stringWithFormat:@"The folder “%@” is no longer there.", src.stringByDeletingLastPathComponent.lastPathComponent]); continue; }
                if (!DMFinderCanWriteInto(src.stringByDeletingLastPathComponent) && !DMFinderInTrash(src)) { if (!first) first = DMFinderError(@"That place is outside your own files."); continue; }
                to = DMFinderTaken(src) && !DMFinderSameItem(dst, src) ? DMFinderFreeName(src.stringByDeletingLastPathComponent, src.lastPathComponent, @"") : src;
            } else {      // (what the operation made goes to the Trash)
                NSString *t = DMFinderTrashFor(dst);
                NSError *te = DMFinderPrepareTrash(t);
                if (te) { if (!first) first = te; continue; }
                to = DMFinderFreeName(t, dst.lastPathComponent, @"");
            }
            if (back && DMFinderOtherVolume(dst, to.stringByDeletingLastPathComponent)) e = DMFinderFits(dst, to, NO, nil);
            if (!e) e = DMFinderDriveGoneError(DMFinderTransfer(dst, to, NO, back && DMFinderOtherVolume(dst, to.stringByDeletingLastPathComponent)), @[dst, to]);
            if (e) { if (!first) first = e; continue; }
            if ([kind isEqualToString:@"trash"]) DMFinderSetOrigin(to, nil);
            else if ([kind isEqualToString:@"putback"]) DMFinderSetOrigin(to, dst);
            else if (!back) DMFinderSetOrigin(to, dst);
            n++; if (back) [made addObject:to];
            NSError *stays = pr.count > 2 ? DMFinderReplacedBack(pr[2], which, dst, touched) : nil; if (stays) [left addObject:stays.localizedDescription];   // (what it had replaced is there again)
            [redo insertObject:pr.count > 2 ? @[src, dst, DMFinderNorm(to), @"1"] : @[src, dst, DMFinderNorm(to)] atIndex:0];
            [touched addObject:dst.stringByDeletingLastPathComponent]; [touched addObject:to.stringByDeletingLastPathComponent];
        }
        first = DMFinderWithStays(first, left);
        dispatch_async(dispatch_get_main_queue(), ^{
            DMFinderWindow *s = ws;
            DMLog([NSString stringWithFormat:@"[finder] undo %@: %lu of %lu%@", kind, (unsigned long)n, (unsigned long)pairs.count, first ? [@", error: " stringByAppendingString:first.localizedDescription] : @""]);
            if (redo.count && epoch == gFinderUndoEpoch) { if (!gFinderRedo) gFinderRedo = [NSMutableArray array]; [gFinderRedo addObject:@{@"kind": kind, @"what": u[@"what"], @"pairs": redo}]; }
            DMFinderSelectMade(s, made);
            DMFinderRefreshFolders(touched);
            if (first) [DMFinderTell(s) fail:first what:[u[@"what"] stringByAppendingString:@" (Undo)"]];
            DMFinderUndoOver();
        });
    });
}
- (void)newFolder {
    if (!DMFinderCanWriteInto(self.path)) { [self dm_guard:@"newfolder" paths:@[] into:self.path then:^{}]; return; }
    NSString *p = DMFinderFreeName(self.path, @"untitled folder", @"");
    NSError *e = nil;
    if (!DMFinderNew(p, YES, nil, &e)) { [self fail:e what:@"New Folder"]; return; }
    DMFinderPushUndo(@"new", @"New Folder", @[@[@"", DMFinderNorm(p)]]);
    [self dm_selectPathsWhenListed:@[DMFinderNorm(p)]];
    [self refresh];
    DMFinderItem *it = [DMFinderItem new]; it.path = DMFinderNorm(p); it.name = p.lastPathComponent;
    [self dm_rename:it];
}
// File > New Text File (and the folder's menu, the desktop's): an empty "untitled.txt" ("untitled 2.txt"...) in this folder -- only in the user's own
// places --, selected and named in place (the name without ".txt" selected); Undo moves it to the Trash, as for New Folder.
- (void)dm_newTextFile {
    DM_FEATURE_MARK("finder-new-text-file");
    if (!DMFinderCanWriteInto(self.path)) { [self dm_guard:@"newfile" paths:@[] into:self.path then:^{}]; return; }
    NSString *p = DMFinderFreeName(self.path, @"untitled.txt", @"");
    NSError *e = nil; if (!DMFinderNew(p, NO, nil, &e)) { [self fail:e what:@"New Text File"]; return; }
    DMFinderPushUndo(@"new", @"New Text File", @[@[@"", DMFinderNorm(p)]]);
    DMLog(@"[finder] new text file");
    [self dm_selectPathsWhenListed:@[DMFinderNorm(p)]];
    [self refresh];
    DMFinderItem *it = [DMFinderItem new]; it.path = DMFinderNorm(p); it.name = p.lastPathComponent;
    [self dm_rename:it];
}
- (void)dm_rename:(DMFinderItem *)it {
    if (it.cloud) { [self dm_guard:@"rename" paths:@[it.path] into:nil then:^{}]; return; }
    if (![self dm_beginInlineRename:it.path]) _renameWhenListed = it.path;   // (not shown yet -- a new folder: edited as soon as the folder lists it)
}
// Rename in place, as on a Mac: the name turns into a text field right in its row / under its icon, the name without its extension selected; Return
// (or a click elsewhere) renames, Esc keeps the old name. It replaces the Rename sheet.
- (BOOL)dm_beginInlineRename:(NSString *)path {
    DM_FEATURE_MARK("finder-inline-rename");
    [self dm_endRename:YES];
    NSInteger i = NSNotFound; for (NSInteger k = 0; k < (NSInteger)_items.count; k++) if ([_items[k].path isEqualToString:path]) i = k;
    if (i == NSNotFound) return NO;
    DMFinderItem *it = _items[i];
    [self dm_setSelection:@[path] anchor:path];
    [self dm_scrollToPath:path];
    UIScrollView *v = _icons ? (UIScrollView *)_grid : (UIScrollView *)_list;
    [v layoutIfNeeded];
    CGRect f;
    if (_icons) { CGRect c = [_grid layoutAttributesForItemAtIndexPath:[NSIndexPath indexPathForItem:i inSection:0]].frame; f = CGRectMake(c.origin.x - 8.0, c.origin.y + 62.0, c.size.width + 16.0, 22.0); }
    else { CGRect r = [_list rectForRowAtIndexPath:[NSIndexPath indexPathForRow:i inSection:0]]; f = CGRectMake(40.0, r.origin.y + 2.0, MIN(DMFinderColumns(_list.bounds.size.width).nameW + 8.0, r.size.width - 44.0), r.size.height - 4.0); }
    UITextField *tf = [[UITextField alloc] initWithFrame:f];
    tf.font = [UIFont systemFontOfSize:_icons ? 11.0 : 13.0];
    tf.textAlignment = _icons ? NSTextAlignmentCenter : NSTextAlignmentLeft;
    tf.backgroundColor = [UIColor systemBackgroundColor];
    tf.layer.borderColor = [[UIColor systemBlueColor] colorWithAlphaComponent:0.8].CGColor; tf.layer.borderWidth = 1.5; tf.layer.cornerRadius = 3.0;
    tf.leftView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 3, 3)]; tf.leftViewMode = UITextFieldViewModeAlways;
    tf.autocorrectionType = UITextAutocorrectionTypeNo; tf.autocapitalizationType = UITextAutocapitalizationTypeNone; tf.spellCheckingType = UITextSpellCheckingTypeNo;
    tf.smartQuotesType = UITextSmartQuotesTypeNo; tf.smartDashesType = UITextSmartDashesTypeNo; tf.returnKeyType = UIReturnKeyDone;
    tf.text = it.name; tf.delegate = self;
    [v addSubview:tf];
    _renameField = tf; _renamePath = path;
    UIWindow *host = self.window ?: gNativeLayer;
    if (host && !host.isKeyWindow) [host makeKeyWindow];
    [tf becomeFirstResponder];
    NSString *base = (!it.dir && it.name.pathExtension.length && it.name.stringByDeletingPathExtension.length) ? it.name.stringByDeletingPathExtension : it.name;
    UITextPosition *start = tf.beginningOfDocument, *end = [tf positionFromPosition:start offset:(NSInteger)base.length];
    if (end) tf.selectedTextRange = [tf textRangeFromPosition:start toPosition:end];
    DMLog([NSString stringWithFormat:@"[finder] rename in place: %@ (%lu of %lu characters selected)", it.kind, (unsigned long)base.length, (unsigned long)it.name.length]);
    return YES;
}
- (BOOL)dm_isRenaming { return _renameField != nil; }
- (void)dm_endRename:(BOOL)commit {
    UITextField *tf = _renameField; NSString *path = _renamePath;
    if (!tf) return;
    _renameField = nil; _renamePath = nil;
    NSString *t = [tf.text stringByTrimmingCharactersInSet:[NSCharacterSet newlineCharacterSet]];
    [tf resignFirstResponder]; [tf removeFromSuperview];
    if (gNativeActive == self && !gNativeLayer.rootViewController.presentedViewController) { if (!gNativeLayer.isKeyWindow) [gNativeLayer makeKeyWindow]; [gNativeKeys becomeFirstResponder]; }
    BOOL change = commit && t.length && ![t isEqualToString:path.lastPathComponent];
    DMLog([NSString stringWithFormat:@"[finder] rename in place ended: %@", change ? @"renamed" : @"name kept"]);
    if (change) [self dm_renameAsked:path to:t];   // (another extension: asked first, FinderEdit.h)
}
- (BOOL)textFieldShouldReturn:(UITextField *)tf { if (tf == _renameField) { [self dm_endRename:YES]; return NO; } return YES; }
- (void)textFieldDidEndEditing:(UITextField *)tf { if (tf == _renameField) [self dm_endRename:YES]; }
// A typed path found on the disk the way a Mac's Go to Folder finds it: a part that doesn't exist as typed matches a name that differs only in case
// ("~/documents" -> /var/mobile/Documents; the iPad's disk is case-sensitive, a Mac's is not). nil if a part isn't there at all.
static NSString *DMFinderResolveTyped(NSString *p) {
    NSFileManager *fm = [NSFileManager defaultManager];
    if ([fm fileExistsAtPath:p]) return p;
    NSString *cur = @"/";
    for (NSString *part in p.pathComponents) {
        if ([part isEqualToString:@"/"]) continue;
        NSString *next = [cur stringByAppendingPathComponent:part];
        if (![fm fileExistsAtPath:next]) {
            next = nil;
            for (NSString *n in [fm contentsOfDirectoryAtPath:cur error:nil]) if ([n caseInsensitiveCompare:part] == NSOrderedSame) { next = [cur stringByAppendingPathComponent:n]; break; }
            if (!next) return nil;
        }
        cur = next;
    }
    return cur;
}
// Go > Go to Folder… (Shift-Command-G): a path -- absolute, ~ for Home, or relative to this folder. A folder opens; a file opens its folder with
// the file selected; anything else says so, as on a Mac.
- (void)dm_goToFolder {
    DM_FEATURE_MARK("finder-go-to-folder");
    __weak DMFinderWindow *ws = self;
    [self sheetTitle:@"Go to the folder:" message:nil field:self.path ?: @"/var/mobile" action:@"Go" destructive:NO then:^(NSString *text) {
        DMFinderWindow *s = ws; if (!s) return;
        NSString *p = [text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (!p.length) return;
        if ([p hasPrefix:@"~"]) p = [@"/var/mobile" stringByAppendingString:[p substringFromIndex:1]];
        if (![p hasPrefix:@"/"]) p = [s.path ?: @"/var/mobile" stringByAppendingPathComponent:p];
        p = p.stringByStandardizingPath;
        BOOL dir = NO;
        NSString *found = DMFinderResolveTyped(p);
        if (found) p = found;
        if (!found || ![[NSFileManager defaultManager] fileExistsAtPath:p isDirectory:&dir]) {
            DMLog(@"[finder] go to folder: not found");
            [s sheetTitle:@"The folder can’t be found." message:p field:nil action:nil destructive:NO then:^(NSString *t) {}];
            return;
        }
        DMLog([NSString stringWithFormat:@"[finder] go to folder: %@", dir ? @"a folder" : @"a file (its folder, the file selected)"]);
        if (dir) { [s go:p]; return; }
        [s go:p.stringByDeletingLastPathComponent];
        [s dm_selectPathsWhenListed:@[DMFinderNorm(p)]];
    }];
}
- (void)dm_duplicate:(DMFinderItem *)it { [self dm_duplicateItems:@[it.path]]; }
- (void)trash:(DMFinderItem *)it { [self dm_trashItems:@[it.path]]; }
- (void)dm_emptyPressed {   // (the Trash bar's Empty)
    DM_FEATURE_MARK("finder-trash-empty-button");
    if (!_trashCount) return;
    DMLog(@"[finder] the Trash's Empty button: Finder's question");
    [self emptyTrash];
}
- (void)emptyTrash {
    DM_FEATURE_MARK("finder-trash");
    [self alertTitle:@"Are you sure you want to permanently erase the items in the Trash?" message:@"You can't undo this action." field:nil action:@"Empty Trash" destructive:YES then:^(NSString *t) { [self dm_emptyTrashNow]; }];
}
- (void)dm_emptyTrashNow {   // (asked already, or Option-Shift-Command-Delete, which doesn't ask on a Mac either)
    {
        DMTask *task = DMFinderTaskFor(@"empty", @[], nil);
        [self fileWork:@"Empty Trash" work:^NSError *{
            NSError *first = nil; NSUInteger failed = 0, erased = 0;
            void (^over)(void) = ^{ dispatch_async(dispatch_get_main_queue(), ^{ DMTaskEnd(task); }); };
            if (!DMFinderTrashIsSound()) { over(); return DMFinderError(@"The Trash is not a folder of its own here: nothing was erased."); }
            // (Finder's Trash and every connected drive's Trash, <volume>/.Trashes/501 -- only what is inside those folders, as on a Mac)
            NSMutableArray *trashes = [NSMutableArray arrayWithObject:kFinderTrash];
            for (NSString *t in DMFinderDriveTrashes()) if (DMFinderDriveTrashIsSound(t)) [trashes addObject:t];
            NSMutableArray<NSString *> *all = [NSMutableArray array];
            for (NSString *t in trashes) for (NSString *f in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:t error:nil]) [all addObject:[t stringByAppendingPathComponent:f]];
            DMFinderTaskCount(task, all.count);
            for (NSString *x in all) @autoreleasepool {
                if (atomic_load(&task->stop)) break;   // (its x: what is left stays in the Trash)
                atomic_fetch_add(&task->done, 1);
                if (!DMFinderTaken(x)) continue;   // (a "._" file on a drive goes with its item)
                NSError *e = DMFinderDriveGoneError(DMFinderRemove(x), @[x]);   // (the same rule as Delete Immediately)
                if (e) { failed++; if (!first) first = e; } else erased++;
            }
            over();
            if (erased) dispatch_async(dispatch_get_main_queue(), ^{ DMTrashEmptiedSound(); });   // (only when something was erased, as on a Mac)
            return failed ? DMFinderError([NSString stringWithFormat:failed == 1 ? @"%lu item could not be erased: %@" : @"%lu items could not be erased: %@", (unsigned long)failed, first.localizedDescription ?: @"?"]) : nil;
        }];
    }
}
- (void)paste { [self dm_pasteInto:self.path]; }
- (void)getInfo:(DMFinderItem *)it {
    if (DMDeskVolShowGetInfo(it, self)) return;
    if (it.dir) {   // (a folder's size: shown at once -- kept, or "Calculating…" until the walk is in, first in line; DMFinderSizeAsk, 1.8.4.2)
        [self showInfo:it sizeText:DMFinderSizeText(it, YES)];
        if (MSBDFolderSizeWanted(it.dir, it.alias, it.locked, it.cloud)) DMFinderSizeAsk(it.path, self, YES);
        return;
    }
    [self showInfo:it sizeText:DMFinderSizeText(it, YES)];
}
// A folder's size is in (or its walk stopped): its row in the list, and a Get Info sheet waiting for it, show it.
- (void)dm_folderSizeDone:(NSString *)path state:(int)state {
    if (_rowOfPathItems != _items) {
        NSMutableDictionary *rows = [NSMutableDictionary dictionaryWithCapacity:_items.count];
        for (NSInteger i = (NSInteger)_items.count - 1; i >= 0; i--) if (_items[i].path) rows[_items[i].path] = @(i);   // (from the end: the first row with a path, as a walk from the top finds)
        _rowOfPath = rows; _rowOfPathItems = _items;
    }
    NSNumber *rowNumber = path ? _rowOfPath[path] : nil;
    NSInteger row = rowNumber ? rowNumber.integerValue : NSNotFound;
    DMFinderItem *it = row != NSNotFound ? _items[row] : ([_infoSizes objectForKey:path] ? DMFinderItemFor(path) : nil);
    if (state == MSBD_FS_CANCELLED) {   // (stopped for another window: asked again while this one shows it)
        if (row != NSNotFound && (([_list.indexPathsForVisibleRows containsObject:[NSIndexPath indexPathForRow:row inSection:0]] && !_icons) || _sort.key == MSBD_SORT_SIZE)) DMFinderSizeAsk(path, self, NO);
        if ([_infoSizes objectForKey:path]) DMFinderSizeAsk(path, self, YES);
        return;
    }
    if (row != NSNotFound) {
        [_sizeChecked addObject:path];
        UITableViewCell *cell = [_list cellForRowAtIndexPath:[NSIndexPath indexPathForRow:row inSection:0]];
        UILabel *z = [cell.contentView viewWithTag:13];
        if (z) { z.text = DMFinderSize(it); cell.accessibilityValue = MSBDAXItemValue(it.kind, DMFinderSize(it), DMFinderDate(it.date)); }
        if (_sort.key == MSBD_SORT_SIZE) { if (!_sizeArrived) _sizeArrived = [NSMutableSet set]; [_sizeArrived addObject:path]; [self dm_resortSoon]; }   // (sorted by size: the folder takes its place, as on a Mac)
    }
    UILabel *m = [_infoSizes objectForKey:path]; NSString *text = _infoTexts[path];
    if (m && text && it) {
        m.text = [text stringByReplacingOccurrencesOfString:@"\x01" withString:DMFinderSizeText(it, YES)];
        [m.superview setNeedsLayout];
    }
    [_infoSizes removeObjectForKey:path]; [_infoTexts removeObjectForKey:path];
}
// (Get Info is a sheet: the system share sheet and UIKit alerts can't be used from SpringBoard's windows -- presented from the layer the share
//  sheet came up off-screen on iPadOS 15 in landscape and took every touch; embedded in the turned container its presenter threw while
//  appearing and SpringBoard crashed (M1, 30 Sep 14:42). Share is our own menu, DMFinderShareTo.)
- (void)showInfo:(DMFinderItem *)it sizeText:(NSString *)sizeText {
    NSDictionary *attrs = [[NSFileManager defaultManager] attributesOfItemAtPath:it.path error:nil];
    NSString *origin = DMFinderInTrash(it.path) ? DMFinderOrigin(it.path) : nil;
    NSString *t = [NSString stringWithFormat:@"Kind: %@\nSize: \x01\nWhere: %@\nModified: %@\nOwner: %@ (%@)%@%@", it.kind,
                   DMFinderNorm(it.path.stringByDeletingLastPathComponent),
                   DMFinderDate(it.date), attrs[NSFileOwnerAccountName] ?: @"?", [NSString stringWithFormat:@"%lo", [attrs[NSFilePosixPermissions] unsignedLongValue]],
                   it.cloud ? @"\nIn iCloud, not downloaded" : @"", origin ? [@"\nFrom: " stringByAppendingString:[origin isEqualToString:MSBD_NOTE_TRASH_ORIGIN] ? @"the desktop (sticky note)" : origin.stringByDeletingLastPathComponent] : @""];
    NSString *m = [t stringByReplacingOccurrencesOfString:@"\x01" withString:sizeText ?: @"--"];
    [self alertTitle:it.display message:m field:nil action:@"Copy Path" destructive:NO then:^(NSString *x) { [UIPasteboard generalPasteboard].string = it.path; }];
    if (!MSBDFolderSizeWanted(it.dir, it.alias, it.locked, it.cloud)) return;
    // (a folder: its size is checked again (a kept one may be old) -- the sheet's message shows the new one once it is in, -dm_folderSizeDone:state:)
    DMNativeSheet *sh = nil; for (UIView *v in self.subviews) if ([v isKindOfClass:[DMNativeSheet class]]) sh = (DMNativeSheet *)v;
    NSMutableArray<UIView *> *todo = sh ? [NSMutableArray arrayWithObject:sh] : [NSMutableArray array];
    for (NSUInteger k = 0; k < todo.count && k < 200; k++) {
        UIView *v = todo[k]; [todo addObjectsFromArray:v.subviews];
        if (![v isKindOfClass:[UILabel class]] || ![((UILabel *)v).text isEqualToString:m]) continue;
        if (!_infoSizes) { _infoSizes = [NSMapTable strongToWeakObjectsMapTable]; _infoTexts = [NSMutableDictionary dictionary]; }
        [_infoSizes setObject:(UILabel *)v forKey:it.path]; _infoTexts[it.path] = t;
        break;
    }
}
// long-press / right-click menus: on an item, or on the folder's empty space
- (DMFinderItem *)itemAt:(CGPoint)p in:(UIView *)v {
    NSIndexPath *ip = v == _list ? [_list indexPathForRowAtPoint:p] : [_grid indexPathForItemAtPoint:p];
    NSInteger i = v == _list ? ip.row : ip.item;
    return ip && i < (NSInteger)_items.count ? _items[i] : nil;
}
- (UIContextMenuConfiguration *)contextMenuInteraction:(UIContextMenuInteraction *)cmi configurationForMenuAtLocation:(CGPoint)loc {
    // (a finger's press: the menu is opened by our own hold (-dm_dragPress:), never by the menu's own press -- that one starts at the touch-down and,
    //  while it runs, no other press in the list may begin: a still hold never armed the drag, the menu opened at ~0.85 s instead, and a hold that
    //  then moved slid through the menu's rows, iPad 2 + M1 30 Sep. The menu is ours (DMFinderShowMenu), for a pointer's secondary click too: UIKit
    //  asks here as its button goes down, and our menu opens from that ask, -dm_secondaryClickIn:at:, 1.8.8.1.)
    if (!_menuByHold) { [self dm_secondaryClickIn:cmi.view at:loc]; return nil; }
    if (cmi.view == _sidebar) return nil;   // (the sidebar's menus are a drive's, -dm_sideMenuForDrive:at:)
    DMFinderItem *it = _menuItem;   // (the one that was pressed, not whatever lies there by now)
    __weak DMFinderWindow *ws = self;
    if (_dragLifted) return nil;   // (a drag is under way: no menu)
    NSUInteger n = it ? [_items indexOfObjectIdenticalTo:it] : NSNotFound;
    NSIndexPath *ipath = n != NSNotFound ? [NSIndexPath indexPathForRow:(NSInteger)n inSection:0] : nil;
    return [UIContextMenuConfiguration configurationWithIdentifier:ipath previewProvider:nil actionProvider:^UIMenu *(NSArray *s) {
        DMFinderWindow *w = ws;
        UIAction *(^A)(NSString *, NSString *, void (^)(void)) = ^UIAction *(NSString *t, NSString *img, void (^h)(void)) { return [UIAction actionWithTitle:t image:img ? [UIImage systemImageNamed:img] : nil identifier:nil handler:^(UIAction *a) { h(); }]; };
        NSMutableArray *top = [NSMutableArray array], *mid = [NSMutableArray array], *end = [NSMutableArray array];
        NSArray<DMFinderItem *> *many = (it && [w dm_isSelected:it] && [w dm_selectedItems].count > 1) ? [w dm_selectedItems] : nil;
        if (many) {   // (the item is one of several selected: the menu acts on them all, as on a Mac)
            NSArray<NSString *> *paths = [many valueForKey:@"path"];
            BOOL canChange = YES, files = YES, inTrash = YES, ownTrash = YES;   // (files: files and apps only -- an app goes as an .ipa; a plain folder has no Share here)
            for (DMFinderItem *x in many) { canChange = canChange && DMFinderCanChange(x.path); files = files && (!x.dir || DMFDIsApp(x)) && !x.cloud; inTrash = inTrash && DMFinderInTrash(x.path); ownTrash = ownTrash && DMFinderInOwnTrash(x.path); }
            NSString *n = [NSString stringWithFormat:@"%lu Items", (unsigned long)many.count];
            [top addObject:A(@"Open", nil, ^{ [w dm_openSelected]; })];
            UIAction *du = A(@"Duplicate", @"plus.square.on.square", ^{ [w dm_duplicateItems:paths]; }); if (![w dm_canWriteHere]) du.attributes = UIMenuElementAttributesDisabled; [mid addObject:du];
            UIAction *ng = A([NSString stringWithFormat:@"New Folder with Selection (%@)", n], @"folder.badge.plus", ^{ [w dm_groupSelected]; }); if (![w dm_canGroup]) ng.attributes = UIMenuElementAttributesDisabled; [top addObject:ng];
            UIAction *rm = A([NSString stringWithFormat:@"Rename %@…", n], @"pencil", ^{ [w dm_renameManySelected]; }); if (!canChange) rm.attributes = UIMenuElementAttributesDisabled; [mid addObject:rm];
            [mid addObjectsFromArray:DMFinderCompressRows(many, w)];
            UIAction *ma = A(@"Make Alias", @"arrowshape.turn.up.right", ^{ [w dm_makeAliases]; }); if (![w dm_canMakeAlias]) ma.attributes = UIMenuElementAttributesDisabled; [mid addObject:ma];
            [mid addObject:A([@"Copy " stringByAppendingString:n], @"doc.on.doc", ^{ gFinderClipboard = [paths mutableCopy]; })];
            if (files) {
                NSMutableArray *targets = [NSMutableArray array];
                for (NSString *b in DMFinderShareApps()) [targets addObject:[UIAction actionWithTitle:DMCall(DMProxyForBundle(b), @"localizedName") ?: b image:nil identifier:nil handler:^(UIAction *x) { DMFinderShareTo(many, b, w); }]];
                if (targets.count) [mid addObject:[UIMenu menuWithTitle:@"Share" image:[UIImage systemImageNamed:@"square.and.arrow.up"] identifier:nil options:0 children:targets]];
            }
            if (inTrash) [end addObject:A(@"Put Back", @"arrow.uturn.backward", ^{ [w dm_putBackItems:paths]; })];
            UIAction *t = A(ownTrash ? [NSString stringWithFormat:@"Delete %@ Immediately…", n] : [NSString stringWithFormat:@"Move %@ to Trash", n], @"trash", ^{ if (ownTrash) [w dm_deleteItems:paths]; else [w dm_trashItems:paths]; });
            t.attributes = canChange ? UIMenuElementAttributesDestructive : UIMenuElementAttributesDisabled;
            [end addObject:t];
        } else if (it) {
            [top addObject:A(@"Open", nil, ^{ [w open:it]; })];
            if (it.dir && !it.app && ![it.name hasSuffix:@".app"]) [top addObject:A(@"Open in New Window", @"macwindow.badge.plus", ^{ DM_FEATURE_MARK("finder-open-new-window"); DMFinderOpen(it.path, YES); })];
            UIMenu *openWith = DMFinderOpenWithMenu(it, w, nil);   // (the apps that open this file, as a Mac's Open With: an .ipa in TrollStore, 1.8.8.1 B67)
            if (openWith) [top addObject:openWith];
            UIAction *install = DMFinderInstallAction(it, w, nil);   // (an .ipa, 1.9.4)
            if (install) [top addObject:install];
            if (it.app || [it.name hasSuffix:@".app"]) [top addObject:A(@"Show Package Contents", @"shippingbox", ^{ [w go:it.app ?: it.path]; })];
            if (!it.dir) [top addObject:A(@"Quick Look", @"eye", ^{ [w quickLook:it]; })];
            BOOL canChange = DMFinderCanChange(it.path), canCopyHere = DMFinderCanWriteInto(it.path.stringByDeletingLastPathComponent);   // (read-only places: greyed, as on a Mac)
            [mid addObject:A(@"Get Info", @"info.circle", ^{ [w getInfo:it]; })];
            UIAction *rn = A(@"Rename", @"pencil", ^{ [w dm_rename:it]; }); if (!canChange) rn.attributes = UIMenuElementAttributesDisabled; [mid addObject:rn];
            UIAction *du = A(@"Duplicate", @"plus.square.on.square", ^{ [w dm_duplicate:it]; }); if (!canCopyHere) du.attributes = UIMenuElementAttributesDisabled; [mid addObject:du];
            [mid addObjectsFromArray:DMFinderCompressRows(@[it], w)];
            UIAction *ma = A(@"Make Alias", @"arrowshape.turn.up.right", ^{ [w dm_setSelection:@[it.path] anchor:it.path]; [w dm_makeAliases]; }); if (![w dm_canWriteHere]) ma.attributes = UIMenuElementAttributesDisabled; [mid addObject:ma];
            if (it.alias) [mid addObject:A(@"Show Original", @"arrow.uturn.forward", ^{ [w dm_showOriginalOf:it]; })];
            [mid addObject:A(@"Copy", @"doc.on.doc", ^{ gFinderClipboard = [@[it.path] mutableCopy]; })];
            if (it.cloud) [top addObject:A(@"Download Now", @"icloud.and.arrow.down", ^{ [w dm_download:it]; })];
            [mid addObject:A(@"Copy Path", @"link", ^{ [UIPasteboard generalPasteboard].string = it.path; })];
            if ((!it.dir || DMFDIsApp(it)) && !it.cloud) {   // (a file, or an app -- an Applications row, any .app --: handed over as an .ipa, 1.7.7)
                NSMutableArray *targets = [NSMutableArray array];
                for (NSString *b in DMFinderShareApps()) {
                    NSString *name = DMCall(DMProxyForBundle(b), @"localizedName") ?: b;
                    [targets addObject:[UIAction actionWithTitle:name image:nil identifier:nil handler:^(UIAction *x) { DMFinderShareTo(@[it], b, w); }]];
                }
                if (targets.count) [mid addObject:[UIMenu menuWithTitle:@"Share" image:[UIImage systemImageNamed:@"square.and.arrow.up"] identifier:nil options:0 children:targets]];
            }
            if (DMFinderInTrash(it.path)) {
                UIAction *pb = A(@"Put Back", @"arrow.uturn.backward", ^{ [w dm_putBackItems:@[it.path]]; });
                if (!DMFinderOrigin(it.path)) pb.attributes = UIMenuElementAttributesDisabled;
                [end addObject:pb];
            }
            UIAction *t = A(DMFinderInOwnTrash(it.path) ? @"Delete Immediately…" : @"Move to Trash", @"trash", ^{ [w trash:it]; });
            t.attributes = canChange ? UIMenuElementAttributesDestructive : UIMenuElementAttributesDisabled;
            [end addObject:t];
            NSDictionary *drive = it.dir && DMDriveCanEject() ? DMFinderDriveInfo(DMFinderReal(it.path)) : nil;   // (a drive's own folder: Eject, as on a Mac -- 1.7.3)
            if (drive) {
                NSString *root = drive[@"p"], *name = drive[@"t"];
                UIAction *ej = A([NSString stringWithFormat:@"Eject “%@”", name], @"eject", ^{ DMDriveEject(root, name); });
                if (DMDriveEjecting(root)) ej.attributes = UIMenuElementAttributesDisabled;
                [end addObject:ej];
            }
        } else {
            BOOL writable = [w dm_canWriteHere];
            UIAction *nf = A(@"New Folder", @"folder.badge.plus", ^{ [w newFolder]; }); if (!writable) nf.attributes = UIMenuElementAttributesDisabled; [top addObject:nf];
            UIAction *nt = A(@"New Text File", @"doc.badge.plus", ^{ [w dm_newTextFile]; }); if (!writable) nt.attributes = UIMenuElementAttributesDisabled; [top addObject:nt];
            UIAction *p = A(gFinderClipboard.count > 1 ? [NSString stringWithFormat:@"Paste %lu Items", (unsigned long)gFinderClipboard.count] : @"Paste Item", @"doc.on.clipboard", ^{ [w paste]; });
            if (!gFinderClipboard.count || !writable) p.attributes = UIMenuElementAttributesDisabled;
            [top addObject:p];
            if (gFinderClipboard.count) { UIAction *mv = A(gFinderClipboard.count > 1 ? [NSString stringWithFormat:@"Move %lu Items Here", (unsigned long)gFinderClipboard.count] : @"Move Item Here", @"arrow.right.doc.on.clipboard", ^{ [w dm_moveHere]; }); if (!writable) mv.attributes = UIMenuElementAttributesDisabled; [top addObject:mv]; }
            [mid addObject:A(w->_hidden ? @"Hide Hidden Files" : @"Show Hidden Files", @"eye.slash", ^{ w->_hidden = !w->_hidden; [w refresh]; })];
            [mid addObject:A(w->_icons ? @"as List" : @"as Icons", w->_icons ? @"list.bullet" : @"square.grid.2x2", ^{ [w toggleView]; })];
            {   // (Sort By, as a Mac's menu on a window's empty space: the folder's sort ticked -- 1.8.4.2 item 4)
                NSMutableArray *sorts = [NSMutableArray array]; MSBDSortChoice now = [w dm_sort];
                for (int k = 0; k < MSBD_SORT_MENU_COUNT; k++) {
                    int key = kMSBDSortMenuKeys[k];
                    UIAction *s = A(@(MSBDSortTitle(key)), nil, ^{ [w dm_sortBy:key]; });
                    s.state = now.key == key ? UIMenuElementStateOn : UIMenuElementStateOff;
                    [sorts addObject:s];
                }
                [mid addObject:[UIMenu menuWithTitle:@"Sort By" image:[UIImage systemImageNamed:@"arrow.up.arrow.down"] identifier:nil options:0 children:sorts]];
            }
            [mid addObject:A(@"Copy Path", @"link", ^{ [UIPasteboard generalPasteboard].string = w.path; })];
            if ([w dm_canUndo]) [top addObject:A([w dm_undoTitle], @"arrow.uturn.backward", ^{ [w dm_undo]; })];
            if ([w dm_canRedo]) [top addObject:A([w dm_redoTitle], @"arrow.uturn.forward", ^{ [w dm_redo]; })];
            if ([w.path isEqualToString:kFinderTrash]) { UIAction *e = A(@"Empty Trash…", @"trash.slash", ^{ [w emptyTrash]; }); e.attributes = UIMenuElementAttributesDestructive; [end addObject:e]; }
        }
        NSMutableArray *groups = [NSMutableArray array];
        for (NSArray *g in @[top, mid, end]) if (g.count) [groups addObject:[UIMenu menuWithTitle:@"" image:nil identifier:nil options:UIMenuOptionsDisplayInline children:g]];
        return [UIMenu menuWithTitle:@"" children:groups];
    }];
}
// ---- our own drag ---------------------------------------------------------------------------------------------------------------------------
// Option held on a hardware keyboard while dragging: a copy, as on a Mac (the recognizer's modifier flags; /tmp/msb-fdrag-option in debug tests).
- (BOOL)dm_optionHeld:(UIGestureRecognizer *)g {
    BOOL opt = NO;
    if (@available(iOS 13.4, *)) opt = (g.modifierFlags & UIKeyModifierAlternate) != 0;
    return opt || DMTestFlag("/tmp/msb-fdrag-option");
}
- (DMFinderItem *)dm_itemAtLongPress:(UILongPressGestureRecognizer *)g {
    UIView *v = g.view;
    return [self itemAt:[g locationInView:v] in:v];
}
- (NSString *)dm_folderAtScreenPoint:(CGPoint)sp {   // the folder this window would take a drop into at that point: a folder row / icon, or the window's own folder
    for (UIView *v in @[_list, _grid]) {
        if (v.hidden) continue;
        CGPoint p = [v convertPoint:sp fromCoordinateSpace:v.window.screen.coordinateSpace];
        if (![v pointInside:p withEvent:nil]) continue;
        DMFinderItem *it = [self itemAt:p in:v];
        if (it.dir && !it.app && ![it.name hasSuffix:@".app"] && !it.locked) return it.path;
    }
    for (NSInteger sec = 0; sec < (NSInteger)_places.count; sec++) {   // (a sidebar place)
        NSArray *rows = _places[sec][@"rows"];
        for (NSInteger r = 0; r < (NSInteger)rows.count; r++) {
            UITableViewCell *c = [_sidebar cellForRowAtIndexPath:[NSIndexPath indexPathForRow:r inSection:sec]];
            if (!c) continue;
            CGPoint p = [c convertPoint:sp fromCoordinateSpace:c.window.screen.coordinateSpace];
            if ([c pointInside:p withEvent:nil]) return rows[r][@"p"] ?: self.path;   // (a tool row, iCleaner's: no place, the window's folder as anywhere else)
        }
    }
    return self.path;
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)a shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)b { return YES; }
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)g {
    if ([g.name isEqualToString:@"dm.finder.band"]) {   // (the selection rectangle starts on empty space only; on an item a pointer drags the item)
        UIPanGestureRecognizer *pan = (UIPanGestureRecognizer *)g;
        CGPoint p = [pan locationInView:g.view], t = [pan translationInView:g.view];
        return [self itemAt:CGPointMake(p.x - t.x, p.y - t.y) in:g.view] == nil;
    }
    return [super gestureRecognizerShouldBegin:g];
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldReceiveTouch:(UITouch *)t {
    // (a second finger while one is held: the place, the menu's time and the item stay the first one's, 693. Once the first one holds or drags, the second is none
    //  of this gesture's: taken in, the item jumped to the middle between the two and fell where nobody pointed, 682)
    if ([g.name isEqualToString:@"dm.finder.drag"] && (g.state != UIGestureRecognizerStatePossible || g.numberOfTouches)) return g.state == UIGestureRecognizerStatePossible;
    if ([g.name isEqualToString:@"dm.finder.drag"]) {   // (where the finger came down, and where the list was: a hold that drifted a little is told from a scroll)
        _dragDown = [t.window convertPoint:[t locationInView:nil] toCoordinateSpace:t.window.screen.coordinateSpace];
        _fingerDown = t.type == UITouchTypeDirect && !DMNativePointerPress(t); _pressSerial++; _pressHappened = NO;
        if ([g.view isKindOfClass:[UIScrollView class]]) { CGPoint o = ((UIScrollView *)g.view).contentOffset; _dragDownOffset = o; }
#if DEBUG
        if (DMTestFlag("/tmp/msb-grwatch")) {   // (which recognisers ours waits for, and what they do in the first second)
            unsigned n = 0; Ivar *ivs = class_copyIvarList([UIGestureRecognizer class], &n);
            NSMutableString *m = [NSMutableString stringWithString:@"[fdrag] ours:"];
            for (unsigned i = 0; i < n; i++) { const char *nm = ivar_getName(ivs[i]); if (!strstr(nm, "ailure") && !strstr(nm, "elationship")) continue;
                id v = nil; @try { v = object_getIvar(g, ivs[i]); } @catch (id e) {}
                if (![v respondsToSelector:@selector(count)]) { [m appendFormat:@" %s=%@", nm, v ? NSStringFromClass([v class]) : @"nil"]; continue; }
                NSMutableArray *cls = [NSMutableArray array]; for (id x in v) [cls addObject:[x respondsToSelector:@selector(state)] ? NSStringFromClass([x class]) : [[x description] substringToIndex:MIN((NSUInteger)60, [x description].length)]];
                [m appendFormat:@" %s=[%@]", nm, [cls componentsJoinedByString:@","]]; }
            free(ivs); DMLog(m);
            __weak UITouch *wt = t;
            for (NSNumber *d in @[@0.32, @0.6, @0.9]) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(d.doubleValue * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                UITouch *tt = wt; NSMutableString *o = [NSMutableString stringWithFormat:@"[fdrag] +%.2f s phase %ld:", d.doubleValue, (long)tt.phase];
                for (UIGestureRecognizer *x in tt.gestureRecognizers) [o appendFormat:@" %@(%ld)", x.name ?: NSStringFromClass([x class]), (long)x.state];
                DMLog(o); });
        }
#endif
    }
    return YES;
}
- (void)dm_dragPress:(UILongPressGestureRecognizer *)g {
    CGPoint sp = [g.view convertPoint:[g locationInView:g.view] toCoordinateSpace:g.view.window.screen.coordinateSpace];
    if (g.state == UIGestureRecognizerStateBegan) {   // (armed: the item under the finger; nothing lifts until the finger moves)
        UIScrollView *sv = (UIScrollView *)g.view;
        // A scroll under way never becomes a drag (a flick still moving, or a finger that travelled). A finger that only drifted a little while
        // holding still counts as a hold: the scroll that drift started is undone (it won 7 presses out of 8 on the iPad 2, and the item's
        // menu opened instead of the drag, 30 Sep).
        if ([sv isKindOfClass:[UIScrollView class]] && (sv.isDecelerating || (sv.isDragging && hypot(sp.x - _dragDown.x, sp.y - _dragDown.y) > 24.0))) {
            _dragArmed = nil; DMLog(@"[finder] press during a scroll: no drag"); return;
        }
        if ([sv isKindOfClass:[UIScrollView class]] && sv.isDragging) [sv setContentOffset:_dragDownOffset animated:NO];
        [self dm_endRename:YES];   // (a hold elsewhere ends a rename in place, keeping the new name)
        // (the item where the finger came DOWN, not where it is now: a finger that drifted during the hold took the row above or below, 3 of 5)
        CGPoint down = [g.view convertPoint:_dragDown fromCoordinateSpace:g.view.window.screen.coordinateSpace];
        DMFinderItem *it = [self itemAt:down in:g.view];
        _dragArmed = (it && !it.locked) ? it : nil; _dragStart = sp; _dragLifted = NO; _pressActive = YES; _pressHappened = YES;
        {   // (held on without moving: the menu, as the item's (or the folder's) long press -- from here, so a hold that moves later still drags)
            NSUInteger serial = _pressSerial; __weak DMFinderWindow *ws = self; __weak UIView *view = g.view; NSString *held = it.path;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.45 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                DMFinderWindow *s = ws; UIView *v = view;
                if (!s || !v || s->_pressSerial != serial || !s->_pressActive || s->_dragLifted) return;
#if MSBD_EXT15
                if (DM_DISPDESK && MSBDDisplayWinIs(s)) return;   // (on an external display a cursor drives it: the menu is the secondary click's, a held press only holds the item)
#endif
                [s dm_menuByHoldIn:v at:down of:held];
            });
        }
        if (_dragArmed && [sv isKindOfClass:[UIScrollView class]]) { sv.panGestureRecognizer.enabled = NO; sv.panGestureRecognizer.enabled = YES; }   // (an item is held: moving now drags it, the list doesn't scroll away under it)
        if (_dragArmed) {   // (held: the row / icon rises a little -- the item is in hand, moving now carries it)
            UIView *cell = nil; CGPoint lp = down;
            if (g.view == _list) { NSIndexPath *ip = [_list indexPathForRowAtPoint:lp]; cell = ip ? [_list cellForRowAtIndexPath:ip] : nil; }
            else if (g.view == _grid) { NSIndexPath *ip = [_grid indexPathForItemAtPoint:lp]; cell = ip ? [_grid cellForItemAtIndexPath:ip] : nil; }
            _dragCell = cell;
            if (cell) {
                [cell.superview bringSubviewToFront:cell];
                MSBAnimate(0.22, 0, 0.6, UIViewAnimationOptionAllowUserInteraction, ^{ cell.transform = CGAffineTransformMakeScale(1.04, 1.04); }, nil);   // (Reduce Motion: no bounce, 1.3.3 audit L-5)
            }
            [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight] impactOccurred];
        }
        DMLog([NSString stringWithFormat:@"[finder] press held on %@ (item %ld, down at %.0f,%.0f in the list): %@", it ? it.kind : @"nothing", it ? (long)[_items indexOfObject:it] + 1 : 0L, down.x, down.y, _dragArmed ? @"armed" : @"not draggable"]);
    } else if (g.state == UIGestureRecognizerStateChanged) {
        if (!_dragLifted && _dragArmed && hypot(sp.x - _dragStart.x, sp.y - _dragStart.y) > 10.0) {
            _dragLifted = YES;
            for (id<UIInteraction> i in g.view.interactions) if ([i isKindOfClass:[UIContextMenuInteraction class]]) [(UIContextMenuInteraction *)i dismissMenu];
            if (gOverlay && gOverlay.superview == gNativeRotator) { DMCloseOverlay(); DMLog(@"[finder] moved with the menu open: the menu closes, the item lifts"); }
            for (UIGestureRecognizer *o in g.view.gestureRecognizers) if (o != g && o.state != UIGestureRecognizerStatePossible) { o.enabled = NO; o.enabled = YES; }   // (the menu's press preview -- the "3D Touch" look -- stops the moment the item lifts)
            UIView *cell = _dragCell;
            gFDFromRect = cell ? [cell convertRect:cell.bounds toCoordinateSpace:cell.window.screen.coordinateSpace] : CGRectZero;
            NSArray<DMFinderItem *> *sel = [self dm_selectedItems];   // (the held item; with it in a selection of several, all of them)
            BOOL inSel = NO; for (DMFinderItem *x in sel) if ([x.path isEqualToString:_dragArmed.path]) inSel = YES;
            DMFinderDragBegin(self, inSel && sel.count > 1 ? sel : @[_dragArmed], sp); _dragOf = gFD;
            if (cell) [UIView animateWithDuration:0.2 animations:^{ cell.transform = CGAffineTransformIdentity; cell.alpha = 0.45; }];   // (the item left its place: a ghost stays, like a Mac)
        }
        if (_dragLifted && DMFDIs(_dragOf)) DMFinderDragMove(sp, [self dm_optionHeld:g]);
    } else {
        BOOL drop = g.state == UIGestureRecognizerStateEnded;
        if (_dragArmed && !_dragLifted) DMLog([NSString stringWithFormat:@"[finder] press ended (state %ld) without a lift", (long)g.state]);
        if (_dragLifted && DMFDIs(_dragOf)) DMFinderDragEnd(sp, drop, [self dm_optionHeld:g]);
        UIView *cell = _dragCell; _dragCell = nil;
        if (cell) [UIView animateWithDuration:0.2 animations:^{ cell.transform = CGAffineTransformIdentity; cell.alpha = 1; }];
        _dragArmed = nil; _dragLifted = NO; _pressActive = NO;
    }
}
// A drive row of the sidebar held and moved (1.7.0): the drive itself rides on Finder's drag -- the Dock's Trash shows Eject while it does, and a
// drop on it ejects the drive (DockTrash.h); anywhere else it is the drive's folder, as when its item is dragged from a list (copied out, never
// moved: the volume can't change). Only drive rows: the other places stay where they are.
- (void)dm_sideDragPress:(UILongPressGestureRecognizer *)g {
    CGPoint sp = [g.view convertPoint:[g locationInView:g.view] toCoordinateSpace:g.view.window.screen.coordinateSpace];
    if (g.state == UIGestureRecognizerStateBegan) {
        NSIndexPath *ip = [_sidebar indexPathForRowAtPoint:[g locationInView:_sidebar]];
        NSDictionary *row = ip && ip.section < (NSInteger)_places.count && ip.row < (NSInteger)[_places[ip.section][@"rows"] count] ? _places[ip.section][@"rows"][ip.row] : nil;
        _sideDrive = [row[@"drive"] boolValue] ? DMFinderItemFor(row[@"p"]) : nil;
        _sideStart = sp; _sideLifted = NO;
        _sideCell = ip ? [_sidebar cellForRowAtIndexPath:ip] : nil;
        if (_sideDrive) {
            DMLog(@"[finder] a drive held in the sidebar: moving it drags the drive, holding it still opens its menu");
            [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight] impactOccurred];
            NSUInteger serial = ++_sideSerial; __weak DMFinderWindow *ws = self; NSString *root = row[@"p"];
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.45 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{   // (as a list item's hold, -dm_dragPress:)
                DMFinderWindow *s = ws;
                if (!s || s->_sideSerial != serial || s->_sideLifted || !s->_sideDrive) return;
                [s dm_sideMenuForDrive:root at:s->_sideStart];
            });
        }
        return;
    }
    if (g.state == UIGestureRecognizerStateChanged) {
        if (!_sideDrive) return;
        if (!_sideLifted && hypot(sp.x - _sideStart.x, sp.y - _sideStart.y) > 10.0) {
            DM_FEATURE_MARK("finder-sidebar-drive-drag");
            _sideLifted = YES; _sideSerial++;   // (moved: no menu -- one already open closes, the drive is dragged)
            if (gOverlay && gOverlay.superview == gNativeRotator) DMCloseOverlay();
            UIView *cell = _sideCell;
            gFDFromRect = cell ? [cell convertRect:cell.bounds toCoordinateSpace:cell.window.screen.coordinateSpace] : CGRectZero;
            DMFinderDragBegin(self, @[_sideDrive], sp); _sideOf = gFD;
        }
        if (_sideLifted && DMFDIs(_sideOf)) DMFinderDragMove(sp, [self dm_optionHeld:g]);
        return;
    }
    if (_sideLifted && DMFDIs(_sideOf)) DMFinderDragEnd(sp, g.state == UIGestureRecognizerStateEnded, [self dm_optionHeld:g]);
    _sideDrive = nil; _sideLifted = NO; _sideCell = nil; _sideSerial++;   // (a menu not open yet stays shut)
}
// A drive's menu in the sidebar (1.7.3), as a Mac's: Open, Open in New Window, Get Info, and Eject (where this iPadOS can eject). From a finger's
// hold that stays still, or a pointer's right click on the row; a hold that moves still drags the drive (the menu closes then, -dm_sideDragPress:).
- (void)dm_sideMenuForDrive:(NSString *)root at:(CGPoint)sp {
    NSDictionary *d = DMFinderDriveInfo(root);
    if (!d) return;
    NSString *name = d[@"t"];
    __weak DMFinderWindow *ws = self;
    UIAction *(^A)(NSString *, NSString *, void (^)(void)) = ^UIAction *(NSString *t, NSString *img, void (^h)(void)) { return [UIAction actionWithTitle:t image:img ? [UIImage systemImageNamed:img] : nil identifier:nil handler:^(UIAction *a) { h(); }]; };
    NSMutableArray *groups = [NSMutableArray array];
    [groups addObject:[UIMenu menuWithTitle:@"" image:nil identifier:nil options:UIMenuOptionsDisplayInline children:@[
        A(@"Open", nil, ^{ [ws go:root]; }), A(@"Open in New Window", nil, ^{ DMFinderOpen(root, YES); }) ]]];
    [groups addObject:[UIMenu menuWithTitle:@"" image:nil identifier:nil options:UIMenuOptionsDisplayInline children:@[
        A(@"Get Info", @"info.circle", ^{ DMFinderItem *it = DMFinderItemFor(root); if (it) [ws getInfo:it]; }) ]]];
    if (DMDriveCanEject()) {
        UIAction *ej = A([NSString stringWithFormat:@"Eject “%@”", name], @"eject", ^{ DMDriveEject(root, name); });
        if (DMDriveEjecting(root)) ej.attributes = UIMenuElementAttributesDisabled;
        [groups addObject:[UIMenu menuWithTitle:@"" image:nil identifier:nil options:UIMenuOptionsDisplayInline children:@[ej]]];
    }
    DM_FEATURE_MARK("finder-sidebar-drive-menu");
    DMFinderShowMenu([UIMenu menuWithTitle:@"" children:groups], sp);
    DMLog([NSString stringWithFormat:@"[finder] a drive's menu in the sidebar: %@", name]);
}
- (void)dm_reloadSidebar { [_sidebar reloadData]; }
// The menu of a hold that stayed still, or of a pointer's secondary click: a Mac menu of our own at the finger / pointer, with the same items the
// long-press menu had (the menu interaction's own UIMenu). UIKit's menu took the finger over the moment it opened -- our press was cancelled,
// and a hold that then moved slid through the menu's rows instead of lifting the item (iPad 2 30 Sep); ours leaves the press alone: a move
// after it opened still lifts the item (-dm_dragPress: closes the menu then).
- (UIMenu *)dm_menuIn:(UIView *)v at:(CGPoint)loc of:(DMFinderItem *)item {   // (item: nil for the folder's own menu)
    UIContextMenuInteraction *cmi = nil;
    for (id<UIInteraction> i in v.interactions) if ([i isKindOfClass:[UIContextMenuInteraction class]]) cmi = (UIContextMenuInteraction *)i;
    if (!cmi) return nil;
    _menuByHold = YES; _menuItem = item;
    UIContextMenuConfiguration *c = [self contextMenuInteraction:cmi configurationForMenuAtLocation:loc];
    _menuByHold = NO; _menuItem = nil;
    UIContextMenuActionProvider ap = nil;
    @try { ap = [c valueForKey:@"actionProvider"]; } @catch (NSException *e) {}
    return ap ? ap(@[]) : nil;
}
// path: the item that was pressed (nil: the empty space). It was looked up by its place, 0.45 s after the press: a file that came into the folder meanwhile had moved
// the rows, and Move to Trash or Share in the menu was about another file (817). Gone by now: no menu.
- (void)dm_menuByHoldIn:(UIView *)v at:(CGPoint)loc of:(NSString *)path {
    DMFinderItem *held = nil;
    if (path) for (DMFinderItem *x in _items) if ([x.path isEqualToString:path]) { held = x; break; }
    if (path && !held) { DMLog(@"[finder] hold: the item pressed is no longer here: no menu"); return; }
    if (held && ![self dm_isSelected:held]) [self dm_setSelection:@[held.path] anchor:held.path];   // (it becomes the selection, unless it is already part of it -- as a Mac's right click)
    UIMenu *m = [self dm_menuIn:v at:loc of:held];
    if (!m) { DMLog(@"[finder] hold: no menu here"); return; }
    UIView *cell = _dragCell;
    if (cell) [UIView animateWithDuration:0.15 animations:^{ cell.transform = CGAffineTransformIdentity; }];
    DMFinderShowMenu(m, [v convertPoint:loc toCoordinateSpace:v.window.screen.coordinateSpace]);
    DMLog(@"[finder] held still: the menu opened");
}
// A pointer's secondary click (1.8.8.1, B63): the menu a hold opens there, at the pointer, as a Mac's right click opens it -- an item's (the item
// selected first, unless it is part of the selection), the folder's on its empty space, a drive's in the sidebar. UIKit asks the window's context
// menu interaction for a configuration as the button goes down (-contextMenuInteraction:configurationForMenuAtLocation:, which answers nil, so
// UIKit's own menu never opens); DMNativeTakeSecondaryPress tells that press from a finger's or a primary click's, once. Ours opens right after,
// when UIKit is done with the press, as the desktop's does.
- (void)dm_secondaryClickIn:(UIView *)v at:(CGPoint)loc {
    if (!DMNativeTakeSecondaryPress(v)) return;   // (a finger's press, a primary click: their menus come from our hold, -dm_dragPress:)
    DM_FEATURE_MARK("finder-secondary-click");
    CGPoint sp = [v convertPoint:loc toCoordinateSpace:v.window.screen.coordinateSpace];
    __weak DMFinderWindow *ws = self;
    if (v == _sidebar) {
        NSIndexPath *ip = [_sidebar indexPathForRowAtPoint:loc];
        NSDictionary *row = ip && ip.section < (NSInteger)_places.count && ip.row < (NSInteger)[_places[ip.section][@"rows"] count] ? _places[ip.section][@"rows"][ip.row] : nil;
        if (![row[@"drive"] boolValue]) return;   // (the other places have no menu of their own, as with a hold)
        NSString *root = row[@"p"];
        dispatch_async(dispatch_get_main_queue(), ^{ DMFinderWindow *s = ws; if (s && !s.hidden && s.window) [s dm_sideMenuForDrive:root at:sp]; });
        return;
    }
    if ((v != _list && v != _grid) || _dragLifted) return;
    if (_renameField && CGRectContainsPoint(_renameField.frame, loc)) return;   // (in the name being edited: the field's own menu, as a click there is the field's)
    [self dm_endRename:YES];   // (elsewhere: the new name is kept, as a hold or a click elsewhere keeps it)
    DMFinderItem *it = [self itemAt:loc in:v];
    if (it && ![self dm_isSelected:it]) [self dm_setSelection:@[it.path] anchor:it.path];
    UIMenu *m = [self dm_menuIn:v at:loc of:it];
    if (!m) return;
    DMLog([NSString stringWithFormat:@"[finder] secondary click: %@ menu", it ? @"an item's" : @"the folder's"]);
    dispatch_async(dispatch_get_main_queue(), ^{ DMFinderWindow *s = ws; if (s && !s.hidden && s.window) DMFinderShowMenu(m, sp); });
}
// The long-press menu's preview: the item's own row or icon, not the whole list (the default lifted the whole Finder page)
- (UITargetedPreview *)dm_previewFor:(UIContextMenuInteraction *)i config:(UIContextMenuConfiguration *)c {
    NSIndexPath *ip = (NSIndexPath *)c.identifier;
    if (![ip isKindOfClass:[NSIndexPath class]]) return nil;
    UIView *cell = i.view == _list ? [_list cellForRowAtIndexPath:ip] : [_grid cellForItemAtIndexPath:ip];
    if (!cell) return nil;
    UIPreviewParameters *pp = [UIPreviewParameters new];
    pp.visiblePath = [UIBezierPath bezierPathWithRoundedRect:cell.bounds cornerRadius:8.0];
    return [[UITargetedPreview alloc] initWithView:cell parameters:pp];
}
- (UITargetedPreview *)contextMenuInteraction:(UIContextMenuInteraction *)i previewForHighlightingMenuWithConfiguration:(UIContextMenuConfiguration *)c { return [self dm_previewFor:i config:c]; }
- (UITargetedPreview *)contextMenuInteraction:(UIContextMenuInteraction *)i previewForDismissingMenuWithConfiguration:(UIContextMenuConfiguration *)c { return [self dm_previewFor:i config:c]; }
@end
static NSSet<NSString *> *DMFinderShownFolders(void) {
    NSMutableSet<NSString *> *shown = [NSMutableSet set];
    for (DMNativeWindow *w in DMNativeWindowsEverywhere()) if ([w isKindOfClass:[DMFinderWindow class]]) [(DMFinderWindow *)w dm_addListedPathsTo:shown];
    return shown;
}
static void DMFinderSizeDone(NSString *path, int state, const void *owner) {   // (every Finder and Quick Look window: the folder may be shown in several)
    for (DMNativeWindow *w in DMNativeWindowsEverywhere()) {
        if (state == MSBD_FS_CANCELLED && (__bridge const void *)w == owner) continue;   // (its own walk, stopped as it closed or left the folder: not asked again)
        if ([w isKindOfClass:[DMFinderWindow class]]) [(DMFinderWindow *)w dm_folderSizeDone:path state:state];
        else if ([w isKindOfClass:[DMQuickLookWindow class]]) [(DMQuickLookWindow *)w dm_folderSizeDone:path state:state];
    }
}
static void DMFinderSortChanged(void) {   // (Finder's settings changed -- DMFinderApplyPref: Keep Folders on Top sorts every window again)
    BOOL was = gFinderFoldersOnTop, read = gFinderSortRead;
    DMFinderSortReadPrefs();
    if (read && was == gFinderFoldersOnTop) return;
    DMLog([NSString stringWithFormat:@"[finder] Keep Folders on Top %@", gFinderFoldersOnTop ? @"on" : @"off"]);
    for (DMNativeWindow *w in DMNativeWindowsEverywhere()) if ([w isKindOfClass:[DMFinderWindow class]]) [(DMFinderWindow *)w dm_sortAgain];
}

// ---- Finder's file operations outside a Finder window ---------------------------------------------------------------------------------------
// A drag out of the Dock's Downloads stack, a drop on that stack, the desktop's own files (DMDesktop): the same operations as in a Finder window
// -- the policy (DMFinderCanChange / DMFinderCanWriteInto, a sheet says no), Undo, free names, every window showing a changed folder refreshed --
// run by one Finder window that is never shown. Its questions and errors come as a dialog of our own over everything, like the menus' questions.
static void DMFinderLooseSheet(NSString *title, NSString *message, NSString *action, BOOL destructive, void (^then)(NSString *text), void (^cancel)(void)) {
    UIView *host = DMMenuHost();
    if (!host) { DMLog([NSString stringWithFormat:@"[finder] no place for the question \"%@\"", title]); if (cancel) cancel(); return; }
    BOOL single = !action.length;   // (no action of its own: OK alone, whatever OK is called)
    UIControl *o = DMMakeOverlay(host, 0.30);
    const CGFloat W = 300.0, pad = 20.0, buttonH = 46.0;
    UILabel *t = [UILabel new];
    t.text = title; t.font = [UIFont systemFontOfSize:17.0 weight:UIFontWeightSemibold]; t.textColor = [UIColor labelColor];
    t.textAlignment = NSTextAlignmentCenter; t.numberOfLines = 0;
    t.accessibilityTraits = UIAccessibilityTraitHeader;   // (read first; the escape gesture answers as Cancel does -- OK when it is the only button: 1.3.7)
    UILabel *m = [UILabel new];
    m.text = message; m.font = [UIFont systemFontOfSize:13.0]; m.textColor = [UIColor secondaryLabelColor];
    m.textAlignment = NSTextAlignmentCenter; m.numberOfLines = 0;
    CGSize ts = [t sizeThatFits:CGSizeMake(W - 2 * pad, CGFLOAT_MAX)], ms = message.length ? [m sizeThatFits:CGSizeMake(W - 2 * pad, CGFLOAT_MAX)] : CGSizeZero;
    CGFloat y = 20.0;
    t.frame = CGRectMake(pad, y, W - 2 * pad, ts.height); y += ts.height + 6.0;
    m.frame = CGRectMake(pad, y, W - 2 * pad, ms.height); y += ms.height + 14.0;
    UIVisualEffectView *box = DMMakeBlur(14.0);
    box.frame = CGRectMake(0, 0, W, y + buttonH);
    box.center = CGPointMake(CGRectGetMidX(o.bounds), CGRectGetMidY(o.bounds));
    box.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin | UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleBottomMargin;
    [box.contentView addSubview:t]; [box.contentView addSubview:m];
    UIView *hLine = [[UIView alloc] initWithFrame:CGRectMake(0, y, W, 0.5)]; hLine.backgroundColor = [UIColor separatorColor]; [box.contentView addSubview:hLine];
    void (^ok)(void) = ^{ DMCloseOverlay(); if (then) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ then(nil); }); };
    void (^no)(void) = ^{ DMCloseOverlay(); if (cancel) cancel(); };
    objc_setAssociatedObject(o, kOverlayEscapeKey, single ? ok : no, OBJC_ASSOCIATION_COPY_NONATOMIC);
    UIColor *actionColor = destructive ? [UIColor systemRedColor] : [UIColor systemBlueColor];
    if (single) [box.contentView addSubview:DMDialogButton(action.length ? action : @"OK", YES, actionColor, CGRectMake(0, y, W, buttonH), ok)];
    else {
        UIView *vLine = [[UIView alloc] initWithFrame:CGRectMake(W / 2.0, y, 0.5, buttonH)]; vLine.backgroundColor = [UIColor separatorColor]; [box.contentView addSubview:vLine];
        [box.contentView addSubview:DMDialogButton(@"Cancel", NO, [UIColor systemBlueColor], CGRectMake(0, y, W / 2.0, buttonH), no)];
        [box.contentView addSubview:DMDialogButton(action, YES, actionColor, CGRectMake(W / 2.0, y, W / 2.0, buttonH), ok)];
    }
    [o addSubview:box];
    box.alpha = 0.0;
    [UIView animateWithDuration:0.12 animations:^{ box.alpha = 1.0; }];
    DMLog([NSString stringWithFormat:@"[finder] question outside a window: \"%@\"", title]);
}
static void DMFinderSayQuietly(NSString *title, NSString *message, NSString *action, BOOL destructive, void (^then)(NSString *text), void (^cancel)(void));   // (FinderEdit.h)
@implementation DMFinderOpsHost
- (void)sheetTitle:(NSString *)title message:(NSString *)message field:(NSString *)field action:(NSString *)action destructive:(BOOL)destructive then:(void (^)(NSString *text))then {
    [self sheetTitle:title message:message field:field action:action destructive:destructive then:then cancel:nil];
}
- (void)sheetTitle:(NSString *)title message:(NSString *)message field:(NSString *)field action:(NSString *)action destructive:(BOOL)destructive then:(void (^)(NSString *text))then cancel:(void (^)(void))cancel {
    if (field) DMLog(@"[finder] a question with a text field outside a window: shown without the field");   // (none of the operations used here asks for text)
    if (gNativeQuiet || MSBDKeysLocked()) DMFinderSayQuietly(title, message, action, destructive, then, cancel);   // (the user is in an app by now, or types, or the iPad is locked: not over that, 817)
    else DMFinderLooseSheet(title, message, action, destructive, then, cancel);
}
- (BOOL)hasSheet { return NO; }
- (void)refresh {}   // (no list of its own: DMFinderRefreshFolders refreshes the windows, the desktop watches its folder)
- (void)dm_selectPathsWhenListed:(NSArray<NSString *> *)paths { if (self.madeItems) self.madeItems(paths); }
- (void)show {}      // (never on the screen)
- (void)activate {}
@end
static DMFinderWindow *DMFinderOps(void) {
    static DMFinderOpsHost *host;
    if (!host) { host = [[DMFinderOpsHost alloc] initWithTitle:@"Finder" frame:CGRectMake(0, 0, 600, 400)]; host.path = DMFinderOnMyIPad() ?: @"/var/mobile/Documents"; }
    return host;
}

// ---- drags that start in the Dock's Downloads stack (dock/Downloads.m, the Dock's library: it finds these with dlsym) ----------------------------
// The stack's items are carried by Finder's own drag: into a Finder window (moved, or copied with Option / from a read-only place), onto an app's
// window (handed over, a copy), onto the desktop. Begin answers NO when Finder is off or an item is gone: the stack then keeps the touch.
static __weak DMFDrag *gFDStack;   // (the drag that came out of the stack: DMFDIs)
__attribute__((visibility("default"))) BOOL MSBDFinderDragBeginPaths(NSArray<NSString *> *paths, CGPoint sp, CGRect from, UIScreen *screen) {   // (screen: the stack's, whose points sp is in)
    if (!gFinderOn || ![paths isKindOfClass:[NSArray class]] || !paths.count) return NO;
    DM_FEATURE_MARK("finder-drag-from-downloads-stack");
    NSMutableArray *items = [NSMutableArray array];
    for (NSString *p in paths) { DMFinderItem *it = [p isKindOfClass:[NSString class]] ? DMFinderItemFor(p) : nil; if (!it) return NO; [items addObject:it]; }
    gFDFromRect = from;
    DMFinderDragBegin(DMFinderOps(), items, sp);
    gFDScreen = screen; gFDStack = gFD;
    return gFD != nil && !gFD.finished;
}
__attribute__((visibility("default"))) void MSBDFinderDragMoveTo(CGPoint sp, BOOL option) { if (DMFDIs(gFDStack)) DMFinderDragMove(sp, option); }
__attribute__((visibility("default"))) void MSBDFinderDragEndAt(CGPoint sp, BOOL drop, BOOL option) { if (DMFDIs(gFDStack)) DMFinderDragEnd(sp, drop, option); }

#include "FinderArchive.h"
#include "FinderEdit.h"
#if DEBUG
#include "../common/CallsTry.h"
static void DMFinderCallsTry(void) { dispatch_async(DMFinderFileQueue(), ^{ if (MSBDArchReady()) MSBDCallsTry(MSBDArchFolder(), ^(NSString *line) { DMLog([@"[finder] " stringByAppendingString:line]); }); else DMLog(@"[finder] calls: no folder"); }); }
#endif

// ---- an item's menu in the Dock's Downloads stack (dock/Downloads.m: it finds these with dlsym) ---------------------------------------------
// 1.8.8.1 (KT 21 Nov: "the items should be able to be shared easily etc by the long press finger or the trackpad menu"): a stack item's menu, as a
// Mac's Downloads stack has one, with Finder's own rows for one item -- Open (the stack's own, as its tap), Quick Look, Show in Enclosing Folder; Get
// Info, Rename, Share; Move to Trash --, drawn as Finder's menus are (DMFinderShowMenuIn), in the menu window over everything on the stack's own
// display, at the finger or the pointer. Every row but Open closes the stack first. Share is Finder's (the apps that take files, the way a drop on
// their window hands them over): the system share sheet cannot be shown from SpringBoard's windows (the note at -showInfo:sizeText:).
// Which rows, and which are greyed: plain C (tools/test-downloadsstack.sh runs it), Finder's rules for one item in its window's menu -- Quick Look for
// a file (none for a folder), Share for a file or an app that is not an iCloud placeholder (greyed with no app that takes files, as the
// desktop's), Rename and Move to Trash greyed where Finder may not change the item.
enum { kDMFSMDivider = 0, kDMFSMOpen, kDMFSMQuickLook, kDMFSMEnclosing, kDMFSMInfo, kDMFSMRename, kDMFSMShare, kDMFSMTrash };
enum { kDMFSMDir = 1, kDMFSMApp = 2, kDMFSMCloud = 4, kDMFSMCanChange = 8, kDMFSMShareApps = 16 };
// (rows / usable: at most cap of them are written; the count of rows is returned, kDMFSMDivider between the groups)
static int DMFinderStackMenuRows(unsigned what, int *rows, int *usable, int cap) {
    int n = 0;
#define DMFSM_ROW(r, u) do { if (rows && usable && n < cap) { rows[n] = (r); usable[n] = (u) ? 1 : 0; } n++; } while (0)
    DMFSM_ROW(kDMFSMOpen, 1);
    if (!(what & kDMFSMDir)) DMFSM_ROW(kDMFSMQuickLook, 1);
    DMFSM_ROW(kDMFSMEnclosing, 1);
    DMFSM_ROW(kDMFSMDivider, 0);
    DMFSM_ROW(kDMFSMInfo, 1);
    DMFSM_ROW(kDMFSMRename, what & kDMFSMCanChange);
    if ((!(what & kDMFSMDir) || (what & kDMFSMApp)) && !(what & kDMFSMCloud)) DMFSM_ROW(kDMFSMShare, what & kDMFSMShareApps);
    DMFSM_ROW(kDMFSMDivider, 0);
    DMFSM_ROW(kDMFSMTrash, what & kDMFSMCanChange);
#undef DMFSM_ROW
    return n;
}
static const char *DMFinderStackMenuTitle(int row) {
    switch (row) {
        case kDMFSMOpen: return "Open";
        case kDMFSMQuickLook: return "Quick Look";
        case kDMFSMEnclosing: return "Show in Enclosing Folder";
        case kDMFSMInfo: return "Get Info";
        case kDMFSMRename: return "Rename";
        case kDMFSMShare: return "Share";
        case kDMFSMTrash: return "Move to Trash";
        default: return "";
    }
}
// Show in Enclosing Folder, and Rename: a Finder window on the item's folder -- one that shows it already (listed again), else a new one --, the item
// selected once the folder is listed; for Rename its name is then edited in place, as Finder's Rename does (-dm_beginInlineRename:).
// The Finder window in front where something was just asked for: on the display a click there is a moment old on, else on the iPad (646).
static DMFinderWindow *DMFinderFrontAsked(void) {
#if MSBD_EXT15
    if (DM_DISPDESK && MSBDDeskAsked()) return (DMFinderWindow *)MSBDDisplayFinderFront();
#endif
    return DMFinderFront();
}
static void DMFinderStackReveal(NSString *path, BOOL rename) {
    if (!gFinderOn || DMGARefuses(@"Finder window")) return;
    DMFinderItem *it = DMFinderItemFor(path);
    if (!it) { DMLog(@"[finder] Downloads stack: the item is gone, no window"); return; }
    NSString *folder = it.path.stringByDeletingLastPathComponent;
    DMFinderWindow *f = nil;
    NSArray<DMNativeWindow *> *all = gNativeWindows;
#if MSBD_EXT15
    if (DM_DISPDESK && MSBDDeskAsked()) all = MSBDDisplayWinList();   // (from the stack of a display's Dock: its own windows, and a new one opens there)
#endif
    for (DMNativeWindow *w in [all reverseObjectEnumerator]) if ([w isKindOfClass:[DMFinderWindow class]] && [((DMFinderWindow *)w).path isEqualToString:folder]) { f = (DMFinderWindow *)w; break; }
    if (f) { [f show]; [f dm_selectPathsWhenListed:@[it.path]]; [f refresh]; }
    else { DMFinderOpen(folder, YES); f = DMFinderFrontAsked(); if (![f.path isEqualToString:folder]) f = nil; [f dm_selectPathsWhenListed:@[it.path]]; }
    if (rename && f) [f dm_renameWhenListed:it.path];
    DMLog([NSString stringWithFormat:@"[finder] Downloads stack: %@ in %@ Finder window", rename ? @"Rename" : @"Show in Enclosing Folder", f ? @"a" : @"no"]);
}
static __weak UIView *gFinderStackMenu;   // (that menu's catch-all, while it is open)
// The menu for the item at path, at sp on from's screen. open: the stack's own Open; closeStack: closes the stack (every other row runs it first).
// NO: Finder is off, Guided Access runs, the item is gone, or there is no place for a menu -- the stack then does what it did.
__attribute__((visibility("default"))) BOOL MSBDFinderStackItemMenu(NSString *path, CGPoint sp, UIView *from, dispatch_block_t open, dispatch_block_t closeStack) {
    if (!gFinderOn || ![path isKindOfClass:[NSString class]] || !path.length || DMGARefuses(@"a Downloads stack item's menu")) return NO;
    DMFinderItem *it = DMFinderItemFor(path);
    if (!it) return NO;
    UIView *host = (UIView *)DMExtMenuWindowFor(from) ?: DMMenuHost();   // (the stack on a TV's Dock: the TV's menu window)
    if (!host) return NO;
    DM_FEATURE_MARK("finder-downloads-stack-menu");
    NSString *folder = it.path.stringByDeletingLastPathComponent;
    NSArray<NSString *> *apps = DMFinderShareApps();
    unsigned what = (it.dir ? kDMFSMDir : 0) | (DMFDIsApp(it) ? kDMFSMApp : 0) | (it.cloud ? kDMFSMCloud : 0) | (DMFinderCanChange(it.path) ? kDMFSMCanChange : 0) | (apps.count ? kDMFSMShareApps : 0);
    int rows[16] = {0}, usable[16] = {0};
    int n = MIN(DMFinderStackMenuRows(what, rows, usable, 16), 16);
    dispatch_block_t close = closeStack ?: ^{};
    UIAction *(^A)(int, NSString *, void (^)(void)) = ^UIAction *(int row, NSString *img, void (^h)(void)) {
        return [UIAction actionWithTitle:@(DMFinderStackMenuTitle(row)) image:img ? [UIImage systemImageNamed:img] : nil identifier:nil handler:^(UIAction *a) { h(); }];
    };
    NSMutableArray *groups = [NSMutableArray array], *group = [NSMutableArray array];
    for (int k = 0; k <= n; k++) {
        if (k == n || rows[k] == kDMFSMDivider) {
            if (group.count) [groups addObject:[UIMenu menuWithTitle:@"" image:nil identifier:nil options:UIMenuOptionsDisplayInline children:group]];
            group = [NSMutableArray array];
            continue;
        }
        UIMenuElement *e = nil;
        int r = rows[k];
        if (r == kDMFSMOpen) e = A(r, nil, ^{ if (open) open(); });   // (the stack's own: it closes the stack as it opens the item)
        else if (r == kDMFSMQuickLook) e = A(r, @"eye", ^{ close(); DMQuickLookOpen(it.path); });
        else if (r == kDMFSMEnclosing) e = A(r, @"folder", ^{ close(); DMFinderStackReveal(it.path, NO); });
        else if (r == kDMFSMInfo) e = A(r, @"info.circle", ^{ close(); DMFinderWindow *ops = DMFinderOps(); ops.path = folder; [ops getInfo:it]; });
        else if (r == kDMFSMRename) e = A(r, @"pencil", ^{ close(); DMFinderStackReveal(it.path, YES); });
        else if (r == kDMFSMShare) {
            NSMutableArray *targets = [NSMutableArray array];
            if (usable[k]) for (NSString *b in apps)
                [targets addObject:[UIAction actionWithTitle:DMCall(DMProxyForBundle(b), @"localizedName") ?: b image:nil identifier:nil handler:^(UIAction *x) { close(); DMFinderShareTo(@[it], b, DMFinderOps()); }]];
            e = targets.count ? [UIMenu menuWithTitle:@(DMFinderStackMenuTitle(r)) image:[UIImage systemImageNamed:@"square.and.arrow.up"] identifier:nil options:0 children:targets]
                              : A(r, @"square.and.arrow.up", ^{});
        } else if (r == kDMFSMTrash) e = A(r, @"trash", ^{ close(); DMFinderWindow *ops = DMFinderOps(); ops.path = folder; [ops dm_trashItems:@[it.path]]; });
        if (!e) continue;
        if ([e isKindOfClass:[UIAction class]]) ((UIAction *)e).attributes = !usable[k] ? UIMenuElementAttributesDisabled : r == kDMFSMTrash ? UIMenuElementAttributesDestructive : 0;
        [group addObject:e];
        if (r == kDMFSMOpen) { UIMenu *ow = DMFinderOpenWithMenu(it, DMFinderOps(), close); if (ow) [group addObject:ow]; }   // (B67: the apps that open the file, after Open, as in Finder's own menu; its rows close the stack first)
        if (r == kDMFSMOpen) { UIAction *in = DMFinderInstallAction(it, DMFinderOps(), close); if (in) [group addObject:in]; }   // (an .ipa, 1.9.4)
    }
    DMFinderShowMenuIn(host, [UIMenu menuWithTitle:@"" children:groups], sp);
    gFinderStackMenu = gOverlay;
    DMLog([NSString stringWithFormat:@"[finder] Downloads stack: an item's menu (%d rows, %@)", n, gOverlay ? @"open" : @"not shown"]);
    return gOverlay != nil;
}
__attribute__((visibility("default"))) BOOL MSBDFinderStackMenuIsOpen(void) { UIView *o = gFinderStackMenu; return o && o == gOverlay && o.superview; }
__attribute__((visibility("default"))) void MSBDFinderStackMenuClose(void) { if (MSBDFinderStackMenuIsOpen()) DMCloseOverlay(); }
// The Dock's Downloads stack (Stack Style Mac): its Open in Finder -- a Finder window on the stack's folder. NO: Finder is off, Guided Access
// runs, or the folder is not there; the stack then opens the folder as its folder buttons do.
__attribute__((visibility("default"))) BOOL MSBDFinderStackOpenFolder(NSString *path) {
    if (!gFinderOn || ![path isKindOfClass:[NSString class]] || !path.length || DMGARefuses(@"Finder window")) return NO;
    BOOL dir = NO;
    if (![[NSFileManager defaultManager] fileExistsAtPath:path isDirectory:&dir] || !dir) return NO;
    DM_FEATURE_MARK("finder-downloads-stack-open");
    DMFinderOpen(path, YES);
    DMLog(@"[finder] Downloads stack: Open in Finder");
    return YES;
}

// ---- opening Finder -------------------------------------------------------------------------------------------------------------------------
// A new Finder window (File > New Finder Window, the Go menu with nothing open), or the front one showing `path`.
// Drives plugged in or out: the kernel's file system events (a kqueue EVFILT_FS: VQ_MOUNT / VQ_UNMOUNT, what the Mac's disk arbitration listens
// to) -- no polling. Every Finder window then shows the drives connected now (DMFinderSidebar), at once, without a respring.
static NSArray<NSString *> *gFinderDrivesShown;
static void DMFinderDrivesCheck(NSString *why) {
    DMFinderDrivesForget();
    NSArray *drives = DMFinderDrives();
    NSMutableArray *paths = [NSMutableArray array];   // (each drive's folder and name: a name read only on a later look shows too)
    for (NSDictionary *d in drives) [paths addObject:[NSString stringWithFormat:@"%@\t%@", d[@"p"], d[@"t"]]];
    if (gFinderDrivesShown && [paths isEqualToArray:gFinderDrivesShown]) return;
    BOOL first = gFinderDrivesShown == nil;
    gFinderDrivesShown = paths;
    NSMutableArray *desc = [NSMutableArray array];
    for (NSDictionary *d in drives) [desc addObject:[NSString stringWithFormat:@"%@/%@ (%@ via %@%@)", [d[@"p"] stringByDeletingLastPathComponent].lastPathComponent, d[@"t"], [d[@"from"] componentsSeparatedByString:@"/"].firstObject, d[@"type"], [d[@"fat"] boolValue] ? @", FAT: 4 GB file limit" : @""]];
    DMLog([NSString stringWithFormat:@"[finder] drives (%@): %lu connected%@%@", why, (unsigned long)drives.count, drives.count ? @": " : @"", [desc componentsJoinedByString:@"; "]]);
    DMDockTrashDrivesChanged();   // (the Dock's Trash: a drive's Trash is counted, or no longer)
    DMDeskVolDrivesChanged(drives, first);
    if (first) return;
    DMDriveGoneWindows();
    for (DMNativeWindow *w in DMNativeWindowsEverywhere()) if ([w isKindOfClass:[DMFinderWindow class]]) [(DMFinderWindow *)w dm_drivesChanged];
}
// The second signal: LiveFiles and its provider folders are watched too (a volume's folder appears there when a drive is mounted, and goes when
// it is unmounted). Either signal leads to the same check, which only acts on a real change.
static NSMutableDictionary<NSString *, dispatch_source_t> *gFinderLiveWatch;
static void DMFinderWatchLiveFolders(void) {
    if (!gFinderLiveWatch) gFinderLiveWatch = [NSMutableDictionary dictionary];
    NSMutableArray *dirs = [NSMutableArray arrayWithObject:kFinderLiveFiles];
    for (NSString *f in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:kFinderLiveFiles error:nil]) {
        NSString *d = [kFinderLiveFiles stringByAppendingPathComponent:f]; BOOL isDir = NO;
        if ([[NSFileManager defaultManager] fileExistsAtPath:d isDirectory:&isDir] && isDir) [dirs addObject:d];
    }
    for (NSString *d in gFinderLiveWatch.allKeys) if (![dirs containsObject:d]) { dispatch_source_cancel(gFinderLiveWatch[d]); [gFinderLiveWatch removeObjectForKey:d]; }
    for (NSString *d in dirs) {
        if (gFinderLiveWatch[d]) continue;
        int fd = open(d.fileSystemRepresentation, O_EVTONLY);
        if (fd < 0) continue;
        dispatch_source_t src = dispatch_source_create(DISPATCH_SOURCE_TYPE_VNODE, (uintptr_t)fd, DISPATCH_VNODE_WRITE | DISPATCH_VNODE_DELETE | DISPATCH_VNODE_RENAME | DISPATCH_VNODE_LINK | DISPATCH_VNODE_REVOKE, dispatch_get_main_queue());
        if (!src) { close(fd); continue; }
        dispatch_source_set_event_handler(src, ^{
            static BOOL pending; if (pending) return; pending = YES;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                pending = NO;
                DMFinderWatchLiveFolders();   // (a provider folder may have come or gone)
                DMFinderDrivesCheck(@"LiveFiles changed");
            });
        });
        dispatch_source_set_cancel_handler(src, ^{ close(fd); });
        dispatch_resume(src);
        gFinderLiveWatch[d] = src;
    }
}
static void DMFinderWatchDrives(void) {
    static dispatch_source_t src; static dispatch_once_t once;
    dispatch_once(&once, ^{
        DMFinderDrivesCheck(@"start");
        DMFinderWatchLiveFolders();
        int kq = kqueue();
        if (kq < 0) { DMLog(@"[finder] drives: no kqueue -- drives show when a Finder window opens"); return; }
        struct kevent ev; EV_SET(&ev, 0, EVFILT_FS, EV_ADD | EV_CLEAR, 0, 0, NULL);
        if (kevent(kq, &ev, 1, NULL, 0, NULL) < 0) { DMLog([NSString stringWithFormat:@"[finder] drives: file system events unavailable (%d)", errno]); close(kq); return; }
        src = dispatch_source_create(DISPATCH_SOURCE_TYPE_READ, (uintptr_t)kq, 0, dispatch_get_main_queue());
        static BOOL pending;
        dispatch_source_set_event_handler(src, ^{
            struct kevent got[8]; struct timespec zero = {0, 0}; uint32_t flags = 0;
            int n = kevent(kq, NULL, 0, got, 8, &zero);
            for (int i = 0; i < n; i++) flags |= (uint32_t)got[i].fflags;
            DMLog([NSString stringWithFormat:@"[finder] drives: file system event 0x%x", flags]);   // (rare: a mount or unmount anywhere)
            DMFinderWatchLiveFolders();
            if (!(flags & (VQ_MOUNT | VQ_UNMOUNT | VQ_DEAD | VQ_NOTRESP | VQ_UPDATE)) || pending) return;
            pending = YES;   // (a plug-in mounts in steps: read once things settle, and again a little later)
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                pending = NO;
                DMFinderDrivesCheck(flags & VQ_MOUNT ? @"mounted" : flags & VQ_UNMOUNT ? @"unmounted" : @"changed");
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMFinderDrivesCheck(@"settled"); });
            });
        });
        dispatch_source_set_cancel_handler(src, ^{ close(kq); });
        dispatch_resume(src);
    });
}
static DMFinderWindow *DMFinderFront(void) {
    for (DMNativeWindow *w in [gNativeWindows reverseObjectEnumerator]) if ([w isKindOfClass:[DMFinderWindow class]]) return (DMFinderWindow *)w;
    return nil;
}
// The menu bar's Finder menus (File, View, Go's Finder rows; StatusBar.x) are Finder's own: there while Finder is the app the bar names, a Finder
// window or Finder's Quick Look active -- TextEdit, Activity Monitor and Display Settings are native windows too, but none of Finder's. They act
// on the Finder window they were opened for while it is still open and not minimized, never on one behind another app's window: with TextEdit
// active, File > Close Window closed the Finder window behind it, even a minimized one, and Go > Back moved a hidden one (audit M7 of 1.8.7.2).
static BOOL DMFinderNamedInBar(void) {
    DMNativeWindow *a = DMNativeActiveApp();
    return [a isKindOfClass:[DMFinderWindow class]] || [a isKindOfClass:[DMQuickLookWindow class]];
}
static BOOL DMFinderMenuCanAct(DMFinderWindow *f) { return f && !f.hidden && [gNativeWindows indexOfObjectIdenticalTo:f] != NSNotFound; }   // (away on another desktop: out of the list)
// The Finder window those menus act on: the active one, or the one the active Quick Look window was opened from; nil for anything else (Quick Look
// from the desktop, another native window, none) -- their rows are greyed then.
static DMFinderWindow *DMFinderMenuWindow(void) {
    DMNativeWindow *a = DMNativeActiveApp();
    id w = [a isKindOfClass:[DMQuickLookWindow class]] ? (id)((DMQuickLookWindow *)a).browser : a;
    return [w isKindOfClass:[DMFinderWindow class]] && DMFinderMenuCanAct((DMFinderWindow *)w) ? (DMFinderWindow *)w : nil;
}
static void DMFinderOpen(NSString *path, BOOL newWindow) {
    DM_FEATURE_MARK("finder-window");
    if (!gFinderOn) { DMLog(@"[finder] Finder is switched off in Settings: no window"); return; }
    if (DMGARefuses(@"Finder window")) return;   // (its files open other apps; Guided Access does not know our windows: 1.3.7, audit M-7)
    DMFinderWindow *f = newWindow ? nil : DMFinderFront();
#if MSBD_EXT15
    if (DM_DISPDESK && !newWindow && MSBDDeskAsked()) f = (DMFinderWindow *)MSBDDisplayFinderFront();   // (asked on an external display: the Finder window in front there, or a new one, which opens there)
#endif
    if (!f) {
        CGRect d = DMNativeDesktop();
        CGFloat w = MIN(760.0, d.size.width - 40.0), h = MIN(500.0, d.size.height - 40.0);
        NSUInteger n = gNativeWindows.count;
        f = [[DMFinderWindow alloc] initWithTitle:@"Finder" frame:CGRectMake(CGRectGetMidX(d) - w / 2.0 + 24.0 * n, CGRectGetMidY(d) - h / 2.0 + 24.0 * n, w, h)];
    }
    [f show];
    [f go:path.length ? path : (DMFinderOnMyIPad() ?: @"/var/mobile/Documents")];
    DMFinderOpenWithIndex(NO);   // (Open With's apps read ahead, in the background: the window's first menu does not wait for them)
    DMLog([NSString stringWithFormat:@"[finder] window for %@ (%lu native windows)", path, (unsigned long)gNativeWindows.count]);
}

// ---- Finder in the Dock (dock/FinderIcon.m, the Dock's library) ------------------------------------------------------------------------------
// A tap on the Dock's Finder icon, like a Mac: Finder's open windows come forward (the front one active); none open but some minimized -> the
// last one comes back; none at all -> a new window. The long-press menu's New Finder Window is its own notification. How many Finder windows
// exist (open or minimized) is published as the state of ...finder.windows, for the Dock's running dot.
static void DMFinderDockTapped(void) {
    if (!gFinderOn || DMGARefuses(@"Finder (Dock icon)")) return;   // (no Finder while a Guided Access session runs: 1.3.7, audit M-7)
    DM_FEATURE_MARK("finder-dock-tap");
#if MSBD_EXT15
    if (DM_DISPDESK && MSBDDisplayFinderDockTapped()) return;   // (the Finder icon of an external display's Dock: Finder's windows there)
#endif
    NSMutableArray<DMNativeWindow *> *open = [NSMutableArray array], *mini = [NSMutableArray array];
    for (DMNativeWindow *w in gNativeWindows) if ([w isKindOfClass:[DMFinderWindow class]]) [(w.hidden || w.dm_wasMinimized) ? mini : open addObject:w];   // (one on its way into the Dock is put away)
    DMNativeWindow *asks = DMProgressAsking();
    if (open.count) { for (DMNativeWindow *w in open) [w.superview bringSubviewToFront:w]; [open.lastObject activate]; }
    if (asks && [gNativeWindows containsObject:asks]) DMProgressToFront();   // (a job waits for an answer there)
    else if (open.count) {}
    else if (mini.count) [mini.lastObject show];
    else if (gProgressWindow && gProgressWindow.dm_wasMinimized && [gNativeWindows containsObject:gProgressWindow]) DMProgressToFront();   // (only the progress window is in the Dock: it comes back, 817)
    else DMFinderOpen(nil, YES);
    DMLog([NSString stringWithFormat:@"[finder] Dock icon: %lu open, %lu minimized", (unsigned long)open.count, (unsigned long)mini.count]);
}
static void DMFinderPublishWindowCount(void) {
    static int token = 0; static uint64_t last = UINT64_MAX;
    if (!token && notify_register_check("com.besiktasliseba.macstatusbar.finder.windows", &token) != NOTIFY_STATUS_OK) { token = 0; return; }
    uint64_t n = 0; for (DMNativeWindow *w in gNativeWindows) if ([w isKindOfClass:[DMFinderWindow class]]) n++;
    if (n == last) return;
    last = n;
    notify_set_state(token, n);
    notify_post("com.besiktasliseba.macstatusbar.finder.windows");
}
static void DMOpenSettingsLink(NSString *link);   // (StatusBar.x: as Open Apps as Windows says)
// The Finder icon's "Remove from Dock": Finder never leaves the Dock (as on a Mac); a question says where it can be hidden instead.
static void DMFinderRemoveFromDockAsked(void) {
    DM_FEATURE_MARK("finder-remove-from-dock");
    if (DMGARefuses(@"Finder's Remove from Dock question")) return;
    UIView *host = DMMenuHost();
    if (!host) return;
    DMShowConfirm(host, @"Finder always stays in the Dock", @"You can hide it in Settings > Dock.", @"Open Settings", NO, ^{
        DMOpenSettingsLink(@"prefs:root=DOCK_MAGNIFICATION&path=FINDER");
    });
}
static void DMFinderDockInit(void) {
#ifdef MSBD_M11_UNIT_TEST
    extern int gMSBDTestFinderDockInits;
    gMSBDTestFinderDockInits++;
#endif
    static int t1, t2, t3;
    notify_register_dispatch("com.besiktasliseba.macstatusbar.finder.dock", &t1, dispatch_get_main_queue(), ^(int t) { DMFinderDockTapped(); });
    notify_register_dispatch("com.besiktasliseba.macstatusbar.finder.new", &t2, dispatch_get_main_queue(), ^(int t) { DMFinderOpen(nil, YES); });
    notify_register_dispatch("com.besiktasliseba.macstatusbar.finder.remove", &t3, dispatch_get_main_queue(), ^(int t) { if (gFinderOn) DMFinderRemoveFromDockAsked(); });
    DMDockTrashInit();   // (the Dock's Trash: its tap, Open and Empty Trash, and the bin's state -- DockTrash.h)
    DMFinderPublishWindowCount();
    DMFDSweep();   // (files staged for apps before a respring)
}

// ==== SECTION: FinderFolders ====
// FinderFolders.h -- Home Screen folders in the menu bar's Finder menu (1.7.9 item 3, KT 2 Nov 2026), included into StatusBar.x:
//  - a folder's Haptic Touch menu -- on a Home Screen page or in the Dock, iPadOS's own look or our Mac one -- has "Show in Finder Menu", and
//    "Remove from Finder Menu" once it is attached (DMFFMenuWithRow, from the icon menu hook, StatusBar.x ZetsuIconItems);
//  - the Finder menu lists the attached folders right after the jailbreak folder, in the order attached (DMFFRows); a tap opens the folder the way
//    the jailbreak folder's row does (DMOpenHomeFolder: its page shown, then the folder opened).
// The record is the folders' own identity (common/FinderFolders.h, Mac-tested): it survives renames, moves to other pages and resprings; a folder
// that is deleted drops out of the menu, and out of the record at its next change. The jailbreak folder (DMFindJailbreakFolderIcon) is in the
// menu by itself, as before: its own Haptic Touch menu has no row, and the menu never lists it twice.


// A method of exactly these types here (digits left out, as AddToFolder.x checks SpringBoard's folder calls).
static BOOL DMFFHas(id obj, NSString *sel, const char *types) {
    Method m = obj ? class_getInstanceMethod(object_getClass(obj), NSSelectorFromString(sel)) : NULL;
    if (!m) return NO;
    NSMutableString *bare = [NSMutableString string];
    for (const char *p = method_getTypeEncoding(m) ?: ""; *p; p++) if (!isdigit((unsigned char)*p)) [bare appendFormat:@"%c", *p];
    return [bare isEqualToString:@(types)];
}
static NSArray *DMFFArray(id o) { return [o isKindOfClass:[NSArray class]] ? o : ([o respondsToSelector:@selector(allObjects)] ? [o allObjects] : @[]); }
static BOOL DMFFIsFolderIcon(id icon) { return [DMBoolStr(icon, @"isFolderIcon") isEqualToString:@"Y"]; }
// A folder icon's identity: its folder's -uniqueIdentifier, the one IconState.plist keeps (read on 15.6.1, 16.7.7, 17.5.1 and 18.5; -[SBFolder
// uniqueIdentifier] @@:, 18.5). nil: none here.
static NSString *DMFFUID(id folderIcon) {
    id folder = DMFFIsFolderIcon(folderIcon) ? DMCall(folderIcon, @"folder") : nil;
    if (!DMFFHas(folder, @"uniqueIdentifier", "@@:")) return nil;
    id uid = DMCall(folder, @"uniqueIdentifier");
    return [uid isKindOfClass:[NSString class]] && [(NSString *)uid length] ? uid : nil;
}
static NSString *DMFFName(id folderIcon) {
    id n = DMCall(folderIcon, @"displayName") ?: DMCall(DMCall(folderIcon, @"folder"), @"displayName");
    return [n isKindOfClass:[NSString class]] ? n : nil;
}
// Every folder of the Home Screen: its pages in order, hidden ones too (their folders are kept, not shown), then the Dock's. Each: the icon, its
// identity, its page (1 = the first shown page, 0 = the Dock, -1 = a hidden page).
static NSArray<NSDictionary *> *DMFFFolders(void) {
    id root = DMCall(DMCall(DMCall(DMCall(objc_getClass("SBIconController"), @"sharedInstance"), @"iconManager"), @"iconModel"), @"rootFolder");
    NSMutableArray<NSDictionary *> *out = [NSMutableArray array];
    NSInteger page = 0;
    for (id list in DMFFArray(DMCall(root, @"lists"))) {
        BOOL hidden = [DMBoolStr(list, @"isHidden") isEqualToString:@"Y"];
        if (!hidden) page++;
        for (id icon in DMFFArray(DMCall(list, @"icons"))) {
            NSString *uid = DMFFUID(icon);
            if (uid) [out addObject:@{@"icon": icon, @"uid": uid, @"page": @(hidden ? -1 : page)}];
        }
    }
    for (id icon in DMFFArray(DMCall(DMCall(root, @"dock"), @"icons"))) {
        NSString *uid = DMFFUID(icon);
        if (uid) [out addObject:@{@"icon": icon, @"uid": uid, @"page": @0}];
    }
    return out;
}
static BOOL DMFFModelReady(void) {   // (the Home Screen's model is there: only then can a folder be missing from it)
    id root = DMCall(DMCall(DMCall(DMCall(objc_getClass("SBIconController"), @"sharedInstance"), @"iconManager"), @"iconModel"), @"rootFolder");
    return DMFFArray(DMCall(root, @"lists")).count > 0;
}

// A folder in the Dock opens from the Dock, as a tap on it does: the floating Dock's own -presentFolderForIcon:location:animated:completion: (18.5:
// SBHIconManager's -openFolderIcon:location:animated:withCompletion: with the Dock's location left it closed). The Dock's controller as
// dock/Downloads.m finds it: SBIconController's own on 15, the Dock window's scene's on 16+.
static id DMFFFloatingDockController(void) {
    id ic = DMCall(objc_getClass("SBIconController"), @"sharedInstance");
    Ivar iv = ic ? class_getInstanceVariable(object_getClass(ic), "_floatingDockController") : NULL;
    id ctrl = iv ? object_getIvar(ic, iv) : nil;
    if (ctrl) return ctrl;
    Class dockWindow = objc_getClass("SBFloatingDockWindow");
    for (UIScene *sc in [UIApplication sharedApplication].connectedScenes) {
        if (![sc isKindOfClass:[UIWindowScene class]] || ((UIWindowScene *)sc).screen != [UIScreen mainScreen]) continue;   // (the iPad's Dock: a folder from the iPad's menu opened on the display, 646)
        for (UIWindow *w in ((UIWindowScene *)sc).windows) if (dockWindow && [w isKindOfClass:dockWindow] && (ctrl = DMCall(sc, @"floatingDockController"))) return ctrl;
    }
    return nil;
}
static BOOL DMFFOpenDockFolder(id icon, NSString *what) {
    id ctrl = DMFFFloatingDockController();
    if (!DMFFHas(ctrl, @"presentFolderForIcon:location:animated:completion:", "v@:@@B@?")) {
        DMLog([NSString stringWithFormat:@"[folder] %@ is in the Dock: no Dock controller to open it (%@)", what, ctrl ? NSStringFromClass([ctrl class]) : @"none"]);
        return NO;
    }
    DMLog([NSString stringWithFormat:@"[folder] opening %@ in the Dock", what]);
    ((void (*)(id, SEL, id, id, BOOL, id))objc_msgSend)(ctrl, NSSelectorFromString(@"presentFolderForIcon:location:animated:completion:"), icon, @"SBIconLocationFloatingDock", YES, nil);
    return YES;
}

// ---- the record (Settings has no row for it: written here only, read when the Finder menu or a folder's menu is made) ----
static NSArray<NSString *> *DMFFRecord(void) {
    CFPreferencesAppSynchronize(MSB_DOMAIN);
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR(MSBD_FINDER_FOLDERS_KEY), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    return MSBDFinderFoldersRecord(v ? CFBridgingRelease(v) : nil);
}
static void DMFFSetAttached(NSString *uid, BOOL attach) {
    NSArray<NSDictionary *> *folders = DMFFFolders();
    NSMutableSet<NSString *> *present = [NSMutableSet set];
    for (NSDictionary *f in folders) [present addObject:f[@"uid"]];
    NSSet *known = DMFFModelReady() ? present : nil;   // (a deleted folder's identifier goes now; nothing goes while the model is not there)
    NSArray<NSString *> *before = DMFFRecord();
    NSArray<NSString *> *after = attach ? MSBDFinderFoldersAttach(before, uid, known) : MSBDFinderFoldersDetach(before, uid, known);
    CFPreferencesSetValue(CFSTR(MSBD_FINDER_FOLDERS_KEY), after.count ? (__bridge CFPropertyListRef)after : NULL, MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    DM_FEATURE_MARK("finder-menu-folders");
    NSString *name = nil;
    for (NSDictionary *f in folders) if ([f[@"uid"] isEqualToString:uid]) name = DMFFName(f[@"icon"]);
    DMLog([NSString stringWithFormat:@"[finderfolders] \"%@\" (%@) %@ the Finder menu: %lu attached (%lu before)", name ?: @"?", uid,
           attach ? @"shown in" : @"removed from", (unsigned long)after.count, (unsigned long)before.count]);
}

// ---- a folder's Haptic Touch menu ----
// The folder an icon view's menu is for, when its row belongs there: a folder on a Home Screen page or in the Dock (not the App Library's
// categories or our desktop's items), with its identity, and not the jailbreak folder the Finder menu lists by itself.
static id DMFFMenuFolder(UIView *iconView) {
    id icon = DMCall(iconView, @"icon");
    NSString *loc = DMCall(iconView, @"location");
    if (!DMFFUID(icon) || ![loc isKindOfClass:[NSString class]] || [loc containsString:@"AppLibrary"]) return nil;
    if (![loc isEqualToString:@"SBIconLocationRoot"] && ![loc containsString:@"Dock"]) return nil;
    if ([DMFFUID(DMFindJailbreakFolderIcon(NULL)) isEqualToString:DMFFUID(icon)]) return nil;
    return icon;
}
// The row goes at the end of the menu, in a section of its own: iPadOS's folder rows have no fixed identifiers to place it by (18.5: one flat
// list -- the folder's apps (Folder Apps in Folder Menus), Rename, Edit Home Screen, Remove Folder --, each "com.apple.action.dynamic.<UUID>").
static UIMenu *DMFFMenuWithRow(UIMenu *m, id folderIcon) {
    NSString *uid = DMFFUID(folderIcon);
    if (![m isKindOfClass:[UIMenu class]] || !uid) return m;
    BOOL attached = [DMFFRecord() containsObject:uid];
    UIAction *ours = [UIAction actionWithTitle:MSBDFinderFolderMenuTitle(attached) image:[UIImage systemImageNamed:attached ? @"pin.slash" : @"pin"]
                                    identifier:@"com.besiktasliseba.finderfolder" handler:^(UIAction *a) { DMFFSetAttached(uid, !attached); }];
    for (UIMenuElement *e in m.children) if ([e isKindOfClass:[UIMenu class]] && [((UIMenu *)e).identifier isEqualToString:@"com.besiktasliseba.finderfolders"]) return m;   // (once)
    UIMenu *section = [UIMenu menuWithTitle:@"" image:nil identifier:@"com.besiktasliseba.finderfolders" options:UIMenuOptionsDisplayInline children:@[ours]];
    return [m menuByReplacingChildren:[m.children arrayByAddingObject:section]];
}

// ---- the Finder menu's rows ----
// The attached folders on the Home Screen now, in the order attached, after the jailbreak folder's row (jbIcon, listed by the menu itself). A tap
// opens the folder, found again by its identity (it may have moved since the menu opened).
static NSArray<DMRow *> *DMFFRows(id jbIcon) {
    NSArray<NSString *> *record = DMFFRecord();
    if (!record.count) return @[];
    NSMutableDictionary<NSString *, NSDictionary *> *byUID = [NSMutableDictionary dictionary];
    NSMutableSet<NSString *> *shown = [NSMutableSet set];
    for (NSDictionary *f in DMFFFolders()) { byUID[f[@"uid"]] = f; if ([f[@"page"] integerValue] >= 0) [shown addObject:f[@"uid"]]; }
    NSArray<NSString *> *listed = MSBDFinderFoldersListed(record, shown, DMFFUID(jbIcon));
    NSMutableArray *names = [NSMutableArray array], *pages = [NSMutableArray array];
    for (NSString *uid in listed) { [names addObject:DMFFName(byUID[uid][@"icon"]) ?: @""]; [pages addObject:byUID[uid][@"page"]]; }
    NSArray<NSString *> *titles = MSBDFinderFolderTitles(names, pages);
    NSMutableArray<DMRow *> *rows = [NSMutableArray array];
    for (NSUInteger i = 0; i < listed.count; i++) {
        NSString *uid = listed[i];
        [rows addObject:[[DMRow alloc] initWithTitle:titles[i] enabled:YES handler:DMCloseThen(^{
            id icon = nil;
            for (NSDictionary *f in DMFFFolders()) if ([f[@"uid"] isEqualToString:uid]) icon = f[@"icon"];
            DMOpenHomeFolder(icon, @"an attached folder");
        })]];
    }
    if (record.count != listed.count) DMLog([NSString stringWithFormat:@"[finderfolders] %lu attached, %lu listed (the others deleted, on a hidden page, or the jailbreak folder)",
                                            (unsigned long)record.count, (unsigned long)listed.count]);
    return rows;
}

#if DEBUG
// ---- debug triggers: ffstate, ffattach_<uid>, ffdetach_<uid>, ffopen_<uid>, ffmove_<uid>_<page>, ffrename_<uid>_<name>, ffmenu (the next icon menu's
// tree is logged) ----
static BOOL gFFLogMenu = NO;
static void DMFFLogMenuTree(UIMenuElement *e, int depth, NSMutableString *out) {
    if ([e isKindOfClass:[UIMenu class]]) {
        UIMenu *m = (UIMenu *)e;
        [out appendFormat:@"\n[finderfolders]   %*smenu \"%@\" id %@ options %lu (%lu)", depth * 2, "", m.title, m.identifier, (unsigned long)m.options, (unsigned long)m.children.count];
        for (UIMenuElement *k in m.children) DMFFLogMenuTree(k, depth + 1, out);
    } else if ([e isKindOfClass:[UIAction class]]) {
        UIAction *a = (UIAction *)e;
        [out appendFormat:@"\n[finderfolders]   %*saction \"%@\" id %@ attributes %lu", depth * 2, "", a.title, a.identifier, (unsigned long)a.attributes];
    } else [out appendFormat:@"\n[finderfolders]   %*s%@ \"%@\"", depth * 2, "", NSStringFromClass([e class]), e.title];
}
static void DMFFDebugMenu(UIMenu *m, UIView *iconView) {
    if (!gFFLogMenu || !m) return;
    gFFLogMenu = NO;
    NSMutableString *out = [NSMutableString stringWithFormat:@"[finderfolders] icon menu of %@ at %@:", NSStringFromClass([DMCall(iconView, @"icon") class]), DMCall(iconView, @"location")];
    DMFFLogMenuTree(m, 0, out);
    DMLog(out);
}
static id DMFFFolderByUID(NSString *uid) { for (NSDictionary *f in DMFFFolders()) if ([f[@"uid"] isEqualToString:uid]) return f[@"icon"]; return nil; }
static void DMFFSaveLayout(void) {   // (as after any change of the Home Screen: SpringBoard's own save, as AddToFolder.x)
    id model = DMCall(DMCall(DMCall(objc_getClass("SBIconController"), @"sharedInstance"), @"iconManager"), @"iconModel");
    if ([model respondsToSelector:NSSelectorFromString(@"markIconStateDirty")]) ((void (*)(id, SEL))objc_msgSend)(model, NSSelectorFromString(@"markIconStateDirty"));
    if ([model respondsToSelector:NSSelectorFromString(@"saveIconStateIfNeeded")]) ((BOOL (*)(id, SEL))objc_msgSend)(model, NSSelectorFromString(@"saveIconStateIfNeeded"));
}
static BOOL DMFFTrigger(NSString *cmd) {
    if ([cmd isEqualToString:@"ffstate"]) {   // the record, every folder, and the Finder menu's folder rows now (read-only)
        NSArray<NSString *> *record = DMFFRecord();
        NSMutableString *o = [NSMutableString stringWithFormat:@"[finderfolders] record (%lu): %@; jailbreak folder %@; folders:", (unsigned long)record.count,
                              [record componentsJoinedByString:@", "], DMFFUID(DMFindJailbreakFolderIcon(NULL)) ?: @"none"];
        for (NSDictionary *f in DMFFFolders())
            [o appendFormat:@" [\"%@\" %@ page %@%@]", DMFFName(f[@"icon"]), f[@"uid"], f[@"page"], [record containsObject:f[@"uid"]] ? @" ATTACHED" : @""];
        NSMutableArray *titles = [NSMutableArray array];
        for (DMRow *r in DMFFRows(DMFindJailbreakFolderIcon(NULL))) [titles addObject:r.label.text ?: @"?"];
        [o appendFormat:@"; the Finder menu lists: %@", titles.count ? [titles componentsJoinedByString:@" | "] : @"(none)"];
        DMLog(o);
        return YES;
    }
    if ([cmd isEqualToString:@"ffshow"]) {   // whether the windows step aside for an open folder now, and why (StatusBar.x DMHomeFolderShowing; read-only)
        DMLog([NSString stringWithFormat:@"[finderfolders] hasOpenFolder %d; rule: was open %d, showing %d, front at open %016llx; front now %@ (%016llx), full-screen app %@, engine fade %d",
               DMHomeFolderOpenNow(), gHomeFolder.wasOpen, gHomeFolder.showing, gHomeFolder.frontAtOpen, [DMActiveApp() bundleIdentifier] ?: @"none",
               MSBDHomeFolderFrontID([DMActiveApp() bundleIdentifier].UTF8String), [DMFrontApp() bundleIdentifier] ?: @"none", gWindowsHiddenForLibrary || DMSMDeskIsFaded()]);
        return YES;
    }
    if ([cmd hasPrefix:@"ffattach_"] || [cmd hasPrefix:@"ffdetach_"]) { DMFFSetAttached([cmd substringFromIndex:9], [cmd hasPrefix:@"ffattach_"]); return YES; }   // as the folder's row does
    if ([cmd hasPrefix:@"ffopen_"]) { DMOpenHomeFolder(DMFFFolderByUID([cmd substringFromIndex:7]), @"a folder (test)"); return YES; }   // as the Finder menu's row does
    if ([cmd isEqualToString:@"ffmenu"]) { gFFLogMenu = YES; DMLog(@"[finderfolders] the next icon menu's tree is logged"); return YES; }
    if ([cmd hasPrefix:@"ffmove_"]) {   // ffmove_<uid>_<page>: the folder moved to the end of that page (1 = the first; 0 = the Dock) through the model -- a move
        // between pages without an icon drag (tests); saved as any change of the Home Screen
        NSArray *q = [[cmd substringFromIndex:7] componentsSeparatedByString:@"_"];
        id icon = q.count == 2 ? DMFFFolderByUID(q[0]) : nil;
        id root = DMCall(DMCall(DMCall(DMCall(objc_getClass("SBIconController"), @"sharedInstance"), @"iconManager"), @"iconModel"), @"rootFolder");
        NSArray *lists = DMFFArray(DMCall(root, @"lists"));
        id dock = DMCall(root, @"dock");
        NSInteger want = q.count == 2 ? [q[1] integerValue] : -1;
        id target = want == 0 ? dock : (want >= 1 && want <= (NSInteger)lists.count ? lists[want - 1] : nil);
        SEL has = NSSelectorFromString(@"directlyContainsIcon:"), rm = NSSelectorFromString(@"removeIcon:"), add = NSSelectorFromString(@"addIcon:");
        if (!icon || !target || ![target respondsToSelector:add]) { DMLog([NSString stringWithFormat:@"[finderfolders] ffmove: folder %@, page %ld of %lu: not moved", icon ? @"found" : @"not found", (long)want, (unsigned long)lists.count]); return YES; }
        for (id list in dock ? [lists arrayByAddingObject:dock] : lists) if ([list respondsToSelector:has] && [list respondsToSelector:rm] && ((BOOL (*)(id, SEL, id))objc_msgSend)(list, has, icon)) ((void (*)(id, SEL, id))objc_msgSend)(list, rm, icon);
        ((id (*)(id, SEL, id))objc_msgSend)(target, add, icon);
        DMFFSaveLayout();
        DMLog([NSString stringWithFormat:@"[finderfolders] ffmove: \"%@\" moved to page %ld", DMFFName(icon), (long)want]);
        return YES;
    }
    if ([cmd hasPrefix:@"ffrename_"]) {   // ffrename_<uid>_<name>: the folder renamed as Rename does (its folder's -setDisplayName:), saved
        NSString *rest = [cmd substringFromIndex:9];
        NSRange u = [rest rangeOfString:@"_"];
        id icon = u.location != NSNotFound ? DMFFFolderByUID([rest substringToIndex:u.location]) : nil;
        id folder = DMCall(icon, @"folder");
        if (!DMFFHas(folder, @"setDisplayName:", "v@:@")) { DMLog(@"[finderfolders] ffrename: no folder or no -setDisplayName:"); return YES; }
        ((void (*)(id, SEL, id))objc_msgSend)(folder, NSSelectorFromString(@"setDisplayName:"), [rest substringFromIndex:u.location + 1]);
        DMFFSaveLayout();
        DMLog([NSString stringWithFormat:@"[finderfolders] ffrename: now \"%@\"", DMFFName(icon)]);
        return YES;
    }
    return NO;
}
#endif
// ==== END SECTION: FinderFolders ====
// ---- TextWindow ----
// TextWindow.h -- a TextEdit-style window for plain text files (2026-10-03), a native window (NativeWindow.h) like Finder's, included into
// StatusBar.x after Finder.h. Opening a text file -- from the desktop, a Finder window, the Dock's Downloads stack -- shows it here, one window
// per file (opening it again brings that window forward), titled with the file's name.
//  - Plain text only: what Finder's Quick Look shows as text (DMQLIsText), up to 1 MB, that reads as text: UTF-8 (a byte order mark is kept on
//    save), or an encoding the file itself names. Anything else -- larger, binary, UTF-16 (zero bytes) -- goes to Quick Look as before. Read off
//    the main thread (a file on a USB drive is slow).
//  - Editable only where Finder may change the file (the user's own places, DMFinderCanChange); elsewhere it opens read-only ("Read Only" in
//    the title). It opens at the top, the insertion point at the start, as a Mac's TextEdit does (1.7.4).
//  - Saved ~1 s after typing stops, on Command-S and on close (atomically, through NSFileCoordinator in File Provider storage, as Finder's own
//    writes); "Edited" in the title while unsaved. A change on disk while open and unedited is read again; edited on both sides, ours is kept.
//  - The window follows its file, not its path, as TextEdit follows a document: renamed or moved (here, in Finder, in the Files app), the title
//    and the saves go with it; moved to the Trash or deleted, it stops saving -- "Moved to Trash" / "Deleted" in the title, no typing, closing
//    writes nothing --, so a file that went is never made again at its old place. Put Back from the Trash: followed back, editable again.
//  - Keys (the native layer's -dm_handleKey:, SpringBoard's key handling): Command-S, Command-W, Command-Z / Shift-Command-Z, Command-C / V / X / A;
//    Esc ends the typing. Everything else is the text view's own typing.
// The Command editing keys of a text view of ours, for SpringBoard's own key handling (UIKeyCommands in its windows never fire, MacSwitcher.h):
// Command-Z / Shift-Command-Z, Command-C / V / X / A. This window's text and a sticky note being typed in (DesktopNotes.h) both: one rule, the
// note's keys never reach an active Finder or TextEdit window. YES: the key was the text view's (Command-Z with nothing to undo too, as TextEdit).
// Kept a function of its own: the crash guard passes over it (tools/crashmap-rules.txt, transparent) and decides by its caller.
__attribute__((noinline)) static BOOL DMTextViewEditKey(UITextView *text, UIKey *key, BOOL editable) {
    if (!text || !key) return NO;
    UIKeyModifierFlags m = key.modifierFlags & (UIKeyModifierCommand | UIKeyModifierShift | UIKeyModifierAlternate | UIKeyModifierControl);
    BOOL cmd = m == UIKeyModifierCommand, cmdShift = m == (UIKeyModifierCommand | UIKeyModifierShift);
    switch (MSBDCommandKeyOf(key, (long)key.keyCode, (m & UIKeyModifierCommand) != 0)) {
        case UIKeyboardHIDUsageKeyboardZ:
            if (cmd && text.undoManager.canUndo) { [text.undoManager undo]; return YES; }
            if (cmdShift && text.undoManager.canRedo) { [text.undoManager redo]; return YES; }
            return cmd || cmdShift;
        case UIKeyboardHIDUsageKeyboardC: if (cmd) { if (text.selectedTextRange.empty) return YES; [text copy:nil]; DMNoteOwnPasteboardCopy(); return YES; } break;   // (only the caret: copy: would empty the clipboard, seen on 15.6.1)
        case UIKeyboardHIDUsageKeyboardV: if (cmd && editable) { [text paste:nil]; return YES; } break;
        case UIKeyboardHIDUsageKeyboardX: if (cmd && editable) { if (text.selectedTextRange.empty) return YES; [text cut:nil]; DMNoteOwnPasteboardCopy(); return YES; } break;
        case UIKeyboardHIDUsageKeyboardA: if (cmd) { [text selectAll:nil]; return YES; } break;
        default: break;
    }
    return NO;
}
static dispatch_queue_t DMTextQueue(void) {
    static dispatch_queue_t q; static dispatch_once_t once;
    dispatch_once(&once, ^{ q = dispatch_queue_create("com.besiktasliseba.text.save", DISPATCH_QUEUE_SERIAL); });
    return q;
}
// The file's text and encoding (and whether it starts with UTF-8's byte order mark, which NSString drops), or nil when it is not plain text
// this window takes (not text, over 1 MB, not readable as text). Any thread.
static NSString *DMTextRead(NSString *path, NSStringEncoding *enc, BOOL *bom) {
    struct stat st;
    if (stat(path.fileSystemRepresentation, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size > 1024 * 1024) return nil;
    if (!DMQLIsText(path, [UTType typeWithFilenameExtension:path.pathExtension])) return nil;
    NSData *d = [NSData dataWithContentsOfFile:path];
    if (!d) return nil;
    if (memchr(d.bytes, 0, d.length)) return nil;   // (a zero byte: not plain text)
    NSString *s = [[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding];
    if (s) { *enc = NSUTF8StringEncoding; *bom = d.length >= 3 && memcmp(d.bytes, "\xEF\xBB\xBF", 3) == 0; return s; }
    *bom = NO;
    NSStringEncoding used = 0;
    s = [NSString stringWithContentsOfFile:path usedEncoding:&used error:nil];
    if (s && used) { *enc = used; return s; }
    return nil;
}
@implementation DMTextWindow {
    UITextView *_text;
    NSStringEncoding _enc;
    BOOL _editable, _edited, _bom;
    BOOL _gone, _deleted, _saidNo; NSString *_goneWhy;   // (moved to the Trash, or deleted: nothing is saved any more; _goneWhy: only what the title says)
    int _fileFD;                      // (the file's own watch: its descriptor follows the file wherever it goes, -dm_locate)
    NSUInteger _saveSerial;
    int _saving; CFTimeInterval _closeAt;   // (saves being written now; closed at that time, and waiting for them: -close)
    NSString *_home;      // (its folder, by its real path: the one the file was opened in or has been followed to)
    NSDate *_savedDate;   // (the file's modification date as we last read or wrote it: a change on disk is anything else)
    dispatch_source_t _watch, _watchFile;
}
- (instancetype)initWithFile:(NSString *)path text:(NSString *)text encoding:(NSStringEncoding)enc bom:(BOOL)bom editable:(BOOL)editable {
    CGRect d = DMNativeDesktop();
    CGFloat w = MIN(620.0, d.size.width - 60.0), h = MIN(460.0, d.size.height - 60.0);
    NSUInteger n = gNativeWindows.count;
    CGRect initFrame = MSBDPixelSnapRect(CGRectMake(CGRectGetMidX(d) - w / 2.0 + 20.0 * (n % 6), CGRectGetMidY(d) - h / 2.0 + 20.0 * (n % 6), w, h), MSBDScreenScaleForWindow(gNativeLayer));
    if (!(self = [super initWithTitle:path.lastPathComponent frame:initFrame])) return nil;
    _file = [path copy]; _enc = enc; _bom = bom; _editable = editable; _fileFD = -1;
    self.appName = @"TextEdit";
    self.minSize = CGSizeMake(280.0, 180.0);
    _text = [[UITextView alloc] initWithFrame:self.contentView.bounds];
    _text.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _text.font = [UIFont systemFontOfSize:13.0];
    _text.textColor = [UIColor labelColor];
    _text.backgroundColor = [UIColor systemBackgroundColor];
    _text.textContainerInset = UIEdgeInsetsMake(10.0, 8.0, 10.0, 8.0);
    _text.autocorrectionType = UITextAutocorrectionTypeNo; _text.autocapitalizationType = UITextAutocapitalizationTypeNone;
    _text.spellCheckingType = UITextSpellCheckingTypeNo; _text.smartQuotesType = UITextSmartQuotesTypeNo; _text.smartDashesType = UITextSmartDashesTypeNo;
    _text.alwaysBounceVertical = YES;
    _text.editable = editable;
    _text.text = text;
    // (the insertion point at the start, the text from its top, as TextEdit opens a document on a Mac: UITextView's -setText: puts it at the end,
    //  and -becomeFirstResponder in -show then scrolled a long text to its last line -- 1.7.4 item 12)
    _text.selectedRange = NSMakeRange(0, 0);
    _text.delegate = self;
    [self.contentView addSubview:_text];
    _savedDate = [[NSFileManager defaultManager] attributesOfItemAtPath:path error:nil].fileModificationDate;
    [self dm_updateTitle];
    [self dm_watch];
    return self;
}
- (void)dm_updateTitle {
    NSString *t = self.file.lastPathComponent;
    if (_gone) t = [t stringByAppendingFormat:@" • %@", _goneWhy];
    else if (!_editable) t = [t stringByAppendingString:@" • Read Only"];
    else if (_edited) t = [t stringByAppendingString:@" • Edited"];
    self.title = t;
    self.documentEdited = _edited;
    for (UIView *v in self.titleBar.subviews) if ([v isKindOfClass:[UILabel class]]) ((UILabel *)v).text = t;   // (the title bar's label shows the title)
}
- (void)show {
    _closeAt = 0;   // (opened again while its close waited for the save: it stays)
    [super show];
    if (_editable && !_gone && !_text.isFirstResponder) {   // (typing goes here at once, with the hardware or the on-screen keyboard)
        UIWindow *host = self.window ?: gNativeLayer;
        if (host && !host.isKeyWindow) [host makeKeyWindow];
        [_text becomeFirstResponder];
    }
}
- (void)textViewDidBeginEditing:(UITextView *)tv {
    UIWindow *host = self.window ?: gNativeLayer;
    if (host && !host.isKeyWindow) [host makeKeyWindow];
}
- (void)textViewDidChange:(UITextView *)tv {
    if (!_edited) { _edited = YES; [self dm_updateTitle]; }
    NSUInteger serial = ++_saveSerial; __weak DMTextWindow *ws = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{   // (a second after the typing stops)
        DMTextWindow *s = ws; if (s && s->_saveSerial == serial) [s dm_save];
    });
}
- (void)dm_save {
    if (!_editable || !_edited) return;
    DM_FEATURE_MARK("text-window-save");
    if (![self dm_locate]) { DMLog([NSString stringWithFormat:@"[text] not saved: the file is gone (%@)", _goneWhy]); return; }   // (never made again where it was)
    NSString *path = self.file, *text = _text.text ?: @"";
    if (!DMFinderCanChange(path)) {
        DMLog(@"[text] not saved: the file is outside the user's places now");
        if (!_saidNo && !_closeAt) { _saidNo = YES; [self sheetTitle:[NSString stringWithFormat:@"“%@” can't be saved here", path.lastPathComponent] message:@"The file is now in a folder that Finder doesn't change. What you typed stays in this window." field:nil action:nil destructive:NO then:^(NSString *t) {}]; }
        return;
    }
    NSData *data = [text dataUsingEncoding:_enc];
    if (!data) {   // (a character the file's own encoding can't hold: it becomes UTF-8 now, and stays so)
        DMLog(@"[text] the file's encoding can't hold the text: saved as UTF-8");
        _enc = NSUTF8StringEncoding; data = [text dataUsingEncoding:NSUTF8StringEncoding];
    }
    if (_bom && _enc == NSUTF8StringEncoding) { NSMutableData *m = [NSMutableData dataWithBytes:"\xEF\xBB\xBF" length:3]; [m appendData:data]; data = m; }
    _edited = NO; _saving++; [self dm_updateTitle];
    __weak DMTextWindow *ws = self; NSError *no = nil; NSDictionary *ways = _home ? @{ DMFinderNorm(path).stringByDeletingLastPathComponent: _home } : nil;
    DMFinderSpot *spot = DMFinderSpotOf(path, DM_TAKE, ways, &no); int was = _fileFD >= 0 ? fcntl(_fileFD, F_DUPFD_CLOEXEC, 0) : -1;
    dispatch_async(DMTextQueue(), ^{
        __block int err = 0; NSError *ce = no;
        if (!spot) ;
        else if (DMFinderCoordinated(path)) [[[NSFileCoordinator alloc] initWithFilePresenter:nil] coordinateWritingItemAtURL:[NSURL fileURLWithPath:path] options:NSFileCoordinatorWritingForReplacing error:&ce byAccessor:^(NSURL *u) { err = DMFinderSave(spot, data, was); }];
        else err = DMFinderSave(spot, data, was);
        if (was >= 0) close(was);
        if (err) ce = DMFinderStepError(err, path);
        BOOL ok = !ce;
        NSDate *date = [[NSFileManager defaultManager] attributesOfItemAtPath:path error:nil].fileModificationDate;
        dispatch_async(dispatch_get_main_queue(), ^{
            DMTextWindow *s = ws;
            DMLog([NSString stringWithFormat:@"[text] saved: %@ (%lu bytes)", ok ? @"yes" : @"FAILED", (unsigned long)data.length]);
            if (!s) return;
            s->_saving--;
            BOOL closing = s->_closeAt > 0;
            if (ok) { s->_savedDate = date; if ([s.file isEqualToString:path]) [s dm_watch]; DMFinderRefreshFolders([NSSet setWithObject:path.stringByDeletingLastPathComponent]); }
            else { s->_edited = YES; [s dm_updateTitle]; if (!closing) [s sheetTitle:[NSString stringWithFormat:@"“%@” couldn't be saved", path.lastPathComponent] message:ce.localizedDescription field:nil action:nil destructive:NO then:^(NSString *t) {}]; }
            if (closing && !s->_saving) { s->_closeAt = 0; if (ok) [s close]; else [s dm_askClose:ce.localizedDescription]; }
        });
    });
}
// The file and its folder are watched (an atomic save replaces the file, which only the folder sees; a write in place only the file sees): a
// change by someone else is read again while ours is unedited.
- (dispatch_source_t)dm_watchPath:(NSString *)p mask:(unsigned long)mask {
    int fd = open(p.fileSystemRepresentation, O_EVTONLY | O_SYMLINK);   // (a link: the link itself, never its target -- 1.3 logic re-check R2)
    if (fd < 0) return nil;
    dispatch_source_t src = dispatch_source_create(DISPATCH_SOURCE_TYPE_VNODE, (uintptr_t)fd, mask, dispatch_get_main_queue());
    if (!src) { close(fd); return nil; }
    __weak DMTextWindow *ws = self;
    dispatch_source_set_event_handler(src, ^{
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [ws dm_diskChanged]; });
    });
    dispatch_source_set_cancel_handler(src, ^{ close(fd); });
    dispatch_resume(src);
    return src;
}
- (void)dm_unwatch {
    if (_watch) { dispatch_source_cancel(_watch); _watch = nil; }
    if (_watchFile) { dispatch_source_cancel(_watchFile); _watchFile = nil; }
    _fileFD = -1;   // (closed by the source's cancel handler)
}
- (NSString *)dm_homeNow { NSString *real = nil; int fd = DMFinderHold(self.file.stringByDeletingLastPathComponent, &real); if (fd >= 0) close(fd); return real; }
- (void)dm_watch {
    [self dm_unwatch];
    NSString *now = [self dm_homeNow]; if (!_home) _home = now;
    if (![now isEqualToString:_home ?: @""]) return;   // (another folder has its name now: a file in there is not this one)
    _watch = [self dm_watchPath:self.file.stringByDeletingLastPathComponent mask:DISPATCH_VNODE_WRITE | DISPATCH_VNODE_DELETE | DISPATCH_VNODE_RENAME | DISPATCH_VNODE_LINK];
    _watchFile = [self dm_watchPath:self.file mask:DISPATCH_VNODE_WRITE | DISPATCH_VNODE_EXTEND | DISPATCH_VNODE_ATTRIB | DISPATCH_VNODE_DELETE | DISPATCH_VNODE_RENAME];
    _fileFD = _watchFile ? (int)dispatch_source_get_handle(_watchFile) : -1;
}
- (void)dm_markGone:(BOOL)deleted {   // (NO: moved to the Trash)
    if (_gone && _deleted == deleted) return;
    NSString *why = deleted ? @"Deleted" : @"Moved to Trash";
    _gone = YES; _deleted = deleted; _goneWhy = why;
    _text.editable = NO;
    if (_text.isFirstResponder) [_text resignFirstResponder];
    [self dm_updateTitle];
    DMLog([NSString stringWithFormat:@"[text] the file was %@: no more saves%@", why.lowercaseString, _edited ? @" (the unsaved typing stays in the window)" : @""]);
}
// Where the file is now. Its own watch's descriptor stays on the file through a rename or a move, so the kernel tells its path (F_GETPATH):
// another name or folder is followed; the Trash marks the window (and Put Back is followed out again). A file with no links left was deleted
// -- or replaced at its path by an atomic save (ours, another app's): then the new file at the path is the file. NO when there is none to save to.
- (BOOL)dm_locate {
    struct stat st; char buf[MAXPATHLEN];
    if (_fileFD >= 0 && fstat(_fileFD, &st) == 0 && st.st_nlink > 0 && fcntl(_fileFD, F_GETPATH, buf) == 0) {
        NSString *now = DMFinderNorm([[NSFileManager defaultManager] stringWithFileSystemRepresentation:buf length:strlen(buf)]);
        if (now.length && ![now isEqualToString:self.file]) {
            BOOL trashed = DMFinderInTrash(now);   // (Finder's Trash, iCloud's, a drive's -- or any other app's .Trash folder)
            for (NSString *c in now.pathComponents) if ([c hasPrefix:@".Trash"]) trashed = YES;
            self.file = now; _home = nil;
            _editable = DMFinderCanChange(now) && access(now.fileSystemRepresentation, W_OK) == 0;
            if (trashed) [self dm_markGone:NO];
            else {
                if (_gone) DMLog(@"[text] the file is back from the Trash: saved again");
                _gone = _deleted = NO; _goneWhy = nil;
                _text.editable = _editable;
                DMLog(@"[text] the file was renamed or moved: the window follows it");
            }
            [self dm_watch];   // (its folder may be another one now)
            [self dm_updateTitle];
        }
        return !_gone;
    }
    if (!_gone && _home && [[self dm_homeNow] isEqualToString:_home] && lstat(self.file.fileSystemRepresentation, &st) == 0 && S_ISREG(st.st_mode)) { [self dm_watch]; return YES; }   // (replaced at its path)
    if (!_gone || !_deleted) { [self dm_unwatch]; [self dm_markGone:YES]; }
    return NO;
}
- (BOOL)dm_isFile:(const struct stat *)st { struct stat my; return _fileFD >= 0 && fstat(_fileFD, &my) == 0 && my.st_nlink > 0 && my.st_dev == st->st_dev && my.st_ino == st->st_ino; }   // (whatever its path is called by now)
- (void)dm_diskChanged {
    if (![self dm_locate]) return;   // (moved to the Trash or deleted: the window keeps what it shows, and saves nothing)
    NSDate *date = [[NSFileManager defaultManager] attributesOfItemAtPath:self.file error:nil].fileModificationDate;
    if (!date || [date isEqualToDate:_savedDate]) return;   // (our own save)
    if (_edited) { DMLog(@"[text] the file changed on disk while edited here: ours is kept (saved over it)"); return; }
    NSString *path = self.file; NSStringEncoding enc0 = _enc; __weak DMTextWindow *ws = self;
    dispatch_async(DMTextQueue(), ^{   // (read off the main thread, then shown if nothing changed meanwhile)
        NSStringEncoding enc = enc0; BOOL bom = NO;
        NSString *t = DMTextRead(path, &enc, &bom);
        dispatch_async(dispatch_get_main_queue(), ^{
            DMTextWindow *s = ws;
            if (!t || !s || s->_edited || s->_gone || ![s.file isEqualToString:path]) return;
            s->_savedDate = date; s->_enc = enc; s->_bom = bom;
            [s dm_watch];   // (the file may be a new one now: watched again)
            NSRange sel = s->_text.selectedRange;
            s->_text.text = t;
            s->_text.selectedRange = NSMakeRange(MIN(sel.location, t.length), 0);
            DMLog(@"[text] the file changed on disk: read again");
        });
    });
}
// The window goes once the file has what was typed (660). It went at once, and a save that failed then -- the disk full, the drive pulled out, the file
// deleted -- took the last typing with it without a word. Written: it closes, a moment later. Not written: it stays and asks, only the user lets the text
// go. A save that hangs (a drive that does not answer) holds it for 3 s: closed again after that, it goes, and the save goes on without it.
- (void)close {
    [self dm_save];
    CFTimeInterval now = CACurrentMediaTime();
    if (_saving > 0 && !(_closeAt > 0 && now - _closeAt > 3.0)) { if (!(_closeAt > 0)) _closeAt = now; return; }
    if (_edited && !_saving) { [self dm_askClose:_gone ? (_deleted ? @"The file is no longer there." : @"The file is in the Trash.") : @"The file can't be changed."]; return; }
    [self dm_closeNow];
}
- (void)dm_closeNow {
    _edited = NO; _closeAt = 0;
    [self dm_unwatch];
    [_text resignFirstResponder];
    [super close];
}
- (void)dm_askClose:(NSString *)why {
    DM_FEATURE_MARK("text-window-close-unsaved");
    DMLog(@"[text] closed with text that could not be saved: it stays and asks");
    _saveSerial++;   // (the save that waits for a second without a key: it would fail too, and put its own message over this one)
    if (self.hidden || [DMNativeWindowsEverywhere() indexOfObjectIdenticalTo:self] == NSNotFound) [self show];   // (closed out of the Dock or the strip, or as Finder was switched off)
    __weak DMTextWindow *ws = self;
    [self sheetTitle:[NSString stringWithFormat:@"“%@” couldn't be saved", self.file.lastPathComponent] message:why field:nil action:@"Close Without Saving" destructive:YES then:^(NSString *t) { [ws dm_closeNow]; }];
}
- (BOOL)dm_handleKey:(UIKey *)key {
    UIKeyModifierFlags m = key.modifierFlags & (UIKeyModifierCommand | UIKeyModifierShift | UIKeyModifierAlternate | UIKeyModifierControl);
    BOOL cmd = m == UIKeyModifierCommand;
    if ([self hasSheet]) return DMNativeWindowKeys(self, key);   // (its question first: Return and Esc answer it, nothing reaches the text behind it, 696)
    if (DMTextViewEditKey(_text, key, _editable)) return YES;   // (Undo, Redo, Copy, Paste, Cut, Select All: the text view's, as a note's)
    switch (MSBDCommandKeyOf(key, (long)key.keyCode, (m & UIKeyModifierCommand) != 0)) {
        case UIKeyboardHIDUsageKeyboardS: if (cmd) { [self dm_save]; return YES; } break;
        case UIKeyboardHIDUsageKeyboardW: if (cmd) { [self close]; return YES; } break;
        case UIKeyboardHIDUsageKeyboardM: if (cmd) { [self minimize]; return YES; } break;
        case UIKeyboardHIDUsageKeyboardEscape: if (m == 0 && _text.isFirstResponder && !MSBDComposing(_text)) { [_text resignFirstResponder]; return YES; } break;
        default: break;
    }
    return NO;
}
#if DEBUG
- (void)dm_debugType:(NSString *)s { if (!_editable || _gone) return; [_text insertText:s]; }   // (tests: as if typed)
- (NSString *)dm_debugState { return [NSString stringWithFormat:@"title '%@' editable %d edited %d gone %d chars %lu first responder %d caret %lu (+%lu) scrolled %.1f of %.1f", self.title, _editable, _edited, _gone, (unsigned long)_text.text.length, _text.isFirstResponder,
    (unsigned long)_text.selectedRange.location, (unsigned long)_text.selectedRange.length, _text.contentOffset.y + _text.adjustedContentInset.top, MAX(0.0, _text.contentSize.height - _text.bounds.size.height + _text.adjustedContentInset.top + _text.adjustedContentInset.bottom)]; }
#endif
@end
// Opens a text file in its window (the one it has, or a new one). The file is read off the main thread; when it turns out not to be plain text
// this window takes, `otherwise` runs (on the main thread): the caller shows it as before. NO only when the window isn't there (Finder off).
// SpringBoard goes in a moment (StatusBar.x: our respring, and every other one that is asked for in the orderly way): what is typed is written, a copy that
// runs stops and leaves no half of a file (692). 1.2 seconds at most; with nothing typed and nothing copied it takes none.
MSBD_INTERNAL void MSBDNativeBeforeRestart(void) {
    for (DMNativeWindow *w in DMNativeWindowsEverywhere()) if ([w isKindOfClass:[DMTextWindow class]]) [(DMTextWindow *)w dm_save];
    atomic_store(&gFinderStop, 1);
    for (DMTask *t in [gTasks copy]) [t dm_stop];   // (Finder's operations, as by their x: a question of theirs goes, several items stop between two)
    dispatch_group_t archives = dispatch_group_create(); DMArchBeforeRestart(archives);
    dispatch_semaphore_t text = dispatch_semaphore_create(0), files = dispatch_semaphore_create(0);
    dispatch_async(DMTextQueue(), ^{ dispatch_semaphore_signal(text); });
    dispatch_async(DMFinderFileQueue(), ^{ dispatch_semaphore_signal(files); });
    // (sbreload ends SpringBoard by force 2 s after it asked: the time for taking a half file away is in them too)
    dispatch_time_t until = dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.2 * NSEC_PER_SEC));
    if (dispatch_semaphore_wait(text, until) != 0) DMLog(@"[text] before the restart: a save has not ended in 1.2 s");
    if (dispatch_semaphore_wait(files, until) != 0) DMLog(@"[finder] before the restart: something of Finder's still runs");
    if (dispatch_group_wait(archives, until) != 0) DMLog(@"[finder] before the restart: an archive's folder is still being cleared");
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 10 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ atomic_store(&gFinderStop, 0); });   // (SpringBoard stayed after all)
}
static BOOL DMTextWindowOpen(NSString *path, dispatch_block_t otherwise) {
    if (!gFinderOn || !path.length) return NO;
    // (a link: the file it leads to is opened and saved, as on a Mac. Saved under the link's name, the link became a file of its own and the real one
    //  stayed as it was, 660)
    struct stat ls;
    if (lstat(path.fileSystemRepresentation, &ls) == 0 && S_ISLNK(ls.st_mode)) path = DMFinderReal(path);
    NSString *norm = DMFinderNorm(path);
    DMTextWindow *(^existing)(void) = ^DMTextWindow *{ struct stat now; for (DMNativeWindow *w in DMNativeWindowsEverywhere()) if ([w isKindOfClass:[DMTextWindow class]] && ([((DMTextWindow *)w).file isEqualToString:norm] || (stat(norm.fileSystemRepresentation, &now) == 0 && [(DMTextWindow *)w dm_isFile:&now]))) return (DMTextWindow *)w; return nil; };
    DMTextWindow *had = existing();
    if (had) { [had dm_locate]; [had show]; return YES; }
    dispatch_async(DMTextQueue(), ^{   // (after any save still being written)
        NSStringEncoding enc = NSUTF8StringEncoding; BOOL bom = NO;
        NSString *text = DMTextRead(path, &enc, &bom);
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!text || !gFinderOn) { if (otherwise) otherwise(); return; }
            DMTextWindow *w = existing();   // (opened twice quickly: one window)
            if (w) { [w show]; return; }
            DM_FEATURE_MARK("text-window");
            BOOL editable = DMFinderCanChange(path) && access(path.fileSystemRepresentation, W_OK) == 0;
            w = [[DMTextWindow alloc] initWithFile:norm text:text encoding:enc bom:bom editable:editable];
            [w show];
            DMLog([NSString stringWithFormat:@"[text] opened (%lu characters, %@)", (unsigned long)text.length, editable ? @"editable" : @"read only"]);
        });
    });
    return YES;
}
// The Dock's Downloads stack (dock/Downloads.m) opens text files here too (found with dlsym), and an .ipa (installed, 1.9.4): `otherwise` when it is neither.
__attribute__((visibility("default"))) BOOL MSBDOpenTextFileElse(NSString *path, dispatch_block_t otherwise) { return [path isKindOfClass:[NSString class]] && (DMFinderInstallOpen(path, DMFinderOps()) || DMFinderArchiveTap(path, DMFinderOps()) || DMTextWindowOpen(path, otherwise)); }

// ---- DriveEject ----
// DriveEject.h -- Finder's side of a connected drive's eject (1.7.3), included by DockTrash.h (after Finder.h). Every way to eject comes here, to
// DMDriveEject: the Dock's Trash (drives dropped on it, DockTrash.h), the Eject button next to each drive in Finder's sidebar (as on a Mac), File >
// Eject and Command-E (the selected drives, else the drive the front window shows), and the Eject row of a drive's menu (its sidebar row held or
// right-clicked, its folder's item in a list). The eject itself is the root helper's (common/DriveEject.h): asked, never spawned from SpringBoard --
// iPadOS 18 refuses that spawn (EPERM). What comes back is said in a Mac's words; an eject that works just takes the drive out of the sidebar.
#import "../common/DriveEject.h"

// Whether this iPadOS can eject a drive here. 16 on: StorageKit, the Files app's own eject (looked for where dlopen finds it, in the shared cache
// or on disk -- nothing is loaded into SpringBoard for the look). 15 has no StorageKit: the helper's DiskArbitration eject (ejecthelper/DAEject.h)
// is built, but not tried on a real drive yet, so it is offered only once kDMDriveEject15Ready is set after iPadOS 15 pass with a test stick (debug
// builds: the test flag /tmp/msb-eject15 offers it now). Where it can't, nothing eject-related is offered: no Eject button, no menu row, no
// Eject bin, and a drive dropped on the bin is refused (1.7.0, KT). Decided once.
static const BOOL kDMDriveEject15Ready = NO;
static BOOL DMDriveCanEject(void) {
#ifdef MSBD_M11_UNIT_TEST
    if (gMSBDTestDriveCanEject >= 0) return gMSBDTestDriveCanEject != 0;
#endif
    static int can = -1;
    if (can < 0) {
        const char *sk = "/System/Library/PrivateFrameworks/StorageKit.framework/StorageKit", *da = "/System/Library/PrivateFrameworks/DiskArbitration.framework/DiskArbitration";
        BOOL storageKit = _dyld_shared_cache_contains_path(sk) || access(sk, F_OK) == 0;
        BOOL diskArbitration = _dyld_shared_cache_contains_path(da) || access(da, F_OK) == 0, try15 = kDMDriveEject15Ready || DMTestFlag("/tmp/msb-eject15");
        can = storageKit || (diskArbitration && try15) ? 1 : 0;
        DMLog([NSString stringWithFormat:@"[eject] drive eject %@", storageKit ? @"available (StorageKit, through MacStatusBar&Dock's helper)"
               : can ? @"available (no StorageKit: DiskArbitration, through MacStatusBar&Dock's helper -- the 15 path, NOT tried on a real drive yet)"
               : diskArbitration ? @"not offered on this iPadOS yet (no StorageKit; the DiskArbitration eject waits for its test with a real drive)"
               : @"not on this iPadOS (neither StorageKit nor DiskArbitration): drives are never ejected, no Eject offered"]);
    }
    return can == 1;
}

// ---- the drives being ejected (their sidebar row shows a spinner in place of the Eject button, as on a Mac) ----
static NSMutableSet<NSString *> *gDriveEjecting;
static BOOL DMDriveEjecting(NSString *root) { return root && [gDriveEjecting containsObject:DMFinderNorm(root)]; }
static void DMDriveEjectingChanged(void) {
    for (DMNativeWindow *w in DMNativeWindowsEverywhere()) if ([w isKindOfClass:[DMFinderWindow class]] && ![w isKindOfClass:[DMFinderOpsHost class]]) [(DMFinderWindow *)w dm_reloadSidebar];
    DMDeskVolEjectStateChanged();
}

// ---- asking the root helper (a queue of its own: one eject at a time, the answer waited for off the main thread) ----
static dispatch_queue_t DMDriveEjectQueue(void) {
    static dispatch_queue_t q; static dispatch_once_t once;
    dispatch_once(&once, ^{ q = dispatch_queue_create("msbd.finder.eject", DISPATCH_QUEUE_SERIAL); });
    return q;
}
// The answer to our request: only root's own file in root's folder (lstat: a regular file of uid 0), and only with our request's id.
static NSString *DMDriveEjectReadAnswer(NSString *rid) {
    struct stat st;
    if (lstat(kMSBDEjectAnswerFile, &st) != 0 || !S_ISREG(st.st_mode) || st.st_uid != 0 || st.st_size > 4096) return nil;
    return MSBDEjectAnswerLine([NSData dataWithContentsOfFile:@kMSBDEjectAnswerFile], rid);
}
static NSString *DMDriveEjectAsk(NSString *root) {
    if (!MSBDEjectHelperRunning()) return kMSBDEjectNoHelperLine;   // (said at once: no request is left behind for a helper that isn't there)
    NSString *rid = MSBDEjectNewRequestID();
    __block NSString *answer = nil;
    dispatch_semaphore_t got = dispatch_semaphore_create(0);
    dispatch_queue_t q = dispatch_queue_create("msbd.finder.eject.answer", DISPATCH_QUEUE_SERIAL);
    int token = 0;
    notify_register_dispatch(kMSBDEjectAnswerName, &token, q, ^(int t) {   // (before the request: its answer can't be missed)
        if (answer) return;
        NSString *line = DMDriveEjectReadAnswer(rid);
        if (line) { answer = line; dispatch_semaphore_signal(got); }
    });
    NSDictionary *req = @{ @"id": rid, @"volume": root, @"at": @([[NSDate date] timeIntervalSince1970]) };
    if (!MSBDAskedPut(kMSBDAskEject, (__bridge CFDictionaryRef)req)) { if (token) notify_cancel(token); return @MSBDAskedNotPut; }
    notify_post(kMSBDEjectRequestName);
    // (the post says "look"; the file itself is looked at every half second too -- a post that never came, or a registration that failed, costs
    //  half a second, not the whole wait)
    NSString *polled = nil;
    for (CFAbsoluteTime until = CFAbsoluteTimeGetCurrent() + kMSBDEjectWait; !polled && CFAbsoluteTimeGetCurrent() < until; ) {
        if (dispatch_semaphore_wait(got, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC))) == 0) break;
        polled = DMDriveEjectReadAnswer(rid);
    }
    if (token) notify_cancel(token);
    __block NSString *line = nil;
    dispatch_sync(q, ^{ line = answer; });   // (the answer's block has run, or never will now)
    if (line || polled) return line ?: polled;
    // no answer in time: our request is taken back while the helper has not read it (a helper starting later never acts on it; it is too old for
    // it by then anyway, common/DriveEject.h)
    MSBDAskedTakeBack(kMSBDAskEject, (__bridge CFStringRef)rid);
    return kMSBDEjectNoAnswerLine;
}
// Our own windows let go of a drive before it is asked to go (700): a film or a PDF in Quick Look, and a folder whose size is counted, held it, and it was
// said that an app is using it. What was typed in a text window in the last second is saved first.
static void DMDriveLetGo(NSString *root) {
    for (DMNativeWindow *w in DMNativeWindowsEverywhere()) {
        if ([w isKindOfClass:[DMQuickLookWindow class]]) { if (DMFinderInside(DMFinderNorm(((DMQuickLookWindow *)w).file), root)) [w close]; }
        else if ([w isKindOfClass:[DMTextWindow class]]) { if (DMFinderInside(DMFinderNorm(((DMTextWindow *)w).file), root)) [(DMTextWindow *)w dm_save]; }
        else if ([w isKindOfClass:[DMFinderWindow class]] && DMFinderInside(DMFinderNorm(((DMFinderWindow *)w).path), root)) DMFinderSizeCancel(w, nil);
    }
}
// A drive that went (pulled out, or ejected elsewhere): what Quick Look shows from it goes. (A text window stays as it is: it holds what was typed, and
// can save it when the drive is back.)
static void DMDriveGoneWindows(void) {
    for (DMNativeWindow *w in DMNativeWindowsEverywhere()) {
        NSString *f = [w isKindOfClass:[DMQuickLookWindow class]] ? DMFinderNorm(((DMQuickLookWindow *)w).file) : nil;
        if (f.length && DMFinderInside(f, kFinderLiveFiles) && !DMFinderDriveRoot(f)) [w close];
    }
}
static void DMDriveEjectAnswered(NSString *root, NSString *name, NSString *line) {
    [gDriveEjecting removeObject:root];
    DMDriveEjectingChanged();
    DMLog([NSString stringWithFormat:@"[eject] %@: \"%@\"", name, line]);
    if ([line hasPrefix:@"ok"]) { DMDeskVolNoteExpectedEject(root); DMFinderDrivesForget(); DMFinderDrivesCheck(@"ejected"); return; }   // (the sidebar and the windows follow at once)
    NSMutableSet *dirs = [NSMutableSet set];   // (it stays: the sizes that were stopped for it are counted again)
    for (DMNativeWindow *w in DMNativeWindowsEverywhere()) if ([w isKindOfClass:[DMFinderWindow class]] && DMFinderInside(DMFinderNorm(((DMFinderWindow *)w).path), root)) [dirs addObject:DMFinderNorm(((DMFinderWindow *)w).path)];
    if (dirs.count) DMFinderRefreshFolders(dirs);
    NSString *title = nil, *message = nil;
    if (MSBDEjectMessage(line, name, &title, &message)) DMFinderLooseSheet(title, message, nil, NO, nil, nil);
}
static BOOL gDriveEjectConfirmedMulti = NO;
// The eject of one drive: root = its volume folder (Finder's spelling), name = what Finder calls it. Main thread.
static void DMDriveEject(NSString *root, NSString *name) {
    if (!gFinderOn || !DMDriveCanEject() || !root.length || DMGARefuses(@"Eject")) return;
    root = DMFinderNorm(root);
    if (!gDriveEjecting) gDriveEjecting = [NSMutableSet set];
    if ([gDriveEjecting containsObject:root]) return;   // (under way already: a second click does nothing, as on a Mac)
    if (!gDriveEjectConfirmedMulti && DMDeskVolConfirmMultiPartitionEject(root, name, ^{
        gDriveEjectConfirmedMulti = YES;
        DMDriveEject(root, name);
        gDriveEjectConfirmedMulti = NO;
    })) return;
    DMDeskVolNoteExpectedEject(root);
    DM_FEATURE_MARK("finder-drive-eject");
#if DEBUG
    if (DMTestFlag("/tmp/msb-feject-ok")) { DMLog([NSString stringWithFormat:@"[eject] (test) %@ would be ejected now -- the helper not asked", name]); return; }
    NSString *fake = [[NSString stringWithContentsOfFile:@"/tmp/msb-feject-answer" encoding:NSUTF8StringEncoding error:nil] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (fake.length) {   // (tests: the helper's answer as given, after a second -- the spinner and the dialog without a drive or the helper)
        [gDriveEjecting addObject:root]; DMDriveEjectingChanged();
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), dispatch_get_main_queue(), ^{ DMDriveEjectAnswered(root, name, fake); });
        return;
    }
#endif
    [gDriveEjecting addObject:root];
    DMDriveEjectingChanged();
    DMDriveLetGo(root);
    DMLog([NSString stringWithFormat:@"[eject] %@ (%@): asking MacStatusBar&Dock's helper", name, root]);
    dispatch_async(DMDriveEjectQueue(), ^{
        dispatch_sync(DMTextQueue(), ^{});   // (a text window's save on its way to the drive)
        NSString *line = DMDriveEjectAsk(root);
        dispatch_async(dispatch_get_main_queue(), ^{ DMDriveEjectAnswered(root, name, line); });
    });
}

// ---- File > Eject and Command-E ----
// What they eject: the selected items that are connected drives themselves (their volume folders), else the drive the window's folder is on.
static NSArray<NSDictionary *> *DMDriveEjectTargets(DMFinderWindow *f) {
    if (!f || !DMDriveCanEject()) return @[];
#ifdef MSBD_M11_UNIT_TEST
    if (gMSBDTestDriveTargetsFn) return gMSBDTestDriveTargetsFn(f);
#endif
    NSMutableArray *out = [NSMutableArray array];
    for (DMFinderItem *x in [f dm_selectedItems]) {
        NSDictionary *d = x.dir ? DMFinderDriveInfo(DMFinderReal(x.path)) : nil;
        if (d && ![out containsObject:d]) [out addObject:d];
    }
    if (out.count) return out;
    NSString *root = f.path.length ? DMFinderDriveRoot(DMFinderReal(f.path)) : nil;
    NSDictionary *d = root ? DMFinderDriveInfo(root) : nil;
    return d ? @[d] : @[];
}
static NSString *DMDriveEjectTitle(NSArray<NSDictionary *> *targets) { return targets.count == 1 ? [NSString stringWithFormat:@"Eject “%@”", targets[0][@"t"]] : @"Eject"; }
static void DMDriveEjectFromWindow(DMFinderWindow *f) {
#ifdef MSBD_M11_UNIT_TEST
    if (gMSBDTestDriveEjectWinFn) { gMSBDTestDriveEjectWinFn(f); return; }
#endif
    NSArray<NSDictionary *> *targets = DMDriveEjectTargets(f);
    if (!targets.count) { DMLog(@"[eject] File > Eject: no drive selected or shown"); return; }
    for (NSDictionary *d in targets) if (!DMDriveEjecting(d[@"p"])) DMDriveEject(d[@"p"], d[@"t"]);
}
// File > Eject (Command-E), after Move to Trash as on a Mac (StatusBar.x's File menu: before its last separator): "Eject “NAME”" for one drive,
// greyed when there is none to eject; not there at all where this iPadOS can't eject (15 until its eject is tried: nothing eject-related shown).
static NSArray *DMDriveEjectMenuWith(NSArray *items, DMFinderWindow *f) {
    if (!DMDriveCanEject()) return items;
    NSArray<NSDictionary *> *targets = DMDriveEjectTargets(f);
    __weak DMFinderWindow *wf = f;   // (the window the File menu was opened for, still open and not minimized: never another one looked up when the row fires, audit M7 of 1.8.7.2)
    DMRow *r = [[DMRow alloc] initWithTitle:DMDriveEjectTitle(targets) enabled:targets.count > 0 handler:DMCloseThen(^{ DMFinderWindow *w = wf; if (DMFinderMenuCanAct(w)) DMDriveEjectFromWindow(w); })];
    r.hint = @"⌘E";
    NSUInteger sep = [items indexOfObjectWithOptions:NSEnumerationReverse passingTest:^BOOL(id x, NSUInteger i, BOOL *stop) { return x == [NSNull null]; }];
    NSMutableArray *m = [items mutableCopy];
    [m insertObject:r atIndex:sep == NSNotFound ? m.count : sep];
    return m;
}

// ==== SECTION: DockTrash ====
// DockTrash.h -- Finder's side of the Dock's Trash (1.7.0), included into StatusBar.x after Finder.h. The bin itself is the Dock's (dock/TrashIcon.m),
// the rules both share are common/DockTrash.h. Finder owns the Trash: it keeps the bin's empty / full state current (how many items Finder's
// Trash and the connected drives' Trashes hold, the state of kMSBDTrashStateName -- watched with the kernel's folder events, no polling), shows the
// Trash in a Finder window for a tap or Open, empties it with its own question for Empty Trash, and ejects the drives a drag drops on the bin.
// Only while Settings > Dock > Show Trash in Dock is on (the Dock's own switch, read here too) and Finder is on: otherwise nothing here runs.
#import "../common/DockTrash.h"

static BOOL gDockTrashOn = NO;   // (the bin is wanted: the Dock's switch, with Finder on)
static BOOL DMDockTrashPrefOn(void) {
    CFStringRef dom = CFSTR("com.besiktasliseba.dockmagnification");
    CFPreferencesAppSynchronize(dom);
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("showTrash"), dom, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    BOOL on = !(v && CFGetTypeID(v) == CFBooleanGetTypeID() && !CFBooleanGetValue(v));   // (on unless switched off since 1.8.6: dock/Dock.x, new installs)
    if (v) CFRelease(v);
    return on;
}

// ---- the bin's state: how many items the Trash holds ----
// Finder's Trash and every connected drive's Trash (<volume>/.Trashes/501), the folders Finder's Trash window shows and Empty Trash erases -- each
// only when it is a real folder of its own (DMFinderTrashIsSound / DMFinderDriveTrashIsSound), as Finder itself uses them.
static NSArray<NSString *> *DMDockTrashFolders(void) {
    NSMutableArray *a = [NSMutableArray array];
    if (DMFinderTrashIsSound()) [a addObject:kFinderTrash];
    for (NSString *t in DMFinderDriveTrashes()) if (DMFinderDriveTrashIsSound(t)) [a addObject:t];
    return a;
}
static NSUInteger DMDockTrashCountNow(void) {
    NSUInteger n = 0;
    for (NSString *d in DMDockTrashFolders()) n += MSBDTrashCountNames([[NSFileManager defaultManager] contentsOfDirectoryAtPath:d error:nil]);
    return n;
}
static void DMDockTrashPublish(NSUInteger n) {
    static int token = 0; static long long last = -1;
    if (!token && notify_register_check(kMSBDTrashStateName, &token) != NOTIFY_STATUS_OK) { token = 0; return; }
    if ((long long)n == last) return;
    last = (long long)n;
    notify_set_state(token, (uint64_t)n);
    notify_post(kMSBDTrashStateName);
    DMLog([NSString stringWithFormat:@"[trash] Finder's Trash holds %lu item(s): the Dock's bin is %@", (unsigned long)n, n ? @"full" : @"empty"]);
}
// Counted off the main thread (a Trash of thousands of items is still only one listing per folder), at most once every 0.3 s; a change while a count
// runs is counted again right after it (never a stale bin).
static void DMDockTrashRecount(NSString *why) {
    static BOOL pending = NO, again = NO;
    if (pending) { again = YES; return; }
    pending = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        NSUInteger n = DMDockTrashCountNow();
        dispatch_async(dispatch_get_main_queue(), ^{
            pending = NO;
            if (gDockTrashOn) DMDockTrashPublish(n);
            if (again) { again = NO; DMDockTrashRecount(@"changed while counting"); }
        });
    });
}
// The folders are watched (a vnode source each: an item put in or taken out writes the folder), whoever changes them -- Finder, Filza, a shell.
// A Trash not made yet: the folder it will be made in is watched instead (Finder's: /var/mobile; a drive's: its .Trashes, else the volume).
static NSMutableDictionary<NSString *, dispatch_source_t> *gDockTrashWatch;
static NSUInteger gDockTrashWatchGen = 0;
static void DMDockTrashWatchFolders(void) {
    if (!gDockTrashWatch) gDockTrashWatch = [NSMutableDictionary dictionary];
    NSUInteger gen = ++gDockTrashWatchGen;
    if (!gDockTrashOn) {
        for (NSString *d in gDockTrashWatch.allKeys) { dispatch_source_cancel(gDockTrashWatch[d]); [gDockTrashWatch removeObjectForKey:d]; }
        return;
    }
    NSMutableArray<NSString *> *trashes = [NSMutableArray arrayWithObject:kFinderTrash];
    [trashes addObjectsFromArray:DMFinderDriveTrashes()];
    NSSet<NSString *> *already = [NSSet setWithArray:gDockTrashWatch.allKeys];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        NSMutableSet<NSString *> *want = [NSMutableSet set];
        for (NSString *t in trashes) {
            NSString *w = t;
            for (int up = 0; up < 3 && w.length > 1; up++) {   // (the Trash, or the nearest folder above it that is there)
                struct stat st;
                if (lstat(w.fileSystemRepresentation, &st) == 0 && S_ISDIR(st.st_mode)) break;
                w = w.stringByDeletingLastPathComponent;
            }
            if (w.length > 1) [want addObject:w];
        }
        NSMutableDictionary<NSString *, NSNumber *> *opened = [NSMutableDictionary dictionary];
        for (NSString *d in want) {
            if ([already containsObject:d]) continue;
            int fd = open(d.fileSystemRepresentation, O_EVTONLY);   // (an event-only descriptor: it never keeps a drive from being ejected)
            if (fd >= 0) opened[d] = @(fd);
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!gDockTrashOn || gen != gDockTrashWatchGen) {
                for (NSNumber *n in opened.allValues) close(n.intValue);
                return;
            }
            for (NSString *d in gDockTrashWatch.allKeys) if (![want containsObject:d]) { dispatch_source_cancel(gDockTrashWatch[d]); [gDockTrashWatch removeObjectForKey:d]; }
            for (NSString *d in opened) {
                int fd = opened[d].intValue;
                if (gDockTrashWatch[d]) { close(fd); continue; }
                dispatch_source_t src = dispatch_source_create(DISPATCH_SOURCE_TYPE_VNODE, (uintptr_t)fd, DISPATCH_VNODE_WRITE | DISPATCH_VNODE_DELETE | DISPATCH_VNODE_RENAME | DISPATCH_VNODE_REVOKE, dispatch_get_main_queue());
                if (!src) { close(fd); continue; }
                NSString *dir = d;
                dispatch_source_set_event_handler(src, ^{
                    unsigned long flags = dispatch_source_get_data(src);
                    if (flags & (DISPATCH_VNODE_DELETE | DISPATCH_VNODE_RENAME | DISPATCH_VNODE_REVOKE)) {   // (the folder itself went: watched again, or its parent)
                        dispatch_source_cancel(src); [gDockTrashWatch removeObjectForKey:dir];
                        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DMDockTrashWatchFolders(); });
                    } else if (![dir isEqualToString:kFinderTrash] && ![DMFinderDriveTrashes() containsObject:dir]) {
                        DMDockTrashWatchFolders();   // (a folder above a Trash changed: the Trash may have just been made)
                    }
                    DMDockTrashRecount(@"a Trash folder changed");
                });
                dispatch_source_set_cancel_handler(src, ^{ close(fd); });
                dispatch_resume(src);
                gDockTrashWatch[d] = src;
            }
        });
    });
}
// (Finder.h DMFinderDrivesCheck: a drive came or went -- its Trash is watched and counted, or no longer)
static void DMDockTrashDrivesChanged(void) {
    if (!gDockTrashOn) return;
    DMDockTrashWatchFolders();
    DMDockTrashRecount(@"the drives changed");
}
// A connected display (a TV) whose Dock shows the Trash: its own Show Trash in Dock, ON by default even with the iPad's off (dock/Dock.x
// DMDockShowsTrash; 1.8.7 per display, DisplayPrefs.h), so the bin's state, Open, Empty and drops are served then too.
static BOOL DMDockTrashExternalDisplay(void) {
    BOOL ipad = DMDockTrashPrefOn();
    for (UIScreen *s in DMDispScreens()) if (s != [UIScreen mainScreen] && DMDispBool(s, "dock", "showTrash", ipad)) return YES;
    return NO;
}
// The Dock's switch (its settings post the Dock's change), Finder's own, or a display coming or going: the watch runs only while a bin is wanted.
// At SpringBoard's start (StatusBar.x %ctor, gDMInCtor) the Dock's switch alone decides: a display's own needs UIKit's screens, and asking for
// them from the constructor, inside dyld's loading of this part, hung SpringBoard at every start on some iPads, with Finder on and Show Trash in
// Dock off (GitHub #16, 1.8.6 to 1.8.7.5: UIKit's first screen set-up waited on FrontBoard's listener thread, which waited on dyld). The displays
// are asked once the main queue runs, after every initializer: this applies once more then. The connect, display and prefs observers
// (DMDockTrashInit) are as before.
static void DMDockTrashApplyPref(void) {
    BOOL on = gFinderOn && (DMDockTrashPrefOn() || (!gDMInCtor && DMDockTrashExternalDisplay()));
    if (gFinderOn && !on && gDMInCtor) {
        static BOOL queued = NO;
        if (!queued) { queued = YES; dispatch_async(dispatch_get_main_queue(), ^{ DMDockTrashApplyPref(); }); }
        DMLog(@"[trash] SpringBoard's start: the iPad's Show Trash in Dock is off; a display's own is asked once the start is over");
    }
    if (on == gDockTrashOn) { if (on) DMDockTrashRecount(@"settings"); return; }
    gDockTrashOn = on;
    DMLog([NSString stringWithFormat:@"[trash] the Dock's Trash is %@", on ? @"on: Finder watches its Trash for the bin" : @"off"]);
    DMDockTrashWatchFolders();
    if (on) { DM_FEATURE_MARK("finder-dock-trash"); DMDockTrashRecount(@"switched on"); }
}

// ---- the bin's tap, Open, Empty Trash ----
// A tap, or Open in its menu: a Finder window on the Trash -- one that already shows it comes to the front (a minimized one comes back), else a new
// one opens, as a Mac's Dock does. Finder's other windows stay where they are.
static void DMDockTrashOpen(void) {
    if (!gFinderOn || DMGARefuses(@"the Dock's Trash")) return;
    DM_FEATURE_MARK("finder-dock-trash-open");
    DMFinderWindow *open = nil, *mini = nil;
    for (DMNativeWindow *w in [gNativeWindows reverseObjectEnumerator]) {
        if (![w isKindOfClass:[DMFinderWindow class]] || [w isKindOfClass:[DMFinderOpsHost class]]) continue;
        if (![DMFinderNorm(((DMFinderWindow *)w).path) isEqualToString:kFinderTrash]) continue;
        if (w.hidden) { if (!mini) mini = (DMFinderWindow *)w; } else if (!open) open = (DMFinderWindow *)w;
    }
    if (open) { [open.superview bringSubviewToFront:open]; [open activate]; }
    else if (mini) [mini show];
    else DMFinderOpen(kFinderTrash, YES);
    DMLog([NSString stringWithFormat:@"[trash] the Dock's Trash: %@", open ? @"its Finder window came to the front" : mini ? @"its minimized Finder window came back" : @"a new Finder window on the Trash"]);
}
// Empty Trash in the bin's menu: Finder's own question ("Are you sure you want to permanently erase the items in the Trash?") and its own erase --
// the same as Finder's Empty Trash (Finder.h -emptyTrash), run by Finder's operations outside a window, so its question is a dialog over
// everything, as a Mac's Dock asks. Nothing in the Trash: nothing is asked (the row is greyed then anyway). Counted off the main thread, as the
// bin's state is (DMDockTrashRecount): every drive's Trash is listed too, and a slow drive held SpringBoard there; the question comes on it.
static void DMDockTrashEmpty(void) {
    if (!gFinderOn || DMGARefuses(@"Empty Trash (Dock)")) return;
    DM_FEATURE_MARK("finder-dock-trash-empty");
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSUInteger n = DMDockTrashCountNow();
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!gFinderOn) return;
            if (!n) { DMLog(@"[trash] Empty Trash from the Dock: the Trash is empty, nothing to ask"); return; }
            DMLog(@"[trash] Empty Trash from the Dock: Finder's question");
            [DMFinderOps() emptyTrash];
        });
    });
}

// ---- the drives a drag drops on the bin: ejected ----
// The way the Files app ejects a drive, through MacStatusBar&Dock's root helper: DriveEject.h (DMDriveEject), the same as Finder's sidebar Eject
// button and File > Eject. Nothing is forced: a drive in use stays, and Finder says so in a Mac's words.
// Whether this iPadOS can eject a drive at all (DriveEject.h DMDriveCanEject): where it can't, the bin never turns into Eject and a drive dropped
// on it is refused (common/DockTrash.h canEject; KT, 1.7.0).
static BOOL DMDockTrashCanEject(void) { return DMDriveCanEject(); }
static void DMDockTrashEject(NSArray<NSString *> *roots) {
    if (!gFinderOn || !DMDockTrashCanEject() || DMGARefuses(@"Eject (Dock)")) return;
    for (NSString *root in roots) {
        NSDictionary *d = DMFinderDriveInfo(DMFinderNorm(root));
        if (!d) { DMLog(@"[trash] eject: that drive is not connected any more"); continue; }
        DMLog([NSString stringWithFormat:@"[trash] eject: %@", d[@"t"]]);
        DM_FEATURE_MARK("finder-dock-trash-eject");
        DMDriveEject(d[@"p"], d[@"t"]);
    }
}

// ---- Finder's drags and the bin (Finder.h DMFinderDragMove / DMFinderDragEnd / DMFinderDragBegin / DMFDFinish) ----
// The bin under a screen point (the Dock's view, found by its class as the Downloads stack is), when it is shown and takes drops.
static UIView *DMFDTrashIconAt(CGPoint sp) {
    if (!gDockTrashOn) return nil;
    Class c = NSClassFromString(@"DMTrashIconView");
    if (!c || ![c instancesRespondToSelector:NSSelectorFromString(@"dm_trashTarget")]) return nil;
    for (UIWindow *w in DMAllWindows()) {
        if (w.hidden || w.alpha < 0.01 || !DMFDOnItsScreen(w) || ![NSStringFromClass([w class]) isEqualToString:@"SBFloatingDockWindow"]) continue;
        NSMutableArray *todo = [NSMutableArray arrayWithObject:w];
        while (todo.count) {
            UIView *v = todo.lastObject; [todo removeLastObject];
            if (v.hidden || v.alpha < 0.01) continue;
            if ([v isKindOfClass:c]) {
                CGRect r = CGRectInset([v convertRect:v.bounds toCoordinateSpace:w.screen.coordinateSpace], -4.0, -4.0);
                if (CGRectContainsPoint(r, sp)) return v;
                continue;
            }
            [todo addObjectsFromArray:v.subviews];
        }
    }
    return nil;
}
// An item is a connected drive itself: its own folder is the volume's (the mount point).
static BOOL DMFDTrashIsDriveRoot(DMFinderItem *x) {
    if (!x.dir) return NO;
    NSString *real = DMFinderReal(x.path);
    return [DMFinderDriveRoot(real) isEqualToString:real];
}
// At a drag's start: is it a drag of drives (the bin shows Eject for it)? One look at the first item decides for any other drag (cheap: a drag of
// thousands of files is not checked item by item here). Never where drives can't be ejected (DMDockTrashCanEject).
static BOOL DMFDTrashDragEjects(DMFDrag *d) {
    if (!gDockTrashOn || !d.items.count || !DMDockTrashCanEject()) return NO;
    for (DMFinderItem *x in d.items) if (!DMFDTrashIsDriveRoot(x)) return NO;
    return YES;
}
// What the drag's items are for the bin: each one a drive itself, in the Trash already, or one Finder may move (common/DockTrash.h). Worked out
// once per drag, the first time it is over the bin (the items do not change while it lasts).
static MSBDTrashDrop DMFDTrashDropFor(DMFDrag *d) {
    if (d.trashKind >= 0) return (MSBDTrashDrop)d.trashKind;
    NSUInteger n = d.items.count;
    if (!n) return MSBDTrashDropNone;
    MSBDTrashItem *it = calloc(n, sizeof *it);
    if (!it) return MSBDTrashDropRefuse;
    NSUInteger i = 0;
    for (DMFinderItem *x in d.items) {
        it[i].driveRoot = DMFDTrashIsDriveRoot(x);
        it[i].inTrash = DMFinderInOwnTrash(x.path);
        it[i].canChange = DMFinderCanChange(x.path);
        i++;
    }
    MSBDTrashDrop r = MSBDTrashDropFor(it, n, DMDockTrashCanEject());
    free(it);
    d.trashKind = r;
    return r;
}
// Every bin of the Dock (the iPad's, an external display's): -dm_setEject: on or off.
static void DMFDTrashSetEject(BOOL on) {
    Class c = NSClassFromString(@"DMTrashIconView");
    SEL s = NSSelectorFromString(@"dm_setEject:");
    if (!c || ![c instancesRespondToSelector:s]) return;
    for (UIWindow *w in DMAllWindows()) {
        if (![NSStringFromClass([w class]) isEqualToString:@"SBFloatingDockWindow"]) continue;
        NSMutableArray *todo = [NSMutableArray arrayWithObject:w];
        while (todo.count) {
            UIView *v = todo.lastObject; [todo removeLastObject];
            if ([v isKindOfClass:c]) { ((void (*)(id, SEL, BOOL))objc_msgSend)(v, s, on); continue; }
            [todo addObjectsFromArray:v.subviews];
        }
    }
}
// The drop on the bin: Move to Trash through Finder's operations (the window the drag came from, else Finder's host for drags from the desktop and
// the Downloads stack -- the policy's sheets, Undo, Put Back, the desktop's places for Put Back), or the drives ejected. Items already in the Trash
// stay where they are; nothing to do or not allowed: the picture just goes back.
static void DMFDTrashTakeDrop(DMFDrag *d) {
    MSBDTrashDrop kind = DMFDTrashDropFor(d);
    NSArray<DMFinderItem *> *items = [d.items copy];
    if (kind == MSBDTrashDropEject) {
        DMLog([NSString stringWithFormat:@"[trash] drop on the bin: %lu drive(s) to eject", (unsigned long)items.count]);
        DMFDFinish(d, YES);
        DMDockTrashEject([items valueForKey:@"path"]);
        return;
    }
    if (kind != MSBDTrashDropTrash) {
        DMLog([NSString stringWithFormat:@"[trash] drop on the bin: %@", kind == MSBDTrashDropNone ? @"nothing to do (already in the Trash)"
              : @"refused (an item Finder may not move, drives and files together, or a drive where this iPadOS can't eject)"]);
        DMFDFinish(d, NO);
        return;
    }
    NSMutableArray *paths = [NSMutableArray array];
    for (DMFinderItem *x in items) if (!DMFinderInOwnTrash(x.path)) [paths addObject:x.path];
    DMFinderWindow *host = DMFDFromFinderWindow(d) ? d.from : DMFinderOps();
    DMLog([NSString stringWithFormat:@"[trash] drop on the bin: %lu item(s) to the Trash (from %@)", (unsigned long)paths.count, DMFDFromFinderWindow(d) ? @"a Finder window" : @"the desktop or the Downloads stack"]);
    d.movedAway = paths.count > 0;
    DMFDFinish(d, YES);
    [host dm_trashItems:paths];
}
// The badge on the picture over the bin: the "no" sign where the drop is refused, none otherwise (a Move to Trash is no copy: no "+").
static void DMFDTrashHover(DMFDrag *d, UIView *bin) {
    DMFDIconHover(d, bin);
    MSBDTrashDrop kind = DMFDTrashDropFor(d);
    d.checkedDest = nil;   // (the folder checks are for folders: the next folder is checked again)
    DMFDBadge(d, kind == MSBDTrashDropRefuse ? 0 : -1);
}

// From Finder's start (Finder.h DMFinderDockInit, once Finder is on): the bin's requests, and the Dock's switch.
static void DMDockTrashInit(void) {
    static int t1, t2, t3;
    if (t1) return;
    notify_register_dispatch(kMSBDTrashOpenName, &t1, dispatch_get_main_queue(), ^(int t) { DMDockTrashOpen(); });
    notify_register_dispatch(kMSBDTrashEmptyName, &t2, dispatch_get_main_queue(), ^(int t) { DMDockTrashEmpty(); });
    notify_register_dispatch("com.besiktasliseba.dockmagnification/prefsChanged", &t3, dispatch_get_main_queue(), ^(int t) { DMDockTrashApplyPref(); });
    for (NSString *n in @[UIScreenDidConnectNotification, UIScreenDidDisconnectNotification])   // (a TV's Dock has the bin by default)
        [[NSNotificationCenter defaultCenter] addObserverForName:n object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *note) { DMDockTrashApplyPref(); }];
    static int t4;   // (1.8.7: a display's own Show Trash in Dock changed; the layer's cache read first, as the order of two observers is not known)
    notify_register_dispatch(MSBD_DISP_NOTIFY, &t4, dispatch_get_main_queue(), ^(int t) { DMDispReload(); DMDockTrashApplyPref(); });
    DMDockTrashApplyPref();
}

#if DEBUG
// ---- tests (the trash_ trigger, debug builds only) ----
// trash_state: the switch, the count, the watched folders, the bin on screen
// trash_open / trash_empty: what the bin's tap / Empty Trash do
// trash_button:<title>: press the button of that title in our dialog (the question Empty Trash asks, an eject's answer)
// trash_drag:<from>|<arg>|<steps>|<drop>: a whole Finder drag ending on the bin, by Finder's own code (no injected touches: nothing on the Home
//   Screen is ever dragged by a test): from = desk (arg: a desktop item's name, lifted by the desktop's own code), paths (arg: paths joined by ","
//   -- the Downloads stack's way in), finder (arg: an item's name in the front Finder window); steps = moves on the way (the last ones over the
//   bin); drop = 1 drops it there, 0 lets go, hold leaves it over the bin, away leaves it held above the Dock, not over the bin (trash_release:<0|1>
//   ends it)
static void DMDockTrashTest(NSString *spec) {
    NSRange r = [spec rangeOfString:@":"];
    NSString *act = r.location == NSNotFound ? spec : [spec substringToIndex:r.location], *arg = r.location == NSNotFound ? @"" : [spec substringFromIndex:r.location + 1];
    UIView *bin = nil;
    Class bc = NSClassFromString(@"DMTrashIconView");
    for (UIWindow *w in DMAllWindows()) {
        if (![NSStringFromClass([w class]) isEqualToString:@"SBFloatingDockWindow"] || w.hidden) continue;
        NSMutableArray *todo = [NSMutableArray arrayWithObject:w];
        while (todo.count && !bin) { UIView *v = todo.lastObject; [todo removeLastObject]; if (bc && [v isKindOfClass:bc] && !v.hidden) bin = v; else [todo addObjectsFromArray:v.subviews]; }
        if (bin) break;
    }
    CGRect bf = bin ? [bin convertRect:bin.bounds toCoordinateSpace:bin.window.screen.coordinateSpace] : CGRectNull;
    CGPoint bc0 = CGPointMake(CGRectGetMidX(bf), CGRectGetMidY(bf));
    if ([act isEqualToString:@"state"]) {
        DMLog([NSString stringWithFormat:@"[trash] test state: on %d (Finder %d, switch %d), count now %lu, folders %@, watched %@, bin %@, drive eject %d", gDockTrashOn, gFinderOn, DMDockTrashPrefOn(),
               (unsigned long)DMDockTrashCountNow(), DMDockTrashFolders(), gDockTrashWatch.allKeys, bin ? NSStringFromCGRect(bf) : @"none", DMDockTrashCanEject()]);
        return;
    }
    if ([act isEqualToString:@"open"]) { DMDockTrashOpen(); return; }
    if ([act isEqualToString:@"empty"]) { DMDockTrashEmpty(); return; }
    if ([act isEqualToString:@"at"]) { NSArray *q = [arg componentsSeparatedByString:@","]; CGPoint p = q.count == 2 ? CGPointMake([q[0] doubleValue], [q[1] doubleValue]) : bc0;
        DMLog([NSString stringWithFormat:@"[trash] test at %@: the bin %@", NSStringFromCGPoint(p), DMFDTrashIconAt(p) ? @"is there" : @"is not there"]); return; }
    if ([act isEqualToString:@"button"]) {
        UIView *o = gOverlay; NSMutableArray *todo = o ? [NSMutableArray arrayWithObject:o] : [NSMutableArray array]; UIButton *hit = nil;
        while (todo.count && !hit) { UIView *v = todo.lastObject; [todo removeLastObject]; if ([v isKindOfClass:[UIButton class]] && [[(UIButton *)v titleForState:UIControlStateNormal] isEqualToString:arg]) hit = (UIButton *)v; else [todo addObjectsFromArray:v.subviews]; }
        NSMutableArray *labels = [NSMutableArray array];
        if (o) { NSMutableArray *t2 = [NSMutableArray arrayWithObject:o]; while (t2.count) { UIView *v = t2.lastObject; [t2 removeLastObject]; if ([v isKindOfClass:[UILabel class]] && ((UILabel *)v).text.length) [labels addObject:((UILabel *)v).text]; [t2 addObjectsFromArray:v.subviews]; } }
        DMLog([NSString stringWithFormat:@"[trash] test button \"%@\": %@ (dialog texts: %@)", arg, hit ? @"pressed" : @"not found", [labels componentsJoinedByString:@" / "]]);
        [hit sendActionsForControlEvents:UIControlEventTouchUpInside];
        return;
    }
    if ([act isEqualToString:@"release"]) { DMFinderDragEnd(bc0, [arg isEqualToString:@"1"], NO); return; }
    if (![act isEqualToString:@"drag"]) { DMLog([NSString stringWithFormat:@"[trash] test: unknown %@", spec]); return; }
    NSArray *q = [arg componentsSeparatedByString:@"|"];
    if (q.count < 4 || !bin) { DMLog([NSString stringWithFormat:@"[trash] test drag: %@", bin ? @"want <from>|<arg>|<steps>|<drop>" : @"no bin on screen"]); return; }
    NSString *from = q[0], *what = q[1], *dropMode = q[3]; int steps = MAX(1, [q[2] intValue]);
    CGPoint start = CGPointZero;
    if ([from isEqualToString:@"desk"]) {
        DMDesktopItemView *v = nil;
        NSMutableArray *todo = gDesktop ? [NSMutableArray arrayWithObject:gDesktop] : [NSMutableArray array];
        while (todo.count && !v) { UIView *x = todo.lastObject; [todo removeLastObject]; if ([x isKindOfClass:[DMDesktopItemView class]] && [((DMDesktopItemView *)x).item.name isEqualToString:what]) v = (DMDesktopItemView *)x; else [todo addObjectsFromArray:x.subviews]; }
        if (!v) { DMLog([NSString stringWithFormat:@"[trash] test drag: no desktop item %@", what]); return; }
        start = [v convertPoint:CGPointMake(CGRectGetMidX(v.bounds), CGRectGetMidY(v.bounds)) toCoordinateSpace:v.window.screen.coordinateSpace];
        ((void (*)(id, SEL, id))objc_msgSend)(gDesktop, NSSelectorFromString(@"dm_select:"), @[v.item.path]);   // (the desktop's own selection and lift)
        ((void (*)(id, SEL, CGPoint, id, BOOL))objc_msgSend)(gDesktop, NSSelectorFromString(@"dm_liftAt:held:option:"), start, v, NO);
    } else if ([from isEqualToString:@"paths"]) {
        start = CGPointMake(bc0.x - 300.0, bc0.y - 400.0);
        if (!MSBDFinderDragBeginPaths([what componentsSeparatedByString:@","], start, CGRectZero, nil)) { DMLog(@"[trash] test drag: Finder did not take the paths"); return; }
    } else if ([from isEqualToString:@"finder"]) {
        DMFinderWindow *f = DMFinderFront(); DMFinderItem *it = nil;
        for (DMFinderItem *x in DMFinderList(f.path, NO, NULL)) if ([x.name isEqualToString:what]) it = x;
        if (!f || !it) { DMLog([NSString stringWithFormat:@"[trash] test drag: no front Finder window with %@", what]); return; }
        start = [f convertPoint:CGPointMake(CGRectGetMidX(f.bounds), CGRectGetMidY(f.bounds)) toCoordinateSpace:f.window.screen.coordinateSpace];
        DMFinderDragBegin(f, @[it], start);
    } else if ([from isEqualToString:@"drive"]) {   // (a drive, as the sidebar's drag starts it: the front window's sidebar)
        DMFinderWindow *f = DMFinderFront(); DMFinderItem *it = DMFinderItemFor(what);
        if (!f || !it) { DMLog(@"[trash] test drag: no front Finder window or no such drive folder"); return; }
        start = [f convertPoint:CGPointMake(40.0, CGRectGetMidY(f.bounds)) toCoordinateSpace:f.window.screen.coordinateSpace];
        DMFinderDragBegin(f, @[it], start);
    } else { DMLog([NSString stringWithFormat:@"[trash] test drag: unknown source %@", from]); return; }
    DMLog([NSString stringWithFormat:@"[trash] test drag from %@ (%@): %d moves to the bin at %@, then %@", from, what, steps, NSStringFromCGPoint(bc0), dropMode]);
    __block int k = 0;
    __block void (^step)(void);
    void (^s)(void) = ^{
        k++;
        CGFloat t = MIN(1.0, (CGFloat)k / steps);
        CGPoint end = [dropMode isEqualToString:@"away"] ? CGPointMake(bc0.x - 260.0, bc0.y - 420.0) : bc0;
        CGPoint p = CGPointMake(start.x + (end.x - start.x) * t, start.y + (end.y - start.y) * t);
        DMFinderDragMove(p, NO);
        if (k < steps + 2) { void (^n)(void) = step; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.05 * NSEC_PER_SEC)), dispatch_get_main_queue(), n); return; }
        step = nil;
        DMFDrag *d = gFD;
        DMLog([NSString stringWithFormat:@"[trash] test drag over the bin: kind %ld, eject shown %d, badge %@", (long)(d ? DMFDTrashDropFor(d) : -9), d.ejectShown, d.badge.hidden ? @"none" : @"shown"]);
        if ([dropMode isEqualToString:@"hold"] || [dropMode isEqualToString:@"away"]) return;
        if ([from isEqualToString:@"desk"]) { DMFinderDragEnd(bc0, [dropMode isEqualToString:@"1"], NO); ((void (*)(id, SEL))objc_msgSend)(gDesktop, NSSelectorFromString(@"dm_dragEnded")); }
        else DMFinderDragEnd(bc0, [dropMode isEqualToString:@"1"], NO);
    };
    step = s;
    s();
}
#endif
// ==== END SECTION: DockTrash ====

// ==== Explicit Module API Implementations (MSBDNativeWindowFinder.h) ====

MSBD_INTERNAL BOOL MSBDNativeMayOpen(NSString *what) { return DMNativeMayOpen(what); }
MSBD_INTERNAL CGRect MSBDNativeDesktop(void) { return DMNativeDesktop(); }
MSBD_INTERNAL UIWindow *MSBDNativeLayerWindow(void) { return gNativeLayer; }
// (87: the desktop module's bridge to the folder painter: MacFolder.h is included here only)
MSBD_INTERNAL void MSBDCoreDeskDrawFolder(CGContextRef c, CGFloat s) { DMDesktopDrawFolder(c, s); }

// Settings > Mac Status Bar > Finder: on, Finder's windows, menus, Go menu places and Dock icon are there and its hooks are installed (once, at
// the start or when switched on -- no respring either way); off, Finder's windows close (its folders, Quick Look, TextEdit) and nothing opens one
// (the hooks, if installed, only look at native windows: with none they do nothing). The Dock hides its Finder icon itself (it reads the same switch).
static BOOL DMFinderPrefOn(void) {
#ifdef MSBD_M11_UNIT_TEST
    extern int gMSBDTestFinderPrefOverride;
    if (gMSBDTestFinderPrefOverride >= 0) return gMSBDTestFinderPrefOverride != 0;
#endif
    CFPreferencesAppSynchronize(MSB_DOMAIN);
    CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("finderEnabled"), MSB_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    BOOL on = !v || (CFGetTypeID(v) == CFBooleanGetTypeID() ? CFBooleanGetValue(v) : (CFGetTypeID(v) == CFNumberGetTypeID() ? [(__bridge NSNumber *)v boolValue] : YES));
    if (v) CFRelease(v);
    return on;
}
// Finder's own native windows (its folders, Quick Look, TextEdit, its progress window): they go when Finder is switched off. Activity Monitor and Display Settings are
// native windows of their own and stay.
static BOOL DMNativeIsFinders(DMNativeWindow *w) {
    return [w isKindOfClass:[DMFinderWindow class]] || [w isKindOfClass:[DMQuickLookWindow class]] || [w isKindOfClass:[DMProgressWindow class]] || [w isKindOfClass:[DMTextWindow class]]
        || ([w isMemberOfClass:[DMNativeWindow class]] && [w.appName isEqualToString:@"Finder"]);   // (the plain one a question of Finder's stands in: DMFinderAskOn)
}
static void DMFinderApplyPref(void) {
    static BOOL hooked = NO;
    BOOL on = DMFinderPrefOn() && !DMCtorSkip("finder");
    if (on) DMNativeHooksInit();   // (at once: the desktop uses them before any window opens)
    if (on && !hooked) {
        hooked = YES;
        DMFinderDockInit();     // (the Dock's Finder icon: its taps, and Finder's window count for its dot)
    }
    DMDesktopApplyPref();   // (Show Desktop Icons: the same notification -- the tick puts the desktop up or takes it away)
    DMLockFirstPageApplyPref();   // (Fix View to First Page: the same notification -- lazy Home Screen page-lock hooks, 1.8.9.4)
    DMFinderSortChanged();  // (Keep Folders on Top: the same notification -- Finder's windows sort again, 1.8.4.2 item 4)
    if (on == gFinderOn) return;
    gFinderOn = on;
    DMDockTrashApplyPref();   // (the Dock's Trash follows Finder: DockTrash.h)
    DMNativeMenuBarChanged(); // (1.8.9.4: the desktop's View title follows Finder on the iPad's bar)
    DMLog([NSString stringWithFormat:@"[finder] Finder %@", on ? @"on" : @"off: its windows close"]);
    if (on) return;
    // (a close makes the last native window active, so one that was not -- Activity Monitor behind the apps while Finder is switched off in
    //  Settings -- would come forward with the keyboard: the active window stays so, else none is active)
    DMNativeWindow *keep = gNativeActive && !DMNativeIsFinders(gNativeActive) ? gNativeActive : nil;
    // (a window leaves the list as it closes. A TextEdit window whose text could not be saved stays and asks: taken off the list here it was hidden with
    //  its question, or stood there and took no tap, 672)
    for (DMNativeWindow *w in DMNativeWindowsEverywhere()) if (DMNativeIsFinders(w)) [w close];
    BOOL asks = gNativeActive && DMNativeIsFinders(gNativeActive) && gNativeActive.hasSheet;
    if (gNativeActive != keep && !asks) DMNativeSetActive(keep);
    DMNativeApplyLevel();
}
MSBD_INTERNAL void MSBDFinderApplyPref(void) { DMFinderApplyPref(); }

MSBD_INTERNAL UIWindow *__strong *MSBDNativeLayerPtr(void) { return &gNativeLayer; }
MSBD_INTERNAL UIView *__strong *MSBDNativeRotatorPtr(void) { return &gNativeRotator; }
MSBD_INTERNAL UIWindow *__strong *MSBDNativePinnedLayerPtr(void) { return &gNativePinnedLayer; }
MSBD_INTERNAL UIView *__strong *MSBDNativePinnedRotatorPtr(void) { return &gNativePinnedRotator; }
MSBD_INTERNAL NSMutableArray<DMNativeWindow *> *__strong *MSBDNativeWindowsPtr(void) { return &gNativeWindows; }
MSBD_INTERNAL DMNativeWindow *__strong *MSBDNativeActivePtr(void) { return &gNativeActive; }
MSBD_INTERNAL NSString *__strong *MSBDNativeFrontAtActivationPtr(void) { return &gNativeFrontAtActivation; }
MSBD_INTERNAL CFTimeInterval *MSBDNativeActivatedAtPtr(void) { return &gNativeActivatedAt; }
MSBD_INTERNAL BOOL *MSBDNativeAwayPtr(void) { return &gNativeAway; }
MSBD_INTERNAL id __strong *MSBDNativeFocusLockPtr(void) { return &gNativeFocusLock; }
MSBD_INTERNAL BOOL *MSBDNativeLastHitChromePtr(void) { return &gNativeLastHitChrome; }
MSBD_INTERNAL BOOL *MSBDFinderOnPtr(void) { return &gFinderOn; }
MSBD_INTERNAL DMFDrag *__strong *MSBDFinderDragPtr(void) { return &gFD; }
MSBD_INTERNAL UIView *__strong *MSBDFinderCustomTilePtr(void) { return &gFDCustomTile; }
MSBD_INTERNAL CGPoint *MSBDFinderCustomGrabPtr(void) { return &gFDCustomGrab; }
MSBD_INTERNAL NSUInteger *MSBDFinderAppIconGenPtr(void) { return &gFinderAppIconGen; }
MSBD_INTERNAL NSMutableArray<NSString *> *__strong *MSBDFinderClipboardPtr(void) { return &gFinderClipboard; }
MSBD_INTERNAL MSBDFinderDesktopFoldersChangedFn *MSBDFinderDesktopFoldersChangedPtr(void) { return &gFinderDesktopFoldersChanged; }
MSBD_INTERNAL MSBDFinderDesktopPlaceForFn *MSBDFinderDesktopPlaceForPtr(void) { return &gFinderDesktopPlaceFor; }
MSBD_INTERNAL int *MSBDDriveIconStylePtr(void) { return &gDriveIconStyle; }
MSBD_INTERNAL NSInteger *MSBDNativeOurPasteChangeCountPtr(void) { return &gDMOurPasteChangeCount; }
MSBD_INTERNAL void MSBDNativeNoteOwnPasteboardCopy(void) { DMNoteOwnPasteboardCopy(); }
MSBD_INTERNAL CGRect *MSBDNativeOwnKeyboardFramePtr(void) { return &gOwnKeyboardFrame; }
MSBD_INTERNAL _Atomic int *MSBDNativeScrollTurnPtr(void) { return &gDMNativeScrollTurn; }
MSBD_INTERNAL _Atomic int *MSBDNativePinnedScrollTurnPtr(void) { return &gDMNativePinnedScrollTurn; }

MSBD_INTERNAL void MSBDNativeDrawMacFolder(CGContextRef c, CGFloat s) { DMDesktopDrawFolder(c, s); }
MSBD_INTERNAL int MSBDDriveIconStyleStored(void) { return DMDriveIconStyleStored(); }
MSBD_INTERNAL void MSBDDrivePicturesForget(void) { DMDrivePicturesForget(); }
MSBD_INTERNAL UIImage *MSBDDrivePictureInStyle(int kind, CGFloat side, int style) { return DMDrivePictureInStyle(kind, side, style); }
MSBD_INTERNAL UIImage *MSBDDrivePicture(int kind, CGFloat side) { return DMDrivePicture(kind, side); }
MSBD_INTERNAL int MSBDDriveMediumRemovable(NSString *from) { return DMDriveMediumRemovable(from); }

MSBD_INTERNAL id MSBDNativeLayerHitTest(UIWindow *self, SEL _cmd, CGPoint p, UIEvent *e) { return DMNativeLayerHitTest(self, _cmd, p, e); }
MSBD_INTERNAL UIWindow *MSBDNativeEnsureLayer(void) { return DMNativeLayer(); }
MSBD_INTERNAL void MSBDNativeUpdateRotationNow(void) { DMNativeUpdateRotation(); }
MSBD_INTERNAL UIView *MSBDNativeHost(void) { return DMNativeHost(); }
MSBD_INTERNAL CGFloat MSBDNativeFrontLevel(void) { return DMNativeFrontLevel(); }
MSBD_INTERNAL void MSBDNativeApplyLevel(void) { DMNativeApplyLevel(); }
MSBD_INTERNAL void MSBDNativeSyncTextEffectsLevel(void) { DMNativeSyncTextEffectsLevel(); }
MSBD_INTERNAL DMNativeWindow *MSBDNativeActiveApp(void) { return DMNativeActiveApp(); }
MSBD_INTERNAL BOOL MSBDNativeAnyActive(void) { return DMNativeAnyActive(); }
MSBD_INTERNAL NSString *MSBDNativeLightsToken(void) { return DMNativeLightsToken(); }
MSBD_INTERNAL void MSBDNativeSetActive(DMNativeWindow *w) { DMNativeSetActive(w); }
MSBD_INTERNAL void MSBDNativeStepBack(NSString *why) { DMNativeStepBack(why); }
#if MSBD_EXT15
MSBD_INTERNAL CGRect MSBDNativeFinderDockIcon(UIScreen *screen) { return screen ? DMNativeDockIconOn(screen) : CGRectNull; }
#endif
MSBD_INTERNAL void MSBDNativeBringAllToFront(DMNativeWindow *active) { DMNativeBringAllToFront(active); }
MSBD_INTERNAL UIWindow *MSBDNativeWindowTaking(CGPoint p, CGFloat aboveLevel) { return DMNativeWindowTaking(p, aboveLevel); }
MSBD_INTERNAL DMNativeWindow *MSBDNativeWindowAtScreenPoint(CGPoint p) { return DMNativeWindowAtScreenPoint(p); }
MSBD_INTERNAL DMNativeWindow *MSBDNativeWindowForTouch(UITouch *t, BOOL *onChrome) { return DMNativeWindowForTouch(t, onChrome); }
MSBD_INTERNAL BOOL MSBDNativeViewNearlyScreen(UIView *v) { return DMViewNearlyScreen(v); }
MSBD_INTERNAL UIView *MSBDNativeKeyboardWindowHit(UIWindow *w, CGPoint wp) { return DMKeyboardWindowHit(w, wp); }
MSBD_INTERNAL BOOL MSBDNativePointOnOwnKeyboard(CGPoint p) { return DMPointOnOwnKeyboard(p); }
MSBD_INTERNAL BOOL MSBDNativePointOnKeyboardOf(CGPoint p, UIScreen *screen) { return DMPointOnKeyboardOf(p, screen ?: [UIScreen mainScreen]); }   // (a reply typed in a Mac banner, on whichever display)
MSBD_INTERNAL void MSBDNativeNotePress(UIEvent *e) { DMNativeNotePress(e); }
MSBD_INTERNAL void MSBDNativeTouchBegan(UITouch *t) { DMNativeTouchBegan(t); }
MSBD_INTERNAL CGRect MSBDNativeClamp(CGRect f, CGSize minSize) { return DMNativeClamp(f, minSize); }
MSBD_INTERNAL CGRect MSBDNativeResized(CGRect start, CGPoint d, int tag, CGSize minSize, CGRect desk, BOOL inside) { return DMNativeResized(start, d, tag, minSize, desk, inside); }
MSBD_INTERNAL BOOL MSBDNativeHandlePress(UIPress *p) { return DMNativeHandlePress(p); }
MSBD_INTERNAL BOOL MSBDNativeWindowKeys(DMNativeWindow *w, UIKey *key) { return DMNativeWindowKeys(w, key); }
MSBD_INTERNAL void MSBDNativeLayoutOneForDesktop(DMNativeWindow *w, CGRect desk) { DMNativeLayoutOneForDesktop(w, desk); }
MSBD_INTERNAL void MSBDNativeLayoutForDesktop(BOOL log) { DMNativeLayoutForDesktop(log); }
MSBD_INTERNAL void MSBDNativeFocus(BOOL take) { DMNativeFocus(take); }
MSBD_INTERNAL void MSBDNativeKeysForLock(BOOL locked) { DMNativeKeysForLock(locked); }

MSBD_INTERNAL NSString *MSBDFinderNorm(NSString *p) { return DMFinderNorm(p); }
MSBD_INTERNAL NSString *MSBDFinderReal(NSString *p) { return DMFinderReal(p); }
MSBD_INTERNAL NSArray<NSDictionary *> *MSBDFinderDrives(void) { return DMFinderDrives(); }
MSBD_INTERNAL NSDictionary *MSBDFinderDriveInfo(NSString *root) { return DMFinderDriveInfo(root); }
MSBD_INTERNAL NSString *MSBDFinderOnMyIPad(void) { return DMFinderOnMyIPad(); }
MSBD_INTERNAL NSSet<NSString *> *MSBDFinderHiddenApps(void) { return DMFinderHiddenApps(); }
MSBD_INTERNAL NSArray<NSDictionary *> *MSBDFinderAppFoldersScan(void) { return DMFinderAppFoldersScan(); }
MSBD_INTERNAL NSString *MSBDFinderDesktopFolder(BOOL make) { return DMFinderDesktopFolder(make); }
MSBD_INTERNAL NSArray<NSDictionary *> *MSBDFinderSidebar(void) { return DMFinderSidebar(); }
MSBD_INTERNAL BOOL MSBDFinderInOwnTrash(NSString *p) { return DMFinderInOwnTrash(p); }
MSBD_INTERNAL BOOL MSBDFinderCanChange(NSString *path) { return DMFinderCanChange(path); }
MSBD_INTERNAL BOOL MSBDFinderCanWriteInto(NSString *dir) { return DMFinderCanWriteInto(dir); }
MSBD_INTERNAL NSArray<DMFinderItem *> *MSBDFinderList(NSString *path, BOOL hidden, NSError **err) { return DMFinderList(path, hidden, err); }
MSBD_INTERNAL int MSBDFinderDriveKind(NSString *mountPoint) { return DMFinderDriveKind(mountPoint); }
MSBD_INTERNAL UIImage *MSBDFinderIcon(DMFinderItem *it, CGFloat side) { return DMFinderIcon(it, side); }
MSBD_INTERNAL UIImage *MSBDFinderThumb(DMFinderItem *it, CGFloat side, void (^done)(void)) { return DMFinderThumb(it, side, done); }
MSBD_INTERNAL UIImage *MSBDFinderAliasArrow(UIImage *base) { return DMFinderAliasArrow(base); }
MSBD_INTERNAL UIImage *MSBDFinderIconWithAlias(DMFinderItem *it, CGFloat side) { return DMFinderIconWithAlias(it, side); }
MSBD_INTERNAL void MSBDFinderSortChanged(void) { DMFinderSortChanged(); }
MSBD_INTERNAL BOOL MSBDFinderTaken(NSString *p) { return DMFinderTaken(p); }
MSBD_INTERNAL NSString *MSBDFinderFreeName(NSString *dir, NSString *name, NSString *suffix) { return DMFinderFreeName(dir, name, suffix); }
MSBD_INTERNAL void MSBDFinderQuickLookProbe(void) {
#if DEBUG
    DMQuickLookProbe();
#endif
}
MSBD_INTERNAL void MSBDFinderQuickLookOpenFrom(NSString *path, id<DMQuickLookBrowser> browser) { DMQuickLookOpenFrom(path, browser); }
MSBD_INTERNAL void MSBDFinderQuickLookOpen(NSString *path) { DMQuickLookOpen(path); }
MSBD_INTERNAL BOOL MSBDFinderPictureInMenuWindow(void) { return DMFDPictureInMenuWindow(); }
MSBD_INTERNAL NSURL *MSBDFinderContainer(NSString *bundle) { return DMFDContainer(bundle); }
MSBD_INTERNAL BOOL MSBDFinderFromFinderWindow(DMFDrag *d) { return DMFDFromFinderWindow(d); }
MSBD_INTERNAL void MSBDFinderPlaceTile(DMFDrag *d, CGPoint sp) { DMFDPlaceTile(d, sp); }
MSBD_INTERNAL UIView *MSBDFinderDownloadsIconAt(CGPoint sp) { return DMFDDownloadsIconAt(sp); }
MSBD_INTERNAL NSString *MSBDFinderIconFolder(UIView *icon) { return DMFDIconFolder(icon); }
MSBD_INTERNAL void MSBDFinderRecMove(CFTimeInterval took) {
#if DEBUG
    DMFDRecMove(took);
#else
    (void)took;
#endif
}
MSBD_INTERNAL void MSBDFinderFinishDrag(DMFDrag *d, BOOL ok) { DMFDFinish(d, ok); }
MSBD_INTERNAL void MSBDFinderDragBegin(DMFinderWindow *from, NSArray<DMFinderItem *> *items, CGPoint sp) { DMFinderDragBegin(from, items, sp); }
MSBD_INTERNAL BOOL MSBDFinderCopies(DMFDrag *d, NSString *dest) { return DMFDCopies(d, dest); }
MSBD_INTERNAL void MSBDFinderDragMove(CGPoint sp, BOOL option) { DMFinderDragMove(sp, option); }
MSBD_INTERNAL void MSBDFinderDropInto(DMFDrag *d, NSString *dest, DMFinderWindow *host, NSString *where) { DMFDDropInto(d, dest, host, where); }
MSBD_INTERNAL void MSBDFinderDragEnd(CGPoint sp, BOOL drop, BOOL option) { DMFinderDragEnd(sp, drop, option); }
MSBD_INTERNAL void MSBDFinderTestDragTo(NSString *spec) {
#if DEBUG
    DMFinderTestDragTo(spec);
#else
    (void)spec;
#endif
}
MSBD_INTERNAL NSArray<NSString *> *MSBDFinderShareApps(void) { return DMFinderShareApps(); }
MSBD_INTERNAL void MSBDFinderShareTo(NSArray<DMFinderItem *> *items, NSString *bundle, DMFinderWindow *from) { DMFinderShareTo(items, bundle, from); }
MSBD_INTERNAL UIAction *MSBDFinderInstallAction(DMFinderItem *it, DMFinderWindow *w, dispatch_block_t before) { return DMFinderInstallAction(it, w, before); }
MSBD_INTERNAL NSArray<UIMenuElement *> *MSBDFinderCompressRows(NSArray<DMFinderItem *> *items, DMFinderWindow *w) { return DMFinderCompressRows(items, w); }
MSBD_INTERNAL UIMenu *MSBDFinderOpenWithMenu(DMFinderItem *it, DMFinderWindow *w, dispatch_block_t before) { return DMFinderOpenWithMenu(it, w, before); }
MSBD_INTERNAL void MSBDFinderMenuPanel(UIControl *o, NSArray *rows, CGRect anchor, BOOL beside, NSInteger tag) { DMFinderMenuPanel(o, rows, anchor, beside, tag); }
MSBD_INTERNAL void MSBDFinderShowMenuIn(UIView *host, UIMenu *menu, CGPoint screenPoint) { DMFinderShowMenuIn(host, menu, screenPoint); }
MSBD_INTERNAL dispatch_queue_t MSBDFinderFileQueue(void) { return DMFinderFileQueue(); }
MSBD_INTERNAL void MSBDFinderSetOrigin(NSString *p, NSString *origin) { DMFinderSetOrigin(p, origin); }
MSBD_INTERNAL NSString *MSBDFinderOrigin(NSString *p) { return DMFinderOrigin(p); }
MSBD_INTERNAL void MSBDFinderSetDesktopPlace(NSString *p, NSString *place) { DMFinderSetDesktopPlace(p, place); }
MSBD_INTERNAL NSError *MSBDFinderError(NSString *text) { return DMFinderError(text); }
MSBD_INTERNAL NSError *MSBDFinderPrepareTrash(NSString *t) { return DMFinderPrepareTrash(t); }
MSBD_INTERNAL NSError *MSBDFinderRemove(NSString *p) { return DMFinderRemove(p); }
MSBD_INTERNAL void MSBDFinderRefreshFolders(NSSet<NSString *> *dirs) { DMFinderRefreshFolders(dirs); }
MSBD_INTERNAL void MSBDFinderPushUndo(NSString *kind, NSString *what, NSArray<NSArray<NSString *> *> *pairs) { DMFinderPushUndo(kind, what, pairs); }
MSBD_INTERNAL void MSBDFinderLooseSheet(NSString *title, NSString *message, NSString *action, BOOL destructive, void (^then)(NSString *text), void (^cancel)(void)) { DMFinderLooseSheet(title, message, action, destructive, then, cancel); }
MSBD_INTERNAL DMFinderWindow *MSBDFinderOps(void) { return DMFinderOps(); }
MSBD_INTERNAL DMFinderWindow *MSBDFinderFront(void) { return DMFinderFront(); }
MSBD_INTERNAL DMFinderWindow *MSBDFinderFrontOnDisplay(void) {   // (the display's own bar: its Finder menu)
#if MSBD_EXT15
    return (DMFinderWindow *)MSBDDisplayFinderFront();
#else
    return nil;
#endif
}
MSBD_INTERNAL BOOL MSBDFinderNamedInBar(void) { return DMFinderNamedInBar(); }
MSBD_INTERNAL BOOL MSBDFinderMenuCanAct(DMFinderWindow *f) { return DMFinderMenuCanAct(f); }
MSBD_INTERNAL DMFinderWindow *MSBDFinderMenuWindow(void) { return DMFinderMenuWindow(); }
MSBD_INTERNAL void MSBDFinderOpenLegacy(NSString *path, BOOL newWindow) { DMFinderOpen(path, newWindow); }
MSBD_INTERNAL void MSBDFinderDockInit(void) { DMFinderDockInit(); }
// (F64, statusbar/MSBDDownloadPlace.m)
MSBD_INTERNAL NSString *MSBDFinderMayPlace(NSString *dir, unsigned long long bytes, NSError **err) { return DMFinderMayPlace(dir, bytes, err); }
MSBD_INTERNAL NSString *MSBDFinderPlaceDownload(NSString *src, NSString *dir, NSString *name, NSString *ident, NSString *box, NSError **err) { return DMFinderPlaceDownload(src, dir, name, ident, box, err); }

MSBD_INTERNAL void MSBDFinderICleanRespring(NSString *line) { DMFinderICleanRespring(line); }
MSBD_INTERNAL void MSBDFinderICleanAfterTick(void) { DMFinderICleanAfterTick(); }

MSBD_INTERNAL BOOL MSBDFinderFFOpenDockFolder(id icon, NSString *what) { return DMFFOpenDockFolder(icon, what); }
MSBD_INTERNAL id MSBDFinderFFMenuFolder(UIView *iconView) { return DMFFMenuFolder(iconView); }
MSBD_INTERNAL UIMenu *MSBDFinderFFMenuWithRow(UIMenu *m, id folderIcon) { return DMFFMenuWithRow(m, folderIcon); }
MSBD_INTERNAL NSArray<DMRow *> *MSBDFinderFFRows(id jbIcon) { return DMFFRows(jbIcon); }
MSBD_INTERNAL void MSBDFinderFFDebugMenu(UIMenu *m, UIView *iconView) {
#if DEBUG
    DMFFDebugMenu(m, iconView);
#else
    (void)m; (void)iconView;
#endif
}
MSBD_INTERNAL BOOL MSBDFinderFFTrigger(NSString *cmd) {
#if DEBUG
    return DMFFTrigger(cmd);
#else
    (void)cmd; return NO;
#endif
}

MSBD_INTERNAL BOOL MSBDFinderTextViewEditKey(UITextView *text, UIKey *key, BOOL editable) { return DMTextViewEditKey(text, key, editable); }
MSBD_INTERNAL BOOL MSBDFinderTextWindowOpen(NSString *path, dispatch_block_t otherwise) { return DMTextWindowOpen(path, otherwise); }

MSBD_INTERNAL BOOL MSBDDriveCanEject(void) { return DMDriveCanEject(); }
MSBD_INTERNAL BOOL MSBDDriveEjecting(NSString *root) { return DMDriveEjecting(root); }
MSBD_INTERNAL void MSBDDriveEject(NSString *root, NSString *name) { DMDriveEject(root, name); }
MSBD_INTERNAL NSArray *MSBDDriveEjectMenuWith(NSArray *items, DMFinderWindow *f) { return DMDriveEjectMenuWith(items, f); }

MSBD_INTERNAL void MSBDDockTrashApplyPref(void) { DMDockTrashApplyPref(); }
MSBD_INTERNAL void MSBDDockTrashTest(NSString *spec) {
#if DEBUG
    DMDockTrashTest(spec);
#else
    (void)spec;
#endif
}

#if MSBD_EXT15
#include "MSBDNativeWindowDisplay.h"   // (our own windows on an external display: the last part of this unit)
#endif
#ifdef MSBD_M11_UNIT_TEST
int (*gMSBDTestGuardActionFn)(void) = NULL;
const char *gMSBDTestGuardRecordPath = NULL;
void (*gMSBDTestDrawFolderObserver)(void) = NULL;
void (*gMSBDTestNativeFocusFn)(BOOL take) = NULL;
id (*gMSBDTestICleanReadFn)(void) = NULL;
void (*gMSBDTestICleanWriteFn)(NSDictionary *rec) = NULL;
double (*gMSBDTestICleanNowFn)(void) = NULL;
BOOL (*gMSBDTestICleanCrashFn)(double since) = NULL;
void (*gMSBDTestICleanPanelFn)(int state, NSString *text, BOOL offerRespring) = NULL;
int gMSBDTestICleanPid = 0;
int (*gMSBDTestClonefileFn)(const char *src, const char *dst, uint32_t flags) = NULL;
BOOL (*gMSBDTestCoordinatedFn)(NSString *path) = NULL;
void (*gMSBDTestCopiedFn)(void) = NULL;   // (a step of a copy is done, a move is about to be)
int gMSBDTestWrittenOut = -1;   // (what a drive answers when it is told to write everything out)
int gMSBDTestJobs = 0;
void (*gMSBDTestShowMenuFn)(UIMenu *menu, CGPoint sp) = NULL;
int gMSBDTestDriveCanEject = -1;
int gMSBDTestFinderPrefOverride = -1;
BOOL gMSBDTestFinderAlwaysWritable = NO;
BOOL gMSBDTestDisableOpenWith = NO;
BOOL gMSBDTestSkipOpenWithIndex = NO;
BOOL gMSBDTestIdentitySort = NO;
NSArray<DMFinderItem *> *(*gMSBDTestFinderListFn)(NSString *path, BOOL hidden, NSError **err) = NULL;
DMFinderItem *(*gMSBDTestFinderItemForFn)(NSString *path) = NULL;
UIImage *(*gMSBDTestFinderThumbFn)(DMFinderItem *it, CGFloat side, void (^done)(void)) = NULL;
NSArray<NSDictionary *> *(*gMSBDTestDriveTargetsFn)(DMFinderWindow *f) = NULL;
void (*gMSBDTestDriveEjectWinFn)(DMFinderWindow *f) = NULL;

NSString *MSBDTestFinderBundleApp(NSString *container) { return DMFinderBundleApp(container); }
NSString *MSBDTestFinderIPAFileName(NSString *appName, NSString *version) { return DMFinderIPAFileName(appName, version); }
NSString *MSBDTestFinderIPAAppName(NSDictionary *info, NSString *appPath, NSString *shown) { return DMFinderIPAAppName(info, appPath, shown); }
NSString *MSBDTestFinderIPAVersion(NSDictionary *info) { return DMFinderIPAVersion(info); }
NSArray<NSString *> *MSBDTestFinderIPATypes(void) { return DMFinderIPATypes(); }
NSString *MSBDTestFinderIPAPayloadPath(NSString *appPath) { return DMFinderIPAPayloadPath(appPath); }
NSString *MSBDTestFinderStagedPath(NSString *dir, NSString *name) { return DMFinderStagedPath(dir, name); }
BOOL MSBDTestFinderIPAWrite(NSString *appPath, NSString *zip, BOOL (*stopped)(void *), void *ctx, NSString **why) { return DMFinderIPAWrite(appPath, zip, stopped, ctx, why); }
NSDictionary *MSBDTestFinderIPARead(NSString *path) { return DMFinderIPARead(path); }
int MSBDTestFinderVersionCompare(NSString *a, NSString *b) { return DMFinderVersionCompare(a, b); }
NSString *MSBDTestFinderIPAMinimum(NSDictionary *info) { return DMFinderIPAMinimum(info); }
NSString *MSBDTestFinderInstallRefusal(NSDictionary *ipa, NSDictionary *device) { return DMFinderInstallRefusal(ipa, device); }
NSDictionary *MSBDTestFinderInstallQuestion(NSDictionary *ipa, NSString *name, NSDictionary *have) { return DMFinderInstallQuestion(ipa, name, have); }
UIImage *MSBDTestFinderIcon(DMFinderItem *it, CGFloat side) { return DMFinderIcon(it, side); }
BOOL MSBDTestFinderInstallAnywayOn(void) { return DMFinderInstallAnywayOn(); }
NSDictionary *MSBDTestFinderInstallAnywayQuestion(NSDictionary *ipa, NSDictionary *device, NSString *name, NSDictionary *have) { return DMFinderInstallAnywayQuestion(ipa, device, name, have); }
NSString *MSBDTestFinderInstallReason(NSError *err) { return DMFinderInstallReason(err); }
NSDictionary *MSBDTestFinderShareNote(NSArray<NSDictionary *> *apps) { return DMFinderShareNote(apps); }
int MSBDTestFinderMachOEncrypted(NSString *path) { return DMFinderMachOEncrypted(path); }
int MSBDTestFinderIPAEncrypted(NSString *appPath) { return DMFinderIPAEncrypted(appPath); }

BOOL MSBDTestFinderOpenWithCatchAll(NSString *type) { return DMFinderOpenWithCatchAll(type); }
int MSBDTestFinderOpenWithRank(NSDictionary *info, NSString *ext, NSArray<NSString *> *types) { return DMFinderOpenWithRank(info, ext, types); }
NSArray<NSDictionary *> *MSBDTestFinderOpenWithOrder(NSArray<NSDictionary *> *apps) { return DMFinderOpenWithOrder(apps); }
NSString *MSBDTestFinderOpenWithInbox(NSString *container, NSString *fallback) { return DMFinderOpenWithInbox(container, fallback); }

void MSBDTestSetFinderDLHooks(int (*watched)(const char *), uint64_t (*begin)(const char *, const char *, const char *, int64_t, _Atomic int *), void (*update)(uint64_t, int64_t, int64_t), void (*end)(uint64_t, int, const char *)) {
    gFinderDLLooked = YES;
    gFinderDLWatched = watched; gFinderDLBegin = begin; gFinderDLUpdate = update; gFinderDLEnd = end;
}
NSString *MSBDTestFinderDropAt(CGPoint sp) {   // (what a drop there reaches, in the order a drop asks; the Dock's Trash is on)
    gDockTrashOn = YES;
    if (DMFDTrashIconAt(sp)) return @"trash";
    if (DMFDDownloadsIconAt(sp)) return @"downloads";
    if (DMFDFinderAt(sp)) return @"finder window";
    UIView *icon = nil;
    return DMFDAppAt(sp, NULL, NULL) ?: DMFDDesktopAt(sp, &icon) ? @"desktop" : @"none";
}
NSError *MSBDTestFinderTransferTracked(NSString *src, NSString *dst, BOOL copy, BOOL otherVolume) {
    return DMFinderTransferTracked(src, dst, copy, otherVolume);
}
dispatch_queue_t MSBDTestFinderFileQueue(void) { return DMFinderFileQueue(); }
dispatch_queue_t MSBDTestTextQueue(void) { return DMTextQueue(); }
void MSBDTestFinderGoesOn(void) { atomic_store(&gFinderStop, 0); }   // (SpringBoard stayed: 10 s later in the real code)

int MSBDTestFinderStackMenuRows(unsigned what, int *rows, int *usable, int cap) { return DMFinderStackMenuRows(what, rows, usable, cap); }
const char *MSBDTestFinderStackMenuTitle(int row) { return DMFinderStackMenuTitle(row); }
void MSBDTestFinderStackReveal(NSString *path, BOOL rename) { DMFinderStackReveal(path, rename); }

void MSBDTestICleanResetProcessState(void) {
    gICleanAfterLine = nil; gICleanAfterAt = 0; gICleanAfterResprung = NO; gICleanAfterLooked = NO; gICleanAfterAskedAt = 0;
}
NSString *MSBDTestICleanAfterLine(void) { return gICleanAfterLine; }

void MSBDTestSetFakeDrives(NSArray<NSDictionary *> *drives) {
    gMSBDTestFakeDrives = drives;
    os_unfair_lock_lock(&gFinderDrivesLock);
    gFinderDrivesCache = drives;
    gFinderDrivesAt = drives ? CACurrentMediaTime() + 86400.0 : -100.0;
    os_unfair_lock_unlock(&gFinderDrivesLock);
}

@implementation DMFinderWindow (MSBDUnitTestAccess)
- (UITableView *)msbd_testList { return _list; }
- (void)msbd_setTestList:(UITableView *)v { _list = v; }
- (UICollectionView *)msbd_testGrid { return _grid; }
- (void)msbd_setTestGrid:(UICollectionView *)v { _grid = v; }
- (UITableView *)msbd_testSidebar { return _sidebar; }
- (void)msbd_setTestSidebar:(UITableView *)v { _sidebar = v; }
- (void)msbd_setTestPlaces:(NSArray<NSDictionary *> *)p { _places = p; }
- (NSArray<DMFinderItem *> *)msbd_testAll { return _all; }
- (void)msbd_setTestAll:(NSArray<DMFinderItem *> *)a { _all = a; }
- (NSArray<DMFinderItem *> *)msbd_testItems { return _items; }
- (void)msbd_setTestItems:(NSArray<DMFinderItem *> *)a { _items = a; }
- (NSMutableOrderedSet<NSString *> *)msbd_testSel { return _sel; }
- (void)msbd_setTestSel:(NSMutableOrderedSet<NSString *> *)s { _sel = s; }
- (void)msbd_setTestSelectedAnchor:(NSString *)s { _selected = s; }
- (BOOL)msbd_testIcons { return _icons; }
- (void)msbd_setTestIcons:(BOOL)b { _icons = b; }
- (void)msbd_setTestMenuByHold:(BOOL)b { _menuByHold = b; }
- (void)msbd_setTestDragLifted:(BOOL)b { _dragLifted = b; }
- (UITextField *)msbd_testRenameField { return _renameField; }
- (void)msbd_setTestRenameField:(UITextField *)tf { _renameField = tf; }
- (NSArray<NSString *> *)msbd_testSelectWhenListed { return _selectWhenListed; }
- (void)msbd_testMenuByHoldIn:(UIView *)v at:(CGPoint)loc { [self dm_menuByHoldIn:v at:loc of:[self itemAt:loc in:v].path]; }
- (void)msbd_testSetSelection:(NSArray<NSString *> *)paths anchor:(NSString *)anchor { [self dm_setSelection:paths anchor:anchor]; }
@end
#endif
