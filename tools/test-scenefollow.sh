#!/bin/bash
# test-scenefollow.sh: an app opened on another display takes its scene along (593; statusbar/SceneFollow.h, MSBDWindowCore.x's SceneFollow group).
# 1. SceneFollow.h as built, against stand-ins of SpringBoard 16.6's managers and handles (test-scenefollow.m): without it the second round ends
#    SpringBoard as on the iPad, with it 20 rounds each way hold. 2. The site: before SpringBoard's own step, only where SpringBoard fits.
# 3. Altered copies, each must fail. MSBD_TEST_FOLLOW: another copy of the header.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
F=${MSBD_TEST_FOLLOW:-../statusbar/SceneFollow.h}; C=../statusbar/MSBDWindowCore.x; fails=0
[ -s "$F" ] || { echo "FAIL  $F is not there: an app moved to another display for the second time leaves its scene behind"; exit 1; }
build() {   # $1 header, $2 program
  mkdir -p "$W/statusbar" "$W/common"; cp ../common/HookTypes.h "$W/common/"; cp "$1" "$W/statusbar/$(basename "$2").h"
  clang -fobjc-arc -Wall -Wno-unused-function -U__OBJC_BOOL_IS_BOOL -D__OBJC_BOOL_IS_BOOL=1 -DFOLLOW_H="\"$W/statusbar/$(basename "$2").h\"" -framework Foundation -o "$2" test-scenefollow.m
}
build "$F" "$W/real" 2> "$W/cc" && [ ! -s "$W/cc" ] || { cat "$W/cc"; echo "FAIL  the header does not build without a warning"; exit 1; }
"$W/real" || fails=1
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
grp() { awk '/^%group SceneFollow$/{f=1} f{print} f && /^%end$/ && ++n==2 {exit}' "$C"; }
check "the hook asks before SpringBoard's own step, which runs in every case" \
  "grp | awk '/MSBDSceneFollowBefore\(self, transaction\)/{a=NR} /^    %orig;\$/{b=NR} /return/{r=1} END{exit !(a && b > a && !r)}'"
check "  ... behind its debug switch" "grp | grep -qF 'if (!DMTestFlag(\"/tmp/msb-noscenefollow\")) {'"
check "  ... the release build carries it (feature marker)" "grp | grep -qF 'DM_FEATURE_MARK(\"app-scene-follows-to-display\");'"
check "it goes in at SpringBoard's start, only where SpringBoard has both methods as written for" \
  "grep -qF 'MSBDWin_SceneFollowInit(void) { if (MSBDSceneFollowFits()) %init(SceneFollow); }' $C && grep -qF 'if (!DMCtorSkip(\"scenefollow\")) MSBDWin_SceneFollowInit();' ../statusbar/MSBDCoreInit.x"
check "no assertion is caught on the way (the cause is repaired, nothing is swallowed)" "! grep -qE '@try|@catch|NSAssertionHandler' $F && ! grp | grep -qE '@try|@catch'"
n=0
altered() {   # $1 name, $2 perl expression: a copy that must fail
  n=$((n + 1)); perl -0pe "$2" "$F" > "$W/a$n.h"
  if cmp -s "$F" "$W/a$n.h"; then echo "FAIL  altered copy '$1' is the same text"; fails=1; return; fi
  build "$W/a$n.h" "$W/a$n" 2> "$W/cc$n" || { cat "$W/cc$n"; echo "FAIL  altered copy '$1' does not build"; fails=1; return; }
  if "$W/a$n" > "$W/o$n" 2>&1; then echo "FAIL  altered copy '$1' is not caught"; fails=1; else echo "PASS  altered copy '$1' is caught ($(grep -c '^FAIL  [^0-9]' "$W/o$n") rows)"; fi
}
altered "nothing is moved" 's/\(\(void \(\*\)\(id, SEL, id, id\)\)objc_msgSend\)\(manager, [^;]*;/;/'
altered "any scene of the other display goes along" 's/if \(\[MSBDSceneFollowGet\(scene, "identifier"\) isEqual:identifier\]\) return scene;/{ (void)identifier; return scene; }/'
altered "a scene that is ending is moved too" 's/ \|\| \(running && MSBDSceneFollowEnded\(scene\)\)//; s/, BOOL running\) \{/, BOOL running) { (void)running;/'
altered "the step for the display the app leaves moves it as well" 's/ \|\| !layoutTransaction \|\| layoutTransaction != MSBDSceneFollowGet\(transaction, "layoutTransaction"\)\) return nil;/) return nil; (void)layoutTransaction;/'
altered "lists are read with one display too" 's/if \(managers\.count < 2\) return nil;//'
altered "the other apps of the transition are left to SpringBoard" 's/if \(moved\) for \(NSString \*identifier in others\) [^;]*;//'
altered "a display that was unplugged is not told" 's/ \|\| MSBDSceneFollowEnded\(target\)\) return nil;/) return nil;/'
altered "a scene the display has already is not looked for" 's/if \(MSBDSceneFollowIn\(target, identifier, &readable\) \|\| !readable\) return NO;/(void)MSBDSceneFollowIn(target, identifier, &readable);/'
altered "another display's empty handle counts too" 's/if \(!its \|\| !display \|\| \[its isEqual:display\]\) //'
altered "a move inside a move is looked at" 's/    moving = YES;\n//'
altered "types are not looked at" 's/return m && MSBDHookBareTypes\([^;]*;/(void)bare; (void)types; return m != NULL;/'
[ $fails -eq 0 ] && echo "PASS  test-scenefollow.sh" || { echo "FAIL  test-scenefollow.sh"; exit 1; }
