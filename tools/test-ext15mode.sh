#!/bin/bash
# test-ext15mode.sh: iPadOS 15, the mode an external display ends in (statusbar/Ext15Desktop.m XApplyResolution, whole, on a made-up display with the
# mode lists read in the lab: test-ext15mode.m). A debug build: a Refresh Rate or HDR that nobody kept brings exactly the mode from before back, also when
# SpringBoard ends in the middle; a kept one asks for no other mode later. A release build (MSBD_TV_MODES 0): nothing chosen = the display's own
# mode, never another rate, whatever a debug build kept. Then made-to-fail copies: each must fail. E15_M: another Ext15Desktop.m.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "${W:?}"' EXIT; bad=0; S0=${E15_M:-../statusbar/Ext15Desktop.m}
fn() { awk -v s="$2" '!f && index($0, s) == 1 { f = 1 } f { print; t = $0; o = gsub(/\{/, "", t); t = $0; c = gsub(/\}/, "", t); d += o - c; if (d <= 0) exit }' "$1"; }
cut1() {   # $1 Ext15Desktop.m: its functions in their order
  grep '^#define kResSeconds ' "$1"; for v in 'int gResTry = -1;' 'CFTimeInterval gResUntil;' 'unsigned gResRound;' 'unsigned gResPlug;' 'BOOL gResSameSize;'; do grep "^static $v" "$1"; done
  for f in 'static BOOL XWants1080(void) {' 'static BOOL XResChosen(void) {' 'static BOOL XModeDescIsHDR(' 'static double XModeHz(' 'static id XResPreferSDR(' 'static double XModeBits(' 'static id XResSDRTwin(' 'static id XResPick(' 'static id XResFirst(' \
    'static NSString *XResHome(' 'static id XResPreferred(' 'static NSString *XResSDRAsk(' 'static void XResSDRLook(' 'static id XModeDisplay(void) {'; do fn "$1" "$f"; done
  awk '/^static NSDictionary \*gModeTry;/ { f = 1 } /^static BOOL gResSameSize;/ { exit } f' "$1"   # (the whole part, with its stand-ins for a release build)
  for f in 'static BOOL XApplyResolution(void) {' 'static BOOL XResTrying(void) {' 'static void XResForget(' 'static void XResEnd(' 'static void XResLook('; do fn "$1" "$f"; done
  echo 'void MSBExt15SetRes1080(BOOL on);'; fn "$1" 'void MSBExt15SetRes1080(BOOL on) {'
  echo '#if MSBD_TV_MODES'; fn "$1" 'static void XModeTake('; echo '#endif'; }
run() {   # $1 Ext15Desktop.m, $2 folder, $3 MSBD_TV_MODES
  mkdir -p "$2"; cut1 "$1" > "$2/cut.inc"
  clang -DMSBD_TV_MODES="$3" -DMSBD_TV_ROTATION=0 -fobjc-arc -Wall -Werror -Wno-unused-function -Wno-unused-variable -I"$2" -I../common -framework Foundation -o "$2/t" test-ext15mode.m 2> "$2/cc" || { echo "FAIL  the real code did not build"; head -5 "$2/cc"; return 99; }
  "$2/t"; }
run "$S0" "$W/debug" 1 || bad=1
echo "-- a release build"; run "$S0" "$W/release" 0 || bad=1
echo "-- wiring"
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; bad=1; fi; }
off() { awk '/^#if MSBD_TV_MODES/ { m = ++n; next } /^#if/ { ++n; next } /^#else/ { if (n == m) m = -1; next } /^#endif/ { if (n == m) m = 0; if (m == -1 && n == 1) m = 0; --n; next } !(m > 0)' "$1"; }   # (what a release build compiles of it)
C=../statusbar/macstatusbarprefs/MSBDisplaysController.m; H=../common/TVDesktopScale.h; off "$C" > "$W/page"; off "$S0" > "$W/desk"
check "debug builds only: one switch, 0 without DEBUG" "[ \"\$(grep -A4 '^#ifndef MSBD_TV_MODES' $H | tr -d '\n')\" = '#ifndef MSBD_TV_MODES#if DEBUG#define MSBD_TV_MODES 1#else#define MSBD_TV_MODES 0' ]"
check "Settings of a release build: no Refresh Rate row, no HDR row, and it asks for neither" "[ \$(grep -c 'EXTEND_RATE_15\|EXTEND_HDR_15' $C) = 2 ] && ! grep -q 'EXTEND_RATE_15\|EXTEND_HDR_15\|MSBDispModes\|kMSBDExt15HDR\|MSBD_PAGE_TEXT_HDR' '$W/page' && grep -q 'EXTEND_RESOLUTION_15' '$W/page'"
check "SpringBoard of a release build: nobody can ask, and no kept choice is read" "! grep -q 'XModeTake(\|XModeKept(\|XModeTuned(\|MSBD_TV_MODE_KEY\|MSBDExt15RateOK(' '$W/desk' && grep -q 'XTurnTake\|MSBExt15SetRes1080(what' '$W/desk'"
if [ -z "$E15_M" ]; then
  echo "-- made-to-fail copies"
  N=(); mtf() { local d="$W/m${#N[@]}"; N+=("$1"); mkdir -p "$d"; perl -0777 -pe "$2" "$S0" > "$d/E.m"; cmp -s "$d/E.m" "$S0" && echo "FAIL  '$1' changed nothing" > "$d/out" && return; echo "${3:-1}" > "$d/how"; }
  mtf "what the link carries read from the mode being tried" 's/return XModeFor\(modes, base, hz, hdr, most\);/return XModeFor(modes, base, hz, hdr, 0);/'
  mtf "the size of the picture not counted" 's/ \* XModeHz\(m\) \* len\(m, sw\) \* len\(m, sh\) : 0;/ * XModeHz(m) : 0;/; s/if \(most <= 0 && \[d isEqualToString:gTVFirstDesc\]/if (YES/'
  mtf "the way back only by rate and range" 's/if \(gModeWas && hdr == gModeWasHDR/if (0 \&\& hdr == gModeWasHDR/'
  mtf "SpringBoard ends in a try: its rate forgotten" 's/if \(XResBefore\(\)\) \{ gModeWasHz = gTVFirstHz; /if (XResBefore()) { /'
  mtf "the mode it came with not written down before a try" 's/    XModeFirstNote\(\);\n//'
  mtf "after a new start the kept mode taken for the one it came with" 's/if \(note\.count != 3 \|\| /if (1 || /'
  mtf "that note kept for the next display" 's/gTVFirstHz = 0; XModeFirstWrite\(nil\);/gTVFirstHz = 0;/; s/ \|\| !\[note\[0\] isEqualToString:XTVDisplayKey\(\)\]//'
  mtf "a kept choice asks for another format later" 's/&& XModeDescIsHDR\(\[cur description\]\) == range\) return cur;/\&\& 0) return cur;/'
  mtf "HDR offered to a display that says SDR" 's/hdr && \(is \|\| XModeSaysHDR\(tv\)\)/hdr/'
  mtf "HDR hidden when iPadOS does not say" 's/ \|\| !\[all count\]\) return YES;/ || ![all count]) return NO;/'
  mtf "HDR that is on cannot be switched off" 's/hdr && \(is \|\| XModeSaysHDR\(tv\)\)/hdr \&\& XModeSaysHDR(tv)/'
  mtf "nothing chosen: 60 Hertz asked for" 's/(    if \(!want\) \{ XL\(\@"\[ext15\] resolution: no switch)/    if (!want) for (id m in XCall(tv, \@"availableModes")) if (fabs(XModeHz(m) - 60) < 0.1 \&\& fabs(XModeHz(cur) - 60) > 0.1) { want = m; break; }\n$1/' 0
  mtf "nothing chosen: the least format asked for" 's/(    if \(!want\) \{ XL\(\@"\[ext15\] resolution: no switch)/    if (!want) for (id m in XCall(tv, \@"availableModes")) if ([[m description] containsString:\@"YCbCr420"]) { want = m; break; }\n$1/' 0
  mtf "a release build reads what a debug build kept" 's/#if MSBD_TV_MODES\n(    double hz = 0; int hdr = -1; )XModeWant\(&hz, &hdr\);\n    id tuned = XModeTuned\([^\n]*\n[^\n]*\n#endif/$1 hz = [XTVPrefDict(CFSTR(MSBD_TV_MODE_KEY))[XTVDisplayKey()][\@"hz"] doubleValue]; if (hz > 0) for (id m in XCall(tv, \@"availableModes")) if (fabs(XModeHz(m) - hz) < 0.1) { want = m; break; }/' 0
  for i in "${!N[@]}"; do d="$W/m$i"; [ -f "$d/out" ] || { run "$d/E.m" "$d" "$(cat "$d/how")" > "$d/out" 2>&1; echo "rc $?" >> "$d/out"; } & [ $(((i + 1) % 3)) = 0 ] && wait; done; wait
  for i in "${!N[@]}"; do o="$W/m$i/out"; if grep -q 'did not build\|changed nothing' "$o"; then echo "FAIL  '${N[$i]}' did not build or changed nothing"; head -4 "$o"; bad=1; elif grep -q '^rc 0' "$o"; then echo "FAIL  not noticed: ${N[$i]}"; bad=1; else echo "PASS  made to fail: ${N[$i]} ($(grep -m1 '^FAIL' "$o" | cut -c7-100))"; fi; done
fi
[ $bad = 0 ] && echo "PASS  test-ext15mode" || echo "FAIL  test-ext15mode"; exit $bad
