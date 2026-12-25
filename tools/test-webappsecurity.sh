#!/bin/bash
# FEATURE: webapps
# test-webappsecurity.sh -- 314 (review 311 of published 1.9.0): the fixes that live outside the root tool's and the start-up script's own tests
# (those are test-webapptool.sh sections 13-15 and test-webappcookies.sh's "314 S2" checks).
# 1. S7a: the bundled cookie rules are checked at build time for what Gecko's injector would act on: a cookie's host must be one of its rule's
#    domains (or below one), its path / host / unsetValue strings -- a rules update that set a cookie on another site is refused by the build.
# 2. S5 wiring: the root helper answers web app requests still waiting for the tool before it starts over (an exec dropped them: Settings
#    waited out its "no answer" time); Settings reads its own request's answer file and waits for the one request place to be taken before
#    writing its request (never over SpringBoard's or its own earlier one); SpringBoard reads the place fresh (synchronised) before asking.
# 3. 356 (RC 2, the RC 1 pass on 16.7.7, 316 D2/D3): the root helper (an adaptive launchd daemon) starts the web app tool as a standard daemon:
#    with no process type the tool ran in the background band (QoS 9 on 16.7.7) and its deletes and sign of life waited seconds.
# 4. Made-to-fail copies: each takes one part out and must fail.
set -u
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "${W:?}"' EXIT
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }

# ---- 1. S7a: the cookie rules' build check
mkdir -p "$W/al" "$W/cookies"   # (the staging script reads the cookies folder beside the app layer's)
cp -R ../webapps/applayer/. "$W/al/" 2>/dev/null
cp ../webapps/cookies/msbd-webapps.cfg.js ../webapps/cookies/1-webapps-autoconfig.js ../webapps/cookies/WebAppsPacer.sys.mjs "$W/cookies/" 2>/dev/null
STAGE=${WAS_STAGE:-stage-webapps.py}
rules() {   # $1 a JSON list of rules into the staged copy's optout-rules.json; then stage it; prints the exit code
  printf '%s\n' "$1" > "$W/cookies/optout-rules.json"
  rm -rf "$W/out"; python3 -I "$STAGE" "$W/al" "$W/out" > "$W/stage.log" 2>&1; echo $?
}
good='[{"id":"a","domains":["example.com"],"optOut":[{"name":"c","value":"0","host":".example.com","path":"/","unsetValue":"x"}]}]'
check "S7a: a rule whose cookie's host is its own domain: staged" "[ \"\$(rules '$good')\" = 0 ]"
check "S7a: a cookie on another site's host: refused" "[ \"\$(rules '[{\"id\":\"a\",\"domains\":[\"example.com\"],\"optOut\":[{\"name\":\"c\",\"value\":\"0\",\"host\":\".other.net\"}]}]')\" != 0 ]"
check "S7a: a host that only ends like the domain (badexample.com): refused" "[ \"\$(rules '[{\"id\":\"a\",\"domains\":[\"example.com\"],\"optOut\":[{\"name\":\"c\",\"value\":\"0\",\"host\":\"badexample.com\"}]}]')\" != 0 ]"
check "S7a: a sub-host of the domain: staged" "[ \"\$(rules '[{\"id\":\"a\",\"domains\":[\"example.com\"],\"optOut\":[{\"name\":\"c\",\"value\":\"0\",\"host\":\"www.example.com\"}]}]')\" = 0 ]"
check "S7a: a path or unsetValue that is not a string: refused" "[ \"\$(rules '[{\"id\":\"a\",\"domains\":[\"example.com\"],\"optOut\":[{\"name\":\"c\",\"value\":\"0\",\"path\":5}]}]')\" != 0 ] && [ \"\$(rules '[{\"id\":\"a\",\"domains\":[\"example.com\"],\"optOut\":[{\"name\":\"c\",\"value\":\"0\",\"unsetValue\":[]}]}]')\" != 0 ]"
cp ../webapps/cookies/optout-rules.json "$W/cookies/optout-rules.json"; rm -rf "$W/out"
check "S7a: the bundled 150 rules stage as before" "python3 -I '$STAGE' '$W/al' '$W/out' > /dev/null 2>&1"

# ---- 2. S5 wiring
fn() { awk -v h="$2" 'index($0, h) == 1 {f=1} f {print} f && /^[}]/ {exit}' "$1"; }   # one function of a file, from its first line
SH=${WAS_SSH:-../macsettings/sshtoggled/main.m}; SET=${WAS_SET:-../statusbar/macstatusbarprefs/MSBWebAppsController.m}; SB=${WAS_SB:-../statusbar/MSBDWebAppDock.m}
SO=$(fn "$SH" 'static void StartOverIfPrefsDaemonRestarted(unsigned work) {')
check "S5: the start-over answers each waiting web app request before its exec" \
  "printf '%s\n' \"\$SO\" | awk '/WebAppWriteAnswer\\(wq\\[1\\]/ {a=NR} /removeAllObjects/ {r=NR} /execv\\(gSelfPath/ {e=NR} END {exit !(a && r && e && a < e && r < e)}'"
WA=$(fn "$SH" 'static void WebAppWriteAnswer(NSString *rid, NSString *line) {')
check "S5: the helper's own answers go to the request's own file" "printf '%s\n' \"\$WA\" | grep -q 'MSBDWebAppAnswerPath(rid)' && ! printf '%s\n' \"\$WA\" | grep -q 'rename(tmp, kMSBDWebAppAnswerFile)'"
check "S5: Settings reads its own request's answer file" "grep -q 'dataWithContentsOfFile:MSBDWebAppAnswerPath(_rid)' '$SET' && ! grep -q 'dataWithContentsOfFile:@kMSBDWebAppAnswerFile' '$SET'"
PUT=$(fn "$SET" '- (void)put:(NSDictionary *)req tries:(int)n {')
check "S5: Settings waits for the request place to be taken before writing its request" \
  "printf '%s\n' \"\$PUT\" | awk '/if \\(MSBDAskedWaiting\\(kMSBDAskWebApp\\) && n < 12\\)/ {w=NR} /MSBDAskedPut\\(kMSBDAskWebApp/ {v=NR} END {exit !(w && v && w < v)}'"
check "S5: Settings sends through that wait (no direct write in send:)" "fn '$SET' '+ (instancetype)send:(NSString *)verb args:(NSDictionary *)args done:(void (^)(NSString *))done {' | grep -q '\\[r put:req tries:0\\]' && ! fn '$SET' '+ (instancetype)send:(NSString *)verb args:(NSDictionary *)args done:(void (^)(NSString *))done {' | grep -q 'CFPreferencesSetValue\|MSBDAskedPut'"
# (332: since 307 every SpringBoard request -- the icon's, Rename's, Delete App's -- goes through MSBDWebAppAsk; WDAskIcon only calls it)
ASK=$(fn "$SB" '__attribute__((visibility("hidden"))) NSString *MSBDWebAppAsk(NSString *verb, NSDictionary *args) {')
check "S5: SpringBoard looks at the request place itself before asking" \
  "printf '%s\n' \"\$ASK\" | awk '/if \\(MSBDAskedWaiting\\(kMSBDAskWebApp\\)\\) return nil;/ && !s {s=NR} /MSBDAskedPut\\(/ && !c {c=NR} END {exit !(s && c && s < c)}'"

# ---- 3. 356: the web app tool is not started in the root helper's background band
WS=$(fn "$SH" 'static BOOL WebAppSpawn(NSArray<NSString *> *args, int *err) {')
check "356: the root helper starts the web app tool as a standard daemon (process type 0x100 on its spawn attributes before its posix_spawn)" \
  "grep -c '^#define kWebAppToolProcType 0x00000100 ' \"\$SH\" > /dev/null && printf '%s\n' \"\$WS\" | awk '/posix_spawnattr_setprocesstype_np\\(&at, kWebAppToolProcType\\)/ {t=NR} /posix_spawn\\(&pid, kWebAppTool, &fa, &at,/ {p=NR} END {exit !(t && p && t < p)}'"

# ---- 4. made-to-fail copies
if [ -z "${WAS_MTF:-}" ]; then
  mtf() {   # $1 name, $2 which file (stage | ssh | set | sb), $3 a perl substitution on it
    local f; case $2 in stage) f=stage-webapps.py;; ssh) f=$SH;; set) f=$SET;; sb) f=$SB;; esac
    perl -pe "$3" "$f" > "$W/mtf.$2"
    if cmp -s "$W/mtf.$2" "$f"; then echo "FAIL  made-to-fail ($1): the copy did not change"; fails=1; return; fi
    local v; case $2 in stage) v=WAS_STAGE;; ssh) v=WAS_SSH;; set) v=WAS_SET;; sb) v=WAS_SB;; esac
    if env WAS_MTF=1 "$v=$W/mtf.$2" bash "$0" > /dev/null 2>&1; then echo "FAIL  made-to-fail ($1): not caught"; fails=1; else echo "PASS  made-to-fail ($1): caught"; fi
  }
  mtf "S7a: a cookie's host not checked against its rule" stage 's/^(\s+)if "host" in c and not host_in\(/$1if False and not host_in(/'
  mtf "S7a: a path that is not a string taken" stage 's/for k in \("host", "path", "unsetValue"\)/for k in ()/'
  mtf "S5: waiting requests dropped at a start-over" ssh 's/^    for \(NSArray<NSString \*> \*wq in gWebAppWaiting \?: @\[\]\) if \(wq\.count > 1\) WebAppWriteAnswer.*$//'
  mtf "356: the web app tool started with no process type (background band)" ssh 's/^    if \(posix_spawnattr_setprocesstype_np\) posix_spawnattr_setprocesstype_np\(&at, kWebAppToolProcType\);.*$//'
  mtf "S5: the helper's answer into one file for all" ssh 's/rename\(tmp, to\.fileSystemRepresentation\)/rename(tmp, kMSBDWebAppAnswerFile)/'
  mtf "S5: Settings writes over a request not yet taken" set 's/if \(MSBDAskedWaiting\(kMSBDAskWebApp\) && n < 12\) \{/if (0) {/'
  mtf "S5: SpringBoard writes over a request not yet taken" sb 's/^    if \(MSBDAskedWaiting\(kMSBDAskWebApp\)\) return nil;$//'
fi
[ $fails = 0 ] && echo "PASS  test-webappsecurity: all" || { echo "FAIL  test-webappsecurity"; exit 1; }
