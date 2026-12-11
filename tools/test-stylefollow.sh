#!/bin/bash
# FEATURE: menu-bar
# test-stylefollow.sh -- 1.8.9.9 (190-F3): our menus, dialogs and panels left open follow a Light / Dark switch. Every overlay took the
# appearance once, at open (DMMakeOverlayFor, the TV's Display Settings panel); the watcher's tick now gives the open one the current appearance
# (DMOverlayStyleFollow, next to the engines' DMEngineStyleWatch and the Control Center panel's DMCCPStyleFollow), and every layer colour the
# About panels resolve for one appearance is taken again in a traitCollectionDidChange:. Source checks only (the behaviour is a device row).
set -u
cd "$(dirname "$0")" || exit 1
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
I=../statusbar/MSBDCoreInit.x; IC=../statusbar/MSBDCoreInitCore.h; MW=../statusbar/MSBDMenuWindow.x; D=../statusbar/MSBDDisplayRegistry.m
DH=../statusbar/MSBDDisplayRegistry.h; S=../statusbar/MSBDSystemMenus.m; C=../statusbar/MSBDCoreInternal.h
check "hold: MSBD_OVERLAY_STYLE_FOLLOW 1 (one switch, MSBDCoreInternal.h)" "grep -q '^#define MSBD_OVERLAY_STYLE_FOLLOW 1 ' $C"
check "tick: the follower runs on the watcher's tick right after the engines' and the Control Center panel's" \
  "awk '/DMEngineStyleWatch\(\)\);/{a=NR} /if \(ccActive\) DMCCPStyleFollow\(\);/{b=NR} /^    DMOverlayStyleFollow\(\);/{c=NR} END{exit !(a && b==a+1 && c==b+1)}' $I"
check "bridge: core init reaches the menu module's follower (declared and mapped once), the menu module exports it" \
  "[ \$(grep -c '^#define DMOverlayStyleFollow MSBDMenu_DMOverlayStyleFollow\$' $IC) = 1 ] && [ \$(grep -c '^MSBD_INTERNAL void MSBDMenu_DMOverlayStyleFollow(void);\$' $IC) = 1 ] \
   && grep -q '^MSBD_INTERNAL void MSBDMenu_DMOverlayStyleFollow(void) { DMOverlayStyleFollow(); }\$' $MW"
awk '/^static void DMOverlayStyleFollow\(void\) \{/{f=1} f; f&&/^}/{exit}' $MW > /tmp/sf-ovl.$$
check "follower: the hold first; the open overlay gets the current appearance only when it differs; nothing open: no work but the TV panel's own check" \
  "sed -n 2p /tmp/sf-ovl.$$ | grep -q 'if (!MSBD_OVERLAY_STYLE_FOLLOW) return;' && grep -q 'UIView \*o = gOverlay;' /tmp/sf-ovl.$$ \
   && grep -q 'if (o.overrideUserInterfaceStyle != now) {' /tmp/sf-ovl.$$ && grep -q 'o.overrideUserInterfaceStyle = now;' /tmp/sf-ovl.$$ \
   && grep -q 'UIUserInterfaceStyle now = DMSystemInterfaceStyle();' /tmp/sf-ovl.$$ && grep -q '^    DMDispPanelStyleFollow();' /tmp/sf-ovl.$$"
rm -f /tmp/sf-ovl.$$
check "overlay: it still names the appearance at open (SpringBoard's windows can be held dark)" "grep -q 'o.overrideUserInterfaceStyle = DMSystemInterfaceStyle();' $MW"
awk '/^static void DMDispPanelStyleFollow\(void\) \{/{f=1} f; f&&/^}/{exit}' $D > /tmp/sf-dp.$$
check "TV's Display Settings panel: follows while open (its window), returns at once when none is open; exported and mapped" \
  "grep -q 'if (!gDMDispPanel || !w || w.hidden) return;' /tmp/sf-dp.$$ && grep -q 'if (w.overrideUserInterfaceStyle == now) return;' /tmp/sf-dp.$$ \
   && grep -q 'w.overrideUserInterfaceStyle = now;' /tmp/sf-dp.$$ && grep -q '^MSBD_INTERNAL void MSBDDisp_DMDispPanelStyleFollow(void) { DMDispPanelStyleFollow(); }\$' $D \
   && grep -q '^MSBD_INTERNAL void MSBDDisp_DMDispPanelStyleFollow(void);\$' $DH && grep -q '^#define DMDispPanelStyleFollow MSBDDisp_DMDispPanelStyleFollow\$' $DH"
rm -f /tmp/sf-dp.$$
check "About panels: every layer colour resolved for one appearance (edge, unlit lights, button edge, dividers) is taken again in a traitCollectionDidChange:" \
  "python3 -I - '$S' <<'PY'
import re,sys
s=open(sys.argv[1]).read()
# fields whose colour is resolved into a layer (CGColor) anywhere in the About code
used=set(re.findall(r'\[DMAbout(C?Col)\((\w+)\) resolvedColorWithTraitCollection:[^\]]*\]\)?\.CGColor', s)) | set(re.findall(r'DMAbout(C?Col)\((\w+)\)\.CGColor', s))
# bodies of every traitCollectionDidChange: in the file
bodies=''.join(m.group(0) for m in re.finditer(r'- \(void\)traitCollectionDidChange:\(UITraitCollection \*\)\w+ \{.*?\n\}', s, re.S))
missing=[f'{k}({f})' for k,f in sorted(used) if f'DMAbout{k}({f}) resolvedColorWithTraitCollection:self.traitCollection' not in bodies]
print('  resolved into layers:', ', '.join(f'{k}({f})' for k,f in sorted(used)), '| not re-resolved:', missing or 'none')
ok = len(used) >= 4 and not missing and 'DMAboutModernCard *card = [[DMAboutModernCard alloc]' in s and s.count('card.unlitDots = unlit;') == 2 and 'card.ramCircleView = ramCircle;' in s and 'card.storageTrackView = stTrack;' in s
sys.exit(0 if ok else 1)
PY"
[ $fails = 0 ] && echo "ALL PASS" || echo "SOME FAILED"
exit $fails
