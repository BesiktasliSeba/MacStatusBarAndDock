// WebAppFreedPages.h -- Web Apps (516): memory a web app's engine has freed really goes back to iPadOS.
//
// The engine (Gecko: its script heap and its allocator) marks the pages it has freed with madvise(MADV_FREE). iPadOS goes on counting such pages
// against the process until the whole iPad runs short (measured on iPadOS 16 and 17: 48 of 48 MB still counted), and that count is what a
// process's limit is held against: on a 2 GB iPad the page of a long AI chat was ended at its limit although much of it was free.
//
// So the engine's own request is answered the way Linux and Android answer theirs (MADV_DONTNEED, which the same engine code uses there): the
// pages are gone at once, the count falls, and they read as zeros when they are used again, counted again. What the engine may expect does not
// change: after MADV_FREE a page may hold its old contents or zeros at any moment.
//
// Only the engine's own images (XUL, libmozglue.dylib), only their pointer to madvise, only the MADV_FREE request, only in a web app's processes.
// Anything that is not a whole, private, readable and writable piece goes to the real madvise as before.
// Pure C (libc + mach + dyld), nothing runs by itself: loader/Loader.c starts it before the engine is loaded.
// Off: MSBD_WEBAPP_FREED_PAGES 0, or on a device the file kMSBDWebAppFreedPagesOff.
#pragma once
#ifndef MSBD_WEBAPP_FREED_PAGES_H
#define MSBD_WEBAPP_FREED_PAGES_H
#include <mach-o/dyld.h>
#include <mach-o/loader.h>
#include <mach-o/nlist.h>
#include <mach/mach.h>
#include <stdint.h>
#include <string.h>
#include <sys/mman.h>
#include <unistd.h>

#ifndef MSBD_WEBAPP_FREED_PAGES
#define MSBD_WEBAPP_FREED_PAGES 1
#endif
#define kMSBDWebAppFreedPagesOff "/var/jb/var/lib/macstatusbaranddock/webapp-freedpages-off"

// Is this program in one of our web apps' bundles (the app itself, its page and graphics helpers)?
static inline int MSBDWebAppBundledProgram(const char *path) {
    const char *p = path ? strstr(path, "/local.webapp.") : NULL;
    if (!p) return 0;
    p += 14;   // strlen("/local.webapp.")
    for (int i = 0; i < 16; i++) if (!((p[i] >= '0' && p[i] <= '9') || (p[i] >= 'a' && p[i] <= 'f'))) return 0;
    return strncmp(p + 16, ".app/", 5) == 0;
}

// May this piece be replaced: memory of this process all through, private, readable and writable (never a read-only, executable or shared part, never
// a hole)? The kernel keeps memory in pieces, and each give-back of ours makes the part it replaces a piece of its own. The engine asks for whole free
// stretches, so after some minutes most of them lie across several: every piece under the stretch is asked (514b; before, only a stretch inside
// one piece was given back, and the gain wore off with use). One give-back over all of them joins them again.
static inline int MSBDWebAppFreedPiece(void *p, size_t n) {
    if (!n || (((uintptr_t)p | n) & (uintptr_t)vm_page_mask)) return 0;
    for (vm_address_t next = (vm_address_t)p, end = next + n; next < end; ) {
        vm_address_t at = next; vm_size_t size = 0; mach_port_t object = MACH_PORT_NULL;
        vm_region_basic_info_data_64_t info; mach_msg_type_number_t count = VM_REGION_BASIC_INFO_COUNT_64;
        if (vm_region_64(mach_task_self(), &at, &size, VM_REGION_BASIC_INFO_64, (vm_region_info_t)&info, &count, &object) != KERN_SUCCESS) return 0;
        if (at > next) return 0;   // (a hole)
        if (info.protection != (VM_PROT_READ | VM_PROT_WRITE) || info.shared) return 0;
        next = at + size;
    }
    return 1;
}

// What the engine's images call instead of madvise.
static inline int MSBDWebAppMadvise(void *p, size_t n, int advice) {
    if (advice == MADV_FREE && MSBDWebAppFreedPiece(p, n)
        && mmap(p, n, PROT_READ | PROT_WRITE, MAP_FIXED | MAP_PRIVATE | MAP_ANON, -1, 0) == p) return 0;
    return madvise(p, n, advice);
}

// Points one image's own pointers to madvise (lazy or not) at ours. Returns how many there were.
static inline int MSBDWebAppRebindMadvise(const struct mach_header_64 *mh, intptr_t slide) {
    const struct symtab_command *st = NULL; const struct dysymtab_command *dy = NULL; const struct segment_command_64 *link = NULL;
    const struct load_command *lc = (const struct load_command *)(mh + 1);
    for (uint32_t k = 0; k < mh->ncmds; k++, lc = (const struct load_command *)((const char *)lc + lc->cmdsize)) {
        if (lc->cmd == LC_SYMTAB) st = (const struct symtab_command *)lc;
        else if (lc->cmd == LC_DYSYMTAB) dy = (const struct dysymtab_command *)lc;
        else if (lc->cmd == LC_SEGMENT_64 && !strcmp(((const struct segment_command_64 *)lc)->segname, SEG_LINKEDIT)) link = (const struct segment_command_64 *)lc;
    }
    if (!st || !dy || !link || !dy->nindirectsyms) return 0;
    const char *base = (const char *)(slide + (intptr_t)link->vmaddr - (intptr_t)link->fileoff), *names = base + st->stroff;
    const struct nlist_64 *syms = (const struct nlist_64 *)(base + st->symoff);
    const uint32_t *ind = (const uint32_t *)(base + dy->indirectsymoff);
    int found = 0;
    lc = (const struct load_command *)(mh + 1);
    for (uint32_t k = 0; k < mh->ncmds; k++, lc = (const struct load_command *)((const char *)lc + lc->cmdsize)) {
        const struct segment_command_64 *seg = (const struct segment_command_64 *)lc;
        if (lc->cmd != LC_SEGMENT_64 || strncmp(seg->segname, "__DATA", 6)) continue;
        const struct section_64 *sec = (const struct section_64 *)(seg + 1);
        for (uint32_t j = 0; j < seg->nsects; j++) {
            uint32_t type = sec[j].flags & SECTION_TYPE;
            if (type != S_LAZY_SYMBOL_POINTERS && type != S_NON_LAZY_SYMBOL_POINTERS) continue;
            void **slot = (void **)(slide + (intptr_t)sec[j].addr);
            for (uint64_t q = 0; q < sec[j].size / sizeof(void *) && sec[j].reserved1 + q < dy->nindirectsyms; q++) {
                uint32_t x = ind[sec[j].reserved1 + q];
                if ((x & (INDIRECT_SYMBOL_ABS | INDIRECT_SYMBOL_LOCAL)) || x >= st->nsyms || strcmp(names + syms[x].n_un.n_strx, "_madvise")) continue;
                vm_address_t page = trunc_page((vm_address_t)&slot[q]);
                int constant = !strcmp(seg->segname, "__DATA_CONST");   // (read-only once the image is bound)
                if (constant && vm_protect(mach_task_self(), page, vm_page_size, 0, VM_PROT_READ | VM_PROT_WRITE | VM_PROT_COPY) != KERN_SUCCESS) continue;
                slot[q] = (void *)MSBDWebAppMadvise;
                if (constant) vm_protect(mach_task_self(), page, vm_page_size, 0, VM_PROT_READ);
                found++;
            }
        }
    }
    return found;
}

// dyld's call for every image, the ones already there first.
static inline void MSBDWebAppFreedPagesImage(const struct mach_header *mh, intptr_t slide) {
    if (mh->magic != MH_MAGIC_64) return;
    const struct load_command *lc = (const struct load_command *)((const struct mach_header_64 *)mh + 1);
    for (uint32_t k = 0; k < mh->ncmds; k++, lc = (const struct load_command *)((const char *)lc + lc->cmdsize)) {
        if (lc->cmd != LC_ID_DYLIB) continue;
        const char *name = (const char *)lc + ((const struct dylib_command *)lc)->dylib.name.offset, *last = strrchr(name, '/');
        last = last ? last + 1 : name;
        if (!strcmp(last, "XUL") || !strcmp(last, "libmozglue.dylib")) MSBDWebAppRebindMadvise((const struct mach_header_64 *)mh, slide);
        return;
    }
}

// loader/Loader.c, once, before main() (the engine comes later).
static inline void MSBDWebAppFreedPagesStart(const char *execPath) {
#if MSBD_WEBAPP_FREED_PAGES
    if (MSBDWebAppBundledProgram(execPath) && access(kMSBDWebAppFreedPagesOff, F_OK) != 0) _dyld_register_func_for_add_image(MSBDWebAppFreedPagesImage);
#else
    (void)execPath;
#endif
}
#endif
