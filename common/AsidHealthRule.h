// AsidHealthRule.h -- 1.8.9.7 Advanced Diagnostics, System Address-Space Health: what the root helper's reading means.
// Plain C, no system calls (the reading is in macsettings/sshtoggled/main.m); tools/test-asidhealth.sh runs this very code.
// Every process needs one kernel address space (a vm_map); on some jailbreaks each SpringBoard restart leaves address spaces behind that never go
// away, until process starts fail. leaked = the kernel's "maps" zone in use - the number of processes (the lab's asidwatch method; about 24 right
// after a boot). Limits measured on one iPad on iPadOS 18 (process starts failed around 1,600 leaked): Good below 1,100,
// Restart Soon from 1,100, Restart Now from 1,400.
#ifndef MSBD_ASID_HEALTH_RULE_H
#define MSBD_ASID_HEALTH_RULE_H
#include <stdint.h>

#define kMSBDAsidSoon 1100L
#define kMSBDAsidNow  1400L
enum { kMSBDAsidUnknown = 0, kMSBDAsidGood = 1, kMSBDAsidRestartSoon = 2, kMSBDAsidRestartNow = 3 };
// What the helper could answer (AddressSpace.plist "status"): a reading, or why there is none.
enum { kMSBDAsidOK = 0, kMSBDAsidNoZoneInfo = 1 /* the kernel refused (iPadOS 15: invalid host) */, kMSBDAsidNoMapsZone = 2, kMSBDAsidUnsteady = 3, kMSBDAsidNoHostPort = 4 };

static inline long MSBDAsidLeaked(long maps, long procs) { return (maps < 0 || procs <= 0) ? -1 : maps - procs; }

static inline int MSBDAsidLevel(long leaked) {
    if (leaked < 0) return kMSBDAsidUnknown;
    if (leaked >= kMSBDAsidNow) return kMSBDAsidRestartNow;
    if (leaked >= kMSBDAsidSoon) return kMSBDAsidRestartSoon;
    return kMSBDAsidGood;
}
static inline const char *MSBDAsidLevelName(int level) {
    return level == kMSBDAsidGood ? "Good" : level == kMSBDAsidRestartSoon ? "Restart Soon" : level == kMSBDAsidRestartNow ? "Restart Now" : "Not Available";
}

// The group is shown by its answer, not by a version list: hidden when the kernel refused the zone report (iPadOS 15 answers "invalid host"),
// a "Not Available" row when the helper gave no usable reading otherwise (missing, not running, no maps zone, never steady), the state when OK.
enum { kMSBDAsidShowHidden = 0, kMSBDAsidShowNotAvailable = 1, kMSBDAsidShowState = 2 };
static inline int MSBDAsidShow(int haveAnswer, int status, long leaked) {
    if (!haveAnswer) return kMSBDAsidShowNotAvailable;
    if (status == kMSBDAsidNoZoneInfo) return kMSBDAsidShowHidden;
    if (status != kMSBDAsidOK || leaked < 0) return kMSBDAsidShowNotAvailable;
    return kMSBDAsidShowState;
}

// The median of up to 15 sub-readings (the helper takes 3; a reading where a process came or went between the counts is not one of them).
static inline long MSBDAsidMedian(const long *v, int n) {
    if (n <= 0) return -1;
    long s[15]; if (n > 15) n = 15;
    for (int i = 0; i < n; i++) s[i] = v[i];
    for (int i = 1; i < n; i++) { long x = s[i]; int j = i - 1; while (j >= 0 && s[j] > x) { s[j + 1] = s[j]; j--; } s[j + 1] = x; }
    return s[n / 2];
}

#endif
