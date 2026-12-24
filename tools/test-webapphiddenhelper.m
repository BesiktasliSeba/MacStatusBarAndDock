// test-webapphiddenhelper.m -- Mac test of common/WebAppHiddenHelperRule.h (497): when a hidden web app's graphics helper may be ended and
// when never, what the web app says about it, and when its still picture goes.
#import <Foundation/Foundation.h>
#ifdef WH_HEADER
#import WH_HEADER
#else
#import "../common/WebAppHiddenHelperRule.h"
#endif
static int gPass = 0, gFail = 0;
static void ok(const char *what, BOOL cond) { if (cond) gPass++; else { gFail++; fprintf(stderr, "FAIL  %s\n", what); } }

static MSBDWAHelperVerdict V(MSBDWebAppHelperFacts f, double now, double *due, const char **why) { return MSBDWebAppHelperVerdictFor(&f, now, due, why); }

int main(void) {
    @autoreleasepool {
        double t0 = 1798000000.0;   // (the helper started; the window hid 100 s later)
        double hid = t0 + 100, due = 0; const char *why = "";
        uint8_t still = kMSBDWAHelperValid | kMSBDWAHelperStill;
        uint64_t raw = MSBDWebAppHelperStateRaw(still, 4321, t0);
        MSBDWebAppHelperState s = MSBDWebAppHelperStateFrom(raw);
        ok("the state carries its flags, the helper's pid and its start", s.flags == still && s.pid == 4321 && s.startedAt == (uint32_t)t0);
        ok("no state from a pid or a time that is none", MSBDWebAppHelperStateRaw(still, 0, t0) == 0 && MSBDWebAppHelperStateRaw(still, -5, t0) == 0
           && MSBDWebAppHelperStateRaw(still, 1 << 24, t0) == 0 && MSBDWebAppHelperStateRaw(still, 4321, 0) == 0 && MSBDWebAppHelperStateRaw(still, 4321, NAN) == 0);
        // hidden, suspended, an old helper, a still picture: the one case
        MSBDWebAppHelperFacts good = { raw, YES, hid, NO, NO, 0, NO, YES, 0, YES, NO, 0, kMSBDWALockNo };   // (memory is short: the short wait; the usual minute has its own checks below)
        ok("hidden and suspended with a still picture and an old helper: ended", V(good, hid + 20, &due, &why) == MSBDWAHelperEndNow);
        ok("its reason names what made it safe", strstr(why, "still picture") != NULL);
        // never
        MSBDWebAppHelperFacts f = good; f.protectedApp = YES;
        ok("a locked or protected app: never, whatever it says", V(f, hid + 999, NULL, &why) == MSBDWAHelperKeep && strstr(why, "protected"));
        f = good; f.helperRaw = 0;
        ok("a web app that says nothing about its helper: never", V(f, hid + 999, NULL, NULL) == MSBDWAHelperKeep);
        f = good; f.helperRaw = MSBDWebAppHelperStateRaw(kMSBDWAHelperStill, 4321, t0);
        ok("a state without the valid flag: never", V(f, hid + 999, NULL, NULL) == MSBDWAHelperKeep);
        f = good; f.helperRaw = MSBDWebAppHelperStateRaw(kMSBDWAHelperValid, 4321, t0);
        ok("no still picture in place: never (the way back would show a blank)", V(f, hid + 999, NULL, &why) == MSBDWAHelperKeep && strstr(why, "blank"));
        f = good; f.onScreen = YES;
        ok("on screen: never", V(f, hid + 999, NULL, NULL) == MSBDWAHelperKeep);
        f = good; f.appHidden = NO;
        ok("the web app does not say hidden: never", V(f, hid + 999, NULL, NULL) == MSBDWAHelperKeep);
        f = good; f.hiddenSince = 0;
        ok("hidden without a time: never", V(f, hid + 999, NULL, NULL) == MSBDWAHelperKeep);
        struct { uint8_t flag; const char *word; } busy[] = { { kMSBDWAHelper3D, "3D" }, { kMSBDWAHelperVideo, "video" }, { kMSBDWAHelperCapture, "call" }, { kMSBDWAHelperUpload, "file chooser" } };
        for (int i = 0; i < 4; i++) {
            f = good; f.helperRaw = MSBDWebAppHelperStateRaw(still | busy[i].flag, 4321, t0);
            ok(busy[i].word, V(f, hid + 999, NULL, &why) == MSBDWAHelperKeep && strstr(why, busy[i].word));
        }
        f = good; f.appBusy = YES;
        ok("media plays or a download runs: never", V(f, hid + 999, NULL, NULL) == MSBDWAHelperKeep);
        f = good; f.helperIsIts = NO;
        ok("the pid is not a helper inside this web app's bundle: never", V(f, hid + 999, NULL, NULL) == MSBDWAHelperKeep);
        // later
        MSBDWebAppHelperFacts young = { MSBDWebAppHelperStateRaw(still, 4321, hid - 10), YES, hid, NO, NO, 0, NO, YES, 0, YES, NO, 0, kMSBDWALockNo };
        ok("a helper 30 s old (the engine's own limit) is still too young here", V(young, hid + 20, &due, &why) == MSBDWAHelperLater && due == hid - 10 + kMSBDWAHelperMinAge && strstr(why, "young"));
        ok("at its minimum age: ended", V(young, hid - 10 + kMSBDWAHelperMinAge, NULL, NULL) == MSBDWAHelperEndNow);
        ok("one second before: not yet", V(young, hid - 10 + kMSBDWAHelperMinAge - 1, NULL, NULL) == MSBDWAHelperLater);
        ok("the minimum age is at least twice the engine's 30 s", kMSBDWAHelperMinAge >= 60.0);
        ok("hidden 3 s ago: later, due once the way out is over", V(good, hid + 3, &due, &why) == MSBDWAHelperLater && due == hid + kMSBDWAHelperHiddenShort && strstr(why, "moment"));
        f = good; f.memoryShort = NO;
        ok("memory is not short, hidden 59 s: later (a look at another app and back finds the page as it was)", V(f, hid + 59, &due, &why) == MSBDWAHelperLater && due == hid + kMSBDWAHelperHiddenFirst && strstr(why, "moment"));
        ok("hidden a minute: ended", V(f, hid + 60, NULL, NULL) == MSBDWAHelperEndNow);
        f.taskRunning = 1;
        ok("not suspended after the minute: asked a few more times, then left alone", V(f, hid + 65, &due, NULL) == MSBDWAHelperLater && due == hid + 65 + kMSBDWAHelperRecheck
           && V(f, hid + kMSBDWAHelperHiddenFirst + kMSBDWAHelperStopAsking + 1, &due, NULL) == MSBDWAHelperKeep && due == 0);
        f = good; f.lastEndedAt = hid + 5;
        ok("a helper of it was ended a moment ago: not again within the minimum age", V(f, hid + 20, &due, NULL) == MSBDWAHelperLater && due == hid + 5 + kMSBDWAHelperMinAge);
        ok("and after it: ended", V(f, hid + 5 + kMSBDWAHelperMinAge, NULL, NULL) == MSBDWAHelperEndNow);
        f = good; f.taskRunning = 1;
        ok("not suspended yet: later, asked again shortly", V(f, hid + 10, &due, &why) == MSBDWAHelperLater && due == hid + 10 + kMSBDWAHelperRecheck && strstr(why, "new helper"));
        ok("still running long after it hid (sound, a task, a window engine that keeps it running): left alone, no timer runs on", V(f, hid + kMSBDWAHelperHiddenShort + kMSBDWAHelperStopAsking + 1, &due, NULL) == MSBDWAHelperKeep && due == 0);
        f = good; f.taskRunning = -1;
        ok("whether it is suspended is not known: never ended", V(f, hid + 10, NULL, NULL) == MSBDWAHelperLater && V(f, hid + 999, NULL, NULL) == MSBDWAHelperKeep);
        ok("nothing known: kept", MSBDWebAppHelperVerdictFor(NULL, hid, NULL, NULL) == MSBDWAHelperKeep && V(good, NAN, NULL, NULL) == MSBDWAHelperKeep);

        // 505b: nobody uses the iPad, Keep Running, media that just stopped: only short memory takes the helper then
        MSBDWebAppHelperFacts calm = good; calm.memoryShort = NO;
        f = calm; f.lock = kMSBDWALockLocked;
        ok("the iPad is locked: not ended however long, decided after the unlock, no timer", V(f, hid + 60, &due, &why) == MSBDWAHelperAfterUnlock && due == 0 && strstr(why, "locked")
           && V(f, hid + 36000, &due, NULL) == MSBDWAHelperAfterUnlock && due == 0);
        f.lock = kMSBDWALockCover;
        ok("the Cover Sheet is down: later", V(f, hid + 60, &due, &why) == MSBDWAHelperLater && due == hid + 60 + kMSBDWAHelperCoverRecheck && strstr(why, "Cover Sheet"));
        f.lock = kMSBDWALockNo;
        ok("unlocked: ended", V(f, hid + 60, NULL, NULL) == MSBDWAHelperEndNow);
        f = good; f.lock = kMSBDWALockLocked;
        ok("locked, but memory is short: ended", V(f, hid + 20, NULL, NULL) == MSBDWAHelperEndNow);
        f = calm; f.lock = kMSBDWALockLocked;
        ok("locked: what was not due is due at its time as always", V(f, hid + 5, &due, NULL) == MSBDWAHelperLater && due == hid + kMSBDWAHelperHiddenFirst);
        ok("locked = SpringBoard says so, or the screen is off; the Cover Sheet alone is less", MSBDWebAppLockNow(YES, NO, NO) == kMSBDWALockLocked && MSBDWebAppLockNow(NO, YES, NO) == kMSBDWALockLocked
           && MSBDWebAppLockNow(NO, YES, YES) == kMSBDWALockLocked && MSBDWebAppLockNow(NO, NO, YES) == kMSBDWALockCover && MSBDWebAppLockNow(NO, NO, NO) == kMSBDWALockNo);
        f = calm; f.keepRunning = YES;
        ok("Keep Running in Background: never", V(f, hid + 999, &due, &why) == MSBDWAHelperKeep && due == 0 && strstr(why, "Keep Running"));
        f = good; f.keepRunning = YES;
        ok("Keep Running, but memory is short: its helper goes, the page stays", V(f, hid + 20, NULL, NULL) == MSBDWAHelperEndNow);
        f = calm; f.mediaUntil = hid + 660;
        ok("its media stopped ten seconds ago: later, when that minute is over", V(f, hid + 610, &due, &why) == MSBDWAHelperLater && due == hid + 660 && strstr(why, "media"));
        ok("and after it: ended", V(f, hid + 660, NULL, NULL) == MSBDWAHelperEndNow);
        f.mediaUntil = hid + 30;
        ok("media that stopped as it hid: the usual minute counts", V(f, hid + 10, &due, NULL) == MSBDWAHelperLater && due == hid + kMSBDWAHelperHiddenFirst);
        f = good; f.mediaUntil = hid + 660;
        ok("its media stopped a moment ago, but memory is short: ended", V(f, hid + 610, NULL, NULL) == MSBDWAHelperEndNow);
        // 505b: the picture over a page of another size
        ok("the same size: as it was taken", MSBDWebAppStillScale(1024, 1322, 1024, 1322) == 1 && MSBDWebAppStillScale(1024, 1322, 1024.2, 1321.9) == 1);
        double k = MSBDWebAppStillScale(1366, 980, 1024, 1322);
        ok("turned: enlarged until it fills the page both ways", k * 1366 >= 1024 && k * 980 >= 1321.999 && k < 1.35);
        ok("a narrower window: as it was, cut at the edge", MSBDWebAppStillScale(1024, 1322, 600, 1322) == 1);
        k = MSBDWebAppStillScale(600, 800, 1024, 1322);
        ok("a larger window: no strip of the page beside it", k * 600 >= 1023.999 && k * 800 >= 1321.999);
        ok("a size that is none", MSBDWebAppStillScale(0, 800, 1024, 1322) == 0 && MSBDWebAppStillScale(600, 800, NAN, 1322) == 0 && MSBDWebAppStillScale(600, 800, 0, 0) == 0);

        // the web app's side
        MSBDWebAppHideFacts h = { NO, NO, NO, NO, NO, 4321, t0 };
        ok("a web app may show a still picture of its page when it hides", MSBDWebAppMayShowStill(&h));
        MSBDWebAppHelperState hs = MSBDWebAppHelperStateFrom(MSBDWebAppHelperStateFor(&h, YES));
        ok("and says so, with its helper's pid and start", hs.flags == still && hs.pid == 4321 && hs.startedAt == (uint32_t)t0);
        ok("without the picture in place it does not say 'still'", MSBDWebAppHelperStateFrom(MSBDWebAppHelperStateFor(&h, NO)).flags == kMSBDWAHelperValid);
        MSBDWebAppHideFacts p = h; p.protectedApp = YES;
        ok("a protected web app: no still picture is made, and it says nothing at all", !MSBDWebAppMayShowStill(&p) && MSBDWebAppHelperStateFor(&p, YES) == 0);
        MSBDWebAppHideFacts g = h; g.live3D = YES; g.video = YES; g.capture = YES; g.upload = YES;
        ok("3D, video, a call and a file chooser are each said", (MSBDWebAppHelperStateFrom(MSBDWebAppHelperStateFor(&g, YES)).flags & kMSBDWAHelperBusy) == kMSBDWAHelperBusy);
        MSBDWebAppHideFacts n = h; n.helperPid = 0;
        ok("no helper known: no still picture, nothing said", !MSBDWebAppMayShowStill(&n) && MSBDWebAppHelperStateFor(&n, YES) == 0);
        // the pages' answer
        int bits = -1; char a[64];
        double hidAt = 1798000000.25;
        snprintf(a, sizeof a, "%.0f:0", (hidAt + 0.1) * 1000);
        ok("the pages answer: nothing to lose", MSBDWebAppPagesAnswer(a, hidAt, &bits) && bits == 0);
        snprintf(a, sizeof a, "%.0f:9", (hidAt - 0.3) * 1000);
        ok("an answer from the moment before the app's own note of the hide counts (canvas, not sure)", MSBDWebAppPagesAnswer(a, hidAt, &bits) && bits == (kMSBDWAPageCanvas | kMSBDWAPageUnsure));
        snprintf(a, sizeof a, "%.0f:0", (hidAt - 30) * 1000);
        ok("an earlier hide's answer is none", !MSBDWebAppPagesAnswer(a, hidAt, &bits));
        const char *bad[] = { "", ":", "0:0", "1798000001000", "1798000001000:", "1798000001000:x", "1798000001000:0x", "1798000001000:99", "-1798000001000:0", "x1798000001000:0", "1798000001000 :0" };
        for (size_t i = 0; i < sizeof bad / sizeof *bad; i++) ok("a text that is no answer", !MSBDWebAppPagesAnswer(bad[i], hidAt, &bits));
        ok("no text, or no time of hiding: no answer", !MSBDWebAppPagesAnswer(NULL, hidAt, &bits) && !MSBDWebAppPagesAnswer("1798000001000:0", 0, &bits) && !MSBDWebAppPagesAnswer("1798000001000:0", NAN, &bits));
        // the still picture on the way back
        double back = hid + 300;
        ok("the helper was never ended: the still picture goes at once", MSBDWebAppStillMayGo(back, back, YES, 0, 0));
        ok("a new helper, no picture yet: it stays", !MSBDWebAppStillMayGo(back + 0.5, back, NO, 0, 0) && !MSBDWebAppStillMayGo(back + 4.9, back, NO, 0, 0));
        ok("0.9 s after the new helper's first picture: it stays", !MSBDWebAppStillMayGo(back + 1.2, back, NO, back + 0.3, 0));
        ok("1 s after the new helper's first picture: it goes", MSBDWebAppStillMayGo(back + 1.3, back, NO, back + 0.3, 0));
        ok("no new picture ever comes: it goes 5 s after the way back", MSBDWebAppStillMayGo(back + kMSBDWAStillLongest, back, NO, 0, 0));
        ok("the page's own paint reached the screen after the new helper's first picture: it goes 0.1 s after that",
           MSBDWebAppStillMayGo(back + 0.45, back, NO, back + 0.3, back + 0.34) && !MSBDWebAppStillMayGo(back + 0.4, back, NO, back + 0.3, back + 0.34));
        ok("a paint from before the new helper's picture, or none at all: the 1 s stands",
           !MSBDWebAppStillMayGo(back + 0.9, back, NO, back + 0.3, back + 0.2) && !MSBDWebAppStillMayGo(back + 0.9, back, NO, 0, back + 0.2) && !MSBDWebAppStillMayGo(back + 0.9, back, NO, back + 0.3, NAN));
        ok("the paint's time as text", MSBDWebAppPagesPainted("1798014663297") == 1798014663.297 && MSBDWebAppPagesPainted("") == 0 && MSBDWebAppPagesPainted(NULL) == 0
           && MSBDWebAppPagesPainted("17980146632x7") == 0 && MSBDWebAppPagesPainted("12") == 0);
        ok("before the way back, or with times that are none: it stays", !MSBDWebAppStillMayGo(back - 1, back, YES, 0, 0) && !MSBDWebAppStillMayGo(back, 0, YES, 0, 0) && !MSBDWebAppStillMayGo(NAN, back, YES, 0, 0));
        printf("test-webapphiddenhelper: %d passed, %d failed\n", gPass, gFail);
        return gFail ? 1 : 0;
    }
}
