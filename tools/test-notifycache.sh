#!/bin/bash
# test-notifycache.sh: common/NotifyCache.h (1.8.9.3: Darwin states read once per change, not at every use) against this Mac's own
# notifyd, -O2 and ASan + UBSan; the site checks of its users (MacPointer.x, TabMute.x, BrightnessKey.x: what they read, who posts); made-to-fail
# copies of the header (each must fail).
cd "$(dirname "$0")" || exit 1
H=../common/NotifyCache.h; M=../statusbar/macpointer/MacPointer.x; TM=../tabmute/TabMute.x; B=../brightnesskey/BrightnessKey.x; S=../statusbar/MSBDInputRouter.x   # (SpringBoard's pointer states: the input router module keeps them since Wave 2 M10)
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }

echo "== behaviour (-O2)"
xcrun clang -O2 -Wall -Wextra -Werror -o "$W/t" test-notifycache.c || { echo "FAIL  did not build"; exit 1; }
"$W/t" || fails=1
echo "== behaviour (ASan + UBSan)"
xcrun clang -O1 -g -fsanitize=address,undefined -fno-omit-frame-pointer -Wall -Wextra -Werror -o "$W/ta" test-notifycache.c || { echo "FAIL  ASan build"; exit 1; }
if ASAN_OPTIONS=detect_leaks=0 "$W/ta" > "$W/asan.txt" 2>&1; then echo "PASS  ASan + UBSan clean"; else cat "$W/asan.txt"; echo "FAIL  ASan + UBSan"; fails=1; fi

echo "== the users"
check "MacPointer: MPState answers from the three words (no notify_get_state of its own)" \
  "grep -qF 'for (int i = 0; i < 3; i++) if (token && gMPWords[i].token == token) return MSBDNotifyWordLive(&gMPWords[i]);' $M && ! grep -q 'static uint64_t MPState(int token) { uint64_t v = 0; if (token) notify_get_state' $M"
check "MacPointer: the words read again first thing at SpringBoard's \"changed\" note, and once it is watched" \
  "grep -qF '^(int t) { MPReadWords(); MPResizeRead(); MPUpdateAll(); MPApplyVisibility(); MPHostWatch(); MPPublishPresence(); }) == NOTIFY_STATUS_OK;' $M && grep -qF 'for (int i = 0; i < 3; i++) gMPWords[i].watched = watched;' $M && grep -qF '    MPReadWords();    // (1.8.9.3' $M"
check "SpringBoard: the three states set, then \"changed\" posted (what the words wait for)" \
  "grep -qF 'if (changed) notify_post(\"com.besiktasliseba.macpointer.changed\");' $S && [ \$(grep -c 'notify_set_state(t\(Config\|Orient\|Hide\), ' $S) = 3 ]"
check "TabMute: its switch read from the word; SpringBoard posts it after setting it" \
  "grep -qF 'return MSBDNotifyWordLive(&gTMSwitch) != 1;' $TM && grep -qF 'MSBDNotifyWordWatch(&gTMSwitch, kEnabledState, NULL, dispatch_get_main_queue(), ' $TM && grep -qF '    notify_post(kEnabledState);' $TM"
check "BrightnessKey: both switches read from their words; SpringBoard sets its own at once and posts both" \
  "grep -qF 'static BOOL ScreenKeysOff(void)   { return MSBDNotifyWordLive(&gBKScreen) != 1; }' $B && grep -qF 'static BOOL BacklightKeysOff(void) { return MSBDNotifyWordLive(&gBKBacklight) != 1; }' $B \
   && grep -qF 'gBKScreen.value = screenOn ? 1 : 0; gBKBacklight.value = backlightOn ? 1 : 0;' $B && grep -qF 'notify_post(kScreenOnState); notify_post(kBacklightOnState);' $B"

echo "== made-to-fail copies of the header (each must fail)"
mtf() {   # $1 what, $2 perl expression
  local d="$W/m$((++k))"; mkdir -p "$d"
  perl -0pe "$2" "$H" > "$d/NotifyCache.h"
  cmp -s "$H" "$d/NotifyCache.h" && { echo "FAIL  made-to-fail \"$1\": nothing changed"; fails=1; return; }
  if xcrun clang -O2 -DNOTIFYCACHE_H="\"$d/NotifyCache.h\"" -o "$d/t" test-notifycache.c 2> /dev/null && "$d/t" > /dev/null 2>&1; then echo "FAIL  not caught: $1"; fails=1
  else echo "PASS  caught: $1"; fi
}
k=0
mtf "a kept read asks notifyd" 's/return w && w->watched \? w->value : MSBDNotifyWordRead\(w\);/return MSBDNotifyWordRead(w);/'
mtf "the note's handler does not read again" 's/        if \(own && notify_get_state\(token, &v\) == NOTIFY_STATUS_OK\) w->value = v;\n        else v = MSBDNotifyWordRead\(w\);\n/        v = w->value;\n/'
mtf "no read once the watch began (a change before it lost)" 's/    MSBDNotifyWordRead\(w\);   \/\/ \(after the watch began[^\n]*\n//'
mtf "a word without its note watched keeps its first value" 's/return w && w->watched \? w->value/return w ? w->value/'
mtf "a word watched on its own name opens a second registration" 's/if \(!own && !MSBDNotifyWordOpen\(w, name\)\) return 0;/if (!MSBDNotifyWordOpen(w, name)) return 0;/'
[ $fails = 0 ] && echo "test-notifycache: ALL PASSED" || echo "test-notifycache: FAILED"
exit $fails
