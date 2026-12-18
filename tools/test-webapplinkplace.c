// test-webapplinkplace.c -- 291f (1.9.0 Web Apps): the rule of a Web Apps link's place (common/WebAppLinkPlace.h), run on the Mac. A place
// waits until a page shows it; once shown, for kMSBDWebAppLinkAgain s, it is kept (the main list's row request does not pop back to the list)
// and only a NEW page shows it again (291g: or the page Settings itself went back to for the same link); after that, nothing. Built by tools/test-webapplinkplace.sh (also on made-to-fail copies of the header).
#include <stdio.h>
#ifndef LP_HEADER
#define LP_HEADER "../common/WebAppLinkPlace.h"
#endif
#include LP_HEADER

static int fails = 0, checks = 0;
static void check(int ok, const char *what) { checks++; if (!ok) { fails++; printf("FAIL  %s\n", what); } }

int main(void) {
    double t = 1000.0;
    // no place: nothing for anyone; the row request goes back to the page (a tap's result)
    check(MSBDWebAppLinkState(0, 0, 0, t) == MSBDWebAppLinkNone, "no place: none");
    check(MSBDWebAppLinkState(0, 1, t, t) == MSBDWebAppLinkNone, "no place (shown before): none");
    check(!MSBDWebAppLinkTakes(MSBDWebAppLinkNone, 0), "no place: no page shows anything");
    check(MSBDWebAppRowAct(MSBDWebAppLinkNone) == MSBDWebAppRowBackToPage, "no place: the row request goes back to the page");
    // a place not shown yet: it waits (with no time limit) and any page shows it; the row request has it shown
    check(MSBDWebAppLinkState(1, 0, 0, t) == MSBDWebAppLinkWaits && MSBDWebAppLinkState(1, 0, 0, t + 3600.0) == MSBDWebAppLinkWaits, "a place not shown: waits, an hour later too");
    check(MSBDWebAppLinkTakes(MSBDWebAppLinkWaits, 0) && MSBDWebAppLinkTakes(MSBDWebAppLinkWaits, 1), "a waiting place: any page shows it");
    check(MSBDWebAppRowAct(MSBDWebAppLinkWaits) == MSBDWebAppRowTakePlace, "a waiting place: the row request has the page show it");
    // shown: kept for kMSBDWebAppLinkAgain s (the row request leaves the page as it is), a new page shows it again, never the one that showed it
    check(MSBDWebAppLinkState(1, 1, t, t) == MSBDWebAppLinkShown && MSBDWebAppLinkState(1, 1, t, t + 0.8) == MSBDWebAppLinkShown
          && MSBDWebAppLinkState(1, 1, t, t + 4.0) == MSBDWebAppLinkShown && MSBDWebAppLinkState(1, 1, t, t + 9.9) == MSBDWebAppLinkShown, "shown: kept 0.8 s (the re-check) and 4 s (the second link) later");
    check(MSBDWebAppRowAct(MSBDWebAppLinkShown) == MSBDWebAppRowKeep, "shown: the row request keeps what the page shows");
    check(MSBDWebAppLinkTakes(MSBDWebAppLinkShown, 0), "shown: a new page for the same link shows it again");
    check(!MSBDWebAppLinkTakes(MSBDWebAppLinkShown, 1), "shown: the page that showed it never again (its Back stays back)");
    // after kMSBDWebAppLinkAgain s: done
    check(MSBDWebAppLinkState(1, 1, t, t + kMSBDWebAppLinkAgain) == MSBDWebAppLinkNone && MSBDWebAppLinkState(1, 1, t, t + 600.0) == MSBDWebAppLinkNone, "10 s after it was shown: none");
    check(MSBDWebAppLinkState(1, 1, t, t - 5.0) == MSBDWebAppLinkNone, "a clock that went back: none");
    check(kMSBDWebAppLinkAgain >= 5.0 && kMSBDWebAppLinkAgain <= 15.0, "the time it is kept: 5-15 s (SpringBoard's second link came 4 s later)");
    // 291g (S7): the same link at Settings' URL handler, then the page back on screen -- Settings' own step (the place stays), not the person's Back
    double shown = t, again = t + 3.5;
    check(MSBDWebAppLinkSettingsBack(MSBDWebAppLinkShown, shown, again, again + 0.03), "the same link, the page back 30 ms later: Settings' step (17.5.1's S7: 26-31 ms)");
    check(MSBDWebAppLinkSettingsBack(MSBDWebAppLinkShown, shown, again, again + 1.9), "the same link, the page back 1.9 s later: Settings' step");
    check(!MSBDWebAppLinkSettingsBack(MSBDWebAppLinkShown, shown, again, again + kMSBDWebAppLinkCameBack), "the page back 2 s after the link or later: the person's Back");
    check(!MSBDWebAppLinkSettingsBack(MSBDWebAppLinkShown, shown, 0, t + 5.0), "no link came again: the person's Back");
    check(!MSBDWebAppLinkSettingsBack(MSBDWebAppLinkShown, shown, t - 1.0, t + 0.5), "the link came before the place was shown (its first time): the person's Back");
    check(!MSBDWebAppLinkSettingsBack(MSBDWebAppLinkNone, shown, again, again + 0.03) && !MSBDWebAppLinkSettingsBack(MSBDWebAppLinkWaits, shown, again, again + 0.03),
          "no place shown (none, or waiting): never Settings' step");
    check(!MSBDWebAppLinkSettingsBack(MSBDWebAppLinkShown, shown, again, again - 0.5), "a clock that went back: the person's Back");
    check(kMSBDWebAppLinkCameBack >= 0.5 && kMSBDWebAppLinkCameBack <= 3.0, "Settings' step: 0.5-3 s (it came back within 31 ms; the person's Back is not taken for it)");
    // with the page then counted as not having shown it, the rule has it show the place again
    check(MSBDWebAppLinkTakes(MSBDWebAppLinkShown, 0), "Settings' step: the page shows the place again");
    // 291h (ADD 1): the same link reaching the page that showed the place (Settings handing it the rest, the row request finding it shown):
    // shown again only when what it showed is gone (Settings took the sheet down for the link's next copy); never while it is up (no second
    // sheet), never by a page that did not show it (the rule above decides there), never once the place is done
    check(MSBDWebAppLinkShowAgain(MSBDWebAppLinkShown, 1, 0), "the link again, the sheet taken down: shown again");
    check(MSBDWebAppLinkShowAgain(MSBDWebAppLinkWaits, 1, 0), "the link again, an older showing of a waiting place gone: shown again");
    check(!MSBDWebAppLinkShowAgain(MSBDWebAppLinkShown, 1, 1), "the link again, the sheet still up: not shown twice");
    check(!MSBDWebAppLinkShowAgain(MSBDWebAppLinkShown, 0, 0) && !MSBDWebAppLinkShowAgain(MSBDWebAppLinkShown, 0, 1), "a page that did not show it: not this rule's call");
    check(!MSBDWebAppLinkShowAgain(MSBDWebAppLinkNone, 1, 0), "the place done (Add, Cancel, Back, 10 s): nothing again");
    // 315 (310 F1.1.3): the same link as the last one, again: SpringBoard's own second copy of that pick (it sends a Settings link at most twice,
    // the second once Settings is in front, at most ~4.5 s after the first: statusbar/MSBDCoreInit.x DMOpenSettingsLinkAs) or a new pick of the
    // same item. While its place is kept: the copy, for kMSBDWebAppLinkAgain s, as before. Once the person ended it (Cancel, Add, Back): a copy
    // only if the second has not come yet and it is within kMSBDWebAppLinkSecondCopy s of the first -- else a new pick (it was dropped up to 10 s:
    // the sheet's Cancel, then Add to Dock... again, showed the list only)
    check(MSBDWebAppLinkIsCopy(1, 1, 0.2) && MSBDWebAppLinkIsCopy(1, 2, 4.5) && MSBDWebAppLinkIsCopy(1, 5, 9.9), "the place kept: the same link within 10 s is a copy, as before");
    check(!MSBDWebAppLinkIsCopy(1, 1, 10.0) && !MSBDWebAppLinkIsCopy(0, 1, 10.0) && !MSBDWebAppLinkIsCopy(1, 1, -1.0), "10 s or more (or a clock that went back): a new pick");
    check(MSBDWebAppLinkIsCopy(0, 1, 3.0) && MSBDWebAppLinkIsCopy(0, 1, 5.9), "the place ended, the second copy not come yet, within 6 s: the copy (the sheet stays down after Cancel)");
    check(!MSBDWebAppLinkIsCopy(0, 1, 6.0) && !MSBDWebAppLinkIsCopy(0, 1, 7.0), "the place ended, 6 s or more after the first: a new pick (no copy comes that late)");
    check(!MSBDWebAppLinkIsCopy(0, 2, 3.0) && !MSBDWebAppLinkIsCopy(0, 3, 1.0), "the place ended, both copies come: any later one is a new pick");
    check(kMSBDWebAppLinkSecondCopy >= 5.0 && kMSBDWebAppLinkSecondCopy < kMSBDWebAppLinkAgain, "the second copy's time: at least the sender's 4.5 s, less than 10 s");
    printf("test-webapplinkplace (rule): %d checks, %d fail\n", checks, fails);
    return fails ? 1 : 0;
}
