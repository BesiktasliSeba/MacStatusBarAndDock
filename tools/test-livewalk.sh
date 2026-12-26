#!/bin/bash
# FEATURE: core
# test-livewalk.sh -- a selection, or a record of names, is walked over a copy where the walk takes things out of it (1.9.5.3). An ordered set's array is the
# set itself: with 17 or more selected and one of them gone, Finder's list and the desktop's walked over the new end and ended the Home Screen. The four
# places' own lines, cut out of the source, with 17 to 400 entries; then the same lines without the copy, which must fail; then the scan of the whole tree.
# LW_TREE=<tree>: that tree's lines (an older one must fail).
cd "$(dirname "$0")" || exit 1
R=${LW_TREE:-..}; W=$(mktemp -d); trap 'rm -rf "${W:?}"' EXIT; fails=0
fn() { awk -v h="$2" 'index($0, h) == 1 && !/;$/ {f=1} f {print} f && /^}/ {exit}' "$1"; }
cut4() {   # $1 the tree, $2 where to: the four walks as they stand there
  mkdir -p "$2"
  grep -E '^    for \(NSString \*x in \[+_sel array\]( copy\])?\) if \(!\[here containsObject:x\]\) \[_sel removeObject:x\];' "$1/statusbar/MSBDNativeWindowFinder.m" > "$2/finder.inc"
  grep -E '^    for \(NSString \*p in \[+_sel array\]( copy\])?\) if \(!\[paths containsObject:p\]' "$1/statusbar/MSBDDesktopNotes.m" > "$2/files.inc"
  awk '/^    for \(NSString \*p in \[+_sel array\]( copy\])?\) \{/{f=1} f{print} f&&/^    }/{exit}' "$1/statusbar/MSBDDesktopNotes.m" > "$2/drives.inc"
  { fn "$1/macsettings/sshtoggled/main.m" 'static void EnableOurs('; fn "$1/macsettings/sshtoggled/main.m" 'static void GiveBackAll('; } > "$2/record.inc"
  for f in finder files drives record; do [ -s "$2/$f.inc" ] || { echo "FAIL  the walk \"$f\" is not found in $1"; return 1; }; done
}
cat > "$W/t.m" <<'EOM'
#import <Foundation/Foundation.h>
#include <sys/stat.h>
#include <errno.h>
#include <unistd.h>
static int bad; static void ok(NSString *w, BOOL y) { printf("%s  %s\n", y ? "PASS" : "FAIL", w.UTF8String); if (!y) bad++; }
static void finder(NSMutableOrderedSet<NSString *> *_sel, NSSet *here) {
#include "finder.inc"
}
static void files(NSMutableOrderedSet<NSString *> *_sel, NSSet *paths, NSSet *volPaths) {
#include "files.inc"
}
static void drives(NSMutableOrderedSet<NSString *> *_sel, NSSet *filePaths, NSSet *volPaths) {
#include "drives.inc"
}
// (sshtoggled: the libraries' names it renamed itself, given back; its files in a folder of the test)
static NSMutableOrderedSet<NSString *> *gRecord; static NSOrderedSet *gSaved;
static NSMutableOrderedSet<NSString *> *LoadRecord(void) { return gRecord; }
static void SaveRecord(NSOrderedSet<NSString *> *s) { gSaved = [s copy]; }
static BOOL Exists(NSString *p) { struct stat st; return lstat(p.fileSystemRepresentation, &st) == 0; }
static BOOL IsRegular(NSString *p) { struct stat st; return lstat(p.fileSystemRepresentation, &st) == 0 && S_ISREG(st.st_mode); }
#define ELog(...) (void)[NSString stringWithFormat:__VA_ARGS__]
#include "record.inc"
int main(void) { @autoreleasepool {
    NSMutableSet *m = [NSMutableSet setWithArray:@[@1, @2, @3]]; NSArray *a = m.allObjects; [m removeAllObjects]; NSMutableDictionary *d = [@{@1: @1, @2: @2} mutableCopy]; NSArray *k = d.allKeys, *v = d.allValues; [d removeAllObjects];
    ok(@"Foundation: allObjects, allKeys and allValues are copies", a.count == 3 && k.count == 2 && v.count == 2);
    for (NSNumber *N in @[@5, @17, @20, @40, @400]) for (int part = 0; part < 4; part++) {
        int n = N.intValue, gone = part == 0 ? 1 : part == 1 ? n / 2 : part == 2 ? n - 1 : n; NSMutableOrderedSet *all = [NSMutableOrderedSet orderedSet], *left = [NSMutableOrderedSet orderedSet];
        for (int i = 0; i < n; i++) { NSString *x = [NSString stringWithFormat:@"/f/%d", i]; [all addObject:x]; if ((i * 7) % n >= gone || gone == 0) [left addObject:x]; }   // (spread over the selection)
        if (n % 7 == 0) continue;
        NSSet *half = [NSSet setWithArray:[left.array subarrayWithRange:NSMakeRange(0, left.count / 2)]], *rest = [NSSet setWithArray:[left.array subarrayWithRange:NSMakeRange(left.count / 2, left.count - left.count / 2)]];
        void (^walks[])(NSMutableOrderedSet *) = { ^(NSMutableOrderedSet *s) { finder(s, left.set); }, ^(NSMutableOrderedSet *s) { files(s, half, rest); }, ^(NSMutableOrderedSet *s) { drives(s, half, rest); } };
        NSString *names[] = { @"a Finder window's list", @"the desktop's files", @"the desktop's drives" };
        for (int i = 0; i < 3; i++) { NSMutableOrderedSet *s = [all mutableCopy]; NSString *why = @""; @try { walks[i](s); } @catch (NSException *e) { why = [@": " stringByAppendingString:e.name]; }
            ok([NSString stringWithFormat:@"%@, %d selected, %lu gone: the others stay selected, in their order%@", names[i], n, n - left.count, why], !why.length && [s isEqualToOrderedSet:left]); }
    }
    for (NSNumber *N in @[@5, @17, @20]) { int n = N.intValue; gRecord = [NSMutableOrderedSet orderedSet]; gSaved = nil; int there = 0;
        for (int i = 0; i < n; i++) { NSString *x = [NSString stringWithFormat:@"Lib%d", i]; [gRecord addObject:x]; [@"x" writeToFile:[NSString stringWithFormat:@TWEAKDIR "/%@.disabled", x] atomically:NO encoding:NSUTF8StringEncoding error:nil]; }
        NSString *why = @""; @try { GiveBackAll(@"test"); } @catch (NSException *e) { why = [@": " stringByAppendingString:e.name]; }
        for (int i = 0; i < n; i++) { NSString *p = [NSString stringWithFormat:@TWEAKDIR "/Lib%d.dylib", i]; if (IsRegular(p)) there++; unlink(p.fileSystemRepresentation); unlink([p.stringByDeletingPathExtension stringByAppendingString:@".disabled"].fileSystemRepresentation); }
        ok([NSString stringWithFormat:@"the window tweaks' libraries, %d of them given back: every one is there again, the record is empty%@", n, why], !why.length && there == n && gSaved && !gSaved.count); }
    return bad ? 1 : 0; } }
EOM
go() { mkdir -p "$1/tweaks"; clang -fobjc-arc -Wall -Wno-unused-function -DTWEAKDIR="\"$1/tweaks\"" -framework Foundation -I"$1" -o "$1/t" "$W/t.m" 2> "$1/cc" || { echo "FAIL  does not build"; head -8 "$1/cc"; return 9; }; "$1/t"; }
cut4 "$R" "$W/real" || exit 1
go "$W/real" || fails=1
[ -z "${LW_TREE:-}" ] || exit $fails
echo "== made-to-fail copies"
for f in finder files drives record; do
  mkdir -p "$W/b-$f"; cp "$W"/real/*.inc "$W/b-$f/"; sed -E 's/\[(\[(_sel|record) array\]) copy\]/\1/' "$W/real/$f.inc" > "$W/b-$f/$f.inc"
  cmp -s "$W/real/$f.inc" "$W/b-$f/$f.inc" && { echo "FAIL  $f: the copy did not change"; fails=1; continue; }
  go "$W/b-$f" > "$W/b-$f.txt" 2>&1; n=$(grep -c '^FAIL' "$W/b-$f.txt")
  if [ "$n" -gt 0 ] && ! grep -q 'does not build' "$W/b-$f.txt"; then echo "PASS  $f without its copy: caught ($n rows: $(grep -m1 '^FAIL' "$W/b-$f.txt" | cut -c7-120))"; else echo "FAIL  $f without its copy: not caught"; fails=1; fi
done
echo "== the scan"
python3 -I livewalk.py .. > "$W/scan" 2>&1 && echo "PASS  $(tail -1 "$W/scan")" || { echo "FAIL  the scan of the tree"; head -6 "$W/scan"; fails=1; }
P="$W/planted/statusbar"; mkdir -p "$P"
planted() {   # what, yes|no, the lines
  printf 'void f(void) {\n%s\n}\n' "$3" > "$P/a.m"
  if python3 -I livewalk.py "$W/planted" > /dev/null 2>&1; then r=no; else r=yes; fi
  [ $r = "$2" ] && echo "PASS  scan: $1" || { echo "FAIL  scan: $1 (found: $r)"; fails=1; }
}
planted "an ordered set's array, one line" yes '    for (id x in [_sel array]) if (![here containsObject:x]) [_sel removeObject:x];'
planted "... with a dot, over several lines, a comment between" yes '    for (id x in s.array) {   // (all of them
        if (x) {
            [s removeObject:x];
        }
    }'
planted "... handed to a function that takes it out" yes '    for (NSString *n in [record array]) EnableOurs(n, record, why);'
planted "the array itself" yes '    for (id x in _list) { if (x) [_list removeObject:x]; }'
planted "a copy of it" no '    for (id x in [[_sel array] copy]) [_sel removeObject:x];'
planted "a set's allObjects" no '    for (id x in [set allObjects]) [set removeObject:x];'
planted "one is taken out, then the walk is over" no '    for (id x in _list) if (x) { [_list removeObject:x]; break; }'
planted "another collection is changed" no '    for (id x in [_sel array]) [_other addObject:x];'
planted "only the words, in a comment and a string" no '    // for (id x in [_sel array]) [_sel removeObject:x];
    puts("for (id x in [_sel array]) [_sel removeObject:x];");'
echo "== a loop over files lets go of each one before the next (a held folder is an open file; 700 and 2,000 real files: test-finderedit)"
python3 -I filepool.py .. > "$W/pool" 2>&1 && echo "PASS  $(tail -1 "$W/pool")" || { echo "FAIL  a loop over files without a pool of its own"; head -5 "$W/pool"; fails=1; }
mkdir -p "$W/fp/statusbar"; cp ../statusbar/MSBDNativeWindowFinder.m ../statusbar/MSBDDesktopNotes.m ../statusbar/FinderEdit.h ../statusbar/FinderArchive.h "$W/fp/statusbar/"
sed -i '' 's/for (NSString \*src in paths) @autoreleasepool {/for (NSString *src in paths) {/' "$W/fp/statusbar/MSBDNativeWindowFinder.m"
python3 -I filepool.py "$W/fp" | grep -c 'without a pool of its own' > "$W/n"; [ "$(cat "$W/n")" = 1 ] && echo "PASS  ... one without: found" || { echo "FAIL  ... one without: not found"; fails=1; }
[ $fails = 0 ] && echo "test-livewalk: all checks pass" || { echo "test-livewalk: FAILED"; exit 1; }
