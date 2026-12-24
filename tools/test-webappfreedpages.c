// test-webappfreedpages.c -- 516: what a web app's engine has freed really goes back (common/WebAppFreedPages.h), run on the Mac with small images
// that stand in for the engine's (XUL) and for somebody else's (libother.dylib). Built by tools/test-webappfreedpages.sh, also on made-to-fail copies.
// usage: test-webappfreedpages <folder with XUL and libother.dylib> <web|other|off>
#include <dlfcn.h>
#include <stdio.h>
#include <stdlib.h>
#ifndef FP_HEADER
#define FP_HEADER "../common/WebAppFreedPages.h"
#endif
#include FP_HEADER

static int fails = 0, checks = 0;
static void check(int ok, const char *what) { checks++; if (!ok) { fails++; printf("FAIL  %s\n", what); } }
static double counted(void) {   // MB, what iPadOS holds against a limit
    task_vm_info_data_t i; mach_msg_type_number_t n = TASK_VM_INFO_COUNT; task_info(mach_task_self(), TASK_VM_INFO, (task_info_t)&i, &n); return i.phys_footprint / 1048576.0;
}
static vm_prot_t prot(void *p) {
    vm_address_t a = (vm_address_t)p; vm_size_t s = 0; vm_region_basic_info_data_64_t i; mach_msg_type_number_t c = VM_REGION_BASIC_INFO_COUNT_64; mach_port_t o;
    return vm_region_64(mach_task_self(), &a, &s, VM_REGION_BASIC_INFO_64, (vm_region_info_t)&i, &c, &o) == KERN_SUCCESS ? i.protection : -1;
}
typedef int (*Call)(void *, size_t, int);
static Call load(const char *dir, const char *name) {
    char f[1200]; snprintf(f, sizeof f, "%s/%s", dir, name); void *h = dlopen(f, RTLD_NOW); Call c = h ? (Call)dlsym(h, "engine_madvise") : NULL;
    if (!c) { printf("FAIL  %s: %s\n", name, dlerror()); exit(1); } return c;
}
static char *piece(size_t n, int fill) { char *m = mmap(0, n, PROT_READ | PROT_WRITE, MAP_ANON | MAP_PRIVATE, -1, 0); memset(m, fill, n); return m; }

int main(int argc, char **argv) {
    if (argc < 3) return 2;
    int web = !strcmp(argv[2], "web"); size_t P = vm_page_size, MB = 1 << 20;
    // which programs
    check(MSBDWebAppBundledProgram("/var/jb/Applications/local.webapp.0123456789abcdef.app/WebApp-0123456789abcdef"), "a web app itself");
    check(MSBDWebAppBundledProgram("/x/local.webapp.0123456789abcdef.app/PlugIns/WebApp-0123456789abcdef Helper.appex/WebApp-0123456789abcdef Helper"), "its helpers");
    check(!MSBDWebAppBundledProgram(NULL) && !MSBDWebAppBundledProgram("") && !MSBDWebAppBundledProgram("/Applications/MobileSafari.app/MobileSafari")
          && !MSBDWebAppBundledProgram("/x/local.webapp.0123456789abcde.app/a") && !MSBDWebAppBundledProgram("/x/local.webapp.0123456789abcdeg.app/a")
          && !MSBDWebAppBundledProgram("/x/local.webapp.") && !MSBDWebAppBundledProgram("/x/local.webapp.0123456789abcdef.bak/a"), "nobody else");
    MSBDWebAppFreedPagesStart(strcmp(argv[2], "other") ? "/x/local.webapp.0123456789abcdef.app/WebApp-0123456789abcdef" : "/Applications/MobileSafari.app/MobileSafari");
    Call engine = load(argv[1], "XUL"), other = load(argv[1], "libother.dylib");   // (loaded after the start, as the engine is)

    // the engine frees 32 of 64 MB, every other MB
    char *m = piece(64 * MB, 7); double full = counted(); int rc = 0;
    for (int i = 0; i < 64; i += 2) rc |= engine(m + i * MB, MB, MADV_FREE);
    double freed = counted(); check(rc == 0, "the engine's request is answered with 0");
    if (web) {
        check(full - freed > 31 && full - freed < 33, "32 MB freed: 32 MB less counted");
        int zero = 1, kept = 1; for (int i = 0; i < 64; i++) for (size_t k = 0; k < MB; k += P) { if (i % 2) kept &= m[i * MB + k] == 7 && m[i * MB + k + P - 1] == 7; else zero &= m[i * MB + k] == 0 && m[i * MB + k + P - 1] == 0; }
        check(kept, "what was not freed is untouched"); check(zero, "what was freed reads as zeros");
        for (int i = 0; i < 64; i += 2) memset(m + i * MB, 9, MB);
        check(counted() > full - 1 && m[0] == 9 && m[2 * MB - 1] == 7, "used again: counted again, and it holds what is written");
        // freed twice, across an earlier give-back (514b, 544 D1): the engine asks for a whole free stretch, which by then lies in many pieces
        rc = engine(m, 64 * MB, MADV_FREE); double gone = counted(); check(rc == 0 && full - gone > 63, "a stretch over earlier give-backs: all of it less counted");
        zero = 1; for (size_t k = 0; k < 64 * MB; k += P) zero &= m[k] == 0; check(zero, "and it reads as zeros");
        // the same after a long time of use: 4,000 stretches freed and used again; then everything is freed
        unsigned x = 5; for (int i = 0; i < 4000; i++) { x = x * 1103515245u + 12345u; size_t at = (x >> 8) % 4000 * 16384, n = (1 + (x >> 20) % 24) * 16384; if (at + n > 64 * MB) n = 64 * MB - at; memset(m + at, 3, n); engine(m + at, n, MADV_FREE); }
        memset(m, 7, 64 * MB); full = counted(); engine(m, 64 * MB, MADV_FREE); check(full - counted() > 63, "after 4,000 give-backs still all of it");
    } else check(full - freed < 1, "not a web app, or switched off: the engine's call goes to iPadOS as it is");
    munmap(m, 64 * MB);

    // never a piece that is not plain memory of this process
    char *r = piece(4 * P, 5); mprotect(r, 4 * P, PROT_READ); engine(r, 4 * P, MADV_FREE); check(prot(r) == VM_PROT_READ, "read-only stays read-only");
    char *two = piece(4 * P, 5); mprotect(two + 2 * P, 2 * P, PROT_READ); engine(two, 4 * P, MADV_FREE); check(prot(two) == (VM_PROT_READ | VM_PROT_WRITE) && prot(two + 2 * P) == VM_PROT_READ, "two regions at once: left as they are");
    char *hole = piece(6 * P, 5); munmap(hole + 2 * P, P); engine(hole, 6 * P, MADV_FREE);   // (nothing of ours is ever put where the engine has no memory)
    vm_address_t next = (vm_address_t)(hole + 2 * P); vm_size_t ns = 0; vm_region_basic_info_data_64_t ni; mach_msg_type_number_t nc = VM_REGION_BASIC_INFO_COUNT_64; mach_port_t no;
    check(vm_region_64(mach_task_self(), &next, &ns, VM_REGION_BASIC_INFO_64, (vm_region_info_t)&ni, &nc, &no) == KERN_SUCCESS && next >= (vm_address_t)(hole + 3 * P), "a hole in the middle stays a hole");
    char *last = piece(4 * P, 5); mprotect(last + 3 * P, P, PROT_READ); check(!MSBDWebAppFreedPiece(last, 4 * P) && MSBDWebAppFreedPiece(last, 3 * P), "the last part is asked too");
    char *sh = mmap(0, 4 * P, PROT_READ | PROT_WRITE, MAP_ANON | MAP_SHARED, -1, 0); memset(sh, 5, 4 * P);
    vm_address_t twin = 0; vm_prot_t c = 0, x = 0; check(vm_remap(mach_task_self(), &twin, 4 * P, 0, VM_FLAGS_ANYWHERE, mach_task_self(), (vm_address_t)sh, 0, &c, &x, VM_INHERIT_SHARE) == KERN_SUCCESS, "a second view of shared memory");
    engine(sh, 4 * P, MADV_FREE); sh[P] = 42; check(((char *)twin)[P] == 42, "shared memory stays shared");
    char *u = piece(4 * P, 5); check(!MSBDWebAppFreedPiece(u + 8, P) && !MSBDWebAppFreedPiece(u, P - 8) && !MSBDWebAppFreedPiece(u, 0) && MSBDWebAppFreedPiece(u, 4 * P), "whole pages only");
    engine(u, 4 * P, MADV_WILLNEED); check(u[0] == 5 && u[4 * P - 1] == 5, "any other request is passed on");
    // nobody else's image
    char *o = piece(32 * MB, 7); double before = counted(); other(o, 32 * MB, MADV_FREE); check(before - counted() < 1, "another image's madvise is not ours");
    printf("test-webappfreedpages (%s): %d checks, %d fail\n", argv[2], checks, fails);
    return fails ? 1 : 0;
}
