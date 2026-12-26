// Engine.h -- what msbdarchive does with an archive: list it, unpack it, take some items out of it, make one. Plain C on libarchive (third_party/),
// no sockets and no Finder in it, so the Mac test (tools/test-archiveengine.sh) runs this very code on good, bad and made-up hostile archives.
#pragma once
#include <stdint.h>
#include <sys/types.h>

typedef struct {
    void *ctx;
    int (*halt)(void *ctx);                                                                         // (asked at every step, so it costs next to nothing: not 0 stops)
    int (*tick)(void *ctx, uint64_t done, uint64_t total, uint32_t items, const char *name);        // (not 0: stop, it was cancelled; total 0: not known)
    char *(*pass)(void *ctx, int again);                                                            // (a password, malloc'd; NULL: cancelled)
    int (*big)(void *ctx, uint64_t unpacked, uint64_t packed, uint32_t items);                      // (out of proportion: 1 goes on)
    void (*entry)(void *ctx, uint32_t index, const char *name, int kind, uint64_t size, int64_t mtime, int locked);   // (listing; kind 0 file, 1 folder, 2 link)
} MAHooks;

typedef struct {
    int code;                 // MSBD_ARCH_* (common/ArchiveRule.h)
    char detail[1200];        // (a missing part's name; libarchive's own words otherwise, for the log only)
    uint32_t items, skipped;  // (written; left out: a path or a link that would lead out of the folder, a device)
    uint64_t bytes;
    int top;                  // (unpacked: a link in it leads to the top of the folder: that folder must stay around it)
} MAResult;

typedef struct {
    const char *path;             // the archive that was opened (any of its parts)
    int stage;                    // unpacking: an empty folder of ours, open; everything is written below it and nowhere else
    const uint32_t *pick;         // only these entries (their index as listed), or NULL
    uint32_t pickCount;
    const char *strip;            // (with pick: this folder, "a/b/", is left off their paths)
    const char *const *langs;     // the user's languages, most wanted first ("tr-TR"), for names in an old encoding
    int langCount;
    uint64_t room;                // must stay free where it is written
} MAJob;

void MAList(const MAJob *job, const MAHooks *hooks, MAResult *r);
void MAUnpack(const MAJob *job, const MAHooks *hooks, MAResult *r);
// Makes `leaf` in the open folder `dir` (it must not exist there) from the items, each with everything in it: zip (password: AES-256, or NULL), or a tar.gz.
void MAPack(const char *const *items, int count, int dir, const char *leaf, int tgz, const char *password, uint64_t room, const MAHooks *hooks, MAResult *r);   // (room: must stay free there)
int MAClear(int folder);          // (removes everything below an open folder, following no link; not 0: something is left)

// For the tests: names in an old encoding (count of them, read together) -> the encoding they are taken for, as an IANA name.
const char *MAGuess(const char *const *names, int count, const char *const *langs, int langCount);
