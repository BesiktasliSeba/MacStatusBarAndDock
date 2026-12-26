#!/bin/bash
# test-safarirestart.sh: Save Downloads To, Safari closed between the end of a download into iCloud Drive and its move (700). At its next start the move ran before
# Safari's own list was read, without the access that hangs on the list's URL, and the file stayed in Downloads, said as a failure. The real functions of
# appbridge/DownloadPlaceBridge.m on stand-ins, the time twenty times as fast, then made-to-fail copies. TREE=<another tree>: its rows.
cd "$(dirname "$0")" || exit 1
S=${TREE:-..}/appbridge/DownloadPlaceBridge.m; W=$(mktemp -d) || exit 1; bad=0; trap 'rm -rf "${W:?}"' EXIT
cat > "$W/t.m" <<'EOM'
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <notify.h>
#include "DownloadPlaceMove.h"
#undef NSEC_PER_SEC
#define NSEC_PER_SEC 50000000ull
#define MABDPNote(...) do { } while (0)
static int gToken; static void (^gGrant)(int); static int gTold;
#define notify_register_dispatch(n, t, q, b) ({ if (!strcmp(n, kMSBDSaveToGrant)) gGrant = [b copy]; *(t) = ++gToken; NOTIFY_STATUS_OK; })
#define notify_post(n) (gTold++, SpringBoard(), 0)
static void SpringBoard(void);
static int gMABDPKind = MSBDSaveToSafari; static NSString *gHome; static NSString *MABDPHome(void) { return gHome; } static double MABDPNow(void) { return [NSDate date].timeIntervalSince1970; }
static BOOL gShape = YES; static BOOL MABDPShape(Class c, SEL s, const char *e) { return gShape; }
static id MABDPObject(id o, NSString *sel) { SEL s = NSSelectorFromString(sel); return [o respondsToSelector:s] ? ((id (*)(id, SEL))objc_msgSend)(o, s) : nil; }
@interface _SFDownload : NSObject @property (strong) NSString *ident; @property (strong) NSURL *completedFileURL; @end
@implementation _SFDownload - (void)_continueAfterDownloadConfirmation:(BOOL)y destinationCompletionHandler:(id)h {} @end
@interface Man : NSObject @property (strong) NSArray *downloads; @end @implementation Man @end static Man *gMan; static id MABDPSafariManager(void) { return gMan; } static NSString *MABDPSafariID(_SFDownload *d) { return d.ident; }
static NSMutableDictionary<NSString *, NSURL *> *gMABDPFiles; static NSMutableArray *gMoves;
static void MABDPMoveOwn(NSString *ident) {   // (as the real one: without Safari's own URL it has no access, and says so for good)
    NSDictionary *r = MSBDSaveToRecordRead(MSBDSaveToRecordPath(gHome, ident)); if (!r || r[@"done"] || r[@"why"]) return;
    [gMoves addObject:gMABDPFiles[ident] ? @"moved" : @"no access"]; MSBDSaveToRecordAdd(gHome, ident, gMABDPFiles[ident] ? @{ @"done": @"/x" } : @{ @"why": @"no" }); }
static void (*gMABDPGoOn)(id, SEL, BOOL, id); static void MABDPSafariGoOn(id self, SEL _cmd, BOOL go, id c) {} static void MABDPModeRead(int t) {} static void MABDPGeckoBaseline(void) {} static void MABDPGeckoLook(void) {} static off_t gMABDPListSize;
static BOOL MABDPOn(void) { return YES; }   // (the row is on in every start played here)
#include "cut.inc"
static void SpringBoard(void) {   // (it may not look into iCloud Drive: it puts the folder's extension into the record and says so)
    for (NSString *p in MSBDSaveToRecordPaths(gHome)) { NSDictionary *r = MSBDSaveToRecordRead(p); if (r[@"file"] && !r[@"mark"] && !r[@"done"] && !r[@"why"]) MSBDSaveToRecordAdd(gHome, r[@"id"], @{ @"grant": @"g", @"dir": @"/d" }); }
    if (gGrant) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ gGrant(0); }); }
static int bad; static void ok(const char *w, BOOL y) { printf("%s  %s\n", y ? "PASS" : "FAIL", w); if (!y) { bad = 1; printf("      %s\n", [gMoves componentsJoinedByString:@", "].UTF8String); } }
static void run(double s) { [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:s / 20]]; }
int main(int argc, char **argv) { @autoreleasepool {   // (one start each run: the functions keep what was done)
    gHome = @(argv[1]); gMoves = [NSMutableArray array]; int what = atoi(argv[2]); NSString *file = [gHome.stringByDeletingLastPathComponent stringByAppendingPathComponent:@"file.zip"]; [@"x" writeToFile:file atomically:NO encoding:NSUTF8StringEncoding error:nil];
    NSString *a = [NSUUID UUID].UUIDString; NSMutableDictionary *r = [MSBDSaveToRecord(a, kMSBDSaveToInDesktop, nil, nil, MABDPNow()) mutableCopy]; if (what != 3) r[@"file"] = file; if (what == 2) r[@"mark"] = [@"m" dataUsingEncoding:4]; MSBDSaveToRecordWrite(gHome, r);
    _SFDownload *d = [_SFDownload new]; d.ident = a; d.completedFileURL = [NSURL fileURLWithPath:file]; gMan = [Man new]; gMan.downloads = @[d];
    if (what == 4) { gShape = NO; } if (what == 5) gMABDPKind = MSBDSaveToGecko;
    MABDPStart();
    if (what == 1) SpringBoard();   // (it looks at the records by itself too)
    if (what == 5) { ok("our web apps and Reynard: told at the start, as before", gTold == 1); return bad; }
    if (what == 4) { run(3); ok("a Safari of another shape: what is there is told at once", gTold == 1); return bad; }
    run(3); ok("Safari starts with a finished download still to move: nothing is tried before its own list was read", !gMoves.count);
    run(4); ok(what == 1 ? "... then it is moved, with Safari's access to iCloud Drive" : what == 2 ? "... a folder chosen with Other...: the same" : "... one whose end was never noted: the same", [gMoves isEqual:@[@"moved"]]);
    return bad; } }
EOM
fn() { awk -v h="$2" 'index($0, h) == 1 && !/;$/ {f=1} f {print} f && (/^}/ || /^static .*\{ .*\}$/) {exit}' "$1"; }
go() { mkdir -p "$1"; { grep '^static BOOL gMABDPLooked;' "$2"; for h in 'static void MABDPGranted(void)' 'static void MABDPTell(' 'static void MABDPReady(' 'static void MABDPSweep(void)' 'static void MABDPSafariLook(' 'static void MABDPSafariInstall(void)' 'static void MABDPStart(void)'; do fn "$2" "$h"; done; } > "$1/cut.inc"
  clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-value -Wno-unused-variable -Wno-undeclared-selector -framework Foundation -I"$1" -I"${TREE:-..}/common" -o "$1/t" "$W/t.m" || return 9; local r=0 k; for k in 1 2 3 4 5; do mkdir -p "$1/h$k/home"; "$1/t" "$1/h$k/home" $k || r=1; done; return $r; }
go "$W/real" "$S" || bad=1; n=0; [ -n "$TREE" ] && exit $bad
broke() { n=$((n+1)); local d="$W/b$n"; mkdir -p "$d"; A="$2" B="$3" perl -0pe 's/\Q$ENV{A}\E/$ENV{B}/' "$S" > "$d/s.m"; cmp -s "$S" "$d/s.m" && { echo "FAIL  broken copy ($1): its line is not there"; bad=1; return; }
  go "$d" "$d/s.m" > "$d/log" 2>&1; local r=$?; if [ $r = 1 ] && grep -q '^FAIL' "$d/log"; then echo "PASS  caught: $1"; else echo "FAIL  not caught ($r): $1"; bad=1; fi; }
if [ $bad = 0 ]; then
broke "told at the start again" 'if (gMABDPKind != MSBDSaveToSafari) MABDPSweep();' 'MABDPSweep();'
broke "never told in Safari" $'gMABDPLooked = YES;\n        MABDPSweep();' 'gMABDPLooked = YES;'
broke "a grant is used before the list was read" 'if (gMABDPKind == MSBDSaveToSafari && !gMABDPLooked) return;' ''
broke "another shape: never told" 'gMABDPLooked = YES; MABDPSweep(); return; }' 'return; }'
fi
exit $bad
