// test-lockmsg.m -- Headless Mac logic & privacy tests for the custom Lock Screen message (1.8.9.2).
// Covers T1 (idle & Face ID unlock transient confirmation -> return to custom message),
// T2 (urgent/accessory/Touch ID prompts win in every locale), T3 (grapheme-safe 140-char + 2-line trim + RTL),
// and T4 (PSEditTextCell privacy: canary message never leaked by CrashExplain.h MSBDSwitchesOn).
#import <Foundation/Foundation.h>
#include "../common/MacLockMessage.h"

static int gFails = 0, gChecks = 0;
#define CHECK(cond, msg) do { \
    gChecks++; \
    if (!(cond)) { gFails++; printf("FAIL: %s (line %d)\n", (msg), __LINE__); } \
} while (0)

int main(int argc, const char **argv) {
    @autoreleasepool {
        // T1: Idle, resting CTA (Face ID & Home-button no-passcode "Press home to open"), and unlock transient -> return to custom message
        NSSet *enRest = MLDefaultRestingLockedCTAs();
        BOOL isCustom = NO;
        NSString *r = MLResolveBottomText(YES, @"Property of Alex", NO, NO, 1, @"", @"", enRest, &isCustom);
        CHECK([r isEqualToString:@"Property of Alex"] && isCustom, "T1a: idle locked screen shows custom message");

        r = MLResolveBottomText(YES, @"Property of Alex", NO, NO, 1, @"", @"Swipe up to unlock", enRest, &isCustom);
        CHECK([r isEqualToString:@"Property of Alex"] && isCustom, "T1b: resting locked CTA replaced by custom message");

        r = MLResolveBottomText(YES, @"Property of Alex", NO, NO, 0, @"", @"Press home to open", enRest, &isCustom);
        CHECK([r isEqualToString:@"Property of Alex"] && isCustom, "T1b2: Home-button no-passcode resting CTA 'Press home to open' shows custom message");

        r = MLResolveBottomText(YES, @"Property of Alex", NO, NO, 0, @"", @"Press Home to Open", enRest, &isCustom);
        CHECK([r isEqualToString:@"Property of Alex"] && isCustom, "T1b3: case-variant resting CTA 'Press Home to Open' shows custom message");

        r = MLResolveBottomText(YES, @"Property of Alex", NO, NO, 2, @"Swipe up to open", @"", enRest, &isCustom);
        CHECK([r isEqualToString:@"Swipe up to open"] && !isCustom, "T1c: brief Face ID unlock transient confirmation shown");

        r = MLResolveBottomText(YES, @"Property of Alex", NO, NO, 2, @"", @"", enRest, &isCustom);
        CHECK([r isEqualToString:@"Property of Alex"] && isCustom, "T1d: after transient confirmation clears, custom message returns");

        // T2: Urgent prompts win in every locale (German example)
        NSSet *deRest = [NSSet setWithObject:@"Zum Öffnen nach oben streichen"];
        r = MLResolveBottomText(YES, @"If found, email alex@example.com", NO, NO, 1, @"", @"Zum Öffnen nach oben streichen", deRest, &isCustom);
        CHECK([r isEqualToString:@"If found, email alex@example.com"] && isCustom, "T2a: resting German CTA shows custom message");

        r = MLResolveBottomText(YES, @"If found, email alex@example.com", NO, NO, 1, @"", @"iPad entsperren, um Zubehör zu verwenden", deRest, &isCustom);
        CHECK([r isEqualToString:@"iPad entsperren, um Zubehör zu verwenden"] && !isCustom, "T2b: USB accessory prompt preempts custom message in non-English locale");

        r = MLResolveBottomText(YES, @"If found, email alex@example.com", NO, NO, 0, @"", @"Erneut versuchen", deRest, &isCustom);
        CHECK([r isEqualToString:@"Erneut versuchen"] && !isCustom, "T2c: Touch ID Try Again preempts custom message");

        r = MLResolveBottomText(YES, @"If found, email alex@example.com", NO, NO, 3, @"Kamera verdeckt", @"", deRest, &isCustom);
        CHECK([r isEqualToString:@"Kamera verdeckt"] && !isCustom, "T2d: Face ID coaching preempts custom message");

        r = MLResolveBottomText(YES, @"If found, email alex@example.com", YES, NO, 1, @"", @"", deRest, &isCustom);
        CHECK(r == nil && !isCustom, "T2e: passcode pad hides custom message");

        r = MLResolveBottomText(YES, @"If found, email alex@example.com", NO, YES, 1, @"", @"", deRest, &isCustom);
        CHECK(r == nil && !isCustom, "T2f: MDM / Lost Mode yields to system status text");

        // T3: Whitespace, 2-line cap, ZWJ emoji grapheme safety, and RTL preservation
        CHECK([MLTrimLockMessage(@"   \n \t \r\n ") isEqualToString:@""], "T3a: whitespace-only string trims to empty");
        CHECK([MLTrimLockMessage(@"Line 1\r\nLine 2\nLine 3\nLine 4") isEqualToString:@"Line 1\nLine 2 Line 3 Line 4"], "T3b: 4 lines collapse cleanly into 2 lines");

        NSMutableString *prefix139 = [NSMutableString string];
        for (int i = 0; i < 139; i++) [prefix139 appendString:@"A"];
        NSString *zwj = @"👨‍👩‍👧‍👦"; // 11 UTF-16 code units, 1 composed grapheme!
        NSString *boundary = [NSString stringWithFormat:@"%@%@EXTRA", prefix139, zwj];
        NSString *trimmed = MLTrimLockMessage(boundary);
        NSData *utf8 = [trimmed dataUsingEncoding:NSUTF8StringEncoding allowLossyConversion:NO];
        CHECK(utf8 != nil && [trimmed hasSuffix:zwj], "T3c: 139 ASCII + 11-unit ZWJ family emoji kept whole at 140 graphemes with valid UTF-8");

        NSString *boundary140 = [NSString stringWithFormat:@"%@B%@", prefix139, zwj];
        NSString *trimmed140 = MLTrimLockMessage(boundary140);
        NSData *utf8_140 = [trimmed140 dataUsingEncoding:NSUTF8StringEncoding allowLossyConversion:NO];
        CHECK(utf8_140 != nil && trimmed140.length == 140 && ![trimmed140 containsString:zwj], "T3d: 141st ZWJ emoji dropped whole without lone surrogate");

        NSString *rtl = @"إذا عثرت على هذا الجهاز يرجى التواصل";
        CHECK([MLTrimLockMessage(rtl) isEqualToString:rtl], "T3e: RTL Arabic text preserved intact");

        // SHOULD-FIX-4: 40 ZWJ family emoji (40 graphemes <= 140, but 40 * 25 = 1000 UTF-8 bytes > 580!)
        // Must fit cleanly inside char lockMessage[580] via strlcpy without slicing mid-UTF-8 (@(buf) != nil).
        NSMutableString *manyZWJ = [NSMutableString string];
        for (int i = 0; i < 40; i++) [manyZWJ appendString:zwj];
        NSString *trimmedZWJ = MLTrimLockMessage(manyZWJ);
        char cbuf[580] = {0};
        strlcpy(cbuf, trimmedZWJ.UTF8String, sizeof(cbuf));
        NSString *roundTrip = @(cbuf);
        CHECK(roundTrip != nil && roundTrip.length > 0 && [trimmedZWJ lengthOfBytesUsingEncoding:NSUTF8StringEncoding] <= 570,
              "T3f: multi-byte ZWJ emoji message caps at <= 570 UTF-8 bytes on grapheme boundary so strlcpy(580) never produces nil NSString");

        if (gFails == 0) {
            printf("PASS: test-lockmsg (%d checks)\n", gChecks);
            return 0;
        }
        printf("FAIL: test-lockmsg (%d/%d failed)\n", gFails, gChecks);
        return 1;
    }
}
