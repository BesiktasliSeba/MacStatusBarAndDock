// DownloadProgressRule.h -- pure-C rules (1.8.9.3): download progress on the Dock's Downloads stack, active/temporary stack rows, 4-slot cancel ring,
// wave-cohort aggregate progress, inode-aware vnode file-growth & partial-extension tracking, and deduplication across Safari, Finder, Files, and unknown writers.
// Shared by dock/Downloads.m, dock/DownloadProgress.h, statusbar/Finder.h, appbridge/DownloadBridge.m, and tools/test-downloadprogress.sh (zero Objective-C).
#ifndef MSBD_DOWNLOAD_PROGRESS_RULE_H
#define MSBD_DOWNLOAD_PROGRESS_RULE_H

#include <stdint.h>
#include <stddef.h>
#include <stdbool.h>
#include <string.h>

#define MSBD_DL_PROGRESS_NOTIFY "com.besiktasliseba.dockmagnification.dlprogress"
#define MSBD_DL_CANCEL_NOTIFY   "com.besiktasliseba.dockmagnification.dlcancel"
#define MSBD_DL_CANCEL_SLOT_FMT "com.besiktasliseba.dockmagnification.dlcancel.%d"
#define MSBD_DL_CANCEL_SLOTS    4
#define MSBD_DL_WATCH_NOTIFY    "com.besiktasliseba.dockmagnification.dlwatch"
#define MSBD_DL_PLIST_REL       "tmp/msbd-downloads.plist"

#define MSBD_DL_MAX_TASKS            64
#define MSBD_DL_ATOMIC_SETTLE_SEC    0.55   // one-shot atomic file drop (size > 0, 0 subsequent growths) settles to bounce
#define MSBD_DL_RAW_SETTLE_SEC       2.00   // streaming non-partial file settles after 2.0 s of unchanged st_size > 0
#define MSBD_DL_PARTIAL_STALL_SEC   15.00   // orphaned .crdownload/.part/.download/.partial expires silently after 15 s without growth
#define MSBD_DL_REPORTER_STALE_SEC  15.00   // stale plist reporter entry without heartbeat expires silently
#define MSBD_DL_BOUNCE_COOLDOWN_SEC  0.58   // minimum interval between stack completion bounces
#define MSBD_DL_DEDUP_BOUNCE_SEC     3.00   // suppresses second vnode bounce after a supported task already bounced for the same stem

typedef enum {
    MSBDDLSourceUnknown = 0,   // vnode folder watch: temporary row while downloading, no cancel x, disappears when done
    MSBDDLSourceSafari  = 1,   // Safari (_SFDownload): full row with progress bar + cancel x
    MSBDDLSourceFinder  = 2,   // our Finder copy / cross-vol move / iCloud download: full row with progress bar + cancel x
    MSBDDLSourceFiles   = 3,   // Files / NSProgress subscriber: full row with progress bar + cancel x (when cancellable)
} MSBDDLSourceKind;

typedef enum {
    MSBDDLVnodeIdle            = 0,
    MSBDDLVnodeActive          = 1,
    MSBDDLVnodeCompletedBounce = 2,
    MSBDDLVnodeAbortedSilent   = 3,
    MSBDDLVnodeExpiredSilent   = 4,
} MSBDDLVnodeVerdict;

typedef struct {
    int source;                 // MSBDDLSourceKind
    int cancellable;            // 1 if row shows macOS cancel 'x' button, 0 for unknown/non-cancellable temporary row
    int chosenSource;           // 1 if target folder is in user's DMSources(), 0 if unpicked source (temporary row only)
    int64_t completedBytes;     // >= 0
    int64_t totalBytes;         // > 0 determinate; <= 0 indeterminate
    double fraction;            // explicit [0..1] when provided, or < 0 to derive from completedBytes/totalBytes
    uint64_t taskHash40;        // non-zero 40-bit ID within source
} MSBDDLTaskInput;

typedef struct {
    int64_t doneBytes;          // bytes of determinate tasks completed earlier in the same continuous active wave
    double lastFraction;        // monotonic ratchet within continuous non-cancelled wave
    int activeBefore;           // whether wave was active on previous step
} MSBDDLWaveState;

typedef struct {
    int visible;                // 1 if Dock icon progress pill should show, 0 at rest
    int indeterminate;          // 1 if indeterminate animation, 0 if determinate fraction [0..1]
    double fraction;            // [0.0 .. 1.0] when visible && !indeterminate
    int activeCount;            // total active downloads across all sources
} MSBDDLIconBarState;

// Show Downloads in Dock published state for app-side bridges: 0 (never published yet) or 1 = on; 2 = off.
static inline int MSBDDLWatchStateIsOn(uint64_t state) {
    return state != 2ULL;
}

// ASCII case-insensitive helpers (locale-independent, safe in plain C).
static inline char MSBDDLLower(char c) {
    return (c >= 'A' && c <= 'Z') ? (char)(c + ('a' - 'A')) : c;
}

static inline int MSBDDLStrCaseEq(const char *a, const char *b) {
    if (!a || !b) return 0;
    while (*a && *b) {
        if (MSBDDLLower(*a) != MSBDDLLower(*b)) return 0;
        a++; b++;
    }
    return *a == '\0' && *b == '\0';
}

static inline int MSBDDLHasSuffixCase(const char *s, size_t len, const char *suf) {
    size_t sl = suf ? strlen(suf) : 0;
    if (!s || sl == 0 || len < sl) return 0;
    for (size_t i = 0; i < sl; i++) {
        if (MSBDDLLower(s[len - sl + i]) != MSBDDLLower(suf[i])) return 0;
    }
    return 1;
}

static inline int MSBDDLContainsCase(const char *s, const char *sub) {
    if (!s || !sub || !sub[0]) return 0;
    size_t nl = strlen(sub);
    for (const char *p = s; *p; p++) {
        size_t i = 0;
        while (i < nl && p[i] && MSBDDLLower(p[i]) == MSBDDLLower(sub[i])) i++;
        if (i == nl) return 1;
    }
    return 0;
}

// Non-zero 40-bit FNV-1a hash of a task identifier string.
// Packed into 64-bit cancel ring words as: [63..48: 16-bit monotonic seq (non-zero)] [47..40: 8-bit source] [39..0: 40-bit hash].
static inline uint64_t MSBDDLHash40(const char *s) {
    uint64_t h = 14695981039346656037ULL;
    if (s) {
        while (*s) {
            h ^= (uint8_t)(*s++);
            h *= 1099511628211ULL;
        }
    }
    h &= 0x000000FFFFFFFFFFULL;
    return h ? h : 1ULL;
}

static inline uint64_t MSBDDLPackCancelWord(uint16_t seq, int source, uint64_t hash40) {
    uint64_t sq = (uint64_t)(seq ? seq : 1u);
    uint64_t sr = (uint64_t)(source & 0xFF);
    uint64_t id = (hash40 & 0x000000FFFFFFFFFFULL);
    if (!id) id = 1ULL;
    return (sq << 48) | (sr << 40) | id;
}

static inline void MSBDDLUnpackCancelWord(uint64_t word, uint16_t *seqOut, int *sourceOut, uint64_t *hash40Out) {
    if (seqOut) *seqOut = (uint16_t)((word >> 48) & 0xFFFFULL);
    if (sourceOut) *sourceOut = (int)((word >> 40) & 0xFFULL);
    if (hash40Out) *hash40Out = word & 0x000000FFFFFFFFFFULL;
}

// Classifies a directory entry name in a Downloads folder:
//  - Returns 0 for metadata / system dotfiles / SQLite WAL-SHM journals / atomic-save scratch files / dormant .icloud stubs.
//  - Returns 1 for real or partial download files, writing the clean user-facing displayName (stripping .crdownload/.part/.download/.partial/.tmp/.opdownload)
//    and setting *isPartialOut (1 for partial download extensions, 0 for normal filenames).
static inline int MSBDDLClassifyFilename(const char *rawName, int allowICloudStub, char *displayOut, size_t displayCap, int *isPartialOut) {
    if (isPartialOut) *isPartialOut = 0;
    if (displayOut && displayCap) displayOut[0] = '\0';
    if (!rawName || !rawName[0]) return 0;
    if (strcmp(rawName, ".") == 0 || strcmp(rawName, "..") == 0) return 0;

    size_t len = strlen(rawName);
    // Ubiquitous iCloud placeholder: ".<realname>.icloud"
    if (rawName[0] == '.' && MSBDDLHasSuffixCase(rawName, len, ".icloud") && len > 8) {
        if (!allowICloudStub) return 0;
        size_t innerLen = len - 1 - 7;
        if (innerLen == 0) return 0;
        if (isPartialOut) *isPartialOut = 1;
        if (displayOut && displayCap > 0) {
            size_t cp = innerLen < displayCap - 1 ? innerLen : displayCap - 1;
            memcpy(displayOut, rawName + 1, cp);
            displayOut[cp] = '\0';
        }
        return 1;
    }

    // Ignore hidden dotfiles (.DS_Store, .localized, .Trash*, .com.apple.*, .sb-*, etc.)
    if (rawName[0] == '.') return 0;
    if (MSBDDLStrCaseEq(rawName, "Thumbs.db") || MSBDDLStrCaseEq(rawName, "desktop.ini") || strcmp(rawName, "__MACOSX") == 0) return 0;
    // Ignore SQLite journal/WAL files and Foundation atomic-write temporary files
    static const char kFoundationDatTemp[] = { '.', 'd', 'a', 't', '.', 'n', 'o', 's', 'y', 'n', 'c', 0 };
    if (rawName[len - 1] == '~' ||
        MSBDDLHasSuffixCase(rawName, len, ".swp") ||
        MSBDDLHasSuffixCase(rawName, len, ".lock") ||
        MSBDDLHasSuffixCase(rawName, len, "-wal") ||
        MSBDDLHasSuffixCase(rawName, len, "-shm") ||
        MSBDDLHasSuffixCase(rawName, len, "-journal") ||
        MSBDDLContainsCase(rawName, kFoundationDatTemp)) {
        return 0;
    }

    static const char *const kPartialExts[] = {
        ".crdownload",
        ".opdownload",
        ".download",
        ".partial",
        ".part",
        ".tmp",
    };
    size_t baseLen = len;
    int partial = 0;
    for (size_t i = 0; i < sizeof(kPartialExts) / sizeof(kPartialExts[0]); i++) {
        size_t el = strlen(kPartialExts[i]);
        if (len > el && MSBDDLHasSuffixCase(rawName, len, kPartialExts[i])) {
            baseLen = len - el;
            partial = 1;
            break;
        }
    }
    if (isPartialOut) *isPartialOut = partial;
    if (displayOut && displayCap > 0) {
        size_t cp = baseLen < displayCap - 1 ? baseLen : displayCap - 1;
        memcpy(displayOut, rawName, cp);
        displayOut[cp] = '\0';
    }
    return 1;
}

// Normalizes a single task's determinate/indeterminate fraction:
//  - Indeterminate when totalBytes <= 0 and explicitFraction < 0.
//  - Otherwise clamped to [0.0, 1.0] (clamping completedBytes <= totalBytes).
static inline int MSBDDLTaskProgress(int64_t completedBytes, int64_t totalBytes, double explicitFraction, double *fractionOut) {
    if (totalBytes > 0) {
        int64_t clamped = completedBytes < 0 ? 0 : (completedBytes > totalBytes ? totalBytes : completedBytes);
        double f = (double)clamped / (double)totalBytes;
        if (fractionOut) *fractionOut = f;
        return 0;   // determinate
    }
    if (explicitFraction >= 0.0 && explicitFraction <= 1.0) {
        if (fractionOut) *fractionOut = explicitFraction;
        return 0;   // determinate
    }
    if (fractionOut) *fractionOut = 0.0;
    return 1;       // indeterminate
}

// Strips file extension for stem comparison (e.g. "Archive (1).zip" / "Archive.zip").
static inline size_t MSBDDLStemLength(const char *name) {
    if (!name) return 0;
    size_t len = strlen(name);
    for (size_t i = len; i > 1; i--) {
        if (name[i - 1] == '.') return i - 1;
    }
    return len;
}
#ifdef __OBJC__
// The same as words, in small letters: the name without its last ending; a name without one, or that only starts with a dot, whole. nil for an empty name or none.
// (1.9.5.3: the count of bytes above was used as a place in the NSString, which counts otherwise: a finished download or copy with a Chinese, Russian or accented
//  name, or an emoji in it, ended SpringBoard. Every place that compares stems as NSString asks here)
static inline NSString *MSBDDLStemOf(NSString *name) {
    if (![name isKindOfClass:[NSString class]] || !name.length) return nil;
    NSUInteger dot = [name rangeOfString:@"." options:NSBackwardsSearch | NSLiteralSearch].location;
    return (dot != NSNotFound && dot > 0 ? [name substringToIndex:dot] : name).lowercaseString;
}
#endif

// Deduplicates a vnode-watched entry against an active supported task (Safari, Finder, Files):
// Returns 1 if the supported task covers this filesystem entry so no duplicate temporary row or double bounce occurs.
// Partial suffixes (.download, .crdownload, .part, .partial, .tmp, leading-dot .icloud) are stripped on both sides first
// so Safari's "<name>" row covers an NSProgress or vnode entry named "<name>.download".
static inline int MSBDDLSupportedCoversVnode(const char *supFolder, const char *supDestPath, const char *supDisplayName,
                                             const char *vnodeFolder, const char *vnodePath, const char *vnodeDisplayName) {
    if (supDestPath && supDestPath[0] && vnodePath && vnodePath[0] && strcmp(supDestPath, vnodePath) == 0) {
        return 1;
    }
    // Safari downloads stream inside Safari's container before import into Downloads (so supFolder may be empty or Safari's container).
    int folderMatch = (!supFolder || !supFolder[0]) || (vnodeFolder && strcmp(supFolder, vnodeFolder) == 0);
    if (folderMatch && supDisplayName && supDisplayName[0] && vnodeDisplayName && vnodeDisplayName[0]) {
        char supBuf[256], vnodeBuf[256];
        const char *sName = supDisplayName;
        const char *vName = vnodeDisplayName;
        if (MSBDDLClassifyFilename(supDisplayName, /*allowICloudStub=*/1, supBuf, sizeof(supBuf), NULL) && supBuf[0]) {
            sName = supBuf;
        }
        if (MSBDDLClassifyFilename(vnodeDisplayName, /*allowICloudStub=*/1, vnodeBuf, sizeof(vnodeBuf), NULL) && vnodeBuf[0]) {
            vName = vnodeBuf;
        }
        if (MSBDDLStrCaseEq(sName, vName)) return 1;
        size_t sLen = MSBDDLStemLength(sName);
        size_t vLen = MSBDDLStemLength(vName);
        if (sLen > 0 && sLen == vLen) {
            int eq = 1;
            for (size_t i = 0; i < sLen; i++) {
                if (MSBDDLLower(sName[i]) != MSBDDLLower(vName[i])) { eq = 0; break; }
            }
            if (eq) return 1;
        }
    }
    return 0;
}

// Detects when an active Safari _SFDownload transitions to finished even on iPadOS versions where _SFDownload uses
// WKDownloadDelegate (-downloadDidFinish:) or transitions to isIdle before _downloadDidFinish: runs.
static inline int MSBDDLSafariIdleCompleted(int wasActive, int wasCancelledOrFailed, int isIdleNow, int hasCompletedPath,
                                            int64_t bytesLoaded, int64_t bytesExpected, double progress) {
    if (!wasActive || wasCancelledOrFailed) return 0;
    if (hasCompletedPath) return 1;
    if (!isIdleNow) return 0;
    if (bytesExpected > 0 && bytesLoaded >= bytesExpected) return 1;
    if (progress >= 0.999) return 1;
    if (bytesExpected <= 0 && bytesLoaded > 0) return 1;
    return 0;
}

// Guard for unlinking Safari's leftover 0-byte "<name>.download" placeholder after user cancellation:
// allows unlink ONLY for a newly-created (not present at baseline), regular, 0-byte file ending in ".download".
static inline int MSBDDLMayUnlinkCancelledPlaceholder(int isRegularFile, int64_t fileSize, int existedAtBaseline, const char *filename) {
    if (!isRegularFile || fileSize != 0 || existedAtBaseline || !filename) return 0;
    size_t len = strlen(filename);
    if (len <= 9) return 0;   // must have a non-empty stem before ".download"
    return MSBDDLHasSuffixCase(filename, len, ".download");
}

// Evaluates an inode-tracked vnode file's state at time `now`:
//  - existedAtBaseline: 1 if (st_dev, st_ino) already existed when folder watch started, 0 if newly created afterwards
//  - baselineSize: st_size at baseline (so renaming an existing finished file keeps same inode & size -> Idle, NEVER false-bouncing!)
//  - isPartial: 1 if filename has .crdownload/.part/.download/.partial/.tmp
//  - onDiskNow: 1 if raw path still exists on disk
//  - finalTargetExistsNow: for partial files, 1 if the stripped target filename now exists on disk with size > 0
//  - currentSize: current st_size (0 if !onDiskNow)
//  - growthCount: number of times st_size increased after initial discovery
//  - lastGrowthTime: monotonic timestamp of most recent size increase (or discovery time if growthCount == 0)
//  - now: current monotonic timestamp
static inline MSBDDLVnodeVerdict MSBDDLVnodeEvaluate(int existedAtBaseline, int64_t baselineSize, int isPartial,
                                                     int onDiskNow, int finalTargetExistsNow, int64_t currentSize,
                                                     int growthCount, double lastGrowthTime, double now) {
    double idleFor = now >= lastGrowthTime ? (now - lastGrowthTime) : 0.0;
    if (isPartial) {
        if (!onDiskNow) {
            return finalTargetExistsNow ? MSBDDLVnodeCompletedBounce : MSBDDLVnodeAbortedSilent;
        }
        if (existedAtBaseline && growthCount == 0 && currentSize <= baselineSize) {
            return MSBDDLVnodeIdle;
        }
        if (idleFor >= MSBD_DL_PARTIAL_STALL_SEC) {
            return MSBDDLVnodeExpiredSilent;
        }
        return MSBDDLVnodeActive;
    }

    // Normal non-partial filename
    if (!onDiskNow) {
        return MSBDDLVnodeAbortedSilent;
    }
    if (existedAtBaseline && currentSize <= baselineSize && growthCount == 0) {
        return MSBDDLVnodeIdle;
    }
    double needSettle = (growthCount > 0) ? MSBD_DL_RAW_SETTLE_SEC : MSBD_DL_ATOMIC_SETTLE_SEC;
    if (idleFor >= needSettle) {
        // Empty 0-byte files (`touch foo` or failed empty connection) expire silently without bouncing the Dock!
        return (currentSize > 0) ? MSBDDLVnodeCompletedBounce : MSBDDLVnodeExpiredSilent;
    }
    return MSBDDLVnodeActive;
}

// Updates wave-cohort state when a determinate task finishes vs cancels:
//  - Finished determinate task adds its totalBytes to wave->doneBytes so remaining tasks in the same wave don't jump backwards.
//  - Cancelled task does NOT add to wave->doneBytes and clears lastFraction ratchet so remaining progress reflects remaining tasks accurately.
static inline void MSBDDLWaveNoteTaskEnded(MSBDDLWaveState *wave, int64_t totalBytes, int wasCancelled) {
    if (!wave) return;
    if (wasCancelled) {
        wave->lastFraction = 0.0;
        return;
    }
    if (totalBytes > 0 && wave->doneBytes <= INT64_MAX - totalBytes) {
        wave->doneBytes += totalBytes;
    }
}

// Computes the aggregate Dock icon progress bar state from all currently active tasks.
// Excludes indeterminate tasks (totalBytes <= 0 && fraction < 0) from byte sums, and transitions cleanly to indeterminate
// whenever zero currently active tasks have determinate progress (even if earlier determinate tasks finished in the same wave).
static inline MSBDDLIconBarState MSBDDLComputeIconBar(MSBDDLWaveState *wave, const MSBDDLTaskInput *tasks, size_t count, int allowRatchet) {
    MSBDDLIconBarState out = { 0, 0, 0.0, 0 };
    if (!tasks || count == 0) {
        if (wave) {
            wave->doneBytes = 0;
            wave->lastFraction = 0.0;
            wave->activeBefore = 0;
        }
        return out;
    }

    int detCount = 0;
    double sumCompleted = 0.0;
    double sumTotal = 0.0;
    for (size_t i = 0; i < count; i++) {
        out.activeCount++;
        double f = 0.0;
        int ind = MSBDDLTaskProgress(tasks[i].completedBytes, tasks[i].totalBytes, tasks[i].fraction, &f);
        if (!ind) {
            detCount++;
            double weight = tasks[i].totalBytes > 0 ? (double)tasks[i].totalBytes : 1048576.0;
            sumTotal += weight;
            sumCompleted += f * weight;
        }
    }

    out.visible = 1;
    if (detCount == 0) {
        out.indeterminate = 1;
        out.fraction = 0.0;
        if (wave) {
            wave->doneBytes = 0;
            wave->lastFraction = 0.0;
            wave->activeBefore = 1;
        }
        return out;
    }

    double done = (wave && wave->doneBytes > 0) ? (double)wave->doneBytes : 0.0;
    double denom = done + sumTotal;
    double frac = denom > 0.0 ? (done + sumCompleted) / denom : 0.0;
    if (frac < 0.0) frac = 0.0;
    if (frac > 1.0) frac = 1.0;

    if (wave) {
        if (allowRatchet && wave->activeBefore && frac < wave->lastFraction) {
            frac = wave->lastFraction;
        }
        wave->lastFraction = frac;
        wave->activeBefore = 1;
    }

    out.indeterminate = 0;
    out.fraction = frac;
    return out;
}

// Coalesces completion bounces; suppresses bounce under Reduce Motion, Edit Home Screen, offscreen Dock, or when the panel is open on that Dock.
static inline int MSBDDLShouldBounceNow(double *lastBounceTimeInOut, double now, int reduceMotion, int editingHomeScreen, int iconVisible, int panelOpenOnThisDock) {
    if (reduceMotion || editingHomeScreen || !iconVisible || panelOpenOnThisDock) return 0;
    if (lastBounceTimeInOut && *lastBounceTimeInOut > 0.0 && (now - *lastBounceTimeInOut) < MSBD_DL_BOUNCE_COOLDOWN_SEC) {
        return 0;
    }
    if (lastBounceTimeInOut) *lastBounceTimeInOut = now;
    return 1;
}

// Dock icon pill geometry (relative to icon tile bounds w x h):
// Centered horizontally, sitting in the lower front band of the folder below its central circle (0.537 + 0.149 = 0.686).
typedef struct {
    double x, y, width, height, radius;
} MSBDDLPillRect;

static inline MSBDDLPillRect MSBDDLIconPillLayout(double iconW, double iconH) {
    MSBDDLPillRect r = { 0, 0, 0, 0, 0 };
    if (iconW < 12.0 || iconH < 12.0) return r;
    double w = iconW * 0.76;
    double h = iconH * 0.092;
    if (h < 4.0) h = 4.0;
    if (h > 7.5) h = 7.5;
    double x = (iconW - w) * 0.5;
    double y = iconH * 0.855 - h * 0.5;
    r.x = x;
    r.y = y;
    r.width = w;
    r.height = h;
    r.radius = h * 0.5;
    return r;
}

#define MSBD_DL_CANCEL_HIDE_SEC 5.0

// Whether a file path should be hidden from DMDownloadsPanel's completed list:
// 1 while actively downloading OR within 5.0 s of user cancellation while the publisher finishes unlink().
static inline int MSBDDLShouldHideFromCompleted(int isActivePath, double cancelledAgoSec) {
    if (isActivePath) return 1;
    if (cancelledAgoSec >= 0.0 && cancelledAgoSec < MSBD_DL_CANCEL_HIDE_SEC) return 1;
    return 0;
}

static inline double MSBDDLIconPillFillWidth(double trackWidth, double trackHeight, double fraction) {
    if (trackWidth <= 0.0 || fraction <= 0.001) return 0.0;
    if (fraction > 1.0) fraction = 1.0;
    double w = trackWidth * fraction;
    double minW = trackHeight < trackWidth ? trackHeight : trackWidth;
    return w < minW ? minW : w;
}

#endif
