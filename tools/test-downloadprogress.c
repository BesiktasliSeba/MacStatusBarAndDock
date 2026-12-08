// test-downloadprogress.c -- C11 unit & state-sequence test suite for the Downloads stack's progress (common/DownloadProgressRule.h).
#include <stdio.h>
#include <stdlib.h>
#include <math.h>
#include "../common/DownloadProgressRule.h"

static int gPass = 0, gFail = 0;

#define CHECK(cond, msg) do { \
    if (cond) { gPass++; } \
    else { fprintf(stderr, "FAIL [%s:%d]: %s\n", __FILE__, __LINE__, (msg)); gFail++; } \
} while (0)

static int approxEq(double a, double b, double eps) {
    return fabs(a - b) <= eps;
}

static void testIdleZeroAtRest(void) {
    MSBDDLWaveState wave = { 12345, 0.75, 1 };
    MSBDDLIconBarState st = MSBDDLComputeIconBar(&wave, NULL, 0, 1);
    CHECK(st.visible == 0, "idle: icon bar hidden");
    CHECK(st.indeterminate == 0, "idle: not indeterminate");
    CHECK(approxEq(st.fraction, 0.0, 1e-9), "idle: fraction 0");
    CHECK(st.activeCount == 0, "idle: activeCount 0");
    CHECK(wave.doneBytes == 0 && approxEq(wave.lastFraction, 0.0, 1e-9) && wave.activeBefore == 0, "idle: wave state reset");

    CHECK(MSBDDLWatchStateIsOn(0) == 1, "watch state 0 (unpublished) defaults to ON");
    CHECK(MSBDDLWatchStateIsOn(1) == 1, "watch state 1 is ON");
    CHECK(MSBDDLWatchStateIsOn(2) == 0, "watch state 2 is OFF");
}

static void testFilenameClassification(void) {
    char disp[256];
    int partial = -1;

    CHECK(MSBDDLClassifyFilename(".", 0, disp, sizeof(disp), &partial) == 0, "dot rejected");
    CHECK(MSBDDLClassifyFilename("..", 0, disp, sizeof(disp), &partial) == 0, "dotdot rejected");
    CHECK(MSBDDLClassifyFilename(".DS_Store", 0, disp, sizeof(disp), &partial) == 0, ".DS_Store rejected");
    CHECK(MSBDDLClassifyFilename(".localized", 0, disp, sizeof(disp), &partial) == 0, ".localized rejected");
    CHECK(MSBDDLClassifyFilename(".com.apple.timemachine.supported", 0, disp, sizeof(disp), &partial) == 0, ".com.apple.* rejected");
    CHECK(MSBDDLClassifyFilename(".Trash", 0, disp, sizeof(disp), &partial) == 0, ".Trash rejected");
    CHECK(MSBDDLClassifyFilename("Thumbs.db", 0, disp, sizeof(disp), &partial) == 0, "Thumbs.db rejected");
    CHECK(MSBDDLClassifyFilename("__MACOSX", 0, disp, sizeof(disp), &partial) == 0, "__MACOSX rejected");
    CHECK(MSBDDLClassifyFilename("draft.txt~", 0, disp, sizeof(disp), &partial) == 0, "backup ~ rejected");
    CHECK(MSBDDLClassifyFilename("notes.swp", 0, disp, sizeof(disp), &partial) == 0, ".swp rejected");
    CHECK(MSBDDLClassifyFilename("db.lock", 0, disp, sizeof(disp), &partial) == 0, ".lock rejected");
    CHECK(MSBDDLClassifyFilename("cookies.sqlite-wal", 0, disp, sizeof(disp), &partial) == 0, "SQLite -wal rejected");
    CHECK(MSBDDLClassifyFilename("cookies.sqlite-shm", 0, disp, sizeof(disp), &partial) == 0, "SQLite -shm rejected");
    CHECK(MSBDDLClassifyFilename("history.db-journal", 0, disp, sizeof(disp), &partial) == 0, "SQLite -journal rejected");
    char atomicTmp[48];
    snprintf(atomicTmp, sizeof(atomicTmp), "prefs.plist.dat.%s12a4", "no" "sync");
    CHECK(MSBDDLClassifyFilename(atomicTmp, 0, disp, sizeof(disp), &partial) == 0, "Foundation atomic temp file rejected");

    // Dormant vs active .icloud placeholder
    CHECK(MSBDDLClassifyFilename(".Presentation.key.icloud", 0, disp, sizeof(disp), &partial) == 0, "dormant .icloud stub rejected");
    CHECK(MSBDDLClassifyFilename(".Presentation.key.icloud", 1, disp, sizeof(disp), &partial) == 1, "active .icloud stub accepted");
    CHECK(partial == 1 && strcmp(disp, "Presentation.key") == 0, "active .icloud stub strips leading dot and .icloud");

    // Partial browser/transfer extensions
    CHECK(MSBDDLClassifyFilename("ubuntu-24.04.iso.crdownload", 0, disp, sizeof(disp), &partial) == 1, ".crdownload accepted");
    CHECK(partial == 1 && strcmp(disp, "ubuntu-24.04.iso") == 0, ".crdownload display name");

    CHECK(MSBDDLClassifyFilename("Archive.TAR.GZ.PART", 0, disp, sizeof(disp), &partial) == 1, ".PART case-insensitive accepted");
    CHECK(partial == 1 && strcmp(disp, "Archive.TAR.GZ") == 0, ".PART stripped preserving case");

    CHECK(MSBDDLClassifyFilename("SafariPkg.dmg.download", 0, disp, sizeof(disp), &partial) == 1, ".download accepted");
    CHECK(partial == 1 && strcmp(disp, "SafariPkg.dmg") == 0, ".download stripped");

    CHECK(MSBDDLClassifyFilename("clip.mp4.opdownload", 0, disp, sizeof(disp), &partial) == 1, ".opdownload accepted");
    CHECK(partial == 1 && strcmp(disp, "clip.mp4") == 0, ".opdownload stripped");

    CHECK(MSBDDLClassifyFilename("stream.bin.partial", 0, disp, sizeof(disp), &partial) == 1, ".partial accepted");
    CHECK(partial == 1 && strcmp(disp, "stream.bin") == 0, ".partial stripped");

    CHECK(MSBDDLClassifyFilename("upload.zip.tmp", 0, disp, sizeof(disp), &partial) == 1, ".tmp accepted");
    CHECK(partial == 1 && strcmp(disp, "upload.zip") == 0, ".tmp stripped");

    // Normal completed file
    CHECK(MSBDDLClassifyFilename("Quarterly Report.pdf", 0, disp, sizeof(disp), &partial) == 1, "normal file accepted");
    CHECK(partial == 0 && strcmp(disp, "Quarterly Report.pdf") == 0, "normal file keeps full name");

    // Small buffer truncation safety
    char tiny[5];
    CHECK(MSBDDLClassifyFilename("abcdefghij.crdownload", 0, tiny, sizeof(tiny), &partial) == 1, "tiny buffer safe");
    CHECK(strcmp(tiny, "abcd") == 0, "tiny buffer NUL-terminated");
}

static void testSingleAndMultiDownloadSequences(void) {
    MSBDDLWaveState wave = { 0, 0.0, 0 };

    // 1. Single indeterminate unknown download (even with large completedBytes, must NOT corrupt determinate sums)
    MSBDDLTaskInput u1 = { MSBDDLSourceUnknown, 0, 1, 500 * 1048576LL, -1, -1.0, MSBDDLHash40("u1") };
    MSBDDLIconBarState s = MSBDDLComputeIconBar(&wave, &u1, 1, 1);
    CHECK(s.visible == 1 && s.indeterminate == 1 && s.activeCount == 1, "single unknown -> indeterminate icon bar");

    MSBDDLComputeIconBar(&wave, NULL, 0, 1);

    // 2. Two simultaneous determinate downloads (A: 100 MB, B: 300 MB) + clamped overshoot check
    MSBDDLTaskInput over = { MSBDDLSourceSafari, 1, 1, 150, 100, -1.0, 1 };
    double of = 0.0;
    CHECK(MSBDDLTaskProgress(over.completedBytes, over.totalBytes, -1.0, &of) == 0 && approxEq(of, 1.0, 1e-9), "completed > total clamped to 1.0");

    MSBDDLTaskInput pair[2] = {
        { MSBDDLSourceSafari, 1, 1, 50 * 1048576LL, 100 * 1048576LL, -1.0, MSBDDLHash40("safari-A") },
        { MSBDDLSourceFinder, 1, 1, 50 * 1048576LL, 300 * 1048576LL, -1.0, MSBDDLHash40("finder-B") },
    };
    s = MSBDDLComputeIconBar(&wave, pair, 2, 1);
    CHECK(s.visible == 1 && s.indeterminate == 0 && approxEq(s.fraction, 0.25, 1e-6), "A(50/100)+B(50/300) = 0.25");

    // A advances to 100/100, B still at 50/300 -> 150/400 = 0.375
    pair[0].completedBytes = 100 * 1048576LL;
    s = MSBDDLComputeIconBar(&wave, pair, 2, 1);
    CHECK(approxEq(s.fraction, 0.375, 1e-6), "A(100/100)+B(50/300) = 0.375");

    // A completes and leaves active list; B is still at 50/300 -> stays 0.375 (no backward jump!)
    MSBDDLWaveNoteTaskEnded(&wave, 100 * 1048576LL, 0);
    s = MSBDDLComputeIconBar(&wave, &pair[1], 1, 1);
    CHECK(s.visible == 1 && !s.indeterminate && approxEq(s.fraction, 0.375, 1e-6), "after A completes, cohort fraction stays 0.375");

    // B advances to 150/300 -> (100+150)/(100+300) = 0.625
    pair[1].completedBytes = 150 * 1048576LL;
    s = MSBDDLComputeIconBar(&wave, &pair[1], 1, 1);
    CHECK(approxEq(s.fraction, 0.625, 1e-6), "B(150/300) in wave -> 0.625");

    // Mixed determinate + 500 MB unknown indeterminate -> unknown excluded from sum, stays 0.625 determinate
    MSBDDLTaskInput mixed[2] = { pair[1], u1 };
    s = MSBDDLComputeIconBar(&wave, mixed, 2, 1);
    CHECK(s.visible == 1 && s.indeterminate == 0 && approxEq(s.fraction, 0.625, 1e-6) && s.activeCount == 2, "mixed det+indet excludes indet bytes from sum");

    // Now B finishes too while unknown u1 is STILL running -> MUST switch to indeterminate (not stuck at 100% determinate!)
    MSBDDLWaveNoteTaskEnded(&wave, 300 * 1048576LL, 0);
    s = MSBDDLComputeIconBar(&wave, &u1, 1, 1);
    CHECK(s.visible == 1 && s.indeterminate == 1 && s.activeCount == 1 && wave.doneBytes == 0, "after last det finishes, remaining unknown switches to indeterminate");

    // All finish -> returns to 0 at rest
    s = MSBDDLComputeIconBar(&wave, NULL, 0, 1);
    CHECK(s.visible == 0 && wave.doneBytes == 0, "wave resets cleanly when all finish");
}

static void testManyDownloadsAndCancelSequences(void) {
    // 1. 4-slot sequence cancel ring word pack/unpack across all supported sources
    const int sources[3] = { MSBDDLSourceSafari, MSBDDLSourceFinder, MSBDDLSourceFiles };
    for (int i = 0; i < 3; i++) {
        uint64_t h = MSBDDLHash40("UUID-1234-ABCD");
        uint16_t seq = (uint16_t)(42 + i);
        uint64_t packed = MSBDDLPackCancelWord(seq, sources[i], h);
        uint16_t outSeq = 0;
        int outSrc = -1;
        uint64_t outH = 0;
        MSBDDLUnpackCancelWord(packed, &outSeq, &outSrc, &outH);
        CHECK(outSeq == seq && outSrc == sources[i] && outH == h, "cancel word pack/unpack preserves seq, source, and 40-bit hash");
    }
    CHECK(MSBDDLHash40("") != 0 && MSBDDLHash40(NULL) != 0, "empty/NULL hash is non-zero");

    // 2. Cancel middle of batch: A(80/100), B(10/100), C(10/100) -> 100/300 = 0.3333
    MSBDDLWaveState wave = { 0, 0.0, 0 };
    MSBDDLTaskInput batch[3] = {
        { MSBDDLSourceSafari, 1, 1, 80, 100, -1.0, 101 },
        { MSBDDLSourceSafari, 1, 1, 10, 100, -1.0, 102 },
        { MSBDDLSourceFiles,  1, 1, 10, 100, -1.0, 103 },
    };
    MSBDDLIconBarState s = MSBDDLComputeIconBar(&wave, batch, 3, 1);
    CHECK(approxEq(s.fraction, 100.0 / 300.0, 1e-6), "3-item batch initial fraction 1/3");

    // User clicks 'x' on A (80/100): cancelled! Remaining B+C have 20/200 = 0.10.
    MSBDDLWaveNoteTaskEnded(&wave, 100, /*wasCancelled=*/1);
    s = MSBDDLComputeIconBar(&wave, &batch[1], 2, /*allowRatchet=*/1);
    CHECK(approxEq(s.fraction, 0.10, 1e-6), "after cancelling A, remaining B+C accurately show 0.10");

    // 3. Stress 32 concurrent downloads (Safari + Finder + Files + Unknown)
    MSBDDLComputeIconBar(&wave, NULL, 0, 1);
    MSBDDLTaskInput many[32];
    for (int i = 0; i < 32; i++) {
        many[i].source = (i % 4);
        many[i].cancellable = (many[i].source != MSBDDLSourceUnknown);
        many[i].chosenSource = (i % 5 != 0);
        many[i].totalBytes = (many[i].source == MSBDDLSourceUnknown) ? -1 : (int64_t)((i + 1) * 1000);
        many[i].completedBytes = (many[i].totalBytes > 0) ? (many[i].totalBytes / 4) : 500;
        many[i].fraction = -1.0;
        many[i].taskHash40 = (uint64_t)(i + 1);
    }
    double prevFrac = 0.0;
    for (int step = 1; step <= 4; step++) {
        for (int i = 0; i < 32; i++) {
            if (many[i].totalBytes > 0) many[i].completedBytes = (many[i].totalBytes * step) / 4;
        }
        s = MSBDDLComputeIconBar(&wave, many, 32, 1);
        CHECK(s.visible == 1 && s.activeCount == 32 && s.fraction >= prevFrac, "32-download stress monotonic advance");
        prevFrac = s.fraction;
    }
    CHECK(approxEq(prevFrac, 1.0, 1e-6), "32-download stress reaches 1.0");
}

static void testVnodeLifecycleAndDeduplication(void) {
    // Pre-existing untouched files at startup (or renamed in place keeping same inode & size!) -> Idle
    CHECK(MSBDDLVnodeEvaluate(1, 5000, 0, 1, 1, 5000, 0, 10.0, 10.1) == MSBDDLVnodeIdle, "baseline/renamed finished file is Idle");
    CHECK(MSBDDLVnodeEvaluate(1, 5000, 1, 1, 0, 5000, 0, 10.0, 10.1) == MSBDDLVnodeIdle, "baseline untouched .part file is Idle");

    // Partial browser file (.crdownload): grows -> pauses 8s -> renames to final file -> CompletedBounce
    CHECK(MSBDDLVnodeEvaluate(0, 0, 1, 1, 0, 1024, 1, 100.0, 108.0) == MSBDDLVnodeActive, "partial active during 8s network pause");
    CHECK(MSBDDLVnodeEvaluate(0, 0, 1, 0, 1, 0, 3, 108.0, 108.2) == MSBDDLVnodeCompletedBounce, "partial renamed to final -> CompletedBounce");

    // Partial browser file unlinked without final target -> AbortedSilent (cancelled in browser!)
    CHECK(MSBDDLVnodeEvaluate(0, 0, 1, 0, 0, 0, 2, 108.0, 108.2) == MSBDDLVnodeAbortedSilent, "partial unlinked without final -> AbortedSilent");

    // Orphaned .crdownload stalled >= 15s -> ExpiredSilent (never stuck!)
    CHECK(MSBDDLVnodeEvaluate(0, 0, 1, 1, 0, 4096, 1, 100.0, 115.1) == MSBDDLVnodeExpiredSilent, "stalled partial >= 15s -> ExpiredSilent");

    // Streaming non-partial file (e.g. curl/scp): grows -> active at +1.2s -> CompletedBounce at +2.1s
    CHECK(MSBDDLVnodeEvaluate(0, 0, 0, 1, 1, 8192, 4, 200.0, 201.2) == MSBDDLVnodeActive, "streaming raw file active at 1.2s quiet");
    CHECK(MSBDDLVnodeEvaluate(0, 0, 0, 1, 1, 8192, 4, 200.0, 202.1) == MSBDDLVnodeCompletedBounce, "streaming raw file settles at 2.1s -> CompletedBounce");

    // Atomic one-shot file drop (growthCount == 0, size > 0): active at +0.1s -> CompletedBounce at +0.60s
    CHECK(MSBDDLVnodeEvaluate(0, 0, 0, 1, 1, 2048, 0, 300.0, 300.10) == MSBDDLVnodeActive, "atomic drop active at 0.10s");
    CHECK(MSBDDLVnodeEvaluate(0, 0, 0, 1, 1, 2048, 0, 300.0, 300.60) == MSBDDLVnodeCompletedBounce, "atomic drop settles at 0.60s -> CompletedBounce");

    // Empty 0-byte file (`touch empty` or failed empty write) -> ExpiredSilent, NEVER bounces!
    CHECK(MSBDDLVnodeEvaluate(0, 0, 0, 1, 1, 0, 0, 300.0, 301.0) == MSBDDLVnodeExpiredSilent, "0-byte empty file expires silently without bounce");

    // Deleted mid-write raw file -> AbortedSilent
    CHECK(MSBDDLVnodeEvaluate(0, 0, 0, 0, 0, 0, 2, 300.0, 300.20) == MSBDDLVnodeAbortedSilent, "deleted raw file -> AbortedSilent");

    // Deduplication: Supported covers Vnode (exact path, Safari cross-folder filename, and stem match)
    CHECK(MSBDDLSupportedCoversVnode("/var/mobile/Downloads", "/var/mobile/Downloads/movie.mp4", "movie.mp4",
                                     "/var/mobile/Downloads", "/var/mobile/Downloads/movie.mp4", "movie.mp4") == 1, "exact path covered");
    CHECK(MSBDDLSupportedCoversVnode("", "", "Archive.zip",
                                     "/var/mobile/Downloads", "/var/mobile/Downloads/Archive.zip.download", "archive.zip") == 1, "Safari cross-folder filename covered");
    CHECK(MSBDDLSupportedCoversVnode("", "", "Report.pdf",
                                     "/var/mobile/Downloads", "/var/mobile/Downloads/.Report.pdf.icloud", "Report.pdf") == 1, "Safari placeholder stem covered");
    CHECK(MSBDDLSupportedCoversVnode("/var/mobile/Downloads", "/var/mobile/Downloads/a.zip", "a.zip",
                                     "/var/mobile/Downloads", "/var/mobile/Downloads/b.zip", "b.zip") == 0, "different filename not covered");
    CHECK(MSBDDLSupportedCoversVnode("", "", "test-10m-safari.bin",
                                     "/var/mobile/Downloads", "/var/mobile/Downloads/test-10m-safari.bin.download", "test-10m-safari.bin.download") == 1,
          "Safari row covers unstripped .download NSProgress display name without duplicate Files row");
    CHECK(MSBDDLSupportedCoversVnode("", "", "Archive.tar.gz",
                                     "/var/mobile/Downloads", "/var/mobile/Downloads/Archive.tar.gz.crdownload", "Archive.tar.gz.crdownload") == 1,
          "Safari row covers double-extension .crdownload display name");
    CHECK(MSBDDLSupportedCoversVnode("", "", "test-10m-safari.bin",
                                     "/var/mobile/Downloads", "/var/mobile/Downloads/other-10m-safari.bin.download", "other-10m-safari.bin.download") == 0,
          "distinct concurrent .download file is not falsely covered");

    // Safari active -> idle completion detection (WKDownloadDelegate / iPadOS 18.5 idle transition)
    CHECK(MSBDDLSafariIdleCompleted(1, 0, 1, 0, 10485760, 10485760, 1.0) == 1, "active Safari download reaching idle at 100% triggers completion");
    CHECK(MSBDDLSafariIdleCompleted(1, 0, 1, 0, 10485760, 10485760, 0.85) == 1, "active Safari download reaching idle with full bytesLoaded >= bytesExpected triggers completion even if progress lagged");
    CHECK(MSBDDLSafariIdleCompleted(1, 0, 1, 0, 10480000, 10485760, 1.0) == 1, "active Safari download reaching idle with progress 1.0 triggers completion");
    CHECK(MSBDDLSafariIdleCompleted(1, 0, 1, 0, 524288, -1, -1.0) == 1, "active chunked Safari download reaching idle with bytes > 0 triggers completion");
    CHECK(MSBDDLSafariIdleCompleted(1, 0, 0, 1, 4096, 4096, 1.0) == 1, "active Safari download with completedFileURL populated triggers completion");
    CHECK(MSBDDLSafariIdleCompleted(1, 1, 1, 0, 10485760, 10485760, 1.0) == 0, "cancelled/failed Safari download never triggers completion");
    CHECK(MSBDDLSafariIdleCompleted(0, 0, 1, 0, 10485760, 10485760, 1.0) == 0, "historical idle download never seen active does not re-bounce");
    CHECK(MSBDDLSafariIdleCompleted(1, 0, 0, 0, 524288, 10485760, 0.05) == 0, "mid-flight active download stays active");

    // Cancelled Safari 0-byte .download placeholder cleanup guard
    CHECK(MSBDDLMayUnlinkCancelledPlaceholder(1, 0, 0, "Archive.zip.download") == 1, "new 0-byte regular .download placeholder may be unlinked on cancel");
    CHECK(MSBDDLMayUnlinkCancelledPlaceholder(0, 0, 0, "Archive.zip.download") == 0, "non-regular file (directory/symlink) is never unlinked");
    CHECK(MSBDDLMayUnlinkCancelledPlaceholder(1, 128, 0, "Archive.zip.download") == 0, "non-empty file is never unlinked by placeholder cleanup");
    CHECK(MSBDDLMayUnlinkCancelledPlaceholder(1, 0, 1, "Archive.zip.download") == 0, "file present at folder baseline is never unlinked");
    CHECK(MSBDDLMayUnlinkCancelledPlaceholder(1, 0, 0, "Archive.zip") == 0, "final non-.download file is never unlinked");
    CHECK(MSBDDLMayUnlinkCancelledPlaceholder(1, 0, 0, ".download") == 0, "bare .download dotfile without stem is never unlinked");
}

static void testCoexistenceBounceAndGeometry(void) {
    double lastBounce = 0.0;
    CHECK(MSBDDLShouldBounceNow(&lastBounce, 10.0, /*reduceMotion=*/1, 0, 1, 0) == 0, "Reduce Motion suppresses bounce");
    CHECK(MSBDDLShouldBounceNow(&lastBounce, 10.0, 0, /*editing=*/1, 1, 0) == 0, "Edit Home Screen suppresses bounce");
    CHECK(MSBDDLShouldBounceNow(&lastBounce, 10.0, 0, 0, /*visible=*/0, 0) == 0, "Hidden Dock suppresses bounce");
    CHECK(MSBDDLShouldBounceNow(&lastBounce, 10.0, 0, 0, 1, /*panelOpen=*/1) == 0, "Open Downloads panel on same Dock suppresses collision bounce");
    CHECK(MSBDDLShouldBounceNow(&lastBounce, 10.0, 0, 0, 1, 0) == 1, "Visible normal completion bounces");
    CHECK(MSBDDLShouldBounceNow(&lastBounce, 10.3, 0, 0, 1, 0) == 0, "Rapid second completion within 0.58s coalesced");
    CHECK(MSBDDLShouldBounceNow(&lastBounce, 10.65, 0, 0, 1, 0) == 1, "Completion after cooldown bounces again");

    for (int sz = 36; sz <= 80; sz += 12) {
        MSBDDLPillRect r = MSBDDLIconPillLayout((double)sz, (double)sz);
        double circleBottom = sz * (0.537 + 0.298 * 0.5);
        CHECK(r.width > 0 && r.height >= 4.0 && r.height <= 7.5, "pill dimensions valid");
        CHECK(r.y > circleBottom, "pill sits cleanly below folder central arrow circle");
        CHECK(r.x >= sz * 0.10 && (r.x + r.width) <= sz * 0.90, "pill stays inside continuous squircle corners");
        CHECK(MSBDDLIconPillFillWidth(r.width, r.height, 0.0) == 0.0, "0% fill width is 0");
        CHECK(MSBDDLIconPillFillWidth(r.width, r.height, 0.02) >= r.height, "small positive fraction has round-cap min width");
        CHECK(approxEq(MSBDDLIconPillFillWidth(r.width, r.height, 1.0), r.width, 1e-6), "100% fill matches track width");
    }

    // Cancel-unlink suppression window for completed items list
    CHECK(MSBDDLShouldHideFromCompleted(1, -1.0) == 1, "active path hidden from completed list");
    CHECK(MSBDDLShouldHideFromCompleted(0, 0.05) == 1, "just-cancelled path hidden while publisher unlinks");
    CHECK(MSBDDLShouldHideFromCompleted(0, 5.5) == 0, "expired cancel suppression allows future download with same name");
    CHECK(MSBDDLShouldHideFromCompleted(0, -1.0) == 0, "normal completed file shown");
}

int main(void) {
    testIdleZeroAtRest();
    testFilenameClassification();
    testSingleAndMultiDownloadSequences();
    testManyDownloadsAndCancelSequences();
    testVnodeLifecycleAndDeduplication();
    testCoexistenceBounceAndGeometry();

    if (gFail == 0) {
        printf("test-downloadprogress.c: %d/%d checks passed\n", gPass, gPass);
        return 0;
    }
    fprintf(stderr, "test-downloadprogress.c: %d FAILED (%d passed)\n", gFail, gPass);
    return 1;
}
