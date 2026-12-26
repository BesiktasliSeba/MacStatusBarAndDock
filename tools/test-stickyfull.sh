#!/bin/bash
# test-stickyfull.sh: Sticky Notes on a full disk (700): a write that failed counted as written, so nothing tried again once there was room, not even our own
# Respring, and what the desktop showed was gone after it. The real functions of statusbar/MSBDDesktopNotes.m on stand-ins, the time a hundred times as
# fast. Then made-to-fail copies. TREE=<another tree>: its rows.
cd "$(dirname "$0")" || exit 1
S=${TREE:-..}/statusbar/MSBDDesktopNotes.m; W=$(mktemp -d) || exit 1; bad=0; trap 'rm -rf "${W:?}"' EXIT
cat > "$W/t.m" <<'EOM'
#import <Foundation/Foundation.h>
#undef NSEC_PER_SEC
#define NSEC_PER_SEC 10000000ull
#define DMLog(...) (void)(__VA_ARGS__)
typedef enum { MSBDStickyOK, MSBDStickyEmpty, MSBDStickyUnread } MSBDStickyStatus;
static BOOL MSBDStickyWritable(MSBDStickyStatus s) { return s != MSBDStickyUnread; }
static MSBDStickyStatus gNotesStatus; static BOOL gNotesRead = YES; static NSMutableArray *gNotes; static NSArray *gNotesKept;
static NSData *MSBDStickyStoreBuild(NSArray *n, NSArray *k) { return [[n componentsJoinedByString:@","] dataUsingEncoding:NSUTF8StringEncoding]; }
static dispatch_queue_t DMStickyQueue(void) { static dispatch_queue_t q; if (!q) q = dispatch_queue_create("t", 0); return q; }
static BOOL gFull; static int gWrites; static NSString *gFile = @"";
static BOOL DMStickyWriteFile(NSData *d) { gWrites++; if (gFull) return NO; gFile = [[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding]; return YES; }
@interface Desk : NSObject - (void)dm_noteEnd:(NSString *)w; @end @implementation Desk - (void)dm_noteEnd:(NSString *)w {} @end static Desk *gDesktop;
#include "cut.inc"
static int bad; static void ok(const char *w, BOOL y) { printf("%s  %s\n", y ? "PASS" : "FAIL", w); if (!y) bad = 1; }
static void run(double s) { [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:s / 100]]; }
int main(void) { @autoreleasepool {
    gNotes = [@[@"a"] mutableCopy]; DMStickyChanged(1); run(3); ok("a change is written after its delay, once", gWrites == 1 && [gFile isEqual:@"a"]);
    int w = gWrites; DMStickyFlush(); run(2); ok("our Respring: nothing to write, nothing is written", gWrites == w);
    gFull = YES; [gNotes addObject:@"b"]; DMStickyChanged(1); run(5); ok("a full disk: the write fails, the file keeps what it had", gWrites == w + 1 && [gFile isEqual:@"a"]);
    run(50); ok("... it is tried again every 20 s, no oftener", gWrites >= w + 2 && gWrites <= w + 4);
    gFull = NO; run(30); ok("... with room again the notes are in the file", [gFile isEqual:@"a,b"]); w = gWrites; run(60); ok("... and then it is quiet", gWrites == w);
    gFull = YES; [gNotes addObject:@"c"]; DMStickyChanged(0); run(4); gFull = NO; DMStickyFlush(); ok("a full disk, room made, our Respring before the next try: the notes are written", [gFile isEqual:@"a,b,c"]); run(30);
    gFull = YES; [gNotes addObject:@"d"]; DMStickyChanged(0); run(10); [gNotes addObject:@"e"]; w = gWrites; DMStickyChanged(0); run(15); ok("another change meanwhile: its own write, the older one's try has ended", gWrites == w + 1);
    gFull = NO; run(30); ok("... and everything is in the file", [gFile isEqual:@"a,b,c,d,e"]); w = gWrites; run(60); ok("... quiet again", gWrites == w);
    return bad; } }
EOM
go() {   # go <folder> <source>
  mkdir -p "$1"; { grep '^static BOOL gNotesUnsaved;' "$2"; grep '^static NSUInteger gNotesGen, gNotesWrittenGen;' "$2"
    for h in 'static void DMStickyWriteNow(' 'static void DMStickyChanged(' 'static void DMStickyFlush('; do awk -v h="__attribute__((noinline)) $h" 'index($0, h) == 1 {f=1} f {print} f && /^}/ {exit}' "$2"; done; } > "$1/cut.inc"
  clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-value -Wno-unused-variable -framework Foundation -I"$1" -o "$1/t" "$W/t.m" || return 9; "$1/t"; }
go "$W/real" "$S" || bad=1; n=0; [ -n "$TREE" ] && exit $bad
broke() { n=$((n+1)); local d="$W/b$n"; mkdir -p "$d"; A="$2" B="$3" perl -0pe 's/\Q$ENV{A}\E/$ENV{B}/' "$S" > "$d/s.m"; cmp -s "$S" "$d/s.m" && { echo "FAIL  broken copy ($1): its line is not there"; bad=1; return; }
  go "$d" "$d/s.m" > "$d/log" 2>&1; local r=$?; if [ $r = 1 ] && grep -q '^FAIL' "$d/log"; then echo "PASS  caught: $1"; else echo "FAIL  not caught ($r): $1"; bad=1; fi; }
if [ $bad = 0 ]; then
broke "a failed write counts as written" 'gNotesUnsaved = !ok;' 'gNotesUnsaved = NO;'
broke "our Respring asks for new changes only" ' || gNotesUnsaved)' ')'
broke "nothing tries again" 'if (gNotesUnsaved && gen == gNotesGen) DMStickyWriteNow(nil);' ''
broke "every failed write tries for good, also the older ones" 'gNotesUnsaved && gen == gNotesGen' 'gNotesUnsaved'
fi
exit $bad
