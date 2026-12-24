#!/bin/bash
# test-dockrecentsmatch.sh: a deleted app's blank icon stayed in the Dock's recents in its neighbour's place. SpringBoard's model and its Dock view
# controller as stand-ins with the rules read on 15.6.1 to 18.5 (test-dockrecentsmatch.m), the look after each change as shipped (cut from dock/Dock.x);
# site checks; made-to-fail copies, each must be caught (the first is the code before).
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT; rc=0
X=../dock/Dock.x R=../common/DockRecentsMatch.h
[ -f "$R" ] || { echo "FAIL  $R is missing"; exit 1; }
awk '/^static NSString \*DMRecentsIconName\(id icon\) \{/{f=1} /^\/\/ ---- Apple.s "Show App Library in Dock"/{f=0} f{print}' "$X" > "$W/shipped.h"
[ "$(grep -c . "$W/shipped.h")" -gt 40 ] || { echo "FAIL  the shipped look was not found in $X"; exit 1; }
run() {   # <folder with shipped.h and DockRecentsMatch.h> <out>
  clang -fobjc-arc -Wall -Werror -Wno-objc-method-access -framework Foundation -I "$1" -o "$1/t" test-dockrecentsmatch.m 2> "$2" && "$1/t" >> "$2" 2>&1
}
cp "$R" "$W/"
echo "== the shipped look on SpringBoard's rules"
run "$W" "$W/out" || rc=1; cat "$W/out"; [ $rc = 0 ] || echo "FAIL  test-dockrecentsmatch.m"

echo "== sites"
site() { if [ "$2" = 0 ]; then echo "ok    $1"; else echo "FAIL  $1"; rc=1; fi; }
awk '/^- \(void\)_updateCurrentDisplayItemsAfterContinuityChange:/{f=1} f{print} f&&/^}/{exit}' "$X" > "$W/hook"
awk '/%orig;/{o=NR} /if \(notify\) DMRecentsMatchAfter\(/{m=NR} END{exit !(o && m > o)}' "$W/hook"; site "every change the Dock is told of is followed by a look" $?
[ "$(grep -c 'DMRecentsMatchAfter(@"a change of the recents", kMSBDDockRecentsLookAfter, 0);' "$X")" = 1 ]; site "asked once, after the fades" $?

echo "== made-to-fail copies"
bad() {   # <name> <file> <sed>
  local d; d=$(mktemp -d "$W/bad.XXXX"); cp "$W/shipped.h" "$R" "$d/"; sed "$3" "$d/$2" > "$d/x" && ! cmp -s "$d/x" "$d/$2" || { echo "FAIL  $1: the copy is the same"; return; }
  mv "$d/x" "$d/$2"
  if run "$d" "$d/out"; then echo "FAIL  not caught: $1"; elif [ -x "$d/t" ]; then echo "ok    caught: $1 ($(grep -c 'FAIL:' "$d/out") rows)"; else echo "FAIL  $1 does not build"; head -3 "$d/out"; fi
}
bad "no look (the code before)" shipped.h 's/if (vc) state = DMRecentsMatchLook(vc, why);/if (0 \&\& vc) state = DMRecentsMatchLook(vc, why);/' > "$W/r1" &
bad "the list is not made again" shipped.h 's/if (state != MSBDDockRecentsReload) return state;/return state;/' > "$W/r2" &
bad "a leftover is not seen while a change is parked" DockRecentsMatch.h 's/if (!MSBDDockRecentsHas(want, wants, have\[i\])) return MSBDDockRecentsReload;/;/' > "$W/r3" &
wait
bad "a parked change is not waited for" DockRecentsMatch.h 's/if (parked > 0) return/if (0 \&\& parked > 0) return/' > "$W/r4" &
bad "a fade is not waited for" DockRecentsMatch.h 's/if (busy) return/if (0 \&\& busy) return/' > "$W/r5" &
bad "the wait ends at once" shipped.h 's/n + 1 < kMSBDDockRecentsLooks/0/' > "$W/r6" &
wait
bad "the order is not looked at" DockRecentsMatch.h 's/if (strcmp(want\[i\], have\[i\])) return MSBDDockRecentsReload;/;/' > "$W/r7" &
bad "the list's room is not counted" DockRecentsMatch.h 's/if (room > 0 \&\& wants > room) wants = room;//' > "$W/r8" &
bad "icons are compared as objects" shipped.h 's/return \[n isKindOfClass:\[NSString class\]\] \&\& n.length ? n :/return 0 ? n :/' > "$W/r9" &
wait
wait; cat "$W"/r[0-9]*; [ "$(cat "$W"/r[0-9]* | grep -c '^ok    caught')" = 9 ] || rc=1
[ $rc = 0 ] && echo "ALL PASS" || echo "FAILED"; exit $rc
