// HomeBarFooter.h -- what the Home Bar switch tells about Stage Manager (304b, 17 Dec 2026). Pure rules (tools/test-homebarfooter.sh runs them on the Mac).
// Why: on an M2 iPad Pro (iPadOS 16.6, Stage Manager) the switch "never showed the bar" (reported 16 Dec). Measured there (304b): iPadOS's Stage Manager makes a home
// bar only for a stage whose window is maximised -- -[SBFullScreenContinuousExposeSwitcherModifier isHomeAffordanceSupportedForAppLayout:] asks
// _isFullScreenAppLayout:, which needs appLayoutContainsAnUnoccludedMaximizedDisplayItem: -- with our engine and with Apple's own layout alike; for a
// window that is not maximised SpringBoard makes no SBHomeGrabberView at all, so there is no pill for the switch to show (and the Dock holds the bottom
// edge there). Where a pill exists -- a window in full screen, a full-screen app, the Lock Screen -- the switch shows and hides it live. So the switch
// says so where Stage Manager can be used, instead of seeming to do nothing.
#pragma once
#import <Foundation/Foundation.h>

// The footer under the Home Bar switch: on an iPad with Stage Manager (MSBDStageManagerAvailable) where the switch is listed (pill state 1 = no home
// bar: no row, no footer), on the iPadOS versions where the rule was measured: 16 (an M2 iPad Pro on 16.6). 17 and 18 are not measured yet: no footer
// there until they are. nil = no footer.
static inline NSString *MSBDHomeBarFooterFor(long osMajor, BOOL stageManager, uint64_t pillState) {
    if (pillState == 1 || osMajor != 16 || !stageManager) return nil;
    return @"With Stage Manager, iPadOS shows the home bar only for a window in full screen.";
}
// Where the footer goes in Settings' main list (15-17, where the switch sits in Apple's block with Bluetooth): the group row the switch is in,
// i.e. the nearest group row (cell type 0) above it. NSNotFound when the row Settings fills in on its own queue (cell type -1, MSBDMLCellTypes) comes
// first -- never read or written -- or when there is no group row above it.
static inline NSInteger MSBDHomeBarFooterGroup(NSArray<NSNumber *> *cellTypes, NSInteger row) {
    if (row == NSNotFound || row <= 0 || row >= (NSInteger)cellTypes.count) return NSNotFound;
    for (NSInteger i = row - 1; i >= 0; i--) {
        long long t = [cellTypes[(NSUInteger)i] longLongValue];
        if (t == -1) return NSNotFound;
        if (t == 0) return i;
    }
    return NSNotFound;
}
// The footer is put on a group only when that group has none of its own (Apple's text is never replaced) or already has ours.
static inline BOOL MSBDHomeBarFooterMayPut(id current, NSString *ours) {
    return ours.length && (!current || ([current isKindOfClass:[NSString class]] && [(NSString *)current isEqualToString:ours]));
}
