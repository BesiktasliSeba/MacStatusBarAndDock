// test-mixaudioellekit.c -- Mac unit test for common/MixAudioElleKitGuard.h.
// Reproduces ElleKit 1.2's 8x [UInt8] memcpy over-read (count * 8 instead of count) in getOriginal / LHExecMemory when Darwin's
// Probabilistic Guard Malloc right-aligns the 160-byte Swift array storage (32-byte header + 128-byte payload) at the end of a page
// immediately before a PROT_NONE guard page.
#include <dlfcn.h>
#include <mach/mach.h>
#include <mach/vm_map.h>
#include <mach-o/loader.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/wait.h>
#include <unistd.h>

#if HAVE_GUARD_H
#include "common/MixAudioElleKitGuard.h"
#endif

typedef void (*FakeCopyFn)(void *dst, const uint8_t *codes, size_t count);
typedef void (*FakeHookFn)(void *sym, void *rep, void **orig);

static int gFails = 0;

static void check(int ok, const char *msg) {
    if (ok) {
        printf("PASS  %s\n", msg);
    } else {
        printf("FAIL  %s\n", msg);
        gFails++;
    }
}

static int child_crashes_on_copy(FakeCopyFn fn, void *dst, const uint8_t *src, size_t count) {
    fflush(stdout);
    pid_t pid = fork();
    if (pid < 0) return -1;
    if (pid == 0) {
        struct sigaction sa;
        memset(&sa, 0, sizeof(sa));
        sa.sa_handler = SIG_DFL;
        sigaction(SIGBUS, &sa, NULL);
        sigaction(SIGSEGV, &sa, NULL);
        fn(dst, src, count);
        _exit(0);
    }
    int status = 0;
    if (waitpid(pid, &status, 0) < 0) return -1;
    if (WIFSIGNALED(status)) {
        int sig = WTERMSIG(status);
        return (sig == SIGBUS || sig == SIGSEGV) ? 1 : 0;
    }
    return 0;
}

// Find the first writable GOT / lazy-pointer section page in an image so we can lock it PROT_READ (like dyld __DATA_CONST) before guarding.
static int make_image_got_readonly(const void *sym_in_image, vm_address_t *out_page) {
    Dl_info dli;
    if (!dladdr(sym_in_image, &dli) || !dli.dli_fbase) return 0;
    const struct mach_header_64 *mh = (const struct mach_header_64 *)dli.dli_fbase;
    if (mh->magic != MH_MAGIC_64) return 0;
    const uint8_t *cmdp = (const uint8_t *)(mh + 1);
    intptr_t slide = 0;
    for (uint32_t i = 0; i < mh->ncmds; i++) {
        const struct load_command *lc = (const struct load_command *)cmdp;
        if (lc->cmd == LC_SEGMENT_64) {
            const struct segment_command_64 *seg = (const struct segment_command_64 *)lc;
            if (strncmp(seg->segname, "__TEXT", 16) == 0) {
                slide = (intptr_t)((uintptr_t)mh - (uintptr_t)seg->vmaddr);
                break;
            }
        }
        cmdp += lc->cmdsize;
    }
    cmdp = (const uint8_t *)(mh + 1);
    for (uint32_t i = 0; i < mh->ncmds; i++) {
        const struct load_command *lc = (const struct load_command *)cmdp;
        if (lc->cmd == LC_SEGMENT_64) {
            const struct segment_command_64 *seg = (const struct segment_command_64 *)lc;
            if ((seg->maxprot & VM_PROT_WRITE) != 0) {
                const struct section_64 *sects = (const struct section_64 *)(seg + 1);
                for (uint32_t s = 0; s < seg->nsects; s++) {
                    uint32_t st = sects[s].flags & SECTION_TYPE;
                    if ((st == S_NON_LAZY_SYMBOL_POINTERS || st == S_LAZY_SYMBOL_POINTERS) && sects[s].size >= sizeof(void *)) {
                        uintptr_t addr = (uintptr_t)slide + (uintptr_t)sects[s].addr;
                        uintptr_t pmask = ~((uintptr_t)vm_page_size - 1U);
                        vm_address_t page = (vm_address_t)(addr & pmask);
                        if (vm_protect(mach_task_self(), page, vm_page_size, FALSE, VM_PROT_READ) == KERN_SUCCESS) {
                            *out_page = page;
                            return 1;
                        }
                    }
                }
            }
        }
        cmdp += lc->cmdsize;
    }
    return 0;
}

static int page_is_readonly(vm_address_t page) {
    vm_address_t q_addr = page;
    vm_size_t q_size = 0;
    vm_region_basic_info_data_64_t info;
    mach_msg_type_number_t cnt = VM_REGION_BASIC_INFO_COUNT_64;
    mach_port_t obj = MACH_PORT_NULL;
    if (vm_region_64(mach_task_self(), &q_addr, &q_size, VM_REGION_BASIC_INFO_64,
                     (vm_region_info_t)&info, &cnt, &obj) != KERN_SUCCESS) return 0;
    if (obj != MACH_PORT_NULL) mach_port_deallocate(mach_task_self(), obj);
    return (q_addr <= page && (info.protection & VM_PROT_READ) != 0 && (info.protection & VM_PROT_WRITE) == 0);
}

int main(int argc, char **argv) {
    if (argc < 3) {
        fprintf(stderr, "usage: %s <libfakeellekit.dylib> <libfakesubstrate.dylib>\n", argv[0]);
        return 2;
    }

    void *ek_handle = dlopen(argv[1], RTLD_NOW | RTLD_LOCAL);
    void *sub_handle = dlopen(argv[2], RTLD_NOW | RTLD_LOCAL);
    if (!ek_handle || !sub_handle) {
        fprintf(stderr, "dlopen failed: %s\n", dlerror());
        return 2;
    }

    FakeCopyFn ek_copy = (FakeCopyFn)dlsym(ek_handle, "FakeElleKitCopyOrig");
    FakeHookFn ek_hook = (FakeHookFn)dlsym(ek_handle, "FakeMSHookFunction");
    FakeCopyFn sub_copy = (FakeCopyFn)dlsym(sub_handle, "FakeSubstrateCopy");
    FakeHookFn sub_hook = (FakeHookFn)dlsym(sub_handle, "FakeSubstrateHookFunction");
    if (!ek_copy || !ek_hook || !sub_copy || !sub_hook) {
        fprintf(stderr, "dlsym failed\n");
        return 2;
    }

    size_t ps = (size_t)sysconf(_SC_PAGESIZE);
    if (ps < 4096) ps = 4096;

    // 1. Set up two adjacent pages: page 0 is rw-, page 1 is PROT_NONE (Probabilistic Guard Malloc layout).
    // Place 40 bytes of relocated instructions 128 bytes before the PROT_NONE guard page (matching 160-byte Swift [UInt8] object at page_end - 0xa0,
    // header 0x20 + 128-byte buffer at page_end - 0x80).
    uint8_t *arena = (uint8_t *)mmap(NULL, ps * 2, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANON, -1, 0);
    if (arena == MAP_FAILED) return 2;
    if (mprotect(arena + ps, ps, PROT_NONE) != 0) return 2;

    uint8_t *codes = arena + ps - 128;
    for (size_t i = 0; i < 40; i++) codes[i] = (uint8_t)(0xA0U + i);
    for (size_t i = 40; i < 128; i++) codes[i] = (uint8_t)(0x50U + (i & 0x0FU));

    uint8_t dst[512];
    memset(dst, 0xEE, sizeof(dst));

    // Confirm unguarded 8x over-read (40 * 8 = 320 > 128) deterministically faults with SIGBUS/SIGSEGV on the PROT_NONE guard page.
    check(child_crashes_on_copy(ek_copy, dst, codes, 40) == 1,
          "unguarded 8x [UInt8] memcpy over-read across PGM PROT_NONE guard page faults with SIGBUS/SIGSEGV");

    // Lock libfakeellekit's GOT page read-only (simulating dyld __DATA_CONST after fixups) before applying the guard.
    vm_address_t got_page = 0;
    int locked_ro = make_image_got_readonly((const void *)ek_hook, &got_page);
    check(locked_ro && page_is_readonly(got_page),
          "hooker GOT page locked PROT_READ before guard (dyld __DATA_CONST model)");

    int patched = 0;
#if HAVE_GUARD_H
    patched = MSBDGuardElleKitMemcpy((const void *)ek_hook);
#endif
    check(patched > 0, "MSBDGuardElleKitMemcpy finds and patches ElleKit's _memcpy pointer");
    check(locked_ro && page_is_readonly(got_page),
          "hooker GOT page restored to PROT_READ after atomic pointer update");

    // Run in a child first so a missing/broken guard fails cleanly instead of killing the test runner with SIGBUS.
    int crashed_after = child_crashes_on_copy(ek_copy, dst, codes, 40);
    check(crashed_after == 0, "guarded 8x [UInt8] memcpy across PGM PROT_NONE guard page survives without fault");

    if (crashed_after == 0) {
        memset(dst, 0xEE, sizeof(dst));
        ek_copy(dst, codes, 40);
        int code_ok = (memcmp(dst, codes, 40) == 0);
        int inpage_ok = (memcmp(dst + 40, codes + 40, 88) == 0);
        int zero_tail_ok = 1;
        for (size_t i = 128; i < 320; i++) {
            if (dst[i] != 0) { zero_tail_ok = 0; break; }
        }
        int canary_ok = 1;
        for (size_t i = 320; i < sizeof(dst); i++) {
            if (dst[i] != 0xEE) { canary_ok = 0; break; }
        }
        check(code_ok && inpage_ok && zero_tail_ok && canary_ok,
              "guarded copy preserves all 40 code bytes (+88 readable in-page bytes), zero-fills 192 unreadable bytes, keeps canary past 320");
    } else {
        check(0, "guarded copy preserves all 40 code bytes (+88 readable in-page bytes), zero-fills 192 unreadable bytes, keeps canary past 320");
    }

    // 2. Unmapped VM hole right after page 0.
    munmap(arena + ps, ps);
    int crashed_hole = child_crashes_on_copy(ek_copy, dst, codes, 40);
    check(crashed_hole == 0, "guarded copy also clamps cleanly before an unmapped VM hole");
    if (crashed_hole == 0) {
        memset(dst, 0xDD, sizeof(dst));
        ek_copy(dst, codes, 40);
        check(memcmp(dst, codes, 40) == 0 && dst[128] == 0 && dst[319] == 0 && dst[320] == 0xDD,
              "unmapped-hole copy preserves 40 code bytes, zero-fills 192 gap bytes, keeps canary at 320");
    } else {
        check(0, "unmapped-hole copy preserves 40 code bytes, zero-fills 192 gap bytes, keeps canary at 320");
    }

    // 3. Same-page fast path: all 320 bytes lie inside one readable page and must NOT be truncated at 40 or 128.
    uint8_t *mid = arena + 256;
    for (size_t i = 0; i < 320; i++) mid[i] = (uint8_t)(1U + (i % 251U));
    if (crashed_after == 0) {
        memset(dst, 0, sizeof(dst));
        ek_copy(dst, mid, 40);
        check(memcmp(dst, mid, 320) == 0, "same-page 320-byte copy transfers all 320 bytes untouched via fast path");
    } else {
        check(0, "same-page 320-byte copy transfers all 320 bytes untouched via fast path");
    }
    munmap(arena, ps);

    // 4. Multi-page readable copy: 1024 * 8 = 8192 bytes spanning multiple contiguous readable pages must copy all 8192 bytes untouched.
    size_t big_pages = 3;
    uint8_t *big_src = (uint8_t *)mmap(NULL, ps * big_pages, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANON, -1, 0);
    uint8_t *big_dst = (uint8_t *)calloc(1, ps * big_pages);
    if (big_src == MAP_FAILED || !big_dst) return 2;
    size_t span_count = (ps + 512) / 8;   // count * 8 = ps + 512 bytes, guaranteed to cross a page boundary on both 4K and 16K kernels
    size_t span_bytes = span_count * 8;
    uint8_t *span_ptr = big_src + ps - 256;   // starts 256 bytes before page 1, crosses into readable page 1 (and page 2 if needed)
    for (size_t i = 0; i < span_bytes; i++) span_ptr[i] = (uint8_t)(1U + ((i * 7U) % 253U));
    if (crashed_after == 0) {
        ek_copy(big_dst, span_ptr, span_count);
        check(memcmp(big_dst, span_ptr, span_bytes) == 0,
              "multi-page readable copy across page boundary transfers every byte without truncation");
    } else {
        check(0, "multi-page readable copy across page boundary transfers every byte without truncation");
    }
    free(big_dst);
    munmap(big_src, ps * big_pages);

    // 5. Idempotence and non-ElleKit hooker isolation.
    int second_patch = -1;
    int sub_patch = -1;
#if HAVE_GUARD_H
    second_patch = MSBDGuardElleKitMemcpy((const void *)ek_hook);
    sub_patch = MSBDGuardElleKitMemcpy((const void *)sub_hook);
#endif
    check(second_patch == 0, "second MSBDGuardElleKitMemcpy call on the same ElleKit image is an idempotent no-op");
    check(sub_patch == 0 && child_crashes_on_copy(sub_copy, dst, (const uint8_t *)NULL, 1) == 1,
          "non-ElleKit hooker image (CydiaSubstrate install name) is left untouched");

    dlclose(sub_handle);
    dlclose(ek_handle);
    return gFails ? 1 : 0;
}
