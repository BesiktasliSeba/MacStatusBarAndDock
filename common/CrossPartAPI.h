// CrossPartAPI.h -- Single canonical contract for every cross-library dlsym export in MacStatusBar&Dock (Wave 0 Pilot).
// Declares all 65 main-line exports (KeyPilot's 3 V1 symbols + 62 inter-part symbols) and the 18 Dock exports of the
// iPadOS 15 external desktop (MSBD_EXT15) with explicit default visibility so enabling -fvisibility=hidden in subsequent steps
// cannot hide any cross-part or third-party entry point. Verified at package build time by tools/check-crosspart-exports.py.
#pragma once

#include <stddef.h>
#include <stdint.h>

#ifndef MSBD_EXPORT
#define MSBD_EXPORT __attribute__((visibility("default")))
#endif

#ifndef MSBD_EXPORT_USED
#define MSBD_EXPORT_USED __attribute__((visibility("default"), used))
#endif

#ifndef MSBD_INTERNAL
#define MSBD_INTERNAL __attribute__((visibility("hidden")))
#endif

// MSBD_PUBLISHED_EXPORT: a MacStatusBarCore function or variable that published 1.8.9.5.1 exported only because it was not static
// (no dlsym caller in this repo). Kept exported so -fvisibility=hidden leaves the export list byte-identical to the published one;
// hiding any of them is its own later change (Wave 2 Step 0a). Not part of the cross-part contract below.
#ifndef MSBD_PUBLISHED_EXPORT
#define MSBD_PUBLISHED_EXPORT __attribute__((visibility("default")))
#endif

#ifdef __cplusplus
extern "C" {
#endif

// ---- Group A: External (KeyPilot V1 ABI) -> MacStatusBarCore.dylib (3 symbols) ----
// EXPORT: MacStatusBarCore MSBDKeyPilotLayoutV1 main
MSBD_EXPORT int MSBDKeyPilotLayoutV1(const char *layout);
// EXPORT: MacStatusBarCore MSBDKeyPilotHomeV1 main
MSBD_EXPORT int MSBDKeyPilotHomeV1(void);
// EXPORT: MacStatusBarCore MSBDKeyPilotHomeEnvironmentV1 main
MSBD_EXPORT int MSBDKeyPilotHomeEnvironmentV1(void);

// ---- Pure-C exports across MacStatusBarCore.dylib, DockMagnification.dylib, and MacCrashBlame.dylib ----
// EXPORT: MacStatusBarCore MSBDMenuBarStateForDock main
MSBD_EXPORT int MSBDMenuBarStateForDock(double *layoutBarOut, double *revealBarOut);
// EXPORT: MacStatusBarCore MSBDMenuBarHeightNow main
MSBD_EXPORT double MSBDMenuBarHeightNow(void);
// EXPORT: MacStatusBarCore MSBDPointerOnIPad main
MSBD_EXPORT int MSBDPointerOnIPad(double gx, double gy, double *nx, double *ny);
// EXPORT: MacStatusBarCore MSBDDesktopFollowPage main
MSBD_EXPORT void MSBDDesktopFollowPage(void);
// EXPORT: MacStatusBarCore MSBDFinderStackMenuClose main
MSBD_EXPORT void MSBDFinderStackMenuClose(void);
// EXPORT: MacStatusBarCore MSBDOpenStatusBarPage main
MSBD_EXPORT void MSBDOpenStatusBarPage(void);
// EXPORT: MacStatusBarCore MSBDOpenLatestSpringBoardCrashReport main
MSBD_EXPORT void MSBDOpenLatestSpringBoardCrashReport(void);

// EXPORT: DockMagnification MSBDDockMenuBarChanged main
MSBD_EXPORT void MSBDDockMenuBarChanged(void);
// EXPORT: DockMagnification MSBDDockHeightAtBottom main
MSBD_EXPORT double MSBDDockHeightAtBottom(void);
// EXPORT: DockMagnification MSBDHomeStripRoom main
MSBD_EXPORT int MSBDHomeStripRoom(double room, int right);
// EXPORT: DockMagnification MSBDDockAutoHideHooks main
MSBD_EXPORT int MSBDDockAutoHideHooks(void);
// EXPORT: DockMagnification MSBDDownloadsIsWatchedPath main
MSBD_EXPORT int MSBDDownloadsIsWatchedPath(const char *path);
// EXPORT: DockMagnification MSBDDownloadsFinderBegin main
MSBD_EXPORT uint64_t MSBDDownloadsFinderBegin(const char *displayName, const char *destFolder, const char *destPath, int64_t totalBytes, _Atomic int *cancelFlagPtr);
// EXPORT: DockMagnification MSBDDownloadsFinderUpdate main
MSBD_EXPORT void MSBDDownloadsFinderUpdate(uint64_t hash40, int64_t completedBytes, int64_t totalBytes);
// EXPORT: DockMagnification MSBDDownloadsFinderEnd main
MSBD_EXPORT void MSBDDownloadsFinderEnd(uint64_t hash40, int status, const char *finalPath);
// EXPORT: DockMagnification MSBDDownloadsNoteICloudStart main
MSBD_EXPORT void MSBDDownloadsNoteICloudStart(const char *ubiquitousPath);
// EXPORT: DockMagnification MSBDDockPositionChosen main
MSBD_EXPORT int MSBDDockPositionChosen(void);
// EXPORT: DockMagnification MSBDDockDotsRefresh main
MSBD_EXPORT void MSBDDockDotsRefresh(void);
// EXPORT: DockMagnification MSBDDockDotsPace main
MSBD_EXPORT void MSBDDockDotsPace(void);

// EXPORT: MacCrashBlame MSBDCrashJudge main
MSBD_EXPORT int MSBDCrashJudge(const char *path, char *blamed, size_t n, char *cause, size_t cn);
// EXPORT: MacCrashBlame MSBDCrashBlame main
MSBD_EXPORT int MSBDCrashBlame(const char *path, char *blamed, size_t n);
// EXPORT: MacCrashBlame MSBDCrashCauseClass main
MSBD_EXPORT int MSBDCrashCauseClass(const char *cause, char *out, size_t n);
// EXPORT: MacCrashBlame MSBDCrashFrames main
MSBD_EXPORT int MSBDCrashFrames(const char *path, char *out, size_t n);
// EXPORT: MacCrashBlame MSBDCrashPid main
MSBD_EXPORT int MSBDCrashPid(const char *path);
// EXPORT: MacCrashBlame MSBDCrashOthers main
MSBD_EXPORT int MSBDCrashOthers(char *out, size_t n);
// EXPORT: MacCrashBlame MSBDCrashFeature main
MSBD_EXPORT int MSBDCrashFeature(const char *report, const char *mapPath, char *action, size_t an, char *detail, size_t dn);

#ifdef __OBJC__
#import <Foundation/Foundation.h>
#include <CoreGraphics/CoreGraphics.h>

@class UIView, UIWindow, UIScreen, UIImage, UIViewController, UIGestureRecognizer, UITargetedPreview, UIPreviewParameters;

// ---- Group B & C (Objective-C): DockMagnification / SpringBoard parts -> MacStatusBarCore.dylib ----
// EXPORT: MacStatusBarCore MSBDDesktopTouchIsOurs main
MSBD_EXPORT BOOL MSBDDesktopTouchIsOurs(UIGestureRecognizer *g);
// EXPORT: MacStatusBarCore MSBDDesktopTouchGivenAway main
MSBD_EXPORT void MSBDDesktopTouchGivenAway(UIGestureRecognizer *g);
// EXPORT: MacStatusBarCore MSBDWindowOnScreen main
MSBD_EXPORT BOOL MSBDWindowOnScreen(void);
// EXPORT: MacStatusBarCore MSBDLockFirstPageHoldsHome main
MSBD_EXPORT BOOL MSBDLockFirstPageHoldsHome(UIView *v);
// EXPORT: MacStatusBarCore MSBDActMonDockRemove main
MSBD_EXPORT BOOL MSBDActMonDockRemove(void);
// EXPORT: MacStatusBarCore MSBDAppsWithWindows main
MSBD_EXPORT NSSet<NSString *> *MSBDAppsWithWindows(void);
// EXPORT: MacStatusBarCore MSBDAppsWithWindowsAway main
MSBD_EXPORT NSSet<NSString *> *MSBDAppsWithWindowsAway(void);
// EXPORT: MacStatusBarCore MSBDOwnAppsRunning main
MSBD_EXPORT NSSet<NSString *> *MSBDOwnAppsRunning(void);
// EXPORT: MacStatusBarCore MSBDAppsBeingQuit main
MSBD_EXPORT NSSet<NSString *> *MSBDAppsBeingQuit(void);
// EXPORT: MacStatusBarCore MSBDFinderStackItemMenu main
MSBD_EXPORT BOOL MSBDFinderStackItemMenu(NSString *path, CGPoint sp, UIView *from, dispatch_block_t open, dispatch_block_t closeStack);
// EXPORT: MacStatusBarCore MSBDFinderStackMenuIsOpen main
MSBD_EXPORT BOOL MSBDFinderStackMenuIsOpen(void);
// EXPORT: MacStatusBarCore MSBDMenuIsOpen main
MSBD_EXPORT BOOL MSBDMenuIsOpen(void);
// EXPORT: MacStatusBarCore MSBDDockHomeBarHome main
MSBD_EXPORT int MSBDDockHomeBarHome(void);
// EXPORT: MacStatusBarCore MSBDDockLevelAfterKeyboard main
MSBD_EXPORT BOOL MSBDDockLevelAfterKeyboard(UIWindow *w, CGFloat level);
// EXPORT: MacStatusBarCore MSBDFinderStackOpenFolder main
MSBD_EXPORT BOOL MSBDFinderStackOpenFolder(NSString *path);
// EXPORT: MacStatusBarCore MSBDOpenTextFileElse main
MSBD_EXPORT BOOL MSBDOpenTextFileElse(NSString *path, dispatch_block_t otherwise);
// EXPORT: MacStatusBarCore MSBDFinderDragBeginPaths main
MSBD_EXPORT BOOL MSBDFinderDragBeginPaths(NSArray<NSString *> *paths, CGPoint sp, CGRect from, UIScreen *screen);
// EXPORT: MacStatusBarCore MSBDFinderDragMoveTo main
MSBD_EXPORT void MSBDFinderDragMoveTo(CGPoint sp, BOOL option);
// EXPORT: MacStatusBarCore MSBDFinderDragEndAt main
MSBD_EXPORT void MSBDFinderDragEndAt(CGPoint sp, BOOL drop, BOOL option);
// EXPORT: MacStatusBarCore MSBDForceQuitApp main
MSBD_EXPORT void MSBDForceQuitApp(NSString *bundleID);
// EXPORT: MacStatusBarCore MSBDForceQuitReady main
MSBD_EXPORT BOOL MSBDForceQuitReady(void);
// EXPORT: MacStatusBarCore MSBDHomeScreenBusy main
MSBD_EXPORT BOOL MSBDHomeScreenBusy(void);
// EXPORT: MacStatusBarCore MSBDCCMacTileHost main
MSBD_EXPORT UIViewController *MSBDCCMacTileHost(int kind);
// EXPORT: MacStatusBarCore MSBDCCMacLayoutInForce main
MSBD_EXPORT BOOL MSBDCCMacLayoutInForce(void);
// EXPORT: MacStatusBarCore MSBDCCActivityMonitorSectionReady main
MSBD_EXPORT BOOL MSBDCCActivityMonitorSectionReady(void);

// ---- Group D (Objective-C): MacStatusBarCore / IconLayout -> DockMagnification.dylib ----
// EXPORT: DockMagnification DMDockNoteWindowedApp main
MSBD_EXPORT void DMDockNoteWindowedApp(NSString *bundleID);
// EXPORT: DockMagnification DMDockReassertLevel main
MSBD_EXPORT void DMDockReassertLevel(BOOL systemUIUp);
// EXPORT: DockMagnification MSBDDockSideIconPreview main
MSBD_EXPORT UITargetedPreview *MSBDDockSideIconPreview(UIView *icon, UIImage *picture, UIPreviewParameters *parameters);
// EXPORT: DockMagnification MSBDDockRecentsFlush main
MSBD_EXPORT void MSBDDockRecentsFlush(NSString *why);
// EXPORT: DockMagnification MSBDDockAutoHides main
MSBD_EXPORT BOOL MSBDDockAutoHides(void);
// EXPORT: DockMagnification MSBDDockAutoHidesOn main
MSBD_EXPORT BOOL MSBDDockAutoHidesOn(UIScreen *s);
// EXPORT: DockMagnification MSBDDownloadsPanelEscape main
MSBD_EXPORT BOOL MSBDDownloadsPanelEscape(void);
// EXPORT: DockMagnification MSBDDownloadsPanelSwitcherClose main
MSBD_EXPORT BOOL MSBDDownloadsPanelSwitcherClose(const char *which);
// EXPORT: DockMagnification MSBDDownloadsPanelShown main
MSBD_EXPORT BOOL MSBDDownloadsPanelShown(void);

// ---- Group E (Objective-C): MacCCGrabber.dylib & MacStatusBarSettings.dylib ----
// EXPORT: MacCCGrabber MSBDCCRAMCPURegistered main
MSBD_EXPORT BOOL MSBDCCRAMCPURegistered(void);
// EXPORT: MacCCGrabber MSBDCCRegisteredControls main
MSBD_EXPORT NSArray<NSString *> *MSBDCCRegisteredControls(void);
// EXPORT: MacStatusBarSettings MSBDWindowsRowListed main
MSBD_EXPORT BOOL MSBDWindowsRowListed(void);
// EXPORT: MacStatusBarSettings MSBDDesktopRowListed main
MSBD_EXPORT BOOL MSBDDesktopRowListed(void);
// EXPORT: MacStatusBarSettings MSBDOptimizePerformanceRowListed main
MSBD_EXPORT BOOL MSBDOptimizePerformanceRowListed(void);
// EXPORT: MacStatusBarSettings MSBDLockScreenRowListed main
MSBD_EXPORT BOOL MSBDLockScreenRowListed(void);
// EXPORT: MacStatusBarSettings MSBDWebAppsRowListed main
MSBD_EXPORT BOOL MSBDWebAppsRowListed(void);
// EXPORT: MacStatusBarSettings MSBDOpenWebAppsRow main
MSBD_EXPORT BOOL MSBDOpenWebAppsRow(void);
// EXPORT: MacStatusBarSettings MSBDMainListRow main
MSBD_EXPORT id MSBDMainListRow(NSString *ident);
// (iPadOS 18: our Settings rows in Settings' sidebar -- statusbar/macstatusbarsettings/SidebarRows18.x; the Dock row and MacSettings' rows hand theirs over)
// EXPORT: MacStatusBarSettings MSBDSidebar18Provide main
MSBD_EXPORT void MSBDSidebar18Provide(NSString *owner, NSArray *(^rows)(void));
// EXPORT: MacStatusBarSettings MSBDSidebar18Reload main
MSBD_EXPORT void MSBDSidebar18Reload(void);
// EXPORT: MacStatusBarSettings MSBDSidebar18Active main
MSBD_EXPORT BOOL MSBDSidebar18Active(void);

// ---- Group F: Ext15Desktop.m (MSBD_EXT15) -> DockMagnification.dylib (18 symbols, tier ext15) ----
// Declared unconditionally with MSBD_EXPORT so the unit defining them inherits default visibility.
// EXPORT: DockMagnification MSBDMagnification ext15
MSBD_EXPORT CGFloat MSBDMagnification(void);
// EXPORT: DockMagnification MSBDLaunchpadClassic ext15
MSBD_EXPORT BOOL MSBDLaunchpadClassic(void);
// EXPORT: DockMagnification MSBDLaunchpadImage ext15
MSBD_EXPORT UIImage *MSBDLaunchpadImage(CGFloat side, BOOL classic);
// EXPORT: DockMagnification MSBDDownloadsShown ext15
MSBD_EXPORT BOOL MSBDDownloadsShown(void);
// EXPORT: DockMagnification MSBDDownloadsFolderImage ext15
MSBD_EXPORT UIImage *MSBDDownloadsFolderImage(CGFloat side);
// EXPORT: DockMagnification MSBDDownloadsRecent ext15
MSBD_EXPORT NSArray<NSDictionary *> *MSBDDownloadsRecent(NSUInteger limit);
// EXPORT: DockMagnification MSBDDownloadsChosenApps ext15
MSBD_EXPORT NSArray<NSString *> *MSBDDownloadsChosenApps(void);
// EXPORT: DockMagnification MSBDDownloadsKnownBrowsers ext15
MSBD_EXPORT NSArray<NSString *> *MSBDDownloadsKnownBrowsers(void);
// EXPORT: DockMagnification MSBDDownloadsSafariOn ext15
MSBD_EXPORT BOOL MSBDDownloadsSafariOn(void);
// EXPORT: DockMagnification MSBDDownloadsSetSource ext15
MSBD_EXPORT void MSBDDownloadsSetSource(NSString *bundleOrSafari, BOOL on);
// EXPORT: DockMagnification MSBDDownloadsOpen ext15
MSBD_EXPORT void MSBDDownloadsOpen(NSString *path, BOOL viaFiles);
// EXPORT: DockMagnification MSBDFinderShown ext15
MSBD_EXPORT BOOL MSBDFinderShown(void);
// EXPORT: DockMagnification MSBDFinderDockPicture ext15
MSBD_EXPORT UIImage *MSBDFinderDockPicture(CGFloat side, CGFloat *cornerRatio, BOOL *fill);
// EXPORT: DockMagnification MSBDDockRunningApps ext15
MSBD_EXPORT NSSet<NSString *> *MSBDDockRunningApps(void);
// EXPORT: DockMagnification MSBDDockBadges ext15
MSBD_EXPORT NSDictionary<NSString *, NSString *> *MSBDDockBadges(void);
// EXPORT: DockMagnification MSBDDockRecentApps ext15
MSBD_EXPORT NSArray<NSString *> *MSBDDockRecentApps(void);
// EXPORT: DockMagnification MSBDDockBouncesOn ext15
MSBD_EXPORT BOOL MSBDDockBouncesOn(void);
// EXPORT: DockMagnification MSBDDockBounceAnimation ext15
MSBD_EXPORT id MSBDDockBounceAnimation(CGFloat pictureHeight, double begin, float repeat);
#endif

#ifdef __cplusplus
}
#endif
