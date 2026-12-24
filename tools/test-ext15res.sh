#!/bin/bash
# test-ext15res.sh: The iPadOS 15 desktop on an external display (statusbar/Ext15Desktop.m) asks the TV only for its own full resolution (2 Dec: a 1080p TV that iPadOS also lists
# 3840 x 2160 modes for showed "Unsupported video format" once the desktop asked for the 4K mode). The real choice, XResPick, is cut out of
# statusbar/Ext15Desktop.m (E15_M: another copy) and run on the Mac on stand-in modes (test-ext15res.m); then the site checks (XApplyResolution
# reads the TV's preferred mode, logs it, asks only for XResPick's mode, and the res_ trigger goes the same way); then made-to-fail copies, each
# must fail.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
S0=${E15_M:-../statusbar/Ext15Desktop.m}
fn() {   # $1 file, $2 first line: one function, by its braces
  awk -v s="$2" '!f && index($0, s) == 1 { f = 1 } f { print; t = $0; o = gsub(/\{/, "", t); t = $0; c = gsub(/\}/, "", t); d += o - c; if (d <= 0) exit }' "$1"
}
build() {   # $1 Ext15Desktop.m, $2 dir, $3 quiet
  mkdir -p "$2"
  : > "$2/one-res.inc"   # (58f: the SDR / refresh-rate rule XResPick ends with, and its two helpers, come first)
  fn "$1" 'static BOOL XModeDescIsHDR(NSString *desc) {' >> "$2/one-res.inc"
  fn "$1" 'static double XModeHz(id mode) {' >> "$2/one-res.inc"
  fn "$1" 'static id XResPreferSDR(NSArray *modes, id picked, id cur, id pref, long w, long h, NSString *fmt, NSString *prefFmt) {' >> "$2/one-res.inc"
  fn "$1" 'static double XModeBits(NSString *desc) {' >> "$2/one-res.inc"
  fn "$1" 'static id XResSDRTwin(NSArray *modes, id hdr) {' >> "$2/one-res.inc"
  fn "$1" 'static id XResPick(NSArray *modes, id cur, id pref, BOOL want1080, NSString *origDesc, NSString **why) {' >> "$2/one-res.inc"
  fn "$1" 'static id XResFirst(NSArray *modes, id cur, NSString *first) {' >> "$2/one-res.inc"
  fn "$1" 'static NSString *XResHome(NSArray *modes, id cur, NSString *first) {' >> "$2/one-res.inc"
  fn "$1" 'static id XResPreferred(NSArray *modes, id pref) {' >> "$2/one-res.inc"
  fn "$1" 'static double XModeSends(id m) {' >> "$2/one-res.inc"
  fn "$1" 'static id XModeFor(NSArray *modes, id base, double hz, int hdr, double most) {' >> "$2/one-res.inc"
  fn "$1" 'static NSArray<NSNumber *> *XModeRates(NSArray *modes, long w, long h, BOOL *hdr) {' >> "$2/one-res.inc"
  grep -q '^static id XResPick(' "$2/one-res.inc" || { echo "FAIL  XResPick was not found in $1"; return 99; }
  clang -fobjc-arc -Wall -Wextra -Wno-unused-parameter -Werror=implicit-function-declaration -I"$2" -I../common -framework Foundation -o "$2/t" test-ext15res.m 2> "$2/cc.txt" \
    || { [ -n "$3" ] || cat "$2/cc.txt"; echo "FAIL  the real code did not build"; return 99; }
  [ -s "$2/cc.txt" ] && [ -z "$3" ] && { echo "FAIL  warnings:"; cat "$2/cc.txt"; return 1; }
  return 0
}
ifdebug() {   # $1 file, $2 text: is the line holding it inside an "#if MSBD_EXT15" (and not in its #else)?
  awk -v s="$2" '
    /^#if MSBD_EXT15/ { st[++n] = 1; next } /^#if/ { st[++n] = 0; next } /^#else/ { if (st[n] == 1) st[n] = 2; next } /^#endif/ { n--; next }
    index($0, s) { ok = 0; for (i = 1; i <= n; i++) if (st[i] == 1) ok = 1; print ok ? "yes" : "no"; exit }
  ' "$1"
}
sites() {   # $1 Ext15Desktop.m, $2 quiet: the number of site checks that fail
  local X=$1 q=$2 n=0 A
  ok() { [ -n "$q" ] || echo "PASS  $1"; }
  no() { [ -n "$q" ] || echo "FAIL  $1"; n=$((n + 1)); }
  A=$(fn "$X" 'static BOOL XApplyResolution(void) {')
  echo "$A" | grep -qF '    id pref = XCall(tv, @"preferredMode");' \
    && ok "XApplyResolution reads the TV's preferred mode through XCall (respondsToSelector: first)" || no "XApplyResolution does not read the preferred mode"
  echo "$A" | grep -qF 'XL(@"[ext15] resolution check: current %ld wide, preferred %@, want %@", cw, pref ?: @"none",' \
    && ok "the resolution check line logs the preferred mode" || no "the resolution check line does not log the preferred mode"
  echo "$A" | grep -qF '    id want = XResPick(XCall(tv, @"availableModes"), cur, pref, want1080, gTVOrigDesc, &why);' \
    && echo "$A" | grep -qF '    if (!want) { XL(@"[ext15] resolution: no switch (%@)", why); return NO; }' \
    && ok "XApplyResolution asks XResPick, and no pick means no switch" || no "XApplyResolution does not go through XResPick"
  echo "$A" | grep -qF 'if (!XResChosen() && pref == own) { want = XResFirst(XCall(tv, @"availableModes"), cur, base);' && echo "$A" | grep -qF 'NSString *home = XResHome(XCall(tv, @"availableModes"), cur, gTVFirstDesc)' && echo "$A" | grep -qF 'pref = XResPreferred(XCall(tv, @"availableModes"), pref);' \
    && ok "nothing chosen: only the mode the display came with is asked for, its SDR twin, or 1080p60 on a 4K TV whose 1080p iPadOS passed over" || no "a mode is asked for that nobody chose"
  [ "$(echo "$A" | grep -c 'setCurrentMode:')" = 1 ] && echo "$A" | grep -qF '(tv, @selector(setCurrentMode:), want);' \
    && ok "XApplyResolution's one setCurrentMode: asks for XResPick's mode" || no "XApplyResolution sets a mode of its own"
  ! echo "$A" | grep -qE '3840|2160' && ! fn "$X" 'static id XResPick(NSArray *modes, id cur, id pref, BOOL want1080, NSString *origDesc, NSString **why) {' | grep -qE '(^|[^<>=])= 3840|== 3840|2160' \
    && ok "no 3840 x 2160 target left in the choice (3840 only as the 4K 4:2:0 threshold)" || no "a 3840 x 2160 target is left in the choice"
  fn "$X" 'void MSBExt15SetRes1080(BOOL on) {' | grep -qF '    BOOL changes = XApplyResolution();' \
    && grep -qF 'else if ([verb isEqualToString:@"res"] && q.count > 1) MSBExt15SetRes1080([q[1] isEqualToString:@"1080"]);' "$X" \
    && ok "the Display menu's choice and the res_<1080|4k> trigger go through the same XApplyResolution" || no "the res_ trigger or the menu bypasses XApplyResolution"
  echo "$A" | grep -qF 'id tuned = XModeTuned(XCall(tv, @"availableModes"), want ?: cur, cur, hz, hdr);' && [ "$(echo "$A" | grep -n 'XModeTuned(' | cut -d: -f1)" -gt "$(echo "$A" | grep -n 'XResPick(' | cut -d: -f1)" ] \
    && ok "Refresh Rate and High Dynamic Range come last, among the modes of the size chosen" || no "the chosen rate or range is not asked for after the size"
  [ "$(grep -c 'XApplyResolution()' "$X")" = 4 ] && fn "$X" 'static void XModeTake(double hz, int hdr) {' | grep -qF 'XApplyResolution()' && [ "$(fn "$X" 'static void XResEnd(BOOL keep, NSString *why) {' | grep -c 'XApplyResolution()')" = 1 ] \
    && ok "XApplyResolution has its four callers only (the desktop's start, the menu / trigger, Settings' rate and HDR, the way back from a choice nobody kept)" || no "XApplyResolution has other callers: $(grep -c 'XApplyResolution()' "$X")"
  [ "$(ifdebug "$X" 'static id XResPick(')" = yes ] && [ "$(ifdebug "$X" 'static BOOL XApplyResolution(void) {')" = yes ] \
    && ok "the choice is inside #if MSBD_EXT15 (as the whole desktop)" || no "the choice is outside the build switch"
  return $n
}
run() {   # $1 Ext15Desktop.m, $2 dir, $3 quiet: the number of checks that fail
  local q=$3 n=0 out r
  build "$1" "$2" "$q"; r=$?; [ $r = 99 ] && return 99; n=$r
  out=$("$2/t" 2>/dev/null); r=$?
  [ -n "$q" ] || echo "$out"
  [ $r -ge 128 ] && { [ -n "$q" ] || echo "FAIL  ended by signal $((r - 128))"; }
  n=$((n + $(echo "$out" | grep -c '^FAIL'))); [ $r != 0 ] && [ -z "$(echo "$out" | grep '^FAIL')" ] && n=$((n + 1))
  [ -n "$q" ] || echo "-- site checks"
  sites "$1" "$q"; n=$((n + $?)); [ $n -ge 99 ] && n=98
  return $n
}
run "$S0" "$W/real" ""; rc=$?
[ $rc = 0 ] && echo "test-ext15res: all pass" || echo "test-ext15res: FAILED ($rc check(s))"
if [ -z "$E15_M" ]; then
  echo "-- made-to-fail copies (each must fail)"
  mtf() {   # $1 what, $2 perl expression (Ext15Desktop.m, the whole file at once)
    local d="$W/m$((++k))" c
    mkdir -p "$d"; c="$d/Ext15Desktop.m"
    perl -0777 -pe "$2" "$S0" > "$c"
    cmp -s "$c" "$S0" && { echo "FAIL  made-to-fail copy \"$1\": nothing changed"; rc=1; return; }
    run "$c" "$d/w" q; local b=$?
    [ $b = 99 ] && { echo "FAIL  made-to-fail copy \"$1\": did not build"; rc=1; return; }
    if [ $b -gt 0 ]; then echo "PASS  caught: $1 ($b check(s) failed)"; else echo "FAIL  not caught: $1"; rc=1; fi
  }
  k=0
  mtf "full = any listed 3840 x 2160 mode (the 1.8.9.3~beta1-3 rule)" 's/        w = pw; h = ph;\n        if \(cw == pw && ch == ph\)/        w = 3840; h = 2160;\n        if (cw >= 3840)/'
  mtf "no preferred mode: the widest listed 4K mode" 's/if \(pw <= 0 \|\| ph <= 0\) \{ \*why = [^\n]*return nil; \}/if (pw <= 0 || ph <= 0) { pw = 3840; ph = 2160; }/'
  mtf "1080p not capped by the preferred mode" 's/        if \(w > \(pw > 0 \? pw : cw\)\) \{[^\n]*\n//'
  mtf "full only switches up (a TV left above its preferred mode stays there)" 's/if \(cw == pw && ch == ph\) \{ \*why = /if (cw >= pw) { *why = /'
  mtf "the 4K 4:2:0 preference dropped" 's/if \(w >= 3840 && \[\[m description\] containsString:\@"YCbCr420"\]\) want = m;//'
  mtf "the 4:2:0 preference below 4K too" 's/if \(w >= 3840 && \[\[m description\] containsString:\@"YCbCr420"\]\) want = m;/if ([[m description] containsString:\@"YCbCr420"]) want = m;/'
  mtf "a 4K TV's own mode not taken as it is" 's/    if \(!want1080 && !exact && listed && w >= 3840\) \{[^\n]*\n//'
  mtf "the first-seen mode's way back dropped" 's/if \(origDesc && \[\[m description\] isEqualToString:origDesc\]\) \{ want = m; exact = YES; break; \}//'
  mtf "below 4K the preferred mode itself not preferred" 's/    if \(own && !exact && w < 3840\) want = own;//'
  mtf "the preferred mode's format not used when the mode itself is not listed" 's/        if \(!own && prefFmt && \[\[m description\] containsString:prefFmt\]\) own = m;\n//'
  mtf "nothing chosen: a mode is asked for all the same" 's/    if \(!XResChosen\(\) && pref == own\) \{[^\n]*\n    else if /    if /'
  mtf "an HDR mode stays because the size is right (1.9.2)" 's/    if \(twin\) \{ \*why = \@"the size is right[^\n]*\n//'
  mtf "back from 1080p: iPadOS's HDR mode (1.9.2)" 's/    twin = exact \? XResSDRTwin\(modes, want\) : nil;/    twin = nil;/'
  mtf "nothing chosen: the HDR mode it came with (1.9.2)" 's/    return \[XResSDRTwin\(modes, m\) description\] \?: first;/    return first;/'
  mtf "an SDR mode that needs more of the cable" 's/ \|\| bits > XModeBits\(name\)\) continue;/) continue;/'
  mtf "an SDR mode of another rate" 's/ \|\| fabs\(XModeHz\(m\) - XModeHz\(hdr\)\) > 0\.6//'
  mtf "the least colour first" 's/YCbCr420"\] \? 0 : \[d containsString:\@"YCbCr422"\] \? 100 : 200/YCbCr420"] ? 200 : [d containsString:\@"YCbCr422"] ? 100 : 0/'
  mtf "back to a first mode at any rate" 's/if \(hz <= 0 \|\| fabs\(XModeHz\(m\) - hz\) < 0\.6\) return m;/return m;/'
  mtf "a 4K TV with 30 Hz only keeps iPadOS's small pick" 's/return slow4K && hd \? hd : pref;/return pref;/'
  mtf "made-up 60 Hz 4K modes count as a 4K TV" 's/hz > 20 && hz < 49\) slow4K/hz > 20) slow4K/'
  mtf "the preferred mode not read" 's/    id pref = XCall\(tv, \@"preferredMode"\);/    id pref = nil;/'
  mtf "the preferred mode not in the check line" 's/resolution check: current %ld wide, preferred %\@, want %\@", cw, pref \?: \@"none", /resolution check: current %ld wide, want %\@", /'
  mtf "a chosen rate at any size" 's/ if \(len\(m, sw\) != len\(base, sw\) \|\| len\(m, sh\) != len\(base, sh\) \|\| fabs/ if (fabs/'
  mtf "the most of the cable first" 's/else score \+= 500 - bits;/else score += 1500 + bits;/'
  mtf "HDR stays with the switch off" 's/\(XModeDescIsHDR\(d\) == range \? 10000 : 0\)/(XModeDescIsHDR(d) ? 10000 : 0)/'
  mtf "the rates of every size listed" 's/        if \(len\(m, sw\) != w \|\| len\(m, sh\) != h\) continue;\n        int hz/        int hz/'
  mtf "the res_ trigger sets the mode by itself" 's/(else if \(\[verb isEqualToString:\@"res"\] && q\.count > 1\)) MSBExt15SetRes1080\(\[q\[1\] isEqualToString:\@"1080"\]\);/$1 XMode(\@[\@"mode", \@"3840", \@"2160"]);/'
fi
exit $rc
