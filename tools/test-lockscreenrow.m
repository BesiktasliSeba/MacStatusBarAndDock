// test-lockscreenrow.m -- Mac logic test for the Mac Lock Screen own Settings row and page (1.8.9.5):
//  1. Sidebar anchor (common/MainListRows.h MSBDMLLockScreenAnchor): directly above iPadOS's Home Screen row across 15/16/17, fallbacks, idempotency;
//  2. Plist migration (Root.plist & MacLockScreen.plist): every Lock Screen setting preserved with unchanged domain/key/default/notification;
//  3. Icon assets (lockscreen@2x.png 58x58, lockscreen@3x.png 87x87): valid squircle alpha mask and non-empty rendered pixels;
//  4. Search index, visibility rules, and URL routing (TweakIndex.h, OwnPageRows.h, SettingsRoot.h).
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <ImageIO/ImageIO.h>
#include MAINLIST_HEADER
#include SETTINGSROOT_HEADER
#import "../common/TweakIndex.h"
#include OWNPAGEROWS_HEADER

static int gChecks = 0, gFails = 0;
static void Check(BOOL ok, NSString *what) {
    gChecks++;
    if (!ok) {
        gFails++;
        printf("FAIL  %s\n", what.UTF8String);
    }
}

static NSArray *Ids(NSString *s) {
    NSMutableArray *o = [NSMutableArray array];
    for (NSString *p in [s componentsSeparatedByString:@" "]) {
        if (!p.length) continue;
        [o addObject:[p isEqualToString:@"-"] ? [NSNull null] : p];
    }
    return o;
}

static void CheckIcon(NSString *path, size_t wantSize, NSString *label) {
    NSURL *url = [NSURL fileURLWithPath:path];
    CGImageSourceRef src = CGImageSourceCreateWithURL((__bridge CFURLRef)url, NULL);
    CGImageRef img = src ? CGImageSourceCreateImageAtIndex(src, 0, NULL) : NULL;
    if (src) CFRelease(src);
    Check(img != NULL, [NSString stringWithFormat:@"%@: decodes as PNG", label]);
    if (!img) return;
    size_t w = CGImageGetWidth(img), h = CGImageGetHeight(img);
    Check(w == wantSize && h == wantSize, [NSString stringWithFormat:@"%@: %zux%zu == %zux%zu", label, w, h, wantSize, wantSize]);

    uint8_t *px = calloc(w * h * 4, 1);
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(px, w, h, 8, w * 4, cs, kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    CGContextDrawImage(ctx, CGRectMake(0, 0, w, h), img);
    CGContextRelease(ctx);
    CGColorSpaceRelease(cs);
    CGImageRelease(img);

    uint8_t cornerA = px[3];
    size_t mid = ((h / 2) * w + (w / 2)) * 4;
    uint8_t midA = px[mid + 3];
    BOOL varied = NO;
    for (size_t i = 0; i < w * h; i++) {
        if (px[i * 4 + 3] == 255 && (px[i * 4] != px[mid] || px[i * 4 + 1] != px[mid + 1])) { varied = YES; break; }
    }
    free(px);
    Check(cornerA == 0 && midA == 255 && varied, [NSString stringWithFormat:@"%@: transparent squircle corner, opaque varied interior", label]);
}

int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc < 3) {
            fprintf(stderr, "usage: test-lockscreenrow <status bar Resources> <dock Resources>\n");
            return 2;
        }
        NSString *sbRes = @(argv[1]), *dockRes = @(argv[2]);

        // 1. Sidebar placement across iPadOS 15, 16, 17, plus fallbacks & unread Apple Account row
        NSArray *m15 = Ids(@"PRIMARY_APPLE_ACCOUNT_GROUP - GENERAL_GROUP General MAC_STATUS_BAR MAC_DESKTOP MAC_WINDOWS DOCK_MAGNIFICATION ControlCenter DISPLAY HOME_SCREEN_DOCK MAC_SETTINGS_ACCESSIBILITY_GROUP ACCESSIBILITY");
        NSInteger at15 = MSBDMLLockScreenAnchor(m15);
        Check(at15 != NSNotFound && [m15[(NSUInteger)at15] isEqual:@"HOME_SCREEN_DOCK"] && [m15[(NSUInteger)at15 - 1] isEqual:@"DISPLAY"],
              @"15/16 sidebar: directly above HOME_SCREEN_DOCK in the Display/Home Screen group");

        NSArray *s17 = Ids(@"PRIMARY_APPLE_ACCOUNT_GROUP - GENERAL_GROUP General MAC_STATUS_BAR MAC_DESKTOP MAC_WINDOWS DOCK_MAGNIFICATION ControlCenter DISPLAY HOME_SCREEN com.apple.MultitaskingAndGesturesSettings MAC_SETTINGS_ACCESSIBILITY_GROUP ACCESSIBILITY");
        NSInteger at17 = MSBDMLLockScreenAnchor(s17);
        Check(at17 != NSNotFound && [s17[(NSUInteger)at17] isEqual:@"HOME_SCREEN"] && [s17[(NSUInteger)at17 - 1] isEqual:@"DISPLAY"],
              @"17 sidebar: directly above HOME_SCREEN in the Display/Home Screen group");

        NSMutableArray *after17 = [s17 mutableCopy];
        [after17 insertObject:@"MAC_LOCK_SCREEN" atIndex:(NSUInteger)at17];
        Check(MSBDMLLockScreenAnchor(after17) == NSNotFound, @"idempotent once MAC_LOCK_SCREEN is in the sidebar");

        NSArray *altHS = Ids(@"General DISPLAY com.apple.homescreensettings ACCESSIBILITY");
        Check(MSBDMLLockScreenAnchor(altHS) == 2, @"case-insensitive com.apple.HomeScreenSettings match");

        NSArray *noHS = Ids(@"General ControlCenter DISPLAY Wallpaper ACCESSIBILITY");
        Check(MSBDMLLockScreenAnchor(noHS) == 3, @"missing Home Screen row: right after DISPLAY in the same group");

        NSArray *onlyAcc = Ids(@"MAC_SETTINGS_ACCESSIBILITY_GROUP ACCESSIBILITY");
        Check(MSBDMLLockScreenAnchor(onlyAcc) == 0, @"fallback stays in front of MAC_SETTINGS_ACCESSIBILITY_GROUP");

        // 2. Plist migration & complete setting preservation
        NSDictionary *rootPlist = [NSDictionary dictionaryWithContentsOfFile:[sbRes stringByAppendingPathComponent:@"Root.plist"]];
        NSDictionary *mlsPlist = [NSDictionary dictionaryWithContentsOfFile:[sbRes stringByAppendingPathComponent:@"MacLockScreen.plist"]];
        Check([rootPlist[@"items"] isKindOfClass:[NSArray class]] && [mlsPlist[@"items"] isKindOfClass:[NSArray class]], @"Root.plist and MacLockScreen.plist load");
        Check([mlsPlist[@"title"] isEqualToString:@"Lock Screen"], @"MacLockScreen.plist title is Lock Screen");

        BOOL rootLeak = NO;
        for (NSDictionary *it in rootPlist[@"items"]) {
            NSString *ident = it[@"id"], *key = it[@"key"];
            if ([ident isEqualToString:@"LOCK_GROUP"] || [ident isEqualToString:@"MAC_LOCK_SCREEN"] ||
                [key isEqualToString:@"hideStatusBar"] || [key isEqualToString:@"skipLockAfterRespring"]) {
                rootLeak = YES;
            }
        }
        Check(!rootLeak, @"Root.plist no longer duplicates LOCK_GROUP, MAC_LOCK_SCREEN, hideStatusBar, or skipLockAfterRespring");

        NSMutableDictionary<NSString *, NSDictionary *> *byID = [NSMutableDictionary dictionary];
        for (NSDictionary *it in mlsPlist[@"items"]) if ([it[@"id"] isKindOfClass:[NSString class]]) byID[it[@"id"]] = it;

        NSArray *wantIDs = @[@"MLS_MASTER_GROUP", @"MLS_ENABLED", @"MLS_STYLE_GROUP", @"MLS_CLOCK", @"MLS_BACKGROUND",
                             @"MLS_CARDS_GROUP", @"MLS_CARDS", @"MLS_PAIR_GROUP", @"MLS_PAIR", @"MLS_USER_GROUP", @"MLS_USER",
                             @"MLS_PICTURE", @"MLS_PICK", @"MLS_NAME", @"MLS_MESSAGE_GROUP", @"MLS_SHOW_MESSAGE", @"MLS_MESSAGE",
                             @"LOCK_GROUP", @"HIDE_LOCK_STATUS_BAR", @"SKIP_LOCK_AFTER_RESPRING"];
        for (NSString *wid in wantIDs) Check(byID[wid] != nil, [NSString stringWithFormat:@"MacLockScreen.plist has %@", wid]);
        Check([byID[@"MLS_ENABLED"][@"label"] isEqualToString:@"Mac Lock Screen"], @"MLS_ENABLED master switch keeps label Mac Lock Screen");

        // 1.8.9.5 HOLD (MLS_GROUP_NOTIFS_SHIPPED 0, common/MacLockScreen.h): no Group Notifications by App row and no words about it on the page
        BOOL gnShown = byID[@"MLS_GROUP_NOTIFS"] != nil;
        for (NSDictionary *it in mlsPlist[@"items"])
            if ([it[@"key"] isEqual:@"groupNotifications"] || [[NSString stringWithFormat:@"%@ %@", it[@"label"] ?: @"", it[@"footerText"] ?: @""] containsString:@"Group Notifications"]) gnShown = YES;
        Check(!gnShown, @"1.8.9.5 hold: MacLockScreen.plist has no Group Notifications by App row, key or footer words");

        NSDictionary *hideRow = byID[@"HIDE_LOCK_STATUS_BAR"];
        Check([hideRow[@"defaults"] isEqual:@"com.besiktasliseba.maclockstatusbar"] &&
              [hideRow[@"key"] isEqual:@"hideStatusBar"] &&
              [hideRow[@"default"] isEqual:@NO] &&
              [hideRow[@"PostNotification"] isEqual:@"com.besiktasliseba.maclockstatusbar/prefsChanged"],
              @"Hide Status Bar on Lock Screen keeps exact domain, key, default, and notification");

        NSDictionary *skipRow = byID[@"SKIP_LOCK_AFTER_RESPRING"];
        Check([skipRow[@"defaults"] isEqual:@"com.besiktasliseba.macstatusbar"] &&
              [skipRow[@"key"] isEqual:@"skipLockAfterRespring"] &&
              [skipRow[@"default"] isEqual:@NO] &&
              [skipRow[@"PostNotification"] isEqual:@"com.besiktasliseba.macstatusbar/prefsChanged"],
              @"Skip Lock Screen After Respring keeps exact domain, key, default, and notification");

        // 3. Icon files
        CheckIcon([sbRes stringByAppendingPathComponent:@"lockscreen@2x.png"], 58, @"lockscreen@2x.png");
        CheckIcon([sbRes stringByAppendingPathComponent:@"lockscreen@3x.png"], 87, @"lockscreen@3x.png");

        // 4. TweakIndex, OwnPageRows, and SettingsRoot URL routing
        MTIConfig *c = [MTIConfig new];
        c.plDirs = @[]; c.bundleDirs = @[]; c.supportDir = @"/nonexistent"; c.languages = @[@"en-US"]; c.cfVersion = 1953.1;
        c.own = @[@{@"id": @"MAC_STATUS_BAR", @"title": @"Status Bar", @"bundle": sbRes},
                  @{@"id": @"MAC_DESKTOP", @"title": @"Desktop", @"bundle": sbRes, @"plist": @"Desktop", @"icon": @"desktop"},
                  @{@"id": @"MAC_WINDOWS", @"title": @"Windows & Multitasking", @"bundle": sbRes, @"plist": @"Windows", @"icon": @"windows"},
                  @{@"id": @"MAC_LOCK_SCREEN", @"title": @"Lock Screen", @"bundle": sbRes, @"plist": @"MacLockScreen", @"icon": @"lockscreen"},
                  @{@"id": @"DOCK_MAGNIFICATION", @"title": @"Dock", @"bundle": dockRes}];
        NSArray<MTIEntry *> *all = MTIBuild(c);
        MTIEntry *paneEntry = nil, *hideEntry = nil, *skipEntry = nil, *clockEntry = nil, *gnEntry = nil;
        for (MTIEntry *e in all) {
            if ([e.paneID isEqualToString:@"MAC_LOCK_SCREEN"] && e.depth == 1) paneEntry = e;
            if ([e.paneID isEqualToString:@"MAC_LOCK_SCREEN"] && [e.title isEqualToString:@"Hide Status Bar on Lock Screen"]) hideEntry = e;
            if ([e.paneID isEqualToString:@"MAC_LOCK_SCREEN"] && [e.title isEqualToString:@"Skip Lock Screen After Respring"]) skipEntry = e;
            if ([e.paneID isEqualToString:@"MAC_LOCK_SCREEN"] && [e.title isEqualToString:@"Clock Style"]) clockEntry = e;
            if ([e.paneID isEqualToString:@"MAC_LOCK_SCREEN"] && [e.title isEqualToString:@"Group Notifications by App"]) gnEntry = e;
        }
        Check(paneEntry && [paneEntry.title isEqualToString:@"Lock Screen"] && [paneEntry.iconPath hasSuffix:@"lockscreen@3x.png"], @"TweakIndex finds Lock Screen page and lockscreen@3x.png");
        Check([MTIMatch(all, @"lock screen", 10) containsObject:paneEntry], @"Settings search for Lock Screen finds the Lock Screen page");
        Check(hideEntry && [MTIPrefsURL(hideEntry.uid) isEqualToString:@"prefs:root=MAC_LOCK_SCREEN#HIDE_LOCK_STATUS_BAR"], @"TweakIndex URL for Hide Status Bar on Lock Screen");
        Check(skipEntry && [MTIPrefsURL(skipEntry.uid) isEqualToString:@"prefs:root=MAC_LOCK_SCREEN#SKIP_LOCK_AFTER_RESPRING"], @"TweakIndex URL for Skip Lock Screen After Respring");
        Check(clockEntry && [MTIPrefsURL(clockEntry.uid) isEqualToString:@"prefs:root=MAC_LOCK_SCREEN#MLS_CLOCK"], @"TweakIndex URL for Clock Style");
        BOOL gnFound = gnEntry != nil;
        for (MTIEntry *e in all) if ([e.title containsString:@"Group Notifications"]) gnFound = YES;
        Check(!gnFound, @"1.8.9.5 hold: the Settings search has no Group Notifications by App entry");

        MSBDOwnPages st = {0}; st.barLine = st.dockLine = YES;
        Check([MSBDOwnRowsShown(all, st) containsObject:hideEntry] && [MSBDOwnRowsShown(all, st) containsObject:clockEntry], @"OwnPageRows shows Mac Lock Screen rows when MacStatusBar is on");
        st.stockBar = YES;
        Check([MSBDOwnRowsShown(all, st) containsObject:hideEntry] && [MSBDOwnRowsShown(all, st) containsObject:clockEntry], @"OwnPageRows keeps Mac Lock Screen rows with Stock Status Bar");
        st.barLine = NO;
        Check(![MSBDOwnRowsShown(all, st) containsObject:hideEntry] && ![MSBDOwnRowsShown(all, st) containsObject:clockEntry] && [MSBDOwnRowsShown(all, st) containsObject:paneEntry],
              @"OwnPageRows hides Mac Lock Screen child rows when MacStatusBar is off, keeping the page entry");

        Check([MSBDSettingsLinkForRoot(@"prefs:root=MAC_LOCK_SCREEN", NO) isEqualToString:@"prefs:root=MAC_LOCK_SCREEN"] &&
              [MSBDSettingsLinkForRoot(@"prefs:root=MAC_LOCK_SCREEN", YES) isEqualToString:@"prefs:root=General&path=MAC_LOCK_SCREEN"] &&
              [MSBDSettingsLinkForRoot(@"prefs:root=MAC_STATUS_BAR&path=MAC_LOCK_SCREEN", NO) isEqualToString:@"prefs:root=MAC_LOCK_SCREEN"] &&
              [MSBDSettingsLinkForRoot(@"prefs:root=MAC_STATUS_BAR&path=MAC_LOCK_SCREEN", YES) isEqualToString:@"prefs:root=General&path=MAC_LOCK_SCREEN"] &&
              [MSBDSettingsLinkForRoot(@"prefs:root=MAC_STATUS_BAR#Hide%20Status%20Bar%20on%20Lock%20Screen", YES) isEqualToString:@"prefs:root=General&path=MAC_LOCK_SCREEN#Hide%20Status%20Bar%20on%20Lock%20Screen"],
              @"SettingsRoot routes MAC_LOCK_SCREEN on 15-17 and 18 and redirects old Status Bar links");

        printf("test-lockscreenrow: %d/%d checks passed\n", gChecks - gFails, gChecks);
        return gFails ? 1 : 0;
    }
}
