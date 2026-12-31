// LineSwitch.h -- the on/off switch at the top of the Status Bar and Dock pages (MacStatusBar&Dock, 2026-09-25).
//
// The package shows two lines in Choicy / iCleaner Pro: MacStatusBar (everything except the Dock) and MacDock (the Dock). Each page's switch turns
// its line off or on exactly the way the user would in those apps, so they always agree:
//  - Choicy: the line's name in Choicy's global "denied tweaks" list (and, if SpringBoard has its own Choicy configuration in force, in that list
//    too). Written here, as mobile, the same way Choicy's own Settings page writes it, then Choicy is told to reload. Every change is recorded in
//    MacStatusBar-LineChanges.plist, so removing the package can take exactly our entries out again.
//  - iCleaner Pro only: iCleaner renames <line>.dylib to <line>.disabled in TweakInject, which needs root. The wanted state is put into the
//    request folder (Asked.h) and the root helper (sshtoggled) is asked to rename; it takes the wish from there itself and only ever renames our own two loaders.
// The switch shows the real state (read from Choicy / TweakInject every time), so a change made in Choicy or iCleaner itself shows here too.
// Switching MacStatusBar off: the root helper notices at once and gives the window engines their own settings back; one respring finishes it.
#import <UIKit/UIKit.h>
#import <notify.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import <dlfcn.h>
#import <unistd.h>
#import "VersionGate.h"
// (common/Texts.h: a translation, only in the parts Settings loads; everywhere else the text itself)
#ifndef TX
#define TX(english) (english)
#endif
#ifndef TXC
#define TXC(english, context) (english)
#endif
#ifndef TXENGLISH
#define TXENGLISH(row, name) (name)
#endif
#import "CrashGuard.h"
#import "CrashExplain.h"
#include "Asked.h"
#include "ChoicyLets.h"   // (Choicy's list for every process, and the programs that overwrite it)
#include "EnginesApply.h"   // (the root helper's word that it has given the engines back, or lets them load again)

#define MSBD_TWEAKDIR @"/var/jb/usr/lib/TweakInject"
#define MSBD_CHOICY @"/var/jb/var/mobile/Library/Preferences/com.opa334.choicyprefs.plist"
#define MSBD_LINERECORD @"/var/jb/var/mobile/Library/Preferences/MacStatusBar-LineChanges.plist"
#define MSBD_DOMAIN CFSTR("com.besiktasliseba.macstatusbaranddock")

static BOOL MSBDFileExists(NSString *p) { return [[NSFileManager defaultManager] fileExistsAtPath:p]; }
static BOOL MSBDChoicyInstalled(void) {
	return MSBDFileExists([MSBD_TWEAKDIR stringByAppendingPathComponent:@"ChoicySB.dylib"]) || MSBDFileExists([MSBD_TWEAKDIR stringByAppendingPathComponent:@"Choicy.dylib"]);
}
static NSInteger MSBDChoicyMode(NSDictionary *sb) {   // 1 allow list, 2 deny list, 0 unknown (missing = 1)
	id m = sb[@"allowDenyMode"];
	if (!m) return 1;
	if (![m isKindOfClass:[NSNumber class]]) return 0;
	NSInteger v = [m integerValue];
	return (v == 1 || v == 2) ? v : 0;
}
static BOOL MSBDLineEnabled(NSString *line) {
	NSString *dylib = [MSBD_TWEAKDIR stringByAppendingPathComponent:[line stringByAppendingString:@".dylib"]];
	NSString *disabled = [MSBD_TWEAKDIR stringByAppendingPathComponent:[line stringByAppendingString:@".disabled"]];
	if (!MSBDFileExists(dylib) && MSBDFileExists(disabled)) return NO;   // iCleaner Pro
	if (!MSBDChoicyInstalled()) return YES;
	NSDictionary *c = [NSDictionary dictionaryWithContentsOfFile:MSBD_CHOICY];
	if ([c[@"globalDeniedTweaks"] isKindOfClass:[NSArray class]] && [c[@"globalDeniedTweaks"] containsObject:line] && MSBDChoicyGlobalCounts(c, kMSBDChoicySpringBoard)) return NO;
	NSDictionary *sb = [c[@"appSettings"] isKindOfClass:[NSDictionary class]] ? c[@"appSettings"][@"com.apple.springboard"] : nil;
	if ([sb isKindOfClass:[NSDictionary class]] && [sb[@"customTweakConfigurationEnabled"] boolValue] && ![sb[@"tweakInjectionDisabled"] boolValue]) {
		NSInteger mode = MSBDChoicyMode(sb);
		NSArray *list = mode == 2 ? sb[@"deniedTweaks"] : (mode == 1 ? sb[@"allowedTweaks"] : nil);
		BOOL listed = [list isKindOfClass:[NSArray class]] && [list containsObject:line];
		if (mode == 2 && listed) return NO;
		if (mode == 1 && !listed) return NO;
	}
	return YES;
}
static void MSBDRecord(NSMutableDictionary *record, NSString *listKey, NSString *entry, BOOL added) {
	NSMutableDictionary *l = [record[listKey] isKindOfClass:[NSDictionary class]] ? [record[listKey] mutableCopy] : [NSMutableDictionary new];
	NSString *before = l[entry];
	if ((added && [before isEqual:@"removed"]) || (!added && [before isEqual:@"added"])) [l removeObjectForKey:entry];   // back to the user's own state
	else l[entry] = added ? @"added" : @"removed";
	if (l.count) record[listKey] = l; else [record removeObjectForKey:listKey];
}
// Choicy: returns YES if its configuration changed
static BOOL MSBDChoicySetLine(NSString *line, BOOL on) {
	NSMutableDictionary *prefs = [[NSDictionary dictionaryWithContentsOfFile:MSBD_CHOICY] mutableCopy];
	// (a Choicy file that is there but cannot be read -- damaged, half written, not a dictionary -- is left alone: writing a new one would replace the
	//  user's whole Choicy setup with this one line, 1.3.3 audit L-17; only a missing file starts empty, as the root helper does)
	if (!prefs) { if (access(MSBD_CHOICY.fileSystemRepresentation, F_OK) == 0) return NO; prefs = [NSMutableDictionary new]; }
	NSMutableDictionary *record = [[NSDictionary dictionaryWithContentsOfFile:MSBD_LINERECORD] mutableCopy] ?: [NSMutableDictionary new];
	BOOL changed = NO;
	NSMutableArray *global = [prefs[@"globalDeniedTweaks"] isKindOfClass:[NSArray class]] ? [prefs[@"globalDeniedTweaks"] mutableCopy] : [NSMutableArray new];
	if (!on && ![global containsObject:line]) { [global addObject:line]; MSBDRecord(record, @"globalDeniedTweaks", line, YES); changed = YES; }
	if (on && [global containsObject:line]) { while ([global containsObject:line]) [global removeObject:line]; MSBDRecord(record, @"globalDeniedTweaks", line, NO); changed = YES; }
	prefs[@"globalDeniedTweaks"] = global;
	if (on || !MSBDChoicyGlobalCounts(prefs, kMSBDChoicySpringBoard)) {   // SpringBoard's own Choicy configuration, when in force, must not keep it off either -- nor on, where it overwrites the list for every process
		NSMutableDictionary *apps = [prefs[@"appSettings"] isKindOfClass:[NSDictionary class]] ? [prefs[@"appSettings"] mutableCopy] : nil;
		NSMutableDictionary *sb = [apps[@"com.apple.springboard"] isKindOfClass:[NSDictionary class]] ? [apps[@"com.apple.springboard"] mutableCopy] : nil;
		NSInteger mode = MSBDChoicyMode(sb);
		if ([sb[@"customTweakConfigurationEnabled"] boolValue] && mode) {
			NSString *key = mode == 2 ? @"deniedTweaks" : @"allowedTweaks";
			NSMutableArray *list = [sb[key] isKindOfClass:[NSArray class]] ? [sb[key] mutableCopy] : [NSMutableArray new];
			NSString *rk = [@"app.com.apple.springboard." stringByAppendingString:key];
			if (!on && mode == 2 && ![list containsObject:line]) { [list addObject:line]; MSBDRecord(record, rk, line, YES); changed = YES; }
			if (!on && mode == 1 && [list containsObject:line]) { while ([list containsObject:line]) [list removeObject:line]; MSBDRecord(record, rk, line, NO); changed = YES; }
			if (on && mode == 2 && [list containsObject:line]) { while ([list containsObject:line]) [list removeObject:line]; MSBDRecord(record, rk, line, NO); changed = YES; }
			if (on && mode == 1 && ![list containsObject:line]) { [list addObject:line]; MSBDRecord(record, rk, line, YES); changed = YES; }
			sb[key] = list; apps[@"com.apple.springboard"] = sb; prefs[@"appSettings"] = apps;
		}
	}
	if (!changed) return NO;
	if (!prefs[@"preferenceVersion"]) prefs[@"preferenceVersion"] = @1;
	[record writeToFile:MSBD_LINERECORD atomically:YES];
	[prefs writeToFile:MSBD_CHOICY atomically:YES];
	CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(), CFSTR("com.opa334.choicyprefs/ReloadPrefs"), NULL, NULL, YES);
	return YES;
}
static void MSBDRespringNow(void) {
	dlopen("/System/Library/PrivateFrameworks/FrontBoardServices.framework/FrontBoardServices", RTLD_NOW);
	dlopen("/System/Library/PrivateFrameworks/SpringBoardServices.framework/SpringBoardServices", RTLD_NOW);
	Class actionClass = objc_getClass("SBSRelaunchAction"), serviceClass = objc_getClass("FBSSystemService");
	id action = actionClass ? ((id (*)(id, SEL, id, NSUInteger, id))objc_msgSend)(actionClass, NSSelectorFromString(@"actionWithReason:options:targetURL:"), @"RestartRenderServer", 4, nil) : nil;
	id service = serviceClass ? ((id (*)(id, SEL))objc_msgSend)(serviceClass, NSSelectorFromString(@"sharedService")) : nil;
	if (action && service) ((void (*)(id, SEL, id, id))objc_msgSend)(service, NSSelectorFromString(@"sendActions:withResult:"), [NSSet setWithObject:action], nil);
}
// Every respring from our Settings pages. (The VPN check, VPNRespring.h, is SpringBoard's: its restart gate holds this request while a respring could
// hang, and asks there.)
static void MSBDRespring(void) { MSBDRespringNow(); }
// A line as its switch names it, for the alerts below: the Dock's switch is "Mac-Style Dock" (as "Mac-Style Banners"). "MacDock" is the line's
// name (its library, as Choicy and iCleaner Pro list it) and another tweak's name too: never in a text the user reads (1.8.3.1).
static inline NSString *MSBDLineTitle(NSString *line) { return [line isEqualToString:@"MacDock"] ? TX(@"Mac-Style Dock") : line; }
// iCleaner Pro's way: the root helper is asked (common/Asked.h). One that still waits there (a package run) and is fresh goes along, so that both switches
// count. With its time: the helper carries out a fresh request also when nobody heard the note, while our own update has it unloaded (sshtoggled LinesAtStart).
static BOOL MSBDAskLine(NSString *line, BOOL on) {
	double now = (double)time(NULL);
	NSDictionary *before = MSBDAskedWaiting(kMSBDAskLines) ? CFBridgingRelease(MSBDAskedReadAt(kMSBDAskedDir "/" kMSBDAskLines, getuid())) : nil;
	NSMutableDictionary *q = [NSMutableDictionary dictionary];
	if (MSBDAskedFresh((__bridge CFDictionaryRef)before, now, kMSBDAskLinesMaxAge))
		for (NSString *l in @[@"MacStatusBar", @"MacDock"]) { int w = MSBDAskedLine((__bridge CFDictionaryRef)before, (__bridge CFStringRef)l); if (w >= 0) q[l] = (__bridge id)(w ? kCFBooleanTrue : kCFBooleanFalse); }
	q[line] = (__bridge id)(on ? kCFBooleanTrue : kCFBooleanFalse); q[@"at"] = @(now);
	if (!MSBDAskedPut(kMSBDAskLines, (__bridge CFDictionaryRef)q)) return NO;
	notify_post("com.besiktasliseba.lines.apply");
	return YES;
}
// The switch changed: apply it, then offer the respring that makes it real.
static void MSBDSetLine(NSString *line, BOOL on, UIViewController *presenter, void (^refresh)(void)) {
	NSString *title = nil, *message = nil;
	BOOL respring = NO;
	uint64_t asked = [line isEqualToString:@"MacStatusBar"] && MSBDFileExists(@"/var/jb/usr/libexec/sshtoggled") ? MSBDEnginesNow() : 0;
	if (MSBDChoicyInstalled()) {
		MSBDChoicySetLine(line, on);
		respring = MSBDLineEnabled(line) == on;
		if (!respring) { title = TX(@"Could Not Change"); message = [NSString stringWithFormat:TX(@"Choicy still keeps %@ %@. Check Choicy's settings for SpringBoard."), MSBDLineTitle(line), on ? TXC(@"off", @"keeps") : TXC(@"on", @"keeps")]; }
	} else if (MSBDFileExists(@"/var/jb/usr/libexec/sshtoggled")) {
		respring = MSBDAskLine(line, on);
		if (!respring) { title = TX(@"Could Not Change"); message = TX([@MSBDAskedNotPut substringFromIndex:7]); }   // (without its "error: ")
	} else { title = TX(@"Choicy or iCleaner Pro Needed"); message = TX(@"Switch it in Choicy or iCleaner Pro."); }
	if (respring) {
		title = TX(@"Respring to Finish");
		message = on ? [NSString stringWithFormat:TX(@"%@ turns on after a respring."), MSBDLineTitle(line)] : [NSString stringWithFormat:TX(@"%@ turns off after a respring."), MSBDLineTitle(line)];
		// Both lines off: no part of ours loads in Settings any more, so both pages (and this switch) are gone after the respring (Loader.c)
		NSString *other = [line isEqualToString:@"MacDock"] ? @"MacStatusBar" : @"MacDock";
		if (!on && !MSBDLineEnabled(other))
			message = [message stringByAppendingFormat:TX(@" With %@ off too, both pages leave Settings. To turn them back on, use %@."), MSBDLineTitle(other), MSBDChoicyInstalled() ? @"Choicy" : @"iCleaner Pro"];
	}
	UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
	if (respring) [alert addAction:[UIAlertAction actionWithTitle:TX(@"Respring Now") style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
		// (iCleaner Pro: the helper renames within a moment; wait for it, at most 3 s, before the respring -- off the main thread, so Settings
		// stays responsive meanwhile)
		dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
			for (int i = 0; i < 30 && MSBDLineEnabled(line) != on; i++) [NSThread sleepForTimeInterval:0.1];
			[NSThread sleepForTimeInterval:0.4];   // (the helper gives the engines back as soon as it sees the switch-off)
			// (... and is waited for, 3 s at most: with Choicy the line above is true at once, and on a slow iPad the respring came with half of it given back, 694)
			for (int i = 0; asked && i < 30 && !MSBDEnginesDoneSince(asked); i++) [NSThread sleepForTimeInterval:0.1];
			dispatch_async(dispatch_get_main_queue(), ^{ MSBDRespring(); });
		});
	}]];
	[alert addAction:[UIAlertAction actionWithTitle:respring ? TX(@"Later") : TX(@"OK") style:UIAlertActionStyleCancel handler:^(UIAlertAction *a) { if (refresh) refresh(); }]];
	[presenter presentViewController:alert animated:YES completion:nil];
}

// "Enable Anyway" (only shown on an untested iPadOS version, see VersionGate.h): saved, then the respring that makes it real is offered.
#define MSBD_UNTESTED_CHANGED "com.besiktasliseba.macstatusbaranddock.untestedChanged"
static inline BOOL MSBDLineRuns(NSString *line) { return MSBDLineEnabled(line) && MSBDGateWanted(); }   // (the Settings rows' On / Off)
// Turned on again: the other window engines, BigSurCenter and Destra may load since the start without us (the root helper let them go). It keeps them out again before
// the respring, or that start ran with all of them at once and asked for another one (SG-2). Waited for as the other Respring Now buttons do, 4 s at most.
static uint64_t MSBDAskEnginesForStart(void) {
	if (!MSBDFileExists(@"/var/jb/usr/libexec/sshtoggled")) return 0;
	uint64_t asked = MSBDEnginesNow();
	notify_post(MSBD_ENGINES_APPLY);
	return asked;
}
static void MSBDRespringOnceApplied(uint64_t asked) {
	dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
		for (int i = 0; asked && i < 40 && !MSBDEnginesDoneSince(asked); i++) [NSThread sleepForTimeInterval:0.1];
		dispatch_async(dispatch_get_main_queue(), ^{ MSBDRespring(); });
	});
}
static void MSBDSetUntested(BOOL on, UIViewController *presenter, void (^refresh)(void)) {
	CFPreferencesSetValue(CFSTR(MSBD_GATE_KEY), on ? kCFBooleanTrue : kCFBooleanFalse, MSBD_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
	CFPreferencesSetValue(CFSTR(MSBD_GUARD_ACTION_KEY), NULL, MSBD_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);   // (the crash guard's note goes)
	CFPreferencesSynchronize(MSBD_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
	notify_post(MSBD_UNTESTED_CHANGED);
	uint64_t asked = on ? MSBDAskEnginesForStart() : 0;
	UIAlertController *alert = [UIAlertController alertControllerWithTitle:TX(@"Respring to Finish") message:on ? TX(@"MacStatusBar&Dock turns on after a respring.") : TX(@"MacStatusBar&Dock turns off after a respring.") preferredStyle:UIAlertControllerStyleAlert];
	[alert addAction:[UIAlertAction actionWithTitle:TX(@"Respring Now") style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) { MSBDRespringOnceApplied(asked); }]];
	[alert addAction:[UIAlertAction actionWithTitle:TX(@"Later") style:UIAlertActionStyleCancel handler:^(UIAlertAction *a) { if (refresh) refresh(); }]];
	[presenter presentViewController:alert animated:YES completion:nil];
}

static NSString *MSBDNoteAsShown(NSString *note);
// "Turn Back On" (15/16, after the crash guard switched its safe mode on): saved, then the respring that makes it real is offered.
static void MSBDLeaveSafeMode(UIViewController *presenter, void (^refresh)(void)) {
	NSString *message = MSBDGuardBackMessage(MSBDSafeMode(), MSBDCrashRecord(), MSBDExplainAction());   // (not safe mode: step 1b's parts; the switches stay as they are, said so)
	CFPreferencesSetValue(CFSTR(MSBD_SAFE_KEY), NULL, MSBD_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
	CFPreferencesSetValue(CFSTR(MSBD_GUARD_ACTION_KEY), NULL, MSBD_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
	CFPreferencesSynchronize(MSBD_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
	notify_post(MSBD_UNTESTED_CHANGED);
	uint64_t asked = MSBDAskEnginesForStart();
	UIAlertController *alert = [UIAlertController alertControllerWithTitle:TX(@"Respring to Finish") message:MSBDNoteAsShown(message) preferredStyle:UIAlertControllerStyleAlert];
	[alert addAction:[UIAlertAction actionWithTitle:TX(@"Respring Now") style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) { MSBDRespringOnceApplied(asked); }]];
	[alert addAction:[UIAlertAction actionWithTitle:TX(@"Later") style:UIAlertActionStyleCancel handler:^(UIAlertAction *a) { if (refresh) refresh(); }]];
	[presenter presentViewController:alert animated:YES completion:nil];
}
static int MSBDGuardAction(void) { return MSBDExplainAction(); }   // (what the crash guard did: CrashGuard.h, 0 = nothing)
// The crash guard's sentences are English in every language (CrashExplain.h), but the switches and buttons they name stand on this page in the language
// of Settings: each name as the user sees it here (Tap “重新开启” to try again, or “报告问题”.), so that it can be found. A sentence that has a line of its
// own is shown by it. In English: the note as it is.
static NSString *MSBDNoteAsShown(NSString *note) {
#if MSBD_TEXTS
	if (!note.length || !MSBDTextsOn()) return note;
	NSString *whole = TX(note);
	if (whole != note) return whole;
	NSDictionary<NSString *, NSString *> *names = @{ @"Turn Back On": TX(@"Turn Back On"), @"Enable Anyway": TX(@"Enable Anyway"), @"Status Bar Style": TX(@"Status Bar Style"), @"Menu Bar Size": TX(@"Menu Bar Size"),
	                                                 @"Report a Problem": [TX(@"Report a Problem…") stringByReplacingOccurrencesOfString:@"…" withString:@""] };
	NSString *(^shownNames)(NSString *) = ^NSString *(NSString *said) {
		for (NSString *name in names) if (![names[name] isEqualToString:name]) said = [said stringByReplacingOccurrencesOfString:name withString:[NSString stringWithFormat:@"“%@”", names[name]]];
		return [said stringByReplacingOccurrencesOfString:@"set back to Small" withString:[NSString stringWithFormat:@"set back to “%@”", TX(@"Small")]];
	};
	NSMutableArray<NSString *> *p = [[note componentsSeparatedByString:@"“"] mutableCopy];   // (a switch's title stands between “ and ”: that one is looked up, the names above only outside)
	p[0] = shownNames(p[0]);
	for (NSUInteger i = 1; i < p.count; i++) {
		NSRange end = [p[i] rangeOfString:@"”"];
		if (end.location == NSNotFound) continue;
		NSString *title = [p[i] substringToIndex:end.location], *shown = TX(title);
		NSRange page = [title rangeOfString:@": "];   // ("Optimize Performance: Show Memory Monitor in Menu Bar": the record's name of a switch on a page of its own: page and switch each have their line)
		if (shown == title && page.location != NSNotFound) shown = [NSString stringWithFormat:@"%@: %@", TX([title substringToIndex:page.location]), TX([title substringFromIndex:NSMaxRange(page)])];
		p[i] = [shown stringByAppendingString:shownNames([p[i] substringFromIndex:end.location])];
	}
	note = [p componentsJoinedByString:@"“"];
#endif
	return note;
}
// The untested-version footer: what the crash guard did and why (CrashExplain.h, from its record), until "Enable Anyway" is changed again.
static NSString *MSBDUntestedFooter(void) {
	return MSBDNoteAsShown(MSBDGuardExplanation(MSBDGuardAction(), YES, NO)) ?: TX(@"Not tested on this iPadOS version. Enable at your own risk.");
}
// 15/16: the crash guard's footer (nil = nothing to say). Step 1's note goes once a switch on the pages is changed; the safe mode's with "Turn Back On".
static NSString *MSBDSafeModeFooter(void) {
	int action = MSBDGuardAction();
	if (MSBDSafeMode()) return MSBDNoteAsShown(MSBDGuardExplanation(action == 3 ? 3 : 2, NO, NO));
	if (action == 1 || action == 4) return MSBDNoteAsShown(MSBDGuardExplanation(action, NO, NO));   // (4: step 1b, only what crashed went off, CrashStep.h)
	return nil;
}
// Does a change on the pages end the crash guard's note? Step 1's on 15/16, step 1b's on any version (it names the switch, not Enable Anyway); never
// in safe mode, and never while a part is no longer loaded (its record names it, CrashExplain.h: that note has "Turn Back On", and ending it would
// load the part again at the next start unannounced -- for step 1's note too since 1.8.7.5, audit L104 of 1.8.7.2). The switches' rule here and
// the Mac / Stock picker's (MSBRootListController.m).
static BOOL MSBDGuardNoteEndsOnChange(void) {
	int guardAction = MSBDGuardAction();
	if (MSBDSafeMode() || !((MSBDVersionTested() && guardAction == 1) || guardAction == 4)) return NO;
	return !MSBDGuardPartsOffFor(guardAction);
}
// The crash guard's note of a feature switch turned on on this page: the time, its domain, key and row title (what the guard's explanation names).
// Turned off, it is taken out; entries older than 10 min go (the guard only looks 2 min back). On 15/16 a change also ends the guard's "features
// turned off" note (step 1).
static void MSBDNoteSwitch(NSString *domain, NSString *key, NSString *title, BOOL was, BOOL on) {
	if (on == was || ![domain isKindOfClass:[NSString class]] || ![key isKindOfClass:[NSString class]] || ![domain hasPrefix:@"com.besiktasliseba."] || !key.length) return;
	if (MSBDGuardNoteEndsOnChange()) {   // (step 1b's note goes the same way, unless a part is no longer loaded: that one has "Turn Back On")
		CFPreferencesSetValue(CFSTR(MSBD_GUARD_ACTION_KEY), NULL, MSBD_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
		CFPreferencesSynchronize(MSBD_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
	}
	if ([key rangeOfCharacterFromSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]].location != NSNotFound) return;
	NSString *cleanTitle = [[([title isKindOfClass:[NSString class]] ? title : @"") componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]] componentsJoinedByString:@" "];
	if (cleanTitle.length > 80) cleanTitle = [cleanTitle substringToIndex:80];
	MSBDRecentSwitchNoteWrite(MSBD_GUARD_RECENT, (long)time(NULL), domain.UTF8String, key.UTF8String, cleanTitle.UTF8String, on ? 1 : 0, (int)getpid());
}

// Opens the Report a Problem link (test builds: logged, and with /tmp/msb-report-dryrun not opened).
static void MSBDOpenReport(NSURL *url) {
#if DEBUG
	if (access("/tmp/macsettings-debug", F_OK) == 0) {   // (the exact address, for checking what the issue is filled with)
		FILE *f = fopen("/tmp/macsettings.log", "a"); if (f) { fprintf(f, "[report] %s\n", url.absoluteString.UTF8String); fclose(f); }
		if (access("/tmp/msb-report-dryrun", F_OK) == 0) return;
	}
#endif
	if (url) [[UIApplication sharedApplication] openURL:url options:@{} completionHandler:nil];
}

// For the page's list controller (Root.plist: get msbd_lineEnabled:, set msbd_setLine:specifier:, and the line's name in "lineName").
#define MSBD_LINE_SWITCH_METHODS \
- (id)msbd_lineEnabled:(PSSpecifier *)specifier { return @(MSBDLineRuns([specifier propertyForKey:@"lineName"])); }   /* (what really runs: Off on an untested iPadOS or in safe mode) */ \
- (void)msbd_setLine:(id)value specifier:(PSSpecifier *)specifier { \
	__weak typeof(self) weakSelf = self; \
	if (!MSBDGateWanted()) { [self reloadSpecifier:specifier animated:NO]; return; }   /* (greyed then: Enable Anyway / Turn Back On come first) */ \
	MSBDSetLine([specifier propertyForKey:@"lineName"], [value boolValue], self, ^{ [weakSelf reloadSpecifier:specifier animated:NO]; [weakSelf msbd_lineMaybeChanged]; }); \
	[self msbd_lineMaybeChanged]; \
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [weakSelf msbd_lineMaybeChanged]; });   /* (iCleaner Pro: the helper renames a moment later) */ \
} \
/* The line switched off: only the switch stays (the rows below it would look live but do nothing), its footer says why, as Apple hides rows */ \
/* that depend on an off switch. (Call on the loaded specifiers, before they are returned.) */ \
- (NSMutableArray *)msbd_hideRowsWhenLineOff:(NSArray *)specs offFooter:(NSString *)footer { \
	NSUInteger at = NSNotFound; \
	for (NSUInteger i = 0; i < specs.count; i++) if ([((PSSpecifier *)specs[i]).identifier isEqualToString:@"MSBD_LINE"]) { at = i; break; } \
	NSMutableArray *out = [specs mutableCopy]; \
	if (at != NSNotFound && !MSBDLineEnabled([(PSSpecifier *)specs[at] propertyForKey:@"lineName"])) { \
		for (NSInteger i = (NSInteger)at - 1; i >= 0; i--) { PSSpecifier *g = specs[i]; if (g.cellType == PSGroupCell) { [g setProperty:footer forKey:@"footerText"]; break; } } \
		out = [[specs subarrayWithRange:NSMakeRange(0, at + 1)] mutableCopy]; \
	} \
	/* Untested iPadOS without Enable Anyway, or the crash guard's safe mode: nothing below runs, so every row is greyed (not live, and nothing */ \
	/* rewrites Choicy); only Enable Anyway / Turn Back On and Report a Problem stay live. */ \
	if (!MSBDGateWanted()) { \
		NSArray *live = @[@"MSBD_UNTESTED", @"MSBD_SAFE_ON", @"MSBD_GUARD_REPORT", @"REPORT_PROBLEM"]; \
		for (PSSpecifier *sp in out) if (sp.cellType != PSGroupCell && ![live containsObject:sp.identifier ?: @""]) [sp setProperty:@NO forKey:@"enabled"]; \
	} \
	return out; \
} \
- (void)msbd_lineMaybeChanged { \
	PSSpecifier *line = [self specifierForID:@"MSBD_LINE"]; \
	if (!line) return; \
	BOOL on = MSBDLineEnabled([line propertyForKey:@"lineName"]); \
	BOOL shown = NO;   /* (rows after the switch; the "last crash came from X" note, MSBD_OTHER_CRASH, does not count, nor rows kept while the line is off: */ \
	                   /*  msbdKeptWhenLineOff, the Dock page's App Menus on 17/18, 305) */ \
	NSArray *all = [self specifiers]; \
	NSUInteger at = [all indexOfObjectIdenticalTo:line]; \
	for (NSUInteger i = at == NSNotFound ? all.count : at + 1; i < all.count; i++) \
		if (![((PSSpecifier *)all[i]).identifier isEqualToString:@"MSBD_OTHER_CRASH"] && ![[(PSSpecifier *)all[i] propertyForKey:@"msbdKeptWhenLineOff"] boolValue]) { shown = YES; break; } \
	if (on != shown) { _specifiers = nil; [self reloadSpecifiers]; } \
} \
- (NSArray *)msbd_untestedSpecifiers { \
	if (MSBDVersionTested()) { \
		NSString *footer = MSBDSafeModeFooter(); \
		if (!footer) return @[]; \
		PSSpecifier *group = [PSSpecifier groupSpecifierWithID:@"MSBD_SAFE_GROUP"]; \
		[group setProperty:footer forKey:@"footerText"]; \
		PSSpecifier *button = [PSSpecifier preferenceSpecifierNamed:TX(@"Turn Back On") target:self set:NULL get:NULL detail:Nil cell:PSButtonCell edit:Nil]; \
		button.identifier = @"MSBD_SAFE_ON"; \
		button.buttonAction = @selector(msbd_leaveSafeMode:); \
		if (!MSBDSafeMode()) return MSBDGuardPartsOffFor(MSBDGuardAction()) ? @[group, button, [self msbd_reportButton]] : @[group, [self msbd_reportButton]];   /* (a part is no longer loaded: step 1b's note, or step 1's after it) */ \
		return @[group, button, [self msbd_reportButton]]; \
	} \
	PSSpecifier *group = [PSSpecifier groupSpecifierWithID:@"MSBD_UNTESTED_GROUP"]; \
	[group setProperty:MSBDUntestedFooter() forKey:@"footerText"]; \
	PSSpecifier *sw = [PSSpecifier preferenceSpecifierNamed:TX(@"Enable Anyway") target:self set:@selector(msbd_setUntested:specifier:) get:@selector(msbd_untested:) detail:Nil cell:PSSwitchCell edit:Nil]; \
	sw.identifier = @"MSBD_UNTESTED"; \
	return MSBDGuardAction() ? @[group, sw, [self msbd_reportButton]] : @[group, sw]; \
} \
/* The crash guard's footer asks for Report a Problem: the button is right there, on both pages (CrashExplain.h builds the text). */ \
- (PSSpecifier *)msbd_reportButton { \
	PSSpecifier *b = [PSSpecifier preferenceSpecifierNamed:TX(@"Report a Problem…") target:self set:NULL get:NULL detail:Nil cell:PSButtonCell edit:Nil]; \
	b.identifier = @"MSBD_GUARD_REPORT"; \
	b.buttonAction = @selector(msbd_reportProblem:); \
	return b; \
} \
- (void)msbd_reportProblem:(PSSpecifier *)specifier { \
	SEL own = NSSelectorFromString(@"msb_reportProblem:");   /* (the Status Bar page knows the engine that really runs) */ \
	if ([self respondsToSelector:own]) { ((void (*)(id, SEL, id))objc_msgSend)(self, own, specifier); return; } \
	CFPropertyListRef e = CFPreferencesCopyValue(CFSTR("windowEngine"), CFSTR("com.besiktasliseba.macstatusbar"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost); \
	NSString *engine = e && CFGetTypeID(e) == CFStringGetTypeID() ? [(__bridge NSString *)e copy] : nil; \
	if (e) CFRelease(e); \
	MSBDOpenReport(MSBDReportProblemURL(engine)); \
} \
- (id)msbd_untested:(PSSpecifier *)specifier { return @(MSBDUntestedOptIn() != 0); } \
- (void)msbd_setUntested:(id)value specifier:(PSSpecifier *)specifier { \
	__weak typeof(self) weakSelf = self; \
	MSBDSetUntested([value boolValue], self, ^{ [weakSelf reloadSpecifier:specifier animated:NO]; }); \
	[self msbd_reloadUntestedFooter]; \
} \
- (void)msbd_leaveSafeMode:(PSSpecifier *)specifier { \
	__weak typeof(self) weakSelf = self; \
	MSBDLeaveSafeMode(self, ^{ typeof(self) me = weakSelf; if (me) { me->_specifiers = nil; [me reloadSpecifiers]; } }); \
} \
- (void)msbd_reloadUntestedFooter { \
	PSSpecifier *group = [self specifierForID:@"MSBD_UNTESTED_GROUP"]; \
	if (!group) return; \
	[group setProperty:MSBDUntestedFooter() forKey:@"footerText"]; \
	[self reloadSpecifier:group animated:NO]; \
	if (!MSBDGuardAction() && [self specifierForID:@"MSBD_GUARD_REPORT"]) [self removeSpecifierID:@"MSBD_GUARD_REPORT" animated:YES];   /* (the guard's note is gone) */ \
} \
/* (call first in -setPreferenceValue:specifier:) */ \
- (void)msbd_noteSwitch:(id)value specifier:(PSSpecifier *)specifier { \
	if (specifier.cellType != PSSwitchCell) return; \
	NSString *noteTitle = [specifier propertyForKey:@"msbGuardTitle"] ?: TXENGLISH(specifier, specifier.name);   /* (a row whose title alone says little, "Safari": the plist names it fully) */ \
	MSBDNoteSwitch([specifier propertyForKey:@"defaults"], [specifier propertyForKey:@"key"], [[specifier propertyForKey:@"msbInvert"] boolValue] ? nil : noteTitle, [[self readPreferenceValue:specifier] boolValue], [value boolValue]); \
	[self msbd_guardNoteMaybeGone]; \
} \
/* After MSBDNoteSwitch (a switch cell's above, or a row noted as one: Menu Bar Size, MSBRootListController.m -- 1.8.7.5, review of audit L62): */ \
/* a crash guard note the change ended takes its footer and Report a Problem off the page at once. */ \
- (void)msbd_guardNoteMaybeGone { \
	__weak typeof(self) weakSelf = self;   /* (the guard's note just went: its footer and button go too) */ \
	if (MSBDVersionTested() && [self specifierForID:@"MSBD_SAFE_GROUP"] && !MSBDSafeModeFooter()) \
		dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf removeSpecifierID:@"MSBD_GUARD_REPORT" animated:YES]; [weakSelf removeSpecifierID:@"MSBD_SAFE_GROUP" animated:YES]; }); \
	else if (!MSBDVersionTested() && !MSBDGuardAction() && [self specifierForID:@"MSBD_GUARD_REPORT"]) \
		dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf msbd_reloadUntestedFooter]; }); \
} \
- (void)viewWillAppear:(BOOL)animated { \
	[super viewWillAppear:animated]; \
	PSSpecifier *line = [self specifierForID:@"MSBD_LINE"]; \
	if (line) [self reloadSpecifier:line animated:NO]; \
	[self msbd_lineMaybeChanged]; \
	PSSpecifier *untested = [self specifierForID:@"MSBD_UNTESTED"]; \
	if (untested) { [self reloadSpecifier:untested animated:NO]; [self msbd_reloadUntestedFooter]; } \
}
