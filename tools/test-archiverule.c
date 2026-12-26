// test-archiverule.c -- see test-archiverule.sh.
#include "ArchiveRule.h"
#include <errno.h>
#include <fcntl.h>
#include <stdlib.h>
#include <sys/stat.h>
#include <unistd.h>
static int fails; static void ok(int g, const char *w) { printf("%s  %s\n", g ? "PASS" : "FAIL", w); if (!g) fails = 1; }
static const char *const *gThere; static int There(void *c, const char *n) { (void)c; for (int i = 0; gThere[i]; i++) if (!strcmp(gThere[i], n)) return 1; return 0; }
static int parts(const char *open, const char *const *there, const char *want, const char *gone) {
    static char out[50][1100]; char g[1100], all[4000] = ""; gThere = there; int n = MSBDArchParts(open, There, NULL, (char *)out, 1100, 50, g, sizeof g);
    for (int i = 0; i < n; i++) { if (i) strcat(all, " "); strcat(all, out[i]); }
    int good = !strcmp(all, want) && !strcmp(g, gone); if (!good) printf("      %s -> [%s] gone [%s]\n", open, all, g); return good;
}
static int base(const char *n, int kind, const char *b) { MSBDArchName a = MSBDArchNameOf(n); int good = a.kind == kind && (kind == MSBD_AK_NONE || (a.base == strlen(b) && !strncmp(n, b, a.base))); if (!good) printf("      %s -> %d %.*s\n", n, a.kind, (int)a.base, n); return good; }
static int path(const char *in, int dos, const char *want) { char o[1024]; MSBDArchSafePath(in, dos, o, sizeof o); int g = !strcmp(o, want); if (!g) printf("      %s -> %s\n", in, o); return g; }
int main(void) {
    ok(base("Fotos.zip", 1, "Fotos") && base("a.TAR.GZ", 1, "a") && base("a.tgz", 1, "a") && base("Spiel.part01.rar", 1, "Spiel") && base("Spiel.r00", 1, "Spiel") && base("x.7z.001", 1, "x") && base("x.z01", 1, "x") && base("disc.iso", 1, "disc") && base("v1.2.rar", 1, "v1.2"), "archives by their names, and the folder's name for each");
    ok(MSBDArchOpensElsewhere("Comic.cbz") && MSBDArchOpensElsewhere("Comic 2.CBR") && MSBDArchOpensElsewhere("linux.iso") && MSBDArchOpensElsewhere("linux.iso.001") && !MSBDArchOpensElsewhere("a.zip") && !MSBDArchOpensElsewhere("a.rar") && !MSBDArchOpensElsewhere("a.7z.001")
       && !MSBDArchOpensElsewhere("a.tar.gz") && !MSBDArchOpensElsewhere("cbz") && !MSBDArchOpensElsewhere(".iso") && !MSBDArchOpensElsewhere("") && !MSBDArchOpensElsewhere(NULL), "a comic book and a disc image: opened they are not unpacked");
    ok(base("note.txt.gz", 2, "note.txt") && base("log.xz", 2, "log") && base("a.bz2", 2, "a"), "one packed file: its own name comes out");
    ok(base("brief.docx", 0, "") && base("app.ipa", 0, "") && base("book.epub", 0, "") && base("a.pages", 0, "") && base("movie.001", 0, "") && base(".zip", 0, "") && base("zip", 0, "") && base("a.r1", 0, "") && base("x.z00", 0, "") && base("part1.txt", 0, ""), "a document that is a zip inside, a split film, \".zip\" alone: no archive");
    const char *k[][2] = { {"a.rar","RAR archive"}, {"a.part2.RAR","RAR archive"}, {"a.r07","RAR archive"}, {"a.rar.001","RAR archive"}, {"a.7z","7-Zip archive"}, {"a.7z.002","7-Zip archive"}, {"a.zip","Zip archive"}, {"a.z01","Zip archive"}, {"a.zip.001","Zip archive"},
        {"a.tar","Tar archive"}, {"a.tar.gz","Compressed tar archive"}, {"a.TXZ","Compressed tar archive"}, {"a.tgz","Compressed tar archive"}, {"a.tar.gz.001","Compressed tar archive"}, {"a.txt.gz",0}, {"a.iso",0}, {"a.cab",0}, {"t.zipx",0}, {"trip.txt",0}, {"tar",0}, {"",0} };
    int words = 1; for (unsigned i = 0; i < sizeof k / sizeof *k; i++) { const char *w = MSBDArchKind(k[i][0]); int g = k[i][1] ? w && !strcmp(w, k[i][1]) : !w; if (!g) printf("      %s -> %s\n", k[i][0], w ? w : "-"); words &= g; }
    ok(words, "the word under Kind");
    const char *rar[] = { "g.part1.rar", "g.part2.rar", "g.part3.rar", 0 }, *gap[] = { "g.part1.rar", "g.part3.rar", 0 }, *nofirst[] = { "g.part2.rar", "g.part3.rar", 0 }, *old[] = { "g.rar", "g.r00", "g.r01", 0 }, *z[] = { "g.z01", "g.z02", "g.zip", 0 }, *zn[] = { "g.z01", "g.z02", 0 }, *num[] = { "g.7z.001", "g.7z.002", 0 }, *one[] = { "g.rar", 0 };
    ok(parts("g.part1.rar", rar, "g.part1.rar g.part2.rar g.part3.rar", "") && parts("g.part3.rar", rar, "g.part1.rar g.part2.rar g.part3.rar", "") && parts("g.rar", old, "g.rar g.r00 g.r01", "") && parts("g.r01", old, "g.rar g.r00 g.r01", "") && parts("g.zip", z, "g.z01 g.z02 g.zip", "") && parts("g.z01", z, "g.z01 g.z02 g.zip", "") && parts("g.7z.001", num, "g.7z.001 g.7z.002", "") && parts("g.rar", one, "g.rar", ""), "all the parts, in order, whichever was opened");
    ok(parts("g.part1.rar", gap, "g.part1.rar g.part3.rar", "g.part2.rar") && parts("g.part2.rar", nofirst, "g.part2.rar g.part3.rar", "g.part1.rar") && parts("g.z01", zn, "g.z01 g.z02", "g.zip"), "a part that is not there is named");
    char next[200]; ok(MSBDArchNextPart("g.part3.rar", next, 200) && !strcmp(next, "g.part4.rar") && MSBDArchNextPart("g.part09.rar", next, 200) && !strcmp(next, "g.part10.rar") && MSBDArchNextPart("g.rar", next, 200) && !strcmp(next, "g.r00") && MSBDArchNextPart("g.r00", next, 200) && !strcmp(next, "g.r01") && MSBDArchNextPart("g.7z.002", next, 200) && !strcmp(next, "g.7z.003"), "the part after the last one");
    ok(path("a/b.txt", 0, "a/b.txt") && path("/etc/x", 0, "etc/x") && path("./a//b/", 0, "a/b") && path("../x", 0, "") && path("a/../b", 0, "") && path("a/..", 0, "") && path("..", 0, "") && path("a\\b", 1, "a/b") && path("..\\b", 1, "") && path("a\\b", 0, "a\\b") && path("d/a\\b", 1, "d/a\\b") && path("...", 0, "...") && path("..a/b", 0, "..a/b") && path("a\tb", 0, "a_b") && path("", 0, "") && path("/", 0, ""), "where an entry may be written: never above its folder");
    ok(MSBDArchSafeLink("a/l", "b") && MSBDArchSafeLink("a/l", "../b") && MSBDArchSafeLink("a/b/l", "../../c") && MSBDArchSafeLink("l", "./x/y"), "links that stay inside");
    ok(MSBDArchSafeLink("P/l", "x") == 1 && MSBDArchSafeLink("P/l", "../x") == 2 && MSBDArchSafeLink("P/a/l", "..") == 1 && MSBDArchSafeLink("l", "x") == 2, "  ... and which of them lead to the top");
    const char *id = "0123456789abcdef0123456789abcdef"; char at[300]; int fits = 1;
    #define AT(...) (snprintf(at, sizeof at, __VA_ARGS__), MSBDArchStageFits(at, "/v/arch", id))
    fits &= AT("/v/arch/%s", id) && AT("/drive/Some Folder/.msbd-expand-%s", id); fits &= !AT("/v/other/%s", id) && !AT("%s", id) && !AT("/v/arch") && !AT("/v/arch/%s/", id) && !AT("/v/arch/%sx", id) && !AT("/drive/.msbd-expand-") && !AT("/drive/.msbd-expand-%.31s0", id) && !AT("/v/arch/../%s", id) && !MSBDArchStageFits("/v/arch/x", "/v/arch", "x");
    ok(fits, "the folder a job is given: named with its own id, in our folder or beside the archive");
    ok(!MSBDArchSafeLink("l", "..") && !MSBDArchSafeLink("a/l", "../../b") && !MSBDArchSafeLink("l", "/etc") && !MSBDArchSafeLink("a/l", "b/../../c") && !MSBDArchSafeLink("a/l", "b/..") && !MSBDArchSafeLink("l", ""), "links that lead out, or could through another link");
    ok(!MSBDArchSuspicious(1000, 1ull << 30) && MSBDArchSuspicious(1000000, 2ull << 30) && !MSBDArchSuspicious(100ull << 20, 5ull << 30), "asked about: more than 1 GB and more than 100 times its size");
    ok(MSBDArchIsID("0123456789abcdef0123456789abcdef") && !MSBDArchIsID("0123456789abcdef0123456789abcdeg") && !MSBDArchIsID("../../../../../../../../../../../") && !MSBDArchIsID("0123456789ABCDEF0123456789abcdef") && !MSBDArchIsID("") && !MSBDArchIsID(NULL), "a request's id: 32 digits and nothing else");
    // (what the helper rests on, asked of this very kernel: a path with a link anywhere in it is not opened)
    char t[1024], p[1200], q[1200]; snprintf(t, sizeof t, "%s/arch.XXXXXX", getenv("TMPDIR") ? getenv("TMPDIR") : "/tmp"); char *way = mkdtemp(t) ? realpath(t, NULL) : NULL; int none = -1, mid = -1, last = -1, why = 0; struct stat st;
    if (way) {
        snprintf(p, sizeof p, "%s/d", way); mkdir(p, 0755); snprintf(q, sizeof q, "%s/l", way); (void)!symlink("d", q); snprintf(p, sizeof p, "%s/d/f", way); close(open(p, O_CREAT | O_WRONLY, 0644)); snprintf(q, sizeof q, "%s/d/lf", way); (void)!symlink("f", q);
        none = open(p, O_RDONLY | O_NOFOLLOW_ANY | O_CLOEXEC); last = open(q, O_RDONLY | O_NOFOLLOW_ANY | O_CLOEXEC); snprintf(q, sizeof q, "%s/l/f", way); errno = 0; mid = open(q, O_RDONLY | O_NOFOLLOW_ANY | O_CLOEXEC); why = errno;
        int look = fstatat(AT_FDCWD, q, &st, AT_SYMLINK_NOFOLLOW_ANY); ok(none >= 0 && mid < 0 && why == ELOOP && last < 0 && look != 0, "this kernel opens no path with a link in it (O_NOFOLLOW_ANY), and looks at none");
        if (none >= 0) close(none);
        unlink(p); snprintf(q, sizeof q, "%s/d/lf", way); unlink(q); snprintf(q, sizeof q, "%s/l", way); unlink(q); snprintf(q, sizeof q, "%s/d", way); rmdir(q); rmdir(way); free(way);
    } else ok(0, "no folder for the kernel's row");
    int said = 1; for (int i = MSBD_ARCH_DAMAGED; i <= MSBD_ARCH_CLOUD; i++) said &= MSBDArchSentence(i)[0] != 0; ok(said, "every way it can end has its sentence");
    return fails;
}
