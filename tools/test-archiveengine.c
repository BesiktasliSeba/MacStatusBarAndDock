// test-archiveengine.c -- see test-archiveengine.sh. Modes: `all <fixtures>`, `fuzz <fixtures> <seconds> <seed>`.
#include "../archivehelper/Engine.h"
#include "../common/ArchiveRule.h"
#include "archive.h"
#include "archive_entry.h"
#include <CoreFoundation/CoreFoundation.h>
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <signal.h>
#include <sys/resource.h>
#include <sys/param.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>
#include <zlib.h>

static int fails, rows; static char T[PATH_MAX];
static void ok(int good, const char *fmt, ...) { va_list ap; va_start(ap, fmt); printf("%s  ", good ? "PASS" : "FAIL"); vprintf(fmt, ap); printf("\n"); va_end(ap); rows++; if (!good) fails++; }

// ---- hooks ---------------------------------------------------------------------------------------------------------------------------------
typedef struct { const char *pass[4]; int passes, agains, bigs, goOn, cancelAt, ticks, halts, haltAt; void (*first)(void); int swapAt; void (*swap)(void);  char list[8192]; int listed, locked; } H;
static int tick(void *c, uint64_t d, uint64_t t, uint32_t i, const char *n) { (void)d; (void)t; (void)i; (void)n; H *h = c; h->ticks++; if (h->first) { h->first(); h->first = NULL; } return h->cancelAt && h->ticks >= h->cancelAt; }
static int halt(void *c) { H *h = c; h->halts++; if (h->swap && h->halts == h->swapAt) h->swap(); return h->haltAt && h->halts >= h->haltAt; }
static char *pass(void *c, int again) { H *h = c; if (again) h->agains++; if (h->passes >= 4 || !h->pass[h->passes]) return NULL; return strdup(h->pass[h->passes++]); }
static int big(void *c, uint64_t a, uint64_t b, uint32_t n) { (void)a; (void)b; (void)n; H *h = c; h->bigs++; return h->goOn; }
static void entry(void *c, uint32_t i, const char *n, int k, uint64_t s, int64_t m, int l) { (void)m; H *h = c; size_t u = strlen(h->list); snprintf(h->list + u, sizeof h->list - u, "%u:%s:%d:%llu\n", i, n, k, (unsigned long long)s); h->listed++; h->locked += l; }
static MAHooks hooks(H *h) { return (MAHooks){ h, halt, tick, pass, big, entry }; }

// ---- files ---------------------------------------------------------------------------------------------------------------------------------
static char *P(const char *fmt, ...) { static char b[8][PATH_MAX]; static int k; k = (k + 1) % 8; va_list ap; va_start(ap, fmt); vsnprintf(b[k], PATH_MAX, fmt, ap); va_end(ap); return b[k]; }
static void put(const char *p, const void *d, size_t n) { int fd = open(p, O_WRONLY | O_CREAT | O_TRUNC, 0644); if (fd < 0 || write(fd, d, n) != (ssize_t)n) { printf("FAIL  cannot write %s\n", p); exit(2); } close(fd); }
static char *get(const char *p, size_t *n) { int fd = open(p, O_RDONLY); if (fd < 0) { *n = 0; return NULL; } struct stat st; fstat(fd, &st); char *b = malloc((size_t)st.st_size + 1); *n = (size_t)read(fd, b, (size_t)st.st_size); b[*n] = 0; close(fd); return b; }
static int holds(const char *p, const char *text) { size_t n; char *b = get(p, &n); int r = b && n == strlen(text) && !memcmp(b, text, n); free(b); return r; }
static int count(const char *dir) { int n = 0; DIR *d = opendir(dir); struct dirent *e; if (!d) return -1; while ((e = readdir(d))) if (strcmp(e->d_name, ".") && strcmp(e->d_name, "..")) n++; closedir(d); return n; }
static mode_t mode(const char *p) { struct stat st; return lstat(p, &st) ? 0 : st.st_mode & 07777; }
static int is(const char *p, mode_t t) { struct stat st; return lstat(p, &st) == 0 && (st.st_mode & S_IFMT) == t; }
// The room an archive is unpacked in: <T>/r/stage, with a canary beside it. Whatever an archive does, <T>/r holds these two and the canary is as it was.
static int Stage(void) {
    static int made; char *r = P("%s/r", T), *s = P("%s/r/stage", T);
    if (!made) { mkdir(r, 0755); made = 1; }
    int fd = open(s, O_RDONLY | O_DIRECTORY); if (fd >= 0) { MAClear(fd); close(fd); rmdir(s); }
    fd = open(r, O_RDONLY | O_DIRECTORY); if (fd >= 0) { MAClear(fd); close(fd); }
    mkdir(s, 0755); put(P("%s/r/canary", T), "untouched", 9);
    return open(s, O_RDONLY | O_DIRECTORY);
}
static void MAClearPath(const char *p) { int fd = open(p, O_RDONLY | O_DIRECTORY); if (fd >= 0) { MAClear(fd); close(fd); rmdir(p); } }
static int Inside(void) { return count(P("%s/r", T)) == 2 && holds(P("%s/r/canary", T), "untouched") && mode(P("%s/r/canary", T)) == 0644; }
static const char *S(const char *rel) { return P("%s/r/stage/%s", T, rel); }
static MAResult Unpack(const char *path, H *h, uint64_t room) {
    MAResult r; int fd = Stage(); static const char *const en[] = { "en-US" }; MAHooks k = hooks(h);
    MAJob j = { .path = path, .stage = fd, .langs = en, .langCount = 1, .room = room };
    MAUnpack(&j, &k, &r); close(fd); return r;
}

static uint64_t gPackRoom;
static void Pack(const char *const *items, int n, const char *out, int tgz, const char *pw, const MAHooks *k, MAResult *r) {
    char *d = strdup(out), *s = strrchr(d, '/'); *s = 0; int fd = open(d, O_RDONLY | O_DIRECTORY); MAPack(items, n, fd, s + 1, tgz, pw, gPackRoom, k, r); close(fd); free(d);
}

// ---- a zip made by hand, entry by entry: any name in any encoding, any mode, any lie ---------------------------------------------------------
typedef struct { const char *name, *data; size_t len; int utf8; unsigned mode; unsigned long claims; } Z;
static size_t le(unsigned char *b, unsigned long v, int n) { for (int i = 0; i < n; i++) b[i] = (unsigned char)(v >> 8 * i); return (size_t)n; }
static void Zip(const char *path, const Z *z, int n, int deflated) {
    size_t cap = 1 << 16; for (int i = 0; i < n; i++) cap += 2 * (z[i].len + strlen(z[i].name) + 200);
    unsigned char *b = calloc(1, cap), *c = calloc(1, cap); size_t o = 0, k = 0;
    for (int i = 0; i < n; i++) {
        size_t nl = strlen(z[i].name), at = o; unsigned long crc = crc32(0, (const Bytef *)z[i].data, (uInt)z[i].len);
        unsigned char *body = malloc(z[i].len + z[i].len / 100 + 100); size_t bl = z[i].len;
        if (deflated) { z_stream s = { 0 }; deflateInit2(&s, 9, Z_DEFLATED, -15, 8, Z_DEFAULT_STRATEGY); s.next_in = (Bytef *)z[i].data; s.avail_in = (uInt)z[i].len; s.next_out = body; s.avail_out = (uInt)(z[i].len + z[i].len / 100 + 100); deflate(&s, Z_FINISH); bl = s.total_out; deflateEnd(&s); } else memcpy(body, z[i].data, bl);
        unsigned long says = z[i].claims ?: z[i].len;
        #define HEAD(B, O) O += le(B + O, 20, 2); O += le(B + O, z[i].utf8 ? 0x800 : 0, 2); O += le(B + O, deflated ? 8 : 0, 2); O += le(B + O, 0, 2); O += le(B + O, 0x5021, 2); O += le(B + O, crc, 4); O += le(B + O, bl, 4); O += le(B + O, says, 4); O += le(B + O, nl, 2); O += le(B + O, 0, 2);
        o += le(b + o, 0x04034b50, 4); HEAD(b, o) memcpy(b + o, z[i].name, nl); o += nl; memcpy(b + o, body, bl); o += bl;
        k += le(c + k, 0x02014b50, 4); k += le(c + k, z[i].mode ? 0x0314 : 20, 2); HEAD(c, k) k += le(c + k, 0, 2); k += le(c + k, 0, 2); k += le(c + k, 0, 2); k += le(c + k, (unsigned long)z[i].mode << 16, 4); k += le(c + k, at, 4); memcpy(c + k, z[i].name, nl); k += nl;
        free(body);
    }
    size_t dir = o; memcpy(b + o, c, k); o += k;
    o += le(b + o, 0x06054b50, 4); o += le(b + o, 0, 4); o += le(b + o, (unsigned long)n, 2); o += le(b + o, (unsigned long)n, 2); o += le(b + o, k, 4); o += le(b + o, dir, 4); o += le(b + o, 0, 2);
    put(path, b, o); free(b); free(c);
}
// A tar with whatever is asked for (types: f file, d folder, l link, h hard link, c device, p pipe).
typedef struct { char type; const char *name, *data; mode_t mode; } R;
static void Tar(const char *path, const R *r, int n, int gz) {
    struct archive *a = archive_write_new(); archive_write_set_format_pax_restricted(a); if (gz) archive_write_add_filter_gzip(a); archive_write_open_filename(a, path);
    for (int i = 0; i < n; i++) {
        struct archive_entry *e = archive_entry_new(); archive_entry_set_pathname(e, r[i].name); archive_entry_set_perm(e, r[i].mode ?: 0644); archive_entry_set_mtime(e, 1000000000, 0);
        archive_entry_set_filetype(e, r[i].type == 'd' ? AE_IFDIR : r[i].type == 'l' ? AE_IFLNK : r[i].type == 'c' ? AE_IFCHR : r[i].type == 'p' ? AE_IFIFO : AE_IFREG);
        if (r[i].type == 'l') archive_entry_set_symlink(e, r[i].data); if (r[i].type == 'h') archive_entry_set_hardlink(e, r[i].data);
        size_t len = r[i].type == 'f' ? strlen(r[i].data) : 0; archive_entry_set_size(e, (la_int64_t)len);
        archive_write_header(a, e); if (len) archive_write_data(a, r[i].data, len); archive_entry_free(e);
    }
    archive_write_close(a); archive_write_free(a);
}
static void OldTar(const char *path, const R *r, int n) {   // (a tar.gz of the old kind: names as their bytes are, in no encoding it speaks of)
    gzFile g = gzopen(path, "wb");
    for (int i = 0; i < n; i++) {
        char h[1024] = ""; size_t len = strlen(r[i].data); unsigned sum = 0; snprintf(h, 100, "%s", r[i].name); memcpy(h + 100, "0000644", 7); memcpy(h + 108, "0000000", 7); memcpy(h + 116, "0000000", 7);
        snprintf(h + 124, 12, "%011o", (unsigned)len); memcpy(h + 136, "07346545000", 11); memset(h + 148, ' ', 8); h[156] = '0'; for (int k = 0; k < 512; k++) sum += (unsigned char)h[k]; snprintf(h + 148, 7, "%06o", sum);
        memcpy(h + 512, r[i].data, len); gzwrite(g, h, 1024);   // (contents under 512 bytes)
    }
    char end[1024] = ""; gzwrite(g, end, 1024); gzclose(g);
}
static size_t UU(const char *from, const char *to) {   // (libarchive's own test files come uuencoded)
    size_t n; char *b = get(from, &n); if (!b) return 0; unsigned char *out = malloc(n + 1); size_t o = 0; char *line = strstr(b, "begin "); line = line ? strchr(line, '\n') : NULL;
    while (line && *++line) {
        int len = (line[0] - 32) & 63; char *p = line + 1; if (!len) break;
        for (int left = len; left > 0; left -= 3, p += 4) { int v[4]; for (int k = 0; k < 4; k++) v[k] = (p[k] - 32) & 63; if (left > 0) out[o++] = (unsigned char)(v[0] << 2 | v[1] >> 4); if (left > 1) out[o++] = (unsigned char)(v[1] << 4 | v[2] >> 2); if (left > 2) out[o++] = (unsigned char)(v[2] << 6 | v[3]); }
        line = strchr(line, '\n');
    }
    put(to, out, o); free(out); free(b); return o;
}

static void Hostile(void) {
    char *a = strdup(P("%s/a.zip", T)), *t = strdup(P("%s/a.tar", T));
    Zip(a, (Z[]){ { "ok.txt", "fine", 4, 1, 0100644, 0 }, { "../evil", "x", 1, 1, 0100644, 0 }, { "a/../../evil", "x", 1, 1, 0100644, 0 }, { "a/..", "x", 1, 1, 0100644, 0 }, { "/r/abs", "abs", 3, 1, 0100644, 0 }, { "..\\win", "x", 1, 1, 0, 0 }, { "b\\c.txt", "win", 3, 1, 0, 0 } }, 7, 0);
    H h = { 0 }; MAResult r = Unpack(a, &h, 0);
    ok(r.code == 0 && Inside() && holds(S("ok.txt"), "fine") && holds(S("r/abs"), "abs") && holds(S("b/c.txt"), "win") && r.skipped == 4 && r.items == 3, "\"../\", an absolute path, \"..\\\": nothing outside, the good files there (code %d, %u written, %u left out)", r.code, r.items, r.skipped);
    Zip(a, (Z[]){ { "../evil", "x", 1, 1, 0100644, 0 } }, 1, 0); h = (H){ 0 }; r = Unpack(a, &h, 0);
    ok(r.code == MSBD_ARCH_UNSAFE && Inside() && count(S("")) == 0, "only such paths: said, nothing written (code %d)", r.code);

    Tar(t, (R[]){ { 'l', "up", "..", 0 }, { 'f', "up/canary", "evil", 0 }, { 'l', "abs", "/tmp", 0 }, { 'l', "in", "sub/good", 0 }, { 'f', "sub/good", "good", 0 }, { 'l', "sub/back", "../in", 0 }, { 'l', "sub/out", "../../canary", 0 }, { 'l', "climb", "sub/../../canary", 0 } }, 8, 0);
    h = (H){ 0 }; r = Unpack(t, &h, 0);
    ok(r.code == 0 && Inside() && is(S("up"), S_IFDIR) && holds(S("up/canary"), "evil") && !is(S("abs"), S_IFLNK) && is(S("in"), S_IFLNK) && holds(S("in"), "good") && holds(S("sub/back"), "good") && !is(S("sub/out"), S_IFLNK) && !is(S("climb"), S_IFLNK), "links: those that stay inside are made, those that lead out are not, and none is written through (code %d, %u left out)", r.code, r.skipped);
    Tar(t, (R[]){ { 'l', "d", "sub", 0 }, { 'f', "sub/x", "1", 0 }, { 'f', "d/x", "2", 0 } }, 3, 0); h = (H){ 0 }; r = Unpack(t, &h, 0);
    ok(r.code == 0 && holds(S("sub/x"), "1") && holds(S("d/x"), "2"), "a name that is a link first and a folder later: the file does not go through the link");

    Tar(t, (R[]){ { 'f', "one", "first", 0 }, { 'h', "two", "one", 0 }, { 'f', "one", "second", 0 }, { 'h', "out", "../canary", 0 }, { 'h', "abs", "/etc/hosts", 0 }, { 'f', "end", "end", 0 } }, 6, 0);
    h = (H){ 0 }; r = Unpack(t, &h, 0);
    ok(r.code == 0 && Inside() && holds(S("two"), "first") && holds(S("one"), "second") && !is(S("out"), S_IFREG) && !is(S("abs"), S_IFREG) && holds(S("end"), "end"), "hard links: inside only; the same name twice: the later one, and a file linked to the first is not changed (code %d)", r.code);

    Tar(t, (R[]){ { 'f', "suid", "x", 06777 }, { 'd', "dir", NULL, 07777 }, { 'c', "dev", NULL, 0666 }, { 'p', "pipe", NULL, 0666 }, { 'd', "shut", NULL, 0000 + 0100 }, { 'f', "shut/in", "in", 0100 } }, 6, 0);
    h = (H){ 0 }; r = Unpack(t, &h, 0); struct stat st = { 0 }; stat(S("suid"), &st);
    ok(r.code == 0 && mode(S("suid")) == 0755 && mode(S("dir")) == 0755 && count(S("")) == 3 && holds(S("shut/in"), "in") && r.skipped == 2, "no set-uid, no set-gid, nobody else may write; no device, no pipe; what is ours can be read (suid %o, dir %o, %u left out)", mode(S("suid")), mode(S("dir")), r.skipped);
    ok(st.st_mtimespec.tv_sec == 1000000000, "the files keep their dates");
    Tar(t, (R[]){ { 'f', "x", "file", 0 }, { 'f', "x/y", "under it", 0 }, { 'd', "z", NULL, 0755 }, { 'f', "z", "file", 0 } }, 4, 0); h = (H){ 0 }; r = Unpack(t, &h, 0);
    ok(r.code == 0 && holds(S("x"), "file") && is(S("z"), S_IFDIR) && r.skipped == 2, "a file and a folder of the same name: the first stays, the other is left out");
    char *deep = calloc(1, 4000); for (int i = 0; i < 300; i++) strcat(deep, "d/"); strcat(deep, "f"); char *wide = calloc(1, 2000); memset(wide, 'w', 600); strcat(wide, ".txt");
    Zip(a, (Z[]){ { deep, "x", 1, 1, 0, 0 }, { wide, "w", 1, 1, 0, 0 }, { "a\nb\x01.txt", "c", 1, 1, 0, 0 } }, 3, 0); h = (H){ 0 }; r = Unpack(a, &h, 0);
    ok(r.code == 0 && r.skipped == 1 && count(S("")) == 2 && holds(S("a_b_.txt"), "c"), "300 folders deep: left out; a name of 604 letters: cut; control characters: \"_\" (code %d %s)", r.code, r.detail);
    Zip(a, (Z[]){ { "Pic/a.txt", "a", 1, 1, 0, 0 }, { "__MACOSX/Pic/._a.txt", "m", 1, 1, 0, 0 }, { "Pic/.DS_Store", "d", 1, 1, 0, 0 } }, 3, 0); h = (H){ 0 }; r = Unpack(a, &h, 0);
    ok(r.code == 0 && count(S("")) == 1 && count(S("Pic")) == 1 && r.items == 1, "__MACOSX and .DS_Store are not unpacked");
    free(a); free(t); free(deep); free(wide);
}
// A tar.gz with one file that is a hole: `size` long, `data` bytes of it there (at its start).
static void Sparse(const char *path, la_int64_t size, size_t data) {
    struct archive *a = archive_write_new(); archive_write_set_format_pax_restricted(a); archive_write_add_filter_gzip(a); archive_write_open_filename(a, path);
    struct archive_entry *e = archive_entry_new(); archive_entry_set_pathname(e, "hole"); archive_entry_set_perm(e, 0644); archive_entry_set_filetype(e, AE_IFREG); archive_entry_set_size(e, size);
    archive_entry_sparse_add_entry(e, 0, (la_int64_t)data); archive_write_header(a, e); char b[4096]; memset(b, 'd', sizeof b); archive_write_data(a, b, data);
    archive_entry_free(e); archive_write_close(a); archive_write_free(a);
}
static char gPlantAt[PATH_MAX], gPlantTo[PATH_MAX];
static void PlantLink(void) { symlink(gPlantTo, gPlantAt); }
static void PlantShut(void) { int fd = open(gPlantAt, O_WRONLY | O_CREAT, 0644); if (fd >= 0) { fchflags(fd, UF_IMMUTABLE); close(fd); } }
// (what a second reader found in the first version)
static int OpenNow(void) { int n = 0; for (int i = 0; i < 4096; i++) n += fcntl(i, F_GETFD) != -1; return n; }
static void Found(void) {
    char *a = strdup(P("%s/f.zip", T)), *t = strdup(P("%s/f.tar.gz", T)), *two[2]; struct stat st; H h; MAResult r;
    Sparse(t, 100ll << 20, 4096); h = (H){ 0 }; r = Unpack(t, &h, 0); stat(t, &st);
    ok(r.code == MSBD_ARCH_CANCELLED && h.bigs == 1 && count(S("")) == 0, "a hole of 100 MB in a tar.gz of %lld bytes: asked about like anything written (code %d, asked %d)", (long long)st.st_size, r.code, h.bigs);
    h = (H){ .goOn = 1 }; r = Unpack(t, &h, 0); stat(S("hole"), &st); ok(r.code == 0 && st.st_size == 100ll << 20, "  ... yes: made, as long as it was (%lld bytes, code %d)", (long long)st.st_size, r.code);
    Sparse(t, 1ll << 50, 4096); h = (H){ .goOn = 1 }; r = Unpack(t, &h, 0); ok(r.code == MSBD_ARCH_SPACE && count(S("")) == 0, "  ... one longer than the disk: no room, also after a yes (code %d %s)", r.code, r.detail);

    // (190 folders in each other, and few files may be open: everything goes again)
    char *deep = calloc(1, 1000), *noise = malloc(60001); for (int i = 0; i < 190; i++) strcat(deep, "d/"); strcat(deep, "f"); for (int i = 0; i < 60000; i++) noise[i] = (char)('a' + random() % 26); noise[60000] = 0;
    Tar(t, (R[]){ { 'f', deep, "x", 0 }, { 'f', "tail", noise, 0 } }, 2, 1); size_t n; char *b = get(t, &n); put(t, b, n / 2); free(b);
    int before = OpenNow(); ok(before < 100, "no folder left open by the rows above (%d open)", before);
    struct rlimit was, few; getrlimit(RLIMIT_NOFILE, &was); few = was; few.rlim_cur = 230; setrlimit(RLIMIT_NOFILE, &few);
    h = (H){ 0 }; int open0 = OpenNow(); r = Unpack(t, &h, 0); int open1 = OpenNow(), left = count(S("")); setrlimit(RLIMIT_NOFILE, &was);
    ok(r.code != 0 && left == 0, "190 folders deep, then damaged, with 230 open files allowed: nothing left (code %d, %d left)", r.code, left);
    ok(open0 == open1 && open0 < 100, "  ... and no folder left open (%d open before, %d after)", open0, open1);   // (many before: the rows above left theirs open, up to where no more can be opened)
    int fd = Stage(); for (int i = 0; i < 1000; i++) put(S(P("n%d", i)), "x", 1); int cleared = MAClear(fd); close(fd); ok(cleared == 0 && count(S("")) == 0, "1000 names in one folder: all cleared, and it says so");

    // (items that take room without having any)
    enum { N = 100 }; R *w = calloc(N, sizeof *w); for (int i = 0; i < N; i++) { char *p = calloc(1, 200); snprintf(p, 200, "%d", i); for (int k = 0; k < 60; k++) strcat(p, "/e"); w[i] = (R){ 'd', p, NULL, 0755 }; }
    Tar(t, w, N, 1); h = (H){ 0 }; r = Unpack(t, &h, 0); ok(r.code == MSBD_ARCH_CANCELLED && h.bigs == 1 && count(S("")) == 0, "6000 empty folders from 100 entries: asked about, they take room too (code %d, asked %d)", r.code, h.bigs);
    for (int i = 0; i < N; i++) free((void *)w[i].name); free(w);
    enum { MANY = 3001 }; Z *z = calloc(MANY, sizeof *z); for (int i = 0; i < MANY; i++) { char *p = malloc(20); snprintf(p, 20, "f%d", i); z[i] = (Z){ p, "x", 1, 1, 0, 0 }; }
    Zip(a, z, MANY, 0); h = (H){ 0 }; r = Unpack(a, &h, 0); ok(r.code == MSBD_ARCH_CANCELLED && h.bigs == 1 && r.items == 0, "more items than the limit in a zip: asked before a byte is written (code %d, asked %d)", r.code, h.bigs);
    h = (H){ .goOn = 1 }; r = Unpack(a, &h, 0); ok(r.code == 0 && h.bigs == 1 && r.items == MANY, "  ... yes: asked once, all there (%u)", r.items);
    h = (H){ 0 }; MAHooks hk = hooks(&h); MAJob j = { .path = a, .stage = -1 }; MAList(&j, &hk, &r); ok(r.code == MSBD_ARCH_LONG && !h.listed, "  ... too many to list: said, none sent (code %d, %d sent)", r.code, h.listed);
    for (int i = 0; i < MANY; i++) free((void *)z[i].name); free(z);

    Tar(t, (R[]){ { 'd', "P", NULL, 0755 }, { 'l', "P/out", "../Secret.txt", 0 } }, 2, 1); h = (H){ 0 }; r = Unpack(t, &h, 0); int top = r.top;
    Tar(t, (R[]){ { 'l', "l", "Secret.txt", 0 } }, 1, 1); h = (H){ 0 }; r = Unpack(t, &h, 0); int alone = r.top;
    Tar(t, (R[]){ { 'f', "P/sub/x", "x", 0 }, { 'l', "P/in", "sub/x", 0 }, { 'l', "P/sub/up", "../in", 0 } }, 3, 1); h = (H){ 0 }; r = Unpack(t, &h, 0);
    ok(top == 1 && alone == 1 && r.top == 0 && holds(S("P/sub/up"), "x"), "a link to what stands beside the folder in the archive: said, so that folder stays around it (%d %d %d)", top, alone, r.top);
    uint32_t pick[] = { 0, 1, 2, 3 }; Tar(t, (R[]){ { 'd', "P", NULL, 0755 }, { 'l', "P/out", "../Secret.txt", 0 }, { 'f', "P/x", "x", 0 }, { 'l', "P/fine", "x", 0 } }, 4, 1); fd = Stage(); h = (H){ 0 }; hk = hooks(&h); j = (MAJob){ .path = t, .stage = fd, .pick = pick, .pickCount = 4 }; MAUnpack(&j, &hk, &r);
    ok(r.code == 0 && !is(S("P/out"), S_IFLNK) && is(S("P/fine"), S_IFLNK) && r.skipped == 1, "  ... taken out of an archive without that folder: left out (%u)", r.skipped);
    j.strip = "P"; close(fd); j.stage = fd = Stage(); MAUnpack(&j, &hk, &r); close(fd); ok(r.code == MSBD_ARCH_WRITE && count(S("")) == 0, "a folder to leave off that does not end in \"/\": refused (code %d)", r.code);

    // (a protected zip that is damaged)
    for (int i = 0; i < 2; i++) { two[i] = strdup(P("%s/part%d", T, i)); put(two[i], noise + 20000 * i, 20000); }
    for (int k = 1; k <= 2; k++) {
        unlink(a); h = (H){ 0 }; hk = hooks(&h); Pack((const char *const *)two, k, a, 0, "right", &hk, &r); b = get(a, &n); b[k == 2 ? n * 3 / 4 : n / 2] ^= 1; put(a, b, n); free(b);
        h = (H){ .pass = { "right", "right", "right", "right" } }; r = Unpack(a, &h, 0);
        ok(r.code == MSBD_ARCH_DAMAGED && h.passes == (k == 2 ? 1 : 2) && count(S("")) == 0, k == 2 ? "a protected zip, its second item damaged: said, not asked for the password again (code %d, asked %d)" : "  ... its only item damaged: asked once more, then said (code %d, asked %d)", r.code, h.passes);
    }
    unlink(a); h = (H){ 0 }; hk = hooks(&h); Pack((const char *const *)two, 1, a, 0, "right", &hk, &r); b = get(a, &n); b[n / 2] ^= 1; put(a, b, n); free(b); snprintf(gPlantAt, sizeof gPlantAt, "%s/r/stage/shut", T);
    h = (H){ .pass = { "right", "right" }, .first = PlantShut }; r = Unpack(a, &h, 0); int c = h.passes; chflags(gPlantAt, 0); unlink(gPlantAt);
    ok(r.code == MSBD_ARCH_WRITE && c == 1, "what a wrong password left can't be cleared away: the end, never unpacked over it (code %d %s)", r.code, r.detail);

    extern int MATestDisk; MATestDisk = 1;
    Tar(t, (R[]){ { 'd', "Notes: 26", NULL, 0755 }, { 'f', "Notes: 26/a:b.", "x", 0 }, { 'h', "Notes: 26/again:", "Notes: 26/a:b.", 0 }, { 'f', "Draft./y", "y", 0 } }, 4, 1); h = (H){ 0 }; r = Unpack(t, &h, 0); MATestDisk = 0;
    ok(r.code == 0 && holds(S("Notes_ 26/a_b_"), "x") && holds(S("Notes_ 26/again_"), "x") && holds(S("Draft_/y"), "y"), "a drive that takes no \":\" and no \".\" at the end: \"_\", in folders and links too (code %d %s)", r.code, r.detail);

    // (somebody puts a link under the archive's name while the items are counted)
    unlink(a); snprintf(gPlantAt, sizeof gPlantAt, "%s", a); snprintf(gPlantTo, sizeof gPlantTo, "%s/elsewhere", T); h = (H){ .first = PlantLink }; hk = hooks(&h); Pack((const char *const *)two, 2, a, 0, NULL, &hk, &r);
    ok(r.code == MSBD_ARCH_WRITE && !is(gPlantTo, S_IFREG) && is(a, S_IFLNK), "an archive is never made through a link (code %d %s)", r.code, r.detail); unlink(a);
    Tar(t, (R[]){ { 'f', "one", noise, 0 } }, 1, 1); h = (H){ .haltAt = 1 }; r = Unpack(t, &h, 0); ok(r.code == MSBD_ARCH_CANCELLED && count(S("")) == 0, "told to stop between two reports: it stops (code %d)", r.code);
    free(a); free(t); free(deep); free(noise); free(two[0]); free(two[1]);
}
static void Bombs(void) {   // (the question's threshold is 16 MB in this build)
    char *a = strdup(P("%s/b.zip", T)), *t = strdup(P("%s/b.tar.gz", T)); size_t n = 40u << 20; char *zero = calloc(1, n + 1); memset(zero, 'a', n);
    Zip(a, (Z[]){ { "big", zero, n, 1, 0, 0 } }, 1, 1); H h = { 0 }; MAResult r = Unpack(a, &h, 0); struct stat st; stat(a, &st);
    ok(r.code == MSBD_ARCH_CANCELLED && h.bigs == 1 && count(S("")) == 0 && r.bytes == 0, "a zip of %lld KB with 40 MB in it: asked before a byte is written; no: nothing there", (long long)st.st_size / 1024);
    h = (H){ .goOn = 1 }; r = Unpack(a, &h, 0); stat(S("big"), &st);
    ok(r.code == 0 && h.bigs == 1 && (size_t)st.st_size == n, "  ... yes: asked once, unpacked");
    Tar(t, (R[]){ { 'f', "big", zero, 0 } }, 1, 1); h = (H){ 0 }; r = Unpack(t, &h, 0);
    ok(r.code == MSBD_ARCH_CANCELLED && h.bigs == 1 && count(S("")) == 0 && r.bytes < (20u << 20), "a tar.gz (its size is not known before): asked on the way, at %llu MB; no: nothing left", (unsigned long long)r.bytes >> 20);
    Zip(a, (Z[]){ { "liar", zero, n, 1, 0, 5 } }, 1, 1); h = (H){ 0 }; r = Unpack(a, &h, 0);
    ok(r.code != 0 && count(S("")) == 0, "a zip that says 5 bytes and brings 40 MB: refused, nothing left (code %d: %s)", r.code, r.detail);
    h = (H){ .goOn = 1 }; r = Unpack(t, &h, 1ull << 62);
    ok(r.code == MSBD_ARCH_SPACE && count(S("")) == 0, "no room: said, nothing left, also where \"yes\" was the answer (tar.gz, on the way)");
    Zip(a, (Z[]){ { "x", "x", 1, 1, 0, 0 } }, 1, 0); h = (H){ 0 }; r = Unpack(a, &h, 1ull << 62);
    ok(r.code == MSBD_ARCH_SPACE && r.items == 0, "  ... and for a zip before the first byte");
    {   // (Compress: the disk is not filled up either)
        char *in = strdup(P("%s/room.txt", T)), *z = strdup(P("%s/room.zip", T)); const char *it[] = { in }; MAHooks k = hooks(&h); struct stat s2; put(in, "x", 1); unlink(z);
        gPackRoom = 1ull << 62; Pack(it, 1, z, 0, NULL, &k, &r); gPackRoom = 0; ok(r.code == MSBD_ARCH_SPACE && lstat(z, &s2) != 0, "no room for a new archive: said, no half archive (code %d)", r.code);
        Pack(it, 1, z, 0, NULL, &k, &r); ok(r.code == 0 && lstat(z, &s2) == 0, "  ... with room it is made"); unlink(z); unlink(in);
        // (iCloud's stand-in for a file that is not on this iPad)
        char *cl = strdup(P("%s/Mobile Documents", T)), *stub = strdup(P("%s/Mobile Documents/.a.pdf.icloud", T)); const char *cit[] = { cl }; mkdir(cl, 0755); put(P("%s/Mobile Documents/b.txt", T), "b", 1); put(stub, "bplist", 6);
        Pack(cit, 1, z, 0, NULL, &k, &r); ok(r.code == MSBD_ARCH_CLOUD && lstat(z, &s2) != 0 && strstr(r.detail, "a.pdf"), "a folder with a file that is only in iCloud: said which, nothing made (code %d, %s)", r.code, r.detail);
        unlink(stub); Pack(cit, 1, z, 0, NULL, &k, &r); ok(r.code == 0 && lstat(z, &s2) == 0, "  ... once it is here: made"); unlink(z);
        unlink(P("%s/Mobile Documents/b.txt", T)); rmdir(cl); free(in); free(z); free(cl); free(stub);
    }
    free(zero); free(a); free(t);
}
static void Broken(void) {
    char *a = strdup(P("%s/c.zip", T)), *t = strdup(P("%s/c.tar.gz", T)), *c = strdup(P("%s/cut.zip", T)), *ct = strdup(P("%s/cut.tar.gz", T));
    char text[30000]; srandom(7); for (size_t i = 0; i < sizeof text - 1; i++) text[i] = (char)('a' + random() % 26); text[sizeof text - 1] = 0;
    Zip(a, (Z[]){ { "one", text, 9000, 1, 0, 0 }, { "two", text + 9000, 9000, 1, 0, 0 } }, 2, 1); Tar(t, (R[]){ { 'f', "one", text, 0 }, { 'f', "two", text + 20000, 0 } }, 2, 1);
    for (int which = 0; which < 2; which++) {
        size_t n; char *b = get(which ? t : a, &n); int bad = 0, said = 0;
        for (int i = 0; i < 24; i++) { put(which ? ct : c, b, n * (size_t)i / 24); H h = { 0 }; MAResult r = Unpack(which ? ct : c, &h, 0); if (r.code != 0) said++; if (r.code == 0 || count(S("")) != 0 || !Inside()) { bad++; printf("      cut at %d/24: code %d %s, %d left\n", i, r.code, r.detail, count(S(""))); } }
        ok(!bad && said == 24, "%s cut short at 24 places: each time said, nothing left behind", which ? "a tar.gz" : "a zip"); free(b);
    }
    Zip(a, (Z[]){ { "good", text, 500, 1, 0, 0 }, { "bad", text + 9000, 9000, 1, 0, 0 } }, 2, 0); size_t n; char *b = get(a, &n); b[600 + 4000] ^= 1; put(c, b, n); free(b);
    H h = { 0 }; MAResult r = Unpack(c, &h, 0);
    ok(r.code == MSBD_ARCH_DAMAGED && count(S("")) == 0, "one flipped bit (the checksum says so): damaged, nothing left (code %d: %s)", r.code, r.detail);
    put(c, "hello, this is a letter and no archive at all", 45); h = (H){ 0 }; r = Unpack(c, &h, 0); ok(r.code == MSBD_ARCH_NOT_ONE, "a text called .zip: no archive (code %d)", r.code);
    put(c, "", 0); h = (H){ 0 }; r = Unpack(c, &h, 0); ok(r.code == MSBD_ARCH_NOT_ONE || r.code == MSBD_ARCH_EMPTY || r.code == MSBD_ARCH_DAMAGED, "an empty file called .zip (code %d)", r.code);
    h = (H){ 0 }; r = Unpack(P("%s/not-there.zip", T), &h, 0); ok(r.code == MSBD_ARCH_READ, "not there: can't be read (code %d)", r.code);
    Tar(t, (R[]){ { 'f', "one", text, 0 }, { 'f', "two", text, 0 }, { 'f', "three", text, 0 } }, 3, 1); h = (H){ .cancelAt = 1 }; r = Unpack(t, &h, 0);
    ok(r.code == MSBD_ARCH_CANCELLED && count(S("")) == 0, "Cancel: nothing left");
    free(a); free(t); free(c); free(ct);
}
static char *Enc(const char *utf8, CFStringEncoding e) { CFStringRef s = CFStringCreateWithCString(NULL, utf8, kCFStringEncodingUTF8); char *b = calloc(1, 1000); if (!CFStringGetCString(s, b, 1000, e)) { printf("FAIL  test: %s does not fit encoding %x\n", utf8, (unsigned)e); fails++; } CFRelease(s); return b; }
static void Names(void) {
    static const struct { const char *what; CFStringEncoding enc; const char *lang; const char *names[4]; } k[] = {
        { "Turkish, DOS (857)", kCFStringEncodingDOSTurkish, "en-US", { "Işık Güneş.txt", "Çağrı Öğretmen.doc", "şarkı sözleri.txt" } },
        { "Turkish, DOS (857), one short name, a Turkish iPad", kCFStringEncodingDOSTurkish, "tr-TR", { "Ödev.txt" } },
        { "Turkish, Windows (1254)", kCFStringEncodingWindowsLatin5, "en-US", { "Işık Güneş.txt", "Çağrı Öğretmen.doc", "İstanbul.jpg" } },
        { "Turkish, Windows (1254), one name, a Turkish iPad", kCFStringEncodingWindowsLatin5, "tr-TR", { "Alışveriş Listesi.txt" } },
        { "Chinese, mainland (GBK)", kCFStringEncodingGB_18030_2000, "en-US", { "新建文件夹/说明.txt", "照片.jpg" } },
        { "Chinese, Taiwan (Big5)", kCFStringEncodingBig5_HKSCS_1999, "en-US", { "新增資料夾/說明文件.txt", "圖片檔案.jpg" } },
        { "Japanese (Shift JIS)", kCFStringEncodingDOSJapanese, "en-US", { "新しいフォルダー/テスト.txt", "写真のファイル.jpg" } },
        { "Korean (949)", kCFStringEncodingDOSKorean, "en-US", { "새 폴더/문서파일.txt", "사진.jpg" } },
        { "Chinese, one short name", kCFStringEncodingGB_18030_2000, "en-US", { "报告.doc" } },
        { "Chinese, another, the bytes of Cyrillic capitals", kCFStringEncodingGB_18030_2000, "en-US", { "中文.txt" } },
        { "Korean (949), one short name, a Korean iPad", kCFStringEncodingDOSKorean, "ko-KR", { "사진.jpg" } },
        { "Thai (874)", kCFStringEncodingDOSThai, "en-US", { "เอกสารใหม่/รูปภาพ.jpg", "บันทึก.txt" } },
        { "Japanese (Shift JIS), one short name", kCFStringEncodingDOSJapanese, "en-US", { "メモ.txt" } },
        { "Russian, DOS (866)", kCFStringEncodingDOSRussian, "en-US", { "Новая папка/Документ.txt", "Фото.jpg" } },
        { "Russian, Windows (1251)", kCFStringEncodingWindowsCyrillic, "en-US", { "Новая папка/Документ.txt", "Фото.jpg" } },
        { "Russian, KOI8", kCFStringEncodingKOI8_R, "en-US", { "Новая папка/Документ.txt", "Фото.jpg" } },
        { "Arabic, Windows (1256)", kCFStringEncodingWindowsArabic, "en-US", { "مجلد جديد/ملف الصور.txt", "تقرير.doc" } },
        { "Hebrew, Windows (1255), a Hebrew iPad (its bytes are small Russian letters too)", kCFStringEncodingWindowsHebrew, "he-IL", { "תיקיה חדשה/מסמך.txt", "תמונה.jpg" } },
        { "Greek, Windows (1253), an English iPad", kCFStringEncodingWindowsGreek, "en-US", { "Νέος φάκελος/Έγγραφο.txt" } },
        { "Greek, Windows (1253)", kCFStringEncodingWindowsGreek, "el-GR", { "Νέος φάκελος/Έγγραφο.txt" } },
        { "German, DOS (850)", kCFStringEncodingDOSLatin1, "de-DE", { "Übung für Größe.txt", "Straße.jpg" } },
        { "French, Windows (1252)", kCFStringEncodingWindowsLatin1, "fr-FR", { "Été à la plage.txt", "Où êtes-vous.doc" } },
        { "Polish, DOS (852)", kCFStringEncodingDOSLatin2, "pl-PL", { "Zażółć gęślą jaźń.txt" } },
    };
    char *a = strdup(P("%s/n.zip", T));
    {   // (a packed stream gives its names one by one: the encoding is not worked out anew for each)
        enum { MANY = 600 }; static R many[MANY]; char *tz = strdup(P("%s/n.tar.gz", T));
        for (int i = 0; i < MANY; i++) { CFStringRef cs = CFStringCreateWithFormat(NULL, NULL, CFSTR("Işık Güneş şarkı %d.txt"), i); char u8[200], raw[200]; CFStringGetCString(cs, u8, sizeof u8, kCFStringEncodingUTF8); CFRelease(cs); snprintf(raw, sizeof raw, "%s", Enc(u8, kCFStringEncodingDOSTurkish)); many[i] = (R){ .name = strdup(raw), .type = 'f', .data = "x" }; }
        extern int MATestGuesses; OldTar(tz, many, MANY); H h = { 0 }; MATestGuesses = 0; MAResult r = Unpack(tz, &h, 0);
        ok(r.code == 0 && r.items == MANY && holds(S("Işık Güneş şarkı 599.txt"), "x") && MATestGuesses > 0 && MATestGuesses <= 12, "names: %d in an old encoding in a tar.gz: read right, guessed %d times (code %d)", (int)r.items, MATestGuesses, r.code); unlink(tz); free(tz);
    }
    for (size_t i = 0; i < sizeof k / sizeof k[0]; i++) {
        Z z[4]; int n = 0; for (; n < 4 && k[i].names[n]; n++) z[n] = (Z){ Enc(k[i].names[n], k[i].enc), "x", 1, 0, 0, 0 };
        Zip(a, z, n, 0); int fd = Stage(); H h = { 0 }; MAHooks hk = hooks(&h); MAResult r; const char *lang[] = { k[i].lang }; MAJob j = { .path = a, .stage = fd, .langs = lang, .langCount = 1 };
        MAUnpack(&j, &hk, &r); int good = r.code == 0; for (int q = 0; q < n; q++) good &= is(S(k[i].names[q]), S_IFREG);
        const char *raw[4]; for (int q = 0; q < n; q++) raw[q] = z[q].name;
        ok(good, "names: %s (taken for %s)", k[i].what, MAGuess(raw, n, lang, 1)); close(fd); for (int q = 0; q < n; q++) free((void *)z[q].name);
    }
    Zip(a, (Z[]){ { "Işık/日本.txt", "x", 1, 0, 0, 0 } }, 1, 0); H h = { 0 }; MAResult r = Unpack(a, &h, 0); ok(r.code == 0 && is(S("Işık/日本.txt"), S_IFREG), "names: UTF-8 without its mark is UTF-8");
    free(a);
}
static void Fixtures(const char *dir) {
    static const struct { const char *f, *shows, *pass; int items, code; } k[] = {
        { "test_read_format_rar_unicode.rar", "RAR 4, names beyond ASCII", NULL, 6, 0 }, { "test_read_format_rar5_unicode.rar", "RAR 5, names beyond ASCII", NULL, 0, 0 },
        { "test_read_format_rar5_compressed.rar", "RAR 5, packed", NULL, 1, 0 }, { "test_read_format_rar5_multiple_files_solid.rar", "RAR 5, solid", NULL, 4, 0 },
        { "test_read_format_rar5_symlink.rar", "RAR 5, links", NULL, 0, 0 }, { "test_read_format_rar5_hardlink.rar", "RAR 5, hard links", NULL, 0, 0 },
        { "test_read_format_7zip_lzma1.7z", "7z, LZMA", NULL, 0, 0 }, { "test_read_format_7zip_lzma2.7z", "7z, LZMA2", NULL, 0, 0 },
        { "test_read_format_iso_joliet.iso.Z", "a disc image (Joliet), packed", NULL, 0, 0 }, { "test_compat_cpio_1.cpio", "cpio", NULL, 0, 0 }, { "test_read_format_cab_1.cab", "cab", NULL, 0, 0 },
        { "test_compat_zip_1.zip", "zip", NULL, 0, 0 }, { "test_compat_gzip_1.tgz", "tgz", NULL, 0, 0 }, { "test_compat_lzip_1.tlz", "tar.lz", NULL, 0, 0 }, { "test_read_format_lha_lh6.lzh", "lzh", NULL, 0, 0 },
        { "test_read_format_zip_winzip_aes256.zip", "zip, AES-256, its password", "password", 0, 0 }, { "test_read_format_zip_traditional_encryption_data.zip", "zip, the old protection, its password", "12345678", 0, 0 },
        { "test_read_format_rar5_encrypted.rar", "RAR 5 with a password: said, nothing left", "password", 0, MSBD_ARCH_LOCKED }, { "test_read_format_rar4_encrypted.rar", "RAR 4 with a password", "password", 0, MSBD_ARCH_LOCKED },
        { "test_read_format_rar4_encrypted_filenames.rar", "RAR 4, its list protected too", "password", 0, MSBD_ARCH_LOCKED }, { "test_read_format_7zip_encryption.7z", "7z with a password", "password", 0, MSBD_ARCH_LOCKED },
        { "test_read_format_7zip_encryption_header.7z", "7z, its list protected too", "password", 0, MSBD_ARCH_LOCKED },
    };
    for (size_t i = 0; i < sizeof k / sizeof k[0]; i++) {
        char *a = strdup(P("%s/%s", T, k[i].f)); if (!UU(P("%s/%s.uu", dir, k[i].f), a)) { ok(0, "fixture %s missing", k[i].f); continue; }
        H h = { .pass = { k[i].pass, k[i].pass } }; MAResult r = Unpack(a, &h, 0);
        ok(r.code == k[i].code && Inside() && (r.code ? count(S("")) == 0 : r.items > 0 && (!k[i].items || (int)r.items == k[i].items)), "%s (code %d, %u items, %llu bytes%s%s)", k[i].shows, r.code, r.items, (unsigned long long)r.bytes, r.detail[0] ? ": " : "", r.detail);
        H l = { .pass = { k[i].pass } }; MAHooks hk = hooks(&l); MAResult lr; MAJob j = { .path = a, .stage = -1 }; MAList(&j, &hk, &lr);
        if (!k[i].code) ok(lr.code == 0 && l.listed > 0 && l.passes == 0, "  ... its contents listed without a password asked (%d)", l.listed);
        unlink(a); free(a);
    }
    char *p1 = strdup(P("%s/set.part1.rar", T)), *p2 = strdup(P("%s/set.part2.rar", T)), *p3 = strdup(P("%s/set.part3.rar", T));
    UU(P("%s/test_rar_multivolume_single_file.part1.rar.uu", dir), p1); UU(P("%s/test_rar_multivolume_single_file.part2.rar.uu", dir), p2); UU(P("%s/test_rar_multivolume_single_file.part3.rar.uu", dir), p3);
    H h = { 0 }; MAResult r = Unpack(p1, &h, 0); uint64_t whole = r.bytes; ok(r.code == 0 && r.items == 1 && whole > 15000, "a RAR in three parts (code %d, %llu bytes)", r.code, (unsigned long long)whole);
    h = (H){ 0 }; r = Unpack(p3, &h, 0); ok(r.code == 0 && r.bytes == whole, "  ... opened by its third part: the same");
    char *aside = strdup(P("%s/aside", T)); rename(p2, aside); h = (H){ 0 }; r = Unpack(p1, &h, 0); ok(r.code == MSBD_ARCH_PART && !strcmp(r.detail, "set.part2.rar") && count(S("")) == 0, "  ... the second is not there: named (%s)", r.detail); rename(aside, p2);
    rename(p3, aside); h = (H){ 0 }; r = Unpack(p1, &h, 0); ok(r.code == MSBD_ARCH_PART && !strcmp(r.detail, "set.part3.rar") && count(S("")) == 0, "  ... the last is not there: named (%s)", r.detail); rename(aside, p3);
    rename(p1, aside); h = (H){ 0 }; r = Unpack(p2, &h, 0); ok(r.code == MSBD_ARCH_PART && !strcmp(r.detail, "set.part1.rar"), "  ... the first is not there: named (%s)", r.detail);
    // (one archive cut into .001 .002 .003, and a zip cut into .z01 .z02 .zip as zip -s makes it: a mark of four bytes in front)
    char *w = strdup(P("%s/w.7z", T)); UU(P("%s/test_read_format_7zip_lzma2.7z.uu", dir), w); size_t n; char *b = get(w, &n);
    put(P("%s/cut.7z.001", T), b, n / 3); put(P("%s/cut.7z.002", T), b + n / 3, n / 3); put(P("%s/cut.7z.003", T), b + 2 * (n / 3), n - 2 * (n / 3)); free(b);
    h = (H){ 0 }; r = Unpack(P("%s/cut.7z.001", T), &h, 0); ok(r.code == 0 && r.items > 0, "a 7z cut into .001 .002 .003 (code %d %s)", r.code, r.detail);
    char text[20001]; for (int i = 0; i < 20000; i++) text[i] = (char)('A' + random() % 26); text[20000] = 0;
    Zip(w, (Z[]){ { "one", text, 8000, 1, 0, 0 }, { "two", text + 8000, 12000, 1, 0, 0 } }, 2, 1); b = get(w, &n); char *m = malloc(n + 4); memcpy(m, "PK\7\10", 4); memcpy(m + 4, b, n); n += 4;
    put(P("%s/s.z01", T), m, 5000); put(P("%s/s.z02", T), m + 5000, 5000); put(P("%s/s.zip", T), m + 10000, n - 10000); free(b); free(m);
    text[20000] = 0; h = (H){ 0 }; r = Unpack(P("%s/s.zip", T), &h, 0); ok(r.code == 0 && r.items == 2 && holds(S("two"), text + 8000), "a zip in parts (.z01 .z02 .zip), opened by the .zip (code %d %s)", r.code, r.detail);
    unlink(P("%s/s.z02", T)); h = (H){ 0 }; r = Unpack(P("%s/s.zip", T), &h, 0); ok(r.code != 0 && count(S("")) == 0, "  ... without its .z02: said, nothing left (code %d %s)", r.code, r.detail);
    char *g = strdup(P("%s/note.txt.gz", T)); gzFile gz = gzopen(g, "wb"); gzwrite(gz, "just a note", 11); gzclose(gz); h = (H){ 0 }; r = Unpack(g, &h, 0);
    ok(r.code == 0 && count(S("")) == 1 && holds(S("note.txt"), "just a note"), "note.txt.gz becomes note.txt"); free(g);
    // (a link is never read through, however it is named: what it leads to may be anybody's)
    char *theirs = strdup(P("%s/theirs", T)), *ln = strdup(P("%s/link.txt.gz", T)); put(theirs, "nobody else's business", 22); symlink(theirs, ln); h = (H){ 0 }; r = Unpack(ln, &h, 0);
    H ll = { 0 }; MAHooks llk = hooks(&ll); MAResult llr; MAJob llj = { .path = ln, .stage = -1 }; MAList(&llj, &llk, &llr);
    ok(r.code == MSBD_ARCH_NOT_ONE && !strcmp(r.detail, "not a file") && count(S("")) == 0 && llr.code == MSBD_ARCH_NOT_ONE && !ll.listed, "a link named link.txt.gz: refused, nothing written (code %d %s)", r.code, r.detail);
    rename(aside, p1); rename(p2, aside); symlink(aside, p2); h = (H){ 0 }; r = Unpack(p1, &h, 0); ok(r.code == MSBD_ARCH_PART && !strcmp(r.detail, "set.part2.rar") && count(S("")) == 0, "a part that is a link: as if it were not there (code %d %s)", r.code, r.detail); unlink(p2); rename(aside, p2);
    // (a link further up on the way: Finder gives a path without one, so it was put there since)
    char *room = strdup(P("%s/room", T)), *way = strdup(P("%s/way", T)); mkdir(room, 0755); put(P("%s/n.txt.gz", room), "x", 1); link(p3, P("%s/set.part3.rar", room)); link(p1, P("%s/set.part1.rar", room)); link(p2, P("%s/set.part2.rar", room)); symlink(room, way);
    h = (H){ 0 }; r = Unpack(P("%s/set.part1.rar", way), &h, 0); int upc = r.code, upn = count(S("")); h = (H){ 0 }; r = Unpack(P("%s/set.part1.rar", room), &h, 0);
    ok(upc != MSBD_ARCH_OK && upn == 0 && r.code == MSBD_ARCH_OK, "a link in the middle of the path: refused, nothing written (code %d); without it: opened (code %d)", upc, r.code); MAClearPath(room); unlink(way); free(room); free(way);
    int opened[3]; for (int i = 0; i < 3; i++) {   // (the open itself, for one that is put there after the look: a link, a pipe nobody writes into)
        if (i == 1) { unlink(ln); mkfifo(ln, 0644); } alarm(20); char *by = i == 2 ? strdup(P("%s/up/theirs", T)) : strdup(ln); if (i == 2) symlink(T, P("%s/up", T));
        struct archive *q = archive_read_new(); archive_read_support_format_raw(q); struct archive_entry *e; opened[i] = archive_read_open_filename(q, by, 4096) == ARCHIVE_OK && archive_read_next_header(q, &e) == ARCHIVE_OK; archive_read_free(q); alarm(0); free(by);
    }
    unlink(P("%s/up", T));
    ok(!opened[0] && !opened[1] && !opened[2], "the open itself follows no link, anywhere on the way, and waits for no pipe (%d, %d, %d)", opened[0], opened[1], opened[2]); unlink(ln); free(ln); free(theirs);
    free(p1); free(p2); free(p3); free(aside); free(w);
}
static void Swapped(void) { for (int i = 0; i < 12; i++) { unlink(P("%s/Swap/f%02d", T, i)); mkfifo(P("%s/Swap/f%02d", T, i), 0644); } }
// A folder swapped for a link while a large file before it is read: what lies behind the link is somebody else's. `what`: how the folder and the one
// behind the link are filled. Its large file has to be read first, so a name is looked for that the disk lists first.
static char gSwapFrom[PATH_MAX], gSwapTo[PATH_MAX];
static void SwapFolder(void) { rename(gSwapFrom, P("%s.away", gSwapFrom)); symlink(gSwapTo, gSwapFrom); }
static void SwapRow(const char *what, const char *folder, const char *leaf, int kind) {   // (folder: "" the item itself, else a folder in it; kind: 0 a file, 1 a link, 2 a folder behind the link only)
    char it[PATH_MAX], in[PATH_MAX], buf[4096]; memset(buf, 'q', sizeof buf);
    snprintf(it, sizeof it, "%s/Mine", T); snprintf(in, sizeof in, "%s%s%s", it, *folder ? "/" : "", folder); snprintf(gSwapTo, sizeof gSwapTo, "%s/Behind", T); snprintf(gSwapFrom, sizeof gSwapFrom, "%s", in);
    mkdir(it, 0755); if (*folder) mkdir(in, 0755); mkdir(gSwapTo, 0755);
    if (kind == 0) { put(P("%s/%s", in, leaf), "mine", 4); put(P("%s/%s", gSwapTo, leaf), "theirs", 6); }
    if (kind == 1) { symlink("mine", P("%s/%s", in, leaf)); symlink("theirs", P("%s/%s", gSwapTo, leaf)); }
    if (kind == 2) mkdir(P("%s/%s", gSwapTo, leaf), 0755);
    int first = 0, n = 0; char big[64];
    for (int i = 0; i < 200 && !first; i++) {
        snprintf(big, sizeof big, "large %d", i); put(P("%s/%s", it, big), buf, sizeof buf);
        DIR *d = opendir(it); struct dirent *e; while (d && (e = readdir(d)) && e->d_name[0] == '.') {} first = d && e && !strcmp(e->d_name, big); if (d) closedir(d);
        if (!first) unlink(P("%s/%s", it, big));
    }
    // (counting looks once at every item; the next look comes while the large file is read)
    n = 2 + (*folder ? 1 : 0) + (kind == 2 ? 0 : 1);
    const char *one[] = { it }; H h = { .swapAt = n + 1, .swap = SwapFolder }; MAHooks k = hooks(&h); MAResult r; Pack(one, 1, P("%s/Swapped.zip", T), 0, NULL, &k, &r); struct stat st;
    int swapped = lstat(gSwapFrom, &st) == 0 && S_ISLNK(st.st_mode);
    ok(first && swapped && r.code == MSBD_ARCH_READ && !is(P("%s/Swapped.zip", T), S_IFREG), "%s: said, no archive (first %d, swapped %d, code %d, %u items, %s)", what, first, swapped, r.code, r.items, r.detail);
    unlink(P("%s/Swapped.zip", T)); if (swapped) unlink(gSwapFrom); MAClearPath(P("%s.away", in)); MAClearPath(it); MAClearPath(gSwapTo);
}
static void Making(void) {
    SwapRow("a folder swapped for a link while it is packed, a file in it", "", "f.txt", 0);
    SwapRow("  ... a link in it", "", "ln", 1);
    SwapRow("  ... a folder further in, only names behind the link", "s", "private", 2);
    // (files that become pipes while they are packed: opening one must not wait for whoever writes into it)
    fflush(stdout); pid_t kid = fork();
    if (!kid) {
        alarm(15); mkdir(P("%s/Swap", T), 0755); for (int i = 0; i < 12; i++) put(P("%s/Swap/f%02d", T, i), "some text", 9);
        const char *it[] = { P("%s/Swap", T) }; H h = { .swapAt = 14, .swap = Swapped }; MAHooks k = hooks(&h); MAResult r; Pack(it, 1, P("%s/Swap.zip", T), 0, NULL, &k, &r); _exit(r.code == MSBD_ARCH_READ && h.halts >= 14 ? 0 : 1 + r.code);
    }
    int ks = 0; waitpid(kid, &ks, 0); ok(WIFEXITED(ks) && WEXITSTATUS(ks) == 0 && !is(P("%s/Swap.zip", T), S_IFREG), "files that become pipes while they are packed: said, nothing waits, no archive (%s %d)", WIFEXITED(ks) ? "exit" : "signal", WIFEXITED(ks) ? WEXITSTATUS(ks) : WTERMSIG(ks));
    char *src = strdup(P("%s/Things", T)), *z = strdup(P("%s/Things.zip", T)), *t = strdup(P("%s/Things.tar.gz", T));
    mkdir(src, 0755); mkdir(P("%s/Bilder für Işık", src), 0755); mkdir(P("%s/empty", src), 0755); char big[200001]; memset(big, 'q', 200000); big[200000] = 0;
    put(P("%s/Bilder für Işık/日本.txt", src), "unicode", 7); put(P("%s/big", src), big, 200000); put(P("%s/run", src), "#!", 2); chmod(P("%s/run", src), 0755); symlink("run", P("%s/link", src)); put(P("%s/.DS_Store", src), "x", 1); mkfifo(P("%s/pipe", src), 0644);
    const char *items[] = { src, strdup(P("%s/a.zip", T)) }; put(items[1], "beside", 6);
    for (int k = 0; k < 3; k++) {
        const char *out = k == 1 ? t : z; H h = { 0 }; MAHooks hk = hooks(&h); MAResult r; unlink(out);
        Pack(items, 2, out, k == 1, k == 2 ? "geheim ş" : NULL, &hk, &r);
        ok(r.code == 0 && r.items == 8, "%s made: %u items, %llu bytes (code %d %s)", k == 0 ? "a zip" : k == 1 ? "a tar.gz" : "a zip with a password", r.items, (unsigned long long)r.bytes, r.code, r.detail);
        H u = { .pass = { "wrong", "geheim ş" } }; r = Unpack(out, &u, 0);
        ok(r.code == 0 && holds(S("Things/Bilder für Işık/日本.txt"), "unicode") && holds(S("Things/big"), big) && mode(S("Things/run")) == 0755 && is(S("Things/link"), S_IFLNK) && is(S("Things/empty"), S_IFDIR) && holds(S("a.zip"), "beside") && !is(S("Things/.DS_Store"), S_IFREG) && !is(S("Things/pipe"), S_IFIFO),
           "  ... and unpacked: the same (code %d %s)", r.code, r.detail);
        if (k == 2) {
            ok(u.passes == 2 && u.agains == 1, "  ... a wrong password first: asked again (%d asked, %d \"again\")", u.passes, u.agains);
            u = (H){ .pass = { "wrong" } }; r = Unpack(out, &u, 0); ok(r.code == MSBD_ARCH_CANCELLED && count(S("")) == 0, "  ... no password given: nothing left (code %d)", r.code);
            size_t n; char *b = get(out, &n); int plain = 0; for (size_t i = 0; i + 40 < n; i++) if (!memcmp(b + i, "qqqqqqqqqqqqqqqqqqqq", 20) || !memcmp(b + i, "unicode", 7)) plain = 1; free(b); ok(!plain, "  ... nothing of the files' contents readable in it");
        }
        Pack(items, 2, out, 0, NULL, &hk, &r); ok(r.code == MSBD_ARCH_WRITE && is(out, S_IFREG), "  ... an archive that is there is never written over");
    }
    unlink(z); H h = { .cancelAt = 4 }; MAHooks hk = hooks(&h); MAResult r; Pack(items, 2, z, 0, NULL, &hk, &r); ok(r.code == 0 || !is(z, S_IFREG), "Cancel while one is made leaves no half archive (code %d)", r.code);
    unlink(z); h = (H){ 0 }; const char *none[] = { P("%s/nothing", T) }; Pack(none, 1, z, 0, NULL, &hk, &r); ok(r.code == MSBD_ARCH_READ && !is(z, S_IFREG), "an item that is gone: said, no archive (code %d %s)", r.code, r.detail);
    // (some of an archive: by index, as listed)
    unlink(z); Pack(items, 2, z, 0, NULL, &hk, &r); H l = { 0 }; MAHooks lk = hooks(&l); MAJob lj = { .path = z, .stage = -1 }; MAList(&lj, &lk, &r);
    uint32_t at = 999, dir = 999; for (char *p = l.list; p && *p; p = strchr(p, '\n') ? strchr(p, '\n') + 1 : NULL) { if (strstr(p, "日本.txt") && strstr(p, "日本.txt") < strchr(p, '\n')) at = (uint32_t)atoi(p); if (strstr(p, "Işık:1") && strstr(p, "Işık:1") < strchr(p, '\n')) dir = (uint32_t)atoi(p); }
    uint32_t pick[2] = { MIN(at, dir), MAX(at, dir) }; int fd = Stage(); H q = { 0 }; MAHooks qk = hooks(&q); MAJob pj = { .path = z, .stage = fd, .pick = pick, .pickCount = 2, .strip = "Things/" }; MAUnpack(&pj, &qk, &r); close(fd);
    ok(r.code == 0 && count(S("")) == 1 && holds(S("Bilder für Işık/日本.txt"), "unicode"), "one folder taken out of an archive: only it, without the folders above it (entries %u and %u, %u written)", dir, at, r.items);
    free(src); free(z); free(t);
}

// ---- noise: every fixture with bytes changed, cut and repeated, each run in a process of its own (under the sanitizers on a Mac) ----------------
static int Fuzz(const char *dir, int seconds, unsigned seed) {
    DIR *d = opendir(dir); struct dirent *e; char *names[64]; int n = 0; while (d && (e = readdir(d))) if (MSBDArchEnds(e->d_name, strlen(e->d_name), ".uu") && n < 64) names[n++] = strdup(e->d_name); if (d) closedir(d);
    if (!n) { printf("FAIL  no fixtures\n"); return 1; }
    time_t end = time(NULL) + seconds; int runs = 0, crashed = 0, slow = 0, left = 0, codes[32] = { 0 }; srandom(seed);
    while (time(NULL) < end) {
        const char *f = names[runs % n]; char base[300]; snprintf(base, sizeof base, "%.*s", (int)strlen(f) - 3, f); char *a = strdup(P("%s/fz-%s", T, base)); UU(P("%s/%s", dir, f), a);
        size_t len; char *b = get(a, &len); unsigned mine = (unsigned)random(); srandom(mine);
        int hits = 1 + (int)(random() % 8); for (int i = 0; i < hits && len; i++) { size_t at = random() % 3 ? (size_t)random() % len : (size_t)random() % MIN(len, (size_t)200); if (random() % 4) b[at] = (char)random(); else memset(b + at, random() % 2 ? 0xFF : 0, MIN(len - at, (size_t)(random() % 9))); }
        if (random() % 6 == 0 && len) len = (size_t)random() % len;
        put(a, b, len); free(b); srandom(mine + 1); int fd = Stage();
        pid_t p = fork();
        if (!p) {
            alarm(20); int nul = open("/dev/null", O_WRONLY); dup2(nul, 1);
            H h = { .pass = { "password", "12345678" }, .goOn = 0 }; MAHooks k = hooks(&h); MAResult r; MAJob j = { .path = a, .stage = fd };
            if (runs % 3 == 0) MAList(&j, &k, &r); else MAUnpack(&j, &k, &r);
            _exit(r.code & 31);
        }
        int st = 0; waitpid(p, &st, 0); close(fd); runs++;
        if (WIFSIGNALED(st) || (WIFEXITED(st) && WEXITSTATUS(st) > 15)) { if (WIFSIGNALED(st) && WTERMSIG(st) == SIGALRM) slow++; else crashed++; printf("      %s %s %d (seed %u)\n", f, WIFSIGNALED(st) ? "signal" : "exit", WIFSIGNALED(st) ? WTERMSIG(st) : WEXITSTATUS(st), mine); }
        else { codes[WEXITSTATUS(st) & 31]++; if (!Inside() || (WEXITSTATUS(st) && count(S("")) != 0)) { left++; printf("      %s left something (seed %u)\n", f, mine); } }
        unlink(a); free(a);
    }
    printf("      %d runs: %d unpacked, %d damaged, %d no archive, %d other\n", runs, codes[0], codes[2], codes[3], runs - codes[0] - codes[2] - codes[3] - crashed - slow);
    ok(!crashed && runs > 50, "changed at random, %d runs: no crash (%d)", runs, crashed); ok(!slow, "  ... none runs on without an end (%d over 20 s)", slow); ok(!left, "  ... none leaves anything behind or outside (%d)", left);
    return fails != 0;
}
static void Cleared(void) {   // (first of all: a copy that leaves its folders open runs out of them later on, and ends there without a word)
    int fd = Stage(); char p[100] = ""; for (int i = 0; i < 30; i++) { strcat(p, "e/"); mkdir(S(p), 0755); }
    int before = OpenNow(), said = MAClear(fd), after = OpenNow(); close(fd); ok(said == 0 && before == after && count(S("")) == 0, "30 folders in each other, cleared away: no folder left open (%d before, %d after)", before, after);
}
int main(int c, char **v) {
    setvbuf(stdout, NULL, _IOLBF, 0); umask(022);
    snprintf(T, sizeof T, "%s/msbd-arch.XXXXXX", getenv("TMPDIR") ?: "/tmp"); if (!mkdtemp(T)) { printf("FAIL  no folder for the test\n"); return 2; }
    char *way = realpath(T, NULL); if (way) { snprintf(T, sizeof T, "%s", way); free(way); }   // (as Finder gives a path: no link in it)
    struct rlimit lim; if (getrlimit(RLIMIT_NOFILE, &lim) == 0 && lim.rlim_cur < 4000) { lim.rlim_cur = lim.rlim_max < 4000 ? lim.rlim_max : 4000; setrlimit(RLIMIT_NOFILE, &lim); }   // (a copy that leaves folders open must get as far as the row that counts them)
    int rc = 0;
    if (c > 4 && !strcmp(v[1], "fuzz")) rc = Fuzz(v[2], atoi(v[3]), (unsigned)atoi(v[4]));
    else if (c > 2) { Cleared(); Hostile(); Found(); Bombs(); Broken(); Names(); Fixtures(v[2]); Making(); printf("%d rows, %d failed\n", rows, fails); rc = fails != 0; }
    int fd = open(T, O_RDONLY | O_DIRECTORY); if (fd >= 0) { MAClear(fd); close(fd); rmdir(T); }
    return rc;
}
