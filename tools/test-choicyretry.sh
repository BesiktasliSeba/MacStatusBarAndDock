#!/bin/bash
# Mac test of sshtoggled's watch on Choicy's settings file (macsettings/sshtoggled/main.m WatchChoicyFile, battery drain F7): with no such file it
# looks again only twice (5 s, 60 s: ChoicyRetry.h, test-choicyretry.c); the preferences folder's own watch arms the file's watch when the file
# comes; a watch already armed is not armed twice.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
fails=0
clang -O2 -Wall -o "$W/tcr" test-choicyretry.c && "$W/tcr" || fails=1
M=../macsettings/sshtoggled/main.m
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
WC="awk '/^static void WatchChoicyFile\\(void\\) \\{/,/^}/' $M"
check "no file: the next look is MSBDChoicyRetryDelay's (no fixed 5 s retry any more)" \
  "$WC | grep -q 'double wait = MSBDChoicyRetryDelay(++gChoicyRetries);' && ! grep -q '5 \\* NSEC_PER_SEC), dispatch_get_main_queue(), ^{ WatchChoicyFile(); }' $M"
check "  ... no retry scheduled when the delay is 0" \
  "$WC | grep -q 'if (wait > 0) dispatch_after('"
check "  ... the count starts again once the file is watched" \
  "$WC | grep -q 'if (gChoicyFileSrc) { gChoicyRetries = 0; return; }'"
check "  ... a watch already armed (not cancelled) is not armed again" \
  "$WC | awk 'NR==2' | grep -q 'if (gChoicyFileSrc && !dispatch_source_testcancel(gChoicyFileSrc)) return;'"
check "the preferences folder's watch arms the file's watch on every folder event" \
  "grep -q 'WatchFolder(&prefsDir, PREFSDIR, @\"the preferences folder\", again, ^{ WatchChoicyFile(); });' $M"
check "WatchPath runs the event block before its own work" \
  "awk '/^static dispatch_source_t WatchPath\\(/,/^}/' $M | awk '/if \\(onEvent\\) onEvent\\(\\);/{a=NR} /EvaluateMacStatusBarConfig\\(name\\);/{b=NR} END{exit !(a && b > a)}'"
# The two folders' own watch, cut out and run: the folder is there, its watch could not be made (replaced between the look and the open).
cat > "$W/wf.m" <<'EOM'
#import <Foundation/Foundation.h>
#include <sys/stat.h>
static BOOL gRefused; static int gMade;
static dispatch_source_t WatchPath(const char *path, unsigned long mask, NSString *name, void (^rearm)(void), void (^onEvent)(void)) {
    if (gRefused) return nil;
    gMade++; dispatch_source_t s = dispatch_source_create(DISPATCH_SOURCE_TYPE_DATA_ADD, 0, 0, dispatch_get_main_queue()); dispatch_resume(s); return s;
}
#include "wf.inc"
static int bad;
static void row(const char *what, BOOL got, BOOL want) { printf("%s  %s\n", got == want ? "PASS" : "FAIL", what); if (got != want) bad = 1; }
int main(int argc, char **argv) { @autoreleasepool {
    static FolderWatch w; void (^none)(void) = ^{};
    row("a folder that is not there is looked for again", WatchFolder(&w, "/no/such/folder", @"t", none, nil), NO);
    gRefused = YES; row("a folder whose watch could not be made is looked for again", WatchFolder(&w, argv[1], @"t", none, nil), NO);
    gRefused = NO;  row("the next look watches it", WatchFolder(&w, argv[1], @"t", none, nil) && gMade == 1, YES);
    row("a folder already watched is not watched twice", WatchFolder(&w, argv[1], @"t", none, nil) && gMade == 1, YES);
} return bad; }
EOM
folders() {   # $1 the source
  awk '/^#define CONFIGFOLDERMASK/{print} /^typedef struct \{ dispatch_source_t __strong src;/{print} /^static BOOL WatchFolder\(/{on=1} on{print} on&&/^}/{exit}' "$1" > "$W/wf.inc"
  clang -fobjc-arc -framework Foundation -I"$W" -o "$W/wf" "$W/wf.m" && "$W/wf" "$W"
}
folders $M || fails=1
sed 's/^    return w->src != nil;.*/    return YES;/' $M > "$W/old.m"
if cmp -s $M "$W/old.m" || folders "$W/old.m" > "$W/old.log"; then echo "FAIL  not caught: a watch that could not be made counts as made"; fails=1; else echo "PASS  caught: a watch that could not be made counts as made ($(grep -c '^FAIL' "$W/old.log") row)"; fi
[ $fails = 0 ] && echo "test-choicyretry: all checks pass" || { echo "test-choicyretry: checks FAILED"; exit 1; }
