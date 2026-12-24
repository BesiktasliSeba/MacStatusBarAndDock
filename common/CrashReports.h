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

// The crash reports of `proc` in `dir` (<proc>-<date>.ips; never <proc>.cpu_resource-... and the like) for crashes from `from` to `to` (seconds since
// 1970, whole seconds as in the name), whoever is blamed in them. The time in the name is the crash itself; a name without one: when it was written.
static inline int MSBDCrashReportsBetween(const char *dir, const char *proc, double from, double to) {
    if (!dir || !proc || !*proc || !isfinite(from) || !isfinite(to)) return 0;
    DIR *d = opendir(dir);
    if (!d) return 0;
    size_t n = strlen(proc);
    int found = 0;
    struct dirent *e;
    while ((e = readdir(d))) {
        if (strncmp(e->d_name, proc, n) != 0 || e->d_name[n] != '-' || !strstr(e->d_name + n, ".ips")) continue;
        struct tm tm;
        memset(&tm, 0, sizeof(tm));
        double at = 0;
        if (sscanf(e->d_name + n + 1, "%4d-%2d-%2d-%2d%2d%2d", &tm.tm_year, &tm.tm_mon, &tm.tm_mday, &tm.tm_hour, &tm.tm_min, &tm.tm_sec) == 6) {
            tm.tm_year -= 1900; tm.tm_mon -= 1; tm.tm_isdst = -1;
            at = (double)mktime(&tm);
        } else {
            char p[1024]; struct stat st;
            snprintf(p, sizeof(p), "%s/%s", dir, e->d_name);
            if (stat(p, &st) != 0) continue;
            at = (double)st.st_mtime;
        }
        if (at >= floor(from) && at <= to) found++;
    }
    closedir(d);
    return found;
}

#endif
