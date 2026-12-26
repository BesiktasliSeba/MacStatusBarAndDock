#!/bin/bash
# test-switchturned.sh: a switch is turned while what it is about is under way (694): Save Downloads To while the sheet is open (the real MABDPGeckoNew,
# appbridge/DownloadPlaceBridge.m, on stand-ins), and by their lines: the Mac Status Bar line and its respring, Tab Key Toggles Mute while muted, the charge
# helper's fast timer while the tweak is off, a download source chosen on a display. Then a made-to-fail copy. TREE=<another tree>: the rows on that one.
cd "$(dirname "$0")" || exit 1
R=${TREE:-..}; B=$R/appbridge/DownloadPlaceBridge.m; W=$(mktemp -d) || exit 1; bad=0; trap 'rm -rf "${W:?}"' EXIT
cat > "$W/t.m" <<'EOM'
#import <Foundation/Foundation.h>
#define MABDPNote(...) (void)0
enum { MSBDSaveToDownloads, MSBDSaveToDesktop, MSBDSaveToAsk }; static int gMABDPMode; static NSDictionary *gMABDPChoice; static BOOL gMABDPStarting; static double gNow = 100; static double MABDPNow(void) { return gNow; }
static NSString *gWrote; static NSString *MABDPHome(void) { return @""; } static NSString *const kMSBDSaveToInDesktop = @"desktop"; static id MSBDSaveToRecord(NSString *i, NSString *w, id a, id b, double t) { return w; }
static id MABDPRecordOf(NSString *i, NSDictionary *c, NSString *asked) { return c[@"folder"]; } static void MSBDSaveToRecordWrite(NSString *h, id r) { gWrote = r; } static BOOL MSBDSaveToSameName(NSString *a, NSString *b) { return [a isEqual:b]; }
static NSMutableSet *gMABDPKnown; static BOOL gRead; static NSArray *MSBDSaveToRecordPaths(NSString *h) { return @[]; } static NSDictionary *MABDPGeckoList(BOOL always) { gRead = YES; return @{@"2": @{@"name": @"file", @"state": @"going"}}; }
static void MSBDSaveToRecordDrop(NSString *h, NSString *i) {} static void MABDPReady(NSString *i, NSString *f) {} static NSString *const kMSBDSaveToGeckoFolder = @"d";
#include "cut.inc"
static int bad; static void ok(const char *w, BOOL y) { printf("%s  %s\n", y ? "PASS" : "FAIL", w); if (!y) bad = 1; }
static NSString *lands(int mode, NSString *asked, double ago, BOOL starting) { gMABDPMode = mode; gWrote = nil; gMABDPStarting = starting; gMABDPChoice = asked ? @{@"c": @{@"folder": @"picked"}, @"name": asked, @"at": @(gNow - ago)} : nil; MABDPGeckoNew(@"1", @{@"name": @"file"}); return gWrote ?: @"downloads"; }
int main(void) { @autoreleasepool {
    ok("Downloads, Desktop, Ask answered: each as set", [lands(0, nil, 0, NO) isEqual:@"downloads"] && [lands(1, nil, 0, NO) isEqual:@"desktop"] && [lands(2, @"file", 1, NO) isEqual:@"picked"]);
    ok("the setting turned to Desktop while the sheet was open: the folder that was picked", [lands(1, @"file", 0, YES) isEqual:@"picked"] && !gMABDPChoice);
    ok("... turned to Downloads: noted the same way (at the end of the download the row counts, and SpringBoard says that the file stays: test-savetofolder)", [lands(0, @"file", 0, YES) isEqual:@"picked"]);
    gMABDPKnown = [NSMutableSet set]; gMABDPMode = MSBDSaveToDownloads; gWrote = nil; gMABDPStarting = YES; gMABDPChoice = @{@"c": @{@"folder": @"picked"}, @"name": @"file", @"at": @(gNow)}; MABDPGeckoLook();
    ok("... in Reynard and our web apps too, where nobody looks at the engine's list with Downloads: the list is read for that answer (682)", [gWrote isEqual:@"picked"] && !gMABDPChoice);
    gRead = NO; MABDPGeckoLook(); ok("... and not without one, as before", !gRead); gMABDPStarting = NO;
    ok("another file's answer, or one of long ago, is not taken for this one", [lands(1, @"other", 1, NO) isEqual:@"desktop"] && [lands(1, @"file", 60, NO) isEqual:@"desktop"] && [lands(0, @"file", 60, NO) isEqual:@"downloads"]);
    return bad; } }
EOM
go() { mkdir -p "$1"; { awk '/^static void MABDPGeckoNew\(/ {f=1} f {print} f && /^}/ {exit}' "$2"; awk '/^static void MABDPGeckoLook\(void\) \{/ {f=1} f {print} f && /^}/ {exit}' "$2"; } > "$1/cut.inc"; clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-value -framework Foundation -I"$1" -o "$1/t" "$W/t.m" || return 9; "$1/t"; }
go "$W/real" "$B" || bad=1
fn() { awk -v h="$2" 'index($0, h) == 1 && !/;$/ {f=1} f {print} f && /^}/ {exit}' "$1"; }
c() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; bad=1; fi; }
S=$R/macsettings/sshtoggled/main.m; L=$R/common/LineSwitch.h
c "Mac Status Bar switched off, Respring Now: it waits until the root helper has given everything back" "fn $L 'static void MSBDSetLine(' | awk '/uint64_t asked = .*MSBDEnginesNow\\(\\) : 0;/ {a=NR} /MSBDChoicySetLine\\(line, on\\);/ {b=NR} /for \\(int i = 0; asked && i < 30 && !MSBDEnginesDoneSince\\(asked\\); i\\+\\+\\)/ {c=NR} /MSBDRespring\\(\\); \\}\\);/ {d=NR} END {exit !(a && b > a && c > b && d > c)}'"
c "... and that says so, at the end of it, from a time before it began" "for f in RestoreForOff PrepareForOn; do fn $S \"static void \$f(\" | awk '/uint64_t began = MSBDEnginesNow\\(\\);/ {a=NR} /GiveBackPointerAnimations|ApplyEngines\\(why\\)/ {b=NR} /MSBDEnginesSayDone\\(began\\);/ {c=NR} END {exit !(a == 2 && b > a && c > b)}' || exit 1; done"
c "Tab Key Toggles Mute switched off while muted: the sound comes back" "fn $R/tabmute/TabMute.x 'static void PublishSwitch(void) {' | grep -qF 'if (!enabled && gMuted) { gMuted = NO; SetSoundMuted(NO); }'"
c "the charge helper looks every minute only while the tweak runs" "grep -qF '    SetTimer((plugged && holdOn && in.running) || ' $R/chargehelper/main.m"
c "... and until a cut of ours that just ended is seen to be over, with a limit still set too (682)" "grep -qF '((!wantCharge || !in.running) && (lo.failed || (gOwnCutEnded > 0 && now - gOwnCutEnded < 30))));' $R/chargehelper/main.m"
c "what the engine's list has when a sheet is answered with Downloads set is not taken for the answered one" "fn $B 'static void MABDPGeckoAsk(' | grep -qF 'if (gMABDPMode == MSBDSaveToDownloads) MABDPGeckoBaseline(); else MABDPGeckoLook();'"
c "a rotation chosen for a display that is unplugged in that moment: the old one again, nobody is asked to keep it (705)" "fn $R/statusbar/TVTurn.h 'static void DMTVTurnGo(' | grep -qF 'if (then && gDMTurnTry) DMTVTurnUnsaid(@\"no display to turn\"); else if (then) then(); return; }'"
c "a download source chosen on a display is told like one chosen in Settings" "fn $R/dock/Downloads.m 'void MSBDDownloadsSetSource(' | awk '/CFPreferencesSynchronize/ {a=NR} /notify_post\\(MSBD_DL_SOURCES_NOTIFY\\);/ {b=NR} END {exit !(a && b > a)}'"
c "Mac Status Bar switched off in Choicy or iCleaner Pro: no dead Finder and Trash icons in the Dock (692)" "awk '/BOOL finderRuns = YES;/ {f=1} f && /access\\(\"\\/var\\/jb\\/var\\/lib\\/sshtoggled-engines\\/msb-off-restored\", F_OK\\) == 0\\) finderRuns = NO;/ {a=1} /gShowFinder = finder && finderRuns;/ {exit !a}' $R/dock/Dock.x"
c "a SpringBoard crash the guard acted on: one alert, whenever its report is written (692)" "awk '/if \\(\\[sum\\.procName isEqualToString:@\"SpringBoard\"\\]\\) \\{/ {f=NR} f && NR == f + 2 && /NSDictionary \\*guardRec = MSBDCrashRecord\\(\\);/ {a=1} /9\\.5 \\* NSEC_PER_SEC/ {b=1} END {exit !(a && b)}' $R/statusbar/MSBDCrashReporter.m"
if [ -z "$TREE" ]; then
  mkdir "$W/m"; perl -0pe 's/if \(!answered && gMABDPMode == MSBDSaveToDesktop\)/if (gMABDPMode == MSBDSaveToDesktop)/' "$B" > "$W/m/B"; cmp -s "$B" "$W/m/B" && { echo "FAIL  the copy did not change"; bad=1; }
  mkdir "$W/m2"; sed 's/ && !records && !gMABDPChoice) return;/ \&\& !records) return;/' "$B" > "$W/m2/B"; go "$W/m2" "$W/m2/B" | grep -q '^FAIL  ... in Reynard' && echo "PASS  made to fail: the engine's list is not read (682)" || { echo "FAIL  not noticed: the engine's list is not read"; bad=1; }
  go "$W/m" "$W/m/B" | grep -q '^FAIL  the setting turned to Desktop' && echo "PASS  made to fail: the setting of now goes first (up to 1.9.5.2)" || { echo "FAIL  not noticed: the setting of now goes first"; bad=1; }
fi
[ $bad = 0 ] && echo "PASS  test-switchturned" || echo "FAIL  test-switchturned"; exit $bad
