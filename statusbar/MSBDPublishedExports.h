// MSBDPublishedExports.h -- the plain StatusBar.x functions and variables that published 1.8.9.5.1 exported only because they were not
// static (no dlsym caller in this repo). MacStatusBarCore builds with -fvisibility=hidden (statusbar/Makefile); this one declaration each
// keeps them exported (a visibility attribute on a declaration carries over to the definition), so the export list stays identical to
// the published one while every definition line stays as it was. Included by MSBDCoreInternal.h in StatusBar.x only. The module ones
// (DMAudioInCall, DMAudioIsSourceMuted, DMMSWRecordsBeforeRestore, DMWinCardPictureFlag, MSBDChargeQuietInit) carry the attribute on
// their definitions. Hiding any of them is its own later change.
#pragma once

MSBD_PUBLISHED_EXPORT BOOL DMA5ReopenKeepsFrame(NSString *bundleID);
MSBD_PUBLISHED_EXPORT BOOL DMAerialNeedsWarmStartFlag(NSString *bundleID);
MSBD_PUBLISHED_EXPORT BOOL DMAerialWarmStartIfNeeded(NSString *bundleID);
MSBD_PUBLISHED_EXPORT BOOL DMRestoreWantsHidden(NSString *bundleID);
MSBD_PUBLISHED_EXPORT BOOL DMSBLaunchOpensWindow(NSString *bundleID, BOOL suspended, const char *engine);
MSBD_PUBLISHED_EXPORT BOOL DMSofaRelaunchKeepsFrame(NSString *bundleID);
MSBD_PUBLISHED_EXPORT BOOL DMSwallowZetsuRelaunch(NSString *bundleID, const char *engine);
MSBD_PUBLISHED_EXPORT BOOL gMoveKeepsOrderFlag(void);
MSBD_PUBLISHED_EXPORT BOOL gRestoringWindowsFlag(void);
MSBD_PUBLISHED_EXPORT BOOL gWindowSaveOnFlag(void);
MSBD_PUBLISHED_EXPORT CGRect DMSofaRelaunchPlaced(UIView *stage);
MSBD_PUBLISHED_EXPORT NSString *DMSMFrontWindowBundle(void);
MSBD_PUBLISHED_EXPORT NSString *DMSMFrontWindowKey(void);
MSBD_PUBLISHED_EXPORT UIColor *DMIconAccent(NSString *bundleID);
MSBD_PUBLISHED_EXPORT const char *DMSBLaunchEngineFrom(void *caller);
MSBD_PUBLISHED_EXPORT extern BOOL gCCWalkDue;
MSBD_PUBLISHED_EXPORT extern BOOL gFitClosureCheckDue;
MSBD_PUBLISHED_EXPORT extern BOOL gZetsuHiddenForSwitcherFlag;
MSBD_PUBLISHED_EXPORT extern NSMutableSet<NSString *> *gZetsuWarmStartApps;
MSBD_PUBLISHED_EXPORT id DMSMTopAffordanceFor(NSString *bundle);
MSBD_PUBLISHED_EXPORT long DMWantedSceneOrientationForBundle(NSString *bundleID, long current);
MSBD_PUBLISHED_EXPORT void DMA5HoldEntranceFrameNow(UIView *stage);
MSBD_PUBLISHED_EXPORT void DMAerial5WatchNow(void);
MSBD_PUBLISHED_EXPORT void DMClockDiag(void);
MSBD_PUBLISHED_EXPORT void DMFitWatchSyncExtern(void);
MSBD_PUBLISHED_EXPORT void DMInitStageManagerButtonHook(void);
MSBD_PUBLISHED_EXPORT void DMNoteOpenedBeforeRestore(NSString *bundleID);
MSBD_PUBLISHED_EXPORT void DMOutsideTouch(void);
MSBD_PUBLISHED_EXPORT void DMSMFlattenStages(NSString *why);
MSBD_PUBLISHED_EXPORT void DMSMRefreshBars(void);
MSBD_PUBLISHED_EXPORT void DMSMRunAction(UIAction *action, id sender);
MSBD_PUBLISHED_EXPORT void DMSetMoveKeepsOrder(BOOL keep);
MSBD_PUBLISHED_EXPORT void DMSofaRelaunchNow(void);
MSBD_PUBLISHED_EXPORT void DMWhenAppDrawn(NSString *bundleID, BOOL needFront, double timeout, void (^done)(BOOL ready));
MSBD_PUBLISHED_EXPORT void DMZetsuAfterUnlock(void);
MSBD_PUBLISHED_EXPORT void DMZetsuSwitcherCheck(BOOL appearing);
MSBD_PUBLISHED_EXPORT void DMZetsuWarmStart(NSString *bundleID, NSString *why);
