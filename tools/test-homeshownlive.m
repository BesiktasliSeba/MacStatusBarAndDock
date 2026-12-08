// test-homeshownlive.m: Home Minimizes Windows follows a trackpad or mouse live in Settings (1.8.9.6 H68), on this Mac's own notifyd. The writer does
// what SpringBoard's MacPointer bridge does (MSBDInputRouter.x DMPointerDeviceApply: the word set, then the note posted); the reader is the Windows
// page's (MSBWindowsListController: the note watched on the main queue while visible, cancelled when disappearing, the word read with InputDevices.h's
// MSBDPointerAttached, the rows from statusbar/HomeAway.h DMHomeAwayRowFor + DMHomeAdaptRowFor). Also verifies that after notify_cancel (page hidden)
// further pointer changes do not fire the page's callback.
#import <Foundation/Foundation.h>
#include <notify.h>
#import "InputDevices.h"
#include "../statusbar/HomeAway.h"

int main(void) {
    @autoreleasepool {
        __block int fails = 0, seen = 0, step = 0;
        int wtoken = 0, rtoken = 0;
        uint64_t before = 0;
        if (notify_register_check("com.besiktasliseba.macpointer.device", &wtoken) != NOTIFY_STATUS_OK) { printf("FAIL  the word could not be opened\n"); return 1; }
        notify_get_state(wtoken, &before);
        int seq[] = {1, 0, 1, 0};
        static int got[4] = {-1, -1, -1, -1};
        if (notify_register_dispatch(MSBD_POINTER_CHANGED, &rtoken, dispatch_get_main_queue(), ^(int t) {
                (void)t;
                DMHomeAwayRow r = DMHomeAwayRowFor(1, 1, MSBDPointerAttached(), 1);
                DMHomeAdaptRow a = DMHomeAdaptRowFor(1, 1, MSBDPointerAttached(), 1);
                if (seen < 4) got[seen] = r.shown + 2 * r.enabled + 4 * a.enabled;
                seen++;
            }) != NOTIFY_STATUS_OK) { printf("FAIL  the note could not be watched\n"); return 1; }
        for (step = 0; step < 4; step++) {
            int had = seen;
            notify_set_state(wtoken, (uint64_t)seq[step]);
            notify_post("com.besiktasliseba.macpointer.device.changed");
            NSDate *end = [NSDate dateWithTimeIntervalSinceNow:3.0];
            while (seen == had && [end timeIntervalSinceNow] > 0) [[NSRunLoop mainRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.02]];
            int want = seq[step] ? 4 : 7;   // connected: HM(0,0) + Adapt enabled(4) = 4; gone: HM(1,1)=3 + Adapt enabled(4) = 7
            int ok = seen > had && got[step] == want;
            printf("%s  live: a trackpad or mouse %s -> HM %s, Adapt tappable (handler ran %s)\n", ok ? "PASS" : "FAIL", seq[step] ? "connected" : "disconnected",
                   got[step] == 4 ? "OFF, greyed" : got[step] == 7 ? "ON, tappable" : "something else", seen > had ? "at the note" : "NOT");
            if (!ok) fails++;
        }
        // Page disappears: observer cancelled and token zeroed; a subsequent post must not wake the handler.
        notify_cancel(rtoken);
        rtoken = 0;
        int afterCancel = seen;
        notify_set_state(wtoken, 1);
        notify_post("com.besiktasliseba.macpointer.device.changed");
        [[NSRunLoop mainRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.12]];
        int quietOk = (seen == afterCancel);
        printf("%s  live: after page disappears (notify_cancel), pointer note causes 0 handler wakeups\n", quietOk ? "PASS" : "FAIL");
        if (!quietOk) fails++;

        notify_set_state(wtoken, before);
        notify_cancel(wtoken);
        printf("test-homeshownlive: %s\n", fails ? "FAILED" : "all pass");
        return fails ? 1 : 0;
    }
}
