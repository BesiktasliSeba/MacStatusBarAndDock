#!/bin/bash
# test-applewords.sh: an iPad that is not in English (556, 1.9.5). Places that knew a command, a row, a button or a name of Apple's by its English
# word found nothing in another language: app menus put every command under Actions and could show one that deletes without its app's question, the
# Dock's rows on iPadOS 15 kept "& Dock", the Modifier Keys link did nothing, the Lock Screen showed "iPad de X" as the user's name. Now by Apple's
# identifiers, or by Apple's own word in the iPad's language. (1) the rules (common/AppleWords.h, AppMenuRules.h, MacLockScreen.h) with Apple's real
# words in six languages (applewords-data.h), English as 1.9.4 had it (applewords-en194.h); (2) the same rows on the old rules: they must fail, and
# not one English row; (3) the app's half (appbridge/AppMenus.h) on the real UIKit in an app that has Chinese, Turkish and English; (4) the eject
# helper's busy answer by its code; (5) copies made to fail; (6) the places that use the rules.
# FEATURE: menubar, settings, lockscreen
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/applewords.XXXXXX") || exit 1; trap 'rm -rf "${W:?}"' EXIT
fails=0; ok() { echo "PASS  $1"; }; bad() { echo "FAIL  $1"; fails=$((fails + 1)); }
CF="-O1 -fobjc-arc -Wall -Wno-unused-function -Werror=implicit-function-declaration -framework Foundation -framework CoreGraphics"
build() { clang $CF $3 -I"$1" -I. -o "$1/$2" test-applewords.m 2> "$1/cc.txt"; }   # $1 dir with the headers, $2 name, $3 a flag
heads() { mkdir -p "$1" && cp ../common/*.h "$1/"; }

# ---- (1) the rules ----
heads "$W/new"
if build "$W/new" t && [ ! -s "$W/new/cc.txt" ]; then "$W/new/t"; [ $? = 0 ] && ok "the rules, in six languages" || bad "the rules"; else cat "$W/new/cc.txt"; bad "the rules did not build without a warning"; fi
# ---- (2) the old rules ----
heads "$W/old"
if build "$W/old" t -DOLD_RULES; then
  "$W/old/t" > "$W/old/out.txt"; n=$(grep -c '^FAIL' "$W/old/out.txt"); e=$(grep -c '^FAIL  \(English\|en:\|en \)' "$W/old/out.txt")
  [ "$n" -ge 100 ] && [ "$e" = 0 ] && ok "1.9.4's rules fail $n of the same rows, none of the English ones" || bad "1.9.4's rules: $n rows fail, $e English ones"
else cat "$W/old/cc.txt"; bad "the old rules did not build"; fi

# ---- (3) the app's half on the real UIKit ----
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk); FW="$SDK/System/iOSSupport/System/Library/Frameworks"
fnst() { awk -v n="$2(" 'index($0, "static ") == 1 && index($0, n) {f=1} f {print} f && /^[}]/ {exit}' "$1"; }   # a static function by its name
AM=../appbridge/AppMenus.h; A="$W/T.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
for l in en zh-Hans tr; do mkdir -p "$A/Resources/$l.lproj"; echo '"x" = "x";' > "$A/Resources/$l.lproj/Localizable.strings"; done
cat > "$A/Info.plist" <<'P'
<?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict><key>CFBundleIdentifier</key><string>test.applewords</string><key>CFBundleExecutable</key><string>T</string><key>CFBundlePackageType</key><string>APPL</string><key>CFBundleDevelopmentRegion</key><string>en</string></dict></plist>
P
{ echo '#import <UIKit/UIKit.h>'; echo '#include "AppMenuRules.h"'; fnst $AM 'MABAppleWord'; fnst $AM 'MABMenuAppleWords'; cat <<'M'
int main(void) { @autoreleasepool {
    NSDictionary *w = MABMenuAppleWords();
    printf("%s|%s|%s|%s|%s|%d\n", w ? "words" : "none", (MABAppleWord(@"Delete") ?: @"-").UTF8String, (MABAppleWord(@"no such key 556") ?: @"-").UTF8String,
           MSBDAppMenuDestructiveIn(w, @"x:", MABAppleWord(@"Delete") ?: @"Delete") ? "deletes" : "no", MSBDAppMenuOursHasIn(w, MABAppleWord(@"Undo") ?: @"Undo") ? "ours" : "no", (int)[w[@"delete"] count]);
} return 0; }
M
} > "$W/app.m"
if [ -d "$FW/UIKit.framework" ] && clang -target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -L"$SDK/System/iOSSupport/usr/lib" -fobjc-arc -Wall -Wno-unused-function \
     -I../common -framework UIKit -o "$A/MacOS/T" "$W/app.m" 2> "$W/app-cc.txt"; then
  want() { got=$("$A/MacOS/T" -AppleLanguages "($1)" 2>/dev/null); case "$got" in $2) ok "an app in $1 on the real UIKit: $got";; *) bad "an app in $1 on the real UIKit: '$got', wanted $2";; esac; }
  want zh-Hans 'words|删除|-|deletes|ours|[1-9]'; want tr 'words|Sil|-|deletes|ours|[1-9]'; want en 'none|-|-|deletes|ours|0'; want ja 'none|-|-|deletes|ours|0'   # (ja: the app has no Japanese, so it shows English)
else cat "$W/app-cc.txt"; bad "the app's half did not build"; fi

# ---- (4) the eject helper: "in use" by its code, the text in another language ----
busy() {   # $1 the helper's source, $2 name
  { echo '#import <Foundation/Foundation.h>'; echo '#include "DAEject.h"'; fnst "$1" 'BusyError'; cat <<'M'
int main(void) { NSDictionary *zh = @{NSLocalizedDescriptionKey: @"未能推出磁盘。"}; int bad = 0;
    int codes[] = {16, (int)0xF8DA0002, (int)0xF8DA0004, 0xC010};
    for (int i = 0; i < 4; i++) { NSError *in = [NSError errorWithDomain:@"DADomain" code:codes[i] userInfo:zh]; if (!BusyError(in)) bad++;
        if (!BusyError([NSError errorWithDomain:@"SKErrorDomain" code:120 userInfo:@{NSLocalizedDescriptionKey: @"x", NSUnderlyingErrorKey: in}])) bad++; }
    if (BusyError([NSError errorWithDomain:@"DADomain" code:(int)0xF8DA0001 userInfo:zh]) || BusyError(nil)) bad++;
    if (!BusyError([NSError errorWithDomain:@"x" code:1 userInfo:@{NSLocalizedDescriptionKey: @"Resource busy"}])) bad++;
    return bad ? 1 : 0; }
M
  } > "$W/$2.m"; clang -fobjc-arc -Wall -Wno-unused-function -I../common -I../ejecthelper -framework Foundation -framework DiskArbitration -o "$W/$2" "$W/$2.m" 2> "$W/$2-cc.txt" || { cat "$W/$2-cc.txt"; return 99; }; "$W/$2"; }
busy ../ejecthelper/main.m busy; r=$?; [ $r = 0 ] && ok "a drive in use is known by its code, not its text" || bad "a drive in use by its code (rc $r)"
sed 's/ || MSBDDABusyStatus((int32_t)x\.code)//' ../ejecthelper/main.m > "$W/m.m"; cmp -s "$W/m.m" ../ejecthelper/main.m && bad "made to fail: the busy line was not found"
busy "$W/m.m" busybad; r=$?; [ $r = 1 ] && ok "made to fail: without the code (caught)" || bad "made to fail: without the code (rc $r, wanted 1)"

# ---- (5) copies made to fail ----
mut() {   # $1 what, $2 header, $3 sed
  local d="$W/mut$n"; heads "$d"; sed "$3" "../common/$2" > "$d/$2"
  cmp -s "$d/$2" "../common/$2" && { bad "made to fail: $1 (the line was not found)"; return; }
  build "$d" t || { cat "$d/cc.txt"; bad "made to fail: $1 (did not build)"; return; }
  "$d/t" > "$d/out.txt"; [ $? = 1 ] && ok "made to fail: $1 (caught, $(grep -c '^FAIL' "$d/out.txt") rows)" || bad "made to fail: $1 (NOT caught)"
}
# (three copies at a time: each has a folder and an output of its own, shown in order)
n=0; par() { n=$((n + 1)); ( mut "$@" ) > "$W/par$n" 2>&1 & [ $((n % 3)) != 0 ] || wait; }
all() { wait; for ((i = 1; i <= n; i++)); do cat "$W/par$i"; done; fails=$((fails + $(cat "$W"/par[0-9]* | grep -c '^FAIL'))); }
R=AppMenuRules.h; P=AppleWords.h
par "no menu by the action's name" $R 's/MSBDAppMenuCurated(bundle, action, byName) ?: MSBDAppMenuForTitle(byName) ?: //'
par "no menu by the shortcut" $R 's/ ?: MSBDAppMenuForHint(hint);/;/'
par "Safari's own menus not known" $R 's/MSBDAppMenuForMenuID(menuID) ?: MSBDAppMenuForSafariMenuID(bundle, menuID);/MSBDAppMenuForMenuID(menuID);/'
par "Bold by the word toggle" $R 's/containsObject:action ?: @""\]) return kMSBDAppMenuFormat;/containsObject:@""]) return kMSBDAppMenuFormat;/'
par "a deleting command by its action only" $R 's/for (NSString \*w in words\[k\]) if (MSBDAWStartsOrEnds(title, w)) return YES;$/;/'
par "a deleting command by its title only" $R 's/if (MSBDAMHas(MSBDAppMenuActionWords(action)/if (0 \&\& MSBDAMHas(MSBDAppMenuActionWords(action)/'
par "Edit rows twice" $R 's/if (\[MSBDAWBare(title) isEqualToString:MSBDAWBare(w)\]) return YES;/;/'
par "English takes the new way" $R 's/if (!words) return MSBDAppMenuFor(bundle, menuID, action, title);/;/'
par "a part of a word is the word" $P 's/if (i >= s.length || /if (1 || /; s/return i >= s.length || /return 1 || /'
par "Shared with You is Share in Chinese" $P 's/return MSBDAWSpaceless(w) ? \[MSBDAWBare(label) isEqualToString:w\] : /return /'
par "Clear Search is Search" $P 's/for (NSString \*w in not_) if/for (NSString *w in not_) if (0) if/'
par "Modifier Keys by the name only" $P 's/return \[detailClass isEqualToString:@"TIHardwareKeyboardModifierRemapController"\] || /return /'
par "the Home Screen's name on 16 too" $P 's/if (osMajor != 15 || !homeWord.length/if (!homeWord.length/; s/^static inline NSString \*MSBDAWHomeScreenName(NSString \*shown, NSInteger osMajor, NSString \*homeWord) {/&  if (!homeWord \&\& osMajor == 16) homeWord = @"x";/'
par "a model is a name" $P 's/if (\[@\[@"pro", @"air", @"mini"\] containsObject:first\]) continue;/;/'
par "a number is a name" $P 's/\.location == NSNotFound) continue;   \/\/ (a number)/.location == 556) continue;/'
par "hasPrefix: of nothing" $P 's/(f\[0\]\.length \&\& !\[d hasPrefix:f\[0\]\])/![d hasPrefix:f[0]]/'
par "an English iPad's name read in the second language" MacLockScreen.h 's/if (!MSBDAWEnglish(languages\.firstObject)) for/for/'
all

# ---- (6) the places ----
B=../appbridge/AppBridge.x; K=../macsettings/KeyboardSettings.x; D=../dock/dockmagnificationsettings/DockSettingsRow.x
site() { [ "$(grep -cF -- "$3" "$2")" -ge "${4:-1}" ] && ok "$1" || bad "$1"; }
site "app menus: every command sorted by the app's language" $AM 'MSBDAppMenuForIn(words, bundle, f.topID, NSStringFromSelector(action), title, hint)' 2
[ "$(grep -cE 'MSBDAppMenu(For|Destructive|OursHas)\(' $AM)" = 0 ] && ok "app menus: no English-only rule left at a call" || bad "app menus: an English-only rule is still called"
site "Share and Print buttons: Apple's word beside the English one" $B 'MABLabelIsAppleWord(label, ' 2
[ "$(grep -c 'MSBDEditLabelMatchesFind(' $B)" = 1 ] && ok "Find buttons: one place reads a name" || bad "Find buttons: a place reads the English word alone"
site "Modifier Keys: the row's page is asked" $K 'MSBDAWModifierKeysRow([sp name], [sp respondsToSelector:@selector(detailControllerClass)]'
site "the Dock's row and page on iPadOS 15" $D 'DMHomeScreenName(' 3
site "the Lock Screen's name" ../macsettings/MacLockScreen.x 'MLShownNameIn(&gS, [UIDevice currentDevice].name, [NSLocale preferredLanguages])'
site "the name in our Lock Screen page" ../statusbar/macstatusbarprefs/MSBMacLockScreenController.m 'MLAutomaticNameIn([UIDevice currentDevice].name, [NSLocale preferredLanguages])'
[ "$(cat ../common/AppleWords.h test-applewords.m | grep -c $'\xe2\x80\x94')" = 0 ] && ok "no em dash in the new files" || bad "an em dash in the new files"
[ $fails = 0 ] && echo "test-applewords: all passed" || echo "test-applewords: $fails FAILED"
[ $fails = 0 ]
