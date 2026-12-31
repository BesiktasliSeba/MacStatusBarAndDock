#!/bin/bash
# test-firstminutes.sh: the first minutes after an install (708). On My iPad's folder is not there yet at the first start: Finder and the Dock look for it again.
# Stage Manager was refused, or switched off by the user: a later "on" is the user's own. iPadOS 18, Settings not opened yet: a notice names the sidebar, where
# the rows go. The Magic Keyboard gets its automatic brightness back at a removal. The real functions on stand-ins, then made-to-fail copies. TREE=<tree>: its rows.
cd "$(dirname "$0")" || exit 1
R=${TREE:-..}; W=$(mktemp -d) || exit 1; bad=0; trap 'rm -rf "${W:?}"' EXIT
cat > "$W/t.m" <<'EOM'
#import <Foundation/Foundation.h>
#include <os/lock.h>
static double gNow = 1000; 
#define CFAbsoluteTimeGetCurrent() gNow
#include "pad.inc"
static NSString *DMFinderNorm(NSString *p) { return p; }
static NSString *const kFinderICloud = @"/i", *const kFinderTrash = @"/t";
#include "free.inc"
static NSString *dock(void) { __block NSString *localDL = nil; 
#include "dock.inc"
    return localDL; }
#undef CFAbsoluteTimeGetCurrent
// Settings
static int gVerdict; static BOOL gSwift = YES; static BOOL MSBDSettingsRootSwiftUI(void) { return gSwift; } static int MSBDSettingsSidebarRowsVerdict(void) { return gVerdict; }
#ifndef MSBD_SIDEBAR18_SHIPPED
#define MSBD_SIDEBAR18_SHIPPED 1
#endif
#include "path.inc"
// Stage Manager
enum { DMSMOnNothing, DMSMOnDeclined, DMSMOnUserOff, DMSMOnGo }; static NSMutableDictionary *gPrefs; static int gConsent; static double gSMEverAskedAt; static BOOL gSMIntroSeen; static NSString *kDMSMConsentOnKey = @"c"; enum { DMSMConsentNo = 2 };
#define MSB_DOMAIN CFSTR("d")
#define CFPreferencesSetValue(k, v, d, u, h) (gPrefs[(__bridge NSString *)k] = (__bridge id)(CFTypeRef)v)
#define CFPreferencesSynchronize(d, u, h) (void)0
static void DMSMConsentWrite(NSString *k, int v, NSString *w) { gConsent = v; }
static void step(int step) { do {
#include "sm.inc"
    } while (0); }
static int bad; static void ok(const char *w, BOOL y) { printf("%s  %s\n", y ? "PASS" : "FAIL", w); if (!y) bad = 1; }
int main(int argc, char **argv) { @autoreleasepool { NSFileManager *fm = [NSFileManager defaultManager]; NSString *g = [@ROOT stringByAppendingPathComponent:@"A1"];
    ok("the first start: Files has no folder yet", !DMFinderOnMyIPad() && !dock() && DMFinderFreeRoots().count == 3);
    [fm createDirectoryAtPath:g withIntermediateDirectories:YES attributes:nil error:nil]; [@{ @"MCMMetadataIdentifier": @"group.com.apple.FileProvider.LocalStorage" } writeToFile:[g stringByAppendingPathComponent:@".com.apple.mobile_container_manager.metadata.plist"] atomically:NO];
    gNow += 5; ok("... it is there a moment later: not looked for at every step", !DMFinderOnMyIPad() && !dock()); gNow += 30; NSString *want = [g stringByAppendingPathComponent:@"File Provider Storage"];
    ok("... after 30 s Finder and the Dock have it, with no respring", [DMFinderOnMyIPad() isEqual:want] && [dock() isEqual:[want stringByAppendingPathComponent:@"Downloads"]]);
    ok("... and its files may be changed from then on, not only after the next respring", [DMFinderFreeRoots() containsObject:want] && DMFinderFreeRoots() == DMFinderFreeRoots());
    [fm removeItemAtPath:g error:nil]; gNow += 100; ok("... and keep it", [DMFinderOnMyIPad() isEqual:want]);
    gVerdict = -1; ok("iPadOS 18, Settings not opened since the install: the notices name the sidebar", [MSBDWindowsSettingsPath() isEqual:@"Settings > Windows & Multitasking"]); gVerdict = 0; ok("... Settings showed them under General: that", [MSBDWindowsSettingsPath() isEqual:@"Settings > General > Windows & Multitasking"]);
    gVerdict = 1; BOOL in = [MSBDWindowsSettingsPath() isEqual:@"Settings > Windows & Multitasking"]; gSwift = NO; gVerdict = -1; ok("... in the sidebar, and on iPadOS 15 to 17: as before", in && [MSBDWindowsSettingsPath() isEqual:@"Settings > Windows & Multitasking"]);
    for (int s = DMSMOnDeclined; s <= DMSMOnUserOff; s++) { gPrefs = [@{ @"stageManagerOnForEngine": @YES } mutableCopy]; step(s); ok(s == DMSMOnDeclined ? "Apple's introduction to Stage Manager is refused: nothing says any more that it is on for us" : "the user switches it off: the same", !gPrefs[@"stageManagerOnForEngine"] && gConsent == DMSMConsentNo); }
    gPrefs = [@{ @"stageManagerOnForEngine": @YES } mutableCopy]; step(DMSMOnGo); ok("... any other step leaves the note", [gPrefs[@"stageManagerOnForEngine"] boolValue]);
    return bad; } }
EOM
fn() { awk -v h="$2" 'index($0, h) == 1 && !/;$/ {f=1} f {print} f && /^}/ {exit}' "$1"; }
go() { mkdir -p "$1/root"; rm -rf "$1/root"/*; fn "$2/statusbar/MSBDNativeWindowFinder.m" 'static NSString *DMFinderOnMyIPad(void) {' | sed "s#/var/mobile/Containers/Shared/AppGroup#$1/root#" > "$1/pad.inc"
  fn "$2/statusbar/MSBDNativeWindowFinder.m" 'static NSArray<NSString *> *DMFinderFreeRoots(void) {' > "$1/free.inc"
  awk '/static NSString \*(found = nil|localDL = nil);/{f=1} f&&/^        if \(localDL.length\) \{/{exit} f{print}' "$2/dock/Downloads.m" | sed "s#/var/mobile/Containers/Shared/AppGroup#$1/root#; s/NSString \*localDL = found;/localDL = found;/; s/static NSString \*localDL = nil; static dispatch_once_t/static dispatch_once_t/" > "$1/dock.inc"
  { fn "$2/common/SettingsRoot.h" 'static inline NSString *MSBDWindowsSettingsPathFor('; fn "$2/common/SettingsRoot.h" 'static inline NSString *MSBDWindowsSettingsPath(void) {'; } > "$1/path.inc"
  awk '/^            if \(step == DMSMOnAsk\)/{f=1; next} f&&/^            if \(step == DMSMOnLeftOff\)/{exit} f{print}' "$2/statusbar/MSBDStageManager.x" | sed 's/return; }$/break; }/' > "$1/sm.inc"
  clang -fobjc-arc -include ../common/Texts.h -Wall -Wno-unused-function -Wno-unused-value -Wno-unused-variable -DROOT="\"$1/root\"" -framework Foundation -I"$1" -o "$1/t" "$W/t.m" || return 9; "$1/t"; }
site() { /usr/bin/grep -q 'notify_register_dispatch("com.besiktasliseba.brightnesskeytweak/removing", &removingToken, dispatch_get_main_queue(), ^(int t) { GiveBackAutoBrightness(); });' "$1/brightnesskey/BrightnessKey.x" && fn "$1/macsettings/sshtoggled/main.m" 'static void Uninstall(void) {' | awk '/brightnesskeytweak\/removing/{a=1} a&&/usleep\(800000\)/{b=1} END{exit !b}'; }
go "$W/real" "$R" || bad=1; if site "$R"; then echo "PASS  a removal: the Magic Keyboard gets its automatic brightness back while our code still runs"; else echo "FAIL  nobody gives the Magic Keyboard its automatic brightness back at a removal"; bad=1; fi
[ -n "$TREE" ] && exit $bad; n=0
broke() { n=$((n+1)); local d="$W/b$n" f; for f in statusbar/MSBDNativeWindowFinder.m statusbar/MSBDStageManager.x dock/Downloads.m common/SettingsRoot.h; do mkdir -p "$d/tree/${f%/*}"; cp "$R/$f" "$d/tree/$f"; done
  A="$3" B="$4" perl -0pi -e 's/\Q$ENV{A}\E/$ENV{B}/' "$d/tree/$2"; cmp -s "$R/$2" "$d/tree/$2" && { echo "FAIL  broken copy ($1): its line is not there"; bad=1; return; }
  go "$d" "$d/tree" > "$d/log" 2>&1; local r=$?; if [ $r = 1 ] && grep -q '^FAIL' "$d/log"; then echo "PASS  caught: $1"; else echo "FAIL  not caught ($r): $1"; bad=1; fi; }
if [ $bad = 0 ]; then
broke "Finder looks once" statusbar/MSBDNativeWindowFinder.m 'if (!found && (triedAt <= 0 || fabs(now - triedAt) >= 30.0)) {' 'if (!found && triedAt <= 0) {'
broke "On My iPad stays Read Only until the next respring" statusbar/MSBDNativeWindowFinder.m 'if (!mine) return a;' 'if (!mine) { roots = a; return a; }'
broke "the Dock looks once" dock/Downloads.m 'if (!found && (triedAt <= 0 || fabs(now - triedAt) >= 30.0)) {' 'if (!found && triedAt <= 0) {'
broke "it is looked for at every step" dock/Downloads.m 'if (!found && (triedAt <= 0 || fabs(now - triedAt) >= 30.0)) {' 'if (!found) {'
broke "General, until Settings was opened" common/SettingsRoot.h ' || (in == -1 && MSBD_SIDEBAR18_SHIPPED)' ''
broke "a refusal leaves the note" statusbar/MSBDStageManager.x 'if (step == DMSMOnDeclined || step == DMSMOnUserOff) {' 'if (step == DMSMOnUserOff) {'
fi
exit $bad
