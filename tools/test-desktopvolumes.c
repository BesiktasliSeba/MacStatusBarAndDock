// test-desktopvolumes.c -- Pure-C logic tests for Desktop External Disks, "iPad" startup disk, and DriveEjectPolicy (1.8.9.2).
#include <stdio.h>
#include <string.h>
#include "../common/DesktopVolumes.h"
#include "../common/DriveEjectPolicy.h"

static int gFails = 0, gChecks = 0;
#define CHECK(cond, msg) do { \
    gChecks++; \
    if (!(cond)) { gFails++; printf("FAIL: %s (line %d)\n", (msg), __LINE__); } \
} while (0)

int main(void) {
    char key[160];

    // 1. Key derivation & slash-prefix collision safety
    CHECK(MSBDVolKeyForMount(1, "/var/mobile", NULL, "iPad", 0, key, sizeof(key)) == 1 &&
          strcmp(key, "/ipad") == 0, "T1a: startup disk key is /ipad");

    CHECK(MSBDVolKeyForMount(0, "/private/var/mobile/Library/LiveFiles/com.apple.filesystems.userfsd/3fa85f64-5717-4562-b3fc-2c963f66afa6",
                             "fskit://disk4s1", "WORK SSD", 500000000000ULL, key, sizeof(key)) == 1 &&
          strcmp(key, "/volume/3FA85F64-5717-4562-B3FC-2C963F66AFA6") == 0,
          "T1b: UUID mount normalizes to /volume/<UPPER-UUID>");

    CHECK(MSBDVolKeyForMount(0, "/private/var/mobile/Library/LiveFiles/com.apple.filesystems.userfsd/USB STICK",
                             "msdos://disk4s1/USB STICK", "USB STICK", 32000000000ULL, key, sizeof(key)) == 1 &&
          strcmp(key, "/volume/15:USB_STICK:msdos:32000000000") == 0,
          "T1c: iPadOS 15 non-UUID mount derives deterministic /volume/15:... key");

    CHECK(MSBDVolIsNonFileKey("/ipad") == 1 && MSBDVolIsNonFileKey(key) == 1 && MSBDVolIsNonFileKey("iPad") == 0,
          "T1d: slash-prefixed volume keys never collide with regular filenames like 'iPad'");

    // 2. Selection & empty-desktop drop safety
    CHECK(MSBDVolEmptyDesktopDropAction(MSBD_DESKTOP_KIND_IPAD) == MSBD_DROP_MOVE_ICON_ONLY,
          "T2a: dropping /ipad on empty desktop moves icon only (never copies /var/mobile!)");
    CHECK(MSBDVolEmptyDesktopDropAction(MSBD_DESKTOP_KIND_VOLUME) == MSBD_DROP_MOVE_ICON_ONLY,
          "T2b: dropping external volume on empty desktop moves icon only");
    CHECK(MSBDVolEmptyDesktopDropAction(MSBD_DESKTOP_KIND_FILE) == MSBD_DROP_COPY_OR_MOVE_FILES,
          "T2c: dropping regular file keeps normal copy/move");

    CHECK(MSBDVolKeyAllowsFileMutation("report.pdf") == 1 &&
          MSBDVolKeyAllowsFileMutation("/ipad") == 0 &&
          MSBDVolKeyAllowsFileMutation("/volume/ABC") == 0,
          "T2d: Cmd-Delete / Duplicate / Rename skips /ipad and external volumes");

    CHECK(MSBDVolKeyAllowsEject("/volume/ABC", 1) == 1 &&
          MSBDVolKeyAllowsEject("/volume/ABC", 0) == 0 &&
          MSBDVolKeyAllowsEject("/ipad", 1) == 0 &&
          MSBDVolKeyAllowsEject("report.pdf", 1) == 0,
          "T2e: Eject allowed only on external volumes when OS supports eject");

    // 3. Multi-partition whole-disk grouping & format names
    const char *mounts[3] = { "exfat://disk2s1/WORK", "apfs://disk2s2/BACKUP", "msdos://disk3s1/CAM" };
    CHECK(MSBDVolSiblingCount("exfat://disk2s1/WORK", mounts, 3) == 2, "T3a: disk2s1 + disk2s2 detected as 2-partition disk");
    CHECK(MSBDVolSiblingCount("msdos://disk3s1/CAM", mounts, 3) == 1, "T3b: disk3s1 detected as single-partition disk");

    CHECK(strcmp(MSBDVolFormatDisplay("lifs", "exfat://disk2s1/WORK"), "ExFAT") == 0 &&
          strcmp(MSBDVolFormatDisplay("lifs", "msdos://disk3s1/CAM"), "MS-DOS (FAT)") == 0 &&
          strcmp(MSBDVolFormatDisplay("apfs", "/dev/disk2s2"), "APFS") == 0,
          "T3c: filesystem format names mapped cleanly");

    // 4. Clean software unmount vs surprise physical unplug
    CHECK(MSBDVolSurpriseUnplugPolicy(1, 0) == MSBD_UNMOUNT_QUIET, "T4a: our own Eject stays quiet");
    CHECK(MSBDVolSurpriseUnplugPolicy(0, 1) == MSBD_UNMOUNT_QUIET, "T4b: Files.app software unmount (disk still attached) stays quiet");
    CHECK(MSBDVolSurpriseUnplugPolicy(0, 0) == MSBD_UNMOUNT_WARN_IMPROPER, "T4c: physical unplug without eject triggers improper-eject banner");

    // 5. Eject Policy Matrix (Internal NAND safety + iPadOS 16 DiskArbitration fallback)
    MSBDEjectCheckInput bootAttempt = {
        .canonicalMountPath = "/private/var/mobile",
        .bsdName = "disk0s1s1",
        .skPresent = 0, .daPresent = 1, .daHasInternalKey = 1, .daIsInternal = 0, .daIsRemovable = 1, .daProtocol = "USB"
    };
    CHECK(MSBDEjectEvaluatePolicy(&bootAttempt) == MSBD_EJECT_REFUSE_NOT_LIVEFILES,
          "T5a: non-LiveFiles path refused even if mock DA claims USB");

    MSBDEjectCheckInput spoofedDisk0 = {
        .canonicalMountPath = "/private/var/mobile/Library/LiveFiles/fake/mount",
        .bsdName = "disk0s1s1",
        .skPresent = 0, .daPresent = 1, .daHasInternalKey = 1, .daIsInternal = 0, .daIsRemovable = 1, .daProtocol = "USB"
    };
    CHECK(MSBDEjectEvaluatePolicy(&spoofedDisk0) == MSBD_EJECT_REFUSE_INTERNAL,
          "T5b: disk0/disk1 refused unconditionally");

    // iPadOS 16 SKDisk reports internal=0, external=0, removable=0; DA reports internal=0, protocol=USB
    MSBDEjectCheckInput ios16USB = {
        .canonicalMountPath = "/private/var/mobile/Library/LiveFiles/com.apple.filesystems.userfsd/3FA85F64-5717-4562-B3FC-2C963F66AFA6",
        .bsdName = "disk2s1",
        .skPresent = 1, .skIsInternal = 0, .skIsExternal = 0, .skIsRemovable = 0,
        .daPresent = 1, .daHasInternalKey = 1, .daIsInternal = 0, .daIsRemovable = 1, .daIsEjectable = 1, .daProtocol = "USB"
    };
    CHECK(MSBDEjectEvaluatePolicy(&ios16USB) == MSBD_EJECT_ALLOW,
          "T5c: iPadOS 16 USB drive allowed via DiskArbitration fallback");

    // Unknown internal disk where SK reports 0/0/0 and DA is absent or internal=1 -> REFUSE!
    MSBDEjectCheckInput unknownNoDA = {
        .canonicalMountPath = "/private/var/mobile/Library/LiveFiles/com.apple.filesystems.userfsd/UNKNOWN",
        .bsdName = "disk2s1",
        .skPresent = 1, .skIsInternal = 0, .skIsExternal = 0, .skIsRemovable = 0,
        .daPresent = 0
    };
    CHECK(MSBDEjectEvaluatePolicy(&unknownNoDA) == MSBD_EJECT_REFUSE_INTERNAL,
          "T5d: SK 0/0/0 without positive DA external evidence is refused");

    MSBDEjectCheckInput daSaysInternal = ios16USB;
    daSaysInternal.daIsInternal = 1;
    CHECK(MSBDEjectEvaluatePolicy(&daSaysInternal) == MSBD_EJECT_REFUSE_INTERNAL,
          "T5e: DA internal=1 refuses unconditionally");

    if (gFails == 0) {
        printf("PASS: test-desktopvolumes (%d checks)\n", gChecks);
        return 0;
    }
    printf("FAIL: test-desktopvolumes (%d/%d failed)\n", gFails, gChecks);
    return 1;
}
