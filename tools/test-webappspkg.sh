#!/bin/bash
# FEATURE: webapps
# test-webappspkg.sh -- 1.9.0 (F9 WA3, review 270 R10): the package's web app blocks. The postinst's, prerm's and postrm's webapps blocks run here
# on a scratch root (/var/jb -> a folder, a stand-in msbdwebapp that records what it is asked, a stand-in dpkg --compare-versions); then the
# build wiring (the hold switch decides the tool's subproject and the share's staging; the share is never under /Applications) and the root
# helper's section 8 (only under the hold switch; its tool path and the record it reads).
set -u
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-wapkg.XXXXXX"); trap 'rm -rf "${W:?}"' EXIT
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
PI=../layout/DEBIAN/postinst; PR=../layout/DEBIAN/prerm; PO=../layout/DEBIAN/postrm
blk() { awk '/# >>> webapps/{f=1} f{print} /# <<< webapps/{exit}' "$1" | sed -e "s#/var/jb#\$R#g" -e "s#/var/mobile#\$R/mobile#g"; }
blk $PI > "$W/post.sh"; blk $PR > "$W/pre.sh"; blk $PO > "$W/postrm.sh"
check "each script has one webapps block" "[ -s $W/post.sh ] && [ -s $W/pre.sh ] && [ -s $W/postrm.sh ] && [ \$(grep -c '# >>> webapps' $PI) = 1 ] && [ \$(grep -c '# >>> webapps' $PR) = 1 ] && [ \$(grep -c '# >>> webapps' $PO) = 1 ]"
mkroot() {   # $1 name; TOOL=0: no tool; REC=1: a record; TRC: the tool's exit code; HELD=1: a held build (no app template in the package)
    R="$W/root$1"; rm -rf "${R:?}"; mkdir -p "$R/usr/bin" "$R/usr/libexec" "$R/var/lib/macstatusbaranddock" "$R/var/lib/sshtoggled-engines" "$R/var/log" "$R/mobile/Library/SpringBoard"
    echo layout > "$R/mobile/Library/SpringBoard/IconState.plist"
    [ "${HELD:-0}" = 1 ] || { mkdir -p "$R/usr/lib/MacStatusBarAndDock/WebApps"; echo 0123456789abcdef > "$R/usr/lib/MacStatusBarAndDock/WebApps/Template.stamp"; }
    [ "${REC:-0}" = 1 ] && echo record > "$R/var/lib/macstatusbaranddock/webapps.plist"
    [ "${TOOL:-1}" = 1 ] && { printf '#!/bin/sh\necho "$@" >> "%s/tool.log"\nexit %s\n' "$R" "${TRC:-0}" > "$R/usr/libexec/msbdwebapp"; chmod +x "$R/usr/libexec/msbdwebapp"; }
    cat > "$R/usr/bin/dpkg" <<'PY'
#!/bin/sh
[ "$1" = "--compare-versions" ] || exit 2
python3 -I -c '
import re,sys
def k(v): return [(0,int(p)) if p.isdigit() else (-1 if p=="~" else 1, p) for p in re.findall(r"\d+|~|[A-Za-z]+", v)]
a,op,b=sys.argv[1:4]; sys.exit(0 if (op=="lt" and k(a)<k(b)) else 1)' "$2" "$3" "$4"
PY
    chmod +x "$R/usr/bin/dpkg"; : > "$R/tool.log"
}
runpost() { (R="$R"; run=${RUN:-1}; . "$W/post.sh") 2> "$R/err"; }
runpre() { (R="$R"; set -- "$1" "${2:-}"; . "$W/pre.sh") 2> "$R/err"; }
runpostrm() { (R="$R"; S="$R/var/lib/sshtoggled-engines"; set -- "$1"; . "$W/postrm.sh") 2> "$R/err"; }

mkroot a; runpost
check "postinst, no web app ever made (no record): the tool is not even started (W10)" "[ ! -s $W/roota/tool.log ]"
REC=1 mkroot b; runpost
check "postinst with a record: msbdwebapp refresh, nothing else" "[ \"\$(cat $W/rootb/tool.log)\" = refresh ]"
RUN=0 REC=1 mkroot b0; RUN=0 runpost
check "  ... not on an iPadOS where none of our parts may run (the installer's --may-run: run=0, set before this block)" "[ ! -s $W/rootb0/tool.log ] && [ ! -s $W/rootb0/err ] && [ \$(grep -n '^    run=1; ' $PI | cut -d: -f1) -lt \$(grep -n '# >>> webapps' $PI | cut -d: -f1) ]"
REC=1 TRC=1 mkroot c; runpost
check "postinst, refresh fails: said on stderr, the install goes on" "grep -q 'not every web app could be updated' $W/rootc/err"
REC=1 TOOL=0 mkroot d; runpost
check "postinst without the tool (a build before 1.9.0's tool): nothing run, nothing said" "[ ! -s $W/rootd/tool.log ] && [ ! -s $W/rootd/err ]"
# a held build (Web Apps pulled back: the tool ships, the app template does not) over web apps an earlier build made: all deleted, as a removal
# does, the person told, then the wait for SpringBoard's layout without their icons (review 282 W3: before, they stayed with nothing to delete them)
REC=1 HELD=1 mkroot d2; IS=$W/rootd2/mobile/Library/SpringBoard/IconState.plist; printf 'x local.webapp.0123456789abcdef y\n' > "$IS"
( sleep 2; echo layout > "$IS.tmp" && mv "$IS.tmp" "$IS"; echo saved > "$W/rootd2/sbsaved" ) & SB=$!
t0=$(date +%s); runpost > "$W/rootd2/out"; t1=$(date +%s); wait $SB
check "postinst of a held build with a record: msbdwebapp uninstall-all, said, then SpringBoard's layout waited for" \
  "[ \"\$(cat $W/rootd2/tool.log)\" = uninstall-all ] && grep -q 'its web apps were deleted' $W/rootd2/out && [ -e $W/rootd2/sbsaved ] && [ \$((t1 - t0)) -ge 2 ] && [ \$((t1 - t0)) -le 6 ]"
HELD=1 mkroot d3; runpost
check "postinst of a held build, no record (no web app ever made): nothing run (W10)" "[ ! -s $W/rootd3/tool.log ]"
REC=1 HELD=1 TRC=1 mkroot d4; runpost > /dev/null
check "postinst of a held build, uninstall-all fails: said on stderr, the install goes on" "grep -q 'not every web app could be deleted' $W/rootd4/err"
HELD=1 mkroot d5; runpre remove
check "prerm remove of a held build (its tool ships): msbdwebapp uninstall-all" "[ \"\$(cat $W/rootd5/tool.log)\" = uninstall-all ]"
mkroot e; runpre remove
check "prerm remove: msbdwebapp uninstall-all" "[ \"\$(cat $W/roote/tool.log)\" = uninstall-all ]"
mkroot f; runpre purge
check "prerm purge: msbdwebapp uninstall-all" "[ \"\$(cat $W/rootf/tool.log)\" = uninstall-all ]"
toolfiles() { : > "$R/var/lib/sshtoggled-engines/webapp-answer"; : > "$R/var/lib/sshtoggled-engines/webapp-answer-0123456789abcdef0123456789abcdef"; : > "$R/var/log/msbdwebapp.log"; : > "$R/var/log/msbdwebapp.log.old"; : > "$R/var/lib/macstatusbaranddock/.webapps.lock"; }
nofiles() { [ ! -e "$1/var/lib/sshtoggled-engines/webapp-answer" ] && [ ! -e "$1/var/lib/sshtoggled-engines/webapp-answer-0123456789abcdef0123456789abcdef" ] && [ ! -e "$1/var/log/msbdwebapp.log" ] && [ ! -e "$1/var/log/msbdwebapp.log.old" ] && [ ! -e "$1/var/lib/macstatusbaranddock/.webapps.lock" ]; }
mkroot g; toolfiles; runpre upgrade 1.8.9.13
check "prerm downgrade to 1.8.9.13 (knows nothing of web apps): uninstall-all" "[ \"\$(cat $W/rootg/tool.log)\" = uninstall-all ]"
check "prerm downgrade: the tool's own files go too (that version's postrm runs with upgrade and keeps them; device row 273)" "nofiles $W/rootg"
mkroot h; toolfiles; runpre upgrade 1.9.0.1
check "prerm upgrade to a later version: nothing deleted" "[ ! -s $W/rooth/tool.log ] && [ -e $W/rooth/var/log/msbdwebapp.log ] && [ -e $W/rooth/var/lib/macstatusbaranddock/.webapps.lock ]"
mkroot i; runpre upgrade 1.9.0~b1
check "prerm 'upgrade' to a 1.9.0 beta: nothing deleted (1.9.0~ knows them)" "[ ! -s $W/rooti/tool.log ]"
mkroot j; runpre deconfigure
check "prerm deconfigure / failed-upgrade: nothing deleted" "[ ! -s $W/rootj/tool.log ]"
TRC=1 mkroot k; runpre remove
check "prerm remove, the tool fails: said, the removal goes on" "grep -q 'not every web app could be deleted' $W/rootk/err"
# the wait for SpringBoard's saved layout without the web apps' icons (about 2 s here), as the Calculator's
mkroot l; IS=$W/rootl/mobile/Library/SpringBoard/IconState.plist; printf 'x local.webapp.0123456789abcdef y\n' > "$IS"
( sleep 2; echo layout > "$IS.tmp" && mv "$IS.tmp" "$IS"; echo saved > "$W/rootl/sbsaved" ) & SB=$!
t0=$(date +%s); runpre remove; t1=$(date +%s); wait $SB
check "prerm remove: waits for SpringBoard's layout without web app icons, then goes on" "[ -e $W/rootl/sbsaved ] && [ \$((t1 - t0)) -ge 2 ] && [ \$((t1 - t0)) -le 6 ]"
mkroot m; S=$W/rootm/var/lib/sshtoggled-engines; for f in "$S/webapp-answer" "$S/.webapp-answer.x" "$S/webapp-answer-0123456789abcdef0123456789abcdef" "$S/.webapp-answer-0123456789abcdef0123456789abcdef.x" "$W/rootm/var/log/msbdwebapp.log" "$W/rootm/var/log/msbdwebapp.log.old" "$W/rootm/var/lib/macstatusbaranddock/.webapps.lock" "$W/rootm/var/lib/macstatusbaranddock/engine-test.plist"; do echo x > "$f"; done
echo keep > "$W/rootm/var/lib/macstatusbaranddock/other"; runpostrm remove
check "postrm remove: the tool's answer, log, lock and test file gone, nothing else" "[ -z \"\$(ls -A $S)\" ] && [ ! -e $W/rootm/var/log/msbdwebapp.log ] && [ ! -e $W/rootm/var/log/msbdwebapp.log.old ] && [ ! -e $W/rootm/var/lib/macstatusbaranddock/.webapps.lock ] && [ ! -e $W/rootm/var/lib/macstatusbaranddock/engine-test.plist ] && [ -e $W/rootm/var/lib/macstatusbaranddock/other ]"

# ---- the build wiring
MK=../Makefile; HS=../common/WebAppsRule.h; SH=../macsettings/sshtoggled/main.m
check "Makefile reads the hold switch from WebAppsRule.h" "grep -q 'MSBD_WEBAPPS_SHIPPED' $MK && grep -q 'common/WebAppsRule.h' $MK"
check "the tool's subproject in every build, held or not (a held build deletes web apps with it; review 282 W3)" "[ \$(grep -c '^SUBPROJECTS += webapps/helper' $MK) = 1 ] && ! awk '/^ifeq \(\\\$\(MSBD_WA\),1\)/{f=1} f&&/SUBPROJECTS \+= webapps\/helper/{bad=1} /^endif/{f=0} END{exit !bad}' $MK"
check "the share staged by stage-webapps.py next to the parts, only under the hold switch; the tool checked in every build; held: no share in the package" \
  "grep -q 'tools/stage-webapps.py webapps/applayer \"\\\$\\\$P/WebApps\"' $MK && grep -q 'held: the web app share is in the package' $MK && grep -q 'a held build needs it too, to delete web apps' $MK"
check "the tool signed with its entitlements (DER too), installed in /usr/libexec" "grep -q 'msbdwebapp_CODESIGN_FLAGS = -f -s - --entitlements entitlements.plist --generate-entitlement-der' ../webapps/helper/Makefile && grep -q 'msbdwebapp_INSTALL_PATH = /usr/libexec' ../webapps/helper/Makefile"
check "the tool's entitlements: no sandbox, LaunchServices' database, the apps' data containers (R10 delete when sshtoggled starts it), the app bundles (1.9.3: Reynard's Info.plist), nothing else unexpected" "python3 -I -c 'import plistlib,sys; d=plistlib.load(open(sys.argv[1],\"rb\")); sys.exit(0 if set(d)=={\"platform-application\",\"com.apple.private.security.no-sandbox\",\"com.apple.private.canmaplsdatabase\",\"com.apple.private.security.storage.AppDataContainers\",\"com.apple.private.security.storage.AppBundles\"} and all(v is True for v in d.values()) else 1)' ../webapps/helper/entitlements.plist"
check "sshtoggled's section 8 only under the hold switch, the tool's exact path" "awk '/^#if MSBD_WEBAPPS_SHIPPED/{f=1} f&&/^\\/\\/ ---- 8\\. Web Apps/{ok=1} END{exit !ok}' $SH && grep -q '#define kWebAppTool \"/var/jb/usr/libexec/msbdwebapp\"' $SH"
# review 282 W6: a request is taken from the preferences and checked (its age too) when it comes, also while the tool runs (it then waits in the
# helper's memory, in order), never left in the preferences to be refused later as too old
check "the root helper takes a web app request at once, also while the tool runs, and runs waiting ones in order" \
  "awk '/^static void WebAppRequest\(NSString \*why\) \{/{f=1} f&&/= Asked\(kMSBDAskWebApp,/&&!c{c=NR} f&&/if \(gWebAppBusy\)/&&!b{b=NR} f&&/^\}/{f=0} END{exit !(c && b && c < b)}' $SH && grep -q 'gWebAppWaiting removeObjectAtIndex:0' $SH && ! grep -q 'gWebAppAgain' $SH"
check "the hold switch is a single 0/1 line" "[ \$(grep -c '^#define MSBD_WEBAPPS_SHIPPED [01]' $HS) = 1 ]"
[ $fails = 0 ] && echo "test-webappspkg: all checks pass" || { echo "test-webappspkg: checks FAILED"; exit 1; }
