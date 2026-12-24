#!/bin/bash
# test-postinst.sh: runs layout/DEBIAN/postinst on the Mac with a stand-in helper and launchctl (they only log what they were asked), every path it
# names in a scratch folder (tools/scratch-root.sh), and checks which steps run.
set -u
cd "$(dirname "$0")/.."
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-postinst.XXXXXX")
trap 'rm -rf "$W"' EXIT
R="$W/root/var/jb"
mkdir -p "$R/usr/bin" "$R/usr/libexec" "$R/Library/LaunchDaemons"
cat > "$R/usr/libexec/sshtoggled" <<EOF
#!/bin/sh
echo "helper \$*" >> "$W/calls"
[ "\$1" = "--is-ipad" ] && exit \$(cat "$W/ipad-rc")
[ "\$1" = "--quit-set-kept" ] && exit \$(cat "$W/kept-rc" 2>/dev/null || echo 0)
if [ "\$1" = "--quit-set-copy" ]; then   # (the helper's CopyQuitSetForDasd, as tools/test-mobilereads.sh runs it: a plain file only, one there kept)
    QS="$R/var/mobile/Library/Preferences/MacStatusBarAndDock-PrewarmQuitSet.plist"; QP="$R/var/mobile/Library/Preferences/com.besiktasliseba.macstatusbar.prewarm.plist"
    [ -e "$W/copy-nothing" ] || [ -e "\$QS" ] || [ -L "\$QS" ] || { [ -f "\$QP" ] && [ ! -L "\$QP" ] && cp "\$QP" "\$QS"; }
    exit 0
fi
[ "\$1" = "--dasd-part-current" ] && exit \$(cat "$W/dasd-rc" 2>/dev/null || echo 1)
[ "\$1" = "--may-run" ] && exit \$(cat "$W/may-rc" 2>/dev/null || echo 0)
exit 0
EOF
cat > "$R/usr/bin/killall" <<EOF
#!/bin/sh
echo "killall \$*" >> "$W/calls"
EOF
cat > "$R/usr/bin/launchctl" <<EOF
#!/bin/sh
echo "launchctl \$*" >> "$W/calls"
EOF
# (dpkg --compare-versions as dpkg has it: no dpkg on this Mac -- tools/dpkg-compare-versions.py, its verrevcmp)
printf '#!/bin/sh\n[ "$1" = --compare-versions ] && exec python3 -I "%s" "$2" "$3" "$4"\nexit 2\n' "$PWD/tools/dpkg-compare-versions.py" > "$R/usr/bin/dpkg"
chmod +x "$R/usr/libexec/sshtoggled" "$R/usr/bin/launchctl" "$R/usr/bin/killall" "$R/usr/bin/dpkg"
: > "$R/Library/LaunchDaemons/com.besiktasliseba.sshtoggled.plist"
: > "$R/Library/LaunchDaemons/com.besiktasliseba.chargelimit.plist"
. tools/scratch-root.sh   # (every absolute path the script names under $W/root, checked: on an iPad's test lane /var/jb and /var/mobile are real)
left=$(scratch_copy layout/DEBIAN/postinst "$W/root" "$W/postinst") || { echo "FAIL  the postinst copy still names real paths (never run): $left"; exit 1; }

pass=0; fail=0
run() {   # run <name> <is-ipad exit code> <expected: setup|nosetup> <postinst args...>
    local name="$1" rc="$2" want="$3"; shift 3
    echo "$rc" > "$W/ipad-rc"; : > "$W/calls"
    out=$("$W/postinst" "$@" 2>&1); prc=$?
    local setup=nosetup
    grep -q -- "--after-install" "$W/calls" && grep -q "launchctl load .*com.besiktasliseba.sshtoggled.plist" "$W/calls" && grep -q "launchctl load .*com.besiktasliseba.chargelimit.plist" "$W/calls" && setup=setup
    if [ "$setup" = "$want" ] && [ "$prc" = 0 ]; then pass=$((pass+1)); printf 'ok    %s\n' "$name"
    else fail=$((fail+1)); printf 'FAIL  %s (got %s, postinst exit %s)\n%s\n' "$name" "$setup" "$prc" "$(sed 's/^/        /' "$W/calls")"; fi
}
run "configure on an iPad (0): full setup"                           0   setup   configure ""
run "configure on an iPhone (2): nothing set up"                     2   nosetup configure ""
run "configure, helper failed (1): full setup, said so"             1   setup   configure 1.0.0
run "configure, helper crashed (139): full setup"                   139 setup   configure 1.0.0
run "configure, helper killed (137): full setup"                    137 setup   configure 1.0.0
for c in "abort-upgrade 1.8.1" "abort-upgrade 1.8.0~r02" "abort-remove 1.0.1" "abort-deconfigure 1.0.1"; do
    set -- $c
    echo 0 > "$W/ipad-rc"; : > "$W/calls"; "$W/postinst" $1 $2 >/dev/null 2>&1; prc=$?
    if [ "$prc" = 0 ] && grep -q "launchctl load .*com.besiktasliseba.sshtoggled.plist" "$W/calls" && grep -q "launchctl load .*com.besiktasliseba.chargelimit.plist" "$W/calls" && ! grep -q "^helper" "$W/calls"; then pass=$((pass+1)); echo "ok    $1 $2: helper and Charge Limit job started again, nothing else run"
    else fail=$((fail+1)); echo "FAIL  $1 $2: $(tr '\n' ';' < "$W/calls")"; fi
done
# a downgrade to a version before 1.8.0 that failed after the prerm gave BigSurCenter and Destra back (code review 1.8.0, 1): this version's choices
# applied again (--after-install, as after an install) before the helper starts again
for v in 1.7.9.2 1.0.1; do
    echo 0 > "$W/ipad-rc"; : > "$W/calls"; "$W/postinst" abort-upgrade $v >/dev/null 2>&1; prc=$?
    a=$(grep -n '^helper --after-install$' "$W/calls" | cut -d: -f1); l=$(grep -n "launchctl load .*com.besiktasliseba.sshtoggled.plist" "$W/calls" | cut -d: -f1)
    if [ "$prc" = 0 ] && [ -n "$a" ] && [ -n "$l" ] && [ "$a" -lt "$l" ] && [ "$(grep -c '^helper' "$W/calls")" = 1 ] && grep -q "launchctl load .*com.besiktasliseba.chargelimit.plist" "$W/calls"; then pass=$((pass+1)); echo "ok    abort-upgrade $v (a failed downgrade): the choices applied again, then the helper and the Charge Limit job started"
    else fail=$((fail+1)); echo "FAIL  abort-upgrade $v: $(tr '\n' ';' < "$W/calls")"; fi
done
: > "$W/calls"; "$W/postinst" triggered >/dev/null 2>&1
[ ! -s "$W/calls" ] && { pass=$((pass+1)); echo "ok    other actions do nothing"; } || { fail=$((fail+1)); echo "FAIL  another action ran: $(cat "$W/calls")"; }
echo 1 > "$W/ipad-rc"; : > "$W/calls"; out=$("$W/postinst" configure 1.0.0 2>&1)
case "$out" in *"could not run (code 1)"*) pass=$((pass+1)); echo "ok    a failed check is reported";; *) fail=$((fail+1)); echo "FAIL  a failed check is not reported: $out";; esac
# the quit set's file for dasd: on the first update to a version that has it, it starts as the set SpringBoard keeps (cfprefsd's file of it);
# one that is there already is SpringBoard's own and stays; no set kept, no file
P="$R/var/mobile/Library/Preferences"; mkdir -p "$P"; QS="$P/MacStatusBarAndDock-PrewarmQuitSet.plist"; QP="$P/com.besiktasliseba.macstatusbar.prewarm.plist"
qs() {   # qs <name> <condition>
    if eval "$2"; then pass=$((pass+1)); echo "ok    $1"; else fail=$((fail+1)); echo "FAIL  $1"; fi
}
echo 0 > "$W/ipad-rc"; rm -f "$QS" "$QP"; printf 'bplist00 the set' > "$QP"
"$W/postinst" configure 1.6.1 >/dev/null 2>&1
qs "quit set: the first update starts dasd's file as SpringBoard's set" 'cmp -s "$QP" "$QS"'
printf 'ours' > "$QS"; "$W/postinst" configure 1.7.0 >/dev/null 2>&1
qs "quit set: a file of SpringBoard's own is kept" '[ "$(cat "$QS")" = ours ]'
rm -f "$QS" "$QP"; "$W/postinst" configure 1.6.1 >/dev/null 2>&1
qs "quit set: no set kept, no file made" '[ ! -e "$QS" ]'
# (code review, 30 Oct: the file is the block's switch since 1.7.1 -- made for a SpringBoard that keeps no set, dasd refused those apps until that
#  SpringBoard's start removed it. The helper answers as SpringBoard decides: Mac Status Bar's old on/off, Use Stock Status Bar, the version gate)
printf 'bplist00 the set' > "$QP"; echo 1 > "$W/kept-rc"; : > "$W/calls"; "$W/postinst" configure 1.7.0 >/dev/null 2>&1
qs "quit set: Mac Status Bar off, Use Stock Status Bar on or the tweak not running (the helper says no set is kept): no file made" '[ ! -e "$QS" ] && grep -q -- "--quit-set-kept" "$W/calls"'
printf 'left by 1.7.0' > "$QS"; "$W/postinst" configure 1.7.0 >/dev/null 2>&1
qs "quit set: no set kept, a file there (1.7.0 left it with the old on/off switched off): it goes before dasd starts again" '[ ! -e "$QS" ]'
echo 139 > "$W/kept-rc"; "$W/postinst" configure 1.7.0 >/dev/null 2>&1
qs "quit set: the helper could not answer (it crashed): no file made" '[ ! -e "$QS" ]'
printf 'ours' > "$QS"; "$W/postinst" configure 1.7.0 >/dev/null 2>&1
qs "  ... and one that is there stays" '[ "$(cat "$QS")" = ours ]'
rm -f "$QS"; echo 0 > "$W/kept-rc"; chmod -x "$R/usr/libexec/sshtoggled"; "$W/postinst" configure 1.7.0 >/dev/null 2>&1; chmod +x "$R/usr/libexec/sshtoggled"
qs "quit set: no helper to ask: no file made" '[ ! -e "$QS" ]'
: > "$W/calls"; "$W/postinst" configure 1.7.0 >/dev/null 2>&1
qs "quit set: the helper says a set is kept: the file made" 'cmp -s "$QP" "$QS" && grep -q -- "--quit-set-kept" "$W/calls"'
# (1.8.7.5, audit L22 of 1.8.7.2: the postinst's own cp ran as root, so a link planted at the set's file was followed and the file it named copied
#  where mobile reads it. The copy is the helper's now, as mobile, a plain file only: the postinst reads nothing of mobile's itself)
SECRET="$W/root-only.txt"; printf 'not for mobile' > "$SECRET"; chmod 600 "$SECRET"
rm -f "$QS" "$QP"; ln -s "$SECRET" "$QP"; : > "$W/copy-nothing"; echo 0 > "$W/kept-rc"; : > "$W/calls"; "$W/postinst" configure 1.7.0 >/dev/null 2>&1
qs "quit set: the set's file a link to a root-only file: the postinst copies nothing itself" '[ ! -e "$QS" ] && [ ! -L "$QS" ]'
qs "  ... the helper is asked to copy, once, after it said a set is kept, before dasd's check" \
  '[ "$(grep -c -- "^helper --quit-set-copy$" "$W/calls")" = 1 ] && awk "/--quit-set-kept/{k=NR} /--quit-set-copy/{c=NR} /--dasd-part-current/{d=NR} END{exit !(k && c > k && d > c)}" "$W/calls"'
rm -f "$W/copy-nothing" "$QP"
for rc in 1 139; do echo $rc > "$W/kept-rc"; : > "$W/calls"; "$W/postinst" configure 1.7.0 >/dev/null 2>&1; grep -q -- "--quit-set-copy" "$W/calls" && break; done
qs "  ... never asked where no set is kept or the helper could not answer" '! grep -q -- "--quit-set-copy" "$W/calls"'
qs "  ... the postinst has no copy of mobile's file of its own (no cp, no read of the set's file)" '! grep -q "cp \"\$QP\"\|com.besiktasliseba.macstatusbar.prewarm.plist" layout/DEBIAN/postinst'
# the crash guard's mark (1.9.5): an update starts clean -- its crashes were the version before's (tools/test-crashguardlook.sh row Q plays it). What the
# guard switched off stays off: its record and step 1b's list are other files. No other action of dpkg's, and nothing on an iPhone, touches it.
GM="$P/MacStatusBarAndDock-CrashGuard.txt"; GR="$P/MacStatusBarAndDock-CrashRecord.txt"; GS="$P/MacStatusBarAndDock-CrashStep.txt"
echo 0 > "$W/ipad-rc"; echo "1 2 0 0 0" > "$GM"; echo "time 2" > "$GR"; echo "row 2" > "$GS"; "$W/postinst" configure 1.9.4 >/dev/null 2>&1
qs "crash guard: an update removes its mark, and keeps its record and step 1b's list" '[ ! -e "$GM" ] && [ -s "$GR" ] && [ -s "$GS" ]'
qs "  ... the file the guard writes" 'grep -q "^#define MSBD_GUARD_FILE \"/var/jb/var/mobile/Library/Preferences/MacStatusBarAndDock-CrashGuard.txt\"" common/CrashGuard.h'
echo "1 2 0 0 0" > "$GM"; for a in "abort-upgrade 1.9.4" "abort-remove 1.9.4" "abort-deconfigure 1.9.4" triggered; do "$W/postinst" $a >/dev/null 2>&1; done
qs "  ... an update that did not happen keeps it" '[ -s "$GM" ]'
echo 2 > "$W/ipad-rc"; "$W/postinst" configure "" >/dev/null 2>&1
qs "  ... nothing on an iPhone" '[ -s "$GM" ]'
echo 0 > "$W/ipad-rc"; rm -f "$GM" "$GR" "$GS"
# dasd (1.7.2 item 8): restarted only when it lacks the prewarm block just installed -- the helper answers from the block's start stamp; any other
# answer, or no helper, restarts it as every install did before. The pointer process is restarted every time (unchanged).
echo 0 > "$W/ipad-rc"; echo 0 > "$W/kept-rc"
dasd() {   # dasd <name> <helper's answer, or "none"> <expected: kill|keep>
    if [ "$2" = none ]; then chmod -x "$R/usr/libexec/sshtoggled"; else echo "$2" > "$W/dasd-rc"; fi
    : > "$W/calls"; "$W/postinst" configure 1.7.1 >/dev/null 2>&1
    [ "$2" = none ] && chmod +x "$R/usr/libexec/sshtoggled"
    local got=keep; grep -q "^killall -9 dasd" "$W/calls" && got=kill
    if [ "$got" = "$3" ] && grep -q "^killall -9 pointeruid" "$W/calls"; then pass=$((pass+1)); echo "ok    $1"; else fail=$((fail+1)); echo "FAIL  $1 (got $got): $(tr '\n' ';' < "$W/calls")"; fi
}
dasd "dasd: the running dasd has the block just installed (helper 0): left running" 0 keep
dasd "dasd: it does not (helper 1: no stamp, another dasd, another build): restarted" 1 kill
dasd "dasd: the helper crashed (139): restarted" 139 kill
dasd "dasd: no helper to ask: restarted" none kill
echo 0 > "$W/dasd-rc"; : > "$W/calls"; "$W/postinst" configure 1.7.1 >/dev/null 2>&1
qs "dasd: the helper is asked after the quit set's file is settled (a dasd started again reads the right file)" 'awk "/--quit-set-kept/{q=NR} /--dasd-part-current/{d=NR} END{exit !(q && d && q < d)}" "$W/calls"'
# the Charge Limit's job, restarted by configure: asked to let go first (msbdcharge --stop), then unloaded -- a dpkg --configure run again has no
# prerm before it, and the unload alone ends the job with its hold up (the M1's dead-owner holds, 5-7 Nov)
printf '#!/bin/sh\necho "msbdcharge $*" >> "%s"\n' "$W/calls" > "$R/usr/libexec/msbdcharge"; chmod +x "$R/usr/libexec/msbdcharge"
echo 0 > "$W/ipad-rc"; : > "$W/calls"; "$W/postinst" configure 1.8.5 >/dev/null 2>&1
qs "the Charge Limit's job: msbdcharge --stop, unload, msbdcharge --reset, then load" 'awk "/^msbdcharge --stop/{s=NR} /launchctl unload .*chargelimit/{u=NR} /^msbdcharge --reset/{r=NR} /launchctl load .*chargelimit/{l=NR} END{exit !(s && u && r && l && s < u && u < r && r < l)}" "$W/calls"'
# an iPadOS not tested yet, and not switched on there (1.9.5: the helper says 3): none of our parts loads there, so the installer starts nothing for them
# -- no Charge Limit job, no web app refresh, the pointer process and dasd left alone. The helper itself (Settings, Enable Anyway) starts as before.
# Any other answer (tested, switched on, a helper that crashed or is missing) = every step as before.
printf '#!/bin/sh\necho "msbdwebapp $*" >> "%s"\n' "$W/calls" > "$R/usr/libexec/msbdwebapp"; chmod +x "$R/usr/libexec/msbdwebapp"
mkdir -p "$R/var/lib/macstatusbaranddock" "$R/usr/lib/MacStatusBarAndDock/WebApps"
: > "$R/var/lib/macstatusbaranddock/webapps.plist"; : > "$R/usr/lib/MacStatusBarAndDock/WebApps/Template.stamp"
steps() {   # which of the four steps ran, by one letter each: c charge job loaded, w web apps refreshed, p pointer process, d dasd
    local o=; grep -q "^launchctl load .*chargelimit" "$W/calls" && o=${o}c; grep -q "^msbdwebapp refresh" "$W/calls" && o=${o}w
    grep -q "^killall -9 pointeruid" "$W/calls" && o=${o}p; grep -q "^killall -9 dasd" "$W/calls" && o=${o}d; echo "$o"
}
echo 0 > "$W/ipad-rc"; echo 1 > "$W/kept-rc"; echo 1 > "$W/dasd-rc"
for v in "" 1.9.4; do
    echo 3 > "$W/may-rc"; : > "$W/calls"; "$W/postinst" configure "$v" >/dev/null 2>&1; prc=$?
    qs "untested iPadOS, not switched on (${v:-first install}): none of the four steps, the helper started" '[ "$prc" = 0 ] && [ -z "$(steps)" ] && grep -q "^launchctl load .*sshtoggled" "$W/calls"'
done
qs "  ... an update there still ends an older version's charge job and gives its hold back" 'grep -q "^msbdcharge --stop" "$W/calls" && grep -q "^launchctl unload .*chargelimit" "$W/calls" && grep -q "^msbdcharge --reset" "$W/calls"'
for a in 0 1 139; do
    echo $a > "$W/may-rc"; : > "$W/calls"; "$W/postinst" configure 1.9.4 >/dev/null 2>&1
    qs "the helper answers $a: every step as before" '[ "$(steps)" = cwpd ]'
done
echo 0 > "$W/may-rc"; chmod -x "$R/usr/libexec/sshtoggled"; : > "$W/calls"; "$W/postinst" configure 1.9.4 >/dev/null 2>&1; chmod +x "$R/usr/libexec/sshtoggled"
qs "no helper to ask: every step as before" '[ "$(steps)" = cwpd ]'
qs "the helper answers 3 only for an untested iPadOS where the tweak is not meant to run" 'grep -q "strcmp(argv\[1\], \"--may-run\") == 0) return MSBDVersionTested() || TweakMeantToRun() ? 0 : 3;" macsettings/sshtoggled/main.m'
rm -f "$R/usr/libexec/msbdcharge"
echo "postinst: $pass passed, $fail failed"
[ "$fail" = 0 ]
