#!/bin/bash
# test-settingswords.sh: Settings, the crash guard and root's helpers go by ids, not by shown texts (556, before any translation). A group was found
# by its title, a footer was cut at English words, a button came and went with a word in an error's sentence. (1) the rules on the files of 1.9.4
# (test-settingswords.m); (2) the same with shown words changed: the files and the report stay English; (3) copies made to fail; (4) the places.
# FEATURE: settings, crashguard, webapps
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/settingswords.XXXXXX") || exit 1; trap 'rm -rf "${W:?}"' EXIT
fails=0; ok() { echo "PASS  $1"; }; bad() { echo "FAIL  $1"; fails=$((fails + 1)); }
P=../statusbar/macstatusbarprefs
make_one() {   # $1 the tree's folder, $2 a flag
  clang -O1 -fobjc-arc -Wall -Wno-unused-function $2 -DMSBD_GUARD_RECORD="\"$1/record.txt\"" -framework Foundation -lz -I"$1/common" -o "$1/t" "$1/tools/t.m" 2> "$1/cc.txt"; }
tree() { mkdir -p "$1/common" "$1/tools" && cp ../common/*.h "$1/common/" && cp test-settingswords.m "$1/tools/t.m"; }
tree "$W/new"
if make_one "$W/new" && [ ! -s "$W/new/cc.txt" ]; then "$W/new/t" && ok "the rules, on the files 1.9.4 wrote" || bad "the rules"; else head -20 "$W/new/cc.txt"; bad "the rules did not build without a warning"; fi
mut() {   # $1 what, $2 header, $3 sed, $4 how it must end: 0 pass, 1 fail; $5 a flag
  local m="$W/m$6"; tree "$m"; sed "$3" "../common/$2" > "$m/common/$2"
  cmp -s "$m/common/$2" "../common/$2" && { bad "$1 (the line was not found)"; return; }
  make_one "$m" $5 || { head -5 "$m/cc.txt"; bad "$1 (did not build)"; return; }
  "$m/t" > "$m/out.txt"; [ $? = "$4" ] && ok "$1" || { grep -A2 '^FAIL' "$m/out.txt" | head -6; bad "$1 (ended otherwise)"; }
}
# (three copies at a time: each has a folder and an output of its own, shown in order)
n=0; par() { n=$((n + 1)); ( mut "$@" ) > "$W/par$n" 2>&1 & [ $((n % 3)) != 0 ] || wait; }
all() { wait; for ((i = 1; i <= n; i++)); do cat "$W/par$i"; done; fails=$((fails + $(cat "$W"/par[0-9]* | grep -c '^FAIL'))); }
par "shown words changed: files and report stay English, the pages change" ShownWords.h \
  's/what, NSString \*stored) { (void)ident; (void)what; return stored; }/what, NSString *stored) { return [ident hasSuffix:@" macBanners"] \&\& [what isEqualToString:@"title"] ? @"横幅" : stored; }/; s/(NSString \*english) { return TXFILLED(english); }/(NSString *english) { return [english isEqualToString:@"No room."] ? @"没有空间。" : english; }/' 0 -DSHOWN_CHANGED 1
par "made to fail: the off alert's sentence written in another language" ShownWords.h 's/#define kMSBDOffAlertFormat @"MacStatusBar is switched off in %@\./#define kMSBDOffAlertFormat @"MacStatusBar ist aus in %@./' 1 "" 2
par "made to fail: the reload reasons as stored" MemoryMonitorModel.h 's/return now ?: (/return (/' 1 "" 3
par "made to fail: the library's mark translated" CauseMark.h 's/(that class is in /(diese Klasse ist in /' 1 "" 6
par "made to fail: only a dot ends a cause" ShownWords.h 's/InString:@"\.[^"]*"\]/InString:@"."]/' 1 "" 7
par "made to fail: an app's name taken for our word" StorageItems.h 's/return kind == kMSBDSIJailbreak || kind == kMSBDSITweaks ||/return kind == kMSBDSIAppFolder || kind == kMSBDSIJailbreak || kind == kMSBDSITweaks ||/' 1 "" 8
par "made to fail: Settings' search only from a word's beginning" TweakIndex.h 's/MSBDAWSpaceless(w) ? w : //' 1 "" 9
par "made to fail: ... anywhere in every script" TweakIndex.h 's/MSBDAWSpaceless(w) ? w : \[@" " stringByAppendingString:w\]/w/' 1 "" 10
par "made to fail: the report with shown words" CrashExplain.h 's/MSBDGuardSwitchTitlesAs(record, 1, NO)/MSBDGuardSwitchTitlesAs(record, 1, YES)/; s/what, NSString \*stored/&/' 0 "" 11   # (in English the two are one: caught by the next)
all
cp "$W/m1/common/ShownWords.h" "$W/m11/common/ShownWords.h" && make_one "$W/m11" -DSHOWN_CHANGED && { "$W/m11/t" > "$W/m11/out.txt" && bad "... caught once a shown word differs" || ok "... caught once a shown word differs"; }

# ---- (4) the places ----
no() { local w=$1 p=$2; shift 2; [ "$(cat "$@" | grep -cE -- "$p")" = 0 ] && ok "$w" || bad "$w"; }
site() { [ "$(grep -cF -- "$3" "$2")" -ge "${4:-1}" ] && ok "$1" || bad "$1"; }
site "the Dock page finds its App Library group by its id" ../dock/dockmagnificationprefs/DMRootListController.m '![g.identifier isEqual:@"APP_LIBRARY_GROUP"]'
no "no page finds a row or a section by its title" '\.name isEqualToString:@"|_titles\[[a-z]+\] isEqualToString:@"' ../dock/dockmagnificationprefs/*.m $P/*.m
site "Desktop Picture: the folder's text by what the section holds" $P/MSBWallpaperController.m '[_sections[s].lastObject[@"kind"] isEqual:@"add"]'
site "the Go menu's terminal: its own name only when it differs from the row" $P/MSBGoAppsController.m '![_names[_terminal] isEqual:_names[kGATerminal]]'
site "Why Did an App Reload?: words by the code" $P/MSBOptimizePerformanceController.m 'MSBDJetsamShownReason(j)' 2
site "Download Again: by the state, not a word" $P/MSBWebAppsController.m '*changed = [st[@"phase"] isEqual:@"failed"];'
site "the Modifier Keys link: on the words the hint was made with" ../macsettings/KeyboardSettings.x '[text rangeOfString:modifierKeys options:NSBackwardsSearch]'
site "... and none where they do not stand" ../macsettings/KeyboardSettings.x 'if (r.location != NSNotFound && linkTarget) {'
site "Battery's Sleep Guard Off: by the helper's constant" ../macsettings/BatteryUse.x 'isEqualToString:@MSBD_SG_WHY_OFF]'
site "root writes the off alert from the shared sentence" ../macsettings/sshtoggled/main.m 'stringWithFormat:kMSBDOffAlertFormat, how]'; site "... SpringBoard shows it through one function" ../common/OffAlert.h 'MSBDPresentMacStatusBarOffAlert(MSBDShownOffAlert(msg), 0);'
site "iPad Storage: our names through one function, an app's as it is" ../macsettings/StorageItems.x 'MSBDSIOwnName(kind.intValue) ? MSBDShownHelperText(name) : name'
site "the web app tool's answers through one function" $P/MSBWebAppsController.m 'return MSBDShownHelperText([line hasPrefix:@"error: "] ? [line substringFromIndex:7] : line);'
site "... on the Home Screen" ../statusbar/MSBDWebAppHome.m 'MSBDShownHelperText(' 2; site "... iCleaner's in Finder" ../statusbar/MSBDNativeWindowFinder.m '? 2 : 3, MSBDShownHelperText(err), NO);'
no "no helper of root's asks for a shown word" 'MSBDShown' ../macsettings/sshtoggled/main.m ../macsettings/sshtoggled/StorageMeasure.h ../webapps/helper/main.m
python3 -I - "$P/Resources" <<'PY' && ok "the Lock Screen's and Finder's footers: whole texts in the plists, English word for word 1.9.4's" || bad "the footers in the plists"
import plistlib, sys
def g(f, i): return [x for x in plistlib.load(open(sys.argv[1] + '/' + f, 'rb'))['items'] if x.get('id') == i][0]
l = g('MacLockScreen.plist', 'MLS_CARDS_GROUP'); f = g('Desktop.plist', 'FINDER_GROUP')
short = "Notifications, Now Playing and Live Activities get the Mac's card look, in iPadOS's own places."
full = short + " Group Notifications by App shows each app's icon with its count; tap an icon to view that app's notifications, tap again to hide them, or touch and hold to clear."
sys.exit(0 if l['footerTextNoGroups'] == short and l['footerText'] == full and 'Install' not in f['footerText'] and f['installAnywayText'].startswith('Install Anyway: ') else 1)
PY
[ $fails = 0 ] && echo "test-settingswords: all passed" || echo "test-settingswords: $fails FAILED"
[ $fails = 0 ]
