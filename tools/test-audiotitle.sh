#!/bin/bash
# FEATURE: system-menus
# Mac test of the menu bar's Audio title (common/AudioTitle.h, test-audiotitle.c; 1.7.8): the system's "audio is playing somewhere" flag decides,
# the sessions list only where the flag gives no answer -- then the wiring in statusbar/MSBDSystemMenus.m (M05; StatusBar.x before the Wave 1 move).
# 1.8.9.7: the question's pace follows the system's play-state notification while all is quiet (MSBDAudioNextRead / MSBDAudioStartMissed),
# with made-to-fail copies of the header and of MSBDSystemMenus.m: each must fail the checks.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
clang -O2 -Wall -Wno-unused-function -o "$W/tat" test-audiotitle.c
"$W/tat"
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
sites() {   # $1 = the MSBDSystemMenus.m to check; prints one line per failed check, returns the count
  local S="$1" n=0
  sc() { if ! eval "$2"; then echo "  site FAIL  $1"; n=$((n+1)); fi; }
  sc "the title follows the shared rule, fed the flag as the controller gave it (1 / 0, -1 for no boolean) and the count of listed apps" \
    "grep -q 'int flag = \[v isKindOfClass:\[NSNumber class\]\] ? (\[v boolValue\] ? 1 : 0) : -1;' $S && grep -q 'playing = MSBDAudioTitlePlaying(flag, listed);' $S && grep -q 'listed = (long)ids.count;' $S"
  sc "  ... a listed session no longer forces the title on by itself (a muted Spotify preview)" \
    "! grep -q 'if (ids.count) playing = YES;' $S"
  sc "  ... the sessions list still names the apps in the menu and feeds the one-audible-app rule" \
    "grep -q 'DMAudioSingleSourceUpdate(ids, NO);' $S && grep -q 'gAudioPlayingBundleIDs = ids;' $S"
  sc "  ... no controller at all: the title stays shown, as before" \
    "grep -q 'if (!controller) { DMAudioPlayingAnswer(nil, nil, nil); return; }' $S && grep -q 'BOOL playing = YES;' $S"
  # the question's pace
  local B; B=$(awk '/^static void DMWatchAudioPlaying\(void\) \{/{p=1} p{print} p&&/^}/{exit}' "$S")
  sc "the pace is the shared rule, fed the trusted notification, the last answer, the title and an open menu" \
    "printf '%s\n' \"\$B\" | grep -qF 'double every = MSBDAudioNextRead(gDMAudioEvents, gDMAudioLastFlag, gDMAudioLastListed, gAudioTabShown, gOverlay != nil);'"
  sc "  ... and it decides when the next question goes (a notification or the screen coming on still asks at once; one question at a time)" \
    "printf '%s\n' \"\$B\" | grep -qF 'if ((now - lastCheck < every - MSBD_IDLE_SLACK && !gDMAudioCheckNow) || asking) return;' && ! grep -qF 'now - lastCheck < 1.0' $S"
  sc "  ... the last answer is kept for the next pace, right where the title is decided" \
    "grep -A1 -F 'playing = MSBDAudioTitlePlaying(flag, listed);' $S | grep -qF 'gDMAudioLastFlag = flag; gDMAudioLastListed = listed;'"
  sc "  ... nothing playing is known before the first answer (the pace starts at once a second)" \
    "grep -qF 'static int gDMAudioLastFlag = -1;' $S && grep -qF 'static long gDMAudioLastListed = -1;' $S && grep -qF 'static BOOL gDMAudioEvents = NO;' $S"
  sc "  ... the notification's name is read from Celestial (never a guessed string), and only observed: the controller's subscription list is never set (no setAttribute:forKey: at all; the debug audiosessions only reads it)" \
    "grep -qF 'DMCCTFrameworkString(cel, \"AVSystemController_SomeSessionIsPlayingDidChangeNotification\");' $S && ! grep -q 'setAttribute:[^;]*forKey:' $S"
  sc "  ... the notification only asks for the next tick: it records its time, sets the ask-now flag and has a tick at rest come now (1.9.5.2), nothing is read in it" \
    "grep -qF 'void (^ask)(NSNotification *) = ^(NSNotification *n) { gDMAudioEventAt = CACurrentMediaTime(); gDMAudioCheckNow = YES; MSBDIdleWakeAll(); };' $S"
  sc "  ... trusted only when the play-state name was found; watched once the controller is there" \
    "grep -qF 'gDMAudioEvents = playing.length > 0;' $S && printf '%s\n' \"\$B\" | grep -qF 'if (controller) DMAudioWatchEvents();'"
  sc "  ... a start a quiet-pace read finds with no notification (up to 1 s late) = not trusted again until the respring" \
    "printf '%s\n' \"\$B\" | grep -qF 'BOOL quietPace = every > 1.0;' && printf '%s\n' \"\$B\" | grep -qF 'CFTimeInterval prevRead = lastCheck;' && [ \$(printf '%s\n' \"\$B\" | grep -cF 'MSBDAudioStartMissed(quietPace, f, l, gDMAudioEventAt >= prevRead)') = 2 ] && printf '%s\n' \"\$B\" | grep -qF 'gDMAudioEvents = NO;'"
  sc "  ... prevRead is taken before lastCheck moves on" \
    "printf '%s\n' \"\$B\" | awk '/CFTimeInterval prevRead = lastCheck;/{a=NR} /lastCheck = now;/{if(!b)b=NR} END{exit !(a && b && a<b)}'"
  return $n
}
out=$(sites ../statusbar/MSBDSystemMenus.m) && echo "PASS  site checks (MSBDSystemMenus.m)" || { echo "$out"; echo "FAIL  site checks"; fails=1; }
# made-to-fail copies: each must fail at least one site check
mut() {   # $1 = name, $2 = python replace (old), $3 = new
  python3 -I -c 'import sys; s=open(sys.argv[1]).read(); assert s.count(sys.argv[2])>=1, "mutant anchor missing: "+sys.argv[4]; open(sys.argv[3],"w").write(s.replace(sys.argv[2],sys.argv[5],1))' ../statusbar/MSBDSystemMenus.m "$2" "$W/m.x" "$1" "$3" || { echo "FAIL  mutant $1: anchor missing"; fails=1; return; }
  if sites "$W/m.x" >/dev/null; then echo "FAIL  mutant $1 passed the site checks"; fails=1; else echo "PASS  mutant $1 is caught"; fi
}
mut old1hz 'now - lastCheck < every - MSBD_IDLE_SLACK && !gDMAudioCheckNow' 'now - lastCheck < 1.0 && !gDMAudioCheckNow'
mut nomenu 'gAudioTabShown, gOverlay != nil);' 'gAudioTabShown, 0);'
mut noshown 'gDMAudioLastListed, gAudioTabShown, gOverlay' 'gDMAudioLastListed, 0, gOverlay'
mut nokeep 'gDMAudioLastFlag = flag; gDMAudioLastListed = listed;' ''
mut nodisprove 'gDMAudioEventAt >= prevRead))   //' '1))   //'
mut subscribe 'gDMAudioEvents = playing.length > 0;' 'gDMAudioEvents = playing.length > 0; [DMCall(objc_getClass("AVSystemController"), @"sharedAVSystemController") setAttribute:@[] forKey:@"AVSystemController_SubscribeToNotificationsAttribute" error:nil];'
mut guessname 'DMCCTFrameworkString(cel, "AVSystemController_SomeSessionIsPlayingDidChangeNotification");' '@"AVSystemController_SomeSessionIsPlayingDidChangeNotification";'
mut trustalways 'gDMAudioEvents = playing.length > 0;' 'gDMAudioEvents = YES;'
mut prevlate 'CFTimeInterval prevRead = lastCheck;   //' 'lastCheck = now; CFTimeInterval prevRead = lastCheck;   //'
# made-to-fail copies of the rule: each must fail test-audiotitle.c
hmut() {   # $1 = name, $2 old, $3 new
  mkdir -p "$W/h/common" "$W/h/tools"; cp test-audiotitle.c "$W/h/tools/"
  python3 -I -c 'import sys; s=open(sys.argv[1]).read(); assert s.count(sys.argv[2])==1; open(sys.argv[3],"w").write(s.replace(sys.argv[2],sys.argv[4]))' ../common/AudioTitle.h "$2" "$W/h/common/AudioTitle.h" "$3" || { echo "FAIL  rule mutant $1: anchor missing"; fails=1; return; }
  clang -O2 -Wall -Wno-unused-function -o "$W/h/t" "$W/h/tools/test-audiotitle.c" 2>/dev/null || { echo "FAIL  rule mutant $1 does not build"; fails=1; return; }
  if "$W/h/t" >/dev/null; then echo "FAIL  rule mutant $1 passed"; fails=1; else echo "PASS  rule mutant $1 is caught"; fi
}
hmut noevents 'if (!events || flag' 'if (flag'
hmut nomenu '|| shown || menuOpen) return 1.0;' '|| shown) return 1.0;'
hmut nosessions 'flag != 0 || sessions != 0 ||' 'flag != 0 ||'
hmut always15 'return kMSBDAudioSafetyRead;' 'return 1.0;'
hmut noeventsince 'return quietPace && !eventSince &&' 'return quietPace &&'
hmut anypace 'return quietPace && !eventSince' 'return !eventSince'
[ $fails = 0 ] && echo "test-audiotitle: site checks pass" || { echo "test-audiotitle: site checks FAILED"; exit 1; }
