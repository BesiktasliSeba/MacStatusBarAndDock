#!/bin/bash
# test-ext15resask.sh: iPadOS 15, a resolution chosen in the Display menu is tried first and goes back by itself when nobody keeps it
# (statusbar/Ext15Desktop.m). The real functions, cut out (E15_M: another copy), run on the Mac (test-ext15resask.m); then the wiring; then
# made-to-fail copies.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
S0=${E15_M:-../statusbar/Ext15Desktop.m}
fn() { awk -v s="$2" '!f && index($0, s) == 1 { f = 1 } f { print; t = $0; o = gsub(/\{/, "", t); t = $0; c = gsub(/\}/, "", t); d += o - c; if (d <= 0) exit }' "$1"; }
run() {   # $1 Ext15Desktop.m, $2 folder, $3 1: as a debug build, 0: a release build (no Rotation, no Refresh Rate and HDR)
  mkdir -p "$2"
  { grep '^#define kResSeconds ' "$1"; grep '^static int gResTry = -1;' "$1"; grep '^static CFTimeInterval gResUntil;' "$1"; grep '^static unsigned gResRound;' "$1"; grep '^static unsigned gResPlug;' "$1"; grep '^static NSDictionary \*gModeTry;' "$1"
    echo '#if MSBD_TV_MODES'; grep '^static double gModeWasHz;' "$1"; fn "$1" 'static void XModeWant(double *hz, int *hdr) {'; echo '#endif'
    for f in 'static BOOL XResTrying(void) {' 'static BOOL XWants1080(void) {' 'static BOOL XResChosen(void) {' 'static NSString *XResSDRAsk(NSString *note, NSString *key) {' 'static void XResSDRLook(NSString *key, unsigned plug) {' 'static void XResForget(NSString *why) {' 'static void XResEnd(BOOL keep, NSString *why) {' 'static void XResLook(unsigned round) {' 'void MSBExt15SetRes1080(BOOL on) {'; do
      [ "$f" = 'void MSBExt15SetRes1080(BOOL on) {' ] && echo 'void MSBExt15SetRes1080(BOOL on);'
      fn "$1" "$f"; done; echo '#if MSBD_TV_MODES'; fn "$1" 'static void XModeTake(double hz, int hdr) {'; echo '#endif'
    echo '#if MSBD_TV_ROTATION'; grep '^static CFTimeInterval gTurnAt;' "$1"
    for f in 'static BOOL XTurnEnd(BOOL keep, NSString *why) {' 'static void XTurnLook(unsigned round) {' 'static void XTurnTake(int turn) {'; do fn "$1" "$f"; done; echo '#endif'; } > "$2/one-ask.inc"
  clang -DMSBD_TV_ROTATION=${3:-1} -DMSBD_TV_MODES=${3:-1} -fobjc-arc -Wall -Wextra -Werror -Wno-unused-variable -Wno-unused-parameter -Wno-unused-function -I"$2" -framework Foundation -o "$2/t" test-ext15resask.m 2> "$2/cc" || { echo "FAIL  the real code did not build"; head -5 "$2/cc"; return 99; }
  "$2/t"
}
rc=0
run "$S0" "$W/real" || rc=1
echo "-- a release build: without Rotation, Refresh Rate and HDR"
run "$S0" "$W/release" 0 | grep -v '^PASS' ; [ ${PIPESTATUS[0]} = 0 ] && echo "PASS  the resolution's rows, the others compiled out" || { echo "FAIL  a release build"; rc=1; }
echo "-- wiring"
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; rc=1; fi; }
check "the choice is stored in one place, which only Keep and a choice that changes nothing reach" \
  "[ \$(grep -c 'CFPreferencesSetValue(CFSTR(\"ext15Resolution\")' '$S0') = 1 ] && [ \$(grep -cE 'XResKeep\\(on\\);' '$S0') = 2 ]"
check "a pulled cable forgets the choice (the desktop's own unplug, the screen's notice, a start without a display)" "[ \$(grep -c 'XResForget(@' '$S0') = 3 ]"
check "a start of SpringBoard in the middle of a try goes back to the mode from before it" "grep -qF 'if (!gTVFirstDesc) { gTVFirstDesc = XResBefore() ?: [cur description]; XResSetBefore(nil); }' '$S0'"
fn "$S0" 'static BOOL XApplyResolution(void) {' > "$W/apply"
check "an SDR twin that nobody is asked about is written down before the display is told, and looked at 5 s later" \
  "[ \$(grep -n 'XResSetSDRNote(note);' '$W/apply' | cut -d: -f1) -lt \$(grep -n 'setCurrentMode:' '$W/apply' | cut -d: -f1) ] && grep -qF '(int64_t)(5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ XResSDRLook(key, plug); });' '$W/apply'"
check "  ... never for a choice being tried, and a refused one means the mode the display came with" \
  "grep -qF 'BOOL twin = gResTry < 0 && !gModeTry && ' '$W/apply' && grep -qF '*base = twin && !note ? gTVFirstDesc : home;' '$W/apply'"
check "  ... a resolution kept in the menu takes the note away" "fn '$S0' 'static void XResKeep(BOOL on) {' | grep -qF 'XResSetSDRNote(nil);'"
check "a mode of the same size: the desktop does not wait for its landing" "grep -qF 'if (!gFollowingMode && XApplyResolution() && !gResSameSize) {' '$S0'"
fn "$S0" 'static void XResShow(int left) {' > "$W/show"
check "the iPad's question: one alert of ours at a time, never over the Lock Screen, not while the pointer is on the display" \
  "grep -qF 'if (!gResAlert && !gOnTV && !MSBDAlertBusy(nil) && !MSBDAlertLockedOrCovered())' '$W/show' && grep -q 'MSBDAlertCloseOnLock(w' '$W/show'"
check "  ... Go Back and Keep, Go Back the cancel one" "grep -q '\"Go Back\" style:UIAlertActionStyleCancel' '$W/show' && grep -q '\"Keep\" style:UIAlertActionStyleDefault' '$W/show'"
if [ -z "$E15_M" ]; then
  echo "-- made-to-fail copies (each must fail)"
  k=0
  mtf() {
    local d="$W/m$((++k))"; mkdir -p "$d"; perl -0777 -pe "$2" "$S0" > "$d/E.m"
    cmp -s "$d/E.m" "$S0" && { echo "FAIL  \"$1\": nothing changed"; rc=1; return; }
    if run "$d/E.m" "$d" > "$d/out" 2>&1; then echo "FAIL  not caught: $1"; rc=1; elif grep -q 'did not build' "$d/out"; then echo "FAIL  \"$1\": did not build"; rc=1; else echo "PASS  caught: $1"; fi
  }
  mtf "never goes back by itself" 's/if \(left <= 0\) \{ XResEnd\(NO, [^\n]*\n//'
  mtf "no answer counts as Keep" 's/XResEnd\(NO, \@"no answer"\)/XResEnd(YES, \@"no answer")/'
  mtf "stored before anybody kept it" 's/(    gResUntil = CACurrentMediaTime\(\) \+ kResSeconds;)/    XResKeep(on);\n$1/'
  mtf "the way back waits for the 5 s guard" 's/    gTVLastModeAsk = 0;   \/\/ \(the way back never waits\)\n//'
  mtf "an old clock ends a new try" 's/ \|\| round != gResRound//'
  mtf "a display with no modes left is not told about" 's/if \(!XApplyResolution\(\) && XResNoModes\(\)\) XResSayReplug\(\);/XApplyResolution();/'
  mtf "a rotation never goes back by itself" 's/if \(MSBDTVTurnNow\([^\n]*no answer"\); return; \}//'
  mtf "a rotation nobody kept is stored" 's/(    int turn = gTurnTry; gTurnTry = -1; XResHide\(\);)/$1 keep = YES;/'
  mtf "a rotation stays while a rate is tried" 's/    XTurnEnd\(NO, \@"another setting was chosen"\);\n//'
  mtf "a pulled cable leaves the rotation being tried" 's/    if \(gTurnTry >= 0\) \{ gTurnTry = -1; XResHide\(\); \}\n//'
  mtf "a refresh rate nobody kept is stored" 's/    XL\(\@"\[ext15\] Settings: %\@", want\);/    XModeKeep(want);/'
  mtf "the way back from a rate or HDR does not know what was there" 's/ : gModeWasHz;/ : 0;/; s/ : gModeWasHDR;/ : -1;/'
  mtf "a kept rate is stored as a resolution" 's/if \(mode\) XModeKeep\(mode\); else XResKeep\(on\);/XResKeep(on);/'
  mtf "a slow change is taken for a refused one" 's/left < kResSeconds - 4 && XResNoModes/XResNoModes/'
  mtf "the first choice of Sharpest is taken for the one kept" 's/gResTry = on != XResKept\(\) \? on : -1;/gResTry = on != (XResKept() == 1) ? on : -1;/'
  mtf "the mode from before is not written down" 's/    XResSetBefore\(gTVFirstDesc\);\n//'
  mtf "it stays written down after the try" 's/gResTry = -1; gModeTry = nil; XResHide\(\); XResSetBefore\(nil\);/gResTry = -1; gModeTry = nil; XResHide();/'
  mtf "a refused SDR twin is asked for again and again" 's/    if \(\[note isEqualToString:\[\@"2 " stringByAppendingString:key\]\]\) return nil;\n//'
  mtf "a refused SDR twin is not told about" 's/(    XResSetSDRNote\(\[\@"2 " stringByAppendingString:key\]\);\n)    XResSayReplug\(\);\n/$1/'
  mtf "a look after an unplug speaks for the next display" 's/    if \(plug != gResPlug\) return;\n//'
  mtf "a pulled cable keeps the choice" 's/    gResTry = -1; gModeTry = nil; XResHide\(\);\n    XL\(\@"\[ext15\] the resolution being tried is forgotten/    XResHide();\n    XL(\@"[ext15] the resolution being tried is forgotten/'
fi
[ $rc = 0 ] && echo "test-ext15resask: all pass" || echo "test-ext15resask: FAILED"
exit $rc
