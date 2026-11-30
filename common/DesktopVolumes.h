// DesktopVolumes.h -- Pure-C volume key derivation, format display names, whole-disk sibling
// grouping, selection/drop action filtering, and surprise-unplug rules (1.8.9.2).
// Shared by statusbar/DesktopVolumes.h, statusbar/Finder.h, and tools/test-desktopvolumes.c.
#pragma once
#include <stdint.h>
#include <stddef.h>
#include <string.h>
#include <stdio.h>

#define MSBD_VOL_KEY_IPAD "/ipad"
#define MSBD_VOL_KEY_PREFIX "/volume/"
#define MSBD_VOL_MAX_SAVED_PLACES 32

enum {
    MSBD_DESKTOP_KIND_FILE = 0,
    MSBD_DESKTOP_KIND_IPAD = 1,
    MSBD_DESKTOP_KIND_VOLUME = 2
};

enum {
    MSBD_DROP_COPY_OR_MOVE_FILES = 0,
    MSBD_DROP_MOVE_ICON_ONLY = 1,
    MSBD_DROP_REFUSE = 2
};

enum {
    MSBD_UNMOUNT_QUIET = 0,
    MSBD_UNMOUNT_WARN_IMPROPER = 1
};

static inline int MSBDVolIsHexChar(char c) {
    return (c >= '0' && c <= '9') || (c >= 'a' && c <= 'f') || (c >= 'A' && c <= 'F');
}

static inline char MSBDVolUpperASCII(char c) {
    return (c >= 'a' && c <= 'z') ? (char)(c - 'a' + 'A') : c;
}

static inline char MSBDVolLowerASCII(char c) {
    return (c >= 'A' && c <= 'Z') ? (char)(c - 'A' + 'a') : c;
}

// Checks whether `s` is a canonical 36-char UUID (8-4-4-4-12 hex).
static inline int MSBDVolIsUUIDString(const char *s) {
    if (!s || strlen(s) != 36) return 0;
    for (int i = 0; i < 36; i++) {
        if (i == 8 || i == 13 || i == 18 || i == 23) {
            if (s[i] != '-') return 0;
        } else if (!MSBDVolIsHexChar(s[i])) {
            return 0;
        }
    }
    return 1;
}

// Returns 1 if `key` is a synthetic volume/startup-disk key (starts with '/'),
// which is impossible for any POSIX filename inside ~/Desktop.
static inline int MSBDVolIsNonFileKey(const char *key) {
    return (key && key[0] == '/') ? 1 : 0;
}

static inline int MSBDVolIsExternalKey(const char *key) {
    return (key && strncmp(key, MSBD_VOL_KEY_PREFIX, strlen(MSBD_VOL_KEY_PREFIX)) == 0) ? 1 : 0;
}

// Derives a deterministic slash-prefixed persistence key for `_places`, `_views`, and `_hiddenNames`:
// - Startup disk (isInternalIPad != 0): "/ipad"
// - External mount with UUID folder basename (iPadOS 16-18): "/volume/<UPPER-UUID>"
// - External mount without UUID basename (iPadOS 15 userfsd): "/volume/15:<sanitized-label>:<scheme>:<totalBytes>"
static inline int MSBDVolKeyForMount(int isInternalIPad,
                                     const char *mountPath,
                                     const char *mntFromName,
                                     const char *label,
                                     uint64_t totalBytes,
                                     char *outKey,
                                     size_t cap) {
    if (!outKey || cap < 16) return 0;
    if (isInternalIPad) {
        snprintf(outKey, cap, "%s", MSBD_VOL_KEY_IPAD);
        return 1;
    }
    if (!mountPath || !mountPath[0]) {
        outKey[0] = '\0';
        return 0;
    }
    // Extract basename ignoring trailing '/'
    size_t mlen = strlen(mountPath);
    while (mlen > 1 && mountPath[mlen - 1] == '/') mlen--;
    const char *slash = mountPath;
    for (size_t i = 0; i < mlen; i++) {
        if (mountPath[i] == '/') slash = mountPath + i + 1;
    }
    char base[128];
    size_t blen = (size_t)((mountPath + mlen) - slash);
    if (blen >= sizeof(base)) blen = sizeof(base) - 1;
    memcpy(base, slash, blen);
    base[blen] = '\0';

    if (MSBDVolIsUUIDString(base)) {
        for (size_t i = 0; i < blen; i++) base[i] = MSBDVolUpperASCII(base[i]);
        snprintf(outKey, cap, "%s%s", MSBD_VOL_KEY_PREFIX, base);
        return 1;
    }

    // Non-UUID mount (iPadOS 15 userfsd): sanitize label + extract scheme before "://"
    const char *srcLabel = (label && label[0]) ? label : (base[0] ? base : "disk");
    char cleanLabel[64];
    size_t cl = 0;
    for (size_t i = 0; srcLabel[i] && cl + 1 < sizeof(cleanLabel); i++) {
        char c = srcLabel[i];
        if ((c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '-' || c == '.') {
            cleanLabel[cl++] = c;
        } else {
            cleanLabel[cl++] = '_';
        }
    }
    cleanLabel[cl] = '\0';

    char scheme[24];
    size_t sl = 0;
    if (mntFromName) {
        const char *sep = strstr(mntFromName, "://");
        if (sep && sep > mntFromName) {
            size_t n = (size_t)(sep - mntFromName);
            if (n >= sizeof(scheme)) n = sizeof(scheme) - 1;
            for (size_t i = 0; i < n; i++) scheme[sl++] = MSBDVolLowerASCII(mntFromName[i]);
        }
    }
    scheme[sl] = '\0';
    if (!scheme[0]) snprintf(scheme, sizeof(scheme), "vol");

    snprintf(outKey, cap, "%s15:%s:%s:%llu", MSBD_VOL_KEY_PREFIX, cleanLabel, scheme, (unsigned long long)totalBytes);
    return 1;
}

// Human-readable filesystem format string for Volume Get Info.
static inline const char *MSBDVolFormatDisplay(const char *fstypename, const char *mntFromName) {
    char ft[32] = {0};
    if (fstypename) {
        for (size_t i = 0; fstypename[i] && i + 1 < sizeof(ft); i++) ft[i] = MSBDVolLowerASCII(fstypename[i]);
    }
    char mf[64] = {0};
    if (mntFromName) {
        for (size_t i = 0; mntFromName[i] && i + 1 < sizeof(mf); i++) mf[i] = MSBDVolLowerASCII(mntFromName[i]);
    }
    if (strstr(ft, "exfat") || strncmp(mf, "exfat://", 8) == 0 || strstr(mf, "exfat")) return "ExFAT";
    if (strstr(ft, "msdos") || strstr(ft, "fat") || strstr(ft, "vfat") ||
        strncmp(mf, "msdos://", 8) == 0 || strncmp(mf, "fat://", 6) == 0) return "MS-DOS (FAT)";
    if (strstr(ft, "apfs") || strncmp(mf, "apfs://", 7) == 0) return "APFS";
    if (strstr(ft, "hfs") || strncmp(mf, "hfs://", 6) == 0) return "Mac OS Extended";
    if (strstr(ft, "ntfs") || strncmp(mf, "ntfs://", 7) == 0) return "NTFS";
    return "External Volume";
}

// Extracts BSD whole-disk identifier ("disk2" from "/dev/disk2s1", "exfat://disk2s1/WORK", "disk2s2", etc.).
// Returns 1 on success, 0 if no BSD disk token is present.
static inline int MSBDVolWholeDisk(const char *mntFromName, char *outWholeDisk, size_t cap) {
    if (!mntFromName || !outWholeDisk || cap < 8) return 0;
    outWholeDisk[0] = '\0';
    const char *p = mntFromName;
    while ((p = strstr(p, "disk")) != NULL) {
        // Ensure "disk" is preceded by start, '/', or ':' and followed by at least one digit
        int boundaryOK = (p == mntFromName || p[-1] == '/' || p[-1] == ':');
        const char *d = p + 4;
        if (boundaryOK && (*d >= '0' && *d <= '9')) {
            while (*d >= '0' && *d <= '9') d++;
            size_t len = (size_t)(d - p);
            if (len > 0 && len < cap) {
                memcpy(outWholeDisk, p, len);
                outWholeDisk[len] = '\0';
                return 1;
            }
        }
        p += 4;
    }
    return 0;
}

// Counts how many mounted entries share the same whole disk as `targetFromName` (>1 => multi-partition drive).
static inline int MSBDVolSiblingCount(const char *targetFromName, const char *const *allFromNames, int count) {
    char targetDisk[32];
    if (!MSBDVolWholeDisk(targetFromName, targetDisk, sizeof(targetDisk))) return 1;
    int siblings = 0;
    for (int i = 0; i < count; i++) {
        char d[32];
        if (allFromNames[i] && MSBDVolWholeDisk(allFromNames[i], d, sizeof(d)) && strcmp(d, targetDisk) == 0) {
            siblings++;
        }
    }
    return siblings > 0 ? siblings : 1;
}

// Drop policy on empty desktop: volume and startup-disk icons NEVER copy/move files into ~/Desktop; they move icon position only!
static inline int MSBDVolEmptyDesktopDropAction(int itemKind) {
    if (itemKind == MSBD_DESKTOP_KIND_IPAD || itemKind == MSBD_DESKTOP_KIND_VOLUME) {
        return MSBD_DROP_MOVE_ICON_ONLY;
    }
    return MSBD_DROP_COPY_OR_MOVE_FILES;
}

// Determines whether a key in a mixed desktop selection is eligible for destructive/file-only actions (Move to Trash, Duplicate, Rename, Compress)
// vs Eject (`Cmd-E` / Trash drop).
static inline int MSBDVolKeyAllowsFileMutation(const char *key) {
    return (key && key[0] != '\0' && !MSBDVolIsNonFileKey(key)) ? 1 : 0;
}

static inline int MSBDVolKeyAllowsEject(const char *key, int osCanEject) {
    return (osCanEject && MSBDVolIsExternalKey(key)) ? 1 : 0;
}

// Distinguishes clean unmount (our Eject OR Files.app software unmount where physical whole-disk device remains attached)
// from surprise physical cable pull (`!wasEjectedByUs && !wholeDiskStillPresent` -> show "Disk Not Ejected Properly").
static inline int MSBDVolSurpriseUnplugPolicy(int wasEjectedByUs, int wholeDiskStillPresent) {
    if (wasEjectedByUs) return MSBD_UNMOUNT_QUIET;
    if (wholeDiskStillPresent) return MSBD_UNMOUNT_QUIET;
    return MSBD_UNMOUNT_WARN_IMPROPER;
}
