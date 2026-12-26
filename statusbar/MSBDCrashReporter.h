// MSBDCrashReporter.h -- Internal module interface for M01 MSBDCrashReporter.m (Wave 0 Pilot).
// Public cross-part entry point MSBDOpenLatestSpringBoardCrashReport is declared in ../common/CrossPartAPI.h.
#pragma once

#import "MSBDCoreInternal.h"

@class MSBDCrashSummary;

MSBD_INTERNAL void MSBDCrashReporterLoadPrefs(void);
MSBD_INTERNAL void MSBDCrashReporterNoteAppExit(SBApplication *app, NSString *bid, id context, unsigned domain, unsigned long long code, BOOL wasVoluntaryQuit);
MSBD_INTERNAL void MSBDCrashReporterNoteFront(void);   // (the app in front changed)
MSBD_INTERNAL void MSBDCrashReporterLookAgain(void);   // (each tick: two apps or more in view)
MSBD_INTERNAL void MSBDCrashReporterRecordUserQuit(NSString *bundleID, int pid);
MSBD_INTERNAL void MSBDCrashReporterOpen(MSBDCrashSummary *summary, NSString *ipsPath, NSData *ipsData);
