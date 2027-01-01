#!/bin/bash
# Mac test of Settings' search on iPadOS 18 as a reader sees it (1229): our pages are found in English and in Chinese also when Apple finds nothing.
# (It takes about 6 minutes: give a runner a longer limit than its 180 s.)
# SidebarRows18.x whole, as written, in UIKit itself (Mac Catalyst) on a stand-in of Settings' search page (test-sidebarsearch18.m); then: while Apple has
# results every text stands where it stood without the new view, to the last point; then made-to-fail copies.
# MSBD_TEST_SIDEBAR18=<file>: another copy of SidebarRows18.x (1.9.5.3.4's has to fail).
set -u
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-sidebarsearch18.XXXXXX"); trap 'rm -rf "$W"' EXIT
X="${MSBD_TEST_SIDEBAR18:-../statusbar/macstatusbarsettings/SidebarRows18.x}"; H=../common/SidebarRows18.h
SDK=$(xcrun --sdk macosx --show-sdk-path 2>/dev/null); FW="$SDK/System/iOSSupport/System/Library/Frameworks"
[ -d "$FW/UIKit.framework" ] || { echo "SKIP  no Mac Catalyst UIKit in this SDK ($FW)"; exit 0; }
python3 -I make-texts.py "$W/texts" zh-Hans > /dev/null || { echo "FAIL  the Chinese texts"; exit 1; }
build() {   # $1 the .x, $2 the header, $3 the folder
    local d=$3; rm -rf "$d"; mkdir -p "$d/common" "$d/statusbar/macstatusbarsettings" "$d/statusbar/macstatusbarprefs" "$d/inc" || return 99
    cp ../common/*.h "$d/common/"; cp "$2" "$d/common/SidebarRows18.h"; cp "$1" "$d/statusbar/macstatusbarsettings/SidebarRows18.x"; cp ../statusbar/macstatusbarsettings/*.h "$d/statusbar/macstatusbarsettings/"
    cp ../statusbar/macstatusbarprefs/MSBSettingsStack.h "$d/statusbar/macstatusbarprefs/"; cp test-sidebarsearch18.m "$d/"
    # (what this Settings remembers of the last one: nothing here, and nothing is written)
    printf '#pragma once\nstatic inline void MSBDSettingsSidebarRowsRecord(BOOL in) { (void)in; }\nstatic inline int MSBDSettingsSidebarRowsVerdict(void) { return -1; }\n' > "$d/common/SettingsRoot.h"
    printf '#import <objc/runtime.h>\nvoid MSHookMessageEx(Class c, SEL s, IMP imp, IMP *old);\n' > "$d/inc/substrate.h"
    ( cd "$d" && xcrun clang -target "$(uname -m)-apple-ios15.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -L"$SDK/System/iOSSupport/usr/lib" -fobjc-arc -O1 -Wall -Werror -Wno-unused-function -Wno-incomplete-implementation -Wno-deprecated-declarations \
        -DMSBD_TEXTS=1 "-DMSBD_TEXTS_DIR=@\"$W/texts\"" -include common/Texts.h -Iinc -Istatusbar/macstatusbarsettings test-sidebarsearch18.m -framework UIKit -framework Foundation -framework CoreGraphics -framework CoreSpotlight -o t ) 2> "$d/cc.txt" || { cat "$d/cc.txt"; return 99; }
}
run() { local l='(en-US)'; [ "$2" = zh ] && l='(zh-Hans-CN)'; perl -e 'alarm 290; exec @ARGV' "$1/t" "$2" "$3" -AppleLanguages "$l" 2> "$1/err-$2-$3.txt"; }
rc=0
build "$X" "$H" "$W/now" || { echo "FAIL  does not build"; exit 1; }
run "$W/now" en all > "$W/en.txt" & P=$!
run "$W/now" zh all > "$W/zh.txt"; Z=$?; wait $P; N=$?
grep -E '^(FAIL|red|ok:)' "$W/en.txt"; grep -E '^(FAIL|red|ok:|ok  )' "$W/zh.txt"
[ $N = 0 ] && grep -q '^ok:' "$W/en.txt" && echo "PASS  English: every search finds what it should" || { echo "FAIL  English ($N)"; tail -3 "$W"/now/err-en-all.txt; rc=1; }
[ $Z = 0 ] && grep -q '^ok:' "$W/zh.txt" && echo "PASS  Chinese: every search finds what it should" || { echo "FAIL  Chinese ($Z)"; tail -3 "$W"/now/err-zh-all.txt; rc=1; }
[ -z "${MSBD_TEST_SIDEBAR18:-}" ] || exit $rc
sed 's/^#define MSBD_SIDEBAR18_ALONE_SHIPPED 1/#define MSBD_SIDEBAR18_ALONE_SHIPPED 0/' "$H" > "$W/off.h"
build "$X" "$W/off.h" "$W/off" || { echo "FAIL  does not build with the switch off"; exit 1; }
for l in en zh; do
    run "$W/now" $l hits > "$W/hits-now-$l.txt" & P=$!; run "$W/off" $l hits > "$W/hits-off-$l.txt"; wait $P
    [ "$(wc -l < "$W/hits-now-$l.txt")" -gt 60 ] && cmp -s "$W/hits-now-$l.txt" "$W/hits-off-$l.txt" && echo "PASS  Apple has results ($l): $(wc -l < "$W/hits-now-$l.txt" | tr -d ' ') texts and lists where they are with the switch off" \
        || { echo "FAIL  Apple has results ($l): not as with the switch off"; diff "$W/hits-now-$l.txt" "$W/hits-off-$l.txt" | head -6; rc=1; }
done
n=0; P=
said() { [ -z "$P" ] || { wait $P; cat "$W/said"; ! grep -q '^FAIL' "$W/said" || rc=1; P=; }; }
mutant() {   # $1 name, $2 perl substitution, $3 the file (x or h), $4 the language, $5 the scene (one is built while the one before runs)
    n=$((n + 1)); local x="$X" h="$H" d="$W/m$((n % 2))" m="$W/s$((n % 2))"
    if [ "$3" = h ]; then perl -0pe "$2" "$H" > "$m.h"; h="$m.h"; cmp -s "$H" "$h" && { echo "FAIL  made-to-fail '$1' changed nothing"; rc=1; return; }
    else perl -0pe "$2" "$X" > "$m.x"; x="$m.x"; cmp -s "$X" "$x" && { echo "FAIL  made-to-fail '$1' changed nothing"; rc=1; return; }; fi
    build "$x" "$h" "$d" > "$m.txt" || { echo "FAIL  made-to-fail '$1' does not build"; tail -5 "$m.txt"; rc=1; return; }
    said
    { if run "$d" "$4" "$5" > "$d.out" || ! grep -q '^FAIL: ' "$d.out"; then echo "FAIL  made-to-fail '$1' was not caught"; else echo "ok    made-to-fail '$1' caught: $(grep -m1 '^FAIL ' "$d.out" | cut -c6-120)"; fi; } > "$W/said" & P=$!
}
mutant "ours only after results of Apple's (1.9.5.3.4)" 's/#define MSBD_SIDEBAR18_ALONE_SHIPPED 1/#define MSBD_SIDEBAR18_ALONE_SHIPPED 0/' h zh seven
mutant "ours at once, before Apple has answered"        's/    if \(typed < MSBD_SR18_ALONE_TYPED\) return NO;\n    if \(seen && answered >= 0\)[^\n]*\n/    return YES;\n/' h zh slow
mutant "ours on the answer to the text before (1233)"    's/#define MSBD_SR18_ALONE_TYPED 0\.65/#define MSBD_SR18_ALONE_TYPED 0.15/' h en back
mutant "no time for an index one cannot see (1233)"     's/#define MSBD_SR18_ALONE_UNSEEN 1\.2/#define MSBD_SR18_ALONE_UNSEEN 0.6/' h zh unseen
mutant "ours stay over results of Apple's"              's/\|\| !fits \|\| list\) return NO;/|| !fits) return NO;/' h zh second
mutant "ours go a moment after Apple's list came"       's/    if \(self\.alone\) \[self searchLook\];   \/\/ \(Apple has found[^\n]*\n//' x zh second
mutant "Apple's answer not noticed"                     's/if \(done && \[NSThread isMainThread\]\)/if (0 \&\& done)/; s/typed >= \(seen/typed >= (1/' x zh slow
mutant "ours stay after Cancel"                         's/    if \(!t\.length && !self\.alone\) return;/    if (!t.length) return;/' x zh typing
mutant "after Cancel only at the next look (1233)"        's/(\n    if \(self\.alone\) \[self )searchLook\];   \/\/ \(where/$1placeAlone];   \/\/ (where/' x zh typing
mutant "what is under it stays unread after Cancel"     's/    self\.alone = nil;\n    a\.under\.accessibilityElementsHidden = NO;/    self.alone = nil;/' x zh typing
mutant "only the Chinese names"                         's/ \|\| MSBDSR18Shows\(TXENGLISH\(sp, sp\.name\), text\)//' x zh seven
mutant "only the English names"                         's/MSBDSR18Shows\(sp\.name, text\) \|\| //' x zh words
mutant "as high as a suggestion of Settings' (1234)"      's/if \(cv != self\.wordless && /if (/' x en place
mutant "in SwiftUI's own view"                          's/    BOOL still = part && /    BOOL still = NO \&\& /' x zh place
mutant "over a page that is open in one column"         's/nav\.topViewController == page && //' x zh one
mutant "the dark of the surroundings"                   's/resolvedColorWithTraitCollection:cv\.traitCollection\]/resolvedColorWithTraitCollection:a.traitCollection]/' x zh place
mutant "not there where the list is after a turn"       's/    if \(self\.alone\) \[self searchLook\];   \/\/ \(where[^\n]*\n//' x zh turn
said
[ $rc = 0 ] && echo "ALL PASS: test-sidebarsearch18" || echo "FAILED: test-sidebarsearch18"
exit $rc
