#!/bin/bash
# test-tvturnpointer.sh: the pointer on a turned external display, iPadOS 16 to 18 (common/TVTurnPointer.h). The rule must pass every row; copies of it with
# one thing broken must fail.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "${W:?}"' EXIT; bad=0; H=../common/TVTurnPointer.h
build() { clang -O1 -Wall -Wextra -Werror -I"$1" -I../common -o "$1/t" test-tvturnpointer.c; }
mkdir "$W/new"; cp "$H" "$W/new/"; build "$W/new" || exit 1
"$W/new/t" || bad=1
echo "-- made-to-fail copies"
N=0
one() { local d="$W/m$3"; mkdir -p "$d"; sed -E "$2" "$H" > "$d/TVTurnPointer.h"; cmp -s "$H" "$d/TVTurnPointer.h" && { echo "FAIL  '$1' changed nothing"; return; }
  build "$d" 2> "$d/cc" || { echo "FAIL  '$1' did not build"; head -3 "$d/cc"; return; }
  "$d/t" > "$d/o"; local n=$?; [ $n -gt 0 ] && echo "ok    $1: $n row(s) fail" || echo "FAIL  '$1' passes"; }
mtf() { N=$((N + 1)); one "$1" "$2" $N > "$W/r$N" & [ $((N % 4)) = 0 ] && wait; }   # (four at a time)
mtf "iPadOS's own place believed (today)"      's/if \(on == MSBDCrossTV \&\& !p->way\) \{/if (0) {/'
mtf "every event without a motion believed"    's/if \(MSBDTurnKnows\(s, x, y\)\) return/if (0 \&\& MSBDTurnKnows(s, x, y)) return/'
mtf "a glide fought"                           's/if \(MSBDTurnKnows\(s, x, y\)\) return did \| MSBDTurnPlace;/return did | MSBDTurnPlace | MSBDTurnPut;/'
mtf "the motion during a crossing lost, not said again" 's/^            if \(moved\) \{.*$//'
mtf "a crossing waited for without end"        's/t - s->since > MSBD_TURN_GO_SECONDS/0/'
mtf "the edge not counted"                     's/if \(!ex \&\& !ey \&\& !corner\) return real;/if (!ex || !ey || !corner) return real;/'
mtf "the offset without its sign"              's/ - MSBD_TURN_OFFSET;/;/'
mtf "the iPad's two sides the other way round" 's/p->padTurn == 1\) \{ q\.x = y; q\.y = h - x; \}/p->padTurn == 1) { q.x = w - y; q.y = x; }/'
mtf "the hand turned on the iPad too"          's/ \&\& s->at\.on == MSBDCrossTV \? s->plan\.turn/ ? s->plan.turn/'
mtf "its own events known once only"           's/\{ o->back = o->n; return 1; \}/{ o->own[i] = 0; o->back = o->n; return 1; }/'
mtf "what comes back with another time turned again and again" 's/return o->round >= MSBD_TURN_ROUND;/return 0;/'
mtf "a slow hand taken for its own events"     's/\? o->round \+ 1 : 0;/? o->round + 1 : o->round;/'
mtf "an event going round without end"         's/o->n - o->back > MSBD_TURN_OUT/0 \&\& o->n/'
mtf "the display's edge taken for iPadOS's (before 522)" 's/\(up \? s->hi : s->lo\)\[axis\] = got;/(void)0;/'
mtf "a wrong edge kept"                        's/^static inline void MSBDTurnPast\(MSBDTurn \*s, double x, double y\) \{/&\n    if (s) return;/'
mtf "the way over only from the display's own edge" 's/^    if \(tv\) \{$/    if (tv \&\& !s) {/'
mtf "the pointer forgotten when the program ends" 's/s->plan\.way = way; s->count = 0; if/s->plan.way = way; s->count = 0; s->at.x = 0; if/'
mtf "a turn of the iPad forgets the pointer on the display (up to 1.9.5.2)" 's/^    if \(stays\) return;.*$/    (void)stays;/'
mtf "far away before our part has the pointer" 's/if \(\+\+h->lost >= 30\) h->here = 0;/h->here = 1; (void)h->lost;/'
mtf "three lost crossings not counted"         's/h->here = h->fails < 3;/h->here = 1;/'
mtf "the program started without end"          's/j->n < MSBD_TURN_JOB_TRIES \? \+\+j->n : 0/++j->n/'
mtf "no motion waits for a picture (before)"   's/^#define MSBD_TURN_BEFORE 400000u/#define MSBD_TURN_BEFORE 0u/'
mtf "let go before the picture has started"    's/return left < MSBD_TURN_BEFORE \? left \+ MSBD_TURN_AFTER/return left < MSBD_TURN_BEFORE ? left * 3 \/ 4/'
mtf "every motion waits"                       's/return left < MSBD_TURN_BEFORE \? /return left ? /'
mtf "old news believed"                        's/ \|\| since > 6 \* every\) return 0;/) return 0;/'
mtf "a click taken for a picture"              's/if \(n >= 1 \&\& fabs\(d - n \* b->every\) < 0\.03 \* b->every\)/if (n >= 1)/'
wait; for i in $(seq 1 $N); do cat "$W/r$i"; grep -q "^FAIL" "$W/r$i" && bad=1; done
[ $bad = 0 ] && echo "PASS  test-tvturnpointer" || echo "FAIL  test-tvturnpointer"; exit $bad
