// test-crashnotice.c -- the crash notice card's rules (common/CrashNotice.h, 1.8.9.9 item 182): buttons, their order, the default, the
// coalesce text. tools/test-crashnotice.sh builds and runs it, then checks the card's wiring in statusbar/MSBDCrashReporter.m.
#include <stdio.h>
#include <string.h>
#include "../common/CrashNotice.h"
static int fails = 0;
static void check(int ok, const char *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what); if (!ok) fails = 1; }
static int same(const int *a, int n, const int *b, int m) { return n == m && memcmp(a, b, sizeof(int) * (size_t)n) == 0; }
int main(void) {
    int o[3];
    { int e[] = { kMSBDCNIgnore, kMSBDCNReport, kMSBDCNReopen }; check(same(o, MSBDCrashNoticeButtons(kMSBDCNApp, 1, 1, o), e, 3), "app: Ignore | Report... Reopen (the alert's set, Mac order)"); }
    { int e[] = { kMSBDCNIgnore, kMSBDCNReopen }; check(same(o, MSBDCrashNoticeButtons(kMSBDCNApp, 0, 1, o), e, 2), "app without a report: Ignore | Reopen"); }
    { int e[] = { kMSBDCNIgnore, kMSBDCNReport }; check(same(o, MSBDCrashNoticeButtons(kMSBDCNApp, 1, 0, o), e, 2), "app that cannot reopen: Ignore | Report..."); }
    { int e[] = { kMSBDCNIgnore }; check(same(o, MSBDCrashNoticeButtons(kMSBDCNApp, 0, 0, o), e, 1), "app with neither: Ignore alone"); }
    { int e[] = { kMSBDCNIgnore, kMSBDCNSettings }; check(same(o, MSBDCrashNoticeButtons(kMSBDCNStorm, 1, 1, o), e, 2), "storm: Ignore | Settings..."); }
    { int e[] = { kMSBDCNCopy, kMSBDCNClose }; check(same(o, MSBDCrashNoticeButtons(kMSBDCNFallback, 1, 1, o), e, 2), "fallback: Copy Report | Close"); }
    check(MSBDCrashNoticeDefault(kMSBDCNApp, 1, 0) == kMSBDCNReopen, "default: Reopen when offered (crash 1 and 2)");
    check(MSBDCrashNoticeDefault(kMSBDCNApp, 1, 1) == kMSBDCNIgnore, "default: Ignore from the 3rd crash in the window");
    check(MSBDCrashNoticeDefault(kMSBDCNApp, 0, 0) == kMSBDCNIgnore, "default: Ignore when the app cannot reopen");
    check(MSBDCrashNoticeDefault(kMSBDCNStorm, 1, 0) == kMSBDCNIgnore && MSBDCrashNoticeDefault(kMSBDCNFallback, 0, 0) == kMSBDCNClose,
          "default: the storm's Ignore, the fallback's Close (the alerts' cancel-style buttons)");
    int all = 1; for (int b = kMSBDCNIgnore; b <= kMSBDCNClose; b++) if (!*MSBDCrashNoticeTitle(b)) all = 0;
    check(all && !strcmp(MSBDCrashNoticeTitle(kMSBDCNReport), "Report\xE2\x80\xA6") && !strcmp(MSBDCrashNoticeTitle(kMSBDCNSettings), "Settings\xE2\x80\xA6")
          && !strcmp(MSBDCrashNoticeTitle(kMSBDCNReopen), "Reopen") && !strcmp(MSBDCrashNoticeTitle(kMSBDCNCopy), "Copy Report") && !*MSBDCrashNoticeTitle(kMSBDCNNone),
          "titles: the alert's words, with the ellipsis character");
    char b[32];
    check(MSBDCrashNoticeCountPrefix(b, sizeof b, 2) == 10 && !strcmp(b, "(2 times) "), "coalesce: \"(2 times) \"");
    check(MSBDCrashNoticeCountPrefix(b, sizeof b, 1) == 0 && !*b, "coalesce: nothing for a first crash");
    char t[6]; check(MSBDCrashNoticeCountPrefix(t, sizeof t, 12) == 0 && !*t, "coalesce: a buffer too small gives no prefix, never a cut one");
    check(MSBD_CRASH_NOTICE_CARD == 1, "hold: MSBD_CRASH_NOTICE_CARD is 1 (the card ships)");
    return fails;
}
