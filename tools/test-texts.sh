#!/bin/bash
# test-texts.sh: the translated texts of our Settings pages (common/Texts.h, texts/zh-Hans.tsv, tools/make-texts.py). (1) every text the pages ask for
# has a line, none is handed out bare, none is stored (texts-check.py); (2) the build tool: the same bytes each time, and what it refuses; (3) the lookup
# in English, in Chinese, with a missing and a broken table, and with damaged ones, and (3b) the crash
# guard's words beside it (test-textsnotes.m); (4) copies made to fail; (5) off: no lookup in the code.
# FEATURE: settings, texts
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/texts.XXXXXX") || exit 1; trap 'rm -rf "${W:?}"' EXIT
fails=0; ok() { echo "PASS  $1"; }; bad() { echo "FAIL  $1"; fails=$((fails + 1)); }
yes() { local w=$1; shift; "$@" > "$W/o" 2>&1 && ok "$w" || { head -12 "$W/o"; bad "$w"; }; }
no() { local w=$1 p=$2; shift 2; if "$@" > "$W/o" 2>&1; then bad "$w (it passed)"; elif grep -qE -- "$p" "$W/o"; then ok "$w"; else tail -4 "$W/o"; bad "$w (for another reason)"; fi; }

# ---- (1) the texts and the code ----
yes "every text the pages ask for has its line; none bare, none stored" python3 -I texts-check.py ..
copy() { mkdir -p "$1/common" "$1/texts" "$1/statusbar" "$1/dock" "$1/macsettings"; cp ../common/*.h "$1/common/"; cp ../texts/* "$1/texts/"; cp -R ../statusbar/macstatusbarprefs ../statusbar/macstatusbarsettings "$1/statusbar/"; cp ../statusbar/Makefile "$1/statusbar/"; cp -R ../dock/dockmagnificationprefs ../dock/dockmagnificationsettings "$1/dock/"; cp ../macsettings/*.x ../macsettings/*.m ../macsettings/*.h ../macsettings/Makefile "$1/macsettings/"; }
C="$W/copy"; copy "$C"
plant() {   # $1 what, $2 the word it must say, $3 file, $4 sed
  cp "$C/$3" "$W/keep"; sed "$4" "$W/keep" > "$C/$3"
  if cmp -s "$C/$3" "$W/keep"; then bad "$1 (the line was not found)"; else no "$1" "^$2" python3 -I texts-check.py "$C"; fi; cp "$W/keep" "$C/$3"; }
plant "made to fail: a sentence changed, its line not" "NO LINE" macsettings/PointerSettings.x 's/Virtual Mac draws its own pointer\./Virtual Mac draws a pointer of its own./'
plant "made to fail: a new label in a plist" "NO LINE" statusbar/macstatusbarprefs/Resources/Root.plist 's/<string>Show Seconds</<string>Show the Seconds</'
plant "made to fail: a row without TX" "BARE" statusbar/macstatusbarprefs/MSBAppSizesController.m 's/preferenceSpecifierNamed:TX(@"Remove App")/preferenceSpecifierNamed:@"Remove App"/'
plant "made to fail: a translated name into the crash guard's record" "STORED" statusbar/macstatusbarprefs/MSBRootListController.m 's/@"Banner Style", before/TX(@"Banner Style"), before/'
plant "made to fail: a row whose translation belongs to another English text" "TWO NAMES" statusbar/macstatusbarsettings/StatusBarSettingsRow.x 's/^    TXKEEPNAME(row, @"Web Apps");/    /'
plant "made to fail: the lookup in a part of SpringBoard" "ELSEWHERE" statusbar/Makefile 's/^\(MacStatusBarCore_CFLAGS = .*\)$/\1 $(MSBD_TEXTS_CFLAGS)/'

# ---- (2) the build tool ----
T="$W/tables"; yes "the tables are made" python3 -I make-texts.py "$T" zh-Hans
python3 -I make-texts.py "$W/again" zh-Hans > /dev/null; cmp -s "$T/zh-Hans.plist" "$W/again/zh-Hans.plist" && ok "the same input, the same bytes" || bad "the same input gives other bytes"
S="$W/src"; mkdir -p "$S"
R() { local w=$1 p=$2 s=$3; sed "$s" ../texts/zh-Hans.tsv > "$S/zh-Hans.tsv"; if cmp -s "$S/zh-Hans.tsv" ../texts/zh-Hans.tsv; then bad "$w (the line was not found)"; return; fi
  if MSBD_TEXTS_SOURCE="$S" python3 -I make-texts.py "$W/refused" zh-Hans > "$W/o" 2>&1; then bad "$w (it passed)"; elif [ -e "$W/refused" ]; then bad "$w (something was written)"; elif grep -qE -- "$p" "$W/o"; then ok "$w"; else tail -3 "$W/o"; bad "$w (for another reason)"; fi; }
R "refused: a place left out" "is missing" 's/选中的引擎。%@ 运行时/选中的引擎。运行时/'
R "refused: a place of another kind" "is not in the English text" 's/%lu 个进程/%@ 个进程/'
R "refused: a cell too many" "needs 7" 's/	程序坞大小	/	程序坞	大小	/'
R "refused: the head of another language" "named for zh-Hans" '1s/(zh-Hans)/(zh)/'
R "refused: one text twice with two translations" "stands twice" "s/^\([a-z0-9]*\)	Dock Size	程序坞大小	\(.*\)\$/&\\
a2a2a2a	Dock Size	坞的大小	\2/"
awk -F '\t' 'BEGIN { OFS = "\t" } NR > 1 && $1 !~ /^#/ { $3 = "" } NR == 1 { sub(/zh-Hans/, "ja", $3) } { print }' ../texts/zh-Hans.tsv > "$S/ja.tsv"
MSBD_TEXTS_SOURCE="$S" python3 -I make-texts.py "$W/none" ja > "$W/o" 2>&1 && grep -q "no table" "$W/o" && [ ! -e "$W/none/ja.plist" ] && ok "a language without one translation: no table" || bad "a language without one translation"
awk -F '\t' 'BEGIN { OFS = "\t" } NR == 1 { sub(/zh-Hans/, "ru", $3) } { print }' ../texts/zh-Hans.tsv > "$S/ru.tsv"
MSBD_TEXTS_SOURCE="$S" python3 -I make-texts.py "$W/none" ru > "$W/o" 2>&1; [ $? = 1 ] && ok "a language whose count forms are not all there is refused" || bad "count forms of another language"

# ---- (3) the lookup ----
mkdir -p "$T/bad/dir.plist"
python3 -I - "$T/bad" <<'P'
import plistlib, sys
d = sys.argv[1] + "/"
def put(n, b): open(d + n + ".plist", "wb").write(b)
b = lambda o: plistlib.dumps(o, fmt=plistlib.FMT_BINARY)
good = {"format": 1, "language": "xx", "texts": {"a": "b"}}
put("empty", b""); put("half", b({"format": 1, "texts": {str(i): "text %d" % i for i in range(400)}})[:4000]); put("text", b"File = Datei\n"); put("array", b(["a"]))
put("format2", b(dict(good, format=2))); put("noformat", b({"texts": {"a": "b"}})); put("notexts", b({"format": 1, "texts": []})); put("big", b(dict(good, texts={"a": "x" * (5 << 20)})))
put("odd", b({"format": 1, "texts": {"a number": 5, "a list": ["x"], "too long": "x" * 5000, "%d wrong": "%@ falsch", "good": "gut"}}))
P
build() {   # $1 folder with common/, $2 the program, $3 flags
  clang -O1 -fobjc-arc -Wall -Wformat=2 -Wno-format-nonliteral -Wno-unused-function -DMSBD_TEXTS=1 "-DMSBD_TEXTS_DIR=@\"$T\"" $3 -framework Foundation -I"$1" -o "$2" "$1/tools/test-texts.m" "$1/tools/part2.m" 2> "$1/cc.txt"; }
lay() { mkdir -p "$1/common" "$1/tools"; cp ../common/Texts.h "$1/common/"; cp test-texts.m "$1/tools/"; { echo '#define PART2 1'; cat test-texts.m; } > "$1/tools/part2.m"; }
lay "$W/new"
if build "$W/new" "$W/t" && [ ! -s "$W/new/cc.txt" ]; then
  yes "in English" "$W/t" en -AppleLanguages '(en-US, zh-Hans-CN)'
  yes "in Chinese" "$W/t" zh -AppleLanguages '(zh-Hans-CN, en)'
  yes "in Traditional Chinese: English" "$W/t" en -AppleLanguages '(zh-Hant-TW, zh-Hans-CN)'
  yes "in a language without a table: English" "$W/t" en -AppleLanguages '(ru-RU, zh-Hans-CN)'
  # (Settings is a bundle with languages of its own, and a first language that it does not have goes on to the next one, or to its nearest script)
  A="$W/Settings.app/Contents"; mkdir -p "$A/MacOS"; for l in en en_GB fr zh_CN zh_HK zh_TW; do mkdir -p "$A/Resources/$l.lproj"; echo '"a" = "b";' > "$A/Resources/$l.lproj/Settings.strings"; done
  printf '<?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict><key>CFBundleIdentifier</key><string>local.test.texts</string><key>CFBundleExecutable</key><string>t</string><key>CFBundleDevelopmentRegion</key><string>en</string><key>CFBundlePackageType</key><string>APPL</string></dict></plist>' > "$A/Info.plist"; cp "$W/t" "$A/MacOS/t"
  for l in 'yue-Hans-CN, en' 'ug-CN, zh-Hans-CN' 'bo-CN, zh-Hans-CN, en' 'zh-Hans-CN, en'; do yes "Settings itself in Simplified Chinese ($l): Chinese" "$A/MacOS/t" zh -AppleLanguages "($l)"; done
  for l in 'en-GB, zh-Hans-CN' 'fr-FR, zh-Hans-CN' 'zh-Hant-TW, zh-Hans-CN' 'yue-Hant-HK, zh-Hans-CN' 'ug-CN, en, zh-Hans-CN' 'ug-CN'; do yes "Settings itself in another language ($l): English" "$A/MacOS/t" en -AppleLanguages "($l)"; done
  mv "$T/zh-Hans.plist" "$W/table"
  for b in half empty big format2 text; do cp "$T/bad/$b.plist" "$T/zh-Hans.plist"; yes "in Chinese with a table that is broken ($b): English" "$W/t" broken -AppleLanguages '(zh-Hans-CN)'; done
  rm "$T/zh-Hans.plist"; yes "in Chinese without the table: English" "$W/t" broken -AppleLanguages '(zh-Hans-CN)'
  mv "$W/table" "$T/zh-Hans.plist"
else head -20 "$W/new/cc.txt"; bad "the lookup did not build without a warning"; fi

# ---- (3b) what Settings shares with the crash guard and the web app tool ----
notes() {   # $1 a folder with common/, $2 the program
  python3 -I crashstep-pagescut.py "$1/common/LineSwitch.h" ../statusbar/macstatusbarprefs/MSBRootListController.m "$1/pages-cut.h" "$1/picker-cut.h" || return 1
  mkdir -p "$1/none"; clang -O1 -fobjc-arc -Wall -Wno-unused-function -DMSBD_TEXTS=1 "-DMSBD_TEXTS_DIR=@\"$T\"" "-DMSBD_TEST_LINESWITCH_CUT=\"$1/pages-cut.h\"" "-DMSBD_GUARD_RECORD=\"$1/record.txt\"" "-DMSBD_GUARD_RECENT=\"$1/recent.txt\"" \
    "-DMSBD_GUARD_VERDICTS=\"$1/verdicts.txt\"" "-DMSBD_DPKG_DIR=\"$1/none\"" "-DMSBD_PREF_BUNDLES=\"$1/none\"" "-DMSBD_TWEAKNAME_CACHE=\"$1/name.txt\"" "-DMSBD_CAUSE_FILE=\"$1/causes.txt\"" \
    -framework Foundation -lz -I"$1" -o "$2" "$1/tools/n.m" 2> "$1/cc.txt"; }
laynotes() { mkdir -p "$1/common" "$1/tools"; cp ../common/*.h "$1/common/"; cp test-textsnotes.m "$1/tools/n.m"; }
laynotes "$W/notes"
if notes "$W/notes" "$W/n" && [ ! -s "$W/notes/cc.txt" ]; then
  yes "the crash guard's words with Settings in English" "$W/n" en -AppleLanguages '(en-US, zh-Hans-CN)'
  yes "the crash guard's words with Settings in Chinese" "$W/n" zh -AppleLanguages '(zh-Hans-CN, en)'
else head -20 "$W/notes/cc.txt"; bad "the shared words did not build without a warning"; fi
nmut() {   # $1 what, $2 the header, $3 sed on it
  n=$((n + 1)); local m="$W/n$n"; laynotes "$m"; sed "$3" "../common/$2" > "$m/common/$2"; cmp -s "$m/common/$2" "../common/$2" && { bad "$1 (the line was not found)"; return; }
  notes "$m" "$m/t" || { head -5 "$m/cc.txt"; bad "$1 (did not build)"; return; }
  perl -e 'alarm 20; exec @ARGV' "$m/t" zh -AppleLanguages '(zh-Hans-CN)' > "$m/o" 2>&1 && bad "$1 (not noticed)" || ok "$1"; }

# ---- (4) copies made to fail ----
n=0
mut() {   # $1 what, $2 sed on Texts.h, $3 the run, $4 its language
  n=$((n + 1)); local m="$W/m$n"; lay "$m"; sed "$2" ../common/Texts.h > "$m/common/Texts.h"; cmp -s "$m/common/Texts.h" ../common/Texts.h && { bad "$1 (the line was not found)"; return; }
  build "$m" "$m/t" || { head -5 "$m/cc.txt"; bad "$1 (did not build)"; return; }
  perl -e 'alarm 20; exec @ARGV' "$m/t" "$3" -AppleLanguages "$4" > "$m/o" 2>&1 && bad "$1 (not noticed)" || ok "$1"; }
Z='(zh-Hans-CN)'
mut "made to fail: English asks for a table" 's/if (\[lang isEqualToString:@"en"\]) return @\[\];/;/' en "(en-US)"
mut "made to fail: Traditional Chinese gets the Simplified table" 's/@"hant", @"tw"/@"xx", @"yy"/' en "(zh-Hant-TW)"
mut "made to fail: a language's name goes into the path unread" 's/ return @\[\];   \/\/ (it becomes the name of a file)/ break;/' en "(en)"
mut "made to fail: the places are not held against the English" 's/return MSBDTextFits(english, shown) ? shown : english;/return shown;/' zh "$Z"
mut "made to fail: a percent sign is a place" "s/@\"-+#0'123456789/@\"-+ #0'123456789/" zh "$Z"
mut "made to fail: an overlong text is shown" 's/ || \[(NSString \*)shown length\] > MSBD_TEXTS_MAX_LENGTH//' zh "$Z"
mut "made to fail: a table of any size is read" 's/ || st.st_size > MSBD_TEXTS_MAX_BYTES//' zh "$Z"
mut "made to fail: a table of any format is read" 's/ || \[format intValue\] != MSBD_TEXTS_FORMAT//' zh "$Z"
mut "made to fail: each part reads the file again" 's/id had = objc_getAssociatedObject(owner, key);/id had = nil;/' zh "$Z"
mut "made to fail: a row takes its identifier from the translation" 's/if (ident \&\& !\[MSBDTextGet(row, @"identifier") isEqual:ident\])/if (0)/' zh "$Z"
mut "made to fail: a row made in code loses its identifier" 's/if (asIdentifier \&\& /if (0 \&\& /' zh "$Z"
mut "made to fail: the English name looked for, not kept" 's/    if (\[kept isKindOfClass:\[NSString class\]\]) return kept;/    (void)kept;/' zh "$Z"
mut "made to fail: a helper's sentence known by any few words" 's/NSUInteger most = 11;/NSUInteger most = 0;/' zh "$Z"
mut "made to fail: a name somebody gave is looked up" 's/\[names containsIndex:i\] ? values\[i\] : //' zh "$Z"
mut "made to fail: a reason with a number in it stays English" 's/: MSBDTextFilled(values\[i\])\]/: MSBDText(values[i])]/' zh "$Z"
mut "made to fail: something is put on a row in English" 's/if (!MSBDTextTable() || !\[row respondsToSelector:@selector(setProperty:forKey:)\]) return;/if (![row respondsToSelector:@selector(setProperty:forKey:)]) return;/' en "(en)"
mut "made to fail: a choice's values translated" 's/(row, set, values, a, two ? b : nil);/(row, set, @[ MSBDTextValue(values.firstObject), MSBDTextValue(values.lastObject) ], a, two ? b : nil);/' zh "$Z"
n=$((n + 1)); m="$W/m$n"; lay "$m"; sed 's/MSBDTextLanguages(own)/MSBDTextLanguages([NSLocale preferredLanguages].lastObject)/' ../common/Texts.h > "$m/common/Texts.h"   # (the last language wished for, not the one Settings speaks)
if cmp -s "$m/common/Texts.h" ../common/Texts.h || ! build "$m" "$m/t"; then bad "made to fail: any wished language counts (not made)"; else rm "$A/MacOS/t"; cp "$m/t" "$A/MacOS/t"; "$A/MacOS/t" en -AppleLanguages '(fr-FR, zh-Hans-CN)' > "$m/o" 2>&1; grep -q '^FAIL  English: every text' "$m/o" && ok "made to fail: any wished language counts" || bad "made to fail: any wished language counts (not noticed)"; fi
nmut "made to fail: the guard's note with the buttons' English names" LineSwitch.h 's/if (!note.length || !MSBDTextsOn()) return note;/return note;/'
nmut "made to fail: ... the page's note not looked over" LineSwitch.h 's/MSBDNoteAsShown(MSBDGuardExplanation(action, NO, NO))/MSBDGuardExplanation(action, NO, NO)/'
nmut "made to fail: ... a button's name after a switch's name" LineSwitch.h 's/shownNames(\[p\[i\] substringFromIndex:end.location\])/[p[i] substringFromIndex:end.location]/'
nmut "made to fail: ... a page's switch looked up as one name" LineSwitch.h 's/if (shown == title \&\& page.location != NSNotFound)/if (0)/'
nmut "made to fail: the website's note in English" WebAppRecord.h 's/TX(@"Website: ")/@"Website: "/; s/TX(@"Website: %@ (an address with international letters)")/@"Website: %@ (an address with international letters)"/'
nmut "made to fail: the guard's list of names in Chinese" ShownWords.h 's/stringWithFormat:@"%1$@ and %2$@"/stringWithFormat:TX(@"%1$@ and %2$@")/'

# ---- (5) off ----
lay "$W/off"; printf '#include "../common/Texts.h"\nNSString *a(void) { return TX(@"Dock"); }\nconst char *b(void) { return TXC8("Dock"); }\nid c(id r) { TXKEEPID(r, @"x"); return TXPAGE(r, r); }\n' > "$W/off/tools/o.m"
clang -O1 -fobjc-arc -Wall -Werror -DMSBD_TEXTS=0 -I"$W/off" -S -o "$W/off/o.s" "$W/off/tools/o.m" 2> "$W/o" && [ "$(grep -c 'msgSend\|MSBDText\|dispatch_once' "$W/off/o.s")" = 0 ] && ok "off (MSBD_TEXTS=0): the texts themselves, no lookup" || { cat "$W/o"; bad "off: something of the lookup is left"; }
[ "$(cat ../macsettings/Makefile | grep -c 'MSBD_TEXTS_CFLAGS')" = 1 ] && grep -q 'MSBD_TEXTS)" = 1 \]; then python3 -I tools/make-texts.py' ../Makefile && ok "the package makes the table only while it is on" || bad "the package's table"
[ $fails = 0 ] && echo "test-texts: all passed" || echo "test-texts: $fails FAILED"
exit $((fails > 0))
