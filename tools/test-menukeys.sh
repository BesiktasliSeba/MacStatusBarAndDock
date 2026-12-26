#!/bin/bash
# Mac test of the menu bar's menus and the hardware keyboard (1.7.9, common/MenuKeys.h, test-menukeys.c): the rules (the lease, the keys a menu
# takes) and the wiring -- a menu of the bar leaves the keyboard focus with an app whose MacAppBridge reads the keys (so the app stays active and its
# selected row keeps its look while menus open and switch), everything else keeps SpringBoard's focus lock as before, and the bridge gives the open
# menu the keys before the app's own Esc handling.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
python3 -I m07view.py ../statusbar > "$W/m07view.x" || { echo "FAIL  tools/m07view.py: the window core module as one text"; exit 1; }
python3 -I m04view.py ../statusbar > "$W/m04view.x" || { echo "FAIL  tools/m04view.py: the menu bar module as one text"; exit 1; }
clang -O2 -Wall -Wno-unused-function -o "$W/tmk" test-menukeys.c
"$W/tmk"
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
mkdir -p "$W/m07"; { cat ../statusbar/StatusBar.x; awk '/\/\/ \(from StatusBar\.x: /' ../statusbar/MSBDWindowCore.h; awk '/^\/\/ \(forward declarations StatusBar\.x had for the code below\)$/{f=1} /^\/\/ ==== the trampolines/{exit} /^\/\/ ==== SECTION: /{s=1} !s&&f{print} /^\/\/ ==== END SECTION: /{s=0}' "$W/m07view.x"; } > "$W/m07/StatusBar.x"; mkdir -p "$W/sb0"; { awk '/^\/\/ ===== end Haptic Touch menus wait =====$/{print; exit} {print}' "$W/m07/StatusBar.x"; awk '/^MSBD_INTERNAL .* MSBDMenu_/{exit} /^\/\/ ==== SECTION: (AppMenus|MenuStrip|EditMenuRoom|BarReveal)\.h ====$/{s=1;next} /^\/\/ ==== END SECTION: (AppMenus|MenuStrip|EditMenuRoom|BarReveal)\.h ====$/{s=0;next} /^\/\/ ---- Intra-module forward declarations ----$/{b=1;next} b && !s{print}' "$W/m04view.x"; awk 'f{print} /^\/\/ ===== end Haptic Touch menus wait =====$/{f=1}' "$W/m07/StatusBar.x"; } > "$W/sb0/StatusBar.x"; S="$W/sb0/StatusBar.x"; B=../appbridge/AppBridge.x   # (Wave 2 M07: StatusBar.x + the code moved to MSBDWindowCore.x)
check "all three menu presenters (the Apple menu, DMPresentMenu, the menu of a Dock icon on an external display on iPadOS 15) open their overlay as a menu" "[ \$(grep -c 'DMMakeOverlayFor(host, 0.0, YES)' $S) = 3 ]"
check "every other overlay (dialogs, panels) is not a menu: DMMakeOverlay passes NO" "grep -q 'static UIControl \*DMMakeOverlay(UIView \*host, CGFloat dimAlpha) { return DMMakeOverlayFor(host, dimAlpha, NO); }' $S"
check "an overlay takes the focus lock unless it is a menu whose keys stay with the app" "awk '/^static UIControl \*DMMakeOverlayFor/,/^}/' $S | grep -q '!(menu && DMMenuKeysBegin())) DMOverlayFocus(YES, gMenuWindow)'"
check "  ... on an external display too, for the menu window that display has" "awk '/^static UIControl \*DMMakeOverlayFor/,/^}/' $S | grep -q 'else if (DMIsExtMenuHost(host) && !(menu && DMMenuKeysBegin())) DMOverlayFocus(YES, (UIWindow \*)host);'"
check "the keys stay with the app only with a hardware keyboard and a bridge that reads them" "awk '/^static BOOL DMMenuKeysBegin/,/^}/' $S | grep -q 'if (!DMHardwareKeyboardAttached()) return NO;' && awk '/^static BOOL DMMenuKeysBegin/,/^}/' $S | grep -q 'NSString \*app = DMMenuKeysReader();'"
check "  ... and not while VoiceOver, Switch Control or Full Keyboard Access runs (they move through the menu with the keys)" "awk '/^static BOOL DMMenuKeysBegin/,/^}/' $S | grep -q 'if (DMAXRunning()) return NO;'"
check "  ... the bridge of the app holding the keyboard: its published pid is that app's process" "awk '/^static NSString \*DMMenuKeysReader/,/^}/' $S | grep -q 'externalSceneWithFocus' && awk '/^static NSString \*DMMenuKeysReader/,/^}/' $S | grep -q 'return bridgePid == (uint64_t)pid ? bundle : nil;'"
check "the lease is given, renewed while the menu is open, and cleared when it goes" "awk '/^static BOOL DMMenuKeysBegin/,/^}/' $S | grep -q 'timerWithTimeInterval:kMSBDMenuKeysRenewMs' && awk '/^static void DMMenuKeysEnd/,/^}/' $S | grep -q 'DMMenuKeysPublish(0);'"
check "every way a menu goes ends its keys (removed at once for the next menu, closed)" "awk '/^static void DMRemoveOverlayNow/,/^}/' $S | grep -q 'DMMenuKeysEnd();' && awk '/^static void DMCloseOverlay\(void\)/,/^}/' $S | grep -q 'DMMenuKeysEnd();'"
check "SpringBoard closes the menu on the app's Esc only while that menu has the app's keys" "awk '/^static void DMInstallOverlayEsc/,/^}/' $S | grep -q 'notify_register_dispatch(MSBD_MENU_ESC' && awk '/^static void DMInstallOverlayEsc/,/^}/' $S | grep -q 'if (!gMenuKeysInApp || !gOverlay) return;'"
check "SpringBoard's own Esc (it holds the keys) still closes menus" "awk '/^static void DMOverlayPressesBegan/,/^}/' $S | grep -q 'DMOverlayEscape(nil); return;'"
check "the bridge asks the menu rule first, before the app's Esc handling (Spotlight, Esc Ends Typing)" "awk '/^static void hMABHandleKeyUIEvent/,/^}/' $B | grep -n 'MSBDMenuKeyAct\|MABSpotlightEsc\|MABEscEndsTypingNow' | head -1 | grep -q MSBDMenuKeyAct"
check "  ... posts the menu's Esc on a close, and keeps a taken key from the app" "awk '/^static void hMABHandleKeyUIEvent/,/^}/' $B | grep -q 'if (act == MSBDMenuKeyClose) notify_post(MSBD_MENU_ESC);' && awk '/^static void hMABHandleKeyUIEvent/,/^}/' $B | grep -q 'if (act != MSBDMenuKeyPass) return;'"
check "  ... not in SpringBoard (its own key handler)" "awk '/^static void hMABHandleKeyUIEvent/,/^}/' $B | grep -q '!MABInSpringBoard()'"
check "the bridge says it reads the keys only where its key hook is in, and never in SpringBoard" "grep -q 'if (oMABHandleKeyUIEvent) MABPublishMenuKeys();' $B && awk '/^static void MABPublishMenuKeys/,/^}/' $B | grep -q 'com.apple.springboard' && awk '/^static void MABPublishMenuKeys/,/^}/' $B | grep -q 'notify_set_state(token, (uint64_t)getpid());'"
check "SpringBoard and the bridge share the names and rules (common/MenuKeys.h)" "grep -q '#import \"../common/MenuKeys.h\"' $S && grep -q '#include \"../common/MenuKeys.h\"' $B"
[ $fails = 0 ] && echo "test-menukeys: all wiring checks pass" || { echo "test-menukeys: wiring checks FAILED"; exit 1; }
