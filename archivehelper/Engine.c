// Engine.c -- see Engine.h.
//
// Why libarchive's own "write to disk" is not used: it has to defend itself against links it made a moment ago. Here none exists while anything is
// written: folders and files are opened one part at a time below the stage folder without following links (openat, O_NOFOLLOW), links are made last, and
// only those that stay inside (MSBDArchSafeLink). So no entry, whatever it is called, is ever written outside.
#include "Engine.h"
#include "Names.h"
#include "../common/ArchiveRule.h"
#include "archive.h"
#include "archive_entry.h"
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <fts.h>
#include <limits.h>
#include <stdarg.h>
#include <sys/mount.h>
#include <sys/param.h>
#include <sys/stat.h>
#include <sys/time.h>
#include <time.h>
#include <unistd.h>

#define BLOCK (64 * 1024)

struct archive_read_filter;
int __archive_read_program(struct archive_read_filter *self, const char *cmd);   // (libarchive's way to start a program for a format: never here)
int __archive_read_program(struct archive_read_filter *self, const char *cmd) { (void)self; (void)cmd; return ARCHIVE_FATAL; }
// (its own is in archive_write_set_format.c, which would bring every format it can write into the helper: a pipe or a socket can't go into an archive)
void __archive_write_entry_filetype_unsupported(struct archive *a, struct archive_entry *e, const char *format);
void __archive_write_entry_filetype_unsupported(struct archive *a, struct archive_entry *e, const char *format) { archive_set_error(a, EINVAL, "%s: not in %s", archive_entry_pathname(e), format); }

typedef struct {
    const MAJob *job; const MAHooks *hooks; MAResult *r;
    struct archive *a;
    char *pass; int asked, stopped, again;     // (stopped: Cancel, in a tick or at the password)
    char (*parts)[1100]; int partCount; char dir[PATH_MAX];
    uint64_t packed, total, lastTick, looked; uint32_t count;   // (looked: how much was packed when the room was looked at last)
    int enc; int encKnown;                     // (the names' encoding: from all of them where they can be read first, else from those seen so far)
    char **raw; int rawCount;
    int allowBig;
    int proved, slipped;                       // (the password: it has unpacked an item whole; an item failed although the password had passed the first look)
} Run;

static uint64_t NowMs(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return (uint64_t)t.tv_sec * 1000 + (uint64_t)t.tv_nsec / 1000000; }
static void Say(MAResult *r, int code, const char *fmt, ...) __attribute__((format(printf, 3, 4)));
static void Say(MAResult *r, int code, const char *fmt, ...) {   // (the first reason is the one that counts)
    if (r->code != MSBD_ARCH_OK) return;
    r->code = code;
    va_list ap; va_start(ap, fmt); vsnprintf(r->detail, sizeof r->detail, fmt, ap); va_end(ap);
}
static int Tick(Run *u, uint64_t done, uint64_t total, const char *name, int now) {
    if (u->stopped) return 1;
    if (u->hooks->halt && u->hooks->halt(u->hooks->ctx)) { u->stopped = 1; Say(u->r, MSBD_ARCH_CANCELLED, "stopped"); return 1; }
    uint64_t t = NowMs();
    if (!now && t - u->lastTick < 50) return 0;
    u->lastTick = t;
    if (u->hooks->tick && u->hooks->tick(u->hooks->ctx, done, total, u->r->items, name)) { u->stopped = 1; Say(u->r, MSBD_ARCH_CANCELLED, "cancelled"); return 1; }
    return 0;
}

// ---- opening ---------------------------------------------------------------------------------------------------------------------------------
// (a link is no archive and no part of one, whatever its name says: this program may read all of the user's files, and what the link leads to would be
// unpacked, copied that is, beside the link: on a stranger's drive, in another app's folder. Nor may a link stand anywhere on the way to it: Finder gives
// the path without one, so one that is there was put there since. The open itself holds to the same: file_open in
// third_party/libarchive/archive_read_open_filename.c. O_NOFOLLOW_ANY goes alone: together with O_NOFOLLOW the kernel refuses every open)
static int There(void *ctx, const char *name) {
    Run *u = ctx; char p[PATH_MAX]; struct stat st;
    return snprintf(p, sizeof p, "%s/%s", u->dir, name) < (int)sizeof p && fstatat(AT_FDCWD, p, &st, AT_SYMLINK_NOFOLLOW_ANY) == 0 && S_ISREG(st.st_mode);
}
static const char *Passphrase(struct archive *a, void *ctx) {
    (void)a; Run *u = ctx;
    if (!u->hooks->pass || u->stopped) return NULL;
    char *p = u->hooks->pass(u->hooks->ctx, u->asked > 0 || u->again);
    u->asked++;
    if (u->pass) { memset_s(u->pass, strlen(u->pass), 0, strlen(u->pass)); free(u->pass); }
    u->pass = p;
    if (!p) { u->stopped = 1; Say(u->r, MSBD_ARCH_CANCELLED, "no password"); return NULL; }
    return u->pass;
}
static int FindParts(Run *u) {
    const char *slash = strrchr(u->job->path, '/'), *name = slash ? slash + 1 : u->job->path;
    if (slash) { size_t n = (size_t)(slash - u->job->path); if (n >= sizeof u->dir) { Say(u->r, MSBD_ARCH_READ, "its path is too long"); return 0; } memcpy(u->dir, u->job->path, n); u->dir[n] = 0; if (!n) strcpy(u->dir, "/"); } else strcpy(u->dir, ".");
    enum { MAX = 1000 };
    u->parts = calloc(MAX, sizeof *u->parts);
    char gone[1100];
    if (u->parts) u->partCount = MSBDArchParts(name, There, u, (char *)u->parts, sizeof *u->parts, MAX, gone, sizeof gone);
    if (u->partCount && gone[0]) { Say(u->r, MSBD_ARCH_PART, "%s", gone); return 0; }
    if (!u->partCount) { Say(u->r, MSBD_ARCH_NOT_ONE, "not a name of an archive"); return 0; }
    for (int i = 0; i < u->partCount; i++) {
        char p[PATH_MAX]; struct stat st;
        if (snprintf(p, sizeof p, "%s/%s", u->dir, u->parts[i]) >= (int)sizeof p) { Say(u->r, MSBD_ARCH_READ, "its path is too long"); return 0; }   // (cut short it could be another file's)
        if (fstatat(AT_FDCWD, p, &st, AT_SYMLINK_NOFOLLOW_ANY) != 0) { Say(u->r, MSBD_ARCH_READ, "%s", strerror(errno)); return 0; }
        if (!S_ISREG(st.st_mode)) { Say(u->r, MSBD_ARCH_NOT_ONE, "not a file"); return 0; }
        u->packed += (uint64_t)st.st_size;
    }
    return 1;
}
static int Open(Run *u) {
    struct archive *a = u->a = archive_read_new();
    if (!a) { Say(u->r, MSBD_ARCH_MEMORY, "no memory"); return 0; }
    archive_read_support_filter_none(a); archive_read_support_filter_gzip(a); archive_read_support_filter_bzip2(a); archive_read_support_filter_compress(a);
    archive_read_support_filter_xz(a); archive_read_support_filter_lzma(a); archive_read_support_filter_lzip(a);
    MSBDArchName n = MSBDArchNameOf(u->parts[u->partCount - 1]);
    int split = u->partCount > 1 && MSBDArchEnds(u->parts[u->partCount - 1], strlen(u->parts[u->partCount - 1]), ".zip");
    archive_read_support_format_zip_streamable(a);
    // (a split zip's directory counts from the start of each part, not of the whole: it is read from its first item on instead)
    if (!split) {
        archive_read_support_format_zip_seekable(a);
        archive_read_support_format_7zip(a); archive_read_support_format_rar(a); archive_read_support_format_rar5(a); archive_read_support_format_tar(a); archive_read_support_format_gnutar(a);
        archive_read_support_format_cpio(a); archive_read_support_format_iso9660(a); archive_read_support_format_cab(a); archive_read_support_format_lha(a);
    }
    if (n.kind == MSBD_AK_PACKED) { archive_read_support_format_empty(a); archive_read_support_format_raw(a); }   // (x.txt.gz: one file, whatever is in it)
    if (u->pass && !u->again) archive_read_add_passphrase(a, u->pass);
    archive_read_set_passphrase_callback(a, u, Passphrase);
    char (*full)[PATH_MAX] = calloc((size_t)u->partCount, PATH_MAX); const char **list = calloc((size_t)u->partCount + 1, sizeof *list);
    int rc = ARCHIVE_FATAL;
    if (full && list) {
        for (int i = 0; i < u->partCount; i++) { snprintf(full[i], PATH_MAX, "%s/%s", u->dir, u->parts[i]); list[i] = full[i]; }
        rc = archive_read_open_filenames(a, list, BLOCK);
    }
    free(full); free(list);
    if (rc < ARCHIVE_WARN) { int e = archive_errno(a); Say(u->r, e == EACCES || e == EPERM || e == ENOENT || e == EIO ? MSBD_ARCH_READ : MSBD_ARCH_NOT_ONE, "open: %s", archive_error_string(a) ?: "?"); return 0; }
    return 1;
}
static void Close(Run *u) { if (u->a) archive_read_free(u->a); u->a = NULL; }
static int Family(Run *u) { return archive_format(u->a) & ARCHIVE_FORMAT_BASE_MASK; }
// Why it stopped, from what libarchive says about it.
static void Failed(Run *u, const char *where) {
    if (u->stopped) { Say(u->r, MSBD_ARCH_CANCELLED, "cancelled"); return; }
    const char *t = archive_error_string(u->a) ?: ""; int e = archive_errno(u->a), f = Family(u);
    int locked = f != ARCHIVE_FORMAT_ZIP && (archive_read_has_encrypted_entries(u->a) > 0 || strcasestr(t, "encrypt"));
    if (locked) Say(u->r, MSBD_ARCH_LOCKED, "%s: %s", where, t);
    else if (e == ENOMEM) Say(u->r, MSBD_ARCH_MEMORY, "%s: %s", where, t);
    else if (strcasestr(t, "unrecognized archive format")) Say(u->r, MSBD_ARCH_NOT_ONE, "%s: %s", where, t);
    else if (strcasestr(t, "not supported") || strcasestr(t, "unsupported") || strcasestr(t, "unavailable")) Say(u->r, MSBD_ARCH_KIND, "%s: %s", where, t);
    else {
        char next[1100];
        // (a set of parts that ends in the middle: the part that should come next is named)
        MSBDArchName n = MSBDArchNameOf(u->parts[u->partCount - 1]);
        if ((u->partCount > 1 || n.parts != MSBD_AP_ONE) && MSBDArchNextPart(u->parts[u->partCount - 1], next, sizeof next)) Say(u->r, MSBD_ARCH_PART, "%s", next);
        else Say(u->r, e == EIO ? MSBD_ARCH_READ : MSBD_ARCH_DAMAGED, "%s: %s", where, t);
    }
}

// ---- names -----------------------------------------------------------------------------------------------------------------------------------
#define NAMES_MOST 4000   // (so many tell the encoding)
#ifdef MSBD_ARCH_TEST_NAMES
int MATestGuesses = 0;
#endif
static int Remember(Run *u, const char *raw) {   // (1: one more is remembered)
    if (u->encKnown || u->rawCount >= NAMES_MOST || MANameIsUTF8(raw)) return 0;
    if (!(u->rawCount % 64)) { char **n = realloc(u->raw, sizeof *n * (size_t)(u->rawCount + 64)); if (!n) return 0; u->raw = n; }
    u->raw[u->rawCount] = strdup(raw); if (!u->raw[u->rawCount]) return 0;
    u->rawCount++; return 1;
}
static char *NameOf(Run *u, const char *raw) {
    if (MANameIsUTF8(raw)) return strdup(raw);
    // (a packed stream: its names come one by one. Each guess goes over all of them in 22 encodings: made anew when there are twice as many, not at every
    // name: many thousands of them would take their time squared)
    if (!u->encKnown && Remember(u, raw) && (!(u->rawCount & (u->rawCount - 1)) || u->rawCount == NAMES_MOST)) {
        u->enc = MANamesGuess((const char *const *)u->raw, u->rawCount, u->job->langs, u->job->langCount);
#ifdef MSBD_ARCH_TEST_NAMES
        MATestGuesses++;
#endif
        if (u->rawCount == NAMES_MOST) u->encKnown = 1;
    }
    return MANameDecoded(raw, u->enc);
}
static const char *RawName(Run *u, struct archive_entry *e, char *one, size_t cap) {
    if (Family(u) == ARCHIVE_FORMAT_RAW) {   // (one packed file: its name is the archive's without ".gz")
        MSBDArchName n = MSBDArchNameOf(u->parts[0]);
        snprintf(one, cap, "%.*s", (int)n.base, u->parts[0]);
        return one;
    }
    const char *p = archive_entry_pathname(e);
    if (!p) p = archive_entry_pathname_utf8(e);
    return p ?: "";
}
static int Dos(Run *u) { int f = Family(u); return f == ARCHIVE_FORMAT_ZIP || f == ARCHIVE_FORMAT_RAR || f == ARCHIVE_FORMAT_CAB || f == ARCHIVE_FORMAT_LHA; }

// Can its list be read without unpacking all of it? (a tar.gz can't: its names stand between its files)
static int Quick(Run *u) { return archive_filter_count(u->a) <= 1 && Family(u) != ARCHIVE_FORMAT_RAW; }

// ---- listing ---------------------------------------------------------------------------------------------------------------------------------
typedef struct { char *raw; int kind, locked; uint64_t size; int64_t mtime; } Row;
static int Header(Run *u, struct archive_entry **e) {   // (1 an entry, 0 the end, -1 stopped: the reason is said)
    int rc = archive_read_next_header(u->a, e);
    for (int i = 0; rc == ARCHIVE_RETRY && i < 8; i++) rc = archive_read_next_header(u->a, e);
    if (rc == ARCHIVE_EOF) return 0;
    if (rc < ARCHIVE_WARN) { Failed(u, "header"); return -1; }
    return 1;
}
void MAList(const MAJob *job, const MAHooks *hooks, MAResult *r) {
    memset(r, 0, sizeof *r);
    Run run = { .job = job, .hooks = hooks, .r = r, .enc = -1 }, *u = &run;
    Row *rows = NULL; uint32_t n = 0, cap = 0;
    if (FindParts(u) && Open(u)) {
        struct archive_entry *e; int h; char one[1100];
        while ((h = Header(u, &e)) > 0) {
            if (n == cap) { uint32_t c = cap ? cap * 2 : 256; Row *m = realloc(rows, sizeof *m * c); if (!m) { Say(r, MSBD_ARCH_MEMORY, "no memory"); break; } rows = m; cap = c; }
            mode_t t = archive_entry_filetype(e);
            const char *raw = RawName(u, e, one, sizeof one);
            rows[n] = (Row){ strdup(raw), t == AE_IFDIR ? 1 : (t == AE_IFLNK || archive_entry_hardlink(e)) ? 2 : 0, archive_entry_is_encrypted(e) > 0,
                             archive_entry_size_is_set(e) && archive_entry_size(e) > 0 ? (uint64_t)archive_entry_size(e) : 0, archive_entry_mtime_is_set(e) ? (int64_t)archive_entry_mtime(e) : 0 };
            Remember(u, raw); r->items = ++n; r->bytes += rows[n - 1].size;
            if (Tick(u, (uint64_t)MAX(0, archive_filter_bytes(u->a, -1)), u->packed, NULL, 0)) break;
            if (n > MSBD_ARCH_SHOWN) { Say(r, MSBD_ARCH_LONG, "more than %u items", MSBD_ARCH_SHOWN); break; }
        }
    }
    if (r->code == MSBD_ARCH_OK && !n) Say(r, MSBD_ARCH_EMPTY, "no entry");
    if (r->code == MSBD_ARCH_OK) {
        u->enc = MANamesGuess((const char *const *)u->raw, u->rawCount, job->langs, job->langCount); u->encKnown = 1;
        for (uint32_t i = 0; i < n; i++) {
            char *shown = MANameDecoded(rows[i].raw ?: "", u->enc), safe[PATH_MAX];
            if (shown && MSBDArchSafePath(shown, Dos(u), safe, sizeof safe) && !MSBDArchIsMacExtra(safe)) hooks->entry(hooks->ctx, i, safe, rows[i].kind, rows[i].size, rows[i].mtime, rows[i].locked);
            else r->skipped++;
            free(shown);
        }
    }
    for (uint32_t i = 0; i < n; i++) free(rows[i].raw);
    free(rows);
    Close(u);
    for (int i = 0; i < u->rawCount; i++) free(u->raw[i]);
    free(u->raw); free(u->parts);
}

// ---- writing, below the stage folder only -------------------------------------------------------------------------------------------------
typedef struct { char *path, *target; } Link;
typedef struct { char *path; mode_t mode; struct timespec at; } Dir;
typedef struct { Link *links; size_t linkCount; Dir *dirs; size_t dirCount; int fd; char last[PATH_MAX]; uint64_t written, looked; uint32_t made; uint32_t block; } Out;   // (made: items on the disk; block: the least each takes there)

// A name the disk does not take (FAT and exFAT refuse some signs): those signs become "_". 1: it is another name now.
#ifdef MSBD_ARCH_TEST_NAMES   // (the Mac test: a disk that refuses ":" and "." at the end, as such a drive does)
int MATestDisk = 0;
static int Refused(const char *leaf) { size_t n = strlen(leaf); if (!MATestDisk || (!strchr(leaf, ':') && leaf[n - 1] != '.')) return 0; errno = EINVAL; return 1; }
#else
static int Refused(const char *leaf) { (void)leaf; return 0; }
#endif
static int Plain(const char *leaf, char *out, size_t cap) {
    if (errno != EINVAL && errno != EILSEQ) return 0;
    snprintf(out, cap, "%s", leaf);
    for (char *p = out; *p; p++) if (strchr("<>:\"|?*\\", *p)) *p = '_';
    size_t n = strlen(out); while (n > 0 && (out[n - 1] == ' ' || out[n - 1] == '.')) out[--n] = '_';
    return strcmp(leaf, out) != 0;
}
static int Folder(Out *o, int in, const char *name) {   // (opened, made first where it is missing)
    int fd = Refused(name) ? -1 : openat(in, name, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
    if (fd < 0 && errno == ENOENT && mkdirat(in, name, 0755) == 0) { o->made++; fd = openat(in, name, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC); }
    return fd;
}
// The folder an entry goes into, opened part by part (made where missing). Never through a link: there is none yet, and none would be followed.
static int Parent(Out *o, int stage, const char *path, const char **leaf) {
    const char *slash = strrchr(path, '/');
    *leaf = slash ? slash + 1 : path;
    size_t n = slash ? (size_t)(slash - path) : 0;
    if (o->fd >= 0 && strlen(o->last) == n && !memcmp(o->last, path, n)) return o->fd;
    if (o->fd >= 0) { close(o->fd); o->fd = -1; }
    int fd = openat(stage, ".", O_RDONLY | O_DIRECTORY | O_CLOEXEC);
    char part[NAME_MAX + 1], other[NAME_MAX + 1];
    for (size_t i = 0; fd >= 0 && i < n; ) {
        size_t k = i; while (k < n && path[k] != '/') k++;
        if (k - i > NAME_MAX) { close(fd); errno = ENAMETOOLONG; return -1; }
        memcpy(part, path + i, k - i); part[k - i] = 0; i = k + 1;
        int next = Folder(o, fd, part);
        if (next < 0 && Plain(part, other, sizeof other)) next = Folder(o, fd, other);
        int err = errno; close(fd); fd = next; errno = err;
    }
    if (fd < 0) return -1;
    o->fd = fd; memcpy(o->last, path, n); o->last[n] = 0;
    return fd;
}
static uint32_t Block(int stage) { struct statfs fs; return fstatfs(stage, &fs) == 0 ? MIN(MAX((uint32_t)fs.f_bsize, MSBD_ARCH_ITEM), 1u << 20) : MSBD_ARCH_ITEM; }
static int Room(Run *u, uint64_t more) {   // (room for `more` and what must stay free)
    struct statfs fs; if (fstatfs(u->job->stage, &fs) != 0) return 1;
    uint64_t room = (uint64_t)fs.f_bavail * fs.f_bsize;
    if (more <= room && room - more >= u->job->room + (32u << 20)) return 1;
    Say(u->r, MSBD_ARCH_SPACE, "the disk is nearly full"); return 0;
}
// Asked for everything that is written, an empty file or folder too (it takes a block). Room: looked at every 16 MB. What an entry says about its size is
// never believed.
static int Grow(Run *u, Out *o, uint64_t more) {
    o->written += more; u->r->bytes = o->written;
    uint64_t least = o->written + (uint64_t)o->made * MSBD_ARCH_ITEM, takes;
    if (!u->allowBig && MSBDArchSuspicious(u->packed, least)) {
        if (!u->hooks->big || !u->hooks->big(u->hooks->ctx, least, u->packed, u->r->items)) { u->stopped = 1; Say(u->r, MSBD_ARCH_CANCELLED, "out of proportion"); return 0; }
        u->allowBig = 1;
    }
    if (!o->block) o->block = Block(u->job->stage);
    takes = o->written + (uint64_t)o->made * o->block;
    if (takes - o->looked >= (16u << 20) || !o->looked) { o->looked = MAX(takes, 1); if (!Room(u, 0)) return 0; }
    return 1;
}
static int WriteFail(Run *u, const char *what) {
    int e = errno;
    Say(u->r, e == ENOSPC || e == EDQUOT ? MSBD_ARCH_SPACE : e == EFBIG ? MSBD_ARCH_LARGE : MSBD_ARCH_WRITE, "%s: %s", what, strerror(e));
    return 0;
}
// A hole in a file. It may take no room here, but it does on a drive that can't store one, and wherever the file is copied to: it is asked about and looked
// for room like anything written, before it is made. In pieces, so Cancel is heard while a drive writes its zeros.
static int Hole(Run *u, Out *o, int fd, uint64_t from, uint64_t to, const char *name) {
    if (!Room(u, to - from) || !Grow(u, o, to - from)) return 0;
    while (from < to) {
        from = to - from > (64u << 20) ? from + (64u << 20) : to;
        if (ftruncate(fd, (off_t)from) != 0) return WriteFail(u, "size");
        if (Tick(u, u->total ? o->written : 0, u->total, name, 0)) return 0;
    }
    return 1;
}
static int Data(Run *u, Out *o, int fd, uint64_t declared, int locked, const char *name) {
    const void *buf; size_t len; la_int64_t off; uint64_t end = 0, high = 0;
    for (;;) {
        int rc = archive_read_data_block(u->a, &buf, &len, &off);
        if (rc == ARCHIVE_EOF) { if (off > 0) end = MAX(end, (uint64_t)off); break; }
        if (rc != ARCHIVE_OK) {   // (also a checksum that does not match, and a warning: the file is not what was packed)
            // (one wrong password in 256 passes the zip's first look, two in a row hardly: once more it is asked for, unless it has unpacked an item already)
            if (locked && u->pass && Family(u) == ARCHIVE_FORMAT_ZIP && !u->proved && !u->slipped++) { u->r->code = -1; return 0; }
            Failed(u, "data"); return 0;
        }
        if (off < 0 || (uint64_t)off + len < (uint64_t)off) { Say(u->r, MSBD_ARCH_DAMAGED, "an offset that is none"); return 0; }
        uint64_t to = (uint64_t)off + len;
        if (to > high) {
            if ((uint64_t)off > high && (uint64_t)off - high > (1u << 20)) { if (!Hole(u, o, fd, high, (uint64_t)off, name)) return 0; high = (uint64_t)off; }
            if (!Grow(u, o, to - high)) return 0;
            high = to;
        }
        const char *p = buf; size_t left = len; off_t at = (off_t)off;
        while (left) { ssize_t w = pwrite(fd, p, left, at); if (w < 0) { if (errno == EINTR) continue; if (errno == EINVAL && (uint64_t)at + left > UINT32_MAX) errno = EFBIG; return WriteFail(u, "write"); } p += w; at += w; left -= (size_t)w; }
        uint64_t in = (uint64_t)MAX(0, archive_filter_bytes(u->a, -1));
        if (u->total ? Tick(u, o->written, u->total, name, 0) : Tick(u, MIN(in, u->packed), u->packed, name, 0)) return 0;
    }
    if (end > high && declared && (!high || end <= declared)) { if (!Hole(u, o, fd, high, end, name)) return 0; high = end; }
    struct stat st;
    if (fstat(fd, &st) == 0 && (uint64_t)st.st_size < high && ftruncate(fd, (off_t)high) != 0) return WriteFail(u, "size");
    return 1;
}
static int NewFileNamed(int dir, const char *leaf, int flags) {
    int fd = Refused(leaf) ? -1 : openat(dir, leaf, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC | flags, 0600);
    if (fd < 0 && errno == EEXIST) {   // (the same name twice: the later one counts, as with tar. Taken away, never written into: it may be linked)
        struct stat st;
        if (fstatat(dir, leaf, &st, AT_SYMLINK_NOFOLLOW) == 0 && S_ISDIR(st.st_mode)) { errno = EISDIR; return -1; }
        if (unlinkat(dir, leaf, 0) == 0) fd = openat(dir, leaf, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC | flags, 0600);
    }
    return fd;
}
static int NewFile(Out *o, int dir, const char *leaf) {
    char other[NAME_MAX + 1]; int fd = NewFileNamed(dir, leaf, 0);
    if (fd < 0 && Plain(leaf, other, sizeof other)) fd = NewFileNamed(dir, other, 0);
    if (fd >= 0) o->made++;
    return fd;
}
static int OldFile(int dir, const char *leaf, int flags) {   // (one that was written before, under the name the disk took)
    char other[NAME_MAX + 1]; int fd = Refused(leaf) ? -1 : openat(dir, leaf, O_NOFOLLOW | O_CLOEXEC | flags);
    return fd < 0 && Plain(leaf, other, sizeof other) ? openat(dir, other, O_NOFOLLOW | O_CLOEXEC | flags) : fd;
}
static struct timespec When(struct archive_entry *e) {
    struct timespec t = { 0, UTIME_OMIT };
    if (archive_entry_mtime_is_set(e)) { t.tv_sec = archive_entry_mtime(e); t.tv_nsec = archive_entry_mtime_nsec(e); if (t.tv_nsec < 0 || t.tv_nsec > 999999999) t.tv_nsec = 0; if (t.tv_sec < 0 || t.tv_sec > 7258118400) t.tv_nsec = UTIME_OMIT; }
    return t;
}
static int HardLink(Run *u, Out *o, const char *path, const char *rawTarget) {   // (1 made, 0 not possible, -1 stopped)
    char *t = NameOf(u, rawTarget), safe[PATH_MAX]; const char *from, *leaf;
    int ok = t && MSBDArchSafePath(t, Dos(u), safe, sizeof safe); free(t);
    if (!ok || !strcmp(safe, path)) return 0;
    if (u->job->pick && u->job->strip) { size_t k = strlen(u->job->strip); if (strncmp(safe, u->job->strip, k)) return 0; memmove(safe, safe + k, strlen(safe + k) + 1); }
    int d = Parent(o, u->job->stage, safe, &from); if (d < 0) return 0;
    int src = OldFile(d, from, O_RDONLY | O_NONBLOCK); struct stat st;
    if (src < 0) return 0;
    if (fstat(src, &st) != 0 || !S_ISREG(st.st_mode)) { close(src); return 0; }
    int keep = dup(d), to = Parent(o, u->job->stage, path, &leaf), made = 0;
    if (to >= 0 && keep >= 0) {
        unlinkat(to, leaf, 0);
        if (!Refused(from) && !Refused(leaf) && linkat(keep, from, to, leaf, 0) == 0) { made = 1; o->made++; }
        else {   // (a drive without such links: a copy)
            int fd = NewFile(o, to, leaf); char *buf = fd >= 0 ? malloc(BLOCK) : NULL; ssize_t n = -1;
            while (buf && (n = read(src, buf, BLOCK)) > 0) { if (!Grow(u, o, (uint64_t)n) || write(fd, buf, (size_t)n) != n || Tick(u, o->written, u->total, NULL, 0)) { n = -2; break; } }
            free(buf); if (fd >= 0) close(fd);
            made = n == 0 ? 1 : n == -2 && u->r->code != MSBD_ARCH_OK ? -1 : 0;
            if (n == -2 && u->r->code == MSBD_ARCH_OK) { WriteFail(u, "copy"); made = -1; }
        }
    }
    if (keep >= 0) close(keep);
    close(src);
    return made;
}
static int Entry(Run *u, Out *o, struct archive_entry *e, const char *path) {   // (0: stopped)
    const char *leaf, *hard = archive_entry_hardlink(e); int stage = u->job->stage;
    mode_t type = archive_entry_filetype(e), mode = archive_entry_perm(e) & 0755;   // (no set-uid, no set-gid, nobody else may write)
    if (type == 0 && !hard) type = AE_IFREG;
    if (type == AE_IFDIR) {
        char probe[PATH_MAX + 2]; snprintf(probe, sizeof probe, "%s/.", path);
        if (Parent(o, stage, probe, &leaf) < 0) { if (errno == ENOTDIR || errno == ELOOP || errno == EEXIST) { u->r->skipped++; return 1; } return WriteFail(u, "folder"); }
        if (!Grow(u, o, 0)) return 0;
        if (!(o->dirCount % 256)) { Dir *d = realloc(o->dirs, sizeof *d * (o->dirCount + 256)); if (!d) { Say(u->r, MSBD_ARCH_MEMORY, "no memory"); return 0; } o->dirs = d; }
        o->dirs[o->dirCount] = (Dir){ strdup(path), (archive_entry_perm(e) ? mode : 0755) | 0700, When(e) }; if (o->dirs[o->dirCount].path) o->dirCount++;
        u->r->items++;
        return 1;
    }
    if (type == AE_IFLNK) {
        const char *t = archive_entry_symlink(e); if (!t) t = archive_entry_symlink_utf8(e);
        char *shown = t ? NameOf(u, t) : NULL;
        int safe = shown ? MSBDArchSafeLink(path, shown) : 0;
        if (!safe || (safe == 2 && u->job->pick)) { free(shown); u->r->skipped++; return 1; }
        if (safe == 2) u->r->top = 1;
        o->made++; if (!Grow(u, o, 0)) { free(shown); return 0; }
        if (!(o->linkCount % 256)) { Link *l = realloc(o->links, sizeof *l * (o->linkCount + 256)); if (!l) { free(shown); Say(u->r, MSBD_ARCH_MEMORY, "no memory"); return 0; } o->links = l; }
        o->links[o->linkCount] = (Link){ strdup(path), shown }; if (o->links[o->linkCount].path) o->linkCount++; else free(shown);
        return 1;
    }
    if (type != AE_IFREG && !hard) { u->r->skipped++; return 1; }   // (a device, a pipe, a socket)
    int fd = -1;
    if (hard) {
        int h = HardLink(u, o, path, hard);
        if (h < 0) return 0;
        if (!h) { u->r->skipped++; return 1; }
        u->r->items++;
        if (!archive_entry_size_is_set(e) || archive_entry_size(e) <= 0) return 1;
        int d = Parent(o, stage, path, &leaf); if (d < 0) return WriteFail(u, "folder");
        fd = OldFile(d, leaf, O_WRONLY);    // (cpio: the last of the linked names brings the contents)
        if (fd < 0) return WriteFail(u, "file");
        u->r->items--;
    } else {
        int d = Parent(o, stage, path, &leaf);
        if (d < 0) { if (errno == ENOTDIR || errno == ELOOP) { u->r->skipped++; return 1; } return WriteFail(u, "folder"); }   // (a file has the name of a folder it needs)
        fd = NewFile(o, d, leaf);
        if (fd < 0 && errno == EISDIR) { u->r->skipped++; return 1; }
        if (fd < 0) return WriteFail(u, "file");
        if (!Grow(u, o, 0)) { close(fd); return 0; }
    }
    int locked = archive_entry_is_encrypted(e) > 0; uint64_t declared = archive_entry_size_is_set(e) && archive_entry_size(e) > 0 ? (uint64_t)archive_entry_size(e) : 0;
    int ok = Data(u, o, fd, declared, locked, path);
    if (ok) {
        if (locked && declared) u->proved = 1;
        fchmod(fd, (archive_entry_perm(e) ? mode : 0644) | 0600);
        struct timespec at[2] = { { 0, UTIME_OMIT }, When(e) }; futimens(fd, at);
        u->r->items++;
    }
    if (close(fd) != 0 && ok) return WriteFail(u, "close");
    return ok;
}
static void Finish(Run *u, Out *o) {   // (the links, then the folders' own dates: writing into them had changed those)
    for (size_t i = 0; i < o->linkCount; i++) {
        const char *leaf; int d = Parent(o, u->job->stage, o->links[i].path, &leaf);
        if (d >= 0 && symlinkat(o->links[i].target, d, leaf) == 0) u->r->items++; else u->r->skipped++;
    }
    if (o->fd >= 0) { close(o->fd); o->fd = -1; }
    for (size_t i = o->dirCount; i-- > 0; ) {
        char probe[PATH_MAX + 2]; const char *leaf; snprintf(probe, sizeof probe, "%s/.", o->dirs[i].path);
        int d = Parent(o, u->job->stage, probe, &leaf);
        if (d < 0) continue;
        fchmod(d, o->dirs[i].mode); struct timespec at[2] = { { 0, UTIME_OMIT }, o->dirs[i].at }; futimens(d, at);
    }
}
int MAClear(int folder) {
    // (some names read, the list closed again, then they go: one open folder per level, however deep it is, and no list read on while its names go, where
    //  some drives leave names out. Once more until a look finds nothing; a look that could take nothing away is the end)
    enum { SOME = 64 }; char (*names)[NAME_MAX * 3 + 1] = malloc(SOME * sizeof *names); if (!names) return -1;
    int n, gone;
    do {
        int fd = openat(folder, ".", O_RDONLY | O_DIRECTORY | O_CLOEXEC); DIR *d = fd >= 0 ? fdopendir(fd) : NULL; struct dirent *e;
        n = gone = 0;
        if (!d) { if (fd >= 0) close(fd); n = 1; break; }
        while (n < SOME && (e = readdir(d))) if (strcmp(e->d_name, ".") && strcmp(e->d_name, "..")) snprintf(names[n++], sizeof *names, "%s", e->d_name);
        closedir(d);
        for (int i = 0; i < n; i++) {
            int sub = openat(folder, names[i], O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
            if (sub >= 0) { fchmod(sub, 0700); MAClear(sub); close(sub); }
            if (unlinkat(folder, names[i], sub >= 0 ? AT_REMOVEDIR : 0) == 0) gone++;
        }
    } while (n && gone);
    free(names);
    return n ? -1 : 0;
}

// ---- unpacking -------------------------------------------------------------------------------------------------------------------------------
static int Picked(const MAJob *j, uint32_t i) {   // (in the order listed: a binary search)
    if (!j->pick) return 1;
    uint32_t lo = 0, hi = j->pickCount;
    while (lo < hi) { uint32_t m = (lo + hi) / 2; if (j->pick[m] == i) return 1; if (j->pick[m] < i) lo = m + 1; else hi = m; }
    return 0;
}
// First through the headers, where that costs little: how much it will be (refused before a byte is written when it can't fit), and all the names, so an
// old encoding is recognised from the whole archive.
static int Look(Run *u) {
    if (!Open(u)) return 0;
    struct archive_entry *e; char one[1100]; int h = Header(u, &e);
    if (h < 0) return 0;
    if (h == 0) { Close(u); return 1; }
    if (!Quick(u)) { Close(u); return 1; }
    uint64_t sum = 0, disk = 0, block = Block(u->job->stage); uint32_t i = 0; int locked = 0;
    do {
        if (Picked(u->job, i)) {
            uint64_t s = archive_entry_size_is_set(e) && archive_entry_size(e) > 0 ? (uint64_t)archive_entry_size(e) : 0;
            sum = sum + s < sum ? UINT64_MAX : sum + s; u->count++;
            uint64_t on = s > UINT64_MAX - block ? s : (s / block + (s % block || !s)) * block; disk = disk + on < disk ? UINT64_MAX : disk + on;
            // (asked at once, not when the whole list was read: that alone can take long)
            if (u->count > MSBD_ARCH_MANY && !u->allowBig) {
                if (!u->hooks->big || !u->hooks->big(u->hooks->ctx, sum, u->packed, u->count)) { u->stopped = 1; Say(u->r, MSBD_ARCH_CANCELLED, "very many items"); return 0; }
                u->allowBig = 1;
            }
            if (archive_entry_is_encrypted(e) > 0) locked = 1;
        }
        Remember(u, RawName(u, e, one, sizeof one)); i++;
        if (Tick(u, 0, 0, NULL, 0)) return 0;
    } while ((h = Header(u, &e)) > 0);
    if (h < 0) return 0;
    if (locked && Family(u) != ARCHIVE_FORMAT_ZIP) { Say(u->r, MSBD_ARCH_LOCKED, "encrypted entries"); return 0; }
    Close(u);
    u->enc = MANamesGuess((const char *const *)u->raw, u->rawCount, u->job->langs, u->job->langCount); u->encKnown = 1;
    struct statfs fs;
    if (fstatfs(u->job->stage, &fs) == 0) {
        uint64_t room = (uint64_t)fs.f_bavail * fs.f_bsize;
        if (disk > room || room - disk < u->job->room) { Say(u->r, MSBD_ARCH_SPACE, "%llu", (unsigned long long)sum); return 0; }
    }
    if (!u->allowBig && MSBDArchSuspicious(u->packed, MAX(sum, (uint64_t)u->count * MSBD_ARCH_ITEM))) {
        if (!u->hooks->big || !u->hooks->big(u->hooks->ctx, sum, u->packed, u->count)) { u->stopped = 1; Say(u->r, MSBD_ARCH_CANCELLED, "out of proportion"); return 0; }
        u->allowBig = 1;
    }
    u->total = sum;
    return 1;
}
void MAUnpack(const MAJob *job, const MAHooks *hooks, MAResult *r) {
    memset(r, 0, sizeof *r);
    Run run = { .job = job, .hooks = hooks, .r = r, .enc = -1 }, *u = &run;
    size_t sl = job->strip ? strlen(job->strip) : 0;
    if (job->strip && (!sl || job->strip[sl - 1] != '/')) Say(r, MSBD_ARCH_WRITE, "a folder to leave off that is none");   // (half a name left off would make another path)
    else if (FindParts(u) && Look(u)) for (;;) {
        Out out = { .fd = -1 }, *o = &out; struct archive_entry *e; int h = -1; uint32_t i = 0, seen = 0; char one[1100], safe[PATH_MAX];
        r->items = r->skipped = 0; r->bytes = 0; r->top = 0;
        if (Open(u)) {
            while ((h = Header(u, &e)) > 0) {
                uint32_t mine = i++;
                if (!Picked(job, mine)) { if (Tick(u, o->written, u->total, NULL, 0)) break; continue; }
                if (i > MSBD_ARCH_MANY && !u->allowBig) {
                    if (!hooks->big || !hooks->big(hooks->ctx, o->written, u->packed, i)) { u->stopped = 1; Say(r, MSBD_ARCH_CANCELLED, "very many items"); break; }
                    u->allowBig = 1;
                }
                if (archive_entry_is_encrypted(e) > 0 && Family(u) != ARCHIVE_FORMAT_ZIP) { Say(r, MSBD_ARCH_LOCKED, "an encrypted entry"); break; }
                seen++;
                char *name = NameOf(u, RawName(u, e, one, sizeof one));
                int fine = name && MSBDArchSafePath(name, Dos(u), safe, sizeof safe); free(name);
                if (!fine) { if (archive_entry_filetype(e) != AE_IFDIR) r->skipped++; continue; }
                if (MSBDArchIsMacExtra(safe)) { seen--; continue; }
                const char *path = safe;
                if (job->pick && job->strip) { size_t k = strlen(job->strip); if (!strncmp(safe, job->strip, k) && safe[k]) path = safe + k; }
                if (!Entry(u, o, e, path)) break;
                if (Tick(u, u->total ? o->written : (uint64_t)MIN((uint64_t)MAX(0, archive_filter_bytes(u->a, -1)), u->packed), u->total ?: u->packed, path, 0)) break;
            }
        }
        if (h == 0 && r->code == MSBD_ARCH_OK) Finish(u, o);
        if (o->fd >= 0) close(o->fd);
        for (size_t k = 0; k < o->linkCount; k++) { free(o->links[k].path); free(o->links[k].target); }
        for (size_t k = 0; k < o->dirCount; k++) free(o->dirs[k].path);
        free(o->links); free(o->dirs);
        Close(u);
        if (r->code == -1) {   // (the password was a wrong one after all, or the archive is damaged: asked again, from the start)
            r->code = MSBD_ARCH_OK; r->detail[0] = 0; u->again = 1;
            if (MAClear(job->stage) == 0) continue;
            Say(r, MSBD_ARCH_WRITE, "the first try can't be cleared away");   // (never unpacked over what a wrong password left)
        }
        if (r->code == MSBD_ARCH_OK && !r->items) Say(r, seen && r->skipped ? MSBD_ARCH_UNSAFE : MSBD_ARCH_EMPTY, "nothing written");
        break;
    }
    Close(u);
    if (r->code != MSBD_ARCH_OK) MAClear(job->stage);
    if (u->pass) { memset_s(u->pass, strlen(u->pass), 0, strlen(u->pass)); free(u->pass); }
    for (int i = 0; i < u->rawCount; i++) free(u->raw[i]);
    free(u->raw); free(u->parts);
}
const char *MAGuess(const char *const *names, int count, const char *const *langs, int langCount) { return MANamesEncodingName(MANamesGuess(names, count, langs, langCount)); }

// ---- making one ------------------------------------------------------------------------------------------------------------------------------
static int PackCode(struct archive *a) { int e = archive_errno(a); return e == ENOSPC || e == EDQUOT ? MSBD_ARCH_SPACE : e == EFBIG ? MSBD_ARCH_LARGE : MSBD_ARCH_WRITE; }
// (the walk goes by paths, and what is packed can lie in a folder another app writes: a folder swapped for a link while a large file before it was read
// would bring somebody else's files into the archive. So nothing is opened or read, not even a link's words, with a link anywhere on the way)
static int PackOpen(const char *p, int flags) { return open(p, O_RDONLY | O_NOFOLLOW_ANY | O_CLOEXEC | flags); }
static ssize_t PackLink(const char *p, char *to, size_t size) {
    char up[PATH_MAX]; const char *s = strrchr(p, '/'); if (!s || (size_t)(s - p) >= sizeof up) { errno = ENAMETOOLONG; return -1; }
    memcpy(up, p, (size_t)(s - p)); up[s - p] = 0;
    int d = PackOpen(*up ? up : "/", O_DIRECTORY); if (d < 0) return -1;
    ssize_t n = readlinkat(d, s + 1, to, size); int e = errno; close(d); errno = e; return n;
}
static int PackOne(Run *u, struct archive *a, FTSENT *f, const char *name, uint64_t *done) {
    if (!(u->r->items & 1023) && !Room(u, 0)) return 0;   // (a full disk upsets the whole iPad: looked at before the first item, every 1024 and every 16 MB)
    struct archive_entry *e = archive_entry_new(); if (!e) { Say(u->r, MSBD_ARCH_MEMORY, "no memory"); return 0; }
    const struct stat *st = f->fts_statp; int fd = -1, ok = 1; char target[PATH_MAX];
    archive_entry_set_pathname(e, name);
    archive_entry_set_mtime(e, st->st_mtimespec.tv_sec, st->st_mtimespec.tv_nsec);
    archive_entry_set_perm(e, st->st_mode & 0777);      // (the owner is not written: it says nothing on another device)
    if (S_ISDIR(st->st_mode)) {
        int d = PackOpen(f->fts_accpath, O_DIRECTORY); if (d < 0) { archive_entry_free(e); Say(u->r, MSBD_ARCH_READ, "%s: %s", name, strerror(errno)); return 0; }
        close(d); archive_entry_set_filetype(e, AE_IFDIR); archive_entry_set_size(e, 0); }
    else if (S_ISLNK(st->st_mode)) {
        ssize_t n = PackLink(f->fts_accpath, target, sizeof target - 1); if (n < 0) { archive_entry_free(e); Say(u->r, MSBD_ARCH_READ, "%s: %s", name, strerror(errno)); return 0; }
        target[n] = 0; archive_entry_set_filetype(e, AE_IFLNK); archive_entry_set_symlink(e, target); archive_entry_set_size(e, 0);
    } else {
        fd = PackOpen(f->fts_accpath, O_NONBLOCK); struct stat now;   // (a pipe put in its place meanwhile: opening it would wait for ever)
        if (fd < 0 || fstat(fd, &now) != 0) { archive_entry_free(e); if (fd >= 0) close(fd); Say(u->r, MSBD_ARCH_READ, "%s: %s", name, strerror(errno)); return 0; }
        if (!S_ISREG(now.st_mode)) { archive_entry_free(e); close(fd); Say(u->r, MSBD_ARCH_READ, "%s: it is no file any more", name); return 0; }
        archive_entry_set_filetype(e, AE_IFREG); archive_entry_set_size(e, now.st_size);
    }
    if (archive_write_header(a, e) < ARCHIVE_WARN) { Say(u->r, PackCode(a), "%s", archive_error_string(a) ?: "?"); ok = 0; }
    if (ok && fd >= 0) {
        char *buf = malloc(BLOCK); ssize_t n = 0; uint64_t left = (uint64_t)archive_entry_size(e);
        while (buf && left && (n = read(fd, buf, MIN(left, (uint64_t)BLOCK))) > 0) {
            if (archive_write_data(a, buf, (size_t)n) < 0) { Say(u->r, PackCode(a), "%s", archive_error_string(a) ?: "?"); ok = 0; break; }
            left -= (uint64_t)n; *done += (uint64_t)n;
            if (Tick(u, *done, u->total, name, 0)) { ok = 0; break; }
            if (*done - u->looked >= (16u << 20)) { u->looked = *done; if (!Room(u, 0)) { ok = 0; break; } }
        }
        free(buf);
        if (ok && left) { Say(u->r, MSBD_ARCH_READ, "%s: it became shorter while it was read", name); ok = 0; }
    }
    if (fd >= 0) close(fd);
    if (ok && archive_write_finish_entry(a) < ARCHIVE_WARN) { Say(u->r, MSBD_ARCH_WRITE, "%s", archive_error_string(a) ?: "?"); ok = 0; }
    archive_entry_free(e);
    if (ok) u->r->items++;
    return ok;
}
void MAPack(const char *const *items, int count, int dir, const char *leaf, int tgz, const char *password, uint64_t room, const MAHooks *hooks, MAResult *r) {
    memset(r, 0, sizeof *r);
    const MAJob job = { .stage = dir, .room = room }; Run run = { .job = &job, .hooks = hooks, .r = r }, *u = &run; struct stat st; int out = -1;
    if (count < 1) { Say(r, MSBD_ARCH_EMPTY, "nothing"); return; }
    if (!leaf || !*leaf || strchr(leaf, '/')) { Say(r, MSBD_ARCH_WRITE, "not a name"); return; }
    if (fstatat(dir, leaf, &st, AT_SYMLINK_NOFOLLOW) == 0) { Say(r, MSBD_ARCH_WRITE, "it is there already"); return; }
    struct archive *a = archive_write_new();
    if (tgz) { archive_write_set_format_pax_restricted(a); archive_write_add_filter_gzip(a); }
    else {
        archive_write_set_format_zip(a); archive_write_add_filter_none(a); archive_write_set_bytes_per_block(a, 0);
        archive_write_set_format_option(a, "zip", "hdrcharset", "UTF-8");
        if (password && (archive_write_set_format_option(a, "zip", "encryption", "aes256") != ARCHIVE_OK || archive_write_set_passphrase(a, password) != ARCHIVE_OK))
            Say(r, MSBD_ARCH_KIND, "no encryption: %s", archive_error_string(a) ?: "?");   // (never without the password that was asked for)
    }
    uint64_t done = 0;
    for (int pass = 0; pass < 2 && r->code == MSBD_ARCH_OK; pass++) {   // (first how much it is, then the work)
        if (pass == 1) {
            // (made anew in that very folder, through no link: whoever puts something under this name meanwhile stops it)
            out = openat(dir, leaf, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0644);
            if (out < 0) { WriteFail(u, "the archive"); break; }
            if (archive_write_open_fd(a, out) != ARCHIVE_OK) { Say(r, MSBD_ARCH_WRITE, "%s", archive_error_string(a) ?: "?"); break; }
        }
        for (int i = 0; i < count && r->code == MSBD_ARCH_OK; i++) {
            char root[PATH_MAX]; if (snprintf(root, sizeof root, "%s", items[i]) >= (int)sizeof root) { Say(r, MSBD_ARCH_READ, "its path is too long"); break; }
            size_t n = strlen(root); while (n > 1 && root[n - 1] == '/') root[--n] = 0;
            const char *slash = strrchr(root, '/'); size_t skip = slash ? (size_t)(slash - root) + 1 : 0;
            char *const list[] = { root, NULL };
            FTS *f = fts_open(list, FTS_PHYSICAL | FTS_NOCHDIR, NULL); FTSENT *x;
            if (!f) { Say(r, MSBD_ARCH_READ, "%s", strerror(errno)); break; }
            while (r->code == MSBD_ARCH_OK && (x = fts_read(f))) {
                if (x->fts_info == FTS_DP) continue;
                if (x->fts_info == FTS_DNR || x->fts_info == FTS_ERR || x->fts_info == FTS_NS) { Say(r, MSBD_ARCH_READ, "%s: %s", x->fts_path + skip, strerror(x->fts_errno)); break; }
                if (!strcmp(x->fts_name, ".DS_Store")) continue;
                if (MSBDArchCloudStub(x->fts_path, x->fts_name)) { Say(r, MSBD_ARCH_CLOUD, "%.*s", (int)strlen(x->fts_name) - 8, x->fts_name + 1); break; }   // (else a few bytes would go into the archive in the place of the file, without a word)
                mode_t t = x->fts_statp->st_mode; if (!S_ISREG(t) && !S_ISDIR(t) && !S_ISLNK(t)) { if (pass) r->skipped++; continue; }
                if (!pass) { if (S_ISREG(t)) u->total += (uint64_t)x->fts_statp->st_size; Tick(u, 0, 0, NULL, 0); continue; }
                if (!PackOne(u, a, x, x->fts_path + skip, &done)) break;
            }
            fts_close(f);
        }
    }
    if (r->code == MSBD_ARCH_OK && archive_write_close(a) != ARCHIVE_OK) Say(r, PackCode(a), "%s", archive_error_string(a) ?: "?");
    archive_write_free(a);
    if (out < 0) return;
    if (fstat(out, &st) == 0) r->bytes = (uint64_t)st.st_size;
    if (close(out) != 0) WriteFail(u, "the archive");
    if (r->code != MSBD_ARCH_OK) unlinkat(dir, leaf, 0);
}
