#!/bin/bash
# test-othertweaks.sh: another tweak is there, or switched off (703). Choicy's list for every process and the programs that overwrite it, read one way by the
# line switches, the root helper and the engines' table; KeyPilot and Add to Folder switched off; who called the volume, past a tweak in between. The real
# functions on stand-ins, then made-to-fail copies. TREE=<another tree>: its rows (the ones it has).
cd "$(dirname "$0")" || exit 1
R=${TREE:-..}; W=$(mktemp -d) || exit 1; bad=0; trap 'rm -rf "${W:?}"' EXIT
cat > "$W/t.m" <<'EOM'
#import <Foundation/Foundation.h>
#include <unistd.h>
#include "ChoicyLets.h"
#include "ExclusiveChoice.h"
#define PLIST @ROOT "/choicy.plist"
static NSString *S = @"com.apple.springboard";
static NSDictionary *choicy(NSArray *all, NSDictionary *sb) { NSMutableDictionary *d = [@{ @"globalDeniedTweaks": all } mutableCopy]; if (sb) d[@"appSettings"] = @{ S: sb }; [d writeToFile:PLIST atomically:YES]; return d; }
static NSDictionary *own(int mode, NSArray *names, BOOL over) { return @{ @"customTweakConfigurationEnabled": @YES, @"allowDenyMode": @(mode), mode == 2 ? @"deniedTweaks" : @"allowedTweaks": names, @"overwriteGlobalTweakConfiguration": @(over) }; }
// the line switches
#define MSBD_TWEAKDIR @ROOT "/inject"
#define MSBD_CHOICY PLIST
#define MSBD_LINERECORD @ROOT "/record.plist"
static BOOL MSBDFileExists(NSString *p) { return [[NSFileManager defaultManager] fileExistsAtPath:p]; } static BOOL MSBDChoicyInstalled(void) { return YES; } static int gPosts;
#define notify_post(n) (gPosts++)
static void chmodish(void) {}
#include "line.inc"
// the root helper
#define TWEAKDIR ROOT "/inject"
#define PREFSDIR ROOT
static BOOL Exists(NSString *p) { return MSBDFileExists(p); } static BOOL IsRegular(NSString *p) { return MSBDFileExists(p); } static BOOL MSBDPackageOnDisk(NSString *s, NSString *p) { return [s containsString:p]; } static NSDictionary *MobilePlist(NSString *p) { return [NSDictionary dictionaryWithContentsOfFile:PLIST]; }
#include "helper.inc"
// KeyPilot, Add to Folder
static BOOL gApp = YES; static id DMAppForBundle(NSString *b) { return gApp ? b : nil; } static NSString *kMSBDKeyPilotApp = @"kp";
#include "kp.inc"
#include "atf.inc"
static int bad; static void ok(const char *w, BOOL y) { printf("%s  %s\n", y ? "PASS" : "FAIL", w); if (!y) bad = 1; }
static BOOL off(void) { NSString *how = nil; return MacStatusBarSwitchedOff(@"com.opa334.choicy", &how); }
int main(void) { @autoreleasepool { NSString *me = @"MacStatusBar"; NSFileManager *fm = [NSFileManager defaultManager]; [fm createDirectoryAtPath:MSBD_TWEAKDIR withIntermediateDirectories:YES attributes:nil error:nil]; [fm createDirectoryAtPath:@ROOT "/info" withIntermediateDirectories:YES attributes:nil error:nil];
    void (^file)(NSString *) = ^(NSString *n) { [@"x" writeToFile:[MSBD_TWEAKDIR stringByAppendingPathComponent:n] atomically:NO encoding:4 error:nil]; }; file(@"MacStatusBar.dylib"); file(@"ChoicySB.dylib");
    choicy(@[], nil); ok("Choicy says nothing: on", MSBDLineEnabled(me) && !off()); choicy(@[me], nil); ok("in its list for every process: off", !MSBDLineEnabled(me) && off()); choicy(@[me], own(2, @[], NO)); ok("... SpringBoard has a configuration of its own that does not overwrite it: off", !MSBDLineEnabled(me) && off());
    choicy(@[me], own(2, @[], YES)); ok("... one that overwrites it (kept out of games, let into SpringBoard): it runs, so it is on, and the root helper gives nothing back", MSBDLineEnabled(me) && !off()); choicy(@[me], own(2, @[me], YES)); ok("... and names it itself: off", !MSBDLineEnabled(me) && off()); choicy(@[], own(1, @[@"X"], NO)); ok("only named ones are let in, and it is not named: off", !MSBDLineEnabled(me) && off());
    for (int mode = 1; mode <= 2; mode++) { choicy(@[], own(mode, mode == 1 ? @[me, @"X"] : @[@"X"], YES)); BOOL was = MSBDLineEnabled(me), c1 = MSBDChoicySetLine(me, NO), now = MSBDLineEnabled(me), c2 = MSBDChoicySetLine(me, YES), back = MSBDLineEnabled(me); NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:PLIST][@"appSettings"][S];
        ok(mode == 1 ? "our switch turned off where SpringBoard's own list counts: off, and on again" : "... the same with a list of the ones kept out", was && c1 && !now && c2 && back && [[NSSet setWithArray:d[mode == 1 ? @"allowedTweaks" : @"deniedTweaks"]] isEqual:[NSSet setWithArray:mode == 1 ? @[me, @"X"] : @[@"X"]]]); }
    choicy(@[], nil); MSBDChoicySetLine(me, NO); NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:PLIST]; ok("... with no configuration of its own: only the list for every process, as before", [d[@"globalDeniedTweaks"] isEqual:@[me]] && !d[@"appSettings"]);
    ok("an engine kept out of every process but SpringBoard counts as on", !MSBDExUserOff(@"Aerial5", choicy(@[@"Aerial5"], own(2, @[], YES)), nil, nil, YES, NO) && MSBDExUserOff(@"Aerial5", choicy(@[@"Aerial5"], nil), nil, nil, YES, NO));
    choicy(@[], nil); ok("KeyPilot's app is there without its tweak (switched off in iCleaner Pro): our shortcuts work", !DMCSKeyPilotInstalled()); file(@"KeyPilotHook.dylib"); ok("... its tweak runs: ours stand back", DMCSKeyPilotInstalled()); sleep(1); choicy(@[@"KeyPilotHook"], nil); ok("... Choicy keeps it out: ours again", !DMCSKeyPilotInstalled());
    [@"/.\n/var/jb/usr/lib/TweakInject/AddToFolder.dylib\n/var/jb/usr/lib/TweakInject/AddToFolder.plist\n" writeToFile:@ROOT "/info/p.list" atomically:NO encoding:4 error:nil]; ok("Add to Folder's own tweak switched off in iCleaner Pro: ours is offered", !ATFPackageRuns(@"p")); file(@"AddToFolder.dylib"); BOOL runs = ATFPackageRuns(@"p"); sleep(1); choicy(@[@"AddToFolder"], nil); ok("... it runs: ours stands back; kept out by Choicy: ours is offered", runs && !ATFPackageRuns(@"p")); ok("... its list of files can't be read: it counts, as before", ATFPackageRuns(@"none"));
    return bad; } }
EOM
cat > "$W/ours.m" <<'EOM'
#import <Foundation/Foundation.h>
#include <dlfcn.h>
#include <execinfo.h>
#if __has_feature(ptrauth_calls)
#import <ptrauth.h>
#endif
#include "caller.inc"
__attribute__((noinline)) const char *who(void) { Dl_info i; const void *a = MACallerPastTweaks(__builtin_return_address(0)); return a && dladdr(a, &i) ? strrchr(i.dli_fname, '/') + 1 : "-"; }
EOM
printf 'extern const char *who(void); __attribute__((noinline)) const char *wrapped(void) { const char *w = who(); return w ? w : ""; }\n' > "$W/outer.c"
printf '#include <stdio.h>\n#include <string.h>\nextern const char *who(void), *wrapped(void); int main(void) { const char *a = who(), *b = wrapped(); int d = !strcmp(a, "app"), w = !strcmp(b, "app"); printf("%%s  the volume read by the app itself: the app (%%s)\\n%%s  ... with another tweak in between: the app, not that tweak (%%s)\\n", d ? "PASS" : "FAIL", a, w ? "PASS" : "FAIL", b); return !(d && w); }\n' > "$W/app.c"
fn() { awk -v h="$2" 'index($0, h) == 1 && !/;$/ {f=1} f {print} f && (/^}/ || /^static .*\{ .*\}/) {exit}' "$1"; }
go() {   # go <folder> <tree>
  mkdir -p "$1/root" "$1/x/TweakInject"; { fn "$2/common/LineSwitch.h" 'static NSInteger MSBDChoicyMode('; fn "$2/common/LineSwitch.h" 'static BOOL MSBDLineEnabled('; fn "$2/common/LineSwitch.h" 'static void MSBDRecord('; fn "$2/common/LineSwitch.h" 'static BOOL MSBDChoicySetLine('; } > "$1/line.inc"
  { fn "$2/macsettings/sshtoggled/main.m" 'static NSInteger ChoicyMode('; fn "$2/macsettings/sshtoggled/main.m" 'static BOOL MacStatusBarSwitchedOff(NSString *status, NSString **how) {'; } > "$1/helper.inc"
  fn "$2/statusbar/MSBDInputRouter.x" 'static BOOL DMCSKeyPilotInstalled(void) {' | sed "s#/var/jb/usr/lib/TweakInject#$1/root/inject#; s#/var/jb/Library/MobileSubstrate/DynamicLibraries#$1/root/none#" > "$1/kp.inc"; fn "$2/macsettings/AddToFolder.x" 'static BOOL ATFPackageRuns(' | sed "s#/var/jb/usr/lib/TweakInject#$1/root/inject#; s#/var/jb/var/lib/dpkg/info#$1/root/info#" > "$1/atf.inc"
  sed "s#/var/jb/var/mobile/Library/Preferences/com.opa334.choicyprefs.plist#$1/root/choicy.plist#" "$2/common/ChoicyLets.h" > "$1/ChoicyLets.h"; cp "$2/common/ExclusiveChoice.h" "$1/"
  { fn "$2/mixaudio/MixAudio.x" 'static const void *MAPlainAddress('; fn "$2/mixaudio/MixAudio.x" 'static BOOL MAIsTweakImage('; fn "$2/mixaudio/MixAudio.x" 'static const void *MACallerPastTweaks('; } > "$1/caller.inc"
  clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-value -Wno-unused-variable -DROOT="\"$1/root\"" -DMSBD_CHOICY_DIR="\"$1/root/inject\"" -framework Foundation -I"$1" -I"$2/common" -o "$1/t" "$W/t.m" || return 9
  clang -O1 -fobjc-arc -dynamiclib -framework Foundation -I"$1" -o "$1/x/ours.dylib" -install_name "$1/x/ours.dylib" "$W/ours.m" && clang -O1 -dynamiclib -o "$1/x/TweakInject/outer.dylib" -install_name "$1/x/TweakInject/outer.dylib" "$W/outer.c" "$1/x/ours.dylib" && clang -O1 -o "$1/x/app" "$W/app.c" "$1/x/ours.dylib" "$1/x/TweakInject/outer.dylib" || return 9
  local r=0; "$1/t" || r=1; "$1/x/app" || r=1; return $r; }
[ -n "$TREE" ] && [ ! -f "$TREE/common/ChoicyLets.h" ] && { echo "FAIL  that tree reads Choicy in four ways (no common/ChoicyLets.h)"; exit 1; }
go "$W/real" "$(cd "$R" && pwd)" || bad=1
if fn "$R/statusbar/MSBDInputRouter.x" 'static BOOL DMCSKeyPilotInstalled(void) {' | grep -q DMAppForBundle || ! grep -q 'MSBDTweakPresentIn("Lynx", inProcess, what == kMSBDDupEthernetSection ? @"com.apple.Preferences" : kMSBDChoicySpringBoard)' "$R/common/OtherTweaks.h" || ! grep -q '&& MSBDChoicyLetsInNow(@"TrollPadSB");' "$R/common/StageManagerAvailable.h" || ! grep -q 'BOOL trollPad = MSBDStageManagerTrollPad();' "$R/macsettings/sshtoggled/main.m" \
  || awk '/^%group VPNRestartGate/{f=1} f&&/objc_msgSend/{b=1} f&&/%orig\(held\);/{o=1} f&&/^%end/{exit} END{exit !(o && !b)}' "$R/statusbar/MSBDBarLook.x" && false; then echo "FAIL  Lynx in Settings, TrollPad, KeyPilot by its app: one of them is asked for in the old way"; bad=1; else echo "PASS  Lynx is looked for in Settings, TrollPad where it runs, KeyPilot by its tweak"; fi
if awk '/^%group VPNRestartGate/{f=1} f&&/objc_msgSend/{b=1} f&&/%orig\(held\);/{o=1} f&&/^%end/{exit} END{exit !(o && !b)}' "$R/statusbar/MSBDBarLook.x"; then echo "PASS  Respring Anyway goes straight on: a tweak in front of ours sees one restart"; else echo "FAIL  Respring Anyway asks for the restart anew"; bad=1; fi
[ -n "$TREE" ] && exit $bad; n=0; T=$(cd "$R" && pwd)
broke() { n=$((n+1)); local d="$W/b$n" f; for f in common/ChoicyLets.h common/LineSwitch.h common/ExclusiveChoice.h common/EngineBuilds.h macsettings/sshtoggled/main.m macsettings/AddToFolder.x statusbar/MSBDInputRouter.x mixaudio/MixAudio.x; do mkdir -p "$d/tree/${f%/*}"; cp "$R/$f" "$d/tree/$f"; done; for f in "$T"/common/*.h; do [ -e "$d/tree/common/${f##*/}" ] || ln -s "$f" "$d/tree/common/"; done
  A="$3" B="$4" perl -0pi -e 's/\Q$ENV{A}\E/$ENV{B}/' "$d/tree/$2"; cmp -s "$R/$2" "$d/tree/$2" && { echo "FAIL  broken copy ($1): its line is not there"; bad=1; return; }
  go "$d" "$d/tree" > "$d/log" 2>&1; local r=$?; if [ $r = 1 ] && grep -q '^FAIL' "$d/log"; then echo "PASS  caught: $1"; else echo "FAIL  not caught ($r): $1"; grep -m2 error "$d/log"; bad=1; fi; }
if [ $bad = 0 ]; then
broke "the list for every process always counts" common/ChoicyLets.h 'return !MSBDChoicyYes(MSBDChoicyOwn(choicy, bundle)[@"overwriteGlobalTweakConfiguration"]);' 'return YES;'
broke "the root helper reads it the old way" macsettings/sshtoggled/main.m ' && MSBDChoicyGlobalCounts(c, kMSBDChoicySpringBoard)) { *how' ') { *how'
broke "the engines' table reads it the old way" common/ExclusiveChoice.h ' && MSBDChoicyGlobalCounts(choicy, kMSBDChoicySpringBoard)) return YES;' ') return YES;'
broke "our switch leaves SpringBoard's own list alone" common/LineSwitch.h 'if (on || !MSBDChoicyGlobalCounts(prefs, kMSBDChoicySpringBoard)) {' 'if (on) {'
broke "Choicy is not asked about KeyPilot" statusbar/MSBDInputRouter.x 'return MSBDChoicyLetsInNow(@"KeyPilotHook");' 'return YES;'
broke "Add to Folder counts by its package" macsettings/AddToFolder.x 'return !any;' 'return YES;'
broke "the tweak in between is the caller" mixaudio/MixAudio.x '!MAIsTweakImage(info.dli_fname)) return ret;' '1) return ret;'
fi
exit $bad
