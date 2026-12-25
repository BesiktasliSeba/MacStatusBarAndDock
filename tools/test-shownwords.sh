#!/bin/bash
# test-shownwords.sh: our own words apart from what the code goes by (556, before any translation). A window's alert was known by its button "OK", a
# menu row, a sidebar place, a window's app and a deleted file by their English words: one translation and they were not found. Now by identifiers,
# numbers and fixed keys (common/ShownWords.h). (1) the rules on real data (test-shownwords.m): what a user of 1.9.4 has stored reads and is written
# as before; (2) the same with the shown colour words changed: nothing stored changes; (3) copies made to fail; (4) no place goes by a shown word.
# FEATURE: finder, notes, menubar
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/shownwords.XXXXXX") || exit 1; trap 'rm -rf "${W:?}"' EXIT
fails=0; ok() { echo "PASS  $1"; }; bad() { echo "FAIL  $1"; fails=$((fails + 1)); }
tree() { mkdir -p "$1/common" "$1/spotlight" && cp ../common/*.h "$1/common/" && cp ../spotlight/MacSpotlightMatch.h "$1/spotlight/"; }
build() { clang -O1 -fobjc-arc -Wall -Wno-unused-function $2 -framework Foundation -framework CoreGraphics -I"$1" -o "$1/t" test-shownwords.m 2> "$1/cc.txt"; }
tree "$W/new"
if build "$W/new" && [ ! -s "$W/new/cc.txt" ]; then "$W/new/t" && ok "the rules, and what 1.9.4 stored" || bad "the rules"; else cat "$W/new/cc.txt"; bad "the rules did not build without a warning"; fi
mut() {   # $1 what, $2 file, $3 sed, $4 what it must do: 1 fail, 0 pass; $5 a flag
  local m="$W/m$n"; tree "$m"; sed "$3" "../$2" > "$m/$2"
  cmp -s "$m/$2" "../$2" && { bad "$1 (the line was not found)"; return; }
  build "$m" $5 || { cat "$m/cc.txt"; bad "$1 (did not build)"; return; }
  "$m/t" > "$m/out.txt"; [ $? = "$4" ] && ok "$1" || { grep '^FAIL' "$m/out.txt" | head -3; bad "$1 (ended otherwise)"; }
}
# (three copies at a time: each has a folder and an output of its own, shown in order)
n=0; par() { n=$((n + 1)); ( mut "$@" ) > "$W/par$n" 2>&1 & [ $((n % 3)) != 0 ] || wait; }
all() { wait; for ((i = 1; i <= n; i++)); do cat "$W/par$i"; done; fails=$((fails + $(cat "$W"/par[0-9]* | grep -c '^FAIL'))); }
par "the shown colour words changed: nothing stored changes" common/StickyNotes.h 's/{ return MSBDStickyColorName(i); }/{ return i ? @"\\u84dd\\u8272" : @"\\u9ec4\\u8272"; }/' 0 -DSHOWN_CHANGED
par "made to fail: the colour table itself translated" common/StickyNotes.h 's/{ "Blue", 0x/{ "Mavi", 0x/' 1
par "made to fail: the Desktop folder's name translated" common/ShownWords.h 's/kMSBDFolderDesktop   @"Desktop"/kMSBDFolderDesktop   @"Masa"/' 1
par "made to fail: a menu's key translated" common/AppMenuRules.h 's/#define kMSBDAppMenuFile      @"File"/#define kMSBDAppMenuFile      @"Datei"/' 1
par "made to fail: the Calculator's modes by title only" common/AppMenuRules.h 's/if (\[action isEqualToString:@"kbdView:"\]) return kMSBDAppMenuView;/;/' 1
par "made to fail: only a dot ends a sentence" common/ShownWords.h 's/@"\.\\u3002[^"]*"/@"."/' 1
par "made to fail: a search only at a word's start" common/ShownWords.h 's/ || (MSBDAWSpaceless(typed) \&\& .*$/;/' 1
par "made to fail: a search anywhere in every script" common/ShownWords.h 's/(MSBDAWSpaceless(typed) \&\& /(1 \&\& /' 1
par "made to fail: a format that is all value takes every row" common/ShownWords.h 's/if (!a\.length \&\& !b\.length) return NO;/;/' 1
all

# ---- (4) the places ----
no() { local w=$1 p=$2; shift 2; [ "$(cat "$@" | grep -cE -- "$p")" = 0 ] && ok "$w" || bad "$w"; }
site() { [ "$(grep -cF -- "$3" "$2")" -ge "${4:-1}" ] && ok "$1" || bad "$1"; }
S=../statusbar; F=$S/MSBDNativeWindowFinder.m; N=$S/MSBDDesktopNotes.m
no "alerts: none is known by its OK, none is given one" 'isEqualToString:@"OK"|action:@"OK"|LooseSheet\([^;]*@"OK"' $S/*.m $S/*.x $S/*.h
site "... the window's alert says OK by itself" $F '[ok setTitle:action.length ? action : @"OK"'
no "a row of our menus is not known by its title" '\.title isEqualToString:@"(Rename|Edit Home Screen|Force Quit)"' $S/*.h $S/*.m $S/*.x ../macsettings/*.x ../forcequitmenu/*.x
site "... Rename and Edit Home Screen: made with their identifiers" $N 'identifier:kMSBDRowNoteRename'; site "... (2)" $N 'identifier:kMSBDRowEditHome'
site "... and found by them on a display" $S/MSBDDesktopDisplay.h 'MSBDMenuRowIs(r, kMSBDRow' 2
site "the Go menu leaves out two places by their ids" $S/MSBDAppMenusHost.x '[r[@"id"] isEqual:kMSBDPlaceTrash] || [r[@"id"] isEqual:kMSBDPlaceJailbreak]'
site "... which the sidebar gives them" $F '@"id": kMSBDPlace' 2
site "a dropped file's reasons: ours are constants" $F 'd.told = why.length && !DMFDWhyOfTheApp(why);'
site "a text window's file: deleted is a flag" $F 'if (!_gone || !_deleted) { [self dm_unwatch]; [self dm_markGone:YES]; }'
no "a colour's stored word is not what is drawn" '(actionWithTitle|stringByAppendingString):MSBDStickyColorName' $N
site "the Desktop folder by its one name" $F 'stringByAppendingPathComponent:kMSBDFolderDesktop]' 2
site "downloads' Documents folder by its one name" $S/MSBDDownloadPlace.m 'stringByAppendingPathComponent:kMSBDFolderDocuments]'
site "a card's app by its key, its name made from it" $S/MSBDMacSwitcher.m 'MSBDShownOwnApp([k substringFromIndex:7])' 2
site "the bar's name of our window" $S/MSBDBarLayout.x 'MSBDShownOwnApp((barTV ? nil : DMNativeActiveAppName()) ?: @"Finder")'
no "no plural made by adding an s in Finder's lines" '== 1 \? @"" : @"s"' $F $N
site "Force Quit: one word for the row, its red look and Add App to Folder" ../macsettings/AddToFolder.x 'isEqualToString:MSBDShownForceQuit()]'; site "... (2)" ../forcequitmenu/ForceQuitMenu.x '#define kForceQuitTitle MSBDShownForceQuit()'
site "App Size: made and known by one format" ../macsettings/AppSizeMenu.x 'MSBDMadeFrom(ASMTitleFormat(), self.title)'
site "the Updates tab: one word" ../appbridge/AppBridge.x 'MABUpdatesTabTitle()' 2
site "About's links: only where the name stands" $S/MSBDSystemMenus.m 'if (at.location != NSNotFound) [a addAttribute:NSLinkAttributeName'
site "VoiceOver: a GET capsule by its kind" $S/MSBDMenuWindow.x 'self.getBadge ? @"Get" : MSBDAXShortcutSpoken(self.hint)'
site "VoiceOver: On before the network's name by the row's kind" $S/MSBDControlCenterToday.x '(_on && _kind == kMSBDCCTRowWiFi ? '
site "the scrolling strip's labels by their titles' keys" $S/MSBDBarLayout.x 'm[i < slots.count ? slots[i] : l.text] = l;'
[ $fails = 0 ] && echo "test-shownwords: all passed" || echo "test-shownwords: $fails FAILED"
[ $fails = 0 ]
