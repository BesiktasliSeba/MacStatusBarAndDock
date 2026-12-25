#!/bin/bash
# FEATURE: webapps
# test-webappstartcheck.sh -- 1.9.5.2 (563 A5): a web app request that lies there when the root helper starts must not swallow the helper's start check,
# which fetches the web engine an update of the tweak brings. 1. test-webappstartcheck.m on the real code cut out of main.m (WS_SSH_M: another copy,
# e.g. the code before the repair, where scenarios 1, 2 and 6 must fail); 2. made-to-fail copies, each of which a scenario must catch.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-wasc.XXXXXX"); trap 'rm -rf "${W:?}"' EXIT
M=${WS_SSH_M:-../macsettings/sshtoggled/main.m}
fn() { awk -v h="$2" 'index($0, h) == 1 {f=1} f {print} f && /^[}]/ {exit}' "$1"; }   # one function of a file, from its first line
section() {   # $1 main.m
  grep '^static BOOL gWebAppStartDue = NO;$' "$1"   # (not in the code before the repair)
  echo 'static void WebAppStartCheck(void);'
  fn "$1" 'static BOOL WebAppSpawn(NSArray<NSString *> *args, int *err) {'
  fn "$1" 'static void WebAppRequest(NSString *why) {'
  fn "$1" 'static void WebAppStartCheck(void) {'
}
startlines() { awk 'index($0, "        WebAppRequest(@\"daemon start\");") == 1 {f=1} f {print} f && /LinksLookIn\(/ {exit}' "$1"; }
run() {   # $1 main.m, $2 quiet: 0 when every scenario passes
  local d=$W/c$RANDOM$RANDOM n r=0; mkdir -p "$d"
  section "$1" > "$d/section.inc"; startlines "$1" > "$d/start.inc"
  [ "$(grep -c '^static .*) {$' "$d/section.inc")" = 3 ] && [ "$(wc -l < "$d/start.inc")" -ge 4 ] || { echo "FAIL  the helper's code was not found in $1"; return 2; }
  if ! clang -fobjc-arc -Wall -Wno-unused-function -Wno-unused-variable -I"$d" -framework Foundation -o "$d/t" test-webappstartcheck.m > "$d/build.txt" 2>&1; then
    echo "FAIL  test-webappstartcheck.m does not build against $1"; grep -m 3 'error:' "$d/build.txt"; return 2
  fi
  for n in 1 2 3 4 5 6 7; do
    mkdir "$d/$n"
    printf '#!/bin/sh\n[ "$1" = --rid ] && shift 2\n[ -e "$MSBD_TEST_RUNS.now" ] && echo overlap >> "$MSBD_TEST_RUNS"\n: > "$MSBD_TEST_RUNS.now"\necho "$*" >> "$MSBD_TEST_RUNS"\nsleep 0.4\nrm -f "$MSBD_TEST_RUNS.now"\n' > "$d/$n/tool"
    chmod 755 "$d/$n/tool"
    ( perl -e 'alarm 40; exec @ARGV' "$d/t" $n "$d/$n" > "$d/$n/out" 2>&1; echo $? > "$d/$n/rc" ) &
  done
  wait
  for n in 1 2 3 4 5 6 7; do [ -n "$2" ] || cat "$d/$n/out"; [ "$(cat "$d/$n/rc")" = 0 ] || { r=1; [ -n "$2" ] && caught="$caught $n"; }; done
  return $r
}
fails=0
run "$M" || fails=1
[ -n "$WS_SSH_M" ] && { [ $fails = 0 ] && echo "test-webappstartcheck: all checks pass" || echo "test-webappstartcheck: checks FAILED"; exit $fails; }
[ $fails = 0 ] || { echo "test-webappstartcheck: checks FAILED (no made-to-fail copies tried)"; exit 1; }
broken() {   # $1 what, $2 sed expression, $3 the scenario that must catch it
  sed "$2" "$M" > "$W/main.m"; caught=
  cmp -s "$W/main.m" "$M" && { echo "FAIL  made-to-fail ($1): the copy did not change"; fails=1; return; }
  run "$W/main.m" quiet; local r=$?
  if [ $r = 1 ] && case " $caught " in *" $3 "*) true;; *) false;; esac; then echo "PASS  made-to-fail ($1): caught by$caught"; else echo "FAIL  made-to-fail ($1): not caught by $3 (caught:$caught)"; fails=1; fi
}
DUE='            if (gWebAppStartDue \&\& !gWebAppBusy) { gWebAppStartDue = NO; WebAppStartCheck(); }'
broken "the code before 1.9.5.2" "/^static BOOL gWebAppStartDue = NO;\$/d; /^$DUE\$/d; s/ else gWebAppStartDue = YES;//" 1
broken "not remembered at the start" 's/ else gWebAppStartDue = YES;//' 1
broken "nothing starts it later" "s/^$DUE\$/            ;/" 1
broken "it does not wait for the waiting requests" "s/^$DUE\$/            if (gWebAppStartDue) { gWebAppStartDue = NO; WebAppStartCheck(); }/" 2
broken "it comes after every run" "s/^$DUE\$/            if (gWebAppStartDue \&\& !gWebAppBusy) WebAppStartCheck();/" 2
broken "a request of the version before acted on" 's/^    if (good && old) { good = NO; bad = @MSBDAskedOldLine; }$/    (void)old;/' 7
[ $fails = 0 ] && echo "test-webappstartcheck: all checks pass" || { echo "test-webappstartcheck: checks FAILED"; exit 1; }
