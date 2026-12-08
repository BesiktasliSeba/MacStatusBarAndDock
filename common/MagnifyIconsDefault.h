// MagnifyIconsDefault.h -- Settings > Dock > Magnify Icons when it was never set (1.8.9.6: off by default for new
// installs). Off for a new install. An update keeps what it had: the postinst's defaults step (macsettings/sshtoggled/main.m FreezeOldDefaults,
// OldDefaults entry v6) writes enabled = YES, the old default an updater was seeing, where nothing is stored, so this default only decides on a
// device that starts with 1.8.9.6 or later. The amount (magnification, 1.22) is unchanged. Plain C: read by dock/Dock.x (DMLoadPrefs, gEnabled)
// and common/DisplayRows.h (the iPad's value on a display's page: the same 0, kept self-contained there; the test checks they agree); Mac test
// tools/test-magnifydefault.sh (a new install and every kind of update).
#pragma once
#define MSBD_MAGNIFY_ICONS_DEFAULT 0
// haveStored: a boolean is stored under "enabled" in com.besiktasliseba.dockmagnification (anything else reads as never set); stored: its value.
static inline int MSBDMagnifyIconsOn(int haveStored, int stored) { return haveStored ? (stored != 0) : MSBD_MAGNIFY_ICONS_DEFAULT; }
