// Asked.h -- how Settings, Finder, the menus and the Dock ask the root helper (macsettings/sshtoggled) for something (1.9.5.1): SSH on or off, a drive
// ejected, Install Anyway, a clean of iCleaner's, a web app's change, an archive. The question is one small file per kind (a property list, a dictionary) in a folder
// of the user's own that is there for this alone. The notification that follows only says "look". The helper takes the file away before it acts, so a
// question is acted on once; it reads it as the user, the helper's own way: a plain file, small, the user's.
// Up to 1.9.5 the questions stood in our settings: what still stands there is answered (MSBDAskedOldLine), never acted on.
// Plain C and CoreFoundation: the asking side is Settings, SpringBoard and Control Center's module, the Mac test is tools/test-asked.sh.
#pragma once
#include <CoreFoundation/CoreFoundation.h>
#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

#define kMSBDAskedParent "/var/mobile/Library/Caches/com.besiktasliseba.macstatusbaranddock"   // (the icon inbox's parent too, WebAppRecord.h)
#define kMSBDAskedDir    kMSBDAskedParent "/asked"
#define kMSBDAskedMax    16384
#define kMSBDAskedTaking kMSBDAskedDir "/.taking"
#define kMSBDAskSSH      "ssh"              // @{on: true or false, at: when}
#define kMSBDAskEject    "eject"            // (the others: as their own headers say)
#define kMSBDAskInstall  "install-anyway"
#define kMSBDAskIClean   "iclean"
#define kMSBDAskWebApp   "webapp"
#define kMSBDAskLines    "lines"            // @{MacStatusBar: true or false, MacDock: the same (one of them, or both), at: when}: the page's own switch, iCleaner Pro's way (LineSwitch.h)
#define kMSBDAskLinesMaxAge 900.0        // (a package run may keep the helper from it, and restart it, for this long)
#define kMSBDAskArchive  "archive"          // (1.9.5.3: ArchiveRule.h)
#define kMSBDAskSSHMaxAge 60.0              // (a wish the helper finds later than this is not acted on: its switch has stopped waiting long ago)
#define MSBDAskedOldLine "MacStatusBar&Dock was updated. Respring, then try again."   // (asked by the version before, still running)
#define MSBDAskedNotPut  "error: MacStatusBar&Dock couldn’t save its request. The iPad’s storage may be full."   // (MSBDAskedPut gave 0: said at once, nobody is asked)

static inline int MSBDAskedPath(char *buf, size_t size, const char *kind) { int n = snprintf(buf, size, "%s/%s", kMSBDAskedDir, kind); return n > 0 && (size_t)n < size; }

// The asking side (the user's own process): the question put in its place whole, over one that still stands there. 0: it could not be, then no post
// follows (the helper would act on the one before).
static inline int MSBDAskedPut(const char *kind, CFDictionaryRef what) {
    char path[256], tmp[] = kMSBDAskedDir "/.asked.XXXXXX";
    CFDataRef d = what && MSBDAskedPath(path, sizeof path, kind) ? CFPropertyListCreateData(NULL, what, kCFPropertyListBinaryFormat_v1_0, 0, NULL) : NULL;
    if (!d) return 0;
    mkdir(kMSBDAskedParent, 0755); mkdir(kMSBDAskedDir, 0700);
    CFIndex n = CFDataGetLength(d);
    int fd = n <= kMSBDAskedMax ? mkstemp(tmp) : -1;
    if (fd >= 0) fcntl(fd, F_SETPROTECTIONCLASS, 4);   // (class D, readable whether the iPad is locked or not: Control Center's switch works on the Lock Screen)
    int ok = fd >= 0 && write(fd, CFDataGetBytePtr(d), (size_t)n) == (ssize_t)n;
    if (fd >= 0 && close(fd) != 0) ok = 0;
    if (ok && rename(tmp, path) != 0) ok = 0;
    if (fd >= 0 && !ok) unlink(tmp);
    CFRelease(d);
    return ok;
}
// One stands there: the helper has not taken it yet.
static inline int MSBDAskedWaiting(const char *kind) { char path[256]; struct stat st; return MSBDAskedPath(path, sizeof path, kind) && lstat(path, &st) == 0; }

static inline CFDictionaryRef MSBDAskedReadAt(const char *path, uid_t owner) CF_RETURNS_RETAINED {
    int fd = open(path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC);
    if (fd < 0) return NULL;
    struct stat st; UInt8 buf[kMSBDAskedMax + 1]; ssize_t n = -1;
    if (fstat(fd, &st) == 0 && S_ISREG(st.st_mode) && st.st_uid == owner && st.st_nlink == 1 && st.st_size > 0 && st.st_size <= kMSBDAskedMax) n = read(fd, buf, sizeof buf);
    close(fd);
    CFDataRef d = n > 0 && n == (ssize_t)st.st_size ? CFDataCreate(NULL, buf, n) : NULL;
    CFPropertyListRef p = d ? CFPropertyListCreateWithData(NULL, d, kCFPropertyListImmutable, NULL, NULL) : NULL;
    if (d) CFRelease(d);
    if (p && CFGetTypeID(p) != CFDictionaryGetTypeID()) { CFRelease(p); p = NULL; }
    return (CFDictionaryRef)p;
}
// No answer came: the question with this id is taken back, if it is still there.
static inline void MSBDAskedTakeBack(const char *kind, CFStringRef rid) {
    char path[256]; CFDictionaryRef d = rid && MSBDAskedPath(path, sizeof path, kind) ? MSBDAskedReadAt(path, getuid()) : NULL;
    CFTypeRef id = d ? CFDictionaryGetValue(d, CFSTR("id")) : NULL;
    if (id && CFEqual(id, rid)) unlink(path);
    if (d) CFRelease(d);
}
// The helper's side (called with the user's rights): the question taken out of its place in one step -- one put there meanwhile stays for the next look --,
// then read. NULL: none, or not a plain small file of the user's (gone either way).
static inline CFDictionaryRef MSBDAskedTake(const char *kind, uid_t owner) CF_RETURNS_RETAINED {
    char path[256];
    if (!MSBDAskedPath(path, sizeof path, kind) || rename(path, kMSBDAskedTaking) != 0) return NULL;
    CFDictionaryRef d = MSBDAskedReadAt(kMSBDAskedTaking, owner);
    if (unlink(kMSBDAskedTaking) != 0) { if (d) CFRelease(d); return NULL; }   // (not to be taken away: not acted on, it could come again)
    return d;
}
// Asked at a time that counts still (not from the future, not longer ago than that).
static inline int MSBDAskedFresh(CFDictionaryRef d, double now, double maxAge) {
    CFTypeRef at = d ? CFDictionaryGetValue(d, CFSTR("at")) : NULL; double t = 0;
    return at && CFGetTypeID(at) == CFNumberGetTypeID() && CFNumberGetValue((CFNumberRef)at, kCFNumberDoubleType, &t) && now - t <= maxAge && t - now <= 5.0;
}
// A line's wish: 1, 0, or -1 (nothing asked of this line, or no truth value).
static inline int MSBDAskedLine(CFDictionaryRef d, CFStringRef line) {
    CFTypeRef v = d ? CFDictionaryGetValue(d, line) : NULL;
    return v && CFGetTypeID(v) == CFBooleanGetTypeID() ? CFBooleanGetValue((CFBooleanRef)v) : -1;
}
// SSH's wish as it was put there: 1, 0, or -1 (none, or none of these: a wrong kind, too old, from the future).
static inline int MSBDAskedSSHWish(CFDictionaryRef d, double now) {
    CFTypeRef on = d ? CFDictionaryGetValue(d, CFSTR("on")) : NULL, at = d ? CFDictionaryGetValue(d, CFSTR("at")) : NULL; double t = 0;
    if (!on || !at || CFGetTypeID(on) != CFBooleanGetTypeID() || CFGetTypeID(at) != CFNumberGetTypeID() || !CFNumberGetValue((CFNumberRef)at, kCFNumberDoubleType, &t)) return -1;
    if (!(now - t <= kMSBDAskSSHMaxAge && t - now <= 5.0)) return -1;
    return CFBooleanGetValue((CFBooleanRef)on) ? 1 : 0;
}
