// test-webappbadge.m -- Mac test of the pure rules for web app badges, notification permission and notification payloads
// (common/WebAppBadgeRule.h): badge clamp/clear/flag/normalization, the count in front of a page title, which badge source wins,
// the permission state machine (asked once, abort recovery, Clear Website Data without silent re-grant, system sync, prompt kind,
// effective delivery) and cleaned, bounded, traversal-free, in-scope notification payloads.
#import <Foundation/Foundation.h>
#include <string.h>
#include <limits.h>
#include <stdint.h>
#ifdef WB_HEADER   // (test-webappbadge.sh: a made-to-fail copy of WebAppBadgeRule.h)
#include WB_HEADER
#else
#include "../common/WebAppBadgeRule.h"
#endif

static int fails = 0, checks = 0;
static void ok(const char *what, BOOL cond) { checks++; if (!cond) { fails++; printf("FAIL %s\n", what); } }

static BOOL B(long long n, int count, BOOL overflow) {
    MSBDWebAppBadge b = MSBDWebAppBadgeFromNumber(n);
    return b.count == count && (b.overflow ? YES : NO) == (overflow ? YES : NO);
}
static BOOL BU(uint64_t n, int count, BOOL overflow) {
    MSBDWebAppBadge b = MSBDWebAppBadgeFromUnsigned(n);
    return b.count == count && (b.overflow ? YES : NO) == (overflow ? YES : NO);
}
static BOOL T(id title, BOOL found, int count, BOOL overflow) {
    MSBDWebAppBadge b = MSBDWebAppBadgeMake(42, YES);
    BOOL r = MSBDWebAppTitleBadge(title, &b);
    return r == found && (!found || (b.count == count && (b.overflow ? YES : NO) == (overflow ? YES : NO)));
}
static BOOL Clean(id text, NSUInteger mc, NSUInteger mb, NSString *want) {
    NSString *s = MSBDWebAppNotifyCleanText(text, mc, mb);
    return s && [s isEqualToString:want];
}
static BOOL San(id title, id body, id url, id tag, NSString *start, NSArray *scope, NSString *appName,
                NSString *wantTitle, NSString *wantBody, NSString *wantURL, NSString *wantTag) {
    NSString *t = nil, *b = nil, *u = nil, *g = nil;
    BOOL r = MSBDWebAppNotifySanitize(title, body, url, tag, start, scope, appName, &t, &b, &u, &g);
    return r && t && b && u && [t isEqualToString:wantTitle] && [b isEqualToString:wantBody] && [u isEqualToString:wantURL]
        && (wantTag ? (g && [g isEqualToString:wantTag]) : g == nil);
}
static BOOL SRefused(id title, id body, id url, id tag, NSString *start, NSArray *scope) {
    NSString *t = @"x", *b = @"x", *u = @"x", *g = @"x";
    BOOL r = MSBDWebAppNotifySanitize(title, body, url, tag, start, scope, @"Example", &t, &b, &u, &g);
    return !r && t == nil && b == nil && u == nil && g == nil;
}

int main(void) {
    @autoreleasepool {
        // ---- badge value: clamp, clear, flag, unsigned, struct normalization
        ok("number 0 clears", B(0, 0, NO) && MSBDWebAppBadgeIsClear(MSBDWebAppBadgeFromNumber(0)));
        ok("negative numbers clear", B(-1, 0, NO) && B(LLONG_MIN, 0, NO));
        ok("1 to 99 kept", B(1, 1, NO) && B(42, 42, NO) && B(99, 99, NO));
        ok("100 and more clamp to 99 with overflow", B(100, 99, YES) && B(1000000, 99, YES) && B(LLONG_MAX, 99, YES));
        ok("unsigned 64-bit counts including above LLONG_MAX", BU(0, 0, NO) && BU(7, 7, NO) && BU(99, 99, NO)
           && BU(100, 99, YES) && BU((uint64_t)LLONG_MAX + 5ULL, 99, YES) && BU(UINT64_MAX, 99, YES));
        ok("flag badge (no-arg setAppBadge) defaults to 1", MSBDWebAppBadgeEqual(MSBDWebAppBadgeFlag(), MSBDWebAppBadgeMake(1, NO))
           && !MSBDWebAppBadgeIsClear(MSBDWebAppBadgeFlag()));
        ok("Make: negative clears, over max clamps and overflows, only 99 may overflow",
           MSBDWebAppBadgeEqual(MSBDWebAppBadgeMake(-5, YES), MSBDWebAppBadgeClear())
           && MSBDWebAppBadgeMake(150, NO).count == 99 && MSBDWebAppBadgeMake(150, NO).overflow
           && !MSBDWebAppBadgeMake(0, YES).overflow && !MSBDWebAppBadgeMake(5, YES).overflow && MSBDWebAppBadgeMake(99, YES).overflow);
        ok("IsClear normalizes negative hand-made structs", MSBDWebAppBadgeIsClear((MSBDWebAppBadge){ -3, NO })
           && MSBDWebAppBadgeIsClear((MSBDWebAppBadge){ -10, YES }) && MSBDWebAppBadgeIsClear((MSBDWebAppBadge){ 0, YES })
           && !MSBDWebAppBadgeIsClear((MSBDWebAppBadge){ 1, NO }) && !MSBDWebAppBadgeIsClear((MSBDWebAppBadge){ 150, NO }));
        ok("Equal normalizes hand-made structs consistently",
           MSBDWebAppBadgeEqual((MSBDWebAppBadge){ 150, NO }, (MSBDWebAppBadge){ 99, YES })
           && MSBDWebAppBadgeEqual((MSBDWebAppBadge){ -3, YES }, MSBDWebAppBadgeClear())
           && MSBDWebAppBadgeEqual((MSBDWebAppBadge){ 5, YES }, (MSBDWebAppBadge){ 5, NO })
           && !MSBDWebAppBadgeEqual((MSBDWebAppBadge){ 99, NO }, (MSBDWebAppBadge){ 99, YES }));
        ok("badge text: nil when clear, N, 99+ on overflow", MSBDWebAppBadgeText(MSBDWebAppBadgeClear()) == nil
           && [MSBDWebAppBadgeText(MSBDWebAppBadgeFromNumber(1)) isEqualToString:@"1"]
           && [MSBDWebAppBadgeText(MSBDWebAppBadgeFromNumber(42)) isEqualToString:@"42"]
           && [MSBDWebAppBadgeText(MSBDWebAppBadgeFromNumber(99)) isEqualToString:@"99"]
           && [MSBDWebAppBadgeText(MSBDWebAppBadgeFromNumber(100)) isEqualToString:@"99+"]);
        ok("icon number: 0 clears, 1..99 as is, over max 99", MSBDWebAppBadgeIconNumber(MSBDWebAppBadgeClear()) == 0
           && MSBDWebAppBadgeIconNumber(MSBDWebAppBadgeFromNumber(7)) == 7 && MSBDWebAppBadgeIconNumber(MSBDWebAppBadgeFromNumber(100)) == 99
           && MSBDWebAppBadgeIconNumber((MSBDWebAppBadge){ 150, NO }) == 99 && MSBDWebAppBadgeIconNumber((MSBDWebAppBadge){ -3, NO }) == 0);
        ok("text normalizes a hand-made struct", [MSBDWebAppBadgeText((MSBDWebAppBadge){ 150, NO }) isEqualToString:@"99+"]
           && MSBDWebAppBadgeText((MSBDWebAppBadge){ 0, YES }) == nil
           && MSBDWebAppBadgeText((MSBDWebAppBadge){ -3, NO }) == nil);

        // ---- title count: only at the start, matching brackets, ASCII digits, "+" only on a real count
        ok("(3) Inbox: 3", T(@"(3) Inbox", YES, 3, NO));
        ok("[12] Mail: 12", T(@"[12] Mail", YES, 12, NO));
        ok("(99+): 99 with overflow", T(@"(99+)", YES, 99, YES));
        ok("(99+) Inbox: 99 with overflow", T(@"(99+) Inbox", YES, 99, YES));
        ok("(100): clamps to 99+", T(@"(100)", YES, 99, YES));
        ok("(100+): clamps to 99+", T(@"(100+)", YES, 99, YES));
        ok("(99) without plus: 99, no overflow", T(@"(99)", YES, 99, NO));
        ok("(3+) below the cap: 3, no overflow", T(@"(3+)", YES, 3, NO));
        ok("(0) Inbox: found, clear", T(@"(0) Inbox", YES, 0, NO));
        ok("[0]: found, clear", T(@"[0]", YES, 0, NO));
        ok("(0+): not a count", T(@"(0+)", NO, 0, NO));
        ok("(3) alone: 3", T(@"(3)", YES, 3, NO));
        ok("(3)Inbox without a space: 3", T(@"(3)Inbox", YES, 3, NO));
        ok("leading spaces up to 8 before marker accepted, 9 rejected",
           T(@"  (4) Chat", YES, 4, NO)
           && T(@"        (4) Chat", YES, 4, NO)
           && T(@"         (4) Chat", NO, 0, NO));
        ok("first marker wins: (3) (2) Inbox is 3", T(@"(3) (2) Inbox", YES, 3, NO));
        ok("a count later in the title is not a badge", T(@"Inbox (3)", NO, 0, NO) && T(@"Mail [12]", NO, 0, NO) && T(@"Report (2024)", NO, 0, NO));
        ok("mismatched brackets: none", T(@"(3] Inbox", NO, 0, NO) && T(@"[3) Inbox", NO, 0, NO));
        ok("empty brackets: none", T(@"() Inbox", NO, 0, NO) && T(@"[] Inbox", NO, 0, NO));
        ok("spaces, signs or letters inside brackets: none", T(@"( 3 ) Inbox", NO, 0, NO) && T(@"(3a) Inbox", NO, 0, NO)
           && T(@"(1 2) Inbox", NO, 0, NO) && T(@"(-3) Inbox", NO, 0, NO) && T(@"(+3) Inbox", NO, 0, NO));
        ok("nested: none", T(@"((3)) Inbox", NO, 0, NO) && T(@"[(3)] Inbox", NO, 0, NO));
        ok("non-ASCII digits: none", T(@"(３) Inbox", NO, 0, NO) && T(@"(٣) Inbox", NO, 0, NO));
        ok("18 digits parse as more than 99", T(@"(999999999999999999) Inbox", YES, 99, YES));
        ok("19 digits: not a count", T(@"(1234567890123456789) Inbox", NO, 0, NO));
        ok("leading zeros: (007) is 7", T(@"(007) Inbox", YES, 7, NO));
        ok("not a string, nil or empty: none", T(nil, NO, 0, NO) && T(@42, NO, 0, NO) && T(@"", NO, 0, NO));
        { MSBDWebAppBadge b = MSBDWebAppBadgeFromNumber(33); ok("no marker leaves *out clear", !MSBDWebAppTitleBadge(@"Inbox", &b) && b.count == 0 && !b.overflow); }
        ok("NULL out is safe", MSBDWebAppTitleBadge(@"(5) Inbox", NULL) && !MSBDWebAppTitleBadge(@"Inbox", NULL));

        // ---- which badge source wins
        ok("an API call wins over a title count", MSBDWebAppBadgeEqual(MSBDWebAppBadgeEffective(MSBDWebAppBadgeFromNumber(5), YES, MSBDWebAppBadgeFromNumber(9), YES), MSBDWebAppBadgeFromNumber(5)));
        ok("clearAppBadge (API clear) keeps a title count from coming back", MSBDWebAppBadgeIsClear(MSBDWebAppBadgeEffective(MSBDWebAppBadgeClear(), YES, MSBDWebAppBadgeFromNumber(9), YES)));
        ok("no API call: a title count shows", MSBDWebAppBadgeEqual(MSBDWebAppBadgeEffective(MSBDWebAppBadgeClear(), NO, MSBDWebAppBadgeFromNumber(9), YES), MSBDWebAppBadgeFromNumber(9)));
        ok("no API call and no marker: clear, even with a stale title value", MSBDWebAppBadgeIsClear(MSBDWebAppBadgeEffective(MSBDWebAppBadgeClear(), NO, MSBDWebAppBadgeFromNumber(9), NO)));
        ok("no API call, marker 0: clear", MSBDWebAppBadgeIsClear(MSBDWebAppBadgeEffective(MSBDWebAppBadgeClear(), NO, MSBDWebAppBadgeClear(), YES)));

        // ---- permission state machine
        ok("not asked: site sees default, does not deliver, prompts", MSBDWebAppNotifyNotAsked == 0 && !strcmp(MSBDWebAppNotifyPermissionName(MSBDWebAppNotifyNotAsked), "default")
           && !MSBDWebAppNotifyDelivers(MSBDWebAppNotifyNotAsked) && MSBDWebAppNotifyPrompts(MSBDWebAppNotifyNotAsked));
        ok("request from not asked: asking; site still sees default", MSBDWebAppNotifyRequested(MSBDWebAppNotifyNotAsked) == MSBDWebAppNotifyAsking
           && !strcmp(MSBDWebAppNotifyPermissionName(MSBDWebAppNotifyAsking), "default") && !MSBDWebAppNotifyPrompts(MSBDWebAppNotifyAsking) && !MSBDWebAppNotifyDelivers(MSBDWebAppNotifyAsking));
        ok("request while asking: stays asking", MSBDWebAppNotifyRequested(MSBDWebAppNotifyAsking) == MSBDWebAppNotifyAsking);
        ok("allow on the prompt: granted, delivers", MSBDWebAppNotifyAnswered(MSBDWebAppNotifyAsking, YES) == MSBDWebAppNotifyGranted
           && !strcmp(MSBDWebAppNotifyPermissionName(MSBDWebAppNotifyGranted), "granted") && MSBDWebAppNotifyDelivers(MSBDWebAppNotifyGranted) && !MSBDWebAppNotifyPrompts(MSBDWebAppNotifyGranted));
        ok("deny on the prompt: denied", MSBDWebAppNotifyAnswered(MSBDWebAppNotifyAsking, NO) == MSBDWebAppNotifyDenied
           && !strcmp(MSBDWebAppNotifyPermissionName(MSBDWebAppNotifyDenied), "denied") && !MSBDWebAppNotifyDelivers(MSBDWebAppNotifyDenied) && !MSBDWebAppNotifyPrompts(MSBDWebAppNotifyDenied));
        ok("aborted prompt returns Asking to NotAsked without disturbing decided states",
           MSBDWebAppNotifyAborted(MSBDWebAppNotifyAsking) == MSBDWebAppNotifyNotAsked
           && MSBDWebAppNotifyAborted(MSBDWebAppNotifyNotAsked) == MSBDWebAppNotifyNotAsked
           && MSBDWebAppNotifyAborted(MSBDWebAppNotifyGranted) == MSBDWebAppNotifyGranted
           && MSBDWebAppNotifyAborted(MSBDWebAppNotifyDenied) == MSBDWebAppNotifyDenied
           && MSBDWebAppNotifyAborted(77) == MSBDWebAppNotifyNotAsked);
        ok("asked once: granted and denied never prompt again", MSBDWebAppNotifyRequested(MSBDWebAppNotifyGranted) == MSBDWebAppNotifyGranted
           && MSBDWebAppNotifyRequested(MSBDWebAppNotifyDenied) == MSBDWebAppNotifyDenied);
        ok("a late or repeated answer changes nothing", MSBDWebAppNotifyAnswered(MSBDWebAppNotifyNotAsked, NO) == MSBDWebAppNotifyNotAsked
           && MSBDWebAppNotifyAnswered(MSBDWebAppNotifyGranted, NO) == MSBDWebAppNotifyGranted
           && MSBDWebAppNotifyAnswered(MSBDWebAppNotifyDenied, YES) == MSBDWebAppNotifyDenied);
        ok("FromSystem bootstraps missing mirror state cleanly",
           MSBDWebAppNotifyFromSystem(MSBDWebAppSystemAuthAuthorized) == MSBDWebAppNotifyGranted
           && MSBDWebAppNotifyFromSystem(MSBDWebAppSystemAuthProvisional) == MSBDWebAppNotifyGranted
           && MSBDWebAppNotifyFromSystem(MSBDWebAppSystemAuthEphemeral) == MSBDWebAppNotifyGranted
           && MSBDWebAppNotifyFromSystem(MSBDWebAppSystemAuthDenied) == MSBDWebAppNotifyDenied
           && MSBDWebAppNotifyFromSystem(MSBDWebAppSystemAuthNotDetermined) == MSBDWebAppNotifyNotAsked
           && MSBDWebAppNotifyFromSystem(99) == MSBDWebAppNotifyNotAsked);
        ok("PromptKindFor selects system vs in-app vs none",
           MSBDWebAppNotifyPromptKindFor(MSBDWebAppNotifyNotAsked, MSBDWebAppSystemAuthNotDetermined) == MSBDWebAppNotifyPromptSystem
           && MSBDWebAppNotifyPromptKindFor(MSBDWebAppNotifyNotAsked, MSBDWebAppSystemAuthAuthorized) == MSBDWebAppNotifyPromptInApp
           && MSBDWebAppNotifyPromptKindFor(MSBDWebAppNotifyNotAsked, MSBDWebAppSystemAuthProvisional) == MSBDWebAppNotifyPromptInApp
           && MSBDWebAppNotifyPromptKindFor(MSBDWebAppNotifyNotAsked, MSBDWebAppSystemAuthDenied) == MSBDWebAppNotifyPromptNone
           && MSBDWebAppNotifyPromptKindFor(MSBDWebAppNotifyGranted, MSBDWebAppSystemAuthAuthorized) == MSBDWebAppNotifyPromptNone
           && MSBDWebAppNotifyPromptKindFor(MSBDWebAppNotifyDenied, MSBDWebAppSystemAuthAuthorized) == MSBDWebAppNotifyPromptNone
           && MSBDWebAppNotifyPromptKindFor(MSBDWebAppNotifyAsking, MSBDWebAppSystemAuthNotDetermined) == MSBDWebAppNotifyPromptNone);
        ok("570: what the engine keeps for a website: the web app's answer, nothing while there is none, a no for any website outside",
           MSBDWebAppNotifySiteValue(MSBDWebAppNotifyGranted, YES) == 1 && MSBDWebAppNotifySiteValue(MSBDWebAppNotifyDenied, YES) == 2
           && MSBDWebAppNotifySiteValue(MSBDWebAppNotifyNotAsked, YES) == 0 && MSBDWebAppNotifySiteValue(MSBDWebAppNotifyAsking, YES) == 0
           && MSBDWebAppNotifySiteValue(MSBDWebAppNotifyGranted, NO) == 2 && MSBDWebAppNotifySiteValue(MSBDWebAppNotifyNotAsked, NO) == 2);
        ok("EffectiveDelivers requires both Granted and authorized system status",
           MSBDWebAppNotifyEffectiveDelivers(MSBDWebAppNotifyGranted, MSBDWebAppSystemAuthAuthorized)
           && MSBDWebAppNotifyEffectiveDelivers(MSBDWebAppNotifyGranted, MSBDWebAppSystemAuthProvisional)
           && MSBDWebAppNotifyEffectiveDelivers(MSBDWebAppNotifyGranted, MSBDWebAppSystemAuthEphemeral)
           && !MSBDWebAppNotifyEffectiveDelivers(MSBDWebAppNotifyGranted, MSBDWebAppSystemAuthDenied)
           && !MSBDWebAppNotifyEffectiveDelivers(MSBDWebAppNotifyGranted, MSBDWebAppSystemAuthNotDetermined)
           && !MSBDWebAppNotifyEffectiveDelivers(MSBDWebAppNotifyNotAsked, MSBDWebAppSystemAuthAuthorized)
           && !MSBDWebAppNotifyEffectiveDelivers(MSBDWebAppNotifyDenied, MSBDWebAppSystemAuthAuthorized));
        ok("Synced: system Denied always denies; Denied->Authorized in Settings re-grants; NotDetermined forgets unless Asking",
           MSBDWebAppNotifySynced(MSBDWebAppNotifyGranted, MSBDWebAppSystemAuthAuthorized, MSBDWebAppSystemAuthDenied) == MSBDWebAppNotifyDenied
           && MSBDWebAppNotifySynced(MSBDWebAppNotifyDenied, MSBDWebAppSystemAuthDenied, MSBDWebAppSystemAuthAuthorized) == MSBDWebAppNotifyGranted
           && MSBDWebAppNotifySynced(MSBDWebAppNotifyDenied, MSBDWebAppSystemAuthDenied, MSBDWebAppSystemAuthProvisional) == MSBDWebAppNotifyGranted
           && MSBDWebAppNotifySynced(MSBDWebAppNotifyDenied, MSBDWebAppSystemAuthDenied, MSBDWebAppSystemAuthEphemeral) == MSBDWebAppNotifyGranted
           && MSBDWebAppNotifySynced(MSBDWebAppNotifyGranted, MSBDWebAppSystemAuthAuthorized, MSBDWebAppSystemAuthNotDetermined) == MSBDWebAppNotifyNotAsked
           && MSBDWebAppNotifySynced(MSBDWebAppNotifyDenied, MSBDWebAppSystemAuthDenied, MSBDWebAppSystemAuthNotDetermined) == MSBDWebAppNotifyNotAsked);
        ok("Synced after Clear Website Data never silently re-grants NotAsked or overrides in-app Denied",
           MSBDWebAppNotifySynced(MSBDWebAppNotifyCleared(MSBDWebAppNotifyGranted), MSBDWebAppSystemAuthAuthorized, MSBDWebAppSystemAuthAuthorized) == MSBDWebAppNotifyNotAsked
           && MSBDWebAppNotifySynced(MSBDWebAppNotifyNotAsked, MSBDWebAppSystemAuthNotDetermined, MSBDWebAppSystemAuthAuthorized) == MSBDWebAppNotifyNotAsked
           && MSBDWebAppNotifySynced(MSBDWebAppNotifyDenied, MSBDWebAppSystemAuthAuthorized, MSBDWebAppSystemAuthAuthorized) == MSBDWebAppNotifyDenied);
        ok("Synced while Asking: system prompt NotDetermined->Authorized grants, in-app Authorized->Authorized stays Asking, NotDetermined stays Asking",
           MSBDWebAppNotifySynced(MSBDWebAppNotifyAsking, MSBDWebAppSystemAuthNotDetermined, MSBDWebAppSystemAuthAuthorized) == MSBDWebAppNotifyGranted
           && MSBDWebAppNotifySynced(MSBDWebAppNotifyAsking, MSBDWebAppSystemAuthNotDetermined, MSBDWebAppSystemAuthDenied) == MSBDWebAppNotifyDenied
           && MSBDWebAppNotifySynced(MSBDWebAppNotifyAsking, MSBDWebAppSystemAuthNotDetermined, MSBDWebAppSystemAuthNotDetermined) == MSBDWebAppNotifyAsking
           && MSBDWebAppNotifySynced(MSBDWebAppNotifyAsking, MSBDWebAppSystemAuthAuthorized, MSBDWebAppSystemAuthAuthorized) == MSBDWebAppNotifyAsking);
        ok("an unknown system status changes nothing for valid states, clamps invalid states",
           MSBDWebAppNotifySynced(MSBDWebAppNotifyGranted, MSBDWebAppSystemAuthAuthorized, 99) == MSBDWebAppNotifyGranted
           && MSBDWebAppNotifySynced(MSBDWebAppNotifyDenied, MSBDWebAppSystemAuthDenied, -1) == MSBDWebAppNotifyDenied
           && MSBDWebAppNotifySynced(77, MSBDWebAppSystemAuthNotDetermined, 99) == MSBDWebAppNotifyNotAsked);
        ok("clear (Delete Web App / Clear Website Data) forgets the decision", MSBDWebAppNotifyCleared(MSBDWebAppNotifyGranted) == MSBDWebAppNotifyNotAsked
           && MSBDWebAppNotifyCleared(MSBDWebAppNotifyDenied) == MSBDWebAppNotifyNotAsked && MSBDWebAppNotifyCleared(MSBDWebAppNotifyAsking) == MSBDWebAppNotifyNotAsked);
        ok("an unknown state reads as default, never delivers, never prompts, clamps on transitions",
           !strcmp(MSBDWebAppNotifyPermissionName(77), "default") && !MSBDWebAppNotifyDelivers(77) && !MSBDWebAppNotifyPrompts(77)
           && MSBDWebAppNotifyRequested(77) == MSBDWebAppNotifyNotAsked && MSBDWebAppNotifyAnswered(77, YES) == MSBDWebAppNotifyNotAsked);

        // ---- notification text cleaning
        ok("plain text passes", Clean(@"Hello world", 20, 100, @"Hello world"));
        ok("leading, trailing and repeated whitespace collapse", Clean(@"  Hello \n\t  world  ", 40, 200, @"Hello world"));
        ok("control characters become spaces, not glue", Clean(@"a\001b\177c", 20, 100, @"a b c"));
        ok("control/newline/space + combining mark never leaks control, newline, or leading space",
           Clean(@"\001\u0301", 20, 100, @"\u0301")
           && Clean(@"\n\u0301", 20, 100, @"\u0301")
           && Clean(@" \u0301", 20, 100, @"\u0301")
           && Clean(@"\u00A0\u0301", 20, 100, @"\u0301")
           && Clean(@"a\001\u0301b", 20, 100, @"a \u0301b"));
        ok("non-breaking space counts as space", Clean(@"a\u00A0b", 20, 100, @"a b"));
        ok("bidi override removed", Clean(@"Inbox \u202Eevil", 40, 200, @"Inbox evil"));
        ok("bidi isolate and mark removed", Clean(@"\u2066a\u2069\u200Eb", 40, 200, @"ab"));
        ok("zero-width space, BOM, soft hyphen, invisible math and interlinear controls removed",
           Clean(@"a\u200Bb\uFEFFc\u00ADd\u2062e\uFFF9f", 40, 200, @"abcdef"));
        ok("zero-width joiner kept (emoji sequences)", Clean(@"\U0001F469\u200D\U0001F4BB", 10, 100, @"\U0001F469\u200D\U0001F4BB"));
        ok("unpaired surrogate dropped and cannot fuse across hidden characters",
           Clean(([NSString stringWithCharacters:(const unichar[]){ 'a', 0xD800, 'b' } length:3]), 20, 100, @"ab")
           && Clean(([NSString stringWithCharacters:(const unichar[]){ 0xD83D, 0x200B, 0xDE00 } length:3]), 20, 100, @""));
        {
            // Standalone Unicode Tag char (U+E0061) is stripped; England subdivision flag (U+1F3F4 + tags + U+E007F) stays intact.
            const unichar bareTag[4] = { 'a', 0xDB40, 0xDC61, 'b' };
            const unichar engFlag[14] = { 0xD83C, 0xDFF4, 0xDB40, 0xDC67, 0xDB40, 0xDC62, 0xDB40, 0xDC65, 0xDB40, 0xDC6E, 0xDB40, 0xDC67, 0xDB40, 0xDC7F };
            NSString *flagStr = [NSString stringWithCharacters:engFlag length:14];
            ok("standalone Unicode Tag stripped while flag tag sequence kept",
               Clean([NSString stringWithCharacters:bareTag length:4], 20, 100, @"ab")
               && Clean(flagStr, 10, 100, flagStr));
        }
        {
            // Surrogate pair crossing the 256-unit internal chunk boundary stays intact.
            NSMutableString *bound = [[@"" stringByPaddingToLength:255 withString:@"a" startingAtIndex:0] mutableCopy];
            [bound appendString:@"\U0001F600"];
            NSString *cleaned = MSBDWebAppNotifyCleanText(bound, 260, 400);
            ok("surrogate pair across chunk boundary preserved", cleaned.length == 257 && [cleaned hasSuffix:@"\U0001F600"]);
        }
        ok("max characters cuts on composed characters", Clean(@"abcdefghijkl", 5, 100, @"abcde"));
        ok("max UTF-8 bytes cuts before the character that would pass it", Clean(@"a\u00E9\u00E9", 20, 4, @"a\u00E9"));
        ok("max UTF-8 bytes: 3 bytes allows the two-byte character", Clean(@"a\u00E9\u00E9", 20, 3, @"a\u00E9"));
        ok("trailing spaces do not count", Clean(@"abc   ", 3, 100, @"abc"));
        ok("the collapsed space counts towards max characters", Clean(@"ab   cd", 4, 100, @"ab c"));
        ok("emoji counted as one composed character", Clean(@"\U0001F600\U0001F600", 1, 100, @"\U0001F600"));
        ok("nil, non-string, empty caps: empty", Clean(nil, 10, 100, @"") && Clean(@42, 10, 100, @"") && Clean(@"abc", 0, 100, @"") && Clean(@"abc", 10, 0, @""));
        ok("only spaces or hidden characters: empty", Clean(@" \t\n\u200B ", 10, 100, @""));
        ok("exactly at the byte cap fits", Clean(@"\u00E9\u00E9", 10, 4, @"\u00E9\u00E9"));
        ok("long and huge inputs capped cleanly", MSBDWebAppNotifyCleanText([@"" stringByPaddingToLength:5000 withString:@"x" startingAtIndex:0], 10, 20).length == 10
           && MSBDWebAppNotifyCleanText([@"" stringByPaddingToLength:100000 withString:@"\u200B" startingAtIndex:0], 10, 20).length == 0);

        // ---- whose notification it is (570b): the engine's "host" or "host:port"
        NSArray *all = @[@"https://*.example.com/"], *one = @[@"https://chat.example.com/"], *folder = @[@"https://example.com:8443/app/"];
#define FROM(sc, s) MSBDWebAppNotifySourceInScope(sc, (id)(s))
        ok("the web app's own website, and one below it", FROM(all, @"example.com") && FROM(all, @"chat.example.com") && FROM(all, @"a.b.example.com") && FROM(one, @"chat.example.com"));
        ok("written out: 443; big letters; a name in letters of its own", FROM(all, @"example.com:443") && FROM(all, @"Chat.Example.COM") && FROM(@[@"https://*.xn--bcher-kva.example/"], @"b\u00fccher.example"));
        ok("another website, one that only ends or begins alike", !FROM(all, @"login.test") && !FROM(all, @"notexample.com") && !FROM(all, @"example.com.login.test") && !FROM(one, @"example.com") && !FROM(one, @"a.chat.example.com"));
        ok("the port counts, the folder does not", FROM(folder, @"example.com:8443") && !FROM(folder, @"example.com") && !FROM(all, @"example.com:8443"));
        ok("nobody, and what is no host and port", !FROM(all, nil) && !FROM(all, @"") && !FROM(all, @42) && !FROM(all, @":443") && !FROM(all, @"example.com:") && !FROM(all, @"example.com:x") && !FROM(all, @"example.com:443:443")
           && !FROM(all, @"example.com:0443443") && !FROM(all, @"https://example.com") && !FROM(all, @"example.com/") && !FROM(all, @"login.test/.example.com") && !FROM(all, @"a@example.com") && !FROM(all, @"login.test#.example.com")
           && !FROM(all, @" example.com") && !FROM(all, @"example.com\n") && !FROM(all, [@"" stringByPaddingToLength:600 withString:@"a.example.com" startingAtIndex:0]));
        ok("no scope, an odd one, one without https", !FROM(nil, @"example.com") && !FROM((id)@"https://example.com/", @"example.com") && !FROM(@[@42], @"example.com") && !FROM(@[@"http://example.com:443/"], @"example.com"));

        // ---- payload sanitization
        NSArray *scope = @[@"https://*.example.com/"];
        NSString *start = @"https://example.com/";
        ok("a normal notification keeps its fields", San(@"Hello\nWorld", @"  Body\001text ", @"https://example.com/page?x=1#top", @" msg ", start, scope, @"Example",
                                                         @"Hello World", @"Body text", @"https://example.com/page?x=1#top", @"msg"));
        ok("subdomain URL inside the scope is kept", San(@"T", @"B", @"https://mail.example.com/inbox", nil, start, scope, @"Example",
                                                         @"T", @"B", @"https://mail.example.com/inbox", nil));
        ok("http URL falls back to the start address", San(@"T", @"B", @"http://example.com/page", nil, start, scope, @"Example", @"T", @"B", start, nil));
        ok("javascript URL falls back", San(@"T", @"B", @"javascript:alert(1)", nil, start, scope, @"Example", @"T", @"B", start, nil));
        ok("another site falls back", San(@"T", @"B", @"https://evil.com/", nil, start, scope, @"Example", @"T", @"B", start, nil));
        ok("look-alike host falls back", San(@"T", @"B", @"https://example.com.evil.com/", nil, start, scope, @"Example", @"T", @"B", start, nil));
        ok("host without the subdomain dot falls back", San(@"T", @"B", @"https://notexample.com/", nil, start, scope, @"Example", @"T", @"B", start, nil));
        ok("user name in the URL falls back", San(@"T", @"B", @"https://user@example.com/", nil, start, scope, @"Example", @"T", @"B", start, nil)
           && San(@"T", @"B", @"https://user:pw@example.com/", nil, start, scope, @"Example", @"T", @"B", start, nil)
           && San(@"T", @"B", @"https://@example.com/", nil, start, scope, @"Example", @"T", @"B", start, nil));
        ok("control, whitespace, backslash or hidden bidi in the URL falls back", San(@"T", @"B", @"https://example.com/a\001b", nil, start, scope, @"Example", @"T", @"B", start, nil)
           && San(@"T", @"B", @"https://example.com/a b", nil, start, scope, @"Example", @"T", @"B", start, nil)
           && San(@"T", @"B", @"https://example.com/a\\b", nil, start, scope, @"Example", @"T", @"B", start, nil)
           && San(@"T", @"B", @"https://example.com/a\u202Eb", nil, start, scope, @"Example", @"T", @"B", start, nil));
        ok("raw URL character pre-check rejects controls, whitespace, backslash and hidden chars directly",
           MSBDWebAppNotifyURLCharsOK(@"https://example.com/page?x=1#top")
           && !MSBDWebAppNotifyURLCharsOK(@"")
           && !MSBDWebAppNotifyURLCharsOK(@"https://example.com/a\001b")
           && !MSBDWebAppNotifyURLCharsOK(@"https://example.com/a b")
           && !MSBDWebAppNotifyURLCharsOK(@"https://example.com/a\\b")
           && !MSBDWebAppNotifyURLCharsOK(@"https://example.com/a\u202Eb"));
        {
            NSArray *pathScope = @[@"https://example.com/app/"];
            NSString *pathStart = @"https://example.com/app/";
            ok("path traversal dot-segments and encoded backslash fall back on path-scoped apps",
               San(@"T", @"B", @"https://example.com/app/ok", nil, pathStart, pathScope, @"App", @"T", @"B", @"https://example.com/app/ok", nil)
               && San(@"T", @"B", @"https://example.com/app/../secret", nil, pathStart, pathScope, @"App", @"T", @"B", pathStart, nil)
               && San(@"T", @"B", @"https://example.com/app/%2e%2e/secret", nil, pathStart, pathScope, @"App", @"T", @"B", pathStart, nil)
               && San(@"T", @"B", @"https://example.com/app/%2E%2E%2Fsecret", nil, pathStart, pathScope, @"App", @"T", @"B", pathStart, nil)
               && San(@"T", @"B", @"https://example.com/app/./page", nil, pathStart, pathScope, @"App", @"T", @"B", pathStart, nil)
               && San(@"T", @"B", @"https://example.com/app/%5csecret", nil, pathStart, pathScope, @"App", @"T", @"B", pathStart, nil));
        }
        NSString *longURL = [@"https://example.com/" stringByPaddingToLength:kMSBDWebAppNotifyURLMaxBytes + 1 withString:@"a" startingAtIndex:0];
        NSString *utf8LongURL = [@"https://example.com/" stringByPaddingToLength:1000 withString:@"\u4E2D" startingAtIndex:0];
        ok("an over-long URL (ASCII or multi-byte UTF-8) falls back",
           San(@"T", @"B", longURL, nil, start, scope, @"Example", @"T", @"B", start, nil)
           && San(@"T", @"B", utf8LongURL, nil, start, scope, @"Example", @"T", @"B", start, nil));
        ok("nil, non-string or empty URL falls back", San(@"T", @"B", nil, nil, start, scope, @"Example", @"T", @"B", start, nil)
           && San(@"T", @"B", @42, nil, start, scope, @"Example", @"T", @"B", start, nil)
           && San(@"T", @"B", @"", nil, start, scope, @"Example", @"T", @"B", start, nil));
        ok("empty title uses the app's name", San(@"", @"B", nil, nil, start, scope, @"Example", @"Example", @"B", start, nil));
        ok("nil or non-string title uses the app's name", San(nil, @"B", nil, nil, start, scope, @"Example", @"Example", @"B", start, nil)
           && San(@42, @"B", nil, nil, start, scope, @"Example", @"Example", @"B", start, nil));
        ok("empty title and no app name: Web App", San(@"", nil, nil, nil, start, scope, nil, @"Web App", @"", start, nil)
           && San(@" \u200B ", nil, nil, nil, start, scope, @"", @"Web App", @"", start, nil));
        ok("title is capped and cleaned", San(([@"x" stringByPaddingToLength:200 withString:@"x" startingAtIndex:0]), nil, nil, nil, start, scope, @"Example",
                                              ([@"x" stringByPaddingToLength:kMSBDWebAppNotifyTitleMaxChars withString:@"x" startingAtIndex:0]), @"", start, nil));
        ok("body is capped", San(@"T", ([@"y" stringByPaddingToLength:900 withString:@"y" startingAtIndex:0]), nil, nil, start, scope, @"Example",
                                  @"T", ([@"y" stringByPaddingToLength:kMSBDWebAppNotifyBodyMaxChars withString:@"y" startingAtIndex:0]), start, nil));
        ok("tag is cleaned, capped, empty becomes nil", San(@"T", nil, nil, @" a\tb ", start, scope, @"Example", @"T", @"", start, @"a b")
           && San(@"T", nil, nil, @"", start, scope, @"Example", @"T", @"", start, nil)
           && San(@"T", nil, nil, @42, start, scope, @"Example", @"T", @"", start, nil)
           && San(@"T", nil, nil, ([@"z" stringByPaddingToLength:100 withString:@"z" startingAtIndex:0]), start, scope, @"Example", @"T", @"",
                  start, ([@"z" stringByPaddingToLength:kMSBDWebAppNotifyTagMaxChars withString:@"z" startingAtIndex:0])));
        ok("an invalid, credentialed, over-long or out-of-scope start address is refused",
           SRefused(@"T", @"B", @"https://example.com/x", nil, @"http://example.com/", scope)
           && SRefused(@"T", @"B", @"https://example.com/x", nil, @"https://evil.com/", scope)
           && SRefused(@"T", @"B", @"https://example.com/x", nil, @"https://user:pw@example.com/", scope)
           && SRefused(@"T", @"B", @"https://example.com/x", nil, longURL, scope)
           && SRefused(@"T", @"B", @"https://example.com/x", nil, @"https://example.com/app/../x", @[@"https://example.com/app/"])
           && SRefused(@"T", @"B", @"https://example.com/x", nil, start, nil)
           && SRefused(@"T", @"B", @"https://example.com/x", nil, nil, scope));
        ok("one of several scope entries matches", San(@"T", @"B", @"https://other.org:8443/x", nil, start, @[@"https://*.example.com/", @"https://other.org:8443/"], @"Example",
                                                       @"T", @"B", @"https://other.org:8443/x", nil));
        ok("an http tap address is refused even when a scope entry is http", San(@"T", @"B", @"http://example.com/x", nil, start, @[@"https://example.com/", @"http://example.com/"], @"Example",
                                                                                   @"T", @"B", start, nil));
        ok("the port is part of the scope match", San(@"T", @"B", @"https://other.org:8443/x", nil, @"https://other.org:8443/", @[@"https://other.org:8443/"], @"Other",
                                                      @"T", @"B", @"https://other.org:8443/x", nil)
           && San(@"T", @"B", @"https://other.org/x", nil, @"https://other.org:8443/", @[@"https://other.org:8443/"], @"Other",
                  @"T", @"B", @"https://other.org:8443/", nil));
        ok("NULL out pointers are safe", MSBDWebAppNotifySanitize(@"T", @"B", nil, nil, start, scope, @"Example", NULL, NULL, NULL, NULL)
           && !MSBDWebAppNotifySanitize(@"T", @"B", nil, nil, @"https://evil.com/", scope, @"Example", NULL, NULL, NULL, NULL));

        printf("test-webappbadge: %d checks, %d failed\n", checks, fails);
        return fails ? 1 : 0;
    }
}
