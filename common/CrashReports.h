// CrashReports.h -- did a process really crash in a stretch of time? (1.9.5) A mark that is still there at a start only says that the last run ended
// while something was going on. A respring, a kill, the end for memory and the user's own quit leave it too, and none of them is a crash: a guard
// that switches something off after such an end alone does it for no reason (GitHub #30). A crash leaves a report, named after the process and the time
// of the crash. Plain C: SpringBoard (RestoreGuard.h) and Settings (IndexGuard.h) ask it, the Mac tests too.
// ReportCrash writes the report a moment after the crash, sometimes after the next start: whoever asks waits until it can be there.
#ifndef MSBD_CRASH_REPORTS_H
#define MSBD_CRASH_REPORTS_H
#include <dirent.h>
#include <math.h>
#include <stdio.h>
#include <string.h>
#include <sys/stat.h>
#include <time.h>

// When the crash of a report was (seconds since 1970; `date`: its name after "<proc>-", `mtime`: when it was written, 0: not known). The time in the
// name is the crash itself, but it is the clock on the wall, without a time zone: after a flight to the west an old crash read that way lay hours later
// than it was, after a start it had nothing to do with, and counted as a fresh one there. No report is written before its crash, so the crash was never
// later than that. (A clock that ran ahead puts the file's time ahead too: CrashGuard.h MSBDGuardFrom.) A name without a time: when it was written.
static inline long MSBDCrashReportTime(const char *date, long mtime) {
    struct tm tm;
    memset(&tm, 0, sizeof(tm));
    if (sscanf(date, "%4d-%2d-%2d-%2d%2d%2d", &tm.tm_year, &tm.tm_mon, &tm.tm_mday, &tm.tm_hour, &tm.tm_min, &tm.tm_sec) != 6) return mtime;
    tm.tm_year -= 1900; tm.tm_mon -= 1; tm.tm_isdst = -1;
    long t = (long)mktime(&tm);
    return mtime > 0 && t > mtime ? mtime : t;
}
// The crash reports of `proc` in `dir` (<proc>-<date>.ips; never <proc>.cpu_resource-... and the like) for crashes from `from` to `to` (seconds since
// 1970, whole seconds as in the name; the time as above), whoever is blamed in them.
static inline int MSBDCrashReportsBetween(const char *dir, const char *proc, double from, double to) {
    if (!dir || !proc || !*proc || !isfinite(from) || !isfinite(to)) return 0;
    DIR *d = opendir(dir);
    if (!d) return 0;
    size_t n = strlen(proc);
    int found = 0;
    struct dirent *e;
    while ((e = readdir(d))) {
        if (strncmp(e->d_name, proc, n) != 0 || e->d_name[n] != '-' || !strstr(e->d_name + n, ".ips")) continue;
        char p[1024]; struct stat st;
        snprintf(p, sizeof(p), "%s/%s", dir, e->d_name);
        double at = (double)MSBDCrashReportTime(e->d_name + n + 1, stat(p, &st) == 0 ? (long)st.st_mtime : 0);
        if (at > 0 && at >= floor(from) && at <= to) found++;
    }
    closedir(d);
    return found;
}

#endif
