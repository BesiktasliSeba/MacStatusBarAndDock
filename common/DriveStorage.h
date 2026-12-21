// DriveStorage.h -- iPad Storage's external drive row (1.9.1): which connected drives get a row, how their files split by kind and
// by top folder, and the per-volume breakdown cache. Plain C (libc only), so the Mac test (tools/test-drivestorage.sh) runs this
// very code on real folders; the root helper (macsettings/sshtoggled/DriveStorageMeasure.h) scans a drive with it.
//
//  - A connected drive is a mount in the kernel's mount table exactly at <LiveFiles>/<provider>/<volume> (2 components, as Finder
//    and the eject check have it), from a local disk source anchored to a known file system scheme followed by a strict BSD disk
//    name ("fat://disk2s1/NO NAME", "/dev/disk4s1"), never the root file system, never an internal disk (disk0, disk1), never a
//    network share.
//  - The breakdown walks one open directory per level with fixed-size getattrlistbulk reads (flat memory, matching StorageMeasure.h
//    so the root helper stays well under iPadOS's per-process daemon memory limit), counts only regular files by their allocated
//    blocks, a hard link once and a clone's shared blocks once (MSBDSIFileBytes), never follows symlinks, never crosses mount points.
//    Kinds come from the file's extension: Videos, Photos, Music, Documents, Archives, Other.
//  - Names: up to MSBD_DS_MAX_TOP largest top-level folder names and byte totals only; no name below them leaves the scan. Caps
//    (entries, seconds, depth, memory guard) and a cancel callback stop a scan early; only a completed scan is cached, keyed by the
//    volume's UUID (ATTR_VOL_UUID, else the mount key of common/DesktopVolumes.h) and invalidated if statfs totals or the root's
//    modification time change. A drive that goes away is dropped from the cache and its running scan is cancelled.
#pragma once
#include <ctype.h>
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <sys/attr.h>
#include <sys/mount.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <time.h>
#include <unistd.h>
#include "StorageItems.h"
#include "DesktopVolumes.h"

#define MSBD_DS_LIVEFILES "/var/mobile/Library/LiveFiles"
#define MSBD_DS_STATE_VERSION 1
#define MSBD_DS_KEY_MAX       192
#define MSBD_DS_SOURCE_MAX    512
#define MSBD_DS_MAX_DRIVES    16
#define MSBD_DS_MAX_TOP       64
#define MSBD_DS_NAME_MAX      256
#define MSBD_DS_BULK_BUF      16384
#ifndef MSBD_DS_MAX_ENTRIES      // (the Mac test sets a tiny one for the capped case)
#define MSBD_DS_MAX_ENTRIES   1000000ULL
#endif
#ifndef MSBD_DS_MAX_SECONDS
#define MSBD_DS_MAX_SECONDS   120.0
#endif
#ifndef MSBD_DS_MAX_DEPTH        // (the Mac test sets a small one for the depth-cap case)
#define MSBD_DS_MAX_DEPTH     96
#endif
#define MSBD_DS_MIN_RETRY     30.0
// Hold switch (1.9.1, brief 350): connected external drives shown as a second bar row in Settings > General > iPad Storage.
// On by default (no Settings switch, matching Show What's in System Data MSBD_SI_ON and Web Apps sizes MSBD_SI_WEBAPPS):
// changes nothing when no external drive is connected, and leaves internal iPad Storage figures untouched. Flip to 0 to hold.
#ifndef MSBD_SI_DRIVES
#define MSBD_SI_DRIVES        1
#endif
// (Settings -> root helper: scan the connected drives now; helper -> Settings: the state file changed)
#define MSBD_SI_DRIVE_SCAN    "com.besiktasliseba.storageitems.drivescan"
#define MSBD_SI_DRIVE_UPDATED "com.besiktasliseba.storageitems.driveupdated"
#ifndef MSBD_SI_DRIVE_STATE
#define MSBD_SI_DRIVE_STATE   MSBD_SI_STATEDIR "/storageitems-drives.plist"
#endif

enum {
    kMSBDDSKindVideos = 0, kMSBDDSKindPhotos, kMSBDDSKindMusic, kMSBDDSKindDocuments, kMSBDDSKindArchives, kMSBDDSKindOther,
    kMSBDDSKindCount
};
static inline const char *MSBDDSKindName(int kind) {
    switch (kind) {
        case kMSBDDSKindVideos: return "Videos";
        case kMSBDDSKindPhotos: return "Photos";
        case kMSBDDSKindMusic: return "Music";
        case kMSBDDSKindDocuments: return "Documents";
        case kMSBDDSKindArchives: return "Archives";
        case kMSBDDSKindOther: return "Other";
    }
    return "";
}
// The extension (lower case, after the last dot of the file's name; a name that is only an extension has none).
static inline int MSBDDSKindForExt(const char *e) {
    if (!e || !e[0]) return kMSBDDSKindOther;
    switch (e[0]) {
        case '3': if (!strcmp(e, "3gp") || !strcmp(e, "3g2")) return kMSBDDSKindVideos; break;
        case '7': if (!strcmp(e, "7z")) return kMSBDDSKindArchives; break;
        case 'a': if (!strcmp(e, "avi") || !strcmp(e, "asf")) return kMSBDDSKindVideos;
                  if (!strcmp(e, "aac") || !strcmp(e, "aif") || !strcmp(e, "aiff") || !strcmp(e, "alac") || !strcmp(e, "amr")) return kMSBDDSKindMusic;
                  if (!strcmp(e, "arw") || !strcmp(e, "avif")) return kMSBDDSKindPhotos;
                  if (!strcmp(e, "apk") || !strcmp(e, "appimage")) return kMSBDDSKindArchives;
                  break;
        case 'b': if (!strcmp(e, "bmp")) return kMSBDDSKindPhotos;
                  if (!strcmp(e, "bz2")) return kMSBDDSKindArchives;
                  break;
        case 'c': if (!strcmp(e, "cr2") || !strcmp(e, "cr3")) return kMSBDDSKindPhotos;
                  if (!strcmp(e, "csv")) return kMSBDDSKindDocuments;
                  if (!strcmp(e, "cab")) return kMSBDDSKindArchives;
                  break;
        case 'd': if (!strcmp(e, "doc") || !strcmp(e, "docx")) return kMSBDDSKindDocuments;
                  if (!strcmp(e, "dng")) return kMSBDDSKindPhotos;
                  if (!strcmp(e, "dmg") || !strcmp(e, "deb")) return kMSBDDSKindArchives;
                  break;
        case 'e': if (!strcmp(e, "epub")) return kMSBDDSKindDocuments;
                  break;
        case 'f': if (!strcmp(e, "flv")) return kMSBDDSKindVideos;
                  if (!strcmp(e, "flac")) return kMSBDDSKindMusic;
                  break;
        case 'g': if (!strcmp(e, "gif")) return kMSBDDSKindPhotos;
                  if (!strcmp(e, "gz")) return kMSBDDSKindArchives;
                  break;
        case 'h': if (!strcmp(e, "heic") || !strcmp(e, "heif") || !strcmp(e, "hif")) return kMSBDDSKindPhotos;
                  if (!strcmp(e, "htm") || !strcmp(e, "html")) return kMSBDDSKindDocuments;
                  if (!strcmp(e, "hfs")) return kMSBDDSKindArchives;
                  break;
        case 'i': if (!strcmp(e, "iso") || !strcmp(e, "img") || !strcmp(e, "ipa")) return kMSBDDSKindArchives;
                  break;
        case 'j': if (!strcmp(e, "jpg") || !strcmp(e, "jpeg") || !strcmp(e, "jxl")) return kMSBDDSKindPhotos;
                  if (!strcmp(e, "json")) return kMSBDDSKindDocuments;
                  if (!strcmp(e, "jar")) return kMSBDDSKindArchives;
                  break;
        case 'k': if (!strcmp(e, "key")) return kMSBDDSKindDocuments;
                  break;
        case 'l': if (!strcmp(e, "lz4") || !strcmp(e, "lzma")) return kMSBDDSKindArchives;
                  break;
        case 'm': if (!strcmp(e, "mp4") || !strcmp(e, "m4v") || !strcmp(e, "mov") || !strcmp(e, "mkv") || !strcmp(e, "mpg") || !strcmp(e, "mpeg")
                      || !strcmp(e, "m2ts") || !strcmp(e, "mts") || !strcmp(e, "m2v") || !strcmp(e, "movpkg")) return kMSBDDSKindVideos;
                  if (!strcmp(e, "mp3") || !strcmp(e, "m4a") || !strcmp(e, "m4b") || !strcmp(e, "mid") || !strcmp(e, "midi")) return kMSBDDSKindMusic;
                  if (!strcmp(e, "md") || !strcmp(e, "markdown")) return kMSBDDSKindDocuments;
                  break;
        case 'n': if (!strcmp(e, "nef")) return kMSBDDSKindPhotos;
                  if (!strcmp(e, "numbers")) return kMSBDDSKindDocuments;
                  if (!strcmp(e, "ntfs")) return kMSBDDSKindArchives;
                  break;
        case 'o': if (!strcmp(e, "ogg") || !strcmp(e, "opus")) return kMSBDDSKindMusic;
                  if (!strcmp(e, "odt") || !strcmp(e, "ods") || !strcmp(e, "odp")) return kMSBDDSKindDocuments;
                  if (!strcmp(e, "orf")) return kMSBDDSKindPhotos;
                  break;
        case 'p': if (!strcmp(e, "png") || !strcmp(e, "psd")) return kMSBDDSKindPhotos;
                  if (!strcmp(e, "pdf") || !strcmp(e, "pages") || !strcmp(e, "ppt") || !strcmp(e, "pptx")) return kMSBDDSKindDocuments;
                  if (!strcmp(e, "pkg")) return kMSBDDSKindArchives;
                  break;
        case 'r': if (!strcmp(e, "rar")) return kMSBDDSKindArchives;
                  if (!strcmp(e, "raw") || !strcmp(e, "raf") || !strcmp(e, "rw2")) return kMSBDDSKindPhotos;
                  if (!strcmp(e, "rtf")) return kMSBDDSKindDocuments;
                  break;
        case 's': if (!strcmp(e, "svg")) return kMSBDDSKindPhotos;
                  if (!strcmp(e, "sit") || !strcmp(e, "sitx")) return kMSBDDSKindArchives;
                  break;
        case 't': if (!strcmp(e, "tif") || !strcmp(e, "tiff")) return kMSBDDSKindPhotos;
                  if (!strcmp(e, "ts")) return kMSBDDSKindVideos;
                  if (!strcmp(e, "tgz") || !strcmp(e, "tar") || !strcmp(e, "tbz2") || !strcmp(e, "txz") || !strcmp(e, "tipa")) return kMSBDDSKindArchives;
                  if (!strcmp(e, "txt") || !strcmp(e, "tex")) return kMSBDDSKindDocuments;
                  break;
        case 'v': if (!strcmp(e, "vob")) return kMSBDDSKindVideos;
                  break;
        case 'w': if (!strcmp(e, "wmv") || !strcmp(e, "webm")) return kMSBDDSKindVideos;
                  if (!strcmp(e, "wav") || !strcmp(e, "wma")) return kMSBDDSKindMusic;
                  if (!strcmp(e, "webp")) return kMSBDDSKindPhotos;
                  break;
        case 'x': if (!strcmp(e, "xls") || !strcmp(e, "xlsx") || !strcmp(e, "xml")) return kMSBDDSKindDocuments;
                  if (!strcmp(e, "xz") || !strcmp(e, "xip")) return kMSBDDSKindArchives;
                  break;
        case 'z': if (!strcmp(e, "zip") || !strcmp(e, "zst") || !strcmp(e, "zstd")) return kMSBDDSKindArchives;
                  break;
    }
    return kMSBDDSKindOther;
}
// A file name's kind: its extension after the last dot; no dot, a leading dot only (".mp4"), or a trailing dot: Other.
static inline int MSBDDSKindForName(const char *name) {
    if (!name) return kMSBDDSKindOther;
    const char *base = strrchr(name, '/');
    base = base ? base + 1 : name;
    const char *dot = strrchr(base, '.');
    if (!dot || dot == base || dot[1] == 0) return kMSBDDSKindOther;
    char ext[16]; size_t n = 0;
    for (const char *p = dot + 1; *p; p++) {
        if (!isalnum((unsigned char)*p) || n + 1 >= sizeof ext) return kMSBDDSKindOther;
        ext[n++] = (char)tolower((unsigned char)*p);
    }
    ext[n] = 0;
    return MSBDDSKindForExt(ext);
}

// ---- paths and mount sources (the same rules as DriveEject.h; it calls these) ------------------------------------------------
// Standard form: absolute, "." and ".." resolved from the text, no repeated or trailing slash, /private/var spelled /var.
// 0: not an absolute path, or longer than the buffer.
static inline int MSBDDSNormMountPath(const char *in, char *out, size_t cap) {
    if (!in || in[0] != '/' || !out || cap < 2) return 0;
    size_t len = strlen(in);
    if (len >= PATH_MAX) return 0;
    const char *seg[128]; size_t slen[128]; int n = 0;
    for (const char *p = in; *p; ) {
        while (*p == '/') p++;
        if (!*p) break;
        const char *s = p;
        while (*p && *p != '/') p++;
        size_t l = (size_t)(p - s);
        if (l == 1 && s[0] == '.') continue;
        if (l == 2 && s[0] == '.' && s[1] == '.') { if (n) n--; continue; }
        if (n >= (int)(sizeof seg / sizeof seg[0])) return 0;
        seg[n] = s; slen[n] = l; n++;
    }
    char res[PATH_MAX]; size_t rl = 0;
    if (!n) { res[rl++] = '/'; }
    else for (int i = 0; i < n; i++) {
        if (rl + 1 + slen[i] >= sizeof res) return 0;
        res[rl++] = '/';
        memcpy(res + rl, seg[i], slen[i]);
        rl += slen[i];
    }
    res[rl] = 0;
    if (strcmp(res, "/private/var") == 0) { memcpy(res, "/var", 5); rl = 4; }
    else if (strncmp(res, "/private/var/", 13) == 0) { memmove(res, res + 8, rl - 8 + 1); rl -= 8; }
    if (rl >= cap) return 0;
    memcpy(out, res, rl + 1);
    return 1;
}
// <LiveFiles>/<provider>/<volume>, nothing deeper or higher (the text alone; the mount table decides whether it is one).
static inline int MSBDDSInLiveFiles(const char *path) {
    if (!path || !*path) return 0;
    size_t len = strlen(path);
    if (len >= PATH_MAX) {   // (DriveEject's request check accepts a drive-shaped spelling past PATH_MAX, refused later by the file system)
        const char *p = path;
        if (strncmp(p, "/private/var/", 13) == 0) p += 8;
        static const char lf[] = MSBD_DS_LIVEFILES "/";
        if (strncmp(p, lf, sizeof lf - 1) != 0) return 0;
        const char *r = p + sizeof lf - 1;
        while (*r == '/') r++;
        const char *s = strchr(r, '/');
        if (!s || s == r) return 0;
        const char *v = s + 1;
        while (*v == '/') v++;
        if (!*v) return 0;
        const char *ve = v + strlen(v);
        while (ve > v && ve[-1] == '/') ve--;
        if (ve == v || memchr(v, '/', (size_t)(ve - v))) return 0;
        if ((s == r + 1 && r[0] == '.') || (s == r + 2 && r[0] == '.' && r[1] == '.')) return 0;
        size_t vl = (size_t)(ve - v);
        if ((vl == 1 && v[0] == '.') || (vl == 2 && v[0] == '.' && v[1] == '.')) return 0;
        return 1;
    }
    char norm[PATH_MAX];
    if (!MSBDDSNormMountPath(path, norm, sizeof norm)) return 0;
    static const char lf[] = MSBD_DS_LIVEFILES "/";
    if (strncmp(norm, lf, sizeof lf - 1) != 0) return 0;
    const char *r = norm + sizeof lf - 1;
    const char *s = strchr(r, '/');
    if (!s || s == r || !s[1] || strchr(s + 1, '/')) return 0;
    return 1;
}
// A BSD disk name at p: "disk" digits, then any number of "s" digits ("disk2", "disk2s1", "disk3s1s1"); *end just past it, or NULL.
static inline const char *MSBDDSParseBSD(const char *p, int *numOut) {
    if (!p || strncmp(p, "disk", 4) != 0) return NULL;
    const char *q = p + 4;
    if (!(*q >= '0' && *q <= '9')) return NULL;
    unsigned long num = 0; int digits = 0;
    while (*q >= '0' && *q <= '9') { if (digits < 9) num = num * 10 + (unsigned long)(*q - '0'); digits++; q++; }
    while (*q == 's') {
        q++;
        if (!(*q >= '0' && *q <= '9')) return NULL;
        while (*q >= '0' && *q <= '9') q++;
    }
    if (numOut) *numOut = digits > 9 ? 999999999 : (int)num;
    return q;
}
// A mount source that is a disk of this iPad: "/dev/disk4s1", or a known local file system scheme followed by a strict BSD name
// ("fat://disk2s1/NO NAME", "exfat://disk3s1/X", "fskit://disk4s1"). A network share (smb, afp, nfs ...), an unknown scheme, and
// a token that only starts with a disk name ("disk0foo") are not.
static inline int MSBDDSLocalDiskNumber(const char *from, int *numOut) {
    if (!from || !*from) return 0;
    if (strncmp(from, "/dev/", 5) == 0) {
        int num = 0;
        const char *e = MSBDDSParseBSD(from + 5, &num);
        if (!e || *e != 0) return 0;
        if (numOut) *numOut = num;
        return 1;
    }
    const char *sep = strstr(from, "://");
    if (!sep || sep == from) return 0;
    size_t sl = (size_t)(sep - from);
    if (sl == 0 || sl > 15) return 0;
    static const char *const schemes[] = { "fat", "msdos", "vfat", "fat32", "exfat", "ntfs", "apfs", "hfs", "hfsx", "hfsplus", "fskit", NULL };
    int ok = 0;
    for (int i = 0; schemes[i]; i++) if (strlen(schemes[i]) == sl && strncasecmp(from, schemes[i], sl) == 0) { ok = 1; break; }
    if (!ok) return 0;
    int num = 0;
    const char *e = MSBDDSParseBSD(sep + 3, &num);
    if (!e || !(*e == 0 || *e == '/')) return 0;
    if (numOut) *numOut = num;
    return 1;
}
static inline int MSBDDSIsLocalDiskSource(const char *from) { return MSBDDSLocalDiskNumber(from, NULL); }
static inline int MSBDDSIsInternalDiskNumber(int num) { return num == 0 || num == 1; }   // (the iPad's own NAND: disk0, disk1)

// ---- the volume's UUID and the cache key ----------------------------------------------------------------------------------------
// The volume's UUID as getattrlist ATTR_VOL_UUID gives it (16 bytes), upper-case 8-4-4-4-12; 0 when the file system gives none.
static inline int MSBDDSVolumeUUID(const char *path, char *out, size_t cap) {
    if (!path || !*path || !out || cap < 37) return 0;
    struct attrlist al; memset(&al, 0, sizeof al);
    al.bitmapcount = ATTR_BIT_MAP_COUNT;
    al.commonattr = ATTR_CMN_RETURNED_ATTRS;
    al.volattr = ATTR_VOL_INFO | ATTR_VOL_UUID;
    struct { uint32_t length; attribute_set_t returned; unsigned char uuid[16]; } __attribute__((aligned(4), packed)) b;
    memset(&b, 0, sizeof b);
    if (getattrlist(path, &al, &b, sizeof b, FSOPT_NOFOLLOW) != 0) return 0;
    if (!(b.returned.volattr & ATTR_VOL_UUID) || b.length < sizeof b) return 0;
    int nonzero = 0;
    for (int i = 0; i < 16; i++) if (b.uuid[i]) nonzero = 1;
    if (!nonzero) return 0;
    const unsigned char *u = b.uuid;
    int n = snprintf(out, cap, "%02X%02X%02X%02X-%02X%02X-%02X%02X-%02X%02X-%02X%02X%02X%02X%02X%02X",
                     u[0], u[1], u[2], u[3], u[4], u[5], u[6], u[7], u[8], u[9], u[10], u[11], u[12], u[13], u[14], u[15]);
    return n > 0 && (size_t)n < cap;
}
// The cache key: the volume's UUID ("/volume/<UUID>"), else the mount key of common/DesktopVolumes.h (15's userfsd mounts, where
// the folder is the label, not a UUID: "/volume/15:<label>:<scheme>:<total>").
static inline int MSBDDSVolumeKey(const char *mountPath, const char *source, uint64_t totalBytes, char *out, size_t cap) {
    char norm[PATH_MAX];
    if (!MSBDDSNormMountPath(mountPath, norm, sizeof norm) || !out || cap < 16) return 0;
    char uuid[40];
    if (MSBDDSVolumeUUID(norm, uuid, sizeof uuid)) {
        int n = snprintf(out, cap, "%s%s", MSBD_VOL_KEY_PREFIX, uuid);
        return n > 0 && (size_t)n < cap;
    }
    return MSBDVolKeyForMount(0, norm, source, NULL, totalBytes, out, cap);
}

// ---- connected drives from the mount table --------------------------------------------------------------------------------------
typedef struct {
    char mount[PATH_MAX];            // standard spelling (/var/mobile/Library/LiveFiles/<provider>/<volume>)
    char source[MSBD_DS_SOURCE_MAX]; // the mount's source, as the kernel gives it
    uint32_t fsid0, fsid1;
    uint64_t totalBytes, freeBytes, usedBytes;
} MSBDDSDrive;
// The volume key for a live mount entry, verified against statfs's fsid so an unmounted stub directory cannot report the iPad's
// Data volume UUID. 0 if the drive is no longer mounted at that fsid.
static inline int MSBDDSVolumeKeyForDrive(const MSBDDSDrive *d, char *out, size_t cap) {
    if (!d || !out || cap < 16) return 0;
    struct statfs fs;
    if (statfs(d->mount, &fs) != 0) return 0;
    if ((uint32_t)fs.f_fsid.val[0] != d->fsid0 || (uint32_t)fs.f_fsid.val[1] != d->fsid1) return 0;
    return MSBDDSVolumeKey(d->mount, d->source, d->totalBytes, out, cap);
}
// The connected drives among n mount table entries, sorted by mount point: a drive's own mount point under LiveFiles with two
// components, a local disk source, not the root file system, not internal storage (disk0 / disk1). Returns how many were written.
static inline int MSBDDSDrivesFromMounts(const struct statfs *fs, int n, MSBDDSDrive *out, int max) {
    int count = 0;
    if (!fs || n <= 0 || !out || max <= 0) return 0;
    for (int i = 0; i < n && count < max; i++) {
        size_t ml = strnlen(fs[i].f_mntonname, sizeof fs[i].f_mntonname);
        if (ml == 0 || ml >= sizeof fs[i].f_mntonname || ml >= PATH_MAX) continue;
        char raw[PATH_MAX];
        memcpy(raw, fs[i].f_mntonname, ml); raw[ml] = 0;
        char norm[PATH_MAX];
        if (!MSBDDSNormMountPath(raw, norm, sizeof norm)) continue;
        if (fs[i].f_flags & MNT_ROOTFS) continue;
        if (!MSBDDSInLiveFiles(norm)) continue;
        size_t sl = strnlen(fs[i].f_mntfromname, sizeof fs[i].f_mntfromname);
        if (sl == 0 || sl >= sizeof fs[i].f_mntfromname || sl >= MSBD_DS_SOURCE_MAX) continue;
        char src[MSBD_DS_SOURCE_MAX];
        memcpy(src, fs[i].f_mntfromname, sl); src[sl] = 0;
        int num = 0;
        if (!MSBDDSLocalDiskNumber(src, &num) || MSBDDSIsInternalDiskNumber(num)) continue;
        MSBDDSDrive d; memset(&d, 0, sizeof d);
        strcpy(d.mount, norm);
        strcpy(d.source, src);
        d.fsid0 = (uint32_t)fs[i].f_fsid.val[0];
        d.fsid1 = (uint32_t)fs[i].f_fsid.val[1];
        uint64_t bs = fs[i].f_bsize ? (uint64_t)fs[i].f_bsize : 4096ULL;
        d.totalBytes = (uint64_t)fs[i].f_blocks * bs;
        uint64_t rawFree = (uint64_t)fs[i].f_bavail * bs;
        d.freeBytes = rawFree > d.totalBytes ? d.totalBytes : rawFree;
        d.usedBytes = MSBDSIUsed((uint64_t)fs[i].f_blocks, (uint64_t)fs[i].f_bavail, bs);
        int at = count;
        while (at > 0 && strcmp(out[at - 1].mount, d.mount) > 0) { out[at] = out[at - 1]; at--; }
        out[at] = d;
        count++;
    }
    return count;
}
// Is this drive still mounted, as the same volume (mount point, fsid and source)?
static inline int MSBDDSDriveStillInMounts(const struct statfs *fs, int n, const MSBDDSDrive *d) {
    if (!fs || n <= 0 || !d) return 0;
    for (int i = 0; i < n; i++) {
        size_t ml = strnlen(fs[i].f_mntonname, sizeof fs[i].f_mntonname);
        if (ml == 0 || ml >= sizeof fs[i].f_mntonname) continue;
        char raw[PATH_MAX];
        if (ml >= sizeof raw) continue;
        memcpy(raw, fs[i].f_mntonname, ml); raw[ml] = 0;
        char norm[PATH_MAX];
        if (!MSBDDSNormMountPath(raw, norm, sizeof norm) || strcmp(norm, d->mount) != 0) continue;
        if ((uint32_t)fs[i].f_fsid.val[0] != d->fsid0 || (uint32_t)fs[i].f_fsid.val[1] != d->fsid1) continue;
        size_t sl = strnlen(fs[i].f_mntfromname, sizeof fs[i].f_mntfromname);
        if (sl == 0 || sl >= sizeof fs[i].f_mntfromname || sl >= MSBD_DS_SOURCE_MAX) continue;
        char src[MSBD_DS_SOURCE_MAX];
        memcpy(src, fs[i].f_mntfromname, sl); src[sl] = 0;
        if (strcmp(src, d->source) == 0) return 1;
    }
    return 0;
}
// The same against the live mount table (getfsstat). Fail closed on error: a drive whose mount table cannot be read is not present.
static inline int MSBDDSDriveStillMounted(const MSBDDSDrive *d) {
    int n = getfsstat(NULL, 0, MNT_NOWAIT);
    if (n < 0) return 0;
    n += 8;
    if (n > 1024) n = 1024;
    struct statfs *list = (struct statfs *)calloc((size_t)n, sizeof *list);
    if (!list) return 0;
    int got = getfsstat(list, (int)((size_t)n * sizeof *list), MNT_NOWAIT);
    int ok = got > 0 && MSBDDSDriveStillInMounts(list, got, d);
    free(list);
    return ok;
}

// ---- the flat-memory scan: kinds and largest top folders ------------------------------------------------------------------------
enum { kMSBDDSStateDone = 0, kMSBDDSStateUnreadable = 1, kMSBDDSStateCancelled = 2, kMSBDDSStateCapped = 3 };
enum { kMSBDDSCapNone = 0, kMSBDDSCapEntries = 1, kMSBDDSCapTime = 2, kMSBDDSCapMemory = 3, kMSBDDSCapDepth = 4, kMSBDDSCapLayout = 5 };
enum { kMSBDDSVNon = 0, kMSBDDSVReg = 1, kMSBDDSVDir = 2 };   // (ATTR_CMN_OBJTYPE values: enum vtype; <sys/vnode.h> is not in the iOS SDK)
typedef struct { char name[MSBD_DS_NAME_MAX]; uint64_t bytes; } MSBDDSTop;
typedef struct {
    uint64_t kinds[kMSBDDSKindCount];
    uint64_t totalBytes;        // (the sum of the kinds: regular files' allocated blocks counted once each)
    uint64_t entries, unreadable, topsOmitted;
    int topCount;
    MSBDDSTop tops[MSBD_DS_MAX_TOP];   // (largest first; up to MSBD_DS_MAX_TOP largest top-level folders, never a name below them)
    int state;
    int cap;                    // (kMSBDDSCap* when state is Capped)
} MSBDDSResult;
static inline double MSBDDSNow(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return (double)t.tv_sec + (double)t.tv_nsec / 1e9; }

// Memory-guarded 8-byte open-addressing set for hard links (dev, fileid) and APFS clone ids.
// Returns 1 if new (now inserted), 0 if already seen, -1 if memory guard or allocation failed.
typedef struct { uint64_t *keys; size_t cap, n; } MSBDDSIdSet;
static inline uint64_t MSBDDSMix(uint64_t d, uint64_t i) {
    uint64_t k = i * 0x9E3779B97F4A7C15ULL ^ (d + 0x632BE59BD9B4E019ULL) * 0xC2B2AE3D27D4EB4FULL;
    k ^= k >> 31;
    return k ? k : 1;
}
static inline int MSBDDSIdSetAdd(MSBDDSIdSet *s, uint64_t d, uint64_t i, int (*memOK)(uint64_t more, void *ctx), void *memCtx) {
    if (!i) return 1;
    if ((s->n + 1) * 2 > s->cap) {
        size_t nc = s->cap ? s->cap * 2 : 512;
        if (memOK && !memOK((uint64_t)nc * sizeof(uint64_t), memCtx)) return -1;
        uint64_t *nk = (uint64_t *)calloc(nc, sizeof *nk);
        if (!nk) return -1;
        for (size_t k = 0; k < s->cap; k++) if (s->keys[k]) {
            size_t h = (size_t)(s->keys[k] & (nc - 1));
            while (nk[h]) h = (h + 1) & (nc - 1);
            nk[h] = s->keys[k];
        }
        free(s->keys); s->keys = nk; s->cap = nc;
    }
    uint64_t key = MSBDDSMix(d, i);
    size_t h = (size_t)(key & (s->cap - 1));
    while (s->keys[h]) { if (s->keys[h] == key) return 0; h = (h + 1) & (s->cap - 1); }
    s->keys[h] = key; s->n++;
    return 1;
}

// Keeps the MSBD_DS_MAX_TOP largest top-level folders (tie-break: lexicographically earlier name).
static inline void MSBDDSTopInsert(MSBDDSResult *r, const char *name, uint64_t bytes) {
    if (!r || !name || !*name) return;
    if (r->topCount < MSBD_DS_MAX_TOP) {
        MSBDDSTop *tp = &r->tops[r->topCount++];
        snprintf(tp->name, sizeof tp->name, "%s", name);
        tp->bytes = bytes;
        return;
    }
    r->topsOmitted++;
    int minIdx = 0;
    for (int i = 1; i < r->topCount; i++) {
        if (r->tops[i].bytes < r->tops[minIdx].bytes
            || (r->tops[i].bytes == r->tops[minIdx].bytes && strcmp(r->tops[i].name, r->tops[minIdx].name) > 0)) {
            minIdx = i;
        }
    }
    if (bytes > r->tops[minIdx].bytes || (bytes == r->tops[minIdx].bytes && strcmp(name, r->tops[minIdx].name) < 0)) {
        snprintf(r->tops[minIdx].name, sizeof r->tops[minIdx].name, "%s", name);
        r->tops[minIdx].bytes = bytes;
    }
}

// APFS private size, clone id and extended flags of one file relative to dfd; 0 when unavailable (non-APFS or error).
typedef struct __attribute__((aligned(4), packed)) { uint32_t len; attribute_set_t ret; off_t priv; uint64_t cid; uint64_t flags; } MSBDDSXBuf;
static inline int MSBDDSFileFactsAt(int dfd, const char *name, uint64_t *priv, uint64_t *cid, uint64_t *flags) {
    struct attrlist al; memset(&al, 0, sizeof al);
    al.bitmapcount = ATTR_BIT_MAP_COUNT; al.commonattr = ATTR_CMN_RETURNED_ATTRS;
    al.forkattr = ATTR_CMNEXT_PRIVATESIZE | ATTR_CMNEXT_CLONEID | ATTR_CMNEXT_EXT_FLAGS;
    MSBDDSXBuf b; memset(&b, 0, sizeof b);
    if (getattrlistat(dfd, name, &al, &b, sizeof b, FSOPT_NOFOLLOW | FSOPT_ATTR_CMN_EXTENDED) != 0) return 0;
    if (b.len < sizeof b || (b.ret.forkattr & al.forkattr) != al.forkattr) return 0;
    *priv = b.priv > 0 ? (uint64_t)b.priv : 0; *cid = b.cid; *flags = b.flags;
    return 1;
}

typedef struct {
    const char *name;
    uint32_t err, type, mnt, links;
    int32_t dev;
    uint64_t fileid, alloc, priv, cid, flags;
    int hasDev, hasAlloc, hasExt, hasPriv;
} MSBDDSBulkEntry;
static inline void MSBDDSBulkList(struct attrlist *al, int ext) {
    memset(al, 0, sizeof *al);
    al->bitmapcount = ATTR_BIT_MAP_COUNT;
    al->commonattr = ATTR_CMN_RETURNED_ATTRS | ATTR_CMN_NAME | ATTR_CMN_DEVID | ATTR_CMN_OBJTYPE | ATTR_CMN_FILEID | ATTR_CMN_ERROR;
    al->dirattr = ATTR_DIR_MOUNTSTATUS;
    al->fileattr = ATTR_FILE_LINKCOUNT | ATTR_FILE_ALLOCSIZE;
    al->forkattr = ext ? (ATTR_CMNEXT_CLONEID | ATTR_CMNEXT_EXT_FLAGS) : 0;
}
static inline int MSBDDSBulkParse(const char *e, const char *end, MSBDDSBulkEntry *o) {
    memset(o, 0, sizeof *o);
    o->type = kMSBDDSVNon; o->links = 1;
    uint32_t len = 0;
    if (end - e < 4) return 0;
    memcpy(&len, e, 4);
    if (len < 4 || (long)len > end - e) return 0;
    const char *p = e + 4, *lim = e + len;
    #define DS_TAKE(dst, n) do { if (lim - p < (long)(n)) return 0; memcpy((dst), p, (n)); p += (n); } while (0)
    attribute_set_t ret; DS_TAKE(&ret, sizeof ret);
    if (ret.commonattr & ATTR_CMN_ERROR) { DS_TAKE(&o->err, 4); if (!o->err) o->err = EIO; return (int)len; }
    if (!(ret.commonattr & ATTR_CMN_NAME)) return 0;
    attrreference_t nm; const char *nmAt = p; DS_TAKE(&nm, sizeof nm);
    if (nm.attr_dataoffset < 0 || nm.attr_length < 2 || nmAt + nm.attr_dataoffset + nm.attr_length > lim || nmAt[nm.attr_dataoffset + nm.attr_length - 1]) return 0;
    o->name = nmAt + nm.attr_dataoffset;
    if (ret.commonattr & ATTR_CMN_DEVID) { DS_TAKE(&o->dev, 4); o->hasDev = 1; }
    if (ret.commonattr & ATTR_CMN_OBJTYPE) DS_TAKE(&o->type, 4);
    if (ret.commonattr & ATTR_CMN_FILEID) DS_TAKE(&o->fileid, 8);
    if (ret.dirattr & ATTR_DIR_MOUNTSTATUS) DS_TAKE(&o->mnt, 4);
    if (ret.fileattr & ATTR_FILE_LINKCOUNT) DS_TAKE(&o->links, 4);
    if (ret.fileattr & ATTR_FILE_ALLOCSIZE) { off_t v = 0; DS_TAKE(&v, 8); o->alloc = v > 0 ? (uint64_t)v : 0; o->hasAlloc = 1; }
    if (ret.forkattr & ATTR_CMNEXT_PRIVATESIZE) { off_t v = 0; DS_TAKE(&v, 8); o->priv = v > 0 ? (uint64_t)v : 0; o->hasPriv = 1; }
    if (ret.forkattr & ATTR_CMNEXT_CLONEID) DS_TAKE(&o->cid, 8);
    if (ret.forkattr & ATTR_CMNEXT_EXT_FLAGS) DS_TAKE(&o->flags, 8);
    uint32_t want = ATTR_CMNEXT_CLONEID | ATTR_CMNEXT_EXT_FLAGS;
    o->hasExt = (ret.forkattr & want) == want;
    if (!(ret.commonattr & ATTR_CMN_OBJTYPE)) return 0;
    #undef DS_TAKE
    return (int)len;
}

typedef struct { int fd, left; char *buf, *cur; } MSBDDSLevel;

// Flat-memory iterative getattrlistbulk walk of root (never through a symlink, never across a mount point).
// Adds each regular file's allocated bytes to its kind and to the top-level folder it lies under.
// `cancelled` (may be NULL) stops at once; `memOK` (may be NULL) checks footprint every 1024 entries and before set growth.
// Writes result into *out (no large return-by-value stack copy).
static inline void MSBDDSScanVolumeEx(const char *root, uint64_t maxEntries, double maxSeconds, int maxDepth,
                                      int (*cancelled)(void *ctx), void *cancelCtx,
                                      int (*memOK)(uint64_t more, void *ctx), void *memCtx, MSBDDSResult *out) {
    if (!out) return;
    memset(out, 0, sizeof *out);
    out->state = kMSBDDSStateUnreadable;
    if (!root || !*root) return;
    if (!maxEntries) maxEntries = MSBD_DS_MAX_ENTRIES;
    if (!(maxSeconds > 0)) maxSeconds = MSBD_DS_MAX_SECONDS;
    if (maxDepth <= 0 || maxDepth > MSBD_DS_MAX_DEPTH) maxDepth = MSBD_DS_MAX_DEPTH;
    int rfd = open(root, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
    struct stat rst;
    if (rfd < 0 || fstat(rfd, &rst) != 0 || !S_ISDIR(rst.st_mode)) { if (rfd >= 0) close(rfd); return; }
    if (memOK && !memOK((uint64_t)(maxDepth + 1) * sizeof(MSBDDSLevel), memCtx)) {
        close(rfd); out->state = kMSBDDSStateCapped; out->cap = kMSBDDSCapMemory; return;
    }
    MSBDDSLevel *lv = (MSBDDSLevel *)calloc((size_t)(maxDepth + 1), sizeof *lv);
    if (!lv) { close(rfd); out->state = kMSBDDSStateCapped; out->cap = kMSBDDSCapMemory; return; }
    for (int i = 0; i <= maxDepth; i++) lv[i].fd = -1;
    MSBDDSIdSet links = { NULL, 0, 0 }, clones = { NULL, 0, 0 };
    double t0 = MSBDDSNow();
    int depth = 0, extBulkOK = 1, extPerFileOK = 1, haveTop = 0;
    char curTopName[MSBD_DS_NAME_MAX] = "";
    uint64_t curTopBytes = 0;
    lv[0].fd = rfd;
    out->state = kMSBDDSStateDone;
    struct attrlist al;

    while (depth >= 0 && out->state == kMSBDDSStateDone) {
        if (cancelled && cancelled(cancelCtx)) { out->state = kMSBDDSStateCancelled; break; }
        MSBDDSLevel *L = &lv[depth];
        if (L->left <= 0) {
            if (!L->buf) {
                if (memOK && !memOK(MSBD_DS_BULK_BUF, memCtx)) { out->state = kMSBDDSStateCapped; out->cap = kMSBDDSCapMemory; break; }
                L->buf = (char *)malloc(MSBD_DS_BULK_BUF);
                if (!L->buf) { out->state = kMSBDDSStateCapped; out->cap = kMSBDDSCapMemory; break; }
            }
            int n = -1;
            if (extBulkOK) {
                MSBDDSBulkList(&al, 1);
                n = getattrlistbulk(L->fd, &al, L->buf, MSBD_DS_BULK_BUF, FSOPT_ATTR_CMN_EXTENDED);
                if (n < 0 && (errno == EINVAL || errno == ENOTSUP)) extBulkOK = 0;
            }
            if (!extBulkOK) {
                MSBDDSBulkList(&al, 0);
                n = getattrlistbulk(L->fd, &al, L->buf, MSBD_DS_BULK_BUF, 0);
            }
            if (n <= 0) {
                if (n < 0) {
                    if (depth == 0 && out->entries == 0) { out->state = kMSBDDSStateUnreadable; break; }
                    out->unreadable++;
                }
                close(L->fd); L->fd = -1; L->left = 0;
                if (depth == 1 && haveTop) { MSBDDSTopInsert(out, curTopName, curTopBytes); haveTop = 0; curTopName[0] = 0; curTopBytes = 0; }
                depth--;
                continue;
            }
            L->left = n; L->cur = L->buf;
        }
        MSBDDSBulkEntry e;
        int used = MSBDDSBulkParse(L->cur, L->buf + MSBD_DS_BULK_BUF, &e);
        if (!used) { out->state = kMSBDDSStateCapped; out->cap = kMSBDDSCapLayout; break; }
        L->cur += used; L->left--;
        if (e.name && e.name[0] == '.' && (e.name[1] == 0 || (e.name[1] == '.' && e.name[2] == 0))) continue;
        out->entries++;
        if (out->entries > maxEntries) { out->state = kMSBDDSStateCapped; out->cap = kMSBDDSCapEntries; break; }
        if ((out->entries & 63) == 0 && MSBDDSNow() - t0 > maxSeconds) { out->state = kMSBDDSStateCapped; out->cap = kMSBDDSCapTime; break; }
        if ((out->entries & 1023) == 0 && memOK && !memOK(0, memCtx)) { out->state = kMSBDDSStateCapped; out->cap = kMSBDDSCapMemory; break; }
        if (e.err) { out->unreadable++; continue; }
        if (e.type == kMSBDDSVDir) {
            if (e.mnt & DIR_MNTSTATUS_MNTPOINT) continue;
            if (depth + 1 > maxDepth) { out->state = kMSBDDSStateCapped; out->cap = kMSBDDSCapDepth; break; }
            int cfd = openat(L->fd, e.name, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
            struct stat cst;
            if (cfd < 0 || fstat(cfd, &cst) != 0) {
                if (cfd >= 0) close(cfd);
                out->unreadable++;
                if (depth == 0) MSBDDSTopInsert(out, e.name, 0);   // (unreadable top folder: name with 0 bytes)
                continue;
            }
            if (cst.st_dev != rst.st_dev) { close(cfd); continue; }   // (another volume mounted inside: never entered)
            if (depth == 0) {
                snprintf(curTopName, sizeof curTopName, "%s", e.name);
                curTopBytes = 0; haveTop = 1;
            }
            depth++;
            lv[depth].fd = cfd; lv[depth].left = 0; lv[depth].cur = NULL;
            continue;
        }
        if (e.type != kMSBDDSVReg) continue;   // (regular files only: symlinks, FIFOs, sockets, devices skipped)
        uint64_t alloc = e.alloc;
        if (!e.hasAlloc) {
            struct stat fst;
            if (fstatat(L->fd, e.name, &fst, AT_SYMLINK_NOFOLLOW) != 0 || !S_ISREG(fst.st_mode)) continue;
            alloc = fst.st_blocks > 0 ? (uint64_t)fst.st_blocks * 512ULL : 0;
        }
        if (e.links > 1) {
            int added = MSBDDSIdSetAdd(&links, (uint64_t)(uint32_t)(e.hasDev ? e.dev : rst.st_dev), e.fileid, memOK, memCtx);
            if (added < 0) { out->state = kMSBDDSStateCapped; out->cap = kMSBDDSCapMemory; break; }
            if (!added) continue;
        }
        if (alloc >= MSBD_SI_MIN_CLONECHECK) {
            uint64_t priv = e.priv, cid = e.cid, fl = e.flags;
            int have = e.hasExt, havePriv = e.hasPriv;
            if (!have && extPerFileOK) {
                have = havePriv = MSBDDSFileFactsAt(L->fd, e.name, &priv, &cid, &fl);
                if (!have) extPerFileOK = 0;   // (non-APFS volume such as exFAT/FAT: stop per-file clone queries for this walk)
            }
            if (have) {
                int first = 1;
                if ((fl & MSBD_SI_EF_MAY_SHARE) && cid) {
                    int added = MSBDDSIdSetAdd(&clones, ~0ULL, cid, memOK, memCtx);
                    if (added < 0) { out->state = kMSBDDSStateCapped; out->cap = kMSBDDSCapMemory; break; }
                    first = added;
                }
                if (!first && !havePriv && !(fl & MSBD_SI_EF_PURGEABLE)) {
                    uint64_t c2 = 0, f2 = 0;
                    if (!MSBDDSFileFactsAt(L->fd, e.name, &priv, &c2, &f2)) priv = alloc;
                }
                alloc = MSBDSIFileBytes(alloc, 1, priv, fl, first);
            }
        }
        int k = MSBDDSKindForName(e.name);
        out->kinds[k] += alloc;
        out->totalBytes += alloc;
        if (depth >= 1 && haveTop) curTopBytes += alloc;
    }

    for (int i = 0; i <= maxDepth; i++) {
        if (lv[i].fd >= 0) close(lv[i].fd);
        free(lv[i].buf);
    }
    free(lv);
    free(links.keys);
    free(clones.keys);

    if (out->state == kMSBDDSStateDone) {
        for (int i = 1; i < out->topCount; i++) {   // (largest first; same size: by name)
            MSBDDSTop key = out->tops[i]; int j = i - 1;
            while (j >= 0 && (out->tops[j].bytes < key.bytes || (out->tops[j].bytes == key.bytes && strcmp(out->tops[j].name, key.name) > 0))) {
                out->tops[j + 1] = out->tops[j]; j--;
            }
            out->tops[j + 1] = key;
        }
    }
}
static inline MSBDDSResult MSBDDSScanVolume(const char *root, uint64_t maxEntries, double maxSeconds,
                                            int (*cancelled)(void *ctx), void *ctx) {
    MSBDDSResult r;
    MSBDDSScanVolumeEx(root, maxEntries, maxSeconds, 0, cancelled, ctx, NULL, NULL, &r);
    return r;
}

// ---- the cache: one completed breakdown per volume key (volume UUID), invalidated when volume figures or root mtime move --------
#define MSBD_DS_CACHE_MAX 8
typedef struct {
    char key[MSBD_DS_KEY_MAX];
    MSBDDSResult *result;
    double usedAt;
    uint64_t totalBytes, usedBytes;
    int64_t rootMtimeSec, rootMtimeNsec;
    int hasStamp;
} MSBDDSCacheSlot;
typedef struct { MSBDDSCacheSlot slots[MSBD_DS_CACHE_MAX]; int count; } MSBDDSCache;
static inline int MSBDDSCacheKeyOK(const char *key) { return key && key[0] && strlen(key) < MSBD_DS_KEY_MAX; }
// The breakdown kept for key, or NULL; touches its last use.
static inline const MSBDDSResult *MSBDDSCacheGet(MSBDDSCache *c, const char *key, double now) {
    if (!c || !MSBDDSCacheKeyOK(key)) return NULL;
    for (int i = 0; i < c->count; i++) if (strcmp(c->slots[i].key, key) == 0) {
        c->slots[i].usedAt = now;
        return c->slots[i].result;
    }
    return NULL;
}
// The breakdown kept for key only if the volume's statfs totals and root mtime still match; NULL if absent or stale.
static inline const MSBDDSResult *MSBDDSCacheGetFresh(MSBDDSCache *c, const char *key, uint64_t totalBytes, uint64_t usedBytes,
                                                      int64_t mtimeSec, int64_t mtimeNsec, double now) {
    if (!c || !MSBDDSCacheKeyOK(key)) return NULL;
    for (int i = 0; i < c->count; i++) if (strcmp(c->slots[i].key, key) == 0) {
        MSBDDSCacheSlot *sl = &c->slots[i];
        if (!sl->hasStamp || sl->totalBytes != totalBytes || sl->usedBytes != usedBytes
            || sl->rootMtimeSec != mtimeSec || sl->rootMtimeNsec != mtimeNsec) return NULL;
        sl->usedAt = now;
        return sl->result;
    }
    return NULL;
}
// Keeps r for key (optionally with volume freshness stamp); only a completed scan (Done) is cached. Replaces the key's old result;
// at MSBD_DS_CACHE_MAX, the least recently used goes. 1: kept, 0: not cached (not Done, bad key, no memory).
static inline int MSBDDSCachePutStamped(MSBDDSCache *c, const char *key, int hasStamp, uint64_t totalBytes, uint64_t usedBytes,
                                        int64_t mtimeSec, int64_t mtimeNsec, const MSBDDSResult *r, double now) {
    if (!c || !r || r->state != kMSBDDSStateDone || !MSBDDSCacheKeyOK(key)) return 0;
    MSBDDSResult *copy = (MSBDDSResult *)malloc(sizeof *copy);
    if (!copy) return 0;
    *copy = *r;
    int at = -1;
    for (int i = 0; i < c->count; i++) if (strcmp(c->slots[i].key, key) == 0) { at = i; break; }
    if (at < 0) {
        if (c->count < MSBD_DS_CACHE_MAX) at = c->count++;
        else {
            at = 0;
            for (int i = 1; i < c->count; i++) if (c->slots[i].usedAt < c->slots[at].usedAt) at = i;
            free(c->slots[at].result);
        }
    } else free(c->slots[at].result);
    strcpy(c->slots[at].key, key);
    c->slots[at].result = copy;
    c->slots[at].usedAt = now;
    c->slots[at].hasStamp = hasStamp;
    c->slots[at].totalBytes = totalBytes;
    c->slots[at].usedBytes = usedBytes;
    c->slots[at].rootMtimeSec = mtimeSec;
    c->slots[at].rootMtimeNsec = mtimeNsec;
    return 1;
}
static inline int MSBDDSCachePut(MSBDDSCache *c, const char *key, const MSBDDSResult *r, double now) {
    return MSBDDSCachePutStamped(c, key, 0, 0, 0, 0, 0, r, now);
}
static inline int MSBDDSCachePutFresh(MSBDDSCache *c, const char *key, uint64_t totalBytes, uint64_t usedBytes,
                                      int64_t mtimeSec, int64_t mtimeNsec, const MSBDDSResult *r, double now) {
    return MSBDDSCachePutStamped(c, key, 1, totalBytes, usedBytes, mtimeSec, mtimeNsec, r, now);
}
static inline void MSBDDSCacheDrop(MSBDDSCache *c, const char *key) {
    if (!c || !key) return;
    for (int i = 0; i < c->count; i++) if (strcmp(c->slots[i].key, key) == 0) {
        free(c->slots[i].result);
        c->slots[i] = c->slots[c->count - 1];
        c->slots[c->count - 1].result = NULL;
        c->count--;
        return;
    }
}
// Drops every entry whose key is not among the present ones (a drive that is no longer mounted).
static inline void MSBDDSCachePrune(MSBDDSCache *c, const char *const *present, int n) {
    if (!c) return;
    for (int i = 0; i < c->count; ) {
        int keep = 0;
        for (int j = 0; j < n; j++) if (present && present[j] && strcmp(c->slots[i].key, present[j]) == 0) { keep = 1; break; }
        if (keep) { i++; continue; }
        free(c->slots[i].result);
        c->slots[i] = c->slots[c->count - 1];
        c->slots[c->count - 1].result = NULL;
        c->count--;
    }
}
static inline void MSBDDSCacheFree(MSBDDSCache *c) {
    if (!c) return;
    for (int i = 0; i < c->count; i++) { free(c->slots[i].result); c->slots[i].result = NULL; }
    c->count = 0;
}

// ---- Settings UI rules: iPadOS Eject eligibility and multi-TB segmented bar widths ---------------------------------------------
// Eject button on the drive's Storage page: offered on iPadOS 16 and later where StorageKit is present (15 has neither StorageKit
// nor DiskArbitration, so Eject is omitted cleanly there).
static inline int MSBDDSCanEjectForMajor(int majorVersion, int hasStorageKit) {
    return (majorVersion >= 16 && hasStorageKit) ? 1 : 0;
}
// Computes the 6 per-kind segment widths (in points) inside a bar of width `barWidth`. Every non-zero kind gets at least
// `minSegWidth` points (scaled down only if nonZero * minSegWidth > barWidth) so small files on a multi-terabyte drive still draw
// distinct colour slices while leaving unused capacity visibly free; zero-byte kinds always get 0 width. Returns total filled width.
static inline double MSBDDSBarSegments(uint64_t totalBytes, uint64_t usedBytes, const uint64_t kinds[kMSBDDSKindCount],
                                       double barWidth, double minSegWidth, double outWidths[kMSBDDSKindCount]) {
    if (!outWidths) return 0.0;
    for (int i = 0; i < kMSBDDSKindCount; i++) outWidths[i] = 0.0;
    if (!(barWidth > 0.0) || !kinds) return 0.0;
    if (!(minSegWidth >= 0.0)) minSegWidth = 0.0;
    uint64_t sum = 0;
    int nonZero = 0;
    for (int i = 0; i < kMSBDDSKindCount; i++) {
        if (kinds[i] > 0) {
            nonZero++;
            sum = (kinds[i] > UINT64_MAX - sum) ? UINT64_MAX : (sum + kinds[i]);
        }
    }
    if (nonZero == 0 || sum == 0) return 0.0;
    double effMin = minSegWidth;
    if ((double)nonZero * effMin > barWidth) effMin = barWidth / (double)nonZero;
    uint64_t effUsed = usedBytes > sum ? usedBytes : sum;
    double ratio = (totalBytes > 0) ? ((double)effUsed / (double)totalBytes) : 1.0;
    if (ratio < 0.0) ratio = 0.0;
    if (ratio > 1.0) ratio = 1.0;
    double fillW = barWidth * ratio;
    double minFill = (double)nonZero * effMin;
    if (fillW < minFill) fillW = minFill;
    if (fillW > barWidth) fillW = barWidth;

    int pinned[kMSBDDSKindCount] = { 0, 0, 0, 0, 0, 0 };
    double remW = fillW;
    uint64_t remBytes = sum;
    for (int pass = 0; pass < kMSBDDSKindCount; pass++) {
        int changed = 0;
        for (int i = 0; i < kMSBDDSKindCount; i++) {
            if (kinds[i] == 0 || pinned[i]) continue;
            double w = (remBytes > 0) ? (remW * ((double)kinds[i] / (double)remBytes)) : 0.0;
            if (w < effMin) {
                pinned[i] = 1;
                outWidths[i] = effMin;
                remW -= effMin;
                if (remW < 0.0) remW = 0.0;
                remBytes = (remBytes > kinds[i]) ? (remBytes - kinds[i]) : 0;
                changed = 1;
            }
        }
        if (!changed) break;
    }
    int unpinned = 0;
    for (int i = 0; i < kMSBDDSKindCount; i++) if (kinds[i] > 0 && !pinned[i]) unpinned++;
    for (int i = 0; i < kMSBDDSKindCount; i++) {
        if (kinds[i] == 0 || pinned[i]) continue;
        outWidths[i] = (remBytes > 0) ? (remW * ((double)kinds[i] / (double)remBytes))
                                      : (unpinned > 0 ? (remW / (double)unpinned) : 0.0);
    }
    return fillW;
}

#if DEBUG
// Debug-only root-owned synthetic drive descriptor (MSBD_SI_STATEDIR "/drive-fixture", 0 bytes in FINALPACKAGE=1 release builds):
// lets automated device tests exercise the Storage row, background scan, cache, mid-scan unplug cancel and Eject dry-run when the
// single USB-C port is occupied by power. Lines: <scanRoot>\n<label>\n<totalBytes>\n<usedBytes>\n<delayUsPerEntry>.
typedef struct {
    MSBDDSDrive drive;
    char key[MSBD_DS_KEY_MAX];
    char scanRoot[PATH_MAX];
    char label[128];
    unsigned int delayUs;
} MSBDDSDebugFixture;
static inline int MSBDDSDebugFixtureRead(MSBDDSDebugFixture *out) {
    if (!out) return 0;
    memset(out, 0, sizeof *out);
    const char *cfg = MSBD_SI_STATEDIR "/drive-fixture";
    struct stat st;
    if (lstat(cfg, &st) != 0 || !S_ISREG(st.st_mode) || st.st_uid != 0 || (st.st_mode & (S_IWGRP | S_IWOTH)) || st.st_size <= 0 || st.st_size > 2048) return 0;
    int fd = open(cfg, O_RDONLY | O_NOFOLLOW | O_CLOEXEC);
    if (fd < 0) return 0;
    char buf[2049];
    ssize_t n = read(fd, buf, sizeof buf - 1);
    close(fd);
    if (n <= 0) return 0;
    buf[n] = 0;
    char *save = NULL;
    char *l1 = strtok_r(buf, "\r\n", &save);
    char *l2 = l1 ? strtok_r(NULL, "\r\n", &save) : NULL;
    char *l3 = l2 ? strtok_r(NULL, "\r\n", &save) : NULL;
    char *l4 = l3 ? strtok_r(NULL, "\r\n", &save) : NULL;
    char *l5 = l4 ? strtok_r(NULL, "\r\n", &save) : NULL;
    if (!l1 || l1[0] != '/' || strlen(l1) >= PATH_MAX) return 0;
    struct stat dst;
    if (lstat(l1, &dst) != 0 || !S_ISDIR(dst.st_mode)) return 0;
    snprintf(out->scanRoot, sizeof out->scanRoot, "%s", l1);
    const char *rawLabel = (l2 && l2[0]) ? l2 : "External SSD";
    size_t k = 0;
    for (const char *p = rawLabel; *p && k + 1 < sizeof out->label; p++) {
        unsigned char ch = (unsigned char)*p;
        if (ch >= 32 && ch != '/' && ch != 127) out->label[k++] = (char)ch;
    }
    if (!k) strcpy(out->label, "External SSD");
    else out->label[k] = 0;
    uint64_t total = l3 ? strtoull(l3, NULL, 10) : 0;
    if (total < 1048576ULL) total = 2000398934016ULL;
    uint64_t used = l4 ? strtoull(l4, NULL, 10) : 0;
    if (used > total) used = total;
    unsigned long delay = l5 ? strtoul(l5, NULL, 10) : 0;
    if (delay > 500000UL) delay = 500000UL;
    out->delayUs = (unsigned int)delay;
    strcpy(out->drive.mount, "/var/mobile/Library/LiveFiles/com.apple.filesystems.userfsd/5D3A6E1C-0B7F-4C2B-9E61-2A8F0C1D4E77");
    snprintf(out->drive.source, sizeof out->drive.source, "exfat://disk9s1/%s", out->label);
    out->drive.fsid0 = 0x4D534244U;
    out->drive.fsid1 = 0x00000350U;
    out->drive.totalBytes = total;
    out->drive.usedBytes = used;
    out->drive.freeBytes = total - used;
    strcpy(out->key, "/volume/5D3A6E1C-0B7F-4C2B-9E61-2A8F0C1D4E77");
    return 1;
}
#endif
