// LockFirstPageRule.h -- pure C11 rules for "Fix View to First Page" and the desktop menu bar's View menu (1.8.9.4).
// Shared by SpringBoard (statusbar/LockFirstPage.h) and Mac tests (tools/test-lockfirstpage.c, tools/test-lockfirstpage-sim.m).
// No Objective-C, no UIKit: compiles cleanly with -std=c11 -O2 -Wall -Wextra -Werror -Wpedantic.
#ifndef MSBD_LOCK_FIRST_PAGE_RULE_H
#define MSBD_LOCK_FIRST_PAGE_RULE_H

#include <math.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>
#include "RecentSwitchNote.h"

#define MSBD_LOCK_FIRST_PAGE_KEY      "lockFirstPage"
#define MSBD_LOCK_FIRST_PAGE_TITLE    "Fix View to First Page"
#define MSBD_DESKTOP_VIEWMENU_NOTIFY  "com.besiktasliseba.macstatusbar.desktop.viewmenu"

// UIKit UIAccessibilityScrollDirection raw values (UIAccessibility.h).
enum {
    kMSBDLockAXScrollRight    = 1,
    kMSBDLockAXScrollLeft     = 2,
    kMSBDLockAXScrollUp       = 3,
    kMSBDLockAXScrollDown     = 4,
    kMSBDLockAXScrollNext     = 5,
    kMSBDLockAXScrollPrevious = 6
};

// Desktop View menu row identifiers (pure C11 order, matching macOS Finder Desktop View wording without window-only filler).
// Top mode group holds Fix View to First Page (and leaves room for future HomeView and Keyboard Mode items before the first divider).
enum {
    kMSBDDesktopViewDivider          = 0,
    kMSBDDesktopViewFixFirstPage     = 1,
    kMSBDDesktopViewCleanUp          = 2,
    kMSBDDesktopViewIconSizeSubmenu  = 3,
    kMSBDDesktopViewShowIcons        = 4,
    kMSBDDesktopViewHideIcons        = 5,
    kMSBDDesktopViewShowIconNames    = 6,
    kMSBDDesktopViewHideIconNames    = 7,
    kMSBDDesktopViewShowStickyNotes  = 8,
    kMSBDDesktopViewHideStickyNotes  = 9
};

enum { kMSBDDesktopViewIconPresetCount = 4 };

// Mach-O image path check for SBRootFolderView subclasses: iPadOS 18's ControlCenterUI.IconListRootFolderView subclasses SBRootFolderView inside
// ControlCenterUI, whereas the real Home Screen root folder view lives in SpringBoardHome (or SpringBoard).
static inline int MSBDLockFirstPageIsHomeRootImage(const char *imagePath) {
    if (!imagePath || !*imagePath) return 0;
    const char *slash = strrchr(imagePath, '/');
    const char *base = slash ? slash + 1 : imagePath;
    return (strcmp(base, "SpringBoardHome") == 0 || strcmp(base, "SpringBoard") == 0) ? 1 : 0;
}

// Master predicate: active only when Fix View to First Page is ON, the view is the main iPad Home Screen root folder view (never an external screen,
// open app folder or Control Center), and neither Edit Home Screen (jiggle mode), Page Management UI nor an active icon drag is running.
static inline int MSBDLockFirstPageActive(int prefOn, int isHomeRoot, int isExternalScreen, int isEditing, int isPageManagement, int isDraggingIcons) {
    return (prefOn && isHomeRoot && !isExternalScreen && !isEditing && !isPageManagement && !isDraggingIcons) ? 1 : 0;
}

// Page index rule: SBFolderView always numbers leading custom pages (Today View) < firstIconIndex and Home Screen pages 2+ / trailing custom pages
// > firstIconIndex in both LTR and RTL.
static inline int MSBDLockFirstPageAllowPageIndex(long long targetIndex, long long firstIconIndex) {
    return targetIndex <= firstIconIndex ? 1 : 0;
}

// Scroll offset check: in LTR page 2+ lies at x > page1X (Today View at x < page1X); in RTL page 2+ lies at x < page1X (Today View at x > page1X).
static inline int MSBDLockFirstPageBlocksOffsetX(double x, double page1X, int rtl) {
    if (!isfinite(x) || !isfinite(page1X)) return 0;
    return rtl ? (x < page1X - 0.5 ? 1 : 0) : (x > page1X + 0.5 ? 1 : 0);
}

static inline double MSBDLockFirstPageClampOffsetX(double x, double page1X, int rtl) {
    if (!isfinite(x) || !isfinite(page1X)) return x;
    if (rtl) return x < page1X ? page1X : x;
    return x > page1X ? page1X : x;
}

// Whether SBIconScrollView's panGestureRecognizer should refuse to begin, so the page never follows the finger and bounces back. Toward page 2+:
// always refused (no rubber band, no touches taken from DMDesktop / Sticky Notes / icons). Toward the Today View's side (left of page 1, right in
// RTL): refused as well when the Today View is not on the Home Screen (todayOnHome 0: the menu bar's clock has it, so nothing is there), allowed
// while it is (todayOnHome 1: the swipe opens it, as in iPadOS). Vertical pulls (Spotlight) and a swipe back from the Today View's side always begin.
static inline int MSBDLockFirstPageBlockPanBegin(double currentX, double page1X, int rtl, double dx, double dy, double vx, double vy, int todayOnHome) {
    if (!isfinite(currentX) || !isfinite(page1X) || !isfinite(dx) || !isfinite(dy) || !isfinite(vx) || !isfinite(vy)) return 0;
    // If currently on the Today View side of page 1, allow the pan to begin so the user can swipe back to page 1 (Layer B clamps at page1X).
    if (!rtl && currentX < page1X - 1.0) return 0;
    if (rtl && currentX > page1X + 1.0) return 0;
    double mx = (dx != 0.0 || dy != 0.0) ? dx : vx;
    double my = (dx != 0.0 || dy != 0.0) ? dy : vy;
    if (fabs(mx) <= fabs(my)) return 0;   // vertical or zero movement: let Spotlight pull-down or vertical gestures run
    // Finger moving left (mx < 0) scrolls toward higher offset.x (page 2+ in LTR); finger moving right (mx > 0) scrolls toward lower offset.x (page 2+ in RTL).
    int towardPage2 = rtl ? (mx > 0.0) : (mx < 0.0);
    if (towardPage2) return 1;
    return todayOnHome ? 0 : 1;
}

// A pointer's scroll (a mouse wheel, a trackpad's two fingers) on SBIconScrollView's pan (1.8.9.6): UIKit moves that pan by the scroll's own
// deltas, no finger on it, so the finger's rule above let a vertical or still begin through ("Spotlight") and the icon scroll view could take it as a
// page move. The icon scroll view has no vertical travel and Spotlight's pull and Swipe Down are the search view's own pan (SBSearchScrollView), so at
// or past page 1 a pointer's scroll on it is refused unless it goes toward the Today View while that is on the Home Screen: always with nothing on that
// side (todayOnHome 0), vertical or toward page 2+ with it; still (no direction yet) with it: allowed, the scroll clamp holds page 1. From the Today
// View's side: allowed, as the finger's way back.
static inline int MSBDLockFirstPagePanIsPointerScroll(int scrollAskable, int scrollEvent) { return scrollAskable && scrollEvent ? 1 : 0; }
static inline int MSBDLockFirstPageBlockPointerScrollBegin(double currentX, double page1X, int rtl, double dx, double dy, double vx, double vy, int todayOnHome) {
    if (!isfinite(currentX) || !isfinite(page1X) || !isfinite(dx) || !isfinite(dy) || !isfinite(vx) || !isfinite(vy)) return 0;
    if (!rtl && currentX < page1X - 1.0) return 0;
    if (rtl && currentX > page1X + 1.0) return 0;
    if (!todayOnHome) return 1;
    double mx = (dx != 0.0 || dy != 0.0) ? dx : vx;
    double my = (dx != 0.0 || dy != 0.0) ? dy : vy;
    if (mx == 0.0 && my == 0.0) return 0;
    if (fabs(mx) <= fabs(my)) return 1;
    return rtl ? (mx > 0.0) : (mx < 0.0);
}
// VoiceOver / Switch Control accessibilityScroll: block page-2+ scroll when at/past page 1 while allowing Today View and returning to page 1.
static inline int MSBDLockFirstPageBlockAXScroll(long long direction, double currentX, double page1X, int rtl) {
    if (!isfinite(currentX) || !isfinite(page1X)) return 0;
    int onTodaySide = rtl ? (currentX > page1X + 1.0) : (currentX < page1X - 1.0);
    if (onTodaySide) return 0;
    if (direction == kMSBDLockAXScrollNext) return 1;
    if (!rtl && direction == kMSBDLockAXScrollLeft) return 1;
    if (rtl && direction == kMSBDLockAXScrollRight) return 1;
    return 0;
}

// Menu bar layout rule: show the desktop's own permanent View menu on the iPad's bar when Finder is enabled and the desktop is frontmost
// (no active app and no active native window; Finder windows / Quick Look already show View through finderTitles).
static inline int MSBDDesktopViewTitleShown(int isTVBar, int finderOn, int finderNamedInBar, int hasFrontApp, int hasActiveNativeWindow, double appRight) {
    return (!isTVBar && finderOn && !finderNamedInBar && !hasFrontApp && !hasActiveNativeWindow && appRight > 0.0) ? 1 : 0;
}

// Desktop View > Icon Size presets mirroring Settings > Desktop > Icon Size (40..96 pt, unset = Match Home Screen).
static inline double MSBDDesktopViewIconPresetPoints(int idx) {
    static const double kPts[kMSBDDesktopViewIconPresetCount] = { 48.0, 64.0, 80.0, 96.0 };
    return (idx >= 0 && idx < kMSBDDesktopViewIconPresetCount) ? kPts[idx] : 0.0;
}

static inline const char *MSBDDesktopViewIconPresetTitle(int idx) {
    switch (idx) {
        case 0: return "Small";
        case 1: return "Medium";
        case 2: return "Large";
        case 3: return "Extra Large";
        default: return "Match Home Screen";
    }
}

// -1 = Match Home Screen (storedSize <= 0), 0..3 = exact preset match, -2 = custom slider step (e.g. 56 pt).
static inline int MSBDDesktopViewIconPresetMatch(double storedSize) {
    if (!isfinite(storedSize) || storedSize <= 0.0) return -1;
    for (int i = 0; i < kMSBDDesktopViewIconPresetCount; i++) {
        if (fabs(storedSize - MSBDDesktopViewIconPresetPoints(i)) < 0.5) return i;
    }
    return -2;
}

// Builds the concise, zero-dead-item Desktop View menu row list. Returns total row count written (up to cap).
static inline int MSBDDesktopViewBuildRows(int desktopReady, int desktopOn, int hasDesktopItems, int hideNames, int stickyNotesOn, int *outRows, int cap) {
    int n = 0;
#define MSBD_DV_PUT(r) do { if (outRows && n < cap) outRows[n] = (r); n++; } while (0)
    MSBD_DV_PUT(kMSBDDesktopViewFixFirstPage);
    if (!desktopReady) return n;
    MSBD_DV_PUT(kMSBDDesktopViewDivider);
    if (!desktopOn) {
        MSBD_DV_PUT(kMSBDDesktopViewShowIcons);
        return n;
    }
    if (hasDesktopItems) {
        MSBD_DV_PUT(kMSBDDesktopViewCleanUp);
        MSBD_DV_PUT(kMSBDDesktopViewDivider);
    }
    MSBD_DV_PUT(kMSBDDesktopViewIconSizeSubmenu);
    MSBD_DV_PUT(kMSBDDesktopViewHideIcons);
    MSBD_DV_PUT(hideNames ? kMSBDDesktopViewShowIconNames : kMSBDDesktopViewHideIconNames);
    MSBD_DV_PUT(stickyNotesOn ? kMSBDDesktopViewHideStickyNotes : kMSBDDesktopViewShowStickyNotes);
#undef MSBD_DV_PUT
    return n;
}

static inline const char *MSBDDesktopViewRowTitle(int rowId) {
    switch (rowId) {
        case kMSBDDesktopViewFixFirstPage:    return MSBD_LOCK_FIRST_PAGE_TITLE;
        case kMSBDDesktopViewCleanUp:         return "Clean Up";
        case kMSBDDesktopViewIconSizeSubmenu: return "Icon Size";
        case kMSBDDesktopViewShowIcons:       return "Show Desktop Icons";
        case kMSBDDesktopViewHideIcons:       return "Hide Desktop Icons";
        case kMSBDDesktopViewShowIconNames:   return "Show Icon Names";
        case kMSBDDesktopViewHideIconNames:   return "Hide Icon Names";
        case kMSBDDesktopViewShowStickyNotes: return "Show Sticky Notes";
        case kMSBDDesktopViewHideStickyNotes: return "Hide Sticky Notes";
        default:                              return "";
    }
}

// Crash Guard RecentlyOn writer for menu-bar switch toggles (same "<time> <domain> <key> <title>" format as Settings' LineSwitch.h MSBDNoteSwitch).
static inline int MSBDLockFirstPageNoteRecent(const char *path, long now, const char *domain, const char *key, const char *title, int on, int pid) {
    return MSBDRecentSwitchNoteWrite(path, now, domain, key, title, on, pid);
}

#endif
