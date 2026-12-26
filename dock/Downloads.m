// Downloads.m -- a Downloads stack in the Dock, like macOS.
//
// A folder icon sits in the Dock right before the App Library icon (Tweak.x reserves the slot in the Dock's layout numbers
// and calls DMDownloadsAttach with its rectangle). Tapping it opens a panel above the Dock with the most recent downloads.
//
// Where downloads live (found on the device):
//   Safari:   /var/mobile/Library/Mobile Documents/com~apple~CloudDocs/Downloads   (iCloud Drive > Downloads)
//   Browsers: <the app's data container>/Documents/Downloads   (Reynard does this; the container path changes when the app
//             is reinstalled, so it is asked from LaunchServices every time)
// SpringBoard is not sandboxed, so it can read all of these directly.
//
// Opening a download: Safari's are opened in Files (its own quick look), the other browsers' with Filza, because Files
// cannot see another app's container. The panel's footer also has a button per browser that opens its folder.

#import <UIKit/UIKit.h>
#import <ImageIO/ImageIO.h>
#import <AVFoundation/AVFoundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <stdio.h>
#import <sys/stat.h>
#import <notify.h>
#import <unistd.h>
#import <dirent.h>
#import <dlfcn.h>
#import "../common/GuidedAccess.h"   // (MSBDGuidedAccessActive: no panel while a Guided Access session keeps the iPad in one app, 1.3.7)
#import "../common/AXText.h"         // (MSBDAXJoin: a row read as one element, 1.3.7)
#include "../common/Composing.h"   // (an input method's own keys)
#import "../common/FocusLock.h"      // (MSBDFocusLock: SpringBoard holds the keyboard focus while the panel is open, so Esc reaches it -- 15-18)
#include "../common/DockSide.h"   // (Settings > Dock > Position: the panel beside the Dock)
#include "../common/HiddenApps.h"   // (D54: apps hidden with Face ID)
#import "../common/MenuArrow.h"      // (the Mac's arrow under the panel, pointing at the stack: 1.7.5 item 5)
#include "../statusbar/KeyboardDock.h"   // (MSBDKeyboardPanelFrame: the keyboard in whichever space shows one -- 1.8.2.2)

@interface UIWindow (DMPrivateDL)
+ (NSArray *)allWindowsIncludingInternalWindows:(BOOL)internal onlyVisibleWindows:(BOOL)visible;
@end

#import "DMLog.h"
#import "../common/ReduceMotion.h"   // (Reduce Motion: the panel fades instead of popping up)
#import "../common/SettingsRoot.h"   // (MSBDSettingsLink: "Downloads From..." where Settings' root list has our Dock page -- iPadOS 18: in General)
// With the Mac pointer (Settings > Pointer > Pointer Style: Mac, the default) the Dock's icons don't lift under the pointer, as SpringBoard's own icons
// (StatusBar.x MacPointerIcons): iPadOS draws its pointer under a lifted icon, and the arrow went under it. iPadOS's pointer: the lift as before.
// (and while the Mac pointer stands down for another pointer tweak: then the pointer is iPadOS's -- common/MacPointerActive.h, logic test W5)
#import "../common/MacPointerActive.h"
#import "DMIconTheme.h"   // (1.7.5 item 7: the folder as an app icon of its own, com.besiktasliseba.macstatusbar.downloads, that an icon theme can change)
#include "../common/StandardRenderer.h"
#include "../common/MemoryPressure.h"
#include "../common/DownloadsStackStyle.h"   // (Stack Style: the tweak's own or the Mac's fan / grid; its plain-C rules)
#include "../statusbar/MacFolder.h"          // (Stack Style: a folder in the Mac style's fan, grid and pile is the macOS folder Finder and the desktop draw)
static BOOL DMDockIconLift(void) { return MSBDIPadPointerEffects(); }
// Stack Style: Settings > Dock > Downloads > Stack Style -- the tweak's own stack (default) or a Mac one. Read with the Dock's other settings
// (Dock.x DMLoadPrefs -> DMDownloadsSetStyle), so a change is live: an open stack closes, the Dock icon is drawn again.
// The hold switch MSBD_DL_STYLE_SHIPPED (common/DownloadsStackStyle.h; 0 in 1.8.9.5, 1 again in 1.8.9.6): at 0 the style stays the tweak's own whatever
// is stored, and the Mac style's three entry points (the fan or grid from -presentItems:, the pile in -dm_layoutPile, the pile following the warm list)
// test the constant.
static int gDLStyle = MSBD_DL_STYLE_TWEAK;
#define DM_FEATURE_MARK(name) do { static const char *const dmFeatureMark = "msbd-feature:" name; __asm__ volatile("" :: "r"(dmFeatureMark)); } while (0)   // (release-build feature marker, see statusbar/StatusBar.x)

#pragma mark - model

@interface DMDownload : NSObject
@property (nonatomic, strong) NSURL *url;
@property (nonatomic, copy) NSString *source;
@property (nonatomic, strong) NSDate *date;      // (Date Added, else Date Created, else Date Modified: DMDownloadDate -- the order and the age shown)
@property (nonatomic, strong) NSDate *modified;  // (Date Modified: a thumbnail is of the content, so it is kept by this one)
@property (nonatomic) long long size;
@property (nonatomic) BOOL directory;
@property (nonatomic) BOOL viaFiles;   // open with Files (Safari) rather than Filza
@property (nonatomic, copy) NSString *folded;   // (search) the name without case, accents or width, made once off the main thread
// Download progress (1.8.9.3): active / temporary in-progress download fields (pure Foundation/C types so test-downloadsstack.sh builds without UIKit)
@property (nonatomic) BOOL active;
@property (nonatomic) BOOL cancellable;
@property (nonatomic) BOOL indeterminate;
@property (nonatomic) double progress;
@property (nonatomic) long long totalBytes;
@property (nonatomic, copy) NSString *activeKey;
@property (nonatomic, strong) id activeEntry;
@end
@implementation DMDownload
@end

@interface DMDownloadSource : NSObject
@property (nonatomic, copy) NSString *name;
@property (nonatomic, strong) NSURL *folder;
@property (nonatomic) BOOL viaFiles;
@end
@implementation DMDownloadSource
@end

// The order (1.8.8.1, KT 21 Nov: "the newest downloaded item should come to the bottom"): a Mac's Downloads stack is sorted by Date Added, its
// default -- when the item came into the folder --, so what came last sits next to the stack, whatever dates the file itself carries. The stack read
// the Date Modified (else Date Created), and an item that keeps an older date went in among the old ones, not to the bottom: AirDropped or saved to
// Files, moved in from Finder or dropped on the stack (a move keeps the file's dates), a browser that dates a file as its server does. APFS keeps
// the date an item came into its folder (NSURLAddedToDirectoryDateKey; a rename in place keeps it, as on a Mac); a volume that has none gives the
// Date Created, then the Date Modified. Read by every listing here (DMScan, DMSearchIndex); tools/test-downloadsstack.sh runs them on the Mac.
static NSArray<NSURLResourceKey> *DMDownloadKeys(NSArray<NSURLResourceKey> *more) {
    return [@[NSURLAddedToDirectoryDateKey, NSURLCreationDateKey, NSURLContentModificationDateKey] arrayByAddingObjectsFromArray:more ?: @[]];
}
static NSDate *DMDownloadDate(NSDictionary<NSURLResourceKey, id> *v) {
    for (NSURLResourceKey k in @[NSURLAddedToDirectoryDateKey, NSURLCreationDateKey, NSURLContentModificationDateKey]) { id d = v[k]; if ([d isKindOfClass:[NSDate class]]) return d; }
    return [NSDate distantPast];
}
// Newest first (the panel shows the first one at the bottom, next to the stack: DMDownloadRowTop); the same date by name, so the order never
// depends on the order a folder lists its items in.
static NSComparisonResult DMDownloadNewerFirst(DMDownload *a, DMDownload *b) {
    NSComparisonResult r = [b.date compare:a.date];
    return r != NSOrderedSame ? r : [a.url.lastPathComponent localizedStandardCompare:b.url.lastPathComponent];
}
// Where item k of n (k 0 the newest) sits in the panel's list, from its top: the newest at the bottom, next to the stack, the older ones above it, as a
// Mac's Downloads stack fans out of the Dock.
static CGFloat DMDownloadRowTop(NSUInteger k, NSUInteger n, CGFloat rowH) { return k < n ? (CGFloat)(n - 1 - k) * rowH : 0.0; }

// Browsers that keep their downloads in Documents/Downloads of their own container. Only the ones that are installed count.
static NSArray<NSArray<NSString *> *> *DMBrowserList(void) {
    return @[ @[@"com.minh-ton.Reynard", @"Reynard"], @[@"org.mozilla.ios.Firefox", @"Firefox"], @[@"com.google.chrome.ios", @"Chrome"],
              @[@"com.brave.ios.browser", @"Brave"], @[@"com.microsoft.msedge", @"Edge"], @[@"com.opera.OperaTouch", @"Opera"],
              @[@"com.duckduckgo.mobile.ios", @"DuckDuckGo"] ];
}

static NSURL *DMDataContainer(NSString *bundleID) {
    Class proxyClass = NSClassFromString(@"LSApplicationProxy");
    SEL make = NSSelectorFromString(@"applicationProxyForIdentifier:");
    if (!proxyClass || ![(id)proxyClass respondsToSelector:make]) return nil;
    id proxy = ((id (*)(id, SEL, id))objc_msgSend)((id)proxyClass, make, bundleID);
    id url = [proxy respondsToSelector:NSSelectorFromString(@"dataContainerURL")] ? [proxy valueForKey:@"dataContainerURL"] : nil;
    return [url isKindOfClass:[NSURL class]] ? url : nil;
}

#pragma mark - keeping the Dock forward on purpose (abandoned — see below)

// SBFloatingDockController's private "_addFloatingDockBehaviorAssertion:withCompletion:" is NOT used any more, for good. Tried twice
// tonight: a reckless probe (create-and-discard 11 instances in a loop) crashed SpringBoard in objc_release during autorelease pool
// drain; a careful, single-held-instance, properly paired add/remove usage — the add call worked cleanly and visibly held the Dock
// forward with no crash — still crashed SpringBoard on the REMOVE call, in objc_retain, EXC_BAD_ACCESS, and put the device into jailbreak
// Safe Mode a second time. A class whose ADD half works safely and whose REMOVE half crashes is not something to keep chasing live on a
// daily-driver device — there is no way to tell from the outside what invariant this private, undocumented class actually needs that our
// usage was violating. DMAcquireDockVisibility/DMReleaseDockVisibility (and DMFloatingDockController) are gone. If this is revisited, it
// needs a real disassembly of SBFloatingDockController's remove method, not another guess from a live device.

#define DM_DOMAIN CFSTR("com.besiktasliseba.dockmagnification")

static NSString *DMAppName(NSString *bundleID) {
    Class proxyClass = NSClassFromString(@"LSApplicationProxy");
    SEL make = NSSelectorFromString(@"applicationProxyForIdentifier:");
    id proxy = (proxyClass && [(id)proxyClass respondsToSelector:make]) ? ((id (*)(id, SEL, id))objc_msgSend)((id)proxyClass, make, bundleID) : nil;
    id name = [proxy respondsToSelector:NSSelectorFromString(@"localizedName")] ? [proxy valueForKey:@"localizedName"] : nil;
    if ([name isKindOfClass:[NSString class]] && [name length]) return name;
    for (NSArray<NSString *> *b in DMBrowserList()) if ([b[0] isEqualToString:bundleID]) return b[1];
    return bundleID.pathExtension.length ? bundleID.pathExtension : bundleID;
}

// The folder an app keeps its downloads in: Documents/Downloads, or its Documents folder when it has no such folder.
static NSURL *DMDownloadFolder(NSString *bundleID) {
    NSURL *container = DMDataContainer(bundleID);
    if (!container) return nil;
    NSURL *documents = [container URLByAppendingPathComponent:@"Documents" isDirectory:YES];
    NSURL *downloads = [documents URLByAppendingPathComponent:@"Downloads" isDirectory:YES];
    BOOL isDir = NO;
    if ([[NSFileManager defaultManager] fileExistsAtPath:downloads.path isDirectory:&isDir] && isDir) return downloads;
    if ([[NSFileManager defaultManager] fileExistsAtPath:documents.path isDirectory:&isDir] && isDir) return documents;
    return nil;
}

// Settings > Dock > Downloads From. `downloadApps` is an array of bundle ids written by the AltList picker. First time (nothing
// stored yet) it is filled with the known browsers that are installed and have a Downloads folder, so the picker starts ticked. None has one yet: nothing
// is stored (1.9.5) -- up to 1.9.4 the empty list was, as if it had been chosen, and the downloads of a browser used later never appeared in the stack.
static NSArray<NSString *> *DMChosenApps(void) {
    CFPreferencesAppSynchronize(DM_DOMAIN);
    CFPropertyListRef raw = CFPreferencesCopyValue(CFSTR("downloadApps"), DM_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    id stored = raw ? CFBridgingRelease(raw) : nil;
    // (that empty list is still there after an update: once, at the first look of a version that knows better, an empty one counts as not chosen yet.
    //  From then on none is a choice. Whoever had unticked every app by hand gets the installed browsers ticked again, that one time)
    CFPropertyListRef looked = CFPreferencesCopyValue(CFSTR("downloadAppsLooked"), DM_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (looked) CFRelease(looked);
    else {
        if ([stored isKindOfClass:[NSArray class]] && ![stored count]) {
            stored = nil;
            CFPreferencesSetValue(CFSTR("downloadApps"), NULL, DM_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        }
        CFPreferencesSetValue(CFSTR("downloadAppsLooked"), kCFBooleanTrue, DM_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        CFPreferencesSynchronize(DM_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    }
    if ([stored isKindOfClass:[NSArray class]]) return stored;
    NSMutableArray *seed = [NSMutableArray array];
    for (NSArray<NSString *> *b in DMBrowserList()) {
        NSURL *container = DMDataContainer(b[0]);
        if (!container) continue;
        BOOL isDir = NO;
        NSURL *dir = [[container URLByAppendingPathComponent:@"Documents" isDirectory:YES] URLByAppendingPathComponent:@"Downloads" isDirectory:YES];
        if ([[NSFileManager defaultManager] fileExistsAtPath:dir.path isDirectory:&isDir] && isDir) [seed addObject:b[0]];
    }
    if (!seed.count) return seed;   // (looked up again at the next use; a choice of none is stored by the picker, and counts)
    CFPreferencesSetValue(CFSTR("downloadApps"), (__bridge CFPropertyListRef)seed, DM_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    CFPreferencesSynchronize(DM_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    DMLog([NSString stringWithFormat:@"[downloads] seeded the app choice with %@", seed]);
    return seed;
}

static NSArray<DMDownloadSource *> *DMSources(void) {
    NSMutableArray *sources = [NSMutableArray array];
    BOOL includeSafari = YES;
    // (Downloads From's rows post nothing: they are read here, at each use -- the Safari row read fresh too, as the apps' list below is: it was read
    //  before that synchronised the domain, so a change came one use late. Sweep of the Dock page, 1.8.4.1 item 2)
    CFPreferencesAppSynchronize(DM_DOMAIN);
    CFPropertyListRef s = CFPreferencesCopyValue(CFSTR("downloadsSafari"), DM_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (s) { if (CFGetTypeID(s) == CFBooleanGetTypeID()) includeSafari = CFBooleanGetValue(s); CFRelease(s); }
    if (includeSafari) {
        DMDownloadSource *safari = [DMDownloadSource new];
        safari.name = @"Safari";
        safari.folder = [NSURL fileURLWithPath:@"/var/mobile/Library/Mobile Documents/com~apple~CloudDocs/Downloads" isDirectory:YES];
        safari.viaFiles = YES;
        [sources addObject:safari];
        // Also include On My iPad > Downloads when Safari/Files saved items there
        // (not there yet, early after a boot or before Files was ever opened: looked for again after 30 s. Up to 1.9.5.2 not before the next respring, 708)
        static NSString *found = nil; static CFAbsoluteTime triedAt; static os_unfair_lock foundLock = OS_UNFAIR_LOCK_INIT;
        os_unfair_lock_lock(&foundLock);
        CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
        if (!found && (triedAt <= 0 || fabs(now - triedAt) >= 30.0)) {
            triedAt = now;
            NSString *root = @"/var/mobile/Containers/Shared/AppGroup";
            for (NSString *uuid in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:root error:nil]) {
                NSString *dir = [root stringByAppendingPathComponent:uuid];
                NSDictionary *meta = [NSDictionary dictionaryWithContentsOfFile:[dir stringByAppendingPathComponent:@".com.apple.mobile_container_manager.metadata.plist"]];
                if ([meta[@"MCMMetadataIdentifier"] isEqual:@"group.com.apple.FileProvider.LocalStorage"]) {
                    found = [[dir stringByAppendingPathComponent:@"File Provider Storage"] stringByAppendingPathComponent:@"Downloads"];
                    break;
                }
            }
        }
        NSString *localDL = found;
        os_unfair_lock_unlock(&foundLock);
        if (localDL.length) {
            DIR *ld = opendir(localDL.fileSystemRepresentation);
            BOOL hasVisible = NO;
            if (ld) {
                struct dirent *de;
                while ((de = readdir(ld)) != NULL) { if (de->d_name[0] != '.') { hasVisible = YES; break; } }
                closedir(ld);
            }
            if (hasVisible) {
                DMDownloadSource *onPad = [DMDownloadSource new];
                onPad.name = @"On My iPad";
                onPad.folder = [NSURL fileURLWithPath:localDL isDirectory:YES];
                onPad.viaFiles = YES;
                [sources addObject:onPad];
            }
        }
    }
    NSMutableArray<DMDownloadSource *> *apps = [NSMutableArray array];
    for (NSString *bundleID in DMChosenApps()) {
        if (![bundleID isKindOfClass:[NSString class]] || [MSBDSystemHiddenApps() containsObject:bundleID]) continue;   // (D54: a hidden app's downloads are not shown, nor its name)
        NSURL *dir = DMDownloadFolder(bundleID);
        if (!dir) continue;   // not installed, or nothing to read
        DMDownloadSource *src = [DMDownloadSource new];
        src.name = DMAppName(bundleID); src.folder = dir; src.viaFiles = NO;
        [apps addObject:src];
    }
    [apps sortUsingComparator:^NSComparisonResult(DMDownloadSource *a, DMDownloadSource *b) { return [a.name localizedCaseInsensitiveCompare:b.name]; }];
    [sources addObjectsFromArray:apps];
    return sources;
}

// The newest items of every source, newest first (by Date Added, DMDownloadDate).
static NSArray<DMDownload *> *DMScan(NSArray<DMDownloadSource *> *sources, NSUInteger limit) {
    NSMutableArray<DMDownload *> *all = [NSMutableArray array];
    NSArray *keys = DMDownloadKeys(@[NSURLFileSizeKey, NSURLIsDirectoryKey]);
    for (DMDownloadSource *src in sources) {
        NSArray<NSURL *> *urls = [[NSFileManager defaultManager] contentsOfDirectoryAtURL:src.folder includingPropertiesForKeys:keys
                                                                                  options:NSDirectoryEnumerationSkipsHiddenFiles error:nil];
        NSMutableArray<DMDownload *> *mine = [NSMutableArray array];
        for (NSURL *u in urls) {
            NSString *ext = u.pathExtension.lowercaseString;
            if ([@[@"icloud", @"part", @"crdownload", @"download", @"tmp"] containsObject:ext]) continue;   // not finished / not on the device
            NSDictionary *v = [u resourceValuesForKeys:keys error:nil];
            DMDownload *d = [DMDownload new];
            d.url = u; d.source = src.name; d.viaFiles = src.viaFiles;
            d.date = DMDownloadDate(v); d.modified = v[NSURLContentModificationDateKey];
            d.size = [v[NSURLFileSizeKey] longLongValue];
            d.directory = [v[NSURLIsDirectoryKey] boolValue];
            [mine addObject:d];
        }
        [mine sortUsingComparator:^NSComparisonResult(DMDownload *a, DMDownload *b) { return DMDownloadNewerFirst(a, b); }];
        if (mine.count > limit) [mine removeObjectsInRange:NSMakeRange(limit, mine.count - limit)];
        [all addObjectsFromArray:mine];
    }
    [all sortUsingComparator:^NSComparisonResult(DMDownload *a, DMDownload *b) { return DMDownloadNewerFirst(a, b); }];
    if (all.count > limit) [all removeObjectsInRange:NSMakeRange(limit, all.count - limit)];
    return all;
}

// Search (the owner, 30 Sep): what the search field looks through -- every item of every source (not only the 40 newest the panel shows), and the
// items one level inside the folders there (a zip unpacked into a folder, a folder of downloads). No deeper: a big tree must not make the
// panel wait. Built off the main thread when the panel opens: the newest kSearchPerFolderCap items of each of the newest kSearchFolders
// folders, at most kSearchCap items in all, newest first; names are folded once here.
static const NSUInteger kSearchCap = 3000, kSearchPerFolderCap = 400, kSearchFolders = 100, kSearchReadCap = 5000, kSearchShown = 60;
static const CGFloat kSearchRowH = 48.0;   // (the search field's part of the footer, with its lines)
static NSString *DMFold(NSString *s) {
    return [s stringByFoldingWithOptions:NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch | NSWidthInsensitiveSearch locale:nil] ?: @"";
}
static NSArray<DMDownload *> *DMSearchIndex(NSArray<DMDownloadSource *> *sources) {
    NSMutableArray<DMDownload *> *all = [NSMutableArray array];
    NSArray *keys = DMDownloadKeys(@[NSURLFileSizeKey, NSURLIsDirectoryKey, NSURLIsPackageKey]);
    NSArray *partial = @[@"icloud", @"part", @"crdownload", @"download", @"tmp"];
    // one folder's items, the newest `cap` of them (the listing brings the dates along, so reading them all before choosing costs little)
    NSArray<DMDownload *> *(^read)(NSURL *, DMDownloadSource *, NSString *, NSUInteger) = ^NSArray<DMDownload *> *(NSURL *folder, DMDownloadSource *src, NSString *where, NSUInteger cap) {
        NSArray<NSURL *> *urls = [[NSFileManager defaultManager] contentsOfDirectoryAtURL:folder includingPropertiesForKeys:keys
                                                                                  options:NSDirectoryEnumerationSkipsHiddenFiles error:nil];
        if (urls.count > kSearchReadCap) urls = [urls subarrayWithRange:NSMakeRange(0, kSearchReadCap)];   // (a folder of many thousands: not all of it)
        NSMutableArray<DMDownload *> *mine = [NSMutableArray array];
        for (NSURL *u in urls) {
            if ([partial containsObject:u.pathExtension.lowercaseString]) continue;
            NSDictionary *v = [u resourceValuesForKeys:keys error:nil];
            DMDownload *d = [DMDownload new];
            d.url = u; d.source = where; d.viaFiles = src.viaFiles;
            d.date = DMDownloadDate(v); d.modified = v[NSURLContentModificationDateKey];
            d.size = [v[NSURLFileSizeKey] longLongValue];
            d.directory = [v[NSURLIsDirectoryKey] boolValue] && ![v[NSURLIsPackageKey] boolValue];
            [mine addObject:d];
        }
        [mine sortUsingComparator:^NSComparisonResult(DMDownload *x, DMDownload *y) { return DMDownloadNewerFirst(x, y); }];
        if (mine.count > cap) [mine removeObjectsInRange:NSMakeRange(cap, mine.count - cap)];
        for (DMDownload *d in mine) d.folded = DMFold(d.url.lastPathComponent);
        return mine;
    };
    for (DMDownloadSource *src in sources) {
        NSArray<DMDownload *> *top = read(src.folder, src, src.name, kSearchCap);
        [all addObjectsFromArray:top];
        NSUInteger folders = 0;
        for (DMDownload *dir in top) {   // (the newest folders first; ("Safari › Folder") names where a match is)
            if (!dir.directory || ++folders > kSearchFolders) continue;
            [all addObjectsFromArray:read(dir.url, src, [NSString stringWithFormat:@"%@ \u203A %@", src.name, dir.url.lastPathComponent], kSearchPerFolderCap)];
        }
    }
    [all sortUsingComparator:^NSComparisonResult(DMDownload *x, DMDownload *y) { return DMDownloadNewerFirst(x, y); }];
    if (all.count > kSearchCap) [all removeObjectsInRange:NSMakeRange(kSearchCap, all.count - kSearchCap)];
    return all;
}

// ---- Warm list (a cached open in 0 ms): the stack's list kept warm. The sources and their newest items are read in the
// background when a watched Downloads folder changes (the download progress vnode watch, DownloadProgress.h: an item came, went or was renamed -- not as a file
// grows), when the Dock's settings change (Downloads From's rows too: MSBD_DL_SOURCES_NOTIFY, 1.8.9.6), and once at the first layout; a tap then opens at
// once from them and reads the folders again behind the open stack (-dm_refreshOpenFromDisk), which updates in place what changed. The list keeps the
// Downloads From settings it was read with (gDLSnapKey): under other settings it never opens the stack -- a tap reads the folders first, so the first open
// after a Downloads From change shows the new sources' items in their own layout (1.8.9.5 held the Mac style for that). The Mac style's Dock icon piles
// its newest items from them (Stack Style Mac). Nothing runs at rest: no timer; one read at a time, one more if asked meanwhile.
static NSArray<DMDownloadSource *> *gDLSnapSources;   // (main thread)
static NSArray<DMDownload *> *gDLSnapItems;
static NSString *gDLSnapKey;   // (the Downloads From settings, and the hidden apps, the warm list was read with: DMDLSourcesKeyNow)
static BOOL gDLSnapReading, gDLSnapAgain, gDLSnapSoon, gDLSnapWanted = YES;
static void DMDLPileItemsChanged(void);
// Downloads From as one text: Safari's switch and the apps chosen ("-" never set; the apps in any order the same), from the values stored. Any thread.
static NSString *DMDLSourcesKeyFrom(id safari, id apps) {
    NSString *s = [safari isKindOfClass:[NSNumber class]] ? ([safari boolValue] ? @"1" : @"0") : @"-";
    NSString *a = @"-";
    if ([apps isKindOfClass:[NSArray class]]) {
        NSMutableArray<NSString *> *ids = [NSMutableArray array];
        for (id x in (NSArray *)apps) if ([x isKindOfClass:[NSString class]]) [ids addObject:x];
        a = [[ids sortedArrayUsingSelector:@selector(compare:)] componentsJoinedByString:@","];
    }
    return [NSString stringWithFormat:@"safari=%@ apps=%@", s, a];
}
static NSString *DMDLSourcesKeyNow(void) {   // (two settings read: about 0.1 ms, no file of the user's read)
    CFPreferencesAppSynchronize(DM_DOMAIN);
    id s = CFBridgingRelease(CFPreferencesCopyValue(CFSTR("downloadsSafari"), DM_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost));
    id a = CFBridgingRelease(CFPreferencesCopyValue(CFSTR("downloadApps"), DM_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost));
    // (an app hidden with Face ID since the list was read: its items are in it, and were shown until the read behind the open stack was done, 654)
    NSArray *hidden = [MSBDSystemHiddenApps().allObjects sortedArrayUsingSelector:@selector(compare:)];
    return hidden.count ? [DMDLSourcesKeyFrom(s, a) stringByAppendingFormat:@" hidden=%@", [hidden componentsJoinedByString:@","]] : DMDLSourcesKeyFrom(s, a);
}
// The stack's sources and items as a tap reads them (debug builds: a test's own folder only, or an empty stack -- never the user's downloads).
static NSArray<DMDownloadSource *> *DMDLStackSources(void) {
    NSArray<DMDownloadSource *> *sources = DMSources();
#if DEBUG
    {   // (test: the stack shows only a folder of the test's own made-up files, never the user's downloads: /tmp/dockmag-dlfolder holds its path, 1.8.8.1)
        NSString *f = [[NSString stringWithContentsOfFile:@"/tmp/dockmag-dlfolder" encoding:NSUTF8StringEncoding error:nil] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (f.length) { DMDownloadSource *t = [DMDownloadSource new]; t.name = @"Test"; t.folder = [NSURL fileURLWithPath:f isDirectory:YES]; sources = @[t]; }
    }
#endif
    return sources;
}
static NSArray<DMDownload *> *DMDLStackItems(NSArray<DMDownloadSource *> *sources) {
    NSArray<DMDownload *> *items = DMScan(sources, 40);
#if DEBUG
    if (access("/tmp/dockmag-empty", F_OK) == 0) items = @[];   // (test: the panel as it looks with no downloads)
#endif
    return items;
}
// The same list? (by place, date and size: a file replaced under its name counts as changed; the sources by their folders)
static BOOL DMDLSameItems(NSArray<DMDownload *> *a, NSArray<DMDownload *> *b) {
    if (a.count != b.count) return NO;
    for (NSUInteger i = 0; i < a.count; i++)
        if (![a[i].url.path isEqualToString:b[i].url.path ?: @""] || ![a[i].date isEqualToDate:b[i].date] || a[i].size != b[i].size) return NO;
    return YES;
}
static BOOL DMDLSameSources(NSArray<DMDownloadSource *> *a, NSArray<DMDownloadSource *> *b) {
    if (a.count != b.count) return NO;
    for (NSUInteger i = 0; i < a.count; i++) if (![a[i].folder.path isEqualToString:b[i].folder.path ?: @""] || ![a[i].name isEqualToString:b[i].name ?: @""]) return NO;
    return YES;
}
static BOOL gDLStackOpen;   // (a stack is open: set by -presentItems:..., cleared by -dismissAnimated:)
static void DMDLOpenStackFollows(NSArray<DMDownloadSource *> *sources, NSArray<DMDownload *> *items);
static void DMDLSnapshotSet(NSArray<DMDownloadSource *> *sources, NSArray<DMDownload *> *items, NSString *key) {
    BOOL same = gDLSnapItems && DMDLSameItems(gDLSnapItems, items);
    gDLSnapSources = sources; gDLSnapItems = items ?: @[]; gDLSnapKey = key;
    if (same) return;
    DMDLPileItemsChanged();
    if (gDLStackOpen) DMDLOpenStackFollows(sources, items ?: @[]);   // (an item came, went or finished while a stack is open: it shows it -- both styles)
}
static void DMDLSnapshotRefresh(void) {
    if (!gDLSnapWanted) return;
    if (gDLSnapReading) { gDLSnapAgain = YES; return; }
    gDLSnapReading = YES;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        NSString *key = DMDLSourcesKeyNow();   // (before the sources: a change meanwhile leaves the list unusable, never wrongly usable)
        NSArray<DMDownloadSource *> *sources = DMDLStackSources();
        NSArray<DMDownload *> *items = DMDLStackItems(sources);
        dispatch_async(dispatch_get_main_queue(), ^{
            gDLSnapReading = NO;
            DMDLSnapshotSet(sources, items, key);
            if (gDLSnapAgain) { gDLSnapAgain = NO; DMDLSnapshotRefresh(); }
        });
    });
}
// The warm list can open the stack now: it was read under the Downloads From settings there are now (1.8.9.6: else the first open showed the old
// sources' items in their layout until the read behind it). (Debug builds: not when a test's own folder -- or an empty stack -- was set since it
// was read, so a test never shows the user's downloads, not even for the moment before the read behind the open stack.)
static BOOL DMDLWarmUsable(void) {
    if (!gDLSnapItems || !gDLSnapSources || !gDLSnapKey) return NO;
    if (![gDLSnapKey isEqualToString:DMDLSourcesKeyNow()]) return NO;
#if DEBUG
    NSString *f = [[NSString stringWithContentsOfFile:@"/tmp/dockmag-dlfolder" encoding:NSUTF8StringEncoding error:nil] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    BOOL testNow = f.length > 0, testThen = gDLSnapSources.count == 1 && [gDLSnapSources.firstObject.name isEqualToString:@"Test"];
    if (testNow != testThen || (testNow && ![gDLSnapSources.firstObject.folder.path isEqualToString:f])) return NO;
    if (access("/tmp/dockmag-empty", F_OK) == 0 && gDLSnapItems.count) return NO;
#endif
    return YES;
}
// A watched folder changed (the download progress watch, on its queue) or the settings did: one read 0.25 s later for a burst of changes.
static void DMDLSnapshotStale(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (gDLSnapSoon || !gDLSnapWanted) return;
        gDLSnapSoon = YES;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ gDLSnapSoon = NO; DMDLSnapshotRefresh(); });
    });
}

#import "DownloadProgress.h"

static NSArray<DMDownload *> *DMActiveDownloadsSnapshot(void) {
    if (!gDLMainActiveEntries.count) return @[];
    NSMutableArray<DMDownload *> *out = [NSMutableArray arrayWithCapacity:gDLMainActiveEntries.count];
    for (DMDownloadActiveEntry *e in gDLMainActiveEntries) {
        DMDownload *d = [DMDownload new];
        NSString *p = e.destPath.length ? e.destPath : [@"/tmp" stringByAppendingPathComponent:e.displayName ?: @"Download"];
        // Keep clean display filename on url.lastPathComponent even when raw path has .crdownload/.part
        if (e.displayName.length && ![p.lastPathComponent isEqualToString:e.displayName]) {
            p = [p.stringByDeletingLastPathComponent stringByAppendingPathComponent:e.displayName];
        }
        d.url = [NSURL fileURLWithPath:p];
        d.source = e.sourceLabel ?: @"Downloads";
        d.date = e.startedAt ?: [NSDate date];
        d.modified = d.date;
        d.size = e.completedBytes > 0 ? e.completedBytes : 0;
        d.totalBytes = e.totalBytes;
        d.directory = NO;
        d.viaFiles = YES;
        d.folded = DMFold(e.displayName ?: d.url.lastPathComponent);
        d.active = YES;
        d.cancellable = e.cancellable;
        d.indeterminate = e.indeterminate;
        d.progress = e.fraction;
        d.activeKey = e.key;
        d.activeEntry = e;
        [out addObject:d];
    }
    return out;
}

static NSArray<DMDownload *> *DMMergeActiveAndCompleted(NSArray<DMDownload *> *completed) {
    NSArray<DMDownload *> *active = DMActiveDownloadsSnapshot();
    NSSet<NSString *> *hidePaths = gDLMainActivePaths;
    if (!active.count && !hidePaths.count) return completed ?: @[];
    NSMutableArray<DMDownload *> *merged = [NSMutableArray arrayWithArray:active];
    for (DMDownload *c in completed) {
        NSString *np = DMDLNormPath(c.url.path);
        if (np.length && [hidePaths containsObject:np]) continue;
        [merged addObject:c];
    }
    return merged;
}

#pragma mark - opening

// Asking LaunchServices to open a URL can block for seconds while the target app (Files, Filza) launches, so it is done off
// the main thread: SpringBoard's UI must never wait for it (it froze the whole Home Screen when done on the main thread).
static void DMOpenURLString(NSString *string) {
    string = MSBDSettingsLink(string);   // (a link into our Settings pages as Settings' root list needs it: iPadOS 18's is in General, common/SettingsRoot.h)
    NSURL *url = [NSURL URLWithString:string];
    Class ws = NSClassFromString(@"LSApplicationWorkspace");
    id workspace = [ws respondsToSelector:NSSelectorFromString(@"defaultWorkspace")] ? ((id (*)(id, SEL))objc_msgSend)((id)ws, NSSelectorFromString(@"defaultWorkspace")) : nil;
    DMLog([NSString stringWithFormat:@"[downloads] open %@", string]);
    if (!url || ![workspace respondsToSelector:NSSelectorFromString(@"openSensitiveURL:withOptions:")]) return;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        CFAbsoluteTime started = CFAbsoluteTimeGetCurrent();
        BOOL ok = ((BOOL (*)(id, SEL, id, id))objc_msgSend)(workspace, NSSelectorFromString(@"openSensitiveURL:withOptions:"), url, nil);
        DMLog([NSString stringWithFormat:@"[downloads] open returned %d after %.2f s (off the main thread)", ok, CFAbsoluteTimeGetCurrent() - started]);
    });
}
static NSString *DMEncodedPath(NSString *path) {
    return [path stringByAddingPercentEncodingWithAllowedCharacters:[NSCharacterSet URLPathAllowedCharacterSet]];
}
static void DMOpenPath(NSURL *item, BOOL viaFiles) {
    NSString *p = DMEncodedPath(item.path);
    DMOpenURLString(viaFiles ? [@"shareddocuments://" stringByAppendingString:p] : [@"filza://view" stringByAppendingString:p]);
}

#pragma mark - looks

static UIColor *DMBlue(CGFloat r, CGFloat g, CGFloat b) { return [UIColor colorWithRed:r / 255.0 green:g / 255.0 blue:b / 255.0 alpha:1.0]; }

// The Downloads folder icon, drawn after the macOS Downloads stack tile the owner picked (colours and proportions measured from his
// reference picture, as fractions of the tile): a full app-icon-sized rounded tile, like the other Dock icons, showing a folder
// seen from the front -- a dark back (#0090D2) with a lighter tab at the top left (#3AADE3) that slopes down into a band across
// the top, a light blue front (#5ED0FF) from 18% down with two slightly darker stripes along its bottom edge, and in the middle a
// darker circle (#1896DC) with a thin down arrow in the front's own colour. Drawn, so it stays sharp at any size.
// `rounded`: the Dock's tile; NO: the whole square, for a theme engine to shape like an app's own icon (1.7.5 item 7).
static UIImage *DMFolderDraw(CGSize size, BOOL rounded) {
    static NSMutableDictionary *cache = nil;
    if (!cache) { cache = [NSMutableDictionary dictionary]; MSBDOnMemoryPressure(^{ [cache removeAllObjects]; }); }
    NSString *key = [NSStringFromCGSize(size) stringByAppendingString:rounded ? @"" : @"|square"];
    if (cache[key]) return cache[key];
    if (cache.count >= 12) [cache removeAllObjects];
    UIGraphicsImageRendererFormat *fmt = MSBDStandardRendererFormat(0.0, NO);
    UIImage *img = [[[UIGraphicsImageRenderer alloc] initWithSize:size format:fmt] imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        CGFloat w = size.width, h = size.height;
        CGContextRef c = ctx.CGContext;
        CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
        if (rounded) [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, w, h) cornerRadius:w * 0.225] addClip];   // continuous corners, like app icons
        // back of the folder
        [DMBlue(0, 144, 210) setFill];
        UIRectFill(CGRectMake(0, 0, w, h * 0.19));
        // the tab: flat along the top to 30% across, then an S-curve down to the band at 42%
        UIBezierPath *tab = [UIBezierPath bezierPath];
        [tab moveToPoint:CGPointMake(0, h * 0.015)];
        [tab addLineToPoint:CGPointMake(w * 0.29, h * 0.015)];
        [tab addCurveToPoint:CGPointMake(w * 0.42, h * 0.106) controlPoint1:CGPointMake(w * 0.35, h * 0.015) controlPoint2:CGPointMake(w * 0.36, h * 0.106)];
        [tab addLineToPoint:CGPointMake(0, h * 0.106)];
        [tab closePath];
        [DMBlue(58, 173, 227) setFill];
        [tab fill];
        // the band across the top, a little lighter at its upper edge
        CGContextSaveGState(c);
        CGContextClipToRect(c, CGRectMake(0, h * 0.106, w, h * 0.076));
        CGFloat band[8] = { 32 / 255.0, 159 / 255.0, 219 / 255.0, 1.0,   0 / 255.0, 146 / 255.0, 210 / 255.0, 1.0 };
        CGGradientRef bandGrad = CGGradientCreateWithColorComponents(space, band, NULL, 2);
        CGContextDrawLinearGradient(c, bandGrad, CGPointMake(0, h * 0.106), CGPointMake(0, h * 0.182), 0);
        CGGradientRelease(bandGrad);
        CGContextRestoreGState(c);
        // the front, with a thin highlight along its top edge and two darker stripes along the bottom
        [DMBlue(94, 208, 255) setFill];
        UIRectFill(CGRectMake(0, h * 0.182, w, h * 0.818));
        [DMBlue(113, 210, 249) setFill];
        UIRectFill(CGRectMake(0, h * 0.182, w, MAX(1.0, h * 0.004)));
        [DMBlue(68, 188, 238) setFill];
        UIRectFill(CGRectMake(0, h * 0.90, w, h * 0.05));
        [DMBlue(43, 171, 229) setFill];
        UIRectFill(CGRectMake(0, h * 0.95, w, h * 0.05));
        CGColorSpaceRelease(space);
        // the circle and arrow
        CGFloat d = w * 0.298;
        CGRect circle = CGRectMake(w / 2.0 - d / 2.0, h * 0.537 - d / 2.0, d, d);
        [DMBlue(24, 150, 220) setFill];
        [[UIBezierPath bezierPathWithOvalInRect:circle] fill];
        UIImage *arrow = [[UIImage systemImageNamed:@"arrow.down" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:d * 0.50 weight:UIImageSymbolWeightSemibold]]
                          imageWithTintColor:DMBlue(97, 207, 255) renderingMode:UIImageRenderingModeAlwaysOriginal];
        [arrow drawInRect:CGRectMake(CGRectGetMidX(circle) - arrow.size.width / 2.0, CGRectGetMidY(circle) - arrow.size.height / 2.0, arrow.size.width, arrow.size.height)];
    }];
    cache[key] = img;
    return img;
}
static UIImage *DMFolderImage(CGSize size) { return DMFolderDraw(size, YES); }

static NSString *DMSymbolFor(DMDownload *d, UIColor **tint) {
    NSString *ext = d.url.pathExtension.lowercaseString;
    *tint = [UIColor systemGrayColor];
    if (d.directory) { *tint = DMBlue(72, 160, 240); return @"folder.fill"; }
    if ([@[@"ipa", @"zip", @"rar", @"7z", @"tar", @"gz", @"nsp", @"xci", @"dmg", @"deb", @"tipa"] containsObject:ext]) { *tint = DMBlue(199, 152, 92); return @"archivebox.fill"; }
    if ([ext isEqualToString:@"pdf"]) { *tint = [UIColor systemRedColor]; return @"doc.richtext.fill"; }
    if ([@[@"doc", @"docx", @"pages", @"txt", @"rtf"] containsObject:ext]) { *tint = DMBlue(60, 130, 235); return @"doc.text.fill"; }
    if ([@[@"xls", @"xlsx", @"csv", @"numbers"] containsObject:ext]) { *tint = [UIColor systemGreenColor]; return @"tablecells.fill"; }
    if ([@[@"ppt", @"pptx", @"key"] containsObject:ext]) { *tint = [UIColor systemOrangeColor]; return @"rectangle.on.rectangle.fill"; }
    if ([@[@"mp3", @"m4a", @"wav", @"flac", @"aac"] containsObject:ext]) { *tint = [UIColor systemPinkColor]; return @"waveform"; }
    if ([@[@"mp4", @"mov", @"m4v", @"mkv", @"avi"] containsObject:ext]) { *tint = [UIColor systemPurpleColor]; return @"film.fill"; }
    if ([@[@"png", @"jpg", @"jpeg", @"heic", @"gif", @"webp"] containsObject:ext]) { *tint = [UIColor systemTealColor]; return @"photo.fill"; }
    return @"doc.fill";
}

// Real thumbnails for pictures, PDFs and videos (decoded small, off the main thread); everything else keeps its symbol.
static NSCache *DMThumbCache(void) {
    static NSCache *c = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        c = MSBDMakeBoundedCache(32, 2 * 1024 * 1024);
        c.totalCostLimit = 2 * 1024 * 1024;
    });
    return c;
}
// Smoothness: a picture asked for by a panel that has closed since is not decoded -- the panel's close moves gDLThumbGen on (main thread);
// a request remembers the one it was made in and its decode, on a worker, gives up first if that is gone (gen 0: the Dock icon's pile, always made).
static _Atomic unsigned long gDLThumbGen = 1;
static NSString *DMThumbKey(DMDownload *d) { return [NSString stringWithFormat:@"%@|%f", d.url.path, (d.modified ?: d.date).timeIntervalSince1970]; }   // (the content's date: a file changed in place gets a new one)
static UIImage *DMThumbCached(DMDownload *d) { return d.url.path.length ? [DMThumbCache() objectForKey:DMThumbKey(d)] : nil; }
static void DMLoadThumbnailIn(DMDownload *d, unsigned long gen, void (^done)(UIImage *image));
static void DMLoadThumbnail(DMDownload *d, void (^done)(UIImage *image)) { DMLoadThumbnailIn(d, gDLThumbGen, done); }
static void DMLoadThumbnailIn(DMDownload *d, unsigned long gen, void (^done)(UIImage *image)) {
    NSString *key = DMThumbKey(d);
    UIImage *cached = [DMThumbCache() objectForKey:key];
    if (cached) { done(cached); return; }
    if (d.directory) return;
    NSString *ext = d.url.pathExtension.lowercaseString;
    BOOL image = [@[@"png", @"jpg", @"jpeg", @"heic", @"gif", @"webp", @"tiff", @"bmp"] containsObject:ext];
    BOOL pdf = [ext isEqualToString:@"pdf"];
    BOOL video = [@[@"mp4", @"mov", @"m4v"] containsObject:ext];
    if (!image && !pdf && !video) return;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        if (gen && gen != gDLThumbGen) return;   // (its panel closed before its turn: nothing decoded)
        UIImage *result = nil;
        @try {
            if (image) {
                CGImageSourceRef src = CGImageSourceCreateWithURL((__bridge CFURLRef)d.url, NULL);
                if (src) {
                    NSDictionary *opts = @{ (id)kCGImageSourceCreateThumbnailFromImageAlways: @YES, (id)kCGImageSourceCreateThumbnailWithTransform: @YES,
                                            (id)kCGImageSourceThumbnailMaxPixelSize: @160 };
                    CGImageRef cg = CGImageSourceCreateThumbnailAtIndex(src, 0, (__bridge CFDictionaryRef)opts);
                    if (cg) { result = [UIImage imageWithCGImage:cg]; CGImageRelease(cg); }
                    CFRelease(src);
                }
            } else if (pdf) {
                CGPDFDocumentRef doc = CGPDFDocumentCreateWithURL((__bridge CFURLRef)d.url);
                CGPDFPageRef page = doc ? CGPDFDocumentGetPage(doc, 1) : NULL;
                if (page) {
                    CGRect box = CGPDFPageGetBoxRect(page, kCGPDFCropBox);
                    CGFloat scale = 160.0 / MAX(box.size.width, box.size.height);
                    CGSize size = CGSizeMake(box.size.width * scale, box.size.height * scale);
                    result = [[[UIGraphicsImageRenderer alloc] initWithSize:size] imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
                        [[UIColor whiteColor] setFill]; UIRectFill(CGRectMake(0, 0, size.width, size.height));
                        CGContextTranslateCTM(ctx.CGContext, 0, size.height);
                        CGContextScaleCTM(ctx.CGContext, scale, -scale);
                        CGContextTranslateCTM(ctx.CGContext, -box.origin.x, -box.origin.y);
                        CGContextDrawPDFPage(ctx.CGContext, page);
                    }];
                }
                if (doc) CGPDFDocumentRelease(doc);
            } else if (video) {
                AVAssetImageGenerator *gen = [[AVAssetImageGenerator alloc] initWithAsset:[AVURLAsset URLAssetWithURL:d.url options:nil]];
                gen.appliesPreferredTrackTransform = YES;
                gen.maximumSize = CGSizeMake(160, 160);
                CGImageRef cg = [gen copyCGImageAtTime:CMTimeMake(1, 2) actualTime:NULL error:NULL];
                if (cg) { result = [UIImage imageWithCGImage:cg]; CGImageRelease(cg); }
            }
        } @catch (NSException *e) { result = nil; }
        if (result) [DMThumbCache() setObject:result forKey:key cost:MSBDImageByteCost(result)];
        dispatch_async(dispatch_get_main_queue(), ^{ if (result) done(result); });
    });
}

static NSString *DMSizeText(DMDownload *d) {
    if (d.directory) return @"Folder";
    return [NSByteCountFormatter stringFromByteCount:d.size countStyle:NSByteCountFormatterCountStyleFile];
}
static NSString *DMAgeText(NSDate *date) {
    static NSRelativeDateTimeFormatter *f = nil; static dispatch_once_t once;
    dispatch_once(&once, ^{   // (once for every thread, 660: the stack of the iPadOS 15 display asks off the main thread, and two threads making it at the same moment crash)
        NSRelativeDateTimeFormatter *n = [NSRelativeDateTimeFormatter new];
        n.unitsStyle = NSRelativeDateTimeFormatterUnitsStyleAbbreviated; n.dateTimeStyle = NSRelativeDateTimeFormatterStyleNumeric;
        f = n;
    });
    return [f localizedStringForDate:date relativeToDate:[NSDate date]];
}

// ---- Stack Style Mac: the Mac style's pictures. An item as Finder shows it (statusbar/Finder.h DMFinderIcon): a folder is the macOS folder (MacFolder.h, as
// the desktop and Finder draw it), a file its type's document icon (iPadOS's, as Finder's list and icons show it), an app bundle its own icon; a
// picture, a PDF or a video then its thumbnail (DMLoadThumbnail, the same bounded cache as the tweak's rows). Main thread; made once per kind and
// size (bounded caches, emptied under memory pressure).
static NSCache *DMDLIconCache(void) {
    static NSCache *c; static dispatch_once_t once;
    dispatch_once(&once, ^{ c = MSBDMakeBoundedCache(48, 3 * 1024 * 1024); });
    return c;
}
static UIImage *DMDLItemIcon(DMDownload *d, CGFloat side) {
    if (!(side >= 8.0)) side = 48.0;
    BOOL folder = d.directory && ![d.url.pathExtension.lowercaseString isEqualToString:@"app"];
    NSString *ext = d.url.pathExtension.lowercaseString ?: @"";
    NSString *key = [NSString stringWithFormat:@"%@|%.0f", folder ? @"/folder" : ext, side];
    UIImage *hit = [DMDLIconCache() objectForKey:key];
    if (hit) return hit;
    UIImage *made = nil;
    if (folder) {
        UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(side, side) format:MSBDStandardRendererFormat(0.0, NO)];
        made = [r imageWithActions:^(UIGraphicsImageRendererContext *ctx) { DMDesktopDrawFolder(ctx.CGContext, side); }];
    } else {
        UIDocumentInteractionController *dic = d.url ? [UIDocumentInteractionController interactionControllerWithURL:d.url] : nil;
        for (UIImage *i in dic.icons) if (!made || fabs(i.size.width - side) < fabs(made.size.width - side)) made = i;
        if (!made) {   // (no type icon: the row's symbol, in its colour)
            UIColor *tint = nil; NSString *sym = DMSymbolFor(d, &tint);
            made = [[UIImage systemImageNamed:sym withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:side * 0.62 weight:UIImageSymbolWeightRegular]]
                    imageWithTintColor:tint ?: [UIColor systemGrayColor] renderingMode:UIImageRenderingModeAlwaysOriginal];
        }
    }
    if (made) [DMDLIconCache() setObject:made forKey:key cost:MSBDImageByteCost(made)];
    return made;
}
// One item's picture drawn into a square (pile, fan, grid): a thumbnail with a thin white edge and a shadow, as a Mac draws a picture's icon; an
// icon as it is, fitted.
static void DMDLDrawItemPicture(CGContextRef c, UIImage *img, BOOL thumb, CGRect box) {
    if (!img || img.size.width < 1 || img.size.height < 1) return;
    CGFloat k = MIN(box.size.width / img.size.width, box.size.height / img.size.height);
    CGSize s = CGSizeMake(img.size.width * k, img.size.height * k);
    CGRect r = CGRectMake(CGRectGetMidX(box) - s.width / 2.0, CGRectGetMidY(box) - s.height / 2.0, s.width, s.height);
    CGContextSaveGState(c);
    CGContextSetShadowWithColor(c, CGSizeMake(0, box.size.width * 0.012), box.size.width * 0.03, [UIColor colorWithWhite:0 alpha:0.32].CGColor);
    if (thumb) {
        CGFloat e = MAX(1.0, box.size.width * 0.03);
        [[UIColor whiteColor] setFill];
        UIRectFill(CGRectInset(r, -e, -e));
        CGContextSetShadowWithColor(c, CGSizeZero, 0, NULL);
    }
    [img drawInRect:r];
    CGContextRestoreGState(c);
}
// The Dock icon as a stack (macOS's Display as Stack): the newest items piled, at most three (MSBDDLPileCount), the newest on top and straight, the
// ones under it a little turned (MSBDDLPileAngleDeg). nil when there is nothing to pile (the folder is shown then, as a Mac shows an empty stack).
static UIImage *DMDLPilePicture(NSArray<DMDownload *> *items, CGSize size) {
    int n = MSBDDLPileCount(items.count);
    if (!n || size.width < 8.0 || size.height < 8.0) return nil;
    CGFloat side = MIN(size.width, size.height), box = round(side * 0.80);
    UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:size format:MSBDStandardRendererFormat(0.0, NO)];
    return [r imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        CGContextRef c = ctx.CGContext;
        for (int k = n - 1; k >= 0; k--) {   // (the oldest of the pile first: the newest lies on top)
            DMDownload *d = items[(NSUInteger)k];
            UIImage *thumb = DMThumbCached(d), *pic = thumb ?: DMDLItemIcon(d, box);
            CGContextSaveGState(c);
            CGContextTranslateCTM(c, size.width / 2.0, size.height / 2.0 - k * side * 0.02);
            CGContextRotateCTM(c, MSBDDLPileAngleDeg(k) * M_PI / 180.0);
            DMDLDrawItemPicture(c, pic, thumb != nil, CGRectMake(-box / 2.0, -box / 2.0, box, box));
            CGContextRestoreGState(c);
        }
    }];
}

#pragma mark - an item's menu

// 1.8.8.1 (KT 21 Nov: "the items should be able to be shared easily etc by the long press finger or the trackpad menu"): every item of the stack has
// a menu, as a Mac's Downloads stack has: Finder's rows for one item (statusbar/Finder.h MSBDFinderStackItemMenu: Open -- the stack's own, as a tap --,
// Quick Look, Show in Enclosing Folder; Get Info, Rename, Share; Move to Trash), drawn as Finder's menus are, over the panel, at the finger or the pointer.
// A row closes the panel, then does what it says.
// - A finger, or a primary click, held still on an item: the menu opens kDMDLHoldMenu after the press holds the item (-rowPress:), as Finder's hold
//   opens its menu. Moved after that, the menu closes and the item comes out of the stack, as before; let go, the menu stays. Let go before, the press
//   opens the item, as before; a tap opens it.
// - A pointer's secondary click (a mouse's right button, a trackpad's two-finger click, or its two-finger tap with Tap to Click): it reaches SpringBoard
//   as a DIRECT touch whose event has the secondary button, and UIKit gives that touch to a context menu interaction's recognizer only (the root B63
//   found for Finder's windows, statusbar/NativeWindow.h). The list's context menu interaction is asked for a configuration as the button goes down; it
//   answers nil (UIKit's own menu never opens: it would take the finger over and the hold would no longer drag) and ours opens from that ask. The
//   press's buttons are noted as the Dock's -[UIApplication sendEvent:] gets it (DMDownloadsNotePress, Dock.x); its release never opens the item.
// No Finder (switched off, or Mac Status Bar not in this SpringBoard): no menu, and the stack does what it did.
// The rules are plain C, run by tools/test-downloadsstack.sh.
static const double kDMDLHoldMenu = 0.45;   // (after the press holds the item at 0.25 s: Finder's own, 0.45 s after its hold)
static const long kDMDLSecondaryButton = 2;   // (UIEventButtonMaskSecondary)
// UIKit's ask for the press now down: YES once, for a press that began with the secondary button, is still down and began in the list.
static int DMDLPressTake(long buttons, int *taken, int down, int inList) {
    if (!taken || *taken || !(buttons & kDMDLSecondaryButton) || !down || !inList) return 0;
    *taken = 1;
    return 1;
}
// An item let go (a tap's release): it opens, unless the press was a secondary click -- its release is the menu's. (An assistive feature's use comes
// with no event: it opens.)
static int DMDLReleaseOpens(long buttons, int withEvent) { return !withEvent || !(buttons & kDMDLSecondaryButton); }
// A hold's end that carried nothing out: the item opens when the press was let go (not cancelled) before its menu opened.
static int DMDLHoldEndOpens(int menuOpened, int letGo) { return letGo && !menuOpened; }
// The press on the panel, as -[UIApplication sendEvent:] gets it: the last one that began in the panel's window, its event's buttons, taken by an ask.
static __weak UITouch *gDLPressTouch;
static long gDLPressButtons;
static int gDLPressTaken;
// Finder's side (MacStatusBar's Finder.h; found with dlsym -- without it nothing here changes): its menu for an item, and whether that menu is open.
// (looked up once, on the main thread, where all of these are asked: no dispatch_once, whose slow path the release build moves out to a function
//  without lines, which the crash map gives the whole Dock part)
typedef BOOL (*DMDLItemMenuCall)(NSString *path, CGPoint screenPoint, UIView *from, dispatch_block_t open, dispatch_block_t closeStack);
static DMDLItemMenuCall gDLItemMenu; static BOOL (*gDLItemMenuIsOpen)(void); static void (*gDLItemMenuClose)(void); static BOOL gDLItemMenuLooked;
static void DMDLItemMenuLook(void) {
    if (gDLItemMenuLooked) return;
    gDLItemMenuLooked = YES;
    gDLItemMenu = (DMDLItemMenuCall)dlsym(RTLD_DEFAULT, "MSBDFinderStackItemMenu");
    gDLItemMenuIsOpen = (BOOL (*)(void))dlsym(RTLD_DEFAULT, "MSBDFinderStackMenuIsOpen");
    gDLItemMenuClose = (void (*)(void))dlsym(RTLD_DEFAULT, "MSBDFinderStackMenuClose");
}
static DMDLItemMenuCall DMDLItemMenuFn(void) { DMDLItemMenuLook(); return gDLItemMenu; }
// (the item's menu is open over the panel: touches anywhere are the menu's -- its catch-all covers the screen --, and Esc is its own)
static BOOL DMDLItemMenuOpen(void) { DMDLItemMenuLook(); return gDLItemMenuIsOpen && gDLItemMenuIsOpen(); }
static void DMDLItemMenuClose(void) { DMDLItemMenuLook(); if (gDLItemMenuClose) gDLItemMenuClose(); }

#pragma mark - panel

@interface DMDownloadCancelButton : UIButton
@end
@implementation DMDownloadCancelButton
- (BOOL)pointInside:(CGPoint)point withEvent:(UIEvent *)event {
    return CGRectContainsPoint(CGRectInset(self.bounds, -8.0, -10.0), point);
}
@end

static NSString *DMActiveSubText(DMDownload *d) {
    NSString *doneStr = d.size > 0 ? [NSByteCountFormatter stringFromByteCount:d.size countStyle:NSByteCountFormatterCountStyleFile] : nil;
    if (!d.indeterminate && d.totalBytes > 0) {
        NSString *totStr = [NSByteCountFormatter stringFromByteCount:d.totalBytes countStyle:NSByteCountFormatterCountStyleFile];
        return [NSString stringWithFormat:@"%@  \u00b7  %@ of %@", d.source ?: @"Downloads", doneStr ?: @"0 KB", totStr];
    }
    if (doneStr) return [NSString stringWithFormat:@"%@  \u00b7  %@  \u00b7  Downloading\u2026", d.source ?: @"Downloads", doneStr];
    return [NSString stringWithFormat:@"%@  \u00b7  Downloading\u2026", d.source ?: @"Downloads"];
}

@interface DMDownloadRow : UIControl
@property (nonatomic, strong) DMDownload *download;
@property (nonatomic, strong) UIImageView *thumb;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *subLabel;
@property (nonatomic, strong) UIView *progressTrack;
@property (nonatomic, strong) UIView *progressFill;
@property (nonatomic, strong) DMDownloadCancelButton *cancelButton;
@property (nonatomic) int look;                    // (Stack Style: 0 the tweak's row; DMDLLookGrid a Mac grid tile; DMDLLookFan a Mac fan item)
@property (nonatomic, copy) NSString *poolKey;     // (smoothness: the item it shows, for its re-use by the next listing)
- (instancetype)initWithDownload:(DMDownload *)d width:(CGFloat)width look:(int)look;
- (void)dm_updateActiveFromDownload:(DMDownload *)d;
@end
enum { DMDLLookRow = 0, DMDLLookGrid = 1, DMDLLookFan = 2 };
@implementation DMDownloadRow
- (instancetype)initWithDownload:(DMDownload *)d width:(CGFloat)width { return [self initWithDownload:d width:width look:DMDLLookRow]; }
// Stack Style Mac, the Mac style's item: a grid tile (the picture, its name under it in two lines) or a fan item (the picture, its name in a dark pill at its
// left, the view as wide as both). The same control as the row: its tap, hold, menu, drag, cancel and assistive features are the row's.
- (void)dm_buildMacLook:(DMDownload *)d width:(CGFloat)width {
    BOOL fan = self.look == DMDLLookFan;
    CGFloat pic = fan ? MSBD_DL_FAN_ICON : MSBD_DL_GRID_ICON;
    CGFloat h = fan ? MSBD_DL_FAN_STEP : MSBD_DL_GRID_CELL_H;
    UILabel *title = [UILabel new];
    title.text = d.url.lastPathComponent;
    title.lineBreakMode = NSLineBreakByTruncatingMiddle;
    title.userInteractionEnabled = NO;
    CGRect picFrame;
    if (fan) {
        title.font = [UIFont systemFontOfSize:13 weight:UIFontWeightMedium]; title.textColor = [UIColor whiteColor]; title.textAlignment = NSTextAlignmentCenter;
        title.backgroundColor = [UIColor colorWithWhite:0.12 alpha:0.78]; title.layer.cornerRadius = 11.0; title.layer.cornerCurve = kCACornerCurveContinuous; title.clipsToBounds = YES;
        CGFloat lw = MIN(200.0, ceil([title sizeThatFits:CGSizeMake(400.0, 22.0)].width) + 20.0);
        CGFloat w = lw + 8.0 + pic;
        self.frame = CGRectMake(0, 0, w, h);
        title.frame = CGRectMake(0, round((h - 22.0) / 2.0), lw, 22.0);
        picFrame = CGRectMake(w - pic, round((h - pic) / 2.0), pic, pic);
    } else {
        self.frame = CGRectMake(0, 0, width, h);
        title.font = [UIFont systemFontOfSize:11.5]; title.textColor = [UIColor labelColor]; title.textAlignment = NSTextAlignmentCenter; title.numberOfLines = 2;
        picFrame = CGRectMake(round((width - pic) / 2.0), 6.0, pic, pic);
        title.frame = CGRectMake(3.0, CGRectGetMaxY(picFrame) + 4.0, width - 6.0, 30.0);
    }
    self.layer.cornerRadius = fan ? 0.0 : 9.0;
    self.thumb = [[UIImageView alloc] initWithFrame:picFrame];
    self.thumb.accessibilityIgnoresInvertColors = YES;
    self.thumb.contentMode = UIViewContentModeScaleAspectFit;
    self.thumb.userInteractionEnabled = NO;
    self.thumb.image = DMDLItemIcon(d, pic);
    self.thumb.alpha = d.active ? 0.86 : 1.0;
    [self addSubview:self.thumb];
    [self addSubview:title];
    self.titleLabel = title;
    if (!d.active) {   // (its thumbnail, drawn with a white edge as a Mac draws a picture's icon)
        __weak DMDownloadRow *weakSelf = self; CGFloat side = pic;
        DMLoadThumbnail(d, ^(UIImage *image) {
            DMDownloadRow *me = weakSelf; if (!me || me.download.url != d.url) return;
            UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(side, side) format:MSBDStandardRendererFormat(0.0, NO)];
            me.thumb.image = [r imageWithActions:^(UIGraphicsImageRendererContext *ctx) { DMDLDrawItemPicture(ctx.CGContext, image, YES, CGRectMake(side * 0.06, side * 0.06, side * 0.88, side * 0.88)); }];
        });
        return;
    }
    // a download still coming: a bar across the bottom of its picture (macOS), and the x to stop it where its source can be told to
    UIView *track = [[UIView alloc] initWithFrame:CGRectMake(CGRectGetMinX(picFrame) + 4.0, CGRectGetMaxY(picFrame) - 9.0, pic - 8.0, 5.0)];
    track.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.46]; track.layer.cornerRadius = 2.5;
    track.layer.borderWidth = 0.5; track.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.30].CGColor;
    track.clipsToBounds = YES; track.userInteractionEnabled = NO;
    [self addSubview:track];
    self.progressTrack = track;
    UIView *fill = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 0, 5.0)];
    fill.backgroundColor = [UIColor systemBlueColor]; fill.layer.cornerRadius = 2.5; fill.userInteractionEnabled = NO;
    [track addSubview:fill];
    self.progressFill = fill;
    if (d.cancellable) {
        DMDownloadCancelButton *cancel = [DMDownloadCancelButton buttonWithType:UIButtonTypeSystem];
        cancel.frame = CGRectMake(CGRectGetMaxX(picFrame) - 14.0, CGRectGetMinY(picFrame) - 6.0, 22.0, 22.0);
        [cancel setImage:[UIImage systemImageNamed:@"xmark.circle.fill" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:15 weight:UIImageSymbolWeightMedium]] forState:UIControlStateNormal];
        cancel.tintColor = fan ? [UIColor colorWithWhite:0.92 alpha:1.0] : [UIColor secondaryLabelColor];
        cancel.pointerInteractionEnabled = YES;
        cancel.accessibilityIdentifier = @"DMDownloadCancel";
        [cancel addTarget:self action:@selector(dm_cancelTapped) forControlEvents:UIControlEventTouchUpInside];
        [self addSubview:cancel];
        self.cancelButton = cancel;
    }
    [self dm_updateActiveFromDownload:d];
}
- (instancetype)initWithDownload:(DMDownload *)d width:(CGFloat)width look:(int)look {
    if (!(self = [super initWithFrame:CGRectMake(0, 0, width, 56)])) return nil;
    self.download = d;
    self.look = look;
    if (look != DMDLLookRow) { [self dm_buildMacLook:d width:width]; return self; }
    self.layer.cornerRadius = 10.0;
    self.thumb = [[UIImageView alloc] initWithFrame:CGRectMake(10, 6, 44, 44)];
    self.thumb.accessibilityIgnoresInvertColors = YES;   // (Smart Invert leaves pictures as they are, like Apple's own icons: 1.3.3, audit L-3)
    self.thumb.contentMode = UIViewContentModeScaleAspectFill;
    self.thumb.layer.cornerRadius = 7.0; self.thumb.clipsToBounds = YES;
    self.thumb.userInteractionEnabled = NO;
    UIColor *tint = nil;
    NSString *symbol = DMSymbolFor(d, &tint);
    self.thumb.contentMode = UIViewContentModeCenter;
    self.thumb.tintColor = tint;
    self.thumb.alpha = d.active ? 0.86 : 1.0;
    self.thumb.image = [UIImage systemImageNamed:symbol withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:26 weight:UIImageSymbolWeightRegular]];
    [self addSubview:self.thumb];
    if (!d.active) {
        __weak DMDownloadRow *weakSelf = self;
        DMLoadThumbnail(d, ^(UIImage *image) { weakSelf.thumb.contentMode = UIViewContentModeScaleAspectFill; weakSelf.thumb.image = image; weakSelf.thumb.backgroundColor = [UIColor clearColor]; });
    }
    CGFloat rightInset = (d.active && d.cancellable) ? 42.0 : 12.0;
    CGFloat bodyW = MAX(40.0, width - 64.0 - rightInset);
    UILabel *title = [[UILabel alloc] initWithFrame:CGRectMake(64, d.active ? 6 : 9, bodyW, 19)];
    title.text = d.url.lastPathComponent;
    title.font = [UIFont systemFontOfSize:14.5 weight:UIFontWeightMedium];
    title.textColor = [UIColor labelColor];
    title.lineBreakMode = NSLineBreakByTruncatingMiddle;
    title.userInteractionEnabled = NO;
    [self addSubview:title];
    self.titleLabel = title;

    if (d.active) {
        UIView *track = [[UIView alloc] initWithFrame:CGRectMake(64, 27.5, bodyW, 5.0)];
        track.backgroundColor = [UIColor colorWithWhite:0.5 alpha:0.24];
        track.layer.cornerRadius = 2.5;
        track.layer.borderWidth = 0.5;
        track.layer.borderColor = [UIColor colorWithWhite:0.5 alpha:0.18].CGColor;
        track.clipsToBounds = YES;
        track.userInteractionEnabled = NO;
        [self addSubview:track];
        self.progressTrack = track;

        UIView *fill = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 0, 5.0)];
        fill.backgroundColor = [UIColor systemBlueColor];
        fill.layer.cornerRadius = 2.5;
        fill.userInteractionEnabled = NO;
        [track addSubview:fill];
        self.progressFill = fill;

        if (d.cancellable) {
            DMDownloadCancelButton *cancel = [DMDownloadCancelButton buttonWithType:UIButtonTypeSystem];
            cancel.frame = CGRectMake(width - 36.0, 14.0, 28.0, 28.0);
            UIImage *xImg = [UIImage systemImageNamed:@"xmark.circle.fill" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:16 weight:UIImageSymbolWeightMedium]];
            [cancel setImage:xImg forState:UIControlStateNormal];
            cancel.tintColor = [UIColor secondaryLabelColor];
            cancel.pointerInteractionEnabled = YES;
            cancel.accessibilityIdentifier = @"DMDownloadCancel";
            [cancel addTarget:self action:@selector(dm_cancelTapped) forControlEvents:UIControlEventTouchUpInside];
            [self addSubview:cancel];
            self.cancelButton = cancel;
        }
    }

    UILabel *sub = [[UILabel alloc] initWithFrame:CGRectMake(64, d.active ? 35 : 30, bodyW, 16)];
    sub.text = d.active ? DMActiveSubText(d) : [NSString stringWithFormat:@"%@  ·  %@  ·  %@", d.source, DMSizeText(d), DMAgeText(d.date)];
    sub.font = d.active ? [UIFont monospacedDigitSystemFontOfSize:11.5 weight:UIFontWeightRegular] : [UIFont systemFontOfSize:12];
    sub.textColor = [UIColor secondaryLabelColor];
    sub.userInteractionEnabled = NO;
    [self addSubview:sub];
    self.subLabel = sub;

    if (d.active) [self dm_updateActiveFromDownload:d];
    return self;
}
- (void)dm_cancelTapped {
    if ([self.download.activeEntry isKindOfClass:[DMDownloadActiveEntry class]]) {
        DMDLSendCancelForEntry((DMDownloadActiveEntry *)self.download.activeEntry);
    }
}
- (void)dm_updateActiveFromDownload:(DMDownload *)d {
    self.download = d;
    self.titleLabel.text = d.url.lastPathComponent;
    self.subLabel.text = DMActiveSubText(d);
    if (!self.progressTrack || !self.progressFill) return;
    CGFloat tw = self.progressTrack.bounds.size.width, th = self.progressTrack.bounds.size.height;
    if (d.indeterminate) {
        CGFloat segW = round(tw * 0.38);
        if (MSBReduceMotion()) {
            [self.progressFill.layer removeAnimationForKey:@"msbd.indet"];
            self.progressFill.frame = CGRectMake((tw - segW) * 0.5, 0, segW, th);
        } else if (![self.progressFill.layer animationForKey:@"msbd.indet"]) {
            self.progressFill.frame = CGRectMake(0, 0, segW, th);
            CABasicAnimation *a = [CABasicAnimation animationWithKeyPath:@"position.x"];
            a.fromValue = @(segW * 0.5);
            a.toValue = @(tw - segW * 0.5);
            a.duration = 0.85;
            a.autoreverses = YES;
            a.repeatCount = HUGE_VALF;
            a.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
            [self.progressFill.layer addAnimation:a forKey:@"msbd.indet"];
        }
    } else {
        [self.progressFill.layer removeAnimationForKey:@"msbd.indet"];
        CGFloat fw = MSBDDLIconPillFillWidth(tw, th, d.progress);
        [UIView animateWithDuration:0.16 delay:0 options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionAllowUserInteraction animations:^{
            self.progressFill.frame = CGRectMake(0, 0, fw, th);
        } completion:nil];
    }
}
- (void)setHighlighted:(BOOL)highlighted {
    if (self.download.active) { [super setHighlighted:NO]; self.backgroundColor = [UIColor clearColor]; return; }
    if (self.look == DMDLLookFan) { [super setHighlighted:highlighted]; self.thumb.alpha = highlighted ? 0.55 : 1.0; return; }   // (Stack Style Mac: a fan item darkens its picture, as a Mac's)
    [super setHighlighted:highlighted];
    self.backgroundColor = highlighted ? [UIColor colorWithWhite:0.5 alpha:0.28] : [UIColor clearColor];
}
// Assistive features (1.3.7, audit M-3): a download is one element -- its name, then where it came from, its size and age --; using it opens it,
// as a tap does; the escape gesture closes the panel. Active downloads expose progress and a "Cancel Download" custom action when cancellable.
- (BOOL)isAccessibilityElement { return YES; }
- (NSString *)accessibilityLabel { return self.download.url.lastPathComponent; }
- (NSString *)accessibilityValue {
    if (self.download.active) {
        NSString *pct = (!self.download.indeterminate && self.download.totalBytes > 0) ? [NSString stringWithFormat:@"%d percent", (int)llround(self.download.progress * 100.0)] : @"In progress";
        return MSBDAXJoin(@[self.download.source ?: @"", pct, DMActiveSubText(self.download) ?: @""]);
    }
    return MSBDAXJoin(@[self.download.source ?: @"", DMSizeText(self.download) ?: @"", DMAgeText(self.download.date) ?: @""]);
}
- (UIAccessibilityTraits)accessibilityTraits { return self.download.active ? UIAccessibilityTraitUpdatesFrequently : UIAccessibilityTraitButton; }
- (NSArray<UIAccessibilityCustomAction *> *)accessibilityCustomActions {
    if (!self.download.active || !self.download.cancellable) return nil;
    __weak DMDownloadRow *ws = self;
    return @[[[UIAccessibilityCustomAction alloc] initWithName:@"Cancel Download" actionHandler:^BOOL(UIAccessibilityCustomAction *a) {
        [ws dm_cancelTapped];
        return YES;
    }]];
}
- (BOOL)accessibilityActivate {
    if (self.download.active) return NO;
    [self sendActionsForControlEvents:UIControlEventTouchUpInside];
    return YES;
}
@end
// The panel itself: the escape gesture of assistive features closes it, as Esc and a tap outside do; while it is open they stay inside it.
@interface DMDownloadsPanelView : UIVisualEffectView
@end

@interface DMDownloadsSearchField : UISearchTextField
@end

@interface DMDownloadsPanel : NSObject <UIGestureRecognizerDelegate, UITextFieldDelegate, UIContextMenuInteractionDelegate>
+ (instancetype)shared;
@property (nonatomic, strong) UIView *shield;
@property (nonatomic, strong) UITapGestureRecognizer *outsideTap;
@property (nonatomic, strong) UIView *panel;
@property (nonatomic, strong) UIView *arrow;   // (the Mac's arrow under the panel: above it in the same window, see DMPanelArrowMake)
@property (nonatomic, strong) NSArray<DMDownloadSource *> *sources;
@property (nonatomic, weak) UIWindow *hostWindow;   // the Dock window, raised above MilkyWay's windows while the panel is open
@property (nonatomic) CGFloat savedLevel;
@property (nonatomic) BOOL hostRaised, hostExternal;   // (its Dock is held; and it is another display's, which can go together with that window, 691)
@property (nonatomic) BOOL presentedDockOurselves;   // whether WE told SBFloatingDockController to present the Dock (so we know whether it's ours to dismiss again)
- (BOOL)isOpen;
- (void)toggleFromIcon:(UIView *)icon;
- (void)dismissAnimated:(BOOL)animated;
- (void)debugTapFolder:(NSInteger)index;
- (void)startDockWatch;
- (BOOL)frontOfItsTap;
- (void)touchBeganOnView:(UIView *)v;
// search
@property (nonatomic, strong) NSArray<DMDownload *> *completedItems; // completed items scanned from disk
@property (nonatomic, strong) NSArray<DMDownload *> *items;        // merged active + completed items (shown while the field is empty)
@property (nonatomic, strong) NSArray<DMDownload *> *searchIndex;  // everything searchable (DMSearchIndex), nil until built
@property (nonatomic, strong) NSArray<DMDownload *> *results;      // what the list shows now, newest first
- (void)activeDownloadsDidChange:(BOOL)completedChanged;
- (void)dm_applyMergedItemsInOpenPanel;
@property (nonatomic) BOOL applyWaits;                              // (what changed is shown once the held item, or its menu, is let go)
@property (nonatomic, strong) DMDownloadsSearchField *searchField;
@property (nonatomic, strong) UIScrollView *list;
@property (nonatomic, strong) UILabel *emptyLabel;
@property (nonatomic) CGFloat openListH, openBottom, keyboardTop;  // (layout: the list height and panel bottom it opened with, the keyboard's top edge)
@property (nonatomic) int arrowDir;                                  // (the arrow's direction: down, or right / left beside a side Dock)
@property (nonatomic) CGFloat stackMidY;                             // (beside a side Dock: the stack's middle, which the arrow stays level with)
@property (nonatomic) CGRect keyboardFrame;                         // (the on-screen keyboard in the panel window's coordinates, empty when none)
@property (nonatomic, strong) id focusLock;                         // SpringBoard's keyboard focus, held while the field is being typed in
@property (nonatomic, strong) id openFocusLock;                     // SpringBoard's keyboard focus, held while the panel is open (a hardware keyboard)
@property (nonatomic, weak) UIWindow *keyWindowBefore;
@property (nonatomic) CFTimeInterval openedAt;                          // (when its watch began: -frontOfItsTap)
@property (nonatomic, weak) NSTimer *dockWatch;                      // (the watch below: one at a time, stopped when the panel goes -- audit L-19)
- (BOOL)searchFieldWillFocus;
- (void)searchFieldDidUnfocus;
- (void)holdKeys:(BOOL)hold;
- (void)searchEscape;
- (void)searchChanged;
- (void)searchTyped;
- (NSArray<UIView *> *)fillList:(NSArray<DMDownload *> *)items;
// dragging an item out (Finder's own drag, see -rowPress:)
@property (nonatomic, weak) DMDownloadRow *dragRow;   // the row held (armed), or nil
@property (nonatomic) CGPoint dragStart;
@property (nonatomic) BOOL dragLifted;                // the item is on the finger: the panel waits, faded out, until it is dropped
@property (nonatomic) BOOL dismissAfterDrag;
// an item's menu (1.8.8.1: see "an item's menu" above)
@property (nonatomic) NSUInteger holdSerial;            // (each press that holds an item: its menu opens only for that press)
@property (nonatomic) BOOL holdMenuOpened;               // (the press held now opened its item's menu: its release opens nothing)
- (void)openDownload:(DMDownload *)d;
- (BOOL)openItemMenu:(DMDownloadRow *)row at:(CGPoint)sp how:(NSString *)how;
// The Mac style (Stack Style: Mac) -- a fan or a grid, macOS's View Content As Automatic (MSBDDLMacView); 0 while the tweak's own list is open
@property (nonatomic) int macView;
@property (nonatomic) CGRect macIconFrame;                          // (the stack in the panel's window, as it opened)
@property (nonatomic) int macDockSide;                              // (Settings > Dock > Position, as it opened: a side Dock gets the grid)
@property (nonatomic) CGRect macPlatterFrame;                       // (the Dock's platter in the panel's window: beside a side Dock the grid's arrow clears it)
@property (nonatomic, strong) UILabel *macMore;                     // (the fan's top pill: Open in Finder, or N More in Finder)
@property (nonatomic) int macGridCols, macGridRows, macGridMaxRows;  // (the grid as built: its columns, rows shown and limit on this screen -- MSBDDLMacRebuild)
// Smoothness: the search waits for a pause in the typing (MSBD_DL_SEARCH_PAUSE_MS), and the rows of items shown before are used again
@property (nonatomic) unsigned long searchEdits;                    // (every edit of the field counts one; a pending search runs only if it is still the last)
@property (nonatomic) BOOL searchPending;
@property (nonatomic, strong) NSMutableDictionary<NSString *, DMDownloadRow *> *rowPool;
@property (nonatomic) unsigned long rowsMade;                       // (rows made since the panel opened: the test channel's count, not a setting)
@end

@implementation DMDownloadsSearchField
// Esc (hardware keyboard): clears the field, or closes the panel when it is already empty. Ahead of the system's own Esc handling.
- (NSArray<UIKeyCommand *> *)keyCommands {
    if (MSBDComposing(self)) return @[];   // (an input method's word: Esc takes that back first, Composing.h)
    UIKeyCommand *esc = [UIKeyCommand keyCommandWithInput:UIKeyInputEscape modifierFlags:0 action:@selector(dmEscape)];
    if (@available(iOS 15.0, *)) esc.wantsPriorityOverSystemBehavior = YES;
    return @[esc];
}
- (void)dmEscape { [[DMDownloadsPanel shared] searchEscape]; }
- (BOOL)becomeFirstResponder {
    if (![[DMDownloadsPanel shared] searchFieldWillFocus]) return NO;
    BOOL ok = [super becomeFirstResponder];
    if (!ok) [[DMDownloadsPanel shared] searchFieldDidUnfocus];
    return ok;
}
- (BOOL)resignFirstResponder {
    BOOL ok = [super resignFirstResponder];
    if (ok) [[DMDownloadsPanel shared] searchFieldDidUnfocus];
    return ok;
}
@end

// The Mac's arrow under the panel (1.7.5 item 5, common/MenuArrow.h): a stack's list on a Mac opens over the stack with an arrow pointing at it. Its
// own view in the panel's window, just above the panel (the panel clips to its rounded corners): the panel's blur, masked to the arrow, and the
// panel's border along its two sides; its band covers the panel's bottom edge where it joins, so the outline runs on into the arrow. Its anchor is
// the panel's (the stack's middle on the panel's bottom edge), so the same pop-up, move and fade look like one shape.
static const CGFloat kPanelCorner = 18.0;   // (the panel's corner radius, -presentItems:)
static const CGFloat kPanelArrowBand = 1.0;   // (the arrow's band over the panel's edge: covers the 0.5 pt border there)
// (dir: MSBDArrowDown, or with the Dock at a screen side MSBDArrowRight / MSBDArrowLeft on the panel's side edge)
static UIView *DMPanelArrowMake(int dir) {
    const CGFloat W = kMSBDArrowWidth, H = kMSBDArrowHeight, o = kPanelArrowBand;
    BOOL sideways = dir == MSBDArrowRight || dir == MSBDArrowLeft;
    UIView *arrow = [[UIView alloc] initWithFrame:sideways ? CGRectMake(0, 0, H + o, W) : CGRectMake(0, 0, W, H + o)];
    arrow.userInteractionEnabled = NO; arrow.accessibilityElementsHidden = YES;
    UIVisualEffectView *fx = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThickMaterial]];   // (the panel's)
    fx.frame = arrow.bounds; fx.userInteractionEnabled = NO;
    CGPathRef fill = MSBDArrowPathCreate(W, H, o, dir, false), sides = MSBDArrowPathCreate(W, H, o, dir, true);
    UIView *mask = [[UIView alloc] initWithFrame:fx.bounds];
    CAShapeLayer *shape = [CAShapeLayer layer];
    shape.frame = mask.bounds; shape.path = fill; shape.fillColor = [UIColor blackColor].CGColor;
    [mask.layer addSublayer:shape];
    fx.maskView = mask;   // (a blur view is masked through its mask view)
    [arrow addSubview:fx];
    CAShapeLayer *line = [CAShapeLayer layer];   // (the panel's border, 0.5 pt inside its edge: the sides' line a quarter point up to meet it)
    line.frame = dir == MSBDArrowRight ? CGRectOffset(arrow.bounds, -0.25, 0) : dir == MSBDArrowLeft ? CGRectOffset(arrow.bounds, 0.25, 0) : CGRectOffset(arrow.bounds, 0, -0.25);
    line.path = sides; line.fillColor = nil;
    line.strokeColor = [UIColor colorWithWhite:0.5 alpha:0.35].CGColor; line.lineWidth = 0.5;
    [arrow.layer addSublayer:line];
    CGPathRelease(fill); CGPathRelease(sides);
    return arrow;
}
@implementation DMDownloadsPanelView
- (BOOL)accessibilityPerformEscape { DMLog(@"[downloads] closes: escape (assistive feature)"); [[DMDownloadsPanel shared] dismissAnimated:YES]; return YES; }
@end
// Stack Style Mac: the Mac style's fan. Its view covers the panel's window and is see-through: a touch on none of its items (or its top pill) goes through to what
// is under it, and so closes the stack as any touch outside does -- a Mac's fan is only its items. (The items sit in a list that does not scroll.)
@interface DMDownloadsFanView : UIView
@end
@implementation DMDownloadsFanView
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *v = [super hitTest:point withEvent:event];
    return (v == self || [v isKindOfClass:[UIScrollView class]]) ? nil : v;
}
- (BOOL)accessibilityPerformEscape { DMLog(@"[downloads] closes: escape (assistive feature)"); [[DMDownloadsPanel shared] dismissAnimated:YES]; return YES; }
@end
@implementation DMDownloadsPanel
static void DMFrontAppChangedCallback(CFNotificationCenterRef c, void *observer, CFNotificationName name, const void *object, CFDictionaryRef info) {
    DMDownloadsPanel *p = (__bridge DMDownloadsPanel *)observer;
    if ([p isOpen] && name && CFEqual(name, CFSTR("com.besiktasliseba.dockmagnification/frontAppChanged")) && [p frontOfItsTap]) return;
    if ([p isOpen]) { DMLog([NSString stringWithFormat:@"[downloads] closes: %@", (__bridge NSString *)name]); [p dismissAnimated:YES]; }
}
+ (instancetype)shared {
    static DMDownloadsPanel *p; static dispatch_once_t once;
    dispatch_once(&once, ^{
        p = [DMDownloadsPanel new];
        // MacStatusBar posts this whenever the real frontmost app changes (very often a full-screen one) — closes the panel if it is
        // still open from a previous context, rather than leaving it anchored to a Dock icon that is no longer the reason to look at it.
        CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), (__bridge const void *)p, DMFrontAppChangedCallback,
                                         CFSTR("com.besiktasliseba.dockmagnification/frontAppChanged"), NULL, CFNotificationSuspensionBehaviorCoalesce);
        // a tap or click in any app (MacAppBridge tells us; an app's own touches never pass through SpringBoard) closes the panel too, like a menu
        CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), (__bridge const void *)p, DMFrontAppChangedCallback,
                                         CFSTR("com.besiktasliseba.appbridge.anytouch"), NULL, CFNotificationSuspensionBehaviorDeliverImmediately);
        // a Guided Access session starting (1.3.7, audit M-7): the panel goes -- its files open other apps, and it is ours, not SpringBoard's, so
        // Guided Access would not stop it
        __weak DMDownloadsPanel *wp = p;
        MSBDGuidedAccessObserve(^{ DMDownloadsPanel *x = wp; if (x && [x isOpen] && MSBDGuidedAccessActive()) { DMLog(@"[downloads] closes: Guided Access started"); [x dismissAnimated:NO]; } });
    });
    return p;
}
- (BOOL)isOpen { return self.panel.superview != nil; }

// MilkyWay's windows float at window level 1033, above the Dock window (25), and would cover the panel. While the panel is
// open the Dock window is raised above them (still below the Cover Sheet at 1050) and put back afterwards.
static const CGFloat kPanelWindowLevel = 1036.0;

// DOCK BUG #1 FIX: the alpha/hidden overrides above (gKeepDockVisible) were not enough on their own -- the Dock's
// icons could still vanish while a fully full-screen app (not windowed) was frontmost, because SBFloatingDockController
// itself tracks a separate "is the floating dock presented" state that governs more than just alpha/hidden, and our
// overrides never touched it. Found the real, intended mechanism instead of fighting it: SBFloatingDockController (the
// object SpringBoard itself already owns -- reached via SBIconController.sharedInstance's own "_floatingDockController"
// ivar, never alloc/init'd by us) exposes plain present/dismiss methods that ask IT to manage its own internal assertion,
// the exact same machinery Apple's own 3D Touch/folder-over-full-screen-app behaviour already uses successfully -- so this
// never creates an SBFloatingDockBehaviorAssertion ourselves (the thing that crashed SpringBoard twice tonight). Confirmed
// live before wiring this in: opened Safari full screen (isFloatingDockPresented=0, no Dock on screen), called
// -presentFloatingDockIfDismissedAnimated:completionHandler: and the Dock appeared ON TOP of Safari with NO blocking veil
// and Safari's own content still interactive-looking (cursor still blinking in the search field) -- unlike the native
// 3D Touch menu path the owner described, which does the same but blocks/freezes the app underneath. Called
// -dismissFloatingDockIfPresentedAnimated:completionHandler: afterwards and it cleanly reversed, dock gone, no crash,
// tested over several present/dismiss cycles with SpringBoard's PID unchanged throughout.
// iPadOS 15 keeps the one floating Dock controller in SBIconController's `_floatingDockController` ivar. iPadOS 16 has none there: each
// window scene makes its own (-[SBIconController createFloatingDockControllerForWindowScene:]) and hands it out as
// -[SBWindowScene floatingDockController]. Bug (iPad 2 on 16.7.7): tapping the Downloads icon resprung SpringBoard twice -- the old
// `valueForKey:@"_floatingDockController"` threw NSUnknownKeyException (valueForUndefinedKey:) on 16 and nothing caught it. Now the ivar is only
// read if it exists, then the Dock window's own scene is asked, and if neither answers the Dock-visibility step is simply skipped.
// 1.8.6 (tv-parity row 41): another display (the TV) has its own Dock and its own controller. Asked with the window the panel hangs from, the
// controller is that window's own scene's -- the panel opened from the TV's Dock holds and lets go of the TV's Dock, no longer the iPad's (it closed
// with the iPad's Dock and kept the TV's from hiding). nil: as before (15's one controller, else the first scene that has a Dock).
static id DMFloatingDockControllerFor(UIWindow *w) {
    SEL sceneCtrl = NSSelectorFromString(@"floatingDockController");
    UIWindowScene *ws = w.windowScene;
    if (ws && [ws respondsToSelector:sceneCtrl]) {   // (the iPad's window too, 660: left to the first scene below that has a Dock, it could be the other display's)
        id ctrl = ((id (*)(id, SEL))objc_msgSend)(ws, sceneCtrl);
        if (ctrl) { static __weak id told; if (told != ctrl && ws.screen != [UIScreen mainScreen]) { told = ctrl; DMLog(@"[downloads] the panel holds another display's Dock (its own window scene's controller)"); } return ctrl; }
    }
    return nil;
}
static __weak UIWindow *gDMDockHostWindow = nil;   // (the window the open panel hangs from: its screen's Dock is the one held)
static id DMFloatingDockControllerObj(void) {
    id own = DMFloatingDockControllerFor(gDMDockHostWindow);
    if (own) return own;
    Class icClass = objc_getClass("SBIconController");
    id ic = (icClass && [(id)icClass respondsToSelector:@selector(sharedInstance)]) ? ((id (*)(id, SEL))objc_msgSend)((id)icClass, @selector(sharedInstance)) : nil;
    if (ic) {
        Ivar iv = class_getInstanceVariable([ic class], "_floatingDockController");
        id ctrl = iv ? object_getIvar(ic, iv) : nil;
        if (ctrl) return ctrl;
    }
    SEL sceneCtrl = NSSelectorFromString(@"floatingDockController");
    Class dockWindowClass = objc_getClass("SBFloatingDockWindow");
    for (UIScene *sc in [UIApplication sharedApplication].connectedScenes) {
        if (![sc isKindOfClass:[UIWindowScene class]] || ((UIWindowScene *)sc).screen != [UIScreen mainScreen]) continue;   // (no window of a display to ask with: the iPad's)
        for (UIWindow *w in ((UIWindowScene *)sc).windows) {
            if (dockWindowClass && ![w isKindOfClass:dockWindowClass]) continue;
            if ([sc respondsToSelector:sceneCtrl]) { id ctrl = ((id (*)(id, SEL))objc_msgSend)(sc, sceneCtrl); if (ctrl) return ctrl; }
        }
    }
    return nil;
}
static BOOL DMFloatingDockIsPresented(void) {
    id ctrl = DMFloatingDockControllerObj();
    SEL sel = @selector(isFloatingDockPresented);
    if (!ctrl || ![ctrl respondsToSelector:sel]) return NO;
    return ((BOOL (*)(id, SEL))objc_msgSend)(ctrl, sel);
}
static void DMFloatingDockPresent(void) {
    id ctrl = DMFloatingDockControllerObj();
    SEL sel = @selector(presentFloatingDockIfDismissedAnimated:completionHandler:);
    if (!ctrl || ![ctrl respondsToSelector:sel]) return;
    ((void (*)(id, SEL, BOOL, id))objc_msgSend)(ctrl, sel, YES, ^{});
}
static void DMFloatingDockDismiss(void) {
    id ctrl = DMFloatingDockControllerObj();
    SEL sel = @selector(dismissFloatingDockIfPresentedAnimated:completionHandler:);
    if (!ctrl || ![ctrl respondsToSelector:sel]) return;
    ((void (*)(id, SEL, BOOL, id))objc_msgSend)(ctrl, sel, YES, ^{});
}

- (void)raiseHostWindow:(UIWindow *)window {
    // (660: another display's stack, opened while the last one still fades: the Dock that one raised goes back first. Still noted as the one held, it
    //  was the only one put back, and this one stayed over everything on its display until the next respring)
    if (self.hostRaised && self.hostWindow != window) [self restoreHostWindowIfIdle];
    if (!self.hostWindow) {
        self.hostWindow = window; self.savedLevel = window.windowLevel;
        self.hostRaised = YES; self.hostExternal = window.screen && window.screen != [UIScreen mainScreen];
        gDMDockHostWindow = window;   // (its screen's Dock: DMFloatingDockControllerObj)
        self.presentedDockOurselves = !DMFloatingDockIsPresented();   // only ours to dismiss later if it wasn't already up (e.g. we're on the Home Screen)
        if (self.presentedDockOurselves) DMFloatingDockPresent();
    }
    if (window.windowLevel < kPanelWindowLevel) window.windowLevel = kPanelWindowLevel;
    extern BOOL gKeepDockVisible; gKeepDockVisible = YES;   // the Dock itself (not just this panel) must not auto-hide while browsing a full-screen app
}
// The display the panel hangs on was unplugged: its Dock went with it.
- (BOOL)hostIsGone { return self.hostExternal && (!self.hostWindow || ![[UIScreen screens] containsObject:self.hostWindow.screen]); }
- (void)restoreHostWindowIfIdle {
    // (asked by the note, not by the window: with an unplugged display's window gone the hold stayed, and the iPad's Dock did not hide in any app any more, 691)
    if (self.panel || !self.hostRaised) return;   // a newer panel is open, or nothing was raised
    BOOL gone = [self hostIsGone];
    self.hostRaised = self.hostExternal = NO;
    // (one owner for the Dock window's level, 1.8.8.2: while MacStatusBar's keyboard rule holds the Dock under the Home Screen -- Rename from an
    //  item's menu here types in Finder with our on-screen keyboard --, the saved level is the one the rule puts back when the keyboard goes:
    //  set here at once, it put the Dock over the keyboard, its bottom row covered, on iPadOS 16.7.7. Without MacStatusBar: as before)
    static BOOL (*afterKeyboard)(UIWindow *, CGFloat) = NULL; static BOOL looked = NO;
    if (!looked) { looked = YES; afterKeyboard = (BOOL (*)(UIWindow *, CGFloat))dlsym(RTLD_DEFAULT, "MSBDDockLevelAfterKeyboard"); }
    if (self.hostWindow && !(afterKeyboard && afterKeyboard(self.hostWindow, self.savedLevel))) self.hostWindow.windowLevel = self.savedLevel;
    self.hostWindow = nil;
    extern BOOL gKeepDockVisible; gKeepDockVisible = NO;
    extern BOOL gDockHoverDismissBlocked; extern BOOL DMDockPointerHovering(void);
    if (gone) self.presentedDockOurselves = NO;   // (nothing to send away: asked now, the iPad's Dock would answer)
    else if (self.presentedDockOurselves) { DMFloatingDockDismiss(); self.presentedDockOurselves = NO; }
    else if (gDockHoverDismissBlocked && !DMDockPointerHovering() && DMFloatingDockIsPresented()) {   // (the pointer had left the Dock while the panel
        DMLog(@"[downloads] panel closed with the pointer away from the Dock: the Dock goes, as SpringBoard wanted");   // was open: its dismissal now)
        DMFloatingDockDismiss();
    }
    gDockHoverDismissBlocked = NO;
    gDMDockHostWindow = nil;
}

// The panel and the Dock are one unit (2026-09-24): while the panel is open, it is checked 10 times a second that the Dock is still really on
// the screen -- SpringBoard's controller still presenting it, its platter inside the screen (the Dock leaves by sliding off, not only by fading, which
// our alpha/hidden guards never saw), visible, not under the Lock Screen / Cover Sheet. The moment it is not, the panel closes with it.
static BOOL DMDockReallyOnScreen(UIWindow *dockWindow) {
    if (!dockWindow || dockWindow.hidden || dockWindow.alpha < 0.05) return NO;
    if (DMFloatingDockControllerObj() && !DMFloatingDockIsPresented()) return NO;
    Class lockClass = objc_getClass("SBLockScreenManager");
    id lm = (lockClass && [(id)lockClass respondsToSelector:@selector(sharedInstance)]) ? ((id (*)(id, SEL))objc_msgSend)((id)lockClass, @selector(sharedInstance)) : nil;
    SEL locked = NSSelectorFromString(@"isUILocked");
    if (lm && [lm respondsToSelector:locked] && ((BOOL (*)(id, SEL))objc_msgSend)(lm, locked)) return NO;
    Class platterClass = objc_getClass("SBFloatingDockPlatterView");
    NSMutableArray *stack = [NSMutableArray arrayWithObject:dockWindow];
    while (stack.count) {
        UIView *v = stack.lastObject; [stack removeLastObject];
        if (platterClass && [v isKindOfClass:platterClass] && v.window) {
            CALayer *pl = v.layer.presentationLayer ?: v.layer;
            CGRect r = [v.superview convertRect:pl.frame toView:nil];   // (where it is drawn right now, mid-animation too)
            CGFloat alpha = 1.0; for (UIView *x = v; x; x = x.superview) alpha *= (x.layer.presentationLayer ?: x.layer).opacity * (x.hidden ? 0 : 1);
            CGRect screen = dockWindow.bounds;
            return alpha > 0.05 && CGRectGetMaxY(r) > 1.0 && CGRectGetMinY(r) < CGRectGetMaxY(screen) - 8.0 && CGRectIntersectsRect(r, screen);
        }
        [stack addObjectsFromArray:v.subviews];
    }
    return NO;
}
// The real front app (SpringBoard's own answer). MacStatusBar's tick also posts frontAppChanged, but it does not run with the stock status bar.
static NSString *DMDownloadsFrontBundle(void) {
    id sb = [UIApplication sharedApplication]; SEL s = NSSelectorFromString(@"_accessibilityFrontMostApplication");
    id app = [sb respondsToSelector:s] ? ((id (*)(id, SEL))objc_msgSend)(sb, s) : nil;
    return [app respondsToSelector:@selector(bundleIdentifier)] ? ([app bundleIdentifier] ?: @"") : @"";
}
// The App Switcher (iOS 15: SBMainSwitcherViewController, iOS 16: SBMainSwitcherControllerCoordinator). On the iPad the Dock stays on the screen in
// the App Switcher, so the Dock rule below never closed the panel: it stayed open on top of the switcher's cards and was still open after it (iPad 2,
// 26 Sep, layering audit row 20). The panel now closes when the switcher comes up, like the menus do.
static BOOL DMDownloadsSwitcherVisible(void) {
    id sw = nil;
    Class vc = objc_getClass("SBMainSwitcherViewController"), co = objc_getClass("SBMainSwitcherControllerCoordinator");
    SEL shared = @selector(sharedInstance), ifExists = NSSelectorFromString(@"sharedInstanceIfExists");
    if (vc && [(id)vc respondsToSelector:shared]) sw = ((id (*)(id, SEL))objc_msgSend)((id)vc, shared);
    else if (co && [(id)co respondsToSelector:ifExists]) sw = ((id (*)(id, SEL))objc_msgSend)((id)co, ifExists);
    for (NSString *name in @[@"isAnySwitcherVisible", @"isMainSwitcherVisible"]) {
        SEL sel = NSSelectorFromString(name);
        if ([sw respondsToSelector:sel] && ((BOOL (*)(id, SEL))objc_msgSend)(sw, sel)) return YES;
    }
    return NO;
}
static BOOL DMDLScreenDark(void) {
    static int token = NOTIFY_TOKEN_INVALID; uint64_t dark = 0;
    if (token == NOTIFY_TOKEN_INVALID && notify_register_check("com.apple.springboard.hasBlankedScreen", &token) != NOTIFY_STATUS_OK) { token = NOTIFY_TOKEN_INVALID; return NO; }
    return notify_get_state(token, &dark) == NOTIFY_STATUS_OK && dark != 0;
}
// (An item on the finger keeps the panel, -dismissAnimated:. With the screen off, or the display it stands on unplugged, the press may never say that it
//  ended, and nothing asks again: put back, not dropped.)
- (void)putBackLifted {
    if (!self.dragLifted) return;
    void (*end)(CGPoint, BOOL, BOOL) = (void (*)(CGPoint, BOOL, BOOL))dlsym(RTLD_DEFAULT, "MSBDFinderDragEndAt");
    if (end) end(CGPointZero, NO, NO);
    self.dragRow = nil; self.dragLifted = NO; self.dismissAfterDrag = NO;
}
// The tap that opened it can bring the front app along: with a display connected and an app there in front, a tap on the iPad's Dock makes the iPad's app the one
// in front, a moment later. That was taken for another app coming forward, and the first tap on Downloads opened the stack and closed it again (664, P1x).
static BOOL DMDLMoreDisplays(void) { return [UIScreen screens].count > 1; }
- (BOOL)frontOfItsTap { return DMDLMoreDisplays() && CACurrentMediaTime() - self.openedAt < 1.2; }
- (void)startDockWatch {
    [self.dockWatch invalidate];   // (a panel closed and opened again within a tick: the old watch, with the old front app and size, stops now)
    self.openedAt = CACurrentMediaTime();
    __weak DMDownloadsPanel *weakSelf = self;
    __block int misses = 0, switcherTicks = 0;
    CGSize openedIn = (self.hostWindow ?: self.panel.window).bounds.size;
    __block NSString *front = DMDownloadsFrontBundle();
    NSTimer *t = [NSTimer timerWithTimeInterval:0.1 repeats:YES block:^(NSTimer *timer) {
        DMDownloadsPanel *me = weakSelf;
        if (!me || !me.panel) { [timer invalidate]; return; }
        if (DMDLScreenDark()) {   // (677: on an iPad without a passcode nothing else told it, and this watch looked ten times a second all night)
            DMLog(@"[downloads] the screen went off: the panel closes");
            [timer invalidate]; [me putBackLifted]; [me dismissAnimated:NO]; return;
        }
        if ([me hostIsGone]) {
            DMLog(@"[downloads] its display was unplugged: the panel closes");
            [timer invalidate]; [me putBackLifted]; [me dismissAnimated:NO]; return;
        }
        if (me.dragLifted) { misses = 0; switcherTicks = 0; return; }   // (an item on the finger: the panel goes when it is dropped)
        CGSize now = (me.hostWindow ?: me.panel.window).bounds.size;
        if (!CGSizeEqualToSize(now, openedIn)) {   // turned: the Dock re-lays out and the panel would point at the wrong place
            DMLog(@"[downloads] the screen turned: the panel closes");
            [timer invalidate]; [me dismissAnimated:NO]; return;
        }
        NSString *frontNow = DMDownloadsFrontBundle();
        if (![frontNow isEqualToString:front] && [me frontOfItsTap]) front = frontNow;
        if (![frontNow isEqualToString:front]) {   // another app came to the front
            DMLog(@"[downloads] the front app changed: the panel closes");
            [timer invalidate]; [me dismissAnimated:YES]; return;
        }
        if (!DMDownloadsSwitcherVisible()) switcherTicks = 0;
        else if (++switcherTicks >= 2) {   // (two ticks in a row, 0.2 s: not a passing reading)
            DMLog(@"[downloads] the App Switcher came up: the panel closes");
            [timer invalidate]; [me dismissAnimated:YES]; return;
        }
        if (DMDockReallyOnScreen(me.hostWindow ?: me.panel.window)) { misses = 0; return; }
        if (++misses < 2) return;   // (two ticks in a row: not a one-frame glitch)
        DMLog(@"[downloads] the Dock left the screen: the panel closes with it");
        [timer invalidate];
        [me dismissAnimated:YES];
    }];
    [[NSRunLoop mainRunLoop] addTimer:t forMode:NSRunLoopCommonModes];
    self.dockWatch = t;
}
- (void)dismissAnimated:(BOOL)animated {
    // (an item being dragged out: the panel's row carries the touch, so the panel stays -- faded out -- until the drop, then goes)
    if (self.dragLifted) { self.dismissAfterDrag = YES; return; }
    // (an item's menu still open over it goes with it -- the Dock left, another app came forward: 1.8.8.1; a row of the menu closed it already)
    if (DMDLItemMenuOpen()) { DMLog(@"[downloads] the panel closes with an item's menu open: the menu goes too"); DMDLItemMenuClose(); }
    // (search: the keyboard goes and SpringBoard's keyboard focus goes back first; the search is gone with the panel, the next one opens empty)
    DMDownloadsSearchField *field = self.searchField;
    if (field.isFirstResponder) [field resignFirstResponder];
    [self searchFieldDidUnfocus];
    [self holdKeys:NO];   // (the keys go back to whoever had them: the app's window, or SpringBoard's own windows)
    self.searchField = nil; self.list = nil; self.emptyLabel = nil; self.completedItems = nil; self.items = nil; self.searchIndex = nil; self.results = nil;
    self.rowPool = nil; self.macView = 0; self.macMore = nil; self.searchPending = NO; self.searchEdits++;   // (a search still waiting for its pause never runs)
    gDLStackOpen = NO;
    gDLThumbGen++;   // (smoothness: thumbnails asked for by this panel and not begun are not decoded)
    UIView *panel = self.panel, *shield = self.shield, *arrow = self.arrow;
    UITapGestureRecognizer *outsideTap = self.outsideTap;
    [self.dockWatch invalidate]; self.dockWatch = nil;
    self.panel = nil; self.shield = nil; self.outsideTap = nil; self.arrow = nil;
    DMDLPanelOpenedOrClosed(NO);
    [shield removeFromSuperview];
    [outsideTap.view removeGestureRecognizer:outsideTap];
    if (!panel) { [arrow removeFromSuperview]; [self restoreHostWindowIfIdle]; return; }
    MSBDReclaimHeapSoon();
    if (!animated) { [panel removeFromSuperview]; [arrow removeFromSuperview]; [self restoreHostWindowIfIdle]; return; }
    BOOL rm = MSBReduceMotion();   // (Reduce Motion: a fade with only a tiny scale)
    CGAffineTransform away = rm ? CGAffineTransformMakeScale(kMSBRMScale, kMSBRMScale) : CGAffineTransformMakeScale(0.94, 0.94);
    [UIView animateWithDuration:0.14 delay:0 options:rm ? UIViewAnimationOptionCurveEaseInOut : UIViewAnimationOptionCurveEaseIn animations:^{
        panel.alpha = 0.0; panel.transform = away;
        arrow.alpha = 0.0; arrow.transform = away;   // (about the same point as the panel: one shape)
    } completion:^(BOOL f) { [panel removeFromSuperview]; [arrow removeFromSuperview]; [self restoreHostWindowIfIdle]; }];
}

- (void)toggleFromIcon:(UIView *)icon {
    if ([self isOpen]) { DMLog(@"[downloads] closes: its icon was tapped again"); [self dismissAnimated:YES]; return; }
    if (MSBDGuidedAccessActive()) { DM_FEATURE_MARK("downloads-guided-access"); DMLog(@"[downloads] not opened: Guided Access runs"); return; }   // (1.3.7, audit M-7)
    UIWindow *window = icon.window;
    if (!window) return;
    // (smoothness: open at once from the warm list, then read the folders again behind the open stack -- -dm_refreshOpenFromDisk)
    if (DMDLWarmUsable()) {
        DM_FEATURE_MARK("downloads-warm-open");
        CFAbsoluteTime t0 = CFAbsoluteTimeGetCurrent();
        [self presentItems:gDLSnapItems sources:gDLSnapSources fromIcon:icon];
        DMLog([NSString stringWithFormat:@"[downloads] opened from the warm list in %.1f ms (%lu items)", (CFAbsoluteTimeGetCurrent() - t0) * 1000.0, (unsigned long)gDLSnapItems.count]);
        [self dm_refreshOpenFromDisk];
        return;
    }
    __weak UIView *weakIcon = icon;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        CFAbsoluteTime started = CFAbsoluteTimeGetCurrent();
        NSString *key = DMDLSourcesKeyNow();
        NSArray<DMDownloadSource *> *sources = DMDLStackSources();
        NSArray<DMDownload *> *items = DMDLStackItems(sources);
        DMLog([NSString stringWithFormat:@"[downloads] scan took %.2f s", CFAbsoluteTimeGetCurrent() - started]);
        dispatch_async(dispatch_get_main_queue(), ^{
            DMDLSnapshotSet(sources, items, key);   // (the warm list from now on)
            UIView *strongIcon = weakIcon;
            if (!strongIcon.window || [self isOpen] || MSBDGuidedAccessActive()) return;   // (a session that started during the scan: not opened)
            [self presentItems:items sources:sources fromIcon:strongIcon];
            [self dm_buildSearchIndex:sources];
        });
    });
}
// The search index, built while the panel is opening (typing before it is ready searches what the panel shows). The Mac style has no search field.
- (void)dm_buildSearchIndex:(NSArray<DMDownloadSource *> *)sources {
    UIView *panel = self.panel;
    if (!panel || self.macView) return;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        CFAbsoluteTime t0 = CFAbsoluteTimeGetCurrent();
        NSArray<DMDownload *> *index = DMSearchIndex(sources);
        DMLog([NSString stringWithFormat:@"[downloads] search index: %lu items in %.2f s", (unsigned long)index.count, CFAbsoluteTimeGetCurrent() - t0]);
        dispatch_async(dispatch_get_main_queue(), ^{
            if (self.panel != panel || !panel) return;   // (closed, or another panel since)
            self.searchIndex = index;
            if (self.searchField.text.length) [self searchChanged];
        });
    });
}
// Opened from the warm list: the folders read again behind it. What changed is updated in place (-dm_applyMergedItemsInOpenPanel); another choice in
// Downloads From (its rows post nothing) gives the tweak's panel its folder buttons again. Then the search index, from what was read.
- (void)dm_refreshOpenFromDisk {
    UIView *panel = self.panel;
    if (!panel) return;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSString *key = DMDLSourcesKeyNow();
        NSArray<DMDownloadSource *> *sources = DMDLStackSources();
        NSArray<DMDownload *> *items = DMDLStackItems(sources);
        dispatch_async(dispatch_get_main_queue(), ^{
            DMDLSnapshotSet(sources, items, key);
            if (self.panel != panel || ![self isOpen]) return;
            BOOL sourcesChanged = !DMDLSameSources(self.sources, sources), itemsChanged = !DMDLSameItems(self.completedItems, items);
            DMLog([NSString stringWithFormat:@"[downloads] read again behind the open stack: %@, %@", sourcesChanged ? @"other sources" : @"same sources", itemsChanged ? @"other items" : @"same items"]);
            self.sources = sources;
            if (sourcesChanged && !self.macView) [self dm_buildHeader];
            if (itemsChanged) { self.completedItems = items; [self dm_applyMergedItemsInOpenPanel]; }
            [self dm_buildSearchIndex:sources];
        });
    });
}

- (void)presentItems:(NSArray<DMDownload *> *)items sources:(NSArray<DMDownloadSource *> *)sources fromIcon:(UIView *)icon {
    UIWindow *window = icon.window;
    self.sources = sources;
    self.completedItems = items ?: @[];
    items = DMMergeActiveAndCompleted(self.completedItems);
    DMDLPanelOpenedOrClosed(YES);
    gDLStackOpen = YES;
    [self raiseHostWindow:window];
    DMLog([NSString stringWithFormat:@"[downloads] panel with %lu items from %lu sources", (unsigned long)items.count, (unsigned long)sources.count]);

    // A tap anywhere dismisses the panel, but — unlike a Haptic Touch menu, which freezes the app behind it — nothing here blocks or
    // freezes the app: this is a plain, non-interactive UIView (not a UIControl swallowing touches), and the dismiss gesture itself has
    // cancelsTouchesInView = NO, so the very same touch still reaches the app underneath too (a scroll still scrolls, a button underneath
    // still responds), the tap only additionally also closes the panel.
    UIView *shield = [[UIView alloc] initWithFrame:window.bounds];
    shield.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    shield.userInteractionEnabled = NO;
    shield.backgroundColor = [UIColor clearColor];
    [window addSubview:shield];
    self.shield = shield;

    UITapGestureRecognizer *outsideTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(shieldTapped)];
    outsideTap.cancelsTouchesInView = NO;
    outsideTap.delegate = self;
    [window addGestureRecognizer:outsideTap];
    self.outsideTap = outsideTap;
    if (MSBD_DL_STYLE_SHIPPED && gDLStyle == MSBD_DL_STYLE_MAC) { [self dm_presentMacItems:items fromIcon:icon window:window]; return; }   // (Stack Style Mac: the fan or the grid)

    // A list that grows upward from the icon: newest at the bottom (closest to the icon), older ones above it, scrollable.
    // It gets as tall as the room above the Dock allows (never under the status bar), at most 10 rows before it scrolls.
    const CGFloat width = 360.0, pad = 8.0, rowH = 56.0, headerH = 42.0, gap = kMSBDArrowHeight + kMSBDArrowTipGap, footerH = 30.0, searchH = kSearchRowH;   // (gap: the arrow, its tip 3 pt above the stack)
    CGRect iconFrame = [icon.superview convertRect:icon.frame toView:window];
    extern int gDockSideApplied;
    int dockSide = window.screen == [UIScreen mainScreen] ? gDockSideApplied : 0;   // (Settings > Dock > Position: beside the Dock, level with the stack; the whole height to grow in)
    CGFloat room = dockSide ? window.bounds.size.height - 12.0 - 54.0 : iconFrame.origin.y - gap - 54.0;   // 54: keeps clear of the status bar
    NSUInteger fit = (NSUInteger)MAX(1.0, floor((room - headerH - footerH - searchH - 2 * pad) / rowH));
    NSUInteger visible = items.count ? MIN(MIN(items.count, fit), 10) : 0;
    CGFloat listH = items.count ? visible * rowH : 64.0;
    CGFloat height = headerH + pad + listH + pad + footerH + searchH;
    CGFloat x = MIN(MAX(CGRectGetMidX(iconFrame) - width / 2.0, 12.0), window.bounds.size.width - width - 12.0);
    CGFloat y = iconFrame.origin.y - gap - height;
    int arrowDir = MSBDArrowDown;
    if (dockSide) {
        CGRect platter = [icon.superview convertRect:icon.superview.bounds toView:window], source = iconFrame;   // (from the Dock's inner edge, as the icons' menus: the arrow clear of the Dock)
        source.origin.x = dockSide == MSBDDockRight ? CGRectGetMinX(platter) : CGRectGetMaxX(platter) - source.size.width;
        // (and its arrow at the stack's middle at the Dock's bottom end: the panel goes as low as the Dock itself may, its end margin, when its arrow needs it --
        //  kept 12 pt over the bottom, the arrow missed the iPad 2's stack by 5.4 pt, 1.8.2.2 F2)
        CGRect place = MSBDArrowSideMenuFrameReaching(CGRectMake(0, 0, width, height), source, CGRectMake(12.0, 54.0, window.bounds.size.width - 24.0, window.bounds.size.height - 66.0),
                                                      CGRectMake(12.0, 54.0, window.bounds.size.width - 24.0, window.bounds.size.height - kMSBDDockSideEndMargin - 54.0), kMSBDArrowHeight, kMSBDArrowTipGap, kPanelCorner, kMSBDArrowWidth, dockSide == MSBDDockRight, &arrowDir);
        if (arrowDir != MSBDArrowNone) { x = CGRectGetMinX(place); y = CGRectGetMinY(place); }
        else { arrowDir = MSBDArrowDown; x = dockSide == MSBDDockRight ? source.origin.x - gap - width : CGRectGetMaxX(source) + gap; y = MAX(54.0, window.bounds.size.height - 12.0 - height); }
    }
    self.items = items; self.results = items; self.searchIndex = nil;
    self.openListH = listH; self.openBottom = y + height; self.keyboardTop = CGFLOAT_MAX;
    self.arrowDir = arrowDir; self.stackMidY = CGRectGetMidY(iconFrame);

    UIVisualEffectView *panel = [[DMDownloadsPanelView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThickMaterial]];
    panel.accessibilityViewIsModal = YES;   // (assistive features stay in the panel while it is open; the escape gesture closes it)
    panel.layer.cornerRadius = 18.0; panel.layer.cornerCurve = kCACornerCurveContinuous; panel.clipsToBounds = YES;
    panel.layer.borderWidth = 0.5; panel.layer.borderColor = [UIColor colorWithWhite:0.5 alpha:0.35].CGColor;
    panel.frame = CGRectMake(x, y, width, height);   // (the parts below follow its height when a search grows or shrinks the list)
    UIView *content = panel.contentView;

    // header: one button per download folder (Safari, Reynard, ...)
    [self dm_buildHeaderIn:content width:width];
    UIView *line = [[UIView alloc] initWithFrame:CGRectMake(pad, headerH - 0.5, width - 2 * pad, 0.5)];
    line.backgroundColor = [UIColor colorWithWhite:0.5 alpha:0.35];
    [content addSubview:line];

    UILabel *empty = [[UILabel alloc] initWithFrame:CGRectMake(0, headerH + pad, width, listH)];
    empty.text = @"No recent downloads"; empty.textAlignment = NSTextAlignmentCenter;
    empty.font = [UIFont systemFontOfSize:14]; empty.textColor = [UIColor secondaryLabelColor];
    empty.autoresizingMask = UIViewAutoresizingFlexibleHeight;
    empty.hidden = items.count > 0;
    [content addSubview:empty];
    self.emptyLabel = empty;
    UIScrollView *scroll = [[UIScrollView alloc] initWithFrame:CGRectMake(pad, headerH + pad, width - 2 * pad, listH)];
    scroll.showsVerticalScrollIndicator = YES; scroll.alwaysBounceVertical = YES;
    scroll.autoresizingMask = UIViewAutoresizingFlexibleHeight;
    scroll.hidden = !items.count;
    [content addSubview:scroll];
    self.list = scroll;
    // (a pointer's secondary click on an item: its menu, from UIKit's ask -- -dm_secondaryClickIn:at:, 1.8.8.1; only with Finder's menu here)
    gDLPressTouch = nil; gDLPressButtons = 0; gDLPressTaken = 0; self.holdMenuOpened = NO;
    if (DMDLItemMenuFn()) [scroll addInteraction:[[UIContextMenuInteraction alloc] initWithDelegate:self]];
    NSArray<UIView *> *built = [self fillList:items];
    NSArray<UIView *> *rows = [built subarrayWithRange:NSMakeRange(0, visible)];   // (the ones on the screen pop up below)

    // footer: a quiet "Downloads From..." link to the browser picker in Settings (like "Open in Finder" under a macOS stack), and under it,
    // between its own lines, the search field. Both stay at the bottom (flexible top margin) when a search changes the list's height.
    UIView *foot = [[UIView alloc] initWithFrame:CGRectMake(0, height - footerH - searchH, width, footerH + searchH)];
    foot.autoresizingMask = UIViewAutoresizingFlexibleTopMargin;
    [content addSubview:foot];
    UIView *footLine = [[UIView alloc] initWithFrame:CGRectMake(pad, 0, width - 2 * pad, 0.5)];
    footLine.backgroundColor = [UIColor colorWithWhite:0.5 alpha:0.35];
    [foot addSubview:footLine];
    UIButton *from = [UIButton buttonWithType:UIButtonTypeSystem];
    [from setTitle:@"Downloads From…" forState:UIControlStateNormal];
    from.titleLabel.font = [UIFont systemFontOfSize:13];
    [from setTitleColor:[UIColor secondaryLabelColor] forState:UIControlStateNormal];
    [from setTitleColor:[UIColor tertiaryLabelColor] forState:UIControlStateHighlighted];
    UIImage *gear = [UIImage systemImageNamed:@"gearshape" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:12 weight:UIImageSymbolWeightRegular]];   // (a small gear on the left: it opens Settings)
    if (gear) { [from setImage:gear forState:UIControlStateNormal]; from.tintColor = [UIColor secondaryLabelColor]; [from setTitle:@" Downloads From…" forState:UIControlStateNormal]; }
    from.accessibilityLabel = @"Downloads From…"; from.accessibilityHint = @"Opens Settings to choose the apps whose downloads are shown.";   // (assistive features, 1.3.7)   // (a space between gear and text)
    [from sizeToFit];
    CGFloat fw = from.bounds.size.width + 16.0 + (gear ? 4.0 : 0.0);
    from.frame = CGRectMake(width - pad - fw, 1.0, fw, footerH - 2.0);
    from.pointerInteractionEnabled = YES;
    from.accessibilityIdentifier = @"DMDownloadsFrom";
    [from addTarget:self action:@selector(sourcesTapped:) forControlEvents:UIControlEventTouchUpInside];
    [foot addSubview:from];
    // the search field: the Mac's rounded field with a magnifying glass, "Search" and a clear button, between a line above and one below
    UIView *searchLine = [[UIView alloc] initWithFrame:CGRectMake(pad, footerH, width - 2 * pad, 0.5)];
    searchLine.backgroundColor = footLine.backgroundColor;
    [foot addSubview:searchLine];
    DMDownloadsSearchField *field = [[DMDownloadsSearchField alloc] initWithFrame:CGRectMake(pad + 2.0, footerH + 7.0, width - 2 * pad - 4.0, 28.0)];
    field.placeholder = @"Search";
    field.font = [UIFont systemFontOfSize:14];
    field.clearButtonMode = UITextFieldViewModeAlways;   // (like the Mac: the x shows whenever there is text)
    field.autocorrectionType = UITextAutocorrectionTypeNo; field.autocapitalizationType = UITextAutocapitalizationTypeNone;
    field.spellCheckingType = UITextSpellCheckingTypeNo; field.smartQuotesType = UITextSmartQuotesTypeNo; field.smartDashesType = UITextSmartDashesTypeNo;
    field.returnKeyType = UIReturnKeySearch; field.enablesReturnKeyAutomatically = YES;
    field.accessibilityIdentifier = @"DMDownloadsSearch";
    field.delegate = self;
    [field addTarget:self action:@selector(searchTyped) forControlEvents:UIControlEventEditingChanged];   // (smoothness: after a pause in the typing)
    [foot addSubview:field];
    self.searchField = field;
    UIView *searchLine2 = [[UIView alloc] initWithFrame:CGRectMake(pad, footerH + searchH - 6.5, width - 2 * pad, 0.5)];
    searchLine2.backgroundColor = footLine.backgroundColor;
    [foot addSubview:searchLine2];

    panel.frame = CGRectMake(x, y, width, height);
    panel.alpha = 0.0;
    // (the point it pops up from: the arrow's tip, level with the stack)
    panel.layer.anchorPoint = arrowDir == MSBDArrowDown ? CGPointMake((CGRectGetMidX(iconFrame) - x) / width, 1.0) : CGPointMake(arrowDir == MSBDArrowRight ? 1.0 : 0.0, (CGRectGetMidY(iconFrame) - y) / height);
    panel.frame = CGRectMake(x, y, width, height);   // the anchor point moved the frame; put it back
    BOOL rm = MSBReduceMotion();   // (Reduce Motion: the panel fades in with only a tiny scale, the rows with it: no pop-up from the icon)
    panel.transform = rm ? CGAffineTransformMakeScale(kMSBRMScale, kMSBRMScale) : CGAffineTransformMakeScale(0.9, 0.9);
    [window addSubview:panel];
    self.panel = panel;
    {   // the arrow under the panel, pointing at the stack: under its middle, never into the rounded corners (MSBDArrowOffset)
        UIView *arrow = DMPanelArrowMake(arrowDir);
        BOOL sideways = arrowDir != MSBDArrowDown;
        CGFloat off = sideways ? MSBDArrowOffsetY(CGRectMake(x, y, width, height), CGRectGetMidY(iconFrame), kPanelCorner, kMSBDArrowWidth) : MSBDArrowOffset(CGRectMake(x, y, width, height), CGRectGetMidX(iconFrame), kPanelCorner, kMSBDArrowWidth);
        CGRect af = !sideways ? CGRectMake(x + off - kMSBDArrowWidth / 2.0, y + height - kPanelArrowBand, kMSBDArrowWidth, kMSBDArrowHeight + kPanelArrowBand)
                  : arrowDir == MSBDArrowRight ? CGRectMake(x + width - kPanelArrowBand, y + off - kMSBDArrowWidth / 2.0, kMSBDArrowHeight + kPanelArrowBand, kMSBDArrowWidth)
                  : CGRectMake(x - kMSBDArrowHeight, y + off - kMSBDArrowWidth / 2.0, kMSBDArrowHeight + kPanelArrowBand, kMSBDArrowWidth);
        CGPoint panelAnchorAt = sideways ? CGPointMake(arrowDir == MSBDArrowRight ? x + width : x, CGRectGetMidY(iconFrame)) : CGPointMake(CGRectGetMidX(iconFrame), y + height);
        arrow.layer.anchorPoint = CGPointMake((panelAnchorAt.x - af.origin.x) / af.size.width, (panelAnchorAt.y - af.origin.y) / af.size.height);   // (the panel's anchor point)
        arrow.frame = af;   // (after the anchor point, as for the panel)
        arrow.alpha = 0.0; arrow.transform = panel.transform;
        [window insertSubview:arrow aboveSubview:panel];   // (above: its band hides the panel's border where they join)
        self.arrow = arrow;
        DM_FEATURE_MARK("downloads-arrow");
        DMLog([NSString stringWithFormat:@"[downloads] the arrow: %.1f pt from the panel's %@ edge (the stack's middle %.1f, panel %@), %.1f pt from the stack",
               off, sideways ? @"top" : @"left", sideways ? CGRectGetMidY(iconFrame) : CGRectGetMidX(iconFrame), NSStringFromCGRect(CGRectMake(x, y, width, height)), sideways ? (arrowDir == MSBDArrowRight ? CGRectGetMinX(iconFrame) - CGRectGetMaxX(af) : CGRectGetMinX(af) - CGRectGetMaxX(iconFrame)) : CGRectGetMinY(iconFrame) - CGRectGetMaxY(af)]);
    }
    UIView *arrowNow = self.arrow;
    [self startDockWatch];
    [self holdKeys:YES];   // (Esc closes it while it is open, also over an app's window: see -holdKeys:)
    {   // (assistive features: the focus goes into the panel -- its first element -- once it is up)
        __weak UIView *wp = panel;
        dispatch_async(dispatch_get_main_queue(), ^{ if (wp && wp == self.panel && (UIAccessibilityIsVoiceOverRunning() || UIAccessibilityIsSwitchControlRunning())) UIAccessibilityPostNotification(UIAccessibilityScreenChangedNotification, nil); });
    }
    MSBAnimate(0.24, 0, 0.86, 0, ^{
        panel.alpha = 1.0; panel.transform = CGAffineTransformIdentity;
        arrowNow.alpha = 1.0; arrowNow.transform = CGAffineTransformIdentity;
    }, nil);
    // the visible rows pop up one after another from the icon, newest first
    if (!rm) for (NSUInteger k = 0; k < rows.count; k++) {
        UIView *row = rows[k];
        // (from the icon: up from below, or from the Dock's side)
        row.alpha = 0.0; row.transform = dockSide ? CGAffineTransformMakeTranslation((dockSide == MSBDDockRight ? 1.0 : -1.0) * (26.0 + 10.0 * k), 0) : CGAffineTransformMakeTranslation(0, 26.0 + 10.0 * k);
        [UIView animateWithDuration:0.26 delay:0.015 * k usingSpringWithDamping:0.88 initialSpringVelocity:0 options:0 animations:^{
            row.alpha = 1.0; row.transform = CGAffineTransformIdentity;
        } completion:nil];
    }
}

// The tweak's header: one button per download folder (Safari, Reynard, ...), each opening its folder. Built again when the sources changed behind an
// open panel (-dm_refreshOpenFromDisk: a Downloads From choice made since the warm list was read).
- (void)dm_buildHeaderIn:(UIView *)content width:(CGFloat)width {
    const CGFloat pad = 8.0, headerH = 42.0;
    for (UIView *v in [content.subviews copy]) if ([v.accessibilityIdentifier isEqualToString:@"DMDownloadsFolder"]) [v removeFromSuperview];
    NSArray<DMDownloadSource *> *sources = self.sources;
    CGFloat count = sources.count, bw = (width - 2 * pad) / MAX(count, 1);
    for (NSUInteger k = 0; k < sources.count; k++) {
        UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
        b.frame = CGRectMake(pad + k * bw, 4, bw, headerH - 8);
        [b setTitle:[@" " stringByAppendingString:((DMDownloadSource *)sources[k]).name] forState:UIControlStateNormal];   // folder symbol + browser name
        b.accessibilityLabel = [NSString stringWithFormat:@"%@ Downloads", ((DMDownloadSource *)sources[k]).name ?: @""];   // (the folder it opens)
        b.accessibilityIdentifier = @"DMDownloadsFolder";
        [b setImage:[UIImage systemImageNamed:@"folder" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:13 weight:UIImageSymbolWeightMedium]] forState:UIControlStateNormal];
        b.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightMedium];
        b.titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        b.tag = (NSInteger)k;
        [b addTarget:self action:@selector(folderTapped:) forControlEvents:UIControlEventTouchUpInside];
        [content addSubview:b];
    }
}
- (void)dm_buildHeader {
    UIView *content = [self.panel isKindOfClass:[UIVisualEffectView class]] ? ((UIVisualEffectView *)self.panel).contentView : nil;
    if (content) [self dm_buildHeaderIn:content width:self.panel.bounds.size.width];
}

#pragma mark Stack Style Mac: the Mac style

// Stack Style Mac: the stack opens as a Mac's does with View Content As Automatic (MSBDDLMacView) -- a fan out of a bottom Dock for up to nine items,
// else a grid (none, more, or a Dock at a side) --, the newest first (the fan's lowest, the grid's first), Open in Finder at its end. Everything else is
// the tweak's own stack's: the same items and download progress, the item's tap, hold, menu, drag out and cancel (the same DMDownloadRow in a
// Mac look), the Dock held while it is open, Esc, a touch outside, the switchers, Guided Access. No search field: a Mac's stack has none.
- (void)dm_presentMacItems:(NSArray<DMDownload *> *)items fromIcon:(UIView *)icon window:(UIWindow *)window {
#if MSBD_DL_STYLE_SHIPPED
    DM_FEATURE_MARK("downloads-mac-style");
#endif
    CGRect iconFrame = [icon.superview convertRect:icon.frame toView:window];
    extern int gDockSideApplied;
    int dockSide = window.screen == [UIScreen mainScreen] ? gDockSideApplied : 0;
    self.macIconFrame = iconFrame; self.macDockSide = dockSide;
    self.macPlatterFrame = [icon.superview convertRect:icon.superview.bounds toView:window];
    self.macView = MSBDDLMacView(items.count, dockSide != 0);
    self.items = items; self.results = items; self.searchIndex = nil;
    self.keyboardTop = CGFLOAT_MAX; self.stackMidY = CGRectGetMidY(iconFrame); self.arrowDir = MSBDArrowDown;
    gDLPressTouch = nil; gDLPressButtons = 0; gDLPressTaken = 0; self.holdMenuOpened = NO;
    BOOL fan = self.macView == MSBD_DL_VIEW_FAN, rm = MSBReduceMotion();
    NSArray<UIView *> *rows = fan ? [self dm_buildFanIn:window] : [self dm_buildGridIn:window];
    DMLog([NSString stringWithFormat:@"[downloads] Mac style: a %@ with %lu items (%lu shown) from %lu sources", fan ? @"fan" : @"grid", (unsigned long)items.count, (unsigned long)rows.count, (unsigned long)self.sources.count]);
    UIView *panel = self.panel, *arrow = self.arrow;
    [self startDockWatch];
    [self holdKeys:YES];   // (Esc closes it while it is open, as the tweak's: see -holdKeys:)
    {   // (assistive features: the focus goes into the stack once it is up)
        __weak UIView *wp = panel;
        dispatch_async(dispatch_get_main_queue(), ^{ if (wp && wp == self.panel && (UIAccessibilityIsVoiceOverRunning() || UIAccessibilityIsSwitchControlRunning())) UIAccessibilityPostNotification(UIAccessibilityScreenChangedNotification, nil); });
    }
    if (!fan) {   // the grid pops up from the stack, as the tweak's panel (Reduce Motion: a fade with a tiny scale)
        panel.alpha = 0.0; arrow.alpha = 0.0;
        panel.transform = arrow.transform = rm ? CGAffineTransformMakeScale(kMSBRMScale, kMSBRMScale) : CGAffineTransformMakeScale(0.9, 0.9);
        MSBAnimate(0.24, 0, 0.86, 0, ^{ panel.alpha = 1.0; panel.transform = CGAffineTransformIdentity; arrow.alpha = 1.0; arrow.transform = CGAffineTransformIdentity; }, nil);
        return;
    }
    // the fan: the items spring out of the stack one after another, the newest first (macOS's bloom; Reduce Motion: they fade in where they stay)
    CGPoint stack = CGPointMake(CGRectGetMidX(iconFrame), CGRectGetMinY(iconFrame) + iconFrame.size.height * 0.3);
    NSMutableArray<UIView *> *all = [rows mutableCopy];
    if (self.macMore.superview) [all addObject:self.macMore.superview];   // (Open in Finder, on top)
    for (NSUInteger k = 0; k < all.count; k++) {
        UIView *v = all[k];
        v.alpha = 0.0;
        if (!rm) { CGPoint c = [v.superview convertPoint:v.center toView:panel]; v.transform = CGAffineTransformScale(CGAffineTransformMakeTranslation(stack.x - c.x, stack.y - c.y), 0.35, 0.35); }
        [UIView animateWithDuration:rm ? 0.2 : 0.34 delay:rm ? 0.0 : 0.012 * k usingSpringWithDamping:rm ? 1.0 : 0.78 initialSpringVelocity:0 options:UIViewAnimationOptionAllowUserInteraction animations:^{
            v.alpha = 1.0; v.transform = CGAffineTransformIdentity;
        } completion:nil];
    }
}
// The row's tap and hold, as the tweak's rows have them (-fillList:): its release opens it (-rowTapped:event:), a 0.25 s press that may move holds it.
- (void)dm_wireMacRow:(DMDownloadRow *)row {
    [row addTarget:self action:@selector(rowTapped:event:) forControlEvents:UIControlEventTouchUpInside];
    UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(rowPress:)];
    lp.minimumPressDuration = 0.25; lp.allowableMovement = CGFLOAT_MAX;
    lp.delegate = self;
    [row addGestureRecognizer:lp];
}
- (NSArray<UIView *> *)dm_buildFanIn:(UIWindow *)window {
    DMDownloadsFanView *fan = [[DMDownloadsFanView alloc] initWithFrame:window.bounds];
    fan.accessibilityViewIsModal = YES;   // (assistive features stay in the fan while it is open; the escape gesture closes it)
    // (a scroll view set up as the tweak's list -- scrolling on, its touches delayed as UIKit's default -- that has nothing to scroll and never bounces, so
    //  the item's hold, its menu and the drag out meet the same gestures as in the tweak's list and the grid: a finger's hold opened the menu 4 of 4 times on
    //  iPadOS 16.7.7, 30 Nov. The one miss seen before, with scrolling off, was the first touch the test tool sent after a SpringBoard start: not shown to be the cause)
    UIScrollView *list = [[UIScrollView alloc] initWithFrame:fan.bounds];
    list.bounces = NO; list.alwaysBounceVertical = NO; list.alwaysBounceHorizontal = NO; list.clipsToBounds = NO; list.backgroundColor = [UIColor clearColor];
    list.showsVerticalScrollIndicator = NO; list.showsHorizontalScrollIndicator = NO; list.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    [fan addSubview:list];
    self.list = list;
    if (DMDLItemMenuFn()) [list addInteraction:[[UIContextMenuInteraction alloc] initWithDelegate:self]];   // (a secondary click's menu, as the tweak's list)
    // (it closes toward the stack: its anchor at the stack's top)
    CGRect iconFrame = self.macIconFrame;
    fan.layer.anchorPoint = CGPointMake(CGRectGetMidX(iconFrame) / MAX(1.0, fan.bounds.size.width), CGRectGetMinY(iconFrame) / MAX(1.0, fan.bounds.size.height));
    fan.frame = window.bounds;
    [window addSubview:fan];
    self.panel = fan;
    return [self dm_fillFan];
}
// The fan's items on its curve (MSBDDLFanSlot), as many as fit over the stack (MSBDDLFanFit), and on top "Open in Finder" -- "N More in Finder" when
// more are there than it shows --, the whole fan moved to stay on the screen (MSBDDLFanShift). Built again when items come or go while it is open.
- (NSArray<UIView *> *)dm_fillFan {
    UIScrollView *list = self.list; UIView *fan = self.panel;
    for (UIView *v in [list.subviews copy]) if ([v isKindOfClass:[DMDownloadRow class]]) [v removeFromSuperview];
    [self.macMore.superview removeFromSuperview]; self.macMore = nil;
    CGRect iconFrame = self.macIconFrame;
    const CGFloat step = MSBD_DL_FAN_STEP, pic = MSBD_DL_FAN_ICON;
    CGFloat foot = CGRectGetMinY(iconFrame) - 6.0, cx = CGRectGetMidX(iconFrame);
    NSArray<DMDownload *> *items = self.results;
    NSUInteger shown = MIN(items.count, (NSUInteger)MAX(0, MSBDDLFanFit(foot - 54.0, step)));
    NSMutableArray<DMDownloadRow *> *rows = [NSMutableArray array];
    CGFloat minX = CGFLOAT_MAX, maxX = -CGFLOAT_MAX;
    for (NSUInteger i = 0; i < shown; i++) {
        DMDownloadRow *row = [[DMDownloadRow alloc] initWithDownload:items[i] width:0 look:DMDLLookFan];
        [self dm_wireMacRow:row];
        double dx = 0, dy = 0; MSBDDLFanSlot((int)i, step, MSBD_DL_FAN_CURVE, &dx, &dy);
        CGRect f = row.frame;
        f.origin.x = cx + dx + pic / 2.0 - f.size.width; f.origin.y = foot + dy - f.size.height / 2.0;
        row.frame = f;
        minX = MIN(minX, f.origin.x); maxX = MAX(maxX, CGRectGetMaxX(f));
        [rows addObject:row];
    }
    // the top: its round button in the pictures' column, its name in the same dark pill at its left
    NSUInteger more = items.count > shown ? items.count - shown : 0;
    NSString *title = more ? [NSString stringWithFormat:@"%lu More in Finder", (unsigned long)more] : @"Open in Finder";
    UIButton *top = [UIButton buttonWithType:UIButtonTypeCustom];
    UILabel *pill = [UILabel new];
    pill.text = title; pill.font = [UIFont systemFontOfSize:13 weight:UIFontWeightMedium]; pill.textColor = [UIColor whiteColor]; pill.textAlignment = NSTextAlignmentCenter;
    pill.backgroundColor = [UIColor colorWithWhite:0.12 alpha:0.78]; pill.layer.cornerRadius = 11.0; pill.layer.cornerCurve = kCACornerCurveContinuous; pill.clipsToBounds = YES;
    pill.userInteractionEnabled = NO;
    CGFloat lw = ceil([pill sizeThatFits:CGSizeMake(400.0, 22.0)].width) + 20.0, bw = lw + 8.0 + pic;
    double tdx = 0, tdy = 0; MSBDDLFanSlot((int)shown, step, MSBD_DL_FAN_CURVE, &tdx, &tdy);
    top.frame = CGRectMake(cx + tdx + pic / 2.0 - bw, foot + tdy - step / 2.0, bw, step);
    pill.frame = CGRectMake(0, round((step - 22.0) / 2.0), lw, 22.0);
    [top addSubview:pill];
    UIView *disc = [[UIView alloc] initWithFrame:CGRectMake(bw - pic + 6.0, round((step - (pic - 12.0)) / 2.0), pic - 12.0, pic - 12.0)];
    disc.backgroundColor = [UIColor colorWithWhite:0.12 alpha:0.78]; disc.layer.cornerRadius = (pic - 12.0) / 2.0; disc.userInteractionEnabled = NO;
    UIImageView *arrowPic = [[UIImageView alloc] initWithImage:[[UIImage systemImageNamed:@"arrow.up.right" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:15 weight:UIImageSymbolWeightSemibold]]
                                                                imageWithTintColor:[UIColor whiteColor] renderingMode:UIImageRenderingModeAlwaysOriginal]];
    arrowPic.center = CGPointMake(disc.bounds.size.width / 2.0, disc.bounds.size.height / 2.0);
    [disc addSubview:arrowPic];
    [top addSubview:disc];
    top.accessibilityLabel = title; top.accessibilityIdentifier = @"DMDownloadsOpenInFinder";
    top.pointerInteractionEnabled = YES;
    [top addTarget:self action:@selector(dm_openInFinder) forControlEvents:UIControlEventTouchUpInside];
    minX = MIN(minX, top.frame.origin.x); maxX = MAX(maxX, CGRectGetMaxX(top.frame));
    CGFloat shift = MSBDDLFanShift(minX, maxX, fan.bounds.size.width, 8.0);
    for (DMDownloadRow *row in rows) { row.frame = CGRectOffset(row.frame, shift, 0); [list addSubview:row]; }
    top.frame = CGRectOffset(top.frame, shift, 0);
    [fan addSubview:top];
    self.macMore = pill;
    list.contentSize = list.bounds.size;
    return rows;
}
// The grid: a panel over the stack with its arrow (the tweak's panel's look and place, beside a side Dock too), "Downloads" on top, the pictures in
// rows of MSBDDLGridCols with their names under them (scrolling past MSBDDLGridRowsShown rows), Open in Finder at the bottom.
- (NSArray<UIView *> *)dm_buildGridIn:(UIWindow *)window {
    CGRect iconFrame = self.macIconFrame; int dockSide = self.macDockSide;
    NSUInteger n = self.results.count;
    const CGFloat cw = MSBD_DL_GRID_CELL_W, ch = MSBD_DL_GRID_CELL_H, pad = 10.0, titleH = 34.0, footH = 38.0, gap = kMSBDArrowHeight + kMSBDArrowTipGap;
    int cols = MSBDDLGridCols(n);
    CGFloat width = cols * cw + 2 * pad;
    CGFloat room = dockSide ? window.bounds.size.height - 12.0 - 54.0 : CGRectGetMinY(iconFrame) - gap - 54.0;
    int maxRows = MIN(4, MAX(1, (int)floor((room - titleH - footH) / ch)));
    CGFloat listH = MSBDDLGridRowsShown(n, cols, maxRows) * ch;
    CGFloat height = titleH + listH + footH;
    CGFloat x = MIN(MAX(CGRectGetMidX(iconFrame) - width / 2.0, 12.0), window.bounds.size.width - width - 12.0);
    CGFloat y = iconFrame.origin.y - gap - height;
    int arrowDir = MSBDArrowDown;
    if (dockSide) {   // (beside a side Dock, level with the stack, as the tweak's panel: MenuArrow.h)
        CGRect platter = self.macPlatterFrame, source = iconFrame;   // (from the Dock's inner edge, as the tweak's panel: the arrow clear of the Dock)
        source.origin.x = dockSide == MSBDDockRight ? CGRectGetMinX(platter) : CGRectGetMaxX(platter) - source.size.width;
        CGRect place = MSBDArrowSideMenuFrameReaching(CGRectMake(0, 0, width, height), source, CGRectMake(12.0, 54.0, window.bounds.size.width - 24.0, window.bounds.size.height - 66.0),
                                                      CGRectMake(12.0, 54.0, window.bounds.size.width - 24.0, window.bounds.size.height - kMSBDDockSideEndMargin - 54.0), kMSBDArrowHeight, kMSBDArrowTipGap, kPanelCorner, kMSBDArrowWidth, dockSide == MSBDDockRight, &arrowDir);
        if (arrowDir != MSBDArrowNone) { x = CGRectGetMinX(place); y = CGRectGetMinY(place); }
        else { arrowDir = MSBDArrowDown; x = dockSide == MSBDDockRight ? source.origin.x - gap - width : CGRectGetMaxX(source) + gap; y = MAX(54.0, window.bounds.size.height - 12.0 - height); }
    }
    self.arrowDir = arrowDir; self.openListH = listH; self.openBottom = y + height;
    self.macGridCols = cols; self.macGridRows = MSBDDLGridRowsShown(n, cols, maxRows); self.macGridMaxRows = maxRows;
    UIVisualEffectView *panel = [[DMDownloadsPanelView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThickMaterial]];
    panel.accessibilityViewIsModal = YES;
    panel.layer.cornerRadius = kPanelCorner; panel.layer.cornerCurve = kCACornerCurveContinuous; panel.clipsToBounds = YES;
    panel.layer.borderWidth = 0.5; panel.layer.borderColor = [UIColor colorWithWhite:0.5 alpha:0.35].CGColor;
    panel.frame = CGRectMake(x, y, width, height);
    UIView *content = panel.contentView;
    UILabel *title = [[UILabel alloc] initWithFrame:CGRectMake(pad, 0, width - 2 * pad, titleH)];
    title.text = @"Downloads"; title.textAlignment = NSTextAlignmentCenter; title.font = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold]; title.textColor = [UIColor labelColor];
    title.accessibilityTraits = UIAccessibilityTraitHeader;
    [content addSubview:title];
    UILabel *empty = [[UILabel alloc] initWithFrame:CGRectMake(0, titleH, width, listH)];
    empty.text = @"No Items"; empty.textAlignment = NSTextAlignmentCenter; empty.font = [UIFont systemFontOfSize:13]; empty.textColor = [UIColor secondaryLabelColor];
    empty.hidden = n > 0;
    [content addSubview:empty];
    self.emptyLabel = empty;
    UIScrollView *list = [[UIScrollView alloc] initWithFrame:CGRectMake(pad, titleH, width - 2 * pad, listH)];
    list.showsVerticalScrollIndicator = YES; list.alwaysBounceVertical = NO;
    [content addSubview:list];
    self.list = list;
    if (DMDLItemMenuFn()) [list addInteraction:[[UIContextMenuInteraction alloc] initWithDelegate:self]];
    UIView *footLine = [[UIView alloc] initWithFrame:CGRectMake(pad, height - footH, width - 2 * pad, 0.5)];
    footLine.backgroundColor = [UIColor colorWithWhite:0.5 alpha:0.35];
    [content addSubview:footLine];
    UIButton *open = [UIButton buttonWithType:UIButtonTypeSystem];
    [open setTitle:@"Open in Finder" forState:UIControlStateNormal];
    open.titleLabel.font = [UIFont systemFontOfSize:13];
    [open setImage:[UIImage systemImageNamed:@"arrow.up.right.circle" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:13 weight:UIImageSymbolWeightRegular]] forState:UIControlStateNormal];
    open.semanticContentAttribute = UISemanticContentAttributeForceRightToLeft;   // (the arrow after the words, as a Mac's; arrow.up.right: a "forward" arrow turns round in a right-to-left layout)
    [open sizeToFit];
    CGFloat ow = open.bounds.size.width + 16.0;
    open.frame = CGRectMake(width - pad - ow, height - footH + 4.0, ow, footH - 8.0);
    open.pointerInteractionEnabled = YES; open.accessibilityIdentifier = @"DMDownloadsOpenInFinder";
    [open addTarget:self action:@selector(dm_openInFinder) forControlEvents:UIControlEventTouchUpInside];
    [content addSubview:open];
    // (the point it pops up from: the arrow's tip, level with the stack -- as the tweak's panel)
    panel.layer.anchorPoint = arrowDir == MSBDArrowDown ? CGPointMake((CGRectGetMidX(iconFrame) - x) / width, 1.0) : CGPointMake(arrowDir == MSBDArrowRight ? 1.0 : 0.0, (CGRectGetMidY(iconFrame) - y) / height);
    panel.frame = CGRectMake(x, y, width, height);
    [window addSubview:panel];
    self.panel = panel;
    [self dm_addArrowTo:panel dir:arrowDir iconFrame:iconFrame window:window];
    return [self dm_fillGrid];
}
- (NSArray<UIView *> *)dm_fillGrid {
    UIScrollView *list = self.list;
    for (UIView *v in [list.subviews copy]) if ([v isKindOfClass:[DMDownloadRow class]]) [v removeFromSuperview];
    const CGFloat cw = MSBD_DL_GRID_CELL_W, ch = MSBD_DL_GRID_CELL_H;
    NSUInteger cols = (NSUInteger)MAX(1.0, round(list.bounds.size.width / cw));
    NSArray<DMDownload *> *items = self.results;
    NSMutableArray<UIView *> *rows = [NSMutableArray array];
    for (NSUInteger i = 0; i < items.count; i++) {   // (the newest first, at the top left, as a Mac's grid sorted by Date Added)
        DMDownloadRow *row = [[DMDownloadRow alloc] initWithDownload:items[i] width:cw look:DMDLLookGrid];
        [self dm_wireMacRow:row];
        row.frame = CGRectMake((i % cols) * cw, (i / cols) * ch, cw, ch);
        [list addSubview:row];
        [rows addObject:row];
    }
    list.contentSize = CGSizeMake(cols * cw, ((items.count + cols - 1) / cols) * ch);
    self.emptyLabel.hidden = items.count > 0;
    return rows;
}
// The arrow under (or beside) the grid, pointing at the stack: the tweak's panel's arrow (DMPanelArrowMake), placed the same way.
- (void)dm_addArrowTo:(UIView *)panel dir:(int)arrowDir iconFrame:(CGRect)iconFrame window:(UIWindow *)window {
    CGRect pf = CGRectMake(panel.layer.position.x - panel.layer.anchorPoint.x * panel.bounds.size.width, panel.layer.position.y - panel.layer.anchorPoint.y * panel.bounds.size.height, panel.bounds.size.width, panel.bounds.size.height);
    CGFloat x = pf.origin.x, y = pf.origin.y, width = pf.size.width, height = pf.size.height;
    UIView *arrow = DMPanelArrowMake(arrowDir);
    BOOL sideways = arrowDir != MSBDArrowDown;
    CGFloat off = sideways ? MSBDArrowOffsetY(pf, CGRectGetMidY(iconFrame), kPanelCorner, kMSBDArrowWidth) : MSBDArrowOffset(pf, CGRectGetMidX(iconFrame), kPanelCorner, kMSBDArrowWidth);
    CGRect af = !sideways ? CGRectMake(x + off - kMSBDArrowWidth / 2.0, y + height - kPanelArrowBand, kMSBDArrowWidth, kMSBDArrowHeight + kPanelArrowBand)
              : arrowDir == MSBDArrowRight ? CGRectMake(x + width - kPanelArrowBand, y + off - kMSBDArrowWidth / 2.0, kMSBDArrowHeight + kPanelArrowBand, kMSBDArrowWidth)
              : CGRectMake(x - kMSBDArrowHeight, y + off - kMSBDArrowWidth / 2.0, kMSBDArrowHeight + kPanelArrowBand, kMSBDArrowWidth);
    CGPoint anchorAt = sideways ? CGPointMake(arrowDir == MSBDArrowRight ? x + width : x, CGRectGetMidY(iconFrame)) : CGPointMake(CGRectGetMidX(iconFrame), y + height);
    arrow.layer.anchorPoint = CGPointMake((anchorAt.x - af.origin.x) / af.size.width, (anchorAt.y - af.origin.y) / af.size.height);
    arrow.frame = af;
    [window insertSubview:arrow aboveSubview:panel];
    self.arrow = arrow;
}
// Open in Finder (the fan's top, the grid's bottom): the stack closes, then a Finder window on its folder (Finder.h MSBDFinderStackOpenFolder; the
// first of the stack's folders that is there); without Finder, the folder opens as the tweak's folder buttons open it (the Files app or Filza).
- (void)dm_openInFinder {
    DMLog(@"[downloads] closes: Open in Finder");
    NSArray<DMDownloadSource *> *sources = self.sources;
    [self dismissAnimated:YES];
    DMDownloadSource *src = nil;
    for (DMDownloadSource *x in sources) { BOOL dir = NO; if (x.folder.path.length && [[NSFileManager defaultManager] fileExistsAtPath:x.folder.path isDirectory:&dir] && dir) { src = x; break; } }
    if (!src) { DMLog(@"[downloads] Open in Finder: no folder of the stack is there"); return; }
    BOOL (*open)(NSString *) = (BOOL (*)(NSString *))dlsym(RTLD_DEFAULT, "MSBDFinderStackOpenFolder");
    BOOL ok = NO;
    @try { ok = open && open(src.folder.path); } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[downloads] Open in Finder: %@", e.reason]); }
    DMLog([NSString stringWithFormat:@"[downloads] Open in Finder: %@", ok ? @"a Finder window" : @"no Finder here: the folder opens as the tweak's folder button"]);
    if (!ok) DMOpenPath(src.folder, src.viaFiles);
}
// Items came or went while the Mac stack is open (a download started, finished, was cancelled; the folders read again): the same items update in place
// (a download's bar), others fill the fan or the grid again; when the new count calls for another shape (MSBDDLMacRebuild, 1.8.9.6: a fan of 5 that
// lost them all is the "No Items" grid, a grid of 0 that got 5 a fan, a grid whose columns or rows change its size), it is built again in that shape.
// An item is held or its menu is open, and what the stack shows changed: the rows stay under the finger, and follow as soon as that is over. (They waited
// for the next change, and the open stack kept rows of files that had gone, 700.)
- (void)dm_applyWhenFree {
    if (self.applyWaits) return;
    self.applyWaits = YES;
    __weak DMDownloadsPanel *wp = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ wp.applyWaits = NO; [wp dm_applyMergedItemsInOpenPanel]; });
}
- (void)dm_applyMac:(NSArray<DMDownload *> *)want {
    NSArray<DMDownload *> *had = self.results ?: @[];
    BOOL same = had.count == want.count;
    for (NSUInteger i = 0; same && i < want.count; i++) {
        DMDownload *a = had[i], *b = want[i];
        if (a.active != b.active || a.cancellable != b.cancellable) same = NO;
        else if (b.active ? ![a.activeKey ?: @"" isEqualToString:b.activeKey ?: @""] : ![a.url.path ?: @"" isEqualToString:b.url.path ?: @""]) same = NO;
    }
    if (same) {
        self.results = want;
        for (UIView *v in self.list.subviews) {
            if (![v isKindOfClass:[DMDownloadRow class]]) continue;
            DMDownloadRow *row = (DMDownloadRow *)v;
            if (!row.download.active) continue;
            for (DMDownload *d in want) if (d.active && [d.activeKey ?: @"" isEqualToString:row.download.activeKey ?: @""]) { [row dm_updateActiveFromDownload:d]; break; }
        }
        return;
    }
    if (self.dragRow || self.dragLifted || DMDLItemMenuOpen()) { [self dm_applyWhenFree]; return; }
    self.results = want;
    if (MSBDDLMacRebuild(self.macView, self.macGridCols, self.macGridRows, want.count, self.macDockSide != 0, self.macGridMaxRows)) { [self dm_rebuildMac]; return; }
    if (self.macView == MSBD_DL_VIEW_FAN) [self dm_fillFan]; else [self dm_fillGrid];
}
// The open Mac stack built again in the shape its items call for now, where it is: the fan or the grid (with its arrow) replaced at once, the rest of
// the open stack kept (the touch outside, the Dock held, Esc, the Dock watch).
- (void)dm_rebuildMac {
    UIWindow *window = self.panel.window;
    if (!window) return;
    int was = self.macView;
    [self.panel removeFromSuperview]; [self.arrow removeFromSuperview];
    self.panel = nil; self.arrow = nil; self.macMore = nil; self.emptyLabel = nil; self.list = nil;
    self.macView = MSBDDLMacView(self.results.count, self.macDockSide != 0);
    NSArray<UIView *> *rows = self.macView == MSBD_DL_VIEW_FAN ? [self dm_buildFanIn:window] : [self dm_buildGridIn:window];
    DMLog([NSString stringWithFormat:@"[downloads] Mac style: built again as a %@ (was a %@) for %lu items (%lu shown)", self.macView == MSBD_DL_VIEW_FAN ? @"fan" : @"grid",
                                     was == MSBD_DL_VIEW_FAN ? @"fan" : @"grid", (unsigned long)self.results.count, (unsigned long)rows.count]);
    if (UIAccessibilityIsVoiceOverRunning() || UIAccessibilityIsSwitchControlRunning()) UIAccessibilityPostNotification(UIAccessibilityLayoutChangedNotification, nil);
}
- (void)debugTapFolder:(NSInteger)index {   // test helper: press the header button with this index
    UIView *found = nil;
    NSMutableArray *stack = [NSMutableArray arrayWithObject:self.panel ?: [UIView new]];
    while (stack.count && !found) {
        UIView *v = stack.lastObject; [stack removeLastObject];
        [stack addObjectsFromArray:v.subviews];
        if ([v isKindOfClass:[UIButton class]] && v.tag == index && [(UIButton *)v allTargets].count) found = v;
    }
    DMLog([NSString stringWithFormat:@"[downloads] debug folder tap %ld -> %@", (long)index, found ? @"pressing" : @"no button"]);
    if (found) [(UIControl *)found sendActionsForControlEvents:UIControlEventTouchUpInside];
}
- (void)shieldTapped { DMLog(@"[downloads] closes: a tap outside (the window's tap recogniser)"); [self dismissAnimated:YES]; }
// The on-screen keyboard's windows (SpringBoard's own while the search field is typed in): a touch there is typing, not a touch outside.
static BOOL DMIsTypingInKeyboard(UIWindow *w) {
    if (!w || ![[DMDownloadsPanel shared].searchField isFirstResponder]) return NO;
    NSString *c = NSStringFromClass([w class]);
    return [c containsString:@"Keyboard"] || [c isEqualToString:@"UITextEffectsWindow"];
}
- (void)touchBeganOnView:(UIView *)v {   // any touch in SpringBoard's own windows (Home Screen, other windows): outside the panel and its icon = close
    if (![self isOpen] || !v) return;
    if ([v isDescendantOfView:self.panel]) return;
    if (DMDLItemMenuOpen()) return;   // (an item's menu over the panel: the touch is the menu's -- a row, or its catch-all closing it --, 1.8.8.1)
    // SpringBoard's system-gesture window sees EVERY touch -- a finger anywhere, and a finger on the trackpad too -- alongside the window the
    // touch is really for: it said nothing about where the touch was, and closed the panel on a scroll inside it or a trackpad touch (M1).
    // Only touches in SpringBoard's own content windows count; touches in apps are reported by MacAppBridge.
    if ([NSStringFromClass([v.window class]) isEqualToString:@"_UISystemGestureWindow"]) return;
    if (DMIsTypingInKeyboard(v.window)) return;   // (typing on the on-screen keyboard into the search field)
    for (UIView *x = v; x; x = x.superview) if ([NSStringFromClass([x class]) containsString:@"FloatingDock"]) return;   // (the Dock itself: its own icon toggles)
    DMLog([NSString stringWithFormat:@"[downloads] closes: a touch began on %@ in %@", NSStringFromClass([v class]), NSStringFromClass([v.window class])]);
    [self dismissAnimated:YES];
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer shouldReceiveTouch:(UITouch *)touch {
    // Row long-press recognizer ignores taps inside child controls (such as the macOS 'x' cancel button on active downloads).
    if (gestureRecognizer != self.outsideTap) {
        return !([touch.view isKindOfClass:[UIControl class]] && touch.view != gestureRecognizer.view);
    }
    // A tap that lands on the panel itself is a row/folder-button tap, not a dismiss — the panel's own buttons already handle it.
    CGPoint p = [touch locationInView:self.panel];
    if (self.macView == MSBD_DL_VIEW_FAN) return [self.panel hitTest:p withEvent:nil] == nil;   // (Stack Style Mac: the fan is only its items)
    return !CGRectContainsPoint(self.panel.bounds, p);
}
// A row let go (its tap; `event` nil: an assistive feature used it, or a hold let go before its menu): the item opens -- not on a secondary click's
// release, which is its menu's (DMDLReleaseOpens; 1.8.8.1).
- (void)rowTapped:(DMDownloadRow *)row event:(UIEvent *)event {
    if (!DMDLReleaseOpens(gDLPressButtons, event != nil)) { DMLog(@"[downloads] a secondary click let go on an item: not opened (its menu opens)"); return; }
    [self openDownload:row.download];
}
// An item opened: by its tap, a hold let go before its menu, its menu's Open, an assistive feature.
- (void)openDownload:(DMDownload *)d {
    if (!d) return;
    if (d.active) return;   // (an incomplete download cannot be opened until it finishes)
    DMLog(@"[downloads] closes: a file was picked");
    [self dismissAnimated:YES];
    // (a plain text file opens in Mac Status Bar's TextEdit-style window, statusbar/TextWindow.h, found with dlsym; anything else as before)
    // (the file is read off the main thread there; not plain text, it opens as before)
    BOOL (*openText)(NSString *, dispatch_block_t) = (BOOL (*)(NSString *, dispatch_block_t))dlsym(RTLD_DEFAULT, "MSBDOpenTextFileElse");
    NSURL *url = d.url; BOOL viaFiles = d.viaFiles;
    BOOL taken = NO;
    @try { taken = openText && !d.directory && openText(url.path, ^{ DMOpenPath(url, viaFiles); }); } @catch (NSException *e) {}
    if (taken) { DMLog(@"[downloads] handed to the text window"); return; }
    DMOpenPath(url, viaFiles);
}
// An item's menu (1.8.8.1: "an item's menu" above), at sp on the screen the panel is on: Finder's, over the panel. Its Open is the stack's own
// (-openDownload:); every other row closes the panel first. NO: no Finder here, or it gave none (Finder off, the item gone).
- (BOOL)openItemMenu:(DMDownloadRow *)row at:(CGPoint)sp how:(NSString *)how {
    DMDLItemMenuCall menu = DMDLItemMenuFn();
    DMDownload *d = row.download;
    if (d.active) return NO;
    if (!menu || !d.url.path.length || ![self isOpen] || !row.window) { DMLog([NSString stringWithFormat:@"[downloads] %@ on an item: no menu (no Finder here)", how]); return NO; }
    DM_FEATURE_MARK("downloads-item-menu");
    dispatch_block_t open = ^{ [[DMDownloadsPanel shared] openDownload:d]; };
    dispatch_block_t close = ^{
        DMDownloadsPanel *p = [DMDownloadsPanel shared];
        if (![p isOpen]) return;
        DMLog(@"[downloads] closes: a row of an item's menu was picked");
        [p dismissAnimated:YES];
    };
    BOOL ok = NO;
    @try { ok = menu(d.url.path, sp, row, open, close); } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[downloads] an item's menu: %@", e.reason]); }
    DMLog([NSString stringWithFormat:@"[downloads] %@ on an item: %@", how, ok ? @"its menu opened" : @"no menu (Finder off, or the item is gone)"]);
    return ok;
}
// UIKit's ask for a menu on the list (its context menu interaction): for a pointer's secondary click it comes as the button goes down, and ours opens
// from it; a finger's press and a primary click are asked about too, and their menu comes from the hold (-rowPress:). Always nil: UIKit's own menu
// never opens (1.8.8.1).
- (UIContextMenuConfiguration *)contextMenuInteraction:(UIContextMenuInteraction *)i configurationForMenuAtLocation:(CGPoint)loc {
    [self dm_secondaryClickIn:i.view at:loc];
    return nil;
}
- (void)dm_secondaryClickIn:(UIView *)v at:(CGPoint)loc {
    if (!v || v != self.list || ![self isOpen] || self.dragLifted) return;
    UITouch *t = gDLPressTouch;
    BOOL down = t && t.phase != UITouchPhaseEnded && t.phase != UITouchPhaseCancelled;
    BOOL inList = t && (t.view ? [t.view isDescendantOfView:v] : (t.window == v.window && [v pointInside:[t locationInView:v] withEvent:nil]));
    int taken = gDLPressTaken;
    BOOL mine = DMDLPressTake(gDLPressButtons, &taken, down, inList);
    gDLPressTaken = taken;
    if (!mine) return;   // (a finger's press, a primary click, a press already taken or over)
    DMDownloadRow *row = nil;
    for (UIView *x in v.subviews) if ([x isKindOfClass:[DMDownloadRow class]] && !x.hidden && CGRectContainsPoint(x.frame, loc)) row = (DMDownloadRow *)x;
    if (!row) return;   // (between the rows: no menu, as a Mac's stack has none there)
    DM_FEATURE_MARK("downloads-secondary-click");
    CGPoint sp = [v convertPoint:loc toCoordinateSpace:(v.window.screen ?: [UIScreen mainScreen]).coordinateSpace];
    __weak DMDownloadRow *wr = row; UIView *panel = self.panel;
    dispatch_async(dispatch_get_main_queue(), ^{   // (once UIKit is done with the press, as Finder's)
        DMDownloadsPanel *p = [DMDownloadsPanel shared]; DMDownloadRow *r = wr;
        if (!r || !panel || p.panel != panel || p.dragLifted) return;
        [p openItemMenu:r at:sp how:@"secondary click"];
    });
}

// Dragging an item out of the stack (2026-10-03): press a row and move -- the item rides on Finder's own drag (Mac Status Bar's Finder.h, found
// with dlsym: MSBDFinderDragBeginPaths and friends) into a Finder window, onto the desktop or onto an app's window, by Finder's rules (moved within
// your own places, Option copies, an app gets a copy, Undo). The panel fades while the item is on the finger (its row carries the touch) and
// closes at the drop. A press that never moves opens the item, as a tap does. Finder switched off: the press does nothing more than a tap.
// 1.8.8.1: held still for kDMDLHoldMenu, the press opens the item's menu instead (-openItemMenu:at:how:); moved after that, the menu closes and the
// item comes out; let go, the menu stays and nothing opens.
// One item at a time: is another row held or carried by a finger that is still down? (A second finger on another row took the first one's place: its
// drag never ended, the picture of the file stayed on the screen, and the second file was opened, 693.)
- (BOOL)otherRowHeld:(DMDownloadRow *)row {
    DMDownloadRow *held = self.dragRow;
    if (!held || held == row) return NO;
    for (UIGestureRecognizer *g in held.gestureRecognizers)
        if ([g isKindOfClass:[UILongPressGestureRecognizer class]] && (g.state == UIGestureRecognizerStateBegan || g.state == UIGestureRecognizerStateChanged)) return YES;
    return NO;
}
- (void)rowPress:(UILongPressGestureRecognizer *)g {
    DMDownloadRow *row = (DMDownloadRow *)g.view;
    if (row.download.active) return;   // (an active download cannot be dragged out while incomplete)
    if ([self otherRowHeld:row]) return;
    UIWindow *w = row.window;
    id<UICoordinateSpace> scr = (w.screen ?: [UIScreen mainScreen]).coordinateSpace;
    CGPoint sp = [row convertPoint:[g locationInView:row] toCoordinateSpace:scr];
    BOOL option = (g.modifierFlags & UIKeyModifierAlternate) != 0;
#if DEBUG
    option = option || access("/tmp/msb-fdrag-option", F_OK) == 0;
#endif
    if (g.state == UIGestureRecognizerStateBegan) {
        UIScrollView *sv = self.list;
        if (sv.isDecelerating || sv.isDragging) { self.dragRow = nil; DMLog(@"[downloads] press during a scroll: no drag"); return; }
        self.dragRow = row; self.dragStart = sp; self.dragLifted = NO; self.holdMenuOpened = NO;
        sv.panGestureRecognizer.enabled = NO; sv.panGestureRecognizer.enabled = YES;   // (the item is held: moving now drags it, the list stays)
        row.highlighted = YES;
        [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight] impactOccurred];
        {   // (held on without moving: the item's menu, as Finder's hold opens it -- from here, so a hold that moves later still drags: 1.8.8.1)
            NSUInteger serial = ++self.holdSerial; __weak DMDownloadRow *wr = row; CGPoint at = sp;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(kDMDLHoldMenu * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                DMDownloadsPanel *p = [DMDownloadsPanel shared]; DMDownloadRow *r = wr;
                if (!r || p.holdSerial != serial || p.dragRow != r || p.dragLifted || ![p isOpen]) return;   // (let go, moved out, or another press)
                p.holdMenuOpened = [p openItemMenu:r at:at how:@"held still"];
            });
        }
        return;
    }
    if (g.state == UIGestureRecognizerStateChanged) {
        if (!self.dragRow) return;
        if (!self.dragLifted && hypot(sp.x - self.dragStart.x, sp.y - self.dragStart.y) > 10.0) {
            DM_FEATURE_MARK("downloads-drag-out");
            if (self.holdMenuOpened) {   // (moved with its menu open: the menu closes, the item comes out, as Finder's)
                self.holdMenuOpened = NO;
                DMDLItemMenuClose();
                DMLog(@"[downloads] moved with the item's menu open: the menu closes, the item comes out");
            }
            BOOL (*begin)(NSArray *, CGPoint, CGRect, UIScreen *) = (BOOL (*)(NSArray *, CGPoint, CGRect, UIScreen *))dlsym(RTLD_DEFAULT, "MSBDFinderDragBeginPaths");
            CGRect from = [row convertRect:row.bounds toCoordinateSpace:scr];
            BOOL ok = NO;
            @try { ok = begin && row.download.url.path.length && begin(@[row.download.url.path], sp, from, w.screen); } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[downloads] drag: %@", e.reason]); }
            if (!ok) { DMLog(@"[downloads] drag: Finder can't carry it (Finder off, or the item is gone)"); row.highlighted = NO; self.dragRow = nil; return; }
            self.dragLifted = YES;
            row.highlighted = NO;
            DMLog(@"[downloads] an item is dragged out of the stack: the panel fades until the drop");
            UIView *panel = self.panel, *arrow = self.arrow;
            [UIView animateWithDuration:0.15 animations:^{ panel.alpha = 0.0; arrow.alpha = 0.0; }];
        }
        if (self.dragLifted) {
            void (*move)(CGPoint, BOOL) = (void (*)(CGPoint, BOOL))dlsym(RTLD_DEFAULT, "MSBDFinderDragMoveTo");
            if (move) move(sp, option);
        }
        return;
    }
    BOOL lifted = self.dragLifted, drop = g.state == UIGestureRecognizerStateEnded, menu = self.holdMenuOpened;
    DMDownloadRow *held = self.dragRow;
    self.dragRow = nil; held.highlighted = NO; self.holdMenuOpened = NO;
    if (lifted) {
        void (*end)(CGPoint, BOOL, BOOL) = (void (*)(CGPoint, BOOL, BOOL))dlsym(RTLD_DEFAULT, "MSBDFinderDragEndAt");
        if (end) end(sp, drop, option);
        self.dragLifted = NO; self.dismissAfterDrag = NO;
        DMLog([NSString stringWithFormat:@"[downloads] the dragged item was %@: the panel closes", drop ? @"dropped" : @"let go"]);
        [self dismissAnimated:NO];
    } else if (held && DMDLHoldEndOpens(menu, drop)) [self rowTapped:held event:nil];   // (held without moving, let go before its menu: opened, as a tap)
}

#pragma mark search

// The list's rows for these items (newest first; the newest at the bottom, next to the icon). Returns the rows in the items' order.
// Smoothness: a row is made once per item while the panel is open and used again by every later listing that shows the item (a search
// narrowing, widening or cleared) -- the item's place, date, size and source the same (DMDLRowPoolKey); a download still coming gets a new row each
// time (its bar is live). At most MSBD_DL_ROW_POOL_MAX are kept, the ones not shown now let go first.
static NSString *DMDLRowPoolKey(DMDownload *d) {
    if (d.active || !d.url.path.length) return nil;
    return [NSString stringWithFormat:@"%@|%.3f|%lld|%@|%d", d.url.path, d.date.timeIntervalSince1970, d.size, d.source ?: @"", d.directory ? 1 : 0];
}
- (NSArray<UIView *> *)fillList:(NSArray<DMDownload *> *)items {
    UIScrollView *scroll = self.list;
    for (UIView *v in [scroll.subviews copy]) if ([v isKindOfClass:[DMDownloadRow class]]) [v removeFromSuperview];
    const CGFloat rowH = 56.0, rowW = scroll.bounds.size.width;
    if (!self.rowPool) self.rowPool = [NSMutableDictionary dictionary];
    NSMutableSet<NSString *> *used = [NSMutableSet set];
    NSMutableArray<UIView *> *rows = [NSMutableArray array];
    for (NSUInteger k = 0; k < items.count; k++) {
        NSString *pk = DMDLRowPoolKey(items[k]);
        DMDownloadRow *row = pk && ![used containsObject:pk] ? self.rowPool[pk] : nil;
        if (row && row.bounds.size.width == rowW) { row.download = items[k]; row.highlighted = NO; row.alpha = 1.0; row.transform = CGAffineTransformIdentity; }
        else {
        row = [[DMDownloadRow alloc] initWithDownload:items[k] width:rowW];
        self.rowsMade++;
        row.poolKey = pk;
        if (pk) self.rowPool[pk] = row;
        [row addTarget:self action:@selector(rowTapped:event:) forControlEvents:UIControlEventTouchUpInside];
        UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(rowPress:)];
        lp.minimumPressDuration = 0.25; lp.allowableMovement = CGFLOAT_MAX;   // (press and move: the item comes out of the stack, as on a Mac)
        lp.delegate = self;
        [row addGestureRecognizer:lp];
        }
        if (pk) [used addObject:pk];
        row.frame = CGRectMake(0, DMDownloadRowTop(k, items.count, rowH), rowW, rowH);   // (the newest at the bottom, next to the stack)
        [scroll addSubview:row];
        [rows addObject:row];
    }
    if (self.rowPool.count > MSBD_DL_ROW_POOL_MAX)
        for (NSString *key in self.rowPool.allKeys) { if (self.rowPool.count <= MSBD_DL_ROW_POOL_MAX) break; if (![used containsObject:key]) [self.rowPool removeObjectForKey:key]; }
    scroll.contentSize = CGSizeMake(rowW, items.count * rowH);
    [self pinListToBottom];
    return rows;
}
// Fewer rows than the list has room for (a search): they sit at its bottom, next to the field, like the list itself sits next to the icon.
- (void)pinListToBottom {
    UIScrollView *scroll = self.list;
    CGFloat h = scroll.bounds.size.height, content = scroll.contentSize.height;
    scroll.contentInset = UIEdgeInsetsMake(MAX(0.0, h - content), 0, 0, 0);
    scroll.contentOffset = CGPointMake(0, MAX(-scroll.contentInset.top, content - h));   // start at the newest
}
// Live progress updates while the panel is open: updates active rows in-place when structure matches, or rebuilds cleanly when items start/finish/cancel.
- (void)activeDownloadsDidChange:(BOOL)completedChanged {
    if (![self isOpen] || !self.panel) return;
    UIView *panelSnap = self.panel;
    if (completedChanged) {
        NSArray<DMDownloadSource *> *srcs = self.sources ?: @[];
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            NSArray<DMDownload *> *fresh = DMScan(srcs, 40);
#if DEBUG
            if (access("/tmp/dockmag-empty", F_OK) == 0) fresh = @[];
#endif
            dispatch_async(dispatch_get_main_queue(), ^{
                if (self.panel != panelSnap || ![self isOpen]) return;
                self.completedItems = fresh;
                [self dm_applyMergedItemsInOpenPanel];
            });
        });
        return;
    }
    [self dm_applyMergedItemsInOpenPanel];
}
- (void)dm_applyMergedItemsInOpenPanel {
    if (![self isOpen] || !self.panel) return;
    self.items = DMMergeActiveAndCompleted(self.completedItems);
    NSString *q = [self.searchField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]] ?: @"";
    NSArray<DMDownload *> *wantResults = self.items;
    if (q.length) {
        NSString *fq = DMFold(q);
        NSMutableArray<DMDownload *> *found = [NSMutableArray array];
        for (DMDownload *d in DMActiveDownloadsSnapshot()) {
            NSString *name = d.folded ?: (d.folded = DMFold(d.url.lastPathComponent));
            if ([name containsString:fq]) [found addObject:d];
        }
        NSSet<NSString *> *hidePaths = gDLMainActivePaths;
        for (DMDownload *d in self.searchIndex ?: self.completedItems) {
            if (hidePaths.count && [hidePaths containsObject:DMDLNormPath(d.url.path)]) continue;
            NSString *name = d.folded ?: (d.folded = DMFold(d.url.lastPathComponent));
            if ([name containsString:fq]) { [found addObject:d]; if (found.count >= kSearchShown) break; }
        }
        wantResults = found;
    }
    if (self.macView) { [self dm_applyMac:wantResults]; return; }   // (Stack Style Mac: the fan or grid)

    // Check if existing DMDownloadRows match 1:1 by activeKey / url.path so progress ticks update in-place with zero scroll/gesture disruption
    NSMutableArray<DMDownloadRow *> *liveRows = [NSMutableArray array];
    for (UIView *v in self.list.subviews) if ([v isKindOfClass:[DMDownloadRow class]]) [liveRows addObject:(DMDownloadRow *)v];
    // Sort bottom-up (k=0 at largest y) to match wantResults order
    [liveRows sortUsingComparator:^NSComparisonResult(DMDownloadRow *a, DMDownloadRow *b) {
        return a.frame.origin.y > b.frame.origin.y ? NSOrderedAscending : a.frame.origin.y < b.frame.origin.y ? NSOrderedDescending : NSOrderedSame;
    }];
    BOOL sameStructure = (liveRows.count == wantResults.count);
    if (sameStructure) {
        for (NSUInteger i = 0; i < wantResults.count; i++) {
            DMDownload *oldD = liveRows[i].download, *newD = wantResults[i];
            if (oldD.active != newD.active || oldD.cancellable != newD.cancellable) { sameStructure = NO; break; }
            if (newD.active) {
                if (![oldD.activeKey ?: @"" isEqualToString:newD.activeKey ?: @""]) { sameStructure = NO; break; }
            } else {
                if (![oldD.url.path ?: @"" isEqualToString:newD.url.path ?: @""]) { sameStructure = NO; break; }
            }
        }
    }
    if (sameStructure || self.dragRow || self.dragLifted || DMDLItemMenuOpen()) {
        if (sameStructure) {
            self.results = wantResults;
            for (NSUInteger i = 0; i < wantResults.count; i++) {
                if (wantResults[i].active) [liveRows[i] dm_updateActiveFromDownload:wantResults[i]];
            }
        } else [self dm_applyWhenFree];
        return;
    }

    self.results = wantResults;
    [self fillList:wantResults];
    self.list.hidden = !wantResults.count;
    self.emptyLabel.hidden = wantResults.count > 0;
    self.emptyLabel.text = q.length ? @"No Results" : @"No recent downloads";
    [self relayoutAnimated:YES];
}
// The panel's height for what it shows now: the list as tall as the results need (at most 10 rows), the bottom
// where it opened -- or above the on-screen keyboard while that covers it -- and the top never under the status bar.
- (void)relayoutAnimated:(BOOL)animated {
    UIView *panel = self.panel;
    if (!panel) return;
    const CGFloat rowH = 56.0, chrome = 42.0 + 8.0 + 8.0 + 30.0 + kSearchRowH;
    BOOL searching = self.searchField.text.length > 0;
    CGFloat fitRowsH = self.results.count ? MIN(self.results.count, (NSUInteger)10) * rowH : 64.0;
    CGFloat want = searching ? MAX(self.openListH, fitRowsH) : fitRowsH;
    CGFloat bottom = MIN(self.openBottom, self.keyboardTop - 10.0);
    CGFloat listH = MAX(rowH, MIN(want, bottom - 54.0 - chrome));
    CGFloat height = listH + chrome;
    // (the anchor point is at the bottom edge: the frame is set through bounds and position so the pop-up transform stays untouched)
    CGRect b = panel.bounds; b.size.height = height;
    if (self.arrowDir == MSBDArrowRight || self.arrowDir == MSBDArrowLeft) { [self relayoutBesideDockTo:b bottom:bottom animated:animated]; return; }
    CGPoint pos = panel.layer.position; pos.y = bottom - height * (1.0 - panel.layer.anchorPoint.y);   // (the bottom edge, whatever the anchor: beside a side Dock it is level with the stack)
    CGFloat moved = pos.y - panel.layer.position.y;
    if (CGRectEqualToRect(b, panel.bounds) && CGPointEqualToPoint(pos, panel.layer.position)) { [self pinListToBottom]; return; }
    UIView *arrow = self.arrow;   // (its anchor is on the panel's bottom edge: it moves with it; while the keyboard lifts the panel off the stack it goes)
    CGFloat arrowAlpha = bottom >= self.openBottom - 0.5 ? panel.alpha : 0.0;
    void (^apply)(void) = ^{ panel.bounds = b; panel.layer.position = pos; [panel layoutIfNeeded]; [self pinListToBottom];
                             arrow.layer.position = CGPointMake(arrow.layer.position.x, arrow.layer.position.y + moved); arrow.alpha = arrowAlpha; };
    if (animated && !MSBReduceMotion()) [UIView animateWithDuration:0.18 delay:0 options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionCurveEaseOut animations:apply completion:nil];
    else apply();
}
// The same beside a side Dock (Settings > Dock > Position): the arrow on the panel's side edge stays level with the stack, and the panel pops up from it and
// goes back into it, its anchor at the stack's level (MenuArrow.h MSBDArrowSidePanelRelayout). The anchor moved first, where the panel and the arrow are
// now, so nothing jumps; then the new size and places. Moved by the change of the old anchor's place, the arrow left the stack as a search grew the panel
// upwards (code review 1.8.2, 7).
- (void)relayoutBesideDockTo:(CGRect)b bottom:(CGFloat)bottom animated:(BOOL)animated {
    UIView *panel = self.panel, *arrow = self.arrow;
    CALayer *pl = panel.layer, *al = arrow.layer;
    CGRect was = CGRectMake(pl.position.x - pl.anchorPoint.x * pl.bounds.size.width, pl.position.y - pl.anchorPoint.y * pl.bounds.size.height, pl.bounds.size.width, pl.bounds.size.height);
    CGFloat anchorY = 1.0, arrowMidY = 0.0;
    CGRect f = MSBDArrowSidePanelRelayout(was, b.size.height, bottom, self.stackMidY, kPanelCorner, kMSBDArrowWidth, &anchorY, &arrowMidY);
    CGPoint pos = CGPointMake(pl.position.x, CGRectGetMinY(f) + anchorY * b.size.height);   // (x: the panel's edge facing the Dock, its anchor's)
    CGRect aw = al ? CGRectMake(al.position.x - al.anchorPoint.x * al.bounds.size.width, al.position.y - al.anchorPoint.y * al.bounds.size.height, al.bounds.size.width, al.bounds.size.height) : CGRectNull;
    CGRect af = al ? CGRectMake(aw.origin.x, arrowMidY - aw.size.height / 2.0, aw.size.width, aw.size.height) : CGRectNull;
    CGPoint aAnchor = al && af.size.width > 0 && af.size.height > 0 ? CGPointMake((pos.x - af.origin.x) / af.size.width, (pos.y - af.origin.y) / af.size.height) : CGPointMake(0.5, 0.5);
    BOOL same = CGRectEqualToRect(b, panel.bounds) && CGPointEqualToPoint(pos, pl.position) && fabs(anchorY - pl.anchorPoint.y) < 0.0001 && (!al || CGPointEqualToPoint(aAnchor, al.anchorPoint));
    if (same) { [self pinListToBottom]; return; }
    CGFloat arrowAlpha = bottom >= self.openBottom - 0.5 ? panel.alpha : 0.0;   // (while the keyboard lifts the panel off the stack the arrow goes)
    [CATransaction begin]; [CATransaction setDisableActions:YES];
    pl.anchorPoint = CGPointMake(pl.anchorPoint.x, anchorY); pl.position = CGPointMake(pl.position.x, CGRectGetMinY(was) + anchorY * was.size.height);
    if (al) { al.anchorPoint = aAnchor; al.position = CGPointMake(aw.origin.x + aAnchor.x * aw.size.width, aw.origin.y + aAnchor.y * aw.size.height); }
    [CATransaction commit];
    void (^apply)(void) = ^{ panel.bounds = b; pl.position = pos; [panel layoutIfNeeded]; [self pinListToBottom];
                             al.position = pos; arrow.alpha = arrowAlpha; };   // (the arrow's anchor is the panel's: one shape)
    if (animated && !MSBReduceMotion()) [UIView animateWithDuration:0.18 delay:0 options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionCurveEaseOut animations:apply completion:nil];
    else apply();
}
// Every change of the text: the items whose name contains it, case, accents and width ignored (a search for "cafe" finds "Café"), newest
// first, at most kSearchShown of them. Searches the index once it is built, before that what the panel shows.
// Smoothness (search): the field's edits list again only after a pause of MSBD_DL_SEARCH_PAUSE_MS with no other key (a word typed
// lists once, not once per letter); a field cleared lists at once. Return, Esc, the index arriving and the test channel list at once (-searchChanged).
- (void)searchTyped {
    unsigned long serial = ++self.searchEdits;
    NSString *q = [self.searchField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]] ?: @"";
    if (!q.length) { [self searchChanged]; return; }
    self.searchPending = YES;
    __weak DMDownloadsPanel *wp = self; UIView *panel = self.panel;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(MSBD_DL_SEARCH_PAUSE_MS * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{
        DMDownloadsPanel *p = wp;
        if (!p || p.panel != panel || !p.searchPending || !MSBDDLSearchPauseFires(serial, p.searchEdits)) return;   // (another key since, or closed)
        [p searchChanged];
    });
}
- (void)searchChanged {
    self.searchPending = NO;
    NSString *q = [self.searchField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]] ?: @"";
    NSArray<DMDownload *> *results;
    if (!q.length) results = self.items;
    else {
        DM_FEATURE_MARK("dock-downloads-search");
        NSString *fq = DMFold(q);
        NSMutableArray<DMDownload *> *found = [NSMutableArray array];
        for (DMDownload *d in DMActiveDownloadsSnapshot()) {
            NSString *name = d.folded ?: (d.folded = DMFold(d.url.lastPathComponent));
            if ([name containsString:fq]) [found addObject:d];
        }
        NSSet<NSString *> *hidePaths = gDLMainActivePaths;
        for (DMDownload *d in self.searchIndex ?: self.completedItems ?: self.items) {
            if (d.active) continue;
            if (hidePaths.count && [hidePaths containsObject:DMDLNormPath(d.url.path)]) continue;
            NSString *name = d.folded ?: (d.folded = DMFold(d.url.lastPathComponent));
            if ([name containsString:fq]) { [found addObject:d]; if (found.count >= kSearchShown) break; }
        }
        results = found;
    }
    self.results = results;
    [self fillList:results];
    self.list.hidden = !results.count;
    self.emptyLabel.hidden = results.count > 0;
    self.emptyLabel.text = q.length ? @"No Results" : @"No recent downloads";
    [self relayoutAnimated:YES];
    DMLog([NSString stringWithFormat:@"[downloads] search: %lu characters -> %lu results (%@)", (unsigned long)q.length, (unsigned long)results.count, self.searchIndex ? @"index" : @"shown items"]);
}
// Return opens the first result (the newest match), as a tap on it would.
- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    if (self.searchPending) [self searchChanged];   // (typed and Return before the pause: the list for what was typed first)
    DMDownload *d = textField.text.length ? self.results.firstObject : nil;
    DMLog([NSString stringWithFormat:@"[downloads] search: Return -> %@", d ? @"opens the first result" : @"nothing to open"]);
    if (!d || d.active) return NO;
    [self dismissAnimated:YES];
    DMOpenPath(d.url, d.viaFiles);
    return NO;
}
- (void)searchEscape {
    if (self.searchField.text.length) { DMLog(@"[downloads] search: Esc clears the field"); self.searchField.text = @""; [self searchChanged]; return; }
    DMLog(@"[downloads] closes: Esc in the empty search field");
    [self dismissAnimated:YES];
}
// The panel lives in the Dock's window, in SpringBoard. For the field to get the keys (on-screen or hardware keyboard), SpringBoard has to hold the
// keyboard focus -- normally it is the front app's -- and the Dock's window has to be SpringBoard's key window (it was not: the key window was the
// Home Screen's or the switcher's, so the field never got the keys). While the field is typed in, the Dock's window is key, and the window that
// was key before is made key again afterwards. The focus: on iPadOS 16 SpringBoard already holds it itself while the Dock is up over apps (its
// "FloatingDock" focus lock, seen in SBWorkspaceKeyboardFocusController, and the panel always brings the Dock up), so the keys come to SpringBoard
// with nothing more; where the controller has -lockFocusToSpringBoardForReason: (iPadOS 15) that lock is held too, and released when the field
// lets go (the app that had the focus gets it back).
- (BOOL)searchFieldWillFocus {
    if (![self isOpen]) return NO;
    UIWindow *window = self.panel.window;
    if (!self.focusLock) {
        id ws = nil; Class wsClass = objc_getClass("SBMainWorkspace");
        if (wsClass && [(id)wsClass respondsToSelector:@selector(sharedInstance)]) ws = ((id (*)(id, SEL))objc_msgSend)((id)wsClass, @selector(sharedInstance));
        SEL kfcSel = NSSelectorFromString(@"keyboardFocusController"), lockSel = NSSelectorFromString(@"lockFocusToSpringBoardForReason:");
        id kfc = [ws respondsToSelector:kfcSel] ? ((id (*)(id, SEL))objc_msgSend)(ws, kfcSel) : nil;
        @try {
            if ([kfc respondsToSelector:lockSel]) self.focusLock = ((id (*)(id, SEL, id))objc_msgSend)(kfc, lockSel, @"MacDock Downloads search");
        } @catch (NSException *e) { DMLog([NSString stringWithFormat:@"[downloads] search: the focus lock threw %@", e]); }
        DMLog([NSString stringWithFormat:@"[downloads] search: keyboard focus controller %@, lock %@", kfc ? NSStringFromClass([kfc class]) : @"none", self.focusLock ? NSStringFromClass([self.focusLock class]) : @"none"]);
    }
    if (window && !window.isKeyWindow) {
        UIWindow *key = nil;
        for (UIWindow *w in window.windowScene.windows) if (w.isKeyWindow) key = w;
        self.keyWindowBefore = key;
        [window makeKeyWindow];
        DMLog([NSString stringWithFormat:@"[downloads] search: %@ made key (was %@), key now %d", NSStringFromClass([window class]), key ? NSStringFromClass([key class]) : @"none", window.isKeyWindow]);
    }
    [self watchKeyboard:YES];
    return YES;
}
- (void)searchFieldDidUnfocus {
    [self watchKeyboard:NO];
    id lock = self.focusLock;
    self.focusLock = nil;
    if (lock && [lock respondsToSelector:@selector(invalidate)]) { ((void (*)(id, SEL))objc_msgSend)(lock, @selector(invalidate)); DMLog(@"[downloads] search: keyboard focus given back"); }
    UIWindow *before = self.keyWindowBefore;
    self.keyWindowBefore = nil;
    if (before && !before.hidden && before.windowScene) [before makeKeyWindow];
    self.keyboardFrame = CGRectZero;
    if (self.keyboardTop < CGFLOAT_MAX) { self.keyboardTop = CGFLOAT_MAX; [self relayoutAnimated:YES]; }
}
// Esc with the panel open closes it, as a Dock stack on a Mac takes the keys while it is open -- also when an app's window has them. Keys go to
// whatever holds the keyboard focus, and with an app's window active (Aerial, Zetsu, MilkyWay4) that is the app: Esc went to it and the panel stayed
// (M1 15.6.1, 1.6.0 and 1.7.0 passes; with Finder, TextEdit or the desktop SpringBoard has them already). So while the panel is open SpringBoard
// holds the keyboard focus, as it does for our menus and dialogs (StatusBar.x DMOverlayFocus), and gives it back when the panel goes (every way
// it goes ends in -dismissAnimated:); SpringBoard's key handler then closes it (MSBDDownloadsPanelEscape). Only with a hardware keyboard attached,
// as for the menus: without one there is no Esc, and the app keeps its on-screen keyboard. The search field's own lock (-searchFieldWillFocus) is
// apart from this one; each is given back by itself.
static BOOL DMDLHardwareKeyboard(void) {
    static BOOL (*attached)(void) = NULL; static dispatch_once_t once;
    dispatch_once(&once, ^{
        void *gs = dlopen("/System/Library/PrivateFrameworks/GraphicsServices.framework/GraphicsServices", RTLD_LAZY);
        if (gs) attached = (BOOL (*)(void))dlsym(gs, "GSEventIsHardwareKeyboardAttached");
    });
    return attached ? attached() : NO;   // (cannot be read: as before, the app keeps the keys)
}
- (void)holdKeys:(BOOL)hold {
    if (!hold) {
        id lock = self.openFocusLock;
        self.openFocusLock = nil;
        if (lock) { MSBDFocusUnlock(lock); DMLog(@"[downloads] keyboard focus given back (the panel is closing)"); }
        return;
    }
    if (self.openFocusLock || !self.panel.window || !DMDLHardwareKeyboard()) return;
    NSString *how = nil;
    self.openFocusLock = MSBDFocusLockIn(self.panel.window.windowScene, @"MacDock Downloads panel", &how);   // (the panel can hang from another display's Dock)
    DMLog([NSString stringWithFormat:@"[downloads] keyboard focus to SpringBoard while the panel is open: %@%@", self.openFocusLock ? NSStringFromClass([self.openFocusLock class]) : @"no lock",
           how ? [NSString stringWithFormat:@" (the %@ call)", how] : @""]);
}
// The on-screen keyboard covers the bottom of the screen, the Dock and the field with it: while it is up the panel stands above it.
- (void)watchKeyboard:(BOOL)on {
    NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
    [nc removeObserver:self name:UIKeyboardWillChangeFrameNotification object:nil];
    [nc removeObserver:self name:UIKeyboardWillHideNotification object:nil];
    if (!on) return;
    [nc addObserver:self selector:@selector(keyboardWillChange:) name:UIKeyboardWillChangeFrameNotification object:nil];
    [nc addObserver:self selector:@selector(keyboardWillChange:) name:UIKeyboardWillHideNotification object:nil];
}
- (void)keyboardWillChange:(NSNotification *)n {
    UIWindow *window = self.panel.window;
    if (!window) return;
    CGRect end = [n.userInfo[UIKeyboardFrameEndUserInfoKey] CGRectValue];
    // (a keyboard frame comes in the screen's fixed, portrait space or in the interface's, by the iPadOS and the kind of keyboard: 16.7.7 in landscape {360, 0,
    //  408, 1024} for a keyboard across the bottom, 18.5 {0, 952.5, 1366, 71.5} for a hardware keyboard's bar. The reading that shows a keyboard counts -- across
    //  the bottom, else a floating one wider than tall --, only its part on the screen (statusbar/KeyboardDock.h MSBDKeyboardPanelFrame). Read only as the fixed
    //  space, 18.5's bar was a keyboard 342 pt above the screen and the panel went off the top, A12Z F9; read first in the interface's, a floating keyboard sent
    //  in the fixed space on 15-17 was turned a quarter, and a keyboard announced taller than shown was none: code review 1.8.2.2, 4)
    UIScreen *scr = window.screen ?: [UIScreen mainScreen];
    CGRect k = MSBDKeyboardPanelFrame([window convertRect:end fromCoordinateSpace:scr.coordinateSpace], [window convertRect:end fromCoordinateSpace:scr.fixedCoordinateSpace], window.bounds.size);
    BOOL gone = [n.name isEqualToString:UIKeyboardWillHideNotification] || CGRectIsEmpty(k) || CGRectGetMinY(k) >= CGRectGetMaxY(window.bounds) - 1.0
             || !CGRectIntersectsRect(k, window.bounds);
    CGFloat top = gone ? CGFLOAT_MAX : CGRectGetMinY(k);
    DMLog([NSString stringWithFormat:@"[downloads] search: keyboard %@ (top %.0f; end frame %@ -> %@ in the panel's window)", gone ? @"gone" : @"up", gone ? -1.0 : top, NSStringFromCGRect(end), NSStringFromCGRect(k)]);
    self.keyboardFrame = gone ? CGRectZero : k;
    if (top == self.keyboardTop) return;
    self.keyboardTop = top;
    [self relayoutAnimated:YES];
}
// "Downloads From...": closes the panel the way picking a file does, then Settings opens on Dock > Downloads From (the browser picker). The
// link is handled by our Dock row in Settings (DockSettingsRow.x), also when Settings is not running yet. Never while the screen is locked.
- (void)sourcesTapped:(UIButton *)b {
    DMLog(@"[downloads] closes: Downloads From was picked");
    [self dismissAnimated:YES];
    id lock = nil; Class lc = objc_getClass("SBLockScreenManager");
    if (lc && [(id)lc respondsToSelector:@selector(sharedInstance)]) lock = ((id (*)(id, SEL))objc_msgSend)((id)lc, @selector(sharedInstance));
    if ([lock respondsToSelector:NSSelectorFromString(@"isUILocked")] && ((BOOL (*)(id, SEL))objc_msgSend)(lock, NSSelectorFromString(@"isUILocked"))) {
        DMLog(@"[downloads] Downloads From: the screen is locked, Settings is not opened");
        return;
    }
    // Mac Status Bar running in this SpringBoard: it opens Settings as Open Apps as Windows says, then the link (see DMOpenSettingsLink); otherwise the link
    int alive = 0; uint64_t pid = 0;
    if (notify_register_check("com.besiktasliseba.macstatusbar.alive", &alive) == NOTIFY_STATUS_OK) { notify_get_state(alive, &pid); notify_cancel(alive); }
    if (pid == (uint64_t)getpid()) { DMLog(@"[downloads] Downloads From: Mac Status Bar opens Settings"); notify_post("com.besiktasliseba.macstatusbaranddock.opendownloadsfrom"); return; }
    DMOpenURLString(@"prefs:root=DOCK_MAGNIFICATION&path=DOWNLOADS");
}
- (void)folderTapped:(UIButton *)b {
    DMLog(@"[downloads] closes: a folder was picked");
    DMDownloadSource *src = self.sources[(NSUInteger)b.tag];
    [self dismissAnimated:YES];
    DMOpenPath(src.folder, src.viaFiles);
}
@end

#pragma mark - the Dock icon

@interface DMDownloadsIconView : UIView <UIPointerInteractionDelegate>
@property (nonatomic, strong) UIImageView *image;
@property (nonatomic) CGSize drawnSize;          // (the size the drawn folder was made for: an image's own size is rounded to whole pixels, 1.8.7.2)
@property (nonatomic) CGSize themeSize;          // (the size and theme-engine generation the shown app-icon picture was asked for)
@property (nonatomic) NSUInteger themeGeneration;
@property (nonatomic, strong) CALayer *pillTrackLayer;
@property (nonatomic, strong) CALayer *pillFillLayer;
@property (nonatomic) MSBDDLIconBarState progressState;
@property (nonatomic) BOOL pillReportedShown;
@property (nonatomic, copy) NSString *pileKey;   // (Stack Style Mac: what the Mac style's pile shows now -- its size, items and their thumbnails --, nil when not a pile)
- (void)tapped;
- (void)dm_applyProgressState:(MSBDDLIconBarState)state;
@end
@implementation DMDownloadsIconView
- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    self.image = [[UIImageView alloc] initWithFrame:self.bounds];
    self.image.accessibilityIgnoresInvertColors = YES;   // (Smart Invert leaves pictures as they are, like Apple's own icons: 1.3.3, audit L-3)
    self.image.contentMode = UIViewContentModeScaleAspectFit;
    self.image.userInteractionEnabled = NO;
    [self addSubview:self.image];
    [self addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(tapped)]];
    [self addInteraction:[[UIPointerInteraction alloc] initWithDelegate:self]];
    self.isAccessibilityElement = YES;   // ("Downloads, button", used as a tap is: 1.3.7, audit M-3)
    self.accessibilityLabel = @"Downloads";
    self.accessibilityTraits = UIAccessibilityTraitButton;
    DMIconThemeSetDrawer(MSBDIconDownloads, ^UIImage *(CGSize size, CGFloat scale, CGFloat radius, BOOL masked) { return DMFolderDraw(size, masked); });
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(setNeedsLayout) name:DMIconThemeChangedNotification object:nil];
    return self;
}
- (NSString *)accessibilityValue {
    MSBDDLIconBarState st = self.progressState;
    if (!st.visible || st.activeCount <= 0) return nil;
    if (st.indeterminate) {
        return st.activeCount == 1 ? @"1 download in progress" : [NSString stringWithFormat:@"%d downloads in progress", st.activeCount];
    }
    return [NSString stringWithFormat:@"%d percent downloaded", (int)llround(st.fraction * 100.0)];
}
- (BOOL)accessibilityActivate { DM_FEATURE_MARK("ax-dock-items"); [self tapped]; return YES; }
- (void)layoutSubviews {
    [super layoutSubviews];
    UIImage *was = self.image.image;
    [self dm_layoutPicture];
    if (self.image.image != was) DMDockItemPictureChanged(self);   // (its reflection and its Edit Home Screen stand-in follow: regression 1.8.4)
    [self dm_layoutProgressPill];
}
- (void)dm_applyProgressState:(MSBDDLIconBarState)state {
    DM_FEATURE_MARK("downloads-icon-progress");
    self.progressState = state;
    [self dm_layoutProgressPill];
}
- (void)dm_layoutProgressPill {
    MSBDDLIconBarState st = self.progressState;
    BOOL showPill = (st.visible != 0) && !DMEditProxiesOn(self.superview) && self.bounds.size.width >= 16.0;
    if (!showPill) {
        if (self.pillTrackLayer) {
            [CATransaction begin]; [CATransaction setDisableActions:YES];
            [self.pillFillLayer removeAnimationForKey:@"msbd.dlpill.indet"];
            self.pillTrackLayer.hidden = YES;
            [CATransaction commit];
        }
        if (self.pillReportedShown) {
            self.pillReportedShown = NO;
            DMDockItemPictureChanged(self);
        }
        return;
    }
    if (!self.pillTrackLayer) {
        CALayer *track = [CALayer layer];
        track.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.46].CGColor;
        track.borderColor = [UIColor colorWithWhite:1.0 alpha:0.30].CGColor;
        track.borderWidth = 0.5;
        track.masksToBounds = YES;
        CALayer *fill = [CALayer layer];
        fill.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.95].CGColor;
        [track addSublayer:fill];
        [self.layer addSublayer:track];
        self.pillTrackLayer = track;
        self.pillFillLayer = fill;
    }
    MSBDDLPillRect r = MSBDDLIconPillLayout(self.bounds.size.width, self.bounds.size.height);
    [CATransaction begin]; [CATransaction setDisableActions:YES];
    self.pillTrackLayer.hidden = NO;
    self.pillTrackLayer.frame = CGRectMake(r.x, r.y, r.width, r.height);
    self.pillTrackLayer.cornerRadius = r.radius;
    self.pillFillLayer.cornerRadius = r.radius;
    [CATransaction commit];

    if (st.indeterminate) {
        CGFloat segW = round(r.width * 0.38);
        if (MSBReduceMotion()) {
            [self.pillFillLayer removeAnimationForKey:@"msbd.dlpill.indet"];
            [CATransaction begin]; [CATransaction setDisableActions:YES];
            self.pillFillLayer.frame = CGRectMake((r.width - segW) * 0.5, 0, segW, r.height);
            [CATransaction commit];
        } else if (![self.pillFillLayer animationForKey:@"msbd.dlpill.indet"]) {
            [CATransaction begin]; [CATransaction setDisableActions:YES];
            self.pillFillLayer.frame = CGRectMake(0, 0, segW, r.height);
            [CATransaction commit];
            CABasicAnimation *a = [CABasicAnimation animationWithKeyPath:@"position.x"];
            a.fromValue = @(segW * 0.5);
            a.toValue = @(r.width - segW * 0.5);
            a.duration = 0.85;
            a.autoreverses = YES;
            a.repeatCount = HUGE_VALF;
            a.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
            [self.pillFillLayer addAnimation:a forKey:@"msbd.dlpill.indet"];
        }
    } else {
        [self.pillFillLayer removeAnimationForKey:@"msbd.dlpill.indet"];
        CGFloat fw = MSBDDLIconPillFillWidth(r.width, r.height, st.fraction);
        [CATransaction begin];
        [CATransaction setAnimationDuration:0.15];
        self.pillFillLayer.frame = CGRectMake(0, 0, fw, r.height);
        [CATransaction commit];
    }

    if (!self.pillReportedShown) {
        self.pillReportedShown = YES;
        DMDockItemPictureChanged(self);
    }
}
// Stack Style Mac: the icon is the stack (macOS's Display as Stack): the newest items piled (DMDLPilePicture), from the warm list; drawn again only
// when what it shows changed (its size, its items, a thumbnail that came). No items: the folder, as the tweak's (a Mac shows an empty stack's folder).
- (BOOL)dm_layoutPile {
    NSArray<DMDownload *> *items = gDLSnapItems;
    int n = MSBDDLPileCount(items.count);
    if (!MSBD_DL_STYLE_SHIPPED || gDLStyle != MSBD_DL_STYLE_MAC || !n || self.bounds.size.width < 16.0) return NO;
    DMDLHiddenAppsLook();   // (an app hidden since: its files leave the pile, read anew)
    NSMutableString *key = [NSMutableString stringWithFormat:@"%.2fx%.2f", self.bounds.size.width, self.bounds.size.height];
    for (int k = 0; k < n; k++) [key appendFormat:@"|%@|%.3f|%d", items[k].url.path, items[k].date.timeIntervalSince1970, DMThumbCached(items[k]) != nil];
    if (self.image.image && [key isEqualToString:self.pileKey]) return YES;
    NSArray<DMDownload *> *top = [items subarrayWithRange:NSMakeRange(0, (NSUInteger)n)];
    UIImage *pic = DMDLPilePicture(top, self.bounds.size);
    if (!pic) return NO;
#if MSBD_DL_STYLE_SHIPPED
    DM_FEATURE_MARK("downloads-mac-pile");
#endif
    self.image.image = pic; self.pileKey = key;
    self.themeSize = CGSizeZero; self.drawnSize = CGSizeZero;   // (the folder is drawn again when the pile goes)
    __weak DMDownloadsIconView *wself = self;
    for (DMDownload *d in top) if (!DMThumbCached(d)) DMLoadThumbnailIn(d, 0, ^(UIImage *img) { [wself setNeedsLayout]; });   // (asked once per drawing)
    return YES;
}
- (void)dm_layoutPicture {
    self.image.frame = self.bounds;
    if ([self dm_layoutPile]) return;
    if (self.pileKey) { self.pileKey = nil; self.image.image = nil; self.themeSize = CGSizeZero; self.drawnSize = CGSizeZero; }   // (the pile went: the folder again)
    // (1.7.5: the app icon's picture -- a theme's, or the folder as SpringBoard / a theme engine shapes an app's own icon; else drawn here)
    if (!CGSizeEqualToSize(self.themeSize, self.bounds.size) || self.themeGeneration != DMIconThemeGeneration() || !self.image.image) {
        UIImage *pic = DMIconThemePicture(MSBDIconDownloads, self.bounds.size, NULL);
        self.themeSize = pic ? self.bounds.size : CGSizeZero; self.themeGeneration = DMIconThemeGeneration();
        if (pic) { self.image.image = pic; self.drawnSize = CGSizeZero; return; }   // (the folder drawn again when the theme gives none -- review of 1.8.7.2)
    } else return;
    // (the size it was drawn for, not the image's own whole-pixel size: at a fractional Dock size every layout drew it again and called it a new
    //  picture, a layout loop in Edit Home Screen -- 1.8.7.2, as Finder's)
    if (!self.image.image || !CGSizeEqualToSize(self.drawnSize, self.bounds.size)) { self.image.image = DMFolderImage(self.bounds.size); self.drawnSize = self.bounds.size; }
}
- (void)tapped { [[DMDownloadsPanel shared] toggleFromIcon:self]; }
// A drop target for Finder's drag (statusbar/Finder.h finds this view by its class): the folder a drop goes into -- the stack's first folder that
// SpringBoard can open and write (iCloud Drive's Downloads with Safari's downloads on, else the first browser's; iCloud Drive can be closed to
// SpringBoard, M1 3 Oct: then the browser's folder the stack shows) --, and the look while a drag is over it.
- (NSString *)dm_dropFolder {
    // (asked on every move of a drag: the sources are read again at most every 2 s, off the main thread -- the last answer is used meanwhile;
    //  only the very first answer is read here. A folder counts when it can be opened: opendir, not a listing of everything in it)
    static NSString *folder; static CFTimeInterval at = -100; static BOOL known, reading;
    NSString *(^find)(void) = ^NSString *{
        for (DMDownloadSource *src in DMSources()) {
            NSString *p = src.folder.path; BOOL isDir = NO;
            if (!p.length || ![[NSFileManager defaultManager] fileExistsAtPath:p isDirectory:&isDir] || !isDir) continue;
            if (access(p.fileSystemRepresentation, R_OK | W_OK | X_OK) != 0) continue;
            DIR *dir = opendir(p.fileSystemRepresentation);
            if (!dir) continue;
            closedir(dir);
            return p;
        }
        return nil;
    };
    CFTimeInterval now = CACurrentMediaTime();
    if (!known) { known = YES; at = now; folder = find(); return folder; }
    if (now - at > 2.0 && !reading) {
        reading = YES; at = now;
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            NSString *f = find();
            dispatch_async(dispatch_get_main_queue(), ^{ folder = f; reading = NO; });
        });
    }
    return folder;
}
- (void)dm_setDropHover:(BOOL)on {
    DM_FEATURE_MARK("downloads-drop-target");
    DMLog([NSString stringWithFormat:@"[downloads] a Finder drag is %@ the stack", on ? @"over" : @"no longer over"]);
    [UIView animateWithDuration:0.15 animations:^{
        self.image.transform = on ? CGAffineTransformMakeScale(1.12, 1.12) : CGAffineTransformIdentity;
        self.image.alpha = on ? 0.7 : 1.0;   // (darkened, like a Mac's Dock folder taking a drop)
    }];
}
- (UIPointerStyle *)pointerInteraction:(UIPointerInteraction *)interaction styleForRegion:(UIPointerRegion *)region {
    if (!DMDockIconLift()) return nil;
    extern UITargetedPreview *MSBDDockSideIconPreview(UIView *icon, UIImage *picture, UIPreviewParameters *parameters);   // (dock/Dock.x: a copy with the Dock at a side)
    UITargetedPreview *preview = MSBDDockSideIconPreview(self, self.image.image, nil) ?: [[UITargetedPreview alloc] initWithView:self];
    return [UIPointerStyle styleWithEffect:[UIPointerLiftEffect effectWithPreview:preview] shape:nil];
}
@end

// The warm list changed while a stack is open (DMDLSnapshotSet: a watched folder changed): the open stack shows the folders as they are now, in place
// (-dm_applyMergedItemsInOpenPanel), in either style -- before, it followed only the download progress's own "finished" signal, and a download that finished as that
// signal missed it stayed out of the open fan until it was opened again (iPadOS 16.7.7, 30 Nov). Other sources too (700): On My iPad's Downloads counts only
// while something is in it, so its first file never came into an open stack, and its last one never left it.
static void DMDLOpenStackFollows(NSArray<DMDownloadSource *> *sources, NSArray<DMDownload *> *items) {
    DMDownloadsPanel *p = [DMDownloadsPanel shared];
    BOOL other = !DMDLSameSources(p.sources, sources);
    if (![p isOpen] || (!other && DMDLSameItems(p.completedItems, items))) return;
    if (other) { p.sources = sources; if (!p.macView) [p dm_buildHeader]; }
    DMLog([NSString stringWithFormat:@"[downloads] the open stack follows the folders: %lu -> %lu items", (unsigned long)p.completedItems.count, (unsigned long)items.count]);
    p.completedItems = items;
    [p dm_applyMergedItemsInOpenPanel];
}
// Stack Style: the warm list changed (DMDLSnapshotSet): the Mac style's pile follows.
static void DMDLPileItemsChanged(void) {
    if (!MSBD_DL_STYLE_SHIPPED || gDLStyle != MSBD_DL_STYLE_MAC) return;
    for (UIView *v in gDLIconViews.allObjects) [v setNeedsLayout];
}
// Stack Style: Settings > Dock > Downloads > Stack Style (Dock.x DMLoadPrefs, at start and at each settings change): an open stack closes (it opens in the
// chosen style next time), the Dock icon is drawn again (the pile or the folder). Live: no respring.
void DMDownloadsSetStyle(int style) {
    style = MSBD_DL_STYLE_SHIPPED && style == MSBD_DL_STYLE_MAC ? MSBD_DL_STYLE_MAC : MSBD_DL_STYLE_TWEAK;   // (switched off: the tweak's own, whatever was read)
    if (style == gDLStyle) return;
    gDLStyle = style;
    if (!gDLIconViews.count) return;   // (at the start, before the Dock is laid out -- its constructor: nothing drawn or open yet, no UIKit asked)
    DMLog([NSString stringWithFormat:@"[downloads] Stack Style %@", style == MSBD_DL_STYLE_MAC ? @"Mac" : @"Tweak"]);
    DMDownloadsPanel *p = [DMDownloadsPanel shared];
    if ([p isOpen]) { DMLog(@"[downloads] closes: the Stack Style changed"); [p dismissAnimated:NO]; }
    for (UIView *v in gDLIconViews.allObjects) [v setNeedsLayout];
}

// ---- called from Tweak.x ----
void DMDownloadsAttach(UIView *platter, CGRect slot, BOOL show) {
    static const void *kKey = &kKey;
    DMDownloadsIconView *icon = objc_getAssociatedObject(platter, kKey);
    if (!show || slot.size.width < 8.0) {
        if (icon) icon.hidden = YES;
        if (!show && [[DMDownloadsPanel shared] isOpen]) { DMLog(@"[downloads] closes: the Downloads icon was switched off"); [[DMDownloadsPanel shared] dismissAnimated:NO]; }
        return;
    }
    if (!icon) {
        icon = [[DMDownloadsIconView alloc] initWithFrame:CGRectMake(0, 0, slot.size.width, slot.size.height)];
        objc_setAssociatedObject(platter, kKey, icon, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [platter addSubview:icon];
        if (!gDLIconViews) gDLIconViews = [NSHashTable weakObjectsHashTable];
        [gDLIconViews addObject:icon];
        // warm up the caches (LaunchServices lookups, the download folders) so the first tap does not wait: the warm list
        DMDLSnapshotRefresh();
    }
    icon.hidden = NO;
    icon.transform = CGAffineTransformIdentity;   // hover magnification re-applies its own
    icon.bounds = CGRectMake(0, 0, slot.size.width, slot.size.height);
    icon.center = CGPointMake(CGRectGetMidX(slot), CGRectGetMidY(slot));
    [icon dm_applyProgressState:gDLMainIconState];
    [platter bringSubviewToFront:icon];
}
UIView *DMDownloadsIcon(UIView *platter) {
    static const void *kKey2 = NULL;
    (void)kKey2;
    Class c = [DMDownloadsIconView class];
    for (UIView *v in platter.subviews) if ([v isKindOfClass:c] && !v.hidden) return v;
    return nil;
}

#if DEBUG   // (test helpers: never in a release build)
// Test helper: `touch /tmp/dockmag-tap` taps the Downloads icon (there is no touch injection on the device). Polled once a second.
void DMDownloadsStartDebugPolling(void) {
    static dispatch_source_t timer;
    static time_t last = 0;
    timer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
    dispatch_source_set_timer(timer, dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC), 1 * NSEC_PER_SEC, 200 * NSEC_PER_MSEC);
    dispatch_source_set_event_handler(timer, ^{
        struct stat st;
        if (stat("/tmp/dockmag-tap", &st) != 0 || st.st_mtimespec.tv_sec == last) return;
        last = st.st_mtimespec.tv_sec;
        NSString *which = [[NSString stringWithContentsOfFile:@"/tmp/dockmag-tap" encoding:NSUTF8StringEncoding error:nil] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        BOOL tvOnly = [which isEqualToString:@"tv"];   // ("tv": the Downloads icon in another display's Dock, 1.8.6 row 41)
        for (UIWindow *w in [UIWindow allWindowsIncludingInternalWindows:YES onlyVisibleWindows:NO]) {
            if (![NSStringFromClass([w class]) isEqualToString:@"SBFloatingDockWindow"]) continue;
            if (tvOnly && (w.screen ?: [UIScreen mainScreen]) == [UIScreen mainScreen]) continue;
            NSMutableArray *stack = [NSMutableArray arrayWithObject:w];
            while (stack.count) {
                UIView *v = stack.lastObject; [stack removeLastObject];
                [stack addObjectsFromArray:v.subviews];
                if ([v isKindOfClass:[DMDownloadsIconView class]]) { DMLog(@"[downloads] debug tap"); [(DMDownloadsIconView *)v tapped]; return; }
            }
        }
        DMLog(@"[downloads] debug tap: icon not found");
    });
    dispatch_resume(timer);

    // stall detector: logs whenever the main thread was blocked for more than 0.4 s
    static dispatch_source_t beat;
    static CFAbsoluteTime lastBeat = 0;
    beat = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
    dispatch_source_set_timer(beat, dispatch_time(DISPATCH_TIME_NOW, 1 * NSEC_PER_SEC), 100 * NSEC_PER_MSEC, 20 * NSEC_PER_MSEC);
    dispatch_source_set_event_handler(beat, ^{
        CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
        if (lastBeat > 0 && now - lastBeat > 0.4) DMLog([NSString stringWithFormat:@"[stall] the main thread was blocked for %.2f s", now - lastBeat]);
        lastBeat = now;
    });
    dispatch_resume(beat);
    // `echo N > /tmp/dockmag-folder` presses header button N of the open panel
    static dispatch_source_t folderTimer;
    static time_t lastFolder = 0;
    folderTimer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
    dispatch_source_set_timer(folderTimer, dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC), 1 * NSEC_PER_SEC, 200 * NSEC_PER_MSEC);
    dispatch_source_set_event_handler(folderTimer, ^{
        struct stat st;
        if (stat("/tmp/dockmag-folder", &st) != 0 || st.st_mtimespec.tv_sec == lastFolder) return;
        lastFolder = st.st_mtimespec.tv_sec;
        FILE *f = fopen("/tmp/dockmag-folder", "r"); int n = 0; if (f) { if (fscanf(f, "%d", &n) != 1) n = 0; fclose(f); }
        [[DMDownloadsPanel shared] debugTapFolder:n];
    });
    dispatch_resume(folderTimer);
    // `echo <cmd> > /tmp/dockmag-search` drives the search of the open panel: focus, q:<text>, return, esc, resign, state (counts only, no names);
    // 1.8.8.1: order (the rows' order from the top), menu:<k> (item k's menu)
    static dispatch_source_t searchTimer;
    static struct timespec lastSearch;
    searchTimer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
    dispatch_source_set_timer(searchTimer, dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC), 300 * NSEC_PER_MSEC, 50 * NSEC_PER_MSEC);
    dispatch_source_set_event_handler(searchTimer, ^{
        struct stat st;
        if (stat("/tmp/dockmag-search", &st) != 0 || (st.st_mtimespec.tv_sec == lastSearch.tv_sec && st.st_mtimespec.tv_nsec == lastSearch.tv_nsec)) return;
        lastSearch = st.st_mtimespec;
        NSString *cmd = [[NSString stringWithContentsOfFile:@"/tmp/dockmag-search" encoding:NSUTF8StringEncoding error:nil] stringByTrimmingCharactersInSet:[NSCharacterSet newlineCharacterSet]] ?: @"";
        DMDownloadsPanel *p = [DMDownloadsPanel shared];
        if ([cmd isEqualToString:@"dlrewatch"]) {
            DMDownloadsSyncWatch(YES);
            DMLog(@"[downloads] debug dlrewatch triggered");
            return;
        }
        if ([cmd isEqualToString:@"dlstate"]) {
            NSUInteger cRows = 0, aRows = 0;
            for (DMDownload *it in p.results) { if (it.active) aRows++; else cRows++; }
            DMLog([NSString stringWithFormat:@"[downloads] debug dlstate: visible=%d indet=%d frac=%.3f active=%d open=%d rows=%lu arows=%lu crows=%lu timer=%d subs=%lu",
                   gDLMainIconState.visible, gDLMainIconState.indeterminate, gDLMainIconState.fraction, gDLMainIconState.activeCount,
                   [p isOpen] ? 1 : 0, (unsigned long)p.results.count, (unsigned long)aRows, (unsigned long)cRows,
                   gDLSampleTimer != nil ? 1 : 0, (unsigned long)gDLProgressSubscriberTokens.count]);
            return;
        }
        if ([cmd isEqualToString:@"macstate"]) {   // (Stack Style Mac: counts and places only, no names)
            NSUInteger rows = 0, actives = 0; CGRect u = CGRectNull;
            for (UIView *v in p.list.subviews) if ([v isKindOfClass:[DMDownloadRow class]]) { rows++; if (((DMDownloadRow *)v).download.active) actives++; u = CGRectUnion(u, [v.superview convertRect:v.frame toView:nil]); }
            DMDownloadsIconView *icon = nil; for (DMDownloadsIconView *v in gDLIconViews.allObjects) if (v.window) icon = v;
            DMLog([NSString stringWithFormat:@"[downloads] debug macstate: style=%@ open=%d view=%@ items=%lu rows=%lu activeRows=%lu top=%@ rowsBox=%@ panel=%@ arrow=%d warm=%ld pile=%d",
                   gDLStyle == MSBD_DL_STYLE_MAC ? @"mac" : @"tweak", [p isOpen], p.macView == MSBD_DL_VIEW_FAN ? @"fan" : p.macView == MSBD_DL_VIEW_GRID ? @"grid" : @"-",
                   (unsigned long)p.results.count, (unsigned long)rows, (unsigned long)actives, p.macMore.text ?: @"-", NSStringFromCGRect(u), NSStringFromCGRect(p.panel.frame), p.arrow != nil,
                   gDLSnapItems ? (long)gDLSnapItems.count : -1L, icon.pileKey != nil]);
            return;
        }
        if ([cmd isEqualToString:@"rowstats"]) {   // (smoothness: rows made since the panel opened, kept for re-use, shown now)
            NSUInteger shownRows = 0; for (UIView *v in p.list.subviews) if ([v isKindOfClass:[DMDownloadRow class]]) shownRows++;
            DMLog([NSString stringWithFormat:@"[downloads] debug rowstats: made=%lu pool=%lu shown=%lu results=%lu pending=%d edits=%lu",
                   p.rowsMade, (unsigned long)p.rowPool.count, (unsigned long)shownRows, (unsigned long)p.results.count, p.searchPending, p.searchEdits]);
            return;
        }
        if ([cmd hasPrefix:@"type:"]) {   // (smoothness: types the text one key every 125 ms -- 8 keys a second -- through the field's own edit path)
            NSString *t = [cmd substringFromIndex:5];
            DMDownloadsSearchField *tf = p.searchField;
            if (!tf) { DMLog(@"[downloads] debug type: no field"); return; }
            for (NSUInteger i = 1; i <= t.length; i++) {
                NSString *part = [t substringToIndex:i];
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.125 * (i - 1) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                    if (p.searchField != tf) return;
                    CFAbsoluteTime t0 = CFAbsoluteTimeGetCurrent();
                    tf.text = part; [p searchTyped];
                    DMLog([NSString stringWithFormat:@"[downloads] debug type: key %lu on the main thread %.2f ms", (unsigned long)part.length, (CFAbsoluteTimeGetCurrent() - t0) * 1000.0]);
                });
            }
            return;
        }
        DMDownloadsSearchField *f = p.searchField;
        BOOL itemCmd = [cmd isEqualToString:@"order"] || [cmd hasPrefix:@"menu:"] || [cmd hasPrefix:@"dlcancel:"];   // (Stack Style Mac: its items have no field)
        if (!f && !(itemCmd && [p isOpen])) { DMLog(@"[downloads] debug search: no panel"); return; }
        if ([cmd isEqualToString:@"focus"]) DMLog([NSString stringWithFormat:@"[downloads] debug search: becomeFirstResponder %d", [f becomeFirstResponder]]);
        else if ([cmd hasPrefix:@"q:"]) { f.text = [cmd substringFromIndex:2]; [p searchChanged]; }
        else if ([cmd isEqualToString:@"return"]) [p textFieldShouldReturn:f];
        else if ([cmd isEqualToString:@"esc"]) [p searchEscape];
        else if ([cmd isEqualToString:@"resign"]) [f resignFirstResponder];
        else if ([cmd isEqualToString:@"order"]) {   // (1.8.8.1: the rows from the list's top down, each by its place in the order -- 0 the newest --, names only of the test folder's own)
            NSString *tf = [[[NSString stringWithContentsOfFile:@"/tmp/dockmag-dlfolder" encoding:NSUTF8StringEncoding error:nil] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] stringByStandardizingPath], *inside = tf.length > 1 ? [tf stringByAppendingString:@"/"] : nil;   // (a name only for an item in the test folder: never the user's, also with that file empty)
            NSMutableArray *rows = [NSMutableArray array];
            for (UIView *v in p.list.subviews) if ([v isKindOfClass:[DMDownloadRow class]]) [rows addObject:v];
            [rows sortUsingComparator:^NSComparisonResult(UIView *a, UIView *b) { return a.frame.origin.y < b.frame.origin.y ? NSOrderedAscending : a.frame.origin.y > b.frame.origin.y ? NSOrderedDescending : NSOrderedSame; }];
            NSMutableArray *out = [NSMutableArray array];
            for (DMDownloadRow *r in rows) { NSUInteger k = [p.results indexOfObjectIdenticalTo:r.download]; BOOL own = inside && [r.download.url.path.stringByStandardizingPath hasPrefix:inside]; [out addObject:own ? [NSString stringWithFormat:@"%lu %@", (unsigned long)k, r.download.url.lastPathComponent] : [NSString stringWithFormat:@"%lu", (unsigned long)k]]; }
            DMLog([NSString stringWithFormat:@"[downloads] debug order, the list's top down: %@", [out componentsJoinedByString:@" | "]]);
        }
        else if ([cmd hasPrefix:@"menu:"]) {   // (1.8.8.1: item k's menu -- 0 the newest, at the bottom -- at its row's middle, as a hold opens it)
            NSUInteger k = (NSUInteger)[[cmd substringFromIndex:5] integerValue];
            DMDownloadRow *row = nil;
            for (UIView *v in p.list.subviews) if ([v isKindOfClass:[DMDownloadRow class]] && k < p.results.count && ((DMDownloadRow *)v).download == p.results[k]) row = (DMDownloadRow *)v;
            CGPoint mid = row ? [row convertPoint:CGPointMake(CGRectGetMidX(row.bounds), CGRectGetMidY(row.bounds)) toCoordinateSpace:(row.window.screen ?: [UIScreen mainScreen]).coordinateSpace] : CGPointZero;
            DMLog([NSString stringWithFormat:@"[downloads] debug menu %lu: %@", (unsigned long)k, row ? ([p openItemMenu:row at:mid how:@"debug"] ? @"open" : @"none") : @"no such row"]);
        }
        else if ([cmd hasPrefix:@"dlcancel:"]) {
            NSUInteger k = (NSUInteger)[[cmd substringFromIndex:9] integerValue];
            DMDownloadRow *row = nil;
            for (UIView *v in p.list.subviews) if ([v isKindOfClass:[DMDownloadRow class]] && k < p.results.count && ((DMDownloadRow *)v).download == p.results[k]) row = (DMDownloadRow *)v;
            DMLog([NSString stringWithFormat:@"[downloads] debug dlcancel %lu: row=%d cancellable=%d", (unsigned long)k, row != nil, row.cancelButton != nil]);
            if (row.cancelButton) [row.cancelButton sendActionsForControlEvents:UIControlEventTouchUpInside];
        }
        else if ([cmd isEqualToString:@"light"] || [cmd isEqualToString:@"dark"] || [cmd isEqualToString:@"system"])   // (the panel's look in the other mode, no setting changed)
            p.panel.overrideUserInterfaceStyle = [cmd isEqualToString:@"light"] ? UIUserInterfaceStyleLight : [cmd isEqualToString:@"dark"] ? UIUserInterfaceStyleDark : UIUserInterfaceStyleUnspecified;
        else if ([cmd isEqualToString:@"hit"]) {   // where a tap on the field goes: the Dock window's own hit test, and the render server's context there
            UIWindow *w = f.window;
            CGPoint c = [f convertPoint:CGPointMake(CGRectGetMidX(f.bounds), CGRectGetMidY(f.bounds)) toView:w];
            UIView *hit = [w hitTest:c withEvent:nil];
            unsigned mine = 0; @try { mine = ((unsigned (*)(id, SEL))objc_msgSend)(w, NSSelectorFromString(@"_contextId")); } @catch (id e) {}
            NSMutableString *out = [NSMutableString stringWithFormat:@"[downloads] debug hit: field centre %@ in %@ (context %u, level %.0f) -> %@", NSStringFromCGPoint(c), NSStringFromClass([w class]), mine, w.windowLevel, hit ? NSStringFromClass([hit class]) : @"nil"];
            Class serverClass = objc_getClass("CAWindowServer");
            id server = [serverClass respondsToSelector:NSSelectorFromString(@"serverIfRunning")] ? ((id (*)(id, SEL))objc_msgSend)((id)serverClass, NSSelectorFromString(@"serverIfRunning")) : nil;
            id display = [[server valueForKey:@"displays"] firstObject];
            SEL at = NSSelectorFromString(@"contextIdAtPosition:");
            if ([display respondsToSelector:at]) for (NSNumber *k in @[@1, @2]) {
                CGPoint q = CGPointMake(c.x * k.doubleValue, c.y * k.doubleValue);
                [out appendFormat:@"; server context at %@ = %u", NSStringFromCGPoint(q), ((unsigned (*)(id, SEL, CGPoint))objc_msgSend)(display, at, q)];
            } else [out appendString:@"; no window server here"];
            for (UIWindow *x in [UIWindow allWindowsIncludingInternalWindows:YES onlyVisibleWindows:YES]) {
                unsigned cid = 0; @try { cid = ((unsigned (*)(id, SEL))objc_msgSend)(x, NSSelectorFromString(@"_contextId")); } @catch (id e) {}
                if (!x.hidden && cid) [out appendFormat:@"\n  %@=%u level %.0f", NSStringFromClass([x class]), cid, x.windowLevel];
                if (![NSStringFromClass([x class]) isEqualToString:@"_UISystemGestureWindow"]) continue;
                NSMutableArray *all = [NSMutableArray array], *stack = [NSMutableArray arrayWithObject:x];
                while (stack.count) { UIView *v = stack.lastObject; [stack removeLastObject]; [all addObjectsFromArray:v.gestureRecognizers ?: @[]]; [stack addObjectsFromArray:v.subviews]; }
                for (UIGestureRecognizer *g in all) {   // (the system gestures: who decides for each, and what it calls)
                    NSString *targets = @"";
                    @try { targets = [[g valueForKey:@"_targets"] description] ?: @""; } @catch (id e) {}
                    [out appendFormat:@"\n    gesture %@ name %@ enabled %d delegate %@ targets %@", NSStringFromClass([g class]), g.name, g.enabled,
                           g.delegate ? NSStringFromClass([(NSObject *)g.delegate class]) : @"-", [[targets stringByReplacingOccurrencesOfString:@"\n" withString:@" "] substringToIndex:MIN(targets.length, (NSUInteger)220)]];
                }
            }
            DMLog(out);
        }
        UIWindow *key = nil;
        for (UIWindow *w in p.panel.window.windowScene.windows) if (w.isKeyWindow) key = w;
        DMLog([NSString stringWithFormat:@"[downloads] debug search state: open %d, chars %lu, results %lu, index %ld, first responder %d, key window %@, lock %d, keyboard top %.0f, panel %@",
               [p isOpen], (unsigned long)f.text.length, (unsigned long)p.results.count, p.searchIndex ? (long)p.searchIndex.count : -1L, f.isFirstResponder,
               key ? NSStringFromClass([key class]) : @"none", p.focusLock != nil, p.keyboardTop == CGFLOAT_MAX ? -1.0 : p.keyboardTop, NSStringFromCGRect(p.panel.frame)]);
    });
    dispatch_resume(searchTimer);
}
#endif

// Esc with the panel open while SpringBoard has the keys (the panel holds them while it is open, -holdKeys:; our Finder or TextEdit window or the
// desktop have them anyway): the panel closes, as a Dock stack does on a Mac (the key went on to Finder before: its search was cleared or the app
// behind was told to put its typing away, M1 report 27 Oct). MacStatusBar asks this first from SpringBoard's key handling (found with dlsym:
// nothing happens without this tweak). YES: it was open and goes.
__attribute__((visibility("default"))) BOOL MSBDDownloadsPanelEscape(void) {
    DMDownloadsPanel *p = [DMDownloadsPanel shared];
    if (![p isOpen]) return NO;
    if (DMDLItemMenuOpen()) return NO;   // (an item's menu over the panel: Esc closes that menu, as it closes any of our menus -- 1.8.8.1)
    // (text in the search field: Esc clears it first, as the field's own Esc does -- the key comes this way, not to the field's key command, while
    //  SpringBoard holds the keys, which is always while the panel is open with a hardware keyboard: "zzqx" typed, one Esc closed the panel, M1 29 Oct)
    if (MSBDComposing(p.searchField)) return NO;
    if (p.searchField.text.length) { [p searchEscape]; return YES; }
    DMLog(@"[downloads] closes: Esc");
    [p dismissAnimated:YES];
    return YES;
}
// A switcher opens: MacStatusBar's Mac Switcher, or iPadOS's App Switcher its tick saw while one of its menus was open (StatusBar.x
// DMCloseMenusForSwitcher, found with dlsym: nothing calls this without that tweak). The panel closes, an item's menu over it with it, as a Dock
// stack closes when Mission Control opens on a Mac. Before (1.8.8.2 B71) it stayed open under the Mac Switcher's view and was still there after it:
// the watch above sees iPadOS's App Switcher only. YES: it was open and goes.
__attribute__((visibility("default"))) BOOL MSBDDownloadsPanelSwitcherClose(const char *which) {
    DMDownloadsPanel *p = [DMDownloadsPanel shared];
    if (![p isOpen]) return NO;
    DM_FEATURE_MARK("switcher-closes-stack");
    DMLog([NSString stringWithFormat:@"[downloads] closes: %s came up", which ?: "a switcher"]);
    [p dismissAnimated:YES];
    return YES;
}
// The panel is on the screen now (StatusBar.x DMMenusOfOursShown, found with dlsym: nothing calls this without that tweak). A picture of the screen
// taken now has it in it: the Mac Switcher's gesture's start picture is not kept for its view then (1.8.8.2 B71 review). Nothing changes.
__attribute__((visibility("default"))) BOOL MSBDDownloadsPanelShown(void) {
    return [[DMDownloadsPanel shared] isOpen];
}
BOOL DMDownloadsPanelContainsTouch(UITouch *touch) {
    DMDownloadsPanel *p = [DMDownloadsPanel shared];
    if (![p isOpen] || !touch) return NO;
    if (DMDLItemMenuOpen()) return YES;   // (an item's menu over the panel: the touch is the menu's -- the Dock and the window under it stay, 1.8.8.1)
    UIView *panel = p.panel;
    if (DMIsTypingInKeyboard(touch.window)) return YES;   // (typing into the search field: the Dock does not go, and the panel with it)
    CGPoint s = [touch locationInView:nil];   // (the touch's own window coordinates)
    CGPoint onScreen = [touch.window convertPoint:s toCoordinateSpace:touch.window.screen.coordinateSpace];
    // (the Dock's dismiss gesture sees the touch in SpringBoard's system gesture window, not in the keyboard's: where the keyboard is, it is typing)
    if (p.searchField.isFirstResponder && CGRectContainsPoint(p.keyboardFrame, [panel.window convertPoint:onScreen fromCoordinateSpace:panel.window.screen.coordinateSpace])) return YES;
    CGPoint inPanel = [panel convertPoint:onScreen fromCoordinateSpace:panel.window.screen.coordinateSpace];
    if (p.macView == MSBD_DL_VIEW_FAN) {   // (Stack Style Mac: the fan covers the window but is only its items -- 8 pt around each, as the panel's edge)
        for (UIView *v in [p.list.subviews arrayByAddingObjectsFromArray:panel.subviews])
            if (![v isKindOfClass:[UIScrollView class]] && !v.hidden && CGRectContainsPoint(CGRectInset([v.superview convertRect:v.frame toView:panel], -8.0, -8.0), inPanel)) return YES;
        return NO;
    }
    return CGRectContainsPoint(CGRectInset(panel.bounds, -8.0, -8.0), inPanel);
}
void DMDownloadsTouchBegan(UIView *view) { [[DMDownloadsPanel shared] touchBeganOnView:view]; }
// Every touch event SpringBoard gets (Dock.x, -[UIApplication sendEvent:], before UIKit handles it): while the panel is open, a press that begins in
// its window is noted with its event's buttons -- a secondary click's menu comes from UIKit's ask for it (-dm_secondaryClickIn:at:), and its release
// opens nothing (-rowTapped:event:). Not the system gestures' copy of a touch (another window). 1.8.8.1.
void DMDownloadsNotePress(UIEvent *event) {
    DMDownloadsPanel *p = [DMDownloadsPanel shared];
    if (![p isOpen]) return;
    UIWindow *w = p.panel.window;
    for (UITouch *t in event.allTouches) {
        if (t.phase != UITouchPhaseBegan || !w || t.window != w) continue;
        long b = 0;
        if (@available(iOS 13.4, *)) b = (long)event.buttonMask;
        gDLPressTouch = t; gDLPressButtons = b; gDLPressTaken = 0;
        return;
    }
}

#if MSBD_EXT15   // (for the iPadOS 15 desktop on an external display, statusbar/Ext15Desktop.m)
#pragma mark - for the iOS 15 TV desktop (MacStatusBar's Ext15Desktop.m finds these with dlsym)
// The TV Dock's Downloads stack: the same folder picture, the same sources and newest-first scan, the same way of opening (Files / Filza).
UIImage *MSBDDownloadsFolderImage(CGFloat side);
UIImage *MSBDDownloadsFolderImage(CGFloat side) { return DMFolderImage(CGSizeMake(side, side)); }
NSArray<NSDictionary *> *MSBDDownloadsRecent(NSUInteger limit);
NSArray<NSDictionary *> *MSBDDownloadsRecent(NSUInteger limit) {   // (reads folders: call it off the main thread)
    NSMutableArray *out = [NSMutableArray array];
    for (DMDownload *d in DMScan(DMSources(), limit)) {
        UIColor *tint = nil; NSString *symbol = DMSymbolFor(d, &tint);
        [out addObject:@{ @"name": d.url.lastPathComponent ?: @"", @"path": d.url.path ?: @"", @"date": d.date ?: [NSDate distantPast], @"source": d.source ?: @"",
                          @"viaFiles": @(d.viaFiles), @"symbol": symbol ?: @"doc.fill", @"tint": tint ?: [UIColor systemGrayColor], @"age": DMAgeText(d.date) ?: @"", @"size": DMSizeText(d) ?: @"" }];
    }
    return out;
}
void MSBDDownloadsOpen(NSString *path, BOOL viaFiles);
void MSBDDownloadsOpen(NSString *path, BOOL viaFiles) { if (path.length) DMOpenPath([NSURL fileURLWithPath:path], viaFiles); }

// The TV Dock's Downloads stack edits the SAME sources as Settings > Dock > Downloads From (Ext15Desktop.m, "Downloads From..." on the TV):
// the same keys, the same first-time seeding, one writer here.
NSArray<NSString *> *MSBDDownloadsChosenApps(void);
NSArray<NSString *> *MSBDDownloadsChosenApps(void) { return DMChosenApps(); }
NSArray<NSString *> *MSBDDownloadsKnownBrowsers(void);
NSArray<NSString *> *MSBDDownloadsKnownBrowsers(void) { NSMutableArray *m = [NSMutableArray array]; for (NSArray *b in DMBrowserList()) [m addObject:b[0]]; return m; }
BOOL MSBDDownloadsSafariOn(void);
BOOL MSBDDownloadsSafariOn(void) {
    CFPreferencesAppSynchronize(DM_DOMAIN);
    BOOL on = YES; CFPropertyListRef s = CFPreferencesCopyValue(CFSTR("downloadsSafari"), DM_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (s) { if (CFGetTypeID(s) == CFBooleanGetTypeID()) on = CFBooleanGetValue(s); CFRelease(s); }
    return on;
}
void MSBDDownloadsSetSource(NSString *bundleOrSafari, BOOL on);   // ("safari" = Downloads From Safari; otherwise a bundle id in downloadApps)
void MSBDDownloadsSetSource(NSString *bundleOrSafari, BOOL on) {
    if (!bundleOrSafari.length) return;
    if ([bundleOrSafari isEqualToString:@"safari"]) {
        CFPreferencesSetValue(CFSTR("downloadsSafari"), on ? kCFBooleanTrue : kCFBooleanFalse, DM_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    } else {
        NSMutableArray *apps = [DMChosenApps() mutableCopy] ?: [NSMutableArray array];
        [apps removeObject:bundleOrSafari];
        if (on) [apps addObject:bundleOrSafari];
        CFPreferencesSetValue(CFSTR("downloadApps"), (__bridge CFPropertyListRef)apps, DM_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    }
    CFPreferencesSynchronize(DM_DOMAIN, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    notify_post(MSBD_DL_SOURCES_NOTIFY);   // (as Settings' rows: the iPad's icon and the progress watch its folders from now on, 694)
    DMLog([NSString stringWithFormat:@"[downloads] source %@ %@ (from the TV)", bundleOrSafari, on ? @"on" : @"off"]);
}
#endif
