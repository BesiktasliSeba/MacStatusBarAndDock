#!/bin/bash
# test-displayrelink.sh: the cable TV relink (fixes after 1.8.7.9, B4). iPadOS gives a TV on the Lightning Digital AV Adapter a new id at every connect,
# so its own settings and its Mac Switcher desktops were left behind at each replug. A display read with an id no remembered display has is now the
# one remembered display not connected with its fingerprint (route|name|preferred mode|modes|overscanned; one mode, as AirPlay lists: none), and the
# registry keeps that id in its info. (a) behaviour (test-displayrelink.m): the real layer of SpringBoard's status bar part (statusbar/DisplayPrefs.h
# with common/DisplayPrefs.h, common/DisplayIdentity.h and the row store) and of its Dock part (dock/DisplayPrefs.h) on stand-ins of UIScreen, the
# display configuration and CADisplay as read on iPadOS 16 and 18, against a scratch displays domain; release and DEBUG. (b) sites: Apple's own
# list of displays (SpringBoard's names, More Space) maps an id through the relink; the crash map's rules for the new functions. (c) made-to-fail
# copies of the code, each with one part of the fix taken out: each must fail.
# RELINK_ROOT: another tree (e.g. the code before the fix, a git archive): (a) and (b) on it, no made-to-fail copies (there they must fail).
cd "$(dirname "$0")" || exit 1
R=$(cd "${RELINK_ROOT:-..}" && pwd) || exit 1
W=$(mktemp -d)
P=com.besiktasliseba.msbdtest.relink.$$
cleanpf() { for f in "$HOME/Library/Preferences/$P".*.plist; do [ -f "$f" ] || continue; d=$(basename "$f" .plist); defaults delete "$d" >/dev/null 2>&1; rm -f "$f"; done; }
trap 'rm -rf "$W"; cleanpf' EXIT
mkdir -p "$W/inc/UIKit"; echo '#import <Foundation/Foundation.h>   // (test-displayrelink.m declares the stand-ins it needs)' > "$W/inc/UIKit/UIKit.h"
fails=0; runs=0
check() { if (eval "$2"); then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
fn() { awk -v head="$1" 'index($0, head) == 1 {f=1} f {print} f && /^}/ {exit}' "$2"; }

stage() {   # $1 tree, $2 dir: the files the test builds on, at their paths
  mkdir -p "$2/common" "$2/statusbar" "$2/dock" "$2/tools"
  cp "$1"/common/*.h "$2/common/" && cp "$1/statusbar/DisplayPrefs.h" "$1/statusbar/MSBDDisplayRegistry.m" "$2/statusbar/" && { [ ! -f "$1/statusbar/MirrorTurn.h" ] || cp "$1/statusbar/MirrorTurn.h" "$2/statusbar/"; } && cp "$1/dock/DisplayPrefs.h" "$2/dock/" \
    && cp test-displayrelink.m "$2/tools/"
}
run() {   # $1 staged dir, $2 part (sb | dock), $3 DEBUG 0 / 1, $4 quiet: 0 when the test passed, 1 when it failed, 99 when it did not build
  local d=$1 part=$2 g=$3 q=$4 n extra=()
  runs=$((runs + 1)); n=$runs
  [ "$part" = dock ] && extra+=(-DRELINK_DOCK)
  grep -q 'static inline int MSBDDispRelinkPick(' "$d/common/DisplayPrefs.h" || extra+=(-DRELINK_BEFORE)
  clang -fobjc-arc -Wall -Wno-unused-function -Werror=implicit-function-declaration -framework Foundation -I"$W/inc" -DDEBUG=$g -DMSBD_TV_ROTATION=0 "${extra[@]}" \
        -DMSBD_DISP_DOMAIN="\"$P.$n\"" -DMSBD_DISP_MSB_DOMAIN="\"$P.$n.msb\"" -DMSBD_DISP_DOCK_DOMAIN="\"$P.$n.dock\"" -DMSBD_GUARD_RECENT="\"$W/recent-$n.txt\"" \
        -o "$d/t-$part-$g" "$d/tools/test-displayrelink.m" 2> "$d/cc-$part-$g.txt" || { [ -n "$q" ] || { cat "$d/cc-$part-$g.txt"; echo "FAIL  $part DEBUG=$g did not build"; }; return 99; }
  [ -s "$d/cc-$part-$g.txt" ] && [ -z "$q" ] && { echo "FAIL  $part DEBUG=$g built with warnings:"; cat "$d/cc-$part-$g.txt"; return 1; }
  if [ -n "$q" ]; then RELINK_PART="$part DEBUG=$g" "$d/t-$part-$g" > "$d/out-$part-$g.txt" 2>&1; else RELINK_PART="$part DEBUG=$g" "$d/t-$part-$g"; fi
  [ $? = 0 ] && return 0 || return 1
}

# ---- (b) sites: each a function of the files it reads, so a made-to-fail copy runs the same check --------------------------------------------------
c_apple_ids() {   # <statusbar dir>: every id read from Apple's own list of displays becomes a display key through the relink (names, More Space)
  local L=$1/DisplayPrefs.h M=$1/MSBDDisplayRegistry.m   # (More Space is a section of the Display Registry module)
  fn 'static NSString *DMMoreSpaceKeyOf(id info) {' "$M" | grep -qF 'MSBDDispKeyFrom(0, ident.UTF8String, NULL, key, sizeof key) == kMSBDDispKeyId ? DMDispRelinkedTo(@(key)) : nil;' \
    && fn 'static void DMDispAskNames(void) {' "$L" > "$W/an" && grep -qF 'NSString *d = DMDispRelinkedTo(@(key));' "$W/an" && grep -qF 'if (![gDMDispConnected containsObject:d]) continue;' "$W/an" \
    && grep -qF 'NSString *ik = [d stringByAppendingString:@MSBD_DISP_INFO_SUFFIX];' "$W/an" \
    && [ "$(cat "$1"/*.h "$1"/*.x "$1"/*.m 2>/dev/null | grep -c 'MSBDDispKeyFrom(0, ident.UTF8String')" = 2 ]
}
c_reads_only() {   # <statusbar/DisplayPrefs.h>: the relink decides and reads; only the registry update writes (on connect, disconnect, the start)
  local f
  for f in 'static NSString *DMDispFingerprintOf(UIScreen *s) {' 'static NSString *DMDispRelinkOf(NSString *read, UIScreen *s) {' 'static NSString *DMDispRelinkedTo(NSString *read) {'; do
    fn "__attribute__((noinline)) $f" "$1" > "$W/ro" && [ -s "$W/ro" ] && ! grep -q 'CFPreferencesSet\|notify_post\|MSBDDispStoreWrite' "$W/ro" || return 1
  done
  fn '__attribute__((noinline)) static NSString *DMDispKeyOfScreen(UIScreen *s) {' "$1" | grep -qF 'k = (read && gDMDispLayerOn ? DMDispRelinkOf(read, s) : read) ?: @"";' \
    && fn '__attribute__((noinline)) static void DMDispRegistryUpdate(NSString *why) {' "$1" | grep -qF 'if (ids) info[@MSBD_DISP_IDS_KEY] = ids;'
}
c_crashmap() {   # <crashmap-rules.txt>: the relink's functions are Display Settings' (its switch off: no relink); its plain rules and the map passed over
  python3 -I - "$1" <<'PY'
import re, sys
sym = {'MacStatusBarCore': [], 'DockMagnification': []}
for raw in open(sys.argv[1]):
    line = re.split(r'\s+#', raw, 1)[0].strip()
    if not line or line.startswith('#'): continue
    f = line.split()
    if len(f) == 4 and f[0] == 'sym' and f[1] in sym: sym[f[1]].append((re.compile(f[2]), f[3]))
def first(img, name):
    for rx, t in sym[img]:
        if rx.search(name): return t
    return None
core = [first('MacStatusBarCore', n) for n in ('_DMDispRelinkOf', '_DMDispFingerprintOf', '_DMDispRelinkedTo', '_DMDispIdsWith')]
plain = [first(i, n) for i in ('MacStatusBarCore', 'DockMagnification') for n in ('_MSBDDispRelinkMap', '_MSBDDispFingerprint', '_MSBDDispRelinkPick')]
ok = core == ['displaySettings'] * 4 and plain == ['transparent'] * 6
print('   crash map: %s %s' % (core, plain))
sys.exit(0 if ok else 1)
PY
}

before=""; grep -q 'static inline int MSBDDispRelinkPick(' "$R/common/DisplayPrefs.h" || before=1
[ -n "$before" ] && echo "NOTE  $R has no relink (the code before the fix): its checks must fail"
B="$W/tree"; stage "$R" "$B" || { echo "FAIL  the files were not found in $R"; exit 1; }
for part in sb dock; do for g in 0 1; do
  run "$B" $part $g; rc=$?
  check "(a) the $([ $part = sb ] && echo "status bar part's" || echo "Dock part's") layer, $([ $g = 1 ] && echo DEBUG || echo release) build: every check passes" "[ $rc = 0 ]"
done; done
check "(b) SpringBoard's names and More Space map Apple's id of a display through the relink (the only two places that read one)" "c_apple_ids $R/statusbar"
check "(b) the relink only reads (its display's key at the first ask, with the master switch on); the registry update keeps the ids" "c_reads_only $R/statusbar/DisplayPrefs.h"
check "(b) crash map: DMDispRelinkOf, DMDispFingerprintOf, DMDispRelinkedTo, DMDispIdsWith are Display Settings'; MSBDDispRelinkMap / Fingerprint / RelinkPick passed over" "c_crashmap $R/tools/crashmap-rules.txt"
if [ -n "$before" ]; then
  [ $fails = 0 ] && { echo "test-displayrelink: the code before the fix PASSED (it should fail)"; exit 2; }
  echo "test-displayrelink: FAILED on the code before the fix (as it should)"; exit 1
fi

# ---- (c) made to fail: one part of the fix taken out of a copy; the behaviour test (both parts, DEBUG) or the site check must fail ----------------
mutant() {   # $1 name, $2 file (in the tree), $3 text, $4 replacement, [$5 site check function and its argument in the copy]
  local M="$W/m-$1"; stage "$R" "$M" || return 1
  python3 -I -c 'import sys; s=open(sys.argv[1]).read(); assert s.count(sys.argv[2])==1, "mutant site not found"; open(sys.argv[1],"w").write(s.replace(sys.argv[2], sys.argv[3]))' "$M/$2" "$3" "$4" || return 1
  if [ -n "$5" ]; then ! $5 "$M/$6"; return; fi
  local a b; run "$M" sb 1 q; a=$?; run "$M" dock 1 q; b=$?
  [ $a != 99 ] && [ $b != 99 ] && { [ $a = 1 ] || [ $b = 1 ]; }
}
SP=statusbar/DisplayPrefs.h; DP=dock/DisplayPrefs.h; CP=common/DisplayPrefs.h; CI=common/DisplayIdentity.h
check "made to fail: two remembered displays that read the same, the first taken (a guess)" "mutant guess $CP '        if (pick >= 0) return -1;   // (two read the same: a new display)' '        if (pick >= 0) continue;'"
check "made to fail: a display connected now taken for a new id" "mutant busy $CP '!list[i].fp || list[i].connected || strcmp' '!list[i].fp || strcmp'"
check "made to fail: a one-mode display (AirPlay) given a fingerprint (a second receiver would take the first one's settings)" "mutant onemode $CP '!w || !h || modes < 2 ||' '!w || !h || modes < 1 ||'"
check "made to fail: the relink decided only at the registry update (the TV's bar made with the iPad's size before it)" "mutant late $SP '    NSString *fp = gDMDispInfos.count ? DMDispFingerprintOf(s) : nil;' '    NSString *fp = nil;'"
check "made to fail: the id taken not kept in the display's info (a respring loses it)" "mutant noids $SP '        if (ids) info[@MSBD_DISP_IDS_KEY] = ids;' '        (void)ids;'"
check "made to fail: the ids without a limit (the registry grows at every replug)" "mutant unbounded $SP '    while (ids.count > MSBD_DISP_IDS_MAX) [ids removeObjectAtIndex:0];' ''"
check "made to fail: a relink with Display Settings off" "mutant off $SP 'k = (read && gDMDispLayerOn ? DMDispRelinkOf(read, s) : read) ?: @\"\";' 'k = (read ? DMDispRelinkOf(read, s) : read) ?: @\"\";'"
check "made to fail: a display known by its own id relinked to another that reads the same" "mutant known $SP '    if (![read hasPrefix:@\"u-\"] || gDMDispInfos[read]) return read;' '    if (![read hasPrefix:@\"u-\"]) return read;'"
check "made to fail: the fingerprint read again at every connect instead of kept as first read" "mutant refp $SP 'NSString *fp = [old[@MSBD_DISP_FP_KEY] isKindOfClass:[NSString class]] ? old[@MSBD_DISP_FP_KEY] : DMDispFingerprintOf(DMDispDesktopScreen(d, screens));' 'NSString *fp = DMDispFingerprintOf(DMDispDesktopScreen(d, screens));'"
check "made to fail: the registry update relinking by an old reading of the registry (a forgotten display comes back)" "mutant stale $SP '    DMDispReload();   // (B4: each screen'\''s key below relinks by the registry as it is now)' ''"
check "made to fail: two TVs of one series taken for one (587)" "mutant series $SP ' && !MSBDDispEdidOther(read.UTF8String, keys[i].UTF8String) ? f' ' ? f'"
check "made to fail: ... those an earlier version made one stay one" "mutant merged $CI '            if (MSBDDispEdidOther(d.UTF8String, i.UTF8String)) continue;   // (another TV that an earlier version took for this one)' ''"
check "made to fail: ... another model number alone taken for another TV" "mutant model $CP '(strcmp(x.maker, y.maker) != 0 || x.year' '(strcmp(x.maker, y.maker) != 0 || x.model != y.model || x.year'"
check "made to fail: an id that two displays name taken by one of them" "mutant twice $CI '    for (NSString *i in twice) [map removeObjectForKey:i];' ''"
check "made to fail: an id with a display of its own taken for another" "mutant ownid $CI '    for (NSString *i in [map allKeys]) if ([all[[i stringByAppendingString:@MSBD_DISP_INFO_SUFFIX]] isKindOfClass:[NSDictionary class]]) [map removeObjectForKey:i];' ''"
check "made to fail: the Dock part ignoring the relink" "mutant dockkey $DP 'k = (read && gDMDispLayerOn ? gDMDispRelinked[read] : nil) ?: read ?: @\"\";' 'k = read ?: @\"\";'"
check "made to fail: the Dock part keeping each screen's old key after the registry's note" "mutant dockstale $DP '        [gDMDispScreenKeys removeAllObjects];
        for (UIScreen *s in old)' '        for (UIScreen *s in old)'"
check "made to fail: the Dock part's note blind to a relink (the Dock not laid out again)" "mutant docknote $DP 'if (wasOn != gDMDispLayerOn || !(wasRelinked.count == 0 ? gDMDispRelinked.count == 0 : [wasRelinked isEqualToDictionary:gDMDispRelinked])) {' 'if (wasOn != gDMDispLayerOn) { (void)wasRelinked;'"
check "made to fail: the Dock part laid out again at every relink kept, also when no screen is another display (1.8.7's review: no relayout for nothing)" "mutant dockevery $DP 'if (![(DMDispKeyOfScreen(s) ?: @\"\") isEqualToString:[old objectForKey:s] ?: @\"\"]) keys = YES;' 'keys = YES;'"
check "made to fail: More Space reading Apple's id as the key (a relinked TV's scales never found)" "mutant morespace statusbar/MSBDDisplayRegistry.m '== kMSBDDispKeyId ? DMDispRelinkedTo(@(key)) : nil;' '== kMSBDDispKeyId ? @(key) : nil;' c_apple_ids statusbar"
check "made to fail: SpringBoard's names by Apple's id (a relinked TV's name never written)" "mutant names $SP '                    NSString *d = DMDispRelinkedTo(@(key));   // (B4: Apple lists the id the display has now)' '                    NSString *d = @(key);' c_apple_ids statusbar"
[ $fails = 0 ] && echo "test-displayrelink: all checks pass" || { echo "test-displayrelink: checks FAILED"; exit 1; }
