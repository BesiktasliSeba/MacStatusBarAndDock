// StorageItems.h -- "Show What's in System Data" (MacStatusBar&Dock 1.8.9.8): Settings > General > iPad Storage lists the jailbreak, its tweaks,
// package downloads and other large items of a jailbroken iPad on their own rows, instead of iPadOS counting them all as "System Data".
// Plain C (no Objective-C): the rules both sides share. tools/test-storageitems.sh.
//
// Who does what:
//  - the root helper (sshtoggled, macsettings/sshtoggled/StorageMeasure.h) measures, only when asked (MSBD_SI_MEASURE, posted by the Settings
//    app when its Storage page starts sizing): one walk per folder, written to MSBD_SI_STATE, then MSBD_SI_UPDATED. Nothing runs at rest.
//  - the Settings app (macsettings/StorageItems.x) shows the rows and takes exactly their bytes out of System Data, so the page still adds up.
//
// What a row is (each only when it exists; MSBDSIKind):
//  - Jailbreak: the jailbreak's own folder (/var/jb, resolved) minus every other row inside it.
//  - Tweaks: the folders tweaks install into (kMSBDSITweakDirs).
//  - Package Downloads: apt's downloaded packages and repo lists, Sileo's and Zebra's caches (kMSBDSIPackageDirs).
//  - an app's folder: a top folder in the jailbreak's home folders or in /var/mobile/Media whose name is an installed app's name (its display
//    name, bundle name, executable or bundle id): "VirtualMac" -> VirtualMac.app. From MSBD_SI_MIN_ROW (smaller ones stay where they are).
//  - macOS: a macOS system folder (System/Library/CoreServices/SystemVersion.plist) in /var/mnt.
//  - a named folder: a top folder that carries a ".storagename" file (its first line is the row's name); folders with the same name are one row.
// Never shown: anything inside an app's folder, a VM or a named folder (their rows show the folder's total only).
//
// The bytes: what the disk really holds for the folder, as iPadOS counts it: allocated blocks (st_blocks: a sparse disk image counts what it
// uses), a hard link once, blocks a clone shares with another file once (APFS: ATTR_CMNEXT_PRIVATESIZE / CLONEID), purgeable files not at all
// (iPadOS keeps them in its own purgeable figure), never across a mount point, never through a symlink.
#pragma once
#include <stdint.h>
#include <string.h>
#include <ctype.h>
#include <strings.h>

#define MSBD_SI_DOMAIN   "com.besiktasliseba.macsettings"
#define MSBD_SI_KEY      "storageItems"                                       // (the switch; MSBD_SI_DEFAULT when missing)
#define MSBD_SI_DEFAULT  0                                                    // (KT decides the shipped default: 1.8.9.8 toggle list)
#define MSBD_SI_CHANGED  "com.besiktasliseba.macsettings/storageItemsChanged"
#define MSBD_SI_MEASURE  "com.besiktasliseba.storageitems.measure"            // (Settings -> helper: measure now)
#define MSBD_SI_UPDATED  "com.besiktasliseba.storageitems.updated"            // (helper -> Settings: a new result is written)
#ifndef MSBD_SI_STATEDIR   // (tools/test-storageitems.sh points these three at a scratch folder)
#define MSBD_SI_STATEDIR "/var/jb/var/lib/sshtoggled-engines"
#define MSBD_SI_STATE    MSBD_SI_STATEDIR "/storageitems.plist"                   // (written by the helper, root, 0644; read by Settings)
#define MSBD_SI_LOG      "/var/jb/var/log/msbd-storageitems.log"
#endif
#define MSBD_SI_ID_PREFIX "com.besiktasliseba.storageitems."                  // (our rows' ids on the page; never an installed app's)
#define MSBD_SI_MARKER   ".storagename"

#ifndef MSBD_SI_MIN_ROW   // (the test sets a small one: no 500 MB files on the Mac)
#define MSBD_SI_MIN_ROW        500000000ULL    // an app's or a named folder gets its own row from 500 MB
#endif
#define MSBD_SI_MIN_CLONECHECK 1048576ULL      // clone / purgeable attributes are read for files from 1 MB (smaller ones: allocated bytes)
#ifndef MSBD_SI_MAX_ENTRIES   // (the test sets a tiny one for the incomplete case)
#define MSBD_SI_MAX_ENTRIES    4000000ULL      // a walk that sees more entries than this, or takes longer than
#endif
#define MSBD_SI_MAX_SECONDS    150.0           //   this, is marked incomplete and not shown
#define MSBD_SI_FRESH_DRIFT    0.01            // a result is shown at once while the disk's used bytes moved less than 1 % since it was made
#define MSBD_SI_MIN_INTERVAL   30.0            // the helper measures at most once in 30 s (a second ask in that time re-posts the last result)

enum MSBDSIKind { kMSBDSIJailbreak = 1, kMSBDSITweaks = 2, kMSBDSIPackages = 3, kMSBDSIAppFolder = 4, kMSBDSIMacOS = 5, kMSBDSINamed = 6 };

// The folders tweaks install into, and the package managers' download folders (paths as a rootless jailbreak has them).
static const char *const kMSBDSITweakDirs[] = {
    "/var/jb/Library/MobileSubstrate", "/var/jb/usr/lib/TweakInject", "/var/jb/Library/PreferenceBundles", "/var/jb/Library/PreferenceLoader",
    "/var/jb/Library/Application Support", "/var/jb/Library/Themes", "/var/jb/usr/lib/MacStatusBarAndDock", NULL };
static const char *const kMSBDSIPackageDirs[] = {
    "/var/jb/var/cache/apt", "/var/jb/var/lib/apt/lists",
    "/var/mobile/Library/Caches/org.coolstar.SileoStore", "/var/mobile/Library/Caches/xyz.willy.Zebra",
    "/var/jb/var/mobile/Library/Caches/org.coolstar.SileoStore", "/var/jb/var/mobile/Library/Caches/xyz.willy.Zebra", NULL };
// Folders whose top folders can be an app's folder or a named folder. Inside the jailbreak every top folder may get a row; in /var/mobile/Media
// only one that is an installed app's (Apple's own folders there -- the photo library, music -- are counted by iPadOS already).
static const char *const kMSBDSIJBParents[] = {
    "/var/jb/var/mobile", "/var/jb/var/mobile/Library", "/var/jb/var/mobile/Library/Application Support", "/var/jb/var/mobile/Documents",
    "/var/jb/var/root", "/var/jb/opt", NULL };
static const char *const kMSBDSIMediaParent = "/var/mobile/Media";
static const char *const kMSBDSIMacOSParent = "/var/mnt";
// iPadOS's own folders in /var/mobile/Media (the photo library, music, books, recordings ...): never an app's folder, whatever an app is called.
static const char *const kMSBDSIMediaApple[] = {
    "DCIM", "PhotoData", "PhotoStreamsData", "Photos", "iTunes_Control", "Books", "Purchases", "Recordings", "Podcasts", "Downloads", "Music",
    "Videos", "PublicStaging", "ApplicationArchives", "MediaAnalysis", "Memories", "LoFiCloudAssets", "CloudAssets", "Radio", "Airlock",
    "AirFair", "Deferred", "general_storage", "Safari", "Vibrations", "FreeformBoards", NULL };
static inline int MSBDSIMediaIsApple(const char *name) {
    if (!name || !*name || strncmp(name, "com.apple", 9) == 0) return 1;
    for (int i = 0; kMSBDSIMediaApple[i]; i++) if (strcasecmp(name, kMSBDSIMediaApple[i]) == 0) return 1;
    return 0;
}

// Is path the folder prefix or inside it? ("/a/b" is under "/a/b" and "/a", not under "/a/bc")
static inline int MSBDSIUnder(const char *path, const char *prefix, size_t plen) {
    return path && prefix && strncmp(path, prefix, plen) == 0 && (path[plen] == '/' || path[plen] == 0);
}
// The index of the longest prefix that contains path (-1: none). prefixes[i] with lens[i].
static inline int MSBDSILongest(const char *path, const char *const *prefixes, const size_t *lens, int n) {
    int best = -1; size_t bl = 0;
    for (int i = 0; i < n; i++) if (lens[i] >= bl && MSBDSIUnder(path, prefixes[i], lens[i])) { best = i; bl = lens[i]; }
    return best;
}

// Folder name vs an app's name: the same letters and digits, case and spaces, dots, dashes and underscores aside ("Virtual Mac" = "VirtualMac").
// A name of fewer than 3 letters and digits never matches (too likely by chance).
static inline size_t MSBDSINorm(const char *s, char *out, size_t cap) {
    size_t n = 0;
    for (; s && *s && n + 1 < cap; s++) if (isalnum((unsigned char)*s)) out[n++] = (char)tolower((unsigned char)*s);
    out[n] = 0;
    return n;
}
static inline int MSBDSINameMatches(const char *folder, const char *appName) {
    char a[128], b[128];
    if (MSBDSINorm(folder, a, sizeof a) < 3 || MSBDSINorm(appName, b, sizeof b) < 3) return 0;
    return strcmp(a, b) == 0;
}
// The last part of a bundle id ("com.mac.virtual" -> "virtual").
static inline const char *MSBDSIIdTail(const char *bid) {
    const char *dot = bid ? strrchr(bid, '.') : NULL;
    return dot ? dot + 1 : bid;
}

// Clone-aware bytes of one file. alloc: st_blocks * 512. hasAttrs: the APFS attributes were read (privateSize, flags; MSBD_SI_EF_* below).
// firstOfClone: no file with this clone id was counted before (the shared blocks are counted with the first one). Purgeable: 0.
#define MSBD_SI_EF_MAY_SHARE 0x1ULL   // (EF_MAY_SHARE_BLOCKS)
#define MSBD_SI_EF_PURGEABLE 0x8ULL   // (EF_IS_PURGEABLE)
static inline uint64_t MSBDSIFileBytes(uint64_t alloc, int hasAttrs, uint64_t privateSize, uint64_t flags, int firstOfClone) {
    if (!hasAttrs) return alloc;
    if (flags & MSBD_SI_EF_PURGEABLE) return 0;
    if (!(flags & MSBD_SI_EF_MAY_SHARE)) return alloc;
    uint64_t priv = privateSize < alloc ? privateSize : alloc;
    return firstOfClone ? alloc : priv;
}

// Can the rows be shown? Every byte a row shows comes out of System Data, so their total must fit in it (a larger total means something is
// counted twice: the page stays as it is). rowsTotal 0 = nothing to show.
static inline int MSBDSIFits(uint64_t systemData, uint64_t rowsTotal) {
    return rowsTotal > 0 && rowsTotal <= systemData;
}
// Is a result recent enough to show at once? usedNow / usedThen: the disk's used bytes now and when it was measured.
static inline int MSBDSIFresh(uint64_t usedNow, uint64_t usedThen, int complete) {
    if (!complete || !usedNow || !usedThen) return 0;
    uint64_t d = usedNow > usedThen ? usedNow - usedThen : usedThen - usedNow;
    return (double)d <= MSBD_SI_FRESH_DRIFT * (double)usedNow;
}
// The disk's used bytes as the Storage page counts them: the container's capacity minus what is free (statfs of the data volume: every volume of
// the container gives the same figures, so the jailbreak's files on the Preboot volume are inside). Both sides use this for MSBDSIFresh.
static inline uint64_t MSBDSIUsed(uint64_t blocks, uint64_t bavail, uint64_t bsize) {
    return blocks > bavail ? (blocks - bavail) * bsize : 0;
}
// Which of a walk's small rows stay rows: the generic rows (jailbreak, tweaks, package downloads) from 1 MB; an app's, a named or a macOS
// folder from MSBD_SI_MIN_ROW. A smaller one inside the jailbreak is counted with the Jailbreak row; outside it stays in System Data.
#define MSBD_SI_MIN_GENERIC 1000000ULL
static inline int MSBDSIKeepsRow(int kind, uint64_t bytes) {
    if (kind == kMSBDSIJailbreak || kind == kMSBDSITweaks || kind == kMSBDSIPackages) return bytes >= MSBD_SI_MIN_GENERIC;
    return bytes >= MSBD_SI_MIN_ROW;
}
// Is id one of our rows' ids?
static inline int MSBDSIIsOurs(const char *bid) {
    return bid && strncmp(bid, MSBD_SI_ID_PREFIX, sizeof(MSBD_SI_ID_PREFIX) - 1) == 0;
}
