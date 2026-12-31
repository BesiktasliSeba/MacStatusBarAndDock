#!/bin/bash
# test-spotguard.sh: when our three additions to Apple's Spotlight (Tweak Settings Pages, Actions, Windows) switch themselves off (GitHub #30, 1.9.5).
# common/SpotlightGuard.h's rule and the real code of statusbar/MSBDSystemUtilities.m on stored settings (test-spotguard.m): only a failure of the
# Spotlight app on the screen counts, never an end for memory or a kill, nor a crash while Spotlight is closing; two within ten minutes switch the
# three off; Settings says so until one is on again; that works at once. Then the sites, then made-to-fail copies: each must fail.
# SPG_SRC=<file>: another MSBDSystemUtilities.m, e.g. the one of 1.9.4 (its guard hears of every end alike: the test must fail on it).
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
SRC=${SPG_SRC:-../statusbar/MSBDSystemUtilities.m}; HDR=../common/SpotlightGuard.h; ROOT=../statusbar/macstatusbarprefs/MSBRootListController.m
rc=0
fn() { awk -v h="$2" 'index($0, h) == 1 {f=1} f {print} f && /^[}]/ {exit}' "$1"; }   # one function of a file, from its first line
cut_real() {   # $1 MSBDSystemUtilities.m, $2 the cut file
  { grep -E '^static (BOOL gSpotActions|BOOL gSpotGuardTripped|NSArray<NSDictionary \*> \*gSpotItems|CFTimeInterval gSpotAskedAt)' "$1"
    fn "$1" 'static void DMSpotPublishState(void) {'
    fn "$1" 'static void DMSpotGuardSetNote(BOOL on) {'
    fn "$1" 'static void DMSpotReadPrefs(void) {'
    grep -E '^static (void \(\*o_SpotSceneDied\)|unsigned long long gSpotIntent |double gSpotIntentAt |void \(\*o_SpotIntent\))' "$1"
    fn "$1" 'static void DMSpotIntent(id self, SEL _cmd, unsigned long long intent) {'
    fn "$1" 'static void DMSpotSceneDied(id self, SEL _cmd) {'
    fn "$1" 'static void DMSpotEnded(id context, unsigned domain, unsigned long long code) {'; } > "$2"
}
build() {   # $1 SpotlightGuard.h, $2 MSBDSystemUtilities.m, $3 work dir
  local d=$3 defs=""
  rm -rf "${d:?}/t"; mkdir -p "$d/t/tools" "$d/t/common" "$d/t/statusbar"
  cp test-spotguard.m "$d/t/tools/" && cp "$1" "$d/t/common/SpotlightGuard.h" && cp ../statusbar/SwitcherStale.h "$d/t/statusbar/" && cut_real "$2" "$d/t/tools/spg-real.inc" || return 1
  grep -q '^static void DMSpotEnded(' "$d/t/tools/spg-real.inc" || defs="-DSPG_OLD"
  # shellcheck disable=SC2086
  clang -fobjc-arc -O1 -Wall -Wno-unused-function -Wno-unused-variable -Wno-unused-but-set-variable -Werror $defs -framework Foundation -framework QuartzCore -o "$d/t/run" "$d/t/tools/test-spotguard.m" 2> "$d/cc.txt"
}
echo "== the rule and the real code"
if build "$HDR" "$SRC" "$W"; then "$W/t/run" || rc=1; else head -20 "$W/cc.txt"; echo "FAIL  test-spotguard.m does not build"; rc=1; fi
[ -z "${SPG_SRC:-}" ] || exit $rc

echo "== the sites"
sites() {   # $1 MSBDSystemUtilities.m, $2 MSBRootListController.m, $3 quiet: the number of site checks that fail
  local M=$1 P=$2 q=$3 n=0
  site() { if eval "$2"; then [ -n "$q" ] || echo "PASS  $1"; else [ -n "$q" ] || echo "FAIL  $1"; n=$((n + 1)); fi; }
  site "every end of the Spotlight app, and of no other, reaches the guard with its reason" \
    "[ \$(grep -c 'DMSpotEnded(context, domain, code);' $M) = 1 ] && fn $M 'MSBD_INTERNAL void MSBDSpotlightNoteAppExit(' | grep -q '^    if (\[bid isEqualToString:@\"com.apple.Spotlight\"\]) DMSpotEnded(context, domain, code);'"
  site "  ... SpringBoard's exit callback hands every end on, on the main thread" \
    "fn ../statusbar/MSBDForceQuit.x 'static void DMSharedAppDidExit(' | grep -q '^        MSBDSpotlightNoteAppExit(b, context, domain, code);' && fn ../statusbar/MSBDForceQuit.x 'static void DMSharedAppDidExit(' | grep -q 'if (\[NSThread isMainThread\]) run();'"
  site "SpringBoard's word to the Spotlight app (opening, open, closing, closed) is heard, from the start on, and passed on unchanged" \
    "fn $M 'static void DMSpotGuardInit(void) {' | grep -q '^    MSHookMessageEx(c, NSSelectorFromString(@\"updateIntent:\"), (IMP)DMSpotIntent, (IMP \*)&o_SpotIntent);' && fn $M 'static void DMSpotInit(void) {' | grep -q '^    DMSpotGuardInit();' && fn $M 'static void DMSpotIntent(id self' | grep -q '^    o_SpotIntent(self, _cmd, intent);'"
  site "SpotlightUI's call that does not say why is no longer hooked, and nothing waits for a respring" \
    "! grep -q 'didInvalidateSceneWhenForeground\|gSpotGuardTripped' $M"
  site "the Status Bar page says it first in the Spotlight group's footer, only then" \
    "grep -A3 'if (\[self msb_rootPage\] && MSBDSpotGuardSays(kMSBBarDomain)) for (PSSpecifier \*spec in _specifiers) if (\[spec.identifier isEqualToString:@\"SPOTLIGHT_GROUP\"\]) {' $P | grep -q 'setProperty:\[TX(@MSBD_SPOT_GUARD_TEXT) stringByAppendingString:'"
  site "  ... an open page follows the guard" \
    "fn $P '- (void)viewDidLoad {' | awk '/MSBD_SPOT_GUARD_NOTIFY, &_msbSpotGuardToken/{a=NR} /MSBStageManagerAvailable\(\)\) return;/{b=NR} END{exit !(a && b > a)}' && grep -q 'if (_msbSpotGuardToken) notify_cancel(_msbSpotGuardToken);' $P"
  site "  ... and the line goes as soon as one of the three is on again" \
    "grep -A4 'if (spotSaid && !MSBDSpotGuardSays(kMSBBarDomain)) {' $P | grep -q 'reloadSpecifiers'"
  return $n
}
sites "$SRC" "$ROOT" || rc=1
text=$(sed -n 's/^#define MSBD_SPOT_GUARD_TEXT *"\(.*\)"$/\1/p' "$HDR")
python3 -I - "$text" <<'PY' || rc=1
import plistlib, sys
text = sys.argv[1]
items = plistlib.load(open('../statusbar/macstatusbarprefs/Resources/Root.plist', 'rb'))['items']
rows = {i.get('key'): i.get('label') for i in items}
want = [rows.get(k) for k in ('spotlightTweakSettings', 'spotlightActions', 'spotlightWindows')]
ok = all(want) and all(w in text for w in want) and rows.get('spotlightFiles') not in text
print('%s  the line names the three switches as Settings does (%s), not %s' % ('PASS' if ok else 'FAIL', ', '.join(map(str, want)), rows.get('spotlightFiles')))
ids = [i for i in items if i.get('id') == 'SPOTLIGHT_GROUP']
ok2 = len(ids) == 1 and bool(ids[0].get('footerText')) and text not in ids[0]['footerText']
print('%s  the group on the page is there once, and its own footer does not say it' % ('PASS' if ok2 else 'FAIL'))
sys.exit(0 if ok and ok2 else 1)
PY

echo "== made-to-fail copies (each must fail)"
mtf() {   # $1 name, $2 h (the header) or m (MSBDSystemUtilities.m), $3 old, $4 new: a copy with one change; the test must fail on it
  local from=$HDR; [ "$2" = h ] || from=$SRC
  if ! python3 -I - "$from" "$W/copy" "$3" "$4" <<'PY'
import sys
src, dst, old, new = sys.argv[1:5]
t = open(src, encoding='utf-8').read()
if t.count(old) != 1: sys.exit(3)
open(dst, 'w', encoding='utf-8').write(t.replace(old, new))
PY
  then echo "FAIL  made-to-fail '$1': its text is not there once (the code changed: update the copy)"; rc=1; return; fi
  local h=$HDR m=$SRC; if [ "$2" = h ]; then h=$W/copy; else m=$W/copy; fi
  if ! build "$h" "$m" "$W"; then head -5 "$W/cc.txt"; echo "FAIL  made-to-fail '$1' does not build"; rc=1; return; fi
  if SPG_QUIET=1 "$W/t/run" > "$W/out.txt"; then echo "FAIL  made-to-fail '$1' passed: the test does not catch it"; rc=1; else echo "PASS  made-to-fail '$1' caught ($(grep -c '^FAIL  ' "$W/out.txt"))"; fi
}
mtf "F1 every end counts (up to 1.9.4)" h 'default: return MSBDExitStatusIsCrash(domain, code);' 'default: return YES;'
mtf "F2 the watchdog does not count" h '(uint32_t)code == 0x8badf00dU' '(uint32_t)code == 0U'
mtf "F3 a widened code is not known" h '(uint32_t)code == 0x8badf00dU' 'code == 0x8badf00dULL'
mtf "F4 only signals count" h 'case 3: case 6: case 8: case 18: case 23: case 28: return YES;' 'case 3: case 6: case 8: case 18: case 23: case 28: return NO;'
mtf "F5 no ten minutes" h 'kMSBDSpotGuardWindow = 600.0' 'kMSBDSpotGuardWindow = 60000.0'
mtf "F6 the first failure is enough" h '{ *first = now; return NO; }' '{ *first = now; return YES; }'
mtf "F7 not counted anew" h '    *first = 0.0;   // (counted anew once a switch is on again)' ''
mtf "F8 Settings says it with one on again" h 'if (MSBDSpotGuardBool(k, domain)) return NO;' 'if (MSBDSpotGuardBool(k, domain)) continue;'
mtf "F9 failures off the screen count" m 'if (!ours || !up || !fault || ' 'if (!ours || !fault || '
mtf "F15 only Spotlight's own window counts as on the screen" m 'up = front < 0 ? DMSpotlightShown() : front,' 'up = DMSpotlightShown(),'
mtf "F16 an exit that does not say it counts always" h '(st, front) ? 1 : 0) : -1;' '(st, front) ? 1 : 0) : 1;'
mtf "F10 Spotlight's own crashes count" m 'if (!ours || !up || !fault || ' 'if (!up || !fault || '
mtf "F11 off without a word" m '    DMSpotGuardSetNote(YES);' ''
mtf "F12 the record stays" m '    if (a || w || t) DMSpotGuardSetNote(NO);' '    '
mtf "F13 an open page is not told" m '    notify_post(MSBD_SPOT_GUARD_NOTIFY);' ''
mtf "F14 the Spotlight app is not told" m $'    gSpotActions = gSpotWindows = gSpotTweaks = NO;\n    DMSpotPublishState();\n    notify_post("com.besiktasliseba.macstatusbar/prefsChanged");' $'    gSpotActions = gSpotWindows = gSpotTweaks = NO;\n    notify_post("com.besiktasliseba.macstatusbar/prefsChanged");'
mtf "F17 a crash while closing counts" m '!fault || closing || ' '!fault || '
mtf "F18 an old closed is believed" h '&& told > 0.0 && told >= cameUp;' '&& told > 0.0;'
mtf "F22 the new app's open comes first" h 'if (lastClosing > 0.0 && now - lastClosing < kMSBDSpotClosingFor) return YES;' ''
mtf "F23 closing for ever" h 'kMSBDSpotClosingFor = 2.0' 'kMSBDSpotClosingFor = 2000.0'
mtf "F19 closed is not closing" h 'return intent == 3 || intent == 4;' 'return intent == 3;'
mtf "F20 open counts as closing" h 'return intent == 3 || intent == 4;' 'return intent >= 2;'
mtf "F21 the word is not kept" m 'gSpotIntent = intent; gSpotIntentAt' 'gSpotIntentAt'
msite() {   # $1 name, $2 m or p (the page), $3 sed: a copy of the file; a site check must fail on it
  local from=$SRC; [ "$2" = m ] || from=$ROOT
  sed "$3" "$from" > "$W/copy"
  if cmp -s "$from" "$W/copy"; then echo "FAIL  made-to-fail '$1' changed nothing"; rc=1; return; fi
  if [ "$2" = m ]; then sites "$W/copy" "$ROOT" q; else sites "$SRC" "$W/copy" q; fi
  if [ $? = 0 ]; then echo "FAIL  made-to-fail '$1' passed the site checks"; rc=1; else echo "PASS  made-to-fail '$1' caught"; fi
}
msite "S1 no end reaches the guard" m '/^    if (\[bid isEqualToString:@"com.apple.Spotlight"\]) DMSpotEnded(context/d'
msite "S2 every app's end reaches it" m 's/^    if (\[bid isEqualToString:@"com.apple.Spotlight"\]) DMSpotEnded/    DMSpotEnded/'
msite "S6 the word is not heard" m '/^    DMSpotGuardInit();/d'
msite "S7 the word is not passed on" m '/^    o_SpotIntent(self, _cmd, intent);/d'
msite "S3 the page never says it" p '/setProperty:\[TX(@MSBD_SPOT_GUARD_TEXT/d'
msite "S4 the page follows only with Stage Manager" p '/MSBD_SPOT_GUARD_NOTIFY, &_msbSpotGuardToken/d'
msite "S5 the line stays until the page is opened again" p '/if (spotSaid && /d'
[ $rc = 0 ] && echo "PASS: test-spotguard" || echo "FAIL: test-spotguard"
exit $rc
