#!/bin/bash
# test-aerial3default.sh: Aerial 3.0's Window Size Default opens in the middle, as every engine's -- see
# test-aerial3default.m. Root cause: MSBDLegacyEngines.x DMCascadeStage's a3Sized (1.8.0 item 4; since App Window Sizes MSBDOpeningIsPlainDefault)
# moved a window Aerial 3.0 opened by itself (an icon tap, at 3.0's own size) only at Window Size's Small or Large or with New Windows Open at Fill;
# at Default it kept 3.0's own frame, while Aerial 5.x, Zetsu, MilkyWay4 and our Stage Manager engine open the middle place. The fix: a3Sized no
# longer reads Window Size or Fill, so 3.0's window takes the opening frame at every Window Size, as 5.x's (and where we last
# had it when we hold that, as 5.x's: DMAerialOpeningFor, tools/test-closedplace.sh). No iPad runs Aerial 3.0: these Mac checks are its only checks until one does.
# The real a3Sized and branch lines run on the Mac (release and DEBUG) on every input, then the sites (where the window goes: the same frame as every
# engine's), then made-to-fail copies: each takes one part of the fix out, or breaks what it keeps, and must fail.
# A3_SRC: another tree (its statusbar/ and common/), e.g. the code before the fix: its checks fail.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
SRC0=${A3_SRC:-..}
L=statusbar/MSBDLegacyEngines.x
fnof() { awk -v head="$2" 'index($0, head) == 1 {f=1} f {print} f && /^}/ {exit}' "$1"; }   # (one function, by its first line)
CASCADE='static void DMCascadeStage(UIView *stage) {'

run() {   # $1 a tree copy, $2 work dir, $3 quiet; the number of failed checks (99: not cut or built)
  local T=$1 d=$2 q=$3 n=0 out dbg h S=$1/$L E=$1/engine.txt
  mkdir -p "$d"
  cat "$T"/statusbar/*.x "$T"/statusbar/*.m "$T"/statusbar/*.h | sed 's/^MSBD_[A-Z_]*_SHARED /static /' > "$E"   # (every module's text: the sites below are in several)
  fnof "$S" "$CASCADE" > "$d/cascade.txt"
  # the real lines: a3Sized, and the branch that reads it next (cut as they are; the branch's body is the test's "return YES")
  awk 'index($0, "    BOOL a3Sized = ") == 1 {print; f=1; next} f && index($0, "a3Sized") {if (index($0, "    if (") == 1 && $0 ~ /\{$/) {print; ok=1}; exit} END {exit !ok}' "$d/cascade.txt" > "$d/a3-real.inc" \
    || { echo "FAIL  $S: no \"    BOOL a3Sized = \" line followed by its branch in DMCascadeStage"; return 99; }
  printf '        return YES;\n    }\n' >> "$d/a3-real.inc"
  [ -n "$q" ] || { echo "-- the real lines (DMCascadeStage):"; sed -n 1,2p "$d/a3-real.inc"; }
  for dbg in 0 1; do
    clang -DDEBUG=$dbg -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable -Werror=implicit-function-declaration -I"$d" -I"$T/common" \
          -framework Foundation -framework CoreGraphics -o "$d/t$dbg" test-aerial3default.m 2>"$d/cc$dbg.txt" \
      || { cat "$d/cc$dbg.txt"; echo "FAIL  the real lines did not build (DEBUG=$dbg)"; return 99; }
  done
  out=$("$d/t0"); n=$?
  [ -n "$q" ] || echo "$out"
  out=$("$d/t1"); h=$?
  if [ $h != $n ]; then [ -n "$q" ] || echo "FAIL  the DEBUG build answers otherwise ($h failed checks, release $n)"; n=$((n + 1))
  else [ -n "$q" ] || echo "PASS  the DEBUG build answers the same"; fi
  # (site checks)
  sc() { if eval "$2"; then [ -n "$q" ] || echo "PASS  $1"; else [ -n "$q" ] || echo "FAIL  $1"; n=$((n + 1)); fi; }
  local C=$d/cascade.txt WS=$T/common/WindowSize.h
  sc "the decision is the window's, not the size's: a3Sized reads neither Window Size nor Open at Fill (Aerial 3.0, its engine in use; a last place of ours too)" \
     "[ \"\$(/usr/bin/grep -c '^    BOOL a3Sized = ' $C)\" = 1 ] && /usr/bin/grep -qxF '    BOOL a3Sized = gAerialFlavor == 3 && DMActiveEngine() == DMEngineAerial;' $C"
  sc "where it goes: one target for Aerial 3.0 and 5.x -- where we last had it, else the opening frame (Window Size's window, or Fill) , the app's own size first -- before Fill's block" \
     "awk 'index(\$0, \"    if ((gAerialFlavor == 5 || a3Sized) && !preLaunched) {\") == 1 {a=NR} index(\$0, \"        CGRect want = DMAerialOpeningFor(me, usable);\") == 1 {b=NR} index(\$0, \"    BOOL atFill = MSBDNewWindowAtFill(\") == 1 {c=NR} END {exit !(a && b == a + 3 && c > b)}' $C \
      && fnof $S 'static CGRect DMAerialOpeningFor(NSString *bundleID, CGRect usable) {' | /usr/bin/grep -qF 'return remembered && !CGRectIsNull(usable) ? DMFitInto(remembered.CGRectValue, usable) : DMOpeningWindowFrameFor(bundleID);' \
      && /usr/bin/grep -qF 'NSStringFromCGRect(base),' $C && /usr/bin/grep -qF 'a3Sized ? @\"3.0\" : @\"5.x\"' $C"
  sc "  ... at Default the middle place on Aerial 3.0: the opening frame is Window Size's window (Fill off), at Default the center layout's, 5.x's stage geometry left out (5.x only)" \
     "fnof $E 'static CGRect DMOpeningWindowFrameFor(NSString *bundle) {' > $d/open.txt && /usr/bin/grep -qF 'int app = DMAppSizeOf(bundle), s = MSBDOpeningSize(app, gWindowSizeChoice, gNewWindowsFill);' $d/open.txt \
      && /usr/bin/grep -qF 'return DMA5StageFromWindow(DMNewWindowFrameWindowAt(s));' $d/open.txt"
  sc "  ... (the center layout's window; DMA5StageFromWindow leaves Aerial 3.0's window as it is)" \
     "fnof $E 'static CGRect DMNewWindowFrameWindowAt(int choice) {' | /usr/bin/grep -qF 'if (choice == MSBDWindowSizeDefault) return DMLayoutFrameWindow(@\"center\");' \
      && /usr/bin/grep -qF 'static BOOL DMA5MacGeometry(void) { return gAerialFlavor == 5 && DMActiveEngine() == DMEngineAerial && !gA5ThemeOff; }' $E \
      && fnof $E 'static CGRect DMA5StageFromWindow(CGRect r) {' | /usr/bin/grep -qF 'if (!DMA5MacGeometry() || CGRectIsNull(r)) return r;' \
      && /usr/bin/grep -qF 'if ([name isEqualToString:@\"center\"]) return MSBDWindowCenterIn(u, screen, DMCenterTopFor(screen));' $E"
  sc "  ... the window every other engine opens at Default: Zetsu's and MilkyWay4's new window ask the same opening frame, Stage Manager's Default is the middle place (WindowSize.h)" \
     "fnof $E 'static void DMZetsuAdopt(UIWindow *w) {' | /usr/bin/grep -qF '(lastPlace ? lastPlace.CGRectValue : DMOpeningWindowFrameFor(bundleID)));' \
      && fnof $E 'static BOOL DMEnlargeNewWindow(UIView *window) {' | /usr/bin/grep -qF ': DMOpeningWindowFrameFor(bundle);' \
      && /usr/bin/grep -qF 'return MSBDWindowSizeFrameIn(choice, u, scr, DMCenterTopFor(scr), least);' $E \
      && /usr/bin/grep -qF 'CGRect dflt = MSBDWindowCenterIn(u, screen, top);' $WS && /usr/bin/grep -qF 'if (size != MSBDWindowSizeSmall && size != MSBDWindowSizeLarge) return dflt;' $WS"
  sc "the code's own words: no 'at Default ... it stays as 3.0 has always opened it' left; the rule said at the line and in Fill's note" \
     "! /usr/bin/grep -q 'it stays as 3.0 has always opened it' $S && /usr/bin/grep -q 'Default.s middle place too, as on every engine' $C \
      && /usr/bin/grep -q 'is 1.8.2.2.s, but for Aerial 3.0: the middle place at Default, as 5.x.s, and where we last had it, as 5.x.s' $C"
  return $n
}

mk() {   # mk <dir> <tree>: the files the checks read
  mkdir -p "$1/statusbar" "$1/common"
  cp "$2"/statusbar/*.x "$2"/statusbar/*.m "$2"/statusbar/*.h "$1/statusbar/" && cp "$2"/common/*.h "$1/common/"
}
mk "$W/real" "$SRC0" || { echo "FAIL  no tree at $SRC0"; exit 1; }
run "$W/real" "$W/w-real" ""; rc=$?
[ $rc = 0 ] && echo "PASS  every check ($([ -n "$A3_SRC" ] && echo "$A3_SRC" || echo 'this tree'))" || echo "FAIL  $rc check(s) failed"
if [ -z "$A3_SRC" ]; then
  echo "-- made-to-fail copies (each must fail)"
  mtf() {   # $1 what, $2 the file it changes (in the tree), $3 a perl expression on it
    local d="$W/m$((++k))"
    mkdir -p "$d"; cp -R "$W/real/." "$d/"; perl -0pi -e "$3" "$d/$2"
    cmp -s "$d/$2" "$W/real/$2" && { echo "FAIL  made-to-fail copy \"$1\": nothing changed"; rc=1; return; }
    run "$d" "$d/w" q; local n=$?
    if [ $n -gt 0 ] && [ $n -lt 99 ]; then echo "PASS  caught: $1 ($n check(s) fail)"; else echo "FAIL  not caught: $1 ($n)"; rc=1; fi
  }
  k=0
  A3='BOOL a3Sized = gAerialFlavor == 3 && DMActiveEngine\(\) == DMEngineAerial;'
  mtf "1.8.7.9's a3Sized (Default with Open at Fill off keeps Aerial 3.0's own frame: the report)" $L "s/$A3/BOOL a3Sized = gAerialFlavor == 3 && DMActiveEngine() == DMEngineAerial && (gWindowSizeChoice != MSBDWindowSizeDefault || gNewWindowsFill) && !gLastWindowFrames[me];/"
  mtf "1.8.0's a3Sized (only Small and Large move it)" $L "s/$A3/BOOL a3Sized = gAerialFlavor == 3 && DMActiveEngine() == DMEngineAerial && gWindowSizeChoice != MSBDWindowSizeDefault && !gLastWindowFrames[me];/"
  mtf "a3Sized with the last place held out (3.0 kept where 3.0 opened it while we held a place)" $L "s/$A3/BOOL a3Sized = gAerialFlavor == 3 \&\& DMActiveEngine() == DMEngineAerial \&\& !gLastWindowFrames[me];/"
  mtf "a3Sized without its engine (an Aerial 3.0 install moves Zetsu's or MilkyWay4's windows)" $L "s/$A3/BOOL a3Sized = gAerialFlavor == 3;/"
  mtf "the branch without the tile launch (a window launched into its tile is moved to the middle)" $L 's/    if \(\(gAerialFlavor == 5 \|\| a3Sized\) && !preLaunched\) \{/    if (gAerialFlavor == 5 || a3Sized) {/'
  mtf "the move's target without Open at Fill (Window Size's window only)" $L 's/(return remembered && !CGRectIsNull\(usable\) \? DMFitInto\(remembered\.CGRectValue, usable\) : )DMOpeningWindowFrameFor\(bundleID\);/$1DMNewWindowFrame();/'
  mtf "Aerial 5.x's stage geometry on Aerial 3.0 too (3.0's middle place made a 5.x stage)" $L 's/static BOOL DMA5MacGeometry\(void\) \{ return gAerialFlavor == 5 && /static BOOL DMA5MacGeometry(void) { return gAerialFlavor >= 3 \&\& /'
  mtf "Default not the middle place any more (Window Size's Default a share of the desktop)" common/WindowSize.h 's/if \(size != MSBDWindowSizeSmall && size != MSBDWindowSizeLarge\) return dflt;/if (size != MSBDWindowSizeSmall \&\& size != MSBDWindowSizeLarge) return MSBDWindowShareIn(u, 0.66, 0.74);/'
  mtf "the old words back at the line" $L 's/it stayed as 3\.0 opened it, review P2-4\)/at Default, and where we last had its window, it stays as 3.0 has always opened it)/'
fi
exit $rc
