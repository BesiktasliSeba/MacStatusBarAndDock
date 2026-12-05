// test-drivestyle.c -- the Disk Icon Style rules (common/DriveIconStyle.h): the stored choice, a drive's picture kind,
// the picture cache key; and the whole disk read from the mount sources a drive's kind is looked up by
// (common/DesktopVolumes.h MSBDVolWholeDisk). Plain C11, run by tools/test-drivestyle.sh (also under ASan + UBSan).
#include <stdio.h>
#include <string.h>
#include "../common/DriveIconStyle.h"
#include "../common/DesktopVolumes.h"

static int fails = 0, checks = 0;
#define CHECK(cond, what) do { checks++; if (!(cond)) { fails++; printf("FAIL  %s\n", what); } } while (0)

int main(void) {
    // 1. The stored choice: only exactly "classic" is Classic; never set, empty and unknown words are Modern.
    CHECK(MSBDDriveStyleFromPref(NULL) == MSBD_DRIVE_STYLE_MODERN, "never set -> Modern");
    CHECK(MSBDDriveStyleFromPref("") == MSBD_DRIVE_STYLE_MODERN, "empty -> Modern");
    CHECK(MSBDDriveStyleFromPref("modern") == MSBD_DRIVE_STYLE_MODERN, "modern -> Modern");
    CHECK(MSBDDriveStyleFromPref("classic") == MSBD_DRIVE_STYLE_CLASSIC, "classic -> Classic");
    CHECK(MSBDDriveStyleFromPref("Classic") == MSBD_DRIVE_STYLE_MODERN, "Classic (other case) -> Modern (Settings writes lower case)");
    CHECK(MSBDDriveStyleFromPref("classicx") == MSBD_DRIVE_STYLE_MODERN, "classicx -> Modern");
    CHECK(MSBDDriveStyleFromPref("classi") == MSBD_DRIVE_STYLE_MODERN, "classi -> Modern");
    CHECK(strcmp(MSBD_DRIVE_STYLE_KEY, "desktopDriveIconStyle") == 0, "the key Settings stores");

    // 2. The kind: the iPad is the internal disk whatever else; removable media only when the medium says so.
    for (int r = -1; r <= 2; r++) CHECK(MSBDDriveKindFor(1, r) == MSBD_DRIVE_KIND_INTERNAL, "iPad -> internal");
    CHECK(MSBDDriveKindFor(0, 1) == MSBD_DRIVE_KIND_REMOVABLE, "Removable yes -> removable media");
    CHECK(MSBDDriveKindFor(0, 0) == MSBD_DRIVE_KIND_EXTERNAL, "Removable no -> external disk");
    CHECK(MSBDDriveKindFor(0, -1) == MSBD_DRIVE_KIND_EXTERNAL, "unknown -> external disk (as macOS)");
    CHECK(MSBDDriveKindFor(0, 7) == MSBD_DRIVE_KIND_EXTERNAL, "an odd value -> external disk");

    // 3. The cache key: distinct for every kind x style x quarter-point side in range; the same within a quarter point.
    {
        static unsigned char seen[1u << 20];
        memset(seen, 0, sizeof seen);
        int collide = 0, n = 0;
        for (int kind = 0; kind < 3; kind++)
            for (int style = 0; style < 2; style++)
                for (int q = 12 * 4; q <= 1024 * 4; q++) {
                    unsigned long k = MSBDDriveIconCacheKey(kind, style, q / 4.0);
                    if (k >= (1u << 20)) { collide++; continue; }
                    if (seen[k]) collide++;
                    seen[k] = 1;
                    n++;
                }
        CHECK(collide == 0 && n == 3 * 2 * (1024 * 4 - 12 * 4 + 1), "cache keys distinct for every kind, style and side");
        CHECK(MSBDDriveIconCacheKey(1, 0, 64.0) == MSBDDriveIconCacheKey(1, 0, 64.1), "64.0 and 64.1 pt share a picture");
        CHECK(MSBDDriveIconCacheKey(1, 0, 64.0) != MSBDDriveIconCacheKey(1, 0, 64.25), "64.25 pt is drawn on its own");
        CHECK(MSBDDriveIconCacheKey(0, 0, 18.0) != MSBDDriveIconCacheKey(0, 1, 18.0), "the style is part of the key");
        CHECK(MSBDDriveIconCacheKey(1, 1, 18.0) != MSBDDriveIconCacheKey(2, 1, 18.0), "the kind is part of the key");
        CHECK(MSBDDriveIconCacheKey(0, 0, -5.0) == MSBDDriveIconCacheKey(0, 0, 0.0), "a negative side is clamped");
        CHECK(MSBDDriveIconCacheKey(0, 0, 1e9) == MSBDDriveIconCacheKey(0, 0, 4095.0), "a huge side is clamped");
    }

    // 4. The whole disk a drive's medium is looked up by, from the mount sources iPadOS writes.
    {
        const char *in[] = { "fat://disk2s1/NO NAME", "/dev/disk4s1", "exfat://disk3s1/X", "apfs://disk12s2/Data", "fake://disk99s1", "notadisk", "/dev/rdisk", "" };
        const char *want[] = { "disk2", "disk4", "disk3", "disk12", "disk99", NULL, NULL, NULL };
        for (int i = 0; i < 8; i++) {
            char out[32];
            int ok = MSBDVolWholeDisk(in[i], out, sizeof out);
            char what[96]; snprintf(what, sizeof what, "whole disk of '%s'", in[i]);
            CHECK(want[i] ? (ok && strcmp(out, want[i]) == 0) : !ok, what);
        }
    }

    printf("%s  test-drivestyle rules: %d/%d checks\n", fails ? "FAIL" : "PASS", checks - fails, checks);
    return fails ? 1 : 0;
}
