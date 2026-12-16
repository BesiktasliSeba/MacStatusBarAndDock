// test-webapprule.m -- Mac test of Web Apps' shared rules (common/WebAppsRule.h, 1.9.0 WA0): web app ids (fixed length, outside our prefix),
// hosts as the engine compares them (lower case, IDN in punycode, look-alikes stay different hosts, no numeric tricks), the start address (https
// only, http upgraded, no user name, ports), registrable-domain scope and the fork's scope test, the identity providers (exact hosts), and the
// fallback table of the plan's 3.3 for every iPadOS x RAM x probe result x shared engine x site list. With --table it prints that table.
#import <Foundation/Foundation.h>
#ifdef WR_HEADER   // (test-webapprule.sh: a made-to-fail copy of WebAppsRule.h)
#include WR_HEADER
#else
#include "../common/WebAppsRule.h"
#endif

static int fails = 0, checks = 0;
static void ok(NSString *what, BOOL cond) { checks++; if (!cond) { fails++; printf("FAIL %s\n", what.UTF8String); } }
static void eqs(NSString *what, id got, id want) {
    checks++;
    if (!(got == want || [got isEqual:want])) { fails++; printf("FAIL %s: got \"%s\", want \"%s\"\n", what.UTF8String, [[got description] UTF8String] ?: "(nil)", [[want description] UTF8String] ?: "(nil)"); }
}
static NSString *Start(NSString *in) { return MSBDWebAppStartURL(in, NULL, NULL); }

// The plan's 3.3 written out again, independently, as the oracle for every cell.
static MSBDWebAppEngineChoice Oracle(int os, uint64_t ram, MSBDWebAppProbe probe, BOOL shared, BOOL site) {
    MSBDWebAppEngineChoice r = { NO, NO, NO, MSBDWebAppFallbackNone };
    if (os < 15) return r;                                       // below 15: no web apps
    if (os == 15) {                                              // 15.x: Gecko or nothing, never the fallback
        r.webApps = r.gecko = (probe != MSBDWebAppProbeFailed);
        return r;
    }
    r.webApps = YES;
    if (probe == MSBDWebAppProbeFailed) { r.fallbackOffered = YES; r.reason = 1; return r; }   // reason 1: WebKit is the only engine
    r.gecko = YES;
    BOOL twoGB = ram < 2560;
    if (twoGB && !shared) { r.fallbackOffered = YES; r.reason = 2; }                            // reason 2
    else if (site) { r.fallbackOffered = YES; r.reason = 3; }                                  // reason 3
    return r;
}

int main(int argc, char **argv) {
    @autoreleasepool {
        BOOL table = argc > 1 && !strcmp(argv[1], "--table");

        // ---- the hold switch --------------------------------------------------------------------------------------------------------------
        ok(@"MSBD_WEBAPPS_SHIPPED is 1 (on since WA3)", MSBD_WEBAPPS_SHIPPED == 1);

        // ---- ids --------------------------------------------------------------------------------------------------------------------------
        NSMutableSet *seen = [NSMutableSet set];
        BOOL allGood = YES;
        for (int i = 0; i < 2000; i++) { NSString *x = MSBDWebAppNewID(); if (!MSBDWebAppIsID(x) || x.length != 29 || [seen containsObject:x]) allGood = NO; [seen addObject:x]; }
        ok(@"2000 new ids: all valid, 29 characters, all different", allGood);
        NSString *one = MSBDWebAppNewID();
        ok(@"a new id is outside com.besiktasliseba. (CrashBlame's prefix) and outside com.apple. / com.minh-ton.",
           ![one hasPrefix:@"com.besiktasliseba."] && ![one hasPrefix:@"com.apple."] && ![one hasPrefix:@"com.minh-ton."] && [one hasPrefix:@"local.webapp."]);
        ok(@"ids: a fixed length, lowercase hex only", MSBDWebAppIsID(@"local.webapp.0123456789abcdef") && !MSBDWebAppIsID(@"local.webapp.0123456789ABCDEF")
           && !MSBDWebAppIsID(@"local.webapp.0123456789abcde") && !MSBDWebAppIsID(@"local.webapp.0123456789abcdef0") && !MSBDWebAppIsID(@"local.webapp.0123456789abcdeg")
           && !MSBDWebAppIsID(@"com.besiktasliseba.webapp.0123456789abcdef") && !MSBDWebAppIsID(@"local.webapp.") && !MSBDWebAppIsID(nil) && !MSBDWebAppIsID(@5));
        eqs(@"the helper's id", MSBDWebAppHelperID(@"local.webapp.0123456789abcdef"), @"local.webapp.0123456789abcdef.Helper");
        eqs(@"no helper id for a non-id", MSBDWebAppHelperID(@"com.minh-ton.Reynard"), nil);
        eqs(@"the one place of an id", MSBDWebAppPathForID(@"local.webapp.0123456789abcdef"), @"/var/jb/Applications/local.webapp.0123456789abcdef.app");
        eqs(@"no place for a non-id", MSBDWebAppPathForID(@"../etc"), nil);

        // ---- hosts ------------------------------------------------------------------------------------------------------------------------
        NSDictionary *hosts = @{
            @"Wikipedia.ORG": @"wikipedia.org", @"wikipedia.org.": @"wikipedia.org", @"en.wikipedia.org": @"en.wikipedia.org",
            @"bücher.de": @"xn--bcher-kva.de", @"MÜNCHEN.de": @"xn--mnchen-3ya.de",
            @"пример.испытание": @"xn--e1afmkfd.xn--80akhbyknj4f",
            @"аpple.com": @"xn--pple-43d.com",                    // Cyrillic a: a different host from apple.com
            @"wíkipedia.org": @"xn--wkipedia-c2a.org",
            @"例え.jp": @"xn--r8jz45g.jp",
            @"ｗｉｋｉｐｅｄｉａ.org": @"wikipedia.org",   // full-width letters: the same host, as browsers map them
            @"wikipedia。org": @"wikipedia.org",                     // ideographic full stop is a dot
            @"1.2.3.4": @"1.2.3.4", @"xn--bcher-kva.de": @"xn--bcher-kva.de",
        };
        for (NSString *in in hosts) eqs([NSString stringWithFormat:@"host %@", in], MSBDWebAppHostASCII(in), hosts[in]);
        for (NSString *bad in @[@"", @".", @"a..b", @".a.com", @"-a.com", @"a-.com", @"wiki pedia.org", @"wiki%2epedia.org", @"wiki@pedia.org", @"a.b/c", @"a.b:80",
                               @"wiki​pedia.org", @"wiki­pedia.org", @"wiki⁄pedia.org", @"a\\b.com",
                               [[@"" stringByPaddingToLength:64 withString:@"a" startingAtIndex:0] stringByAppendingString:@".com"],
                               @"127.1", @"0x7f.0.0.1", @"2130706433", @"1.2.3.04", @"1.2.3.256", @"example.123"])
            eqs([NSString stringWithFormat:@"host refused: \"%@\"", bad], MSBDWebAppHostASCII(bad), nil);
        ok(@"an international host is marked (Settings shows its xn-- form too)", MSBDWebAppHostIsIDN(@"xn--pple-43d.com") && !MSBDWebAppHostIsIDN(@"apple.com"));

        // ---- registrable domains ------------------------------------------------------------------------------------------------------------
        NSDictionary *reg = @{
            @"en.wikipedia.org": @"wikipedia.org", @"wikipedia.org": @"wikipedia.org", @"www.bbc.co.uk": @"bbc.co.uk", @"bbc.co.uk": @"bbc.co.uk",
            @"kt.github.io": @"kt.github.io", @"a.kt.github.io": @"kt.github.io", @"wikipedia.org.evil.com": @"evil.com", @"shop.foo.com.au": @"foo.com.au",
            @"x.y.ne.jp": @"y.ne.jp", @"example.de": @"example.de", @"www.example.io": @"example.io", @"my-app.vercel.app": @"my-app.vercel.app",
            @"x.web.app": @"x.web.app", @"xn--pple-43d.com": @"xn--pple-43d.com",
        };
        for (NSString *in in reg) eqs([NSString stringWithFormat:@"registrable domain of %@", in], MSBDWebAppRegistrableDomain(in), reg[in]);
        for (NSString *none in @[@"co.uk", @"com", @"github.io", @"vercel.app", @"1.2.3.4", @""])
            eqs([NSString stringWithFormat:@"no registrable domain: %@", none], MSBDWebAppRegistrableDomain(none), nil);

        // ---- the start address --------------------------------------------------------------------------------------------------------------
        NSDictionary *starts = @{
            @"wikipedia.org": @"https://wikipedia.org/",
            @"https://en.wikipedia.org/wiki/Main_Page": @"https://en.wikipedia.org/wiki/Main_Page",
            @"  https://example.com/a  ": @"https://example.com/a",
            @"HTTPS://Example.COM": @"https://example.com/",
            @"https://example.com:443/x": @"https://example.com/x",
            @"https://example.com:8443/x": @"https://example.com:8443/x",
            @"example.com:8443": @"https://example.com:8443/",
            @"https://example.com:/x": @"https://example.com/x",
            @"https://bücher.de/straße": @"https://xn--bcher-kva.de/stra%C3%9Fe",
            @"https://example.com?q=1": @"https://example.com/?q=1",
            @"https://example.com#/inbox": @"https://example.com/#/inbox",
            @"https://203.0.113.10:5001/": @"https://203.0.113.10:5001/",
            @"https://example.com/a%20b": @"https://example.com/a%20b",
        };
        for (NSString *in in starts) eqs([NSString stringWithFormat:@"start address \"%@\"", in], Start(in), starts[in]);
        BOOL up = NO;
        eqs(@"http: is upgraded to https:", MSBDWebAppStartURL(@"http://example.com/a", &up, NULL), @"https://example.com/a");
        ok(@"  ... and says so (the tool's first load then checks the upgrade works)", up);
        up = NO;
        eqs(@"http's port 80 becomes https's own", MSBDWebAppStartURL(@"http://example.com:80/", &up, NULL), @"https://example.com/");
        eqs(@"http: with another port keeps it", Start(@"http://example.com:8080/"), @"https://example.com:8080/");
        up = YES; MSBDWebAppStartURL(@"https://example.com/", &up, NULL);
        ok(@"an https address is not marked upgraded", !up);
        NSArray *refused = @[@"ftp://example.com", @"javascript:alert(1)", @"mailto:a@b.com", @"file:///etc/passwd", @"data:text/html,hi", @"about:blank",
                             @"https://wikipedia.org@evil.com/", @"https://user:pw@example.com/", @"https://[::1]/", @"https://example.com:0/",
                             @"https://example.com:65536/", @"https://example.com:12a/", @"https://example.com:123456/", @"https://evil.com\\@wikipedia.org",
                             @"https://exa mple.com", @"localhost", @"https://localhost:8080/", @"https:example.com", @"https://2130706433/", @"https://",
                             @"   ", @"https://wiki%2epedia.org/", [@"https://example.com/" stringByAppendingFormat:@"%C", (unichar)1], @"https://example.com/a\nb"];
        for (NSString *bad in refused) {
            NSString *why = nil;
            NSString *got = MSBDWebAppStartURL(bad, NULL, &why);
            ok([NSString stringWithFormat:@"start address refused, with a reason: \"%@\" (got %@)", bad, got], !got && why.length);
        }

        // ---- scope ------------------------------------------------------------------------------------------------------------------------
        NSDictionary *scopes = @{
            @"https://en.wikipedia.org/wiki/X": @[@"https://*.wikipedia.org/"],
            @"https://www.bbc.co.uk/news": @[@"https://*.bbc.co.uk/"],
            @"https://kt.github.io/app/": @[@"https://*.kt.github.io/"],
            @"https://example.com:8443/": @[@"https://*.example.com:8443/"],
            @"https://203.0.113.10:5001/": @[@"https://203.0.113.10:5001/"],
            @"https://github.io/": @[@"https://github.io/"],
            @"https://xn--bcher-kva.de/": @[@"https://*.xn--bcher-kva.de/"],
        };
        for (NSString *in in scopes) eqs([NSString stringWithFormat:@"scope for %@", in], MSBDWebAppScopeFor(in), scopes[in]);
        eqs(@"no scope for an address not in the start form", MSBDWebAppScopeFor(@"http://example.com/"), nil);
        for (NSString *in in scopes) {
            NSArray *sc = MSBDWebAppScopeFor(in);
            ok([NSString stringWithFormat:@"the start address is inside its scope, and the scope is one the tool may write: %@", in],
               MSBDWebAppScopeContains(sc, in) && MSBDWebAppScopeEntryValid(sc.firstObject));
        }
        NSArray *wiki = @[@"https://*.wikipedia.org/"];
        for (NSString *in in @[@"https://wikipedia.org/", @"https://en.wikipedia.org/wiki/A", @"https://upload.wikipedia.org/x.png", @"https://EN.Wikipedia.org/",
                              @"https://en.wikipedia.org"])
            ok([NSString stringWithFormat:@"inside *.wikipedia.org: %@", in], MSBDWebAppScopeContains(wiki, in));
        for (NSString *out in @[@"https://wikipedia.org.evil.com/", @"https://en.wikipedia.org.evil.com/wiki", @"https://evilwikipedia.org/", @"https://wikipedia.com/",
                               @"http://en.wikipedia.org/", @"https://en.wikipedia.org:8443/", @"https://xn--wkipedia-c2a.org/", @"https://wikipedia.org@evil.com/",
                               @"https://evil.com/wikipedia.org", @"https://evil.com/?u=https://wikipedia.org/", @"not a url", @""])
            ok([NSString stringWithFormat:@"outside *.wikipedia.org: %@", out], !MSBDWebAppScopeContains(wiki, out));
        NSArray *app = @[@"https://example.com/app/"];
        ok(@"a path prefix: inside below it, outside beside it, and the host has no subdomains",
           MSBDWebAppScopeContains(app, @"https://example.com/app/x") && !MSBDWebAppScopeContains(app, @"https://example.com/other")
           && !MSBDWebAppScopeContains(app, @"https://www.example.com/app/x"));
        ok(@"an exact-origin scope with a port: same port only",
           MSBDWebAppScopeContains(@[@"https://203.0.113.10:5001/"], @"https://203.0.113.10:5001/x") && !MSBDWebAppScopeContains(@[@"https://203.0.113.10:5001/"], @"https://203.0.113.10/x"));
        for (NSString *good in @[@"https://*.wikipedia.org/", @"https://example.com:8443/app/", @"https://1.2.3.4/", @"https://*.kt.github.io/", @"https://*.bbc.co.uk/"])
            ok([NSString stringWithFormat:@"scope entry the tool may write: %@", good], MSBDWebAppScopeEntryValid(good));
        for (NSString *bad in @[@"https://*.com/", @"https://*.co.uk/", @"https://*.github.io/", @"http://example.com/", @"https://example.com", @"https://*.Example.com/",
                               @"https://example.com:443/", @"https://example.com/a?b", @"https://a.*.example.com/", @"https://bücher.de/", @"https://example.com:0080/",
                               @"https://*.1.2.3.4/", @"https://localhost/", @"https://example.com/*", @"https://user@example.com/", @"https://example.com#x/"])
            ok([NSString stringWithFormat:@"scope entry refused: %@", bad], !MSBDWebAppScopeEntryValid(bad));

        // ---- identity providers ---------------------------------------------------------------------------------------------------------------
        for (NSString *idp in @[@"accounts.google.com", @"ACCOUNTS.GOOGLE.COM", @"appleid.apple.com", @"login.microsoftonline.com", @"accounts.google.com."])
            ok([NSString stringWithFormat:@"identity provider: %@", idp], MSBDWebAppIsIdentityProvider(idp, nil));
        for (NSString *no in @[@"accounts.google.com.evil.com", @"evilaccounts.google.com", @"google.com", @"accounts.google.co", @"apple.com", @"x.appleid.apple.com",
                              @"аccounts.google.com", @"login.microsoftonline.com.evil.com", @""])
            ok([NSString stringWithFormat:@"not an identity provider: %@", no], !MSBDWebAppIsIdentityProvider(no, nil));
        ok(@"a pack's signInHosts: exact hosts only (no *, no public suffix, no host under one)",
           MSBDWebAppIsIdentityProvider(@"auth.example.com", @[@"auth.example.com"]) && !MSBDWebAppIsIdentityProvider(@"x.auth.example.com", @[@"auth.example.com"])
           && !MSBDWebAppIsIdentityProvider(@"auth.example.com", @[@"*.example.com"]) && !MSBDWebAppIsIdentityProvider(@"com", @[@"com"])
           && !MSBDWebAppIsIdentityProvider(@"auth.example.com", @[@"AUTH.example.com"]) && !MSBDWebAppIsIdentityProvider(@"auth.example.com", (NSArray *)(id)@"auth.example.com"));

        // ---- the fallback table (plan 3.3) --------------------------------------------------------------------------------------------------
        int oss[] = { 14, 15, 16, 17, 18, 19 };
        uint64_t rams[] = { 1900, 2048, 2900, 3800, 5600, 7600, 16000 };
        const char *probeName[] = { "not run", "started", "failed" };
        int cells = 0, bad = 0;
        if (table) printf("iPadOS RAM(MB) probe shared site -> webApps gecko fallback reason\n");
        for (size_t o = 0; o < sizeof oss / sizeof *oss; o++) for (size_t m = 0; m < sizeof rams / sizeof *rams; m++)
        for (int p = 0; p < 3; p++) for (int sh = 0; sh < 2; sh++) for (int si = 0; si < 2; si++) {
            MSBDWebAppEngineChoice got = MSBDWebAppEngineFor(oss[o], rams[m], (MSBDWebAppProbe)p, sh, si), want = Oracle(oss[o], rams[m], (MSBDWebAppProbe)p, sh, si);
            cells++;
            if (got.webApps != want.webApps || got.gecko != want.gecko || got.fallbackOffered != want.fallbackOffered || got.reason != want.reason) {
                bad++; printf("FAIL fallback cell %d / %llu MB / %s / shared %d / site %d\n", oss[o], rams[m], probeName[p], sh, si);
            }
            if (table) printf("%d %llu %s %d %d -> %d %d %d %d\n", oss[o], rams[m], probeName[p], sh, si, got.webApps, got.gecko, got.fallbackOffered, got.reason);
        }
        checks++; if (bad) fails++;
        printf("fallback table: %d cells, %d differ from the plan's 3.3\n", cells, bad);
        MSBDWebAppEngineChoice c;
        c = MSBDWebAppEngineFor(15, 1900, MSBDWebAppProbeStarted, NO, YES);
        ok(@"15.x: Gecko, and never the fallback (even 2 GB, even a listed site)", c.webApps && c.gecko && !c.fallbackOffered && c.reason == 0);
        c = MSBDWebAppEngineFor(15, 7600, MSBDWebAppProbeFailed, NO, NO);
        ok(@"15.x with a failed probe: no web apps (no fallback there)", !c.webApps && !c.gecko && !c.fallbackOffered);
        c = MSBDWebAppEngineFor(16, 1900, MSBDWebAppProbeFailed, NO, NO);
        ok(@"16+, probe failed: WebKit is the only engine (reason 1)", c.webApps && !c.gecko && c.fallbackOffered && c.reason == MSBDWebAppFallbackRuntimeFails);
        c = MSBDWebAppEngineFor(16, 1900, MSBDWebAppProbeStarted, NO, NO);
        ok(@"2 GB without the shared engine: offered (reason 2), Gecko still the default", c.gecko && c.fallbackOffered && c.reason == MSBDWebAppFallbackLowMemory);
        c = MSBDWebAppEngineFor(16, 1900, MSBDWebAppProbeStarted, YES, NO);
        ok(@"2 GB with the shared engine: not offered", c.gecko && !c.fallbackOffered);
        c = MSBDWebAppEngineFor(18, 3800, MSBDWebAppProbeStarted, NO, NO);
        ok(@"4 GB: never for memory", c.gecko && !c.fallbackOffered);
        c = MSBDWebAppEngineFor(17, 2900, MSBDWebAppProbeStarted, NO, NO);
        ok(@"3 GB is not the 2 GB class", c.gecko && !c.fallbackOffered);
        c = MSBDWebAppEngineFor(18, 7600, MSBDWebAppProbeStarted, YES, YES);
        ok(@"a listed site: offered (reason 3)", c.gecko && c.fallbackOffered && c.reason == MSBDWebAppFallbackSiteCompat);
        c = MSBDWebAppEngineFor(14, 4000, MSBDWebAppProbeStarted, NO, NO);
        ok(@"below 15: no web apps", !c.webApps);
        ok(@"the compatibility list is empty today", !MSBDWebAppSiteNeedsWebKit(@"youtube.com") && !MSBDWebAppSiteNeedsWebKit(@""));

        // ---- the Info.plist keys ----------------------------------------------------------------------------------------------------------
        ok(@"our tool writes StartURL, Scope, BlockTrackers", MSBDWebAppSiteModeKeyWritable(@"StartURL") && MSBDWebAppSiteModeKeyWritable(@"Scope") && MSBDWebAppSiteModeKeyWritable(@"BlockTrackers"));
        ok(@"DebugPages is test-only: never written by our tool", MSBDWebAppSiteModeKeyTestOnly(@"DebugPages") && !MSBDWebAppSiteModeKeyWritable(@"DebugPages") && !MSBDWebAppSiteModeKeyWritable(@"Prefs"));
        ok(@"Block Trackers: standard or strict", MSBDWebAppTrackersValid(@"standard") && MSBDWebAppTrackersValid(@"strict") && !MSBDWebAppTrackersValid(@"off") && !MSBDWebAppTrackersValid(@1));

        printf("test-webapprule: %d checks, %d failed\n", checks, fails);
        return fails ? 1 : 0;
    }
}
