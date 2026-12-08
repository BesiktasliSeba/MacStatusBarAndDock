// TweakCostRule.h -- 1.8.9.7 Advanced Diagnostics, Tweak Resource Breakdown: which loaded images are ours, how the
// memory of their mapped segments is counted, how the parts are shown, and SpringBoard's CPU and wakeup rates. Plain C, no system calls: the
// walk itself is in M14 (statusbar/MSBDSystemUtilities.m, SpringBoard, while the page holds its lease) and in the page (Settings, its own
// process); tools/test-tweakcost.sh runs this very code on fixture paths and regions.
// What a part row counts: the resident (and dirtied) pages of the segments mapped from that image -- its code, constants and static data. Memory a
// part allocates while it runs lives in the process's general heap, which iPadOS does not split by library: it counts in the process total.
#ifndef MSBD_TWEAK_COST_RULE_H
#define MSBD_TWEAK_COST_RULE_H
#include <stdint.h>
#include <string.h>
#include <stdio.h>

enum { kMSBDTCNotOurs = 0, kMSBDTCLibrary = 1, kMSBDTCLoader = 2, kMSBDTCSettings = 3 };

// The jailbreak root an image path starts with, as dyld names it: /var/jb (or /private/var/jb), or the real folder /var/jb points to on
// Dopamine (/private/preboot/<UUID>/<jb folder>/procursus). Returns the path after the root ("/usr/lib/...") or NULL.
static inline const char *MSBDTCAfterRoot(const char *path) {
    if (!path) return NULL;
    if (strncmp(path, "/var/jb/", 8) == 0) return path + 7;
    if (strncmp(path, "/private/var/jb/", 16) == 0) return path + 15;
    if (strncmp(path, "/private/preboot/", 17) == 0) {
        const char *p = strstr(path + 17, "/procursus/");
        if (p) return p + 10;
    }
    return NULL;
}

// Ours, and which kind: a library of the package (/usr/lib/MacStatusBarAndDock/, any depth: the Control Center bundles too), one of the two
// loaders (MacStatusBar.dylib, MacDock.dylib in /Library/MobileSubstrate/DynamicLibraries), or one of our two Settings bundles. Anything else --
// a look-alike folder or name, a path with "..", the shared cache, a path outside the jailbreak root -- is not ours. The part's name (the file's
// name without ".dylib") into name (always terminated when n > 0).
static inline int MSBDTCPartOf(const char *path, char *name, size_t n) {
    if (name && n) name[0] = 0;
    const char *r = MSBDTCAfterRoot(path);
    if (!r || strstr(path, "/../") || strstr(path, "/./")) return kMSBDTCNotOurs;
    int kind = kMSBDTCNotOurs;
    static const char *const lib = "/usr/lib/MacStatusBarAndDock/";
    if (strncmp(r, lib, strlen(lib)) == 0 && r[strlen(lib)] != 0) kind = kMSBDTCLibrary;
    else if (strcmp(r, "/Library/MobileSubstrate/DynamicLibraries/MacStatusBar.dylib") == 0 || strcmp(r, "/Library/MobileSubstrate/DynamicLibraries/MacDock.dylib") == 0) kind = kMSBDTCLoader;
    else if (strncmp(r, "/Library/PreferenceBundles/MacStatusBarPrefs.bundle/", 52) == 0 || strncmp(r, "/Library/PreferenceBundles/DockMagnificationPrefs.bundle/", 57) == 0) kind = kMSBDTCSettings;
    if (kind == kMSBDTCNotOurs || !name || !n) return kind;
    const char *base = strrchr(r, '/'); base = base ? base + 1 : r;
    size_t len = strlen(base);
    if (len > 6 && strcmp(base + len - 6, ".dylib") == 0) len -= 6;
    if (len >= n) len = n - 1;
    memcpy(name, base, len); name[len] = 0;
    return kind;
}

// The share of a VM region's resident bytes that belongs to a segment [segStart, segStart + segSize) when the region [regStart, regStart + regSize)
// overlaps it: proportional to the overlap, and never more than the overlap itself -- so a part's sum can never exceed its mapped segments
// (the upper bound row A2 checks).
static inline uint64_t MSBDTCOverlapResident(uint64_t regStart, uint64_t regSize, uint64_t regResident, uint64_t segStart, uint64_t segSize) {
    if (!regSize || !segSize) return 0;
    uint64_t a = regStart > segStart ? regStart : segStart;
    uint64_t e1 = regStart + regSize, e2 = segStart + segSize, b = e1 < e2 ? e1 : e2;
    if (b <= a) return 0;
    uint64_t ov = b - a;
    if (regResident > regSize) regResident = regSize;
    uint64_t share = (uint64_t)((double)regResident * ((double)ov / (double)regSize) + 0.5);
    return share > ov ? ov : share;
}

// Which part rows are shown: the biggest maxRows parts each by name, the rest as one "Other Parts" row -- unless only one would be left over,
// then it is shown by its own name. bytes[] is sorted biggest first in place (names[] with it); returns the number of named rows and the
// other parts' sum in *other (0 when there is no such row).
static inline int MSBDTCRows(uint64_t *bytes, char (*names)[64], int n, int maxRows, uint64_t *other) {
    if (other) *other = 0;
    if (n <= 0) return 0;
    for (int i = 1; i < n; i++) {   // (insertion sort, stable: a few dozen parts at most)
        uint64_t b = bytes[i]; char nm[64]; memcpy(nm, names[i], 64);
        int j = i - 1;
        while (j >= 0 && bytes[j] < b) { bytes[j + 1] = bytes[j]; memcpy(names[j + 1], names[j], 64); j--; }
        bytes[j + 1] = b; memcpy(names[j + 1], nm, 64);
    }
    if (maxRows < 1) maxRows = 1;
    if (n <= maxRows + 1) return n;
    uint64_t s = 0;
    for (int i = maxRows; i < n; i++) s += bytes[i];
    if (other) *other = s;
    return maxRows;
}

// A rate per second from two cumulative counter readings (wakeups) over wallNs nanoseconds; -1 when they make no measurement (no time passed,
// the counter went back: a new process with the pid).
static inline double MSBDTCRatePerSec(uint64_t then, uint64_t now, uint64_t wallNs) {
    if (!wallNs || now < then) return -1.0;
    return (double)(now - then) * 1e9 / (double)wallNs;
}

// A size as the page writes it: "64 KB" under 0.1 MB, "18.6 MB" under 100 MB, "385 MB" under 1,000 MB, then "1.2 GB" (MB = 1,048,576 bytes,
// as Optimize Performance's own rows).
static inline void MSBDTCFormatBytes(uint64_t bytes, char *buf, size_t size) {
    double mb = (double)bytes / 1048576.0;
    if (mb < 0.1) snprintf(buf, size, "%.0f KB", (double)bytes / 1024.0);
    else if (mb < 99.95) snprintf(buf, size, "%.1f MB", mb);
    else if (mb < 999.5) snprintf(buf, size, "%.0f MB", mb);
    else snprintf(buf, size, "%.1f GB", mb / 1024.0);
}

// The walk's pace in SpringBoard while the page is open: every 2 s, or every 5 s if a walk took longer than its 20 ms budget.
#define kMSBDTCWalkBudgetMs 20.0
static inline double MSBDTCNextInterval(double walkMs) { return walkMs > kMSBDTCWalkBudgetMs ? 5.0 : 2.0; }

#endif
