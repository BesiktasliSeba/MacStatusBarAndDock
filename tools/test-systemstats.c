// Mac test of common/SystemStats.h (run by test-systemstats.sh).
#include <stdio.h>
#include <string.h>
#include <unistd.h>
#include "../common/SystemStats.h"

static int fails = 0, passes = 0;
#define CHECK(cond, ...) do { if (cond) { passes++; } else { fails++; printf("FAIL: "); printf(__VA_ARGS__); printf("\n"); } } while (0)

int main(void) {
    const uint64_t GB = 1073741824ull, MB = 1048576ull, page = 16384;
    // Activity Monitor's definition (1.8.9.11): Available = free + Cached Files (file-backed + purgeable), Used = App (anonymous - purgeable) + wired
    // + compressed. 4 GB iPad, counters in step: 1.1 GB active, 1.1 GB inactive, 0.1 GB speculative (= 1.3 GB anonymous + 1.0 GB file-backed),
    // 0.9 GB wired, 0.2 GB compressed, 0.6 GB free, 50 MB purgeable
    MSBDMemory m = MSBDMemoryFromCounts(4 * GB, page, (1100 * MB) / page, (1100 * MB) / page, (100 * MB) / page, (900 * MB) / page, (200 * MB) / page, (600 * MB) / page,
                                        (1300 * MB) / page, (1000 * MB) / page, (50 * MB) / page);
    CHECK(m.available == 1650 * MB, "available = free + file-backed + purgeable (%llu MB)", m.available / MB);
    CHECK(m.cached == 1050 * MB && m.app == 1250 * MB, "cached files = file-backed + purgeable, app = anonymous - purgeable (%llu / %llu MB)", m.cached / MB, m.app / MB);
    CHECK(m.used == 2350 * MB, "used = app + wired + compressed (%llu MB)", m.used / MB);
    CHECK(m.used + m.available <= m.total && m.total - (m.used + m.available) == 96 * MB, "used + available = the memory less the pages no counter holds (%llu MB)", (m.total - m.used - m.available) / MB);
    CHECK(m.available > m.freeBytes, "available counts more than the free pages (Memory Magic's Free RAM)");

    // A photo of the tile on a 16 GB iPad (15.6.1, 16 KB pages, hw.memsize 1005064 pages), 12 Dec 15:52: "7.8 GB available, 7.5 GB used"
    // while memory_pressure said 72 % free. vm_stat: free 150526, active 293351, inactive 281599, speculative 78183, wired 78404, compressor 120579. The anonymous /
    // file-backed / purgeable counts were not written down at 15:52: the kernel's level (free + file-backed over the memory, cut to a whole
    // percent; header) bounds file-backed to 573121...583170 pages, and purgeable is taken from 0 to the 9199 read on the same iPad at 19:33.
    const uint64_t m1 = 1005064ull * page, pageable1552 = 293351ull + 281599 + 78183;
    MSBDMemory before = MSBDMemoryFromCounts(m1, page, 293351, 281599, 78183, 78404, 120579, 150526, 0, 0, 0);   // (no split: the rule up to 1.8.9.10)
    char b1[32], b2[32];
    MSBDFormatBytes(before.available, b1, sizeof b1); MSBDFormatBytes(before.used, b2, sizeof b2);
    CHECK(!strcmp(b1, "7.8 GB") && !strcmp(b2, "7.5 GB"), "the rule up to 1.8.9.10 gives the photo's %s available, %s used", b1, b2);
    const uint64_t extLo = 573121, extHi = 583170, purgHi = 9199;
    CHECK((150526 + extLo) * 100 / 1005064 == 72 && (150526 + extHi) * 100 / 1005064 == 72 && (150526 + extLo - 1) * 100 / 1005064 == 71
          && (150526 + extHi + 1) * 100 / 1005064 == 73, "the file-backed bounds are exactly what gives the kernel's 72 %%");
    MSBDMemory lo = MSBDMemoryFromCounts(m1, page, 293351, 281599, 78183, 78404, 120579, 150526, pageable1552 - extLo, extLo, 0);
    MSBDMemory hi = MSBDMemoryFromCounts(m1, page, 293351, 281599, 78183, 78404, 120579, 150526, pageable1552 - extHi, extHi, purgHi);
    MSBDFormatBytes(lo.available, b1, sizeof b1); MSBDFormatBytes(hi.available, b2, sizeof b2);
    CHECK(lo.available >= 11 * GB && hi.available < (uint64_t)(11.5 * GB), "the 15:52 reading gives 11.0-11.5 GB available now (%s ... %s), not 7.8", b1, b2);
    CHECK(lo.available - before.available > (uint64_t)(3.2 * GB), "3.2 GB or more of cached files moved from used to available (%llu MB)", (lo.available - before.available) / MB);
    CHECK(hi.used > (uint64_t)(3.9 * GB) && lo.used < (uint64_t)(4.3 * GB) && lo.used == (pageable1552 - extLo + 78404 + 120579) * page,
          "used = app + wired + compressed, 3.9-4.3 GB (%llu ... %llu MB)", hi.used / MB, lo.used / MB);

    // Real readings, 12 Dec 19:33 (vm_stat + sysctl on the iPad): every counter, and the kernel's level beside them.
    // 16 GB iPad 15.6.1, something big mapped (free only 1770 pages): kern.memorystatus_level 68
    MSBDMemory r1 = MSBDMemoryFromCounts(m1, page, 393388, 392254, 311, 79427, 135873, 1770, 106142, 679811, 9199);
    MSBDMemory r1old = MSBDMemoryFromCounts(m1, page, 393388, 392254, 311, 79427, 135873, 1770, 0, 0, 0);
    CHECK(106142ull + 679811 == 393388ull + 392254 + 311, "anonymous + file-backed = active + inactive + speculative, to the page (16 GB iPad)");
    CHECK(r1.available == (1770ull + 679811 + 9199) * page, "16 GB 19:33: available = free + file-backed + purgeable (%llu MB)", r1.available / MB);
    unsigned pct1 = (unsigned)(r1.available * 100 / m1);
    CHECK(pct1 >= 68 && pct1 <= 69, "16 GB 19:33: ours %u %% beside the kernel's 68 %% (only purgeable / the secluded pool between)", pct1);
    CHECK(r1.available - r1old.available > (uint64_t)(4.4 * GB), "16 GB 19:33: the old rule read %llu MB, 4.4 GB or more too little", r1old.available / MB);
    CHECK(r1.used == (106142ull - 9199 + 79427 + 135873) * page && r1.used + r1.available <= m1 && r1.used + r1.available > m1 / 1000 * 997,
          "16 GB 19:33: used = app + wired + compressed, used + available within 0.3 %% of the memory (%llu + %llu MB)", r1.used / MB, r1.available / MB);
    // 4 GB iPad 17.5.1 (hw.memsize 254315 pages): kern.memorystatus_level 49
    const uint64_t i17 = 254315ull * page;
    MSBDMemory r2 = MSBDMemoryFromCounts(i17, page, 96636, 71624, 24459, 27422, 23285, 10707, 77858, 114861, 3264);
    CHECK(77858ull + 114861 == 96636ull + 71624 + 24459, "anonymous + file-backed = active + inactive + speculative, to the page (4 GB iPad)");
    CHECK((10707ull + 114861) * 100 / 254315 == 49, "4 GB 19:33: the kernel's level = free + file-backed, cut to a whole percent (49)");
    unsigned pct2 = (unsigned)(r2.available * 100 / i17);
    CHECK(pct2 >= 49 && pct2 <= 50, "4 GB 19:33: ours %u %% = the kernel's 49 %% + purgeable", pct2);
    CHECK(r2.available - (10707ull + 114861) * page == 3264ull * page, "4 GB 19:33: the gap to the kernel's figure is exactly the purgeable pages");

    // the 16 GB iPad from 31 Oct 2026 (15.6.1): its wired counter 81,130 pages over what the iPad has -- Available follows its own counters, not the
    // error, and Used stays within what is left beside it (the file-backed split was not read that day: 300000 of the 388871 pageable)
    MSBDMemory ok = MSBDMemoryFromCounts(m1, page, 89999, 215888, 82984, 177149 - 81130, 14290, 510810, 88871, 300000, 0);
    MSBDMemory bad = MSBDMemoryFromCounts(m1, page, 89999, 215888, 82984, 177149, 14290, 510810, 88871, 300000, 0);
    CHECK(bad.available == ok.available && bad.available == (510810ull + 300000) * page, "a wired counter over the memory leaves Available alone (%llu MB)", bad.available / MB);
    CHECK(bad.available / MB > 12000, "its Available reads its real free memory: over 12 GB (%llu MB)", bad.available / MB);
    CHECK(ok.used <= (88871ull + 177149 - 81130 + 14290) * page && (88871ull + 177149 - 81130 + 14290) * page - ok.used <= 5000 * page,
          "wired put right: used = app + wired + compressed (less 4926 pages the racing counters still had over the memory)");
    CHECK(bad.used == m1 - bad.available && bad.used < (88871ull + 177149 + 14290) * page, "a wired counter over the memory: used cut to what is left beside Available (%llu MB)", bad.used / MB);
    // the kernel's free_count holds the speculative pages: taken out once, so they are counted once (vm_stat: raw 159064 - 33731 speculative)
    CHECK(MSBDFreeWithoutSpeculative(159064, 33731) == 125333, "free without speculative = raw free - speculative");
    CHECK(MSBDFreeWithoutSpeculative(10, 30) == 0, "never below 0");
    MSBDMemory raw = MSBDMemoryFromCounts(m1, page, 89999, 215888, 82984, 177149, 14290, MSBDFreeWithoutSpeculative(510810 + 82984, 82984), 88871, 300000, 0);
    CHECK(raw.available == bad.available, "the raw counters give the same Available as vm_stat's (%llu MB)", raw.available / MB);
    // speculative lives inside file-backed: never added on its own
    MSBDMemory spec = MSBDMemoryFromCounts(m1, page, 89999, 215888 - 50000, 82984 + 50000, 96019, 14290, 510810, 88871, 300000, 0);
    CHECK(spec.available == ok.available, "more speculative, same file-backed: same Available");
    // more counted than there is (a counter racing the others): never over the total, never negative
    MSBDMemory over = MSBDMemoryFromCounts(1 * GB, page, 0, (900 * MB) / page, 0, 0, 0, (300 * MB) / page, 0, (900 * MB) / page, 0);
    CHECK(over.available == 1 * GB && over.used == 0 && over.cached <= over.available, "available capped at the total, used 0");
    MSBDMemory race = MSBDMemoryFromCounts(4 * GB, page, 100, 100, 0, 100, 100, 100, 10, 500, 40);   // (file-backed > pageable, purgeable > anonymous)
    CHECK(race.cached == 200 * page && race.app == 0 && race.available == 300 * page && race.used == 200 * page, "racing counters cut: cached <= pageable, app >= 0 (%llu %llu %llu)", race.cached / page, race.app / page, race.used / page);
    // no anonymous / file-backed split read (never seen on 15-18): the rule up to 1.8.9.10, free + inactive + speculative
    MSBDMemory nosplit = MSBDMemoryFromCounts(4 * GB, page, (1100 * MB) / page, (1100 * MB) / page, (100 * MB) / page, (900 * MB) / page, (200 * MB) / page, (600 * MB) / page, 0, 0, 0);
    CHECK(nosplit.available == 1800 * MB, "no split: free + inactive + speculative (%llu MB)", nosplit.available / MB);
    // CPU: 8 cores' ticks
    MSBDCPUTicks a = { 1000, 500, 0, 8500, 8 }, b = { 1100, 550, 0, 9350, 8 };
    double u = -1, s = -1, l = MSBDCPULoadBetween(a, b, &u, &s);
    CHECK(l > 0.149 && l < 0.151, "load 150 busy of 1000 = 15%% (%.3f)", l);
    CHECK(u > 0.099 && u < 0.101 && s > 0.049 && s < 0.051, "user 10%%, system 5%% (%.3f %.3f)", u, s);
    CHECK(MSBDCPULoadBetween(b, a, NULL, NULL) < 0.0, "a counter that went back: no value");
    CHECK(MSBDCPULoadBetween(a, a, NULL, NULL) < 0.0, "no time between the samples: no value");
    MSBDCPUTicks c = { 1000, 500, 0, 8500, 8 }, d = { 2000, 1500, 0, 8500, 8 };
    CHECK(MSBDCPULoadBetween(c, d, NULL, NULL) == 1.0, "all busy = 100%%");
    // formatting
    char buf[32];
    MSBDFormatBytes(820 * MB, buf, sizeof buf); CHECK(!strcmp(buf, "820 MB"), "820 MB -> %s", buf);
    MSBDFormatBytes((uint64_t)(1.9 * GB), buf, sizeof buf); CHECK(!strcmp(buf, "1.9 GB"), "1.9 GB -> %s", buf);
    MSBDFormatBytes(16 * GB, buf, sizeof buf); CHECK(!strcmp(buf, "16.0 GB"), "16 GB -> %s", buf);   // (1.7.0: one decimal at every size)
    MSBDFormatBytes((uint64_t)(11.6 * GB), buf, sizeof buf); CHECK(!strcmp(buf, "11.6 GB"), "11.6 GB -> %s (as the tile drawn over Memory Magic's)", buf);
    MSBDFormatBytes(11878 * MB, buf, sizeof buf); CHECK(!strcmp(buf, "11.6 GB"), "11878 MB -> %s (= the old tile's %.1f of MB / 1024)", buf, 11878.0 / 1024.0);
    MSBDFormatBytes(10240 * MB, buf, sizeof buf); CHECK(!strcmp(buf, "10.0 GB"), "10 GB -> %s (no jump at 10 GB)", buf);
    MSBDFormatBytes(150 * GB, buf, sizeof buf); CHECK(!strcmp(buf, "150.0 GB"), "150 GB -> %s", buf);
    MSBDFormatBytes(999 * MB, buf, sizeof buf); CHECK(!strcmp(buf, "999 MB"), "999 MB -> %s", buf);
    MSBDFormatBytes(1000 * MB, buf, sizeof buf); CHECK(!strcmp(buf, "1.0 GB"), "1000 MB -> %s", buf);
    // live on this Mac
    MSBDMemory live;
    CHECK(MSBDMemoryNow(&live), "memory read on this Mac");
    CHECK(live.total > 1 * GB && live.used > 0 && live.available > 0 && live.used + live.available <= live.total && live.used + live.available > live.total / 100 * 95,
          "live memory adds up (total %llu MB, used %llu, available %llu, cached %llu, app %llu)", live.total / MB, live.used / MB, live.available / MB, live.cached / MB, live.app / MB);
    CHECK(live.cached > 0 && live.app > 0 && live.cached <= live.available && live.app <= live.used, "live: cached files within available, app within used");
    MSBDCPUTicks t1, t2;
    CHECK(MSBDCPUTicksNow(&t1) && t1.cores > 0, "CPU ticks read on this Mac (%u cores)", t1.cores);
    usleep(300000);
    CHECK(MSBDCPUTicksNow(&t2), "CPU ticks again");
    double ll = MSBDCPULoadBetween(t1, t2, NULL, NULL);
    CHECK(ll >= 0.0 && ll <= 1.0, "live load within 0...1 (%.3f)", ll);
    printf("test-systemstats: %d passed, %d failed\n", passes, fails);
    return fails ? 1 : 0;
}
