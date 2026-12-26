// KeysLetGo.h -- the words that keep Command-Q, the custom shortcuts and the key tweaks' keys from the apps are taken back. A word lives as long as any program looks
// at it, a respring too: once MacStatusBarCore no longer runs in SpringBoard (switched off, the crash guard's stop, an untested iPadOS, the stock status bar)
// the apps that ran on went on keeping those keys for nobody (694; the other ways out: 682). Plain C: SpringBoard's loader, the root helper, MacStatusBarCore.
#pragma once
#include <notify.h>
#ifndef MSBD_KEYS_WORDS   // (kMSBDQuitYoursState, kMSBDCSWantedState, kMSBDKCYoursState; others in the Mac test)
#define MSBD_KEYS_WORDS { "com.besiktasliseba.macstatusbar.cmdquit.yours", "com.besiktasliseba.customshortcuts.wanted", "com.besiktasliseba.keyboard.yours" }
#endif
static inline void MSBDKeysLetGo(void) {
    const char *words[] = MSBD_KEYS_WORDS;
    for (unsigned i = 0; i < sizeof words / sizeof *words; i++) {
        int t = 0; uint64_t st = 0;
        if (notify_register_check(words[i], &t) != NOTIFY_STATUS_OK) continue;
        if (notify_get_state(t, &st) == NOTIFY_STATUS_OK && st) { notify_set_state(t, 0); notify_post(words[i]); }
        notify_cancel(t);
    }
}
