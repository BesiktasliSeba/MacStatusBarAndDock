#!/bin/bash
# FEATURE: windows
# Mac test of iPadOS's own "Move to iPad" / "Move to Display" with the Stage Manager engine (statusbar/SMDisplayMove.h, 1.9.5.2): the desktop join
# wrote desktop windows that were not in sight into the request that moves a window between two displays, and SpringBoard ended with "How did you
# get here?" (iPadOS 16.6, 25 Dec). The shipped functions are cut out of the module and run on stand-ins of SpringBoard's classes, with SpringBoard's
# own rule asked about what they wrote (test-smdisplaymove.m); then the sites, then made-to-fail copies. SMV_SB: another statusbar folder (the
# code before the repair has none of the functions: every row fails); SMV_COPY: only the copies with these words in their name.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
SB=${SMV_SB:-../statusbar}
fails=0
fn() { awk -v h="$2" '!p && index($0, h) && /\{[ \t]*(\/\/.*)?$/ {p=1} p {print} p && /^}/ {exit}' "$1"; }
cut_out() {   # cut_out <statusbar dir> <out>: the shipped functions, in the order they need each other
  local M="$1/MSBDStageModel.x" D="$1/MSBDStageDesktops.x"
  { for h in 'static NSString *DMSMItemUid(id item) {' 'static NSString *DMSMEntityUid(id e) {'; do fn "$M" "$h"; done
    for h in 'static long long DMSMCtxLong(id ctx, NSString *name, long long dflt) {' 'id DMSMHomePrevState(id ctx) {' 'static BOOL DMSMStateWindowInRole(id state, long long role, NSString **out) {' \
             'static NSString *DMSMEntityIdent(id e) {' 'NSSet<NSString *> *DMSMMoveMay(id ctx, NSArray<NSArray *> *asked) {' 'static BOOL DMSMMoveInSight(NSMutableArray<NSArray *> *wins, NSSet<NSString *> *may) {'; do
      [ "$h" = 'NSSet<NSString *> *DMSMMoveMay(id ctx, NSArray<NSArray *> *asked) {' ] && echo 'static char kSMMoveMayKey;'
      fn "$D" "$h"; done
    fn "$M" 'BOOL DMSMWritePlan(id ctx, NSArray<NSArray *> *plan, id frontEntity) {'; } | sed -E 's/__attribute__\(\(noinline\)\) //' > "$2"
}
play() {   # play <statusbar dir> <log>: the test built with that folder's functions
  rm -rf "$W/p"; mkdir -p "$W/p/statusbar" "$W/p/tools"; cp test-smdisplaymove.m "$W/p/tools/"; cp "$1/SMDisplayMove.h" "$W/p/statusbar/" 2>/dev/null
  cut_out "$1" "$W/p/cut.h"
  clang -O0 -fobjc-arc -Wall -Werror -Wno-unused-function -Wno-unused-variable -DDEBUG=0 "-DCUT=\"$W/p/cut.h\"" -framework Foundation -o "$W/p/t" "$W/p/tools/test-smdisplaymove.m" > "$2" 2>&1 || return 2
  "$W/p/t" >> "$2" 2>&1
}
if play "$SB" "$W/log"; then tail -1 "$W/log"; else cat "$W/log" | head -60; echo "FAIL  the shipped functions"; fails=1; fi
sites() {   # sites <statusbar dir> [quiet]
  local D="$1" Q="$2" f=0
  c() { if eval "$2"; then [ -n "$Q" ] || echo "PASS  $1"; else [ -n "$Q" ] || echo "FAIL  $1"; f=1; fi; }
  J="$W/joinasked"; fn "$D/MSBDStageDesktops.x" 'void DMSMJoinStageAsked(id ctx, NSArray<NSArray *> *asked) {' > "$J"
  c "the asked join notes what may be named first of all: before any path that writes" \
    "awk '/DMSMMoveMay\(ctx, asked\)/{if(!m)m=NR} /DMMSWSMAskedBringHere\(|DMSMJoinWindowCardGo\(|DMSMJoinMinimizedGo\(|DMSMWritePlan\(/{if(!w)w=NR} END{exit !(m && w && m < w)}' '$J'"
  c "  ... and leaves the desktop's windows that are not in sight out before the join's own rules read them, SpringBoard's request as built when none is left" \
    "awk '/if \(moveMay && wins.count && !DMSMMoveInSight\(wins, moveMay\)\) \{/{k=NR} /^    NSMutableArray<NSDictionary \*> \*deskW = /{d=NR} /DMSMJoinWindowCard\(ctx, asked|DMSMJoinActivatesWindow\(ctx, asked/{if(!p)p=NR} END{exit !(k && d && p && k < d && d < p)}' '$J' && awk '/!DMSMMoveInSight\(wins, moveMay\)/{f=1} f && /return;/{print; exit}' '$J' | grep -q 'return;'"
  c "every plan is asked about at the one place that writes it, before the first role" \
    "fn $D/MSBDStageModel.x 'BOOL DMSMWritePlan(id ctx, NSArray<NSArray *> *plan, id frontEntity) {' | awk '/DMSMMoveMay\(ctx, nil\)/{m=NR} /DMSMMoveStray\(/{s=NR} /setE, en\[0\]/{w=NR} END{exit !(m && s && w && m <= s && s < w)}'"
  c "both files read the rule, and the module knows the function" \
    "grep -qF '#include \"SMDisplayMove.h\"' $D/MSBDStageModel.x && grep -qF '#include \"SMDisplayMove.h\"' $D/MSBDStageDesktops.x && grep -qF 'MSBD_STAGE_MODULE_SHARED NSSet<NSString *> *DMSMMoveMay(id ctx, NSArray<NSArray *> *asked);' $D/MSBDStageManagerInternal.h"
  return $f
}
sites "$SB" || fails=1
[ $fails = 0 ] && echo "the shipped functions and the sites pass"
mk() { rm -rf "$W/sb"; mkdir -p "$W/sb"; cp "$SB/SMDisplayMove.h" "$SB/MSBDStageManagerInternal.h" "$SB/MSBDStageDesktops.x" "$SB/MSBDStageModel.x" "$W/sb/"; }
mtf() {   # mtf <what> <file> <perl>: a copy with one part taken out has to be caught, by the played functions or by a site
  case "$1" in *"${SMV_COPY:-}"*) ;; *) return ;; esac
  mk 2>/dev/null || { echo "FAIL  made-to-fail ($1): no copy"; fails=1; return; }
  perl -0777 -pi -e "$3" "$W/sb/$2"
  if cmp -s "$W/sb/$2" "$SB/$2"; then echo "FAIL  made-to-fail ($1): the copy did not change"; fails=1; return; fi
  play "$W/sb" "$W/mlog"; local rc=$?
  if [ $rc = 2 ]; then echo "FAIL  made-to-fail ($1): the copy does not compile, nothing was tested"; fails=1; return; fi
  if [ $rc = 0 ] && sites "$W/sb" quiet; then echo "FAIL  made-to-fail ($1): not caught"; fails=1; else echo "PASS  made-to-fail ($1): caught"; fi
}
mtf "the desktop's windows out of sight stay in the join" MSBDStageDesktops.x 's/if \(moveMay && wins\.count && !DMSMMoveInSight/if (0 \&\& moveMay \&\& wins.count \&\& !DMSMMoveInSight/'
mtf "every window counts as in sight" MSBDStageDesktops.x 's/if \(u && \[may containsObject:u\]\) \[keep addObject:w\];/[keep addObject:w];/'
mtf "the plan writer asks nobody" MSBDStageModel.x 's/if \(stray\) \{/if (0 \&\& stray) {/'
mtf "what was in sight is not read" MSBDStageDesktops.x 's/if \(DMSMStateWindowInRole\(state, list\[i\], &u\) && u\) \[may addObject:u\];/(void)u;/'
mtf "the window that moves is not one that may be named" MSBDStageDesktops.x 's/if \(u\) \[may addObject:u\]; \}   \/\/ \(SpringBoard/(void)u; }   \/\/ (SpringBoard/'
mtf "any request counts as a move" SMDisplayMove.h 's/return crossing >= 0 \? crossing != 0 : source == DMSM_MOVE_SOURCE;/return YES;/'
mtf "only the source counts, where the request says it itself" SMDisplayMove.h 's/return crossing >= 0 \? crossing != 0 : source == DMSM_MOVE_SOURCE;/return source == DMSM_MOVE_SOURCE;/'
mtf "a window without an identifier passes" SMDisplayMove.h 's/if \(!u\.length \|\| !\[may containsObject:u\]\)/if (u.length \&\& ![may containsObject:u])/'
[ $fails = 0 ] && echo "test-smdisplaymove: all pass" || { echo "test-smdisplaymove: FAILED"; exit 1; }
