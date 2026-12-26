#!/bin/bash
# test-downloadplace.sh -- Save Downloads To (F64): the rules and the move with real files (test-downloadplace.m; also under ASan + UBSan, and onto a full
# small volume where hdiutil can make one), the wiring of both sides and of the Settings row, and changes to the rules that must make the test fail.
cd "$(dirname "$0")" || exit 2
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-saveto.XXXXXX") || exit 2
VOL=""
finish() { [ -n "$VOL" ] && hdiutil detach "$VOL" -force >/dev/null 2>&1; rm -rf "${W:?}"; }
trap finish EXIT
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
CC="xcrun clang -fobjc-arc -Wall -Wextra -Werror -framework Foundation"

echo "== 1. rules and real files"
if ! $CC -O2 -o "$W/t" test-downloadplace.m; then echo "FAIL  the test does not compile"; exit 1; fi
if command -v hdiutil >/dev/null 2>&1 && hdiutil create -size 12m -fs HFS+ -volname "saveto$$" -quiet "$W/v.dmg" 2>/dev/null; then
  mkdir "$W/vol" && hdiutil attach "$W/v.dmg" -mountpoint "$W/vol" -nobrowse -quiet && VOL="$W/vol"
fi
[ -n "$VOL" ] || echo "SKIP  another volume (no small volume can be made here)"
mkdir "$W/run"; "$W/t" "$W/run" ${VOL:+"$VOL"} || fails=1

echo "== 2. ASan + UBSan"
if $CC -O1 -g -fsanitize=address,undefined -fno-omit-frame-pointer -o "$W/ta" test-downloadplace.m 2>/dev/null; then
  mkdir "$W/runa"; ASAN_OPTIONS=detect_leaks=0 "$W/ta" "$W/runa" >"$W/asan.txt" 2>&1; check "clean" "[ $? = 0 ] && ! grep -q 'runtime error' '$W/asan.txt'"
else echo "SKIP  no sanitizers here"; fi

echo "== 2b. the messages (SpringBoard's own code, run)"
say() {   # source file, folder: builds and runs its message part
  mkdir -p "$2" && sed -n -e '/^static NSMutableArray.*gDPSay;/,/^\/\/ ---- the files/p' -e '/^static void DPSay(/,/^}/p' "$1" >"$2/say.inc" && cp test-downloadplace-say.m "$2/" &&
    (cd "$2" && xcrun clang -fobjc-arc -w -O0 -framework Foundation -o say test-downloadplace-say.m && ./say)
}
say ../statusbar/MSBDDownloadPlace.m "$W/say" || { echo "FAIL  the messages"; fails=1; }

echo "== 3. wiring"
A=../appbridge/DownloadPlaceBridge.m; S=../appbridge/DownloadSaveSheet.m; B=../statusbar/MSBDDownloadPlace.m; F=../statusbar/MSBDNativeWindowFinder.m
P=../dock/dockmagnificationprefs/Resources/Root.plist; R=crashmap-rules.txt
row() { /usr/bin/python3 -I - "$P" <<'PY'
import plistlib, sys
it = plistlib.load(open(sys.argv[1], 'rb'))['items']
i = next((k for k, d in enumerate(it) if d.get('key') == 'saveDownloadsTo'), 0)
r, g = it[i], it[i - 1]
up = next((d for d in reversed(it[:i - 1]) if d.get('cell') == 'PSGroupCell'), {})
ok = (i and r['cell'] == 'PSLinkListCell' and r['label'] == 'Save Downloads To' and r['default'] == 'downloads' and r['id'] == 'SAVE_DOWNLOADS_TO'
      and r['validValues'] == ['downloads', 'desktop', 'ask'] and r['validTitles'] == ['Downloads', 'Desktop', 'Ask for Each Download']
      and r['defaults'] == 'com.besiktasliseba.dockmagnification' and r['PostNotification'] == 'com.besiktasliseba.dockmagnification/prefsChanged'
      and g['cell'] == 'PSGroupCell' and g['id'] == 'SAVE_DOWNLOADS_GROUP' and all(w in g['footerText'] for w in ('Safari', 'web apps', 'Reynard'))
      and up.get('label') == 'Downloads')
sys.exit(0 if ok else 1)
PY
}
if command -v /usr/bin/python3 >/dev/null 2>&1; then check "one row in the Dock page's Downloads part, Downloads unless chosen, its footer names the apps" "row"; fi
check "the row and its group go, on the page and in the search, while MacStatusBar is off" \
  "grep -q 'MSBDLineEnabled(@\"MacStatusBar\")) for .*kMSBDSaveDownloadsRowID' ../dock/dockmagnificationprefs/DMRootListController.m && grep -q '!s.barLine && (\[ident isEqualToString:kMSBDSaveDownloadsRowID\]' ../common/OwnPageRows.h"
check "both parts are built, SpringBoard's side starts once" \
  "grep -q '^MacAppBridge_FILES.* DownloadPlaceBridge.m DownloadSaveSheet.m' ../appbridge/Makefile && grep -q '^MacStatusBarCore_FILES.* MSBDDownloadPlace.m' ../statusbar/Makefile && [ \$(grep -c ' MSBDDownloadPlaceInit();' ../statusbar/MSBDCoreInit.x) = 1 ]"
check "any other app: the constructor leaves after the bundle id" "grep -q 'if (gMABDPKind != MSBDSaveToNoApp) dispatch_async' $A && [ \$(grep -c '__attribute__((constructor))' $A) = 1 ]"
check "Safari's method is hooked only in the shape that was read" "grep -q 'if (!MABDPShape(c, s, \"v28@0:8B16@?20\")) { .* return; }' $A"
check "while the row says Downloads Safari's own call goes through at once" "grep -q 'go && gMABDPMode != MSBDSaveToDownloads' $A"
check "the web engine's answers are taken while its question is still there, never when Save is pressed" "grep -q 'MABDPAnswer start = MABDPAnswerOf(yes), leave = MABDPAnswerOf(no);' $A && [ \$(sed -n '/^static void MABDPGeckoAsk/,/^}/p' $A | grep -c 'UIAlertAction\|MABDPAnswerOf') = 0 ]"
check "a sheet that went away without an answer: the download goes on" "grep -q 'gMABDPGoOn(self, _cmd, c || gone, kept);' $A"
check "the app moves a file only with the tested move, in one place, and gives the access back" \
  "! grep -nE 'moveItem|copyItem|removeItem|rename\(' $A $S && [ \$(grep -c 'MSBDSaveToMoveFile(' $A) = 1 ] && grep -q 'if (give) give(held);' $A && grep -q '\[folder stopAccessingSecurityScopedResource\]' $A"
check "SpringBoard hands out access to one folder only, after Finder's rules, and only for Safari's own files" \
  "[ \$(grep -c 'issue(\"com.apple.app-sandbox.read-write\", dir.fileSystemRepresentation' $B) = 1 ] && grep -q '\*real = MSBDFinderMayPlace(dir ?: @\"\", .* = real ? DPGrant(real) : nil;' $B && grep -q 'if (kind != MSBDSaveToSafari || (errno != EPERM' ../common/DownloadPlace.h"
check "in Safari a new name in Downloads is given before the start, and only then is there no record" "grep -q 'if (c && !(\[c\[@\"to\"\] isEqual:kMSBDSaveToInDownloads\] && MSBDSaveToNameFirst(self, name, c\[@\"name\"\]))) MSBDSaveToRecordWrite' $A"
check "a new record key is known to the reader" "! grep -oE 'r\[@\"[a-z]+\"\]' $A $B ../common/DownloadPlace.h | grep -oE '\"[a-z]+\"' | sort -u | grep -vE '\"(v|id|to|folder|name|asked|at|file|bytes|mark|tried|grant|dir|done|why|p|n)\"'"
check "Finder's rules are asked: may it be moved, may the folder be written to, is there room" \
  "sed -n '/^static NSString \*DMFinderPlaceDownload/,/^}/p' $F >$W/fn && grep -q 'box ? S_ISREG(f.st_mode) : DMFinderCanChange(' $W/fn && grep -q '(same || DMFinderCanWriteInto(into))' $W/fn && grep -q 'DMFinderPlaceRoom(dir, into, .*DMFinderTooBigForFAT(src)' $W/fn && sed -n '/^static NSError \*DMFinderPlaceRoom/,/^}/p' $F | grep -q 'DMFinderFreeSpace(into)'"
check "a record goes only after the move or after the reason was given" "[ \$(grep -c 'unlinkat(notes, note.fileSystemRepresentation, 0)' $B) = 1 ] && grep -qF 'if (check == MSBDSaveToWait && !(stays && r[@\"file\"])) return;' $B && grep -qF 'DPSay(file, @\"Save Downloads To is off or set to Downloads now.\");' $B && grep -q 'stays in Downloads' $B"
check "nothing runs at rest: no timer that repeats" "! grep -nE 'NSTimer|DISPATCH_SOURCE_TYPE_TIMER|CADisplayLink' $A $S $B"
check "a crash in it puts the row back to Downloads" "grep -q '^target saveDownloadsTo pref .* offtext=downloads ' $R && grep -q '^file MacAppBridge .*DownloadPlaceBridge' $R && grep -q '^file MacStatusBarCore .*MSBDDownloadPlace' $R"
check "the sheet's window gets the keys before the name field asks for them, and gives them back (the web engine's question window is not the key window)" \
  "sed -n '/^- (void)appear {/,/^}/p' $S | grep -nE 'makeKeyWindow|becomeFirstResponder' | head -1 | grep -q 'makeKeyWindow' && sed -n '/^- (void)leaveWith:/,/^}/p' $S | grep -q '\[self->_keyBefore makeKeyWindow\]'"
check "Return, Escape and Command-period; springs from the shared table" "grep -q 'UIKeyInputEscape' $S && grep -q '@\"\\.\" modifierFlags:UIKeyModifierCommand' $S && grep -q 'MSBAnimateSpring(kMSBDSpringArrive' $S"

echo "== 4. changes that must be caught"
mutant() {   # what, file in common/, sed expression
  local d="$W/mut"; rm -rf "${W:?}/mut"; mkdir -p "$d/common" "$d/tools" "$d/run"
  cp ../common/DownloadPlace.h ../common/DownloadPlaceMove.h "$d/common/"; cp test-downloadplace.m "$d/tools/"
  sed -E "$3" "../common/$2" >"$d/common/$2"
  if cmp -s "../common/$2" "$d/common/$2"; then echo "FAIL  mutant changed nothing: $1"; fails=1; return; fi
  if ! (cd "$d/tools" && xcrun clang -fobjc-arc -w -O0 -framework Foundation -o "$d/t" test-downloadplace.m 2>/dev/null); then echo "FAIL  mutant does not compile: $1"; fails=1; return; fi
  if "$d/t" "$d/run" >/dev/null 2>&1; then echo "FAIL  not caught: $1"; fails=1; else echo "PASS  caught: $1"; fi
}
mutant "a move that may write over a file"                 DownloadPlaceMove.h 's/renamex_np\(a, b, RENAME_EXCL\)/rename(a, b)/'
mutant "a taken name ends the move"                        DownloadPlaceMove.h 's/r != EEXIST \&\& !e/!e/'
mutant "a file moved before it is complete"                DownloadPlace.h 's/if \(!file\) return MSBDSaveToWait;/if (!file) return MSBDSaveToMove;/'
mutant "a web app's any file"                              DownloadPlace.h 's/S_ISREG\(st.st_mode\) \&\& \[dir isEqualToString:.*\] \? MSBDSaveToMove/S_ISREG(st.st_mode) ? MSBDSaveToMove/'
mutant "a record for any name"                             DownloadPlace.h 's/return \[ident isKindOfClass:\[NSString class\]\] \&\& ident.length == 36.*/return ident.length > 0;/'
mutant "a finished download thrown away as old"            DownloadPlace.h 's/return !r\[@"file"\] \&\& \(/return (/'
mutant "a slash in a name"                                 DownloadPlace.h 's/@"\/\\n\\r"/@"\\n\\r"/'
mutant "the app's own number kept"                         DownloadPlace.h 's/!MSBDSaveToSameName\(r\[@"asked"\], own\) \? n/1 ? n/'
mutant "an answered record moved again"                    DownloadPlace.h 's/if \(r\[@"done"\] \|\| r\[@"why"\]\) return MSBDSaveToTold;//'
mutant "SpringBoard moves while the app does"              DownloadPlace.h 's/if \(r\[@"mark"\] \&\& !r\[@"tried"\]\) return MSBDSaveToWait;//'
mutant "a refused rename ends the move"                    DownloadPlaceMove.h 's/if \(r != EPERM \&\& r != EACCES \&\& r != EXDEV\) return r;/return r;/'
mutant "Safari's field written unseen"                     DownloadPlace.h 's/ \|\| !\[was isEqual:own\]//'
mutant "a name that Safari did not take is left there"     DownloadPlace.h 's/object_setIvarWithStrongDefault\(dl, v, was\);//'
mutant "Ask read as Desktop"                               DownloadPlace.h 's/\[v isEqualToString:@"ask"\] \? MSBDSaveToAsk/[v isEqualToString:@"ask"] ? MSBDSaveToDesktop/'
saymutant() {   # what, sed expression on SpringBoard's side
  local d="$W/saymut"; rm -rf "${W:?}/saymut"; mkdir -p "$d"
  sed -E "$2" ../statusbar/MSBDDownloadPlace.m >"$d/m.m"
  if cmp -s ../statusbar/MSBDDownloadPlace.m "$d/m.m"; then echo "FAIL  mutant changed nothing: $1"; fails=1; return; fi
  say "$d/m.m" "$d/run" >"$d/out" 2>&1
  if [ -x "$d/run/say" ] && grep -q '^FAIL' "$d/out"; then echo "PASS  caught: $1"; else echo "FAIL  not caught: $1"; fails=1; fi
}
saymutant "a message over the Lock Screen or an open menu" 's/if \(!MSBDCoreFinderICleanAfterBlocker\(\)\) \{/if (1) {/'
saymutant "a message shown again before its OK has answered" 's/if \(gDPBoxOpen\) \{ .*$//'
saymutant "nobody looks again"                              's/^    DPSaySoon\(10\);$//'

[ $fails = 0 ] && echo "ALL PASS" || echo "SOME FAILED"
exit $fails
