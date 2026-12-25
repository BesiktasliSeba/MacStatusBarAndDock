#!/bin/bash
# test-mswsides.sh: with Stage Manager the desktops beside the one on screen each have a picture of their own on the slide, in the shape the iPad
# stands in, and a lifted side swipe asks the desktops, not the pictures, whether there is one that way (KT, iPadOS 18.5, 25 Dec 2026: seven followed
# swipes to the empty desktop on the right went back; a desktop slid in in portrait on an iPad in landscape). See test-mswsides.m.
# The real functions are cut out of statusbar/MSBDMacSwitcher.m (MSW_M: another copy, e.g. the code before the repair) and run on the Mac (Mac
# Catalyst); then the site checks; then made-to-fail copies: each takes one part of the repair out and must fail.
cd "$(dirname "$0")" || exit 1
SDK=$(xcrun --show-sdk-path 2>/dev/null || echo /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
[ -d "$FW/UIKit.framework" ] || { echo "FAIL  no Mac Catalyst UIKit in $SDK"; exit 1; }
W=$(mktemp -d); trap 'rm -rf "${W:?}"' EXIT
M0=${MSW_M:-../statusbar/MSBDMacSwitcher.m}
fn() { awk -v h="$2" 'index($0, h) == 1 {f=1} f {print} f && /^[}]/ {exit}' "$1"; }   # one function of a file, from its first line
FNS=('static void DMMSWSlPut(UIView *pic, CGRect r) {' 'static BOOL DMMSWSlBegin(UIView *old, UIView *leftPic, UIView *rightPic) {'
     'static void DMMSWSlSetOffset(CGFloat o) {' 'static CGFloat DMMSWRubber(CGFloat a, CGFloat d) {' 'static CGFloat DMMSWTrackOffset(CGFloat raw) {'
     'static UIView *DMMSWSMNotOnStrip(UIView *pic) {' 'static CALayer *DMMSWSMHomeBackdropSource(CGRect b) {' 'static BOOL DMMSWSMHomeBackdropOK(CGRect b) {'
     'static UIView *DMMSWSMHomeBackdrop(CGRect b) {'
     'static void DMMSWSMNoteWinScreen(NSString *k) {' 'static CGRect DMMSWSMPlaceIn(NSArray *w, CGRect b, BOOL *turned) {'
     'static UIView *DMMSWSMComposedDesktop(NSInteger did, CGRect b) {' 'static UIView *DMMSWSMDeskPicture(NSInteger did, CGRect b) {'
     'static UIView *DMMSWDeskPicture(NSUInteger i, CGRect b) {' 'static UIView *DMMSWSlPicAt(NSInteger k) {' 'static UIView *DMMSWSlEnsurePic(NSInteger k, NSUInteger place) {'
     'static BOOL DMMSWTrackEngage(CGFloat x) {' 'static NSInteger DMMSWTrackDecide(CGFloat o, CGFloat v) {')
NEW='static void DMMSWSMNoteWinScreen(NSString *k) {'
one() { fn "$1" "$2" | awk 'NR == 1 { o = gsub(/[{]/, "{"); c = gsub(/[}]/, "}"); if (o == c) { print; exit } } { print }'; }   # (a function on one line ends there)

run() {   # $1 MSBDMacSwitcher.m, $2 work dir, $3 quiet; 0 all pass, 1 a check failed, 99 not built
  local M=$1 d=$2 q=$3 h n
  mkdir -p "$d"
  { echo 'static NSMutableDictionary<NSString *, NSString *> *gMSWSMWinScreen;'
    for h in "${FNS[@]}"; do
      if [ -z "$(fn "$M" "$h")" ]; then
        # (the code before the repair has neither: the test's stand-ins say what it did)
        case "$h" in "$NEW") echo 'static void DMMSWSMNoteWinScreen(NSString *k) { }';; *DMMSWSMPlaceIn*) ;; *) echo "FAIL  $M: no function starting \"$h\"" >&2; return 99;; esac
      else one "$M" "$h" | sed 's/\[UIScreen mainScreen\]\.bounds/gScreen/g'; fi   # (the test's iPad, not this Mac's screen)
    done; } > "$d/msw-real.inc" || return 99
  clang -target "$(uname -m)-apple-ios14.0-macabi" -isysroot "$SDK" -iframework "$FW" -F "$FW" -L"$SDK/System/iOSSupport/usr/lib" \
        -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable -Wno-unused-but-set-variable -Wno-deprecated-declarations -Werror=implicit-function-declaration -I"$d" \
        -framework UIKit -framework CoreGraphics -framework QuartzCore -o "$d/t" test-mswsides.m 2> "$d/cc.txt" || { head -20 "$d/cc.txt"; echo "FAIL  the real code did not build"; return 99; }
  "$d/t" > "$d/out"; n=$?
  [ -n "$q" ] || cat "$d/out"
  /usr/bin/grep -q ' checks, ' "$d/out" || { echo "FAIL  the test ended before its last line"; return 99; }
  FAILS=$(/usr/bin/grep -c '^FAIL' "$d/out")
  return $n
}
rc=0
run "$M0" "$W/real"; [ $? = 0 ] || rc=1
c() { if (eval "$2") >/dev/null 2>&1; then echo "PASS  $1"; else echo "FAIL  $1"; rc=1; fi; }
c "the strip draws a desktop again whose picture was taken the other way, with Stage Manager" \
  "/usr/bin/grep -qF 'BOOL otherShape = shot && DMSMEngine() && !CGSizeEqualToSize(shot.bounds.size, b.size);' '$M0' && /usr/bin/grep -qF 'if (did && (!shot || otherShape || ![gMSWShotSet[did] isEqualToArray:' '$M0'"
c "every place of an away window that is noted has the screen's shape noted with it" \
  "fn '$M0' 'static void DMMSWSMLeave(NSInteger fromId) {' | /usr/bin/grep -A1 -F 'gMSWWinFrame[k] = NSStringFromCGRect(r);' | /usr/bin/grep -qF 'DMMSWSMNoteWinScreen(k);' && /usr/bin/grep -qF '{ gMSWWinFrame[b] = NSStringFromCGRect(r); DMMSWSMNoteWinScreen(b); }' '$M0'"
c "a window's place that goes over to its app's record takes the shape noted with it" \
  "/usr/bin/grep -qF 'if (gMSWSMWinScreen[k]) gMSWSMWinScreen[DMSMKeyBundle(k)] = gMSWSMWinScreen[k];' '$M0'"
if [ -z "$MSW_M" ]; then
  echo "-- made-to-fail copies (each must fail)"
  k=0
  mtf() {   # $1 what, $2 perl expression (the whole file at once)
    local d="$W/m$((++k))" n
    mkdir -p "$d"; perl -0777 -pe "$2" "$M0" > "$d/M.m"
    cmp -s "$d/M.m" "$M0" && { echo "FAIL  made-to-fail copy \"$1\": nothing changed"; rc=1; return; }
    run "$d/M.m" "$d/w" q; n=$?
    if [ $n = 1 ]; then echo "PASS  caught: $1 ($FAILS check(s) fail)"; else echo "FAIL  not caught: $1"; rc=1; fi
  }
  ONEHOME='s/return DMTestFlag\("\/tmp\/msw-onehome"\) \? /return 1 ? /'
  PICDECIDE='s/if \(DMTestFlag\("\/tmp\/msw-picdecide"\) && /if (1 \&\& /'
  mtf "one view of the Home Screen's picture for every empty desktop, the lift asking the pictures (as 1.9.5: KT's swipes to the right)" "$ONEHOME; $PICDECIDE"
  mtf "only the one view for every empty desktop (the right side black)" "$ONEHOME"
  mtf "only the lift asking the pictures" "$PICDECIDE"
  mtf "the lift asking nobody (past the last desktop)" 's/    if \(to < 0 \|\| to >= \(NSInteger\)gMSWDesks\.count\) return 0;[^\n]*\n//'
  mtf "a desktop's picture taken the other way used (as 1.9.5: the portrait desktop)" 's/    if \(shot && CGSizeEqualToSize\(shot\.bounds\.size, b\.size\) && \[gMSWShotSet/    if (shot \&\& [gMSWShotSet/'
  mtf "the Home Screen's picture taken the other way used" 's/    if \(!h \|\| !CGSizeEqualToSize\(h\.bounds\.size, b\.size\)\) return nil;/    if (!h) return nil;/'
  mtf "the windows at the places of the other shape" 's/    if \(same\) return was;\n/    return was;\n/'
  mtf "a window's picture of the other shape stretched into its place" 's/        if \(pic && !turned\) \{/        if (pic) {/'
  mtf "the slide's resistance asking the pictures (632, F5)" 's/BOOL has = raw > 0 \? gMSWCur > 0 : gMSWCur \+ 1 < gMSWDesks\.count;/BOOL has = gMSWSlSide[raw > 0 ? 0 : 1] != nil;/'
  mtf "a side left without a picture stays so" 's/\n        if \(gMSWCur > 0\) \(void\)DMMSWSlEnsurePic[^\n]*\n[^\n]*DMMSWSlEnsurePic\(1, gMSWCur \+ 1\);//'
  mtf "the shared picture's own view not kept (632, F3)" 's/objc_getAssociatedObject\(h, kMSWSlotKey\) \?: h,/objc_getAssociatedObject(h, kMSWSlotKey),/'
  mtf "a window with no place noted left out (632, F4)" 's/        if \(CGRectIsNull\(r\) \|\| CGRectIsEmpty\(r\)\) continue;/        if (!gMSWWinFrame[w[3]]) continue;/'
fi
[ $rc = 0 ] && echo "PASS  test-mswsides" || echo "FAIL  test-mswsides"
exit $rc
