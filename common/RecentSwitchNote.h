// RecentSwitchNote.h -- shared atomic Crash Guard RecentlyOn writer (1.8.9.6).
// Shared by Settings pages (common/LineSwitch.h MSBDNoteSwitch) and menu-bar switch toggles (common/LockFirstPageRule.h).
// Pure C11: no Objective-C, no UIKit.
#ifndef MSBD_RECENT_SWITCH_NOTE_H
#define MSBD_RECENT_SWITCH_NOTE_H

#include <stdio.h>
#include <string.h>
#include <unistd.h>

static inline int MSBDRecentSwitchNoteWrite(const char *path, long now, const char *domain, const char *key, const char *title, int on, int pid) {
    if (!path || !*path || !domain || !*domain || !key || !*key) return 0;
    for (const char *kc = key; *kc; kc++) {
        if (*kc == ' ' || *kc == '\t' || *kc == '\n' || *kc == '\r') return 0;
    }
    char keep[64][512];
    int kept = 0;
    FILE *f = fopen(path, "r");
    if (f) {
        char line[512], d[128], k[128];
        long t = 0;
        while (fgets(line, sizeof line, f)) {
            if (!strchr(line, '\n') || sscanf(line, "%ld %127s %127s", &t, d, k) < 3) continue;
            if (now - t >= 600 || (strcmp(d, domain) == 0 && strcmp(k, key) == 0)) continue;
            if (kept < 63) memcpy(keep[kept++], line, sizeof line);
        }
        fclose(f);
    }
    if (on) {
        const char *src = title ? title : "";
        char clean[81];
        size_t len = 0;
        for (const char *c = src; *c && len < 80; c++) clean[len++] = (*c == '\n' || *c == '\r' || *c == '\t') ? ' ' : *c;
        while (len > 0 && ((unsigned char)src[len] & 0xC0) == 0x80) len--;
        clean[len] = '\0';
        snprintf(keep[kept++], sizeof keep[0], "%ld %s %s%s%s\n", now, domain, key, len ? " " : "", clean);
    }
    if (!kept) { unlink(path); return 1; }
    char tmp[600];
    snprintf(tmp, sizeof tmp, "%s.%d.tmp", path, pid);
    f = fopen(tmp, "w");
    if (!f) return 0;
    for (int i = 0; i < kept; i++) fputs(keep[i], f);
    if (fclose(f) != 0) { unlink(tmp); return 0; }
    if (rename(tmp, path) != 0) { unlink(tmp); return 0; }
    return 1;
}

#endif
