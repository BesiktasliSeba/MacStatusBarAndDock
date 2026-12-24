#!/bin/bash
# FEATURE: webapps
# Mac test of SpringBoard's background unloading rule for web apps (1.9.0 WA4 / L3b, common/WebAppUnload.h, test-webappunload.m): the fork's
# published state decoded bit for bit, the minutes by memory, every case that is never unloaded or not now (again in 5 min), when an app is due,
# the memory warning's 30 s and least recently used order; 289c: media only while it plays (+ a 60 s grace), a minimized window not on screen on
# any engine. Then made-to-fail copies of the header, each of which the compiled checks must catch.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
CC="clang -O1 -fobjc-arc -Wall -Werror -Wno-unused-function -framework Foundation"
$CC -o "$W/twu" test-webappunload.m
"$W/twu"
fails=0
H=../common/WebAppUnload.h
mtf() {   # $1 name, $2 a filter on WebAppUnload.h (stdin to stdout) that takes one part of the rule out
  "$2" < $H > "$W/wu.h"
  if cmp -s "$W/wu.h" $H; then echo "FAIL  made-to-fail ($1): the copy did not change"; fails=1; return; fi
  if $CC -DWU_HEADER="\"$W/wu.h\"" -o "$W/twum" test-webappunload.m > /dev/null 2>&1 && ! "$W/twum" > /dev/null 2>&1
  then echo "PASS  made-to-fail ($1): caught"; else echo "FAIL  made-to-fail ($1): not caught"; fails=1; fi
}
onscreen() { sed 's/if (f->foreground \&\& !engineHolds) MSBD_WU/if (0) MSBD_WU/'; }
windowshown() { sed 's/if (f->windows == kMSBDWAWindowsShown) MSBD_WU/if (0) MSBD_WU/'; }
anypid() { sed 's/if (s.pid != f->runningPid) MSBD_WU/if (s.pid != f->runningPid \&\& 0) MSBD_WU/'; }
running() { sed 's/if (task == 1) {/if (task == 2) {/'; }
recordkeep() { sed 's/if ((s.flags \& kMSBDWAStateKeep) || f->recordKeep)/if ((s.flags \& kMSBDWAStateKeep) || (f->recordKeep \&\& 0))/'; }
mostrecent() { sed 's/return x < y ? NSOrderedAscending : NSOrderedDescending;/return x > y ? NSOrderedAscending : NSOrderedDescending;/'; }
pidbits() { sed 's/s.pid = (int32_t)((raw >> 8) \& 0xFFFFFF);/s.pid = (int32_t)((raw >> 8) \& 0xFFFF);/'; }
# 289c: the two findings of the first WA4 device rows, each made to come back
minimizedonscreen() { sed 's/if (f->foreground \&\& !engineHolds) MSBD_WU/if (f->foreground) MSBD_WU/'; }
pausedplays() { sed 's/if (nowPlaying == kMSBDWANowPlayingPlaying) return YES;/if (nowPlaying != kMSBDWANowPlayingNo) return YES;/'; }
nograce() { sed 's/if (now < graceEnd) {/if (0 \&\& now < graceEnd) {/'; }
enginetask() { sed 's/int task = engineHolds ? -1 : f->taskRunning;/int task = f->taskRunning;/'; }
mtf "an app on screen unloaded" onscreen
mtf "an app with a window on screen unloaded" windowshown
mtf "an earlier process's state taken for this one" anypid
mtf "an app running in the background unloaded" running
mtf "Keep Running in the record ignored" recordkeep
mtf "the most recently hidden first" mostrecent
mtf "the pid read with 16 bits" pidbits
mtf "a minimized window's app counted on screen (Aerial keeps it in the foreground)" minimizedonscreen
mtf "a PAUSED now playing app counted as playing (289b-A6)" pausedplays
mtf "no grace after the media stops" nograce
mtf "the engine's foreground running taken for a background task" enginetask
# 529: the iPad is locked
endedlocked() { sed 's/    if (f->locked \&\& !pressure \&\& /    if (0 \&\& f->locked \&\& /'; }
lockshort() { sed 's/    if (f->locked \&\& !pressure \&\& /    if (f->locked \&\& /'; }
locktimer() { sed 's/ \&\& !(f->memoryShort \&\& now >= due)) MSBD_WU(/ \&\& !f->memoryShort) MSBD_WU(/'; }
lockdue() { sed 's/ \&\& !(f->memoryShort \&\& now >= due)) MSBD_WU(/) MSBD_WU(/'; }
covershort() { sed 's/    if (f->cover \&\& !pressure \&\& !f->memoryShort/    if (f->cover \&\& !pressure/'; }
undercover() { sed 's/    if (f->cover \&\& !pressure/    if (0 \&\& f->cover/'; }
lockcounts() { sed 's/ + (f->lockedFor > 0 \&\& isfinite(f->lockedFor) ? f->lockedFor : 0));/);/'; }
otherhide() { sed 's/k.count == 2 \&\& k\[0\].doubleValue == hiddenSince ?/k.count == 2 ?/'; }
beforehide() { sed 's/until - MAX(hiddenSince, lockedAt))/until - lockedAt)/'; }
mtf "a web app ended while the iPad is locked" endedlocked
mtf "the lock keeps it although a memory warning came" lockshort
mtf "a timer again and again through the lock while memory is short" locktimer
mtf "the lock keeps one that is due although memory is short" lockdue
mtf "the Cover Sheet keeps one that is due although memory is short" covershort
mtf "ended under the Cover Sheet" undercover
mtf "the locked time counts" lockcounts
mtf "an earlier hide's lock counts for this one" otherhide
mtf "a lock from before the hide counts whole" beforehide
U=../statusbar/MSBDWebAppUnload.m
wired() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
wired "SpringBoard tells the rule: locked, the Cover Sheet, how long, and whether memory is short" \
  'grep -qF "lock == kMSBDWALockLocked, lock == kMSBDWALockCover," $U && grep -qF "MSBDWebAppLockedFor(gWULockedFor, bid, MSBDWebAppStateFrom(raw).hiddenSince, gWULockedAt, now), memoryShort };" $U && grep -qF "BOOL memoryShort = pressure || WUPressureLevel() > 1;" $U'
wired "a web app held by the lock is decided after the unlock" 'grep -qF "else if (v == MSBDWAUnloadAfterUnlock) gWUHeldByLock = YES;" $U'
wired "the lock's begin and end are noted when they happen, and at each decision" '[ $(grep -c "^ *WULockNote();$" $U) -eq 2 ] && [ $(grep -c "int lock = WULockNote();" $U) -eq 1 ] && [ $(grep -c "WULockLook(); });" $U) -eq 2 ]'
wired "the lock is listened to also without the helpers' half" 'awk "/^#if MSBD_WEBAPP_HELPER_ENDS/{i=1} /^#endif/{i=0} /WULockLook\(\); }\);/{if(i)bad=1} END{exit bad}" $U'
[ $fails = 0 ] && echo "test-webappunload: all wiring checks pass" || { echo "test-webappunload: wiring checks FAILED"; exit 1; }
