#!/bin/bash
# FEATURE: webapps
# Mac test of web apps' notifications and the number on their icon (570, appbridge/WebAppNotify.m, test-webappnotify.m): the very file, compiled
# with stand-ins for iPadOS's notification classes and the web engine's side, plain and under ASan + UBSan; then made-to-fail copies of the file,
# each of which the rows must catch; then how it is wired: only in a web app with its switch on, no framework loaded into other apps.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-webappnotify.XXXXXX"); trap 'rm -rf "${W:?}"' EXIT
A=../appbridge/WebAppNotify.m; MK=../appbridge/Makefile
FLAGS="-fobjc-arc -Wall -Wextra -Werror -Wno-unused-function -framework Foundation"
clang -O1 $FLAGS -o "$W/twn" test-webappnotify.m
"$W/twn"
clang -O1 $FLAGS -fsanitize=address,undefined -fno-sanitize-recover=undefined -fno-omit-frame-pointer -o "$W/twna" test-webappnotify.m
ASAN_OPTIONS=detect_leaks=0 "$W/twna" > "$W/asan.txt" 2>&1 && echo "PASS  the same rows under ASan and UBSan" || { cat "$W/asan.txt" | tail -20; echo "FAIL  the rows under ASan and UBSan"; exit 1; }
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
mtf() {   # $1 name, $2 a filter on WebAppNotify.m (stdin to stdout) that takes one part of it out
  "$2" < "$A" > "$W/wn.m"
  if cmp -s "$W/wn.m" "$A"; then echo "FAIL  made-to-fail ($1): the copy did not change"; fails=1; return; fi
  sed -i '' 's|#include "../common/|#include "'"$PWD"'/../common/|' "$W/wn.m"
  if ! clang -O0 $FLAGS -Wno-unused-parameter -Wno-unused-variable -DWN_SOURCE="\"$W/wn.m\"" -o "$W/twnm" test-webappnotify.m > "$W/cc.txt" 2>&1; then echo "FAIL  made-to-fail ($1): the copy does not compile"; head -5 "$W/cc.txt"; fails=1; return; fi
  set +e; "$W/twnm" > "$W/out.txt" 2>&1; rc=$?; set -e
  if [ "$rc" != 0 ] && grep -q '^FAIL ' "$W/out.txt"; then echo "PASS  made-to-fail ($1): caught"; else echo "FAIL  made-to-fail ($1): not caught (rc $rc)"; fails=1; fi
}
# the question
each()      { sed 's/if (gWNState == MSBDWebAppNotifyAsking) { \[gWNWaiting addObject:\[answer copy\]\]; return; }/(void)0;/'; }
anysite()   { sed 's/if (!WNInScope(m\[@"uri"\])) WNReply(callback, @2);/if (0) WNReply(callback, @2);/'; }
failedno()  { sed 's/done(error == nil, granted)/done(YES, granted)/'; }
askkept()   { sed 's/int state = gWNState == MSBDWebAppNotifyAsking ? MSBDWebAppNotifyNotAsked : gWNState;/int state = gWNState == MSBDWebAppNotifyAsking ? MSBDWebAppNotifyDenied : gWNState;/; s/        \[gWNWaiting addObject:\[answer copy\]\];$/        [gWNWaiting addObject:[answer copy]]; WNSave();/'; }
nosettings(){ sed 's/if (first || next != gWNState || sys != gWNSystem) {/if (first) {/'; }
nofirst()   { sed 's/^    gWNFirst = d == nil;$/    gWNFirst = NO;/'; }
everyone()  { sed 's/if (!WNInScope(m\[@"url"\])) WNReply(callback, @2);/if (0) WNReply(callback, @2);/'; }
swallow()   { sed 's/^    if (oWNToApp) oWNToApp(self, _cmd, type, message, callback);$/    (void)_cmd;/'; }
mtf "every page puts up its own question" each
forever()   { sed 's/^                    if (decided \&\& kind == MSBDWebAppNotifyPromptSystem \&\& gWNSystem == MSBDWebAppSystemAuthNotDetermined) gWNUnkept = YES;$//'; }
transient() { sed 's/^                    if (decided \&\& kind == /                    if (kind == /'; }
mtf "iPadOS keeps no answer: the question at every message" forever
mtf "a question that failed once is never asked again" transient
mtf "a website outside the web app may ask" anysite
mtf "a question that failed counts as a no" failedno
mtf "a question that is up is kept as an answer" askkept
mtf "a change in Settings > Notifications is not followed" nosettings
mtf "what iPadOS allowed before the switch is not seen" nofirst
mtf "the engine keeps a yes for every website" everyone
mtf "other questions never reach the app layer" swallow
# (570b) our own question's place, and that it always has an answer
noplace()   { sed 's/^    return top\.presentedViewController || top\.isBeingPresented || !top\.viewIfLoaded\.window ? nil : top;$/    return top;/'; }
coming()    { sed 's/ || top\.isBeingPresented || / || /'; }
nowait()    { sed 's/^    if (!top \&\& looks > 1) {/    if (!top \&\& looks < 0) {/'; }
nobody()    { sed 's/^    end\.gone = ^{ once(NO, NO); };$/    end.gone = nil;/'; }
anywindow() { sed 's/^            if (w\.isHidden || w\.windowLevel != UIWindowLevelNormal || !w\.rootViewController) continue;$//'; }
slowno()    { sed 's/if (!WNInScope(m\[@"url"\])) WNReply(callback, @2);/if (!WNInScope(m[@"url"])) WNWithSystem(^{ WNReply(callback, @2); });/'; }
letters()   { sed 's/^    return MSBDWebAppScopeContains(gWNScope, MSBDWebAppStartURL(url, NULL, NULL));$/    return NO;/'; }
madehttps() { sed 's/ || !\[url hasPrefix:@"https:\/\/"\] || / || /'; }
mtf "our own question put up while a sheet is still going away" noplace
mtf "put up while another sheet is just coming" coming
mtf "it does not wait for its place" nowait
mtf "taken down without a button: the page waits for ever" nobody
mtf "it comes up in a hidden window or one above the web app's" anywindow
mtf "another website is told no only after iPadOS was asked" slowno
mtf "a page with other letters in its address is not the web app's" letters
mtf "one without https is, when it has such letters" madehttps
# a page's notification
raw()       { sed 's/\[content setTitle:t\];/[content setTitle:title];/'; }
anybody()   { sed 's/^    if (!MSBDWebAppNotifySourceInScope(gWNScope, source)) { WNLater(0, not); return; }$/    (void)0;/'; }
loud()      { sed 's/if (!silent) \[content setSound/if (1) [content setSound/'; }
lied()      { sed 's/if (error) { not(); return; }/(void)not;/'; }
comeback()  { sed 's/if (\[gWNPosting containsObject:tag\]) \[gWNGone addObject:tag\];/(void)0;/'; }
stuck()     { sed 's/^    \[gWNGone removeObject:tag\];$/    (void)0;/; s/^                    \[gWNGone removeObject:tag\];$/                    (void)0;/'; }
unasked()   { sed 's/|| !MSBDWebAppNotifyEffectiveDelivers(gWNState, gWNSystem)$/|| 0/'; }
notold()    { sed 's/^    \[gWNDelegate/&/; s/^    \[gWNTaps addObject:@{ @"id": tag, @"site": site }\];$/    (void)0;/'; }
early()     { sed 's/id<MSBDWNParts> gecko = gWNReady ? MABWAHostRuntimeGecko() : nil;/id<MSBDWNParts> gecko = MABWAHostRuntimeGecko(); [gWNTaps removeAllObjects];/'; }
quietfront(){ sed 's/handler(1 << 1 | 1 << 3 | 1 << 4);/handler(0);/'; }
mtf "a page's text as it came" raw
mtf "another website's notification is put up as the web app's" anybody
mtf "a silent one makes a sound" loud
mtf "the page hears shown though iPadOS refused" lied
mtf "one taken back in time comes up all the same" comeback
mtf "its name never comes up again after that" stuck
mtf "put up although switched off in Settings" unasked
mtf "a tap on one of an earlier start is lost" notold
mtf "such a tap goes out before the engine listens" early
mtf "nothing is seen while the web app is in front" quietfront
# the number
foreign()   { sed 's/if (!\[count isKindOfClass:\[NSNumber class\]\] || !WNInScope(url)) return;/if (![count isKindOfClass:[NSNumber class]]) return;/'; }
again()     { sed 's/^    if (want == gWNWant) return;$/    (void)0;/'; }
blink()     { sed 's/if (turn != gWNTitleTurn) return;/(void)turn;/'; }
putoff()    { sed 's/if (gWNTitleGoing || (!gWNTitleFound \&\& gWNShown <= 0)) return;/if (!gWNTitleFound \&\& gWNShown <= 0) return;/'; }
signin()    { sed 's/^    if (gWNTitleFound && gWNTitleFrom && gWNTitleFrom != from) return;/    (void)0;/'; }
titlewins() { sed 's/^    if (gWNApiUsed) { gWNTitleFound = NO; return; } /    (void)0; /'; }
atstart()   { sed 's/^    if (!gWNHeard) return;$/    (void)0;/; s/^static BOOL gWNHeard = NO; /static BOOL gWNHeard = NO; \/**\/ /'; }
hiddenask() { sed 's/if (want > 0 \&\& !gWNAskedForNumber \&\& WNInFront()) {/if (want > 0 \&\& !gWNAskedForNumber) {/'; }
refused()   { sed 's/^        if (!MSBDWebAppNotifyEffectiveDelivers(gWNState, gWNSystem)) { gWNWant = -1; return; } /        (void)0; /'; }
lostwant()  { sed 's/{ gWNWant = -1; return; }   \/\/ (looked at again/{ return; }   \/\/ (looked at again/'; }
lateyes()   { sed 's/{ gWNWant = -1; return; }   \/\/ (looked at again/{ if (!WNInFront()) gWNWant = -1; return; }   \/\/ (looked at again/'; }
othersite() { sed 's/^    if (!WNInScope(\[gWNAt objectForKey:from\])) return;$/    (void)0;/'; }
frames()    { sed 's/^    if (\[m\[@"isTopLevel"\] isEqual:@NO\] || /    if (/'; }
mtf "another website sets the number" foreign
mtf "the same number again and again" again
mtf "a blinking title takes the number away" blink
mtf "a title that goes on changing puts the end off for ever" putoff
mtf "a sign-in page's title takes the number away" signin
mtf "a title takes away what the website set itself" titlewins
mtf "the question comes up behind the user's back" hiddenask
mtf "a number although the user said no" refused
mtf "a number that came while hidden is forgotten" lostwant
mtf "allowed later in iPadOS's Settings: the number due is forgotten" lateyes
mtf "a sign-in page's title sets the number" othersite
mtf "a frame's address counts as the page's" frames
# Clear Website Data and the switch off
kept()      { sed 's/^    gWNState = MSBDWebAppNotifyCleared(gWNState);$/    (void)0;/'; }
stays()     { sed 's/^    \[c removeAllDeliveredNotifications\];$/    (void)c;/'; }
secondyes() { sed 's/^    gWNFirst = gWNAskedForNumber = NO; /    gWNAskedForNumber = NO; /'; }
everystart(){ sed 's/^    \[defaults removeObjectForKey:kWNStoreKey\];$/    (void)0;/'; }
ownthread() { sed 's/^    NSNumber \*n = WNKeep(then);$//; s/^            dispatch_block_t work = WNTake(n);$/            dispatch_block_t work = then;/'; }
theirs()    { sed 's/oWNSetDelegate(self, _cmd, gWNDelegate ?: delegate)/oWNSetDelegate(self, _cmd, delegate)/'; }
mtf "Clear Website Data keeps the answer" kept
mtf "Clear Website Data leaves the notifications" stays
mtf "after Clear Website Data iPadOS's old yes counts" secondyes
mtf "the switch off: cleaned at every start" everystart
mtf "iPadOS's own thread lets go of the engine's answer line" ownthread
mtf "the app layer's own answerer gets our taps" theirs
# how it is wired
check "MacAppBridge has the file" "grep -q '^MacAppBridge_FILES = .*WebAppNotify\\.m' $MK"
check "the constructor asks for a web app's id before anything else is read or hooked" \
  "sed -n '/^static void MABWNotifyInit/,/^}/p' $A | awk '/MSBDWAHostIsWebAppBundleID/ {i=NR} /infoDictionary/ {d=NR} /WNInstall/ && !h {h=NR} END {exit !(i && d && h && i<d && d<h)}'"
check "the switch off: no hook, and the engine's part is told nothing (or, once, to take its own away)" \
  "sed -n '/if (!MSBDWebAppInfoNotifies(info)) {/,/^    }/p' $A | grep -q 'return;' && ! sed -n '/if (!MSBDWebAppInfoNotifies(info)) {/,/^    }/p' $A | grep -q 'WNInstall\\|WNPrepare\\|setDelegate'"
check "iPadOS's notification framework is reached by name only (MacAppBridge is in every app)" \
  "! grep -nE '#(import|include) <UserNotifications|@import UserNotifications|\\[UN[A-Z][A-Za-z]+ ' $A && ! grep -q 'UserNotifications' $MK"
check "never a page's text or address in the log" "[ \$(grep -c 'WNLog(\\[NSString stringWithFormat:' $A) -ge 5 ] && ! grep -nE 'WNLog\\(.*%@.*(title|text|source|url|site)\\b' $A"
check "debug builds only write that log" "sed -n '/^static void WNLog/,/^}/p' $A | grep -q '#if DEBUG'"
check "nothing here stops an app from sleeping (no background task, no assertion, no sound session)" \
  "! grep -nE 'beginBackgroundTask|RBSAssertion|AVAudioSession|setMinimumBackgroundFetchInterval|registerForRemoteNotifications' $A"
check "no em dash in the new files" "! LC_ALL=C grep -n \$'\\xe2\\x80\\x94' $A ../common/WebAppBadgeRule.h test-webappnotify.m"
if [ -f ctornouikit-walk.py ]; then
  check "the constructor touches no UIKit class before the id gate" "! sed -n '/^static void MABWNotifyInit/,/MSBDWAHostIsWebAppBundleID/p' $A | grep -q 'UI[A-Z]'"
fi
# every method hooked or called by name, every class and message is there in the app layer this package ships: a new one that renames any of them
# would switch all of this off without a word
python3 -I - "$A" ../webapps/applayer <<'PY' || fails=1
import os, re, sys, zipfile
src, app = open(sys.argv[1]).read(), sys.argv[2]
lock = dict(l.rstrip("\n").split("=", 1) for l in open(os.path.join(app, "applayer.lock")) if "=" in l and not l.startswith("#"))
z = zipfile.ZipFile(os.path.join(app, lock["APPLAYER_ZIP"]))
data = z.read("Reynard.app/Reynard") + z.read("Reynard.app/Frameworks/GeckoView.framework/GeckoView")
body = src[src.index("static BOOL WNInstall"):src.index("static BOOL WNPrepare")]
want = re.findall(r'sel_registerName\("([^"]+)"\)', body) + ["dispatchToGecko:message:callback:", "sendSuccess:"]
want += re.findall(r'"(_TtC[^"]+)"', body)
missing = [w for w in want if w.encode() not in data]
ok = len(want) >= 7 and not missing
print("%s  the shipped app layer has all %d methods and classes this names%s" % ("PASS" if ok else "FAIL", len(want), "" if ok else ": missing " + ", ".join(missing)))
sys.exit(0 if ok else 1)
PY
check "the test script is executable" "[ -x test-webappnotify.sh ]"
[ $fails = 0 ] && echo "test-webappnotify: all checks pass" || { echo "test-webappnotify: checks FAILED"; exit 1; }
