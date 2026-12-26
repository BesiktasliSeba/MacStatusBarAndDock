#!/bin/bash
# test-dlstem.sh: a download or a copy into Downloads whose name is not plain Latin (1.9.5.3). Its name without the ending was cut at a count of bytes, where
# NSString counts otherwise: a Chinese, Russian or accented name, or one with an emoji, ended SpringBoard. The real MSBDDLStemOf (common/DownloadProgressRule.h) and
# the three places that remember a finished name (dock/DownloadProgress.h: Finder's copy, a browser's download, the folder's watch). Then made-to-fail copies.
cd "$(dirname "$0")" || exit 1
R=$(cd "${TREE:-..}" && pwd); W=$(mktemp -d) || exit 1; bad=0; trap 'rm -rf "${W:?}"' EXIT
cat > "$W/t.m" <<'EOM'
#import <Foundation/Foundation.h>
#include "DownloadProgressRule.h"
#ifdef OLD
static NSString *MSBDDLStemOf(NSString *n) { return nil; }
#endif
static double gNow = 100; static double CACurrentMediaTime(void) { return gNow; }
static NSMutableDictionary<NSString *, NSNumber *> *gDLRecentCompletedStems;
@interface DMDownloadVnodeFile : NSObject @property (copy) NSString *displayName; @end
@implementation DMDownloadVnodeFile @end
static void finder(NSString *name) {
#include "finder.inc"
}
static BOOL browser(NSString *name) { double nowMono = gNow; BOOL was;
    if (!gDLRecentCompletedStems) gDLRecentCompletedStems = [NSMutableDictionary dictionary];
#include "browser.inc"
    was = alreadyBounced; return was; }
static BOOL folder(NSString *shown) { DMDownloadVnodeFile *vf = [DMDownloadVnodeFile new]; vf.displayName = shown; double now = gNow; BOOL bounced = NO, *bounceOut = &bounced;
#include "folder.inc"
    return bounced; }
static int bad; static void ok(NSString *w, BOOL y) { printf("%s  %s\n", y ? "PASS" : "FAIL", w.UTF8String); if (!y) bad = 1; }
static BOOL runs(dispatch_block_t b) { @try { b(); return YES; } @catch (NSException *e) { return NO; } }
int main(void) { @autoreleasepool {
    NSString *longName = [[@"a" stringByPaddingToLength:101 withString:@"写" startingAtIndex:0] stringByAppendingString:@".jpg"];   // (cut at 255 bytes, as the rule does, a letter is halved)
    NSDictionary *want = @{ @"写真集.jpg": @"写真集", @"Отчёт за год.pdf": @"отчёт за год", @"Übersicht": @"übersicht", @"🎉🎉👩‍👩‍👧.png": @"🎉🎉👩‍👩‍👧", longName: [longName stringByDeletingPathExtension] };
    for (NSString *n in want) {
        NSString *w = n.length > 60 ? @"a name of 305 bytes" : n; __block NSString *stem; __block BOOL again = YES, seen = NO;
        ok([w stringByAppendingString:@": its name without the ending"], runs(^{ stem = MSBDDLStemOf(n); }) && [stem isEqualToString:want[n]]);
        gDLRecentCompletedStems = nil; ok(@"  ... Finder's copy of it ends, and the folder's watch does not bounce once more", runs(^{ finder(n); again = folder(n); }) && !again && gDLRecentCompletedStems.count == 1);
        gDLRecentCompletedStems = nil; ok(@"  ... a browser's download of it ends", runs(^{ browser(n); seen = n.length > 60 || !folder(n); }) && seen && gDLRecentCompletedStems.count == 1);
        gDLRecentCompletedStems = nil; ok(@"  ... the folder's watch alone: it bounces once", runs(^{ again = folder(n); seen = folder(n); }) && again && !seen);
    }
    gDLRecentCompletedStems = nil; ok(@"no name, an empty one, no words at all: nothing is remembered, nothing ends", runs(^{ finder(nil); finder(@""); browser(@""); folder(nil); folder(@""); }) && !gDLRecentCompletedStems.count && !MSBDDLStemOf((id)@7));
    __block BOOL same = YES; BOOL whole = runs(^{ for (NSString *n in @[@"Archive (1).zip", @"Archive (1).tar.gz", @".profile", @"a", @".", @"..", @"x.", @"README", @"写真集.jpg", @"Ü.b.c"]) { const char *c = n.UTF8String; NSString *bytes = [[NSString alloc] initWithBytes:c length:MSBDDLStemLength(c) encoding:NSUTF8StringEncoding]; if (![bytes.lowercaseString isEqualToString:MSBDDLStemOf(n)]) { same = NO; printf("      %s\n", c); } } });
    ok(@"it cuts where the rule in bytes cuts", whole && same);
    return bad; } }
EOM
go() { mkdir "$1"; local P="$2/dock/DownloadProgress.h" o=""; cp "$2/common/DownloadProgressRule.h" "$1/"; grep -q 'NSString \*MSBDDLStemOf(' "$1/DownloadProgressRule.h" || o=-DOLD
  awk '/^            (NSString \*stem = MSBDDLStemOf\(name\);|if \(name\.length\) \{)/ {f=1} f {print} f && /^            }$/ {exit}' "$P" > "$1/finder.inc"
  awk '/^                    char normBuf\[256\];/ {f=1} f {print} f && /gDLRecentCompletedStems\[stem\] = @\(nowMono\);/ {exit}' "$P" > "$1/browser.inc"
  awk '/^        if \(v == MSBDDLVnodeCompletedBounce\) \{/ {f=1; next} f && /vf\.chosenSource/ {exit} f {print}' "$P" > "$1/folder.inc"
  for i in finder browser folder; do [ -s "$1/$i.inc" ] || { echo "FAIL  the lines of $i are not where they were"; return 9; }; done
  clang -fobjc-arc -Wall -Wno-unused-function $o -framework Foundation -I"$1" -o "$1/t" "$W/t.m" || return 9; "$1/t"; }
go "$W/real" "$R" || bad=1; n=0
if git -C "$R" grep -nE 'substring(To|From)Index:sl\b' -- '*.h' '*.m' '*.x' ':!tools' | grep -q .; then echo "FAIL  a count of bytes is still used as a place in a string"; bad=1; else echo "PASS  no count of bytes is used as a place in a string there any more"; fi
mtf() { n=$((n + 1)); local d="$W/tree$n"; mkdir -p "$d/common" "$d/dock"; cp "$R/common/DownloadProgressRule.h" "$d/common/"; cp "$R/dock/DownloadProgress.h" "$d/dock/"
  perl -0pi -e "$3" "$d/$2"; cmp -s "$R/$2" "$d/$2" && { echo "FAIL  '$1' changed nothing"; bad=1; return; }
  go "$W/m$n" "$d" > "$W/m$n.out" 2>&1; local r=$?; [ $r = 1 ] && echo "PASS  made to fail: $1 ($(grep -m1 '^FAIL' "$W/m$n.out" | cut -c7-80))" || { echo "FAIL  not noticed: $1 (rc $r)"; head -4 "$W/m$n.out"; bad=1; }; }
if [ -z "$TREE" ] && [ $bad = 0 ]; then
mtf "cut at a count of bytes (up to 1.9.5.2)" common/DownloadProgressRule.h 's/\[name substringToIndex:dot\]/[name substringToIndex:MSBDDLStemLength(name.UTF8String)]/'
mtf "an empty name counts as one" common/DownloadProgressRule.h 's/ \|\| !name\.length\) return nil;/) return nil;/'
mtf "Finder's copy without a name is remembered" dock/DownloadProgress.h 's/            if \(stem\) \{\n/            {\n/'
mtf "a long name cut in the middle of a letter is lost" dock/DownloadProgress.h 's/ : nil\) \?: name;   \/\/ \(a very long one/ : nil);   \/\/ (a very long one/'
fi
[ $bad = 0 ] && echo "PASS  test-dlstem" || echo "FAIL  test-dlstem"; exit $bad
