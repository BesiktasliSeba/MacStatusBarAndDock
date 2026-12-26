#!/bin/bash
# test-driveletgo.sh: our own windows let go of a drive before it is ejected, and what Quick Look shows from a drive that was pulled out goes (700). The real
# functions of statusbar/MSBDNativeWindowFinder.m on stand-ins, then made-to-fail copies. TREE=<another tree>: its rows.
cd "$(dirname "$0")" || exit 1
S=${TREE:-..}/statusbar/MSBDNativeWindowFinder.m; W=$(mktemp -d) || exit 1; bad=0; trap 'rm -rf "${W:?}"' EXIT
cat > "$W/t.m" <<'EOM'
#import <Foundation/Foundation.h>
static NSString *const kFinderLiveFiles = @"/var/mobile/Library/LiveFiles"; static NSMutableArray *gDid, *gWins, *gRoots;
static NSString *DMFinderNorm(NSString *p) { return [p hasPrefix:@"/private/var"] ? [p substringFromIndex:8] : p; }
static BOOL DMFinderInside(NSString *p, NSString *root) { return [p isEqualToString:root] || [p hasPrefix:[root stringByAppendingString:@"/"]]; }
static NSString *DMFinderDriveRoot(NSString *p) { for (NSString *r in gRoots) if (DMFinderInside(p, r)) return r; return nil; }
@interface DMNativeWindow : NSObject @property (copy) NSString *file, *path, *n; @end @implementation DMNativeWindow - (void)close { [gDid addObject:[@"close " stringByAppendingString:self.n]]; [gWins removeObject:self]; } @end
@interface DMQuickLookWindow : DMNativeWindow @end @implementation DMQuickLookWindow @end
@interface DMFinderWindow : DMNativeWindow @end @implementation DMFinderWindow @end
@interface DMTextWindow : DMNativeWindow - (void)dm_save; @end @implementation DMTextWindow - (void)dm_save { [gDid addObject:[@"save " stringByAppendingString:self.n]]; } @end
static NSArray *DMNativeWindowsEverywhere(void) { return [gWins copy]; } static void DMFinderSizeCancel(DMNativeWindow *w, NSString *p) { [gDid addObject:[@"sizes " stringByAppendingString:w.n]]; }
#include "cut.inc"
static int bad; static void ok(const char *w, BOOL y) { printf("%s  %s\n", y ? "PASS" : "FAIL", w); if (!y) { bad = 1; printf("      %s\n", [gDid componentsJoinedByString:@", "].UTF8String); } }
static void add(Class c, NSString *n, NSString *at) { DMNativeWindow *w = [c new]; w.n = n; if (c == [DMFinderWindow class]) w.path = at; else w.file = at; [gWins addObject:w]; }
static void fill(void) { gDid = [NSMutableArray array]; gWins = [NSMutableArray array]; NSString *a = @"/var/mobile/Library/LiveFiles/p/A", *b = @"/var/mobile/Library/LiveFiles/p/AB";
    add([DMQuickLookWindow class], @"film", [@"/private" stringByAppendingPathComponent:[a stringByAppendingPathComponent:@"x/f.mp4"]]); add([DMQuickLookWindow class], @"other film", [b stringByAppendingPathComponent:@"f.mp4"]);
    add([DMQuickLookWindow class], @"own pdf", @"/var/mobile/Documents/a.pdf"); add([DMQuickLookWindow class], @"nothing", nil); add([DMTextWindow class], @"text", [a stringByAppendingPathComponent:@"t.txt"]); add([DMTextWindow class], @"own text", @"/var/mobile/Documents/t.txt");
    add([DMFinderWindow class], @"finder", a); add([DMFinderWindow class], @"own finder", @"/var/mobile/Documents"); add([DMNativeWindow class], @"monitor", nil); }
int main(void) { @autoreleasepool { NSString *a = @"/var/mobile/Library/LiveFiles/p/A"; NSSet *(^did)(void) = ^{ return [NSSet setWithArray:gDid]; };
    fill(); DMDriveLetGo(a); ok("an eject: Quick Look of it goes, a text window saves, Finder stops counting there", [did() isEqual:[NSSet setWithArray:@[@"close film", @"save text", @"sizes finder"]]]);
    fill(); gRoots = [@[a, @"/var/mobile/Library/LiveFiles/p/AB"] mutableCopy]; DMDriveGoneWindows(); ok("both drives are there: nothing happens", !gDid.count);
    [gRoots removeObject:a]; DMDriveGoneWindows(); ok("one is pulled out: only what Quick Look shows from it goes, and what was typed stays", [gDid isEqual:@[@"close film"]]);
    return bad; } }
EOM
go() { mkdir -p "$1"; for h in 'static void DMDriveLetGo(NSString *root) {' 'static void DMDriveGoneWindows(void) {'; do awk -v h="$h" 'index($0, h) == 1 {f=1} f {print} f && /^}/ {exit}' "$2"; done > "$1/cut.inc"
  clang -fobjc-arc -Wall -Wno-unused-function -framework Foundation -I"$1" -o "$1/t" "$W/t.m" || return 9; "$1/t"; }
site() { awk '/^static void DMDriveEject\(NSString \*root, NSString \*name\) \{/{f=1} f&&/DMDriveLetGo\(root\);/{a=1} f&&a&&/dispatch_sync\(DMTextQueue\(\), /{b=1} f&&b&&/DMDriveEjectAsk\(root\)/{c=1} f&&/^}/{exit} END{exit !c}' "$1" \
  && awk '/^static void DMFinderDrivesCheck\(NSString \*why\) \{/{f=1} f&&/if \(first\) return;/{a=1} f&&a&&/DMDriveGoneWindows\(\);/{b=1} f&&/^}/{exit} END{exit !b}' "$1"; }
go "$W/real" "$S" || bad=1; if site "$S"; then echo "PASS  asked before the helper, a save on its way waited for; looked at whenever a drive went"; else echo "FAIL  the two places that ask"; bad=1; fi
[ -n "$TREE" ] && exit $bad; n=0
broke() { n=$((n+1)); local d="$W/b$n"; mkdir -p "$d"; A="$2" B="$3" perl -0pe 's/\Q$ENV{A}\E/$ENV{B}/' "$S" > "$d/s.m"; cmp -s "$S" "$d/s.m" && { echo "FAIL  broken copy ($1): its line is not there"; bad=1; return; }
  go "$d" "$d/s.m" > "$d/log" 2>&1; local r=$?; if [ $r = 1 ] && grep -q '^FAIL' "$d/log"; then echo "PASS  caught: $1"; else echo "FAIL  not caught ($r): $1"; bad=1; fi; }
if [ $bad = 0 ]; then
broke "every Quick Look goes at an eject" 'if (DMFinderInside(DMFinderNorm(((DMQuickLookWindow *)w).file), root)) [w close];' '[w close];'
broke "the text is not saved first" 'root)) [(DMTextWindow *)w dm_save];' 'root)) ;'
broke "the counting goes on" 'DMFinderSizeCancel(w, nil);' ';'
broke "every drive's Quick Look goes when one is pulled out" ' && !DMFinderDriveRoot(f)) [w close];' ') [w close];'
fi
exit $bad
