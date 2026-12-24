#!/bin/bash
# test-closedplace.sh: a window closed while its app runs opens again where it was, at that size, until the app quits -- on every engine, iPad
# and TV (its nine traps: see test-closedplace.m).
# Before: Aerial 5.x, Zetsu and MilkyWay4 did (gLastWindowFrames), but an app's exit forgot the place of a window still open; Aerial 3.0 opened
# it where 3.0 opens a window; our Stage Manager engine kept nothing of a closed window and opened it as a new one.
# The real code runs on the Mac (cut out of the tweak's files, release and DEBUG, against stand-ins for SpringBoard), then the sites it cannot run, then
# made-to-fail copies: each takes one part of the fix out and must fail.
# B5_SRC: another tree (its statusbar/ and common/), e.g. the code before the fix: its checks fail.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
SRC0=${B5_SRC:-..}
L=statusbar/MSBDLegacyEngines.x; PL=statusbar/MSBDStagePlacement.x; MO=statusbar/MSBDStageModel.x; DR=statusbar/MSBDStageDragResize.x; SM=statusbar/MSBDStageManager.x
MS=statusbar/MSBDMacSwitcher.m; AH=statusbar/MSBDAppMenusHost.x
fnof() { awk -v head="$2" 'index($0, head) == 1 {f=1} f {print} f && /^}/ {exit}' "$1"; }   # (one function, by its first line)
CUTS=('static NSMutableDictionary<NSString *, NSDictionary *> *gSMSeen;' 'static NSMutableDictionary<NSString *, NSDictionary *> *gSMClosedPlaces;' 'static BOOL gSMClosedOld'
      'static NSMutableDictionary<NSString *, NSDictionary *> *DMSMClosedPlaces(void) {' 'static void DMSMClosedPlacesFirstLook(void) {' 'static void DMSMSeenLook(BOOL now) {' 'static void DMSMClosedLook(NSString *app) {'
      'static CGRect DMSMClosedPlaceOn(NSString *key, id identity, CGSize scr) {' 'static void DMSMClosedPlaceForgetApp(NSString *bundle, NSString *why) {' 'static void DMSMClosedPlaceSizeChanged(NSString *bundle) {'
      'static NSMutableSet<NSString *> *gExitKeptPlaces;' 'static BOOL DMAppWindowOpenAnywhere(NSString *b) {' 'static void DMAppExitPlaces(NSString *bundleID) {'
      'static void DMAppExitPlacesTick(void) {' 'static CGRect DMAerialOpeningFor(NSString *bundleID, CGRect usable) {')

run() {   # $1 a tree copy, $2 work dir, $3 quiet; the number of failed checks
  local T=$1 d=$2 q=$3 n=0 out dbg h c S=$1/all.txt
  mkdir -p "$d"; : > "$d/b5-cut.inc"
  cat "$T"/statusbar/*.x "$T"/statusbar/*.m | sed 's/^MSBD_[A-Z_]*_SHARED /static /' > "$S"   # (every module's text, the shared functions as they were: static)
  sc() { if eval "$2"; then [ -n "$q" ] || echo "PASS  $1"; else [ -n "$q" ] || echo "FAIL  $1"; n=$((n + 1)); fi; }
  local cut=1
  for c in "${CUTS[@]}"; do
    if [[ $c == *'{' ]]; then fnof "$S" "$c" > "$d/one.txt"; else awk -v head="$c" 'index($0, head) == 1 {print; exit}' "$S" > "$d/one.txt"; fi   # (a variable: its line)
    [ -s "$d/one.txt" ] || { [ -n "$q" ] || echo "FAIL  the tweak has no \"$c\""; n=$((n + 1)); cut=0; continue; }
    cat "$d/one.txt" >> "$d/b5-cut.inc"
  done
  fnof "$S" 'static void DMCascadeStage(UIView *stage) {' > "$d/cascade.txt"
  awk 'index($0, "    BOOL a3Sized = ") == 1 {print; f=1; next} f && index($0, "a3Sized") {if (index($0, "    if (") == 1 && $0 ~ /\{$/) {print; ok=1}; exit} END {exit !ok}' "$d/cascade.txt" > "$d/a3-real.inc" \
    || { [ -n "$q" ] || echo "FAIL  no a3Sized line and its branch in DMCascadeStage"; n=$((n + 1)); cut=0; }
  printf '        return YES;\n    }\n' >> "$d/a3-real.inc"
  if [ ! -f "$T/statusbar/SMClosedPlace.h" ]; then [ -n "$q" ] || echo "FAIL  no statusbar/SMClosedPlace.h (the Stage Manager engine's places)"; n=$((n + 1)); cut=0; fi
  if [ $cut = 1 ]; then
    for dbg in 0 1; do
      clang -DDEBUG=$dbg -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable -Werror=implicit-function-declaration -I"$d" -I"$T/statusbar" -I"$T/common" \
            -framework Foundation -framework CoreGraphics -o "$d/t$dbg" test-closedplace.m 2>"$d/cc$dbg.txt" \
        || { [ -n "$q" ] || { /usr/bin/grep -E 'error' "$d/cc$dbg.txt" | head -8; echo "FAIL  the real code did not build (DEBUG=$dbg)"; }; n=$((n + 1)); cut=0; break; }
    done
  fi
  if [ $cut = 1 ]; then
    out=$("$d/t0"); h=$?; n=$((n + h)); [ -n "$q" ] || echo "$out"
    out=$("$d/t1"); c=$?
    if [ $c != $h ]; then [ -n "$q" ] || echo "FAIL  the DEBUG build answers otherwise ($c failed checks, release $h)"; n=$((n + 1)); else [ -n "$q" ] || echo "PASS  the DEBUG build answers the same"; fi
  fi
  # (the sites the run cannot reach)
  local C=$d/cascade.txt
  fnof "$S" 'static BOOL DMWindowedLaunch(NSString *bundleID) {' > "$d/launch.txt"
  fnof "$S" 'static void DMMSWRelaunchAt(NSString *b, BOOL afterMWClose) {' > "$d/relaunch.txt"
  fnof "$S" 'static id DMSMJoinAttributesOn(NSString *key, id frontAttrs, BOOL windowed, long newest, id stage, id identity) {' > "$d/join.txt"
  fnof "$S" 'static void DMSMWatchTurn(void) {' > "$d/turn.txt"
  fnof "$S" 'static void DMSMSelfCheck(void) {' > "$d/check.txt"
  fnof "$S" 'static void DMSMStateWrite(void) {' > "$d/write.txt"
  { fnof "$S" 'static BOOL DMSMForgetPlacesOf(NSString *bundle) {'; fnof "$S" 'static void DMSMForgetApp(NSString *bundle) {'; } > "$d/forget.txt"
  fnof "$S" 'static void DMSMAppSizeForgetPlace(NSString *bundle) {' > "$d/size.txt"; fnof "$S" 'static void DMAppSizeWriteSMPreZoom(void) {' > "$d/sizewrite.txt"
  fnof "$S" 'static BOOL DMSMToggleZoom(NSString *key) {' > "$d/zoom.txt"
  fnof "$S" '- (void)dm_pan:(UIPanGestureRecognizer *)g {' > "$d/pan.txt"
  awk 'index($0, "%group AppExitForget") == 1 {f=1} f {print} f && index($0, "%end") == 1 {exit}' "$S" > "$d/hook.txt"
  sc "trap 4: Aerial 3.0's own window is moved like 5.x's -- a3Sized no longer holds a last place of ours out; the target is Aerial's opening frame (the place, else a new window's)" \
     "/usr/bin/grep -qxF '    BOOL a3Sized = gAerialFlavor == 3 && DMActiveEngine() == DMEngineAerial;' $C && /usr/bin/grep -qF '        CGRect want = DMAerialOpeningFor(me, usable);' $C \
      && /usr/bin/grep -qxF '        if (remembered) ownPlace = YES;' $C"
  sc "  ... our windowed launch asks Aerial for that same frame (Aerial 3.0 opens at the frame asked)" \
     "/usr/bin/grep -qxF '    CGRect target = DMAerialOpeningFor(bundleID, DMLayoutFrame(@\"fill\"));' $d/launch.txt && ! /usr/bin/grep -qF 'CGRect target = DMOpeningWindowFrameFor(bundleID);' $d/launch.txt"
  sc "trap 8: the Mac Switcher's window whose app iPadOS ended hands its place to every engine before the launch (Aerial's cascade, Zetsu's and MilkyWay4's adoption)" \
     "awk 'index(\$0, \"    if (placed) { if (!gLastWindowFrames) gLastWindowFrames = [NSMutableDictionary dictionary]; gLastWindowFrames[b] = [NSValue valueWithCGRect:f]; }\") == 1 {a=NR} index(\$0, \"    if (e == DMEngineZetsu || e == DMEngineMilkyWay) {\") == 1 {b=NR} END {exit !(a && b && a < b)}' $d/relaunch.txt \
      && [ \"\$(/usr/bin/grep -c 'gLastWindowFrames\[b\] = ' $d/relaunch.txt)\" = 1 ]"
  sc "trap 8: the exit hook notes the exit, then its places go through DMAppExitPlaces (on the main thread) -- no forget of its own any more" \
     "awk 'index(\$0, \"    if (bundleID.length) { if (!gAppExitedAt) gAppExitedAt = [NSMutableDictionary dictionary]; gAppExitedAt[bundleID] = @(CACurrentMediaTime()); }\") == 1 {a=NR} index(\$0, \"        if ([NSThread isMainThread]) DMAppExitPlaces(b); else dispatch_async(dispatch_get_main_queue(), ^{ DMAppExitPlaces(b); });\") == 1 {b=NR} END {exit !(a && b > a)}' $d/hook.txt \
      && ! /usr/bin/grep -q 'removeObjectForKey' $d/hook.txt"
  sc "  ... the 0.2 s tick watches a place kept at an exit (DMAppExitPlacesTick)" "[ \"\$(/usr/bin/grep -c '^    DMAppExitPlacesTick();' \"$T/$SM\")\" = 1 ]"
  sc "  ... the exit hook is installed with the Stage Manager engine's hooks too (it was only the Aerial / Zetsu / MilkyWay4 set-ups')" \
     "awk 'index(\$0, \"    if (gSMCheckOK) {\") == 1 {f=1} f && index(\$0, \"        DMInstallAppExitForget();\") == 1 {ok=1} f && index(\$0, \"    } else {\") == 1 {exit} END {exit !ok}' $d/check.txt"
  sc "  ... and our force quit forgets the place too (DMSMForgetApp)" "/usr/bin/grep -qF 'if (DMSMClosedPlaces()[bundle]) { [DMSMClosedPlaces() removeObjectForKey:bundle]; placesGone = YES; }' $d/forget.txt && /usr/bin/grep -qF 'if (DMSMForgetPlacesOf(bundle)) DMSMStateWrite();' $d/forget.txt"
  sc "trap 7: a size picked in App Window Sizes forgets the place (in memory and in the file) and makes an open window's frame none" \
     "/usr/bin/grep -qxF '    DMSMClosedPlaceSizeChanged(bundle);' $d/size.txt && /usr/bin/grep -qF 'if (closed.count) st[@\"closed\"] = closed; else [st removeObjectForKey:@\"closed\"];' $d/sizewrite.txt"
  sc "traps 1, 2, 6: the turn's look notes every window while its app runs (also under the App Switcher) and decides the closed ones with nothing moving -- whether or not there are turn notes" \
     "/usr/bin/grep -qxF '        if (!turnPending) DMSMSeenLook(NO);' $d/turn.txt \
      && /usr/bin/grep -qxF '        if (!turnPending && !DMSwitcherVisible() && !gMSWSwitching && !DMSMGestureLive() && !DMSMWorkspaceBusy()) DMSMClosedLook(nil);' $d/turn.txt \
      && ! fnof $S 'static void DMSMClosedLook(NSString *app) {' | /usr/bin/grep -q 'gSMTurnLayout\|gSMTurnFrames\|DMSMTurnLayouts'"
  sc "trap 2: our move's drop notes the window where it was dropped at once" \
     "awk 'index(\$0, \"        else if (b.width > 0 && b.height > 0) DMSMSetWindowGeometry(w, CGPointMake(mid.x / b.width, mid.y / b.height), CGSizeZero);\") == 1 {a=NR} index(\$0, \"        DMSMSeenLook(YES);\") == 1 {b=NR} END {exit !(a && b == a + 1)}' $d/pan.txt"
  sc "traps 3, 5, 9: the join's window with no size of its own takes the app's place on its display (the green light's way back too), not Fill, kept by the own-place cascade" \
     "/usr/bin/grep -qxF '                CGRect closedAt = DMSMClosedPlaceOn(key, onDisplay, scr);' $d/join.txt && /usr/bin/grep -qF 'BOOL opensFree = MSBDOpensFree(app, DMNewWindowsFillFor(onDisplay), reopened, false);' $d/join.txt \
      && /usr/bin/grep -qxF '                CGRect opening = reopened ? closedAt : DMSMOpeningFrameIn(bundle, u, scr, onDisplay, &atFill);' $d/join.txt \
      && /usr/bin/grep -qxF '                CGRect placed = atFill ? opening : MSBDWindowCascadeIn(opening, others, n, u, reopened, &how);' $d/join.txt \
      && /usr/bin/grep -qF 'back = DMSMJoinAttributes(wk, attrs, YES, t - 1, stage);' $d/zoom.txt"
  sc "  ... Fit's question before the launch gives the same answer (review 1.8.3 F5)" \
     "/usr/bin/grep -qxF 'static BOOL DMSMOpensAtOwnSize(NSString *key) { return DMSMAttrsOwnSize(DMSMOwnAttrsFor(key, YES, NULL)) || !CGRectIsNull(DMSMClosedPlaceOn(key, nil, [UIScreen mainScreen].bounds.size)); }' $S"
  sc "a respring keeps it: written with the engine's state" "/usr/bin/grep -qF '{ NSDictionary *closed = DMSMClosedPlacesForFile(DMSMClosedPlaces()); if (closed.count) st[@\"closed\"] = closed; }' $d/write.txt"
  return $n
}

mk() {   # mk <dir> <tree>: the files the checks read
  mkdir -p "$1/statusbar" "$1/common"
  cp "$2"/statusbar/*.x "$2"/statusbar/*.m "$2"/statusbar/*.h "$1/statusbar/" && cp "$2"/common/*.h "$1/common/"
}
mk "$W/real" "$SRC0" || { echo "FAIL  no tree at $SRC0"; exit 1; }
run "$W/real" "$W/w-real" ""; rc=$?
[ $rc = 0 ] && echo "PASS  every check ($([ -n "$B5_SRC" ] && echo "$B5_SRC" || echo 'this tree'))" || echo "FAIL  $rc check(s) failed"
if [ -z "$B5_SRC" ]; then
  echo "-- made-to-fail copies (each must fail)"
  mtf() {   # $1 what, $2 the file it changes (in the tree), $3 a perl expression on it
    local d="$W/m$((++k))"
    mkdir -p "$d"; cp -R "$W/real/." "$d/"; perl -0pi -e "$3" "$d/$2"
    cmp -s "$d/$2" "$W/real/$2" && { echo "FAIL  made-to-fail copy \"$1\": nothing changed"; rc=1; return; }
    run "$d" "$d/w" q; local n=$?
    if [ $n -gt 0 ]; then echo "PASS  caught: $1 ($n check(s) fail)"; else echo "FAIL  not caught: $1"; rc=1; fi
  }
  k=0
  mtf "the rule without the exit (a swipe-quit's window leaves a place)" common/WindowSize.h 's/return seenRunningAt > 0\.0 && !\(exitedAt > 0\.0 && exitedAt >= seenRunningAt\);/return seenRunningAt > 0.0;/'
  mtf "a window noted with its app not running (a dead window, a quit's window seen after its exit)" statusbar/SMClosedPlace.h 's/if \(!seen \|\| !\[key isKindOfClass:\[NSString class\]\] \|\| !key\.length \|\| !running\) return;/if (!seen || ![key isKindOfClass:[NSString class]] || !key.length) return;/'
  mtf "two windows gone in one look: the first, not the one used last (trap 9)" statusbar/SMClosedPlace.h 's/if \(!was \|\| t > wt \|\| \(t == wt && \[r\[\@"o"\] longLongValue\] > \[was\[\@"o"\] longLongValue\]\)\) best\[b\] = r;/if (!was) best[b] = r;/'
  mtf "the place used on any display (a TV window's place on the iPad)" statusbar/SMClosedPlace.h 's/ \|\| \(on \? YES : NO\) != \(main \? YES : NO\)\) return CGRectNull;/) return CGRectNull;/'
  mtf "the place not scaled after a turn" statusbar/SMClosedPlace.h 's/    if \(scr\.width > 1\.0 && scr\.height > 1\.0 && !CGSizeEqualToSize\(was, scr\)\)\n/    if (0)\n/'
  mtf "no bound on the places" statusbar/SMClosedPlace.h 's/while \(closed\.count > kDMSMClosedPlacesMax\) \{/while (0) {/'
  mtf "where a window opens, no look for its app first (a quick reopen opens as a new window)" $PL 's/    DMSMClosedLook\(b\);\n    return DMSMClosedPlaceIn/    return DMSMClosedPlaceIn/'
  mtf "the look under a gesture" $PL 's/!gSMTurnStartSettled \|\| gMSWSwitching \|\| DMSMGestureLive\(\)\) return;/!gSMTurnStartSettled || gMSWSwitching) return;/'
  mtf "the look's per-app decision taking every app's windows" $PL 's/DMSMClosedTake\(gSMSeen, present, gAppExitedAt, DMSMClosedPlaces\(\), app, dropped\)/DMSMClosedTake(gSMSeen, present, gAppExitedAt, DMSMClosedPlaces(), nil, dropped)/'
  mtf "the Stage Manager place not forgotten at the exit" $L 's/    if \(DMSMEngine\(\)\) DMSMClosedPlaceForgetApp\(bundleID, \@"its app exited"\);\n//'
  mtf "1.8.7.9's exit: the place forgotten with a window still open" $L 's/if \(MSBDExitPlaceStepFor\(open, false\) == MSBDExitPlaceForget\)/if (1)/'
  mtf "the user's quit waits for its window like iPadOS's end" $L 's/BOOL open = !\[gPrewarmQuitSet containsObject:bundleID\] && DMAppWindowOpenAnywhere\(bundleID\);/BOOL open = DMAppWindowOpenAnywhere(bundleID);/'
  mtf "the tick forgets while the window is still there" $L 's/        if \(step == MSBDExitPlaceWait\) continue;\n//'
  mtf "a window being closed counts as open at the exit" $L 's/ && !\[objc_getAssociatedObject\(s, kStageClosingKey\) boolValue\]\) return YES;/) return YES;/'
  mtf "the exit hook not installed with the Stage Manager engine" $SM 's/        DMInstallAppExitForget\(\);\n\n    \} else \{/\n    } else {/'
  mtf "a3Sized with the last place held out (Aerial 3.0 kept where 3.0 opened it while we held a place)" $L 's/    BOOL a3Sized = gAerialFlavor == 3 && DMActiveEngine\(\) == DMEngineAerial;/    BOOL a3Sized = gAerialFlavor == 3 \&\& DMActiveEngine() == DMEngineAerial \&\& !gLastWindowFrames[me];/'
  mtf "Aerial's opening frame without the place" $L 's/return remembered && !CGRectIsNull\(usable\) \? DMFitInto\(remembered\.CGRectValue, usable\) : DMOpeningWindowFrameFor\(bundleID\);/return DMOpeningWindowFrameFor(bundleID);/'
  mtf "the windowed launch asks only a new window's frame" $AH 's/    CGRect target = DMAerialOpeningFor\(bundleID, DMLayoutFrame\(\@"fill"\)\);/    CGRect target = DMOpeningWindowFrameFor(bundleID);/'
  mtf "the Mac Switcher's relaunch gives the place to Zetsu and MilkyWay4 only" $MS 's/(    if \(placed\) \{ if \(!gLastWindowFrames\) gLastWindowFrames = \[NSMutableDictionary dictionary\]; gLastWindowFrames\[b\] = \[NSValue valueWithCGRect:f\]; \}\n)(    if \(e == DMEngineZetsu \|\| e == DMEngineMilkyWay\) \{\n)/$2$1/'
  mtf "the join cascades the place as a new window's (moved off every window it covers)" $PL 's/MSBDWindowCascadeIn\(opening, others, n, u, reopened, &how\)/MSBDWindowCascadeIn(opening, others, n, u, NO, \&how)/'
  mtf "the join opens it at Fill (New Windows Open at Fill)" $PL 's/CGRect opening = reopened \? closedAt : DMSMOpeningFrameIn/CGRect opening = DMSMOpeningFrameIn/'
  mtf "Fit's question counting without the place" $PL 's/ \|\| !CGRectIsNull\(DMSMClosedPlaceOn\(key, nil, \[UIScreen mainScreen\]\.bounds\.size\)\); \}/; }/'
  mtf "the drop's look missing" $DR 's/        DMSMSeenLook\(YES\);   \/\/ \(where it was dropped[^\n]*\n//'
  mtf "the turn's look only with turn notes (inside DMSMTurnForgetClosed's gate)" $L 's/        if \(!turnPending && !DMSwitcherVisible\(\) && !gMSWSwitching && !DMSMGestureLive\(\) && !DMSMWorkspaceBusy\(\)\) DMSMClosedLook\(nil\);\n//'
  mtf "App Window Sizes: the stages asked for in SpringBoard's start" $PL 's/    if \(!\[UIApplication sharedApplication\]\) return;   \/\/ \(the settings. first read[^\n]*\n//'
  mtf "App Window Sizes: an open window's frame stays its place" $PL 's/    DMSMSeenSizeChanged\(gSMSeen, bundle\);\n//'
  mtf "App Window Sizes: the frame not noted for good (moved after the change: no place)" statusbar/SMClosedPlace.h 's/else if \(CGRectIsNull\(x\) \|\| fabs[^\n]*\{\n/else if (CGRectIsNull(x)) {\n/'
  mtf "App Window Sizes: a turn taken for a move by hand" statusbar/SMClosedPlace.h 's/if \(turned\) \{[^\n]*\}\n        else if/if (0) { }\n        else if/'
  mtf "no first look at the tick (a place from before the start stays for an app that no longer runs)" $PL 's/    DMSMClosedPlacesFirstLook\(\);\n    static NSArray/    static NSArray/'
  mtf "no first look where a window opens (an app opened before the first tick)" $PL 's/    DMSMClosedPlacesFirstLook\(\);\n    DMSMClosedLook/    DMSMClosedLook/'
  mtf "the first look forgets every place" $MO 's/if \(!\[running containsObject:b\]\) \[gone addObject:b\];/[gone addObject:b];/'
  mtf "the first look every time, not once" $MO 's/    gSMClosedOld = NO;\n    NSSet/    NSSet/'
  mtf "not kept across a respring" $MO 's/    \{ NSDictionary \*closed = DMSMClosedPlacesForFile\(DMSMClosedPlaces\(\)\); if \(closed\.count\) st\[\@"closed"\] = closed; \}[^\n]*\n//'
fi
exit $rc
