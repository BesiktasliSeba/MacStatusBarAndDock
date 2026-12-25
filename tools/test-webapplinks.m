// test-webapplinks.m -- Mac test of the rules for a link a web app hands to the browser (common/WebAppLinks.h, 1.9.0 Web Apps, 273c / 273d):
// which open requests SpringBoard takes (a web app's own, http(s) or Reynard's form, never SpringBoard's or other apps'), Reynard's form both ways,
// the route (Reynard when installed and not failed for this install), and the verdict on Reynard's start (a start that ends 0.37 s in, as on the 2 GB test iPad).
#import <Foundation/Foundation.h>
#ifdef WL_HEADER   // (test-webapplinks.sh: a made-to-fail copy of WebAppLinks.h)
#include WL_HEADER
#else
#include "../common/WebAppLinks.h"
#endif

static int fails = 0, checks = 0;
static void ok(const char *what, BOOL cond) { checks++; if (!cond) { fails++; printf("FAIL %s\n", what); } }
static NSURL *U(NSString *s) { return [NSURL URLWithString:s]; }

int main(void) {
    @autoreleasepool {
        NSString *app = @"local.webapp.a997c45919756fea", *other = @"local.webapp.0123456789abcdef";
        NSURL *link = U(@"https://www.iana.org/help/example-domains?x=1&y=a%20b#top");

        // which requests are taken
        ok("a web app's https link to Safari: taken, the same URL", [MSBDWebLinkTaken(app, @"com.apple.mobilesafari", link, NO) isEqual:link]);
        ok("a web app's http link: taken", MSBDWebLinkTaken(app, @"com.apple.mobilesafari", U(@"http://example.com/"), NO) != nil);
        ok("an unknown target (nil): still the web app's link", MSBDWebLinkTaken(app, nil, link, NO) != nil);
        ok("SpringBoard's own open: never taken", MSBDWebLinkTaken(@"com.apple.springboard", @"com.apple.mobilesafari", link, NO) == nil);
        ok("Safari's, Reynard's, uiopen's, lsd's requests: never taken",
           !MSBDWebLinkTaken(@"com.apple.mobilesafari", @"com.minh-ton.Reynard", link, NO) && !MSBDWebLinkTaken(@"com.minh-ton.Reynard", @"com.apple.mobilesafari", link, NO)
           && !MSBDWebLinkTaken(@"uiopen", @"com.apple.mobilesafari", link, NO) && !MSBDWebLinkTaken(@"lsd", @"com.apple.mobilesafari", link, NO));
        ok("an id that only starts like a web app's: never taken", MSBDWebLinkTaken(@"local.webapp.a997c45919756fe", @"com.apple.mobilesafari", link, NO) == nil
           && MSBDWebLinkTaken(@"local.webapp.A997C45919756FEA", @"com.apple.mobilesafari", link, NO) == nil);
        ok("a launch in the background: never taken", MSBDWebLinkTaken(app, @"com.apple.mobilesafari", link, YES) == nil);
        ok("the web app opening itself: never taken", MSBDWebLinkTaken(app, app, link, NO) == nil);
        ok("another web app as the target (no app claims web links, still): taken as a link", MSBDWebLinkTaken(app, other, link, NO) != nil);
        ok("mailto:, tel:, other schemes, file:, no payload: never taken",
           !MSBDWebLinkTaken(app, @"com.apple.mobilemail", U(@"mailto:someone@example.com"), NO) && !MSBDWebLinkTaken(app, @"com.apple.mobilephone", U(@"tel:123"), NO)
           && !MSBDWebLinkTaken(app, @"x", U(@"sileo://package/x"), NO) && !MSBDWebLinkTaken(app, @"x", U(@"file:///etc/hosts"), NO) && !MSBDWebLinkTaken(app, @"x", nil, NO));
        ok("http(s) without a host: never taken", MSBDWebLinkTaken(app, @"x", U(@"https:///nohost"), NO) == nil);

        // who asked: the requester itself, a web app's process name, or (LaunchServices asking on its behalf) the source application
        ok("requester: a web app id as it is", [MSBDWebLinkRequester(app, nil) isEqualToString:app]);
        ok("requester: lsd on behalf of a web app (source application) -> the web app", [MSBDWebLinkRequester(@"lsd", app) isEqualToString:app]);
        ok("requester: the web app's process name WebApp-<hex> -> its id", [MSBDWebLinkRequester(@"WebApp-a997c45919756fea", nil) isEqualToString:app]);
        ok("requester: a WebApp- name that is no id (short, upper case) stays as it is", [MSBDWebLinkRequester(@"WebApp-a997c459", nil) isEqualToString:@"WebApp-a997c459"]
           && [MSBDWebLinkRequester(@"WebApp-A997C45919756FEA", nil) isEqualToString:@"WebApp-A997C45919756FEA"]);
        ok("requester: lsd on behalf of Safari / Reynard / SpringBoard stays lsd (never taken)", [MSBDWebLinkRequester(@"lsd", @"com.apple.mobilesafari") isEqualToString:@"lsd"]
           && !MSBDWebLinkTaken(MSBDWebLinkRequester(@"lsd", @"com.apple.springboard"), @"com.apple.mobilesafari", link, NO));
        ok("requester: SpringBoard's own open names SpringBoard even with a web app as its source (no loop)", [MSBDWebLinkRequester(@"com.apple.springboard", nil) isEqualToString:@"com.apple.springboard"]);
        ok("requester: a non-string source application is ignored", [MSBDWebLinkRequester(@"lsd", @42) isEqualToString:@"lsd"]);
        ok("taken through lsd with the web app as the source", [MSBDWebLinkTaken(MSBDWebLinkRequester(@"lsd", app), @"com.apple.mobilesafari", link, NO) isEqual:link]);

        // the older app layer's request (reynard://open?url=, an older Reynard's open-url form, any host): the URL inside
        NSURL *r1 = U(@"reynard://open?url=https%3A%2F%2Fwww.iana.org%2Fhelp%2Fexample-domains");
        ok("reynard://open?url=<https>: the https URL", [MSBDWebLinkTaken(app, @"com.minh-ton.Reynard", r1, NO).absoluteString isEqualToString:@"https://www.iana.org/help/example-domains"]);
        ok("reynard://open-url?url=<https> (another host): the same", [MSBDWebLinkURLOfPayload(U(@"reynard://open-url?url=https%3A%2F%2Fexample.com%2F")).absoluteString isEqualToString:@"https://example.com/"]);
        ok("REYNARD:// (scheme case): the same", MSBDWebLinkURLOfPayload(U(@"REYNARD://open?url=https%3A%2F%2Fexample.com%2F")) != nil);
        ok("reynard:// with a non-web url item: not taken", MSBDWebLinkURLOfPayload(U(@"reynard://open?url=javascript%3Aalert(1)")) == nil
           && MSBDWebLinkURLOfPayload(U(@"reynard://open?url=file%3A%2F%2F%2Fetc%2Fhosts")) == nil);
        ok("reynard:// without a url item, or an empty one: not taken", MSBDWebLinkURLOfPayload(U(@"reynard://open?x=1")) == nil && MSBDWebLinkURLOfPayload(U(@"reynard://open?url=")) == nil);
        ok("the first url item decides, as Reynard reads it", [MSBDWebLinkURLOfPayload(U(@"reynard://open?url=https%3A%2F%2Fa.example%2F&url=https%3A%2F%2Fb.example%2F")).host isEqualToString:@"a.example"]);
        ok("another app's scheme with a url item: not taken", MSBDWebLinkURLOfPayload(U(@"otherapp://open?url=https%3A%2F%2Fexample.com%2F")) == nil);

        // Reynard's form of a link, both ways (path, query, spaces, fragment, non-ASCII kept)
        NSURL *rf = MSBDWebLinkReynardURL(link);
        ok("Reynard's form starts reynard://open?url=", [rf.absoluteString hasPrefix:@"reynard://open?url=https%3A%2F%2Fwww.iana.org%2F"]);
        ok("Reynard's form: the whole URL encoded (no raw & ? # = in the value)", [[rf.absoluteString substringFromIndex:19] rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@"&?#=/:"]].location == NSNotFound);
        ok("Reynard's form read back is the same URL", [MSBDWebLinkURLOfPayload(rf) isEqual:link]);
        NSURL *intl = U(@"https://example.com/a+b?q=c%2Bd&e=%C3%A9");
        ok("plus signs and encoded bytes survive the round trip", [MSBDWebLinkURLOfPayload(MSBDWebLinkReynardURL(intl)).absoluteString isEqualToString:intl.absoluteString]);
        ok("no Reynard form of a non-web URL", MSBDWebLinkReynardURL(U(@"mailto:a@b.c")) == nil);

        // the route
        ok("Reynard installed, never failed: Reynard", MSBDWebLinkRouteFor(YES, @"/A/Reynard.app|1", nil) == MSBDWebLinkToReynard);
        ok("Reynard not installed: the browser", MSBDWebLinkRouteFor(NO, nil, nil) == MSBDWebLinkToBrowser);
        ok("Reynard failed for this install: the browser, at once", MSBDWebLinkRouteFor(YES, @"/A/Reynard.app|1", @"/A/Reynard.app|1") == MSBDWebLinkToBrowser);
        ok("Reynard failed for an earlier install (moved or updated): Reynard again", MSBDWebLinkRouteFor(YES, @"/B/Reynard.app|1", @"/A/Reynard.app|1") == MSBDWebLinkToReynard
           && MSBDWebLinkRouteFor(YES, @"/A/Reynard.app|2", @"/A/Reynard.app|1") == MSBDWebLinkToReynard);
        ok("Reynard removed after a failure: the browser", MSBDWebLinkRouteFor(NO, nil, @"/A/Reynard.app|1") == MSBDWebLinkToBrowser);

        // one failed start is no proof (1.9.5): Reynard ended for memory or by the user, the iPad locked meanwhile
        NSString *a1 = @"/A/Reynard.app|1", *b1 = @"/B/Reynard.app|1";
        int row = MSBDWebLinkFailedRow(nil, a1, 0, 1e6, 0.4);
        ok("the first failed start: one in a row, the next link tries Reynard again", row == 1 && MSBDWebLinkSkips(a1, row, 0) == nil && MSBDWebLinkRouteFor(YES, a1, MSBDWebLinkSkips(a1, row, 5)) == MSBDWebLinkToReynard);
        row = MSBDWebLinkFailedRow(a1, a1, row, 20, 0.4);
        ok("the second in a row: the next links go to the browser at once, for ten minutes", row == 2 && MSBDWebLinkRouteFor(YES, a1, MSBDWebLinkSkips(a1, row, 0)) == MSBDWebLinkToBrowser
           && MSBDWebLinkRouteFor(YES, a1, MSBDWebLinkSkips(a1, row, 599)) == MSBDWebLinkToBrowser);
        ok("  ... then one link tries Reynard again", MSBDWebLinkRouteFor(YES, a1, MSBDWebLinkSkips(a1, row, 600)) == MSBDWebLinkToReynard);
        ok("  ... an install that failed twice and fails again: skipped again at once (a Reynard that cannot start costs one wait in ten minutes)",
           MSBDWebLinkFailedRow(a1, a1, row, 5000, 0.4) == 3 && MSBDWebLinkSkips(a1, 3, 1) != nil);
        ok("a failed start more than ten minutes after another: a first one", MSBDWebLinkFailedRow(a1, a1, 1, 600, 0.4) == 1 && MSBDWebLinkFailedRow(a1, a1, 1, 599, 0.4) == 2);
        ok("two taps before one and the same start failed (opened 1 s apart, seen to fail 1 s apart): one failure, the next link tries Reynard again",
           MSBDWebLinkFailedRow(a1, a1, 1, 1.0, 3.0) == 1 && MSBDWebLinkSkips(a1, MSBDWebLinkFailedRow(a1, a1, 1, 1.0, 3.0), 0) == nil && MSBDWebLinkFailedRow(a1, a1, 1, 0.25, 0.25) == 1);
        ok("... both refused at once, or a third tap: still one", MSBDWebLinkFailedRow(a1, a1, 1, 0, 0.1) == 1 && MSBDWebLinkFailedRow(a1, a1, 1, 0.5, 2.0) == 1);
        ok("... a link opened after that failure was seen: the second in a row", MSBDWebLinkFailedRow(a1, a1, 1, 3.5, 3.0) == 2);
        ok("... opened before it for a new install: a first one of that", MSBDWebLinkFailedRow(a1, b1, 5, 1.0, 3.0) == 1);
        ok("a failed start of a new install: a first one", MSBDWebLinkFailedRow(a1, b1, 5, 1, 0.4) == 1 && MSBDWebLinkRouteFor(YES, b1, MSBDWebLinkSkips(a1, 5, 1)) == MSBDWebLinkToReynard);

        // the verdict on Reynard's start (wait 3 s)
        const double w = 3.0;
        ok("open refused: failed at once", MSBDWebLinkWatchVerdict(0.25, w, YES, 0, 0, NO, -1) == MSBDWebLinkFailed);
        ok("nothing yet at 0.25 s: waiting", MSBDWebLinkWatchVerdict(0.25, w, NO, 0, 0, NO, -1) == MSBDWebLinkWaiting);
        ok("in front at 0.5 s: still waiting (an end inside the window must be seen)", MSBDWebLinkWatchVerdict(0.5, w, NO, 812, 812, YES, 1) == MSBDWebLinkWaiting);
        ok("seen, then gone at 0.5 s (the 0.37 s end): failed at once", MSBDWebLinkWatchVerdict(0.5, w, NO, 812, 0, NO, -1) == MSBDWebLinkFailed);
        ok("seen, then another process: failed at once", MSBDWebLinkWatchVerdict(1.0, w, NO, 812, 815, YES, 1) == MSBDWebLinkFailed);
        ok("in front at 3 s: started", MSBDWebLinkWatchVerdict(3.0, w, NO, 812, 812, YES, 1) == MSBDWebLinkStarted);
        ok("running (scene not yet in front) at 3 s: started", MSBDWebLinkWatchVerdict(3.1, w, NO, 812, 812, NO, 1) == MSBDWebLinkStarted);
        ok("never came by 3 s: failed", MSBDWebLinkWatchVerdict(3.0, w, NO, 0, 0, NO, -1) == MSBDWebLinkFailed);
        ok("alive but suspended, not in front, at 3 s: failed", MSBDWebLinkWatchVerdict(3.0, w, NO, 812, 812, NO, 0) == MSBDWebLinkFailed);
        ok("already running before the link (first read alive), in front at 3 s: started", MSBDWebLinkWatchVerdict(3.0, w, NO, 500, 500, YES, -1) == MSBDWebLinkStarted);
        ok("the wait and poll are 3 s and 0.25 s", kMSBDWebLinkWaitSeconds == 3.0 && kMSBDWebLinkPollSeconds == 0.25);
        ok("Reynard's bundle id and scheme", !strcmp(kMSBDReynardBundleIDLinks, "com.minh-ton.Reynard") && !strcmp(kMSBDReynardLinkScheme, "reynard"));

        printf("test-webapplinks: %d checks, %d failed\n", checks, fails);
    }
    return fails ? 1 : 0;
}
