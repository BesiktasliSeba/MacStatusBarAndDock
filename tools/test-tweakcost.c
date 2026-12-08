// test-tweakcost.c -- Mac test of common/TweakCostRule.h (1.8.9.7 Advanced Diagnostics, Tweak Resource Breakdown): which images are ours (fixture
// paths: our libraries, the two loaders, our Settings bundles, look-alikes, the shared cache, the real Dopamine folder), the overlap share that
// keeps a part at or under its mapped segments, the rows shown, the rates and the walk's pace. Run by test-tweakcost.sh.
#include <stdio.h>
#include <string.h>
#include "../common/TweakCostWalk.h"   // (with TweakCostRule.h)
static int fails = 0, checks = 0;
static void Int(const char *what, long long got, long long want) { checks++; if (got == want) printf("PASS  %s\n", what); else { fails++; printf("FAIL  %s (got %lld, want %lld)\n", what, got, want); } }
static void Str(const char *what, const char *got, const char *want) { checks++; if (!strcmp(got, want)) printf("PASS  %s\n", what); else { fails++; printf("FAIL  %s (got \"%s\", want \"%s\")\n", what, got, want); } }
static void Dbl(const char *what, double got, double want) { checks++; if (got > want - 1e-9 && got < want + 1e-9) printf("PASS  %s\n", what); else { fails++; printf("FAIL  %s (got %g, want %g)\n", what, got, want); } }
int main(void) {
    char n[64];
    Int("our core library under /var/jb is ours (a library)", MSBDTCPartOf("/var/jb/usr/lib/MacStatusBarAndDock/MacStatusBarCore.dylib", n, sizeof n), kMSBDTCLibrary);
    Str("  ... its part name is the file's name without .dylib", n, "MacStatusBarCore");
    Int("a Control Center bundle deeper in our folder is ours", MSBDTCPartOf("/var/jb/usr/lib/MacStatusBarAndDock/ControlCenterMac/MacSound.bundle/MacSound", n, sizeof n), kMSBDTCLibrary);
    Str("  ... named by its executable", n, "MacSound");
    Int("the real Dopamine folder (/private/preboot/<UUID>/<jb>/procursus) counts as /var/jb", MSBDTCPartOf("/private/preboot/1A2B3C/dopamine-Xy12/procursus/usr/lib/MacStatusBarAndDock/MacPointer.dylib", n, sizeof n), kMSBDTCLibrary);
    Str("  ... same name", n, "MacPointer");
    Int("/private/var/jb counts as /var/jb", MSBDTCPartOf("/private/var/jb/usr/lib/MacStatusBarAndDock/MixAudio.dylib", n, sizeof n), kMSBDTCLibrary);
    Int("the MacStatusBar loader", MSBDTCPartOf("/var/jb/Library/MobileSubstrate/DynamicLibraries/MacStatusBar.dylib", n, sizeof n), kMSBDTCLoader);
    Str("  ... named MacStatusBar", n, "MacStatusBar");
    Int("the MacDock loader", MSBDTCPartOf("/var/jb/Library/MobileSubstrate/DynamicLibraries/MacDock.dylib", n, sizeof n), kMSBDTCLoader);
    Int("our Settings bundle", MSBDTCPartOf("/var/jb/Library/PreferenceBundles/MacStatusBarPrefs.bundle/MacStatusBarPrefs", n, sizeof n), kMSBDTCSettings);
    Str("  ... named MacStatusBarPrefs", n, "MacStatusBarPrefs");
    Int("the Dock Magnification Settings bundle", MSBDTCPartOf("/var/jb/Library/PreferenceBundles/DockMagnificationPrefs.bundle/DockMagnificationPrefs", n, sizeof n), kMSBDTCSettings);
    Int("look-alike folder (MacStatusBarAndDockExtra) is not ours", MSBDTCPartOf("/var/jb/usr/lib/MacStatusBarAndDockExtra/X.dylib", n, sizeof n), kMSBDTCNotOurs);
    Str("  ... and leaves no name", n, "");
    Int("look-alike loader name (MacStatusBarPlus.dylib) is not ours", MSBDTCPartOf("/var/jb/Library/MobileSubstrate/DynamicLibraries/MacStatusBarPlus.dylib", n, sizeof n), kMSBDTCNotOurs);
    Int("another tweak's loader is not ours", MSBDTCPartOf("/var/jb/Library/MobileSubstrate/DynamicLibraries/Other.dylib", n, sizeof n), kMSBDTCNotOurs);
    Int("another Settings bundle is not ours", MSBDTCPartOf("/var/jb/Library/PreferenceBundles/OtherPrefs.bundle/OtherPrefs", n, sizeof n), kMSBDTCNotOurs);
    Int("the folder itself with nothing after it is not a part", MSBDTCPartOf("/var/jb/usr/lib/MacStatusBarAndDock/", n, sizeof n), kMSBDTCNotOurs);
    Int("our folder's name outside the jailbreak root is not ours", MSBDTCPartOf("/usr/lib/MacStatusBarAndDock/MacStatusBarCore.dylib", n, sizeof n), kMSBDTCNotOurs);
    Int("a path with .. is never ours", MSBDTCPartOf("/var/jb/usr/lib/MacStatusBarAndDock/../evil.dylib", n, sizeof n), kMSBDTCNotOurs);
    Int("the shared cache (UIKit) is not ours", MSBDTCPartOf("/System/Library/Frameworks/UIKit.framework/UIKit", n, sizeof n), kMSBDTCNotOurs);
    Int("a /private/preboot path with no procursus folder is not ours", MSBDTCPartOf("/private/preboot/1A2B/usr/lib/MacStatusBarAndDock/X.dylib", n, sizeof n), kMSBDTCNotOurs);
    Int("no path", MSBDTCPartOf(NULL, n, sizeof n), kMSBDTCNotOurs);
    char small[4];
    Int("a short name buffer: still classified", MSBDTCPartOf("/var/jb/usr/lib/MacStatusBarAndDock/MacStatusBarCore.dylib", small, sizeof small), kMSBDTCLibrary);
    Str("  ... the name cut and terminated", small, "Mac");
    // overlap shares
    Int("a region exactly the segment: all its resident bytes", (long long)MSBDTCOverlapResident(0x1000, 0x4000, 0x3000, 0x1000, 0x4000), 0x3000);
    Int("a region twice the segment, half overlapping: half its resident", (long long)MSBDTCOverlapResident(0x0, 0x8000, 0x4000, 0x4000, 0x4000), 0x2000);
    Int("no overlap: nothing", (long long)MSBDTCOverlapResident(0x0, 0x1000, 0x1000, 0x2000, 0x1000), 0);
    Int("resident claimed above the region's size is capped: never more than the overlap", (long long)MSBDTCOverlapResident(0x0, 0x4000, 0x9000, 0x0, 0x2000), 0x2000);
    Int("an empty region or segment: nothing", (long long)MSBDTCOverlapResident(0x0, 0, 0x1000, 0x0, 0x1000) + (long long)MSBDTCOverlapResident(0x0, 0x1000, 0x1000, 0x0, 0), 0);
    {   // the A2 upper bound: over many random regions, a segment's sum never exceeds its size
        unsigned long long seed = 12345; int over = 0;
        for (int k = 0; k < 2000; k++) {
            uint64_t seg = 0x100000, segSize = 0x40000, sum = 0, a = 0xF0000;
            while (a < 0x150000) {
                seed = seed * 6364136223846793005ULL + 1; uint64_t sz = 0x1000 * (1 + (seed >> 33) % 32); uint64_t res = sz * ((seed >> 20) % 3) / 2;
                sum += MSBDTCOverlapResident(a, sz, res, seg, segSize); a += sz;
            }
            if (sum > segSize) over++;
        }
        Int("2000 random region layouts: a segment's resident sum never exceeds its mapped size", over, 0);
    }
    // rows
    {
        uint64_t b[8] = { 10, 500, 30, 200, 1, 70, 5, 2 }; char nm[8][64] = { "a", "b", "c", "d", "e", "f", "g", "h" }; uint64_t other = 99;
        int rows = MSBDTCRows(b, nm, 8, 5, &other);
        Int("8 parts, 5 rows: 5 named rows", rows, 5);
        Str("  ... biggest first", nm[0], "b");
        Int("  ... biggest bytes first", (long long)b[0], 500);
        Str("  ... fifth is the fifth biggest", nm[4], "a");
        Int("  ... the other three summed (5 + 2 + 1)", (long long)other, 8);
    }
    {
        uint64_t b[6] = { 1, 2, 3, 4, 5, 6 }; char nm[6][64] = { "a", "b", "c", "d", "e", "f" }; uint64_t other = 99;
        Int("6 parts, 5 rows: only one would be left over -> all 6 by name", MSBDTCRows(b, nm, 6, 5, &other), 6);
        Int("  ... no Other Parts row", (long long)other, 0);
    }
    { uint64_t other = 7; Int("no parts: no rows", MSBDTCRows(NULL, NULL, 0, 5, &other), 0); Int("  ... and no other", (long long)other, 0); }
    // sizes as the page writes them
    { char b[32]; MSBDTCFormatBytes(65536, b, sizeof b); Str("64 KB under 0.1 MB", b, "64 KB"); }
    { char b[32]; MSBDTCFormatBytes(943718, b, sizeof b); Str("0.9 MB", b, "0.9 MB"); }
    { char b[32]; MSBDTCFormatBytes(19503513, b, sizeof b); Str("18.6 MB", b, "18.6 MB"); }
    { char b[32]; MSBDTCFormatBytes(403701760, b, sizeof b); Str("385 MB", b, "385 MB"); }
    { char b[32]; MSBDTCFormatBytes(1288490188, b, sizeof b); Str("1.2 GB", b, "1.2 GB"); }
    { char b[32]; MSBDTCFormatBytes(0, b, sizeof b); Str("nothing -> 0 KB", b, "0 KB"); }
    // rates and pace
    Dbl("wakeups: 300 more over 2 s -> 150 per second", MSBDTCRatePerSec(1000, 1300, 2000000000ULL), 150.0);
    Dbl("wakeups: the counter went back (a new process) -> no rate", MSBDTCRatePerSec(1300, 1000, 2000000000ULL), -1.0);
    Dbl("wakeups: no time passed -> no rate", MSBDTCRatePerSec(1, 2, 0), -1.0);
    Dbl("a 12 ms walk: every 2 s", MSBDTCNextInterval(12.0), 2.0);
    Dbl("exactly at the 20 ms budget: every 2 s", MSBDTCNextInterval(20.0), 2.0);
    Dbl("a 25 ms walk: every 5 s", MSBDTCNextInterval(25.0), 5.0);
    {   // the walk itself, in this Mac process: none of its images is ours, and it returns at once
        MSBDTCPart parts[8]; Int("the walk over this Mac process's own images finds none of ours", MSBDTCWalkSelf(parts, 8), 0);
    }
    printf("%s: %d/%d\n", fails ? "test-tweakcost FAILED" : "test-tweakcost: all pass", checks - fails, checks);
    return fails ? 1 : 0;
}
