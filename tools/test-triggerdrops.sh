#!/bin/bash
# FEATURE: debugtriggers
# Mac test of the debug triggers' files (289c, common/TriggerDrops.h, test-triggerdrops.m): a new command in /tmp/macstatusbar-trigger is told by
# inode + nanosecond modification time + size (a rewrite within the same second runs: it was lost when compared by the second), and the drop
# folder /tmp/macstatusbar-trigger.d runs each writer's file once, oldest first (two lanes never replace each other's command). Then made-to-fail
# copies of the header, each of which the compiled checks must catch.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
CC="clang -O1 -fobjc-arc -Wall -Werror -Wno-unused-function -framework Foundation"
$CC -o "$W/ttd" test-triggerdrops.m
mkdir -p "$W/run"; "$W/ttd" "$W/run"
fails=0
H=../common/TriggerDrops.h
mtf() {   # $1 name, $2 a filter on TriggerDrops.h (stdin to stdout) that takes one part out
  "$2" < $H > "$W/td.h"
  if cmp -s "$W/td.h" $H; then echo "FAIL  made-to-fail ($1): the copy did not change"; fails=1; return; fi
  rm -rf "$W/m"; mkdir -p "$W/m"
  if $CC -DTD_HEADER="\"$W/td.h\"" -o "$W/ttdm" test-triggerdrops.m > /dev/null 2>&1 && ! "$W/ttdm" "$W/m" > /dev/null 2>&1
  then echo "PASS  made-to-fail ($1): caught"; else echo "FAIL  made-to-fail ($1): not caught"; fails=1; fi
}
seconds() { sed 's/ \&\& a.nsec == b.nsec//'; }
noinode() { sed 's/ \&\& a.ino == b.ino//'; }
dotfiles() { sed 's/if (\[n hasPrefix:@"."\]) continue;/if (0) continue;/'; }
newestfirst() { sed 's/if (r == NSOrderedSame) r = \[a\[1\] compare:b\[1\]\];/if (r == NSOrderedSame) r = [b[1] compare:a[1]];/'; }
noadopt() { sed 's/if (firstPoll) { run\[n\] = ident; continue; }/if (0) { run[n] = ident; continue; }/'; }
nomax() { sed 's/if (out.count >= max) break;/if (0) break;/'; }
mtf "compared by the second (289b's lost triggers)" seconds
mtf "a new file with the same time and size taken for the old" noinode
mtf "a dot file still being written run" dotfiles
mtf "the drop folder newest first" newestfirst
mtf "leftovers run at the first poll" noadopt
mtf "no limit a poll" nomax
[ $fails = 0 ] && echo "test-triggerdrops: all wiring checks pass" || { echo "test-triggerdrops: wiring checks FAILED"; exit 1; }
