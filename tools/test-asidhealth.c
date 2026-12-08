// test-asidhealth.c -- Mac test of common/AsidHealthRule.h (1.8.9.7 Advanced Diagnostics, System Address-Space Health): leaked, the three
// states at their boundaries, when the group is hidden / "Not Available" / shown, and the median. Run by test-asidhealth.sh.
#include <stdio.h>
#include <string.h>
#include "../common/AsidHealthRule.h"
static int fails = 0, checks = 0;
static void Int(const char *what, long got, long want) { checks++; if (got == want) printf("PASS  %s\n", what); else { fails++; printf("FAIL  %s (got %ld, want %ld)\n", what, got, want); } }
static void Str(const char *what, const char *got, const char *want) { checks++; if (!strcmp(got, want)) printf("PASS  %s\n", what); else { fails++; printf("FAIL  %s (got \"%s\", want \"%s\")\n", what, got, want); } }
int main(void) {
    Int("leaked = maps - processes (2,050 maps, 460 processes)", MSBDAsidLeaked(2050, 460), 1590);
    Int("no maps count -> unknown (-1)", MSBDAsidLeaked(-1, 460), -1);
    Int("no process count -> unknown (-1)", MSBDAsidLeaked(500, 0), -1);
    Int("right after a boot (~24) -> Good", MSBDAsidLevel(24), kMSBDAsidGood);
    Int("1,099 -> Good", MSBDAsidLevel(1099), kMSBDAsidGood);
    Int("1,100 -> Restart Soon", MSBDAsidLevel(1100), kMSBDAsidRestartSoon);
    Int("1,399 -> Restart Soon", MSBDAsidLevel(1399), kMSBDAsidRestartSoon);
    Int("1,400 -> Restart Now", MSBDAsidLevel(1400), kMSBDAsidRestartNow);
    Int("1,600 (starts fail) -> Restart Now", MSBDAsidLevel(1600), kMSBDAsidRestartNow);
    Int("a negative (unknown) count -> unknown", MSBDAsidLevel(-1), kMSBDAsidUnknown);
    Int("0 leaked -> Good", MSBDAsidLevel(0), kMSBDAsidGood);
    Str("the Good label", MSBDAsidLevelName(kMSBDAsidGood), "Good");
    Str("the Restart Soon label", MSBDAsidLevelName(kMSBDAsidRestartSoon), "Restart Soon");
    Str("the Restart Now label", MSBDAsidLevelName(kMSBDAsidRestartNow), "Restart Now");
    Str("unknown -> Not Available", MSBDAsidLevelName(kMSBDAsidUnknown), "Not Available");
    Int("no answer from the helper (missing, not running) -> Not Available row", MSBDAsidShow(0, kMSBDAsidOK, 10), kMSBDAsidShowNotAvailable);
    Int("the kernel refused the zone report (iPadOS 15: invalid host) -> the group hidden", MSBDAsidShow(1, kMSBDAsidNoZoneInfo, -1), kMSBDAsidShowHidden);
    Int("no maps zone on this kernel -> Not Available", MSBDAsidShow(1, kMSBDAsidNoMapsZone, -1), kMSBDAsidShowNotAvailable);
    Int("the process count never held still -> Not Available", MSBDAsidShow(1, kMSBDAsidUnsteady, -1), kMSBDAsidShowNotAvailable);
    Int("no host name port -> Not Available", MSBDAsidShow(1, kMSBDAsidNoHostPort, -1), kMSBDAsidShowNotAvailable);
    Int("an OK reading -> the state", MSBDAsidShow(1, kMSBDAsidOK, 300), kMSBDAsidShowState);
    Int("an error status that still carries a number -> Not Available, never a state", MSBDAsidShow(1, kMSBDAsidUnsteady, 300), kMSBDAsidShowNotAvailable);
    Int("an OK status with a negative count -> Not Available", MSBDAsidShow(1, kMSBDAsidOK, -1), kMSBDAsidShowNotAvailable);
    { long v[3] = { 900, 905, 890 }; Int("median of 3", MSBDAsidMedian(v, 3), 900); }
    { long v[1] = { 77 }; Int("median of 1", MSBDAsidMedian(v, 1), 77); }
    { long v[4] = { 4, 1, 3, 2 }; Int("median of 4 (the upper middle)", MSBDAsidMedian(v, 4), 3); }
    Int("median of none -> -1", MSBDAsidMedian(NULL, 0), -1);
    { long v[3] = { 900, 905, 890 }; MSBDAsidMedian(v, 3); Int("the median leaves the caller's numbers in their order", v[0] == 900 && v[1] == 905 && v[2] == 890, 1); }
    printf("%s: %d/%d\n", fails ? "test-asidhealth FAILED" : "test-asidhealth: all pass", checks - fails, checks);
    return fails ? 1 : 0;
}
