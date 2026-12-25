#!/bin/bash
# FEATURE: sm-home-bar-full-screen
# Home Bar on, an app in full screen, a second window on the same stage: iPadOS gives the bar only to a full-screen window alone on its stage, so there was
# none at all (18.5). DMSMStageHomeBar and DMSMHomeBarSwitchOn are cut out of statusbar/MSBDStageManager.x (STHB_X: another copy, e.g. the code before the
# repair) and run with stand-ins (test-smstagehomebar.m); then the hook's site checks; then made-to-fail copies.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-stagehomebar.XXXXXX"); trap 'rm -rf "${W:?}"' EXIT
X=${STHB_X:-../statusbar/MSBDStageManager.x}
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
FN='/^static BOOL \(\*o_SMStageHomeBar\)|^static BOOL DMSMHomeBarSwitchOn\(void\) \{|^static BOOL DMSMStageHomeBar\(/ {f=1} f {print} f && /^}|= NULL;$/ {f=0}'
build() {   # $1 the .x file, $2 its folder
  mkdir -p "$2"
  awk "$FN" "$1" > "$2/real.inc"
  [ -s "$2/real.inc" ] || { echo "FAIL  $1: iPadOS's answer for a stage's home bar is not touched: a full-screen window beside another one has no bar"; return 99; }
  clang -fobjc-arc -Wall -Wno-unused-function -Werror=implicit-function-declaration -I"$2" -framework Foundation -o "$2/t" test-smstagehomebar.m 2> "$2/cc.txt" || { cat "$2/cc.txt"; echo "FAIL  the cut code did not build"; return 99; }
  "$2/t"
}
build "$X" "$W/real" || fails=1

H=$(awk '/^static void DMSMHookStageHomeBar\(void\) \{/ {f=1} f {print} f && /^}/ {exit}' "$X")
check "the hook: Stage Manager's own modifier, only where its question takes one object and answers yes or no, else a line in the log" \
  "echo \"\$H\" | grep -qF 'objc_getClass(\"SBFullScreenContinuousExposeSwitcherModifier\")' && echo \"\$H\" | grep -qF 'DMSMExpect(@encode(BOOL), @encode(id), NULL)]) { DMLog(' && echo \"\$H\" | grep -qF 'MSHookMessageEx(c, s, (IMP)DMSMStageHomeBar, (IMP *)&o_SMStageHomeBar);'"
check "it is set once, with the engine's other optional hooks" "[ \$(grep -c '^        DMSMHookStageHomeBar();' $X) = 1 ]"
check "the same switch as macsettings/HomeBar.x" "grep -q 'CFPreferencesCopyValue(CFSTR(\"showHomeBar\"), HB_DOMAIN' ../macsettings/HomeBar.x && grep -q 'define HB_DOMAIN CFSTR(\"com.besiktasliseba.machomebar\")' ../macsettings/HomeBar.x"
check "the Dock goes by the same question (DMSMAttrsFullScreen on this modifier's own stage)" "grep -q 'NSDictionary \*om = DMSMStageItemsMap(own); for (id it in om) if (DMSMAttrsFullScreen(om\[it\])) full = YES;' $X"

if [ -z "${STHB_X:-}" ] && [ $fails = 0 ]; then
  n=0
  mtf() {   # $1 name, $2 exact old text, $3 new text
    local d="$W/m$((++n))" out rc
    mkdir -p "$d"
    python3 -I -c 'import sys; s=open(sys.argv[1]).read(); assert s.count(sys.argv[3])==1; open(sys.argv[2],"w").write(s.replace(sys.argv[3],sys.argv[4]))' "$X" "$d/x.x" "$2" "$3" 2>/dev/null || { echo "FAIL  made-to-fail ($1): its line is not there once"; fails=1; return; }
    out=$(build "$d/x.x" "$d"); rc=$?
    if [ $rc = 1 ] && printf '%s\n' "$out" | grep -q '^FAIL'; then echo "PASS  made-to-fail ($1): caught"; else echo "FAIL  made-to-fail ($1): not caught (exit $rc)"; fails=1; fi
  }
  mtf "a bar over plain windows too" 'for (id it in items) if (DMSMAttrsFullScreen(items[it])) { DM_FEATURE_MARK("sm-home-bar-full-screen"); return YES; }' 'for (id it in items) if (it) return YES;'
  mtf "another stage's question answered" 'if (!own || ![appLayout isEqual:own]) return NO;' 'if (!own) return NO;'
  mtf "a bar on an external display" ' || !((BOOL (*)(id, SEL))objc_msgSend)(self, embedded)) return NO;' ') return NO;'
  mtf "a bar on an iPad with a Home button" ' || !((BOOL (*)(id, SEL))objc_msgSend)(bar, enabled)) return NO;' ') return NO;'
  mtf "with the switch off too" 'if (apple || !appLayout || !DMSMFree() || !DMSMHomeBarSwitchOn()) return apple;' 'if (apple || !appLayout || !DMSMFree()) return apple;'
  mtf "in another window engine too" 'if (apple || !appLayout || !DMSMFree() || !DMSMHomeBarSwitchOn()) return apple;' 'if (apple || !appLayout || !DMSMHomeBarSwitchOn()) return apple;'
  mtf "the switch read at every layout" 'if (on >= 0 && !changed) return on == 1;' ''
  mtf "the switch read once and never again" 'if (on >= 0 && !changed) return on == 1;' 'if (on >= 0) return on == 1;'
fi
[ $fails = 0 ] && echo "test-smstagehomebar: all checks pass" || { echo "test-smstagehomebar: checks FAILED"; exit 1; }
