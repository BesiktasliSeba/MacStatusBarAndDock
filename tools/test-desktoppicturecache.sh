#!/bin/bash
# FEATURE: desktop-notes
# Mac test of the Desktop Picture right after a respring (1.8.9.7, KT 8 Dec): the decoded copy (test-desktoppicturecache.m on
# common/DesktopPictureCache.h), then the wiring as built in statusbar/MSBDDesktopNotes.m: put in from the start, before Core Animation's commit,
# from the copy; nothing of SpringBoard's asked before its wallpaper window is up; SpringBoard's own lock state on 15/16's shared view; the first
# show never faded; the copy written after a decode only, gone with the choice and with the package. 1.8.9.8: the look is started when
# MacStatusBar is loaded (only the setting's value read there) and also runs as the main run loop is entered: on 15.6.1 UIKit commits SpringBoard's
# first frame there, before the main queue is served.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
clang -O2 -fobjc-arc -Wall -Wextra -Wno-unused-parameter -Werror -framework Foundation -framework CoreGraphics -o "$W/twpc" test-desktoppicturecache.m
"$W/twpc" "$W"
awk '/^\/\/ ==== DesktopWallpaper \(/,/^\/\/ ==== end DesktopWallpaper ====/' ../statusbar/MSBDDesktopNotes.m > "$W/sec-wp.h"
D="$W/sec-wp.h"
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
fn() { awk -v s="$1" 'index($0, s) == 1 {f=1} f {print} f && /^}/ {exit}' "$D"; }
check "the copy: included in the Desktop Picture's section, its files in our Caches folder" \
  "grep -q '^#include \"../common/DesktopPictureCache.h\"' $D && grep -q 'DMWP_CACHE_DIR    @\"/var/jb/var/mobile/Library/Caches/com.besiktasliseba.macstatusbar\"' ../common/DesktopPictureCache.h"
check "taken before any decode, for the iPad's own screen only (the TV decodes as before)" \
  "fn 'static void DMWPDecodeIfNeeded(DMWPPlane *p) {' | grep -q 'p == gWPPlane && scr == \[UIScreen mainScreen\] ? DMWPCacheKey(DMWPFileSig(path), pts, scale) : nil' && fn 'static void DMWPDecodeIfNeeded(DMWPPlane *p) {' | grep -B30 'dispatch_get_global_queue(QOS_CLASS_UTILITY' | grep -q 'DMWPCacheTake(p, path, cacheKey, pts, scale)'"
check "  ... shown as decoded (its scale, the menu bar's top strip), the switcher told" \
  "fn 'static BOOL DMWPCacheTake(' | grep -q 'imageWithCGImage:img scale:scale' && fn 'static BOOL DMWPCacheTake(' | grep -q 'p.top = top; p.topRead = topRead;' && fn 'static BOOL DMWPCacheTake(' | grep -q 'DMMSWOurWallChanged();'"
check "written only after a decode was shown, off the main thread, on one queue with the removal (in order)" \
  "fn 'static void DMWPDecodeIfNeeded(DMWPPlane *p) {' | grep -q 'if (cacheKey && q == gWPPlane) {' && fn 'static void DMWPDecodeIfNeeded(DMWPPlane *p) {' | grep -q 'dispatch_async(DMWPCacheQueue(), ^{' && fn 'static void DMWPCacheForget(void) {' | grep -q 'dispatch_async(DMWPCacheQueue(), ^{ DMWPCacheRemoveAll(DMWP_CACHE_DIR); });' && fn 'static dispatch_queue_t DMWPCacheQueue(void) {' | grep -q 'DISPATCH_QUEUE_SERIAL, QOS_CLASS_BACKGROUND'"
check "  ... gone when the choice changes or is None (not at a start with the same choice)" \
  "fn 'static void DMWPApplyPref(void) {' | grep -q 'if (!light || !first) DMWPCacheForget();'"
check "  ... and with the package (postrm)" \
  "grep -q 'com.besiktasliseba.macstatusbar/DesktopPicture-P.bitmap /var/jb/var/mobile/Library/Caches/com.besiktasliseba.macstatusbar/DesktopPicture-L.bitmap' ../layout/DEBIAN/postrm && grep -q 'macstatusbar/DesktopPicture-\*.tmp' ../layout/DEBIAN/postrm"
check "from the start: the constructor starts the picture's look when MacStatusBar is loaded, before it queues the desktop's start-up look (1.8.9.8)" \
  "grep -B3 'dispatch_async(dispatch_get_main_queue(), ^{ DMDesktopStartEarly(); });' ../statusbar/MSBDCoreInit.x | grep -q '^    MSBDWallpaperStartAtLoad();' && grep -q '^MSBD_INTERNAL void MSBDWallpaperStartAtLoad(void) { DMWPStartAtLoad(); }' ../statusbar/MSBDDesktopNotes.m"
check "  ... at load only the setting's value is read and the observer added: no look, no window, no full read of the choice (dyld's loading)" \
  "fn 'static void DMWPStartAtLoad(void) {' | grep -q 'if (DMWPChosenAtLoad()) DMWPEarlyWatch();' && ! fn 'static void DMWPStartAtLoad(void) {' | grep -q 'DMWPEarlyPass\\|DMWPTick\\|DMWPApplyPref\\|DMAllWindows\\|UIScreen' && fn 'static BOOL DMWPChosenAtLoad(void) {' | grep -q 'CFPreferencesCopyValue((__bridge CFStringRef)@(kMSBDWallpaperPathKey)' && ! fn 'static BOOL DMWPChosenAtLoad(void) {' | grep -q 'DMWPReadPath\\|DMWPApplyPref\\|DMAllWindows\\|UIScreen\\|NSFileManager'"
check "  ... the main queue's first turn starts it only where that did not happen (a look at once), then the icons'" \
  "grep -q '^MSBD_INTERNAL void MSBDDesktopStartEarly(void) { DMWPStartEarly(); DMDesktopStartEarly(); }' ../statusbar/MSBDDesktopNotes.m && grep -q 'dispatch_async(dispatch_get_main_queue(), ^{ DMDesktopStartEarly(); });' ../statusbar/MSBDCoreInit.x && fn '__attribute__((noinline)) static void DMWPStartEarly(void) {' | grep -q 'if (DMWPEarlyWatch()) DMWPEarlyPass(0);' && fn 'static void DMWPStartAtLoad(void) {' | grep -q 'if (gWPEarlyObs || gWPEarlyStart > 0 || DMCtorSkip(\"wallpaper\")) return;'"
check "  ... as the main run loop is entered (UIKit's first commit on 15.6.1 is there, 1.8.9.8) and at every pass before Core Animation commits (order under 2000000), in every mode" \
  "fn 'static BOOL DMWPEarlyWatch(void) {' | grep -q 'kCFRunLoopEntry | kCFRunLoopBeforeWaiting | kCFRunLoopExit, true, 1990000' && fn 'static BOOL DMWPEarlyWatch(void) {' | grep -q 'CFRunLoopAddObserver(CFRunLoopGetMain(), gWPEarlyObs, kCFRunLoopCommonModes);' && fn 'static BOOL DMWPEarlyWatch(void) {' | grep -q '{ DMWPEarlyPass(a); });'"
check "  ... out of line, so the crash map finds its code as the Desktop Picture's (the bridge it is called from is the desktop icons')" \
  "grep -q '^__attribute__((noinline)) static void DMWPStartEarly(void) {' ../statusbar/MSBDDesktopNotes.m"
check "  ... None, or the crash guard's skip: nothing made, nothing watched" \
  "fn '__attribute__((noinline)) static void DMWPStartEarly(void) {' | grep -q 'DMCtorSkip(\"wallpaper\")) return;' && fn '__attribute__((noinline)) static void DMWPStartEarly(void) {' | grep -q 'if (!gWPLight) return;' && fn 'static void DMWPStartAtLoad(void) {' | grep -q 'if (DMWPChosenAtLoad()) DMWPEarlyWatch();' && fn 'static BOOL DMWPChosenAtLoad(void) {' | grep -q 'isAbsolutePath'"
check "  ... nothing of SpringBoard's asked before UIApplication exists (the observer is added at load) or before its wallpaper window is in the window list (issue #1); the icon controller only once page 1 is on screen" \
  "fn 'static void DMWPEarlyPass(CFRunLoopActivity act) {' | grep -q 'if (!inPlace && !\[UIApplication sharedApplication\]) return;' && fn 'static void DMWPEarlyPass(CFRunLoopActivity act) {' | grep -q '!DMWPWallpaperWindowUp()) return;' && fn 'static BOOL DMWPWallpaperWindowUp(void) {' | grep -q 'DMAllWindows()' && fn 'static BOOL DMWPWallpaperWindowUp(void) {' | grep -q 'if (DMWPIsWallpaperWindowClass(NSStringFromClass(\[w class\])) && ' && fn 'static void DMWPTick(void) {' | grep -q 'gDMWatcherStarted || DMDesktopPageOneOnScreen() ? DMDesktopFindPageOne() : nil' && fn 'static UIWindow *DMWPWallpaperWindow(id *controllerOut) {' | grep -q 'DMSBManager(\"SBWallpaperController\")'"
check "  ... every 0.1 s once in place, stopped when the watcher's tick takes over, or after 20 s (nothing at rest)" \
  "fn 'static void DMWPEarlyPass(CFRunLoopActivity act) {' | grep -q 'if (inPlace && now - gWPEarlyLast < 0.1) return;' && fn 'static void DMWPEarlyPass(CFRunLoopActivity act) {' | grep -q 'if (gDMWatcherStarted || now - gWPEarlyStart > 20.0) { DMWPEarlyStop(' && fn 'static void DMWPEarlyStop(NSString *why) {' | grep -q 'CFRunLoopRemoveObserver(CFRunLoopGetMain(), gWPEarlyObs, kCFRunLoopCommonModes);'"
check "  ... its place looked for at every pass while starting, once a second from the watcher as before" \
  "fn 'static void DMWPTick(void) {' | grep -q 'if (!gWPEarly && CACurrentMediaTime() - tried < 1.0) return;' && fn 'static void DMWPEarlyPass(CFRunLoopActivity act) {' | grep -q 'gWPEarly = YES;'"
check "15/16's shared view: SpringBoard's own lock state once it may be asked (lockstate stays 1 after a respring that skips the Lock Screen), the Cover Sheet's window before" \
  "fn 'static BOOL DMWPSharedHomeNow(void) {' | grep -q 'if (blank || DMWPLockedNow(locked)) return NO;' && fn 'static BOOL DMWPLockedNow(uint64_t raw) {' | grep -q 'DMSBManager(\"SBLockScreenManager\")' && fn 'static BOOL DMWPLockedNow(uint64_t raw) {' | grep -q 'NSSelectorFromString(@\"isUILocked\")' && fn 'static BOOL DMWPLockedNow(uint64_t raw) {' | grep -q 'objc_getClass(\"SBCoverSheetWindow\")'"
check "  ... the manager asked only once the watcher runs (it asks it itself then)" \
  "fn 'static BOOL DMWPLockedNow(uint64_t raw) {' | sed -n '2p' | grep -q 'if (gDMWatcherStarted) {'"
check "the first show is never faded; a return after an unlock (15/16's shared view) fades as before" \
  "fn 'static void DMWPUpdateAlpha(void) {' | grep -q 'p.sharedVariant && p.shownOnce && p.alpha < 0.01 && a > 0.5' && fn 'static void DMWPUpdateAlpha(void) {' | grep -q 'if (a > 0.5) p.shownOnce = YES;'"
[ $fails = 0 ] && echo "ALL WIRING PASS" || { echo "WIRING FAILED"; exit 1; }
