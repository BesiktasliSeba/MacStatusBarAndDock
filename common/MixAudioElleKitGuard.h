// MixAudioElleKitGuard.h -- bounds-clamped _memcpy interposer for ElleKit 1.2's C function hooker (mixaudio/MixAudio.x).
// Plain C so tools/test-mixaudioellekit.sh exercises this exact header on macOS.
//
// ElleKit 1.2's getOriginal and LHExecMemory assemble relocated ARM64 trampoline bytes into a Swift [UInt8] buffer (`codes`) and copy them
// into a newly allocated VM page with `memcpy(page, codes, codes.count * 8)` (multiplying a UInt8 count by 8). In hardened processes where
// the system's Probabilistic Guard allocator right-aligns that 160-byte Swift array storage (32-byte header + 128-byte payload) at the end
// of a page right before a PROT_NONE guard page, reading 320 bytes for a 40-byte prologue crosses into the PROT_NONE page and faults with
// EXC_BAD_ACCESS / SIGBUS (KERN_PROTECTION_FAILURE) during startup %hookf installation.
//
// Before MixAudio installs its %hookf groups, MSBDGuardElleKitMemcpy checks whether MSHookFunction comes from ElleKit and rebinds ElleKit's
// own Mach-O _memcpy symbol pointer (__auth_got / __got / __la_symbol_ptr) to MSBDClampedMemcpy:
//  - copies within a single 4 KB frame take a zero-syscall fast path straight to memcpy;
//  - copies crossing a page boundary verify via vm_region_64 whether every spanned page has VM_PROT_READ;
//  - when all pages are readable, memcpy runs unchanged; when a readable prefix ends at a PROT_NONE guard page or unmapped VM gap, only the
//    readable prefix is copied and the remaining destination bytes are zero-filled.
#pragma once

#include <dlfcn.h>
#include <mach/mach.h>
#include <mach/vm_map.h>
#include <mach/vm_page_size.h>
#include <mach-o/loader.h>
#include <mach-o/nlist.h>
#include <stddef.h>
#include <stdint.h>
#include <string.h>

#if defined(__has_feature) && __has_feature(ptrauth_calls)
#include <ptrauth.h>
#endif

static inline const void *MSBDStripFnPtr(const void *fn) {
    if (!fn) return NULL;
#if defined(__has_feature) && __has_feature(ptrauth_calls)
    return (const void *)ptrauth_strip((void *)fn, ptrauth_key_function_pointer);
#else
    return fn;
#endif
}

static inline int MSBDContainsElleKitCI(const char *s, size_t max_len) {
    if (!s) return 0;
    static const char needle[7] = { 'e', 'l', 'l', 'e', 'k', 'i', 't' };
    for (size_t i = 0; i < max_len && s[i] != '\0'; i++) {
        size_t k = 0;
        while (k < sizeof(needle) && (i + k) < max_len && s[i + k] != '\0') {
            char c = s[i + k];
            if (c >= 'A' && c <= 'Z') c = (char)(c + ('a' - 'A'));
            if (c != needle[k]) break;
            k++;
        }
        if (k == sizeof(needle)) return 1;
    }
    return 0;
}

static inline int MSBDIsElleKitImage(const struct mach_header_64 *mh, const char *fname) {
    if (fname && MSBDContainsElleKitCI(fname, 4096)) return 1;
    if (!mh || mh->magic != MH_MAGIC_64) return 0;
    const uint8_t *base = (const uint8_t *)(mh + 1);
    const uint8_t *end = base + mh->sizeofcmds;
    const uint8_t *p = base;
    for (uint32_t i = 0; i < mh->ncmds && p + sizeof(struct load_command) <= end; i++) {
        const struct load_command *lc = (const struct load_command *)p;
        if (lc->cmdsize < sizeof(struct load_command) || p + lc->cmdsize > end) break;
        if (lc->cmd == LC_ID_DYLIB && lc->cmdsize >= sizeof(struct dylib_command)) {
            const struct dylib_command *dc = (const struct dylib_command *)lc;
            uint32_t off = dc->dylib.name.offset;
            if (off < lc->cmdsize) {
                const char *id_str = (const char *)lc + off;
                size_t cap = (size_t)(lc->cmdsize - off);
                if (MSBDContainsElleKitCI(id_str, cap)) return 1;
            }
        }
        p += lc->cmdsize;
    }
    return 0;
}

static inline size_t MSBDReadablePrefixLen(const void *src, size_t len) {
    uintptr_t start = (uintptr_t)src;
    uintptr_t cur = start;
    size_t rem = len;
    mach_port_t task = mach_task_self();
    while (rem > 0) {
        vm_address_t region_addr = (vm_address_t)cur;
        vm_size_t region_size = 0;
        vm_region_basic_info_data_64_t info;
        mach_msg_type_number_t count = VM_REGION_BASIC_INFO_COUNT_64;
        mach_port_t obj = MACH_PORT_NULL;
        kern_return_t kr = vm_region_64(task, &region_addr, &region_size,
                                        VM_REGION_BASIC_INFO_64,
                                        (vm_region_info_t)&info, &count, &obj);
        if (obj != MACH_PORT_NULL) mach_port_deallocate(task, obj);
        if (kr != KERN_SUCCESS) break;
        if ((uintptr_t)region_addr > cur) break;
        if ((info.protection & VM_PROT_READ) == 0) break;
        uintptr_t region_end = (uintptr_t)region_addr + (uintptr_t)region_size;
        if (region_end <= cur) break;
        size_t avail = (size_t)(region_end - cur);
        if (avail >= rem) return len;
        cur += avail;
        rem -= avail;
    }
    return (size_t)(cur - start);
}

static void *MSBDClampedMemcpy(void *dst, const void *src, size_t len) {
    if (len == 0 || dst == src) return dst;
    uintptr_t s = (uintptr_t)src;
    uintptr_t last = s + len - 1U;
    if (last >= s && ((s ^ last) >> 12) == 0) return memcpy(dst, src, len);
    size_t readable = MSBDReadablePrefixLen(src, len);
    if (readable == 0 || readable >= len) return memcpy(dst, src, len);
    memcpy(dst, src, readable);
    memset((unsigned char *)dst + readable, 0, len - readable);
    return dst;
}

static inline int MSBDGuardElleKitMemcpy(const void *hook_fn) {
    const void *code_ptr = MSBDStripFnPtr(hook_fn);
    if (!code_ptr) return 0;
    Dl_info dli;
    memset(&dli, 0, sizeof(dli));
    if (!dladdr(code_ptr, &dli) || !dli.dli_fbase) return 0;
    const struct mach_header_64 *mh = (const struct mach_header_64 *)dli.dli_fbase;
    if (mh->magic != MH_MAGIC_64) return 0;
    if (!MSBDIsElleKitImage(mh, dli.dli_fname)) return 0;

    const struct segment_command_64 *text_seg = NULL;
    const struct segment_command_64 *linkedit_seg = NULL;
    const struct symtab_command *symcmd = NULL;
    const struct dysymtab_command *dysymcmd = NULL;

    const uint8_t *base = (const uint8_t *)(mh + 1);
    const uint8_t *end = base + mh->sizeofcmds;
    const uint8_t *p = base;
    for (uint32_t i = 0; i < mh->ncmds && p + sizeof(struct load_command) <= end; i++) {
        const struct load_command *lc = (const struct load_command *)p;
        if (lc->cmdsize < sizeof(struct load_command) || p + lc->cmdsize > end) return 0;
        if (lc->cmd == LC_SEGMENT_64 && lc->cmdsize >= sizeof(struct segment_command_64)) {
            const struct segment_command_64 *seg = (const struct segment_command_64 *)lc;
            if (strncmp(seg->segname, "__TEXT", 16) == 0) text_seg = seg;
            else if (strncmp(seg->segname, "__LINKEDIT", 16) == 0) linkedit_seg = seg;
        } else if (lc->cmd == LC_SYMTAB && lc->cmdsize >= sizeof(struct symtab_command)) {
            symcmd = (const struct symtab_command *)lc;
        } else if (lc->cmd == LC_DYSYMTAB && lc->cmdsize >= sizeof(struct dysymtab_command)) {
            dysymcmd = (const struct dysymtab_command *)lc;
        }
        p += lc->cmdsize;
    }
    if (!text_seg || !linkedit_seg || !symcmd || !dysymcmd || !dysymcmd->nindirectsyms) return 0;

    uint64_t le_start = linkedit_seg->fileoff;
    uint64_t le_end = le_start + linkedit_seg->filesize;
    if (le_end < le_start) return 0;
    uint64_t sym_bytes = (uint64_t)symcmd->nsyms * sizeof(struct nlist_64);
    uint64_t ind_bytes = (uint64_t)dysymcmd->nindirectsyms * sizeof(uint32_t);
    if (symcmd->symoff < le_start || symcmd->symoff + sym_bytes > le_end) return 0;
    if (symcmd->stroff < le_start || symcmd->stroff + (uint64_t)symcmd->strsize > le_end) return 0;
    if (dysymcmd->indirectsymoff < le_start || dysymcmd->indirectsymoff + ind_bytes > le_end) return 0;

    intptr_t slide = (intptr_t)((uintptr_t)mh - (uintptr_t)text_seg->vmaddr);
    uintptr_t linkedit_base = (uintptr_t)slide + (uintptr_t)linkedit_seg->vmaddr - (uintptr_t)linkedit_seg->fileoff;
    const struct nlist_64 *symtab = (const struct nlist_64 *)(linkedit_base + symcmd->symoff);
    const char *strtab = (const char *)(linkedit_base + symcmd->stroff);
    const uint32_t *indirect_symtab = (const uint32_t *)(linkedit_base + dysymcmd->indirectsymoff);

    uintptr_t ps = (uintptr_t)vm_page_size;
    if (ps < 4096U || (ps & (ps - 1U)) != 0) ps = 4096U;
    uintptr_t page_mask = ~(ps - 1U);
    mach_port_t self_task = mach_task_self();

    int patched = 0;
    p = base;
    for (uint32_t i = 0; i < mh->ncmds && p + sizeof(struct load_command) <= end; i++) {
        const struct load_command *lc = (const struct load_command *)p;
        if (lc->cmd == LC_SEGMENT_64 && lc->cmdsize >= sizeof(struct segment_command_64)) {
            const struct segment_command_64 *seg = (const struct segment_command_64 *)lc;
            uint64_t need_sz = sizeof(struct segment_command_64) + (uint64_t)seg->nsects * sizeof(struct section_64);
            if ((seg->maxprot & VM_PROT_WRITE) != 0 && need_sz <= lc->cmdsize) {
                const struct section_64 *sects = (const struct section_64 *)(seg + 1);
                for (uint32_t s = 0; s < seg->nsects; s++) {
                    uint32_t stype = sects[s].flags & SECTION_TYPE;
                    if (stype != S_NON_LAZY_SYMBOL_POINTERS && stype != S_LAZY_SYMBOL_POINTERS) continue;
                    uint32_t ind_off = sects[s].reserved1;
                    size_t count = (size_t)(sects[s].size / sizeof(void *));
                    if (!count || (uint64_t)ind_off + count > dysymcmd->nindirectsyms) continue;

                    void **slots = (void **)((uintptr_t)slide + (uintptr_t)sects[s].addr);
                    int is_auth_got = (strncmp(sects[s].sectname, "__auth_got", 16) == 0);
                    for (size_t j = 0; j < count; j++) {
                        uint32_t sym_idx = indirect_symtab[ind_off + j];
                        if (sym_idx == INDIRECT_SYMBOL_ABS || sym_idx == INDIRECT_SYMBOL_LOCAL ||
                            sym_idx == (INDIRECT_SYMBOL_LOCAL | INDIRECT_SYMBOL_ABS)) continue;
                        if (sym_idx >= symcmd->nsyms) continue;
                        uint32_t str_off = symtab[sym_idx].n_un.n_strx;
                        if (str_off >= symcmd->strsize) continue;
                        if (strcmp(strtab + str_off, "_memcpy") != 0) continue;

                        void *signed_val = (void *)&MSBDClampedMemcpy;
#if defined(__has_feature) && __has_feature(ptrauth_calls)
                        if (is_auth_got) {
                            signed_val = ptrauth_auth_and_resign(signed_val, ptrauth_key_function_pointer, 0,
                                                                 ptrauth_key_asia, &slots[j]);
                        }
#else
                        (void)is_auth_got;
#endif
                        if (__atomic_load_n((const uintptr_t *)&slots[j], __ATOMIC_ACQUIRE) == (uintptr_t)signed_val) {
                            continue;
                        }

                        uintptr_t slot_addr = (uintptr_t)&slots[j];
                        vm_address_t page_addr = (vm_address_t)(slot_addr & page_mask);
                        vm_size_t page_len = (vm_size_t)ps;
                        vm_address_t q_addr = page_addr;
                        vm_size_t q_size = 0;
                        vm_region_basic_info_data_64_t info;
                        mach_msg_type_number_t info_cnt = VM_REGION_BASIC_INFO_COUNT_64;
                        mach_port_t obj = MACH_PORT_NULL;
                        vm_prot_t orig_prot = VM_PROT_READ | VM_PROT_WRITE;
                        int need_protect = 1;
                        if (vm_region_64(self_task, &q_addr, &q_size, VM_REGION_BASIC_INFO_64,
                                         (vm_region_info_t)&info, &info_cnt, &obj) == KERN_SUCCESS) {
                            if (obj != MACH_PORT_NULL) mach_port_deallocate(self_task, obj);
                            if (q_addr <= page_addr && (q_addr + q_size) >= (slot_addr + sizeof(void *))) {
                                orig_prot = info.protection;
                                if ((orig_prot & (VM_PROT_READ | VM_PROT_WRITE)) == (VM_PROT_READ | VM_PROT_WRITE)) {
                                    need_protect = 0;
                                }
                            }
                        }
                        if (need_protect) {
                            kern_return_t kr = vm_protect(self_task, page_addr, page_len, FALSE,
                                                          VM_PROT_READ | VM_PROT_WRITE);
                            if (kr != KERN_SUCCESS) {
                                kr = vm_protect(self_task, page_addr, page_len, FALSE,
                                                VM_PROT_READ | VM_PROT_WRITE | VM_PROT_COPY);
                                if (kr != KERN_SUCCESS) continue;
                            }
                        }
                        __atomic_store_n((uintptr_t *)&slots[j], (uintptr_t)signed_val, __ATOMIC_RELEASE);
                        if (need_protect) {
                            (void)vm_protect(self_task, page_addr, page_len, FALSE, orig_prot);
                        }
                        patched++;
                    }
                }
            }
        }
        p += lc->cmdsize;
    }
    return patched;
}
