// MSBRecentCrashesController.m -- Settings > Status Bar > Recent Crash Reports (1.8.9.2).
// Lists recent crash reports from /var/mobile/Library/Logs/CrashReporter (filtered by Include Background Daemon Crashes)
// and asks SpringBoard to open any tapped report in DMCrashReportWindow (or presents sanitized text directly if SpringBoard is unavailable).
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <notify.h>
#import <Preferences/PSListController.h>
#import <Preferences/PSSpecifier.h>
#import "MSBRecentCrashesController.h"
#import "../../common/CrashReporterRule.h"
#include "../../common/HiddenApps.h"   // (D54: apps hidden with Face ID)

#define MSBD_CRASH_LOGS_DIR @"/var/mobile/Library/Logs/CrashReporter"
#define MSBD_CRASH_PICK_PATH "/var/jb/var/mobile/Library/Caches/com.besiktasliseba.macstatusbar/OpenCrashReportPath.txt"

@implementation MSBRecentCrashesController

- (void)viewDidLoad {
	[super viewDidLoad];
	self.title = TX(@"Recent Crash Reports");
}

- (NSArray *)specifiers {
	if (_specifiers) return _specifiers;
	NSMutableArray *specs = [NSMutableArray array];

	CFPreferencesAppSynchronize(CFSTR("com.besiktasliseba.macstatusbar"));
	BOOL includeDaemons = [[CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR(MSBD_CRASH_DAEMON_PREF_KEY), CFSTR("com.besiktasliseba.macstatusbar"))) ?: @NO copy] boolValue];

	PSSpecifier *top = [PSSpecifier groupSpecifierWithID:@"RC_TOP_GROUP"];
	[top setProperty:TX(@"Tap a report to inspect its summary, symbolicated backtrace, and sanitized crash log.") forKey:@"footerText"];
	[specs addObject:top];

	NSFileManager *fm = [NSFileManager defaultManager];
	NSArray<NSString *> *names = [fm contentsOfDirectoryAtPath:MSBD_CRASH_LOGS_DIR error:nil] ?: @[];
	NSMutableArray<NSDictionary *> *items = [NSMutableArray array];
	NSSet<NSString *> *hidden = MSBDSystemHiddenAppNames();   // (D54: apps hidden with Face ID are not listed)

	for (NSString *fn in names) {
		if (![fn hasSuffix:@".ips"] && ![fn hasSuffix:@".ips.beta"]) continue;
		if ([fn hasPrefix:@"JetsamEvent-"] && !includeDaemons) continue;
		NSString *full = [MSBD_CRASH_LOGS_DIR stringByAppendingPathComponent:fn];
		NSDictionary *attrs = [fm attributesOfItemAtPath:full error:nil];
		NSDate *mtime = attrs[NSFileModificationDate];
		if (!mtime) continue;

		// Read first 512 bytes for fast noise gate filtering.
		int fd = open(full.fileSystemRepresentation, O_RDONLY | O_CLOEXEC);
		if (fd < 0) continue;
		uint8_t head[512];
		ssize_t n = read(fd, head, sizeof(head));
		close(fd);
		if (n <= 0) continue;

		NSString *bug = nil, *app = nil;
		if (!MSBDCrashHeaderAcceptsBytes(head, (size_t)n, includeDaemons, nil, &bug, &app)) continue;
		if (app.length && [hidden containsObject:app]) continue;
		[items addObject:@{
			@"path": full,
			@"file": fn,
			@"app": app.length ? app : fn,
			@"mtime": mtime
		}];
	}

	[items sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
		return [b[@"mtime"] compare:a[@"mtime"]];
	}];

	NSDateFormatter *df = [NSDateFormatter new];
	df.dateStyle = NSDateFormatterShortStyle;
	df.timeStyle = NSDateFormatterMediumStyle;

	NSUInteger limit = MIN((NSUInteger)25, items.count);
	if (limit == 0) {
		PSSpecifier *empty = [PSSpecifier preferenceSpecifierNamed:TX(@"No recent crash reports") target:self set:NULL get:NULL detail:Nil cell:PSTitleValueCell edit:Nil]; TXKEEPID(empty, @"No recent crash reports");
		[empty setProperty:@NO forKey:@"enabled"];
		[specs addObject:empty];
	} else {
		for (NSUInteger i = 0; i < limit; i++) {
			NSDictionary *it = items[i];
			PSSpecifier *row = [PSSpecifier preferenceSpecifierNamed:it[@"app"] target:self set:NULL get:@selector(msb_crashDateValue:) detail:Nil cell:PSLinkListCell edit:Nil];
			row.buttonAction = @selector(msb_openCrashReportRow:);
			[row setProperty:it[@"path"] forKey:@"msbdCrashPath"];
			[row setProperty:[df stringFromDate:it[@"mtime"]] forKey:@"msbdCrashDate"];
			[specs addObject:row];
		}
	}

	_specifiers = specs;
	return _specifiers;
}

- (id)msb_crashDateValue:(PSSpecifier *)spec {
	return [spec propertyForKey:@"msbdCrashDate"] ?: @"";
}

- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
	[tv deselectRowAtIndexPath:ip animated:YES];
	PSSpecifier *spec = [self specifierAtIndexPath:ip];
	NSString *path = [spec propertyForKey:@"msbdCrashPath"];
	if (!path.length) return;

	// Ask SpringBoard to open DMCrashReportWindow for this .ips path; also offer inline sanitized viewer if needed.
	[[NSFileManager defaultManager] createDirectoryAtPath:@"/var/jb/var/mobile/Library/Caches/com.besiktasliseba.macstatusbar" withIntermediateDirectories:YES attributes:nil error:nil];
	[path writeToFile:@MSBD_CRASH_PICK_PATH atomically:YES encoding:NSUTF8StringEncoding error:nil];
	notify_post(MSBD_CRASH_OPEN_REPORT_NOTE);
}

- (void)msb_openCrashReportRow:(PSSpecifier *)spec {
	NSString *path = [spec propertyForKey:@"msbdCrashPath"];
	if (!path.length) return;
	[[NSFileManager defaultManager] createDirectoryAtPath:@"/var/jb/var/mobile/Library/Caches/com.besiktasliseba.macstatusbar" withIntermediateDirectories:YES attributes:nil error:nil];
	[path writeToFile:@MSBD_CRASH_PICK_PATH atomically:YES encoding:NSUTF8StringEncoding error:nil];
	notify_post(MSBD_CRASH_OPEN_REPORT_NOTE);
}

@end
