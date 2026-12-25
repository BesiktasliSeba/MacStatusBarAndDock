#!/bin/bash
# test-lineslater.sh: a line switched off or on in Settings (iCleaner Pro's way) while a package manager is at work is carried out once it is done, not at
# some later switch (up to 1.9.5: refused, the request left standing): the root helper's own code (test-lineslater.m); broken copies.
# The question is common/Asked.h's file, never a setting (1.9.5.2): asked by Settings' own code (LineSwitch.h MSBDAskLine), taken by the helper's.
# LLT_M=<file>: another sshtoggled main.m.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "${W:?}"' EXIT
M=${LLT_M:-../macsettings/sshtoggled/main.m}; LS=${LLT_LS:-../common/LineSwitch.h}; rc=0   # (LineSwitch.h: Settings' side)
fn() { awk -v h="$2" 'index($0, h) == 1 {f=1} f {print} f && /^[}]/ {exit}' "$1"; }
mkdir -p "$W/q"
build() {   # $1 main.m
  sed "s,\"/var/mobile/Library/Caches/,\"$W/q/," "${LLT_ASKED:-../common/Asked.h}" > "$W/Asked.h"
  { echo '#define NEW_START (gLinesWaiting = gLinesRetry = NO)'; echo '#define AT_START(r) LinesAtStart(r)'
    fn "$LS" 'static BOOL MSBDAskLine(NSString *line, BOOL on) {'
    awk '/^static NSArray<NSString \*> \*OurLines\(void\)/{f=1} /^\/\/ Code with no switch in Settings that the crash guard keeps off by its list/{exit} f' "$1" \
      | awk '/^static BOOL TweakFolderIsSane\(void\) \{/{s=1} !s{print} s && /^}/{s=0}' | sed "s|@TWEAKDIR \"/|@\"$W/dl/|g"; } > "$W/code.inc"
  clang -fobjc-arc -O1 -Wall -Werror -Wno-unused-function -Wno-unused-variable -I"$W" -framework Foundation -o "$W/t" test-lineslater.m 2> "$W/cc.txt"
}
run() { rm -rf "${W:?}/dl"; mkdir -p "$W/dl"; "$W/t" "$W/dl"; }
build "$M" || { head -20 "$W/cc.txt"; echo "FAIL  test-lineslater.m does not build"; exit 1; }
run || rc=1
grep -qF '        LinesAtStart(resume && strstr(resume, "lines"));' "$M" && echo "PASS  the helper asks at its start" || { echo "FAIL  the helper asks at its start"; rc=1; }
grep -q 'CFPreferences\|line" stringBy' <<< "$(fn "$LS" 'static BOOL MSBDAskLine(NSString *line, BOOL on) {'; fn "$LS" 'static void MSBDSetLine(NSString *line, BOOL on, UIViewController *presenter, void (^refresh)(void)) {')" && { echo "FAIL  Settings asks through the settings"; rc=1; } || echo "PASS  Settings asks through its file alone"
[ -z "${LLT_M:-}" ] || exit $rc
echo "== made-to-fail copies"
n=0
bad() {   # $1 what, $2 sed
  n=$((n + 1)); sed -E "$2" "$M" > "$W/bad.m"
  if cmp -s "$M" "$W/bad.m"; then echo "FAIL  made-to-fail: the line is not there: $1"; rc=1; return; fi
  if ! build "$W/bad.m"; then echo "FAIL  made-to-fail: the copy does not build: $1"; head -5 "$W/cc.txt"; rc=1; return; fi
  if run > "$W/bad.txt" 2>&1; then echo "FAIL  made-to-fail: not caught: $1"; rc=1; else echo "PASS  caught: $1 ($(grep -c '^FAIL' "$W/bad.txt"))"; fi
}
bad "refused during a package run" 's/^            if \(gLinesWaiting \|\| LinesWishFresh\(\)\) \{ ApplyLinesLater\(why\); return; \}$//'
bad "an old one that meets a package run is carried out after it" 's/if \(gLinesWaiting \|\| LinesWishFresh\(\)\)/if (1)/'
bad "looked at once only" 's/^    if \(gLinesRetry\) return;$/    static int looks; if (gLinesRetry || looks++) return;/'
bad "a second look for every switch" 's/^    if \(gLinesRetry\) return;$//'
bad "a request of any age goes on at the helper's start" 's/^    if \(!waited \&\& !MSBDAskedFresh.*$//'
bad "one that waited through a long run is dropped" 's/if \(!waited \&\& !MSBDAskedFresh/if (!MSBDAskedFresh/'
bad "a note alone sets looks" 's/^        if \(MSBDAskedWaiting\(kMSBDAskLines\)\) \{$/        ApplyLinesLater(why); return; {/'
bad "the way of the version before acted on" 's/^    NSDictionary \*q = Asked\(kMSBDAskLines, NULL, \&old\);$/    NSDictionary *q = Asked(kMSBDAskLines, NULL, \&old) ?: (gStore.count ? @{ @"MacDock": gStore[@"lineMacDock"] ?: @"", @"MacStatusBar": gStore[@"lineMacStatusBar"] ?: @"", @"at": @((double)time(NULL)) } : nil);/; s/^    ForgetOldLines\(\);$//'
bad "the way of the version before left standing" 's/^    ForgetOldLines\(\);$//'
bad "renames beside Choicy" 's/ \|\| ChoicyInstalled\(status\)//'
bad "nothing done at the start" 's/^    gLinesWaiting = resumed;$/    return;/'
sed 's/^\tif (MSBDAskedFresh((__bridge CFDictionaryRef)before, now, kMSBDAskLinesMaxAge))$/\tif (0)/' ../common/LineSwitch.h > "$W/LineSwitch.h"; LS="$W/LineSwitch.h"; n=$((n + 1))
if cmp -s "$LS" ../common/LineSwitch.h; then echo "FAIL  made-to-fail: the line is not there: the other line's wish"; rc=1
elif build "$M" && run > "$W/bad.txt" 2>&1; then echo "FAIL  made-to-fail: not caught: the other line's waiting wish is lost"; rc=1; else echo "PASS  caught: the other line's waiting wish is lost ($(grep -c '^FAIL' "$W/bad.txt"))"; fi
LS=../common/LineSwitch.h
echo "($n made-to-fail copies)"
[ $rc = 0 ] && echo "test-lineslater: PASS" || echo "test-lineslater: FAIL"
exit $rc
