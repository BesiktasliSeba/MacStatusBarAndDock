// CrashNotice.h -- 1.8.9.9 (182): the crash notices (F55: "<app> quit unexpectedly.", the storm summary, the fallback with Copy Report) as a
// card drawn by us, never a UIAlertController. SpringBoard counts every UIAlertController shown in its own process as a system modal alert
// (_willShowAlertController: -> SBModalAlertPresentationCoordinator's "systemModalAlert" deactivation assertion on all scene levels), so while
// the old notice was up every app, one opened afterwards included, stayed inactive (seen in SpringBoard's log). A plain view holds nothing:
// the apps stay active, touches beside the card reach them, and the card stays until one of its buttons (or the lock: AlertQueue.h).
// Plain C (no Objective-C): the button set, its order, the default button and the coalesce text. statusbar/MSBDCrashReporter.m draws the card.
// tools/test-crashnotice.sh.
#pragma once
#include <stdio.h>
#include <stddef.h>

#ifndef MSBD_CRASH_NOTICE_CARD   // (hold switch, ONE: 1 = the card; 0 = 1.8.9.8's UIAlertController notices, which hold the apps inactive)
#define MSBD_CRASH_NOTICE_CARD 1
#endif

enum MSBDCrashNoticeKind { kMSBDCNApp = 0, kMSBDCNStorm = 1, kMSBDCNFallback = 2 };
enum MSBDCrashNoticeButton { kMSBDCNNone = 0, kMSBDCNIgnore = 1, kMSBDCNReport = 2, kMSBDCNReopen = 3, kMSBDCNSettings = 4, kMSBDCNCopy = 5, kMSBDCNClose = 6 };

// The notice's buttons, left to right (out: room for 3), the same set the UIAlertController notices had: an app's notice Ignore, Report… (when
// there is something to show), Reopen (when the app can be opened again); the storm summary Ignore, Settings…; the fallback (the native Report
// window may not open) Copy Report, Close. As on a Mac, the first one sits at the card's left edge, the others at its right edge.
static inline int MSBDCrashNoticeButtons(int kind, int hasReport, int canReopen, int out[3]) {
    int n = 0;
    if (kind == kMSBDCNStorm) { out[n++] = kMSBDCNIgnore; out[n++] = kMSBDCNSettings; return n; }
    if (kind == kMSBDCNFallback) { out[n++] = kMSBDCNCopy; out[n++] = kMSBDCNClose; return n; }
    out[n++] = kMSBDCNIgnore;
    if (hasReport) out[n++] = kMSBDCNReport;
    if (canReopen) out[n++] = kMSBDCNReopen;
    return n;
}

// The default button (drawn blue), as the alerts had it: an app's Reopen, or Ignore from its 3rd crash within the rate window (defaultIgnore)
// or when it cannot be reopened; the storm's Ignore and the fallback's Close (their cancel-style buttons were the bold ones).
static inline int MSBDCrashNoticeDefault(int kind, int canReopen, int defaultIgnore) {
    if (kind == kMSBDCNStorm) return kMSBDCNIgnore;
    if (kind == kMSBDCNFallback) return kMSBDCNClose;
    return (canReopen && !defaultIgnore) ? kMSBDCNReopen : kMSBDCNIgnore;
}

static inline const char *MSBDCrashNoticeTitle(int b) {
    switch (b) {
        case kMSBDCNIgnore: return "Ignore";
        case kMSBDCNReport: return "Report\xE2\x80\xA6";     // (Report…)
        case kMSBDCNReopen: return "Reopen";
        case kMSBDCNSettings: return "Settings\xE2\x80\xA6"; // (Settings…)
        case kMSBDCNCopy: return "Copy Report";
        case kMSBDCNClose: return "Close";
        default: return "";
    }
}

// The same app crashing again while its notice is up (within the rate window): the notice's text starts "(N times) " (N >= 2).
static inline int MSBDCrashNoticeCountPrefix(char *buf, size_t n, int count) {
    if (!buf || n == 0) return 0;
    if (count < 2) { buf[0] = 0; return 0; }
    int k = snprintf(buf, n, "(%d times) ", count);
    if (k < 0 || (size_t)k >= n) { buf[0] = 0; return 0; }   // (never a cut prefix)
    return k;
}
