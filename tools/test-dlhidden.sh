#!/bin/bash
# FEATURE: hidden-apps
# test-dlhidden.sh -- a browser hidden with Face ID (iPadOS 18) leaves the Dock's Downloads: its folder is not watched (no progress, no bounce, no name) and
# the list kept from before is not used (654, D54). TREE=<dir>: another tree, e.g. the code before the fix with OLD=1: it must fail.
cd "$(dirname "$0")" || exit 1
T=${TREE:-..}; W=$(mktemp -d); trap 'rm -rf "$W"' EXIT; fails=0
fn() { awk -v s="$2" 'index($0, s) == 1 && !/;$/ {f=1} f {print} f && /^}/ {exit}' "$1"; }
build() {   # $1 DownloadProgress.h, $2 Downloads.m, $3 dir
  mkdir -p "$3"; fn "$1" 'static void DMDLRebuildDirWatchesOnQueue(void) {' > "$3/dlh-rebuild.inc"; fn "$1" 'static void DMDLHiddenAppsFollowOnQueue(void) {' > "$3/dlh-follow.inc"
  { fn "$2" 'static NSString *DMDLSourcesKeyFrom(id safari, id apps) {'; fn "$2" 'static NSString *DMDLSourcesKeyNow(void) {'; } > "$3/dlh-key.inc"
  [ -s "$3/dlh-rebuild.inc" ] && [ -s "$3/dlh-key.inc" ] || { echo "FAIL  the functions were not found"; return 1; }
  clang -fobjc-arc -Wall -Werror -Wno-unused-function ${OLD:+-DOLD} -framework Foundation -I"$3" -o "$3/t" test-dlhidden.m
}
P=$T/dock/DownloadProgress.h; D=$T/dock/Downloads.m
build "$P" "$D" "$W/real" && "$W/real/t" "$W/r" || fails=1
if fn "$P" 'static void DMDLQueueEvaluate(NSString *reason) {' | awk '/DMDLHiddenAppsFollowOnQueue\(\);/{a=NR} /DMDLReadBridgePlistsOnQueue\(/{b=NR} END{exit !(a && b && a < b)}'; then echo "PASS  every look at the downloads asks first whether an app was hidden"; else echo "FAIL  the look at the downloads does not ask whether an app was hidden"; fails=1; fi
if awk '/^- \(BOOL\)dm_layoutPile \{/ {f=1} f {print} f && /^}/ {exit}' "$D" | grep -q '^    DMDLHiddenAppsLook();' && grep -q '^static void DMDLHiddenAppsLook(void) { dispatch_async(DMDLEngineQueue(), ^{ if (gDLWatchWanted) DMDLHiddenAppsFollowOnQueue(); }); }$' "$P" \
  && fn "$P" 'static void DMDLEnsureObserversInstalled(void) {' | grep 'com.apple.springboard.hasBlankedScreen' | grep -q '!dark) DMDLHiddenAppsLook();'; then echo "PASS  with no download running it is asked as the pile on the Dock's icon is drawn, and as the screen comes on (680)"
else echo "FAIL  with no download running nobody asks whether an app was hidden"; fails=1; fi
if [ -z "${TREE:-}" ]; then
  mtf() {   # $1 name, $2 P or D, $3 sed
    k=$((k + 1)); local d="$W/m$k" p="$P" q="$D"; mkdir -p "$d"
    if [ "$2" = P ]; then sed -E "$3" "$P" > "$d/c"; cmp -s "$d/c" "$P" && { echo "FAIL  mtf $1: the copy did not change"; fails=1; return; }; p="$d/c"; else sed -E "$3" "$D" > "$d/c"; cmp -s "$d/c" "$D" && { echo "FAIL  mtf $1: the copy did not change"; fails=1; return; }; q="$d/c"; fi
    build "$p" "$q" "$d" > "$d/b.txt" 2>&1 || { echo "FAIL  mtf $1: did not build"; head -3 "$d/b.txt"; fails=1; return; }
    if "$d/t" "$d/r" > "$d/o.txt" 2>&1; then echo "FAIL  mtf $1: not caught"; fails=1; elif grep -q '^test-dlhidden: ' "$d/o.txt"; then echo "PASS  mtf $1: caught"; else echo "FAIL  mtf $1: did not run to its end"; fails=1; fi
  }
  mtf "a browser that is not ticked is watched though hidden, as up to 1.9.5.2" P 's/if \(\[hidden containsObject:b\[0\]\]\) continue;/if (0 \&\& [hidden containsObject:b[0]]) continue;/'
  mtf "an app hidden later is not noticed" P 's/if \(!gDLHiddenThen \|\| \[gDLHiddenThen isEqualToSet:MSBDSystemHiddenApps\(\)\]\) return;/return;/'
  mtf "the row of a running download stays" P 's/if \(!\[vf\.folderPath isEqualToString:oldDir\]\) continue;/continue;/'
  mtf "the kept list's key does not know the hidden apps, as up to 1.9.5.2" D 's/return hidden\.count \? /return 0 ? /'
fi
[ $fails = 0 ] && echo "test-dlhidden: all pass" || { echo "test-dlhidden: FAILED"; exit 1; }
