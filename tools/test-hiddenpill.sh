#!/bin/bash
# FEATURE: hidden-apps
# test-hiddenpill.sh -- what an app hidden with Face ID (iPadOS 18) plays or shows is not in the bar's Live Activities (649, D54).
# TREE=<dir>: another tree, e.g. the code before the fix: it must fail.
cd "$(dirname "$0")" || exit 1
S=${TREE:-..}/statusbar/MSBDSystemMenus.m; W=$(mktemp -d); trap 'rm -rf "$W"' EXIT; fails=0
fn() { awk -v s="$2" 'index($0, s) == 1 && !/;$/ {f=1} f {print} f && /^}/ {exit}' "$1"; }
build() {   # $1 the file, $2 dir
  mkdir -p "$2"; for f in 'static int DMLAOrder(' 'static NSArray<DMLAItem *> *DMLAShownItems(void) {' 'static void DMLANowPlayingApply(' 'static void DMLANowPlayingRead(void) {' 'static void DMLAAppsUse('; do fn "$1" "$f" > "$2/one"; [ -s "$2/one" ] || { echo "FAIL  not found: $f"; return 1; }; cat "$2/one"; done > "$2/hp-real.inc" || { cat "$2/hp-real.inc"; return 1; }
  clang -fobjc-arc -Wall -Werror -Wno-unused-function -Wno-unused-variable -framework Foundation -framework QuartzCore -framework CoreGraphics -I"$2" -I"$W" -o "$2/t" test-hiddenpill.m
}
T=${TREE:-..}/statusbar/MSBDControlCenterToday.x   # (Mac Control Center's media tile: its -dm_refresh, without the debug build's test state)
tile() { awk '/^@implementation DMCCTNowPlayingTile/ {i=1} i && /^- \(void\)dm_refresh \{/ {f=1} f && /^#if DEBUG/ {skip=1} f && !skip {print} /^#endif/ {skip=0} f && /^}/ {exit}' "$1" > "$2/tile.inc"; [ -s "$2/tile.inc" ]; }
tile "$T" "$W" || { echo "FAIL  not found: the media tile's dm_refresh"; fails=1; }
build "$S" "$W/real" && "$W/real/t" || fails=1
if grep -qF -- '- (void)tileWillPresent { if (self.old || !self.fetched || self.hasApp) [self dm_refresh]; self.old = NO; }' "$T"; then echo "PASS  the media tile asks again at every opening: an app hidden since is not named (698)"; else echo "FAIL  the media tile keeps the name of an app hidden since it was last asked"; fails=1; fi
if awk '/^static UIView \*DMLAMakeCard\(.*\{$/ {f=1} f {print} f && /^}/ {exit}' "$S" | grep -qF 'if (!it || (it.bundleID.length && [hidden containsObject:it.bundleID])) continue;'; then echo "PASS  nor does a pill still in the bar open its card (698)"; else echo "FAIL  a pill still in the bar opens a hidden app's card"; fails=1; fi
if [ -z "${TREE:-}" ]; then
  mtf() {   # $1 name, $2 sed
    k=$((k + 1)); local d="$W/m$k"; mkdir -p "$d"; sed -E "$2" "$S" > "$d/c.m"; cmp -s "$d/c.m" "$S" && { echo "FAIL  mtf $1: the copy did not change"; fails=1; return; }
    build "$d/c.m" "$d" > "$d/b.txt" 2>&1 || { echo "FAIL  mtf $1: did not build"; head -3 "$d/b.txt"; fails=1; return; }
    if "$d/t" > "$d/o.txt" 2>&1; then echo "FAIL  mtf $1: not caught"; fails=1; elif grep -q '^test-hiddenpill: ' "$d/o.txt"; then echo "PASS  mtf $1: caught"; else echo "FAIL  mtf $1: did not run to its end"; fails=1; fi
  }
  mtf "a hidden app's music has a pill, as up to 1.9.5.2" 's/if \(bid\.length \&\& \[MSBDSystemHiddenApps\(\) containsObject:bid\]\) \{/if (0) {/'
  mtf "the pill that was there stays" 's/^        if \(it\) \{ \[gLAItems removeObjectForKey:@"np"\];.*$//'
  mtf "a hidden app's Live Activity is shown" 's/if \(\[MSBDSystemHiddenApps\(\) containsObject:bid\]\) \{ if \(!it\) return; what = 2; \}//'
  mtf "a call of a hidden app names it, and an app hidden since keeps its pill (680)" 's/ \&\& !\(it\.bundleID\.length \&\& \[hidden containsObject:it\.bundleID\]\)\) \[out/) [out/'
  mtf "the shown pills are kept though another app is hidden now" 's/\[hidden isEqualToSet:then \?: \[NSSet set\]\]/YES/'
  mtft() { local d="$W/k$((++kt))"; mkdir -p "$d"; sed -E "$2" "$T" > "$d/c.x"; cmp -s "$d/c.x" "$T" && { echo "FAIL  mtf $1: the copy did not change"; fails=1; return; }
    tile "$d/c.x" "$d" && build "$S" "$d" > "$d/b.txt" 2>&1 && { "$d/t" > "$d/o.txt" 2>&1; grep -q '^FAIL' "$d/o.txt" && grep -q '^test-hiddenpill: ' "$d/o.txt"; } && echo "PASS  mtf $1: caught" || { echo "FAIL  mtf $1: not caught"; fails=1; }; }
  mtft "the media tile shows what a hidden app plays (680)" 's/use\(\[hidden containsObject:\(__bridge NSString \*\)bid \?: @""\]\);/use(NO);/'
  mtft "the media tile names the hidden app" 's/if \(secret \|\| title\.length/if (title.length/'
  mtf "iPadOS is asked on the main thread only" 's/^ *MSBDSystemHiddenApps\(\);.*$//'
fi
[ $fails = 0 ] && echo "test-hiddenpill: all pass" || { echo "test-hiddenpill: FAILED"; exit 1; }
