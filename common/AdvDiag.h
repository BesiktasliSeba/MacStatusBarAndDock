// AdvDiag.h -- 1.8.9.7 Advanced Diagnostics (Settings > Optimize Performance > Advanced Diagnostics):
// the hold switch, the notes and the files the page, SpringBoard (M14 statusbar/MSBDSystemUtilities.m) and the root helper
// (macsettings/sshtoggled/main.m) share. Plain C, no Foundation: the helper and the helper's Makefile read it too (the Makefile greps the switch's
// line to pick the helper's entitlements). Mac-tested by tools/test-advdiag.sh.
// (Design said MemoryMonitorModel.h for the switch; it is here because the helper and its Makefile need it without Foundation / SystemStats.h.)
#ifndef MSBD_ADVDIAG_H
#define MSBD_ADVDIAG_H
#include <stdint.h>

// Hold switch: 0 = no row on Optimize Performance, SpringBoard ignores the diag lease, the helper ignores the address-space request
// and is signed without the extra entitlement (its Makefile reads this line). 1 = shipped.
#define MSBD_ADVDIAG_SHIPPED 1

// The page holds this lease while it is on screen (notify state = the time it was last renewed, 0 = let go), as Optimize Performance's own
// memory lease (MSBD_MEM_REQ_NOTE): SpringBoard works only while it is fresh.
#define MSBD_DIAG_REQ_NOTE   "com.besiktasliseba.macstatusbar.diagRequest"
// One address-space reading, asked of the root helper (once per open of the page, and on Refresh).
#define MSBD_ASID_REQ_NOTE   "com.besiktasliseba.macstatusbar.asidRequest"
#define MSBD_ADVDIAG_CACHE_DIR "/var/jb/var/mobile/Library/Caches/com.besiktasliseba.macstatusbar"   // (= MSBD_MEM_CACHE_DIR)
#define MSBD_DIAG_COST_PATH  MSBD_ADVDIAG_CACHE_DIR "/TweakCost.plist"      // (SpringBoard's numbers, overwritten every 2 s while the lease holds)
// The helper's last reading (overwritten): root's file in root's own folder, as the helper's other answers are; Settings only reads it.
#define MSBD_ASID_DIR        "/var/jb/var/lib/sshtoggled-engines"
#define MSBD_ASID_PATH       MSBD_ASID_DIR "/address-space.plist"
#define MSBD_ASID_OLD_PATH   MSBD_ADVDIAG_CACHE_DIR "/AddressSpace.plist"   // (where 1.8.9.7 to 1.9.5 kept it: taken away at an install, AsidOldAnswerGone)
#define MSBD_DIAG_DOMAIN     "com.besiktasliseba.macstatusbar.diag"         // (the Performance Check's last results: numbers only)
#define MSBD_DIAG_RESULTS_KEY "perfCheckResults"
#define MSBD_DIAG_RESULTS_MAX 5

// Is a lease renewed at stamp (seconds since 1970, 0 = none) still held at now? The page renews it every 2 s; 5 s without one = gone (the page
// went away without letting go: Settings killed). A stamp a little in the future (clocks between processes) still counts, as the memory lease.
static inline int MSBDDiagLeaseFresh(uint64_t stamp, uint64_t now) {
    if (!stamp) return 0;
    return (now >= stamp && now - stamp <= 5ULL) || (stamp > now && stamp - now <= 2ULL);
}

#endif
