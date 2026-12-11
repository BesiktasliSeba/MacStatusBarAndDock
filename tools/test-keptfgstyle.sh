#!/bin/bash
# FEATURE: windows
# test-keptfgstyle.sh -- 1.8.9.9 (190-F8): a window open while the iPad was locked follows a Light / Dark switch made then. Our veto turns
# SpringBoard's background update at the unlock (made from the scene's own settings: the old appearance) into a foreground one; that kept update
# now carries SpringBoard's current appearance. Source checks (the behaviour is a device row): the three places that keep a window's scene in the
# foreground complete the update, nothing else does, the helper only completes the update passing through (never sends one), sets the
# appearance only when it differs, through type-checked selectors, and its step-0 probe (read only) exists in debug builds alone.
set -u
cd "$(dirname "$0")" || exit 1
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
H=../statusbar/MSBDWindowCoreCore.h
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-keptfg.XXXXXX"); trap 'rm -rf "$W"' EXIT
python3 -I m07view.py ../statusbar > "$W/m07view.x" || { echo "FAIL  tools/m07view.py: the window core module as one text"; exit 1; }
X="$W/m07view.x"   # (1.8.9.9 M07 split: the window core module's files read as one text, MSBDWindowCore.x's order)
awk '/^static void DMKeptForegroundStyle\(id copy, id scene, NSString \*app\) \{/{f=1} f; f&&/^}/{exit}' $X > "$W/helper.m"
awk '/^static long DMKeptFgStyleNow\(const char \*\*from\) \{/{f=1} f; f&&/^}/{exit}' $X > "$W/now.m"
check "hold: MSBD_KEPT_FG_STYLE 1 (one switch, MSBDWindowCoreCore.h), the helper returns first when it is 0" \
  "grep -q '^#define MSBD_KEPT_FG_STYLE 1\$' $H && sed -n 2p $W/helper.m | grep -q 'if (!MSBD_KEPT_FG_STYLE || !copy) return;'"
check "the three keep-in-foreground places complete their update right after foreground YES (the veto, the scene hook, the unlock's wake)" \
  "[ \$(grep -c 'DMKeptForegroundStyle(' $X) = 4 ] \
   && awk '/setForeground:\"\), YES\);/{y=NR} /DMKeptForegroundStyle\(copy, scene, windowed\);/{if (y==NR-1) a=1} /DMKeptForegroundStyle\(copy, self, windowed\);/{if (y==NR-1) b=1} /DMKeptForegroundStyle\(mutable, scene, nil\);/{if (y==NR-1) c=1} END{exit !(a&&b&&c)}' $X"
check "not for the full-screen app going full (SpringBoard's own layout) nor any background update" \
  "! awk '/^static id DMKeepGoingFullForeground\(/{f=1} f&&/DMKeptForegroundStyle/{print; exit} f&&/^}/{exit}' $X | grep -q . \
   && ! awk '/setForeground:\"\), NO\);/{getline; print}' $X | grep -q DMKeptForegroundStyle"
check "helper: only the update passing through is completed (never sent from here); set only when it differs; type-checked getter and setter" \
  "! grep -q 'updateSettings\|safeUpdateScene\|_logos_orig' $W/helper.m && grep -q 'if (have == want || (want != UIUserInterfaceStyleLight && want != UIUserInterfaceStyleDark)) return;' $W/helper.m \
   && grep -q 'DMKFTypeIs(copy, get, \"q@:\")' $W/helper.m && grep -q 'DMKFTypeIs(copy, set, \"v@:q\")' $W/helper.m && grep -q 'respondsToSelector:set' $W/helper.m"
check "the appearance: SpringBoard's main display scene manager's (type-checked, Light or Dark only), else the screen's" \
  "grep -q 'DMCall(objc_getClass(\"SBSceneManagerCoordinator\"), @\"mainDisplaySceneManager\")' $W/now.m && grep -q 'DMKFTypeIs(sm, st, \"q@:\")' $W/now.m \
   && grep -q 'return (long)DMSystemInterfaceStyle();' $W/now.m"
check "step 0 probe (read only, nothing set) in debug builds only" \
  "awk '/^#if DEBUG\$/{d=1} d&&/msb-keptstyle-probe/{p=1} d&&p&&/return;/{r=1} /^#endif/{if(d&&p&&r)ok=1; d=0} END{exit !ok}' $W/helper.m"
EM=$(printf '\342\200\224'); check "no em dash" "! grep -q \"\$EM\" $W/helper.m $W/now.m"
[ $fails = 0 ] && echo "ALL PASS" || echo "SOME FAILED"
exit $fails
