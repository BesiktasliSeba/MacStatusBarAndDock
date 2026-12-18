#!/bin/bash
# Mac test of the 1.9.0 Mac Switcher animation fixes (245, from the 230 animation audits on iPadOS 16, 17 and 18 iPads):
#  F1 the close's spring goes to the render server before the pick's bring-forward (DMMSWClose): the pick's SpringBoard work held the first frame
#     150-300 ms after the tap (iPadOS 16-18 iPads);
#  F2 where no picture can be asked without waiting (iPadOS 16-18), the view's picture of the desktop under it is taken after the opening's
#     spring (DMMSWOpenShotLater / DMMSWOpenShotTry / DMMSWOpenShotWithoutViewOK, called from DMMSWOpenNow), not before its first frame.
# 245b (round 2): F3 the opening view goes to the render server at once (DMMSWOpenFlush, called by DMMSWOpenNow right after DMMSWBuild); F4 the
#  view's labels keep their shadow as a cached picture (DMMSWLabel, shouldRasterize): site checks and made-to-fail copies below.
# 308 (KT's iPadOS 18.5 recording, 17 Dec): the close sends the desktops' strip back up as it came down (DMMSWClose; Reduce Motion: a fade only, debug
#  /tmp/msw-close-old = in place, before): StripChecks in test-mswanimfix.m and two made-to-fail copies.
# 245c (review 250): F-1 the pick's bring-forward runs in DMMSWClose's own call right after the flush (245 queued it for the next turn; debug
#  /tmp/msw-pick-async = that way); F-3 the open picture waits while the screen turns (DMMSWTurnedSinceBuilt, also the tick's test) and one of the
#  other shape goes at a turn (DMMSWOpenShotTurned, called by the tick); F-4 iPadOS 15 takes no picture later; F-5 nor while the trackpad's swipe,
#  a menu of ours or the Stage Manager notice (DMMSWSMNoticeShown) is on, and a quit in the view drops the picture (DMMSWFlickQuit,
#  DMMSWPurgeOpenTiles); F-7 the screen-without-the-view call is looked up in one place.
# The real code is cut out of statusbar/MSBDMacSwitcher.m and run on the Mac against a model (test-mswanimfix.m: a virtual clock and main queue),
# built as a debug build (the debug flags /tmp/msw-pick-first and /tmp/msw-openshot-now give the order of before) and as a release build (flags not
# read). DMMSWOpenNow's own trace with F2 is test-switchermenus.sh's (its model has DMMSWOpenShotLater's answer). Then site checks and made-to-fail
# copies: the source can be given as a copy (MSB_MS=<path>), which is how each made-to-fail copy runs -- each must fail.
set -u
SELF="$(cd "$(dirname "$0")" && pwd)/$(basename "$0")"   # (the made-to-fail copies run this script again, from its own folder)
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
MS=${MSB_MS:-../statusbar/MSBDMacSwitcher.m}
q=${MSB_QUIET:-}
rc=0
say() { [ -z "$q" ] && echo "$@"; return 0; }
fnf() { awk -v s="$1" 'index($0, s) == 1 {f=1} f {print} f && /^}/ {exit}' "$2"; }
fnf 'static void DMMSWClose(DMMSWTile *pick, BOOL animated) {' "$MS" > "$W/close.inc"
{ grep -F 'static void DMMSWOpenShotDrop(void) { gMSWOpenShot = nil; gMSWOpenShotGen++; }' "$MS"; fnf 'static BOOL DMMSWTurnedSinceBuilt(void) {' "$MS"
  fnf 'static BOOL DMMSWOpenShotWithoutViewOK(void) {' "$MS"; fnf 'static void DMMSWOpenShotTry(NSUInteger gen, NSInteger did, int left) {' "$MS"
  fnf 'static BOOL DMMSWOpenShotLater(NSUInteger gen, NSInteger did) {' "$MS"; fnf 'static void DMMSWOpenShotTurned(void) {' "$MS"; } > "$W/openshot.inc"
if [ ! -s "$W/close.inc" ] || [ "$(grep -c '^static ' "$W/openshot.inc")" != 6 ]; then
    say "FAIL  DMMSWClose or the six open-picture functions are not in the source as whole pieces"; exit 1
fi
for mode in debug release; do
    flags=; [ "$mode" = debug ] && flags=-DDEBUG=1
    if ! clang -fobjc-arc $flags -Wall -Wno-unused-function -I"$W" -framework Foundation -framework CoreGraphics -o "$W/t-$mode" test-mswanimfix.m > "$W/build-$mode.txt" 2>&1; then
        say "FAIL  the model does not build with the cut code ($mode):"; [ -z "$q" ] && head -20 "$W/build-$mode.txt"; rc=1; continue
    fi
    if [ -z "$q" ]; then "$W/t-$mode" || rc=1; "$W/t-$mode" nomethod || rc=1
    else "$W/t-$mode" > /dev/null || rc=1; "$W/t-$mode" nomethod > /dev/null || rc=1; fi
done
# ---- site checks ----
ck() { if eval "$2"; then say "PASS  $1"; else say "FAIL  $1"; rc=1; fi; }
fnf 'static void DMMSWOpenNow(NSString *why) {' "$MS" > "$W/open.txt"
ck "DMMSWOpenNow asks DMMSWOpenShotLater only where no picture was asked without waiting, and keeps the waiting picture of before otherwise" \
   "grep -qF 'if (!asked && !DMMSWOpenShotLater(gen, did)) {' $W/open.txt && grep -qF 'gMSWOpenShot = DMMSWScreenWithoutView() ?: [DMMSWScreen() snapshotViewAfterScreenUpdates:NO];' $W/open.txt \
    && [ \$(grep -c 'DMMSWOpenShotLater(' $W/open.txt) = 1 ]"
ck "  ... the three open-picture functions are defined once each, right before DMMSWOpenNow, and called nowhere else (245c: UIKit's call also asked by DMMSWScreenWithoutView)" \
   "[ \$(grep -c '^static BOOL DMMSWOpenShotLater(' $MS) = 1 ] && [ \$(grep -c '^static void DMMSWOpenShotTry(' $MS) = 1 ] && [ \$(grep -c '^static BOOL DMMSWOpenShotWithoutViewOK(void) {' $MS) = 1 ] \
    && [ \$(grep -c '^static BOOL DMMSWOpenShotWithoutViewOK(void);' $MS) = 1 ] && [ \$(grep -c 'DMMSWOpenShotWithoutViewOK()' $MS) = 2 ] \
    && awk '/^static BOOL DMMSWOpenShotLater\\(/{a=NR} /^static void DMMSWOpenNow\\(NSString \\*why\\) \\{/{b=NR} END{exit !(a && b > a)}' $MS \
    && [ \$(grep -c 'DMMSWOpenShotLater(' $MS) = 2 ] && [ \$(grep -c 'DMMSWOpenShotTry(' $MS) = 3 ]"
ck "DMMSWClose flushes once, then the pick's bring-forward in the same call; queued for the next turn only behind the debug flag; both flags read in debug builds only" \
   "[ \$(grep -c '\\[CATransaction flush\\];' $W/close.inc) = 1 ] && [ \$(grep -cF 'if (pickNextTurn) DMMSWAsync(^{ DMMSWBringForward(pick); });' $W/close.inc) = 1 ] \
    && awk '/\\[CATransaction flush\\];/{f=NR} /^        if \\(pickNextTurn\\) DMMSWAsync\\(\\^\\{ DMMSWBringForward\\(pick\\); \\}\\);\$/{a=NR} /^        else DMMSWBringForward\\(pick\\);\$/{e=NR} END{exit !(f && a == f + 1 && e == a + 1)}' $W/close.inc \
    && [ \$(grep -c 'DMMSWAsync(' $W/close.inc) = 1 ] \
    && awk '/^#if DEBUG\$/{d=1} d && /pickFirst = DMTestFlag\\(\"\\/tmp\\/msw-pick-first\"\\);/{a=1} d && /pickNextTurn = DMTestFlag\\(\"\\/tmp\\/msw-pick-async\"\\);/{b=1} /^#endif\$/{d=0} END{exit !(a && b)}' $W/close.inc \
    && [ \$(grep -c 'DMTestFlag(\"/tmp/msw-pick-async\")' $W/close.inc) = 1 ]"
fnf 'static void DMMSWTick(void) {' "$MS" > "$W/tick.txt"
ck "245c F-3: the tick's turn test is DMMSWTurnedSinceBuilt, and as it sees a turn the open picture of the other shape goes (DMMSWOpenShotTurned, right after gMSWTurnAt is set)" \
   "grep -qF '    if (DMMSWTurnedSinceBuilt()) {' $W/tick.txt && awk '/^        gMSWTurnAt = now;\$/{a=NR} /^        DMMSWOpenShotTurned\\(\\);/{b=NR} END{exit !(a && b == a + 1)}' $W/tick.txt \
    && [ \$(grep -c 'DMMSWOpenShotTurned()' $MS) = 1 ] && [ \$(grep -c 'DMMSWTurnedSinceBuilt()' $MS) = 2 ] && ! grep -q 'portraitNow' $W/tick.txt"
ck "245c F-5: a quit in the open view drops the open picture -- Swipe Up to Quit before its flight, and the user-quit purge once it took the app's windows out" \
   "fnf '__attribute__((noinline)) static void DMMSWFlickQuit(DMMSWTile *t, NSString *how) {' $MS > $W/flick.txt && fnf 'static void DMMSWPurgeOpenTiles(NSString *b) {' $MS > $W/purge.txt \
    && awk '/^    DMMSWOpenShotDrop\\(\\);/{d=NR} /animateWithDuration:flight/{a=NR} END{exit !(d && a && d < a)}' $W/flick.txt \
    && awk '/^    if \\(!drop.count\\) return;\$/{c=NR} /^    DMMSWOpenShotDrop\\(\\);/{d=NR} /^    DMMSWLayOutTiles\\(\\);\$/{l=NR} END{exit !(c && d > c && l > d)}' $W/purge.txt"
ck "245c F-5: the Stage Manager notice counts as shown while its root is up (fading in or out); F-7: the screen without the view asks DMMSWOpenShotWithoutViewOK, no probe of its own" \
   "grep -qF 'static BOOL DMMSWSMNoticeShown(void) { return gMSWSMNoteRoot != nil; }' $MS && fnf 'static UIView *DMMSWScreenWithoutView(void) {' $MS | grep -qF 'if (!DMMSWOpenShotWithoutViewOK()) return nil;' \
    && ! fnf 'static UIView *DMMSWScreenWithoutView(void) {' $MS | grep -q 'static int has' && [ \$(grep -c '_snapshotExcludingWindows:withRect:\", @\"@@:@' $MS) = 1 ]"
ck "245b F3: DMMSWOpenFlush flushes the opening to the render server (only the debug flag of before stops it), defined once before DMMSWOpenNow" \
   "fnf 'static void DMMSWOpenFlush(void) {' $MS | grep -qF '[CATransaction flush];' && fnf 'static void DMMSWOpenFlush(void) {' $MS | grep -qF 'if (DMTestFlag(\"/tmp/msw-open-atcommit\")) return;' \
    && [ \$(grep -c '^static void DMMSWOpenFlush(void) {' $MS) = 1 ] && awk '/^static void DMMSWOpenFlush\\(void\\) \\{/{a=NR} /^static void DMMSWOpenNow\\(NSString \\*why\\) \\{/{b=NR} END{exit !(a && b > a)}' $MS"
ck "  ... DMMSWOpenNow calls it once, on the line right after building the view, and nothing else does" \
   "[ \$(grep -c 'DMMSWOpenFlush();' $MS) = 1 ] && awk '/^    DMMSWBuild\\(YES\\);\$/{a=NR} /^    DMMSWOpenFlush\\(\\);\$/{b=NR} END{exit !(a && b == a + 1)}' $W/open.txt"
ck "245b F4: DMMSWLabel keeps each label with its shadow as a cached picture at the screen's scale (only the debug flag of before stops it)" \
   "fnf 'static UILabel *DMMSWLabel(NSString *text, CGFloat size, UIFontWeight weight) {' $MS | grep -qF 'if (!DMTestFlag(\"/tmp/msw-labellive\")) { l.layer.shouldRasterize = YES; l.layer.rasterizationScale = [UIScreen mainScreen].scale; }'"
# ---- made-to-fail copies (each must fail) ----
if [ -z "${MSB_MS:-}" ]; then
    mut() {   # mut <name> <from> <to>: a copy of the source with <from> (found exactly once) made <to>; this script on it must fail
        if ! python3 -I -c 'import sys; s=open(sys.argv[1]).read(); a=sys.argv[3]; assert s.count(a)==1, "not once: "+a; open(sys.argv[2],"w").write(s.replace(a, sys.argv[4]))' "$MS" "$W/mut-$1.m" "$2" "$3" 2> "$W/mut-$1.err"; then
            say "FAIL  made-to-fail $1: its line is not in the source once"; rc=1; return
        fi
        if MSB_MS="$W/mut-$1.m" MSB_QUIET=1 bash "$SELF" > "$W/mut-$1.txt" 2>&1; then say "FAIL  made-to-fail $1 passed"; rc=1; else say "PASS  made-to-fail: $1 fails"; fi
    }
    mut "pick-before-spring" '    if (pick && pickFirst) DMMSWBringForward(pick);' '    if (pick) DMMSWBringForward(pick);'
    mut "no-flush" '        [CATransaction flush];   // (the spring to the render server now' '        (void)0;   // (the spring to the render server now'
    mut "picture-during-spring" '(MSBReduceMotion() ? kMSBRMDuration : 0.36) + 0.40;' '(MSBReduceMotion() ? kMSBRMDuration : 0.36) + 0.0;'
    mut "picture-block-next-turn" '    DMMSWAfter(settle, ^{ DMMSWOpenShotTry(gen, did, 6); });' '    DMMSWAsync(^{ DMMSWAfter(settle, ^{ DMMSWOpenShotTry(gen, did, 6); }); });'
    mut "picture-while-busy" '    if (gMSWTrack || gMSWDragTile || gMSWDropping || gMSWDropFinish || gMSWSlRoot || gMSWScrollTile || gMSWTurnAt > 0 || DMMSWTurnedSinceBuilt() || DMMenusOfOursShown() || DMMSWSMNoticeShown()) {' '    if (0) {'
    mut "picture-after-drop" '    if (gen != gMSWOpenShotGen || !gMSWOpen' '    if (!gMSWOpen'
    mut "other-display-later" '    if (!DMMSWIsMain() || [NSProcessInfo' '    if ([NSProcessInfo'
    mut "open-not-asking" '        if (!asked && !DMMSWOpenShotLater(gen, did)) {' '        if (!asked) {'
    mut "debug-flag-in-release" $'    BOOL pickFirst = NO, pickNextTurn = NO;\n#if DEBUG\n    pickFirst = DMTestFlag("/tmp/msw-pick-first");\n    pickNextTurn = DMTestFlag("/tmp/msw-pick-async");\n#endif' $'    BOOL pickFirst = DMTestFlag("/tmp/msw-pick-first"), pickNextTurn = DMTestFlag("/tmp/msw-pick-async");'
    mut "open-at-commit" $'    DMMSWBuild(YES);\n    DMMSWOpenFlush();' '    DMMSWBuild(YES);'
    mut "open-flush-gone" $'    if (DMTestFlag("/tmp/msw-open-atcommit")) return;\n    [CATransaction flush];' '    if (DMTestFlag("/tmp/msw-open-atcommit")) return;'
    mut "labels-live" 'if (!DMTestFlag("/tmp/msw-labellive")) { l.layer.shouldRasterize = YES;' 'if (0) { l.layer.shouldRasterize = YES;'
    # 245c (review 250)
    mut "pick-next-turn-again" '        else DMMSWBringForward(pick);' '        else DMMSWAsync(^{ DMMSWBringForward(pick); });'
    mut "picture-mid-turn" 'gMSWTurnAt > 0 || DMMSWTurnedSinceBuilt() || ' ''
    mut "picture-turn-unseen" ' || DMMSWTurnedSinceBuilt() || DMMenusOfOursShown()' ' || DMMenusOfOursShown()'
    mut "half-turn-unseen" '(DMMSWIsMain() && DMMSWTurnKey() != gMSWBuiltTurn)' 'NO'
    mut "picture-during-swipe" 'gMSWSlRoot || gMSWScrollTile || ' 'gMSWSlRoot || '
    mut "picture-under-menu" ' || DMMenusOfOursShown()' ''
    mut "picture-under-notice" ' || DMMSWSMNoticeShown()) {' ') {'
    mut "turn-keeps-other-shape" '    if (!gMSWOpenShot || CGSizeEqualToSize(gMSWOpenShot.bounds.size, DMMSWScreen().bounds.size)) return;' '    if (1) return;'
    mut "turn-drops-half-turn" '    if (!gMSWOpenShot || CGSizeEqualToSize(gMSWOpenShot.bounds.size, DMMSWScreen().bounds.size)) return;' '    if (!gMSWOpenShot) return;'
    mut "tick-forgets-turned" '        DMMSWOpenShotTurned();   // (245c' '        (void)0;   // (245c'
    mut "picture-later-on-15" ' || [NSProcessInfo processInfo].operatingSystemVersion.majorVersion < 16' ''
    # 308 (KT's iPadOS 18.5 recording): the strip goes back up on the close; with Reduce Motion it fades only
    mut "strip-left-in-place" '        if (stripUp > 0) strip.transform = CGAffineTransformMakeTranslation(0, -stripUp);' '        (void)strip;'
    mut "strip-up-with-reduce-motion" ' && !MSBReduceMotion() && !DMTestFlag("/tmp/msw-close-old") ? gMSWStripH : 0;' ' && !DMTestFlag("/tmp/msw-close-old") ? gMSWStripH : 0;'
    mut "flick-keeps-picture" $'    DMMSWOpenShotDrop();   // (245c, review 250 F-5: the picture of the desktop from when the view opened shows the app\'s window still -- one' $'    (void)0;   // (245c, review 250 F-5: the picture of the desktop from when the view opened shows the app\'s window still -- one'
    mut "purge-keeps-picture" $'    DMMSWOpenShotDrop();   // (245c, review 250 F-5: the picture of the desktop from when the view opened shows that app\'s window still' $'    (void)0;   // (245c, review 250 F-5: the picture of the desktop from when the view opened shows that app\'s window still'
    mut "notice-never-shown" '{ return gMSWSMNoteRoot != nil; }' '{ return NO; }'
fi
exit $rc
