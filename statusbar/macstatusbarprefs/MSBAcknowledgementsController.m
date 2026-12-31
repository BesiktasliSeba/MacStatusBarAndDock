// MSBAcknowledgementsController.m -- Settings > Status Bar > Acknowledgements (1.8.5): the work of others this tweak is built on, each with its
// license. Today: KeyPilot by wanghuangjie (MIT), the base of Custom Shortcuts (common/CustomShortcutsRule.h); its license text as the package
// carries it (third_party/KeyPilot/LICENSE, installed at /usr/lib/MacStatusBarAndDock/third_party/KeyPilot/LICENSE). MacMemoryMonitor by
// ryan-helou (MIT, an inspiration only). 1.8.9.6: Jikan by waruhachi (GNU GPLv3), whose estimator
// common/ChargeEstimate.h is derived from (its notice there), and Poyrik, who contributed the time until full (pull request #25). 1.9.2:
// yyyywaiwai's fork of PreferenceLoader (GNU LGPLv3), whose ideas our rows in iPadOS 18's Settings sidebar use (common/SidebarRows18.h).
// 1.9.0 (Web Apps, only while MSBD_WEBAPPS_SHIPPED): Reynard by Minh Ton (GNU GPLv3): the web app template the package carries
// (webapps/applayer, staged as WebApps/Template.app) is built from the fork MacStatusBarAndDock-WebApps (GPLv3; its source is public, linked
// here), the Gecko engine comes from Reynard's own releases; and Mozilla's cookie-banner-rules-list (MPL 2.0), whose reject rules
// webapps/cookies/optout-rules.json carries.
#import <Preferences/PSListController.h>
#import <Preferences/PSSpecifier.h>
#import "MSBAcknowledgementsController.h"
#include "../../common/WebAppsRule.h"   // (1.9.0: MSBD_WEBAPPS_SHIPPED -- the Reynard and cookie rules credits)

// The license as installed (the package's copy), or nil when it can't be read.
static NSString *MSBAckLicense(NSString *name) {
	for (NSString *root in @[@"/var/jb", @""]) {
		NSString *p = [NSString stringWithFormat:@"%@/usr/lib/MacStatusBarAndDock/third_party/%@/LICENSE", root, name];
		NSString *t = [NSString stringWithContentsOfFile:p encoding:NSUTF8StringEncoding error:nil];
		if (!t.length) continue;
		// (the file wraps at 80 columns; a footer wraps by itself: each paragraph's lines joined, the paragraphs kept)
		NSMutableArray *paras = [NSMutableArray array];
		for (NSString *p in [[t stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] componentsSeparatedByString:@"\n\n"]) {
			NSArray *lines = [p componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]];
			NSString *one = [[lines componentsJoinedByString:@" "] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
			if (one.length) [paras addObject:one];
		}
		return [paras componentsJoinedByString:@"\n\n"];
	}
	return nil;
}

@implementation MSBAcknowledgementsController
- (NSArray *)specifiers {
	if (!_specifiers) {
		NSMutableArray *s = [NSMutableArray array];
		PSSpecifier *kp = [PSSpecifier groupSpecifierWithID:@"ACK_KEYPILOT"];
		[kp setProperty:@"KeyPilot" forKey:@"label"];
		[kp setName:@"KeyPilot"];
		NSString *lic = MSBAckLicense(@"KeyPilot");
		NSString *text = TX(@"Custom Shortcuts in Settings > Keyboard is based on KeyPilot by wanghuangjie, used under the MIT License.");
		if (lic) text = [text stringByAppendingFormat:@"\n\n%@", lic];
		[kp setProperty:text forKey:@"footerText"];
		[s addObject:kp];
		PSSpecifier *link = [PSSpecifier preferenceSpecifierNamed:TX(@"KeyPilot on GitHub") target:self set:NULL get:NULL detail:Nil cell:PSButtonCell edit:Nil];
		link.identifier = @"ACK_KEYPILOT_LINK";
		link.buttonAction = @selector(msb_openKeyPilot:);
		[s addObject:link];

		PSSpecifier *mm = [PSSpecifier groupSpecifierWithID:@"ACK_MACMEMORYMONITOR"];
		[mm setProperty:@"MacMemoryMonitor" forKey:@"label"];
		[mm setName:@"MacMemoryMonitor"];
		[mm setProperty:TX(@"Memory Monitor in Optimize Performance was inspired by MacMemoryMonitor by ryan-helou (MIT License). No source code from MacMemoryMonitor is included.") forKey:@"footerText"];
		[s addObject:mm];
		PSSpecifier *mmlink = [PSSpecifier preferenceSpecifierNamed:TX(@"MacMemoryMonitor on GitHub") target:self set:NULL get:NULL detail:Nil cell:PSButtonCell edit:Nil];
		mmlink.identifier = @"ACK_MACMEMORYMONITOR_LINK";
		mmlink.buttonAction = @selector(msb_openMacMemoryMonitor:);
		[s addObject:mmlink];

		PSSpecifier *jk = [PSSpecifier groupSpecifierWithID:@"ACK_JIKAN"];
		[jk setProperty:@"Jikan" forKey:@"label"];
		[jk setName:@"Jikan"];
		[jk setProperty:TX(@"The battery menu estimates the time until iPad is charged with code derived from Jikan by waruhachi, used under the GNU General Public License version 3 (GPLv3).") forKey:@"footerText"];
		[s addObject:jk];
		PSSpecifier *jklink = [PSSpecifier preferenceSpecifierNamed:TX(@"Jikan on GitHub") target:self set:NULL get:NULL detail:Nil cell:PSButtonCell edit:Nil];
		jklink.identifier = @"ACK_JIKAN_LINK";
		jklink.buttonAction = @selector(msb_openJikan:);
		[s addObject:jklink];

		PSSpecifier *pk = [PSSpecifier groupSpecifierWithID:@"ACK_POYRIK"];
		[pk setProperty:@"Poyrik" forKey:@"label"];
		[pk setName:@"Poyrik"];
		[pk setProperty:TX(@"The time until full in the battery menu was contributed by Poyrik in pull request #25.") forKey:@"footerText"];
		[s addObject:pk];
		PSSpecifier *pklink = [PSSpecifier preferenceSpecifierNamed:TX(@"Pull Request #25 on GitHub") target:self set:NULL get:NULL detail:Nil cell:PSButtonCell edit:Nil];
		pklink.identifier = @"ACK_POYRIK_LINK";
		pklink.buttonAction = @selector(msb_openPullRequest25:);
		[s addObject:pklink];

		PSSpecifier *pl = [PSSpecifier groupSpecifierWithID:@"ACK_PREFERENCELOADER"];
		[pl setProperty:@"PreferenceLoader for iOS 27" forKey:@"label"];
		[pl setName:@"PreferenceLoader for iOS 27"];
		[pl setProperty:TX(@"On iPadOS 18, the MacStatusBar&Dock rows in the Settings sidebar are built on ideas from yyyywaiwai's fork of PreferenceLoader, which is available under the GNU Lesser General Public License version 3 (LGPLv3).") forKey:@"footerText"];
		[s addObject:pl];
		PSSpecifier *pllink = [PSSpecifier preferenceSpecifierNamed:TX(@"PreferenceLoader for iOS 27 on GitHub") target:self set:NULL get:NULL detail:Nil cell:PSButtonCell edit:Nil];
		pllink.identifier = @"ACK_PREFERENCELOADER_LINK";
		pllink.buttonAction = @selector(msb_openPreferenceLoader:);
		[s addObject:pllink];
#if MSBD_WEBAPPS_SHIPPED

		PSSpecifier *rn = [PSSpecifier groupSpecifierWithID:@"ACK_REYNARD"];
		[rn setProperty:@"Reynard" forKey:@"label"];
		[rn setName:@"Reynard"];
		[rn setProperty:TX(@"Web Apps run on Reynard by Minh Ton, a web browser for iOS built on Gecko, the engine of Firefox. Each web app is made from MacStatusBarAndDock-WebApps, a fork of Reynard, used under the GNU General Public License version 3 (GPLv3). The Gecko engine itself comes from Reynard's own releases. The source code of both is on GitHub.") forKey:@"footerText"];
		[s addObject:rn];
		PSSpecifier *rnlink = [PSSpecifier preferenceSpecifierNamed:TX(@"Reynard on GitHub") target:self set:NULL get:NULL detail:Nil cell:PSButtonCell edit:Nil];
		rnlink.identifier = @"ACK_REYNARD_LINK";
		rnlink.buttonAction = @selector(msb_openReynard:);
		[s addObject:rnlink];
		PSSpecifier *rnsrc = [PSSpecifier preferenceSpecifierNamed:TX(@"Web Apps Source Code on GitHub") target:self set:NULL get:NULL detail:Nil cell:PSButtonCell edit:Nil];
		rnsrc.identifier = @"ACK_REYNARD_FORK_LINK";
		rnsrc.buttonAction = @selector(msb_openWebAppsSource:);
		[s addObject:rnsrc];

		PSSpecifier *cr = [PSSpecifier groupSpecifierWithID:@"ACK_COOKIE_RULES"];
		[cr setProperty:TX(@"Cookie Banner Rules") forKey:@"label"];
		[cr setName:TX(@"Cookie Banner Rules")];
		[cr setProperty:TX(@"Web Apps answer cookie banners with \"reject\" using the rules of Mozilla's cookie-banner-rules-list, used under the Mozilla Public License 2.0 (MPL 2.0).") forKey:@"footerText"];
		[s addObject:cr];
		PSSpecifier *crlink = [PSSpecifier preferenceSpecifierNamed:TX(@"cookie-banner-rules-list on GitHub") target:self set:NULL get:NULL detail:Nil cell:PSButtonCell edit:Nil];
		crlink.identifier = @"ACK_COOKIE_RULES_LINK";
		crlink.buttonAction = @selector(msb_openCookieRules:);
		[s addObject:crlink];
#endif
		_specifiers = s;
	}
	return _specifiers;
}
- (void)msb_openKeyPilot:(PSSpecifier *)specifier {
	[[UIApplication sharedApplication] openURL:[NSURL URLWithString:@"https://github.com/wanghuangjie/KeyPilot"] options:@{} completionHandler:nil];
}
- (void)msb_openMacMemoryMonitor:(PSSpecifier *)specifier {
	[[UIApplication sharedApplication] openURL:[NSURL URLWithString:@"https://github.com/ryan-helou/MacMemoryMonitor"] options:@{} completionHandler:nil];
}
- (void)msb_openJikan:(PSSpecifier *)specifier {
	[[UIApplication sharedApplication] openURL:[NSURL URLWithString:@"https://github.com/waruhachi/Jikan"] options:@{} completionHandler:nil];
}
- (void)msb_openPullRequest25:(PSSpecifier *)specifier {
	[[UIApplication sharedApplication] openURL:[NSURL URLWithString:@"https://github.com/BesiktasliSeba/MacStatusBarAndDock/pull/25"] options:@{} completionHandler:nil];
}
- (void)msb_openPreferenceLoader:(PSSpecifier *)specifier {
	[[UIApplication sharedApplication] openURL:[NSURL URLWithString:@"https://github.com/yyyywaiwai/preferenceloader"] options:@{} completionHandler:nil];
}
#if MSBD_WEBAPPS_SHIPPED
- (void)msb_openReynard:(PSSpecifier *)specifier {
	[[UIApplication sharedApplication] openURL:[NSURL URLWithString:@"https://github.com/minh-ton/reynard-browser"] options:@{} completionHandler:nil];
}
- (void)msb_openWebAppsSource:(PSSpecifier *)specifier {
	[[UIApplication sharedApplication] openURL:[NSURL URLWithString:@"https://github.com/BesiktasliSeba/MacStatusBarAndDock-WebApps"] options:@{} completionHandler:nil];
}
- (void)msb_openCookieRules:(PSSpecifier *)specifier {
	[[UIApplication sharedApplication] openURL:[NSURL URLWithString:@"https://github.com/mozilla/cookie-banner-rules-list"] options:@{} completionHandler:nil];
}
#endif
- (void)viewDidLoad {
	[super viewDidLoad];
	self.title = TX(@"Acknowledgements");
}
@end
