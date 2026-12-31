// MSBWebAppsController.m -- Settings > Web Apps (1.9.0, F9 WA3).
// The page: the web apps on this iPad (the record, common/WebAppRecord.h: root's file, read here), Add Web App... (a sheet with Name and Address,
// filled in by the prefilled link prefs:root=MAC_STATUS_BAR&path=WEB_APPS/ADD-<b64>, MSBDWebAppAddFromPath), and the web engine's state (its
// state file, common/WebEngine.h) with Download Again when the engine is missing or failed. Each web app's page: its name, address and
// engine, Open, Change Icon... / Use the Website's Icon (WA6), Delete Web App. Every change is a request to the root helper (sshtoggled section 8 -> msbdwebapp), answered in root's answer file;
// the page waits for the answer while the engine's state says the work goes on (the first add downloads the engine, about 111 MB for Reynard 0.26.0).
// Nothing runs while the page is not on screen: the 0.5 s look at the answer and the state exists only while a request is waited for on screen.
// Shown only while MSBD_WEBAPPS_SHIPPED (common/WebAppsRule.h) is 1: MSBRootListController adds its row then, and only then.
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <notify.h>
#include <uuid/uuid.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <Preferences/PSListController.h>
#import <Preferences/PSSpecifier.h>
#include "../../common/WebAppRecord.h"
#include "../../common/Asked.h"
#include "../../common/WebEngine.h"
#include "../../common/WebAppUnload.h"
#include "../../common/WebAppLinkPlace.h"
#include "../../common/ReynardLinks.h"   // (1.9.3, brief 452: Open Links in Reynard, the page's last group)
#include <dlfcn.h>
#import "MSBSettingsStack.h"   // (291h: the page's entry in Settings' stack, itself on 15-17, its hosting controller on 18)
#if MSBD_WEBAPPS_SHIPPED   // (held: nothing of the page is in the build)

#define kMSBWADomain CFSTR("com.besiktasliseba.macstatusbaranddock")   // (kMSBDEjectDomain: the root helper reads requests there, as mobile's)

// ---- the prefilled Add, handed over by the root page's handleURL (MSBRootListController) until this page is on screen ---------------------------
// WEB_APPS/ADD-<b64>: Add Web App's sheet filled in. WEB_APPS/DOCK-<b64> (1.9.0 WA5, File > Add to Dock... in Safari or Reynard): the same sheet
// titled Add to Dock; once added, SpringBoard is told the new app's id (kMSBDWebAppDockPinName) and puts it in the Dock. WEB_APPS/APP-<id> (WA5,
// the app menu's Settings... of a web app): that web app's page. Shown when the page appears (WA3's way); the same link again within 10 s
// (SpringBoard opens a Settings link a second time once Settings' window is there) changes nothing.
// 291f: the place stays until the person's own step on it, and a page shows it only once on screen and settled; for kMSBDWebAppLinkAgain s after
// that, a NEW Web Apps page (Settings put one up again for the same link) shows it again, and the main list's row request keeps what the page
// shows (common/WebAppLinkPlace.h: the candidate rows lost the app's page and Add to Dock's sheet to both).
static NSString *gMSBWAPendingAddress, *gMSBWAPendingName, *gMSBWAPendingApp;
static BOOL gMSBWAPendingDock;
static NSString *gMSBWALastLink; static CFAbsoluteTime gMSBWALastLinkAt; static int gMSBWALinkCopies;   // (315: copies of the last link seen, MSBDWebAppLinkIsCopy)
static unsigned gMSBWALinkSerial;                                   // (a new number for each new link's place)
static BOOL gMSBWALinkShown; static CFAbsoluteTime gMSBWALinkShownAt;   // (a page showed the place, when)
static CFAbsoluteTime gMSBWALinkAgainAt;                            // (291g: the same link reached Settings' URL handler again, when)
static __weak UIViewController *gMSBWALinkShownPage;                // (291h ADD 3: the page that showed the place, while it lives)
static void MSBWALinkLog(NSString *line) {   // (debug builds: the link's place, step by step, for the device rows)
#if DEBUG
    FILE *f = fopen("/tmp/msbd-settings.log", "a");
    if (f) { fprintf(f, "%.3f [webapps] link: %s\n", CFAbsoluteTimeGetCurrent(), line.UTF8String); fclose(f); }
#else
    (void)line;
#endif
}
static BOOL MSBWALinkPlace(void) { return gMSBWAPendingAddress != nil || gMSBWAPendingApp != nil; }
static int MSBWALinkStateNow(void) { return MSBDWebAppLinkState(MSBWALinkPlace(), gMSBWALinkShown, gMSBWALinkShownAt, CFAbsoluteTimeGetCurrent()); }
static void MSBWALinkEnd(NSString *why) {   // (the person's own step on the place: it is done)
    if (!MSBWALinkPlace()) return;
    gMSBWAPendingAddress = nil; gMSBWAPendingName = nil; gMSBWAPendingDock = NO; gMSBWAPendingApp = nil; gMSBWALinkShown = NO;
    MSBWALinkLog([NSString stringWithFormat:@"the place is done (%@)", why]);
}
void MSBWebAppsTakeLinkPath(NSString *path) {
    // (315, review 310 F1.1.2: the Web Apps list's own link -- prefs:...&path=WEB_APPS, no place -- asks for the list: an earlier link's place is
    //  over. It was kept, and the page on top showed its sheet again over the list, or kept the app's page, for up to 10 s.)
    if ([path isKindOfClass:[NSString class]] && [path isEqualToString:@"WEB_APPS"]) {
        MSBWALinkEnd(@"the Web Apps list's own link"); gMSBWALastLink = nil; gMSBWALinkCopies = 0; return;
    }
    // (315, F1.1.3: the same link again is SpringBoard's copy of the pick, or a new pick after the person's Cancel / Add / Back: common/
    //  WebAppLinkPlace.h MSBDWebAppLinkIsCopy)
    if ([path isKindOfClass:[NSString class]] && [path isEqualToString:gMSBWALastLink] &&
        MSBDWebAppLinkIsCopy(MSBWALinkPlace(), gMSBWALinkCopies, CFAbsoluteTimeGetCurrent() - gMSBWALastLinkAt)) {
        gMSBWALinkCopies++;
        MSBWALinkLog(@"the same link again: nothing changed");
        return;
    }
    NSString *a = nil, *n = nil, *app = MSBDWebAppPageFromPath(path);
    BOOL dock = NO;
    if (MSBDWebAppAddFromPath(path, &a, &n) || (dock = MSBDWebAppDockFromPath(path, &a, &n))) { gMSBWAPendingAddress = a; gMSBWAPendingName = n; gMSBWAPendingDock = dock; gMSBWAPendingApp = nil; }
    else if (app) { gMSBWAPendingApp = app; gMSBWAPendingAddress = nil; gMSBWAPendingName = nil; }
    else return;
    gMSBWALastLink = [path copy]; gMSBWALastLinkAt = CFAbsoluteTimeGetCurrent(); gMSBWALinkCopies = 1;
    gMSBWALinkSerial++; gMSBWALinkShown = NO;
    MSBWALinkLog([NSString stringWithFormat:@"place %u kept for the Web Apps page (%@)", gMSBWALinkSerial, app ? @"an app's page" : dock ? @"Add to Dock" : @"Add Web App"]);
}

// 291g (S7): a link reaching Settings' URL handler, before Settings follows it (StatusBarSettingsRow.x, 15-17, as +msb_linkArriving:): the same
// link as the place's, again, is noted -- a Web Apps page that comes back on screen right after it came back by Settings' own step, not by the
// person's Back (common/WebAppLinkPlace.h MSBDWebAppLinkSettingsBack). Only prefs:root=MAC_STATUS_BAR&path=<the place's path> counts.
static void MSBWALinkArriving(NSString *url) {
    if (![url isKindOfClass:[NSString class]] || !gMSBWALastLink || ![url hasPrefix:@"prefs:"]) return;
    NSString *root = nil, *path = nil;
    for (NSString *part in [[url substringFromIndex:6] componentsSeparatedByString:@"&"]) {
        NSRange eq = [part rangeOfString:@"="];
        if (eq.location == NSNotFound) continue;
        NSString *k = [part substringToIndex:eq.location], *v = [[part substringFromIndex:eq.location + 1] stringByRemovingPercentEncoding];
        if ([k isEqualToString:@"root"]) root = v; else if ([k isEqualToString:@"path"]) path = v;
    }
    if (![root isEqualToString:@"MAC_STATUS_BAR"] || ![path isEqualToString:gMSBWALastLink] || !MSBWALinkPlace()) return;
    gMSBWALinkAgainAt = CFAbsoluteTimeGetCurrent();
    MSBWALinkLog([NSString stringWithFormat:@"place %u: the same link again at Settings' link handler", gMSBWALinkSerial]);
}

// 291h (ADD 3): the place's path of a Settings link in either form -- prefs:root=MAC_STATUS_BAR&path=WEB_APPS/<place> (15-17) or
// prefs:root=General&path=MSBD_PL_MacStatusBarPrefs/WEB_APPS/<place> (18) --, unescaped as Settings hands it on; nil for any other link.
static NSString *MSBWALinkPathOfURL(NSString *url) {
    if (![url isKindOfClass:[NSString class]] || ![url hasPrefix:@"prefs:"]) return nil;
    NSString *root = nil, *path = nil;
    for (NSString *part in [[url substringFromIndex:6] componentsSeparatedByString:@"&"]) {
        NSRange eq = [part rangeOfString:@"="];
        if (eq.location == NSNotFound) continue;
        NSString *k = [part substringToIndex:eq.location], *v = [[part substringFromIndex:eq.location + 1] stringByRemovingPercentEncoding];
        if ([k isEqualToString:@"root"]) root = v; else if ([k isEqualToString:@"path"]) path = v;
    }
    if ([root isEqualToString:@"General"] && [path hasPrefix:@"MSBD_PL_MacStatusBarPrefs/WEB_APPS/"]) path = [path substringFromIndex:26];
    else if (![root isEqualToString:@"MAC_STATUS_BAR"]) return nil;
    return [path hasPrefix:@"WEB_APPS/"] && path.length > 9 ? path : nil;
}

// ---- one request to the root helper and its answer ----------------------------------------------------------------------------------------------
@interface MSBWARequest : NSObject
+ (instancetype)send:(NSString *)verb args:(NSDictionary *)args done:(void (^)(NSString *line))done;
- (void)cancel;
@property (nonatomic, readonly) NSString *rid;
@end
@implementation MSBWARequest {
    void (^_done)(NSString *);
    NSTimer *_tick;
    int _tok;
    double _lastSign;   // (the last sign of life: the send, then each new engine state)
}
static NSString *MSBWANewRID(void) {
    uuid_t u; uuid_generate_random(u);
    char hex[33];
    for (int i = 0; i < 16; i++) snprintf(hex + 2 * i, 3, "%02x", u[i]);
    return @(hex);
}
+ (instancetype)send:(NSString *)verb args:(NSDictionary *)args done:(void (^)(NSString *))done {
    MSBWARequest *r = [MSBWARequest new];
    r->_rid = MSBWANewRID();
    r->_done = [done copy];
    r->_tok = NOTIFY_TOKEN_INVALID;
    NSMutableDictionary *req = [@{ @"id": r->_rid, @"verb": verb, @"at": @([[NSDate date] timeIntervalSince1970]) } mutableCopy];
    if (args.count) req[@"args"] = args;
    r->_lastSign = CFAbsoluteTimeGetCurrent();
    __weak MSBWARequest *wr = r;
    notify_register_dispatch(kMSBDWebAppAnswerName, &r->_tok, dispatch_get_main_queue(), ^(int t) { [wr look]; });
    r->_tick = [NSTimer scheduledTimerWithTimeInterval:0.5 repeats:YES block:^(NSTimer *t) { [wr look]; }];
    r->_tick.tolerance = 0.2;
    [r put:req tries:0];
    return r;
}
// 314 (review 311 S5): the one request place holds one request until the root helper takes it (at once, when it runs): one that is still there
// (SpringBoard's icon ask, this page's own a moment ago) is not written over -- this one waits for it, 0.25 s at a time, at most 3 s (after that
// the place is taken as it is, as before: a helper that does not run takes nothing).
- (void)put:(NSDictionary *)req tries:(int)n {
    if (!_done) return;   // (cancelled meanwhile)
    if (MSBDAskedWaiting(kMSBDAskWebApp) && n < 12) {
        __weak MSBWARequest *wr = self;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [wr put:req tries:n + 1]; });
        return;
    }
    if (!MSBDAskedPut(kMSBDAskWebApp, (__bridge CFDictionaryRef)req)) {
        __weak MSBWARequest *wr = self;
        dispatch_async(dispatch_get_main_queue(), ^{ [wr say:@MSBDAskedNotPut]; });   // (send: has returned by then)
        return;
    }
    _lastSign = CFAbsoluteTimeGetCurrent();
    notify_post(kMSBDWebAppRequestName);
}
- (void)look {
    if (!_done) return;
    NSString *line = MSBDWebAppAnswerLine([NSData dataWithContentsOfFile:MSBDWebAppAnswerPath(_rid)], _rid);   // (314 S5: this request's own answer file)
    if (!line) {
        NSDictionary *st = MSBDWebEngineStateFrom([NSDictionary dictionaryWithContentsOfFile:@kMSBDWebEngineState]);
        double at = [st[@"at"] doubleValue] - kCFAbsoluteTimeIntervalSince1970;
        if (at > _lastSign) _lastSign = at;
        BOOL working = NO; MSBDWebEngineStateLine(st, &working);
        // (no answer and no sign of work for 20 s -- 90 s while the engine's state says it is downloading or unpacking: the helper is not there)
        if (CFAbsoluteTimeGetCurrent() - _lastSign < (working ? 90.0 : 20.0)) return;
        line = @"error: MacStatusBar&Dock's helper did not answer. Try again; if it keeps happening, install MacStatusBar&Dock again over this one. Don't remove it first: that deletes your web apps.";
        MSBDAskedTakeBack(kMSBDAskWebApp, (__bridge CFStringRef)_rid);   // (never read: the place is free for the next one)
    }
    [self say:line];
}
- (void)say:(NSString *)line {
    void (^d)(NSString *) = _done;
    if (!d) return;
    [self cancel];
    d(line);
}
- (void)cancel {
    _done = nil;
    [_tick invalidate]; _tick = nil;
    if (_tok != NOTIFY_TOKEN_INVALID) { notify_cancel(_tok); _tok = NOTIFY_TOKEN_INVALID; }
}
- (void)dealloc { [self cancel]; }
@end

static NSDictionary *MSBWARecord(void) {
    NSString *why = nil;
    return MSBDWebAppRecordRead(kMSBDWebAppRecordFile, 0, &why) ?: MSBDWebAppRecordEmpty();
}
static UIImage *MSBWAIcon(NSDictionary *entry, CGFloat side) {
    UIImage *img = [UIImage imageWithContentsOfFile:[entry[@"path"] stringByAppendingPathComponent:@"WebAppIcon60x60@2x.png"]];
    if (!img) return nil;
    UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(side, side)];
    return [r imageWithActions:^(UIGraphicsImageRendererContext *c) {
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, side, side) cornerRadius:side * 0.225] addClip];
        [img drawInRect:CGRectMake(0, 0, side, side)];
    }];
}
static void MSBWAAlert(UIViewController *vc, NSString *title, NSString *message) {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:TX(@"OK") style:UIAlertActionStyleDefault handler:nil]];
    [vc presentViewController:a animated:YES completion:nil];
}
static NSString *MSBWAErrorText(NSString *line) { return MSBDShownHelperText([line hasPrefix:@"error: "] ? [line substringFromIndex:7] : line); }

// ---- a web app's own page -----------------------------------------------------------------------------------------------------------------
@interface MSBWebAppDetailController : PSListController <UIImagePickerControllerDelegate, UINavigationControllerDelegate>
@end
// WA6 (291b): a picture the user chose, drawn here (as mobile, UIKit) into the icon's three sizes -- 167, 152, 120 px, filled square on white
// as iPadOS shows an icon -- in the icon inbox (<id>.png, -152.png, -120.png); root only checks and copies them (msbdwebapp Icon). nil: failed.
static NSString *MSBWAWriteIconPictures(UIImage *picked) {
    if (!picked || picked.size.width < 1 || picked.size.height < 1) return nil;
    NSString *dir = @kMSBDWebAppIconInbox;
    [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:@{ NSFilePosixPermissions: @0755 } error:nil];
    NSString *png = [dir stringByAppendingPathComponent:[MSBWANewRID() stringByAppendingString:@".png"]];
    for (int i = 0; i < 3; i++) {
        int side = kMSBDWebAppIconSides[i];
        UIGraphicsImageRendererFormat *f = [UIGraphicsImageRendererFormat preferredFormat];
        f.scale = 1.0; f.opaque = YES;
        UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(side, side) format:f];
        NSData *d = [r PNGDataWithActions:^(UIGraphicsImageRendererContext *c) {
            [[UIColor whiteColor] setFill];
            UIRectFill(CGRectMake(0, 0, side, side));
            CGFloat k = MAX(side / picked.size.width, side / picked.size.height);   // (fills the square; the middle kept)
            CGSize z = CGSizeMake(picked.size.width * k, picked.size.height * k);
            [picked drawInRect:CGRectMake((side - z.width) / 2.0, (side - z.height) / 2.0, z.width, z.height)];
        }];
        if (MSBDWebAppPNGSquareSide(d) != side || ![d writeToFile:MSBDWebAppInboxIconFor(png, side) atomically:YES]) return nil;
    }
    return png;
}
@implementation MSBWebAppDetailController {
    MSBWARequest *_req;
    NSDictionary *_entry;
    BOOL _deleting;   // (332, review 329 307-F7: the delete runs -- the page's other requests wait for its answer: one of them cancelled the
                      //  delete's request, and the page stayed on "Deleting..." for good)
}
- (NSDictionary *)msb_entry {
    if (!_entry) _entry = [self.specifier propertyForKey:@"msbdWebApp"];
    return _entry;
}
- (PSSpecifier *)msb_value:(NSString *)name text:(NSString *)text ident:(NSString *)ident {
    PSSpecifier *s = [PSSpecifier preferenceSpecifierNamed:name target:self set:NULL get:@selector(msb_get:) detail:Nil cell:PSTitleValueCell edit:Nil];
    [s setProperty:ident forKey:@"id"];
    [s setProperty:text ?: @"" forKey:@"msbdValue"];
    return s;
}
- (id)msb_get:(PSSpecifier *)s { return [s propertyForKey:@"msbdValue"]; }
- (NSArray *)specifiers {
    if (!_specifiers) {
        NSDictionary *e = [self msb_entry];
        NSMutableArray *out = [NSMutableArray array];
        self.title = e[@"name"];
        PSSpecifier *g = [PSSpecifier groupSpecifierWithName:nil];
        [g setProperty:@"WA_APP_GROUP" forKey:@"id"];
        [g setProperty:TX(@"Links to other websites open in your web browser. Its website data (sign-ins, cookies, storage) is its own: Safari and Reynard don't share it.") forKey:@"footerText"];
        [out addObject:g];
        [out addObject:[self msb_value:TX(@"Name") text:e[@"name"] ident:@"WA_NAME"]];
        [out addObject:[self msb_value:TX(@"Address") text:e[@"startURL"] ident:@"WA_ADDRESS"]];
        [out addObject:[self msb_value:TX(@"Web Engine") text:[e[@"engineSource"] isEqual:@"reynard"] ? TX(@"Copied from Reynard") : TX(@"Downloaded") ident:@"WA_ENGINE"]];
        // (WA4: Keep Running in Background (the record's keepRunning, MSBDWebAppUnload.h) and Block Trackers (blockTrackers: Gecko's own tracking
        //  protection, Standard by default); each change is the tool's `set`, which writes the app's Info.plist; the app reads it at its start)
        PSSpecifier *gb = [PSSpecifier groupSpecifierWithName:nil];
        [gb setProperty:@"WA_BACKGROUND" forKey:@"id"];
        [gb setProperty:[NSString stringWithFormat:TX(@"A web app you haven't used for %@ is closed to free memory and opens again where you left it. "
                         "Keep Running in Background keeps it open, so it is there at once when you come back. Block Trackers stops known trackers on its pages: "
                         "Strict blocks more but can break parts of some websites. A change counts from the next time the web app opens."),
                         MSBDWebAppUnloadAfterText([NSProcessInfo processInfo].physicalMemory)] forKey:@"footerText"];
        [out addObject:gb];
        PSSpecifier *keep = [PSSpecifier preferenceSpecifierNamed:TX(@"Keep Running in Background") target:self set:@selector(msb_setKeep:specifier:) get:@selector(msb_keep:) detail:Nil cell:PSSwitchCell edit:Nil];
        [keep setProperty:@"WA_KEEP" forKey:@"id"];
        [out addObject:keep];
        PSSpecifier *bt = [PSSpecifier preferenceSpecifierNamed:TX(@"Block Trackers") target:self set:@selector(msb_setTrackers:specifier:) get:@selector(msb_trackers:) detail:objc_getClass("PSListItemsController") cell:PSLinkListCell edit:Nil];
        [bt setProperty:@"WA_TRACKERS" forKey:@"id"];
        SEL setValues = NSSelectorFromString(@"setValues:titles:");   // (PSSpecifier's, not in the SDK header)
        if ([bt respondsToSelector:setValues]) ((void (*)(id, SEL, id, id))objc_msgSend)(bt, setValues, @[@"standard", @"strict", @"off"], @[TX(@"Standard"), TX(@"Strict"), TX(@"Off")]);
        [out addObject:bt];
        // (570: the page's notifications and the number on the icon; the bundle's own switch, off by default, read by the app at its start. The
        //  footer says what can't be: iPadOS pauses a hidden web app within seconds, and there is no push service behind it.)
        PSSpecifier *gn = [PSSpecifier groupSpecifierWithName:nil];
        [gn setProperty:@"WA_NOTIFY_GROUP" forKey:@"id"];
        [gn setProperty:TX(@"The website can send you notifications and put a number on this web app's icon. iPadOS asks you once before the first one. "
                         "They come while the web app is on the screen. Soon after you leave it, iPadOS pauses it, and a paused or closed web app "
                         "sends nothing until you open it again. A change counts from the next time the web app opens.") forKey:@"footerText"];
        [out addObject:gn];
        PSSpecifier *nt = [PSSpecifier preferenceSpecifierNamed:TX(@"Notifications and Badges") target:self set:@selector(msb_setNotify:specifier:) get:@selector(msb_notify:) detail:Nil cell:PSSwitchCell edit:Nil];
        [nt setProperty:@"WA_NOTIFY" forKey:@"id"];
        [out addObject:nt];
        PSSpecifier *g2 = [PSSpecifier groupSpecifierWithName:nil];
        [g2 setProperty:@"WA_ACTIONS" forKey:@"id"];
        [out addObject:g2];
        PSSpecifier *open = [PSSpecifier preferenceSpecifierNamed:TX(@"Open") target:self set:NULL get:NULL detail:Nil cell:PSButtonCell edit:Nil];
        [open setProperty:@"WA_OPEN" forKey:@"id"];
        open.buttonAction = @selector(msb_open);
        [out addObject:open];
        // (WA6: the icon -- a picture of the user's, or the website's own, which the web app fetches itself the first time it shows its site)
        PSSpecifier *icon = [PSSpecifier preferenceSpecifierNamed:TX(@"Change Icon…") target:self set:NULL get:NULL detail:Nil cell:PSButtonCell edit:Nil];
        [icon setProperty:@"WA_ICON" forKey:@"id"];
        icon.buttonAction = @selector(msb_changeIcon);
        [out addObject:icon];
        PSSpecifier *siteIcon = [PSSpecifier preferenceSpecifierNamed:TX(@"Use the Website’s Icon") target:self set:NULL get:NULL detail:Nil cell:PSButtonCell edit:Nil];
        [siteIcon setProperty:@"WA_SITE_ICON" forKey:@"id"];
        siteIcon.buttonAction = @selector(msb_siteIcon);
        [out addObject:siteIcon];
        PSSpecifier *del = [PSSpecifier preferenceSpecifierNamed:TX(@"Delete Web App") target:self set:NULL get:NULL detail:Nil cell:PSButtonCell edit:Nil];
        [del setProperty:@"WA_DELETE" forKey:@"id"];
        [del setProperty:@YES forKey:@"isDestructive"];
        del.buttonAction = @selector(msb_delete);
        [out addObject:del];
        _specifiers = out;
    }
    return _specifiers;
}
- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    UITableViewCell *c = [super tableView:tv cellForRowAtIndexPath:ip];
    PSSpecifier *s = [self specifierAtIndexPath:ip];
    if ([s.identifier isEqualToString:@"WA_DELETE"]) c.textLabel.textColor = [UIColor systemRedColor];
    if ([s.identifier isEqualToString:@"WA_NAME"]) { c.accessoryType = UITableViewCellAccessoryDisclosureIndicator; c.selectionStyle = UITableViewCellSelectionStyleDefault; }
    return c;
}
// 307: the Name row is the app's name to change -- a tap opens the same kind of field as Add Web App's sheet, with the same rule
// (MSBDWebAppNameProblem's line when it is refused), and the tool's `rename` changes the record's name and the bundle's: every place that
// shows the app shows the new name. A running app keeps its name until it has closed (291d: registering it again would end it): said so.
- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
    if ([[self specifierAtIndexPath:ip].identifier isEqualToString:@"WA_NAME"]) { [tv deselectRowAtIndexPath:ip animated:YES]; [self msb_rename]; return; }
    [super tableView:tv didSelectRowAtIndexPath:ip];
}
- (void)msb_rename {
    if (_deleting) return;
    NSDictionary *e = [self msb_entry];
    if (!MSBDWebAppIsID(e[@"id"])) return;
    UIAlertController *a = [UIAlertController alertControllerWithTitle:TX(@"Rename Web App") message:nil preferredStyle:UIAlertControllerStyleAlert];
    [a addTextFieldWithConfigurationHandler:^(UITextField *f) {
        f.placeholder = TX(@"Name"); f.text = e[@"name"]; f.autocapitalizationType = UITextAutocapitalizationTypeWords;
        f.clearButtonMode = UITextFieldViewModeWhileEditing; f.accessibilityIdentifier = @"WA_RENAME_NAME";
    }];
    [a addAction:[UIAlertAction actionWithTitle:TX(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    __weak MSBWebAppDetailController *ws = self;
    __weak UIAlertController *wa = a;
    UIAlertAction *ok = [UIAlertAction actionWithTitle:TX(@"Rename") style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) {
        [ws msb_renameTo:[wa.textFields[0].text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]]];
    }];
    [a addAction:ok];
    a.preferredAction = ok;
    [self presentViewController:a animated:YES completion:nil];
}
- (void)msb_renameTo:(NSString *)name {
    if (_deleting) return;
    NSDictionary *e = [self msb_entry];
    NSString *appID = e[@"id"], *shown = e[@"name"];
    NSString *problem = MSBDWebAppNameProblem(name);
    if (problem) { MSBWAAlert(self, TX(@"The web app can't be renamed"), problem); return; }
    if ([name isEqualToString:shown]) return;
    PSSpecifier *row = [self specifierForID:@"WA_NAME"];
    [row setProperty:name forKey:@"msbdValue"]; [self reloadSpecifier:row]; self.title = name;   // (the new name at once; the record's after the answer)
    [_req cancel];
    __weak MSBWebAppDetailController *ws = self;
    _req = [MSBWARequest send:@"rename" args:@{ @"app": appID, @"name": name } done:^(NSString *line) {
        MSBWebAppDetailController *me = ws;
        if (!me) return;
        me->_req = nil;
        NSDictionary *fresh = MSBDWebAppEntryForID(MSBWARecord(), appID);
        if (fresh) { me->_entry = fresh; [me.specifier setProperty:fresh forKey:@"msbdWebApp"]; }
        NSString *now = fresh[@"name"] ?: shown;
        PSSpecifier *r = [me specifierForID:@"WA_NAME"];
        [r setProperty:now forKey:@"msbdValue"]; [me reloadSpecifier:r]; me.title = now;
        NSString *title = nil, *message = nil;
        if (MSBDWebAppRenameAnswerText(line, shown, &title, &message)) MSBWAAlert(me, title, MSBDShownHelperText(message));
    }];
}
- (id)msb_keep:(PSSpecifier *)s { return @([[self msb_entry][@"keepRunning"] isEqual:@YES]); }
- (id)msb_trackers:(PSSpecifier *)s { NSString *v = [self msb_entry][@"blockTrackers"]; return [v isKindOfClass:[NSString class]] ? v : @"standard"; }
- (id)msb_notify:(PSSpecifier *)s {   // (570: read from the web app's own bundle, where the tool writes it)
    NSString *path = [self msb_entry][@"path"];
    return @([path isKindOfClass:[NSString class]] && MSBDWebAppInfoNotifies([NSDictionary dictionaryWithContentsOfFile:[path stringByAppendingPathComponent:@"Info.plist"]]));
}
- (void)msb_setNotify:(id)value specifier:(PSSpecifier *)s { [self msb_set:@kMSBDWebAppNotifyKey value:[value boolValue] ? @"on" : @"off" specifier:s]; }
- (void)msb_setKeep:(id)value specifier:(PSSpecifier *)s { [self msb_set:@"keepRunning" value:[value boolValue] ? @"on" : @"off" specifier:s]; }
- (void)msb_setTrackers:(id)value specifier:(PSSpecifier *)s { if ([value isKindOfClass:[NSString class]]) [self msb_set:@"blockTrackers" value:value specifier:s]; }
// One setting through the tool (`set`): the page shows the new value at once and goes back to the record's value if the tool refuses.
- (void)msb_set:(NSString *)key value:(NSString *)value specifier:(PSSpecifier *)s {
    NSString *appID = [self msb_entry][@"id"];
    if (!MSBDWebAppSettingValid(key, value) || !MSBDWebAppIsID(appID)) return;
    if (_deleting) { [self reloadSpecifier:s]; return; }   // (the switch back as the record has it)
    [_req cancel];
    __weak MSBWebAppDetailController *ws = self;
    _req = [MSBWARequest send:@"set" args:@{ @"app": appID, @"key": key, @"value": value } done:^(NSString *line) {
        MSBWebAppDetailController *me = ws;
        if (!me) return;
        me->_req = nil;
        NSDictionary *fresh = MSBDWebAppEntryForID(MSBWARecord(), appID);
        if (fresh) { me->_entry = fresh; [me.specifier setProperty:fresh forKey:@"msbdWebApp"]; }
        [me reloadSpecifier:s];
        if (![line isEqualToString:@"ok"]) MSBWAAlert(me, TX(@"The setting can't be changed"), MSBWAErrorText(line));
    }];
}
// 291e (NF-2b): Open judged by the real outcome -- the web app in front (SpringBoard's kMSBDWebAppFrontName, its state the app's id), within
// kMSBDWebAppOpenWait -- not by the open request's own answer alone. Under a window engine that answer is NO although the app opens: the request
// is answered before the app has started (our open as a window; Aerial then holds the start up to 12 s with its "which side" question), and the
// row said "can't be opened" for an app that opened (twice in the candidate rows). The request runs off the main thread (it can take a while), the page
// stays usable; a YES is believed at once.
static void MSBWAOpenLog(NSString *line) {   // (debug builds: what the request answered and what came of it, for the device rows)
#if DEBUG
    FILE *f = fopen("/tmp/msbd-settings.log", "a");
    if (f) { fprintf(f, "%.3f [webapps] %s\n", CFAbsoluteTimeGetCurrent(), line.UTF8String); fclose(f); }
#else
    (void)line;
#endif
}
- (void)msb_open {
    NSString *appID = [self msb_entry][@"id"];
    uint64_t want = MSBDWebAppIDToState(appID);
    Class wsc = objc_getClass("LSApplicationWorkspace");
    id w = wsc ? ((id (*)(id, SEL))objc_msgSend)(wsc, sel_registerName("defaultWorkspace")) : nil;
    SEL open = sel_registerName("openApplicationWithBundleID:");
    if (!want || !w || ![w respondsToSelector:open]) { MSBWAAlert(self, TX(@"The web app can't be opened"), TX(@"Open it from the Home Screen or the App Library.")); return; }
    __block int tok = NOTIFY_TOKEN_INVALID, since = NOTIFY_TOKEN_INVALID;
    __block int blkTok = NOTIFY_TOKEN_INVALID, blkSince = NOTIFY_TOKEN_INVALID;
    __block BOOL settled = NO;
    CFAbsoluteTime t0 = CFAbsoluteTimeGetCurrent();
    __weak MSBWebAppDetailController *weakSelf = self;
    void (^finish)(BOOL, NSString *) = ^(BOOL opened, NSString *how) {
        if (settled) return;
        settled = YES;
        if (tok != NOTIFY_TOKEN_INVALID) { notify_cancel(tok); tok = NOTIFY_TOKEN_INVALID; }
        if (since != NOTIFY_TOKEN_INVALID) { notify_cancel(since); since = NOTIFY_TOKEN_INVALID; }
        if (blkTok != NOTIFY_TOKEN_INVALID) { notify_cancel(blkTok); blkTok = NOTIFY_TOKEN_INVALID; }
        if (blkSince != NOTIFY_TOKEN_INVALID) { notify_cancel(blkSince); blkSince = NOTIFY_TOKEN_INVALID; }
        MSBWAOpenLog([NSString stringWithFormat:@"Open %@: %@ (%.1f s)%@", appID, how, CFAbsoluteTimeGetCurrent() - t0, opened ? @"" : @": said it can't be opened"]);
        MSBWebAppDetailController *me = weakSelf;
        if (!opened && me) MSBWAAlert(me, TX(@"The web app can't be opened"), TX(@"Open it from the Home Screen or the App Library."));
    };
    // (listening from before the request: the app can be in front before the request answers)
    notify_register_dispatch(kMSBDWebAppFrontName, &tok, dispatch_get_main_queue(), ^(int t) {
        uint64_t v = 0;
        notify_get_state(t, &v);
        if (v == want) finish(YES, @"in front");
    });
    // (372: if SpringBoard refused the open for an older engine and showed its own plain alert, stop waiting instead of showing a contradictory alert)
    notify_register_dispatch(kMSBDWebAppEngineAgeBlockedName, &blkTok, dispatch_get_main_queue(), ^(int t) {
        uint64_t v = 0;
        notify_get_state(t, &v);
        if (v == want) finish(YES, @"refused by engine age guard");
    });
    if (notify_register_check(kMSBDWebAppFrontName, &since) == NOTIFY_STATUS_OK) { int first = 0; notify_check(since, &first); }   // (its first check is always "posted")
    else since = NOTIFY_TOKEN_INVALID;
    if (notify_register_check(kMSBDWebAppEngineAgeBlockedName, &blkSince) == NOTIFY_STATUS_OK) { int first = 0; notify_check(blkSince, &first); }
    else blkSince = NOTIFY_TOKEN_INVALID;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        BOOL ok = ((BOOL (*)(id, SEL, id))objc_msgSend)(w, open, appID);
        dispatch_async(dispatch_get_main_queue(), ^{
            if (settled) { MSBWAOpenLog([NSString stringWithFormat:@"Open %@: the request answered %@ after it was in front", appID, ok ? @"YES" : @"NO"]); return; }
            if (ok) { finish(YES, @"the request answered YES"); return; }
            MSBWAOpenLog([NSString stringWithFormat:@"Open %@: the request answered NO (%.1f s): waiting for it in front", appID, CFAbsoluteTimeGetCurrent() - t0]);
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(kMSBDWebAppOpenWait * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                if (settled) return;
                // (Settings may have spent the wait in the background, its notes held: a post since the request whose state is this app counts)
                int posted = 0; uint64_t v = 0;
                if (blkSince != NOTIFY_TOKEN_INVALID) { notify_check(blkSince, &posted); notify_get_state(blkSince, &v); if (posted && v == want) { finish(YES, @"refused by engine age guard (seen at the end of the wait)"); return; } }
                posted = 0; v = 0;
                if (since != NOTIFY_TOKEN_INVALID) { notify_check(since, &posted); notify_get_state(since, &v); }
                finish(posted && v == want, posted && v == want ? @"in front (seen at the end of the wait)" : @"not in front");
            });
        });
    });
}
- (void)msb_changeIcon {
    if (![UIImagePickerController isSourceTypeAvailable:UIImagePickerControllerSourceTypePhotoLibrary]) { MSBWAAlert(self, TX(@"The icon can't be changed"), TX(@"No photo library is available.")); return; }
    UIImagePickerController *p = [UIImagePickerController new];
    p.sourceType = UIImagePickerControllerSourceTypePhotoLibrary;
    p.delegate = self;
    p.modalPresentationStyle = UIModalPresentationPopover;
    PSSpecifier *row = [self specifierForID:@"WA_ICON"];
    NSIndexPath *ip = row ? [self indexPathForSpecifier:row] : nil;
    UITableView *tv = [self respondsToSelector:@selector(table)] ? [self table] : nil;   // (as the other pages read it)
    UITableViewCell *cell = ip && tv ? [tv cellForRowAtIndexPath:ip] : nil;
    p.popoverPresentationController.sourceView = cell ?: self.view;
    p.popoverPresentationController.sourceRect = cell ? cell.bounds : CGRectMake(CGRectGetMidX(self.view.bounds), CGRectGetMidY(self.view.bounds), 1, 1);
    [self presentViewController:p animated:YES completion:nil];
}
- (void)imagePickerControllerDidCancel:(UIImagePickerController *)picker { [picker dismissViewControllerAnimated:YES completion:nil]; }
- (void)imagePickerController:(UIImagePickerController *)picker didFinishPickingMediaWithInfo:(NSDictionary<UIImagePickerControllerInfoKey, id> *)info {
    UIImage *img = info[UIImagePickerControllerOriginalImage];
    [picker dismissViewControllerAnimated:YES completion:nil];
    NSString *png = MSBWAWriteIconPictures(img);
    if (!png) { MSBWAAlert(self, TX(@"The icon can't be changed"), TX(@"That picture can't be used as an icon.")); return; }
    [self msb_iconRequest:@{ @"app": [self msb_entry][@"id"], @"png": png }];
}
- (void)msb_siteIcon { [self msb_iconRequest:@{ @"app": [self msb_entry][@"id"], @"from": @"site" }]; }
- (void)msb_iconRequest:(NSDictionary *)args {
    if (!MSBDWebAppIsID(args[@"app"]) || _deleting) return;
    [_req cancel];
    __weak MSBWebAppDetailController *ws = self;
    _req = [MSBWARequest send:@"icon" args:args done:^(NSString *line) {
        MSBWebAppDetailController *me = ws;
        if (!me) return;
        me->_req = nil;
        if (![line hasPrefix:@"ok"]) MSBWAAlert(me, TX(@"The icon can't be changed"), MSBWAErrorText(line));
        // (291d: the web app is running: its new icon is in place and shows once the app has closed, so that the change never ends it)
        else if ([line hasPrefix:@"ok later"]) MSBWAAlert(me, TX(@"The new icon is saved"), [NSString stringWithFormat:TX(@"“%@” is open. Its new icon shows once it has closed."), [me msb_entry][@"name"] ?: TX(@"The web app")]);
    }];
}
- (void)msb_delete {
    NSDictionary *e = [self msb_entry];
    UIAlertController *a = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:TX(@"Delete “%@”?"), e[@"name"]]
        message:TX(@"The web app and its website data are deleted from this iPad.") preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:TX(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    __weak MSBWebAppDetailController *ws = self;
    [a addAction:[UIAlertAction actionWithTitle:TX(@"Delete") style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x) { [ws msb_deleteNow]; }]];
    [self presentViewController:a animated:YES completion:nil];
}
- (void)msb_deleteNow {
    if (_deleting) return;
    [_req cancel];
    _deleting = YES;
    PSSpecifier *del = [self specifierForID:@"WA_DELETE"];
    [del setProperty:@NO forKey:@"enabled"]; [del setName:TX(@"Deleting…")]; [self reloadSpecifier:del];
    __weak MSBWebAppDetailController *ws = self;
    _req = [MSBWARequest send:@"remove" args:@{ @"app": [self msb_entry][@"id"] } done:^(NSString *line) {
        MSBWebAppDetailController *s = ws;
        if (!s) return;
        s->_req = nil;
        if ([line isEqualToString:@"ok"]) { [s.navigationController popViewControllerAnimated:YES]; return; }
        s->_deleting = NO;
        [del setProperty:@YES forKey:@"enabled"]; [del setName:TX(@"Delete Web App")]; [s reloadSpecifier:del];
        MSBWAAlert(s, TX(@"The web app can't be deleted"), MSBWAErrorText(line));
    }];
}
@end

// Add to Dock's app added: its id to SpringBoard (the state of kMSBDWebAppDockPinName, then a post; SpringBoard holds the name while it listens).
static void MSBWATellDock(NSString *appID) {
    uint64_t v = MSBDWebAppIDToState(appID);
    int t = NOTIFY_TOKEN_INVALID;
    if (!v || notify_register_check(kMSBDWebAppDockPinName, &t) != NOTIFY_STATUS_OK) return;
    notify_set_state(t, v);
    notify_post(kMSBDWebAppDockPinName);
    notify_cancel(t);
}
// ---- Open Links in Reynard (1.9.3, brief 452): what the page asks iPadOS ----------------------------------------------------------------------------
#define kMSBRLReynard @"com.minh-ton.Reynard"
static long MSBRLMajor(void) { return (long)[NSProcessInfo processInfo].operatingSystemVersion.majorVersion; }
static id MSBRLProxy(NSString *bid) {
    Class c = objc_getClass("LSApplicationProxy");
    SEL s = sel_registerName("applicationProxyForIdentifier:"), i = sel_registerName("isInstalled");
    id p = bid && [c respondsToSelector:s] ? ((id (*)(id, SEL, id))objc_msgSend)(c, s, bid) : nil;
    return [p respondsToSelector:i] && ((BOOL (*)(id, SEL))objc_msgSend)(p, i) ? p : nil;
}
// The app iPadOS opens https links with now: its bundle id, or nil when it does not say.
static NSString *MSBRLOpensLinks(void) {
    Class c = objc_getClass("LSClaimBinding");
    SEL s = sel_registerName("initWithURL:error:"), r = sel_registerName("bundleRecord"), b = sel_registerName("bundleIdentifier");
    if (![c instancesRespondToSelector:s]) return nil;
    NSError *e = nil;
    id bind = ((id (*)(id, SEL, id, NSError **))objc_msgSend)([c alloc], s, [NSURL URLWithString:@"https://example.com/"], &e);
    id rec = [bind respondsToSelector:r] ? ((id (*)(id, SEL))objc_msgSend)(bind, r) : nil;
    id bid = [rec respondsToSelector:b] ? ((id (*)(id, SEL))objc_msgSend)(rec, b) : nil;
    return [bid isKindOfClass:[NSString class]] ? bid : nil;
}
static NSString *MSBRLAppName(NSString *bid) {
    id p = MSBRLProxy(bid);
    SEL n = sel_registerName("localizedName");
    id name = [p respondsToSelector:n] ? ((id (*)(id, SEL))objc_msgSend)(p, n) : nil;
    return [name isKindOfClass:[NSString class]] ? name : @"";
}
// iPadOS 18's own list of default apps, by the address UIKit gives for it (UIApplicationOpenDefaultApplicationsSettingsURLString); not there: said in words.
static void MSBRLOpenChooser(UIViewController *vc) {
    NSString *const __unsafe_unretained *sym = (NSString *const __unsafe_unretained *)dlsym(RTLD_DEFAULT, "UIApplicationOpenDefaultApplicationsSettingsURLString");
    NSURL *u = sym && [*sym isKindOfClass:[NSString class]] ? [NSURL URLWithString:*sym] : nil;
    void (^say)(void) = ^{ MSBWAAlert(vc, kMSBDRLChooserTitle, TX(@"Open Settings > Apps > Default Apps > Browser App.")); };
    if (!u) { say(); return; }
    [[UIApplication sharedApplication] openURL:u options:@{} completionHandler:^(BOOL ok) { if (!ok) say(); }];
}

// ---- the page -------------------------------------------------------------------------------------------------------------------------------
@interface PSListController (MSBWAURL)
- (void)handleURL:(NSDictionary *)url withCompletion:(id)completion;   // (Settings' link to a place on a page; as MSBRootListController.m declares it)
@end
@interface MSBWebAppsController : PSListController
@end
@implementation MSBWebAppsController {
    MSBWARequest *_req;
    NSString *_adding;        // (the row shown while a request that changes the list is waited for: "Adding “Wikipedia”…")
    NSString *_engineWhy;     // (the failure the engine's text below was made for, "" for none)
    NSTimer *_stateTick;      // (the engine row's progress, only while the add's request is waited for)
    NSString *_shape;
    MSBWARequest *_linksReq;  // (452: Open Links in Reynard's request, apart from the list's)
    NSNumber *_linksWant;     // (what its switch was set to, until the answer)
    unsigned _msbLinkShown;   // (291f: the link place this page showed, by its number; 0 none)
}
// (291f: the link place's state for the main list's row request, StatusBarSettingsRow.x OpenPage: common/WebAppLinkPlace.h)
+ (int)msb_linkPlaceState { return MSBWALinkStateNow(); }
+ (void)msb_linkArriving:(NSString *)url { MSBWALinkArriving(url); }
// 291h (ADD 3): this link is the place a page shows right now, still up (its sheet presented, or its app's page over it; the page still in
// Settings' stack).
// Settings' URL handler takes down what is presented for every link (-[PSURLManager processURL:...], 15.6.1 and 18.5) and SpringBoard sends a
// Settings link twice: the second copy took the sheet down at +4-5 s (the RC 5 re-check, 18.5). StatusBarSettingsRow.x asks this first and leaves
// such a repeat to the page; a repeat of a place that is NOT up any more goes on to Settings, and the page shows it again (-msb_takeAgain).
+ (BOOL)msb_linkStillUp:(NSString *)url {
    NSString *path = MSBWALinkPathOfURL(url);
    MSBWebAppsController *page = (MSBWebAppsController *)gMSBWALinkShownPage;
    if (!path || !gMSBWALastLink || ![path isEqualToString:gMSBWALastLink] || MSBWALinkStateNow() != MSBDWebAppLinkShown || ![page isKindOfClass:[MSBWebAppsController class]]) return NO;
    BOOL up = page->_msbLinkShown == gMSBWALinkSerial && page.navigationController != nil && [page msb_placeUp];
    if (up) gMSBWALinkCopies++;   // (315: a copy of the pick, left to the page)
    return up;
}
- (NSBundle *)bundle { return [NSBundle bundleForClass:[MSBWebAppsController class]]; }
- (PSSpecifier *)msb_group:(NSString *)ident name:(NSString *)name footer:(NSString *)footer {
    PSSpecifier *g = [PSSpecifier groupSpecifierWithName:name];
    [g setProperty:ident forKey:@"id"];
    if (footer) [g setProperty:footer forKey:@"footerText"];
    return g;
}
- (id)msb_get:(PSSpecifier *)s { return [s propertyForKey:@"msbdValue"]; }
- (BOOL)msb_engineReady {
    return access(kMSBDWebEngineRoot "/" kMSBDWebEngineOwnName "/.complete", F_OK) == 0;
}
- (NSString *)msb_engineLine:(BOOL *)changed {
    NSDictionary *st = MSBDWebEngineStateFrom([NSDictionary dictionaryWithContentsOfFile:@kMSBDWebEngineState]);
    if (changed) *changed = [st[@"phase"] isEqual:@"failed"];   // (563: also with too little storage or no network, where the line says "try again")
    return MSBDWebEngineRowValue(st);   // (a failure's reason is in the text below: MSBDWebEngineFooter)
}
- (NSArray *)specifiers {
    if (!_specifiers) {
        NSMutableArray *out = [NSMutableArray array];
        NSMutableString *shape = [NSMutableString string];
        self.title = TX(@"Web Apps");
        NSDictionary *rec = MSBWARecord();
        [out addObject:[self msb_group:@"WA_LIST_GROUP" name:nil
            footer:TX(@"A web app opens one website in its own window, with its own icon on the Home Screen and in the Dock, as on a Mac. Its website data stays apart from your web browser's.")]];
        for (NSDictionary *e in rec[@"apps"]) {
            PSSpecifier *s = [PSSpecifier preferenceSpecifierNamed:e[@"name"] target:self set:NULL get:NULL detail:[MSBWebAppDetailController class] cell:PSLinkCell edit:Nil];
            s.identifier = e[@"id"];
            [s setProperty:e forKey:@"msbdWebApp"];
            UIImage *icon = MSBWAIcon(e, 29.0);
            if (icon) [s setProperty:icon forKey:@"iconImage"];
            [out addObject:s];
            [shape appendFormat:@"%@;", e[@"id"]];
        }
        if (![rec[@"apps"] count] && !_adding) {
            PSSpecifier *none = [PSSpecifier preferenceSpecifierNamed:TX(@"No Web Apps") target:self set:NULL get:NULL detail:Nil cell:PSStaticTextCell edit:Nil];
            none.identifier = @"WA_NONE";
            [none setProperty:@NO forKey:@"enabled"];
            [out addObject:none];
        }
        if (_adding) {
            PSSpecifier *s = [PSSpecifier preferenceSpecifierNamed:_adding target:self set:NULL get:@selector(msb_get:) detail:Nil cell:PSTitleValueCell edit:Nil];
            s.identifier = @"WA_ADDING";
            [s setProperty:@"" forKey:@"msbdValue"];
            [out addObject:s];
            [shape appendString:@"adding;"];
        } else {
            PSSpecifier *add = [PSSpecifier preferenceSpecifierNamed:TX(@"Add Web App…") target:self set:NULL get:NULL detail:Nil cell:PSButtonCell edit:Nil];
            add.identifier = @"WA_ADD";
            add.buttonAction = @selector(msb_addTapped);
            [out addObject:add];
        }
        BOOL changed = NO;
        NSString *line = [self msb_engineLine:&changed];
        NSDictionary *st = MSBDWebEngineStateFrom([NSDictionary dictionaryWithContentsOfFile:@kMSBDWebEngineState]);
        _engineWhy = MSBDWebEngineFailure(st) ?: @"";
        [out addObject:[self msb_group:@"WA_ENGINE_GROUP" name:TX(@"Web Engine") footer:MSBDWebEngineFooter(st, [rec[@"apps"] count])]];   // (370: one size per state)
        PSSpecifier *eng = [PSSpecifier preferenceSpecifierNamed:TX(@"Web Engine") target:self set:NULL get:@selector(msb_get:) detail:Nil cell:PSTitleValueCell edit:Nil];
        eng.identifier = @"WA_ENGINE_STATE";
        [eng setProperty:line forKey:@"msbdValue"];
        [out addObject:eng];
        if (changed && [rec[@"apps"] count] && !_adding) {
            PSSpecifier *again = [PSSpecifier preferenceSpecifierNamed:TX(@"Download Again") target:self set:NULL get:NULL detail:Nil cell:PSButtonCell edit:Nil];
            again.identifier = @"WA_DOWNLOAD_AGAIN";
            again.buttonAction = @selector(msb_downloadAgain);
            [out addObject:again];
            [shape appendString:@"again;"];
        }
        if (MSBD_REYNARDLINKS_SHIPPED) [self msb_addLinksRows:out];
        _shape = shape;
        _specifiers = out;
    }
    return _specifiers;
}
// 1.9.3 (brief 452): Open Links in Reynard. The switch is the record's (common/ReynardLinks.h, root's file); on iPadOS 18 the row under it is Apple's own
// list of browsers, where Reynard is chosen.
- (void)msb_addLinksRows:(NSMutableArray *)out {
    NSDictionary *rec = MSBDRLRecordRead(kMSBDReynardLinksFile, 0);
    BOOL installed = MSBRLProxy(kMSBRLReynard) != nil, on = _linksWant ? _linksWant.boolValue : MSBDRLIsOn(rec);
    [out addObject:[self msb_group:@"WA_LINKS_GROUP" name:nil footer:MSBDRLFooter(rec, installed, MSBRLMajor())]];
    PSSpecifier *sw = [PSSpecifier preferenceSpecifierNamed:kMSBDRLRowTitle target:self set:@selector(msb_setLinks:specifier:) get:@selector(msb_links:) detail:Nil cell:PSSwitchCell edit:Nil];
    sw.identifier = @"WA_LINKS";
    [sw setProperty:@((installed || on) && !_linksWant) forKey:@"enabled"];
    [out addObject:sw];
    if (MSBRLMajor() < 18) return;
    NSString *now = MSBRLOpensLinks();
    if (!MSBDRLIsOn(rec) && ![now isEqualToString:kMSBRLReynard]) return;
    PSSpecifier *ch = [PSSpecifier preferenceSpecifierNamed:kMSBDRLChooserTitle target:self set:NULL get:@selector(msb_get:) detail:Nil cell:PSTitleValueCell edit:Nil];
    ch.identifier = @"WA_LINKS_CHOOSER";
    [ch setProperty:MSBRLAppName(now) forKey:@"msbdValue"];
    [out addObject:ch];
}
- (id)msb_links:(PSSpecifier *)s { return _linksWant ?: @(MSBDRLIsOn(MSBDRLRecordRead(kMSBDReynardLinksFile, 0))); }
- (void)msb_setLinks:(id)value specifier:(PSSpecifier *)s {
    BOOL on = [value boolValue];
    NSString *now = !on && MSBRLMajor() >= 18 ? MSBRLOpensLinks() ?: kMSBRLReynard : nil;
    if (![now isEqualToString:kMSBRLReynard]) { [self msb_sendLinks:on]; return; }
    // (18: the person's choice in Apple's list stays when the claims go: links would go on opening in Reynard with this switch off)
    UIAlertController *a = [UIAlertController alertControllerWithTitle:TX(@"Choose Safari First") message:TX(@"iPadOS keeps opening links in Reynard until you choose Safari as the default browser app.") preferredStyle:UIAlertControllerStyleAlert];
    __weak MSBWebAppsController *ws = self;
    [a addAction:[UIAlertAction actionWithTitle:TX(@"Cancel") style:UIAlertActionStyleCancel handler:^(UIAlertAction *x) { [ws msb_rebuild]; }]];
    [a addAction:[UIAlertAction actionWithTitle:TX(@"Turn Off Anyway") style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) { [ws msb_sendLinks:NO]; }]];
    UIAlertAction *go = [UIAlertAction actionWithTitle:TX(@"Choose Safari…") style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) { MSBWebAppsController *me = ws; [me msb_rebuild]; if (me) MSBRLOpenChooser(me); }];
    [a addAction:go];
    a.preferredAction = go;
    [self presentViewController:a animated:YES completion:nil];
}
- (void)msb_sendLinks:(BOOL)on {
    if (_linksReq) return;
    _linksWant = @(on);
    PSSpecifier *sw = [self specifierForID:@"WA_LINKS"];
    [sw setProperty:@NO forKey:@"enabled"]; [self reloadSpecifier:sw];   // (no second change before the answer)
    __weak MSBWebAppsController *ws = self;
    _linksReq = [MSBWARequest send:@"links" args:@{ @"do": on ? @"on" : @"off" } done:^(NSString *line) {
        MSBWebAppsController *me = ws;
        if (!me) return;
        me->_linksReq = nil; me->_linksWant = nil;
        [me msb_rebuild];
        if (![line hasPrefix:@"ok"] && me.view.window) MSBWAAlert(me, on ? TX(@"Links can't open in Reynard") : TX(@"This can't be turned off"), MSBWAErrorText(line));
    }];
}
- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    UITableViewCell *c = [super tableView:tv cellForRowAtIndexPath:ip];
    if ([[self specifierAtIndexPath:ip].identifier isEqualToString:@"WA_LINKS_CHOOSER"]) { c.accessoryType = UITableViewCellAccessoryDisclosureIndicator; c.selectionStyle = UITableViewCellSelectionStyleDefault; }
    return c;
}
- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
    if ([[self specifierAtIndexPath:ip].identifier isEqualToString:@"WA_LINKS_CHOOSER"]) { [tv deselectRowAtIndexPath:ip animated:YES]; MSBRLOpenChooser(self); return; }
    [super tableView:tv didSelectRowAtIndexPath:ip];
}
- (void)msb_rebuild { _specifiers = nil; [self reloadSpecifiers]; }
- (void)msb_refreshEngineRow {
    // (514b: another state than the one the text below was made for, e.g. Download Again after "not connected to the internet": the text goes with it)
    NSString *why = MSBDWebEngineFailure(MSBDWebEngineStateFrom([NSDictionary dictionaryWithContentsOfFile:@kMSBDWebEngineState])) ?: @"";
    if (_engineWhy && ![why isEqual:_engineWhy]) [self msb_rebuild];
    PSSpecifier *eng = [self specifierForID:@"WA_ENGINE_STATE"];
    NSString *line = [self msb_engineLine:NULL];
    if (eng && ![[eng propertyForKey:@"msbdValue"] isEqual:line]) { [eng setProperty:line forKey:@"msbdValue"]; [self reloadSpecifier:eng]; }
    PSSpecifier *adding = [self specifierForID:@"WA_ADDING"];
    if (adding) {
        BOOL working = NO;
        NSString *l = MSBDWebEngineStateLine(MSBDWebEngineStateFrom([NSDictionary dictionaryWithContentsOfFile:@kMSBDWebEngineState]), &working);
        NSString *v = working ? l : @"";
        if (![[adding propertyForKey:@"msbdValue"] isEqual:v]) { [adding setProperty:v forKey:@"msbdValue"]; [self reloadSpecifier:adding]; }
    }
}
- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self msb_rebuild];
    // (the record against the iPad: an app deleted from the Home Screen, the engine gone -- only when there are web apps; the answer rebuilds)
    if (!_req && [MSBWARecord()[@"apps"] count]) {
        __weak MSBWebAppsController *ws = self;
        // (334: the answer may wait behind the root helper's own work on the engine -- after an update that moves the pin its start gets the new
        //  engine by itself, msbdwebapp reconcile-start --: meanwhile the Web Engine row follows the engine's state, as during an add)
        if (!_stateTick) {
            _stateTick = [NSTimer scheduledTimerWithTimeInterval:0.5 repeats:YES block:^(NSTimer *t) { MSBWebAppsController *s = ws; if (!s) { [t invalidate]; return; } [s msb_refreshEngineRow]; }];
            _stateTick.tolerance = 0.2;
        }
        _req = [MSBWARequest send:@"reconcile" args:nil done:^(NSString *line) {
            MSBWebAppsController *s = ws;
            if (!s) return;
            s->_req = nil;
            [s->_stateTick invalidate]; s->_stateTick = nil;
            [s msb_rebuild];
            [s msb_sayNotUpdated:line];
        }];
    }
}
// 514b (544 E2): the look (and Download Again) rebuilds a web app an update could not; one that still can't be is said, with the reason. YES: said.
- (BOOL)msb_sayNotUpdated:(NSString *)line {
    if (![line hasPrefix:@kMSBDWebAppNotUpdated]) return NO;
    if (self.view.window && !self.presentedViewController) MSBWAAlert(self, TX(@"Web Apps"), MSBWAErrorText(line));
    return YES;
}
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    // (back on the page that showed the link's app page: the person went Back to the list -- the place is done, never shown again. 291g: unless
    //  the same link reached Settings' URL handler just before -- Settings' own step back here for it: the place stays, this page shows it again)
    if (_msbLinkShown && _msbLinkShown == gMSBWALinkSerial && !self.presentedViewController) {
        if (MSBDWebAppLinkSettingsBack(MSBWALinkStateNow(), gMSBWALinkShownAt, gMSBWALinkAgainAt, CFAbsoluteTimeGetCurrent())) {
            _msbLinkShown = 0;
            MSBWALinkLog([NSString stringWithFormat:@"place %u: Settings went back to the list for the same link: shown again", gMSBWALinkSerial]);
        } else MSBWALinkEnd(@"Back to the list");
    }
    [self msb_takePending];
}
// What a link asked for, once this page is on screen and settled (291f: a page still being put up, or under Settings' navigation, waits up to
// 4 s): the Add sheet (or Add to Dock's), or one web app's page, as a tap on its row. common/WebAppLinkPlace.h says when.
// 291h: on top = the stack's top entry is this page's entry (MSBSettingsStack.h): the page itself on 15-17; on 18 the hosting controller around it,
// as Settings' navigation is SwiftUI's there. Until 291h the page waited for itself to be the top entry, which it never is on 18: every link's
// place timed out there (the RC 4 release pass on 18.5, W4: Add to Dock's sheet never shown; tools/test-webapplinkstack.sh).
- (void)msb_takePending { [self msb_takeLinkPlace:0]; }
// 291h (ADD 1): what this page showed for the place is still up: the sheet it presented, or the app's page over it (this page's entry no longer
// the stack's top one).
- (BOOL)msb_placeUp {
    if (gMSBWAPendingAddress) return self.presentedViewController != nil;
    UINavigationController *nav = self.navigationController;
    return nav && nav.topViewController != MSBSSEntryOf(self, nav);
}
// 291h (ADD 1): the same link reaching this page again -- Settings handing it the rest of the link (-handleURL:withCompletion: below), the main
// list's row request finding it shown (StatusBarSettingsRow.x OpenPage) --: what this page showed and is gone (the sheet Settings took down for
// the link's next copy) is shown again (common/WebAppLinkPlace.h MSBDWebAppLinkShowAgain); else the place as on any page.
- (void)msb_takeAgain {
    if (MSBDWebAppLinkShowAgain(MSBWALinkStateNow(), _msbLinkShown && _msbLinkShown == gMSBWALinkSerial, [self msb_placeUp])) {
        _msbLinkShown = 0;
        MSBWALinkLog([NSString stringWithFormat:@"place %u: the same link again, what this page showed is gone: shown again", gMSBWALinkSerial]);
    }
    [self msb_takeLinkPlace:0];
}
// 291h (ADD 1): a link Settings hands to this page itself. Settings' URL handler (15.6.1 and 18.5 -[PSURLManager processURL:...]) reuses the
// pages it shows when the link's first parts name them (a warm Settings on the Status Bar page's own Web Apps row: MAC_STATUS_BAR > WEB_APPS): it
// takes down what is presented, goes back to this page and hands it only the rest of the link -- DOCK-<b64>, ADD-<b64> or APP-<id> --, which
// PSListController's own handling ignored (the S6b row on 15.6.1: a warm Settings showed no sheet). That rest is this page's place; anything else
// is Settings' own.
- (void)handleURL:(NSDictionary *)url withCompletion:(id)completion {
    NSString *path = [url isKindOfClass:[NSDictionary class]] ? url[@"path"] : nil;
    NSString *full = [path isKindOfClass:[NSString class]] ? [@"WEB_APPS/" stringByAppendingString:path] : nil;
    if (full && (MSBDWebAppAddFromPath(full, NULL, NULL) || MSBDWebAppDockFromPath(full, NULL, NULL) || MSBDWebAppPageFromPath(full))) {
        MSBWALinkLog(@"Settings handed this page the rest of a link");
        MSBWebAppsTakeLinkPath(full);
        [self msb_takeAgain];
        if (completion) ((void (^)(void))completion)();
        return;
    }
    [super handleURL:url withCompletion:completion];
}
- (void)msb_takeLinkPlace:(int)attempt {
    if (!MSBDWebAppLinkTakes(MSBWALinkStateNow(), _msbLinkShown == gMSBWALinkSerial)) return;
    UINavigationController *nav = self.navigationController;
    if (!self.view.window || !nav || nav.topViewController != MSBSSEntryOf(self, nav) || nav.transitionCoordinator || self.presentedViewController || _adding) {
        __weak MSBWebAppsController *ws = self;
        if (attempt < 16) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [ws msb_takeLinkPlace:attempt + 1]; });
        else MSBWALinkLog([NSString stringWithFormat:@"place %u: the page did not settle within 4 s (%@): not shown", gMSBWALinkSerial, nav.topViewController ? NSStringFromClass([nav.topViewController class]) : @"no navigation"]);
        return;
    }
    unsigned serial = gMSBWALinkSerial;
    NSString *what;
    if (gMSBWAPendingAddress) {
        [self msb_showAddSheetName:gMSBWAPendingName address:gMSBWAPendingAddress dock:gMSBWAPendingDock];
        if (!self.presentedViewController) { MSBWALinkLog([NSString stringWithFormat:@"place %u: the sheet could not be shown", serial]); return; }
        what = gMSBWAPendingDock ? @"Add to Dock's sheet" : @"Add Web App's sheet";
    } else {
        NSString *appID = gMSBWAPendingApp;
        PSSpecifier *row = MSBDWebAppEntryForID(MSBWARecord(), appID) ? [self specifierForID:appID] : nil;
        NSIndexPath *ip = row ? [self indexPathForSpecifier:row] : nil;
        UITableView *t = [self respondsToSelector:@selector(table)] ? [self table] : nil;
        if (!ip || !t) { MSBWALinkEnd(@"that web app is not on this iPad"); return; }
        [self tableView:t didSelectRowAtIndexPath:ip];   // (as a tap on its row)
        what = @"the app's page";
    }
    _msbLinkShown = serial; gMSBWALinkShown = YES; gMSBWALinkShownAt = CFAbsoluteTimeGetCurrent(); gMSBWALinkShownPage = self;
    MSBWALinkLog([NSString stringWithFormat:@"place %u shown: %@ (try %d)", serial, what, attempt]);
}
- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    // (an add goes on in the root helper and finishes by itself; this page only stops looking -- its row is gone the next time anyway)
    if (!_adding) { [_req cancel]; _req = nil; }
}
- (void)viewDidDisappear:(BOOL)animated {
    [super viewDidDisappear:animated];
    if (!self.view.window) { [_stateTick invalidate]; _stateTick = nil; }
}
- (void)msb_addTapped { [self msb_showAddSheetName:@"" address:@"" dock:NO]; }
- (void)msb_showAddSheetName:(NSString *)name address:(NSString *)address dock:(BOOL)dock {
    if (_adding) return;
    NSString *text = dock ? TX(@"The website opens in its own window, with its own icon in the Dock.") : TX(@"Give the website a name and its address."), *note = nil;
    if (![self msb_engineReady]) text = [NSString stringWithFormat:@"%@\n\n%@", text, MSBDWebEngineWhyLine()];   // (375: why the engine is set up when not ready yet)
    if (address.length) {   // (314 S6: a link filled it in: the address as the web app opens it, its host named)
        address = MSBDWebAppLinkSheetAddress(address, &note);
        if (note) text = [text stringByAppendingFormat:@"\n\n%@", note];
    }
    UIAlertController *a = [UIAlertController alertControllerWithTitle:dock ? TX(@"Add to Dock") : TX(@"Add Web App") message:text preferredStyle:UIAlertControllerStyleAlert];
    [a addTextFieldWithConfigurationHandler:^(UITextField *f) { f.placeholder = TX(@"Name"); f.text = name; f.autocapitalizationType = UITextAutocapitalizationTypeWords; f.accessibilityIdentifier = @"WA_ADD_NAME"; }];
    [a addTextFieldWithConfigurationHandler:^(UITextField *f) {
        f.placeholder = TX(@"Address (example.com)"); f.text = address; f.keyboardType = UIKeyboardTypeURL;
        f.autocapitalizationType = UITextAutocapitalizationTypeNone; f.autocorrectionType = UITextAutocorrectionTypeNo; f.accessibilityIdentifier = @"WA_ADD_ADDRESS";
    }];
    [a addAction:[UIAlertAction actionWithTitle:TX(@"Cancel") style:UIAlertActionStyleCancel handler:^(UIAlertAction *x) { MSBWALinkEnd(@"the sheet's Cancel"); }]];
    __weak MSBWebAppsController *ws = self;
    __weak UIAlertController *wa = a;
    UIAlertAction *add = [UIAlertAction actionWithTitle:TX(@"Add") style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) {
        MSBWALinkEnd(@"the sheet's Add");
        [ws msb_addName:[wa.textFields[0].text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]]
                address:[wa.textFields[1].text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] dock:dock];
    }];
    [a addAction:add];
    a.preferredAction = add;
    [self presentViewController:a animated:YES completion:nil];
}
- (void)msb_addName:(NSString *)name address:(NSString *)address dock:(BOOL)dock {
    NSString *why = nil;
    if (!MSBDWebAppNameValid(name)) { MSBWAAlert(self, TX(@"The web app can't be added"), TX(@"Type a name for the web app.")); return; }
    if (!MSBDWebAppStartURL(address, NULL, &why)) { MSBWAAlert(self, TX(@"The web app can't be added"), TX(why)); return; }
    _adding = [NSString stringWithFormat:TX(@"Adding “%@”…"), name];
    [self msb_rebuild];
    __weak MSBWebAppsController *ws = self;
    [_stateTick invalidate];   // (334: the page's look at the record may have one going)
    _stateTick = [NSTimer scheduledTimerWithTimeInterval:0.5 repeats:YES block:^(NSTimer *t) { MSBWebAppsController *s = ws; if (!s) { [t invalidate]; return; } [s msb_refreshEngineRow]; }];
    _stateTick.tolerance = 0.2;
    [_req cancel];
    _req = [MSBWARequest send:@"add" args:@{ @"url": address, @"name": name } done:^(NSString *line) {
        MSBWebAppsController *s = ws;
        if (!s) return;
        s->_req = nil; s->_adding = nil;
        [s->_stateTick invalidate]; s->_stateTick = nil;
        [s msb_rebuild];
        if ([line hasPrefix:@"ok "] && dock) MSBWATellDock([line substringFromIndex:3]);   // (WA5: SpringBoard puts it in the Dock)
        if (![line hasPrefix:@"ok "] && s.view.window) {
            NSString *t = MSBWAErrorText(line);
            if (![s msb_engineReady]) t = [t stringByAppendingFormat:@"\n\n%@", MSBDWebEngineWhyLine()];   // (375: explain why the engine is needed when setup fails)
            MSBWAAlert(s, TX(@"The web app can't be added"), t);
        }
    }];
}
- (void)msb_downloadAgain {
    if (_req) return;
    _adding = TX(@"Getting the web engine…");
    [self msb_rebuild];
    __weak MSBWebAppsController *ws = self;
    _stateTick = [NSTimer scheduledTimerWithTimeInterval:0.5 repeats:YES block:^(NSTimer *t) { MSBWebAppsController *s = ws; if (!s) { [t invalidate]; return; } [s msb_refreshEngineRow]; }];
    _req = [MSBWARequest send:@"engine" args:@{ @"do": @"get" } done:^(NSString *line) {
        MSBWebAppsController *s = ws;
        if (!s) return;
        s->_req = nil; s->_adding = nil;
        [s->_stateTick invalidate]; s->_stateTick = nil;
        [s msb_rebuild];
        if (![s msb_sayNotUpdated:line] && ![line hasPrefix:@"ok"] && s.view.window)
            MSBWAAlert(s, TX(@"The web engine can't be downloaded"), [MSBWAErrorText(line) stringByAppendingFormat:@"\n\n%@", MSBDWebEngineWhyLine()]);
    }];
}
- (void)dealloc { [_req cancel]; [_linksReq cancel]; [_stateTick invalidate]; }
@end
#endif
