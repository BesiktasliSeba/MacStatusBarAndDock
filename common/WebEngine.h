// WebEngine.h -- Web Apps (1.9.0, F9; WA3, review 270 R1): the web engine on the iPad. Decided 14 Dec: the first web
// app downloads the engine from Reynard's official release (checked against a fixed fingerprint), or reuses an installed Reynard's engine when
// it is exactly the pinned version (read only: nothing inside Reynard is ever written, signed or changed). Foundation, libc, zlib and
// CommonCrypto only, so the Mac test (tools/test-webengine.sh) runs this very code; the root tool (webapps/helper, msbdwebapp) is its only user
// on the iPad.
//
//  - The pin (Reynard's release, the fork's tools/sitemode/engine.lock): tag, asset, size, sha256, its official address. The app layer our package
//    ships is built from exactly that tag (no stable Swift ABI), so no other engine version can carry our web apps.
//  - Our own copy: downloaded into kMSBDWebEngineRoot/.partial/<tag>.tipa (resumed with an HTTP Range when a part is there), accepted only at the
//    pinned size and sha256 (anything else: the part is deleted, "download damaged"); then only the engine part of the tipa (its Frameworks
//    folder) is unpacked into <tag>.staging/ -- every name checked (no "..", no absolute path, no link), every file's sha256 against the
//    manifest our package ships (the official engine's 2,718 files (0.26.0), no file more, none missing) --, renamed to <tag>/ and the tipa deleted.
//    Our GeckoView (the app layer's) and our pref file (0-webapps.js) are put in afterwards, outside the official files' check.
//  - Room: before the download (what is left of it + the unpacked engine + 10 %) and again before the unpack; not enough: one sentence, nothing
//    half made (a part kept for a later resume is the only thing left).
//  - Reuse: com.minh-ton.Reynard at the pinned version AND every official engine file the same -- a file that is not code byte for byte, code
//    (Mach-O) by its code identity: the bytes before its signature with the signature's size fields zeroed, because TrollStore re-signs what it
//    installs. Then our own copy is made from Reynard's files instead of the download: copied (Reynard.app only read), each Mach-O signed ad
//    hoc again as the pinned tipa has it, the copy checked as a download is. Not links into Reynard: a web app is a platform binary and dyld
//    refuses to map a file TrollStore signed into it (device row 273, iPadOS 15.6.1). Once made, the copy does not depend on Reynard.
//  - The state (kMSBDWebEngineState, root's, mode 0644, read by Settings while its page is open): absent | downloading | verifying | unpacking |
//    ready | failed, with the bytes so far, the source (own | reynard) and the last error sentence. Nothing polls it at rest.
#pragma once
// (common/Texts.h: a translation, only in the parts Settings loads; everywhere else the text itself)
#ifndef TX
#define TX(english) (english)
#endif
#import <Foundation/Foundation.h>
#include <CommonCrypto/CommonDigest.h>
#include <zlib.h>
#include <mach-o/loader.h>
#include <mach-o/fat.h>
#include <sys/mount.h>
#include <sys/mman.h>
#include <libkern/OSByteOrder.h>
#include <sys/stat.h>
#include <fcntl.h>
#include <unistd.h>
#include <errno.h>
#include <string.h>
#include <limits.h>
#include "WebEngineAge.h"
#include "ShownWords.h"   // (MSBDShownHelperText)

// ---- the pin (Reynard's official release; the fork's tools/sitemode/engine.lock) --------------------------------------------------------------
#define kMSBDWebEngineTag           "0.26.0"
#define kMSBDWebEngineAsset         "Reynard-TrollStore.tipa"
#define kMSBDWebEngineSHA256        "ea7825dca6a2c1ffd2d653663f115aff924cf0fe29796949ae75909d7d00acb7"
#define kMSBDWebEngineURL           "https://github.com/minh-ton/reynard-browser/releases/download/" kMSBDWebEngineTag "/" kMSBDWebEngineAsset
#define kMSBDWebEngineZipPrefix     "Payload/Reynard.app/Frameworks/"
#define kMSBDReynardBundleID        "com.minh-ton.Reynard"
static const long long kMSBDWebEngineSize = 111444893LL;           // the tipa
static const long long kMSBDWebEngineUnpackedBytes = 294399745LL;  // its Frameworks folder, unpacked (the Mac test checks both against the tipa)
static const NSUInteger kMSBDWebEngineFileCount = 2718;            // the official engine's files (the manifest's lines)

// ---- places ---------------------------------------------------------------------------------------------------------------------------------
// Root's folder, outside every package-owned folder (dpkg would never remove a file it does not own): the prerm's msbdwebapp --uninstall-all
// deletes it. The package's own part of Web Apps (the app layer template, our GeckoView, the pref file, the manifests, the entitlements) is
// kMSBDWebAppsShare.
#define kMSBDWebEngineRoot          "/var/jb/var/lib/macstatusbaranddock/engine"
#define kMSBDWebEngineState         kMSBDWebEngineRoot "/state.plist"
#define kMSBDWebAppsShare           "/var/jb/usr/lib/MacStatusBarAndDock/WebApps"
#define kMSBDWebEngineOwnName       kMSBDWebEngineTag
#define kMSBDWebEngineReuseName     kMSBDWebEngineTag "-reynard"   // (only removed: the links-only overlay of a 1.9.0 test build)
#define kMSBDWebEnginePartialName   ".partial/" kMSBDWebEngineTag ".tipa"
#define kMSBDWebEngineStagingName   kMSBDWebEngineTag ".staging"

// ---- room ------------------------------------------------------------------------------------------------------------------------------------
// The room the next step needs: from `partialBytes` of the tipa already there, the rest of the download + the unpacked engine + 10 % of both;
// once the tipa is whole (partialBytes >= its size), the unpacked engine + 10 %. Overflow-safe for any partialBytes.
// (MSBDWebEngineRoomFor: the same for another tipa size and unpacked size -- the Mac test's stand-in engine.)
static inline long long MSBDWebEngineRoomFor(long long partialBytes, long long tipaBytes, long long unpackedBytes) {
    if (partialBytes < 0) partialBytes = 0;
    long long rest = partialBytes >= tipaBytes ? 0 : tipaBytes - partialBytes;
    long long base = rest + unpackedBytes;
    return base + base / 10;
}
static inline long long MSBDWebEngineRoomNeeded(long long partialBytes) { return MSBDWebEngineRoomFor(partialBytes, kMSBDWebEngineSize, kMSBDWebEngineUnpackedBytes); }
// Free bytes for an unprivileged writer where `path` is (statfs f_bavail: what the system keeps back is not counted), or -1.
static inline long long MSBDFreeBytesAt(const char *path) {
    struct statfs s;
    if (!path || statfs(path, &s) != 0) return -1;
    return (long long)s.f_bavail * (long long)s.f_bsize;
}

// ---- a resumed download's answer ------------------------------------------------------------------------------------------------------------
// A 206's Content-Range "bytes <first>-<last>/<size>" (or "/*": size unknown, *size = -1). NO for anything else (missing, another unit, a range
// that is not first <= last, numbers that are not plain digits). The tool appends a 206 only when *first is exactly the bytes it has (review 282
// W11: a proxy that answers another range would otherwise be appended and the whole download thrown away by the sha256 check).
static inline BOOL MSBDWebEngineContentRange(NSString *header, long long *first, long long *last, long long *size) {
    if (first) *first = -1;
    if (last) *last = -1;
    if (size) *size = -1;
    if (![header isKindOfClass:[NSString class]]) return NO;
    NSString *h = [header stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
    if (![h.lowercaseString hasPrefix:@"bytes "]) return NO;
    h = [[h substringFromIndex:6] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
    NSArray *slash = [h componentsSeparatedByString:@"/"], *dash = slash.count == 2 ? [slash[0] componentsSeparatedByString:@"-"] : nil;
    if (dash.count != 2) return NO;
    NSCharacterSet *notDigit = [[NSCharacterSet characterSetWithCharactersInString:@"0123456789"] invertedSet];
    for (NSString *p in @[dash[0], dash[1]]) if (!p.length || p.length > 18 || [p rangeOfCharacterFromSet:notDigit].location != NSNotFound) return NO;
    long long a = [dash[0] longLongValue], b = [dash[1] longLongValue], t = -1;
    if (![slash[1] isEqual:@"*"]) {
        NSString *s = slash[1];
        if (!s.length || s.length > 18 || [s rangeOfCharacterFromSet:notDigit].location != NSNotFound) return NO;
        t = [s longLongValue];
        if (b >= t) return NO;
    }
    if (a > b) return NO;
    if (first) *first = a;
    if (last) *last = b;
    if (size) *size = t;
    return YES;
}

// ---- 314 (review 311 S3): what the download takes --------------------------------------------------------------------------------------------
// The sha256 pin already keeps any other file from being unpacked; these keep a wrong or endless answer from filling the iPad first.
// A redirect: to https only when the download began on https (a command-line tool has no App Transport Security to refuse a cleartext hop;
// the Mac test's own server is http, so a pin on http may stay on http), never another scheme, at most kMSBDWebEngineMaxRedirects (GitHub's
// release link uses 1).
#define kMSBDWebEngineMaxRedirects 5
static inline BOOL MSBDWebEngineRedirectOK(NSString *firstURL, NSURL *to, int redirectsSoFar) {
    if (redirectsSoFar < 0 || redirectsSoFar >= kMSBDWebEngineMaxRedirects || ![to isKindOfClass:[NSURL class]] || !to.host.length) return NO;
    NSString *s = to.scheme.lowercaseString, *f = [NSURL URLWithString:[firstURL isKindOfClass:[NSString class]] ? firstURL : @""].scheme.lowercaseString;
    if ([s isEqualToString:@"https"]) return YES;
    return [s isEqualToString:@"http"] && [f isEqualToString:@"http"];
}
// An answer's stated length (NSURLResponse expectedContentLength, -1 when it says none) for a body that starts at byte `have` of a `total`-byte
// pin: none, or exactly the rest.
static inline BOOL MSBDWebEngineLengthOK(long long expected, long long have, long long total) {
    if (expected < 0) return YES;
    return have >= 0 && have < total && expected == total - have;
}
// The next `len` bytes still fit in the pin after `have` (overflow-safe): a body without a stated length is cut where the pin ends.
static inline BOOL MSBDWebEngineChunkFits(long long have, long long len, long long total) {
    return have >= 0 && len >= 0 && have <= total && len <= total - have;
}
// A 206 appended to a part of `have` bytes: its Content-Range from exactly there to the pin's last byte, of the pinned size ("/*" is not).
static inline BOOL MSBDWebEngineRangeOK(NSString *header, long long have, long long total) {
    long long f = -1, l = -1, t = -1;
    return MSBDWebEngineContentRange(header, &f, &l, &t) && f == have && t == total && l == total - 1;
}

// ---- sha256 -----------------------------------------------------------------------------------------------------------------------------------
static inline void MSBDHexOf(const unsigned char *d, size_t n, char *out) {
    static const char *hx = "0123456789abcdef";
    for (size_t i = 0; i < n; i++) { out[2 * i] = hx[d[i] >> 4]; out[2 * i + 1] = hx[d[i] & 15]; }
    out[2 * n] = 0;
}
// sha256 of a whole file (no link followed), hex into out[65]. NO: not a regular file or not readable.
static inline BOOL MSBDSHA256File(const char *path, char out[65]) {
    int fd = open(path, O_RDONLY | O_NOFOLLOW | O_CLOEXEC);
    if (fd < 0) return NO;
    struct stat st;
    if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode)) { close(fd); return NO; }
    CC_SHA256_CTX c; CC_SHA256_Init(&c);
    static const size_t kBuf = 1 << 20;
    unsigned char *buf = malloc(kBuf);
    ssize_t n = 0; BOOL ok = buf != NULL;
    while (ok && (n = read(fd, buf, kBuf)) > 0) CC_SHA256_Update(&c, buf, (CC_LONG)n);
    if (n < 0) ok = NO;
    free(buf); close(fd);
    unsigned char d[CC_SHA256_DIGEST_LENGTH]; CC_SHA256_Final(d, &c);
    if (ok) MSBDHexOf(d, sizeof d, out);
    return ok;
}

// ---- the manifest (our package's copy of the official engine's file list: "<sha256>  ./<path>" per line) ------------------------------------
// path -> sha256, every path relative ("./" taken away), checked: no "..", no absolute path, no empty part, 64 lowercase hex digits each, no path
// twice. nil + *why on anything else.
static inline BOOL MSBDWebEngineRelPathValid(NSString *rel) {
    if (![rel isKindOfClass:[NSString class]] || !rel.length || rel.length > 1024 || [rel hasPrefix:@"/"] || [rel hasSuffix:@"/"]) return NO;
    if ([rel rangeOfString:@"\\"].location != NSNotFound || [rel rangeOfCharacterFromSet:[NSCharacterSet controlCharacterSet]].location != NSNotFound) return NO;
    for (NSString *part in [rel componentsSeparatedByString:@"/"]) if (!part.length || [part isEqualToString:@"."] || [part isEqualToString:@".."]) return NO;
    return YES;
}
static inline NSDictionary<NSString *, NSString *> *MSBDWebEngineManifestFrom(NSString *text, NSString **why) {
    if (why) *why = nil;
    if (![text isKindOfClass:[NSString class]]) { if (why) *why = @"the engine's file list is missing"; return nil; }
    NSMutableDictionary *m = [NSMutableDictionary dictionary];
    for (NSString *line0 in [text componentsSeparatedByString:@"\n"]) {
        NSString *line = [line0 stringByTrimmingCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@"\r"]];
        if (!line.length) continue;
        if (line.length < 67 || [line characterAtIndex:64] != ' ') { if (why) *why = @"the engine's file list has a line it can't read"; return nil; }
        NSString *h = [line substringToIndex:64], *p = [[line substringFromIndex:65] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        if ([p hasPrefix:@"*"]) p = [p substringFromIndex:1];
        if ([p hasPrefix:@"./"]) p = [p substringFromIndex:2];
        for (NSUInteger i = 0; i < 64; i++) { unichar c = [h characterAtIndex:i]; if (!((c >= '0' && c <= '9') || (c >= 'a' && c <= 'f'))) { if (why) *why = @"the engine's file list has a line it can't read"; return nil; } }
        if (!MSBDWebEngineRelPathValid(p) || m[p]) { if (why) *why = @"the engine's file list names a file it can't name"; return nil; }
        m[p] = h;
    }
    if (!m.count) { if (why) *why = @"the engine's file list is empty"; return nil; }
    return m;
}

// ---- Mach-O code identity (what a re-signing leaves alone) ---------------------------------------------------------------------------------------
// One thin 64-bit slice at `base` (len bytes): sha256 of its header and load commands -- with LC_CODE_SIGNATURE's datasize and __LINKEDIT's
// filesize and vmsize zeroed, the only fields a new signature at the same place changes -- then every byte after the load commands up to the
// signature's start (the whole slice when it has none), zero bytes at that end left out. A signature that is the LAST load command counts as
// absent: the header is read with one command fewer and the command's place as the zero padding it was before (TrollStore signs, on install,
// the five executables the official engine ships unsigned, e.g. xpcshell: one load command more, __LINKEDIT longer, zero padding to 16 bytes,
// every other byte the same; device row 273, iPadOS 15.6.1, 15 Dec).
// 0: done; -1: not a slice this reads (no 64-bit header, commands out of bounds).
static inline int MSBDMachOSliceCodeID(const unsigned char *base, size_t len, CC_SHA256_CTX *c) {
    if (len < sizeof(struct mach_header_64)) return -1;
    struct mach_header_64 h; memcpy(&h, base, sizeof h);
    if (h.magic != MH_MAGIC_64) return -1;
    size_t cmdsEnd = sizeof h + (size_t)h.sizeofcmds;
    if (h.sizeofcmds > len || cmdsEnd > len) return -1;
    unsigned char *cmds = malloc(h.sizeofcmds ? h.sizeofcmds : 1);
    if (!cmds) return -1;
    memcpy(cmds, base + sizeof h, h.sizeofcmds);
    size_t sigOff = len, at = 0, sigAt = SIZE_MAX, sigSize = 0;
    for (uint32_t i = 0; i < h.ncmds; i++) {
        if (at + sizeof(struct load_command) > h.sizeofcmds) { free(cmds); return -1; }
        struct load_command lc; memcpy(&lc, cmds + at, sizeof lc);
        if (lc.cmdsize < sizeof lc || at + lc.cmdsize > h.sizeofcmds) { free(cmds); return -1; }
        if (lc.cmd == LC_CODE_SIGNATURE && lc.cmdsize >= sizeof(struct linkedit_data_command)) {
            struct linkedit_data_command l; memcpy(&l, cmds + at, sizeof l);
            if (l.dataoff < cmdsEnd || l.dataoff > len) { free(cmds); return -1; }
            sigOff = l.dataoff;
            l.datasize = 0; memcpy(cmds + at, &l, sizeof l);
            if (i + 1 == h.ncmds) { sigAt = at; sigSize = lc.cmdsize; }
        } else if (lc.cmd == LC_SEGMENT_64 && lc.cmdsize >= sizeof(struct segment_command_64)) {
            struct segment_command_64 s; memcpy(&s, cmds + at, sizeof s);
            if (strncmp(s.segname, SEG_LINKEDIT, sizeof s.segname) == 0) { s.filesize = 0; s.vmsize = 0; memcpy(cmds + at, &s, sizeof s); }
        }
        at += lc.cmdsize;
    }
    if (sigAt != SIZE_MAX && sigAt + sigSize == h.sizeofcmds) {   // (the signature last: read as if never there)
        struct mach_header_64 hn = h;
        hn.ncmds -= 1; hn.sizeofcmds -= (uint32_t)sigSize;
        static const unsigned char zero[64] = {0};
        CC_SHA256_Update(c, &hn, (CC_LONG)sizeof hn);
        CC_SHA256_Update(c, cmds, (CC_LONG)sigAt);
        for (size_t z = sigSize; z; ) { size_t n = MIN(z, sizeof zero); CC_SHA256_Update(c, zero, (CC_LONG)n); z -= n; }
    } else {
        CC_SHA256_Update(c, &h, (CC_LONG)sizeof h);
        CC_SHA256_Update(c, cmds, (CC_LONG)h.sizeofcmds);
    }
    free(cmds);
    size_t end = sigOff;   // (zero bytes at the end left out: codesign pads the file to a 16-byte boundary before a signature it adds)
    while (end > cmdsEnd && base[end - 1] == 0) end--;
    for (size_t p = cmdsEnd; p < end; ) { size_t n = MIN((size_t)1 << 24, end - p); CC_SHA256_Update(c, base + p, (CC_LONG)n); p += n; }
    return 0;
}
// The file is Mach-O (a thin 64-bit slice or a fat file). 1 yes, 0 no, -1 not readable.
static inline int MSBDIsMachO(const char *path) {
    int fd = open(path, O_RDONLY | O_NOFOLLOW | O_CLOEXEC);
    if (fd < 0) return -1;
    uint32_t m = 0;
    ssize_t n = read(fd, &m, sizeof m);
    close(fd);
    if (n != (ssize_t)sizeof m) return 0;
    return m == MH_MAGIC_64 || m == FAT_CIGAM || m == FAT_MAGIC || m == FAT_CIGAM_64 || m == FAT_MAGIC_64;
}
// The code identity of Mach-O bytes (a thin 64-bit slice or a fat file: each slice in order, with its cpu type), hex into out[65]. NO: not
// Mach-O this reads.
static inline BOOL MSBDMachOCodeIDBytes(const unsigned char *b, size_t len, char out[65]) {
    if (!b || len < 32) return NO;
    CC_SHA256_CTX c; CC_SHA256_Init(&c);
    BOOL ok = NO;
    uint32_t magic; memcpy(&magic, b, 4);
    if (magic == MH_MAGIC_64) ok = MSBDMachOSliceCodeID(b, len, &c) == 0;
    else if (magic == FAT_CIGAM || magic == FAT_MAGIC) {
        struct fat_header fh; memcpy(&fh, b, sizeof fh);
        uint32_t n = OSSwapBigToHostInt32(fh.nfat_arch);
        ok = n > 0 && n < 16 && sizeof fh + n * sizeof(struct fat_arch) <= len;
        for (uint32_t i = 0; ok && i < n; i++) {
            struct fat_arch fa; memcpy(&fa, b + sizeof fh + i * sizeof fa, sizeof fa);
            uint32_t off = OSSwapBigToHostInt32(fa.offset), sz = OSSwapBigToHostInt32(fa.size);
            int32_t cpu = (int32_t)OSSwapBigToHostInt32((uint32_t)fa.cputype), sub = (int32_t)OSSwapBigToHostInt32((uint32_t)fa.cpusubtype);
            if ((size_t)off + sz > len) { ok = NO; break; }
            CC_SHA256_Update(&c, &cpu, sizeof cpu); CC_SHA256_Update(&c, &sub, sizeof sub);
            ok = MSBDMachOSliceCodeID(b + off, sz, &c) == 0;
        }
    }
    if (!ok) return NO;
    unsigned char d[CC_SHA256_DIGEST_LENGTH]; CC_SHA256_Final(d, &c);
    MSBDHexOf(d, sizeof d, out);
    return YES;
}
// The same for a file (no link followed). NO: not Mach-O or not readable.
static inline BOOL MSBDMachOCodeID(const char *path, char out[65]) {
    int fd = open(path, O_RDONLY | O_NOFOLLOW | O_CLOEXEC);
    if (fd < 0) return NO;
    struct stat st;
    if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size < 32) { close(fd); return NO; }
    size_t len = (size_t)st.st_size;
    const unsigned char *b = mmap(NULL, len, PROT_READ, MAP_PRIVATE, fd, 0);
    close(fd);
    if (b == MAP_FAILED) return NO;
    BOOL ok = MSBDMachOCodeIDBytes(b, len, out);
    munmap((void *)b, len);
    return ok;
}
// The code identities file (our package's: "<code id>  ./<path>" for every Mach-O of the official engine), in MSBDWebEngineManifestFrom's form.

// ---- one engine folder against the manifest ------------------------------------------------------------------------------------------------------
// Every file of `manifest` is at `dir`/<path>: a regular file (`followLinks`: a link to one counts) whose
// sha256 is the manifest's -- or, for a path in `codeIDs` (Mach-O), whose code identity is codeIDs' (`codeByID`: the reuse check; NO: byte for
// byte, our own download). `extraAllowed`: paths that may also be there (our GeckoView and pref file), anything else there is a failure.
// `skip`: paths not compared (but they must exist), for the reuse check's re-sealed folder signature. YES, or NO + *why naming the first file.
static inline BOOL MSBDWebEngineDirMatches(const char *dir, NSDictionary<NSString *, NSString *> *manifest, NSDictionary<NSString *, NSString *> *codeIDs,
                                           BOOL codeByID, NSSet<NSString *> *skip, NSSet<NSString *> *extraAllowed, BOOL followLinks, BOOL checkExtras, NSString **why) {
    if (why) *why = nil;
    NSString *root = @(dir);
    for (NSString *rel in manifest) {
        NSString *p = [root stringByAppendingPathComponent:rel];
        struct stat st;
        if ((followLinks ? stat(p.fileSystemRepresentation, &st) : lstat(p.fileSystemRepresentation, &st)) != 0 || !S_ISREG(st.st_mode)) { if (why) *why = [NSString stringWithFormat:@"missing %@", rel]; return NO; }
        if ([skip containsObject:rel]) continue;
        char got[65] = {0};
        char real[PATH_MAX];
        const char *at = p.fileSystemRepresentation;
        if (followLinks) { if (!realpath(at, real)) { if (why) *why = [NSString stringWithFormat:@"unreadable %@", rel]; return NO; } at = real; }
        NSString *want = manifest[rel];
        if (codeByID && codeIDs[rel]) { want = codeIDs[rel]; if (!MSBDMachOCodeID(at, got)) { if (why) *why = [NSString stringWithFormat:@"not code %@", rel]; return NO; } }
        else if (!MSBDSHA256File(at, got)) { if (why) *why = [NSString stringWithFormat:@"unreadable %@", rel]; return NO; }
        if (strcmp(got, want.UTF8String) != 0) { if (why) *why = [NSString stringWithFormat:@"different %@", rel]; return NO; }
    }
    if (!checkExtras) return YES;
    NSDirectoryEnumerator *en = [[NSFileManager defaultManager] enumeratorAtPath:root];
    for (NSString *rel in en) {
        NSDictionary *a = en.fileAttributes;
        if ([a[NSFileType] isEqual:NSFileTypeDirectory]) continue;
        if (!manifest[rel] && ![extraAllowed containsObject:rel]) { if (why) *why = [NSString stringWithFormat:@"extra %@", rel]; return NO; }
    }
    return YES;
}

// ---- the zip reader (the tipa: stored or deflated entries, no zip64, no encryption) ---------------------------------------------------------------
// Unpacks every entry under `prefix` into `dest` (a new empty folder: O_EXCL, nothing written through a link), checking each name
// (MSBDWebEngineRelPathValid; a link entry refused), each file's size and CRC, and -- with `manifest` -- each file's sha256 as it is written
// (a file the manifest does not list, or one with another sha256: refused at once). `progress` gets the bytes written so far. Returns the number
// of files, or -1 with *why. The tipa itself is checked against the pin before this is called; these checks are a second line.
typedef void (^MSBDZipProgress)(long long written);
static inline uint16_t MSBDLE16(const unsigned char *p) { return (uint16_t)(p[0] | (p[1] << 8)); }
static inline uint32_t MSBDLE32(const unsigned char *p) { return (uint32_t)p[0] | ((uint32_t)p[1] << 8) | ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24); }
static inline BOOL MSBDMkdirs(NSString *root, NSString *relDir) {
    if (!relDir.length) return YES;
    NSString *cur = root;
    for (NSString *part in [relDir componentsSeparatedByString:@"/"]) {
        cur = [cur stringByAppendingPathComponent:part];
        struct stat st;
        if (lstat(cur.fileSystemRepresentation, &st) == 0) { if (!S_ISDIR(st.st_mode)) return NO; continue; }
        if (mkdir(cur.fileSystemRepresentation, 0755) != 0 && errno != EEXIST) return NO;
    }
    return YES;
}
static inline long MSBDZipExtract(const char *zipPath, const char *prefix, const char *dest, NSDictionary<NSString *, NSString *> *manifest,
                                  MSBDZipProgress progress, NSString **why) {
#define MSBD_ZX_FAIL(text) do { if (why) *why = (text); goto fail; } while (0)
    if (why) *why = nil;
    long files = 0; long long written = 0;
    unsigned char *inbuf = NULL, *outbuf = NULL;
    int fd = open(zipPath, O_RDONLY | O_NOFOLLOW | O_CLOEXEC), ofd = -1;
    const unsigned char *b = MAP_FAILED; size_t len = 0;
    NSString *root = @(dest);
    NSMutableSet *seen = [NSMutableSet set];
    if (fd < 0) { if (why) *why = @"the download can't be opened"; return -1; }
    struct stat st;
    if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size < 22) { close(fd); if (why) *why = @"the download is not a zip file"; return -1; }
    len = (size_t)st.st_size;
    b = mmap(NULL, len, PROT_READ, MAP_PRIVATE, fd, 0);
    close(fd); fd = -1;
    if (b == MAP_FAILED) { if (why) *why = @"the download can't be read"; return -1; }
    // the end record: its signature in the last 64 KB + 22 bytes, no disks, no zip64
    size_t eocd = SIZE_MAX;
    for (size_t i = len - 22 + 1; i-- > (len > 65557 ? len - 65557 : 0); ) if (MSBDLE32(b + i) == 0x06054b50) { eocd = i; break; }
    if (eocd == SIZE_MAX) MSBD_ZX_FAIL(@"the download is not a zip file");
    uint16_t disk = MSBDLE16(b + eocd + 4), cdDisk = MSBDLE16(b + eocd + 6), nHere = MSBDLE16(b + eocd + 8), nAll = MSBDLE16(b + eocd + 10);
    uint32_t cdSize = MSBDLE32(b + eocd + 12), cdOff = MSBDLE32(b + eocd + 16);
    if (disk || cdDisk || nHere != nAll || nAll == 0xFFFF || cdOff == 0xFFFFFFFF || cdSize == 0xFFFFFFFF) MSBD_ZX_FAIL(@"the download is a zip file this can't read");
    if ((size_t)cdOff + cdSize > eocd) MSBD_ZX_FAIL(@"the download is damaged");
    inbuf = malloc(1 << 20); outbuf = malloc(1 << 20);
    if (!inbuf || !outbuf) MSBD_ZX_FAIL(@"out of memory");
    size_t at = cdOff, plen = strlen(prefix);
    for (uint32_t e = 0; e < nAll; e++) {
        if (at + 46 > (size_t)cdOff + cdSize || MSBDLE32(b + at) != 0x02014b50) MSBD_ZX_FAIL(@"the download is damaged");
        uint16_t made = MSBDLE16(b + at + 4), flags = MSBDLE16(b + at + 8), method = MSBDLE16(b + at + 10);
        uint32_t crc = MSBDLE32(b + at + 16), csize = MSBDLE32(b + at + 20), usize = MSBDLE32(b + at + 24);
        uint16_t nlen = MSBDLE16(b + at + 28), xlen = MSBDLE16(b + at + 30), clen = MSBDLE16(b + at + 32);
        uint32_t eattr = MSBDLE32(b + at + 38), lho = MSBDLE32(b + at + 42);
        if (at + 46 + nlen + xlen + clen > (size_t)cdOff + cdSize) MSBD_ZX_FAIL(@"the download is damaged");
        NSString *name = [[NSString alloc] initWithBytes:b + at + 46 length:nlen encoding:NSUTF8StringEncoding];
        at += 46 + (size_t)nlen + xlen + clen;
        if (!name || nlen < plen || strncmp((const char *)b + at - xlen - clen - nlen, prefix, plen) != 0) continue;
        NSString *rel = [name substringFromIndex:plen];
        if (!rel.length) continue;
        BOOL isDir = [rel hasSuffix:@"/"];
        if (isDir) rel = [rel substringToIndex:rel.length - 1];
        if (!MSBDWebEngineRelPathValid(rel)) MSBD_ZX_FAIL(@"the download names a file it can't name");
        mode_t mode = (made >> 8) == 3 ? (mode_t)(eattr >> 16) : 0;
        if (mode && S_ISLNK(mode)) MSBD_ZX_FAIL(@"the download has a link in it");
        if (flags & 1) MSBD_ZX_FAIL(@"the download is encrypted");
        if (isDir || (mode && S_ISDIR(mode))) { if (!MSBDMkdirs(root, rel)) MSBD_ZX_FAIL(@"a folder can't be made"); continue; }
        if (csize == 0xFFFFFFFF || usize == 0xFFFFFFFF) MSBD_ZX_FAIL(@"the download is a zip file this can't read");
        if ([seen containsObject:rel]) MSBD_ZX_FAIL(@"the download names a file twice");
        [seen addObject:rel];
        NSString *want = manifest ? manifest[rel] : nil;
        if (manifest && !want) MSBD_ZX_FAIL(([NSString stringWithFormat:@"the download has a file the engine doesn't (%@)", rel]));
        if ((size_t)lho + 30 > len || MSBDLE32(b + lho) != 0x04034b50) MSBD_ZX_FAIL(@"the download is damaged");
        size_t data = (size_t)lho + 30 + MSBDLE16(b + lho + 26) + MSBDLE16(b + lho + 28);
        if (data + csize > len) MSBD_ZX_FAIL(@"the download is damaged");
        if (!MSBDMkdirs(root, [rel stringByDeletingLastPathComponent])) MSBD_ZX_FAIL(@"a folder can't be made");
        NSString *out = [root stringByAppendingPathComponent:rel];
        ofd = open(out.fileSystemRepresentation, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, (mode & 0111) ? 0755 : 0644);
        if (ofd < 0) MSBD_ZX_FAIL(([NSString stringWithFormat:@"a file can't be written (%d)", errno]));
        uLong c = crc32(0L, Z_NULL, 0); CC_SHA256_CTX sh; CC_SHA256_Init(&sh);
        long long outN = 0;
        BOOL wrote = YES;
        if (method == 0) {
            if (csize != usize) MSBD_ZX_FAIL(@"the download is damaged");
            for (size_t p = 0; p < csize && wrote; ) {
                size_t n = MIN((size_t)1 << 20, csize - p);
                c = crc32(c, b + data + p, (uInt)n); CC_SHA256_Update(&sh, b + data + p, (CC_LONG)n);
                wrote = write(ofd, b + data + p, n) == (ssize_t)n; p += n; outN += (long long)n;
            }
        } else if (method == 8) {
            z_stream z; memset(&z, 0, sizeof z);
            if (inflateInit2(&z, -MAX_WBITS) != Z_OK) MSBD_ZX_FAIL(@"out of memory");
            z.next_in = (Bytef *)(b + data); z.avail_in = 0;
            size_t fed = 0; int zr = Z_OK;
            while (zr != Z_STREAM_END && wrote) {
                if (z.avail_in == 0 && fed < csize) { size_t n = MIN((size_t)1 << 30, csize - fed); z.next_in = (Bytef *)(b + data + fed); z.avail_in = (uInt)n; fed += n; }
                z.next_out = outbuf; z.avail_out = 1 << 20;
                zr = inflate(&z, Z_NO_FLUSH);
                if (zr != Z_OK && zr != Z_STREAM_END) break;
                size_t got = (1 << 20) - z.avail_out;
                if (got) { c = crc32(c, outbuf, (uInt)got); CC_SHA256_Update(&sh, outbuf, (CC_LONG)got); wrote = write(ofd, outbuf, got) == (ssize_t)got; outN += (long long)got; }
                if (zr == Z_OK && got == 0 && z.avail_in == 0 && fed >= csize) { zr = Z_DATA_ERROR; break; }
            }
            inflateEnd(&z);
            if (zr != Z_STREAM_END) MSBD_ZX_FAIL(@"the download is damaged");
        } else MSBD_ZX_FAIL(@"the download is a zip file this can't read");
        if (!wrote || fsync(ofd) != 0) MSBD_ZX_FAIL(([NSString stringWithFormat:@"a file can't be written (%d)", errno]));
        close(ofd); ofd = -1;
        if (outN != (long long)usize || c != crc) MSBD_ZX_FAIL(@"the download is damaged");
        unsigned char d[CC_SHA256_DIGEST_LENGTH]; CC_SHA256_Final(d, &sh);
        char hex[65]; MSBDHexOf(d, sizeof d, hex);
        if (want && strcmp(hex, want.UTF8String) != 0) MSBD_ZX_FAIL(([NSString stringWithFormat:@"the download's %@ is not the engine's", rel]));
        files++; written += outN;
        if (progress) progress(written);
    }
    if (manifest && seen.count != manifest.count) MSBD_ZX_FAIL(@"the download lacks some of the engine's files");
    free(inbuf); free(outbuf);
    munmap((void *)b, len);
    return files;
fail:
    if (ofd >= 0) close(ofd);
    free(inbuf); free(outbuf);
    if (b != MAP_FAILED) munmap((void *)b, len);
    return -1;
#undef MSBD_ZX_FAIL
}

// ---- the state Settings reads ---------------------------------------------------------------------------------------------------------------
typedef NS_ENUM(int, MSBDWebEnginePhase) {
    MSBDWebEngineAbsent = 0, MSBDWebEngineDownloading = 1, MSBDWebEngineVerifying = 2, MSBDWebEngineUnpacking = 3, MSBDWebEngineReady = 4, MSBDWebEngineFailed = 5,
};
static inline NSString *MSBDWebEnginePhaseName(MSBDWebEnginePhase p) {
    switch (p) {
        case MSBDWebEngineAbsent: return @"absent";
        case MSBDWebEngineDownloading: return @"downloading";
        case MSBDWebEngineVerifying: return @"verifying";
        case MSBDWebEngineUnpacking: return @"unpacking";
        case MSBDWebEngineReady: return @"ready";
        case MSBDWebEngineFailed: return @"failed";
    }
    return @"absent";
}
static inline MSBDWebEnginePhase MSBDWebEnginePhaseFrom(id name) {
    for (int p = MSBDWebEngineAbsent; p <= MSBDWebEngineFailed; p++) if ([name isEqual:MSBDWebEnginePhaseName(p)]) return p;
    return MSBDWebEngineAbsent;
}
// The state as written: { phase, tag, source ("own" | "reynard" | ""), bytes, total, error, at, pid }. Read back checked: anything wrong reads as
// absent (Settings then shows "will download on the first web app", never a stale "ready").
static inline NSDictionary *MSBDWebEngineStateMake(MSBDWebEnginePhase p, NSString *source, long long bytes, long long total, NSString *error) {
    return @{ @"phase": MSBDWebEnginePhaseName(p), @"tag": @kMSBDWebEngineTag, @"source": source ?: @"", @"bytes": @(MAX(bytes, 0LL)), @"total": @(MAX(total, 0LL)),
              @"error": error ?: @"", @"at": @([[NSDate date] timeIntervalSince1970]), @"pid": @(getpid()) };
}
static inline NSDictionary *MSBDWebEngineStateFrom(id plist) {
    if (![plist isKindOfClass:[NSDictionary class]]) return nil;
    NSDictionary *d = plist;
    if (![d[@"tag"] isEqual:@kMSBDWebEngineTag] || ![d[@"phase"] isKindOfClass:[NSString class]] || ![d[@"source"] isKindOfClass:[NSString class]]
        || ![d[@"bytes"] isKindOfClass:[NSNumber class]] || ![d[@"total"] isKindOfClass:[NSNumber class]] || ![d[@"error"] isKindOfClass:[NSString class]]) return nil;
    if (!([d[@"source"] isEqual:@""] || [d[@"source"] isEqual:@"own"] || [d[@"source"] isEqual:@"reynard"])) return nil;
    return d;
}
// (375) Why the web engine is being set up, in plain words, in every alert and sheet of the setup (no mechanism, no em dash).
static inline NSString *MSBDWebEngineWhyLine(void) { return TX(@"This version runs web apps on a newer, more secure web engine."); }
// Settings' sentence for a state (and whether the work is under way: a progress row is shown while it is). `appCount`: web apps in the record.
static inline NSString *MSBDWebEngineStateLine(NSDictionary *s, BOOL *working) {
    if (working) *working = NO;
    MSBDWebEnginePhase p = s ? MSBDWebEnginePhaseFrom(s[@"phase"]) : MSBDWebEngineAbsent;
    long long bytes = [s[@"bytes"] longLongValue], total = [s[@"total"] longLongValue];
    switch (p) {
        case MSBDWebEngineDownloading: {
            if (working) *working = YES;
            int pct = total > 0 ? (int)MIN(100LL, bytes * 100 / total) : 0;
            return [NSString stringWithFormat:TX(@"Downloading the web engine… %d %%"), pct];
        }
        case MSBDWebEngineVerifying: if (working) *working = YES; return TX(@"Checking the web engine…");
        case MSBDWebEngineUnpacking: if (working) *working = YES; return TX(@"Setting up the web engine…");
        case MSBDWebEngineReady: return [s[@"source"] isEqual:@"reynard"] ? TX(@"Copied from the Reynard app on this iPad") : TX(@"Downloaded");
        case MSBDWebEngineFailed: return [s[@"error"] length] ? MSBDShownHelperText(s[@"error"]) : TX(@"The web engine could not be set up.");
        case MSBDWebEngineAbsent: break;
    }
    return [NSString stringWithFormat:TX(@"Downloads once with the first web app (about %lld MB)"), (kMSBDWebEngineSize + 500000) / 1000000];   // (the pin's size: 323)
}
// 514b: a failure's reason is a sentence or two, too long for Settings' Web Engine row (iPadOS cut it off: "The web engine can't be downl..."). The
// row says only that the engine is not there, the text below it says why; nil: no failure. The progress is short in the row (its percentage was cut
// off, and the row's title names the web engine).
static inline NSString *MSBDWebEngineFailure(NSDictionary *s) {
    return s && MSBDWebEnginePhaseFrom(s[@"phase"]) == MSBDWebEngineFailed ? MSBDWebEngineStateLine(s, NULL) : nil;
}
static inline NSString *MSBDWebEngineRowValue(NSDictionary *s) {
    if (MSBDWebEngineFailure(s)) return TX(@"Not downloaded");
#if MSBD_TEXTS
    if (MSBDTextsOn()) {   // (a translation has no " the web engine…" to take out: the short texts are lines of their own)
        long long bytes = [s[@"bytes"] longLongValue], total = [s[@"total"] longLongValue];
        switch (s ? MSBDWebEnginePhaseFrom(s[@"phase"]) : MSBDWebEngineAbsent) {
            case MSBDWebEngineDownloading: return [NSString stringWithFormat:TX(@"Downloading… %d %%"), total > 0 ? (int)MIN(100LL, bytes * 100 / total) : 0];
            case MSBDWebEngineVerifying: return TX(@"Checking…");
            case MSBDWebEngineUnpacking: return TX(@"Setting up…");
            default: break;
        }
    }
#endif
    return [MSBDWebEngineStateLine(s, NULL) stringByReplacingOccurrencesOfString:@" the web engine…" withString:@"…"];
}
// Settings > Web Apps, the Web Engine group's footer (370, KT 18 Dec: one size per state, never both in one text; nothing about copying from the
// Reynard app). The engine on the iPad (the row above says it is there): the room it uses. Not on the iPad yet: the download, with the first web app
// when there is none (while it downloads, the row above shows the progress). `appCount`: web apps in the record. Sizes from the pin (323).
static inline NSString *MSBDWebEngineFooter(NSDictionary *s, NSUInteger appCount) {
    if ((s ? MSBDWebEnginePhaseFrom(s[@"phase"]) : MSBDWebEngineAbsent) == MSBDWebEngineReady)
        return [TX(@"Web apps run on the engine of the Reynard browser (version ") stringByAppendingFormat:@"%@%@", @kMSBDWebEngineTag,
                [NSString stringWithFormat:TX(@"). It uses about %lld MB on this iPad. Deleting your last web app removes it."), (kMSBDWebEngineUnpackedBytes + 500000) / 1000000]];
    // (a failure: its reason; it may name sizes of its own, so none beside them)
    NSString *why = MSBDWebEngineFailure(s);
    if (why) return [why stringByAppendingFormat:@"%@%@%@", TX(@"\n\nWeb apps run on the engine of the Reynard browser (version "), @kMSBDWebEngineTag, TX(@").")];
    if (!appCount)
        return [NSString stringWithFormat:TX(@"Web apps run on the engine of the Reynard browser. It downloads once with your first web app (about %lld MB)."),
                (kMSBDWebEngineSize + 500000) / 1000000];
    // (web apps there, the engine not yet: an update that moved the pin gets it by itself, or Download Again after a failure)
    return [TX(@"Web apps run on the engine of the Reynard browser (version ") stringByAppendingFormat:@"%@%@", @kMSBDWebEngineTag,
            [NSString stringWithFormat:TX(@"). It downloads once (about %lld MB)."), (kMSBDWebEngineSize + 500000) / 1000000]];
}

// ---- 334 (323-F3): a web app opened before the engine of a new pin is set up ------------------------------------------------------------------
// An update that moves the pin (1.9.0 -> 1.9.0.1: Reynard 0.22.1 -> 0.25.1; 1.9.5: 0.26.0) rebuilds every web app for the new engine at once (postinst refresh),
// and the root helper's start, which the postinst runs right after it (and every boot), gets that engine by itself (msbdwebapp reconcile-start:
// copied from a Reynard of exactly the pinned version, else the checked download; the earlier pin's engine stays until the new one is ready).
// Until then a web app's icon cannot open: its engine folder is not there yet, and the app ends at once. SpringBoard, at a web app's end with the
// pinned engine not ready (MSBDWebAppDock.m): shows where the engine is (Settings' own sentence) and, when nothing works on it now -- no working
// state written in the last 30 s; the tool writes one at least every 3 s while it works -- and it has not asked in the last minute, asks the tool
// to get it (Settings' Download Again request).
typedef NS_ENUM(int, MSBDWebEngineOpenAction) { MSBDWebEngineOpenNothing = 0, MSBDWebEngineOpenShow = 1, MSBDWebEngineOpenGet = 2 };
#define kMSBDWebEngineWorkFresh 30.0
#define kMSBDWebEngineAskAgain  60.0
static inline double MSBDWebEngineStateAt(NSDictionary *s) { return [s[@"at"] isKindOfClass:[NSNumber class]] ? [s[@"at"] doubleValue] : 0; }
static inline BOOL MSBDWebEngineWorkingNow(NSDictionary *s, double now) {   // (now: seconds since 1970, as the state's "at")
    BOOL working = NO;
    MSBDWebEngineStateLine(s, &working);
    double age = now - MSBDWebEngineStateAt(s);
    return working && age > -5.0 && age < kMSBDWebEngineWorkFresh;
}
static inline MSBDWebEngineOpenAction MSBDWebEngineOpenNeed(BOOL engineReady, NSDictionary *state, double now, double lastAsk) {
    if (engineReady) return MSBDWebEngineOpenNothing;
    if (MSBDWebEngineWorkingNow(state, now)) return MSBDWebEngineOpenShow;
    if (lastAsk > 0 && now - lastAsk > -5.0 && now - lastAsk < kMSBDWebEngineAskAgain) return MSBDWebEngineOpenShow;
    return MSBDWebEngineOpenGet;
}
// The alert's title, and its message (updated once a second while it is up): Settings' sentence for the state, "Getting the web engine…" while
// SpringBoard's ask has no newer state yet; once ready, open the app again.
static inline NSString *MSBDWebEngineOpenTitle(NSString *appName) {
    return [NSString stringWithFormat:TX(@"“%@” can't open yet"), appName.length ? appName : TX(@"Web App")];
}
static inline NSString *MSBDWebEngineOpenMessage(NSString *appName, BOOL engineReady, NSDictionary *state, double askedAt) {
    NSString *name = appName.length ? appName : TX(@"Web App");
    if (engineReady) return [NSString stringWithFormat:TX(@"The web engine is ready. Open “%@” again."), name];
    BOOL working = NO;
    NSString *line = MSBDWebEngineStateLine(state, &working);
    if (askedAt > 0 && MSBDWebEngineStateAt(state) < askedAt) { line = TX(@"Getting the web engine…"); working = YES; }
    if (!working) return line;   // (failed: its reason; Settings > Web Apps has Download Again)
    return [NSString stringWithFormat:TX(@"%@\n\n%@ “%@” opens once it is set up."), line, MSBDWebEngineWhyLine(), name];
}

// ---- 514b (544 E2): a web app the update could not rebuild ------------------------------------------------------------------------------------
// It stays an app layer for the engine it was made with, so msbdwebapp never links it to the new one, and once that engine is gone its link leads
// nowhere although the pinned engine is ready: only that case is this one. The tool's answer when any is left starts with this line (Settings and
// SpringBoard show it, without the "error: "); SpringBoard asks for the tool's look (reconcile, which rebuilds it) when such an app is tapped.
#define kMSBDWebAppNotUpdated "error: Not every web app could be updated"
static inline NSString *MSBDWebAppUpdateMessage(NSString *appName, NSString *answer, double waited) {   // (answer: the tool's, nil until it is there)
    NSString *name = appName.length ? appName : TX(@"Web App");
    if ([answer hasPrefix:@"ok"]) return [NSString stringWithFormat:TX(@"“%@” is up to date now. Open it again."), name];
    if ([answer hasPrefix:@"error: "]) return MSBDShownHelperText([answer substringFromIndex:7]);
    if (waited > 120) return TX(@"MacStatusBar&Dock's helper did not answer. Try again; if it keeps happening, install MacStatusBar&Dock again over this one. Don't remove it first: that deletes your web apps.");
    return [NSString stringWithFormat:TX(@"“%@” is being updated for this version of MacStatusBar&Dock. Its sign-ins are kept."), name];
}

// ---- 372: a web app must not start on an engine older than the one its profile was last used with ----------------------------------------------
// The pure-C implementation lives in common/WebEngineAge.h (shared with loader/Loader.c's in-process pre-Gecko fail-safe): it follows
// profiles.ini under Library/Application Support/.mozilla/firefox to each profile's compatibility.ini (with a safe fallback if profiles.ini is
// absent), reads the installed engine's Gecko version from GeckoView.framework/Frameworks/platform.ini or application.ini (falling back to
// kMSBDWebEngineGeckoVersion), and opens only profiles.ini and compatibility.ini with O_NOFOLLOW + O_NONBLOCK.
static inline BOOL MSBDWebAppEngineIsOlderThanProfile(NSString *engineGecko, NSString *compatibilityIniText) {
    if (![engineGecko isKindOfClass:[NSString class]] || ![compatibilityIniText isKindOfClass:[NSString class]]) return NO;
    return MSBDWebAppEngineIsOlderThanCompatibilityIniC(engineGecko.UTF8String, compatibilityIniText.UTF8String, NULL, 0) != 0;
}
static inline NSString *MSBDWebAppEngineGeckoVersionAt(NSString *engineDir) {
    char ver[64];
    const char *dir = [engineDir isKindOfClass:[NSString class]] && engineDir.length ? engineDir.fileSystemRepresentation : NULL;
    return MSBDWebAppReadEngineGeckoVersionC(dir, kMSBDWebEngineGeckoVersion, ver, sizeof(ver)) ? @(ver) : @kMSBDWebEngineGeckoVersion;
}
static inline BOOL MSBDWebAppContainerBlockedByEngineAge(NSString *container, NSString *engineDir, NSString **engineVerOut, NSString **profileVerOut) {
    if (engineVerOut) *engineVerOut = nil;
    if (profileVerOut) *profileVerOut = nil;
    if (![container isKindOfClass:[NSString class]] || !container.length) return NO;
    char eng[64], prof[64];
    const char *dir = [engineDir isKindOfClass:[NSString class]] && engineDir.length ? engineDir.fileSystemRepresentation : NULL;
    if (!MSBDWebAppReadEngineGeckoVersionC(dir, kMSBDWebEngineGeckoVersion, eng, sizeof(eng))) return NO;
    if (!MSBDWebAppContainerBlockedByEngineAgeC(container.fileSystemRepresentation, eng, prof, sizeof(prof))) return NO;
    if (engineVerOut) *engineVerOut = @(eng);
    if (profileVerOut && prof[0]) *profileVerOut = @(prof);
    return YES;
}
// 417 (K6): a web app whose engine is not there cannot start. Its bundle's Frameworks is our link to the engine's folder (msbdwebapp's
// BuildBundle and reconcile), and with that folder absent (the engine of a new pin not set up yet, or its folder gone) dyld ends the app at once
// ("Library not loaded: @rpath/XUL"), with a crash report each time. YES only for exactly that: the Frameworks entry is there and what it leads to
// is not (ENOENT; a link is the only entry that can be there and lead nowhere). No entry, a real folder, a link that leads somewhere or any
// other error: NO, the start goes on as before. Reads nothing, changes nothing; tools/test-webappenginelink.sh.
static inline BOOL MSBDWebAppEngineLinkMissing(NSString *bundlePath) {
    if (![bundlePath isKindOfClass:[NSString class]] || !bundlePath.length) return NO;
    const char *fw = [bundlePath stringByAppendingPathComponent:@"Frameworks"].fileSystemRepresentation;
    struct stat lst, st;
    if (!fw || lstat(fw, &lst) != 0) return NO;
    if (stat(fw, &st) == 0) return NO;
    return errno == ENOENT;   // (417)
}
// The alert's words (plain, no mechanism, reassures that sign-ins are kept), in MSBDWebEngineOpenTitle/Message's style.
static inline NSString *MSBDWebAppEngineAgeTitle(NSString *appName) {
    return [NSString stringWithFormat:TX(@"“%@” can't open"), appName.length ? appName : TX(@"Web App")];
}
static inline NSString *MSBDWebAppEngineAgeMessage(NSString *appName) {
    return [NSString stringWithFormat:TX(@"“%@” was last used with a newer web engine. Update MacStatusBar&Dock to open it. Your sign-ins are kept."), appName.length ? appName : TX(@"Web App")];
}

#define kMSBDWebEnginePrefDir   "GeckoView.framework/Frameworks/defaults/pref"
#define kMSBDWebEnginePrefFile  "0-webapps.js"
// 291b (ADD 3): the engine's start-up script (Gecko AutoConfig, read from the engine's GRE folder, GeckoView.framework/Frameworks) and the
// pref file that names it -- the bundled reject-only cookie banner rules (webapps/cookies/README.md).
#define kMSBDWebEngineStartFile "msbd-webapps.cfg"
#define kMSBDWebEngineStartPref "1-webapps-autoconfig.js"
#define kMSBDWebEnginePacerFile "WebAppsPacer.sys.mjs"
#define kMSBDWebAppSafeBrowsingCache "/var/mobile/Library/Caches/com.besiktasliseba.macstatusbaranddock/webapps-safebrowsing"
// Our files in an engine copy: { the package share's name, the place in the engine folder }. Put in after the official files' check (never
// part of it), brought up to the package's at every later start of the tool (msbdwebapp OurFilesCurrent).
static inline NSArray<NSArray<NSString *> *> *MSBDWebEngineOurFiles(void) {
    return @[@[@"GeckoView", @"GeckoView.framework/GeckoView"],
             @[@"GeckoView-Info.plist", @"GeckoView.framework/Info.plist"],
             @[@kMSBDWebEnginePrefFile, @kMSBDWebEnginePrefDir "/" kMSBDWebEnginePrefFile],
             @[@kMSBDWebEngineStartPref, @kMSBDWebEnginePrefDir "/" kMSBDWebEngineStartPref],
             @[@kMSBDWebEngineStartFile, @"GeckoView.framework/Frameworks/" kMSBDWebEngineStartFile],
             @[@kMSBDWebEnginePacerFile, @"GeckoView.framework/Frameworks/modules/" kMSBDWebEnginePacerFile]];
}
// The official engine ships Gecko's developer-build marker `.purgecaches`. Gecko reads it as "throw the startup caches away" at every
// start and then tries to delete it, which a web app (mobile) can't do in the root's engine folder: every start compiled the engine's
// own scripts again (no script / startup cache, ~11 MB more in each web app's main process, device rows 260h). Our copy leaves it out
// after the manifest check (the manifest stays the official engine's file list).
#define kMSBDWebEnginePurgeMarker "GeckoView.framework/Frameworks/.purgecaches"
