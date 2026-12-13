// SystemStats.h -- the memory and CPU numbers our Control Center tiles show (the RAM & CPU module, ccmodule/; the tile drawn over Memory Magic,
// statusbar/MSBDControlCenterToday.x), our Activity Monitor window, the memory menu and Settings' Optimize Performance page, plain C so the
// Mac tests (tools/test-systemstats.sh, tools/test-memmon.sh) run this very code. One definition everywhere, Activity Monitor's (macOS):
//  - App Memory = the anonymous pages less the purgeable ones (internal - purgeable); Cached Files = the file-backed pages plus the purgeable ones
//    (external + purgeable): files read or mapped (apps' code, the shared cache, a big model or game file mapped by an app) that iPadOS drops
//    at once when an app needs the memory.
//  - Used = App Memory + wired + compressed (the compressor's pages); Available = the free pages + Cached Files. Up to 1.8.9.10 Available
//    was free + inactive + speculative, so every ACTIVE file-backed page counted as used: a 16 GB iPad (15.6.1) read "7.8 GB available"
//    while its kernel had 72 % of the memory free (12 Dec), 6.0 GB while it had 68 % (680k of its 1005k pages file-backed).
//  - The kernel's own headroom, kern.memorystatus_level (memory_pressure's "System-wide memory free percentage", common/MemoryMonitorModel.h),
//    is free + file-backed pages over hw.memsize, cut to a whole percent. Read 12 Dec: 4 GB iPad 17.5.1 49 % (free + file-backed 49.4 %,
//    ours 50.6 %); 16 GB iPad 15.6.1 68 % (free + file-backed 67.8 %, ours 68.7 %: its kernel counts ~2k pages more, which its secluded
//    pool (~90 MB) or its purgeable pages would cover, not told apart). Ours is the higher by the purgeable pages (51 MB / 144 MB there):
//    Activity Monitor counts them as Cached Files (an app marked them as droppable, the system empties them without asking), the kernel's
//    level (on 17.5 at least) leaves them out. On macOS the level is worked out differently (the live Mac
//    test does not compare them).
//  - Each count is read from its own counter. Available never comes from total minus Used: after a jetsam storm the 16 GB iPad's kernel kept
//    its wired count 81k pages above what the iPad has (31 Oct, every counter together 1.24 GiB over its memory; 1.7.6), so a wrong counter
//    would move it. Used is cut so that Used + Available never passes the memory (a wired count that runs high shows at most what is left
//    beside Available); in step the two add up to the memory less the few pages no counter holds (0.1-0.2 % on the iPads read).
//  - The file-backed count already holds the speculative pages (anonymous + file-backed = active + inactive + speculative, to the page, on
//    the 16 GB and the 4 GB iPad and the Mac), and the kernel's free_count holds them too (vm_stat takes them out before it prints "Pages
//    free"), so free is taken without them and speculative is never added on its own (1.7.7 lesson: counted twice it made Available
//    1.3-1.4 GB too large on the 16 GB iPad).
//  - Memory Magic's "Free RAM" is only the free pages, its "Used RAM" counts every cached file as used: which is why ours differs from it.
//  - CPU = busy ticks (user + system + nice) over all ticks between two samples, every core together; user and system on their own too.
#ifndef MSBD_SYSTEM_STATS_H
#define MSBD_SYSTEM_STATS_H
#include <stdint.h>
#include <stdbool.h>
#include <sys/sysctl.h>
#include <mach/mach.h>
#include <mach/mach_host.h>

typedef struct {
    uint64_t total, used, available, wired, compressed, active, inactive, freeBytes;   // bytes
    uint64_t app, cached;   // Activity Monitor's App Memory and Cached Files, bytes (1.8.9.11)
} MSBDMemory;

// From page counts (pure: the Mac tests feed it numbers). total = the physical memory in bytes (hw.memsize), page = the size of a counted page,
// freeCount = the free pages without the speculative ones (as vm_stat's "Pages free" prints them; MSBDFreeWithoutSpeculative), internal /
// external = the anonymous / file-backed pages, purgeable = the purgeable ones (vm_stat's "Anonymous pages", "File-backed pages", "Pages
// purgeable"). The counters are read one after another while they move: each part is cut to what can hold it.
static inline MSBDMemory MSBDMemoryFromCounts(uint64_t total, uint64_t page, uint64_t active, uint64_t inactive, uint64_t speculative, uint64_t wired,
                                              uint64_t compressed, uint64_t freeCount, uint64_t internal, uint64_t external, uint64_t purgeable) {
    MSBDMemory m = {0};
    m.total = total;
    m.active = active * page; m.inactive = inactive * page; m.wired = wired * page; m.compressed = compressed * page; m.freeBytes = freeCount * page;
    uint64_t pageable = active + inactive + speculative;   // (= anonymous + file-backed)
    if (!internal && !external) { internal = active; external = inactive + speculative; }   // (no split read: the rule up to 1.8.9.10, never seen on 15-18)
    if (external > pageable) external = pageable;
    if (purgeable > internal) purgeable = internal;
    uint64_t cached = external + purgeable, app = internal - purgeable;
    if (cached > pageable) cached = pageable;
    uint64_t available = m.freeBytes + cached * page;
    m.available = available < total ? available : total;
    m.cached = cached * page < m.available ? cached * page : m.available;
    uint64_t used = (app + wired + compressed) * page, room = total - m.available;
    m.used = used < room ? used : room;
    m.app = app * page < m.used ? app * page : m.used;
    return m;
}
// The kernel's free_count already holds the speculative pages (vm_stat takes them out before it prints "Pages free"): counted again beside
// speculative they made Available 1.3-1.4 GB too large on the 16 GB iPad (1.7.7 code review, part two).
static inline uint64_t MSBDFreeWithoutSpeculative(uint64_t freeCount, uint64_t speculative) { return freeCount > speculative ? freeCount - speculative : 0; }
static inline bool MSBDMemoryNow(MSBDMemory *out) {
    vm_statistics64_data_t vm; mach_msg_type_number_t n = HOST_VM_INFO64_COUNT;
    mach_port_t host = mach_host_self();
    kern_return_t kr = host_statistics64(host, HOST_VM_INFO64, (host_info64_t)&vm, &n);
    mach_port_deallocate(mach_task_self(), host);
    if (kr != KERN_SUCCESS) return false;
    uint64_t total = 0; size_t len = sizeof(total);
    if (sysctlbyname("hw.memsize", &total, &len, NULL, 0) != 0 || !total) return false;
    uint64_t page = vm_kernel_page_size;   // (the counters are in kernel pages)
    if (!page) return false;
    *out = MSBDMemoryFromCounts(total, page, vm.active_count, vm.inactive_count, vm.speculative_count, vm.wire_count, vm.compressor_page_count, MSBDFreeWithoutSpeculative(vm.free_count, vm.speculative_count),
                                vm.internal_page_count, vm.external_page_count, vm.purgeable_count);
    return true;
}

typedef struct { uint64_t user, system, nice, idle; unsigned cores; } MSBDCPUTicks;
static inline bool MSBDCPUTicksNow(MSBDCPUTicks *t) {
    processor_info_array_t info = NULL; mach_msg_type_number_t count = 0; natural_t cores = 0;
    mach_port_t host = mach_host_self();
    kern_return_t kr = host_processor_info(host, PROCESSOR_CPU_LOAD_INFO, &cores, &info, &count);
    mach_port_deallocate(mach_task_self(), host);
    if (kr != KERN_SUCCESS || !info) return false;
    MSBDCPUTicks s = {0};
    for (natural_t i = 0; i < cores; i++) {
        integer_t *c = info + i * CPU_STATE_MAX;
        s.user += (uint32_t)c[CPU_STATE_USER]; s.system += (uint32_t)c[CPU_STATE_SYSTEM]; s.nice += (uint32_t)c[CPU_STATE_NICE]; s.idle += (uint32_t)c[CPU_STATE_IDLE];
    }
    s.cores = cores;
    vm_deallocate(mach_task_self(), (vm_address_t)info, count * sizeof(integer_t));
    *t = s;
    return true;
}
// The load between two samples, 0...1 (user and system on their own when asked); -1 when the samples do not make one (no time between them,
// a counter that went back -- a core went to sleep and its counters were reset).
static inline double MSBDCPULoadBetween(MSBDCPUTicks a, MSBDCPUTicks b, double *user, double *system) {
    if (b.user < a.user || b.system < a.system || b.nice < a.nice || b.idle < a.idle) return -1.0;
    uint64_t du = b.user - a.user, ds = b.system - a.system, dn = b.nice - a.nice, di = b.idle - a.idle, all = du + ds + dn + di;
    if (!all) return -1.0;
    if (user) *user = (double)(du + dn) / (double)all;
    if (system) *system = (double)ds / (double)all;
    double load = (double)(du + ds + dn) / (double)all;
    return load > 1.0 ? 1.0 : load;
}
// "820 MB" / "1.9 GB" / "11.6 GB", into buf: gigabytes with one decimal at every size (1.7.0, KT: RAM & CPU's tile reads "11.6 GB" as the tile
// drawn over Memory Magic's does, not "12 GB"; its panel and Activity Monitor write the same numbers the same way)
#include <stdio.h>
static inline void MSBDFormatBytes(uint64_t bytes, char *buf, size_t size) {
    double mb = (double)bytes / 1048576.0;
    if (mb < 1000.0) snprintf(buf, size, "%.0f MB", mb);
    else snprintf(buf, size, "%.1f GB", mb / 1024.0);
}
#endif
