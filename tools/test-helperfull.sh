#!/bin/bash
# test-helperfull.sh: the package removed, or Mac Status Bar switched off, on a full disk: the copies of the user's own Aerial, Zetsu, MilkyWay 4 and Choicy
# settings stay until they are written back (681; test-enginesfull is SpringBoard's half). The real functions of macsettings/sshtoggled/main.m on a folder of
# the test's own. Then made-to-fail copies. TREE=<another tree>: the rows on that one.
cd "$(dirname "$0")" || exit 1
S=${TREE:-..}/macsettings/sshtoggled/main.m; W=$(mktemp -d) || exit 1; P=com.besiktasliseba.msbdtest.helperfull.$$; bad=0; trap 'rm -rf "${W:?}"' EXIT
cat > "$W/t.m" <<'EOM'
#import <Foundation/Foundation.h>
#include <sys/stat.h>
#include <notify.h>
#define ELog(...) (void)[NSString stringWithFormat:__VA_ARGS__]
static BOOL AsMobile(BOOL (^w)(void)) { return w(); } static BOOL IsRegular(NSString *p) { struct stat st; return lstat(p.fileSystemRepresentation, &st) == 0 && S_ISREG(st.st_mode); }
static NSData *MobileFileData(NSString *p) { return [NSData dataWithContentsOfFile:p]; } static NSDictionary *MobilePlist(NSString *p) { return [NSDictionary dictionaryWithContentsOfFile:p]; }
static NSArray *MSBDExChoicyUndo(NSMutableDictionary *p, NSDictionary *r) { [p removeObjectForKey:@"ours"]; return @[@"ours"]; }
static NSArray *MSBDExChoicyUndoOnly(NSMutableDictionary *p, NSMutableDictionary *r, NSArray *libs) { [p removeObjectForKey:@"ours"]; [r removeObjectForKey:@"r"]; return @[@"ours"]; }
static NSString *gFull;   // (a write to a path that has this in it finds no room)
@interface NSObject (Sim) - (BOOL)simWriteToFile:(NSString *)p atomically:(BOOL)a; @end
@implementation NSObject (Sim) - (BOOL)simWriteToFile:(NSString *)p atomically:(BOOL)a { return gFull && [p containsString:gFull] ? NO : [(NSData *)self writeToFile:p atomically:a]; } @end
// (cfprefsd: a store of the test's own, so that no settings of this Mac are touched)
static NSMutableDictionary *gCF; static NSMutableDictionary *dom(CFStringRef d) { NSString *k = (__bridge NSString *)d; return gCF[k] ?: (gCF[k] = [NSMutableDictionary dictionary]); }
#define CFPreferencesSynchronize(d, u, h) (void)0
#define CFPreferencesCopyKeyList(d, u, h) (CFArrayRef)CFBridgingRetain([dom(d) allKeys])
#define CFPreferencesSetValue(k, v, d, u, h) [dom(d) setValue:(__bridge id)(v) forKey:(__bridge NSString *)(k)]
#include "cut.inc"
static int bad; static void ok(const char *w, BOOL y) { printf("%s  %s\n", y ? "PASS" : "FAIL", w); if (!y) bad = 1; }
static BOOL has(NSString *p) { return [[NSFileManager defaultManager] fileExistsAtPath:p]; }
static void put(NSString *p, id o) { [[NSFileManager defaultManager] createDirectoryAtPath:p.stringByDeletingLastPathComponent withIntermediateDirectories:YES attributes:nil error:nil]; [o writeToFile:p atomically:YES]; }
int main(void) { @autoreleasepool {
    NSString *pr = @PREFSDIR, *a = [pr stringByAppendingString:@"/MacStatusBar-AerialUserSettings"], *z = [pr stringByAppendingString:@"/MacStatusBar-ZetsuUserSettings"], *m = [pr stringByAppendingString:@"/MacStatusBar-MilkyWayUserSettings"], *data = @AERIALDATA;
    void (^set)(void) = ^{ gCF = [NSMutableDictionary dictionary]; put([a stringByAppendingString:@"/jp.uzra.aerial.plist"], @{@"mine": @1}); put([a stringByAppendingString:@"/FlexResizeBlacklist.plist"], @[@"app"]); put([data stringByAppendingString:@"/FlexResizeBlacklist.plist"], @[]);
        put([z stringByAppendingString:@"/jp.dcsyhi.zetsu.plist"], @{@"mine": @2}); put([z stringByAppendingString:@"/jp.dcsyhi.zetsuothers.plist"], @{@"mine": @3}); put([m stringByAppendingString:@"/jp.akusio.milkyway4.scalemode.plist"], @{@"mine": @4});
        for (NSString *d in @[@"jp.uzra.aerial", @"jp.dcsyhi.zetsu", @"jp.dcsyhi.zetsuothers", @"jp.akusio.milkyway4.scalemode"]) put([pr stringByAppendingFormat:@"/%@.plist", d], @{@"ours": @9});
        put(@CHOICYPREFS, @{@"ours": @1, @"theirs": @1}); put(@CHOICYRECORD, @{@"r": @1}); };
    NSDictionary *(^now)(NSString *) = ^(NSString *d) { return [NSDictionary dictionaryWithContentsOfFile:[pr stringByAppendingFormat:@"/%@.plist", d]]; };
    set(); gFull = nil; GiveBackEngineSettings(); GiveBackChoicyEngines();
    ok("room on the disk: the user's own settings are back", [now(@"jp.uzra.aerial") isEqual:@{@"mine": @1}] && [now(@"jp.dcsyhi.zetsuothers") isEqual:@{@"mine": @3}] && [now(@"jp.akusio.milkyway4.scalemode") isEqual:@{@"mine": @4}] && [[NSArray arrayWithContentsOfFile:[data stringByAppendingString:@"/FlexResizeBlacklist.plist"]] isEqual:@[@"app"]] && ![MobilePlist(@CHOICYPREFS) objectForKey:@"ours"]);
    ok("... and the copies are gone", !has(a) && !has(z) && !has(m) && !has(@CHOICYRECORD));
    set(); gFull = @"/"; GiveBackEngineSettings(); GiveBackChoicyEngines(); ok("a full disk: Aerial's, Zetsu's and MilkyWay 4's copies stay", has(a) && has(z) && has(m)); ok("... and the record of the changes in Choicy", has(@CHOICYRECORD));
    gFull = nil; GiveBackEngineSettings(); GiveBackChoicyEngines(); ok("... the next time, with room, all of it is given back", [now(@"jp.uzra.aerial") isEqual:@{@"mine": @1}] && [now(@"jp.dcsyhi.zetsu") isEqual:@{@"mine": @2}] && !has(a) && !has(z) && !has(m) && !has(@CHOICYRECORD));
    set(); gFull = @"zetsuothers"; GiveBackEngineSettings(); ok("room for one of Zetsu's two: its copies stay, the others' go", has(z) && !has(a) && !has(m));
    put([pr stringByAppendingString:@"/jp.dcsyhi.zetsu.plist"], @{@"new": @5}); gCF[@"jp.dcsyhi.zetsu"] = [@{@"new": @5} mutableCopy]; gFull = nil; GiveBackEngineSettings();
    ok("... changed by the user since, then room: only the one that waited comes back, not over what was chosen since (705)", [now(@"jp.dcsyhi.zetsu") isEqual:@{@"new": @5}] && [now(@"jp.dcsyhi.zetsuothers") isEqual:@{@"mine": @3}] && !has(z));
    set(); gFull = @"choicy.plist"; GiveBackChoicyEntriesOf(@[], @"safe mode"); ok("safe mode, a full disk: the record still knows the entries in Choicy as ours (705)", [MobilePlist(@CHOICYRECORD) isEqual:@{@"r": @1}] && [MobilePlist(@CHOICYPREFS) objectForKey:@"ours"]);
    gFull = nil; GiveBackChoicyEntriesOf(@[], @"safe mode"); ok("... with room: given back, and the record is kept without them", [MobilePlist(@CHOICYRECORD) isEqual:@{}] && ![MobilePlist(@CHOICYPREFS) objectForKey:@"ours"]);
    set(); gFull = @"FlexResize"; GiveBackEngineSettings(); ok("no room for a list of Aerial's: its copies stay", has(a) && !has(z));
    set(); gFull = nil; [@"rubbish" writeToFile:[z stringByAppendingString:@"/jp.dcsyhi.zetsu.plist"] atomically:YES encoding:NSUTF8StringEncoding error:nil]; GiveBackEngineSettings(); ok("a copy that cannot be read is not waited for", !has(z) && [now(@"jp.dcsyhi.zetsuothers") isEqual:@{@"mine": @3}]);
    return bad; } }
EOM
go() { mkdir -p "$1"; rm -rf "${W:?}/run"; { for f in SetMobilePrefs GiveBackDomain CopyAsMobile GiveBackEngineSettings UndoOurChoicyChanges GiveBackChoicyEngines; do
    awk -v h="$f(" '/^static / && index($0, h) && !/;$/ {f=1} f {print} f && (/^}/ || /^static .*\{ .*\}/) {exit}' "$2"; done; awk 'index($0, "static void GiveBackChoicyEntriesOf(NSArray<NSString *> *libs, NSString *why) {") == 1 {f=1} f {print} f && /^}/ {exit}' "$2"; } | sed -e 's/writeToFile:/simWriteToFile:/g' -e "s#@\"/var/jb/var/mobile/Library/Aerial\"#@AERIALDATA#" > "$1/cut.inc"
  clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-value -Wno-unused-variable -DPREFSDIR="\"$W/run/Preferences\"" -DAERIALDATA="\"$W/run/Aerial\"" -DCHOICYPREFS="\"$W/run/Preferences/choicy.plist\"" -DCHOICYRECORD="\"$W/run/Preferences/record.plist\"" -framework Foundation -I"$1" -o "$1/t" "$W/t.m" || return 9; "$1/t"; }
go "$W/real" "$S" || bad=1; n=0
mtf() { n=$((n + 1)); local d="$W/m$n" r; mkdir "$d"; perl -0pe "$2" "$S" > "$d/S"; cmp -s "$S" "$d/S" && { echo "FAIL  '$1' changed nothing"; bad=1; return; }
  go "$d" "$d/S" > "$d/out" 2>&1; r=$?; [ $r = 1 ] && echo "PASS  made to fail: $1 ($(grep -m1 '^FAIL' "$d/out" | cut -c7-90))" || { echo "FAIL  not noticed: $1 (rc $r)"; head -4 "$d/out"; bad=1; }; }
if [ -z "$TREE" ]; then
mtf "the copies go whatever was written (up to 1.9.5.2)" 's/    if \(!SetMobilePrefs\(domain, user\)\) \{[^\n]*\n/    SetMobilePrefs(domain, user);\n/'
mtf "a list of Aerial's is not looked at" 's/if \(all\) AsMobile/if (all || 1) AsMobile/'
mtf "a copy given back stays beside one that waits (705)" 's/    if \(!\[domain isEqualToString:\@"jp\.uzra\.aerial"\]\) AsMobile[^\n]*\n//'
mtf "safe mode empties the record whatever was written (705)" 's/if \(!AsMobile\((\^BOOL\{ return \[cur writeToFile:\@CHOICYPREFS atomically:YES\]; \})\)\) \{ ELog\(\@"%\@: [^\n]*\n/AsMobile($1);\n/'
mtf "one of Zetsu's two is enough" 's/if \(z1 \+ z2 > 0 && z1 >= 0 && z2 >= 0\)/if (z1 > 0 || z2 > 0)/'
mtf "Choicy's record goes whatever was written (up to 1.9.5.2)" 's/if \(!AsMobile\((\^BOOL\{ return \[cur writeToFile:\@CHOICYPREFS atomically:YES\]; \})\)\) \{[^\n]*\n(        notify_post\("com\.opa334\.choicyprefs\/ReloadPrefs"\);\n    \}\n    AsMobile\(\^BOOL\{ return unlink\(CHOICYRECORD\))/AsMobile($1);\n$2/'
fi
[ $bad = 0 ] && echo "PASS  test-helperfull" || echo "FAIL  test-helperfull"; exit $bad
