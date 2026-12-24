// WebEngineAge.h -- Web Apps (372): a web app must not start on a web engine older than the one its profile was last used with.
// Pure C (libc + POSIX only, zero Foundation/ObjC/UIKit), shared by SpringBoard (via common/WebEngine.h, MSBDWebAppDock.m) and the tweak loader
// (loader/Loader.c, in-process pre-Gecko fail-safe before main() runs SiteModeMemoryController / GeckoRuntime).
//
// Real on-disk layout (pinned Reynard fork SiteModeMemory.swift + device logs):
//   <container>/Library/Application Support/.mozilla/firefox/profiles.ini
//   <container>/Library/Application Support/.mozilla/firefox/<profile>/compatibility.ini   (e.g. gxh65810.default/compatibility.ini)
// Only profiles.ini and compatibility.ini are ever opened or read (never cookies, prefs.js, SQLite databases, or anything else), and nothing in
// the container is ever written. Every path step below the container root uses O_NOFOLLOW (plus O_NONBLOCK on files, so a planted FIFO never
// blocks SpringBoard or the app).
//
// Engine Gecko version: read from the engine's own GeckoView.framework/Frameworks/platform.ini ([Build] Milestone=) or application.ini ([App]
// Version=) when the engine folder is present (so a future engine re-pin or a bundle pointing at an older engine copy cannot go stale), falling
// back to kMSBDWebEngineGeckoVersion (the pinned engine's Gecko version). Missing, unreadable or unparseable values allow the launch (fail-open:
// never block a user on our own parse failure).
#pragma once
#ifndef MSBD_WEB_ENGINE_AGE_H
#define MSBD_WEB_ENGINE_AGE_H
#include <stdint.h>
#include <stddef.h>
#include <stdlib.h>
#include <string.h>
#include <fcntl.h>
#include <unistd.h>
#include <errno.h>
#include <dirent.h>
#include <sys/stat.h>
#include <limits.h>

// The Gecko version of the pinned Reynard release (0.26.0 -> Gecko 162.0.2; 0.25.1 was 162.0, 0.22.1 160.0). Used as fallback when the engine's own
// platform.ini / application.ini is not yet on disk (e.g. before a new pin's download finishes).
#define kMSBDWebEngineGeckoVersion        "162.0.2"

#define kMSBDWebAppProfilesRoot           "Library/Application Support/.mozilla/firefox"
#define kMSBDWebAppProfilesIni            "profiles.ini"
#define kMSBDWebAppCompatibilityIni       "compatibility.ini"
#define kMSBDWebAppEnginePlatformIni      "GeckoView.framework/Frameworks/platform.ini"
#define kMSBDWebAppEngineAppIni           "GeckoView.framework/Frameworks/application.ini"
#define kMSBDWebAppProfileIniMaxBytes     (64u * 1024u)
#define kMSBDWebAppProfileMaxCount        16
#define kMSBDWebAppProfileScanMaxEntries  128

// Darwin notifications carrying the web app's 64-bit hex id state (same encoding as WebAppRecord.h MSBDWebAppIDToState):
//  - BlockedName: posted by SpringBoard when it refuses a foreground open and shows the plain alert; Settings > Web Apps > Open listens so it
//    stops its 15 s wait immediately instead of showing a contradictory generic alert.
//  - ExitName: posted by loader/Loader.c when the in-process pre-Gecko fail-safe stops a non-prewarm start; SpringBoard listens and shows the
//    plain alert if a launch bypassed SpringBoard's hooks.
#define kMSBDWebAppEngineAgeBlockedName   "com.besiktasliseba.msbd.webapp.engineblocked"
#define kMSBDWebAppEngineAgeExitName      "com.besiktasliseba.msbd.webapp.engineexit"

// ---- UTF-8 validation (RFC 3629, rejecting embedded NULs) ------------------------------------------------------------------------------------
static inline int MSBDWebAppValidUTF8C(const unsigned char *s, size_t n) {
    size_t i = 0;
    while (i < n) {
        unsigned char c = s[i];
        if (c == 0) return 0;
        if (c < 0x80) { i++; continue; }
        if (c >= 0xC2 && c <= 0xDF) {
            if (i + 1 >= n || (s[i + 1] & 0xC0) != 0x80) return 0;
            i += 2;
        } else if (c >= 0xE0 && c <= 0xEF) {
            if (i + 2 >= n || (s[i + 1] & 0xC0) != 0x80 || (s[i + 2] & 0xC0) != 0x80) return 0;
            if (c == 0xE0 && s[i + 1] < 0xA0) return 0;   // overlong
            if (c == 0xED && s[i + 1] >= 0xA0) return 0;  // UTF-16 surrogates
            i += 3;
        } else if (c >= 0xF0 && c <= 0xF4) {
            if (i + 3 >= n || (s[i + 1] & 0xC0) != 0x80 || (s[i + 2] & 0xC0) != 0x80 || (s[i + 3] & 0xC0) != 0x80) return 0;
            if (c == 0xF0 && s[i + 1] < 0x90) return 0;   // overlong
            if (c == 0xF4 && s[i + 1] > 0x8F) return 0;   // > U+10FFFF
            i += 4;
        } else {
            return 0;
        }
    }
    return 1;
}

// ---- safe POSIX reads (O_NOFOLLOW at every step beneath base, O_NONBLOCK on files, EINTR-safe) -----------------------------------------------
static inline int MSBDWebAppOpenDirBeneathAtC(int baseFd, const char *rel) {
    if (baseFd < 0 || !rel || !rel[0] || rel[0] == '/') return -1;
    if (strchr(rel, '\\') != NULL) return -1;
    int fd = fcntl(baseFd, F_DUPFD_CLOEXEC, 0);
    if (fd < 0) return -1;
    const char *p = rel;
    while (*p) {
        const char *slash = strchr(p, '/');
        size_t len = slash ? (size_t)(slash - p) : strlen(p);
        if (len == 0) {
            // Allow only a single trailing slash; reject interior empty components ("a//b").
            if (!slash || slash[1] == '\0') break;
            close(fd); return -1;
        }
        if (len >= 256 || (len == 2 && p[0] == '.' && p[1] == '.')) { close(fd); return -1; }
        if (!(len == 1 && p[0] == '.')) {
            char comp[256];
            memcpy(comp, p, len);
            comp[len] = '\0';
            int next = openat(fd, comp, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
            close(fd);
            if (next < 0) return -1;
            fd = next;
        }
        if (!slash) break;
        p = slash + 1;
    }
    return fd;
}

static inline int MSBDWebAppOpenDirBeneathC(const char *base, const char *rel) {
    if (!base || !base[0] || !rel || !rel[0]) return -1;
    int bfd = open(base, O_RDONLY | O_DIRECTORY | O_CLOEXEC);
    if (bfd < 0) return -1;
    int fd = MSBDWebAppOpenDirBeneathAtC(bfd, rel);
    close(bfd);
    return fd;
}

// Reads one small regular UTF-8 file directly inside `dfd`: never follows a symlink, never blocks on a FIFO/device, bounded by `maxBytes`.
// Returns 1 and transfers a NUL-terminated heap buffer to `*outBuf` (caller frees); 0 on any error or policy refusal.
static inline int MSBDWebAppReadSmallAtC(int dfd, const char *name, size_t maxBytes, char **outBuf, size_t *outLen) {
    if (outBuf) *outBuf = NULL;
    if (outLen) *outLen = 0;
    if (dfd < 0 || !name || !name[0] || strchr(name, '/') != NULL) return 0;
    if ((name[0] == '.' && name[1] == '\0') || (name[0] == '.' && name[1] == '.' && name[2] == '\0')) return 0;
    if (maxBytes == 0 || maxBytes > (1u << 20)) return 0;
    int fd = openat(dfd, name, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC);
    if (fd < 0) return 0;
    struct stat st;
    if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size <= 0 || (uint64_t)st.st_size > (uint64_t)maxBytes) {
        close(fd);
        return 0;
    }
    char *buf = (char *)malloc(maxBytes + 1);
    if (!buf) { close(fd); return 0; }
    size_t got = 0;
    while (got < maxBytes) {
        ssize_t n = read(fd, buf + got, maxBytes - got);
        if (n > 0) { got += (size_t)n; continue; }
        if (n == 0) break;
        if (errno == EINTR) continue;
        free(buf); close(fd); return 0;
    }
    if (got == maxBytes) {
        char extra = 0;
        ssize_t n;
        do { n = read(fd, &extra, 1); } while (n < 0 && errno == EINTR);
        if (n != 0) { free(buf); close(fd); return 0; }
    }
    close(fd);
    if (got == 0) { free(buf); return 0; }
    buf[got] = '\0';
    if (!MSBDWebAppValidUTF8C((const unsigned char *)buf, got)) { free(buf); return 0; }
    if (outBuf) *outBuf = buf; else free(buf);
    if (outLen) *outLen = got;
    return 1;
}

// ---- version comparison & INI parsing --------------------------------------------------------------------------------------------------------
static inline int MSBDWebAppIsSpaceC(char c) { return c == ' ' || c == '\t' || c == '\r' || c == '\n'; }

// A dotted numeric Gecko version ("162.0", "162.0.1", "162"): 1..maxParts non-empty parts of 1..9 ASCII digits each; 0 for anything else.
static inline int MSBDWebAppGeckoVersionPartsC(const char *s, long long *out, int maxParts) {
    if (!s || maxParts <= 0) return 0;
    while (*s && MSBDWebAppIsSpaceC(*s)) s++;
    const char *end = s + strlen(s);
    while (end > s && MSBDWebAppIsSpaceC(end[-1])) end--;
    if (s == end) return 0;
    int n = 0;
    const char *p = s;
    while (1) {
        if (n >= maxParts) return 0;
        const char *dot = p;
        while (dot < end && *dot != '.') dot++;
        size_t len = (size_t)(dot - p);
        if (len == 0 || len > 9) return 0;
        long long v = 0;
        for (size_t i = 0; i < len; i++) {
            char c = p[i];
            if (c < '0' || c > '9') return 0;
            v = v * 10 + (c - '0');
        }
        if (out) out[n] = v;
        n++;
        if (dot == end) break;
        p = dot + 1;
    }
    return n;
}

// 1: engineVer < profileVer (both valid dotted numeric versions). 0: same, newer, or either side unparseable (fail-open).
static inline int MSBDWebAppEngineIsOlderThanVersionC(const char *engineVer, const char *profileVer) {
    long long ep[8] = {0}, pp[8] = {0};
    int en = MSBDWebAppGeckoVersionPartsC(engineVer, ep, 8);
    int pn = MSBDWebAppGeckoVersionPartsC(profileVer, pp, 8);
    if (en <= 0 || pn <= 0) return 0;
    for (int i = 0; i < 8; i++) {
        long long e = i < en ? ep[i] : 0;
        long long p = i < pn ? pp[i] : 0;
        if (e != p) return e < p ? 1 : 0;
    }
    return 0;
}

// Reads the first matching key in `iniText`. When `wantSection` is non-NULL, accepts keys inside `[wantSection]` or before any `[Section]`
// header, and ignores keys inside unrelated sections. Returns 1 if a non-empty value fit in `out`.
static inline int MSBDWebAppIniReadKeyC(const char *iniText, const char *wantSection, const char *wantKey, char *out, size_t outCap) {
    if (out && outCap) out[0] = '\0';
    if (!iniText || !wantKey || !wantKey[0] || !out || outCap < 2) return 0;
    char curSec[128] = "";
    int hasSec = 0;
    const char *p = iniText;
    while (*p) {
        const char *nl = strchr(p, '\n');
        const char *le = nl ? nl : (p + strlen(p));
        while (p < le && MSBDWebAppIsSpaceC(*p)) p++;
        while (le > p && MSBDWebAppIsSpaceC(le[-1])) le--;
        if (p < le && *p != ';' && *p != '#') {
            if (*p == '[' && le[-1] == ']') {
                const char *sb = p + 1, *se = le - 1;
                while (sb < se && (*sb == ' ' || *sb == '\t')) sb++;
                while (se > sb && (se[-1] == ' ' || se[-1] == '\t')) se--;
                size_t sl = (size_t)(se - sb);
                if (sl < sizeof(curSec)) { memcpy(curSec, sb, sl); curSec[sl] = '\0'; }
                else { curSec[0] = '\0'; }
                hasSec = 1;
            } else {
                const char *eq = p;
                while (eq < le && *eq != '=') eq++;
                if (eq < le) {
                    const char *ke = eq;
                    while (ke > p && (ke[-1] == ' ' || ke[-1] == '\t')) ke--;
                    const char *vb = eq + 1;
                    while (vb < le && (*vb == ' ' || *vb == '\t')) vb++;
                    size_t klen = (size_t)(ke - p);
                    size_t vlen = (size_t)(le - vb);
                    int secOk = !wantSection || !hasSec || strcmp(curSec, wantSection) == 0;
                    if (secOk && klen == strlen(wantKey) && memcmp(p, wantKey, klen) == 0) {
                        if (vlen == 0 || vlen >= outCap) return 0;
                        memcpy(out, vb, vlen);
                        out[vlen] = '\0';
                        return 1;
                    }
                }
            }
        }
        if (!nl) break;
        p = nl + 1;
    }
    return 0;
}

// Extracts the dotted numeric version from compatibility.ini's LastVersion (stripping "_<build id>..."). Returns 1 if valid.
static inline int MSBDWebAppCompatibilityLastVersionC(const char *iniText, char *verOut, size_t verCap) {
    if (verOut && verCap) verOut[0] = '\0';
    if (!iniText || !verOut || verCap < 2) return 0;
    char raw[128];
    if (!MSBDWebAppIniReadKeyC(iniText, "Compatibility", "LastVersion", raw, sizeof(raw))) return 0;
    char *under = strchr(raw, '_');
    if (under) *under = '\0';
    size_t len = strlen(raw);
    while (len > 0 && MSBDWebAppIsSpaceC(raw[len - 1])) raw[--len] = '\0';
    if (len == 0 || len >= verCap || MSBDWebAppGeckoVersionPartsC(raw, NULL, 8) <= 0) return 0;
    memcpy(verOut, raw, len + 1);
    return 1;
}

static inline int MSBDWebAppEngineIsOlderThanCompatibilityIniC(const char *engineGecko, const char *iniText, char *profileVerOut, size_t profileVerCap) {
    if (profileVerOut && profileVerCap) profileVerOut[0] = '\0';
    char ver[64];
    if (!MSBDWebAppCompatibilityLastVersionC(iniText, ver, sizeof(ver))) return 0;
    if (!MSBDWebAppEngineIsOlderThanVersionC(engineGecko, ver)) return 0;
    if (profileVerOut && profileVerCap > strlen(ver)) memcpy(profileVerOut, ver, strlen(ver) + 1);
    return 1;
}

// ---- installed engine Gecko version (platform.ini Milestone= / application.ini Version=, fallback kMSBDWebEngineGeckoVersion) ----------------
static inline int MSBDWebAppReadEngineGeckoVersionC(const char *engineDir, const char *fallbackGecko, char *out, size_t outCap) {
    if (out && outCap) out[0] = '\0';
    if (!out || outCap < 2) return 0;
    if (engineDir && engineDir[0]) {
        // engineDir itself may be a symlink (<bundle>/Frameworks -> /var/jb/var/lib/macstatusbaranddock/engine/<tag>); inside it we walk with O_NOFOLLOW.
        int fwFd = MSBDWebAppOpenDirBeneathC(engineDir, "GeckoView.framework/Frameworks");
        if (fwFd >= 0) {
            char *buf = NULL;
            char ver[64];
            if (MSBDWebAppReadSmallAtC(fwFd, "platform.ini", kMSBDWebAppProfileIniMaxBytes, &buf, NULL)) {
                int ok = MSBDWebAppIniReadKeyC(buf, "Build", "Milestone", ver, sizeof(ver))
                      && MSBDWebAppGeckoVersionPartsC(ver, NULL, 8) > 0
                      && strlen(ver) < outCap;
                free(buf);
                if (ok) { close(fwFd); memcpy(out, ver, strlen(ver) + 1); return 1; }
            }
            buf = NULL;
            if (MSBDWebAppReadSmallAtC(fwFd, "application.ini", kMSBDWebAppProfileIniMaxBytes, &buf, NULL)) {
                int ok = MSBDWebAppIniReadKeyC(buf, "App", "Version", ver, sizeof(ver))
                      && MSBDWebAppGeckoVersionPartsC(ver, NULL, 8) > 0
                      && strlen(ver) < outCap;
                free(buf);
                if (ok) { close(fwFd); memcpy(out, ver, strlen(ver) + 1); return 1; }
            }
            close(fwFd);
        }
    }
    if (fallbackGecko && MSBDWebAppGeckoVersionPartsC(fallbackGecko, NULL, 8) > 0 && strlen(fallbackGecko) < outCap) {
        memcpy(out, fallbackGecko, strlen(fallbackGecko) + 1);
        return 1;
    }
    return 0;
}

// ---- profiles.ini parser + container check ---------------------------------------------------------------------------------------------------
static inline void MSBDWebAppProfileListAddC(char paths[][256], int *count, int maxPaths, const char *rel) {
    if (!rel || !rel[0] || rel[0] == '/' || *count >= maxPaths) return;
    size_t len = strlen(rel);
    if (len >= 256 || strchr(rel, '\\') != NULL) return;
    for (int i = 0; i < *count; i++) if (strcmp(paths[i], rel) == 0) return;
    memcpy(paths[*count], rel, len + 1);
    (*count)++;
}

static inline int MSBDWebAppProfilesIniCollectC(const char *iniText, char paths[][256], int maxPaths) {
    if (!iniText || !paths || maxPaths <= 0) return 0;
    int count = 0;
    int secKind = 0;   // 0 = other, 1 = [Profile...], 2 = [Install...]
    char curPath[256] = "";
    int curRel = -1;   // -1 = unset, 1 = relative, 0 = non-relative
    const char *p = iniText;
    while (*p) {
        const char *nl = strchr(p, '\n');
        const char *le = nl ? nl : (p + strlen(p));
        while (p < le && MSBDWebAppIsSpaceC(*p)) p++;
        while (le > p && MSBDWebAppIsSpaceC(le[-1])) le--;
        if (p < le && *p != ';' && *p != '#') {
            if (*p == '[' && le[-1] == ']') {
                if (secKind == 1 && curPath[0] && curRel != 0) MSBDWebAppProfileListAddC(paths, &count, maxPaths, curPath);
                curPath[0] = '\0'; curRel = -1; secKind = 0;
                const char *sb = p + 1, *se = le - 1;
                while (sb < se && (*sb == ' ' || *sb == '\t')) sb++;
                while (se > sb && (se[-1] == ' ' || se[-1] == '\t')) se--;
                size_t sl = (size_t)(se - sb);
                if (sl >= 7 && memcmp(sb, "Profile", 7) == 0) secKind = 1;
                else if (sl >= 7 && memcmp(sb, "Install", 7) == 0) secKind = 2;
            } else {
                const char *eq = p;
                while (eq < le && *eq != '=') eq++;
                if (eq < le) {
                    const char *ke = eq;
                    while (ke > p && (ke[-1] == ' ' || ke[-1] == '\t')) ke--;
                    const char *vb = eq + 1;
                    while (vb < le && (*vb == ' ' || *vb == '\t')) vb++;
                    size_t klen = (size_t)(ke - p);
                    size_t vlen = (size_t)(le - vb);
                    if (secKind == 1 && klen == 4 && memcmp(p, "Path", 4) == 0 && vlen > 0 && vlen < sizeof(curPath)) {
                        memcpy(curPath, vb, vlen); curPath[vlen] = '\0';
                    } else if (secKind == 1 && klen == 10 && memcmp(p, "IsRelative", 10) == 0) {
                        curRel = (vlen == 1 && vb[0] == '1') ? 1 : 0;
                    } else if (secKind == 2 && klen == 7 && memcmp(p, "Default", 7) == 0 && vlen > 0 && vlen < 256) {
                        char defPath[256];
                        memcpy(defPath, vb, vlen); defPath[vlen] = '\0';
                        MSBDWebAppProfileListAddC(paths, &count, maxPaths, defPath);
                    }
                }
            }
        }
        if (!nl) break;
        p = nl + 1;
    }
    if (secKind == 1 && curPath[0] && curRel != 0) MSBDWebAppProfileListAddC(paths, &count, maxPaths, curPath);
    return count;
}

static inline int MSBDWebAppCheckCompatInDirC(int dirFd, const char *engineGecko, char *profileVerOut, size_t profileVerCap) {
    char *cbuf = NULL;
    if (!MSBDWebAppReadSmallAtC(dirFd, kMSBDWebAppCompatibilityIni, kMSBDWebAppProfileIniMaxBytes, &cbuf, NULL)) return 0;
    int older = MSBDWebAppEngineIsOlderThanCompatibilityIniC(engineGecko, cbuf, profileVerOut, profileVerCap);
    free(cbuf);
    return older;
}

// 1: at least one Gecko profile under `containerDir` has a compatibility.ini LastVersion newer than `engineGecko`.
// 0: allowed (no profile, same/older profile, or missing/unreadable/unparseable files).
static inline int MSBDWebAppContainerBlockedByEngineAgeC(const char *containerDir, const char *engineGecko, char *profileVerOut, size_t profileVerCap) {
    if (profileVerOut && profileVerCap) profileVerOut[0] = '\0';
    if (!containerDir || !containerDir[0] || !engineGecko || MSBDWebAppGeckoVersionPartsC(engineGecko, NULL, 8) <= 0) return 0;
    int rootFd = MSBDWebAppOpenDirBeneathC(containerDir, kMSBDWebAppProfilesRoot);
    if (rootFd < 0) return 0;

    char *pbuf = NULL;
    char relPaths[kMSBDWebAppProfileMaxCount][256];
    int nPaths = 0;
    if (MSBDWebAppReadSmallAtC(rootFd, kMSBDWebAppProfilesIni, kMSBDWebAppProfileIniMaxBytes, &pbuf, NULL)) {
        nPaths = MSBDWebAppProfilesIniCollectC(pbuf, relPaths, kMSBDWebAppProfileMaxCount);
        free(pbuf);
    }
    for (int i = 0; i < nPaths; i++) {
        int pfd = MSBDWebAppOpenDirBeneathAtC(rootFd, relPaths[i]);
        if (pfd < 0) continue;
        int blocked = MSBDWebAppCheckCompatInDirC(pfd, engineGecko, profileVerOut, profileVerCap);
        close(pfd);
        if (blocked) { close(rootFd); return 1; }
    }
    if (nPaths == 0) {
        // Fallback when profiles.ini is missing, unreadable, or lists no safe relative profile: check direct compatibility.ini and immediate
        // subdirectories of the profiles root (bounded, O_NOFOLLOW, reading only compatibility.ini).
        if (MSBDWebAppCheckCompatInDirC(rootFd, engineGecko, profileVerOut, profileVerCap)) { close(rootFd); return 1; }
        int scanFd = fcntl(rootFd, F_DUPFD_CLOEXEC, 0);
        if (scanFd >= 0) {
            DIR *d = fdopendir(scanFd);
            if (!d) { close(scanFd); }
            else {
                int dirs = 0, entries = 0;
                struct dirent *ent;
                while ((ent = readdir(d)) != NULL && dirs < kMSBDWebAppProfileMaxCount && entries < kMSBDWebAppProfileScanMaxEntries) {
                    entries++;
                    const char *nm = ent->d_name;
                    if (!nm[0] || (nm[0] == '.' && (nm[1] == '\0' || (nm[1] == '.' && nm[2] == '\0')))) continue;
                    int cfd = openat(rootFd, nm, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
                    if (cfd < 0) continue;
                    dirs++;
                    int blocked = MSBDWebAppCheckCompatInDirC(cfd, engineGecko, profileVerOut, profileVerCap);
                    close(cfd);
                    if (blocked) { closedir(d); close(rootFd); return 1; }
                }
                closedir(d);
            }
        }
    }
    close(rootFd);
    return 0;
}

// ---- in-process executable path check (used by loader/Loader.c before main() starts Gecko) ---------------------------------------------------
static inline int MSBDWebAppIsHex16C(const char *s, uint64_t *valOut) {
    uint64_t v = 0;
    for (int i = 0; i < 16; i++) {
        char c = s[i];
        unsigned d;
        if (c >= '0' && c <= '9') d = (unsigned)(c - '0');
        else if (c >= 'a' && c <= 'f') d = (unsigned)(c - 'a' + 10);
        else return 0;
        v = (v << 4) | d;
    }
    if (valOut) *valOut = v;
    return 1;
}

// Matches a web app's main executable only: ".../local.webapp.<16hex>.app/WebApp-<same 16hex>" (never PlugIns/...appex helpers or ts_ptrace_jit).
static inline int MSBDWebAppParseExecPathC(const char *path, char *appIDOut, size_t appIDCap, char *bundleDirOut, size_t bundleDirCap, uint64_t *stateOut) {
    if (appIDOut && appIDCap) appIDOut[0] = '\0';
    if (bundleDirOut && bundleDirCap) bundleDirOut[0] = '\0';
    if (stateOut) *stateOut = 0;
    if (!path) return 0;
    const char *marker = "/local.webapp.";
    const char *p = strstr(path, marker);
    if (!p) return 0;
    const char *hex = p + 14;   // strlen("/local.webapp.")
    uint64_t state = 0;
    if (!MSBDWebAppIsHex16C(hex, &state)) return 0;
    // Expect ".app/WebApp-<same 16hex>\0" (12 + 16 = 28 bytes after hex+16).
    if (strncmp(hex + 16, ".app/WebApp-", 12) != 0) return 0;
    if (memcmp(hex + 28, hex, 16) != 0 || hex[44] != '\0') return 0;
    size_t bundleLen = (size_t)((hex + 20) - path);   // through ".app"
    if (bundleDirOut) {
        if (bundleLen >= bundleDirCap) return 0;
        memcpy(bundleDirOut, path, bundleLen);
        bundleDirOut[bundleLen] = '\0';
    }
    if (appIDOut) {
        if (appIDCap <= 29) return 0;   // strlen("local.webapp.") + 16 = 29
        memcpy(appIDOut, p + 1, 29);
        appIDOut[29] = '\0';
    }
    if (stateOut) *stateOut = state;
    return 1;
}

// Pure decision for loader/Loader.c: 1 if `execPath` is one of our web apps' main binaries and its engine is older than a profile in `homeDir`.
static inline int MSBDWebAppGuardProcessC(const char *execPath, const char *homeDir, const char *fallbackGecko,
                                          char *engineOut, size_t engineOutCap, char *profileOut, size_t profileOutCap, uint64_t *stateOut) {
    if (engineOut && engineOutCap) engineOut[0] = '\0';
    if (profileOut && profileOutCap) profileOut[0] = '\0';
    if (stateOut) *stateOut = 0;
    char bundleDir[PATH_MAX];
    uint64_t state = 0;
    if (!MSBDWebAppParseExecPathC(execPath, NULL, 0, bundleDir, sizeof(bundleDir), &state)) return 0;
    if (!homeDir || !homeDir[0]) return 0;
    char fwDir[PATH_MAX];
    size_t blen = strlen(bundleDir);
    if (blen + 12 >= sizeof(fwDir)) return 0;   // "/Frameworks\0"
    memcpy(fwDir, bundleDir, blen);
    memcpy(fwDir + blen, "/Frameworks", 12);
    char engVer[64];
    if (!MSBDWebAppReadEngineGeckoVersionC(fwDir, fallbackGecko, engVer, sizeof(engVer))) return 0;
    if (!MSBDWebAppContainerBlockedByEngineAgeC(homeDir, engVer, profileOut, profileOutCap)) return 0;
    if (engineOut && engineOutCap > strlen(engVer)) memcpy(engineOut, engVer, strlen(engVer) + 1);
    if (stateOut) *stateOut = state;
    return 1;
}
#endif /* MSBD_WEB_ENGINE_AGE_H */
