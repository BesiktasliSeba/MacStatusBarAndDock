#!/bin/bash
# test-tvpointerjob.sh: the root helper starts and ends msbdtvpointer (macsettings/sshtoggled/TVPointer.h). The real file must pass every row; copies of it
# with one thing broken must fail.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "${W:?}"' EXIT; bad=0; H=../macsettings/sshtoggled/TVPointer.h; N=0
cat > "$W/standin.c" <<'C'
#include <notify.h>
#include <signal.h>
#include <stdlib.h>
#include <unistd.h>
static int tok; static void term(int s) { (void)s; if (getenv("STANDIN_DEAF")) return; notify_set_state(tok, 0); notify_post(LIVE); _exit(0); }
int main(void) { if (getenv("STANDIN_CRASHES")) abort(); if (getenv("STANDIN_OTHER")) return 7; signal(SIGTERM, term); notify_register_check(LIVE, &tok); notify_set_state(tok, (unsigned)getpid()); notify_post(LIVE); for (int i = 0; i < 120; i++) sleep(1); return 0; }
C
# (Darwin words are one set for the whole Mac: names of this run's own)
one() {   # folder, header
  local d="$1" p="msbdtest.$$.$3"; mkdir -p "$d/a/b"; ln -s "$PWD/../common" "$d/common"; cp "$2" "$d/a/b/TVPointer.h"
  local D="-DMSBD_TURN_PLAN=\"$p.plan\" -DMSBD_TURN_PAD=\"$p.pad\" -DMSBD_TURN_HAND=\"$p.hand\" -DMSBD_TURN_HOST=\"$p.host\" -DMSBD_TURN_HERE=\"$p.here\" -DMSBD_TURN_RUN=\"$p.run\" -DMSBD_TURN_LIVE=\"$p.live\""
  clang -O1 -DLIVE="\"$p.live\"" -o "$d/standin" "$W/standin.c" || return 99; chmod 755 "$d/standin"
  clang -fobjc-arc -O1 -Wall $D -I"$d/a/b" -framework Foundation -o "$d/t" test-tvpointerjob.m 2> "$d/cc" || { head -5 "$d/cc"; return 99; }
  "$d/t" "$d/standin"; }
one "$W/new" "$H" 0 || bad=1
echo "-- made-to-fail copies"
mtf() { N=$((N + 1)); local d="$W/m$N"; mkdir -p "$d"; sed -E "$2" "$H" > "$d/h"; cmp -s "$H" "$d/h" && { echo "FAIL  '$1' changed nothing" > "$W/r$N"; return; }
  ( one "$d" "$d/h" $N > "$d/o" 2>&1; n=$?; if [ $n = 99 ]; then echo "FAIL  '$1' did not build"; head -3 "$d/o"; elif [ $n -gt 0 ]; then echo "ok    $1: $n row(s) fail"; else echo "FAIL  '$1' passes"; fi ) > "$W/r$N" 2>&1 & [ $((N % 4)) = 0 ] && wait; }   # (four at a time)
mtf "not started again after a crash"          's/^            TVPointerLook\(\);$//'
mtf "a killed program's word left standing"    's/if \(\(pid_t\)live == pid\) \{/if (0) {/'
mtf "tried again though it cannot have the mouse" 's/^.*MSBDTurnJobNoMore.*$//'
mtf "started without end"                      's/if \(!MSBDTurnJobMay\(/if (0 \&\& !MSBDTurnJobMay(/'
mtf "a gone SpringBoard's wish believed"       's/ \&\& kill\(\(pid_t\)w, 0\) == 0 \?/ ?/'
mtf "never ended"                              's/kill\(old, SIGTERM\);/(void)old;/; s/kill\(old, SIGKILL\);/(void)old;/'
mtf "a deaf program left running"              's/if \(gTVPid == old\) kill\(old, SIGKILL\);/(void)old;/'
mtf "two programs after the helper started over" 's/if \(waitpid\(\(pid_t\)live, \&status, WNOHANG\) == 0\) \{[^}]*\} else //'
mtf "another program's number taken for its own" 's/ \&\& !TVPointerIsIt\(\(pid_t\)live\)/ \&\& 0/'
mtf "its own program not known after an update"  's/^    return name \&\& sysctl/    return 0 \&\& name \&\& sysctl/'
mtf "any child of the helper's taken for it"    's/ \&\& strcmp\(kp\.kp_proc\.p_comm, name \+ 1\) == 0;/;/'
mtf "any program by that name taken for it"     's/ \&\& kp\.kp_eproc\.e_ppid == getpid\(\)//'
mtf "another program's number left standing"   's/(!TVPointerIsIt\(\(pid_t\)live\)\) \{) notify_set_state\(gTVLiveTok, 0\);/\1/'
mtf "SpringBoard's word taken for any number"  's/w <= INT32_MAX \&\& //'
mtf "the program's word taken for any number"  's/ \&\& live <= INT32_MAX//'
mtf "a file others may write started"          's/ \|\| \(st\.st_mode \& \(S_IWGRP \| S_IWOTH\)\)//'
wait; for i in $(seq 1 $N); do cat "$W/r$i"; grep -q "^FAIL" "$W/r$i" && bad=1; done
[ $bad = 0 ] && echo "PASS  test-tvpointerjob" || echo "FAIL  test-tvpointerjob"; exit $bad
