#!/bin/bash
# FEATURE: system-utils
# test-indexguard.sh: when Settings' list of tweak settings switches itself off (macsettings/TweakSearch.x's loop guard, common/IndexGuard.h; 1.9.5,
# the pattern of GitHub #30). The real code, cut out, on simulated starts of Settings (test-indexguard.m): a quit, the Home Screen, an end for memory
# while the list is built or handed to Spotlight switch nothing off; two crashes in a row do, at the same start as up to 1.9.4, a late report
# included; Settings says so where the switch is, and switching it on works at once. Then the sites, then made-to-fail copies: each must fail.
# IDX_SRC=<file>: another TweakSearch.x, e.g. the one of 1.9.4 (every end counts there: the test must fail on it).
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
SRC=${IDX_SRC:-../macsettings/TweakSearch.x}; HDR=../common/IndexGuard.h; ROWS=../macsettings/AppleAppRows.x; ROOT=../statusbar/macstatusbarprefs/MSBRootListController.m
rc=0
fn() { awk -v h="$2" 'index($0, h) == 1 {f=1} f {print} f && /^[}]/ {exit}' "$1"; }   # one function of a file, from its first line
cut_real() {   # $1 TweakSearch.x, $2 the cut file: the switches, then the whole loop guard with its first build
  { fn "$1" 'static void MTSReadSwitches(void) {'
    awk '/^\/\/ ---- the loop guard/ {f=1} /^\/\/ ---- building the index/ {exit} f {print}' "$1"; } > "$2"
}
build() {   # $1 IndexGuard.h, $2 TweakSearch.x, $3 work dir
  local d=$3 defs=""
  rm -rf "${d:?}/t"; mkdir -p "$d/t"
  cp test-indexguard.m ../common/CrashReports.h "$d/t/" && cp "$1" "$d/t/IndexGuard.h" && cut_real "$2" "$d/t/idx-real.inc" || return 1
  grep -q '^static BOOL MTSGuardJudge(' "$d/t/idx-real.inc" || defs="-DIDX_OLD"
  if grep -q '^static _Atomic int gMTSGuardAway;' "$d/t/idx-real.inc"; then defs="$defs -DIDX_AWAY"; fi
  # shellcheck disable=SC2086
  clang -fobjc-arc -O1 -Wall -Wno-unused-function -Wno-unused-variable -Werror $defs -framework Foundation -o "$d/t/run" "$d/t/test-indexguard.m" 2> "$d/cc.txt"
}
play() { rm -rf "${1:?}/reports"; mkdir -p "$1/reports"; "$1/t/run" "$1/reports"; }
echo "== the rule and the real code"
if build "$HDR" "$SRC" "$W"; then play "$W" || rc=1; else head -20 "$W/cc.txt"; echo "FAIL  test-indexguard.m does not build"; rc=1; fi
[ -z "${IDX_SRC:-}" ] || exit $rc

echo "== the sites"
sites() {   # $1 TweakSearch.x, $2 AppleAppRows.x, $3 MSBRootListController.m, $4 quiet: the number of site checks that fail
  local T=$1 A=$2 P=$3 q=$4 n=0
  site() { if eval "$2"; then [ -n "$q" ] || echo "PASS  $1"; else [ -n "$q" ] || echo "FAIL  $1"; n=$((n + 1)); fi; }
  site "nothing is built while the guard waits, whoever asks" \
    "fn $T 'static void MTSRebuild(NSString *why) {' | sed -n 2p | grep -q '^    if (gMTSGuardWaits) {.* return; }'"
  site "the mark stays until the hand-over to Spotlight is done (the crash it was made for can be in there)" \
    "fn $T 'static void MTSRebuild(NSString *why) {' | awk '/MTSGuardMark\(others/{a=NR} /MTSSyncSpotlight\(spot/{b=NR} /MTSGuardMark\(0\)/{c=NR} END{exit !(a && a < b && b < c)}'"
  site "a start asks the guard first, hears of the Home Screen from then on, and builds only through its first build" \
    "awk '/^%ctor/{f=1} f' $T | awk '/^    MTSGuardAtStart\(\);/{a=NR} /MTSGuardLeft\(\[note.name isEqualToString:UIApplicationDidEnterBackgroundNotification\]\)/{b=NR} /^    MTSFirstBuild\(\);/{c=NR} END{exit !(a && a < b && b < c)}' && [ \$(grep -c 'MTSRebuild(@\"Settings started\")' $T) = 1 ]"
  site "the General page says it first in its Settings Search group, and what is not true then is not said" \
    "fn $A 'static NSString *AARSearchFooter(void) {' | grep -q 'MSBDIndexGuardOff(kMSBDIndexSearch) ? \[TX(@MSBD_INDEX_SEARCH_TEXT)' && fn $A 'static NSString *AARSearchFooter(void) {' | grep -q 'if (!ownOut) says = \[says stringByAppendingString:TX(@\" MacStatusBar&Dock.s own settings are always found.\")\];' && grep -q 'AARGroup(@\"MSBD_SETTINGS_SEARCH_GROUP\", TX(@\"Settings Search\"), AARSearchFooter())' $A"
  site "  ... an open page follows, and Search Field in Settings switched on tries our own rows again" \
    "[ \$(grep -c 'AARSearchFooterFollows(' $A) = 5 ] && grep -q '^        notify_register_dispatch(MSBD_INDEX_PAGE_NOTE, .*AARSearchFooterFollows(gAARGeneralPage);' $A && grep -q 'if (\[key isEqualToString:@\"sidebarSearch\"\] && on) MTSGuardOwnAgain();' $A"
  site "the Status Bar page says it first in the Spotlight group's footer, only then" \
    "grep -A3 'if (\[self msb_rootPage\] && MSBDIndexGuardOff(kMSBDIndexSpotlight)) for (PSSpecifier \*spec in _specifiers) if (\[spec.identifier isEqualToString:@\"SPOTLIGHT_GROUP\"\]) {' $P | grep -q 'setProperty:\[TX(@MSBD_INDEX_SPOT_TEXT) stringByAppendingString:'"
  site "  ... and the line goes as soon as the switch is on again" \
    "grep -A4 'if (indexSaid && !MSBDIndexGuardOff(kMSBDIndexSpotlight)) {' $P | grep -q 'reloadSpecifiers'"
  return $n
}
sites "$SRC" "$ROWS" "$ROOT" || rc=1
site1() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; rc=1; fi; }
text() { sed -n "s/^#define MSBD_INDEX_$1 *\"\(.*\)\"\$/\1/p" "$HDR"; }
row=$(plutil -convert json -o - ../statusbar/macstatusbarprefs/Resources/Root.plist | python3 -I -c 'import json, sys; print([i["label"] for i in json.load(sys.stdin)["items"] if i.get("key") == "spotlightTweakSettings"][0])')
site1 "the lines name the switches as Settings does ($row, Show Tweak Settings in Search, Search Field in Settings)" \
  "[ -n '$row' ] && case \"\$(text SPOT_TEXT)\" in \"$row is off because \"*) true;; *) false;; esac && case \"\$(text SEARCH_TEXT)\" in 'Show Tweak Settings in Search is off because '*) true;; *) false;; esac && grep -q 'TXN(@\"Show Tweak Settings in Search\"), @\"SEARCH_TWEAK_SETTINGS\"' $ROWS && case \"\$(text OWN_TEXT)\" in *'turn Search Field in Settings off and on.') true;; *) false;; esac && grep -q 'TXN(@\"Search Field in Settings\"), @\"MSBD_SIDEBAR_SEARCH\"' $ROWS"
site1 "an open Status Bar page is told by the note it listens to" \
  "[ \"\$(sed -n 's/^#define MSBD_INDEX_PAGE_NOTE *\"\([^\"]*\)\".*/\1/p' $HDR)\" = \"\$(sed -n 's/^#define MSBD_SPOT_GUARD_NOTIFY *\"\([^\"]*\)\".*/\1/p' ../common/SpotlightGuard.h)\" ]"
site1 "the reports are looked for where Settings' own Recent Crashes page reads them" \
  "[ \"\$(sed -n 's/^#define MSBD_INDEX_REPORTS *\"\([^\"]*\)\".*/\1/p' $HDR)\" = \"\$(sed -n 's/^#define MSBD_CRASH_LOGS_DIR @\"\([^\"]*\)\".*/\1/p' ../statusbar/macstatusbarprefs/MSBRecentCrashesController.m)\" ]"

echo "== made-to-fail copies (each must fail)"
mtf() {   # $1 name, $2 h (IndexGuard.h) or t (TweakSearch.x), $3 old, $4 new: a copy with one change; the test must fail on it
  local from=$HDR; [ "$2" = h ] || from=$SRC
  if ! python3 -I - "$from" "$W/copy" "$3" "$4" <<'PY'
import sys
src, dst, old, new = sys.argv[1:5]
t = open(src, encoding='utf-8').read()
if t.count(old) != 1: sys.exit('%d times: %s' % (t.count(old), old))
open(dst, 'w', encoding='utf-8').write(t.replace(old, new))
PY
  then echo "FAIL  made-to-fail ($1): the line to change is not there once"; rc=1; return; fi
  local h=$HDR t=$SRC; [ "$2" = h ] && h=$W/copy || t=$W/copy
  if ! build "$h" "$t" "$W"; then head -5 "$W/cc.txt"; echo "FAIL  made-to-fail ($1): did not build"; rc=1; return; fi
  if play "$W" > /dev/null; then echo "FAIL  made-to-fail ($1): the checks still pass"; rc=1; else echo "PASS  made-to-fail ($1): caught"; fi
}
mtf "every end counts (the rule up to 1.9.4)" h 'if (ends >= 2 && crashes >= 2) return kMSBDIndexOff;' 'if (ends >= 2) return kMSBDIndexOff;'
mtf "one crash is enough" h 'if (ends >= 2 && crashes >= 2) return kMSBDIndexOff;' 'if (ends >= 2 && crashes >= 1) return kMSBDIndexOff;'
mtf "crashes are not counted" h 'if (ends >= 2 && crashes >= 2) return kMSBDIndexOff;' ''
mtf "no reports, no end of it" h 'if (inFront >= 5) return kMSBDIndexOff;' ''
mtf "it never waits for a late report" h 'if (ends >= 2 && inFront >= 1 && age < kMSBDIndexReportBy) return kMSBDIndexWait;' ''
mtf "it waits after the Home Screen too" h 'if (ends >= 2 && inFront >= 1 && age' 'if (ends >= 2 && age'
mtf "Settings says it with the switch on" h 'return (stored & which) && !(MSBDIndexOnNow() & which);' 'return (stored & which) != 0;'
mtf "the guard's word outlives the switch" h 'if (left != stored) MSBDIndexGuardStore(left);' ''
mtf "both switches named, whichever was on" t '    MSBDIndexGuardStore(were);' '    MSBDIndexGuardStore(3);'
mtf "nothing is said" t '    MSBDIndexGuardStore(were);' ''
mtf "an end after the Home Screen counts as one in front" t '@(MTSGuardOf(row, @"front") + (left ? 0 : 1))' '@(MTSGuardOf(row, @"front") + 1)'
mtf "gone before the work begins is not remembered" t '    atomic_store(&gMTSGuardAway, left ? 1 : 0);' '    if (atomic_load(&gMTSGuardBusy)) atomic_store(&gMTSGuardAway, left ? 1 : 0);'
mtf "back in Settings is not heard of" t '    atomic_store(&gMTSGuardAway, left ? 1 : 0);' '    if (left) atomic_store(&gMTSGuardAway, 1);'
mtf "left while the mark is written: written over" t '    } while (atomic_load(&gMTSGuardAway) != away);' '    } while (0);'
mtf "left while the work runs: not written" t '    if (atomic_load(&gMTSGuardBusy)) MTSGuardSayAway();' ''
mtf "the row begins anew at every start" t '@{@"since": @(since > 0 ? since : MSBD_INDEX_NOW())' '@{@"since": @(MSBD_INDEX_NOW())'
mtf "a row without a beginning counts every old crash" t '@{@"since": @(since > 0 ? since : MSBD_INDEX_NOW())' '@{@"since": @(since)'
mtf "a finished build does not end the row" t '    if (!kind) for (int k = 1; k <= 2; k++) CFPreferencesSetAppValue(MTSGuardRowKey(k), NULL, kMTSSettingsDomain);' '    if (!kind) {}'
mtf "the late look is not made" t 'gMTSGuardWaits = NO; MTSGuardJudge(first);' 'gMTSGuardWaits = NO;'
mtf "after the wait nothing is built" t '{ gMTSGuardWaits = NO; MTSGuardJudge(first);' '{ MTSGuardJudge(first);'
mtf "our own rows share the count of the others" t 'static CFStringRef MTSGuardRowKey(int kind) { return kind == 1 ? CFSTR("tweakIndexOwnRow") : CFSTR("tweakIndexRow"); }' 'static CFStringRef MTSGuardRowKey(int kind) { return CFSTR("tweakIndexRow"); }'
mtf "our own rows are not left out" t '        CFPreferencesSetAppValue(CFSTR("tweakIndexOwnOff"), (__bridge CFStringRef)MTSPartStamp(), kMTSSettingsDomain);' ''
mtf "no way back for our own rows" t '    CFPreferencesSetAppValue(CFSTR("tweakIndexOwnOff"), NULL, kMTSSettingsDomain);
    CFPreferencesAppSynchronize(kMTSSettingsDomain);
    gMTSOwnOn' '    gMTSOwnOn'
msite() {   # $1 name, $2 t, a or p (the file), $3 a sed command: a site check must fail on the copy
  local T=$SRC A=$ROWS P=$ROOT f; case $2 in t) f=$T;; a) f=$A;; p) f=$P;; esac
  sed "$3" "$f" > "$W/site"; if cmp -s "$W/site" "$f"; then echo "FAIL  made-to-fail ($1): the copy did not change"; rc=1; return; fi
  case $2 in t) T=$W/site;; a) A=$W/site;; p) P=$W/site;; esac
  if sites "$T" "$A" "$P" quiet; then echo "FAIL  made-to-fail ($1): the site checks still pass"; rc=1; else echo "PASS  made-to-fail ($1): caught"; fi
}
msite "S1 a build while the guard waits" t '/^    if (gMTSGuardWaits) {.* return; }/d'
msite "S2 the mark goes before the hand-over" t 's/^            CFAbsoluteTime t0 = CFAbsoluteTimeGetCurrent();/&MTSGuardMark(0);/;s/^            MTSGuardMark(0);$//'
msite "S3 the Home Screen is not heard of" t '/MTSGuardLeft(\[note.name/d'
msite "S4 the General page never says it" a 's/AARGroup(@"MSBD_SETTINGS_SEARCH_GROUP", TX(@"Settings Search"), AARSearchFooter())/AARGroup(@"MSBD_SETTINGS_SEARCH_GROUP", @"Settings Search", nil)/'
msite "S5 no way back on the General page" a '/MTSGuardOwnAgain();$/d;/ && on) MTSGuardOwnAgain();/d'
msite "S8 an open General page is not told" a '/^        notify_register_dispatch(MSBD_INDEX_PAGE_NOTE/d'
msite "S6 the Status Bar page never says it" p '/setProperty:\[TX(@MSBD_INDEX_SPOT_TEXT/d'
msite "S7 the line stays with the switch on again" p 's/if (indexSaid && !MSBDIndexGuardOff(kMSBDIndexSpotlight)) {/if (0) {/'
[ $rc = 0 ] && echo "test-indexguard: all pass" || echo "test-indexguard: FAILED"
exit $rc
