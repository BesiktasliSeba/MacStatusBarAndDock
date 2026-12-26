#!/bin/bash
# FEATURE: finder-native
# test-findernames.sh -- Finder's keys and names: where the arrows go, typing to select, the question about a new extension, Rename N Items, an alias's
# name (common/SelectRule.h, common/FinderNames.h). Each made-to-fail copy must be caught.
set -u
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-findernames.XXXXXX") || exit 1
trap 'rm -rf "${W:?}"' EXIT
one() {   # NAME: the headers as they are in $W/NAME
  xcrun clang -fobjc-arc -Wall -Werror -framework Foundation -I "$W/$1" test-findernames.m -o "$W/$1/t" 2>"$W/$1/cc" && "$W/$1/t" > "$W/$1/out" 2>&1
}
copy() { mkdir -p "$W/$1" && cp ../common/SelectRule.h ../common/FinderNames.h "$W/$1/"; }
copy good; one good; rc=$?; cat "$W/good/cc" "$W/good/out" 2>/dev/null
[ $rc = 0 ] || touch "$W/failed"
broken() {   # NAME FILE FROM TO: that line changed must be seen
  copy "$1"; F="$W/$1/$2"
  A="$3" B="$4" perl -0pi -e 's/\Q$ENV{A}\E/$ENV{B}/' "$F"
  if cmp -s "../common/$2" "$F"; then echo "FAIL $1: the line it changes is gone"; touch "$W/failed"; return; fi
  one "$1"; rc=$?
  if [ -s "$W/$1/cc" ]; then echo "FAIL $1: does not compile"; cat "$W/$1/cc"; touch "$W/failed"
  elif [ $rc = 137 ]; then echo "FAIL $1: the copy was killed, nothing is shown by it"; touch "$W/failed"
  elif [ $rc = 0 ]; then echo "FAIL made to fail, not caught: $1"; touch "$W/failed"
  else echo "PASS caught: $1"; fi
}
broken rows SelectRule.h 'go == MSBD_GO_DOWN ? columns' 'go == MSBD_GO_DOWN ? 1' &
broken lastrow SelectRule.h '&& lead / columns < (count - 1) / columns' '&& 0' &
broken range SelectRule.h '*last = anchor < lead ? lead : anchor;' '*last = lead;' &
broken page SelectRule.h 'if (to > bottom) to = bottom;' '' &
broken order FinderNames.h 'if (!prefix || MSBDNameOrder(n, names[(NSUInteger)best]) == NSOrderedAscending) best = i;' 'if (!prefix) best = i;' &
broken extcase FinderNames.h 'if ([we.lowercaseString isEqualToString:ne.lowercaseString]) return MSBD_EXT_SAME;' 'if ([we isEqualToString:ne]) return MSBD_EXT_SAME;' &
broken words FinderNames.h 'if (x.length > 16 || [x rangeOfCharacterFromSet:NSCharacterSet.whitespaceCharacterSet].location != NSNotFound) return;' '' &
wait
broken addext FinderNames.h '[base stringByAppendingString:s.text ?: @""];' '[names[i] stringByAppendingString:s.text ?: @""];' &
broken secondsame FinderNames.h 'k++) b = [first stringByAppendingFormat:@" %d", k];' 'k++) { (void)k; b = first; break; }' &
broken taken FinderNames.h 'if ([leftLow containsObject:MSBDNameFold(n)])' 'if (0)' &
broken twice FinderNames.h 'if ([made containsObject:MSBDNameFold(n)])' 'if (0)' &
broken lastfirst FinderNames.h '[left containsIndex:(NSUInteger)k] && !holds[k];' '[left containsIndex:(NSUInteger)k];' &
wait
broken nobodyaside FinderNames.h '[steps addObject:@[@(aside), @(MSBD_STEP_ASIDE)]];' '' &
broken bothcases FinderNames.h 'if (next[k] >= 0 && k != aside) holds[next[k]]--;' 'if (next[k] >= 0 && k != aside) holds[next[k]] = 0;' &
broken toolong FinderNames.h '> 240) b =' '> 2400) b =' &
broken accents FinderNames.h 'n.precomposedStringWithCanonicalMapping.lowercaseString' 'n.lowercaseString' &
broken halftar FinderNames.h '*kept = whole.length ? [NSString stringWithFormat:@"%@.%@", nb, whole]' '*kept = whole.length ? [NSString stringWithFormat:@"%@.%@", nb, we]' &
broken newer FinderNames.h 'd > 2 ? @"A newer"' 'd > 2 ? @"An older"' &
wait
[ -e "$W/failed" ] && { echo "SOME FAILED"; exit 1; }
echo "ALL PASS"
