// test-savetofolder.m -- Save Downloads To keeps to the folder that was chosen: SpringBoard's side (statusbar/MSBDDownloadPlace.m, included here) and Finder's
// move (statusbar/MSBDNativeWindowFinder.m, linked) run together, from the note in the app's container to the file in its place. Real files, the app's
// container and the chosen folder are the test's own; what an app can do to its own folders at any moment happens at the moment before the move.
#import "MSBDNativeTestStubs.h"
#import <objc/runtime.h>
#include <CoreFoundation/CoreFoundation.h>
#include <fcntl.h>
#include <mach-o/dyld.h>
#include <notify.h>
#include <stdio.h>
#include <sys/mount.h>
#include <sys/stat.h>
#include <unistd.h>

// ---- what stands around it: the settings, the notifications, the dialog, the rights ----------------------------------------------------------------
static NSMutableDictionary *gPrefs;          // (the Dock's settings, this test's own)
static uint64_t gState = 99; static int gPosts;
static NSMutableArray<NSString *> *gSaid;
static CFPropertyListRef F6Pref(CFStringRef k, CFStringRef d) { (void)d; return (CFPropertyListRef)CFBridgingRetain(gPrefs[(__bridge NSString *)k]); }
static Boolean F6Sync(CFStringRef d) { (void)d; return true; }
static uint32_t F6Check(const char *n, int *t) { (void)n; *t = 7; return NOTIFY_STATUS_OK; }
static uint32_t F6State(int t, uint64_t s) { (void)t; gState = s; return NOTIFY_STATUS_OK; }
static uint32_t F6Post(const char *n) { (void)n; gPosts++; return NOTIFY_STATUS_OK; }
static uint32_t F6Dispatch(const char *n, int *t, dispatch_queue_t q, notify_handler_t h) { (void)n; (void)q; (void)h; *t = 8; return NOTIFY_STATUS_OK; }
__attribute__((visibility("hidden"))) void F6Sheet(NSString *title, NSString *message, NSString *action, BOOL destructive, void (^then)(NSString *), void (^cancel)(void)) {
    (void)action; (void)destructive; (void)cancel; [gSaid addObject:[NSString stringWithFormat:@"%@ | %@", title, message]]; then(@"");
}
static const char *F6Image(uint32_t i) { return i ? _dyld_get_image_name(i) : "/x/DockMagnification.dylib"; }   // (the Dock's part is loaded)
#define CFPreferencesCopyAppValue F6Pref
#define CFPreferencesAppSynchronize F6Sync
#define notify_register_check F6Check
#define notify_set_state F6State
#define notify_post F6Post
#define notify_register_dispatch F6Dispatch
#define MSBDFinderLooseSheet F6Sheet
#define _dyld_get_image_name F6Image
#include F6_RULES
static dispatch_block_t gAtPlace;   // (between the look at the note and Finder's turn: the name is worked out there)
static NSString *F6Final(NSDictionary *r, NSString *own) { dispatch_block_t once = gAtPlace; gAtPlace = nil; if (once) once(); return MSBDSaveToFinalName(r, own); }
#define MSBDSaveToFinalName F6Final
#include F6_PLACE
void MSBDTestFinderGoesOn(void); void MSBDNativeBeforeRestart(void); extern int gMSBDTestWrittenOut;

static int gPass = 0, gFail = 0;
static void Check(BOOL ok, NSString *what) { printf("%s  %s\n", ok ? "PASS" : "FAIL", what.UTF8String); if (ok) gPass++; else gFail++; }

// ---- the apps' containers and the moment before the move --------------------------------------------------------------------------------------------
static NSMutableDictionary<NSString *, NSString *> *gBoxes;
@interface F6Proxy : NSObject @property (nonatomic, copy) NSString *box; @end
@implementation F6Proxy
- (NSURL *)dataContainerURL { return self.box ? [NSURL fileURLWithPath:self.box] : nil; }
@end
static id F6For(id self, SEL _cmd, NSString *bid) { (void)self; (void)_cmd; F6Proxy *p = [F6Proxy new]; p.box = gBoxes[bid]; return p; }
static dispatch_block_t gBetween; static BOOL gCoordinated = YES; static int gMoves;
static void F6WriteWrite(id self, SEL _cmd, NSURL *a, NSFileCoordinatorWritingOptions o, NSURL *b, NSFileCoordinatorWritingOptions p, NSError **e, void (^go)(NSURL *, NSURL *)) {
    (void)self; (void)_cmd; (void)o; (void)p; (void)e; gMoves++;
    dispatch_block_t once = gBetween; gBetween = nil; if (once) once();
    go(a, b);
}
static void F6DidMove(id self, SEL _cmd, NSURL *a, NSURL *b) { (void)self; (void)_cmd; (void)a; (void)b; }
static BOOL F6Coordinated(NSString *p) { (void)p; return gCoordinated; }

// (the system's own: a right for the folder a path leads to at that moment, and it says which one that was)
static dispatch_block_t gAtIssue; static NSString *gAsked;
__attribute__((visibility("default"), used)) char *sandbox_extension_issue_file(const char *kind, const char *path, uint32_t flags) {
    (void)kind; (void)flags; gAsked = @(path);
    dispatch_block_t once = gAtIssue; gAtIssue = nil; if (once) once();
    char r[PATH_MAX], *out = NULL; if (!realpath(path, r)) return NULL;
    asprintf(&out, "0a1b;00;00000000;00000000;00000000;001a;com.apple.app-sandbox.read-write;01;01000004;0000000000000001;01;%s", r);
    return out;
}

// (the copy's first step: whoever owns the folder puts an alias under the half file's name right then, to a place where nothing is yet)
static NSString *gAliasTo;
static int F6Clone(const char *s, const char *d, uint32_t f) { (void)s; (void)f; NSString *to = gAliasTo; gAliasTo = nil; if (to) symlink(to.fileSystemRepresentation, d); return -2; }   // (-2: and then the real one)

// ---- files ------------------------------------------------------------------------------------------------------------------------------------------
static NSFileManager *fm; static NSString *gRoot; static int gRun;
static NSString *P(NSString *a, NSString *b) { return [a stringByAppendingPathComponent:b]; }
static NSString *mk(NSString *d) { [fm createDirectoryAtPath:d withIntermediateDirectories:YES attributes:nil error:nil]; return d; }
static void put(NSString *p, NSString *t) { [t writeToFile:p atomically:NO encoding:NSUTF8StringEncoding error:nil]; }
static NSString *get(NSString *p) { return [NSString stringWithContentsOfFile:p encoding:NSUTF8StringEncoding error:nil]; }
static BOOL there(NSString *p) { struct stat st; return lstat(p.fileSystemRepresentation, &st) == 0; }
static NSString *list(NSString *d) { return [[[fm contentsOfDirectoryAtPath:d error:nil] sortedArrayUsingSelector:@selector(compare:)] componentsJoinedByString:@" "]; }
static BOOL same(NSString *a, NSString *b) { return a && [MSBDSaveToPlain(a) isEqualToString:MSBDSaveToPlain(b)]; }   // ("/private/var" and "/var" are one)
static BOOL is(NSString *d, NSString *names) { return [list(d) isEqualToString:names]; }
// The folder is taken from under its name and a link to another one put there, as whoever owns it can at any time.
static void Swap(NSString *dir, NSString *to) { rename(dir.fileSystemRepresentation, [dir stringByAppendingString:@".away"].fileSystemRepresentation); symlink(to.fileSystemRepresentation, dir.fileSystemRepresentation); }

static NSString *gBox, *gDl, *gTo, *gElse, *gNote; static NSUInteger gSaidBefore;
static NSString *Begin(NSString *app) {   // (a new container, a chosen folder and a folder that is nobody's business; returns the download's id)
    NSString *d = P(gRoot, [NSString stringWithFormat:@"r%d", ++gRun]);
    gBox = mk(P(d, @"box")); gDl = mk(P(gBox, @"Documents/Downloads")); gTo = mk(P(d, @"chosen")); gElse = mk(P(d, @"else"));
    gBoxes = [@{ app: gBox } mutableCopy]; gBetween = nil; gAtPlace = nil; gAtIssue = nil; gAsked = nil; gMoves = 0; gSaidBefore = gSaid.count;
    return NSUUID.UUID.UUIDString;
}
static void Note(NSString *u, NSString *to, NSString *folder, NSString *name, NSString *file, NSDictionary *more) {   // (the app's side: the download is complete)
    NSMutableDictionary *r = [MSBDSaveToRecord(u, to, folder, name, NSDate.date.timeIntervalSince1970) mutableCopy];
    if (file) r[@"file"] = file;
    [r addEntriesFromDictionary:more ?: @{}];
    MSBDSaveToRecordWrite(gBox, r); gNote = MSBDSaveToRecordPath(gBox, u);
}
static void Look(void) {
    DPLook(); dispatch_sync(MSBDFinderFileQueue(), ^{});
    [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.02]];   // (what is said, on the main queue)
}
static NSUInteger Said(void) { return gSaid.count - gSaidBefore; }
static void Mode(NSString *row, id dock) { if (row) gPrefs[@"saveDownloadsTo"] = row; else [gPrefs removeObjectForKey:@"saveDownloadsTo"]; if (dock) gPrefs[@"tweakEnabled"] = dock; else [gPrefs removeObjectForKey:@"tweakEnabled"]; DPPublish(); }

static void F6NameTaken(void) { put(P(gDl, @"a.txt"), @"again"); }   // (at the step after the move: the app makes a new file under the old name)

int main(int argc, const char **argv) { @autoreleasepool {
    if (argc < 2) return 2;
    NSString *reynard = @"com.minh-ton.Reynard", *safari = @"com.apple.mobilesafari", *u;
    fm = NSFileManager.defaultManager; gRoot = @(argv[1]).stringByStandardizingPath; mk(gRoot);
    char real[PATH_MAX]; if (realpath(gRoot.fileSystemRepresentation, real)) gRoot = @(real);
    gPrefs = [NSMutableDictionary dictionary]; gSaid = [NSMutableArray array];
    Class lp = objc_getClass("LSApplicationProxy"); if (!lp) { lp = objc_allocateClassPair(NSObject.class, "LSApplicationProxy", 0); objc_registerClassPair(lp); }
    class_replaceMethod(object_getClass(lp), NSSelectorFromString(@"applicationProxyForIdentifier:"), (IMP)F6For, "@@:@");
    method_setImplementation(class_getInstanceMethod(NSFileCoordinator.class, @selector(coordinateWritingItemAtURL:options:writingItemAtURL:options:error:byAccessor:)), (IMP)F6WriteWrite);
    method_setImplementation(class_getInstanceMethod(NSFileCoordinator.class, @selector(itemAtURL:didMoveToURL:)), (IMP)F6DidMove);
    gMSBDTestCoordinatedFn = F6Coordinated; gMSBDTestFinderAlwaysWritable = YES;
    Mode(@"ask", nil);

    printf("-- what it is for\n");
    u = Begin(reynard); put(P(gDl, @"a.zip"), @"mine"); put(P(gTo, @"a.zip"), @"theirs"); Note(u, @"folder", gTo, nil, P(gDl, @"a.zip"), nil); Look();
    Check([get(P(gTo, @"a 2.zip")) isEqualToString:@"mine"] && [get(P(gTo, @"a.zip")) isEqualToString:@"theirs"] && is(gDl, @"") && !there(gNote) && !Said(), @"a finished download goes to the chosen folder, under a free name, and its note goes");
    gCoordinated = NO; u = Begin(reynard); put(P(gDl, @"a.zip"), @"mine"); Note(u, @"folder", gTo, @"b", P(gDl, @"a.zip"), nil); Look(); gCoordinated = YES;
    Check([get(P(gTo, @"b.zip")) isEqualToString:@"mine"] && is(gDl, @""), @"under the name typed in the sheet, in a folder nobody coordinates");
    u = Begin(reynard); put(P(gDl, @"a.zip"), @"mine"); gMSBDTestFinderAlwaysWritable = NO; Note(u, @"downloads", nil, @"new.zip", P(gDl, @"a.zip"), nil); Look();
    Check(is(gDl, @"new.zip") && !Said(), @"a new name in the app's own Downloads needs no other folder's rule");
    u = Begin(reynard); put(P(gDl, @"a.zip"), @"mine"); Note(u, @"folder", gElse, nil, P(gDl, @"a.zip"), nil); Look(); gMSBDTestFinderAlwaysWritable = YES;
    Check(is(gDl, @"a.zip") && is(gElse, @"") && !there(gNote) && Said() == 1, @"a folder that is not one of the user's places: it stays in Downloads, and that is said once");
    u = Begin(reynard); put(P(gDl, @"a.zip"), @"mine"); Note(u, @"folder", P(gTo, @"none"), nil, P(gDl, @"a.zip"), nil); Look();
    Check(is(gDl, @"a.zip") && Said() == 1, @"a folder that is gone: it stays in Downloads, and that is said");
    u = Begin(reynard); put(P(gDl, @"a.zip"), @"mine"); Note(u, @"folder", gTo, nil, P(gDl, @"a.zip"), nil); chmod(gDl.fileSystemRepresentation, 0555); Look(); chmod(gDl.fileSystemRepresentation, 0755);
    Check([get(P(gTo, @"a.zip")) isEqualToString:@"mine"] && is(gTo, @"a.zip") && is(gDl, @"a.zip"), @"a rename that is refused becomes a copy: whole, nothing half there, and nothing lost");
    u = Begin(safari); mk(P(gElse, @"p.pages")); put(P(gElse, @"p.pages/x"), @"x"); Note(u, @"folder", gTo, nil, P(gElse, @"p.pages"), nil); Look();
    Check([get(P(gTo, @"p.pages/x")) isEqualToString:@"x"] && is(gElse, @""), @"Safari's: a package outside its container moves as one");
    u = Begin(reynard); put(P(gDl, @"a.zip"), @"mine"); Note(u, @"folder", gTo, nil, nil, nil); Look();
    Check(is(gDl, @"a.zip") && there(gNote) && !Said(), @"a download that is not complete waits, and so does its note");

    u = Begin(reynard); put(P(gDl, @"a.zip"), @"mine"); Note(u, @"folder", gTo, nil, P(gDl, @"a.zip"), nil); gBetween = ^{ put(P(gTo, @"a.zip"), @"theirs"); }; Look();
    Check([get(P(gTo, @"a.zip")) isEqualToString:@"theirs"] && [get(P(gTo, @"a 2.zip")) isEqualToString:@"mine"], @"a name taken at the last moment is never written over");
    u = Begin(reynard); put(P(gDl, @"a.zip"), @"mine"); Note(u, @"folder", gTo, nil, P(gDl, @"a.zip"), nil); chmod(gDl.fileSystemRepresentation, 0555);
    MSBDNativeBeforeRestart(); Look(); BOOL waits = there(gNote) && is(gDl, @"a.zip") && is(gTo, @"") && !Said(); MSBDTestFinderGoesOn(); Look(); chmod(gDl.fileSystemRepresentation, 0755);
    Check(waits && [get(P(gTo, @"a.zip")) isEqualToString:@"mine"] && !there(gNote), @"a respring in the middle of a copy: nothing half, nothing said, and the next SpringBoard does it");

    printf("-- a folder that changes at the moment before the move\n");
    u = Begin(reynard); put(P(gDl, @"a.txt"), @"mine"); put(P(gElse, @"a.txt"), @"private"); Note(u, @"folder", gTo, nil, P(gDl, @"a.txt"), nil);
    gAtPlace = ^{ Swap(gDl, gElse); }; Look();
    Check([get(P(gElse, @"a.txt")) isEqualToString:@"private"] && is(gTo, @"") && Said() == 1, @"the app's Downloads leads elsewhere right after the look: nothing is taken from there");
    u = Begin(reynard); put(P(gDl, @"a.txt"), @"mine"); put(P(gElse, @"a.txt"), @"private"); Note(u, @"folder", gTo, nil, P(gDl, @"a.txt"), nil);
    gBetween = ^{ Swap(gDl, gElse); }; Look();
    Check([get(P(gElse, @"a.txt")) isEqualToString:@"private"] && ![get(P(gTo, @"a.txt")) isEqualToString:@"private"], @"the app's Downloads leads elsewhere by then: nothing is taken from there");
    u = Begin(reynard); put(P(gDl, @"a.txt"), @"mine"); mk(P(gElse, @"Downloads")); put(P(gElse, @"Downloads/a.txt"), @"private"); Note(u, @"folder", gTo, nil, P(gDl, @"a.txt"), nil);
    gBetween = ^{ Swap(P(gBox, @"Documents"), gElse); }; Look();
    Check([get(P(gElse, @"Downloads/a.txt")) isEqualToString:@"private"] && ![get(P(gTo, @"a.txt")) isEqualToString:@"private"], @"the folder above it leads elsewhere by then: the same");
    u = Begin(reynard); put(P(gDl, @"a.txt"), @"mine"); Note(u, @"folder", gTo, nil, P(gDl, @"a.txt"), nil);
    gBetween = ^{ Swap(gTo, gElse); }; Look();
    Check(is(gElse, @"") && ([get(P([gTo stringByAppendingString:@".away"], @"a.txt")) isEqualToString:@"mine"] || is(gDl, @"a.txt")), @"the chosen folder leads elsewhere by then: nothing lands there, the download is not lost");
    gCoordinated = NO; u = Begin(reynard); put(P(gDl, @"a.txt"), @"mine"); mk(P(gElse, @"Downloads")); put(P(gElse, @"Downloads/a.txt"), @"private"); Swap(P(gBox, @"Documents"), gElse);
    Note(u, @"folder", gTo, nil, P(gDl, @"a.txt"), nil); Look(); gCoordinated = YES;
    Check([get(P(gElse, @"Downloads/a.txt")) isEqualToString:@"private"] && is(gTo, @""), @"it leads elsewhere from the start: nothing is taken from there");
    u = Begin(reynard); put(P(gDl, @"a.txt"), @"mine"); put(P(gElse, @"x"), @"private"); Note(u, @"folder", gTo, nil, P(gDl, @"a.txt"), nil);
    gBetween = ^{ unlink(P(gDl, @"a.txt").fileSystemRepresentation); symlink(P(gElse, @"x").fileSystemRepresentation, P(gDl, @"a.txt").fileSystemRepresentation); }; Look();
    Check(is(gTo, @"") && is(gElse, @"x") && Said() == 1, @"the file is an alias by then: no alias is put into the chosen folder");
    u = Begin(reynard); put(P(gDl, @"a.txt"), @"mine"); put(P(gElse, @"x"), @"private"); Note(u, @"folder", gTo, nil, P(gDl, @"a.txt"), nil);
    gBetween = ^{ unlink(P(gDl, @"a.txt").fileSystemRepresentation); symlink(P(gElse, @"x").fileSystemRepresentation, P(gDl, @"a.txt").fileSystemRepresentation); };
    gMSBDTestCopiedFn = F6NameTaken; Look(); gMSBDTestCopiedFn = NULL;
    Check(is(gTo, @"") && is(gElse, @"x") && is(gDl, @"a.txt") && Said() == 1, @"the same, and its old name is taken when it should go back: it does not stay in the chosen folder either");
    u = Begin(reynard); put(P(gDl, @"a.txt"), @"mine"); put(P(gElse, @"x"), @"private"); Note(u, @"folder", gTo, nil, P(gDl, @"a.txt"), nil); chmod(gDl.fileSystemRepresentation, 0755);
    gBetween = ^{ unlink(P(gDl, @"a.txt").fileSystemRepresentation); symlink(P(gElse, @"x").fileSystemRepresentation, P(gDl, @"a.txt").fileSystemRepresentation); chmod(gDl.fileSystemRepresentation, 0555); }; Look();
    chmod(gDl.fileSystemRepresentation, 0755);
    Check(is(gTo, @"") && is(gElse, @"x"), @"the same where the rename becomes a copy: no alias, nothing half");
    u = Begin(reynard); put(P(gDl, @"a.txt"), @"mine"); Note(u, @"folder", gTo, nil, P(gDl, @"a.txt"), nil); chmod(gDl.fileSystemRepresentation, 0555);
    gAliasTo = P(gElse, @"new"); gMSBDTestClonefileFn = F6Clone; Look(); gMSBDTestClonefileFn = NULL; chmod(gDl.fileSystemRepresentation, 0755);
    Check(!gAliasTo && is(gElse, @"") && is(gDl, @"a.txt") && Said() == 1, @"an alias under the half file's name at the last moment: nothing is made where it leads, the file stays, and that is said");

    printf("-- the notes themselves\n");
    u = Begin(reynard); put(P(gDl, @"a.txt"), @"mine"); Note(u, @"folder", gTo, nil, P(gDl, @"a.txt"), nil); put(P(gElse, gNote.lastPathComponent), @"somebody's");
    gBetween = ^{ Swap(gNote.stringByDeletingLastPathComponent, gElse); }; Look();
    Check([get(P(gElse, gNote.lastPathComponent)) isEqualToString:@"somebody's"], @"the notes' folder leads elsewhere by then: nothing is deleted there");
    u = Begin(reynard); put(P(gDl, @"a.txt"), @"mine"); Note(u, @"folder", gTo, nil, P(gDl, @"a.txt"), nil); [fm copyItemAtPath:gNote toPath:P(gElse, gNote.lastPathComponent) error:nil];
    Swap(gNote.stringByDeletingLastPathComponent, gElse); Look();
    Check(there(P(gElse, gNote.lastPathComponent)) && is(gDl, @"a.txt") && is(gTo, @""), @"it leads elsewhere from the start: no note is read there, none deleted");
    u = Begin(reynard); put(P(gDl, @"a.txt"), @"mine"); Note(u, @"folder", gTo, nil, P(gDl, @"a.txt"), nil); [fm moveItemAtPath:gNote toPath:P(gElse, @"n") error:nil];
    symlink(P(gElse, @"n").fileSystemRepresentation, gNote.fileSystemRepresentation); Look();
    Check(is(gDl, @"a.txt") && is(gTo, @"") && is(gElse, @"n"), @"a note that is an alias is none");

    printf("-- Safari moves its own file: the right for one folder\n");
    NSString *cloud;
    #define SAFARI() u = Begin(safari); cloud = mk(P(gRoot, [NSString stringWithFormat:@"cloud%d", gRun])); put(P(cloud, @"a.zip"), @"mine")
    #define CLOSED(what) chmod(cloud.fileSystemRepresentation, 0); what; chmod(cloud.fileSystemRepresentation, 0755)
    SAFARI(); Note(u, @"folder", gTo, nil, P(cloud, @"a.zip"), @{ @"bytes": @4 }); gPosts = 0; CLOSED(Look());
    NSDictionary *r = MSBDSaveToRecordRead(gNote);
    Check([r[@"grant"] hasSuffix:[@";" stringByAppendingString:gTo]] && same(r[@"dir"], gTo) && gPosts == 1 && [r[@"file"] isEqualToString:P(cloud, @"a.zip")], @"Safari's file where only Safari may look: the note gets the right for the chosen folder, and Safari is told");
    SAFARI(); symlink(gTo.fileSystemRepresentation, P(gElse, @"way").fileSystemRepresentation); Note(u, @"folder", P(gElse, @"way"), nil, P(cloud, @"a.zip"), @{ @"bytes": @4 }); CLOSED(Look());
    r = MSBDSaveToRecordRead(gNote);
    Check(same(gAsked, gTo) && same(r[@"dir"], gTo), @"chosen through an alias: the right and the note name the folder itself");
    SAFARI(); Note(u, @"folder", gTo, nil, P(cloud, @"a.zip"), @{ @"bytes": @4 }); gAtIssue = ^{ Swap(gTo, gElse); }; CLOSED(Look());
    r = MSBDSaveToRecordRead(gNote);
    Check(!r[@"grant"] && Said() == 1 && is(cloud, @"a.zip"), @"the folder leads elsewhere when the right is made: it is not given, the file stays, and that is said");
    SAFARI(); Note(u, @"folder", gTo, nil, P(cloud, @"a.zip"), @{ @"bytes": @4 }); [fm copyItemAtPath:gNote toPath:P(gElse, gNote.lastPathComponent) error:nil];
    gAtIssue = ^{ Swap(gNote.stringByDeletingLastPathComponent, gElse); }; CLOSED(Look()); r = MSBDSaveToRecordRead(P(gElse, gNote.lastPathComponent));
    Check(r && !r[@"grant"], @"the notes' folder leads elsewhere by then: nothing is written there");

    printf("-- the row in Settings\n");
    struct { NSString *row; id dock; uint64_t state; NSString *what; } off[] = { { @"downloads", nil, 0, @"the row says Downloads" }, { nil, nil, 0, @"the row was never touched" }, { @"desktop", @NO, 0, @"the Dock's features are off" } };
    NSString *stays = @"“a.zip” stays in Downloads | Save Downloads To is off or set to Downloads now.";
    for (size_t i = 0; i < sizeof off / sizeof off[0]; i++) {
        Mode(off[i].row, off[i].dock);
        u = Begin(reynard); put(P(gDl, @"a.zip"), @"mine"); Note(u, @"folder", gTo, nil, P(gDl, @"a.zip"), nil); Look();
        BOOL web = is(gDl, @"a.zip") && is(gTo, @"") && !gMoves && !there(gNote) && Said() == 1 && [gSaid.lastObject isEqualToString:stays];
        SAFARI(); Note(u, @"folder", gTo, nil, P(cloud, @"a.zip"), @{ @"bytes": @4 }); CLOSED(Look());
        BOOL saf = !gAsked && !there(gNote) && Said() == 1 && [gSaid.lastObject isEqualToString:stays];
        Mode(@"ask", nil); Look();
        Check(gState == 3 && web && saf && Said() == 1 && is(cloud, @"a.zip"), [off[i].what stringByAppendingString:@": nothing is moved, no right is given, that is said once, and it is not caught up later"]);
    }
    Mode(@"downloads", nil); u = Begin(reynard); put(P(gDl, @"a.zip"), @"mi"); Note(u, @"folder", gTo, nil, nil, nil); Look();
    Check(there(gNote) && !Said(), @"a download still under way keeps its note while the row says Downloads");
    u = Begin(reynard); Note(u, @"folder", gTo, nil, P(gDl, @"a.zip"), nil); Look(); Check(!there(gNote) && !Said(), @"... one whose file is gone: nothing is said");
    u = Begin(reynard); put(P(gDl, @"a.zip"), @"mine"); Note(u, @"folder", gTo, nil, P(gDl, @"a.zip"), @{ @"mark": [@"m" dataUsingEncoding:NSUTF8StringEncoding] }); Look();
    Check(is(gDl, @"a.zip") && !there(gNote) && Said() == 1 && [gSaid.lastObject isEqualToString:stays], @"a folder picked with Other..., which the app would move into itself: it stays, and that is said");
    u = Begin(reynard); put(P(gDl, @"a.zip"), @"mine"); Note(u, @"folder", gTo, nil, P(gDl, @"a.zip"), @{ @"why": @"Words of an app" }); Look();
    Check(!there(gNote) && Said() == 1 && [gSaid.lastObject isEqualToString:stays], @"... one the app says it could not move: our words, never the app's");
    u = Begin(reynard); Note(u, @"folder", gTo, nil, P(gDl, @"a.zip"), @{ @"done": P(gTo, @"a.zip") }); Look(); Check(!there(gNote) && !Said(), @"... one the app has moved already: nothing is said");
    Mode(@"ask", nil); u = Begin(reynard); put(P(gDl, @"a.zip"), @"mine"); Note(u, @"folder", gTo, nil, P(gDl, @"a.zip"), nil); gPrefs[@"saveDownloadsTo"] = @"downloads"; Look();
    Check(is(gDl, @"a.zip") && is(gTo, @"") && !there(gNote) && Said() == 1, @"the row was changed and nobody has said so yet: what it says now counts, and the file's place is said");
    Mode(@"desktop", nil); Check(gState == 2, @"the apps are told what the row says");
    Mode(@"ask", nil); u = Begin(reynard); NSString *u2 = NSUUID.UUID.UUIDString; NSMutableArray *two = [NSMutableArray array];
    put(P(gDl, @"a.zip"), @"a"); put(P(gDl, @"b.zip"), @"b"); for (NSString *k in @[u, u2]) { Note(k, @"folder", gTo, nil, P(gDl, [k isEqualToString:u] ? @"a.zip" : @"b.zip"), nil); [two addObject:gNote]; }
    gBetween = ^{ gPrefs[@"saveDownloadsTo"] = @"downloads"; dispatch_sync(dispatch_get_main_queue(), ^{ DPPublish(); }); };
    DPLook(); for (int i = 0; i < 200 && ([fm fileExistsAtPath:two[0]] || [fm fileExistsAtPath:two[1]]); i++) [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.02]];
    dispatch_sync(MSBDFinderFileQueue(), ^{}); [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
    Check([fm contentsOfDirectoryAtPath:gTo error:nil].count == 1 && [fm contentsOfDirectoryAtPath:gDl error:nil].count == 1 && Said() == 1, @"switched to Downloads while one is on its way: the next one stays, and that is said");
    Mode(@"ask", nil);

    if (argc > 2) {
        NSString *vol = @(argv[2]), *part, *folder; int n = 0; if (realpath(vol.fileSystemRepresentation, real)) vol = @(real);
        #define THERE() folder = mk(P(vol, [NSString stringWithFormat:@"f%d", ++n])); part = P(folder, MSBDSaveToPartName(u))
        printf("-- another disk\n");
        u = Begin(reynard); THERE(); put(P(gDl, @"a.zip"), @"mine"); put(part, @"half of an earlier try"); Note(u, @"folder", folder, nil, P(gDl, @"a.zip"), nil); Look();
        Check([get(P(folder, @"a.zip")) isEqualToString:@"mine"] && is(folder, @"a.zip") && is(gDl, @"") && !there(gNote), @"whole there, gone here, no half left");
        u = Begin(safari); THERE(); mk(P(gElse, @"p.pages/in")); put(P(gElse, @"p.pages/in/x"), @"x"); Note(u, @"folder", folder, nil, P(gElse, @"p.pages"), nil); Look();
        Check([get(P(folder, @"p.pages/in/x")) isEqualToString:@"x"] && is(folder, @"p.pages") && is(gElse, @""), @"a package too");
        u = Begin(reynard); THERE(); put(P(gDl, @"a.zip"), @"mine"); mk(P(gElse, @"keep")); put(P(gElse, @"keep/y"), @"y"); symlink(P(gElse, @"keep").fileSystemRepresentation, part.fileSystemRepresentation);
        Note(u, @"folder", folder, nil, P(gDl, @"a.zip"), nil); Look();
        Check(is(P(gElse, @"keep"), @"y") && [get(P(folder, @"a.zip")) isEqualToString:@"mine"] && is(folder, @"a.zip"), @"an alias at the half file's name: nothing is written or removed where it leads");
        u = Begin(reynard); THERE(); put(P(gDl, @"a.zip"), @"mine"); mk(part); symlink(gElse.fileSystemRepresentation, P(part, @"out").fileSystemRepresentation); put(P(gElse, @"y"), @"y");
        Note(u, @"folder", folder, nil, P(gDl, @"a.zip"), nil); Look();
        Check(is(gElse, @"y") && [get(P(folder, @"a.zip")) isEqualToString:@"mine"] && is(folder, @"a.zip"), @"a folder at the half file's name, with an alias in it: the same");
        u = Begin(reynard); THERE(); put(P(gDl, @"a.zip"), @"mine"); put(P(gElse, part.lastPathComponent), @"theirs"); Note(u, @"folder", folder, nil, P(gDl, @"a.zip"), nil);
        gBetween = ^{ Swap(folder, gElse); }; Look();
        Check(is(gElse, part.lastPathComponent) && [get(P(gElse, part.lastPathComponent)) isEqualToString:@"theirs"], @"the chosen folder leads elsewhere by then: nothing is written or removed there");
        u = Begin(reynard); THERE(); put(P(gDl, @"a.zip"), @"mine"); put(P(gElse, @"a.zip"), @"private"); Note(u, @"folder", folder, nil, P(gDl, @"a.zip"), nil);
        gBetween = ^{ Swap(gDl, gElse); }; Look();
        Check([get(P(gElse, @"a.zip")) isEqualToString:@"private"] && ![get(P(folder, @"a.zip")) isEqualToString:@"private"], @"the app's Downloads leads elsewhere by then: nothing is copied or removed there");
        for (int up = 0; up < 2; up++) {
            u = Begin(safari); THERE(); mk(P(gElse, @"in")); put(P(gElse, @"in/x"), @"x"); put(P(gElse, @"y"), @"y"); Note(u, @"folder", folder, nil, P(gElse, up ? @"in/.." : @"in/."), nil); Look();
            Check(is(gElse, @"in y") && is(P(gElse, @"in"), @"x") && is(folder, @"") && !there(gNote), up ? @"a note whose file is \"..\": the folder above is not taken" : @"a note whose file is \".\": the folder itself is not taken");
        }
        gMSBDTestWrittenOut = EIO; u = Begin(reynard); THERE(); put(P(gDl, @"a.zip"), @"mine"); Note(u, @"folder", folder, nil, P(gDl, @"a.zip"), nil); Look(); gMSBDTestWrittenOut = -1;
        Check(is(gDl, @"a.zip") && is(folder, @"") && Said() == 1, @"the disk says it could not write it: the file stays in Downloads, nothing half there, and that is said");
        u = Begin(reynard); THERE(); struct statfs sf; statfs(vol.fileSystemRepresentation, &sf);   // (Finder keeps 200 MB free on what is not a drive)
        NSMutableData *big = [NSMutableData dataWithLength:(size_t)(sf.f_bavail * sf.f_bsize) - (200 << 20) + (2 << 20)]; [big writeToFile:P(gDl, @"full.bin") atomically:NO];
        Note(u, @"folder", folder, nil, P(gDl, @"full.bin"), nil); Look(); struct stat st;
        Check(stat(P(gDl, @"full.bin").fileSystemRepresentation, &st) == 0 && (size_t)st.st_size == big.length && is(folder, @"") && Said() == 1, @"no room there: the file stays whole, nothing half there, and that is said");
    } else printf("SKIP  another disk (no small volume here)\n");
    printf("%d passed, %d failed\n", gPass, gFail);
    return gFail ? 1 : 0;
} }
