// TweakCostWalk.h -- 1.8.9.7 Advanced Diagnostics, Tweak Resource Breakdown: the walk over THIS process's own loaded images (SpringBoard in M14
// statusbar/MSBDSystemUtilities.m while the page holds its lease; Settings in the page for its own parts). No other process is read: Settings
// cannot get SpringBoard's task port, so each process reads itself.
// For each image that is ours (common/TweakCostRule.h MSBDTCPartOf), each of its mapped segments is looked up region by region (vm_region_64,
// VM_REGION_EXTENDED_INFO on mach_task_self()) and the resident / dirtied pages inside the segment are summed (MSBDTCOverlapResident: never more
// than the segment). Only our ~40 images' segments are looked at, never the whole map (a few hundred region calls, well under the 20 ms budget).
// C with Mach / dyld calls only (no Foundation). Callers time it and pace themselves (MSBDTCNextInterval).
#ifndef MSBD_TWEAK_COST_WALK_H
#define MSBD_TWEAK_COST_WALK_H
#include <stdint.h>
#include <string.h>
#include <mach/mach.h>
#include <mach-o/dyld.h>
#include <mach-o/loader.h>
#include "TweakCostRule.h"

typedef struct { char name[64]; int kind; uint64_t resident, dirty, mapped; } MSBDTCPart;

// Our images loaded in this process, at most max of them, into parts; returns how many.
static inline int MSBDTCWalkSelf(MSBDTCPart *parts, int max) {
    int n = 0;
    uint32_t count = _dyld_image_count();
    vm_size_t page = vm_page_size ? vm_page_size : 16384;
    for (uint32_t i = 0; i < count && n < max; i++) {
        const char *path = _dyld_get_image_name(i);
        const struct mach_header *mh = _dyld_get_image_header(i);
        char name[64];
        int kind = MSBDTCPartOf(path, name, sizeof name);
        if (kind == kMSBDTCNotOurs || !mh || mh->magic != MH_MAGIC_64) continue;
        intptr_t slide = _dyld_get_image_vmaddr_slide(i);
        MSBDTCPart *p = &parts[n]; memset(p, 0, sizeof *p);
        memcpy(p->name, name, sizeof p->name); p->kind = kind;
        const struct load_command *lc = (const struct load_command *)((const char *)mh + sizeof(struct mach_header_64));
        for (uint32_t c = 0; c < mh->ncmds; c++) {
            if (lc->cmdsize == 0) break;
            if (lc->cmd == LC_SEGMENT_64) {
                const struct segment_command_64 *sg = (const struct segment_command_64 *)lc;
                if (sg->vmsize && strcmp(sg->segname, SEG_PAGEZERO) != 0) {
                    uint64_t start = sg->vmaddr + (uint64_t)slide, size = sg->vmsize, end = start + size;
                    p->mapped += size;
                    vm_address_t a = (vm_address_t)start;
                    for (int guard = 0; a < end && guard < 4096; guard++) {
                        vm_size_t sz = 0; mach_port_t obj = MACH_PORT_NULL;
                        vm_region_extended_info_data_t info; mach_msg_type_number_t cnt = VM_REGION_EXTENDED_INFO_COUNT;
                        if (vm_region_64(mach_task_self(), &a, &sz, VM_REGION_EXTENDED_INFO, (vm_region_info_t)&info, &cnt, &obj) != KERN_SUCCESS || !sz) break;
                        if (obj != MACH_PORT_NULL) mach_port_deallocate(mach_task_self(), obj);
                        if (a >= end) break;
                        p->resident += MSBDTCOverlapResident(a, sz, (uint64_t)info.pages_resident * page, start, size);
                        p->dirty += MSBDTCOverlapResident(a, sz, (uint64_t)info.pages_dirtied * page, start, size);
                        a += sz;
                    }
                }
            }
            lc = (const struct load_command *)((const char *)lc + lc->cmdsize);
        }
        n++;
    }
    return n;
}

#endif
