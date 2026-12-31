// ChoicePage.h -- the rows of our choice pages (1.8.0): a choice whose options are our own and Apple's ("Native") and other tweaks' ("Third-Party",
// with its developer's page behind a GET button while it is not installed, where there is one), only one of them loaded (common/ExclusiveChoice.h).
// Window Engine (since 1.5.2: the Windows & Multitasking page), Control Center Style (common/CCStyle.h) and Banner Style (common/BannerStyle.h,
// item 2). What each row shows, from the state it is given -- pure, so the Mac test runs every case (tools/test-choicepage.sh);
// MSBRootListController.m's MSBChoiceListController reads the state on the iPad and draws the rows: its groups, its checkmark, its GET button or the
// reason where the checkmark would be.
// A row is a dictionary:
//  - state: 2 it can be picked, 1 it can be picked and runs on its own (an untested engine build, its title says so), 0 greyed and not picked --
//    then url (its GET button: the developer's page) or reason (in grey where the checkmark would be), or neither;
//  - native: in the Native group, else Third-Party; hidden: left off the page (not offered on this iPadOS); title: instead of the plist's.
#pragma once
// (common/Texts.h: a translation, only in the parts Settings loads; everywhere else the text itself)
#ifndef TX
#define TX(english) (english)
#endif
#import <Foundation/Foundation.h>
#include "CCStyle.h"
#include "BannerStyle.h"

#define kMSBDChoiceGetAerial   @"https://github.com/uz-ra"                         // (the GitHub link in Aerial's own Settings bundle)
#define kMSBDChoiceGetZetsu    @"https://dcsyhi1998.github.io/depiction/zetsu"     // (its developer's GitHub-hosted page)
#define kMSBDChoiceGetMilkyWay @"https://akusio.github.io/"                        // (the same)
// BigSurCenter's: its developer's own page (nicho1asdev, on the Havoc repository), whichever repository an installed copy came from.
#define kMSBDChoiceGetBigSurCenter @"https://havoc.app/package/bigsurcenter"

// KeyPilot (Settings > Keyboard > Custom Shortcuts, 1.8.3, KT 6 Nov): wanghuangjie's tweak for shortcuts of your own -- opening apps, window layouts
// (through this tweak's window API, statusbar/WindowAPIRule.h) and URLs -- as the companion for what this tweak leaves out (no custom shortcuts of
// ours). Its row, as the choice pages' third-party rows: "KeyPilot", "by wanghuangjie" under it, and where the checkmark would be an App Store-style
// button -- GET while it is not installed (its developer's page: GitHub Releases today), OPEN once it is (its app, by bundle ID: it has no URL
// scheme). Installed: its app registered (KeyPilot's package brings its app and its tweak; the tweak file alone has nothing to open). OPEN asks
// Settings to open the app; when Settings cannot, SpringBoard opens it if it has it (Darwin kMSBDKeyPilotOpenNote, statusbar/WindowAPI.h
// DMKeyPilotOpenWatch).
#define kMSBDKeyPilotApp       @"com.whj.keypilot.app"
#define kMSBDKeyPilotOpenNote  "com.besiktasliseba.macstatusbar.keypilot.open"
#define kMSBDChoiceGetKeyPilot @"https://github.com/wanghuangjie/KeyPilot/releases"
static inline NSDictionary *MSBDKeyPilotRow(BOOL installed) {
    if (installed) return @{@"title": @"KeyPilot", @"subtitle": TX(@"by wanghuangjie"), @"button": TX(@"OPEN"), @"app": kMSBDKeyPilotApp};
    return @{@"title": @"KeyPilot", @"subtitle": TX(@"by wanghuangjie"), @"button": TX(@"GET"), @"url": kMSBDChoiceGetKeyPilot};
}

static inline NSDictionary *MSBDChoiceRowMake(int state, BOOL native, NSString *title, NSString *reason, NSString *url, BOOL hidden) {
    NSMutableDictionary *r = [NSMutableDictionary dictionaryWithDictionary:@{@"state": @(state), @"native": @(native), @"hidden": @(hidden)}];
    if (title) r[@"title"] = title;
    if (reason) r[@"reason"] = reason;
    if (url) r[@"url"] = url;
    return r;
}
// Window Engine: state as OwnPageState.h's MSBDEngineState (0 not installed, 1 an installed build not tested with us, 2 tested); nameVersion: the
// engine with its package's version ("Aerial 5.1"); Stage Manager: smAvailable (Stage Manager on this iPad, natively or through TrollPad) and
// smVerdict (the engine's check on this build: 1 passed, 0 failed, -1 not checked yet).
static inline NSDictionary *MSBDChoiceEngineRow(NSString *value, int state, NSString *nameVersion, BOOL smAvailable, int smVerdict) {
    if ([value isEqualToString:@"stagemanager"]) {   // (greyed, and why, where it can't run yet; no GET: it is Apple's)
        NSString *reason = smAvailable && smVerdict != 1 ? (smVerdict == 0 ? TX(@"Not Supported Yet") : TX(@"Respring to Check")) : nil;   // (not checked: SpringBoard checks at its start)
        return MSBDChoiceRowMake(state, YES, nil, reason, nil, NO);
    }
    NSDictionary *pages = @{@"aerial": kMSBDChoiceGetAerial, @"zetsu": kMSBDChoiceGetZetsu, @"milkyway": kMSBDChoiceGetMilkyWay};
    NSString *title = state == 1 ? [NSString stringWithFormat:TX(@"%@ (Untested, Runs on Its Own)"), nameVersion ?: value] : nil;   // (never "Recommended": not tested)
    return MSBDChoiceRowMake(state, NO, title, nil, state == 0 ? pages[value] : nil, NO);
}
// Control Center Style: osMajor, our own Control Center's verdict on this build (macVerdict, CCStyleNow.h) and whether this build has it
// (macBuilt), BigSurCenter installed, Status Bar Style Stock (stockBar: Mac greyed, our Control Center runs only with the Mac status bar).
static inline NSDictionary *MSBDChoiceCCStyleRow(NSString *value, int osMajor, int macVerdict, BOOL macBuilt, BOOL bscInstalled, BOOL stockBar) {
    if ([value isEqualToString:@"mac"]) {
        int s = MSBDCCMacRowState(osMajor, macVerdict, macBuilt, stockBar);
        return MSBDChoiceRowMake(s == 0 ? 2 : 0, YES, nil, s == 1 ? TX(@"Not Supported Yet") : s == 2 ? TX(@"Respring to Check") : s == 3 ? TX(@"Needs Mac Status Bar") : nil, nil, NO);
    }
    if ([value isEqualToString:@"bigsurcenter"]) {
        int s = MSBDCCBigSurCenterRowState(osMajor, bscInstalled);
        return MSBDChoiceRowMake(s == 2 ? 2 : 0, NO, nil, nil, s == 0 ? kMSBDChoiceGetBigSurCenter : nil, s < 0);
    }
    return MSBDChoiceRowMake(2, YES, nil, nil, nil, NO);   // (iPadOS's own: always there)
}
// The Native group's footer of the Control Center Style page: why Mac is greyed (nil where it can be picked, or in a build without it).
static inline NSString *MSBDChoiceCCStyleNativeFooter(int osMajor, int macVerdict, BOOL macBuilt, NSString *osVersion, BOOL stockBar) {
    if (!macBuilt) return nil;
    if (osMajor > 18) return [NSString stringWithFormat:TX(@"The Mac Control Center isn't available on iPadOS %d yet."), osMajor];
    if (osMajor >= 15 && stockBar) return TX(@"The Mac Control Center works with the Mac status bar. Set Status Bar Style to Mac to use it.");
    if (macVerdict == -1) return TX(@"Respring once to check the Mac Control Center on this iPadOS version.");
    if (macVerdict == 0) return [NSString stringWithFormat:TX(@"The Mac Control Center isn't supported on iPadOS %@ yet."), osVersion.length ? osVersion : TX(@"(this version)")];
    return nil;
}
// Banner Style: Mac and iPadOS (Native) and Destra (Third-Party), always there (KT 3 Nov: Destra visible as an option); Destra greyed "Not
// Installed" while it is not installed, with no GET: there is no page of its developer's left to get it from (BannerStyle.h).
static inline NSDictionary *MSBDChoiceBannerRow(NSString *value, BOOL destraInstalled) {
    if ([value isEqualToString:@"destra"]) {
        int s = MSBDBannerDestraRowState(destraInstalled);
        return MSBDChoiceRowMake(s == 2 ? 2 : 0, NO, nil, s == 2 ? nil : TX(@"Not Installed"), nil, NO);
    }
    return MSBDChoiceRowMake(2, YES, nil, nil, nil, NO);   // (ours and iPadOS's own: always there)
}
// The Banner Style page's Third-Party footer: Destra installed but switched off in its own settings shows nothing when picked; not installed: what
// it is, and that nothing needs it (GitHub 15: its greyed "Not Installed" row alone made a user ask). nil otherwise.
static inline NSString *MSBDChoiceBannerThirdPartyFooter(BOOL destraInstalled, BOOL destraOwnOn) {
    if (!destraInstalled) return TX(@"Destra is another developer's tweak for Mac-style banners. It is optional: the Mac banners are built in.");
    return destraInstalled && !destraOwnOn ? TX(@"Destra is turned off in its own settings. Turn on Enabled in Settings > Destra to see its banners.") : nil;
}
// The Notifications group's footer on the Status Bar page: where ours appear, that only the chosen style loads, Destra picked but switched off in
// its own settings, and what a respring still has to do (note: MSBDBannerRespringNote, from SpringBoard's word) -- or what it can't (3: the words
// of the pick's own alert, Choicy is needed).
static inline NSString *MSBDChoiceBannerGroupFooter(int style, BOOL destraInstalled, BOOL destraOwnOn, int note) {
    NSMutableString *s = [NSMutableString string];
    if (style == kMSBDBannerMac) [s appendString:TX(@"Banners appear at the top right. ")];
    [s appendString:TX(@"Only the chosen banner style is loaded.")];
    if (style == kMSBDBannerDestra && destraInstalled && !destraOwnOn) [s appendString:TX(@" Destra is turned off in its own settings, so iPadOS's banners are shown.")];
    if (note == 1) [s appendString:TX(@" Destra stays loaded until you respring.")];
    else if (note == 2) [s appendString:TX(@" Destra loads after a respring.")];
    else if (note == 3) [s appendString:TX(@" Install Choicy (or iCleaner Pro) so MacStatusBar&Dock can stop Destra from loading.")];
    return s;
}
