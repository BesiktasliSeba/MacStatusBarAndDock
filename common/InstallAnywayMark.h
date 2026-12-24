// InstallAnywayMark.h -- Install Anyway (1.9.4): the start mark and the permit, in plain C, for the part in installd (installanyway/), the root
// helper (macsettings/sshtoggled) and the Mac test (tools/test-installanyway.sh).
//
// The start mark. installd puts every app on the iPad: a fault of ours there must not stop it twice. So the part writes a mark before it does
// anything and takes it away when it is up; a mark found at a start means the last one did not get through, and then the part does nothing at all.
// The same around each look at a permit. Where no mark can be written the part does nothing either.
//
// The permit. One app, one version, for ten minutes: written by the root helper after the user chose Install Anyway in Finder, deleted when that
// install has ended. Root's own file: nobody else can make one.
#pragma once
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

#define MSBD_IA_MARK_NAME  "msbd-install-anyway.start"
#define MSBD_IA_MARK_DIR   "/var/jb/var/mobile/Library/MacStatusBarAndDock-Install"   // (made by the root helper for installd's own user)
#define MSBD_IA_MARK_DIR2  "/var/installd/Library/Caches"                             // (installd's own folder, where its sandbox keeps it off the first)
#define MSBD_IA_PERMIT     "/var/jb/var/lib/sshtoggled-engines/install-anyway"
#define MSBD_IA_STATE      "com.besiktasliseba.msbd.installanyway.up"                  // state: installd's pid << 8 | one of these
enum { MSBD_IA_UP = 1, MSBD_IA_BADSTART = 2, MSBD_IA_NOMETHOD = 3, MSBD_IA_NOMARK = 4 };
enum { MSBD_IA_PERMIT_SECONDS = 600 };

static inline int MSBDIAMarkPath(const char *dir, char *out, size_t size) { int n = snprintf(out, size, "%s/%s", dir, MSBD_IA_MARK_NAME); return n > 0 && (size_t)n < size; }
static inline int MSBDIAMarkFound(const char *const *dirs, int count) {
    char p[PATH_MAX]; struct stat st;
    for (int i = 0; i < count; i++) if (MSBDIAMarkPath(dirs[i], p, sizeof p) && lstat(p, &st) == 0) return 1;
    return 0;
}
// Writes the mark in the first folder that takes it. MSBD_IA_UP: written (`mark` says where), MSBD_IA_BADSTART: one was there, MSBD_IA_NOMARK.
static inline int MSBDIAMarkBegin(const char *const *dirs, int count, char mark[PATH_MAX]) {
    mark[0] = 0;
    if (MSBDIAMarkFound(dirs, count)) return MSBD_IA_BADSTART;
    for (int i = 0; i < count; i++) {
        if (!MSBDIAMarkPath(dirs[i], mark, PATH_MAX)) continue;
        int fd = open(mark, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0644);
        if (fd >= 0) { (void)fsync(fd); close(fd); return MSBD_IA_UP; }
        if (errno == EEXIST) { mark[0] = 0; return MSBD_IA_BADSTART; }
    }
    mark[0] = 0;
    return MSBD_IA_NOMARK;
}
static inline void MSBDIAMarkEnd(const char *mark) { if (mark[0]) unlink(mark); }

// The permit's text: four lines, "install-anyway 1", the app's id, its version (CFBundleVersion), the second it ends. 0 when a part does not fit.
static inline int MSBDIAPlain(const char *s, size_t max) {   // (one line of plain characters, so no part can add a line of its own)
    size_t n = s ? strlen(s) : 0;
    if (!n || n > max) return 0;
    for (size_t i = 0; i < n; i++) if ((unsigned char)s[i] <= ' ' || (unsigned char)s[i] >= 127) return 0;
    return 1;
}
static inline int MSBDIAPermitText(char *out, size_t size, const char *app, const char *version, time_t until) {
    if (!MSBDIAPlain(app, 255) || !MSBDIAPlain(version, 64)) return 0;
    int n = snprintf(out, size, "install-anyway 1\n%s\n%s\n%lld\n", app, version, (long long)until);
    return n > 0 && (size_t)n < size ? n : 0;
}
// Whether the permit in `file` is for exactly this app and version now. `owner`: whose file it must be (0, root; the test's own).
static inline int MSBDIAPermitAllows(const char *file, uid_t owner, const char *app, const char *version, time_t now) {
    if (!MSBDIAPlain(app, 255) || !MSBDIAPlain(version, 64)) return 0;
    int fd = open(file, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC);
    if (fd < 0) return 0;
    struct stat st; char have[512], want[512]; ssize_t n = -1;
    if (fstat(fd, &st) == 0 && S_ISREG(st.st_mode) && st.st_uid == owner && !(st.st_mode & 022) && st.st_size < (off_t)sizeof have) n = read(fd, have, sizeof have - 1);
    close(fd);
    if (n <= 0) return 0;
    have[n] = 0;
    char *end = strrchr(have, '\n'), *last = NULL;
    if (!end || end[1]) return 0;
    *end = 0; last = strrchr(have, '\n');
    if (!last) return 0;
    char *stop = NULL; long long until = strtoll(last + 1, &stop, 10);
    if (stop == last + 1 || *stop || (long long)now > until || until - (long long)now > MSBD_IA_PERMIT_SECONDS) return 0;
    *end = '\n';
    return MSBDIAPermitText(want, sizeof want, app, version, (time_t)until) > 0 && strcmp(have, want) == 0;
}
