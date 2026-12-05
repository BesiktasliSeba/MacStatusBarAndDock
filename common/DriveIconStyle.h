// SPDX-License-Identifier: GPL-3.0-or-later
// DriveIconStyle.h: which disk picture a drive gets (pure C, tested by tools/test-drivestyle.sh).
//
// Settings > Desktop > Disk Icon Style (desktopDriveIconStyle): "modern" (default, also when never set) or "classic".
// The kind follows what macOS shows: the iPad's own storage is the internal disk; a drive whose medium says it is
// removable (IOMedia "Removable", as on a Mac: USB sticks, SD cards in a reader) gets the removable-media picture;
// every other connected drive (USB SSDs and hard disks) the external disk picture. Unknown (the property could not be
// read) is the external disk, as macOS shows it.
// Shared with an iOS 9 port: C99, no allocation.
#ifndef MSBD_DRIVE_ICON_STYLE_H
#define MSBD_DRIVE_ICON_STYLE_H

#include <string.h>

#define MSBD_DRIVE_STYLE_KEY "desktopDriveIconStyle"

enum { MSBD_DRIVE_STYLE_MODERN = 0, MSBD_DRIVE_STYLE_CLASSIC = 1 };
enum { MSBD_DRIVE_KIND_INTERNAL = 0, MSBD_DRIVE_KIND_EXTERNAL = 1, MSBD_DRIVE_KIND_REMOVABLE = 2 };

// The stored choice -> style. Anything but exactly "classic" (never set, empty, an unknown word) is Modern.
static inline int MSBDDriveStyleFromPref(const char *prefValue) {
    return (prefValue && strcmp(prefValue, "classic") == 0) ? MSBD_DRIVE_STYLE_CLASSIC : MSBD_DRIVE_STYLE_MODERN;
}

// The picture's kind: isIPad = the iPad's own storage; removable = the medium's Removable property (1 yes, 0 no,
// -1 could not be read).
static inline int MSBDDriveKindFor(int isIPad, int removable) {
    if (isIPad) return MSBD_DRIVE_KIND_INTERNAL;
    return removable == 1 ? MSBD_DRIVE_KIND_REMOVABLE : MSBD_DRIVE_KIND_EXTERNAL;
}

// A cache key for a drawn picture: kind, style and side in quarter points (a side change of 0.25 pt or more draws
// again; sides are positive and below 4096 pt). Distinct for every (kind, style, side) pair in range.
static inline unsigned long MSBDDriveIconCacheKey(int kind, int style, double side) {
    if (!(side > 0.0)) side = 0.0;
    if (side > 4095.0) side = 4095.0;
    unsigned long q = (unsigned long)(side * 4.0 + 0.5);
    return (q << 4) | ((unsigned long)(style & 1) << 2) | (unsigned long)(kind & 3);
}

#endif
