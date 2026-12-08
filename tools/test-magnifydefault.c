// Mac test of Magnify Icons' default (1.8.9.6: off for new installs, an update keeps what it had): common/MagnifyIconsDefault.h (what
// the Dock reads), common/DefaultsRule.h and the root helper's OldDefaults list (macsettings/sshtoggled/main.m, extracted into ENTRIES_H by
// test-magnifydefault.sh) played through the postinst's defaults step for a new install and every kind of update, then the Dock's reading.
#include <stdio.h>
#include <string.h>
#include "../common/MagnifyIconsDefault.h"
#include "../common/DefaultsRule.h"
#include "../common/DisplayRows.h"
#include ENTRIES_H   // kHelperEntries[] { domain, key, value, version } and HELPER_DEFAULTSVERSION, from the helper's source
static int fails = 0, passes = 0;
#define CHECK(c, ...) do { if (c) passes++; else { fails++; printf("FAIL %s:%d ", __FILE__, __LINE__); printf(__VA_ARGS__); printf("\n"); } } while (0)
#define NENT (sizeof kHelperEntries / sizeof kHelperEntries[0])
#define DOM "com.besiktasliseba.dockmagnification"
typedef struct { char dom[64], key[64]; int value; } Pref;
typedef struct { Pref p[64]; int n; long done; } Device;   // its stored settings and the defaults version it settled
static Pref *Find(Device *d, const char *dom, const char *key) {
    for (int i = 0; i < d->n; i++) if (!strcmp(d->p[i].dom, dom) && !strcmp(d->p[i].key, key)) return &d->p[i];
    return NULL;
}
static void Set(Device *d, const char *dom, const char *key, int v) {
    Pref *p = Find(d, dom, key);
    if (!p) { p = &d->p[d->n++]; snprintf(p->dom, sizeof p->dom, "%s", dom); snprintf(p->key, sizeof p->key, "%s", key); }
    p->value = v;
}
// The postinst's FreezeOldDefaults (main.m): settled already -> nothing; else each old default the rule names, only where nothing is stored
// (WriteMobilePrefsKey onlyIfAbsent YES), then defaultsVersion settled.
static void Install(Device *d, int decisionFresh) {
    if (d->done >= HELPER_DEFAULTSVERSION) return;
    int fresh = MSBDDefaultsFirstInstall(decisionFresh, d->done);
    for (unsigned i = 0; i < NENT; i++)
        if (MSBDDefaultsFreezes(kHelperEntries[i].version, d->done, fresh) && !Find(d, kHelperEntries[i].dom, kHelperEntries[i].key))
            Set(d, kHelperEntries[i].dom, kHelperEntries[i].key, kHelperEntries[i].value);
    d->done = HELPER_DEFAULTSVERSION;
}
static int MagnifyOn(Device *d) { Pref *p = Find(d, DOM, "enabled"); return MSBDMagnifyIconsOn(p != NULL, p ? p->value : 0); }   // (Dock.x DMLoadPrefs)
static Device Fresh(long done) { Device d; memset(&d, 0, sizeof d); d.done = done; return d; }
int main(void) {
    Device d;
    CHECK(MSBD_MAGNIFY_ICONS_DEFAULT == 0, "Magnify Icons is off when never set (new installs)");
    CHECK(!MSBDMagnifyIconsOn(0, 1) && MSBDMagnifyIconsOn(1, 1) && !MSBDMagnifyIconsOn(1, 0), "the Dock's reading: a stored value wins, else the default");
    CHECK(HELPER_DEFAULTSVERSION >= 6, "the helper settles defaults version 6 or later (%d)", HELPER_DEFAULTSVERSION);

    d = Fresh(0); Install(&d, 1);
    CHECK(!MagnifyOn(&d) && !Find(&d, DOM, "enabled"), "a new install: Magnify Icons off, nothing written for it");
    d = Fresh(5); Install(&d, 0);
    CHECK(MagnifyOn(&d) && Find(&d, DOM, "enabled") && Find(&d, DOM, "enabled")->value == 1, "an update from 1.8.9.5 (v5), never touched: on as before (written in)");
    d = Fresh(5); Set(&d, DOM, "enabled", 0); Install(&d, 0);
    CHECK(!MagnifyOn(&d), "an update from 1.8.9.5 with Magnify Icons switched off: stays off");
    d = Fresh(5); Set(&d, DOM, "enabled", 1); Install(&d, 0);
    CHECK(MagnifyOn(&d), "an update from 1.8.9.5 with Magnify Icons switched on: stays on");
    d = Fresh(5); Install(&d, 1);
    CHECK(MagnifyOn(&d), "a reinstall after removing 1.8.9.5 (v5 kept, dpkg names no old version): an update, on as before");
    d = Fresh(4); Install(&d, 0);
    CHECK(MagnifyOn(&d) && Find(&d, "com.besiktasliseba.customshortcuts", "enabled"), "an update from 1.8.6 (v4): on, and the v5 entries too");
    d = Fresh(0); Install(&d, 0);
    CHECK(MagnifyOn(&d), "an update from the old separate packages (nothing settled, a freeze reason): on as before");
    d = Fresh(0); Install(&d, 1); Install(&d, 0);
    CHECK(!MagnifyOn(&d), "a new install of 1.8.9.6, then a later update: stays off (v6 settled, nothing written)");
    d = Fresh(6); Install(&d, 1);
    CHECK(!MagnifyOn(&d), "a device that settled v6, reinstalled after a purge: the new default (off)");
    d = Fresh(0); Install(&d, 1); Set(&d, DOM, "enabled", 1); Install(&d, 0);
    CHECK(MagnifyOn(&d), "a new install switched on by its user, then updated: stays on");
    int seen = 0;
    for (unsigned i = 0; i < NENT; i++) if (!strcmp(kHelperEntries[i].dom, DOM) && !strcmp(kHelperEntries[i].key, "enabled")) {
        seen++;
        CHECK(kHelperEntries[i].value == 1 && kHelperEntries[i].version == 6, "the helper's entry: enabled = YES, version 6 (%d, %ld)", kHelperEntries[i].value, kHelperEntries[i].version);
    }
    CHECK(seen == 1, "exactly one OldDefaults entry for Magnify Icons (%d)", seen);
    const MSBDDispRow *mag = NULL, *amt = NULL;
    for (int i = 0; i < MSBD_DISP_ROW_COUNT; i++) {
        if (!strcmp(kMSBDDispRows[i].rowId, "MAGNIFICATION")) mag = &kMSBDDispRows[i];
        if (!strcmp(kMSBDDispRows[i].rowId, "MAGNIFICATION_AMOUNT")) amt = &kMSBDDispRows[i];
    }
    CHECK(mag && mag->ipadDefault == MSBD_MAGNIFY_ICONS_DEFAULT, "a display's page shows the iPad's never-set Magnify Icons as off too");
    CHECK(amt && amt->ipadDefault == 1.22, "the amount stays 1.22");
    printf("test-magnifydefault: %d pass, %d fail\n", passes, fails);
    return fails ? 1 : 0;
}
