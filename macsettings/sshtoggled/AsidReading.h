// AsidReading.h -- 1.8.9.7 Advanced Diagnostics, System Address-Space Health: the one reading this root helper takes when Settings asks
// (MSBD_ASID_REQ_NOTE, common/AdvDiag.h: once when the page opens and on Refresh). Included by main.m only while MSBD_ADVDIAG_SHIPPED is 1.
// The reading (the lab's asidwatch method, written again here): the kernel's "maps" zone in-use count from mach_zone_info, minus the number of
// processes (proc_listallpids, read right before and after: a reading where a process came or went is taken again), the median of 3.
// Why it is safe to ask at any time: mach_zone_info is called with the host NAME port, never host_priv. As root, mach_host_self() is host_priv,
// whose zone report iPadOS rate-limits (memorymaintenanced and sysdiagnose need those calls); the name port gets the redacted report (named zones
// keep their in-use counts) with no limit. So the name port is fetched with host_get_special_port(HOST_PORT) and its kernel class is checked
// (mach_port_kobject: IKOT_HOST) BEFORE the call: anything else is refused, never a priv call spent. The call needs the entitlement
// com.apple.private.memoryinfo (as zprint has): the helper is signed with it while this feature ships (its Makefile, entitlements.plist).
// The answer goes to MSBD_ASID_PATH in root's folder (status, maps, processes, leaked, time); common/AsidHealthRule.h says what it means. iPadOS 15 answers the
// zone call with "invalid host": status kMSBDAsidNoZoneInfo, and the page hides the group.
#pragma once
#include <mach/mach.h>
#include <mach_debug/zone_info.h>
#include <sys/stat.h>
#include <unistd.h>
#include "../../common/AdvDiag.h"
#include "../../common/AsidHealthRule.h"

extern int proc_listallpids(void *buffer, int buffersize);
#define MSBD_IKOT_HOST 3

static mach_port_t AsidHostNamePort(void) {
    static mach_port_t p = MACH_PORT_NULL;
    if (p != MACH_PORT_NULL) return p;
    mach_port_t self = mach_host_self(), name = MACH_PORT_NULL;
    natural_t type = 0; mach_vm_address_t addr = 0;
    if (mach_port_kobject(mach_task_self(), self, &type, &addr) == KERN_SUCCESS && type == MSBD_IKOT_HOST) { p = self; return p; }
    if (host_get_special_port(self, HOST_LOCAL_NODE, HOST_PORT, &name) != KERN_SUCCESS || name == MACH_PORT_NULL) return MACH_PORT_NULL;
    type = 0;
    if (mach_port_kobject(mach_task_self(), name, &type, &addr) != KERN_SUCCESS || type != MSBD_IKOT_HOST) return MACH_PORT_NULL;   // (never host_priv)
    p = name; return p;
}
static int AsidProcs(void) {
    int n = proc_listallpids(NULL, 0); if (n <= 0) return -1;
    int *b = calloc((size_t)n + 64, sizeof(int)); if (!b) return -1;
    int r = proc_listallpids(b, (int)((n + 64) * sizeof(int))); free(b); return r;
}
// The "maps" zone's in-use count, or a status saying why there is none.
static long AsidMaps(int *status) {
    mach_port_t h = AsidHostNamePort();
    if (h == MACH_PORT_NULL) { *status = kMSBDAsidNoHostPort; return -1; }
    mach_zone_name_t *names = NULL; mach_zone_info_t *info = NULL; mach_msg_type_number_t nn = 0, ni = 0;
    kern_return_t kr = mach_zone_info(h, &names, &nn, &info, &ni);
    if (kr != KERN_SUCCESS) { *status = kMSBDAsidNoZoneInfo; return -1; }
    long maps = -1; unsigned n = nn < ni ? nn : ni;
    for (unsigned i = 0; i < n; i++) {
        char nm[sizeof names[i].mzn_name + 1]; memcpy(nm, names[i].mzn_name, sizeof names[i].mzn_name); nm[sizeof names[i].mzn_name] = 0;
        if (strcmp(nm, "maps") == 0) { maps = (long)info[i].mzi_count; break; }
    }
    vm_deallocate(mach_task_self(), (vm_address_t)names, nn * sizeof *names);
    vm_deallocate(mach_task_self(), (vm_address_t)info, ni * sizeof *info);
    *status = maps < 0 ? kMSBDAsidNoMapsZone : kMSBDAsidOK;
    return maps;
}
// The answer written the helper's own way, as the eject's and the storage measurement's: root's folder, a new file, its mode set on the open file,
// renamed into place. Nothing of it in a folder of the user's (Hardening 3d-2, main.m).
static BOOL AsidWriteAnswer(NSDictionary *d) {
    NSData *x = [NSPropertyListSerialization dataWithPropertyList:d format:NSPropertyListXMLFormat_v1_0 options:0 error:nil];
    if (!x) return NO;
    if (mkdir(MSBD_ASID_DIR, 0755) == 0) chmod(MSBD_ASID_DIR, 0755);   // (Settings looks into it, whatever this process's mask is)
    char tmp[] = MSBD_ASID_DIR "/.address-space.XXXXXX";
    int fd = mkstemp(tmp);
    if (fd < 0) return NO;
    BOOL ok = write(fd, x.bytes, x.length) == (ssize_t)x.length && fchmod(fd, 0644) == 0;   // (Settings reads it)
    if (close(fd) != 0) ok = NO;
    if (!ok || rename(tmp, MSBD_ASID_PATH) != 0) { unlink(tmp); return NO; }
    return YES;
}
// One reading into MSBD_ASID_PATH.
static void AsidReadOnce(void) {
    long leaks[3], maps[3], procs[3]; int got = 0, status = kMSBDAsidOK;
    for (int tries = 0; got < 3 && tries < 12; tries++) {
        int p0 = AsidProcs(); long m = AsidMaps(&status); int p1 = AsidProcs();
        if (status != kMSBDAsidOK) break;
        if (p0 != p1 || p0 <= 0) { usleep(100000); continue; }   // (a process came or went during the reading: again)
        maps[got] = m; procs[got] = p0; leaks[got] = MSBDAsidLeaked(m, p0); got++;
        if (got < 3) usleep(100000);
    }
    if (status == kMSBDAsidOK && !got) status = kMSBDAsidUnsteady;
    long med = got ? MSBDAsidMedian(leaks, got) : -1; int k = 0;
    for (int i = 0; i < got; i++) if (leaks[i] == med) { k = i; break; }
    NSDictionary *d = @{ @"time": @((double)time(NULL)), @"status": @(status), @"leaked": @(med), @"maps": @(got ? maps[k] : -1), @"procs": @(got ? procs[k] : -1) };
    AsidWriteAnswer(d);
}
// The request: at most one reading every 2 s (a held Refresh does not keep the helper busy), off the main queue.
static void AsidRequest(void) {
    static dispatch_queue_t q; static CFAbsoluteTime last = 0;
    CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
    if (now - last < 2.0 && now >= last) return;
    last = now;
    if (!q) q = dispatch_queue_create("msbd.asid", DISPATCH_QUEUE_SERIAL);
    dispatch_async(q, ^{ @autoreleasepool { AsidReadOnce(); } });
}
