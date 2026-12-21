// test-drivestorage.c -- Mac test of iPad Storage's external drive breakdown (common/DriveStorage.h, 1.9.1): kind classification,
// the mount source / LiveFiles rules (the adversarial spellings too), the connected drives from a mount table, the volume UUID
// cache key, the flat-memory getattrlistbulk scan of a real scratch folder (kinds, 64 largest top folders, hard link once, a
// clone once, a link or FIFO never followed/counted, unreadable folder, caps: entries/time/depth/memory, cancel, flat 30k-entry
// footprint) and the freshness-aware per-volume cache. Plain C; run by tools/test-drivestorage.sh.
#include <mach/mach.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/clonefile.h>
#include <sys/stat.h>
#include <unistd.h>
#ifdef DS_HEADER
#include DS_HEADER
#else
#include "../common/DriveStorage.h"
#endif

static int fails = 0, checks = 0;
#define CHECK(cond, what) do { checks++; if (!(cond)) { fails++; printf("FAIL  %s\n", what); } } while (0)

static void Mk(const char *p) {
    char b[PATH_MAX]; snprintf(b, sizeof b, "%s", p);
    for (char *s = b + 1; *s; s++) if (*s == '/') { *s = 0; mkdir(b, 0755); *s = '/'; }
    mkdir(b, 0755);
}
static void File(const char *p, size_t bytes) {
    char b[PATH_MAX]; snprintf(b, sizeof b, "%s", p);
    char *slash = strrchr(b, '/'); if (slash) { *slash = 0; Mk(b); *slash = '/'; }
    FILE *f = fopen(p, "wb");
    if (!f) return;
    unsigned char chunk[65536];
    for (size_t i = 0; i < sizeof chunk; i++) chunk[i] = (unsigned char)(i * 131 + 7 + bytes);
    while (bytes) { size_t n = bytes < sizeof chunk ? bytes : sizeof chunk; fwrite(chunk, 1, n, f); bytes -= n; }
    fclose(f);
}
static uint64_t Alloc(const char *p) { struct stat st; return lstat(p, &st) == 0 && st.st_blocks > 0 ? (uint64_t)st.st_blocks * 512ULL : 0; }
static uint64_t Footprint(void) {
    task_vm_info_data_t vi; mach_msg_type_number_t n = TASK_VM_INFO_COUNT;
    return task_info(mach_task_self(), TASK_VM_INFO, (task_info_t)&vi, &n) == KERN_SUCCESS ? (uint64_t)vi.phys_footprint : 0;
}
static void MkMount(struct statfs *fs, const char *on, const char *from, uint32_t flags, uint64_t blocks, uint64_t bavail, uint32_t bsize,
                    uint32_t id0, uint32_t id1) {
    memset(fs, 0, sizeof *fs);
    snprintf(fs->f_mntonname, sizeof fs->f_mntonname, "%s", on);
    snprintf(fs->f_mntfromname, sizeof fs->f_mntfromname, "%s", from);
    fs->f_flags = flags; fs->f_blocks = blocks; fs->f_bavail = bavail; fs->f_bsize = bsize;
    fs->f_fsid.val[0] = (int32_t)id0; fs->f_fsid.val[1] = (int32_t)id1;
}
static int CancelsAfter(void *ctx) { int *n = (int *)ctx; return ++*n >= 5; }
static int MemDeny(uint64_t more, void *ctx) { (void)more; int *n = (int *)ctx; (*n)++; return 0; }
static int MemPeakTrack(uint64_t more, void *ctx) {
    (void)more;
    uint64_t *peak = (uint64_t *)ctx;
    uint64_t f = Footprint();
    if (f > *peak) *peak = f;
    return 1;
}

static void Rules(const char *R, int skipHeavy) {
    CHECK(kMSBDDSKindCount == 6 && !strcmp(MSBDDSKindName(kMSBDDSKindVideos), "Videos") && !strcmp(MSBDDSKindName(kMSBDDSKindPhotos), "Photos")
          && !strcmp(MSBDDSKindName(kMSBDDSKindMusic), "Music") && !strcmp(MSBDDSKindName(kMSBDDSKindDocuments), "Documents")
          && !strcmp(MSBDDSKindName(kMSBDDSKindArchives), "Archives") && !strcmp(MSBDDSKindName(kMSBDDSKindOther), "Other"),
          "kinds: Videos, Photos, Music, Documents, Archives, Other");
    CHECK(MSBDDSKindForName("clip.mp4") == kMSBDDSKindVideos && MSBDDSKindForName("IMG_0001.HEIC") == kMSBDDSKindPhotos
          && MSBDDSKindForName("song.MP3") == kMSBDDSKindMusic && MSBDDSKindForName("report.pdf") == kMSBDDSKindDocuments
          && MSBDDSKindForName("backup.tar.gz") == kMSBDDSKindArchives && MSBDDSKindForName("data.bin") == kMSBDDSKindOther
          && MSBDDSKindForName("noext") == kMSBDDSKindOther && MSBDDSKindForName(".mp4") == kMSBDDSKindOther
          && MSBDDSKindForName("trailing.") == kMSBDDSKindOther && MSBDDSKindForName("a/b/c/Movie.MOV") == kMSBDDSKindVideos
          && MSBDDSKindForName(NULL) == kMSBDDSKindOther && MSBDDSKindForName("a.m4a") == kMSBDDSKindMusic
          && MSBDDSKindForName("x.zip") == kMSBDDSKindArchives && MSBDDSKindForName("x.jpeg") == kMSBDDSKindPhotos
          && MSBDDSKindForName("photo.avif") == kMSBDDSKindPhotos && MSBDDSKindForName("pkg.deb") == kMSBDDSKindArchives
          && MSBDDSKindForName("app.ipa") == kMSBDDSKindArchives,
          "classification by extension: case aside, last extension, dotfile and no extension Other");

    char out[PATH_MAX];
    CHECK(MSBDDSNormMountPath("/var/mobile/Library/LiveFiles//p/./v/", out, sizeof out) && !strcmp(out, "/var/mobile/Library/LiveFiles/p/v"),
          "path form: duplicate and trailing slashes, . resolved");
    CHECK(MSBDDSNormMountPath("/private/var/mobile/Library/LiveFiles/p/v", out, sizeof out) && !strcmp(out, "/var/mobile/Library/LiveFiles/p/v"),
          "/private/var spelled /var");
    CHECK(MSBDDSNormMountPath("/var/mobile/Library/LiveFiles/p/../v", out, sizeof out) && !strcmp(out, "/var/mobile/Library/LiveFiles/v"),
          ".. resolved from the text");
    CHECK(!MSBDDSNormMountPath("relative/x", out, sizeof out) && !MSBDDSNormMountPath("", out, sizeof out) && !MSBDDSNormMountPath(NULL, out, sizeof out),
          "not absolute: refused");
    CHECK(MSBDDSInLiveFiles("/var/mobile/Library/LiveFiles/com.apple.filesystems.userfsd/NO NAME")
          && MSBDDSInLiveFiles("/private/var/mobile/Library/LiveFiles/p/5D3A6E1C-0B7F-4C2B-9E61-2A8F0C1D4E77")
          && !MSBDDSInLiveFiles("/var/mobile/Library/LiveFiles") && !MSBDDSInLiveFiles("/var/mobile/Library/LiveFiles/p")
          && !MSBDDSInLiveFiles("/var/mobile/Library/LiveFiles/p/v/sub") && !MSBDDSInLiveFiles("/var/mobile/Library/LiveFilesX/p/v")
          && !MSBDDSInLiveFiles("/var/mobile/Library/LiveFiles/p/../../../../etc") && !MSBDDSInLiveFiles("/var/mobile/Media/X")
          && !MSBDDSInLiveFiles("/var/mobile/Library/LiveFiles/p/../v") && !MSBDDSInLiveFiles(NULL),
          "LiveFiles: exactly <LiveFiles>/<provider>/<volume>, nothing higher, deeper or escaped");

    CHECK(MSBDDSIsLocalDiskSource("fat://disk2s1/NO NAME") && MSBDDSIsLocalDiskSource("exfat://disk3s1/X") && MSBDDSIsLocalDiskSource("msdos://disk4s1")
          && MSBDDSIsLocalDiskSource("apfs://disk12s2/Data") && MSBDDSIsLocalDiskSource("hfsplus://disk3s1/Mac") && MSBDDSIsLocalDiskSource("fskit://disk4s1")
          && MSBDDSIsLocalDiskSource("/dev/disk4s1") && MSBDDSIsLocalDiskSource("/dev/disk3s1s1") && MSBDDSIsLocalDiskSource("fat://disk2s1"),
          "local disk sources: UserFS schemes, HFS+, FSKit device, a name-less source");
    const char *badSrc[] = { "smb://server/disk0/share", "smb://disk0/share", "afp://disk2s1/X", "nfs://disk3/X", "://disk2s1", "fat://server/disk2s1",
        "fat://disk0foo/X", "fat://disk2s1x/X", "fat://disk/X", "fat://disk2s/X", "/dev/disk0foo", "/dev/rdisk2", "/dev/disk", "notadisk",
        "fat://disk2s1x", "fat://disk2ss1/X", "fake://disk99s1", "lifs://fskitd@47784/LiveFiles", "", NULL };
    int okBad = 1; for (int i = 0; badSrc[i]; i++) if (MSBDDSIsLocalDiskSource(badSrc[i])) { okBad = 0; printf("      accepted source: %s\n", badSrc[i]); }
    CHECK(okBad, "not local disks: network shares, unknown/fake schemes, trailing junk, bad BSD names");
    int num = -1;
    CHECK(MSBDDSLocalDiskNumber("fat://disk2s1/X", &num) && num == 2 && MSBDDSLocalDiskNumber("/dev/disk4s1", &num) && num == 4
          && MSBDDSIsInternalDiskNumber(0) && MSBDDSIsInternalDiskNumber(1) && !MSBDDSIsInternalDiskNumber(2),
          "the disk number is parsed strictly; disk0 and disk1 are internal");

    // the volume UUID and key (a real volume here: /; a scratch folder; a spelling that does not exist falls back to the mount key)
    char u1[40], u2[40], k1[MSBD_DS_KEY_MAX], k2[MSBD_DS_KEY_MAX];
    CHECK(MSBDDSVolumeUUID("/", u1, sizeof u1) && strlen(u1) == 36 && MSBDVolIsUUIDString(u1) && MSBDDSVolumeUUID("/", u2, sizeof u2) && !strcmp(u1, u2),
          "volume UUID of / is read from ATTR_VOL_UUID (36 chars) and stable");
    CHECK(MSBDDSVolumeUUID(R, u2, sizeof u2) && strlen(u2) == 36 && MSBDVolIsUUIDString(u2), "the scratch folder's volume UUID is read");
    CHECK(MSBDDSVolumeKey("/", "x", 1, k1, sizeof k1) && !strncmp(k1, "/volume/", 8) && !strcmp(k1 + 8, u1), "key of a real volume: /volume/<UUID>");
    CHECK(MSBDDSVolumeKey("/var/mobile/Library/LiveFiles/p/5d3a6e1c-0b7f-4c2b-9e61-2a8f0c1d4e77", "fat://disk2s1/X", 4096, k2, sizeof k2)
          && !strcmp(k2, "/volume/5D3A6E1C-0B7F-4C2B-9E61-2A8F0C1D4E77"), "a UUID folder mount key is the upper-case UUID");
    CHECK(MSBDDSVolumeKey("/var/mobile/Library/LiveFiles/com.apple.filesystems.userfsd/NO NAME", "fat://disk2s1/NO NAME", 4096000, k2, sizeof k2)
          && !strcmp(k2, "/volume/15:NO_NAME:fat:4096000"), "a 15-style mount (no UUID) falls back to DesktopVolumes' key");
    CHECK(!MSBDDSVolumeUUID("/nonexistent/msbd", u2, sizeof u2) && !MSBDDSVolumeUUID(NULL, u2, sizeof u2) && !MSBDDSVolumeUUID("/", u2, 10),
          "no UUID for an absent path or a short buffer");

    // mount table: connected drives only, sorted by mount point, used / free from statfs (clamped)
    struct statfs m[13]; int mn = 0;
    MkMount(&m[mn++], "/private/var/mobile/Library/LiveFiles/com.apple.filesystems.userfsd/NO NAME", "fat://disk2s1/NO NAME", 0, 1000, 400, 4096, 0x11, 0x22);
    MkMount(&m[mn++], "/var/mobile/Library/LiveFiles/p/5D3A6E1C-0B7F-4C2B-9E61-2A8F0C1D4E77", "/dev/disk4s1", 0, 2000, 500, 4096, 0x33, 0x44);
    MkMount(&m[mn++], "/var/mobile/Library/LiveFiles/p/AAAA", "/dev/disk4s2", MNT_RDONLY, 100, 150, 4096, 0x55, 0x66);   // (bavail > blocks -> clamped)
    MkMount(&m[mn++], "/var/mobile/Library/LiveFiles/share/disk0", "smb://server/disk0/share", 0, 100, 1, 4096, 0x77, 0x88);
    MkMount(&m[mn++], "/var/mobile/Library/LiveFiles/share/disk1", "smb://disk0/share", 0, 100, 1, 4096, 0x77, 0x89);
    MkMount(&m[mn++], "/var/mobile/Library/LiveFiles/p/bad", "fat://disk0foo/X", 0, 100, 1, 4096, 0x77, 0x8a);
    MkMount(&m[mn++], "/var/mobile/Library/LiveFiles/p/int", "/dev/disk0s1", 0, 100, 1, 4096, 0x77, 0x8b);
    MkMount(&m[mn++], "/var/mobile/Library/LiveFiles/p/int1", "/dev/disk1s7", 0, 100, 1, 4096, 0x77, 0x91);
    MkMount(&m[mn++], "/var/mobile/Library/LiveFiles/p", "fat://disk2s1/X", 0, 100, 1, 4096, 0x77, 0x8c);
    MkMount(&m[mn++], "/var/mobile/Library/LiveFiles/p/deep/x", "fat://disk2s1/X", 0, 100, 1, 4096, 0x77, 0x8d);
    MkMount(&m[mn++], "/var/mobile/Library/LiveFilesX/p/x", "fat://disk2s1/X", 0, 100, 1, 4096, 0x77, 0x8e);
    MkMount(&m[mn++], "/var/mobile/Library/LiveFiles/p/root", "/dev/disk5s1", MNT_ROOTFS, 100, 1, 4096, 0x77, 0x8f);
    MkMount(&m[mn++], "/var/mobile/Media/X", "fat://disk2s1/X", 0, 100, 1, 4096, 0x77, 0x90);
    MSBDDSDrive d[MSBD_DS_MAX_DRIVES];
    int nd = MSBDDSDrivesFromMounts(m, mn, d, MSBD_DS_MAX_DRIVES);
    CHECK(nd == 3 && !strcmp(d[0].mount, "/var/mobile/Library/LiveFiles/com.apple.filesystems.userfsd/NO NAME")
          && !strcmp(d[1].mount, "/var/mobile/Library/LiveFiles/p/5D3A6E1C-0B7F-4C2B-9E61-2A8F0C1D4E77")
          && !strcmp(d[2].mount, "/var/mobile/Library/LiveFiles/p/AAAA")
          && d[2].freeBytes == d[2].totalBytes && d[2].usedBytes == 0,
          "mount table: only real external local drives, root/internal/spoofed left out, sorted, freeBytes clamped <= totalBytes");
    const MSBDDSDrive *fat = NULL; for (int i = 0; i < nd; i++) if (!strcmp(d[i].source, "fat://disk2s1/NO NAME")) fat = &d[i];
    CHECK(fat && !strcmp(fat->mount, "/var/mobile/Library/LiveFiles/com.apple.filesystems.userfsd/NO NAME") && fat->totalBytes == 1000 * 4096ULL
          && fat->freeBytes == 400 * 4096ULL && fat->usedBytes == 600 * 4096ULL && fat->fsid0 == 0x11 && fat->fsid1 == 0x22,
          "a drive's statfs figures: total, free (available), used = MSBDSIUsed, fsid kept, /private/var spelled /var");
    CHECK(MSBDDSDriveStillInMounts(m, mn, &d[0]) && MSBDDSDriveStillInMounts(m, mn, &d[1]) && !MSBDDSDriveStillInMounts(m, mn, NULL),
          "a drive is still mounted while its entry is in the mount table");
    MSBDDSDrive gone = d[0]; gone.fsid0 = 0x99;
    MSBDDSDrive moved = d[0]; strcpy(moved.source, "fat://disk3s1/NO NAME");
    CHECK(!MSBDDSDriveStillInMounts(m, mn, &gone) && !MSBDDSDriveStillInMounts(m, mn, &moved) && !MSBDDSDriveStillMounted(&d[0]),
          "a replaced volume (another fsid), another source, or an unmounted folder: not mounted");
    {   // (live mount table + fsid-checked VolumeKeyForDrive)
        struct statfs rootfs; MSBDDSDrive live; memset(&live, 0, sizeof live);
        if (statfs("/", &rootfs) == 0) {
            MSBDDSNormMountPath(rootfs.f_mntonname, live.mount, sizeof live.mount);
            snprintf(live.source, sizeof live.source, "%s", rootfs.f_mntfromname);
            live.fsid0 = (uint32_t)rootfs.f_fsid.val[0]; live.fsid1 = (uint32_t)rootfs.f_fsid.val[1];
            MSBDDSDrive other = live; other.fsid0 ^= 1;
            CHECK(MSBDDSDriveStillMounted(&live) && !MSBDDSDriveStillMounted(&other)
                  && MSBDDSVolumeKeyForDrive(&live, k1, sizeof k1) && !MSBDDSVolumeKeyForDrive(&other, k2, sizeof k2),
                  "live mount table and fsid-checked VolumeKeyForDrive: real mount matches, mismatched fsid fails closed");
        }
    }
    CHECK(MSBDDSDrivesFromMounts(m, mn, d, 1) == 1, "max drives bound: only max written");

    // ---- the flat-memory scan on a real scratch folder ----
    char p[PATH_MAX], root[PATH_MAX]; snprintf(root, sizeof root, "%s/vol", R);
    snprintf(p, sizeof p, "%s/Movies/clip.mp4", root); File(p, 100000); uint64_t aClip = Alloc(p);
    snprintf(p, sizeof p, "%s/Movies/nested/extra.mov", root); File(p, 50000); uint64_t aExtra = Alloc(p);
    snprintf(p, sizeof p, "%s/Movies/cover.jpg", root); File(p, 30000); uint64_t aCover = Alloc(p);
    snprintf(p, sizeof p, "%s/Music/song.mp3", root); File(p, 60000); uint64_t aSong = Alloc(p);
    snprintf(p, sizeof p, "%s/Music/noext", root); File(p, 7000); uint64_t aNoext = Alloc(p);
    snprintf(p, sizeof p, "%s/Photos/IMG.HEIC", root); File(p, 80000); uint64_t aHeic = Alloc(p);
    snprintf(p, sizeof p, "%s/Docs/archive.tar.gz", root); File(p, 40000); uint64_t aTgz = Alloc(p);
    snprintf(p, sizeof p, "%s/Docs/report.PDF", root); File(p, 30000); uint64_t aPdf = Alloc(p);
    snprintf(p, sizeof p, "%s/Docs/.hidden.mp4", root); File(p, 5000); uint64_t aHidden = Alloc(p);
    snprintf(p, sizeof p, "%s/loose.mp4", root); File(p, 20000); uint64_t aLoose = Alloc(p);
    char h1[PATH_MAX], h2[PATH_MAX];
    snprintf(h1, sizeof h1, "%s/Links/h1.bin", root); File(h1, 45000); uint64_t aLink = Alloc(h1);
    snprintf(h2, sizeof h2, "%s/Links/h2.bin", root); link(h1, h2);
    char outside[PATH_MAX]; snprintf(outside, sizeof outside, "%s/outside.bin", R); File(outside, 300000);
    { char ln[PATH_MAX]; snprintf(ln, sizeof ln, "%s/Movies/link.bin", root); symlink(outside, ln); }
    char outsideDir[PATH_MAX], outsideVid[PATH_MAX];
    snprintf(outsideDir, sizeof outsideDir, "%s/outside_dir", R);
    snprintf(outsideVid, sizeof outsideVid, "%s/leak.mp4", outsideDir); File(outsideVid, 100000);
    { char lnd[PATH_MAX]; snprintf(lnd, sizeof lnd, "%s/Movies/link_dir", root); symlink(outsideDir, lnd); }
    { char fifo[PATH_MAX]; snprintf(fifo, sizeof fifo, "%s/Movies/pipe.mp4", root); mkfifo(fifo, 0600); }
    char orig[PATH_MAX], cl[PATH_MAX], cdir[PATH_MAX];
    snprintf(orig, sizeof orig, "%s/Clones/orig.bin", root); File(orig, 2000000); uint64_t aOrig = Alloc(orig);
    snprintf(cdir, sizeof cdir, "%s/Clones", root); Mk(cdir);
    snprintf(cl, sizeof cl, "%s/Clones/clone.bin", root);
    int cloned = clonefile(orig, cl, 0) == 0;
    char empty[PATH_MAX]; snprintf(empty, sizeof empty, "%s/Empty", root); Mk(empty);
    char locked[PATH_MAX], lockFile[PATH_MAX]; snprintf(locked, sizeof locked, "%s/Locked", root); snprintf(lockFile, sizeof lockFile, "%s/Locked/secret.bin", root);
    File(lockFile, 9000); uint64_t aLocked = Alloc(lockFile);
    chmod(locked, 0000);

    MSBDDSResult r = MSBDDSScanVolume(root, 0, 0, NULL, NULL);
    chmod(locked, 0755);
    uint64_t eOther = aNoext + aLink + (cloned ? aOrig : 2 * aOrig) + (geteuid() != 0 ? 0 : aLocked);
    CHECK(r.state == kMSBDDSStateDone, "scan: a folder of files completes (Done)");
    CHECK(r.kinds[kMSBDDSKindVideos] == aClip + aExtra + aLoose + aHidden, "scan: Videos = .mp4, .mov, hidden .mp4, loose root file; FIFO not counted");
    CHECK(r.kinds[kMSBDDSKindPhotos] == aCover + aHeic, "scan: Photos = .jpg and .HEIC");
    CHECK(r.kinds[kMSBDDSKindMusic] == aSong, "scan: Music = .mp3");
    CHECK(r.kinds[kMSBDDSKindDocuments] == aPdf, "scan: Documents = .PDF");
    CHECK(r.kinds[kMSBDDSKindArchives] == aTgz, "scan: Archives = .tar.gz (last extension)");
    CHECK(r.kinds[kMSBDDSKindOther] == eOther, "scan: Other = no extension, hard link once, clone shared blocks once; symlink not followed, locked folder not counted");
    uint64_t sum = 0; for (int i = 0; i < kMSBDDSKindCount; i++) sum += r.kinds[i];
    CHECK(r.totalBytes == sum && sum > 0, "scan: total is the sum of the kinds");
    CHECK(r.topCount == 8, "scan: top-level folders only (Movies, Music, Photos, Docs, Links, Clones, Empty, Locked)");
    int hasMovies = 0, hasMusic = 0, hasEmpty = 0, badName = 0, sorted = 1;
    for (int i = 0; i < r.topCount; i++) {
        if (!strcmp(r.tops[i].name, "Movies")) { hasMovies = 1; CHECK(r.tops[i].bytes == aClip + aExtra + aCover, "scan: top folder Movies = its regular files only"); }
        if (!strcmp(r.tops[i].name, "Music")) hasMusic = 1;
        if (!strcmp(r.tops[i].name, "Empty")) { hasEmpty = 1; CHECK(r.tops[i].bytes == 0, "scan: an empty top folder is listed with 0"); }
        for (const char *c = r.tops[i].name; *c; c++) if (*c == '/') badName = 1;
        if (i && r.tops[i - 1].bytes < r.tops[i].bytes) sorted = 0;
    }
    CHECK(hasMovies && hasMusic && hasEmpty, "scan: the expected top folders are listed");
    CHECK(sorted && !badName, "scan: top folders largest first, names with no path");
    int sawDeep = 0; for (int i = 0; i < r.topCount; i++) if (!strcmp(r.tops[i].name, "nested") || !strcmp(r.tops[i].name, "clip.mp4")) sawDeep = 1;
    CHECK(!sawDeep, "scan: no folder or file below the top level is listed");
    if (geteuid() != 0) CHECK(r.unreadable == 1, "scan: an unreadable folder counts as unreadable, the rest still completes");
    if (!cloned) printf("NOTE  no APFS clone could be made here: the clone case was not tried\n");

    // > 64 top-level folders: must keep the 64 LARGEST regardless of filesystem entry order (never silently drop late folders)
    char manyTop[PATH_MAX]; snprintf(manyTop, sizeof manyTop, "%s/manytop", R); Mk(manyTop);
    for (int i = 0; i < 64; i++) {
        char dp[PATH_MAX]; snprintf(dp, sizeof dp, "%s/small_%02d", manyTop, i); Mk(dp);
    }
    uint64_t aGiant = 0;
    for (int i = 0; i < 64; i++) {
        char fp[PATH_MAX]; snprintf(fp, sizeof fp, "%s/zbig_%02d/huge.mp4", manyTop, i); File(fp, 8192 + (size_t)i * 4096);
        if (i == 63) aGiant = Alloc(fp);
    }
    MSBDDSResult rmt = MSBDDSScanVolume(manyTop, 0, 0, NULL, NULL);
    int allBig = (rmt.topCount == MSBD_DS_MAX_TOP); uint64_t topSum = 0;
    for (int i = 0; i < rmt.topCount; i++) {
        topSum += rmt.tops[i].bytes;
        if (strncmp(rmt.tops[i].name, "zbig_", 5) != 0) allBig = 0;
    }
    CHECK(rmt.state == kMSBDDSStateDone && rmt.topCount == MSBD_DS_MAX_TOP && rmt.topsOmitted == 64 && allBig
          && !strcmp(rmt.tops[0].name, "zbig_63") && rmt.tops[0].bytes == aGiant && topSum <= rmt.totalBytes,
          "scan: >64 top folders keeps all 64 largest (zbig_63 first), omits 64 smallest, topSum <= totalBytes");

    // the cache: only Done is kept, LRU eviction, prune, and freshness invalidation on usedBytes or rootMtime change
    MSBDDSCache c; memset(&c, 0, sizeof c);
    CHECK(MSBDDSCacheGet(&c, "k", 1) == NULL && MSBDDSCachePut(&c, "k", &r, 1) && MSBDDSCacheGet(&c, "k", 2)
          && MSBDDSCacheGet(&c, "k", 2)->totalBytes == r.totalBytes, "cache: empty at first; a completed breakdown comes back by its key");
    MSBDDSResult bad = r; bad.state = kMSBDDSStateCancelled;
    CHECK(!MSBDDSCachePut(&c, "bad", &bad, 2) && MSBDDSCacheGet(&c, "bad", 2) == NULL, "cache: a cancelled scan is never kept");
    bad.state = kMSBDDSStateCapped; CHECK(!MSBDDSCachePut(&c, "bad", &bad, 2), "cache: a capped scan is never kept");
    CHECK(!MSBDDSCachePut(&c, "", &r, 2) && !MSBDDSCachePut(&c, NULL, &r, 2), "cache: empty or NULL key refused");
    char longKey[MSBD_DS_KEY_MAX + 2]; memset(longKey, 'a', sizeof longKey - 1); longKey[sizeof longKey - 1] = 0;
    CHECK(!MSBDDSCachePut(&c, longKey, &r, 2), "cache: an over-long key refused");
    const char *keys[] = { "a", "b", "c", "d", "e", "f", "g", "h" };
    for (int i = 0; i < 7; i++) MSBDDSCachePut(&c, keys[i], &r, 10 + i);
    MSBDDSCacheGet(&c, "k", 20);
    MSBDDSCachePut(&c, "h", &r, 21);
    CHECK(MSBDDSCacheGet(&c, "k", 22) && !MSBDDSCacheGet(&c, "a", 22) && MSBDDSCacheGet(&c, "h", 22),
          "cache: past its bound, the least recently used entry goes");
    MSBDDSCachePut(&c, "k", &r, 40); CHECK(MSBDDSCacheGet(&c, "k", 41), "cache: the same key replaces its result");
    MSBDDSCacheDrop(&c, "k"); CHECK(!MSBDDSCacheGet(&c, "k", 42), "cache: a drive dropped on unplug is gone");
    const char *present[] = { "b", "h" };
    int before = 0; for (int i = 0; i < 8; i++) if (MSBDDSCacheGet(&c, keys[i], 50)) before++;
    MSBDDSCachePrune(&c, present, 2);
    int after = 0; for (int i = 0; i < 8; i++) if (MSBDDSCacheGet(&c, keys[i], 51)) after++;
    CHECK(before > after && MSBDDSCacheGet(&c, "b", 52) && MSBDDSCacheGet(&c, "h", 52) && after == 2, "cache: prune drops every volume no longer mounted");
    CHECK(MSBDDSCachePutFresh(&c, "/volume/U1", 1000, 400, 1700000000, 123, &r, 60)
          && MSBDDSCacheGetFresh(&c, "/volume/U1", 1000, 400, 1700000000, 123, 61) != NULL
          && MSBDDSCacheGetFresh(&c, "/volume/U1", 1000, 401, 1700000000, 123, 62) == NULL
          && MSBDDSCacheGetFresh(&c, "/volume/U1", 1000, 400, 1700000001, 123, 63) == NULL
          && MSBDDSCacheGetFresh(&c, "/volume/U1", 1001, 400, 1700000000, 123, 64) == NULL,
          "cache freshness: hits when volume stamp matches, invalidates when usedBytes, totalBytes or root mtime change");
    MSBDDSCacheFree(&c);

    // cancel mid-scan, entry/time/depth/memory caps, absent/file/empty roots
    int calls = 0;
    MSBDDSResult rc = MSBDDSScanVolume(root, 0, 0, CancelsAfter, &calls);
    CHECK(rc.state == kMSBDDSStateCancelled && calls == 5 && rc.entries <= 5, "scan: a cancel stops at once, state Cancelled");
    MSBDDSResult re = MSBDDSScanVolume(root, 4, 0, NULL, NULL);
    CHECK(re.state == kMSBDDSStateCapped && re.cap == kMSBDDSCapEntries && re.entries == 5, "scan: the entries cap stops it as Capped (entries)");
    MSBDDSResult rt = MSBDDSScanVolume(root, 0, 1e-9, NULL, NULL);
    CHECK(rt.state == kMSBDDSStateDone, "scan: the time cap does not stop a small folder before the 64-entry check");
    char manyroot[PATH_MAX]; snprintf(manyroot, sizeof manyroot, "%s/manyroot", R); Mk(manyroot);
    for (int i = 0; i < 100; i++) { char mf[PATH_MAX]; snprintf(mf, sizeof mf, "%s/m-%03d.bin", manyroot, i); File(mf, 0); }
    MSBDDSResult rt2 = MSBDDSScanVolume(manyroot, 0, 1e-9, NULL, NULL);
    CHECK(rt2.state == kMSBDDSStateCapped && rt2.cap == kMSBDDSCapTime && rt2.entries == 64, "scan: the time cap is checked every 64 entries and stops it as Capped (time)");
    char deep[PATH_MAX]; snprintf(deep, sizeof deep, "%s/deep/a/b/c/d/e.txt", R); File(deep, 16);
    char deepRoot[PATH_MAX]; snprintf(deepRoot, sizeof deepRoot, "%s/deep", R);
    MSBDDSResult rdep; MSBDDSScanVolumeEx(deepRoot, 0, 0, 3, NULL, NULL, NULL, NULL, &rdep);
    CHECK(rdep.state == kMSBDDSStateCapped && rdep.cap == kMSBDDSCapDepth, "scan: exceeding maxDepth stops as Capped (depth)");
    int memCalls = 0; MSBDDSResult rmem; MSBDDSScanVolumeEx(root, 0, 0, 0, NULL, NULL, MemDeny, &memCalls, &rmem);
    CHECK(rmem.state == kMSBDDSStateCapped && rmem.cap == kMSBDDSCapMemory && memCalls > 0, "scan: memory guard refusal stops as Capped (memory)");
    MSBDDSResult rn = MSBDDSScanVolume("/nonexistent/msbd/drive", 0, 0, NULL, NULL);
    CHECK(rn.state == kMSBDDSStateUnreadable, "scan: an absent root is Unreadable");
    MSBDDSResult rfile = MSBDDSScanVolume(outside, 0, 0, NULL, NULL);
    CHECK(rfile.state == kMSBDDSStateUnreadable, "scan: a file instead of a folder is Unreadable");
    char linkRoot[PATH_MAX]; snprintf(linkRoot, sizeof linkRoot, "%s/linkroot", R); symlink(root, linkRoot);
    MSBDDSResult rlnk = MSBDDSScanVolume(linkRoot, 0, 0, NULL, NULL);
    CHECK(rlnk.state == kMSBDDSStateUnreadable, "scan: a symlink root is Unreadable (O_NOFOLLOW)");
    MSBDDSResult r0 = MSBDDSScanVolume(empty, 0, 0, NULL, NULL);
    CHECK(r0.state == kMSBDDSStateDone && r0.totalBytes == 0 && r0.topCount == 0, "scan: an empty folder completes with 0 bytes and no top folders");

    // flat-memory proof: 30,000 entries in ONE flat folder must stay flat (< 1.5 MB footprint growth, vs +8.4 MB with fts)
    if (!skipHeavy) {
        char flat[PATH_MAX]; snprintf(flat, sizeof flat, "%s/flat30k/BigFolder", R); Mk(flat);
        for (int i = 0; i < 30000; i++) {
            char fn[PATH_MAX]; snprintf(fn, sizeof fn, "%s/f%05d.jpg", flat, i);
            int fd = open(fn, O_CREAT | O_WRONLY | O_TRUNC, 0644);
            if (fd >= 0) close(fd);
        }
        char flatRoot[PATH_MAX]; snprintf(flatRoot, sizeof flatRoot, "%s/flat30k", R);
        uint64_t fp0 = Footprint(), peak = fp0;
        MSBDDSResult rf; MSBDDSScanVolumeEx(flatRoot, 0, 0, 0, NULL, NULL, MemPeakTrack, &peak, &rf);
        uint64_t fp1 = Footprint(); if (fp1 > peak) peak = fp1;
        double growMB = peak > fp0 ? (double)(peak - fp0) / 1048576.0 : 0.0;
        CHECK(rf.state == kMSBDDSStateDone && rf.entries == 30001 && rf.topCount == 1 && !strcmp(rf.tops[0].name, "BigFolder") && growMB < 1.5,
              "scan memory: 30,000 entries in one folder stay flat (< 1.5 MB footprint growth)");
        printf("flat30k: entries %llu, memory %.2f MB -> peak %.2f MB (+%.2f MB)\n",
               (unsigned long long)rf.entries, fp0 / 1048576.0, peak / 1048576.0, growMB);
    }

    // Settings UI rules: hold switch default, iPadOS Eject eligibility, and multi-terabyte 6-kind bar segment widths
    CHECK(MSBD_SI_DRIVES == 1, "UI rule: hold switch MSBD_SI_DRIVES is 1 by default");
    CHECK(!MSBDDSCanEjectForMajor(14, 1) && !MSBDDSCanEjectForMajor(15, 0) && !MSBDDSCanEjectForMajor(15, 1)
          && !MSBDDSCanEjectForMajor(16, 0) && MSBDDSCanEjectForMajor(16, 1)
          && MSBDDSCanEjectForMajor(17, 1) && MSBDDSCanEjectForMajor(18, 1),
          "UI rule: Eject button offered on iPadOS 16+ with StorageKit only; omitted on iPadOS 15");
    {
        double w[kMSBDDSKindCount];
        uint64_t zeroKinds[kMSBDDSKindCount] = { 0, 0, 0, 0, 0, 0 };
        CHECK(MSBDDSBarSegments(2000398934016ULL, 0, zeroKinds, 520.0, 5.5, w) == 0.0
              && w[0] == 0.0 && w[1] == 0.0 && w[2] == 0.0 && w[3] == 0.0 && w[4] == 0.0 && w[5] == 0.0,
              "UI bar: empty 2 TB drive produces 0 filled width and 0 segment widths");

        uint64_t tinyOn2TB[kMSBDDSKindCount] = { 20000000ULL, 10000000ULL, 8000000ULL, 6000000ULL, 4000000ULL, 2000000ULL };
        double f1 = MSBDDSBarSegments(2000398934016ULL, 50000000ULL, tinyOn2TB, 520.0, 5.5, w);
        double s1 = w[0] + w[1] + w[2] + w[3] + w[4] + w[5];
        CHECK(f1 >= 32.9 && f1 <= 33.1 && s1 >= 32.9 && s1 <= 33.1
              && w[0] >= 5.5 && w[1] >= 5.5 && w[2] >= 5.5 && w[3] >= 5.5 && w[4] >= 5.5 && w[5] >= 5.5,
              "UI bar: 50 MB across 6 kinds on a 2 TB drive gives every non-zero kind >= 5.5 pt while keeping >93% of the bar free");

        uint64_t halfFull[kMSBDDSKindCount] = { 999990000000ULL, 10000000ULL, 0, 0, 0, 0 };
        double f2 = MSBDDSBarSegments(2000000000000ULL, 1000000000000ULL, halfFull, 520.0, 5.5, w);
        double s2 = w[0] + w[1] + w[2] + w[3] + w[4] + w[5];
        CHECK(f2 >= 259.9 && f2 <= 260.1 && s2 >= 259.9 && s2 <= 260.1
              && w[1] >= 5.49 && w[1] <= 5.51 && w[0] >= 254.4 && w[0] <= 254.6
              && w[2] == 0.0 && w[3] == 0.0 && w[4] == 0.0 && w[5] == 0.0,
              "UI bar: 1 TB used on 2 TB drive (999.99 GB Videos + 10 MB Photos) pins Photos to 5.5 pt, gives Videos 254.5 pt, zero kinds 0 pt");

        double f3 = MSBDDSBarSegments(2000398934016ULL, 50000000ULL, tinyOn2TB, 12.0, 5.5, w);
        double s3 = w[0] + w[1] + w[2] + w[3] + w[4] + w[5];
        CHECK(f3 <= 12.001 && s3 <= 12.001 && w[0] >= 1.99 && w[5] >= 1.99,
              "UI bar: narrow bar < 6*minSegWidth scales down floor cleanly without overflowing barWidth");
    }
}

int main(int argc, char **argv) {
    if (argc < 2) { printf("usage: %s <scratch folder> [--quick]\n", argv[0]); return 2; }
    int quick = argc >= 3 && !strcmp(argv[2], "--quick");
    Rules(argv[1], quick);
    printf("%s  test-drivestorage rules: %d/%d checks\n", fails ? "FAIL" : "PASS", checks - fails, checks);
    return fails ? 1 : 0;
}
