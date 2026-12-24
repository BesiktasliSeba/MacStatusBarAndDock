#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <dlfcn.h>
#import <notify.h>
#include "../../common/Ext15Engine.h"   // (the engine word, for the Extend to External Display switch)
#include "../../common/PointerCross.h"   // (Arrangement: its key and its four words)
#if MSBD_EXT15
#include "../../common/TVDesktopScale.h"   // (... and the desktop's sizes, Larger Text ... More Space)
#endif
#import <unistd.h>
#import <objc/message.h>
#import <sys/sysctl.h>
#import <Preferences/PSSpecifier.h>
#import <Preferences/PSListItemsController.h>
#import <Preferences/PSTableCell.h>
#import "MSBRootListController.h"
#import "../../common/LineSwitch.h"
#import "../../common/SliderCells.h"   // (our slider rows: value labels that fit, live sliders; shared with the Dock page)
#import "MSBAcknowledgementsController.h"   // (Acknowledgements, 1.8.5: KeyPilot)
#import "MSBOptimizePerformanceController.h"   // (Optimize Performance & Memory Monitor, 1.8.9.2)
#import "MSBAppSizesController.h"   // (App Window Sizes, 1.8.8: the Windows & Multitasking row's value)
NSString *MSBMacLockScreenValue(void);   // (Mac Lock Screen, 1.8.9: the Lock Screen group's row value, MSBMacLockScreenController.m)
#import "../../common/SettingsRoot.h"
#import "MSBSettingsStack.h"   // (291h ADD 3: the Web Apps page as the stack's top entry, itself on 15-17, inside its hosting controller on 18)
#import "../../common/AppleMultitasking.h"   // (Apple's multitasking settings on the Windows & Multitasking page, 1.6.0: AppleMultitaskingTable.h)
#import "../../common/EngineBuilds.h"
#import "../../common/StageManagerAvailable.h"
#import "../../common/DesktopCheck.h"   // (Show Desktop Icons on iPadOS 17+: SpringBoard's check of the Home Screen parts the desktop uses)
#import "../../common/OtherTweaks.h"   // (Single Mute showing the mute icon: said under the Audio group)
#import "../SMSwitchOn.h"   // (DMSMConsentFrom: the stored Stage Manager answers, read as SpringBoard reads them)
#import "../../common/MenuBarSize.h"   // (Menu Bar Size, 1.7.3: the stored value read as SpringBoard reads it)
#import "../../common/DesktopIconSize.h"   // (the desktop's Icon Size, 1.7.5: its range, steps and the size in force, as SpringBoard reads them)
#import "../../common/DesktopAppCorner.h"   // (the desktop's App Icon Corner Radius, 1.7.9: its steps, the Home Screen's shape SpringBoard published)
#import "../../common/PrewarmArmed.h"   // (Prewarm Apps, 1.7.7: offered only where the prewarm block in dasd is armed)
#import "../../common/PrewarmDefault.h"   // (Prewarm Apps, 1.7.7: never set, off on a 2 GB iPad and on with more, as SpringBoard reads it)
#import "../../common/TailspinGuard.h"   // (Keep Tailspin Off, 1.7.9: never set, on with 2 GB; offered where the helper found it does something)
#import "../../common/OwnPageState.h"   // (1.7.9: the conditions and rows this page leaves out, shared with the Settings search -- OwnPageRows.h)
#import "../../common/CCStyleNow.h"   // (Control Center Style, 1.8.0: the rule and what it is given; the choices' table, ExclusiveChoice.h)
#import "../../common/ChoicePage.h"   // (1.8.0: what each row of a choice page shows -- Window Engine, Control Center Style, Banner Style)
#import "../../common/BannerStyleNow.h"   // (Banner Style, 1.8.0 item 2: the rule and what it is given -- Mac, iPadOS or Destra)
#import "../../common/WindowSize.h"   // (Window Size, 1.8.0 item 4: the stored text read as SpringBoard reads it; Default is never written)
#import "../../common/DisplayRowStore.h"   // (Settings > Desktop > Displays, 1.8.7: the displays SpringBoard remembers, their rows and the one writer of a display's change)
#import "../../common/CCLayout.h"   // (Control Center Size, 1.8.0: the slider's value never set -- ours 1, BigSurCenter's 0.82 -- as SpringBoard reads it)
#import "../../common/LockFirstPageRule.h"   // (Fix View to First Page and the desktop View menu's Settings sync, 1.8.9.4)
#include "../../common/ShowResizeHandlesRule.h"   // (Settings > Windows & Multitasking > Resize Handles > Show Resize Handles, 1.8.9.5)
#include "../HomeAway.h"   // (Home Minimizes Windows + Adapt to Trackpad & Mouse row rules, 1.8.9.6 H68: DMHomeAwayRowFor, DMHomeAdaptRowFor)
#import "../../common/InputDevices.h"   // (... with the trackpad or mouse SpringBoard publishes: MSBDPointerAttached, MSBD_POINTER_CHANGED)
#ifndef DM_FEATURE_MARK
#define DM_FEATURE_MARK(name) do { static const char *const dmFeatureMark = "msbd-feature:" name; __asm__ volatile("" :: "r"(dmFeatureMark)); } while (0)
#endif
@interface PSListController (MSBURL)
- (void)handleURL:(NSDictionary *)url withCompletion:(id)completion;   // (Settings' link to a place on a page: -handleURL:withCompletion: below)
@end

// The "Apps" row in the plist uses AltList's app picker (ATLApplicationListMultiSelectionController). That
// class only exists once AltList's library is loaded, and this bundle is not linked against it, so load it
// as soon as the bundle is loaded, before Settings looks the class up. App Window Sizes' Add App (1.8.8) looks up AltList's single-app picker
// (ATLApplicationListSelectionController) the same way, by name, after this load (MSBAppSizesController.m).
#include "../../common/WebAppsRule.h"   // (1.9.0 WA3: MSBD_WEBAPPS_SHIPPED -- the Web Apps row and its link, MSBWebAppsController.m)
#if MSBD_WEBAPPS_SHIPPED
extern void MSBWebAppsTakeLinkPath(NSString *path);
#endif
__attribute__((constructor)) static void MSBLoadAltList(void) {
	dlopen("/var/jb/Library/Frameworks/AltList.framework/AltList", RTLD_NOW);
}


// ---- Engine exclusivity (2026-09-24, "Option A"): picking a Window Engine here makes the OTHER engines truly not load. An engine's own "Enabled"
// switch is not enough: its library still loads into SpringBoard and hooks it, and two windowing tweaks loaded together can break Full Screen mirroring
// over AirPlay/HDMI. The package depends on Choicy (or iCleaner Pro), and whichever is installed does the actual not-loading:
//  - Choicy: its global "denied tweaks" list (globalDeniedTweaks in /var/jb/var/mobile/Library/Preferences/com.opa334.choicyprefs.plist, a plain file
//    owned by mobile that Choicy's own settings write the same way, then post com.opa334.choicyprefs/ReloadPrefs). The format is the same in Choicy
//    1.4.7 .. 1.5.4 (checked in its source: only 1.4 renamed the key from globalTweakBlacklist), so no version-specific code is needed. SpringBoard's own
//    per-app configuration in Choicy, when switched on, can override the global list, so it is kept in line too. A copy of the whole Choicy file as it
//    was before we first changed it is kept in MacStatusBar-ChoicyBackup.plist.
//  - iCleaner Pro (no Choicy): it turns a tweak off by renaming its .dylib to .disabled inside /var/jb/usr/lib/TweakInject, which is root-only, so
//    Settings (running as mobile) cannot do it itself. With MacSettings installed, its root helper (sshtoggled) does it when asked with the
//    notification com.besiktasliseba.msb.engines.apply (it re-reads the choice from our preferences itself); without it, Settings tells the user exactly which
//    ones to switch off in iCleaner Pro and opens it.
// 1.8.0: one table of the choices and their libraries for Settings and the root helper -- the window engines, Control Center Style's BigSurCenter
// and, item 2, Destra -- with Choicy's lists recorded the same way (common/ExclusiveChoice.h).
static NSString *const kMSBTweakDir = @"/var/jb/usr/lib/TweakInject";
static NSString *const kMSBChoicyPrefs = kMSBDExChoicyPrefs;
static NSString *const kMSBChoicyBackup = @"/var/jb/var/mobile/Library/Preferences/MacStatusBar-ChoicyBackup.plist";
static NSDictionary<NSString *, NSArray<NSString *> *> *MSBEngineLibraries(void) { return MSBDExValues(@"windowEngine"); }
static BOOL MSBLibraryPresent(NSString *name, NSString *ext) {
	return [[NSFileManager defaultManager] fileExistsAtPath:[[kMSBTweakDir stringByAppendingPathComponent:name] stringByAppendingPathExtension:ext]];
}
static BOOL MSBChoicyInstalled(void) { return MSBLibraryPresent(@"ChoicySB", @"dylib") || MSBLibraryPresent(@"Choicy", @"dylib"); }
static BOOL MSBiCleanerInstalled(void) { return [[NSFileManager defaultManager] fileExistsAtPath:@"/var/jb/Applications/iCleaner.app"]; }
// The libraries of every installed option of `choice` other than `value` (installed = its .dylib or an iCleaner-disabled .disabled is there).
static NSArray<NSString *> *MSBOtherChoiceLibraries(NSString *choice, NSString *value) {
	NSMutableArray *out = [NSMutableArray array];
	[MSBDExValues(choice) enumerateKeysAndObjectsUsingBlock:^(NSString *e, NSArray<NSString *> *libs, BOOL *stop) {
		if ([e isEqualToString:value]) return;
		for (NSString *l in libs) if (MSBLibraryPresent(l, @"dylib") || MSBLibraryPresent(l, @"disabled")) [out addObject:l];
	}];
	return [out sortedArrayUsingSelector:@selector(compare:)];
}
static NSArray<NSString *> *MSBOtherEngineLibraries(NSString *engine) { return MSBOtherChoiceLibraries(@"windowEngine", engine); }
// Every change we make to Choicy's lists is RECORDED (kMSBChoicyChanges: list -> entry -> "added"/"removed", the net effect of all our changes), so
// that if Mac Status Bar is ever switched off without being removed, MacSettings' root helper (sshtoggled) can undo exactly our changes and nothing
// else -- only where an entry is still as we left it; everything the user changes in Choicy is theirs (2026-09-24).
static NSString *const kMSBChoicyChanges = kMSBDExChoicyRecord;
// (Setups from before the record existed: it is made once from the copy of Choicy's settings we took before our first change, window-engine entries
// only -- those were the only entries we changed before the record.)
static NSMutableDictionary *MSBLoadChoicyRecord(NSDictionary *current) {
	NSMutableDictionary *record = [[NSDictionary dictionaryWithContentsOfFile:kMSBChoicyChanges] mutableCopy];
	if (record) return record;
	record = [NSMutableDictionary new];
	NSDictionary *orig = [NSDictionary dictionaryWithContentsOfFile:kMSBChoicyBackup];
	if (!orig) return record;
	NSArray *engines = MSBDExLibs(@"windowEngine", nil);
	NSDictionary *pairs = @{ @"globalDeniedTweaks": @[@"globalDeniedTweaks"], @"springboard.allowedTweaks": @[@"appSettings", @"com.apple.springboard", @"allowedTweaks"], @"springboard.deniedTweaks": @[@"appSettings", @"com.apple.springboard", @"deniedTweaks"] };
	for (NSString *listKey in pairs) {
		id a = current, b = orig;
		for (NSString *k in pairs[listKey]) { a = [a isKindOfClass:[NSDictionary class]] ? a[k] : nil; b = [b isKindOfClass:[NSDictionary class]] ? b[k] : nil; }
		NSArray *now = [a isKindOfClass:[NSArray class]] ? a : @[], *before = [b isKindOfClass:[NSArray class]] ? b : @[];
		for (NSString *e in engines) {
			if ([now containsObject:e] && ![before containsObject:e]) MSBDExRecordChange(record, listKey, e, YES);
			if (![now containsObject:e] && [before containsObject:e]) MSBDExRecordChange(record, listKey, e, NO);
		}
	}
	return record;
}
// Choicy: only `value` of `choice` loads -- its libraries allowed, the other installed options' denied (Stage Manager as the engine, Mac or iPadOS as
// the Control Center Style: every installed one denied). Returns YES if Choicy's configuration had to change (a respring makes it real).
static BOOL MSBChoicyApplyChoice(NSString *choice, NSString *value) {
	NSMutableDictionary *prefs = [[NSDictionary dictionaryWithContentsOfFile:kMSBChoicyPrefs] mutableCopy];
	// (a Choicy file that is there but can't be read is left alone: a new one would replace the user's whole Choicy setup with our entries -- as
	//  LineSwitch.h and the root helper do since 1.3.3; only a missing file starts empty)
	if (!prefs) { if (access(kMSBChoicyPrefs.fileSystemRepresentation, F_OK) == 0) return NO; prefs = [NSMutableDictionary new]; }
	NSMutableDictionary *record = MSBLoadChoicyRecord(prefs);
	BOOL changed = MSBDExChoicyApply(prefs, record, MSBDExLibs(choice, value ?: @""), MSBOtherChoiceLibraries(choice, value), @[], nil);
	if (!changed) { if (![[NSFileManager defaultManager] fileExistsAtPath:kMSBChoicyChanges]) [record writeToFile:kMSBChoicyChanges atomically:YES]; return NO; }
	if (![[NSFileManager defaultManager] fileExistsAtPath:kMSBChoicyBackup]) {
		NSDictionary *orig = [NSDictionary dictionaryWithContentsOfFile:kMSBChoicyPrefs];
		if (orig) [orig writeToFile:kMSBChoicyBackup atomically:YES];
	}
	[record writeToFile:kMSBChoicyChanges atomically:YES];
	if (!prefs[@"preferenceVersion"]) prefs[@"preferenceVersion"] = @1;
	[prefs writeToFile:kMSBChoicyPrefs atomically:YES];
	CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(), CFSTR("com.opa334.choicyprefs/ReloadPrefs"), NULL, NULL, YES);
	return YES;
}
static BOOL MSBChoicyApplyEngine(NSString *engine) { return MSBChoicyApplyChoice(@"windowEngine", engine); }
static void MSBRespring(void) { MSBDRespring(); }   // (LineSwitch.h: with the VPN check first)
// ---- Stage Manager consent (1.5.1, Havoc rule 2.5; statusbar/SMSwitchOn.h) ----
// SpringBoard's reading of Stage Manager (StatusBar.x DMSMPublishOn): 1 on, 2 off, 0 not known.
static int MSBStageManagerOnState(void) {
	int t = 0; uint64_t v = 0;
	if (notify_register_check("com.besiktasliseba.macstatusbar.smon", &t) == NOTIFY_STATUS_OK) { notify_get_state(t, &v); notify_cancel(t); }
	return v <= 2 ? (int)v : 0;
}
// smConsentOn / smHoldConsent (SMSwitchOn.h DMSMConsent: 1 yes, 2 done, 3 no; absent: unasked)
static int MSBStageManagerConsent(CFStringRef key) {
	CFPreferencesAppSynchronize(CFSTR("com.besiktasliseba.macstatusbar"));
	CFPropertyListRef v = CFPreferencesCopyValue(key, CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
	int c = DMSMConsentFrom((__bridge id)v);
	if (v) CFRelease(v);
	return c;
}
static void MSBSetStageManagerConsent(CFStringRef key, int value) {
	CFPreferencesSetValue(key, (__bridge CFNumberRef)@(value), CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
	CFPreferencesSynchronize(CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
	notify_post("com.besiktasliseba.macstatusbar/prefsChanged");   // (SpringBoard reads it again: DMLoadPrefs)
}

// ---- Window Engine list (2026-09-24): every engine this iOS supports is listed; one that is not installed is shown greyed out and cannot be
// picked (stock-looking disabled row), and an installed build our integration has not been tested with is picked as a plain engine that runs on
// its own, without any of our window features, and its row says so (1.5.0; greyed and unselectable before -- the one list of tested builds is
// common/EngineBuilds.h).
// "Installed" = its library is in TweakInject, as .dylib or as iCleaner's .disabled (Choicy's deny list does not make an engine uninstalled).
// 0 = not installed, 1 = installed but not a tested build, 2 = installed and tested
// Stage Manager as the engine (iPadOS 16+): usable where Stage Manager runs -- natively (iPad Pro 2018 and later, M1/M2 iPads: iPad8/13/14,x) or
// through TrollPad on older iPads.
// (and where SpringBoard's self-check of the engine found the system methods it uses missing or different on this iPadOS version, it is not
// offered either: the row greyed, "Not Supported Yet" -- the same verdict as SpringBoard and the root helper, common/StageManagerAvailable.h)
static BOOL MSBStageManagerAvailable(void) { return MSBDStageManagerEngineUsable(); }   // (common/StageManagerAvailable.h)
static BOOL MSBStageManagerUnsupported(NSString **os) {   // (Stage Manager is here, but the engine's self-check failed on this iPadOS build)
	return MSBDStageManagerAvailable() && MSBDStageManagerVerdict(NULL, os) == 0;
}
#if DEBUG
// (debug: /tmp/msb-engine-notinstalled names engines to show as not installed -- the GET button --, "<engine>-untested" as an untested build, and
//  "stagemanager" as an iPad without Stage Manager: its row greyed and the why under the Native group, 1.5.2; 1.8.0: "bigsurcenter" the same for
//  the Control Center Style page, common/CCStyleNow.h)
static NSString *MSBEnginePretend(void) { return [NSString stringWithContentsOfFile:@"/tmp/msb-engine-notinstalled" encoding:NSUTF8StringEncoding error:nil]; }
#endif
// (the rule, the debug pretend file included, is common/OwnPageState.h's: the Settings search asks the same one for the Windows group's rows)
static int MSBEngineState(NSString *engine) { return MSBDEngineState(engine); }
// An installed build our integration has not been tested with is still the user's to pick (1.5.0): it runs on its own -- MacStatusBar&Dock
// doesn't drive its windows, but it never keeps it from loading either. Greyed and unselectable until 1.4.5, so an engine update (Aerial 5.1)
// could not be picked, our exclusivity kept it out of SpringBoard, and its license (checked in SpringBoard) could not be activated (24 Oct).
static NSString *MSBEngineName(NSString *engine) {
	return @{@"aerial": @"Aerial", @"milkyway": @"MilkyWay4", @"zetsu": @"Zetsu", @"stagemanager": @"Stage Manager"}[engine] ?: engine;
}
static NSString *MSBEngineNameVersion(NSString *engine) {   // ("Aerial 5.1": the installed package's version)
	NSString *pkg = @{@"aerial": @"jp.uzra.aerial", @"milkyway": @"jp.akusio.milkyway4", @"zetsu": @"jp.dcsyhi.zetsu"}[engine];
	NSString *v = pkg ? MSBDPackageVersion(pkg) : nil;
	return v.length ? [NSString stringWithFormat:@"%@ %@", MSBEngineName(engine), v] : MSBEngineName(engine);
}
// The Window Engine page's footer: a license is checked in SpringBoard, and only the picked engine loads there.
static NSString *const kMSBLicenseHint = @"Activating an engine's license? Pick it here and respring first: only the picked engine loads, and its license is checked in SpringBoard.";
// The value a row of a choice page stands for (an engine, a style): PSListItemsController gives each row specifier its value as its only value (-itemsFromParent).
static NSString *MSBEngineValueOf(PSSpecifier *s) {
	SEL vs = NSSelectorFromString(@"values");
	id v = s && s.cellType != PSGroupCell && [s respondsToSelector:vs] ? ((id (*)(id, SEL))objc_msgSend)(s, vs) : nil;
	id x = [v isKindOfClass:[NSArray class]] ? [(NSArray *)v firstObject] : nil;
	return [x isKindOfClass:[NSString class]] ? x : nil;
}
// The engine the Window Engine row shows as picked (-readPreferenceValue: below): the stored one when this iPadOS offers it and it is installed (an
// untested build too: it is the one that loads, on its own); else the same single rule as SpringBoard and the helper (EngineBuilds.h: Aerial of any
// build, else MilkyWay4, else Zetsu); "none" with no engine at all.
static NSString *MSBEngineShown(id value, NSArray *offered) { return MSBDEngineShown(value, offered); }   // (common/OwnPageState.h)
// The same without the row (1.6.0: the row is on the Windows & Multitasking page, Report a Problem on the Optimize Performance page since 305): the stored value or
// the row's default, and the row's values (Windows.plist) less what -specifiers takes out on this iPadOS (Stage Manager before 16, MilkyWay4 on 16+).
static NSString *MSBEngineShownWithoutRow(void) { return MSBDEngineShownWithoutRow(); }   // (common/OwnPageState.h: the search asks the same)
// ---- Choice pages (1.8.0, from the Window Engine page of 1.5.2): a choice whose options are our own and Apple's -- "Native" -- and other tweaks'
// -- "Third-Party": Window Engine (Stage Manager | Aerial, MilkyWay4, Zetsu), Control Center Style (Mac, iPadOS | BigSurCenter) and Banner Style
// (Mac, iPadOS | Destra). What each row shows comes from common/ChoicePage.h, given the state read here (-msb_rowFor:): it can be picked, or it
// is greyed -- with a GET button where a third-party option is not installed (its developer's page), or the reason where the checkmark would
// be -- or it is left off the page. PSListItemsController makes one group of the row's values (-itemsFromParent); its own row specifiers are
// regrouped here, a group with no row left out (iPadOS 15: no Native on the engine page). Its checkmark and pick go by the specifier's place in
// the whole list (-setRowToSelect, -indexForIndexPath:, -listItemSelected:, read on 18.5), so they follow a row into the second group once the
// selected row is worked out again. The engine page keeps its own class (MSBEngineListController: Settings' links open it by that name,
// StatusBarSettingsRow.x).
@interface MSBChoiceListController : PSListItemsController
@end
@implementation MSBChoiceListController
- (NSString *)msb_choiceKey { id k = [self.specifier propertyForKey:@"key"]; return [k isKindOfClass:[NSString class]] ? k : nil; }
- (NSDictionary *)msb_rowFor:(NSString *)value {
	NSString *key = [self msb_choiceKey];
	int os = (int)[NSProcessInfo processInfo].operatingSystemVersion.majorVersion;
	if ([key isEqualToString:@"windowEngine"]) {   // (the package's version read only for an untested build's title, Stage Manager's state only for its row)
		int st = MSBEngineState(value);
		BOOL sm = [value isEqualToString:@"stagemanager"];
		return MSBDChoiceEngineRow(value, st, st == 1 ? MSBEngineNameVersion(value) : nil, sm && MSBDStageManagerAvailable(), sm ? MSBDStageManagerVerdict(NULL, NULL) : 1);
	}
	if ([key isEqualToString:@kMSBDCCStyleKey]) return MSBDChoiceCCStyleRow(value, os, MSBDCCMacVerdictNow(NULL), MSBD_CC_MAC_BUILT, MSBDCCBigSurCenterInstalled(YES), MSBDStockBarStored());
	if ([key isEqualToString:@kMSBDBannerStyleKey]) return MSBDChoiceBannerRow(value, MSBDDestraInstalled(YES));
	return MSBDChoiceRowMake(2, YES, nil, nil, nil, NO);
}
// The groups' footers: why a native option is greyed; the Window Engine's license hint under Third-Party; Destra switched off in its own settings.
- (NSString *)msb_footer:(BOOL)native {
	NSString *key = [self msb_choiceKey];
	if ([key isEqualToString:@"windowEngine"]) {
		if (!native) return kMSBLicenseHint;
		NSString *why = MSBDStageManagerFooter();   // (nil where Stage Manager can be picked)
#if DEBUG
		if ([MSBEnginePretend() containsString:@"stagemanager"]) why = MSBDStageManagerWhyText(2, 1, nil);
#endif
		return why;
	}
	if ([key isEqualToString:@kMSBDCCStyleKey] && native)
		return MSBDChoiceCCStyleNativeFooter((int)[NSProcessInfo processInfo].operatingSystemVersion.majorVersion, MSBDCCMacVerdictNow(NULL), MSBD_CC_MAC_BUILT, MSBDOSVersionString(), MSBDStockBarStored());
	if ([key isEqualToString:@kMSBDBannerStyleKey] && !native) {
		BOOL installed = MSBDDestraInstalled(YES);
		return MSBDChoiceBannerThirdPartyFooter(installed, installed && MSBDDestraOwnOn());
	}
	return nil;
}
- (NSMutableArray *)specifiers {
	if (!_specifiers) {
		NSArray *flat = [super specifiers];
		NSMutableArray *native = [NSMutableArray array], *thirdParty = [NSMutableArray array];
		NSUInteger groups = 0;
		for (PSSpecifier *s in flat) {
			if (s.cellType == PSGroupCell) { groups++; continue; }
			NSString *v = MSBEngineValueOf(s);
			NSDictionary *row = v ? [self msb_rowFor:v] : nil;
			if ([row[@"hidden"] boolValue]) continue;   // (not offered on this iPadOS: left off the page)
			[(row && [row[@"native"] boolValue] ? native : thirdParty) addObject:s];
		}
		if (groups == 1 && flat.count && ((PSSpecifier *)flat[0]).cellType == PSGroupCell) {   // (the one-group page it makes; anything else stays as it is)
			NSMutableArray *grouped = [NSMutableArray array];
			if (native.count) {
				PSSpecifier *g = [PSSpecifier groupSpecifierWithID:@"MSB_ENGINE_NATIVE"];   // (the engine page's identifiers, kept)
				g.name = @"Native";
				NSString *why = [self msb_footer:YES];
				if (why) [g setProperty:why forKey:@"footerText"];
				[grouped addObject:g];
				[grouped addObjectsFromArray:native];
			}
			if (thirdParty.count) {
				PSSpecifier *g = [PSSpecifier groupSpecifierWithID:@"MSB_ENGINE_THIRD_PARTY"];
				g.name = @"Third-Party";
				NSString *hint = [self msb_footer:NO];
				if (hint) [g setProperty:hint forKey:@"footerText"];
				[grouped addObject:g];
				[grouped addObjectsFromArray:thirdParty];
			}
			_specifiers = grouped;
			SEL row = NSSelectorFromString(@"setRowToSelect");   // (the checkmark's place in the new order)
			if ([self respondsToSelector:row]) ((void (*)(id, SEL))objc_msgSend)(self, row);
		}
	}
	return _specifiers;
}
- (NSString *)msb_valueForRow:(NSIndexPath *)ip {   // (by the row's specifier, whichever group it is in)
	NSInteger i = [self indexForIndexPath:ip];
	return i >= 0 && i < (NSInteger)_specifiers.count ? MSBEngineValueOf(_specifiers[i]) : nil;
}
- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
	UITableViewCell *cell = [super tableView:tv cellForRowAtIndexPath:ip];
	NSString *v = [self msb_valueForRow:ip];
	NSDictionary *row = v ? [self msb_rowFor:v] : nil;
	int state = row ? [row[@"state"] intValue] : 2;
	BOOL usable = state >= 1;   // (an untested engine build too: it runs on its own, and the row says so)
	cell.userInteractionEnabled = YES;   // (a greyed row can't be picked -- -willSelectRowAtIndexPath: --, but its GET button can be tapped)
	cell.selectionStyle = usable ? UITableViewCellSelectionStyleDefault : UITableViewCellSelectionStyleNone;
	cell.textLabel.enabled = usable;
	if ([row[@"title"] isKindOfClass:[NSString class]]) cell.textLabel.text = row[@"title"];
	// Requirement (2026-09-24): an option this iOS supports but that is not installed gets an App Store-style GET button where the checkmark would be,
	// opening its developer's own page (ChoicePage.h).
	NSString *url = [row[@"url"] isKindOfClass:[NSString class]] ? row[@"url"] : nil, *reason = [row[@"reason"] isKindOfClass:[NSString class]] ? row[@"reason"] : nil;
	if (state == 0 && url) {
		UIButton *get = [UIButton buttonWithType:UIButtonTypeSystem];
		[get setTitle:@"GET" forState:UIControlStateNormal];
		get.titleLabel.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightBold];
		[get setTitleColor:[UIColor systemBlueColor] forState:UIControlStateNormal];
		get.backgroundColor = [UIColor tertiarySystemFillColor];
		get.frame = CGRectMake(0, 0, 74.0, 28.0);
		get.layer.cornerRadius = 14.0;
		get.clipsToBounds = YES;
		[get addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) {
			[[UIApplication sharedApplication] openURL:[NSURL URLWithString:url] options:@{} completionHandler:nil];
		}] forControlEvents:UIControlEventTouchUpInside];
		cell.accessoryView = get;
	} else if (state == 0 && reason) {   // (greyed, and why, where the checkmark would be)
		UILabel *why = [UILabel new];
		why.text = reason;
		why.font = [UIFont systemFontOfSize:15.0];
		why.textColor = [UIColor secondaryLabelColor];
		[why sizeToFit];
		cell.accessoryView = why;
	} else cell.accessoryView = nil;
	return cell;
}
- (NSIndexPath *)tableView:(UITableView *)tv willSelectRowAtIndexPath:(NSIndexPath *)ip {
	NSString *v = [self msb_valueForRow:ip];
	return (v && [[self msb_rowFor:v][@"state"] intValue] == 0) ? nil : ip;   // (greyed only: an untested engine build is picked as a plain engine)
}
@end
// The Window Engine page (Windows & Multitasking): the choice page under its own name.
@interface MSBEngineListController : MSBChoiceListController
@end
@implementation MSBEngineListController
@end

// ---- Report a Problem (2026-09-25): opens a new GitHub issue in Safari, its text already filled in with what helps and nothing personal: the device
// model (hw.machine, e.g. iPad13,4), the iPadOS version, the window engine and its package version, and this package's version; since 2026-09-26
// also the crash guard's short crash summary and, on an untested iPadOS version, the tester lines (common/CrashExplain.h, where the address is).

// ---- Status Bar Background > Color (2026-09-25): Apple's color well and picker (iOS 14+) instead of a hex text field. The choice is still stored as a
// hex string under backgroundColor (#242225 when nothing is stored), so a saved color stays; the opacity has its own slider, so no alpha here.
// While the picker is dragged the value is written at once and SpringBoard is told at most every 0.15 s.
#define kMSBBarDomain CFSTR("com.besiktasliseba.macstatusbar")
static UIColor *MSBStoredBarColor(void) {
	CFPreferencesAppSynchronize(kMSBBarDomain);
	CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("backgroundColor"), kMSBBarDomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
	NSString *hex = v ? CFBridgingRelease(v) : nil;
	unsigned int rgb = 0x242225;
	if ([hex isKindOfClass:[NSString class]]) {
		NSString *h = [[hex stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]] stringByReplacingOccurrencesOfString:@"#" withString:@""];
		unsigned int parsed = 0;
		if (h.length == 6 && [[NSScanner scannerWithString:h] scanHexInt:&parsed]) rgb = parsed;
	}
	return [UIColor colorWithRed:((rgb >> 16) & 0xff) / 255.0 green:((rgb >> 8) & 0xff) / 255.0 blue:(rgb & 0xff) / 255.0 alpha:1.0];
}
static void MSBSaveBarColor(UIColor *c) {
	CGFloat r = 0, g = 0, b = 0, a = 0;
	if (![c getRed:&r green:&g blue:&b alpha:&a]) return;
	int (^byte)(CGFloat) = ^int(CGFloat x) { return (int)lround(MIN(1.0, MAX(0.0, x)) * 255.0); };
	NSString *hex = [NSString stringWithFormat:@"#%02X%02X%02X", byte(r), byte(g), byte(b)];
	CFPreferencesSetValue(CFSTR("backgroundColor"), (__bridge CFStringRef)hex, kMSBBarDomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
	static BOOL pending = NO;
	if (pending) return;
	pending = YES;
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
		pending = NO;
		CFPreferencesSynchronize(kMSBBarDomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
		notify_post("com.besiktasliseba.macstatusbar/prefsChanged");
	});
}
@interface MSBColorCell : PSTableCell
@end
@implementation MSBColorCell {
	UIColorWell *_well;
}
- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)rid specifier:(PSSpecifier *)specifier {
	self = [super initWithStyle:style reuseIdentifier:rid specifier:specifier];
	if (!self) return nil;
	_well = [[UIColorWell alloc] initWithFrame:CGRectMake(0, 0, 32, 32)];
	_well.supportsAlpha = NO;
	_well.title = @"Color";
	_well.selectedColor = MSBStoredBarColor();
	[_well addTarget:self action:@selector(msb_colorChanged) forControlEvents:UIControlEventValueChanged];
	self.accessoryView = _well;
	self.selectionStyle = UITableViewCellSelectionStyleNone;
	return self;
}
- (void)refreshCellContentsWithSpecifier:(PSSpecifier *)specifier {
	[super refreshCellContentsWithSpecifier:specifier];
	self.accessoryView = _well;
	self.textLabel.textColor = [UIColor labelColor];
}
- (void)msb_colorChanged { if (_well.selectedColor) MSBSaveBarColor(_well.selectedColor); }
@end

// ---- Status Bar Style (2026-09-25): a "Status Bar Style" row (Mac / Stock), like Pointer Style -- shows the current choice and opens a two-item
// picker page (Root.plist: cell PSLinkListCell, detail PSListItemsController, key stockStatusBar, validValues "mac"/"stock"). The value is still
// stored as the plain bool StatusBar.x/StockBar.h have always read (stockStatusBar); -readPreferenceValue:/-setPreferenceValue:specifier: below
// translate it to and from the two strings the picker offers, so nothing else about the stored preference changes. While it is on, the groups
// tagged stockHides in Root.plist (and their rows) are left out, the way Apple hides rows that depend on a switch. It takes effect after a
// respring (StatusBar.x / StockBar.h), so a change still offers one.
static BOOL MSBStockBarStored(void) { return MSBDStockBarStored(); }   // (common/OwnPageState.h: the Settings search reads it the same way)
static void MSBSetStockBarStored(BOOL on) {
	CFPreferencesSetValue(CFSTR("stockStatusBar"), on ? kCFBooleanTrue : kCFBooleanFalse, kMSBBarDomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
	CFPreferencesSynchronize(kMSBBarDomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
	notify_post("com.besiktasliseba.macstatusbar/prefsChanged");
}

// ---- Control Center Style (1.8.0 item 3, common/CCStyle.h): the row at the top of the Control Center group (Root.plist CC_STYLE: PSLinkListCell,
// key controlCenterStyle, values mac / stock / bigsurcenter, detail MSBChoiceListController). It shows the rule's style (-readPreferenceValue:
// below: the default is never written, and the style in force tapped again stores nothing); a pick stores its value, keeps BigSurCenter out of
// SpringBoard or lets it in (Choicy at once; iCleaner Pro through the root helper: common/ExclusiveChoice.h) and offers the respring only when that
// changes what loads -- Mac and iPadOS switch while SpringBoard runs, at the next opening of Control Center (statusbar/CCPanel.h). The group's other
// rows go with the style: Hide Grabber is iPadOS's own Control Center's (its grabber line), the size slider BigSurCenter's (its drop-down panel from
// our status bar: not with the stock status bar); the group's footer says only the chosen one loads, and what a respring still has to do.
static int MSBCCStyleShown(void) { return MSBDCCStyleNow(YES); }   // (as the page shows it: the debug pretend included)
static uint64_t MSBCCStyleSpringBoard(void) {   // (SpringBoard's word: its style in force and BigSurCenter loaded -- statusbar/CCStyleSB.h; 0 none)
	int t = 0; uint64_t v = 0;
	if (notify_register_check(kMSBDCCStyleState, &t) == NOTIFY_STATUS_OK) { notify_get_state(t, &v); notify_cancel(t); }
	return v;
}
static NSString *MSBCCGroupFooter(int style, BOOL sizeSlider, BOOL sizeGreyed) {
	NSMutableString *s = [NSMutableString stringWithString:@"Only the chosen Control Center is loaded."];
	if (sizeSlider && style == kMSBDCCStyleBigSurCenter) [s appendString:@" The slider sets how large BigSurCenter appears when you open it from the status bar."];
	else if (sizeSlider && sizeGreyed) [s appendString:@" The slider doesn't resize Control Center on iPadOS 18 yet."];
	else if (sizeSlider) [s appendString:@" The slider sets how large Control Center appears."];
	int note = MSBDCCStyleRespringNote(style, MSBDCCBigSurCenterInstalled(YES), MSBCCStyleSpringBoard());
	if (note == 1) [s appendString:@" BigSurCenter stays loaded until you respring."];
	else if (note == 2) [s appendString:@" BigSurCenter loads after a respring."];
	return s;
}

// ---- Banner Style (1.8.0 item 2, common/BannerStyle.h): the Notifications group's row (Root.plist BANNER_STYLE: PSLinkListCell, key bannerStyle,
// values mac / stock / destra, detail MSBChoiceListController) in place of the Mac-Style Banners switch. It shows the rule's style
// (-readPreferenceValue: below: the default is never written -- ours for everyone, Mac, or iPadOS where an updater had turned the old switch off,
// Destra installed or not --, and the style in force tapped again stores nothing); a pick stores its value, keeps Destra out of SpringBoard or
// lets it in (Choicy at once; iCleaner Pro through the root helper: common/ExclusiveChoice.h) and offers the respring only when that changes what
// loads -- Mac and iPadOS switch while SpringBoard runs, at the next banner. The group's footer: where ours appear, that only the chosen style
// loads, Destra picked but off in its own settings, what a respring still has to do, or that Choicy is needed (common/ChoicePage.h).
static int MSBBannerStyleShown(void) { return MSBDBannerStyleNow(YES); }   // (as the page shows it: the debug pretend included)
static uint64_t MSBBannerStyleSpringBoard(void) {   // (SpringBoard's word: its style in force and Destra loaded -- statusbar/BannerStyleSB.h; 0 none)
	int t = 0; uint64_t v = 0;
	if (notify_register_check(kMSBDBannerStyleState, &t) == NOTIFY_STATUS_OK) { notify_get_state(t, &v); notify_cancel(t); }
	return v;
}
static NSString *MSBBannerGroupFooter(int style) {
	BOOL installed = MSBDDestraInstalled(YES), keeper = MSBChoicyInstalled() || MSBiCleanerInstalled();   // (keeper: something can keep Destra out)
	return MSBDChoiceBannerGroupFooter(style, installed, installed && MSBDDestraOwnOn(), MSBDBannerRespringNote(style, installed, keeper, MSBBannerStyleSpringBoard()));
}

// The desktop's Icon Size (1.7.5 item 4): the stored number (nil: never set -- the Home Screen's own size, as before), and what the slider shows.
static NSNumber *MSBDesktopIconStored(void) {
	CFPreferencesAppSynchronize(kMSBBarDomain);
	CFPropertyListRef v = CFPreferencesCopyAppValue(CFSTR(MSBD_DESKTOP_ICON_KEY), kMSBBarDomain);
	NSNumber *n = v && CFGetTypeID(v) == CFNumberGetTypeID() ? [(__bridge NSNumber *)v copy] : nil;
	if (v) CFRelease(v);
	return n;
}
static uint64_t MSBDesktopHomeState(void) {   // (the Home Screen's icon side as SpringBoard published it, quarter points; 0 unknown)
	static int token = 0;
	if (!token && notify_register_check(MSBD_DESKTOP_HOMESIDE_STATE, &token) != NOTIFY_STATUS_OK) token = 0;
	uint64_t home = 0;
	if (token) notify_get_state(token, &home);
	return home;
}
static double MSBDesktopIconShownNow(void) {
	NSNumber *n = MSBDesktopIconStored();
	return MSBDDesktopIconShown(n != nil, n.doubleValue, MSBDesktopHomeState());
}
// The step written last while the slider is dragged (-1: none yet, read from the store at the first move): the store is not asked at every move
// (each read is a round trip to the preferences daemon, many a second -- 1.7.5 review). 0: "the Home Screen's", nothing stored.
static double gMSBDesktopIconWritten = -1;

// The desktop's App Icon Corner Radius (1.7.9 item 4): the stored fraction (nil: never set -- the Home Screen's shape, followed as it changes), the
// Home Screen's shape as SpringBoard published it, and what the slider shows. Moving the slider always stores the user's own corner, even where the
// Home Screen's is (KT 2 Nov: a later theme change must leave it alone); only Match Home Screen Icons removes it.
static NSNumber *MSBDesktopCornerStored(void) {
	CFPreferencesAppSynchronize(kMSBBarDomain);
	CFPropertyListRef v = CFPreferencesCopyAppValue(CFSTR(MSBD_DESKTOP_CORNER_KEY), kMSBBarDomain);
	NSNumber *n = v && CFGetTypeID(v) == CFNumberGetTypeID() ? [(__bridge NSNumber *)v copy] : nil;
	if (v) CFRelease(v);
	return n;
}
static uint64_t MSBDesktopThemeCornerNow(void) {
	static int token = 0;
	if (!token && notify_register_check(MSBD_DESKTOP_THEMECORNER_STATE, &token) != NOTIFY_STATUS_OK) token = 0;
	uint64_t state = 0;
	if (token) notify_get_state(token, &state);
	return state;
}
static double MSBDesktopCornerShownNow(void) {
	NSNumber *n = MSBDesktopCornerStored();
	return MSBDDesktopCornerShown(n != nil, n.doubleValue, MSBDesktopThemeCornerNow());
}
static double gMSBDesktopCornerWritten = -2;   // (the step written last while the slider is dragged; -2 not read yet, -1 nothing stored)

// Prewarm Apps as SpringBoard reads it (common/PrewarmDefault.h): a boolean stored, else the default for this iPad's RAM -- off with 2 GB (1.7.7).
// The switch shows that (-readPreferenceValue: below); the default is never written, only a tap stores a value.
static BOOL MSBPrewarmAppsInForce(void) {
	CFPreferencesAppSynchronize(kMSBBarDomain);
	CFPropertyListRef v = CFPreferencesCopyValue(CFSTR("prewarmApps"), kMSBBarDomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
	int stored = MSBDPrewarmAppsStored(v);
	if (v) CFRelease(v);
	return MSBDPrewarmAppsOn(stored, MSBDPrewarmRAM()) != 0;
}
// Keep Tailspin Off as the root helper applies it (common/TailspinGuard.h): a boolean stored, else on with 2 GB of RAM (1.7.9). The same way.
static BOOL MSBTailspinOffInForce(void) {
	CFPreferencesAppSynchronize(kMSBBarDomain);
	CFPropertyListRef v = CFPreferencesCopyValue(CFSTR(kMSBDTailspinKey), kMSBBarDomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
	int stored = MSBDTailspinOffStored(v);
	if (v) CFRelease(v);
	return MSBDTailspinOffOn(stored, MSBDPrewarmRAM()) != 0;
}

// ---- Menu Bar Size (1.7.3, common/MenuBarSize.h): a "Menu Bar Size" row (Small / Medium / Large) in the Status Bar group, opening a three-item picker
// page (Root.plist: PSLinkListCell, PSListItemsController, key menuBarSize, validValues 0 / 1 / 2). Stored as a number, so the crash guard can set it
// back as it does a switch (false): -readPreferenceValue: below shows anything that is not 1 or 2 as Small, as SpringBoard reads it
// (MSBDMenuBarSizeFrom). SpringBoard sizes iOS's bar once, when it starts (StatusBar.x DMBarSizeInit), so a change offers a respring, as Status Bar
// Style does. With the stock status bar the row is hidden with its group (stockHides).
static int MSBMenuBarSizeStored(void) {
	CFPreferencesAppSynchronize(kMSBBarDomain);
	CFPropertyListRef v = CFPreferencesCopyValue(CFSTR(kMSBDMenuBarSizeKey), kMSBBarDomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
	double d = 0.0; int isNumber = 0;
	if (v) { if (CFGetTypeID(v) == CFNumberGetTypeID()) isNumber = CFNumberGetValue((CFNumberRef)v, kCFNumberDoubleType, &d); CFRelease(v); }
	return MSBDMenuBarSizeFrom(isNumber, d);
}
// Control Center Size (1.8.0: BigSurCenter's panel and ours): the slider's value as SpringBoard reads it -- a stored number, else the chosen
// Control Center's own size (ours 1, BigSurCenter's 0.82: common/CCLayout.h MSBDCCSizeShown).
static double MSBCCSizeShown(void) {
	CFPreferencesAppSynchronize(kMSBBarDomain);
	CFPropertyListRef v = CFPreferencesCopyValue((__bridge CFStringRef)kMSBDCCScaleKey, kMSBBarDomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
	double d = 0.0; int isNumber = 0;
	if (v) { if (CFGetTypeID(v) == CFNumberGetTypeID()) isNumber = CFNumberGetValue((CFNumberRef)v, kCFNumberDoubleType, &d); CFRelease(v); }
	return MSBDCCSizeShown(MSBCCStyleShown() == kMSBDCCStyleMac, isNumber, d);
}
// Window Size (1.8.0 item 4): Small / Default / Large as SpringBoard reads it (common/WindowSize.h); *stored: whether anything is stored at all.
static int MSBWindowSizeStored(BOOL *stored) {
	CFPreferencesAppSynchronize(kMSBBarDomain);
	CFPropertyListRef v = CFPreferencesCopyValue(CFSTR(kMSBDWindowSizeKey), kMSBBarDomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
	int size = MSBDWindowSizeFromStored(v);
	if (stored) *stored = v != NULL;
	if (v) CFRelease(v);
	return size;
}

static NSMutableArray *MSBComposeGroupFooters(NSArray *specs);   // (1.8.6: the grouped footers, below msb_windowsPageNotes)
// ---- Two pages, one controller (1.6.0, KT): the Status Bar page (Root.plist) and the Windows & Multitasking page (Windows.plist: Windowing, Window
// Engine with its notes and Turn On Stage Manager, Windows, Resize Apps to Fit Windows, Traffic Lights, Multitasking), its own row next to Status Bar
// (StatusBarSettingsRow.x). MSBWindowsListController (below) is this controller with the other plist: every rule here works on the rows it finds, so
// each page keeps the rules of its own rows.
@interface MSBRootListController (MSBPages)
- (NSString *)msb_plistName;
- (BOOL)msb_windowsPage;
- (BOOL)msb_desktopPage;
- (BOOL)msb_liveActivitiesPage;
- (BOOL)msb_resizeHandlesPage;
- (BOOL)msb_rootPage;
- (void)msb_prewarmMaybeChanged;
- (void)msb_tailspinMaybeChanged;
- (void)msb_updateHomeRows:(BOOL)reload;
- (void)msb_updateHomeShownRow:(BOOL)reload;
- (void)msb_openWebAppsPage:(int)attempt;
@end
// The Windows & Multitasking row is in Settings' list next to ours (StatusBarSettingsRow.x: the sidebar on 15-17, General's group on 18). Where it is
// not -- the row tweak not loaded, or Settings' list not as expected, so this page came from PreferenceLoader's entry --, a link to that page takes
// the place its settings had here, so they can always be reached.
static BOOL MSBWindowsRowListed(void) {
	BOOL (*listed)(void) = (BOOL (*)(void))dlsym(RTLD_DEFAULT, "MSBDWindowsRowListed");
	return listed && listed();
}
static UIImage *MSBWindowsIcon(void) { return [UIImage imageNamed:@"windows" inBundle:[NSBundle bundleForClass:[MSBRootListController class]] compatibleWithTraitCollection:nil]; }
// The Desktop page (1.7.5, KT 31 Oct: the desktop's rows out of the Status Bar page, right after it): the same, by its own row (MAC_DESKTOP).
static BOOL MSBDesktopRowListed(void) {
	BOOL (*listed)(void) = (BOOL (*)(void))dlsym(RTLD_DEFAULT, "MSBDDesktopRowListed");
	return listed && listed();
}
static BOOL MSBOptimizePerformanceRowListed(void) {
	BOOL (*listed)(void) = (BOOL (*)(void))dlsym(RTLD_DEFAULT, "MSBDOptimizePerformanceRowListed");
	return listed && listed();
}
static BOOL MSBLockScreenRowListed(void) {
	BOOL (*listed)(void) = (BOOL (*)(void))dlsym(RTLD_DEFAULT, "MSBDLockScreenRowListed");
	return listed && listed();
}
// Web Apps (1.9.0, 291e ADD 1): its own row in Settings' list (StatusBarSettingsRow.x: under Optimize Performance on 15-17, our group in General on
// 18). Where it is, this page has no Web Apps row and sends its Web Apps links on (-msb_openWebAppsPage:); where it is not, this page keeps its row.
static BOOL MSBWebAppsRowListed(void) {
	BOOL (*listed)(void) = (BOOL (*)(void))dlsym(RTLD_DEFAULT, "MSBDWebAppsRowListed");
	return listed && listed();
}
static UIImage *MSBDesktopIcon(void) { return [UIImage imageNamed:@"desktop" inBundle:[NSBundle bundleForClass:[MSBRootListController class]] compatibleWithTraitCollection:nil]; }
static UIImage *MSBLockScreenIcon(void) { return [UIImage imageNamed:@"lockscreen" inBundle:[NSBundle bundleForClass:[MSBRootListController class]] compatibleWithTraitCollection:nil]; }
// Finder as stored (finderEnabled, on unless set): the desktop is Finder's, so its page notes when Finder is off.
static BOOL MSBFinderStored(void) { return MSBDFinderStored(); }   // (as SpringBoard reads it: common/OwnPageState.h, the Dock page's and the search's too)

@implementation MSBRootListController {
	int _msbConsentToken, _msbSMOnToken;   // (Stage Manager's state and the consent answers, followed while the page exists)
	NSMutableArray *_msbApplePages;   // (the Windows & Multitasking page: Apple's pages whose rows it shows, never shown themselves -- AppleMultitasking.h)
	BOOL _msbPrewarmShown;   // (the Windows & Multitasking page: whether the prewarm block was armed when the list was built -- msb_prewarmMaybeChanged)
	BOOL _msbTailspinShown;   // (... and whether the root helper found Keep Tailspin Off doing something then -- the same)
}
- (NSString *)msb_plistName { return @"Root"; }
// Mac Lock Screen's row (1.8.9, F49): its page's state as its value, "Off" / "On" (MSBMacLockScreenController.m), fresh when the page is back
- (id)msb_macLockValue:(PSSpecifier *)spec { return MSBMacLockScreenValue(); }
- (void)viewDidAppear:(BOOL)animated {   // (viewWillAppear: is the line switch's, LineSwitch.h MSBD_LINE_SWITCH_METHODS)
	[super viewDidAppear:animated];
	if ([self specifierForID:@"MAC_LOCK_SCREEN"]) [self reloadSpecifierID:@"MAC_LOCK_SCREEN" animated:NO];
}
- (BOOL)msb_windowsPage { return NO; }
- (BOOL)msb_desktopPage { return NO; }
- (BOOL)msb_liveActivitiesPage { return NO; }
- (BOOL)msb_resizeHandlesPage { return NO; }
- (BOOL)msb_rootPage { return ![self msb_windowsPage] && ![self msb_desktopPage] && ![self msb_liveActivitiesPage]; }   // (the Status Bar page itself)

MSBD_LINE_SWITCH_METHODS

// SpringBoard switched Stage Manager on or off, or a consent answer changed (its question, Apple's introduction): the engine's footer and Turn On Stage
// Manager follow at once, while the page is open (logic test I1).
- (void)viewDidLoad {
	[super viewDidLoad];
	if (!MSBStageManagerAvailable()) return;
	__weak MSBRootListController *weakSelf = self;
	void (^follow)(int) = ^(int t) { MSBRootListController *me = weakSelf; if (!me) return; me->_specifiers = nil; [me reloadSpecifiers]; };
	notify_register_dispatch("com.besiktasliseba.macstatusbar.smconsent", &_msbConsentToken, dispatch_get_main_queue(), follow);
	notify_register_dispatch("com.besiktasliseba.macstatusbar.smon", &_msbSMOnToken, dispatch_get_main_queue(), follow);
}
- (void)dealloc {
	if (_msbConsentToken) notify_cancel(_msbConsentToken);
	if (_msbSMOnToken) notify_cancel(_msbSMOnToken);
}

- (void)msb_stockChanged:(BOOL)on {
	dispatch_async(dispatch_get_main_queue(), ^{   // (after the picker's own callback)
		_specifiers = nil;
		[self reloadSpecifiers];
		UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Respring to Finish" message:on ? @"The stock status bar turns on after a respring." : @"The Mac status bar comes back after a respring." preferredStyle:UIAlertControllerStyleAlert];
		[alert addAction:[UIAlertAction actionWithTitle:@"Respring Now" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
			dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ MSBRespring(); });   // (SpringBoard gives the engine its settings back first)
		}]];
		[alert addAction:[UIAlertAction actionWithTitle:@"Later" style:UIAlertActionStyleCancel handler:nil]];
		[self presentViewController:alert animated:YES completion:nil];
	});
}

- (void)msb_menuBarSizeChanged:(int)size {
	dispatch_async(dispatch_get_main_queue(), ^{   // (after the picker's own callback)
		NSString *name = size == MSBDMenuBarLarge ? @"Large" : size == MSBDMenuBarMedium ? @"Medium" : @"Small";
		UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Respring to Finish" message:[NSString stringWithFormat:@"The menu bar changes to %@ after a respring.", name] preferredStyle:UIAlertControllerStyleAlert];
		[alert addAction:[UIAlertAction actionWithTitle:@"Respring Now" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
			dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ MSBRespring(); });
		}]];
		[alert addAction:[UIAlertAction actionWithTitle:@"Later" style:UIAlertActionStyleCancel handler:nil]];
		[self presentViewController:alert animated:YES completion:nil];
	});
}

// A Control Center Style picked (1.8.0): the group's rows and footer follow; BigSurCenter is kept out of SpringBoard or let in where it is installed,
// and the respring is offered only when that changes what loads now (SpringBoard's word, else the style that was in force). Mac and iPadOS switch
// while SpringBoard runs. As the engine pick: Choicy at once (recorded), iCleaner Pro through the root helper, else what to switch by hand.
- (void)msb_ccStyleChanged:(int)style from:(int)before {
	dispatch_async(dispatch_get_main_queue(), ^{ _specifiers = nil; [self reloadSpecifiers]; });   // (after the picker's own callback)
	if (!MSBDGateWanted()) return;   // (untested iPadOS / safe mode: nothing may change Choicy or the libraries -- LineSwitch.h)
	if (!MSBDCCBigSurCenterInstalled(NO)) return;   // (the real files: the debug pretend is only what the pages show)
	BOOL want = MSBDCCStyleLoadsBigSurCenter(style);
	uint64_t sb = MSBCCStyleSpringBoard();
	BOOL loaded = sb ? MSBDCCStyleStateBSCLoaded(sb) : before == kMSBDCCStyleBigSurCenter;
	NSString *name = @(MSBDCCStyleName(style)), *title = nil, *message = nil;
	BOOL offerRespring = NO, offerICleaner = NO, viaHelper = NO;
	if (MSBChoicyInstalled()) {
		BOOL changed = MSBChoicyApplyChoice(@kMSBDCCStyleKey, @(MSBDCCStyleValue(style)));
		if (want != loaded) {
			title = @"Respring to Switch Control Center";
			message = want ? (changed ? @"Choicy loads BigSurCenter again, and it takes over Control Center after a respring." : @"BigSurCenter takes over Control Center after a respring.")
			        : changed ? [NSString stringWithFormat:@"Choicy now keeps BigSurCenter from loading, so the %@ Control Center is used after a respring.", name]
			                  : [NSString stringWithFormat:@"BigSurCenter stops loading after a respring, and the %@ Control Center is used.", name];
			offerRespring = YES;
		}
	} else if (MSBiCleanerInstalled() && access("/var/jb/usr/libexec/sshtoggled", X_OK) == 0) {
		// MacSettings' root helper does iCleaner's renaming (it reads the style from our preferences itself; see sshtoggled/main.m)
		dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ notify_post("com.besiktasliseba.msb.engines.apply"); });
		if (want != loaded) {
			title = @"Respring to Switch Control Center";
			message = want ? @"BigSurCenter loads again after a respring." : [NSString stringWithFormat:@"BigSurCenter stops loading after a respring, and the %@ Control Center is used.", name];
			offerRespring = viaHelper = YES;
		}
	} else if (MSBiCleanerInstalled()) {
		BOOL on = MSBLibraryPresent(@"BigSurCenter", @"dylib");
		if (on != want) {
			title = @"Switch BigSurCenter in iCleaner Pro";
			message = [NSString stringWithFormat:@"iCleaner Pro manages which tweaks load. In iCleaner Pro > Tweaks, switch %@ BigSurCenter. Then respring.", want ? @"ON" : @"OFF"];
			offerICleaner = YES;
		}
	} else if (!want && loaded) {
		title = @"Choicy is needed";
		message = @"Install Choicy (or iCleaner Pro) so MacStatusBar&Dock can stop BigSurCenter from loading. Until then BigSurCenter keeps Control Center.";
	}
	if (!title) return;
	UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
	if (offerRespring) [alert addAction:[UIAlertAction actionWithTitle:@"Respring Now" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
		if (!viaHelper) { MSBRespring(); return; }
		// (iCleaner Pro: the helper renames within a moment; wait for it, at most 3 s, before the respring -- off the main thread, as LineSwitch.h)
		dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
			for (int i = 0; i < 30 && MSBLibraryPresent(@"BigSurCenter", @"dylib") != want; i++) [NSThread sleepForTimeInterval:0.1];
			dispatch_async(dispatch_get_main_queue(), ^{ MSBRespring(); });
		});
	}]];
	if (offerICleaner) [alert addAction:[UIAlertAction actionWithTitle:@"Open iCleaner Pro" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
		[[UIApplication sharedApplication] openURL:[NSURL URLWithString:@"icleaner://"] options:@{} completionHandler:nil];
	}]];
	[alert addAction:[UIAlertAction actionWithTitle:offerRespring ? @"Later" : @"OK" style:UIAlertActionStyleCancel handler:nil]];
	[self presentViewController:alert animated:YES completion:nil];
}

// A Banner Style picked (1.8.0): the group's footer follows; Destra is kept out of SpringBoard or let in where it is installed, and the respring is
// offered only when that changes what loads now (SpringBoard's word, else the style that was in force). Mac and iPadOS switch while SpringBoard
// runs. As the Control Center Style pick: Choicy at once (recorded), iCleaner Pro through the root helper, else what to switch by hand.
- (void)msb_bannerStyleChanged:(int)style from:(int)before {
	dispatch_async(dispatch_get_main_queue(), ^{ _specifiers = nil; [self reloadSpecifiers]; });   // (after the picker's own callback)
	if (!MSBDGateWanted()) return;   // (untested iPadOS / safe mode: nothing may change Choicy or the libraries -- LineSwitch.h)
	if (!MSBDDestraInstalled(NO)) return;   // (the real files: the debug pretend is only what the pages show)
	BOOL want = MSBDBannerLoadsDestra(style), destraOn = MSBDDestraOwnOn();   // (Destra off in its own settings shows nothing: the alert says so)
	uint64_t sb = MSBBannerStyleSpringBoard();
	BOOL loaded = sb ? MSBDBannerStateDestraLoaded(sb) : before == kMSBDBannerDestra;
	NSString *name = @(MSBDBannerStyleName(style)), *title = nil, *message = nil;
	NSString *destraOff = @" It is turned off in its own settings: turn on Enabled in Settings > Destra to see its banners.";
	BOOL offerRespring = NO, offerICleaner = NO, viaHelper = NO;
	if (MSBChoicyInstalled()) {
		BOOL changed = MSBChoicyApplyChoice(@kMSBDBannerStyleKey, @(MSBDBannerStyleValue(style)));
		if (want != loaded) {
			title = @"Respring to Switch Banners";
			message = want ? (destraOn ? (changed ? @"Choicy loads Destra again, and it shows the banners after a respring." : @"Destra shows the banners after a respring.")
			                           : [(changed ? @"Choicy loads Destra again after a respring." : @"Destra loads after a respring.") stringByAppendingString:destraOff])
			        : changed ? [NSString stringWithFormat:@"Choicy now keeps Destra from loading, so the %@ banners are shown after a respring.", name]
			                  : [NSString stringWithFormat:@"Destra stops loading after a respring, and the %@ banners are shown.", name];
			offerRespring = YES;
		}
	} else if (MSBiCleanerInstalled() && access("/var/jb/usr/libexec/sshtoggled", X_OK) == 0) {
		// MacSettings' root helper does iCleaner's renaming (it reads the style from our preferences itself; see sshtoggled/main.m)
		dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ notify_post("com.besiktasliseba.msb.engines.apply"); });
		if (want != loaded) {
			title = @"Respring to Switch Banners";
			message = want ? [@"Destra loads again after a respring." stringByAppendingString:destraOn ? @"" : destraOff]
			               : [NSString stringWithFormat:@"Destra stops loading after a respring, and the %@ banners are shown.", name];
			offerRespring = viaHelper = YES;
		}
	} else if (MSBiCleanerInstalled()) {
		BOOL on = MSBLibraryPresent(kMSBDDestraLib, @"dylib");
		if (on != want) {
			title = @"Switch Destra in iCleaner Pro";
			message = [NSString stringWithFormat:@"iCleaner Pro manages which tweaks load. In iCleaner Pro > Tweaks, switch %@ MacOSNotifications (Destra). Then respring.", want ? @"ON" : @"OFF"];
			offerICleaner = YES;
		}
	} else if (!want && loaded) {
		title = @"Choicy is needed";
		message = @"Install Choicy (or iCleaner Pro) so MacStatusBar&Dock can stop Destra from loading. Until then Destra keeps showing the banners.";
	}
	if (!title) return;
	UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
	if (offerRespring) [alert addAction:[UIAlertAction actionWithTitle:@"Respring Now" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
		if (!viaHelper) { MSBRespring(); return; }
		// (iCleaner Pro: the helper renames within a moment; wait for it, at most 3 s, before the respring -- off the main thread, as LineSwitch.h)
		dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
			for (int i = 0; i < 30 && MSBLibraryPresent(kMSBDDestraLib, @"dylib") != want; i++) [NSThread sleepForTimeInterval:0.1];
			dispatch_async(dispatch_get_main_queue(), ^{ MSBRespring(); });
		});
	}]];
	if (offerICleaner) [alert addAction:[UIAlertAction actionWithTitle:@"Open iCleaner Pro" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
		[[UIApplication sharedApplication] openURL:[NSURL URLWithString:@"icleaner://"] options:@{} completionHandler:nil];
	}]];
	[alert addAction:[UIAlertAction actionWithTitle:offerRespring ? @"Later" : @"OK" style:UIAlertActionStyleCancel handler:nil]];
	[self presentViewController:alert animated:YES completion:nil];
}

- (void)msb_openOptimizePerformance:(PSSpecifier *)specifier {
	if (self.navigationController) {
		[self.navigationController pushViewController:[MSBOptimizePerformanceController new] animated:YES];
		return;
	}
	NSURL *u = [NSURL URLWithString:MSBDSettingsLink(@"prefs:root=MAC_OPTIMIZE_PERFORMANCE")];
	if (u) [[UIApplication sharedApplication] openURL:u options:@{} completionHandler:nil];
}

- (void)msb_reportProblem:(PSSpecifier *)specifier {
	NSString *engine = MSBEngineShownWithoutRow();   // (the engine that really runs, as the Window Engine row shows it: -readPreferenceValue: below)
	MSBDOpenReport(MSBDReportProblemURL([engine isKindOfClass:[NSString class]] && ![engine isEqualToString:@"none"] ? engine : nil));
}

// The page is opened from a row we add to Settings ourselves, not from a PreferenceLoader entry, so say where the
// bundle is instead of relying on the entry to tell Settings.
- (NSBundle *)bundle {
	return [NSBundle bundleForClass:[MSBRootListController class]];
}

static void MSBURLLog(NSString *line) {   // (debug builds: how a link reached the page, in the Settings probe's log)
#if DEBUG
	FILE *f = fopen("/tmp/msbd-settings.log", "a");
	if (f) { fprintf(f, "%.3f [pageurl] %s\n", CFAbsoluteTimeGetCurrent(), line.UTF8String); fclose(f); }
#else
	(void)line;
#endif
}
// A link to a place on the page (1.6.0, iPadOS 18: SpringBoard's "Edit Go Menu..." and the engine notice's "Choose Engine" open the page by Settings'
// own link, which carries the place -- prefs:root=General&path=MSBD_PL_MacStatusBarPrefs/GO_APPS, or MAC_WINDOWS/WINDOW_ENGINE for the Windows &
// Multitasking page, common/SettingsRoot.h -- as 15-17's main list row is picked by Settings itself): that row's page opens, as a tap does.
// WINDOW_ENGINE on the Status Bar page (an older link) goes on to the Windows & Multitasking page. Any other path goes on as before.
- (void)msb_openRowForPath:(NSString *)path attempt:(int)attempt {
	PSSpecifier *row = nil;
	for (PSSpecifier *sp in [self specifiers]) {
		if ([path isEqualToString:@"GO_APPS"] || [path isEqualToString:@"WEB_APPS"] ? [[sp identifier] isEqualToString:path] : [[sp propertyForKey:@"key"] isEqual:@"windowEngine"]) { row = sp; break; }
	}
	NSIndexPath *ip = row ? [self indexPathForSpecifier:row] : nil;
	UITableView *t = [self respondsToSelector:@selector(table)] ? [self table] : nil;
	// (and Settings done moving its pages: on a cold start the link comes twice -- SpringBoard opens it again once Settings is in front -- and Settings
	//  puts its pages back each time; a row opened while it did went with them, so the picker never stayed (A12Z 18.5, cold "Choose Engine").
	//  The page is on top of its navigation stack, directly or inside the controller that hosts it there on 18, and nothing is moving.)
	UINavigationController *nav = self.navigationController;
	UIViewController *mine = self;
	while (mine.parentViewController && mine.parentViewController != nav) mine = mine.parentViewController;
	BOOL settled = self.view.window && (!nav || (nav.topViewController == mine && !nav.transitionCoordinator));
	if (!ip || !t || !settled || ip.section >= t.numberOfSections || ip.row >= [t numberOfRowsInSection:ip.section]) {   // (the page still being pushed and laid out)
		if (attempt == 0 || attempt == 15) MSBURLLog([NSString stringWithFormat:@"%@ %@: try %d, row %d ip %d table %d window %d settled %d", NSStringFromClass([self class]), path, attempt, row != nil, ip != nil, t != nil, self.view.window != nil, settled]);
		__weak MSBRootListController *weakSelf = self;
		if (attempt < 16 || (attempt >= 100 && attempt < 104)) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [weakSelf msb_openRowForPath:path attempt:attempt + 1]; });
		return;
	}
	[t scrollToRowAtIndexPath:ip atScrollPosition:UITableViewScrollPositionMiddle animated:NO];
	[self tableView:t didSelectRowAtIndexPath:ip];
	MSBURLLog([NSString stringWithFormat:@"%@ %@: row opened (try %d)", NSStringFromClass([self class]), path, attempt]);
	// (looked at once more a moment later: the page on top again and settled means its row's list was taken away by Settings -- opened again, once)
	if (attempt >= 100) return;
	__weak MSBRootListController *weakSelf = self;
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
		MSBRootListController *me = weakSelf;
		UINavigationController *n = me.navigationController;
		UIViewController *m = me;
		while (m.parentViewController && m.parentViewController != n) m = m.parentViewController;
		if (me && me.view.window && n && n.topViewController == m && !n.transitionCoordinator) { MSBURLLog(@"its list was taken away: opened again"); [me msb_openRowForPath:path attempt:100]; }
	});
}
- (void)handleURL:(NSDictionary *)url withCompletion:(id)completion {
	NSString *path = [url isKindOfClass:[NSDictionary class]] ? url[@"path"] : nil;
	MSBURLLog([NSString stringWithFormat:@"%@ handleURL %@ (in window %d)", NSStringFromClass([self class]), url, self.isViewLoaded && self.view.window != nil]);
	if ([path isEqual:@"WINDOW_ENGINE"] && ![self msb_windowsPage]) {   // (1.6.0: the Window Engine row is on the Windows & Multitasking page)
		__weak MSBRootListController *weakSelf = self;
		dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf msb_openWindowsPageForPath:path]; });
		if (completion) ((void (^)(void))completion)();
		return;
	}
	if ([path isEqual:@"GO_APPS"] || [path isEqual:@"WINDOW_ENGINE"]) {
		__weak MSBRootListController *weakSelf = self;
		dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf msb_openRowForPath:path attempt:0]; });
		if (completion) ((void (^)(void))completion)();
		return;
	}
	// (1.8.9.7, 17: a link to Apple's Multitasking & Gestures while its main-list row is out for this page -- prefs:root=MAC_WINDOWS&path=MSAM_LINK_<n>
	//  [/<the link's path>], StatusBarSettingsRow.x MSAMRoute: Apple's page shown from this page's row, as a tap shows it)
	if ([self msb_windowsPage] && [path isKindOfClass:[NSString class]] && [path hasPrefix:@"MSAM_LINK_"]) {
		__weak MSBRootListController *weakSelf = self;
		dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf msb_openApplePageForPath:path attempt:0]; });
		if (completion) ((void (^)(void))completion)();
		return;
	}
	// (1.6.0: a link into one of Apple's multitasking rows this page shows -- sent here from Apple's own page, StatusBarSettingsRow.x: scrolled to)
	if ([self msb_windowsPage] && [path isKindOfClass:[NSString class]] && path.length && [self specifiers] && _msbApplePages.count && [self specifierForID:path]) {
		__weak MSBRootListController *weakSelf = self;
		dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf msb_scrollToRowID:path attempt:0]; });
		if (completion) ((void (^)(void))completion)();
		return;
	}
#if MSBD_WEBAPPS_SHIPPED
	// (1.9.0 WA3: Settings > Web Apps, also with a prefilled Add -- prefs:root=MAC_STATUS_BAR&path=WEB_APPS[/ADD-<b64>], common/WebAppRecord.h
	//  MSBDWebAppAddLink: the name and address kept for the page, which shows its Add sheet once it is on screen; nothing is added until Add is tapped)
	if ([self msb_rootPage] && [path isKindOfClass:[NSString class]] && ([path isEqualToString:@"WEB_APPS"] || [path hasPrefix:@"WEB_APPS/"])) {
		MSBWebAppsTakeLinkPath(path);
		// (291h ADD 3: the Web Apps page already the top entry above this page -- a warm Settings, or SpringBoard's second send once Settings is
		//  in front --: that page takes the place, on screen as it is. Opening the page again waited for THIS page to be on top, which it never
		//  was then: the list only, the RC 5 re-check on 18.5, W4 / S4 / L2 warm)
		if ([self msb_webAppsPageOnTopTakes]) { if (completion) ((void (^)(void))completion)(); return; }
		__weak MSBRootListController *weakSelf = self;
		if (MSBWebAppsRowListed()) dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf msb_openWebAppsPage:0]; });   // (291e: its own row's page)
		else dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf msb_openRowForPath:@"WEB_APPS" attempt:0]; });
		if (completion) ((void (^)(void))completion)();
		return;
	}
#endif
	[super handleURL:url withCompletion:completion];
}
// One of Apple's rows on this page brought into view (its group at the top), once the page is on screen and Settings' navigation has settled.
- (void)msb_scrollToRowID:(NSString *)rowID attempt:(int)attempt {
	PSSpecifier *row = [self specifierForID:rowID];
	NSUInteger at = row ? [_specifiers indexOfObjectIdenticalTo:row] : NSNotFound;
	PSSpecifier *cellRow = row;   // (a group: the first row after it)
	if (row.cellType == PSGroupCell) { cellRow = nil; for (NSUInteger i = at + 1; at != NSNotFound && i < _specifiers.count; i++) { if (((PSSpecifier *)_specifiers[i]).cellType != PSGroupCell) cellRow = _specifiers[i]; break; } }
	NSIndexPath *ip = cellRow ? [self indexPathForSpecifier:cellRow] : nil;
	UITableView *t = [self respondsToSelector:@selector(table)] ? [self table] : nil;
	UINavigationController *nav = self.navigationController;
	UIViewController *mine = self;
	while (mine.parentViewController && mine.parentViewController != nav) mine = mine.parentViewController;
	BOOL settled = self.view.window && (!nav || (nav.topViewController == mine && !nav.transitionCoordinator));
	if (!ip || !t || !settled || ip.section >= t.numberOfSections || ip.row >= [t numberOfRowsInSection:ip.section]) {
		__weak MSBRootListController *weakSelf = self;
		if (attempt < 16) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [weakSelf msb_scrollToRowID:rowID attempt:attempt + 1]; });
		else MSBURLLog([NSString stringWithFormat:@"%@: not scrolled (row %d ip %d settled %d)", rowID, row != nil, ip != nil, settled]);
		return;
	}
	[t layoutIfNeeded];
	CGRect r = row == cellRow ? [t rectForRowAtIndexPath:ip] : [t rectForSection:ip.section];
	CGFloat maxY = MAX(-t.adjustedContentInset.top, t.contentSize.height + t.adjustedContentInset.bottom - t.bounds.size.height);
	[t setContentOffset:CGPointMake(t.contentOffset.x, MIN(MAX(r.origin.y - t.adjustedContentInset.top, -t.adjustedContentInset.top), maxY)) animated:NO];
	MSBURLLog([NSString stringWithFormat:@"%@: scrolled to (try %d, section %ld)", rowID, attempt, (long)ip.section]);
}

// 291h ADD 3: the Web Apps page is the top entry of this page's navigation (pushed above it), or in the stack above this page with one of its
// own sub-pages pushed above it: pop back to the Web Apps entry when needed and ask it to take the link's place now (MSBWebAppsController
// -msb_takeAgain, by name and only in exactly that shape). NO: no such page above this one.
- (BOOL)msb_webAppsPageOnTopTakes {
	UINavigationController *nav = self.navigationController;
	Class c = NSClassFromString(@"MSBWebAppsController");
	UIViewController *page = nav && c ? MSBSSPageIn(nav.topViewController, c) : nil;
	UIViewController *entry = nil;
	if (!page && nav && c) {
		NSArray *stack = nav.viewControllers;
		NSUInteger mine = stack ? [stack indexOfObjectIdenticalTo:MSBSSEntryOf(self, nav)] : NSNotFound;
		for (NSUInteger i = stack.count; mine != NSNotFound && i > mine + 1; i--) {
			UIViewController *p = MSBSSPageIn(stack[i - 1], c);
			if (p) { page = p; entry = stack[i - 1]; break; }
		}
	}
	Method m = page ? class_getInstanceMethod(object_getClass(page), sel_registerName("msb_takeAgain")) : NULL;
	if (!m || strcmp(method_getTypeEncoding(m), "v16@0:8")) return NO;
	if (entry && nav.topViewController != entry) [nav popToViewController:entry animated:NO];
	MSBURLLog(@"WEB_APPS: the Web Apps page on top takes the link's place");
	((void (*)(id, SEL))objc_msgSend)(page, sel_registerName("msb_takeAgain"));
	return YES;
}
// 291e ADD 1: a Web Apps link while Settings' list has the Web Apps row (none on this page): on 15-17 that row's page, as a tap on it does
// (StatusBarSettingsRow.x MSBDOpenWebAppsRow: the sidebar shows Web Apps); else (18: our group in General) the Web Apps page pushed from this one,
// as its row's tap did, once the page is on screen and Settings' navigation has settled. The link's place on that page was kept for it
// (MSBWebAppsTakeLinkPath), which the page takes when it appears.
- (void)msb_openWebAppsPage:(int)attempt {
	BOOL (*openRow)(void) = (BOOL (*)(void))dlsym(RTLD_DEFAULT, "MSBDOpenWebAppsRow");
	if (attempt == 0 && openRow && openRow()) { MSBURLLog(@"WEB_APPS: to the Web Apps row of Settings' list"); return; }
	Class c = NSClassFromString(@"MSBWebAppsController");
	if (!c) return;
	UINavigationController *nav = self.navigationController;
	UIViewController *mine = self;
	while (mine.parentViewController && mine.parentViewController != nav) mine = mine.parentViewController;
	BOOL settled = self.view.window && (!nav || (nav.topViewController == mine && !nav.transitionCoordinator));
	if (!settled) {
		__weak MSBRootListController *weakSelf = self;
		if (attempt < 16) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [weakSelf msb_openWebAppsPage:attempt + 1]; });
		else MSBURLLog(@"WEB_APPS: the page did not settle: the Web Apps page not shown");
		return;
	}
	PSSpecifier *link = [PSSpecifier preferenceSpecifierNamed:@"Web Apps" target:self set:NULL get:NULL detail:c cell:PSLinkCell edit:Nil];
	link.identifier = @"WEB_APPS";
	SEL make = NSSelectorFromString(@"controllerForSpecifier:");
	UIViewController *page = [self respondsToSelector:make] ? ((id (*)(id, SEL, id))objc_msgSend)(self, make, link) : nil;
	if (![page isKindOfClass:c]) { MSBURLLog(@"WEB_APPS: the Web Apps page not made"); return; }
	[self showController:(PSViewController *)page animate:NO];
	MSBURLLog([NSString stringWithFormat:@"WEB_APPS: the Web Apps page shown from this page (try %d)", attempt]);
}

// The Windows & Multitasking page pushed from this one, as a tap on its row does (PSListController's own way: the controller for a link specifier,
// shown), then the place on it.
- (void)msb_openWindowsPageForPath:(NSString *)path {
	Class c = NSClassFromString(@"MSBWindowsListController");
	if (!c) return;
	PSSpecifier *link = [PSSpecifier preferenceSpecifierNamed:@"Windows & Multitasking" target:self set:NULL get:NULL detail:c cell:PSLinkCell edit:Nil];
	link.identifier = @"MAC_WINDOWS";
	SEL make = NSSelectorFromString(@"controllerForSpecifier:");
	UIViewController *page = [self respondsToSelector:make] ? ((id (*)(id, SEL, id))objc_msgSend)(self, make, link) : nil;
	if (![page isKindOfClass:c]) return;
	[self showController:(PSViewController *)page animate:NO];
	if (path.length && [page respondsToSelector:@selector(handleURL:withCompletion:)]) [(PSListController *)page handleURL:@{@"path": path} withCompletion:nil];
}

// 17 (1.8.9.7): Apple's page for Apple's own main-list row (kept while it is out of the list for this page: AppleMultitasking.h MSAMAppleRowFor),
// made by this page from that row and shown, as Settings makes it from its sidebar (-controllerForSpecifier:, then -showController:animate:) --
// never a page of our own making: the generic tap and the sidebar's bundle loader sent -initWithParentListController: to Apple's bundle pages
// and threw on 17.5.1 (macsettings/SidebarGroups.x msbd_show). nil: not shown.
- (UIViewController *)msb_showAppleRow:(PSSpecifier *)apple animated:(BOOL)animated {
	UIViewController *c = nil;
	SEL make = NSSelectorFromString(@"controllerForSpecifier:"), show = NSSelectorFromString(@"showController:animate:");
	if (!apple || ![self respondsToSelector:make] || ![self respondsToSelector:show]) return nil;
	@try { c = ((id (*)(id, SEL, id))objc_msgSend)(self, make, apple); } @catch (NSException *e) { MSBURLLog([NSString stringWithFormat:@"Apple's page: not made (%@)", e.reason]); return nil; }
	if (![c isKindOfClass:[UIViewController class]]) { MSBURLLog(@"Apple's page: not made"); return nil; }
	@try { ((void (*)(id, SEL, id, BOOL))objc_msgSend)(self, show, c, animated); } @catch (NSException *e) { MSBURLLog([NSString stringWithFormat:@"Apple's page: not shown (%@)", e.reason]); return nil; }
	MSBURLLog([NSString stringWithFormat:@"Apple's page shown from its own row: %@", NSStringFromClass([c class])]);
	return c;
}
// The row's Apple row to show its page by (nil: the row's own page class, the usual tap -- 18, or 17 with Apple's row still in the main list).
- (PSSpecifier *)msb_appleRowOf:(PSSpecifier *)sp {
	PSSpecifier *apple = MSAMAppleRowFor(sp);
#if DEBUG
	if (apple && access("/tmp/msb-am17-detail", F_OK) == 0) { MSBURLLog(@"Apple's page: the row's own page class (debug, /tmp/msb-am17-detail)"); return nil; }   // (the 17.5 probe of the other way)
#endif
	return apple;
}
// A link to Apple's page through this page's row (MSAM_LINK_<n>[/<the rest>], handleURL above): once this page is on top and Settings has stopped
// moving its pages (a cold start brings the link twice), that page shown as a tap shows it -- or, when it is above this page already, gone back to
// (its own pages above it closed), never a second copy -- and the rest of the link handed on to it where it takes links.
- (void)msb_openApplePageForPath:(NSString *)path attempt:(int)attempt {
	NSRange slash = [path rangeOfString:@"/"];
	NSString *rowID = slash.location == NSNotFound ? path : [path substringToIndex:slash.location];
	NSString *rest = slash.location == NSNotFound ? nil : [path substringFromIndex:slash.location + 1];
	PSSpecifier *row = [self specifierForID:rowID];
	UINavigationController *nav = self.navigationController;
	UIViewController *mine = self;
	while (mine.parentViewController && mine.parentViewController != nav) mine = mine.parentViewController;
	NSArray *stack = nav.viewControllers;
	NSUInteger at = stack ? [stack indexOfObjectIdenticalTo:mine] : NSNotFound;
	if (!row || !nav || nav.transitionCoordinator || at == NSNotFound || (at == stack.count - 1 && !self.view.window)) {
		__weak MSBRootListController *weakSelf = self;
		if (attempt < 20) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [weakSelf msb_openApplePageForPath:path attempt:attempt + 1]; });
		else MSBURLLog([NSString stringWithFormat:@"%@: not opened (row %d, page settled %d)", rowID, row != nil, at != NSNotFound]);
		return;
	}
	PSSpecifier *apple = [self msb_appleRowOf:row];
	UIViewController *above = at + 1 < stack.count ? stack[at + 1] : nil, *c = nil;
	id aboveSpec = [above respondsToSelector:@selector(specifier)] ? ((id (*)(id, SEL))objc_msgSend)(above, @selector(specifier)) : nil;
	if (above && aboveSpec && (aboveSpec == apple || aboveSpec == row)) { if (nav.topViewController != above) [nav popToViewController:above animated:NO]; c = above; }
	else {
		if (nav.topViewController != mine) [nav popToViewController:mine animated:NO];
		c = [self msb_showAppleRow:apple ?: row animated:NO];
	}
	MSBURLLog([NSString stringWithFormat:@"%@ (try %d): %@, the rest %@", rowID, attempt, c == above && c ? @"was there" : c ? @"shown" : @"not shown", rest ?: @"none"]);
	if (c && rest.length && [c respondsToSelector:@selector(handleURL:withCompletion:)]) [(PSListController *)c handleURL:@{@"path": rest} withCompletion:nil];
}

// A link row to one of Apple's pages (17 with the hold switch off, AppleMultitasking.h: Multitasking & Gestures by Apple's own link): Settings opens
// it, as a search result. 17 (1.8.9.7): Apple's page made from Apple's own row (msb_showAppleRow).
- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
	NSInteger i = [self indexForIndexPath:ip];
	PSSpecifier *sp = i >= 0 && i < (NSInteger)_specifiers.count ? _specifiers[i] : nil;
	PSSpecifier *apple = sp ? [self msb_appleRowOf:sp] : nil;
	if (apple && [self msb_showAppleRow:apple animated:YES]) { [tv deselectRowAtIndexPath:ip animated:YES]; return; }
	NSString *link = [sp propertyForKey:@"msbdAppleLink"];
	if ([link isKindOfClass:[NSString class]]) {
		[tv deselectRowAtIndexPath:ip animated:YES];
		MSBURLLog([NSString stringWithFormat:@"Apple's link opened: %@", link]);
		MSAMOpenLink(link);
		return;
	}
	[super tableView:tv didSelectRowAtIndexPath:ip];
}
- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
	UITableViewCell *cell = [super tableView:tv cellForRowAtIndexPath:ip];
	if ([NSStringFromClass([cell class]) containsString:@"Slider"]) {
		MSBDFitValueLabels(cell);   // (common/SliderCells.h, shared with the Dock page)
		dispatch_async(dispatch_get_main_queue(), ^{ MSBDFitValueLabels(cell); });   // (the value label may be made during the first layout)
		// (the desktop's Icon Size, 1.7.5: its value goes out while it is dragged -- the icons follow live -- whatever the cell's own default)
		PSSpecifier *sp = [cell respondsToSelector:@selector(specifier)] ? [(PSTableCell *)cell specifier] : nil;
		BOOL live = [[sp propertyForKey:@"key"] isEqual:@MSBD_DESKTOP_ICON_KEY] || [[sp propertyForKey:@"key"] isEqual:@MSBD_DESKTOP_CORNER_KEY];   // (and App Icon Corner Radius, 1.7.9)
		MSBDSliderCellContinuous(cell, live);   // (any other slider row: as Settings made it)
	}
	return cell;
}

- (NSArray *)specifiers {
	if (!_specifiers) {
		_specifiers = [self loadSpecifiersFromPlistName:[self msb_plistName] target:self];
		if ([self msb_rootPage]) {
			// (305: where the main list has no row of ours, the link rows go right after the Go Menu group -- the place of the Finder group they followed
			//  until 1.9.0, before Finder, Activity Monitor, Diagnostics and Report a Problem left this page -- in the main list's order: Desktop,
			//  Windows & Multitasking, Web Apps. before: a link group already in to go in front of (nil: after the ones already in))
			NSArray *linkGroups = @[@"DESKTOP_LINK_GROUP", @"WINDOWS_LINK_GROUP", @"WEB_APPS_GROUP"];
			NSUInteger (^afterGoMenu)(NSArray *, NSString *) = ^NSUInteger(NSArray *specs, NSString *before) {
				NSUInteger at = NSNotFound;
				for (NSUInteger i = 0; i < specs.count; i++) if ([((PSSpecifier *)specs[i]).identifier isEqualToString:@"GO_APPS"]) { at = i; break; }
				if (at == NSNotFound) return specs.count;
				for (NSUInteger i = at + 1; i < specs.count; i++) {
					PSSpecifier *sp = specs[i];
					if (sp.cellType != PSGroupCell) continue;
					if ([sp.identifier isEqualToString:before] || ![linkGroups containsObject:sp.identifier]) return i;
				}
				return specs.count;
			};
			NSArray *untested = [self msbd_untestedSpecifiers];   // (on top: "Enable Anyway" on an untested iPadOS version, or the crash guard's note)
			if (untested.count) { NSMutableArray *all = [untested mutableCopy]; [all addObjectsFromArray:_specifiers]; _specifiers = all; }
			if (!MSBWindowsRowListed()) {   // (where the Windows & Multitasking row is not in Settings' list: a link to its page, where its rows were)
				PSSpecifier *g = [PSSpecifier groupSpecifierWithID:@"WINDOWS_LINK_GROUP"];
				[g setProperty:@YES forKey:@"stockHides"];   // (in stock mode that page has only its note: the link goes with the other window rows)
				PSSpecifier *link = [PSSpecifier preferenceSpecifierNamed:@"Windows & Multitasking" target:self set:NULL get:NULL detail:NSClassFromString(@"MSBWindowsListController") cell:PSLinkCell edit:Nil];
				link.identifier = @"MAC_WINDOWS";
				UIImage *icon = MSBWindowsIcon();
				if (icon) [link setProperty:icon forKey:@"iconImage"];
				NSUInteger at = afterGoMenu(_specifiers, nil);
				NSMutableArray *all = [_specifiers mutableCopy];
				[all insertObjects:@[g, link] atIndexes:[NSIndexSet indexSetWithIndexesInRange:NSMakeRange(at, 2)]];
				_specifiers = all;
			}
			if (!MSBDesktopRowListed()) {   // (the same for the Desktop page, Finder's page since 305: a link of its own, where the Finder group was)
				PSSpecifier *link = [PSSpecifier preferenceSpecifierNamed:@"Desktop" target:self set:NULL get:NULL detail:NSClassFromString(@"MSBDesktopListController") cell:PSLinkCell edit:Nil];
				link.identifier = @"MAC_DESKTOP";
				UIImage *icon = MSBDesktopIcon();
				if (icon) [link setProperty:icon forKey:@"iconImage"];
				NSUInteger at = afterGoMenu(_specifiers, @"WINDOWS_LINK_GROUP");
				NSMutableArray *all = [_specifiers mutableCopy];
				[all insertObjects:@[[PSSpecifier groupSpecifierWithID:@"DESKTOP_LINK_GROUP"], link] atIndexes:[NSIndexSet indexSetWithIndexesInRange:NSMakeRange(at, 2)]];
				_specifiers = all;
			}
			if (!MSBLockScreenRowListed()) {
				PSSpecifier *g = [PSSpecifier groupSpecifierWithID:@"LOCK_LINK_GROUP"];
				PSSpecifier *link = [PSSpecifier preferenceSpecifierNamed:@"Lock Screen" target:self set:NULL get:NULL detail:NSClassFromString(@"MSBMacLockScreenController") cell:PSLinkCell edit:Nil];
				link.identifier = @"MAC_LOCK_SCREEN";
				UIImage *icon = MSBLockScreenIcon();
				if (icon) [link setProperty:icon forKey:@"iconImage"];
				NSMutableArray *all = [_specifiers mutableCopy];
				[all addObject:g];
				[all addObject:link];
				_specifiers = all;
			}
#if MSBD_WEBAPPS_SHIPPED
			if (!MSBWebAppsRowListed()) {   // (1.9.0 WA3: Settings > Web Apps, where the Finder group was (305: after Go Menu); only while the hold switch is
				// on -- held, no row at all; 291e: only while Settings' list has no Web Apps row of its own -- no row twice)
				PSSpecifier *g = [PSSpecifier groupSpecifierWithID:@"WEB_APPS_GROUP"];
				PSSpecifier *link = [PSSpecifier preferenceSpecifierNamed:@"Web Apps" target:self set:NULL get:NULL detail:NSClassFromString(@"MSBWebAppsController") cell:PSLinkCell edit:Nil];
				link.identifier = @"WEB_APPS";
				NSUInteger at = afterGoMenu(_specifiers, nil);
				NSMutableArray *all = [_specifiers mutableCopy];
				[all insertObjects:@[g, link] atIndexes:[NSIndexSet indexSetWithIndexesInRange:NSMakeRange(at, 2)]];
				_specifiers = all;
			}
#endif
			if (!MSBOptimizePerformanceRowListed()) {
				PSSpecifier *g = [PSSpecifier groupSpecifierWithID:@"OPTPERF_LINK_GROUP"];
				PSSpecifier *link = [PSSpecifier preferenceSpecifierNamed:@"Optimize Performance" target:self set:NULL get:NULL detail:[MSBOptimizePerformanceController class] cell:PSLinkCell edit:Nil];
				link.identifier = @"MAC_OPTIMIZE_PERFORMANCE";
				NSMutableArray *all = [_specifiers mutableCopy];
				[all addObject:g];
				[all addObject:link];
				_specifiers = all;
			}
		}
		// The Control Center group by its style (1.8.0): the size slider sizes BigSurCenter's own drop-down panel opened from our status bar and our
		// own Control Center (Mac; greyed on iPadOS 18, not sized there yet) -- never with iPadOS's or the stock status bar --, Hide Grabber only
		// iPadOS's own Control Center's line; the footer from the style (common/OwnPageRows.h: the Settings search leaves them out the same way).
		// The Notifications group's footer from the Banner Style the same way.
		if ([self msb_rootPage]) {
			int ccStyle = MSBCCStyleShown();
			BOOL sizeSlider = MSBDCCSizeRowShown(ccStyle, MSBStockBarStored()), grabber = ccStyle == kMSBDCCStyleStock;
			BOOL sizeGreyed = sizeSlider && MSBDCCSizeRowGreyed(ccStyle, [NSProcessInfo processInfo].operatingSystemVersion.majorVersion);
			NSMutableArray *kept = [_specifiers mutableCopy];
			for (PSSpecifier *spec in _specifiers) {
				if (([[spec propertyForKey:@"key"] isEqual:kMSBDCCScaleKey] && !sizeSlider) || ([spec.identifier isEqualToString:kMSBDCCGrabberRowID] && !grabber)) [kept removeObject:spec];
				if ([[spec propertyForKey:@"key"] isEqual:kMSBDCCScaleKey] && sizeGreyed) [spec setProperty:@NO forKey:@"enabled"];
				if ([spec.identifier isEqualToString:@"CC_GROUP"]) [spec setProperty:MSBCCGroupFooter(ccStyle, sizeSlider, sizeGreyed) forKey:@"footerText"];
				if ([spec.identifier isEqualToString:@"BANNERS_GROUP"]) [spec setProperty:MSBBannerGroupFooter(MSBBannerStyleShown()) forKey:@"footerText"];
			}
			_specifiers = kept;
		}
		// Keyboard Button in Status Bar: offered across iPadOS 15-18 (common/KeyboardPillRule.h MSBDKeyboardPillOS; OwnPageRows.h: the search leaves it out outside 15-18).
		if ([self msb_rootPage] && !MSBDKeyboardPillOS([NSProcessInfo processInfo].operatingSystemVersion.majorVersion)) {
			NSMutableArray *kept = [_specifiers mutableCopy];
			for (PSSpecifier *spec in _specifiers)
				if ([spec.identifier isEqualToString:kMSBDKeyboardPillGroupID] || [[spec propertyForKey:@"key"] isEqual:kMSBDKeyboardPillKey]) [kept removeObject:spec];
			_specifiers = kept;
		}
		// The Control Center size slider: small and large glyphs at its ends, like Apple's own size sliders, instead of a raw number.
		for (PSSpecifier *spec in _specifiers) {
			if (![[spec propertyForKey:@"key"] isEqual:@"controlCenterScale"]) continue;
			UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:17 weight:UIImageSymbolWeightRegular];
			UIImage *small = [UIImage systemImageNamed:@"textformat.size.smaller" withConfiguration:cfg], *large = [UIImage systemImageNamed:@"textformat.size.larger" withConfiguration:cfg];
			small = [small imageWithTintColor:[UIColor secondaryLabelColor] renderingMode:UIImageRenderingModeAlwaysOriginal];   // (grey, like Apple's slider glyphs)
			large = [large imageWithTintColor:[UIColor secondaryLabelColor] renderingMode:UIImageRenderingModeAlwaysOriginal];
			if (small && large) { [spec setProperty:small forKey:@"leftImage"]; [spec setProperty:large forKey:@"rightImage"]; }
		}
		// The desktop's Icon Size (1.7.5 item 4): a small and a large folder at its ends, the same way, no number (as Apple's own size sliders).
		for (PSSpecifier *spec in _specifiers) {
			if (![[spec propertyForKey:@"key"] isEqual:@"desktopIconSize"]) continue;
			UIImage *small = [UIImage systemImageNamed:@"folder" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:13 weight:UIImageSymbolWeightRegular]];
			UIImage *large = [UIImage systemImageNamed:@"folder" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:20 weight:UIImageSymbolWeightRegular]];
			small = [small imageWithTintColor:[UIColor secondaryLabelColor] renderingMode:UIImageRenderingModeAlwaysOriginal];
			large = [large imageWithTintColor:[UIColor secondaryLabelColor] renderingMode:UIImageRenderingModeAlwaysOriginal];
			if (small && large) { [spec setProperty:small forKey:@"leftImage"]; [spec setProperty:large forKey:@"rightImage"]; }
		}
		// The desktop's App Icon Corner Radius (1.7.9 item 4): a square and a circle at its ends, the same way. Where an icon theme gives app icons a
		// shape of its own (no rounded square), its footer says what the slider does then (SpringBoard's reading, DesktopAppCorner.h).
		for (PSSpecifier *spec in _specifiers) {
			if ([[spec propertyForKey:@"key"] isEqual:@MSBD_DESKTOP_CORNER_KEY]) {
				UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:17 weight:UIImageSymbolWeightRegular];
				UIImage *square = [[UIImage systemImageNamed:@"square" withConfiguration:cfg] imageWithTintColor:[UIColor secondaryLabelColor] renderingMode:UIImageRenderingModeAlwaysOriginal];
				UIImage *circle = [[UIImage systemImageNamed:@"circle" withConfiguration:cfg] imageWithTintColor:[UIColor secondaryLabelColor] renderingMode:UIImageRenderingModeAlwaysOriginal];
				if (square && circle) { [spec setProperty:square forKey:@"leftImage"]; [spec setProperty:circle forKey:@"rightImage"]; }
			}
			int custom = 0;
			if ([spec.identifier isEqualToString:@"DESKTOP_CORNER_GROUP"] && MSBDDesktopThemeCornerFromState(MSBDesktopThemeCornerNow(), &custom) >= 0 && custom) {
				NSString *footer = [spec propertyForKey:@"footerText"];
				if ([footer isKindOfClass:[NSString class]]) [spec setProperty:[footer stringByAppendingString:@"\n\nYour icon theme gives app icons a shape of its own. Moving the slider gives desktop app icons rounded corners instead."] forKey:@"footerText"];
			}
		}
		// The desktop's icons on iPadOS 17+: offered, unless SpringBoard's check of the Home Screen parts they use failed on this iPadOS build
		// (common/DesktopCheck.h) -- then they stay off there and the switch is left out. The Mac Switcher is offered on 17+ (off unless switched on,
		// as everywhere). On 18+ both need SpringBoard's typed keyboard focus lock (StatusBar.x DMFocusLock18OK): left out where its check failed on
		// this build.
		if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion >= 17) {
			// (the conditions and the rows: common/OwnPageState.h, OwnPageRows.h -- the Settings search leaves them out the same way)
			BOOL noFocus18 = MSBDFocusLock18Failed();
			BOOL desktopFailed = MSBDDesktopRowsFailed();
			NSMutableArray *kept = [_specifiers mutableCopy];
			for (PSSpecifier *spec in _specifiers) if ((desktopFailed && MSBDDesktopCheckRow([spec propertyForKey:@"key"], spec.identifier))
			                                           || (noFocus18 && [[spec propertyForKey:@"key"] isEqual:kMSBDMacSwitcherKey])) [kept removeObject:spec];
			if (desktopFailed && [self msb_desktopPage]) for (PSSpecifier *spec in kept) if ([spec.identifier isEqualToString:@"DESKTOP_GROUP"])   // (the page with nothing else: says why)
				[spec setProperty:@"The desktop isn't available on this iPadOS version." forKey:@"footerText"];
			if (noFocus18) {   // (and its group's rows: Go to the App's Desktop, 1.7.1, and Swipe Up to Quit, 1.8.6, are the Mac Switcher's; Recent Apps
				               //  with Left-Edge Swipe, grouped there since 1.8.6, is Stage Manager's strip and stays; an empty group goes, msb_composeFooters)
				BOOL inGroup = NO;
				for (PSSpecifier *spec in _specifiers) {
					if (spec.cellType == PSGroupCell) inGroup = [spec.identifier isEqualToString:kMSBDMacSwitcherGroupID];
					if (inGroup && spec.cellType != PSGroupCell && ![spec.identifier isEqualToString:kMSBDStripSwipeRowID]) [kept removeObject:spec];
				}
			}
			_specifiers = kept;
		}
		// Stage Manager as an engine only exists on iPadOS 16+ (and only where Stage Manager runs, MSBEngineState greys it out elsewhere).
		if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion < 16) for (PSSpecifier *spec in _specifiers) {
			if (![[spec propertyForKey:@"key"] isEqual:@"windowEngine"] || ![spec respondsToSelector:NSSelectorFromString(@"values")] || ![spec respondsToSelector:NSSelectorFromString(@"setValues:titles:shortTitles:")]) continue;
			NSArray *v = ((id (*)(id, SEL))objc_msgSend)(spec, NSSelectorFromString(@"values"));
			NSDictionary *td = ((id (*)(id, SEL))objc_msgSend)(spec, NSSelectorFromString(@"titleDictionary"));
			NSDictionary *sd = ((id (*)(id, SEL))objc_msgSend)(spec, NSSelectorFromString(@"shortTitleDictionary"));
			NSMutableArray *values = [NSMutableArray array], *titles = [NSMutableArray array], *shorts = [NSMutableArray array];
			for (NSString *x in v) { if ([x isEqual:@"stagemanager"]) continue; [values addObject:x]; [titles addObject:td[x] ?: x]; [shorts addObject:sd[x] ?: td[x] ?: x]; }
			((void (*)(id, SEL, id, id, id))objc_msgSend)(spec, NSSelectorFromString(@"setValues:titles:shortTitles:"), values, titles, shorts);
			[spec setProperty:kMSBLicenseHint forKey:@"staticTextMessage"];   // (the picker page's footer, as on 16+)
		}
		// MilkyWay4 does not run on iPadOS 16, so there it is not offered as an engine and not named in the notes.
		if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion >= 16) {
			for (PSSpecifier *spec in _specifiers) {
				NSString *footer = [spec propertyForKey:@"footerText"];
				if ([footer isKindOfClass:[NSString class]] && [footer containsString:@"MilkyWay4"])
					[spec setProperty:[footer stringByReplacingOccurrencesOfString:@", MilkyWay4 or " withString:@" or "] forKey:@"footerText"];
				if (![[spec propertyForKey:@"key"] isEqual:@"windowEngine"]) continue;
				NSMutableArray *values = [NSMutableArray array], *titles = [NSMutableArray array], *shorts = [NSMutableArray array];
				BOOL api = YES;   // (guard: a newer iPadOS might not have these)
				for (NSString *sel in @[@"values", @"titleDictionary", @"shortTitleDictionary", @"setValues:titles:shortTitles:"]) api = api && [spec respondsToSelector:NSSelectorFromString(sel)];
				if (!api) continue;
				NSArray *v = ((id (*)(id, SEL))objc_msgSend)(spec, NSSelectorFromString(@"values"));
				NSDictionary *td = ((id (*)(id, SEL))objc_msgSend)(spec, NSSelectorFromString(@"titleDictionary"));
				NSDictionary *sd = ((id (*)(id, SEL))objc_msgSend)(spec, NSSelectorFromString(@"shortTitleDictionary"));
				for (NSUInteger i = 0; i < v.count; i++) {
					if ([v[i] isEqual:@"milkyway"]) continue;
					[values addObject:v[i]];
					// (1.5.0: no engine is marked any more -- the Stage Manager engine is out of "Experimental" and a first install picks it where it runs,
					//  sshtoggled FreezeOldDefaults; Aerial lost its "Recommended")
					// (sm-160: where the engine's check passed through a way Settings offers as untested -- iPadOS 16.0 -- the row says so; 16.1 is offered normally)
					BOOL untested = [v[i] isEqual:@"stagemanager"] && MSBDStageManagerUntested(NULL);
					[titles addObject:untested ? @"Stage Manager (Untested)" : (td[v[i]] ?: v[i])];
					[shorts addObject:sd[v[i]] ?: td[v[i]] ?: v[i]];
				}
				((void (*)(id, SEL, id, id, id))objc_msgSend)(spec, NSSelectorFromString(@"setValues:titles:shortTitles:"), values, titles, shorts);
				// (the picker page's footer says why Stage Manager is greyed there: no Stage Manager on this iPad, iPadOS 16.0, not checked yet, or not
				//  supported on this iPadOS version -- the row alone said nothing in the first case; staticTextMessage = the list's footer, as on the
				//  Status Bar Style page. Since 1.5.2 MSBEngineListController puts the why under Native and the hint under Third-Party itself; this
				//  one-group footer is what the page shows only if PSListItemsController ever builds it differently)
				NSString *why = MSBDStageManagerFooter();
				[spec setProperty:why ? [NSString stringWithFormat:@"%@\n\n%@", why, kMSBLicenseHint] : kMSBLicenseHint forKey:@"staticTextMessage"];
			}
		}
		// No working engine (none installed, or the one that would run is an untested build, which runs on its own): the Window Engine row says
		// "None" and the Windows group (whose switches only work through an engine) is left out, with a short note (StatusBar.x shows the dots then),
		// but for Double-Tap a Title Bar to, which Finder's and TextEdit's windows use without an engine too: it stays in the group, with a line
		// saying so (common/OwnPageRows.h MSBDNoEngineKeepsRow; 1.8.3.1).
		for (PSSpecifier *spec in [_specifiers copy]) {
			if (![[spec propertyForKey:@"key"] isEqual:@"windowEngine"]) continue;
			NSString *engine = [self readPreferenceValue:spec];
			if ([engine isKindOfClass:[NSString class]] && ![engine isEqualToString:@"none"] && MSBEngineState(engine) == 2) break;
			BOOL onItsOwn = [engine isKindOfClass:[NSString class]] && ![engine isEqualToString:@"none"] && MSBEngineState(engine) == 1;   // (an untested build: runs on its own)
			SEL setShort = NSSelectorFromString(@"setShortTitleDictionary:"), setTitles = NSSelectorFromString(@"setTitleDictionary:");
			if ([spec respondsToSelector:setShort] && [spec respondsToSelector:setTitles] && [engine isKindOfClass:[NSString class]]) {
				NSMutableDictionary *sd = [NSMutableDictionary dictionary];
				NSDictionary *oldShort = [spec respondsToSelector:NSSelectorFromString(@"shortTitleDictionary")] ? ((id (*)(id, SEL))objc_msgSend)(spec, NSSelectorFromString(@"shortTitleDictionary")) : nil;
				NSDictionary *oldTitles = [spec respondsToSelector:NSSelectorFromString(@"titleDictionary")] ? ((id (*)(id, SEL))objc_msgSend)(spec, NSSelectorFromString(@"titleDictionary")) : nil;
				if ([oldShort isKindOfClass:[NSDictionary class]]) [sd addEntriesFromDictionary:oldShort];
				sd[engine] = onItsOwn ? [NSString stringWithFormat:@"%@ (On Its Own)", MSBEngineNameVersion(engine)] : @"None";   // (the row only: the picker's own rows say "Untested, Runs on Its Own")
				((void (*)(id, SEL, id))objc_msgSend)(spec, setShort, sd);
				if ([engine isEqualToString:@"none"]) {
					NSMutableDictionary *td = [oldTitles isKindOfClass:[NSDictionary class]] ? [oldTitles mutableCopy] : [NSMutableDictionary dictionary];
					td[@"none"] = @"None";
					((void (*)(id, SEL, id))objc_msgSend)(spec, setTitles, td);
				}
			}
			NSMutableArray *kept = [NSMutableArray array];
			BOOL hiding = NO;
			for (PSSpecifier *sp in _specifiers) {
				if (sp.cellType == PSGroupCell) hiding = [sp.identifier isEqualToString:kMSBDWindowsGroupID];
				// (New Windows Open at Fill: the windows an engine opens -- audit 1.8.3 M4; Snap Windows to Edges: an engine's windows -- 1.8.6; Keep Covered
				//  Windows in Front: the engines' windows -- 1.8.4.1 item 7. Rows of Window Behavior since 1.8.6: the row goes, its group stays)
				if ([sp.identifier isEqualToString:kMSBDNewWindowsFillRowID] || [sp.identifier isEqualToString:kMSBDSnapRowID] || [sp.identifier isEqualToString:kMSBDKeepCoveredRowID]) continue;
				if ([sp.identifier isEqualToString:kMSBDRecentStripRowID]) continue;   // (Recent Windows Strip: the engines' windows, 1.8.8.2 F29)
				if ([sp.identifier isEqualToString:kMSBDCornerGrabRowID]) continue;   // (Drag a Corner into a Window: Aerial, Zetsu and MilkyWay4 only)
				if ([sp.identifier isEqualToString:@"ENGINE_GROUP"]) [sp setProperty:onItsOwn ? [NSString stringWithFormat:@"%@ hasn't been tested with MacStatusBar&Dock yet, so it runs on its own and the window features are off.", MSBEngineNameVersion(engine)]
				                                                                               : @"No tested window engine is installed, so the window features are off." forKey:@"footerText"];
				BOOL windowsGroup = sp.cellType == PSGroupCell && [sp.identifier isEqualToString:kMSBDWindowsGroupID];
				if (windowsGroup) [sp setProperty:@"Finder and TextEdit windows still use this setting." forKey:@"footerText"];
				if (!hiding || windowsGroup || MSBDNoEngineKeepsRow(MSBDRowRuleKey([sp propertyForKey:@"key"], sp.identifier))) [kept addObject:sp];
			}
			_specifiers = kept;
			break;
		}
		// Stage Manager as the engine: the Windows group's rows that work through a third-party engine's windows are left out (common/OwnPageRows.h
		// MSBDStageManagerKeepsRow keeps the rest).
		for (PSSpecifier *spec in [_specifiers copy]) {
			if (![[spec propertyForKey:@"key"] isEqual:@"windowEngine"]) continue;
			NSString *engine = [self readPreferenceValue:spec];
			if (![engine isKindOfClass:[NSString class]] || ![engine isEqualToString:@"stagemanager"]) break;
			NSMutableArray *kept = [NSMutableArray array];
			BOOL hiding = NO;
			for (PSSpecifier *sp in _specifiers) {
				if (sp.cellType == PSGroupCell) hiding = [sp.identifier isEqualToString:kMSBDWindowsGroupID];
				if ([sp.identifier isEqualToString:kMSBDKeepCoveredRowID]) continue;   // (Keep Covered Windows in Front: not on Stage Manager for now, statusbar/KeepCovered.h)
				if ([sp.identifier isEqualToString:kMSBDCornerGrabRowID]) continue;   // (Drag a Corner into a Window: Aerial, Zetsu and MilkyWay4 only)
				if ([sp.identifier isEqualToString:@"ENGINE_GROUP"])
					[sp setProperty:MSBStageManagerOnState() == 2 ? @"Stage Manager is off, so apps open full screen. Tap Turn On Stage Manager, or turn it on in Control Center."
					                                               : @"Apple's Stage Manager does the windowing, with the Mac look on top. Other engines are not loaded." forKey:@"footerText"];
				// (the window handles, Window Size and Double-Tap a Title Bar to are Stage Manager's own windows' too: their style and tint, the size new
				//  windows open at and what a double tap on a title bar does stay -- the last was left out until 1.8.3.1, GitHub #11)
				BOOL itsToo = MSBDStageManagerKeepsRow(MSBDRowRuleKey([sp propertyForKey:@"key"], sp.identifier));   // (common/OwnPageRows.h; App Window Sizes with Window Size)
				if ([sp.identifier isEqualToString:kMSBDResizeHandlesPageRowID]) itsToo = YES;   // (Resize Handles sub-page link: kept with Stage Manager too)
				if (!hiding || itsToo || (sp.cellType == PSGroupCell && [sp.identifier isEqualToString:kMSBDWindowsGroupID])) [kept addObject:sp];
				// (Stage Manager off -- the user said Not Now, declined Apple's introduction, or switched it off: nothing is written for them; this button is
				//  their yes, and SpringBoard turns it on -- 1.5.1, consent)
				if (sp == spec && MSBStageManagerOnState() == 2) {
					PSSpecifier *b = [PSSpecifier preferenceSpecifierNamed:@"Turn On Stage Manager" target:self set:NULL get:NULL detail:Nil cell:PSButtonCell edit:Nil];
					[b setIdentifier:@"MSB_SM_TURN_ON"];
					b.buttonAction = @selector(msb_turnOnStageManager:);
					[kept addObject:b];
				}
			}
			_specifiers = kept;
			break;
		}
		// Stage Manager picked, but not supported on this iPadOS version (the engine's self-check failed): the default engine runs, and the footer says why.
		for (PSSpecifier *spec in [_specifiers copy]) {
			if (![[spec propertyForKey:@"key"] isEqual:@"windowEngine"]) continue;
			id stored = [super readPreferenceValue:spec];
			NSString *os = nil;
			if (![stored isKindOfClass:[NSString class]] || ![stored isEqualToString:@"stagemanager"] || !MSBStageManagerUnsupported(&os)) break;
			for (PSSpecifier *sp in _specifiers) if ([sp.identifier isEqualToString:@"ENGINE_GROUP"])
				[sp setProperty:[NSString stringWithFormat:@"Stage Manager isn't supported as a window engine on iPadOS %@ yet, so the default engine is used.", os ?: @"(this version)"] forKey:@"footerText"];
			break;
		}
		// A third-party engine on an iPad with Stage Manager (1.6.0, the Windows & Multitasking page: one explanation of how the two go together): the
		// engine's footer says what the pick did to Apple's setting (smHoldConsent: kept off while that engine runs, back as it was without windowing).
		// Only for an engine that has a library of its own (Aerial, Zetsu, MilkyWay4): MSBEngineState answers 2 for any other name, "none" too, and
		// with no engine at all this footer took the place of "No tested window engine is installed" (iPad 2 16.7.7: "... while none runs").
		for (PSSpecifier *spec in [_specifiers copy]) {
			if (![[spec propertyForKey:@"key"] isEqual:@"windowEngine"]) continue;
			NSString *engine = [self readPreferenceValue:spec];
			if (!MSBStageManagerAvailable() || ![engine isKindOfClass:[NSString class]] || !MSBEngineLibraries()[engine] || MSBEngineState(engine) != 2) break;
			for (PSSpecifier *sp in _specifiers) if ([sp.identifier isEqualToString:@"ENGINE_GROUP"])
				[sp setProperty:[NSString stringWithFormat:@"Only the chosen engine is loaded. Stage Manager stays off while %@ runs, and comes back as you had it when you turn off windowing.", MSBEngineName(engine)] forKey:@"footerText"];
			break;
		}
		// "Resize Handles" (ours or Stage Manager's) is only a choice with Stage Manager as the engine: the other engines always have ours.
		for (PSSpecifier *spec in [_specifiers copy]) {
			if (![[spec propertyForKey:@"key"] isEqual:@"windowEngine"]) continue;
			NSString *engine = [self readPreferenceValue:spec];
			if ([engine isKindOfClass:[NSString class]] && [engine isEqualToString:@"stagemanager"]) {
				// (Stage Manager: its Resize Handles stay; Recent Apps with Left-Edge Swipe only where it has been run through, OwnPageRows.h MSBDStripSwipeOS)
				if (!MSBDStripSwipeOS([NSProcessInfo processInfo].operatingSystemVersion.majorVersion)) {
					NSMutableArray *kept = [NSMutableArray array];
					for (PSSpecifier *sp in _specifiers) if (![sp.identifier isEqualToString:kMSBDStripSwipeRowID]) [kept addObject:sp];
					_specifiers = kept;
				}
				break;
			}
			NSMutableArray *kept = [NSMutableArray array];
			for (PSSpecifier *sp in _specifiers)   // (Recent Apps with Left-Edge Swipe: Stage Manager's strip, as Resize Handles)
				if (![sp.identifier isEqualToString:kMSBDStripSwipeRowID] && ![[sp propertyForKey:@"key"] isEqual:kMSBDResizeHandlesKey]) [kept addObject:sp];
			_specifiers = kept;
			break;
		}
		// Resize Handles sub-page (1.8.9.5, ResizeHandles.plist): Handle Style (Mac / Stage Manager) only with Stage Manager as the engine; no working
		// engine leaves the handle rows out, matching OwnPageRows.h MSBDOwnRowHidden.
		if ([self msb_resizeHandlesPage]) {
			NSString *engine = MSBEngineShownWithoutRow();
			BOOL works = ![engine isEqualToString:@"none"] && MSBEngineState(engine) == 2;
			if (!works) {
				_specifiers = [NSMutableArray array];
			} else if (![engine isEqualToString:@"stagemanager"]) {
				NSMutableArray *kept = [NSMutableArray array];
				for (PSSpecifier *sp in _specifiers) if (![[sp propertyForKey:@"key"] isEqual:kMSBDResizeHandlesKey]) [kept addObject:sp];
				_specifiers = kept;
			}
		}
		// Recent Windows Strip (1.8.8.2 F29): Aerial's, Zetsu's and MilkyWay4's windows, on the iPadOS where it runs (common/RecentStripRule.h
		// MSBDRecentStripOS, the rule of common/OwnPageRows.h too); never with Stage Manager as the engine (its strip: Recent Apps with Left-Edge Swipe)
		for (PSSpecifier *spec in [_specifiers copy]) {
			if (![[spec propertyForKey:@"key"] isEqual:@"windowEngine"]) continue;
			NSString *engine = [self readPreferenceValue:spec];
			BOOL sm = [engine isKindOfClass:[NSString class]] && [engine isEqualToString:@"stagemanager"];
			if (sm || !MSBDRecentStripOS([NSProcessInfo processInfo].operatingSystemVersion.majorVersion)) {
				NSMutableArray *kept = [NSMutableArray array];
				for (PSSpecifier *sp in _specifiers) if (![sp.identifier isEqualToString:kMSBDRecentStripRowID]) [kept addObject:sp];
				_specifiers = kept;
			}
			break;
		}
				// "Resize Apps to Fit Windows" only works with MilkyWay4 (Zetsu always fits apps to its windows itself, Aerial never does): with any
		// other engine, or none, its group and switch are left out.
		for (PSSpecifier *spec in [_specifiers copy]) {
			if (![[spec propertyForKey:@"key"] isEqual:@"windowEngine"]) continue;
			NSString *engine = [self readPreferenceValue:spec];
			if ([engine isKindOfClass:[NSString class]] && [engine isEqualToString:@"milkyway"]) break;
			NSMutableArray *kept = [NSMutableArray array];
			for (PSSpecifier *sp in _specifiers) if (![[sp propertyForKey:@"key"] isEqual:kMSBDResizeRowKey]) [kept addObject:sp];
			_specifiers = kept;
			break;
		}
		// The Wi-Fi Menu on iPadOS 18+ needs SpringBoard's typed keyboard focus lock for its password sheet (WiFiMenu.h DMWiFiOSOK): its switch is
		// left out where that check failed on this build.
		if (MSBDFocusLock18Failed()) {
			NSMutableArray *kept = [NSMutableArray array];
			BOOL hiding = NO;
			for (PSSpecifier *sp in _specifiers) {
				if (sp.cellType == PSGroupCell) hiding = [sp.identifier isEqualToString:kMSBDWiFiGroupID];
				if (!hiding) [kept addObject:sp];
			}
			_specifiers = kept;
		}
		// Prewarm Apps (1.7.5) works only through the prewarm block in dasd: its group, footer and switch are left out where the block is not armed
		// -- dasd's record of its last start, or no quit set kept by SpringBoard (common/PrewarmArmed.h) --, as the switch would do nothing there
		// (1.7.7 item 5). The Settings search leaves the row out the same way (common/TweakSpotlight.h MTSShownRows).
		if ([self msb_windowsPage]) {
			_msbPrewarmShown = MSBDPrewarmAppsShown() != 0;
			NSMutableArray *kept = [NSMutableArray array];
			for (PSSpecifier *sp in _specifiers) if (_msbPrewarmShown || ![sp.identifier isEqualToString:kMSBDPrewarmRowID]) [kept addObject:sp];
			_specifiers = kept;
		}
		// Keep Tailspin Off (1.7.9) the same way: its group, footer and switch are left out where the root helper has not found perfdiagsselfenabled
		// reading the key it sets (its state file, common/TailspinGuard.h). The Settings search leaves the row out the same way (MTSShownRows).
		if ([self msb_windowsPage]) {
			_msbTailspinShown = MSBDTailspinRowShown() != 0;
			NSMutableArray *kept = [NSMutableArray array];
			for (PSSpecifier *sp in _specifiers) if (_msbTailspinShown || ![sp.identifier isEqualToString:kMSBDTailspinRowID]) [kept addObject:sp];
			_specifiers = kept;
		}
		// Single Mute installed and switched on: it shows the mute icon and ours steps aside (OtherTweaks.h), so the switch says who does it.
		NSString *muteBy = MSBDOtherTweakDoing(kMSBDDupMuteIcon, NO);
		if (muteBy) for (PSSpecifier *spec in _specifiers) if ([spec.identifier isEqualToString:@"AUDIO_GROUP"])
			[spec setProperty:[NSString stringWithFormat:@"%@ is showing the mute icon.", muteBy] forKey:@"footerText"];
		if (MSBStockBarStored()) {   // stock status bar: what only our status bar and windows use is hidden (Report a Problem: on Optimize Performance since 305, never hidden)
			NSMutableArray *kept = [NSMutableArray array];
			BOOL hiding = NO;
			for (PSSpecifier *spec in _specifiers) {
				if (spec.cellType == PSGroupCell) hiding = [[spec propertyForKey:@"stockHides"] boolValue];
				if (!hiding && !(spec.cellType != PSGroupCell && [[spec propertyForKey:@"stockHides"] boolValue])) [kept addObject:spec];   // (1.8.6: a row marked on its own, in a mixed group)
			}
			_specifiers = kept;
		}
		_specifiers = [self msbd_hideRowsWhenLineOff:_specifiers offFooter:@"Everything except the Dock is off. Turn it on to change its settings. Takes effect after a respring."];
		if ([self msb_windowsPage]) _specifiers = [self msb_windowsPageNotes:_specifiers];
		if ([self msb_resizeHandlesPage]) _specifiers = [self msb_windowsPageNotes:_specifiers];
		if ([self msb_windowsPage]) _specifiers = MSBComposeGroupFooters(_specifiers);   // (1.8.6: the grouped rows' footers, from the rows shown)
		if ([self msb_desktopPage]) _specifiers = [[self msb_desktopInstallAnywayRow:_specifiers] mutableCopy];
		if ([self msb_desktopPage]) _specifiers = [[self msb_desktopFixViewRows:_specifiers] mutableCopy];   // (305: before the note, which may go after Finder's group)
		if ([self msb_desktopPage]) _specifiers = [self msb_desktopPageNotes:_specifiers];
		// The Activities page's Timers row only where SpringBoard runs the timers source, its Apps row (and the group's footer about apps) only where
		// it lists other apps' activities -- this iPadOS version in common/LiveActivities.h's lists, filled by the device pass; Apps never on 15/16:
		// no switch that does nothing (review 1.8.4 P2-L3). The search leaves them out the same way (OwnPageRows.h).
		if ([self msb_rootPage]) for (PSSpecifier *sp in _specifiers) if ([sp.identifier isEqualToString:@"LIVE_ACTIVITIES_GROUP"])   // (its words: what this iPadOS shows)
			[sp setProperty:@(MSBDLAGroupFooter(MSBDLATimersRowShown(), MSBDLAAppsRowShown())) forKey:@"footerText"];
		if ([self msb_liveActivitiesPage] && (!MSBDLATimersRowShown() || !MSBDLAAppsRowShown())) {
			BOOL timers = MSBDLATimersRowShown(), apps = MSBDLAAppsRowShown();
			NSMutableArray *kept = [_specifiers mutableCopy];
			for (PSSpecifier *sp in _specifiers) {
				id key = [sp propertyForKey:@"key"];
				if ((!timers && [key isEqual:kMSBDLATimersRowKey]) || (!apps && [key isEqual:kMSBDLAAppsRowKey])) [kept removeObject:sp];
				if (!apps && [sp.identifier isEqualToString:@"LIVE_ACTIVITIES_KINDS"]) [sp removePropertyForKey:@"footerText"];   // ("Apps show their own...")
			}
			_specifiers = kept;
		}
		// Apple's own multitasking settings, live and still Apple's, after ours (AppleMultitasking.h: per iPadOS version where Apple keeps them; 16: General's
		// Picture in Picture and Gestures). Only while this page is the place for them -- the same answer that takes Apple's rows out of their page
		// (StatusBarSettingsRow.x) -- and only an entry whose page is there with the rows it must have.
		if ([self msb_windowsPage] && MSAMWanted(MSBWindowsRowListed())) {
			_msbApplePages = [NSMutableArray array];
			NSMutableArray *all = [_specifiers mutableCopy];
			for (NSNumber *n in MSAMSourcesFor(MSAMOS())) {
				if (!MSAMEntryOK(n.intValue)) continue;
				NSArray *rows = MSAMEntryRows(n.intValue, self, _msbApplePages);
				if (rows.count) [all addObjectsFromArray:rows];
			}
			_specifiers = all;
		}
		// Where Apple's page has no rows to show (17, 18: Multitasking & Gestures is a SwiftUI page), a row of ours that opens it: by Apple's own link where
		// Settings has its URL handler (17), else Apple's page shown from here (18). Apple's own row stays; no row where the way to the page is not there.
		if ([self msb_windowsPage] && MSAMPageLive()) {
			NSMutableArray *all = nil;
			for (NSNumber *n in MSAMSourcesFor(MSAMOS())) {
				if (kMSAMSources[n.intValue].kind == MSAMRows) continue;
				PSSpecifier *row = MSAMLinkRowSpecifier(n.intValue, self);
				if (!row) continue;
				if (!all) { all = [_specifiers mutableCopy]; [all addObject:[PSSpecifier groupSpecifierWithID:@"MSAM_LINK_GROUP"]]; }
				[all addObject:row];
			}
			if (all) _specifiers = all;
		}
		// The last SpringBoard crash (24 h) was another tweak's: one quiet line at the bottom of the page, nothing else (CrashExplain.h).
		NSString *other = [self msb_rootPage] ? MSBDOtherTweakCrashNote() : nil;
		if (other) {
			PSSpecifier *note = [PSSpecifier groupSpecifierWithID:@"MSBD_OTHER_CRASH"];
			[note setProperty:other forKey:@"footerText"];
			_specifiers = [[_specifiers arrayByAddingObject:note] mutableCopy];
		}
		// Acknowledgements (1.8.5): at the very end of the Status Bar page, whatever is hidden above (the stock bar, the line off).
		if ([self msb_rootPage]) {
			PSSpecifier *ag = [PSSpecifier groupSpecifierWithID:@"ACK_GROUP"];
			PSSpecifier *ack = [PSSpecifier preferenceSpecifierNamed:@"Acknowledgements" target:self set:NULL get:NULL detail:[MSBAcknowledgementsController class] cell:PSLinkCell edit:Nil];
			ack.identifier = @"ACKNOWLEDGEMENTS";
			_specifiers = [[_specifiers arrayByAddingObjectsFromArray:@[ag, ack]] mutableCopy];
		}
		[self msb_updateGoToDesktopRow:NO];
		[self msb_updateTapEnlargeRow:NO];
		[self msb_updateHomeAdaptRow:NO];
		[self msb_updateDesktopNamesRow:NO];
	}
	return _specifiers;
}
// 1.8.6 (KT 10 Nov): the single-switch groups of the Windows & Multitasking page are grouped (Mac Switcher, Window Behavior, Advanced). Each grouped
// footer says a sentence per switch, only for the switches the page shows now (a row left out for this engine or iPadOS takes its sentence with it);
// a group left with no row goes. The words are the single groups' footers of 1.8.5.
static NSString *MSBGroupedRowSentence(NSString *rowKey) {
	static NSDictionary<NSString *, NSString *> *words;
	static dispatch_once_t once;
	dispatch_once(&once, ^{ words = @{
		@"goToAppDesktop": @"Go to the App's Desktop: opening an app whose window is on another desktop takes you there. When it's off, the window comes to the desktop you're on.",
		@"mswSwipeUpQuit": @"Swipe Up to Quit: flicking a window up in the Mac Switcher, or swiping it up with two fingers on a trackpad, quits the app, as in the App Switcher. Drag a window to move it to another desktop.",
		@"smStripSwipe": @"Recent Apps with Left-Edge Swipe: swiping in from the left edge shows Stage Manager's recent apps. With the Dock at Left, that swipe stays the Dock's.",
		@"recentStrip": @"Recent Windows Strip: minimized windows wait at the side of the desktop as small pictures, as with Stage Manager on a Mac. Tap or click one to swap it with the window in front, or drag it out to where you want it. Drag a window to the strip to put it there. The Home Screen keeps room for it. When a window covers the strip, move the pointer to the edge, tap its handle, or choose Window > Show Recent Windows.",
		@"newWindowsFill": @"New Windows Open at Fill: new windows fill the desktop, and Fit to Window doesn't tile them. Apps with their own size open at that size.",
		@"snapWindowsToEdges": @"Snap Windows to Edges: a window you move or resize lines up with the screen's edges, the menu bar, the Dock and the windows next to it. When it's off, a window stays where you let go.",
		@"keepCoveredInFront": @"Keep Covered Windows in Front: when a window comes to the front, any smaller window it would cover completely stays in front of it, so it's never lost behind a bigger window.",
		@"cornerDragToWindow": @"Drag a Corner into a Window: drag a full-screen app's bottom corner inward to turn it into a window. While on, swipes that start in those corners do this instead of Screenshot, Quick Note or going Home.",
		@"homeMinimizesWindows": @"Home Minimizes Windows: swiping up from the bottom or pressing the Home button minimizes the windows, so the Home Screen shows. Opening an app brings its window back.",
		@"homeMinimizesAdapt": @"Adapt to Trackpad & Mouse: while a trackpad or mouse is connected, such as the Magic Keyboard for iPad, going Home leaves the windows where they are, as on a Mac. Without one, Home minimizes them. A keyboard alone doesn't count.",
		@"escEndsTyping": @"Esc Ends Typing in Windows: Esc puts away the text cursor in a windowed app, like clicking the desktop. Terminal apps keep their Esc.",
		@"flexResizeWindows": @"Resize Apps to Fit Windows: apps lay themselves out to fit their window, like on a Mac. When it's off, an app keeps its full-screen layout and is scaled down to fit.",
		@"hideTrafficLights": @"Turn Off Traffic Lights: hides the window buttons in the status bar for full-screen apps.",
		@"magnifyTrafficLights": @"Magnify Traffic Lights: touching a window's buttons with a finger makes them bigger, so you can pick one. Slide to another, lift to use it, or lift away to cancel. With a trackpad or mouse, the button under the pointer grows a little.",
		@"tapEnlargesTrafficLights": @"Tap to Enlarge: a tap with a finger makes the buttons bigger and leaves them so. Tap one to use it, or tap anywhere else to put them back. When it's off, a tap uses the button at once. A click always does.",
		@"prewarmApps": @"Prewarm Apps: iPadOS starts some apps in the background before you open them, so they open faster. Turn this off to keep that memory free on an iPad with little RAM.",
		@"keepTailspinOff": @"Keep Tailspin Off: iPadOS turns on tailspin, a performance trace for Apple's diagnostics, for a few days at a time. It holds tens of MB of memory and samples the whole system many times a second.",
	}; });
	return [rowKey isKindOfClass:[NSString class]] ? words[rowKey] : nil;
}
static NSMutableArray *MSBComposeGroupFooters(NSArray *specs) {
	NSSet *grouped = [NSSet setWithObjects:kMSBDMacSwitcherGroupID, kMSBDWindowBehaviorGroupID, kMSBDTrafficLightsGroupID, kMSBDAdvancedGroupID, nil];
	NSMutableArray *out = [NSMutableArray arrayWithCapacity:specs.count];
	for (NSUInteger i = 0; i < specs.count; i++) {
		PSSpecifier *g = specs[i];
		if (g.cellType != PSGroupCell || ![grouped containsObject:g.identifier ?: @""]) { [out addObject:g]; continue; }
		NSMutableArray *lines = [NSMutableArray array];
		NSUInteger rows = 0;
		for (NSUInteger j = i + 1; j < specs.count && ((PSSpecifier *)specs[j]).cellType != PSGroupCell; j++) {
			rows++;
			NSString *line = MSBGroupedRowSentence([specs[j] propertyForKey:@"key"]);
			if (line) [lines addObject:line];
		}
		if (!rows) continue;   // (every row left out here: the group goes too)
		if (lines.count) [g setProperty:[lines componentsJoinedByString:@"\n\n"] forKey:@"footerText"];
		else [g removePropertyForKey:@"footerText"];
		[out addObject:g];
	}
	return out;
}
// Home Minimizes Windows and Adapt to Trackpad & Mouse as shown (1.8.9.6 H68, -msb_updateHomeRows:): the two switches as SpringBoard reads them
// (never set, or not a boolean: on), the trackpad or mouse it publishes, and whether our code runs (statusbar/HomeAway.h DMHomeAwayRowFor,
// DMHomeAdaptRowFor).
static int MSBHomePrefOn(CFStringRef key) {
	CFPropertyListRef v = CFPreferencesCopyAppValue(key, kMSBBarDomain);
	int on = !(v && CFGetTypeID(v) == CFBooleanGetTypeID() && !CFBooleanGetValue(v));   // (never set: on)
	if (v) CFRelease(v);
	return on;
}
static DMHomeAwayRow MSBHomeRowNow(void) {
	CFPreferencesAppSynchronize(kMSBBarDomain);
	return DMHomeAwayRowFor(MSBHomePrefOn(CFSTR("homeMinimizesWindows")), MSBHomePrefOn(CFSTR("homeMinimizesAdapt")), MSBDPointerAttached(), MSBDGateWanted());
}
static DMHomeAdaptRow MSBHomeAdaptRowNow(void) {
	CFPreferencesAppSynchronize(kMSBBarDomain);
	return DMHomeAdaptRowFor(MSBHomePrefOn(CFSTR("homeMinimizesWindows")), MSBHomePrefOn(CFSTR("homeMinimizesAdapt")), MSBDPointerAttached(), MSBDGateWanted());
}
// Window Behavior's footer with the line that says why Home Minimizes Windows shows off (right after Adapt to Trackpad & Mouse's sentence, else
// Home Minimizes Windows', else last), or without it.
#define kMSBHomeAdaptedLine @"Home Minimizes Windows is off while a trackpad or mouse is connected, because Adapt to Trackpad & Mouse is on."
static NSString *MSBHomeAdaptedFooter(NSString *footer, int adapted) {
	NSMutableArray *paras = footer.length ? [[footer componentsSeparatedByString:@"\n\n"] mutableCopy] : [NSMutableArray array];
	[paras removeObject:kMSBHomeAdaptedLine];
	if (adapted) {
		NSUInteger at = [paras indexOfObject:MSBGroupedRowSentence(@"homeMinimizesAdapt") ?: @""];
		if (at == NSNotFound) at = [paras indexOfObject:MSBGroupedRowSentence(@"homeMinimizesWindows") ?: @""];
		[paras insertObject:kMSBHomeAdaptedLine atIndex:at == NSNotFound ? paras.count : at + 1];
	}
	return [paras componentsJoinedByString:@"\n\n"];
}
// The Windows & Multitasking page when its rows cannot work: MacStatusBar off (its switch is on the Status Bar page) -- only a note, as that page
// shows only its switch then; the stock status bar -- its rows are left out as on the Status Bar page (stockHides), and a note says what runs;
// MacStatusBar&Dock not running on this iPadOS version or in safe mode -- the rows are greyed (msbd_hideRowsWhenLineOff), a note says where to look.
- (NSMutableArray *)msb_windowsPageNotes:(NSArray *)specs {
	NSString *why = nil;
	if (!MSBDLineEnabled(@"MacStatusBar")) why = @"MacStatusBar is off, and with it the window features. Turn it on in Status Bar to change these settings. Takes effect after a respring.";
	else if (MSBStockBarStored()) why = @"With the stock status bar, your window engine works on its own, with its own settings.";
	else if (!MSBDGateWanted()) why = @"MacStatusBar&Dock is not running right now, so these settings can't be changed. See Status Bar.";
	if (!why) return [specs mutableCopy];
	PSSpecifier *note = [PSSpecifier groupSpecifierWithID:@"MSB_WINDOWS_NOTE"];
	[note setProperty:why forKey:@"footerText"];
	if (MSBDLineEnabled(@"MacStatusBar") && !MSBStockBarStored()) return [[@[note] arrayByAddingObjectsFromArray:specs] mutableCopy];   // (greyed rows below)
	// (Keep Tailspin Off stays under the note: the root helper applies it whatever the status bar does -- no stockHides on its group)
	NSMutableArray *kept = [@[note] mutableCopy];
	for (PSSpecifier *sp in specs)   // (common/OwnPageRows.h: Keep Tailspin Off, with its group's header -- Advanced -- whose footer then says only its part)
		if (MSBDBarOffKeepsRow(sp.identifier) || (sp.cellType == PSGroupCell && [sp.identifier isEqualToString:kMSBDAdvancedGroupID])) [kept addObject:sp];
	return kept;
}
// The Desktop page (1.7.5) when its rows cannot work: MacStatusBar off -- only a note, as on the Windows & Multitasking page; MacStatusBar&Dock not
// running on this iPadOS version or in safe mode -- the rows greyed (msbd_hideRowsWhenLineOff) under a note; Finder off -- the desktop is Finder's,
// so a note and the rows greyed (msb_updateDesktopNamesRow). The stock status bar keeps the desktop: nothing to say then. Since 305 Finder's own
// group is at the top of this page: with Finder off the note comes right after it, above the rows it greys.
- (NSMutableArray *)msb_desktopPageNotes:(NSArray *)specs {
	NSString *why = nil;
	BOOL onlyNote = !MSBDLineEnabled(@"MacStatusBar"), finderOff = NO;
	if (onlyNote) why = @"MacStatusBar is off, and with it the desktop. Turn it on in Status Bar to change these settings. Takes effect after a respring.";
	else if (!MSBDGateWanted()) why = @"MacStatusBar&Dock is not running right now, so these settings can't be changed. See Status Bar.";
	else if (!MSBFinderStored()) { why = @"Finder is off, so the desktop is off too. Turn on Finder above to change these settings."; finderOff = YES; }
	if (!why) return [specs mutableCopy];
	PSSpecifier *note = [PSSpecifier groupSpecifierWithID:@"MSB_DESKTOP_NOTE"];
	[note setProperty:why forKey:@"footerText"];
	if (onlyNote) return [@[note] mutableCopy];
	NSUInteger at = 0;   // (Finder off: after the Finder group, whose switch turns it back on; else on top)
	if (finderOff) for (NSUInteger i = 0; i < specs.count; i++) {
		if (![((PSSpecifier *)specs[i]).identifier isEqualToString:@"FINDER_GROUP"]) continue;
		for (at = i + 1; at < specs.count && ((PSSpecifier *)specs[at]).cellType != PSGroupCell; at++) {}
		break;
	}
	NSMutableArray *out = [specs mutableCopy];
	[out insertObject:note atIndex:at];   // (greyed rows below)
	return out;
}
// Install Anyway (1.9.4): no row and no word in the footer in a build that does not offer it (common/InstallAnywayOffer.h; the search the same).
- (NSArray *)msb_desktopInstallAnywayRow:(NSArray *)specs {
	if (MSBD_INSTALL_ANYWAY_SHIPPED) return specs;
	NSMutableArray *kept = [NSMutableArray arrayWithCapacity:specs.count];
	for (PSSpecifier *sp in specs) {
		if ([sp.identifier isEqualToString:kMSBDInstallAnywayRowID]) continue;
		NSString *footer = [sp.identifier isEqualToString:@"FINDER_GROUP"] ? [sp propertyForKey:@"footerText"] : nil;
		if ([footer isKindOfClass:[NSString class]]) [sp setProperty:MSBDFinderFooterWithoutInstallAnyway(footer) forKey:@"footerText"];
		[kept addObject:sp];
	}
	return kept;
}
// Fix View to First Page (305, KT 17 Dec): the desktop's View menu has it, so the page shows it only where there is no View menu and it works -- with
// Finder off the Home Screen has no View menu; the stock status bar has no menus, but SpringBoard runs no Fix View there either (347) --
// (common/OwnPageRows.h MSBDFixViewRowShown; the search the same).
- (NSArray *)msb_desktopFixViewRows:(NSArray *)specs {
	if (MSBDFixViewRowShown(MSBStockBarStored(), MSBFinderStored())) return specs;
	NSMutableArray *kept = [NSMutableArray arrayWithCapacity:specs.count];
	for (PSSpecifier *sp in specs) if (![sp.identifier isEqualToString:@"DESKTOP_LOCK_FIRST_PAGE_GROUP"] && ![sp.identifier isEqualToString:@"DESKTOP_LOCK_FIRST_PAGE"]) [kept addObject:sp];
	return kept;
}

// "Go to the App's Desktop" (1.7.1) is the Mac Switcher's: greyed while the Mac Switcher is off (as Apple greys a row that depends on another
// switch), live when that switch changes -- as Show Tweak Settings in Search on General's page (macsettings/AppleAppRows.x, 305).
- (void)msb_updateGoToDesktopRow:(BOOL)reload {
	CFPreferencesAppSynchronize(kMSBBarDomain);
	CFPropertyListRef v = CFPreferencesCopyAppValue(CFSTR("macSwitcher"), kMSBBarDomain);
	BOOL on = v && CFGetTypeID(v) == CFBooleanGetTypeID() && CFBooleanGetValue(v);   // (never set: off)
	if (v) CFRelease(v);
	if (!MSBDGateWanted()) on = NO;   // (untested iPadOS / safe mode: every row greyed, LineSwitch.h -- this one stays so)
	for (PSSpecifier *spec in _specifiers) {
		if (![spec.identifier isEqualToString:@"MSW_GO_TO_APP_DESKTOP"] && ![spec.identifier isEqualToString:@"MSW_SWIPE_UP_QUIT"]) continue;   // (and Swipe Up to Quit, 1.8.6)
		[spec setProperty:@(on) forKey:@"enabled"];
		if (reload) [self reloadSpecifier:spec animated:YES];
	}
}

// "Tap to Enlarge" (453) is part of Magnify Traffic Lights: greyed while that is off, live when it changes.
- (void)msb_updateTapEnlargeRow:(BOOL)reload {
	CFPreferencesAppSynchronize(kMSBBarDomain);
	CFPropertyListRef v = CFPreferencesCopyAppValue(CFSTR("magnifyTrafficLights"), kMSBBarDomain);
	BOOL on = !v || CFGetTypeID(v) != CFBooleanGetTypeID() || CFBooleanGetValue(v);   // (never set: on)
	if (v) CFRelease(v);
	if (!MSBDGateWanted()) on = NO;   // (untested iPadOS / safe mode: every row greyed, LineSwitch.h -- this one stays so)
	for (PSSpecifier *spec in _specifiers) {
		if (![spec.identifier isEqualToString:@"LIGHTS_TAP_ENLARGE"]) continue;
		[spec setProperty:@(on) forKey:@"enabled"];
		if (reload) [self reloadSpecifier:spec animated:YES];
		break;
	}
}

// "Adapt to Trackpad & Mouse" (1.8.8.1; 1.8.9.6 H68): decided by DMHomeAdaptRowFor so the overriding control stays tappable whenever our code runs
// (never trapping the user out of any pair of stored values when a pointer is connected), and updates Home Minimizes Windows with it.
- (void)msb_updateHomeAdaptRow:(BOOL)reload {
	DMHomeAdaptRow a = MSBHomeAdaptRowNow();
	BOOL on = (BOOL)a.enabled;
	for (PSSpecifier *spec in _specifiers) {
		if (![spec.identifier isEqualToString:@"HOME_MINIMIZES_ADAPT"]) continue;
		NSNumber *was = [spec propertyForKey:@"enabled"];
		[spec setProperty:@(on) forKey:@"enabled"];
		if (reload && (!was || was.boolValue != on)) [self reloadSpecifier:spec animated:YES];
		break;
	}
	[self msb_updateHomeShownRow:reload];   // (Home Minimizes Windows itself: what Home does now, 1.8.9.6 H68)
}
- (void)msb_updateHomeRows:(BOOL)reload {
	[self msb_updateHomeAdaptRow:reload];
}
// "Home Minimizes Windows" (1.8.9.6: nothing changes for the user, the row only shows better) shows what
// Home does now: off and greyed while Adapt to Trackpad & Mouse and a trackpad or mouse keep the windows (statusbar/HomeAway.h DMHomeAwayRowFor,
// SpringBoard's own rule with the pointer it publishes: common/InputDevices.h), with a line in Window Behavior's footer saying why; the stored
// choice again when the pointer goes or Adapt is switched off. Live: the pointer's note while the Windows page is visible (MSBWindowsListController
// below), Adapt's and this switch's own change (-setPreferenceValue:specifier:). Only what is shown: nothing is ever written for it.
- (void)msb_updateHomeShownRow:(BOOL)reload {
#if MSBD_HOME_SHOWN_SHIPPED
	DM_FEATURE_MARK("home-minimizes-shown");
#endif
	DMHomeAwayRow r = MSBHomeRowNow();
	for (PSSpecifier *spec in _specifiers) {
		if ([spec.identifier isEqualToString:kMSBDWindowBehaviorGroupID]) {
			NSString *was = [spec propertyForKey:@"footerText"], *now = MSBHomeAdaptedFooter(was, r.adapted);
			if ([now isEqualToString:was ?: @""]) continue;
			if (now.length) [spec setProperty:now forKey:@"footerText"];
			else [spec removePropertyForKey:@"footerText"];
			if (reload) [self reloadSpecifier:spec animated:NO];
			continue;
		}
		if (![spec.identifier isEqualToString:@"HOME_MINIMIZES_WINDOWS"]) continue;
		NSNumber *shown = [spec propertyForKey:@"msbHomeShown"], *enabled = [spec propertyForKey:@"enabled"];
		[spec setProperty:@((BOOL)r.enabled) forKey:@"enabled"];
		[spec setProperty:@((BOOL)r.shown) forKey:@"msbHomeShown"];
		if (reload && (!shown || shown.boolValue != (BOOL)r.shown || !enabled || enabled.boolValue != (BOOL)r.enabled)) [self reloadSpecifier:spec animated:YES];
	}
}

// "Hide Desktop Icon Names" (1.7.2), Icon Size (1.7.5) and Show Sticky Notes (1.8.8.1) are the desktop's: greyed while Finder or Show Desktop Icons is off (both on unless set),
// live when either changes -- as Go to the App's Desktop above. On the Desktop page (1.7.5) Show Desktop Icons itself is greyed while Finder is off
// (the page's note says why: Finder's switch is at the top of the same page since 305).
- (void)msb_updateDesktopNamesRow:(BOOL)reload {
	CFPreferencesAppSynchronize(kMSBBarDomain);
	BOOL finder = MSBFinderStored(), on = finder;
	CFPropertyListRef v = CFPreferencesCopyAppValue(CFSTR("desktopIcons"), kMSBBarDomain);
	if (v && CFGetTypeID(v) == CFBooleanGetTypeID() && !CFBooleanGetValue(v)) on = NO;   // (never set: on)
	if (v) CFRelease(v);
	if (!MSBDGateWanted()) on = finder = NO;   // (untested iPadOS / safe mode: every row greyed, LineSwitch.h -- these stay so)
	for (PSSpecifier *spec in _specifiers) {
		BOOL icons = [spec.identifier isEqualToString:@"DESKTOP_ICONS"];
		if (!icons && ![spec.identifier isEqualToString:@"DESKTOP_HIDE_NAMES"] && ![spec.identifier isEqualToString:@"DESKTOP_ICON_SIZE"]
		    && ![spec.identifier isEqualToString:@"DESKTOP_APP_CORNER"] && ![spec.identifier isEqualToString:@"DESKTOP_STICKY_NOTES"]
		    && ![spec.identifier isEqualToString:@"DESKTOP_SHOW_IPAD_DRIVE"] && ![spec.identifier isEqualToString:@"DESKTOP_SHOW_EXTERNAL_DRIVES"]
		    && ![spec.identifier isEqualToString:@"DESKTOP_DRIVE_ICON_STYLE"]) continue;   // (Show Sticky Notes, the volume switches and Disk Icon Style: live on the desktop)
		if (icons && ![self msb_desktopPage]) continue;
		BOOL style = [spec.identifier isEqualToString:@"DESKTOP_DRIVE_ICON_STYLE"];   // (also Finder's sidebar: on with Finder, desktop icons or not)
		[spec setProperty:@(icons || style ? finder : on) forKey:@"enabled"];
		if (reload) [self reloadSpecifier:spec animated:YES];
	}
	[self msb_setCornerMatchRow:MSBDesktopCornerStored() != nil reload:reload];
}
// Match Home Screen Icons (1.7.9 item 4): there to use while a corner of the user's own is stored and the desktop's rows are on. When the slider's
// first move stores one, only this row is reloaded: reloading the slider's own cell while it is dragged ended the drag (M1, 1.7.9~r03: Settings
// sent one value as the finger went down and the next only as it lifted).
- (void)msb_setCornerMatchRow:(BOOL)stored reload:(BOOL)reload {
	PSSpecifier *match = [self specifierForID:@"DESKTOP_CORNER_MATCH"], *slider = [self specifierForID:@"DESKTOP_APP_CORNER"];
	if (!match) return;
	id rows = [slider propertyForKey:@"enabled"];
	[match setProperty:@(stored && slider && (!rows || [rows boolValue])) forKey:@"enabled"];
	if (reload) [self reloadSpecifier:match animated:YES];
}
// Match Home Screen Icons pressed: the user's corner removed -- the desktop's app icons have the Home Screen's shape again and follow it; the
// slider goes back to where that shape is, and the row greys until the slider is moved again.
- (void)msb_matchHomeScreenCorners:(PSSpecifier *)spec {
	CFPreferencesSetAppValue(CFSTR(MSBD_DESKTOP_CORNER_KEY), NULL, kMSBBarDomain);
	CFPreferencesAppSynchronize(kMSBBarDomain);
	gMSBDesktopCornerWritten = -1;
	notify_post("com.besiktasliseba.macstatusbar.finder.pref");
	PSSpecifier *slider = [self specifierForID:@"DESKTOP_APP_CORNER"];
	if (slider) [self reloadSpecifier:slider animated:YES];
	[self msb_setCornerMatchRow:NO reload:YES];
}

// Back on the Windows & Multitasking page: Prewarm Apps comes or goes when the prewarm block's state changed since the list was built (a dasd
// started again since, the quit set's file gone or back: common/PrewarmArmed.h) -- the list built again, as the Desktop page does for its note.
- (void)msb_prewarmMaybeChanged {
	if (!_specifiers || ![self msb_windowsPage] || (MSBDPrewarmAppsShown() != 0) == _msbPrewarmShown) return;
	_specifiers = nil;
	[self reloadSpecifiers];
}
// ... and Keep Tailspin Off when the root helper's answer changed since (an iPadOS update, the helper's first look after an install).
- (void)msb_tailspinMaybeChanged {
	if (!_specifiers || ![self msb_windowsPage] || (MSBDTailspinRowShown() != 0) == _msbTailspinShown) return;
	_specifiers = nil;
	[self reloadSpecifiers];
}

// The saved engine can name one this device does not offer (MilkyWay4 saved before an update to iPadOS 16, or an engine since removed): the tweak
// then runs the default one (DMActiveEngine / MSBDDefaultEngine), so that is the one shown as picked (an untested Aerial too: "Untested, Runs on Its Own").
- (id)readPreferenceValue:(PSSpecifier *)specifier {
	if ([[specifier propertyForKey:@"key"] isEqual:@"stockStatusBar"]) return MSBStockBarStored() ? @"stock" : @"mac";   // the row and its picker page show/pick these two strings
	if ([[specifier propertyForKey:@"key"] isEqual:@(kMSBDMenuBarSizeKey)]) return @(MSBMenuBarSizeStored());   // (0 / 1 / 2: the crash guard's false is Small)
	if ([[specifier propertyForKey:@"key"] isEqual:@MSBD_DESKTOP_ICON_KEY]) return @(MSBDesktopIconShownNow());   // (never set: the Home Screen's size, as SpringBoard uses it)
	if ([[specifier propertyForKey:@"key"] isEqual:@MSBD_DESKTOP_CORNER_KEY]) return @(MSBDesktopCornerShownNow());   // (never set: the Home Screen's shape, as SpringBoard read it)
	if ([[specifier propertyForKey:@"key"] isEqual:@"prewarmApps"]) return @(MSBPrewarmAppsInForce());   // (never set: off on a 2 GB iPad, as SpringBoard reads it)
	if ([[specifier propertyForKey:@"key"] isEqual:@kMSBDTailspinKey]) return @(MSBTailspinOffInForce());   // (never set: on with 2 GB, as the root helper reads it)
	if ([[specifier propertyForKey:@"key"] isEqual:@kMSBDCCStyleKey]) return @(MSBDCCStyleValue(MSBCCStyleShown()));   // (never set: the rule's default, CCStyle.h)
	if ([[specifier propertyForKey:@"key"] isEqual:@kMSBDBannerStyleKey]) return @(MSBDBannerStyleValue(MSBBannerStyleShown()));   // (never set: the rule's default, BannerStyle.h)
	if ([[specifier propertyForKey:@"key"] isEqual:@kMSBDWindowSizeKey]) return @(MSBDWindowSizeName(MSBWindowSizeStored(NULL)));   // (never set, or anything but small / large: Default)
	if ([[specifier propertyForKey:@"key"] isEqual:kMSBDShowResizeHandlesKey]) {
		id raw = [super readPreferenceValue:specifier];
		return @(MSBDShowHandlesModeText(MSBDShowHandlesModeFromText([raw isKindOfClass:[NSString class]] ? [(NSString *)raw UTF8String] : NULL)));
	}
#if MSBD_HOME_SHOWN_SHIPPED
	if ([[specifier propertyForKey:@"key"] isEqual:@"homeMinimizesWindows"]) return @((BOOL)MSBHomeRowNow().shown);   // (1.8.9.6 H68: what Home does now; the stored value is never written for it)
#endif
	if ([[specifier propertyForKey:@"key"] isEqual:kMSBDCCScaleKey]) return @(MSBCCSizeShown());   // (never set: the chosen Control Center's own size, as SpringBoard reads it)
	id value = [super readPreferenceValue:specifier];
	if (![[specifier propertyForKey:@"key"] isEqual:@"windowEngine"]) return value;
	NSArray *offered = [specifier respondsToSelector:NSSelectorFromString(@"values")] ? ((id (*)(id, SEL))objc_msgSend)(specifier, NSSelectorFromString(@"values")) : nil;
	return MSBEngineShown(value, offered);   // ("none": no engine at all, shown as "None", see -specifiers)
}
// Picking a Window Engine: Mac Status Bar's own preference is saved as before, then the other engines are stopped from loading (see above).
- (void)setPreferenceValue:(id)value specifier:(PSSpecifier *)specifier {
	[self msbd_noteSwitch:value specifier:specifier];   // (crash guard: LineSwitch.h)
#if MSBD_HOME_SHOWN_SHIPPED
	if ([[specifier propertyForKey:@"key"] isEqual:@"homeMinimizesWindows"]) [specifier setProperty:@([value boolValue]) forKey:@"msbHomeShown"];   // (the switch shows the tap: reloaded below only if Home does otherwise)
#endif
	if ([[specifier propertyForKey:@"key"] isEqual:@"stockStatusBar"]) {   // "mac"/"stock" from the picker page; still stored under the same bool key
		BOOL on = [value isKindOfClass:[NSString class]] && [value isEqualToString:@"stock"];
		if (on == MSBStockBarStored()) return;   // the already-picked choice was tapped again
		MSBSetStockBarStored(on);
		// (the helper applies engine exclusivity for the new style before the respring: in stock mode the chosen engine loads even with windowing
		// switched off in Mac mode, and back in Mac mode that switch counts again -- sshtoggled ChosenEngine)
		if (MSBDGateWanted() && access("/var/jb/usr/libexec/sshtoggled", X_OK) == 0) notify_post("com.besiktasliseba.msb.engines.apply");
		if (!on && MSBDGuardNoteEndsOnChange()) {   // (back to Mac after the crash guard picked Stock: its note goes, as a switch change ends it; LineSwitch.h)
			CFPreferencesSetValue(CFSTR(MSBD_GUARD_ACTION_KEY), NULL, MSBD_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
			CFPreferencesSynchronize(MSBD_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
		}
		[self msb_stockChanged:on];
		return;
	}
	if ([[specifier propertyForKey:@"key"] isEqual:@(kMSBDMenuBarSizeKey)]) {   // Small / Medium / Large from the picker page: 0 / 1 / 2
		int size = [value respondsToSelector:@selector(doubleValue)] ? MSBDMenuBarSizeFrom(1, [value doubleValue]) : MSBDMenuBarSmall, before = MSBMenuBarSizeStored();
		if (size == before) return;   // the size in force tapped again
		// (the crash guard, 1.8.7.5, audit L62 of 1.8.7.2: a larger size is noted as the size's "on", so a bar that crashes SpringBoard right after the
		//  pick is set back to Small -- step 1 writes false, read as Small, common/CrashGuard.h; before, nothing was noted and the guard went to safe
		//  mode. Back to Small takes the note out; a smaller size that is not Small keeps it)
		if (size > before) MSBDNoteSwitch(@"com.besiktasliseba.macstatusbar", @kMSBDMenuBarSizeKey, @"Menu Bar Size", NO, YES);
		else if (size == MSBDMenuBarSmall) MSBDNoteSwitch(@"com.besiktasliseba.macstatusbar", @kMSBDMenuBarSizeKey, @"Menu Bar Size", YES, NO);
		[self msbd_guardNoteMaybeGone];   // (a note that ended so takes its footer and button off the page, as for a switch: LineSwitch.h)
		[super setPreferenceValue:@(size) specifier:specifier];
		[self msb_menuBarSizeChanged:size];
		return;
	}
	if ([[specifier propertyForKey:@"key"] isEqual:@kMSBDCCStyleKey]) {   // (1.8.0: Mac / iPadOS / BigSurCenter from the Style page)
		int style = [value isKindOfClass:[NSString class]] ? MSBDCCStyleFromStored((__bridge CFStringRef)value) : kMSBDCCStyleNone, before = MSBCCStyleShown();
		if (!style || style == before) return;   // (the style in force tapped again: nothing stored -- the default stays unwritten)
		// (the crash guard: Mac is the style's "on" -- a Mac that crashes SpringBoard right after the pick is set back to iPadOS's, common/CrashGuard.h)
		MSBDNoteSwitch(@"com.besiktasliseba.macstatusbar", @kMSBDCCStyleKey, @"Control Center Style", before == kMSBDCCStyleMac, style == kMSBDCCStyleMac);
		[super setPreferenceValue:value specifier:specifier];   // (stored, and SpringBoard told: its PostNotification)
		[self msb_ccStyleChanged:style from:before];
		return;
	}
	if ([[specifier propertyForKey:@"key"] isEqual:@kMSBDBannerStyleKey]) {   // (1.8.0: Mac / iPadOS / Destra from the Style page)
		int style = [value isKindOfClass:[NSString class]] ? MSBDBannerStyleFromStored((__bridge CFStringRef)value) : kMSBDBannerNone, before = MSBBannerStyleShown();
		if (!style || style == before) return;   // (the style in force tapped again: nothing stored -- the default stays unwritten)
		// (the crash guard: Mac is the style's "on" -- a Mac that crashes SpringBoard right after the pick is set back to iPadOS's, common/CrashGuard.h)
		MSBDNoteSwitch(@"com.besiktasliseba.macstatusbar", @kMSBDBannerStyleKey, @"Banner Style", before == kMSBDBannerMac, style == kMSBDBannerMac);
		[super setPreferenceValue:value specifier:specifier];   // (stored, and SpringBoard told: its PostNotification)
		[self msb_bannerStyleChanged:style from:before];
		return;
	}
	if ([[specifier propertyForKey:@"key"] isEqual:@kMSBDWindowSizeKey]) {   // (1.8.0 item 4: Small / Default / Large from the picker page -- new windows open at it)
		int size = [value isKindOfClass:[NSString class]] ? MSBDWindowSizeFromName([(NSString *)value UTF8String]) : MSBDWindowSizeDefault;
		BOOL stored = NO;
		int now = MSBWindowSizeStored(&stored);
		if (size != MSBDWindowSizeDefault) {
			if (size != now) [super setPreferenceValue:@(MSBDWindowSizeName(size)) specifier:specifier];   // (stored, and SpringBoard told: its PostNotification)
			return;
		}
		if (!stored) return;   // (Default is never written: nothing stored, nothing to take away)
		CFPreferencesSetValue(CFSTR(kMSBDWindowSizeKey), NULL, kMSBBarDomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
		CFPreferencesSynchronize(kMSBBarDomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
		notify_post("com.besiktasliseba.macstatusbar/prefsChanged");
		return;
	}
	if ([[specifier propertyForKey:@"key"] isEqual:kMSBDShowResizeHandlesKey]) {   // (1.8.9.5: Always / Front Window Only / Never on ResizeHandles.plist)
		MSBDShowHandlesMode next = MSBDShowHandlesModeFromText([value isKindOfClass:[NSString class]] ? [(NSString *)value UTF8String] : NULL);
		MSBDShowHandlesMode prev = MSBDShowHandlesModeFromText([[self readPreferenceValue:specifier] UTF8String]);
		if (next == prev) return;
		MSBDNoteSwitch(@"com.besiktasliseba.macstatusbar", kMSBDShowResizeHandlesKey, @"Show Resize Handles", prev != kMSBDShowHandlesAlways, next != kMSBDShowHandlesAlways);
		[self msbd_guardNoteMaybeGone];
		[super setPreferenceValue:@(MSBDShowHandlesModeText(next)) specifier:specifier];
		return;
	}
	if ([[specifier propertyForKey:@"key"] isEqual:@MSBD_DESKTOP_ICON_KEY]) {   // (1.7.5: the slider, while it is dragged -- SpringBoard resizes the icons live)
		double side = [value respondsToSelector:@selector(doubleValue)] ? MSBDDesktopIconSnap([value doubleValue]) : 0.0;
		if (side <= 0.0) return;
		// (the Home Screen's own step is "the same as the Home Screen", as never set: nothing stored, so the icons follow the Home Screen again)
		double home = MSBDDesktopHomeSideFromState(MSBDesktopHomeState());
		double want = home > 0.0 && MSBDDesktopIconSnap(home) == side ? 0.0 : side;
		if (gMSBDesktopIconWritten < 0) { NSNumber *n = MSBDesktopIconStored(); gMSBDesktopIconWritten = n ? MSBDDesktopIconSnap(n.doubleValue) : 0.0; }
		if (want == gMSBDesktopIconWritten) return;   // (the same step: nothing written, nothing posted)
		gMSBDesktopIconWritten = want;
		if (want > 0.0) { [super setPreferenceValue:@(want) specifier:specifier]; return; }
		CFPreferencesSetAppValue(CFSTR(MSBD_DESKTOP_ICON_KEY), NULL, kMSBBarDomain);
		CFPreferencesAppSynchronize(kMSBBarDomain);
		notify_post("com.besiktasliseba.macstatusbar.finder.pref");
		return;
	}
	if ([[specifier propertyForKey:@"key"] isEqual:@MSBD_DESKTOP_CORNER_KEY]) {   // (1.7.9: the slider, while it is dragged -- SpringBoard draws the app icons live)
		double corner = [value respondsToSelector:@selector(doubleValue)] ? MSBDDesktopCornerSnap([value doubleValue]) : -1.0;
		if (corner < 0.0) return;
		if (gMSBDesktopCornerWritten < -1.5) { NSNumber *n = MSBDesktopCornerStored(); gMSBDesktopCornerWritten = n ? MSBDDesktopCornerSnap(n.doubleValue) : -1.0; }
		if (corner == gMSBDesktopCornerWritten) return;   // (the same step: nothing written, nothing posted)
		BOOL first = gMSBDesktopCornerWritten < 0.0;
		gMSBDesktopCornerWritten = corner;
		[super setPreferenceValue:@(corner) specifier:specifier];   // (always stored once moved, the Home Screen's own step too: the user's corner from now on)
		if (first) [self msb_setCornerMatchRow:YES reload:YES];   // (Match Home Screen Icons can be used now -- that row only, never the slider being dragged)
		return;
	}
	[super setPreferenceValue:value specifier:specifier];
	if ([[specifier propertyForKey:@"key"] isEqual:@"finderEnabled"]) {   // (the Dock shows or hides its Finder icon too)
		notify_post("com.besiktasliseba.dockmagnification/prefsChanged");
		if (![self msb_desktopPage]) { [self msb_updateDesktopNamesRow:YES]; return; }
		// (305: Finder is on the Desktop page itself -- its note and Fix View to First Page come or go: the page built again once the switch has moved)
		__weak MSBRootListController *weakSelf = self;
		dispatch_async(dispatch_get_main_queue(), ^{ MSBRootListController *me = weakSelf; if (me) { me->_specifiers = nil; [me reloadSpecifiers]; } });
		return;
	}
	if ([[specifier propertyForKey:@"key"] isEqual:@"desktopIcons"]) { [self msb_updateDesktopNamesRow:YES]; return; }
	if ([[specifier propertyForKey:@"key"] isEqual:@"macSwitcher"]) { [self msb_updateGoToDesktopRow:YES]; return; }
	if ([[specifier propertyForKey:@"key"] isEqual:@"magnifyTrafficLights"]) { [self msb_updateTapEnlargeRow:YES]; return; }
	if ([[specifier propertyForKey:@"key"] isEqual:@"homeMinimizesWindows"]) { [self msb_updateHomeRows:YES]; return; }   // (Home Minimizes Windows and Adapt to Trackpad & Mouse, 1.8.9.6 H68)
#if MSBD_HOME_SHOWN_SHIPPED
	if ([[specifier propertyForKey:@"key"] isEqual:@"homeMinimizesAdapt"]) { [self msb_updateHomeRows:YES]; return; }   // (Home Minimizes Windows shows what Home does now, 1.8.9.6 H68)
#endif
	// Enable Windowing off = no window engine loads at all (MacSettings' root helper denies them all in Choicy / renames them for iCleaner Pro; on
	// again, only the chosen one comes back). Its footer says it takes effect after a respring. An engine picked while windowing is off is only
	// saved; the helper applies it when windowing is on again.
	if (!MSBDGateWanted()) return;   // (untested iPadOS / safe mode: the rows are greyed; nothing may change Choicy or the engines -- LineSwitch.h)
	BOOL helper = access("/var/jb/usr/libexec/sshtoggled", X_OK) == 0;
	if ([[specifier propertyForKey:@"key"] isEqual:@"windowingEnabled"]) {
		if (helper) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ notify_post("com.besiktasliseba.msb.engines.apply"); });
		BOOL on = [value boolValue];   // (the respring is offered like every other change that needs one)
		UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Respring to Finish" message:on ? @"Windowing turns on after a respring." : @"Windowing turns off after a respring." preferredStyle:UIAlertControllerStyleAlert];
		[alert addAction:[UIAlertAction actionWithTitle:@"Respring Now" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
			dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ MSBRespring(); });   // (after the helper's 0.4 s)
		}]];
		[alert addAction:[UIAlertAction actionWithTitle:@"Later" style:UIAlertActionStyleCancel handler:nil]];
		[self presentViewController:alert animated:YES completion:nil];
		return;
	}
	if (![[specifier propertyForKey:@"key"] isEqual:@"windowEngine"] || ![value isKindOfClass:[NSString class]]) return;
	dispatch_async(dispatch_get_main_queue(), ^{ _specifiers = nil; [self reloadSpecifiers]; });   // (rows that depend on the engine: Resize Apps to Fit Windows)
	CFPreferencesAppSynchronize(kMSBBarDomain);
	CFPropertyListRef w = CFPreferencesCopyValue(CFSTR("windowingEnabled"), kMSBBarDomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
	BOOL windowingOff = w && CFGetTypeID(w) == CFBooleanGetTypeID() && !CFBooleanGetValue(w);
	if (w) CFRelease(w);
	if (windowingOff) return;
	NSString *engine = value;
	NSDictionary *names = @{@"aerial": @"Aerial", @"milkyway": @"MilkyWay4", @"zetsu": @"Zetsu", @"stagemanager": @"Stage Manager"};
	NSString *title = nil, *message = nil; BOOL offerRespring = NO, offerICleaner = NO;
	if (MSBChoicyInstalled()) {
		if (MSBChoicyApplyEngine(engine)) {
			NSMutableOrderedSet *others = [NSMutableOrderedSet orderedSet];   // (engine names, not library names: MilkyWay3SubModule is part of MilkyWay4)
			for (NSString *l in MSBOtherEngineLibraries(engine)) [others addObject:[l hasPrefix:@"MilkyWay"] ? @"MilkyWay4" : l];
			title = @"Respring to Switch Engines";
			message = others.count ? [NSString stringWithFormat:@"Choicy now stops loading %@, so only %@ runs. The change takes effect after a respring.", [others.array componentsJoinedByString:@", "], names[engine] ?: engine]
			                       : [NSString stringWithFormat:@"Only %@ runs. The change takes effect after a respring.", names[engine] ?: engine];
			if (MSBEngineState(engine) == 1) message = [message stringByAppendingFormat:@" %@ hasn't been tested with MacStatusBar&Dock yet, so it runs on its own.", MSBEngineNameVersion(engine)];
			offerRespring = YES;
		}
	} else if (MSBiCleanerInstalled() && access("/var/jb/usr/libexec/sshtoggled", X_OK) == 0) {
		// MacSettings' root helper does iCleaner's renaming for us (it re-reads the choice from our preferences itself; see sshtoggled/main.m)
		dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ notify_post("com.besiktasliseba.msb.engines.apply"); });
		title = @"Respring to Switch Engines";
		message = [NSString stringWithFormat:@"Only %@ will load after a respring.", names[engine] ?: engine];
		if (MSBEngineState(engine) == 1) message = [message stringByAppendingFormat:@" %@ hasn't been tested with MacStatusBar&Dock yet, so it runs on its own.", MSBEngineNameVersion(engine)];
		offerRespring = YES;
	} else if (MSBiCleanerInstalled()) {
		NSMutableArray *on = [NSMutableArray array];
		for (NSString *l in MSBOtherEngineLibraries(engine)) if (MSBLibraryPresent(l, @"dylib")) [on addObject:l];
		NSMutableArray *off = [NSMutableArray array];
		for (NSString *l in MSBEngineLibraries()[engine]) if (!MSBLibraryPresent(l, @"dylib") && MSBLibraryPresent(l, @"disabled")) [off addObject:l];
		if (on.count || off.count) {
			title = @"Switch engines in iCleaner Pro";
			NSMutableString *m = [NSMutableString stringWithString:@"iCleaner Pro manages which tweaks load. In iCleaner Pro > Tweaks,"];
			if (on.count) [m appendFormat:@" switch OFF: %@.", [on componentsJoinedByString:@", "]];
			if (off.count) [m appendFormat:@"%@ switch ON: %@.", on.count ? @" Then" : @"", [off componentsJoinedByString:@", "]];
			[m appendString:@" Then respring."];
			message = m; offerICleaner = YES;
		}
	} else {
		title = @"Choicy is needed";
		message = @"Install Choicy (or iCleaner Pro) so MacStatusBar&Dock can stop the other window engines from loading. Until then every installed engine loads.";
	}
	if (!title) return;
	// (1.5.1, consent: Apple's Stage Manager setting is the user's. Picking another engine keeps it off while that engine runs -- said here, and this pick
	//  is the yes (smHoldConsent); picking Stage Manager asks before it is turned on, in SpringBoard. Only where Stage Manager exists.)
	if (MSBStageManagerAvailable()) {
		if (![engine isEqualToString:@"stagemanager"]) {
			MSBSetStageManagerConsent(CFSTR("smHoldConsent"), 1);
			message = [message stringByAppendingFormat:@" Stage Manager stays off while %@ runs, and comes back on as you had it when you turn off windowing.", names[engine] ?: engine];
		} else {   // (Stage Manager picked: what happens to Apple's setting, by the stored answer -- logic test W3; on already or a yes: nothing to say)
			int c = MSBStageManagerConsent(CFSTR("smConsentOn"));
			if (c == DMSMConsentNo && MSBStageManagerOnState() != 1)
				message = [message stringByAppendingString:@" Stage Manager is off, as you chose. To use it, tap Turn On Stage Manager or turn it on in Control Center."];
			else if (c == DMSMConsentUnasked && MSBStageManagerOnState() != 1)
				message = [message stringByAppendingString:@" MacStatusBar&Dock asks before it turns Stage Manager on."];
		}
	}
	UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
	if (offerRespring) [alert addAction:[UIAlertAction actionWithTitle:@"Respring Now" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) { MSBRespring(); }]];
	if (offerICleaner) [alert addAction:[UIAlertAction actionWithTitle:@"Open iCleaner Pro" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
		[[UIApplication sharedApplication] openURL:[NSURL URLWithString:@"icleaner://"] options:@{} completionHandler:nil];
	}]];
	[alert addAction:[UIAlertAction actionWithTitle:offerRespring ? @"Later" : @"OK" style:UIAlertActionStyleCancel handler:nil]];
	[self presentViewController:alert animated:YES completion:nil];
}
// Turn On Stage Manager (shown while it is off with Stage Manager as the engine): the user's yes. SpringBoard turns it on (Apple's introduction first, if it
// was never on), then the page shows the usual footer again.
- (void)msb_turnOnStageManager:(PSSpecifier *)spec {
	MSBSetStageManagerConsent(CFSTR("smConsentOn"), 1);
	notify_post("com.besiktasliseba.macstatusbar.smturnon");   // (a tap, even with the yes already stored: SpringBoard ends a wait for Apple's introduction -- W2)
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ _specifiers = nil; [self reloadSpecifiers]; });
}

@end

// ---- The Windows & Multitasking page (1.6.0): the Status Bar page's controller with Windows.plist ----
@interface MSBWindowsListController : MSBRootListController
@end
@implementation MSBWindowsListController {
	int _msbPointerToken;   // (SpringBoard's note that a trackpad or mouse came or went, watched only while the Windows page is visible: 1.8.9.6 H68)
}
- (NSString *)msb_plistName { return @"Windows"; }
- (BOOL)msb_windowsPage { return YES; }
- (void)msb_stopPointerWatch {
	if (_msbPointerToken) {
		notify_cancel(_msbPointerToken);
		_msbPointerToken = 0;
	}
}
- (void)dealloc {
	[self msb_stopPointerWatch];
}
- (void)viewWillAppear:(BOOL)animated {
	[super viewWillAppear:animated];
#if MSBD_HOME_SHOWN_SHIPPED
	if (!_msbPointerToken) {
		__weak MSBWindowsListController *weakSelf = self;
		if (notify_register_dispatch(MSBD_POINTER_CHANGED, &_msbPointerToken, dispatch_get_main_queue(), ^(int t) { [weakSelf msb_updateHomeRows:YES]; }) != NOTIFY_STATUS_OK)
			_msbPointerToken = 0;
	}
#endif
	[self msb_updateHomeRows:YES];   // (back on the page: what Home does now -- a switch or the pointer may have changed elsewhere)
	[self msb_prewarmMaybeChanged];   // (Prewarm Apps where the prewarm block is armed now)
	[self msb_tailspinMaybeChanged];   // (Keep Tailspin Off where the root helper found it doing something now)
	PSSpecifier *sizes = [self specifierForID:@"APP_WINDOW_SIZES"];   // (1.8.8: back from App Window Sizes, its count as stored now)
	if (sizes) [self reloadSpecifier:sizes animated:NO];
}
- (void)viewDidDisappear:(BOOL)animated {
	[super viewDidDisappear:animated];
	[self msb_stopPointerWatch];
}
// App Window Sizes' value (Windows.plist's get): how many apps have a size of their own, "2 Apps", "1 App"; none: nothing (MSBAppSizesController.m).
- (id)msb_appWindowSizesValue:(PSSpecifier *)spec { return MSBAppSizesRowValue(); }
@end

// ---- Settings > Desktop > Displays (1.8.7 commit 12; plans/design-1.8.7-displays.md section 6): the last group of the Desktop page lists every
// remembered display (the registry SpringBoard writes, common/DisplayRowStore.h); a connected one opens its page (MSBDisplayListController), the same
// rows as the Display Settings window (common/DisplayRows.h) written through the same writer; one not connected is greyed, "Not Connected", with Forget
// This Display. With no display connected the group is greyed and says so; iPadOS 15: the rows are greyed with the mirror footer (the display mirrors
// on every engine there). Settings has no screens: what it knows of a display is what SpringBoard wrote. The page follows the displays domain live.
// The page's conditions, as SpringBoard reads them for its window (statusbar/DisplaySettings.h DMDispCtxFor).
static MSBDDispCtx MSBDispCtxFor(NSDictionary *all, NSDictionary *info) {
	MSBDOwnPages own = MSBDOwnPagesNow();
	MSBDDispCtx c;
	c.osMajor = (int)[NSProcessInfo processInfo].operatingSystemVersion.majorVersion;
	c.extended = c.osMajor >= 16 && [info[@"desktop"] isKindOfClass:[NSNumber class]] && [info[@"desktop"] boolValue];
	c.ourBar = own.barLine && !own.stockBar;
	c.ourDock = MSBDDispStoreOurDock(own.dockLine);   // (its line on and its own switch on: as SpringBoard's window reads it, DisplayRowStore.h)
	c.smEngine = own.stageManagerEngine;
	c.finder = own.finder;
	c.scales = (int)MSBDDispStoreScaleChoices(all, info, NULL).count;   // (More Space, commit 13: a choice only where iPadOS lists 2+)
	c.release = MSBD_DISP_RELEASE;
	return c;
}
// The Displays group's rows, in place of the plist's placeholder row (DISPLAY_SETTINGS, which the Settings search indexes with the group's title).
#if MSBD_EXT15
// The display the iPadOS 15 desktop was last built for, as SpringBoard wrote it (id, its size in pixels, the desktop's width in points); nil: none yet.
static NSDictionary *MSBExt15Pref(CFStringRef key) {
	CFPreferencesAppSynchronize(CFSTR("com.besiktasliseba.macstatusbar"));
	id v = CFBridgingRelease(CFPreferencesCopyAppValue(key, CFSTR("com.besiktasliseba.macstatusbar")));
	return [v isKindOfClass:[NSDictionary class]] ? v : nil;
}
#endif
static NSArray<PSSpecifier *> *MSBDisplaysGroup(PSListController *target, PSSpecifier *group) {
	NSDictionary *all = MSBDDispStoreAll();
	NSArray *connected = MSBDDispStoreConnected(all), *remembered = MSBDDispStoreRemembered(all);
	BOOL layerOn = MSBDDispStoreLayerOn(all), os15 = [NSProcessInfo processInfo].operatingSystemVersion.majorVersion < 16;
	NSMutableArray *rows = [NSMutableArray array];
	// (the displays domain's two switches first: Display Settings, and More Space where it means something -- the crash guard's targets, switched back on here)
	PSSpecifier *master = [PSSpecifier preferenceSpecifierNamed:@MSBD_DISP_TEXT_SWITCH target:target set:@selector(msb_setDisplaySwitch:specifier:) get:@selector(msb_displaySwitch:) detail:Nil cell:PSSwitchCell edit:Nil];
	[master setProperty:@MSBD_DISP_MASTER_KEY forKey:@"msbdSwitch"];
	[rows addObject:master];
	if (MSBDDispStoreScaleSwitchShown(all)) {
		PSSpecifier *scale = [PSSpecifier preferenceSpecifierNamed:@MSBD_DISP_TEXT_SCALE_SWITCH target:target set:@selector(msb_setDisplaySwitch:specifier:) get:@selector(msb_displaySwitch:) detail:Nil cell:PSSwitchCell edit:Nil];
		[scale setProperty:@MSBD_DISP_SCALE_SWITCH_KEY forKey:@"msbdSwitch"];
		[scale setProperty:@"DISPLAY_MORE_SPACE" forKey:@"id"];
		[scale setProperty:@(layerOn) forKey:@"enabled"];
		[rows addObject:scale];
	}
	for (NSString *d in remembered) {
		NSDictionary *info = MSBDDispStoreInfo(all, d);
		BOOL on = [connected containsObject:d];
		PSSpecifier *row = [PSSpecifier preferenceSpecifierNamed:MSBDDispStoreName(info) target:target set:NULL get:@selector(msb_displayStatus:)
		                                                  detail:on ? NSClassFromString(@"MSBDisplayListController") : Nil cell:on ? PSLinkListCell : PSTitleValueCell edit:Nil];
		[row setProperty:d forKey:@"msbdDisplay"];
		[row setProperty:[@"DISPLAY_" stringByAppendingString:d] forKey:@"id"];
		[row setProperty:@(on && layerOn && !os15) forKey:@"enabled"];
		[rows addObject:row];
		if (!on) {
			PSSpecifier *forget = [PSSpecifier preferenceSpecifierNamed:@MSBD_DISP_TEXT_FORGET target:target set:NULL get:NULL detail:Nil cell:PSButtonCell edit:Nil];
			forget.buttonAction = @selector(msb_forgetDisplay:);
			[forget setProperty:d forKey:@"msbdDisplay"];
			[forget setProperty:[@"FORGET_" stringByAppendingString:d] forKey:@"id"];
			[rows addObject:forget];
		}
	}
	[master setProperty:@"DISPLAY_SETTINGS" forKey:@"id"];   // (the search's result lands on the group's first row: the switch, there with no display remembered too)
	NSMutableString *footer = [NSMutableString stringWithString:@MSBD_DISP_TEXT_GROUP];
	if (!layerOn) [footer setString:@MSBD_DISP_TEXT_OFF];
	else if (os15) [footer appendFormat:@" %s", MSBD_DISP_TEXT_MIRROR];
	else if (!connected.count) [footer appendFormat:@" %s", MSBD_DISP_TEXT_NONE];
	const char *soon = MSBDDispSoonText((int)[NSProcessInfo processInfo].operatingSystemVersion.majorVersion);   // (1.8.8: iPadOS 15 only, its own paragraph, the switch on or off)
	if (soon) [footer appendFormat:@"\n\n%s", soon];
	[group setProperty:footer forKey:@"footerText"];
#if MSBD_EXT15
	// iPadOS 15 only: Extend to External Display, the experimental second desktop on a TV or monitor (statusbar/Ext15Desktop.m).
	// Its rows open the Displays group and its words take the place of the footer above. Off by default.
	// It needs the Aerial window engine (Ext15Desktop.m XExt15Allowed). SpringBoard says which engine is active in a notify word
	// (com.besiktasliseba.ext15.engine: 1 = Aerial, 2 = another engine or windowing off, 0 = not said yet); with 2 both switches are shown
	// disabled and the footer's first line says why. SpringBoard itself never runs the desktop then, whatever the stored value is.
	if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion == 15) {
		BOOL needsAerial = NO;
		{ int tok = 0; uint64_t st = 0;
		  if (notify_register_check(MSBD_EXT15_ENGINE_WORD, &tok) == NOTIFY_STATUS_OK) { if (notify_get_state(tok, &st) == NOTIFY_STATUS_OK) needsAerial = MSBDExt15SwitchDisabled(st); notify_cancel(tok); } }
		// (these first. Below them only what iPadOS 15 has use for: Display Settings and the displays it remembers have none here, every one of their
		//  rows is greyed, so they show only while Display Settings is off, where the crash guard's step is switched back on)
		if (layerOn) [rows removeAllObjects];
		NSUInteger at = 0;
		NSArray *spec = @[ @[@"Extend to External Display (Experimental)", @"extendDisplay15", @NO, layerOn ? @"DISPLAY_SETTINGS" : @"EXTEND_DISPLAY_15"],   // (the search's result lands on the group's first row)
		                   @[@"Full-Screen Apps Fill the Display", @"extendFullScreen15", @YES, @"EXTEND_FULLSCREEN_15"] ];
		for (NSArray *e in spec) {
			PSSpecifier *sw = [PSSpecifier preferenceSpecifierNamed:e[0] target:target set:@selector(setPreferenceValue:specifier:) get:@selector(readPreferenceValue:) detail:Nil cell:PSSwitchCell edit:Nil];
			[sw setProperty:@"com.besiktasliseba.macstatusbar" forKey:@"defaults"];
			[sw setProperty:e[1] forKey:@"key"];
			[sw setProperty:e[2] forKey:@"default"];
			[sw setProperty:@"com.besiktasliseba.macstatusbar/prefsChanged" forKey:@"PostNotification"];
			[sw setProperty:e[3] forKey:@"id"];
			if (needsAerial) [sw setProperty:@NO forKey:@"enabled"];
			[rows insertObject:sw atIndex:at++];
		}
		// (Text and Window Size: how much room the desktop has on the display it was last shown on, only the sizes that display has the pixels for)
		NSDictionary *display = MSBExt15Pref(CFSTR(MSBD_TV_DISPLAY_KEY));
		double w = [display[@"w"] respondsToSelector:@selector(doubleValue)] ? [display[@"w"] doubleValue] : 0, h = [display[@"h"] respondsToSelector:@selector(doubleValue)] ? [display[@"h"] doubleValue] : 0;
		NSMutableArray *values = [NSMutableArray array], *titles = [NSMutableArray array];
		for (int i = 0; i < MSBD_TV_SIZE_COUNT; i++) { char t[64]; if (MSBDTVSizeTitle(i, w, h, t, sizeof(t))) { [values addObject:@(MSBDTVSizeAt(i))]; [titles addObject:@(t)]; } }
		if (values.count > 1 && [display[@"id"] isKindOfClass:[NSString class]]) {
			PSSpecifier *s = [PSSpecifier preferenceSpecifierNamed:@"Text and Window Size" target:target set:@selector(msb_setTVSize:specifier:) get:@selector(msb_tvSize:) detail:[PSListItemsController class] cell:PSLinkListCell edit:Nil];
			[s setProperty:@"EXTEND_SIZE_15" forKey:@"id"];
			SEL sv = NSSelectorFromString(@"setValues:titles:shortTitles:");
			if ([s respondsToSelector:sv]) ((void (*)(id, SEL, id, id, id))objc_msgSend)(s, sv, values, titles, titles);
			[s setProperty:values forKey:@"validValues"]; [s setProperty:titles forKey:@"validTitles"];
			if (needsAerial) [s setProperty:@NO forKey:@"enabled"];
			[rows insertObject:s atIndex:at++];
		}
		// (Arrangement, iPadOS 16's word for it: iPadOS 15 has no such setting of its own)
		{ NSMutableArray *sides = [NSMutableArray array], *names = [NSMutableArray array];
		  for (int i = 0; i < 4; i++) { int side = (const int[]){ MSBDCrossAbove, MSBDCrossBelow, MSBDCrossLeft, MSBDCrossRight }[i]; [sides addObject:@(side)]; [names addObject:@(MSBDCrossSideTitle(side))]; }
		  PSSpecifier *s = [PSSpecifier preferenceSpecifierNamed:@"Arrangement" target:target set:@selector(setPreferenceValue:specifier:) get:@selector(readPreferenceValue:) detail:[PSListItemsController class] cell:PSLinkListCell edit:Nil];
		  [s setProperty:@"com.besiktasliseba.macstatusbar" forKey:@"defaults"]; [s setProperty:@MSBD_TV_SIDE_KEY forKey:@"key"]; [s setProperty:@(MSBDCrossAbove) forKey:@"default"];
		  [s setProperty:@"com.besiktasliseba.macstatusbar/prefsChanged" forKey:@"PostNotification"]; [s setProperty:@"EXTEND_ARRANGEMENT_15" forKey:@"id"];
		  SEL sv = NSSelectorFromString(@"setValues:titles:shortTitles:");
		  if ([s respondsToSelector:sv]) ((void (*)(id, SEL, id, id, id))objc_msgSend)(s, sv, sides, names, names);
		  [s setProperty:sides forKey:@"validValues"]; [s setProperty:names forKey:@"validTitles"];
		  if (needsAerial) [s setProperty:@NO forKey:@"enabled"];
		  [rows insertObject:s atIndex:at++]; }
		NSMutableString *words = [NSMutableString string];
		if (!layerOn) [words appendFormat:@"%s\n\n", MSBD_DISP_TEXT_OFF];
		if (needsAerial) [words appendString:@"Extend to External Display needs the Aerial window engine.\n\n"];
		[words appendString:@"With Extend to External Display, a TV or monitor is a second screen with a Mac desktop of its own: menu bar, Dock and app windows. You need a mouse or trackpad, and a hardware keyboard to type there. This is experimental.\n\nArrangement is where the display stands, seen from the iPad. Move the pointer over that edge of the iPad to get to the display, and back the same way. If the pointer doesn't go over at that edge, hold it against the iPad's top edge for a moment: the display is above the iPad then, whichever you choose.\n\nFull-Screen Apps Fill the Display is for apps that can't be windows, such as games. "];
		if (values.count > 1) [words appendString:@"Text and Window Size sets how much fits on the display. "];
		[words appendString:@"The display's resolution is in the menu bar's Display menu. When you unplug the display, its windows open on the iPad."];
		[group setProperty:words forKey:@"footerText"];
	}
#endif
	return rows;
}

@interface MSBDisplayListController : PSListController
@end
@implementation MSBDisplayListController {
	int _tokens[3];
	NSString *_display;
}
- (void)viewDidLoad {
	[super viewDidLoad];
	const char *names[3] = { MSBD_DISP_NOTIFY, "com.besiktasliseba.macstatusbar/prefsChanged", "com.besiktasliseba.dockmagnification/prefsChanged" };
	__weak MSBDisplayListController *weakSelf = self;
	for (int i = 0; i < 3; i++) notify_register_dispatch(names[i], &_tokens[i], dispatch_get_main_queue(), ^(int t) { [weakSelf msb_follow]; });
}
- (void)dealloc { for (int i = 0; i < 3; i++) if (_tokens[i]) notify_cancel(_tokens[i]); }
// (live: a change from the window, the iPad's own settings or a display gone shows at once; a display gone leaves the page)
- (void)msb_follow {
	UINavigationController *nav = self.navigationController;
	// (1.9.3: on iPadOS 18 the stack's entry is the hosting controller around the page, never the page itself, so the page stayed: MSBSettingsStack.h)
	if (nav && ![MSBDDispStoreConnected(MSBDDispStoreAll()) containsObject:_display ?: @""] && nav.topViewController == MSBSSEntryOf(self, nav)) { [nav popViewControllerAnimated:YES]; return; }
	_specifiers = nil; [self reloadSpecifiers];
}
- (NSArray *)specifiers {
	if (_specifiers) return _specifiers;
	_display = [[self.specifier propertyForKey:@"msbdDisplay"] copy];
	NSDictionary *all = MSBDDispStoreAll(), *info = MSBDDispStoreInfo(all, _display);
	BOOL layerOn = MSBDDispStoreLayerOn(all), connected = [MSBDDispStoreConnected(all) containsObject:_display ?: @""];
	MSBDDispCtx ctx = MSBDispCtxFor(all, info);
	self.title = MSBDDispStoreName(info);
	NSMutableArray *specs = [NSMutableArray array];
	PSSpecifier *top = [PSSpecifier groupSpecifierWithID:@"DISPLAY_TOP"];
	NSString *mode = MSBDDispStoreMode(info);
	top.name = mode ? [NSString stringWithFormat:@"%@, %@", MSBDDispStoreName(info), mode] : MSBDDispStoreName(info);   // (the header: the display's name and mode)
	NSString *topText = @(MSBDDispTopText(layerOn, connected, ctx.extended));
	if (ctx.extended && MSBDDispStoreOverscanTip(info)) topText = [topText stringByAppendingFormat:@" %s", MSBD_DISP_TEXT_OVERSCAN];   // (iPadOS does not shrink the picture: commit 13)
	[top setProperty:topText forKey:@"footerText"];
	[specs addObject:top];
	BOOL anyOwn = MSBDDispStoreHasOwn(all, _display);   // (its rows' changes, shown or not, never More Space's records: as the window)
	for (int i = 0; i < MSBD_DISP_ROW_COUNT; i++) {
		const MSBDDispRow *r = MSBDDispRowAt(i);
		if (!MSBDDispRowShown(r, &ctx)) continue;
		BOOL enabled = MSBDDispRowEnabled(r, &ctx, connected, layerOn);
		if (enabled && r->dependsOn) { const MSBDDispRow *dep = MSBDDispRowFor(r->part, r->dependsOn); if (dep && ![MSBDDispRowShownValue(all, _display, dep, NULL) boolValue]) enabled = NO; }
		if (r->kind == kMSBDRowScale) {   // (More Space, commit 13: Apple's own scales; SpringBoard sets the one asked for by a request key)
			NSArray<NSArray *> *choices = MSBDDispStoreScaleChoices(all, info, NULL);
			PSSpecifier *g = [PSSpecifier groupSpecifierWithID:@"RESOLUTION_GROUP"];
			if (r->footer) [g setProperty:@(r->footer) forKey:@"footerText"];
			[specs addObject:g];
			PSSpecifier *s = [PSSpecifier preferenceSpecifierNamed:@(r->title) target:self set:@selector(msb_set:specifier:) get:@selector(msb_get:) detail:[PSListItemsController class] cell:PSLinkListCell edit:Nil];
			[s setProperty:@(r->rowId) forKey:@"id"]; [s setProperty:@(r->rowId) forKey:@"msbdRow"]; [s setProperty:@(enabled) forKey:@"enabled"];
			NSMutableArray *values = [NSMutableArray array], *titles = [NSMutableArray array];
			for (NSArray *c in choices) { [values addObject:c[0]]; [titles addObject:c[1]]; }
			SEL sv = NSSelectorFromString(@"setValues:titles:shortTitles:");
			if ([s respondsToSelector:sv]) ((void (*)(id, SEL, id, id, id))objc_msgSend)(s, sv, values, titles, titles);
			[s setProperty:values forKey:@"validValues"]; [s setProperty:titles forKey:@"validTitles"];
			[specs addObject:s];
			continue;
		}
		int from = 0;
		id v = MSBDDispRowShownValue(all, _display, r, &from);
		BOOL changed = from == kMSBDDispFromOverride;
		int def = 0; BOOL hasDef = MSBDDispDisplayDefault(r->part, r->key, &def);
		NSString *back = hasDef ? (def ? @MSBD_DISP_TEXT_DEFAULT_ON : @MSBD_DISP_TEXT_DEFAULT_OFF) : [@"iPad: " stringByAppendingString:MSBDDispRowValueText(r, MSBDDispRowIPadValue(r))];
		PSSpecifier *g = [PSSpecifier groupSpecifierWithID:[NSString stringWithFormat:@"%s_GROUP", r->rowId]];
		if (r->kind == kMSBDRowSlider) g.name = @(r->title);   // (a slider cell has no title of its own: its group's header names it, as the Dock page's Size; a group's header is its name -- "label" is only the plist's key for it)
		NSMutableArray *notes = [NSMutableArray array];
		if (r->footer) [notes addObject:@(r->footer)];
		if (changed) [notes addObject:[NSString stringWithFormat:@"Changed for this display. %@.", back]];
		if (notes.count) [g setProperty:[notes componentsJoinedByString:@" "] forKey:@"footerText"];
		[specs addObject:g];
		PSCellType cell = r->kind == kMSBDRowSwitch ? PSSwitchCell : r->kind == kMSBDRowSlider ? PSSliderCell : PSLinkListCell;
		PSSpecifier *s = [PSSpecifier preferenceSpecifierNamed:@(r->title) target:self set:@selector(msb_set:specifier:) get:@selector(msb_get:)
		                                                detail:(r->kind == kMSBDRowChoice ? [PSListItemsController class] : Nil) cell:cell edit:Nil];
		[s setProperty:@(r->rowId) forKey:@"id"];
		[s setProperty:@(r->rowId) forKey:@"msbdRow"];
		[s setProperty:@(enabled) forKey:@"enabled"];
		if (r->kind == kMSBDRowSlider) { [s setProperty:@(r->lo) forKey:@"min"]; [s setProperty:@(r->hi) forKey:@"max"]; [s setProperty:@YES forKey:@"showValue"]; }
		if (r->kind == kMSBDRowChoice) {
			NSMutableArray *titles = [NSMutableArray array], *values = [NSMutableArray array];
			for (int k = 0; k < r->choices; k++) { [titles addObject:@(r->choiceTitles[k])]; [values addObject:r->choiceValues[0] ? (id)@(r->choiceValues[k]) : (id)@(k)]; }
			SEL sv = NSSelectorFromString(@"setValues:titles:shortTitles:");   // (Preferences' own, as the Window Engine row uses it)
			if ([s respondsToSelector:sv]) ((void (*)(id, SEL, id, id, id))objc_msgSend)(s, sv, values, titles, titles);
			[s setProperty:values forKey:@"validValues"]; [s setProperty:titles forKey:@"validTitles"];
		}
		(void)v;
		[specs addObject:s];
		if (changed) {
			PSSpecifier *reset = [PSSpecifier preferenceSpecifierNamed:[NSString stringWithFormat:@"%s (%@)", MSBD_DISP_TEXT_RESET, back] target:self set:NULL get:NULL detail:Nil cell:PSButtonCell edit:Nil];
			reset.buttonAction = @selector(msb_reset:);
			[reset setProperty:@(r->rowId) forKey:@"msbdRow"];
			[reset setProperty:[NSString stringWithFormat:@"%s_RESET", r->rowId] forKey:@"id"];
			[reset setProperty:@(enabled || (connected && layerOn)) forKey:@"enabled"];
			[specs addObject:reset];
		}
	}
	[specs addObject:[PSSpecifier groupSpecifierWithID:@"USE_IPAD_GROUP"]];
	PSSpecifier *use = [PSSpecifier preferenceSpecifierNamed:@MSBD_DISP_TEXT_USE_IPAD target:self set:NULL get:NULL detail:Nil cell:PSButtonCell edit:Nil];
	use.buttonAction = @selector(msb_useIPad:);
	[use setProperty:@"USE_IPAD" forKey:@"id"];
	[use setProperty:@(anyOwn && layerOn) forKey:@"enabled"];
	[specs addObject:use];
	_specifiers = specs;
	return _specifiers;
}
- (id)msb_get:(PSSpecifier *)spec {
	const MSBDDispRow *r = MSBDDispRowById([[spec propertyForKey:@"msbdRow"] UTF8String]);
	if (r && r->kind == kMSBDRowScale) { NSDictionary *all = MSBDDispStoreAll(); int now = 0; MSBDDispStoreScaleChoices(all, MSBDDispStoreInfo(all, _display), &now); return @(now); }
	return r ? MSBDDispRowShownValue(MSBDDispStoreAll(), _display, r, NULL) : nil;
}
// A change for this display: the override through the one writer (common/DisplayRowStore.h), the switch's old state for the crash guard.
- (void)msb_set:(id)value specifier:(PSSpecifier *)spec {
	const MSBDDispRow *r = MSBDDispRowById([[spec propertyForKey:@"msbdRow"] UTF8String]);
	if (!r || !_display) return;
	if (r->kind == kMSBDRowScale) {   // (Settings has no display service: SpringBoard sets it, then asks keep or revert on the iPad's screen)
		if ([value isKindOfClass:[NSNumber class]]) MSBDDispStoreWrite(_display, "disp", MSBD_DISP_SCALE_REQUEST_KEY, value, NO, nil);
		return;
	}
	id stored = r->kind == kMSBDRowSlider ? @(MSBDDispSliderValue(r, [value doubleValue])) : MSBDDispRowForm(r, value);
	if (r->kind == kMSBDRowSwitch) stored = [value boolValue] ? (__bridge id)kCFBooleanTrue : (__bridge id)kCFBooleanFalse;
	if (!stored) return;
	BOOL was = r->kind == kMSBDRowSwitch && [MSBDDispRowShownValue(MSBDDispStoreAll(), _display, r, NULL) boolValue];
	MSBDDispStoreWrite(_display, r->part, r->key, stored, was, @(r->title));
	if (r->kind != kMSBDRowSlider) { _specifiers = nil; [self reloadSpecifiers]; }   // (the dot's footer and the reset row; a slider follows at its note)
}
- (void)msb_reset:(PSSpecifier *)spec {
	const MSBDDispRow *r = MSBDDispRowById([[spec propertyForKey:@"msbdRow"] UTF8String]);
	if (!r || !_display) return;
	BOOL was = r->kind == kMSBDRowSwitch && [MSBDDispRowShownValue(MSBDDispStoreAll(), _display, r, NULL) boolValue];
	MSBDDispStoreWrite(_display, r->part, r->key, nil, was, @(r->title));
	_specifiers = nil; [self reloadSpecifiers];
}
- (void)msb_useIPad:(PSSpecifier *)spec {
	UIAlertController *a = [UIAlertController alertControllerWithTitle:@MSBD_DISP_TEXT_USE_IPAD message:@MSBD_DISP_TEXT_USE_IPAD_ASK preferredStyle:UIAlertControllerStyleAlert];
	[a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
	[a addAction:[UIAlertAction actionWithTitle:@MSBD_DISP_TEXT_USE_IPAD style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x) {
		MSBDDispStoreUseIPad(self->_display);
		self->_specifiers = nil; [self reloadSpecifiers];
	}]];
	[self presentViewController:a animated:YES completion:nil];
}
@end

// ---- The Desktop page (1.7.5 item 1): the Status Bar page's controller with Desktop.plist -- Show Desktop Icons and Hide Desktop Icon Names
// (moved here from the Status Bar page's Finder group, same keys), Icon Size (item 4) ----
@interface MSBDesktopListController : MSBRootListController
@end
@implementation MSBDesktopListController {
	int _msbDispToken;       // (1.8.7: the displays domain's note, while the page lives)
	int _msbViewMenuToken;   // (1.8.9.4: the desktop View menu's note, while the page lives)
}
- (NSString *)msb_plistName { return @"Desktop"; }
- (BOOL)msb_desktopPage { return YES; }
// (1.8.7) the Displays group: the plist's placeholder row (DISPLAY_SETTINGS) becomes one row per remembered display (MSBDisplaysGroup), each time the
// list is built; it follows the displays domain (a display connecting or going, a name read, a change from the window)
- (NSArray *)specifiers {
	BOOL fresh = _specifiers == nil;
	NSArray *specs = [super specifiers];
	if (!fresh) return specs;
	NSMutableArray *m = [specs mutableCopy];
	PSSpecifier *group = nil; NSUInteger at = NSNotFound;
	for (NSUInteger i = 0; i < m.count; i++) {
		PSSpecifier *x = m[i];
		if ([x.identifier isEqualToString:@"DISPLAYS_GROUP"]) group = x;
		else if (group && [x.identifier isEqualToString:@"DISPLAY_SETTINGS"]) at = i;
	}
	if (group && at != NSNotFound) {
		[m removeObjectAtIndex:at];
		NSArray *rows = MSBDisplaysGroup(self, group);
		[m insertObjects:rows atIndexes:[NSIndexSet indexSetWithIndexesInRange:NSMakeRange(at, rows.count)]];
	}
	_specifiers = m;
	return _specifiers;
}
- (void)viewDidLoad {
	[super viewDidLoad];
	__weak MSBDesktopListController *weakSelf = self;
	notify_register_dispatch(MSBD_DISP_NOTIFY, &_msbDispToken, dispatch_get_main_queue(), ^(int t) { MSBDesktopListController *me = weakSelf; if (me) { me->_specifiers = nil; [me reloadSpecifiers]; } });
	notify_register_dispatch(MSBD_DESKTOP_VIEWMENU_NOTIFY, &_msbViewMenuToken, dispatch_get_main_queue(), ^(int t) { MSBDesktopListController *me = weakSelf; if (me) { gMSBDesktopIconWritten = -1; me->_specifiers = nil; [me reloadSpecifiers]; } });
}
- (void)dealloc { if (_msbDispToken) notify_cancel(_msbDispToken); if (_msbViewMenuToken) notify_cancel(_msbViewMenuToken); }
// The displays domain's switches (Display Settings, More Space): written through the store, the crash guard's RecentlyOn line for one turned on, as every
// switch of Settings (LineSwitch.h MSBDNoteSwitch).
- (id)msb_displaySwitch:(PSSpecifier *)spec { return @(MSBDDispStoreSwitchOn(MSBDDispStoreAll(), [[spec propertyForKey:@"msbdSwitch"] UTF8String])); }
- (void)msb_setDisplaySwitch:(id)value specifier:(PSSpecifier *)spec {
	NSString *key = [spec propertyForKey:@"msbdSwitch"];
	BOOL was = MSBDDispStoreSwitchOn(MSBDDispStoreAll(), key.UTF8String), on = [value boolValue];
	if (!MSBDDispStoreSetSwitch(key.UTF8String, on)) return;
	MSBDNoteSwitch(@MSBD_DISP_DOMAIN, key, spec.name, was, on);
}
#if MSBD_EXT15
// (iPadOS 15: Text and Window Size, kept for the display it was chosen for -- common/TVDesktopScale.h)
- (id)msb_tvSize:(PSSpecifier *)spec {
	NSDictionary *d = MSBExt15Pref(CFSTR(MSBD_TV_DISPLAY_KEY));
	id chosen = d[@"id"] ? MSBExt15Pref(CFSTR(MSBD_TV_SIZES_KEY))[d[@"id"]] : nil;
	return @((int)MSBDTVPoints([d[@"w"] doubleValue], [chosen isKindOfClass:[NSNumber class]] ? [chosen intValue] : 0));
}
- (void)msb_setTVSize:(id)value specifier:(PSSpecifier *)spec {
	NSDictionary *d = MSBExt15Pref(CFSTR(MSBD_TV_DISPLAY_KEY));
	if (!d[@"id"] || ![value isKindOfClass:[NSNumber class]]) return;
	NSMutableDictionary *all = [NSMutableDictionary dictionaryWithDictionary:MSBExt15Pref(CFSTR(MSBD_TV_SIZES_KEY)) ?: @{}];
	all[d[@"id"]] = value;
	CFPreferencesSetAppValue(CFSTR(MSBD_TV_SIZES_KEY), (__bridge CFDictionaryRef)all, CFSTR("com.besiktasliseba.macstatusbar"));
	CFPreferencesAppSynchronize(CFSTR("com.besiktasliseba.macstatusbar"));
	notify_post("com.besiktasliseba.macstatusbar/prefsChanged");
}
#endif
- (id)msb_displayStatus:(PSSpecifier *)spec {   // (a remembered display's row: Connected or Not Connected)
	return [MSBDDispStoreConnected(MSBDDispStoreAll()) containsObject:[spec propertyForKey:@"msbdDisplay"] ?: @""] ? @"Connected" : @MSBD_DISP_TEXT_NOT_CONNECTED;
}
- (void)msb_forgetDisplay:(PSSpecifier *)spec {   // (Forget This Display: asked first; its settings go, a display connected is never forgotten)
	NSString *d = [spec propertyForKey:@"msbdDisplay"];
	NSString *name = MSBDDispStoreName(MSBDDispStoreInfo(MSBDDispStoreAll(), d));
	UIAlertController *a = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"Forget %@?", name] message:@MSBD_DISP_TEXT_FORGET_ASK preferredStyle:UIAlertControllerStyleAlert];
	[a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
	[a addAction:[UIAlertAction actionWithTitle:@MSBD_DISP_TEXT_FORGET style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x) {
		MSBDDispStoreForget(d);
		self->_specifiers = nil; [self reloadSpecifiers];
	}]];
	[self presentViewController:a animated:YES completion:nil];
}
// Back on the page: Finder, MacStatusBar or the gate changed elsewhere -- the note comes or goes (built again); otherwise the greyed rows follow
// Finder and Show Desktop Icons, and the slider shows the size in force (the Home Screen's may have been measured since).
- (void)viewWillAppear:(BOOL)animated {
	[super viewWillAppear:animated];
	gMSBDesktopIconWritten = -1;   // (the slider's last step read from the store again: it may have changed elsewhere)
	gMSBDesktopCornerWritten = -2;   // (the same for App Icon Corner Radius, 1.7.9)
	PSSpecifier *shown = [self specifierForID:@"MSB_DESKTOP_NOTE"], *wanted = [[self msb_desktopPageNotes:@[]] firstObject];
	NSString *a = [shown propertyForKey:@"footerText"], *b = [wanted propertyForKey:@"footerText"];
	if ((a || b) && ![a isEqual:b]) { _specifiers = nil; [self reloadSpecifiers]; return; }
	// (305: Fix View to First Page comes or goes with the stock status bar and Finder, which may have changed on another page)
	BOOL fixShown = [self specifierForID:@"DESKTOP_LOCK_FIRST_PAGE"] != nil, fixWanted = MSBDFixViewRowShown(MSBStockBarStored(), MSBFinderStored()) && MSBDLineEnabled(@"MacStatusBar");
	if (fixShown != fixWanted) { _specifiers = nil; [self reloadSpecifiers]; return; }
	[self msb_updateDesktopNamesRow:YES];
	PSSpecifier *size = [self specifierForID:@"DESKTOP_ICON_SIZE"];
	if (size) [self reloadSpecifier:size animated:NO];
	PSSpecifier *corner = [self specifierForID:@"DESKTOP_APP_CORNER"];   // (never set: where the Home Screen's shape is now -- a theme may have changed it)
	if (corner) [self reloadSpecifier:corner animated:NO];
	PSSpecifier *lockPage = [self specifierForID:@"DESKTOP_LOCK_FIRST_PAGE"];
	if (lockPage) [self reloadSpecifier:lockPage animated:NO];
}
@end

// ---- The Activities page (1.8.4 item 1): the Status Bar page's controller with LiveActivities.plist -- what Live Activities in Menu Bar shows: Now
// Playing, Timers, Calls and Apps, each on unless switched off (SpringBoard: StatusBar.x DMLoadPrefs, statusbar/LiveActivities.h) ----
@interface MSBLiveActivitiesListController : MSBRootListController
@end
@implementation MSBLiveActivitiesListController
- (NSString *)msb_plistName { return @"LiveActivities"; }
- (BOOL)msb_liveActivitiesPage { return YES; }
@end

// ---- The Resize Handles page (1.8.9.5): Settings > Windows & Multitasking > Resize Handles (ResizeHandles.plist) ----
@interface MSBResizeHandlesListController : MSBRootListController
@end
@implementation MSBResizeHandlesListController
- (NSString *)msb_plistName { return @"ResizeHandles"; }
- (BOOL)msb_resizeHandlesPage { return YES; }
- (BOOL)msb_rootPage { return NO; }
@end
