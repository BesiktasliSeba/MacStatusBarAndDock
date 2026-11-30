// MacLockMessage.h -- Custom Lock Screen Message grapheme-safe trimmer & locale-independent prompt precedence (1.8.9.2).
// Foundation-only header shared by MacLockScreen.x, MSBMacLockScreenController.m, and tools/test-lockmsg.m.
#pragma once
#import <Foundation/Foundation.h>

#define MLS_KEY_SHOW_MESSAGE @"showLockMessage"
#define MLS_KEY_MESSAGE      @"lockMessage"
#define MLS_MAX_MESSAGE_CHARS 140
#define MLS_MAX_MESSAGE_UTF8_BYTES 570

// Trims leading/trailing whitespace, normalizes CRLF, collapses >2 lines into 2 lines,
// and truncates safely at <= 140 composed character sequences AND <= 570 UTF-8 bytes
// (so strlcpy into MLSettings.lockMessage[580] never slices a multi-byte UTF-8 codepoint).
static inline NSString *MLTrimLockMessage(NSString *raw) {
    if (![raw isKindOfClass:[NSString class]] || !raw.length) return @"";
    NSString *norm = [[raw stringByReplacingOccurrencesOfString:@"\r\n" withString:@"\n"]
                      stringByReplacingOccurrencesOfString:@"\r" withString:@"\n"];
    NSArray<NSString *> *parts = [norm componentsSeparatedByString:@"\n"];
    NSMutableArray<NSString *> *nonEmpty = [NSMutableArray array];
    for (NSString *p in parts) {
        NSString *t = [p stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        if (t.length) [nonEmpty addObject:t];
    }
    if (!nonEmpty.count) return @"";

    NSString *twoLine = nil;
    if (nonEmpty.count == 1) {
        twoLine = nonEmpty[0];
    } else {
        NSString *rest = [[nonEmpty subarrayWithRange:NSMakeRange(1, nonEmpty.count - 1)] componentsJoinedByString:@" "];
        twoLine = [NSString stringWithFormat:@"%@\n%@", nonEmpty[0], rest];
    }

    __block NSUInteger count = 0;
    __block NSUInteger utf8Bytes = 0;
    __block NSUInteger cutUTF16 = twoLine.length;
    [twoLine enumerateSubstringsInRange:NSMakeRange(0, twoLine.length)
                                options:NSStringEnumerationByComposedCharacterSequences
                             usingBlock:^(NSString *sub, NSRange subRange, NSRange enclosingRange, BOOL *stop) {
        count++;
        utf8Bytes += [sub lengthOfBytesUsingEncoding:NSUTF8StringEncoding];
        if (count > MLS_MAX_MESSAGE_CHARS || utf8Bytes > MLS_MAX_MESSAGE_UTF8_BYTES) {
            cutUTF16 = subRange.location;
            *stop = YES;
        }
    }];
    if (cutUTF16 < twoLine.length) {
        twoLine = [[twoLine substringToIndex:cutUTF16] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    }
    return twoLine;
}

static inline NSSet<NSString *> *MLDefaultRestingLockedCTAs(void) {
    return [NSSet setWithObjects:
            @"Swipe up to unlock",
            @"Press home to unlock",
            @"Swipe up to open",
            @"Press home to open",
            nil];
}

static inline BOOL MLIsRestingLockedCTA(NSString *cta, NSSet<NSString *> *restingLockedCTAs) {
    if (!cta.length || !restingLockedCTAs.count) return NO;
    if ([restingLockedCTAs containsObject:cta]) return YES;
    for (NSString *cand in restingLockedCTAs) {
        if ([cand isKindOfClass:[NSString class]] && [cand caseInsensitiveCompare:cta] == NSOrderedSame) return YES;
    }
    return NO;
}

// Locale-independent bottom Lock Screen text precedence:
// Any urgent / biometric coaching / transient unlock confirmation / non-resting system CTA strictly preempts customText.
static inline NSString *MLResolveBottomText(BOOL customEnabled,
                                            NSString *customTrimmed,
                                            BOOL passcodeUp,
                                            BOOL lostModeOrMDMText,
                                            NSInteger proudLockState,
                                            NSString *transientSubtitle,
                                            NSString *footerCTA,
                                            NSSet<NSString *> *restingLockedCTAs,
                                            BOOL *outIsCustom) {
    if (outIsCustom) *outIsCustom = NO;
    if (passcodeUp || lostModeOrMDMText) return nil;

    NSString *trans = [transientSubtitle isKindOfClass:[NSString class]]
        ? [transientSubtitle stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] : @"";
    if (trans.length > 0) {
        // Covers Face ID camera covered / coaching, brief "Swipe up to open" confirmation on unlock, and accessory prompts.
        return trans;
    }

    NSString *cta = [footerCTA isKindOfClass:[NSString class]]
        ? [footerCTA stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] : @"";

    if (proudLockState > 2 && cta.length > 0) {
        return cta;
    }

    if (cta.length > 0 && !MLIsRestingLockedCTA(cta, restingLockedCTAs)) {
        // Non-resting CTA in any locale (e.g., Touch ID "Try Again", USB accessory prompt, restart passcode notice).
        return cta;
    }

    if (customEnabled && customTrimmed.length > 0) {
        if (outIsCustom) *outIsCustom = YES;
        return customTrimmed;
    }

    return cta.length > 0 ? cta : nil;
}
