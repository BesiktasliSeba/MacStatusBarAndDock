// DriveEjectPolicy.h -- Pure-C safety and eligibility rule for msbdeject (1.8.9.2).
// Consults DiskArbitration description when iPadOS 16 SKDisk lacks _isExternal/_isRemovable ivars,
// while maintaining three independent walls so internal NAND storage can NEVER be unmounted or ejected.
#pragma once
#include <string.h>

enum {
    MSBD_EJECT_ALLOW = 0,
    MSBD_EJECT_REFUSE_NOT_LIVEFILES = 3,
    MSBD_EJECT_REFUSE_INTERNAL = 4
};

typedef struct {
    const char *canonicalMountPath; // must begin with "/private/var/mobile/Library/LiveFiles/" with subpath
    const char *bsdName;            // e.g. "disk2s1", "/dev/disk4s1", or "disk0s1s1"
    int skPresent;
    int skIsInternal;
    int skIsExternal;
    int skIsRemovable;
    int daPresent;
    int daHasInternalKey;
    int daIsInternal;
    int daIsRemovable;
    int daIsEjectable;
    const char *daProtocol;         // e.g. "USB", "Secure Digital", "Thunderbolt", "Apple Fabric"
} MSBDEjectCheckInput;

static inline int MSBDEjectPathInsideLiveFiles(const char *p) {
    const char *prefix = "/private/var/mobile/Library/LiveFiles/";
    size_t plen = strlen(prefix);
    if (!p || strncmp(p, prefix, plen) != 0) return 0;
    const char *rest = p + plen;
    while (*rest == '/') rest++;
    return (*rest != '\0') ? 1 : 0;
}

// Internal boot/system APFS containers on iPadOS always live on disk0 or disk1.
static inline int MSBDEjectIsBootDiskNumber(const char *bsdName) {
    if (!bsdName || !bsdName[0]) return 1;
    const char *p = bsdName;
    if (strncmp(p, "/dev/", 5) == 0) p += 5;
    if (strncmp(p, "rdisk", 5) == 0) p += 1;
    if (strncmp(p, "disk", 4) != 0) return 1;
    p += 4;
    if (*p < '0' || *p > '9') return 1;
    int num = 0;
    while (*p >= '0' && *p <= '9') {
        num = num * 10 + (*p - '0');
        p++;
    }
    return (num == 0 || num == 1) ? 1 : 0;
}

static inline int MSBDEjectProtocolIsExternalBus(const char *proto) {
    if (!proto || !proto[0]) return 0;
    if (strstr(proto, "USB") || strstr(proto, "usb") ||
        strstr(proto, "SD") || strstr(proto, "Secure Digital") ||
        strstr(proto, "Thunderbolt") || strstr(proto, "UAS") || strstr(proto, "SCSI")) {
        return 1;
    }
    return 0;
}

static inline int MSBDEjectEvaluatePolicy(const MSBDEjectCheckInput *in) {
    if (!in) return MSBD_EJECT_REFUSE_INTERNAL;
    // Wall 1: Mount path must be strictly inside /private/var/mobile/Library/LiveFiles/<subpath>
    if (!MSBDEjectPathInsideLiveFiles(in->canonicalMountPath)) {
        return MSBD_EJECT_REFUSE_NOT_LIVEFILES;
    }
    // Wall 2: Never touch disk0 or disk1 (internal NAND / APFS system/data containers)
    if (MSBDEjectIsBootDiskNumber(in->bsdName)) {
        return MSBD_EJECT_REFUSE_INTERNAL;
    }
    // Wall 3: StorageKit or DiskArbitration internal flags unconditionally refuse
    if (in->skPresent && in->skIsInternal) {
        return MSBD_EJECT_REFUSE_INTERNAL;
    }
    if (in->daPresent && in->daHasInternalKey && in->daIsInternal) {
        return MSBD_EJECT_REFUSE_INTERNAL;
    }
    // Positive external/removable evidence required from StorageKit (17-18) OR DiskArbitration (16-18)
    int skExternalOK = in->skPresent && !in->skIsInternal && (in->skIsExternal || in->skIsRemovable);
    int daExternalOK = in->daPresent && (!in->daHasInternalKey || !in->daIsInternal) &&
                       (in->daIsRemovable || in->daIsEjectable || MSBDEjectProtocolIsExternalBus(in->daProtocol));
    if (skExternalOK || daExternalOK) {
        return MSBD_EJECT_ALLOW;
    }
    return MSBD_EJECT_REFUSE_INTERNAL;
}
