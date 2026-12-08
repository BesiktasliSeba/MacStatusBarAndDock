// MSBAcknowledgementsController.m -- Settings > Status Bar > Acknowledgements (1.8.5): the work of others this tweak is built on, each with its
// license. Today: KeyPilot by wanghuangjie (MIT), the base of Custom Shortcuts (common/CustomShortcutsRule.h); its license text as the package
// carries it (third_party/KeyPilot/LICENSE, installed at /usr/lib/MacStatusBarAndDock/third_party/KeyPilot/LICENSE). MacMemoryMonitor by
// ryan-helou (MIT, an inspiration only). 1.8.9.6: Jikan by waruhachi (GNU GPLv3), whose estimator
// common/ChargeEstimate.h is derived from (its notice there), and Poyrik, who contributed Show Time Until Full (pull request #25).
#import <Preferences/PSListController.h>
#import <Preferences/PSSpecifier.h>
#import "MSBAcknowledgementsController.h"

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
		NSString *text = @"Custom Shortcuts in Settings > Keyboard is based on KeyPilot by wanghuangjie, used under the MIT License.";
		if (lic) text = [text stringByAppendingFormat:@"\n\n%@", lic];
		[kp setProperty:text forKey:@"footerText"];
		[s addObject:kp];
		PSSpecifier *link = [PSSpecifier preferenceSpecifierNamed:@"KeyPilot on GitHub" target:self set:NULL get:NULL detail:Nil cell:PSButtonCell edit:Nil];
		link.identifier = @"ACK_KEYPILOT_LINK";
		link.buttonAction = @selector(msb_openKeyPilot:);
		[s addObject:link];

		PSSpecifier *mm = [PSSpecifier groupSpecifierWithID:@"ACK_MACMEMORYMONITOR"];
		[mm setProperty:@"MacMemoryMonitor" forKey:@"label"];
		[mm setName:@"MacMemoryMonitor"];
		[mm setProperty:@"Memory Monitor in Optimize Performance was inspired by MacMemoryMonitor by ryan-helou (MIT License). No source code from MacMemoryMonitor is included." forKey:@"footerText"];
		[s addObject:mm];
		PSSpecifier *mmlink = [PSSpecifier preferenceSpecifierNamed:@"MacMemoryMonitor on GitHub" target:self set:NULL get:NULL detail:Nil cell:PSButtonCell edit:Nil];
		mmlink.identifier = @"ACK_MACMEMORYMONITOR_LINK";
		mmlink.buttonAction = @selector(msb_openMacMemoryMonitor:);
		[s addObject:mmlink];

		PSSpecifier *jk = [PSSpecifier groupSpecifierWithID:@"ACK_JIKAN"];
		[jk setProperty:@"Jikan" forKey:@"label"];
		[jk setName:@"Jikan"];
		[jk setProperty:@"Show Time Until Full in Settings > Status Bar estimates the charging time with code derived from Jikan by waruhachi, used under the GNU General Public License version 3 (GPLv3)." forKey:@"footerText"];
		[s addObject:jk];
		PSSpecifier *jklink = [PSSpecifier preferenceSpecifierNamed:@"Jikan on GitHub" target:self set:NULL get:NULL detail:Nil cell:PSButtonCell edit:Nil];
		jklink.identifier = @"ACK_JIKAN_LINK";
		jklink.buttonAction = @selector(msb_openJikan:);
		[s addObject:jklink];

		PSSpecifier *pk = [PSSpecifier groupSpecifierWithID:@"ACK_POYRIK"];
		[pk setProperty:@"Poyrik" forKey:@"label"];
		[pk setName:@"Poyrik"];
		[pk setProperty:@"Show Time Until Full was contributed by Poyrik in pull request #25." forKey:@"footerText"];
		[s addObject:pk];
		PSSpecifier *pklink = [PSSpecifier preferenceSpecifierNamed:@"Pull Request #25 on GitHub" target:self set:NULL get:NULL detail:Nil cell:PSButtonCell edit:Nil];
		pklink.identifier = @"ACK_POYRIK_LINK";
		pklink.buttonAction = @selector(msb_openPullRequest25:);
		[s addObject:pklink];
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
- (void)viewDidLoad {
	[super viewDidLoad];
	self.title = @"Acknowledgements";
}
@end
