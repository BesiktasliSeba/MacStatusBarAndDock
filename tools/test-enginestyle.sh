#!/bin/bash
# Mac test of the engines' window chrome following a Light / Dark switch at once (1.8.9.8, statusbar/MSBDLegacyEngines.x DMEngineStyleWatch; no
# plain logic to run here, its wiring in text). Zetsu's title and bottom bars took their light or dark only when the window was built
# (DMRestyleZetsuWindow from -didAddSubview:), so a switch in Control Center or Settings reached an open Zetsu window only after a respring
# (iPadOS 18.5), and a MilkyWay4 or Aerial 3 window only at its next layout. The watcher's tick now looks at the appearance and, when it
# changed, runs each engine's own pass again on its windows. Then made-to-fail copies of the sources: each must be caught.
cd "$(dirname "$0")" || exit 1
S0=../statusbar/MSBDLegacyEngines.x; T0=../statusbar/MSBDCoreInit.x; H0=../statusbar/MSBDLegacyEngines.h; C0=../statusbar/MSBDCoreInitCore.h
WATCH='static void DMEngineStyleWatch(void) {'
RESTYLE='static void DMRestyleZetsuWindow(UIWindow *w) {'

sites() {   # $1 engines source, $2 tick source, $3 engines header, $4 core-init header; quiet with $5
    local S=$1 T=$2 H=$3 C=$4 q=$5 fails=0
    fn() { awk -v s="$1" 'index($0, s) == 1 {f=1} f {print} f && /^}/ {exit}' "$S"; }
    check() { if eval "$2" 2>/dev/null; then [ -n "$q" ] || echo "PASS  $1"; else [ -n "$q" ] || echo "FAIL  $1"; fails=1; fi; }
    check "the watcher's tick runs the style watch every turn, beside the engines' other watches" \
      "grep -qF '    DM_PERF(\"t-stylewatch\", DMEngineStyleWatch());' '$T' \
       && [ \"\$(grep -nF 'DMEngineStyleWatch());' '$T' | cut -d: -f1)\" -gt \"\$(grep -nF '    DMEnginePrefsWatch();' '$T' | cut -d: -f1)\" ] \
       && [ \"\$(grep -cF 'DMEngineStyleWatch()' '$T')\" = 1 ]"
    check "  ... reached through the module's trampoline (declared and mapped in both headers)" \
      "grep -qF 'MSBD_INTERNAL void MSBDLeg_DMEngineStyleWatch(void) { DMEngineStyleWatch(); }' '$S' \
       && grep -qF 'MSBD_INTERNAL void MSBDLeg_DMEngineStyleWatch(void);' '$H' && grep -qF '#define DMEngineStyleWatch MSBDLeg_DMEngineStyleWatch' '$H' \
       && grep -qF 'MSBD_INTERNAL void MSBDLeg_DMEngineStyleWatch(void);' '$C' && grep -qF '#define DMEngineStyleWatch MSBDLeg_DMEngineStyleWatch' '$C'"
    check "the watch reads the same appearance the engines' passes read, and does nothing while it is unchanged or at its first look" \
      "fn '$WATCH' | grep -qF 'UIUserInterfaceStyle now = DMSystemInterfaceStyle();' \
       && fn '$WATCH' | grep -qF 'if (now == gDMEngineStyleSeen) return;' \
       && fn '$WATCH' | grep -qF 'if (first) return;' \
       && [ \"\$(fn '$WATCH' | grep -nF 'gDMEngineStyleSeen = now;' | cut -d: -f1)\" -lt \"\$(fn '$WATCH' | grep -nF 'if (first) return;' | cut -d: -f1)\" ]"
    check "a change restyles every Zetsu window (hidden and minimized ones too) with Zetsu's own restyle" \
      "fn '$WATCH' | grep -qF 'if (DMZetsuInstalled()) for (UIWindow *w in DMZetsuAllWindows()) { DMRestyleZetsuWindow(w); zetsu++; }'"
    check "  ... and lays every engine's window out again (MilkyWay4's and Aerial 3's chrome passes run at their layout)" \
      "fn '$WATCH' | grep -qF 'for (UIView *v in DMAerialStagesAll()) { [v setNeedsLayout]; stages++; }'"
    check "  ... after the first look only: nothing is restyled before the appearance changed" \
      "[ \"\$(fn '$WATCH' | grep -nF 'if (first) return;' | cut -d: -f1)\" -lt \"\$(fn '$WATCH' | grep -nF 'DMRestyleZetsuWindow(w)' | cut -d: -f1)\" ]"
    check "Zetsu's restyle sets the bars' colour and the edge from the appearance every time it runs (so running it again follows a switch)" \
      "fn '$RESTYLE' | grep -qF 'BOOL darkStyle = DMSystemInterfaceStyle() == UIUserInterfaceStyleDark;' \
       && fn '$RESTYLE' | grep -qF 'if ([menu isKindOfClass:[UIView class]]) menu.backgroundColor = barColor;' \
       && fn '$RESTYLE' | grep -qF 'toolbar.backgroundColor = barColor;' \
       && fn '$RESTYLE' | grep -qF 'w.layer.borderColor = (darkStyle ?'"
    return $fails
}

echo "-- 1. The sources as built"
sites "$S0" "$T0" "$H0" "$C0" "" || { echo "test-enginestyle: site checks FAILED"; exit 1; }

echo "-- 2. Made-to-fail copies (each must be caught)"
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-enginestyle.XXXXXX"); trap 'rm -rf "$W"' EXIT
caught=0 total=0
mtf() {   # $1 name, $2 which file (S|T|H|C), $3 perl substitution
    total=$((total + 1))
    cp "$S0" "$W/S"; cp "$T0" "$W/T"; cp "$H0" "$W/H"; cp "$C0" "$W/C"
    perl -0pi -e "$3" "$W/$2"
    local o=$S0; [ "$2" = T ] && o=$T0; [ "$2" = H ] && o=$H0; [ "$2" = C ] && o=$C0
    if cmp -s "$W/$2" "$o"; then echo "MTF-NOOP  $1 (the substitution changed nothing)"; return; fi
    if sites "$W/S" "$W/T" "$W/H" "$W/C" q; then echo "MISSED  $1"; else echo "caught  $1"; caught=$((caught + 1)); fi
}
mtf "the tick does not run the watch" T 's/^    DM_PERF\("t-stylewatch", DMEngineStyleWatch\(\)\);[^\n]*\n//m'
mtf "the watch runs before the engines' settings watch" T 's/(    DMEnginePrefsWatch\(\);[^\n]*\n)(    DM_PERF\("t-stylewatch"[^\n]*\n)/$2$1/'
mtf "no trampoline" S 's/^MSBD_INTERNAL void MSBDLeg_DMEngineStyleWatch\(void\) \{ DMEngineStyleWatch\(\); \}\n//m'
mtf "the core-init header does not map it" C 's/^#define DMEngineStyleWatch MSBDLeg_DMEngineStyleWatch\n//m'
mtf "the watch never remembers what it saw (restyles every tick)" S 's/    gDMEngineStyleSeen = now;\n//'
mtf "the first look restyles too" S 's/    if \(first\) return;   \/\/ \(the first look[^\n]*\n//'
mtf "Zetsu windows are not restyled" S 's/DMRestyleZetsuWindow\(w\); zetsu\+\+;/zetsu++;/'
mtf "only the shown Zetsu windows (a minimized one keeps the old colour)" S 's/for \(UIWindow \*w in DMZetsuAllWindows\(\)\) \{ DMRestyleZetsuWindow/for (UIWindow *w in DMZetsuWindows()) { DMRestyleZetsuWindow/'
mtf "the other engines' windows are not laid out again" S 's/\{ \[v setNeedsLayout\]; stages\+\+; \}/{ stages++; }/'
mtf "Zetsu's restyle keeps a colour it chose once" S 's/BOOL darkStyle = DMSystemInterfaceStyle\(\) == UIUserInterfaceStyleDark;\n    UIColor \*barColor/static BOOL darkStyle = NO; (void)0;\n    UIColor *barColor/'
echo "made-to-fail: $caught / $total caught"
[ "$caught" = "$total" ] || { echo "test-enginestyle: a made-to-fail copy was not caught"; exit 1; }
echo "test-enginestyle: PASS"
