#!/bin/bash
# Mac test of the Settings search of iPadOS 15 to 17 for our own pages, typed in English and in Chinese (1229; on 18: test-sidebarsearch18.sh):
# common/TweakIndex.h with the list of our pages from common/TweakSpotlight.h, our plists and the Chinese table. test-ownsearch.m.
set -u
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-ownsearch.XXXXXX"); trap 'rm -rf "$W"' EXIT
python3 -I make-texts.py "$W/texts" zh-Hans > /dev/null || { echo "FAIL  the Chinese texts"; exit 1; }
mkdir -p "$W/b"; cp -R ../statusbar/macstatusbarprefs/Resources "$W/b/MacStatusBarPrefs.bundle"; cp -R ../dock/dockmagnificationprefs/Resources "$W/b/DockMagnificationPrefs.bundle"
awk '/^    c\.own = @\[/{f=1} f{print} f && /\}\];/{exit}' ../common/TweakSpotlight.h > "$W/own.inc"
awk '/^static void MTSRebuild.*[{]$/{f=1} f && /^    if \(.*\) \[x addObject:@\{@"id": @"MAC_/{print} f && /^}/{exit}' ../macsettings/TweakSearch.x > "$W/extras.inc"
[ "$(grep -c MAC_ "$W/own.inc")" -ge 5 ] && [ "$(grep -c MAC_ "$W/extras.inc")" -ge 2 ] || { echo "FAIL  our pages' list not found in the sources"; exit 1; }
build() { clang -fobjc-arc -Wall -Wno-unused-function -DMSBD_TEXTS=1 "-DMSBD_TEXTS_DIR=@\"$W/texts\"" -include ../common/Texts.h -I"$1" -I../common -I"$W" -framework Foundation -o "$2" test-ownsearch.m; }
rc=0
build ../common "$W/t" || exit 1
"$W/t" en "$W/b" -AppleLanguages '(en-US)' || rc=1
"$W/t" zh "$W/b" -AppleLanguages '(zh-Hans-CN)' || rc=1
mutant() {   # $1 name, $2 perl substitution of TweakIndex.h, $3 language
    rm -rf "$W/m"; mkdir "$W/m"; cp ../common/*.h "$W/m/"; perl -0pe "$2" ../common/TweakIndex.h > "$W/m/TweakIndex.h"
    cmp -s ../common/TweakIndex.h "$W/m/TweakIndex.h" && { echo "FAIL  made-to-fail '$1' changed nothing"; rc=1; return; }
    build "$W/m" "$W/mt" 2> /dev/null || { echo "FAIL  made-to-fail '$1' does not build"; rc=1; return; }
    if "$W/mt" "$3" "$W/b" -AppleLanguages '(zh-Hans-CN)' > /dev/null; then echo "FAIL  made-to-fail '$1' was not caught"; rc=1; else echo "ok    made-to-fail '$1' caught"; fi
}
mutant "a Chinese word only from a word's start" 's/MSBDAWSpaceless\(w\) \? w : //' zh
mutant "only the Chinese names" 's/s\.tokens = \[e\.tokens stringByAppendingString:MTITokens\(s\.title, kw\)\];/s.tokens = MTITokens(s.title, kw);/' zh
mutant "only the English names" 's/s\.tokens = \[e\.tokens stringByAppendingString:MTITokens\(s\.title, kw\)\];/s.tokens = e.tokens;/' zh
[ $rc = 0 ] && echo "ALL PASS: test-ownsearch" || echo "FAILED: test-ownsearch"
exit $rc
