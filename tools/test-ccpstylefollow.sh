#!/bin/bash
# Mac test of our Control Center panel following a Light / Dark switch while it shows (1.8.9.8, statusbar/MSBDControlCenterToday.x
# DMCCPStyleFollow; no plain logic to run here, its wiring in text). The panel's own style was set only as Control Center presented
# (DMCCPWillPresent), so a switch while it showed -- on 15-17 the Dark Mode button is in Apple's Display module, inside our panel -- left the
# panel and Apple's modules in it in the old style until Control Center was closed and opened again. The watcher's tick, while Control Center
# is up, now brings the panel to the system's. Then made-to-fail copies of the sources: each must be caught.
cd "$(dirname "$0")" || exit 1
S0=../statusbar/MSBDControlCenterToday.x; T0=../statusbar/MSBDCoreInit.x; H0=../statusbar/MSBDControlCenterToday.h
FOLLOW='static void DMCCPStyleFollow(void) {'
PRESENT='static void DMCCPWillPresent(void) {'
SHOWN='static void DMCCPWillPresentHook(id self, SEL _cmd) {'
GONE='static void DMCCPDidDismissHook(id self, SEL _cmd) {'
[ -f "$S0" ] && [ -f "$T0" ] && [ -f "$H0" ] || { echo "test-ccpstylefollow: sources not found"; exit 1; }

sites() {   # $1 panel source, $2 tick source, $3 panel header; quiet with $4
    local S=$1 T=$2 H=$3 q=$4 fails=0
    fn() { awk -v s="$1" 'index($0, s) == 1 {f=1} f {print} f && /^}/ {exit}' "$S"; }
    check() { if eval "$2" 2>/dev/null; then [ -n "$q" ] || echo "PASS  $1"; else [ -n "$q" ] || echo "FAIL  $1"; fails=1; fi; }
    check "the watcher's tick runs the panel's follow while Control Center is up, after the engines' style watch" \
      "grep -qF '    if (ccActive) DMCCPStyleFollow();' '$T' \
       && [ \"\$(grep -cF 'DMCCPStyleFollow()' '$T')\" = 1 ] \
       && [ \"\$(grep -nF 'DMCCPStyleFollow();' '$T' | cut -d: -f1)\" -gt \"\$(grep -nF '    BOOL ccActive = DMControlCenterActive();' '$T' | cut -d: -f1)\" ] \
       && [ \"\$(grep -nF 'DMCCPStyleFollow();' '$T' | cut -d: -f1)\" -gt \"\$(grep -nF 'DMEngineStyleWatch());' '$T' | cut -d: -f1)\" ]"
    check "  ... reached through the panel's trampoline (declared and mapped in its header)" \
      "grep -qF 'MSBD_INTERNAL void MSBDCC_DMCCPStyleFollow(void) { DMCCPStyleFollow(); }' '$S' \
       && grep -qF 'MSBD_INTERNAL void MSBDCC_DMCCPStyleFollow(void);' '$H' && grep -qF '#define DMCCPStyleFollow MSBDCC_DMCCPStyleFollow' '$H'"
    check "the follow acts only while the Mac panel shows, and reads the same appearance the presentation sets" \
      "fn '$FOLLOW' | grep -qF 'if (!gCCPOn || !gCCPShown || !gCCPPanel) return;' \
       && fn '$FOLLOW' | grep -qF 'UIUserInterfaceStyle now = DMSystemInterfaceStyle();' \
       && fn '$PRESENT' | grep -qF 'gCCPPanel.overrideUserInterfaceStyle = DMSystemInterfaceStyle();'"
    check "  ... sets the panel's style when it differs, and nothing when it is the same" \
      "fn '$FOLLOW' | grep -qF 'if (gCCPPanel.overrideUserInterfaceStyle == now) return;' \
       && fn '$FOLLOW' | grep -qF '    gCCPPanel.overrideUserInterfaceStyle = now;' \
       && [ \"\$(fn '$FOLLOW' | grep -nF '== now) return;' | cut -d: -f1)\" -lt \"\$(fn '$FOLLOW' | grep -nF '    gCCPPanel.overrideUserInterfaceStyle = now;' | cut -d: -f1)\" ]"
    check "the shown flag it relies on is set at the presentation and cleared at the dismissal" \
      "fn '$SHOWN' | grep -qF '    gCCPShown = YES;' && fn '$GONE' | grep -qF '    gCCPShown = NO;'"
    return $fails
}

echo "-- 1. The sources as built"
sites "$S0" "$T0" "$H0" "" || { echo "test-ccpstylefollow: site checks FAILED"; exit 1; }

echo "-- 2. Made-to-fail copies (each must be caught)"
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-ccpstylefollow.XXXXXX"); trap 'rm -rf "$W"' EXIT
caught=0 total=0
mtf() {   # $1 name, $2 which file (S|T|H), $3 perl substitution
    total=$((total + 1))
    cp "$S0" "$W/S"; cp "$T0" "$W/T"; cp "$H0" "$W/H"
    perl -0pi -e "$3" "$W/$2"
    local o=$S0; [ "$2" = T ] && o=$T0; [ "$2" = H ] && o=$H0
    if cmp -s "$W/$2" "$o"; then echo "MTF-NOOP  $1 (the substitution changed nothing)"; return; fi
    if sites "$W/S" "$W/T" "$W/H" q; then echo "MISSED  $1"; else echo "caught  $1"; caught=$((caught + 1)); fi
}
mtf "the tick does not run the follow" T 's/^    if \(ccActive\) DMCCPStyleFollow\(\);[^\n]*\n//m'
mtf "the tick runs it with Control Center closed too" T 's/    if \(ccActive\) DMCCPStyleFollow\(\);/    DMCCPStyleFollow();/'
mtf "no trampoline" S 's/^MSBD_INTERNAL void MSBDCC_DMCCPStyleFollow\(void\) \{ DMCCPStyleFollow\(\); \}\n//m'
mtf "the header does not map it" H 's/^#define DMCCPStyleFollow MSBDCC_DMCCPStyleFollow\n//m'
mtf "the follow acts while Control Center is closed" S 's/if \(!gCCPOn \|\| !gCCPShown \|\| !gCCPPanel\) return;/if (!gCCPOn || !gCCPPanel) return;/'
mtf "the follow reads the panel's own (overridden) style" S 's/UIUserInterfaceStyle now = DMSystemInterfaceStyle\(\);/UIUserInterfaceStyle now = gCCPPanel.traitCollection.userInterfaceStyle;/'
mtf "the follow never sets the panel's style" S 's/\n    gCCPPanel\.overrideUserInterfaceStyle = now;//'
mtf "the presentation no longer sets it" S 's/    gCCPPanel\.overrideUserInterfaceStyle = DMSystemInterfaceStyle\(\);   \/\/ \(Settings[^\n]*\n//'
mtf "the dismissal leaves the shown flag set" S 's/(o_DMCCPDidDismiss\(self, _cmd\);\n)    gCCPShown = NO;\n/$1/'
echo "made-to-fail: $caught / $total caught"
[ "$caught" = "$total" ] || { echo "test-ccpstylefollow: a made-to-fail copy was not caught"; exit 1; }
echo "test-ccpstylefollow: PASS"
