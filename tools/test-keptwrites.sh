#!/bin/bash
# test-keptwrites.sh: what is kept in files of ours (the desktops, the windows' places, Stage Manager's layouts) when the storage is full (645, 647, 651), the
# real common/StateWriter.h with a shorter wait and a folder that takes no file; the places that use it; the web engine's mark and its list (656) by their
# lines. Then made-to-fail copies. TREE=<another tree>: its rows.
cd "$(dirname "$0")" || exit 1
R=${TREE:-..}; W=$(mktemp -d) || exit 1; bad=0; trap 'chmod -R u+w "${W:?}"; rm -rf "${W:?}"' EXIT
cat > "$W/t.m" <<'EOM'
#import <Foundation/Foundation.h>
#define MSBD_STATE_RETRY 0.1
#include "StateWriter.h"
static int bad; static void ok(const char *w, BOOL y) { printf("%s  %s\n", y ? "PASS" : "FAIL", w); if (!y) bad = 1; }
static void run(double s) { [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:s]]; }
static NSDictionary *gLast; static dispatch_queue_t q; static NSString *path;
static void save(NSDictionary *st) { gLast = st; MSBDStateWrite(q, st, path, ^BOOL{ return gLast == st; }); }
static id there(void) { return [NSDictionary dictionaryWithContentsOfFile:path][@"n"]; }
int main(int argc, char **argv) { @autoreleasepool { q = dispatch_queue_create("t", 0); NSString *d = @(argv[1]); path = [d stringByAppendingPathComponent:@"state.plist"]; NSFileManager *fm = [NSFileManager defaultManager]; void (^room)(BOOL) = ^(BOOL y) { [fm setAttributes:@{ NSFilePosixPermissions: y ? @0755 : @0555 } ofItemAtPath:d error:nil]; };
    save(@{ @"n": @1 }); run(0.05); ok("a state is written", [there() isEqual:@1]); room(NO); save(@{ @"n": @2 }); run(0.35); ok("no room: the file keeps what it had", [there() isEqual:@1]); room(YES); run(0.2); ok("... room again, nothing changed since: it is in the file", [there() isEqual:@2]);
    room(NO); save(@{ @"n": @3 }); run(0.05); save(@{ @"n": @4 }); run(0.05); room(YES); run(0.3); ok("two in a row that failed: the last one is written", [there() isEqual:@4]);
    room(NO); save(@{ @"n": @5 }); run(0.03); room(YES); save(@{ @"n": @6 }); run(0.3); ok("one failed, the next one was written: the older never goes over it", [there() isEqual:@6]); [@{ @"n": @9 } writeToFile:path atomically:YES]; run(0.4); ok("... and then nothing goes on", [there() isEqual:@9]);
    return bad; } }
EOM
go() { mkdir -p "$1/d"; chmod u+w "$1/d"; clang -fobjc-arc -Wall -framework Foundation -I"$2/common" -o "$1/t" "$W/t.m" || return 9; "$1/t" "$1/d"; }
fn() { awk -v h="$2" 'index($0, h) == 1 && !/;$/ {f=1} f {print} f && /^}/ {exit}' "$1"; }
c() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; bad=1; fi; }
[ -f "$R/common/StateWriter.h" ] && { go "$W/real" "$R" || bad=1; } || { echo "FAIL  that tree writes once and never again"; bad=1; }
c "the desktops, the windows' places (twice) and Stage Manager's layouts go through it" "fn $R/statusbar/MSBDMacSwitcher.m 'static void DMMSWSave(void) {' | grep -q 'MSBDStateWrite(DMMSWSaveQueue(), st, DMMSWStatePath(), ^BOOL{ return last == st; });' && [ \$(grep -c 'MSBDStateWrite(DMWindowStateWriter(), state, .*return gLastWindowState == state; });' $R/statusbar/MSBDWindowState.x) = 2 ] && fn $R/statusbar/MSBDStageModel.x 'MSBD_STAGE_MODULE_SHARED void DMSMStateWrite(void) {' | grep -q 'return mine == writes;'"
c "Stage Manager's file that can't be read just now is not written over with one part of it" "fn $R/statusbar/MSBDStageModel.x 'MSBD_STAGE_MODULE_SHARED void DMAppSizeWriteSMPreZoom(void) {' | grep -q 'if (!st && access(path.fileSystemRepresentation, F_OK) == 0) return;'"
c "the web engine: its files are on the disk before they take their names, no mark means no engine, a web app that can't be put in place leaves the list" "fn $R/webapps/helper/main.m 'static BOOL PutOurFiles(NSString *engineDir) {' | grep -q 'if (!Flushed(tmp) || rename(' && awk '/if \\(!PutOurFiles\\(StagingDir\\(\\)\\)\\)/{a=1} a&&/if \\(!WriteFileAtomic\\(\\[StagingDir\\(\\) stringByAppendingPathComponent:@.\\.complete/{print \"ok\"; exit}' $R/webapps/helper/main.m | grep -q ok && awk '/physical.fileSystemRepresentation\\) != 0\\) \\{/{a=1} a&&/if \\(!RecordWrite\\(rec, NULL\\)\\)/{print \"ok\"; exit}' $R/webapps/helper/main.m | grep -q ok"
[ -n "$TREE" ] && exit $bad; n=0
broke() { n=$((n+1)); local d="$W/b$n"; mkdir -p "$d/tree/common"; A="$2" B="$3" perl -0pe 's/\Q$ENV{A}\E/$ENV{B}/' "$R/common/StateWriter.h" > "$d/tree/common/StateWriter.h"; cmp -s "$R/common/StateWriter.h" "$d/tree/common/StateWriter.h" && { echo "FAIL  broken copy ($1): its line is not there"; bad=1; return; }
  go "$d" "$d/tree" > "$d/log" 2>&1; local r=$?; if [ $r = 1 ] && grep -q '^FAIL' "$d/log"; then echo "PASS  caught: $1"; else echo "FAIL  not caught ($r): $1"; bad=1; fi; }
if [ $bad = 0 ]; then
broke "tried once" 'if (stillLast()) MSBDStateWrite(writer, state, path, stillLast);' ''
broke "an older one goes over the newer" 'if (stillLast()) MSBDStateWrite' 'MSBDStateWrite'
fi
exit $bad
