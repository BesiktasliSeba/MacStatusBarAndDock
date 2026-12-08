// test-lockfirstpage.c -- pure C11 unit & adversarial tests for common/LockFirstPageRule.h (1.8.9.4).
// Compiles cleanly under -std=c11 -O2 -Wall -Wextra -Werror -Wpedantic and under -fsanitize=address,undefined.
#define _POSIX_C_SOURCE 200809L
#include <limits.h>
#include <math.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include "LockFirstPageRule.h"

static int gPass = 0, gFail = 0;

static void check(int ok, const char *what, ...) __attribute__((format(printf, 2, 3)));
static void check(int ok, const char *what, ...) {
    if (ok) {
        gPass++;
    } else {
        gFail++;
        va_list ap;
        va_start(ap, what);
        fprintf(stderr, "FAIL: ");
        vfprintf(stderr, what, ap);
        fprintf(stderr, "\n");
        va_end(ap);
    }
}

static void test_image_filter(void) {
    check(MSBDLockFirstPageIsHomeRootImage("/System/Library/PrivateFrameworks/SpringBoardHome.framework/SpringBoardHome") == 1,
          "SpringBoardHome framework image is Home root");
    check(MSBDLockFirstPageIsHomeRootImage("/System/Library/CoreServices/SpringBoard.app/SpringBoard") == 1,
          "SpringBoard app image is Home root");
    check(MSBDLockFirstPageIsHomeRootImage("SpringBoardHome") == 1,
          "bare SpringBoardHome name is Home root");
    check(MSBDLockFirstPageIsHomeRootImage("/System/Library/PrivateFrameworks/ControlCenterUI.framework/ControlCenterUI") == 0,
          "iPadOS 18 ControlCenterUI.IconListRootFolderView image is excluded");
    check(MSBDLockFirstPageIsHomeRootImage("/System/Library/PrivateFrameworks/UIKitCore.framework/UIKitCore") == 0,
          "UIKitCore image is excluded");
    check(MSBDLockFirstPageIsHomeRootImage(NULL) == 0 && MSBDLockFirstPageIsHomeRootImage("") == 0,
          "NULL and empty image paths are excluded");
}

static void test_active_predicate(void) {
    check(MSBDLockFirstPageActive(0, 1, 0, 0, 0, 0) == 0, "inactive when pref OFF");
    check(MSBDLockFirstPageActive(1, 1, 0, 0, 0, 0) == 1, "active on main Home Screen when pref ON and idle");
    check(MSBDLockFirstPageActive(1, 0, 0, 0, 0, 0) == 0, "inactive for non-Home folder view");
    check(MSBDLockFirstPageActive(1, 1, 1, 0, 0, 0) == 0, "inactive on external display");
    check(MSBDLockFirstPageActive(1, 1, 0, 1, 0, 0) == 0, "inactive during Edit Home Screen (jiggle mode)");
    check(MSBDLockFirstPageActive(1, 1, 0, 0, 1, 0) == 0, "inactive during Page Management UI");
    check(MSBDLockFirstPageActive(1, 1, 0, 0, 0, 1) == 0, "inactive during active icon drag");
}

static void test_page_indices_and_offsets(void) {
    // Leading Today View index (0 or 99) <= firstIconIndex (100) is allowed; page 2+ (101+) and trailing library (LLONG_MAX) blocked.
    check(MSBDLockFirstPageAllowPageIndex(0, 100) == 1, "Today View index 0 allowed when firstIconIndex=100");
    check(MSBDLockFirstPageAllowPageIndex(99, 100) == 1, "leading custom index 99 allowed when firstIconIndex=100");
    check(MSBDLockFirstPageAllowPageIndex(100, 100) == 1, "page 1 (firstIconIndex=100) allowed");
    check(MSBDLockFirstPageAllowPageIndex(101, 100) == 0, "page 2 (101) blocked when firstIconIndex=100");
    check(MSBDLockFirstPageAllowPageIndex(1, 0) == 0 && MSBDLockFirstPageAllowPageIndex(0, 0) == 1,
          "firstIconIndex=0 allows 0 and blocks 1");
    check(MSBDLockFirstPageAllowPageIndex(LLONG_MAX, 100) == 0, "trailing library index blocked");

    // LTR: Today View at x=0, page 1 at x=1024, page 2 at x=2048.
    check(MSBDLockFirstPageBlocksOffsetX(0.0, 1024.0, 0) == 0, "LTR Today View offset allowed");
    check(MSBDLockFirstPageBlocksOffsetX(1024.0, 1024.0, 0) == 0, "LTR exact page 1 offset allowed");
    check(MSBDLockFirstPageBlocksOffsetX(1024.4, 1024.0, 0) == 0, "LTR sub-pixel float jitter <= 0.5 allowed");
    check(MSBDLockFirstPageBlocksOffsetX(1025.0, 1024.0, 0) == 1, "LTR offset past page 1 blocked");
    check(fabs(MSBDLockFirstPageClampOffsetX(2048.0, 1024.0, 0) - 1024.0) < 1e-6, "LTR page 2 offset clamped to page 1");
    check(fabs(MSBDLockFirstPageClampOffsetX(240.0, 1024.0, 0) - 240.0) < 1e-6, "LTR Today View offset unclamped");

    // RTL: page 2 at x=1024, page 1 at x=2048, Today View at x=3072.
    check(MSBDLockFirstPageBlocksOffsetX(3072.0, 2048.0, 1) == 0, "RTL Today View offset allowed");
    check(MSBDLockFirstPageBlocksOffsetX(2048.0, 2048.0, 1) == 0, "RTL exact page 1 offset allowed");
    check(MSBDLockFirstPageBlocksOffsetX(2047.0, 2048.0, 1) == 1, "RTL offset toward page 2 blocked");
    check(fabs(MSBDLockFirstPageClampOffsetX(1024.0, 2048.0, 1) - 2048.0) < 1e-6, "RTL page 2 offset clamped to page 1");
    check(fabs(MSBDLockFirstPageClampOffsetX(2800.0, 2048.0, 1) - 2800.0) < 1e-6, "RTL Today View offset unclamped");

    // NaN / Inf safety
    check(MSBDLockFirstPageBlocksOffsetX(NAN, 1024.0, 0) == 0, "NaN offset safe");
    check(isnan(MSBDLockFirstPageClampOffsetX(NAN, 1024.0, 0)), "NaN clamp returns NaN unchanged");
}

static void test_pan_and_ax_directions(void) {
    // LTR on page 1 (x=1024): finger left (dx<0) -> page 2 blocked; finger right (dx>0) -> Today View allowed; vertical -> Spotlight allowed.
    check(MSBDLockFirstPageBlockPanBegin(1024.0, 1024.0, 0, -24.0, 3.0, -300.0, 10.0, 1) == 1, "LTR swipe left toward page 2 blocked");
    check(MSBDLockFirstPageBlockPanBegin(1024.0, 1024.0, 0, 24.0, 3.0, 300.0, 10.0, 1) == 0, "LTR swipe right toward Today View allowed");
    check(MSBDLockFirstPageBlockPanBegin(1024.0, 1024.0, 0, -5.0, 26.0, -20.0, 400.0, 1) == 0, "LTR vertical Spotlight pull-down allowed");
    check(MSBDLockFirstPageBlockPanBegin(1024.0, 1024.0, 0, -12.0, 12.0, 0.0, 0.0, 1) == 0, "45-degree diagonal defaults to vertical/allowed");
    check(MSBDLockFirstPageBlockPanBegin(1024.0, 1024.0, 0, 0.0, 0.0, -280.0, 20.0, 1) == 1, "LTR zero-translation velocity fallback blocks left");
    check(MSBDLockFirstPageBlockPanBegin(1024.0, 1024.0, 0, 0.0, 0.0, 280.0, 20.0, 1) == 0, "LTR zero-translation velocity fallback allows right");
    // LTR returning from Today View (currentX=200 < page1X=1024): swipe left (dx<0) MUST begin so user can return to page 1!
    check(MSBDLockFirstPageBlockPanBegin(200.0, 1024.0, 0, -40.0, 0.0, -400.0, 0.0, 1) == 0, "LTR swipe back from Today View to page 1 allowed");

    // RTL on page 1 (x=2048): finger right (dx>0) -> page 2 blocked; finger left (dx<0) -> Today View allowed.
    check(MSBDLockFirstPageBlockPanBegin(2048.0, 2048.0, 1, 24.0, 3.0, 300.0, 10.0, 1) == 1, "RTL swipe right toward page 2 blocked");
    check(MSBDLockFirstPageBlockPanBegin(2048.0, 2048.0, 1, -24.0, 3.0, -300.0, 10.0, 1) == 0, "RTL swipe left toward Today View allowed");
    check(MSBDLockFirstPageBlockPanBegin(2048.0, 2048.0, 1, 4.0, 25.0, 10.0, 300.0, 1) == 0, "RTL vertical Spotlight pull-down allowed");
    check(MSBDLockFirstPageBlockPanBegin(2800.0, 2048.0, 1, 40.0, 0.0, 400.0, 0.0, 1) == 0, "RTL swipe back from Today View to page 1 allowed");

    // Today View in the menu bar (todayOnHome 0, 1.8.9.5): nothing at page 1's leading side, so that swipe never begins either (the page
    // stays still: no follow, no bounce back); page 2+ stays refused, vertical pulls and a way back from the Today View's side still begin.
    check(MSBDLockFirstPageBlockPanBegin(1024.0, 1024.0, 0, 24.0, 3.0, 300.0, 10.0, 0) == 1, "LTR swipe right toward the menu bar's Today View refused");
    check(MSBDLockFirstPageBlockPanBegin(1024.0, 1024.0, 0, 3.0, 0.5, 40.0, 2.0, 0) == 1, "LTR slow small drag right refused at its first report");
    check(MSBDLockFirstPageBlockPanBegin(1024.0, 1024.0, 0, 0.0, 0.0, 2400.0, 30.0, 0) == 1, "LTR fast flick right (velocity only) refused");
    check(MSBDLockFirstPageBlockPanBegin(1024.0, 1024.0, 0, -24.0, 3.0, -300.0, 10.0, 0) == 1, "LTR swipe left toward page 2 still refused");
    check(MSBDLockFirstPageBlockPanBegin(1024.0, 1024.0, 0, 5.0, 26.0, 20.0, 400.0, 0) == 0, "LTR vertical pull still allowed with Today View in the menu bar");
    check(MSBDLockFirstPageBlockPanBegin(200.0, 1024.0, 0, -40.0, 0.0, -400.0, 0.0, 0) == 0, "LTR way back to page 1 from the Today View's side still allowed");
    check(MSBDLockFirstPageBlockPanBegin(2048.0, 2048.0, 1, -24.0, 3.0, -300.0, 10.0, 0) == 1, "RTL swipe left toward the menu bar's Today View refused");
    check(MSBDLockFirstPageBlockPanBegin(2048.0, 2048.0, 1, 24.0, 3.0, 300.0, 10.0, 0) == 1, "RTL swipe right toward page 2 still refused");
    check(MSBDLockFirstPageBlockPanBegin(2800.0, 2048.0, 1, 40.0, 0.0, 400.0, 0.0, 0) == 0, "RTL way back to page 1 from the Today View's side still allowed");
    check(MSBDLockFirstPageBlockPanBegin(NAN, 1024.0, 0, 24.0, 0.0, 300.0, 0.0, 0) == 0, "NaN offset never blocks");

    // 1.8.9.6: a pointer's scroll (mouse wheel, trackpad's two fingers) on the icon scroll view's pan
    check(MSBDLockFirstPagePanIsPointerScroll(1, 1) == 1, "UIKit's scroll event on the pan: a pointer's scroll");
    check(MSBDLockFirstPagePanIsPointerScroll(1, 0) == 0, "no scroll event on the pan: a finger's");
    check(MSBDLockFirstPagePanIsPointerScroll(0, 0) == 0 && MSBDLockFirstPagePanIsPointerScroll(0, 1) == 0, "where it cannot be asked: a finger's (the rule as before)");
    for (int today = 0; today <= 1; today++) {
        check(MSBDLockFirstPageBlockPointerScrollBegin(1024.0, 1024.0, 0, 0.0, -10.0, 0.0, -300.0, today) == 1, "LTR vertical wheel click down on page 1 refused (Today View %s)", today ? "on the Home Screen" : "in the menu bar");
        check(MSBDLockFirstPageBlockPointerScrollBegin(1024.0, 1024.0, 0, 0.0, 10.0, 0.0, 300.0, today) == 1, "LTR vertical wheel click up on page 1 refused (Today View %s)", today ? "on the Home Screen" : "in the menu bar");
        check(MSBDLockFirstPageBlockPointerScrollBegin(1024.0, 1024.0, 0, -12.0, 12.0, 0.0, 0.0, today) == 1, "LTR 45-degree pointer scroll refused (no Spotlight on this pan)");
        check(MSBDLockFirstPageBlockPointerScrollBegin(1024.0, 1024.0, 0, -24.0, 1.0, -300.0, 0.0, today) == 1, "LTR horizontal pointer scroll toward page 2 refused");
        check(MSBDLockFirstPageBlockPointerScrollBegin(2048.0, 2048.0, 1, 0.0, -10.0, 0.0, -300.0, today) == 1, "RTL vertical wheel click on page 1 refused");
        check(MSBDLockFirstPageBlockPointerScrollBegin(2048.0, 2048.0, 1, 24.0, 1.0, 300.0, 0.0, today) == 1, "RTL horizontal pointer scroll toward page 2 refused");
        check(MSBDLockFirstPageBlockPointerScrollBegin(200.0, 1024.0, 0, -40.0, 0.0, -400.0, 0.0, today) == 0, "LTR pointer scroll back from the Today View's side allowed");
        check(MSBDLockFirstPageBlockPointerScrollBegin(2800.0, 2048.0, 1, 40.0, 0.0, 400.0, 0.0, today) == 0, "RTL pointer scroll back from the Today View's side allowed");
        check(MSBDLockFirstPageBlockPointerScrollBegin(1500.0, 1024.0, 0, 0.0, -10.0, 0.0, 0.0, today) == 1, "LTR past page 1 (a slide under way): refused");
    }
    check(MSBDLockFirstPageBlockPointerScrollBegin(1024.0, 1024.0, 0, 24.0, 1.0, 300.0, 0.0, 1) == 0, "LTR horizontal pointer scroll toward the Today View on the Home Screen allowed");
    check(MSBDLockFirstPageBlockPointerScrollBegin(1024.0, 1024.0, 0, 24.0, 1.0, 300.0, 0.0, 0) == 1, "LTR horizontal pointer scroll toward the menu bar's Today View refused");
    check(MSBDLockFirstPageBlockPointerScrollBegin(2048.0, 2048.0, 1, -24.0, 1.0, -300.0, 0.0, 1) == 0, "RTL horizontal pointer scroll toward the Today View on the Home Screen allowed");
    check(MSBDLockFirstPageBlockPointerScrollBegin(2048.0, 2048.0, 1, -24.0, 1.0, -300.0, 0.0, 0) == 1, "RTL horizontal pointer scroll toward the menu bar's Today View refused");
    check(MSBDLockFirstPageBlockPointerScrollBegin(1024.0, 1024.0, 0, 0.0, 0.0, 0.0, 0.0, 1) == 0, "still pointer scroll (no direction yet), Today View on the Home Screen: begins, the clamp holds page 1");
    check(MSBDLockFirstPageBlockPointerScrollBegin(1024.0, 1024.0, 0, 0.0, 0.0, 0.0, 0.0, 0) == 1, "still pointer scroll, nothing on the Today side: refused (no legal move at all)");
    check(MSBDLockFirstPageBlockPointerScrollBegin(1024.0, 1024.0, 0, 0.0, 0.0, -280.0, 5.0, 1) == 1, "zero translation: its velocity toward page 2 refused");
    check(MSBDLockFirstPageBlockPointerScrollBegin(NAN, 1024.0, 0, 0.0, -10.0, 0.0, 0.0, 0) == 0 && MSBDLockFirstPageBlockPointerScrollBegin(1024.0, 1024.0, 0, INFINITY, 0.0, 0.0, 0.0, 0) == 0, "NaN / infinite values never block");
    // the finger's rule unchanged: a vertical finger pull still begins (Spotlight), toward page 2 still refused
    check(MSBDLockFirstPageBlockPanBegin(1024.0, 1024.0, 0, 0.0, -10.0, 0.0, -300.0, 0) == 0, "a finger's vertical pull still begins (the finger's rule as before)");

    // VoiceOver / Switch Control accessibilityScroll:
    check(MSBDLockFirstPageBlockAXScroll(kMSBDLockAXScrollNext, 1024.0, 1024.0, 0) == 1, "AX Next blocked on page 1");
    check(MSBDLockFirstPageBlockAXScroll(kMSBDLockAXScrollLeft, 1024.0, 1024.0, 0) == 1, "LTR AX Left (toward page 2) blocked");
    check(MSBDLockFirstPageBlockAXScroll(kMSBDLockAXScrollRight, 1024.0, 1024.0, 0) == 0, "LTR AX Right (toward Today View) allowed");
    check(MSBDLockFirstPageBlockAXScroll(kMSBDLockAXScrollPrevious, 1024.0, 1024.0, 0) == 0, "AX Previous (toward Today View) allowed");
    check(MSBDLockFirstPageBlockAXScroll(kMSBDLockAXScrollNext, 0.0, 1024.0, 0) == 0, "LTR AX Next from Today View back to page 1 allowed");
    check(MSBDLockFirstPageBlockAXScroll(kMSBDLockAXScrollRight, 2048.0, 2048.0, 1) == 1, "RTL AX Right (toward page 2) blocked");
    check(MSBDLockFirstPageBlockAXScroll(kMSBDLockAXScrollLeft, 2048.0, 2048.0, 1) == 0, "RTL AX Left (toward Today View) allowed");
}

static void test_desktop_view_menu_rules(void) {
    check(strcmp(MSBD_LOCK_FIRST_PAGE_TITLE, "Fix View to First Page") == 0, "exact row title: Fix View to First Page");
    check(strcmp(MSBD_LOCK_FIRST_PAGE_KEY, "lockFirstPage") == 0, "exact pref key: lockFirstPage");

    // Menu bar title visibility
    check(MSBDDesktopViewTitleShown(0, 1, 0, 0, 0, 84.0) == 1, "Desktop View shown on iPad desktop when Finder is on");
    check(MSBDDesktopViewTitleShown(1, 1, 0, 0, 0, 84.0) == 0, "Desktop View hidden on external TV bar");
    check(MSBDDesktopViewTitleShown(0, 0, 0, 0, 0, 84.0) == 0, "Desktop View hidden when Finder switch is off");
    check(MSBDDesktopViewTitleShown(0, 1, 1, 0, 0, 84.0) == 0, "Desktop View defers to finderTitles when Finder window/QL is active");
    check(MSBDDesktopViewTitleShown(0, 1, 0, 1, 0, 84.0) == 0, "Desktop View hidden when an app is frontmost");
    check(MSBDDesktopViewTitleShown(0, 1, 0, 0, 1, 84.0) == 0, "Desktop View hidden when TextEdit/Activity Monitor is active");
    check(MSBDDesktopViewTitleShown(0, 1, 0, 0, 0, 0.0) == 0, "Desktop View hidden when bar is locked or has no room for Finder");

    // Icon Size presets
    check(MSBDDesktopViewIconPresetMatch(0.0) == -1 && MSBDDesktopViewIconPresetMatch(-1.0) == -1, "unset/0 matches Match Home Screen");
    check(MSBDDesktopViewIconPresetMatch(48.0) == 0 && strcmp(MSBDDesktopViewIconPresetTitle(0), "Small") == 0, "48 pt = Small");
    check(MSBDDesktopViewIconPresetMatch(64.0) == 1 && strcmp(MSBDDesktopViewIconPresetTitle(1), "Medium") == 0, "64 pt = Medium");
    check(MSBDDesktopViewIconPresetMatch(80.0) == 2 && strcmp(MSBDDesktopViewIconPresetTitle(2), "Large") == 0, "80 pt = Large");
    check(MSBDDesktopViewIconPresetMatch(96.0) == 3 && strcmp(MSBDDesktopViewIconPresetTitle(3), "Extra Large") == 0, "96 pt = Extra Large");
    check(MSBDDesktopViewIconPresetMatch(56.0) == -2, "intermediate slider value 56 pt = Custom (-2)");

    // Concise, zero-dead-item Desktop View menu row lists
    int rows[16];
    int n = MSBDDesktopViewBuildRows(0, 1, 1, 0, 1, rows, 16);
    check(n == 1 && rows[0] == kMSBDDesktopViewFixFirstPage, "desktop unavailable: Fix View to First Page only (no trailing divider)");

    n = MSBDDesktopViewBuildRows(1, 0, 0, 0, 1, rows, 16);
    check(n == 3 && rows[0] == kMSBDDesktopViewFixFirstPage && rows[1] == kMSBDDesktopViewDivider && rows[2] == kMSBDDesktopViewShowIcons,
          "desktop icons off: Fix View to First Page, divider, Show Desktop Icons only (zero greyed-out rows)");

    n = MSBDDesktopViewBuildRows(1, 1, 0, 0, 1, rows, 16);
    check(n == 6 && rows[0] == kMSBDDesktopViewFixFirstPage && rows[1] == kMSBDDesktopViewDivider
          && rows[2] == kMSBDDesktopViewIconSizeSubmenu && rows[3] == kMSBDDesktopViewHideIcons
          && rows[4] == kMSBDDesktopViewHideIconNames && rows[5] == kMSBDDesktopViewHideStickyNotes,
          "empty desktop: Clean Up omitted rather than greyed out");

    n = MSBDDesktopViewBuildRows(1, 1, 1, 1, 0, rows, 16);
    check(n == 8 && rows[0] == kMSBDDesktopViewFixFirstPage && rows[1] == kMSBDDesktopViewDivider
          && rows[2] == kMSBDDesktopViewCleanUp && rows[3] == kMSBDDesktopViewDivider
          && rows[4] == kMSBDDesktopViewIconSizeSubmenu && rows[5] == kMSBDDesktopViewHideIcons
          && rows[6] == kMSBDDesktopViewShowIconNames && rows[7] == kMSBDDesktopViewShowStickyNotes,
          "populated desktop with hidden names & notes off: Clean Up + flipped Show Icon Names / Show Sticky Notes");
}

static void test_recent_switch_writer(void) {
    char tmpl[] = "/tmp/msbd-lfp-recent-XXXXXX";
    int fd = mkstemp(tmpl);
    check(fd >= 0, "mkstemp for recent file");
    if (fd < 0) return;
    close(fd);
    unlink(tmpl);

    long now = 1700001000L;
    FILE *seed = fopen(tmpl, "w");
    fprintf(seed, "%ld com.besiktasliseba.macstatusbar oldKey Old Expired\n", now - 700);
    fprintf(seed, "%ld com.besiktasliseba.macstatusbar macSwitcher Mac Switcher\n", now - 20);
    fclose(seed);

    check(MSBDLockFirstPageNoteRecent(tmpl, now, "com.besiktasliseba.macstatusbar", MSBD_LOCK_FIRST_PAGE_KEY, MSBD_LOCK_FIRST_PAGE_TITLE, 1, 4242) == 1,
          "NoteRecent writes switched-on entry");
    FILE *rd = fopen(tmpl, "r");
    char buf[1024] = {0};
    if (rd) { size_t nr = fread(buf, 1, sizeof(buf) - 1, rd); buf[nr] = '\0'; fclose(rd); }
    check(strstr(buf, "oldKey") == NULL, "NoteRecent prunes >=600s expired entry");
    check(strstr(buf, "macSwitcher Mac Switcher\n") != NULL, "NoteRecent preserves other active recent switches");
    check(strstr(buf, "lockFirstPage Fix View to First Page\n") != NULL, "NoteRecent records lockFirstPage with exact title");

    // Turn off lockFirstPage and expire macSwitcher -> file should be unlinked cleanly
    check(MSBDLockFirstPageNoteRecent(tmpl, now + 650, "com.besiktasliseba.macstatusbar", MSBD_LOCK_FIRST_PAGE_KEY, MSBD_LOCK_FIRST_PAGE_TITLE, 0, 4242) == 1,
          "NoteRecent turn-off succeeds");
    check(access(tmpl, F_OK) != 0, "NoteRecent unlinks empty recent file");
}

int main(void) {
    test_image_filter();
    test_active_predicate();
    test_page_indices_and_offsets();
    test_pan_and_ax_directions();
    test_desktop_view_menu_rules();
    test_recent_switch_writer();
    if (gFail == 0) {
        printf("PASS  test-lockfirstpage.c (%d checks)\n", gPass);
        return 0;
    }
    fprintf(stderr, "FAIL  test-lockfirstpage.c (%d failed, %d passed)\n", gFail, gPass);
    return 1;
}
