#!/bin/bash
# FEATURE: calculator
# test-calculatorpkg.sh -- 1.8.9.9 (F43): how our Calculator gets onto iPadOS 15-17 and off again. The postinst's and prerm's calculator blocks
# run here on a scratch root (/var/jb -> a folder, a stand-in uicache that records what it is asked, a stand-in dpkg --compare-versions) for each
# iPadOS and state; then the build and package wiring (staged next to the parts, never under /Applications; the hold switch decides the
# subproject) and the app's Info.plist (its own bundle id, 15.0 minimum, a launch screen so iPadOS lets it multitask, every orientation).
set -u
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d "${TMPDIR:-/tmp}/msbd-calcpkg.XXXXXX"); trap 'rm -rf "$W"' EXIT
fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
PI=../layout/DEBIAN/postinst; PR=../layout/DEBIAN/prerm
blk() { awk '/# >>> calculator/{f=1} f{print} /# <<< calculator/{exit}' "$1" | sed -e "s#/var/jb#\$R#g" -e "s#/var/mobile#\$R/mobile#g"; }
blk $PI > "$W/post.sh"; blk $PR > "$W/pre.sh"
# a fresh scratch root: the staged app (STAGED=1), an old copy (OLD=1), the stand-ins
mkroot() {
    R="$W/root$1"; rm -rf "$R"; mkdir -p "$R/usr/bin" "$R/Applications" "$R/usr/lib/MacStatusBarAndDock" "$R/mobile/Library/SpringBoard" "$R/mobile/Library/Preferences"
    echo layout > "$R/mobile/Library/SpringBoard/IconState.plist"; echo state > "$R/mobile/Library/Preferences/com.besiktasliseba.calculator.plist"
    [ "${STAGED:-1}" = 1 ] && { mkdir -p "$R/usr/lib/MacStatusBarAndDock/Calculator.app"; echo new > "$R/usr/lib/MacStatusBarAndDock/Calculator.app/Calculator"; }
    [ "${OLD:-0}" = 1 ] && { mkdir -p "$R/Applications/MacStatusBarCalculator.app"; echo old > "$R/Applications/MacStatusBarCalculator.app/Calculator"; }
    printf '#!/bin/sh\necho "$@" >> "%s/uicache.log"\nexit %s\n' "$R" "${UCRC:-0}" > "$R/usr/bin/uicache"; chmod +x "$R/usr/bin/uicache"
    cat > "$R/usr/bin/dpkg" <<'PY'
#!/bin/sh
[ "$1" = "--compare-versions" ] || exit 2
python3 -I -c '
import re,sys
def k(v): return [(0,int(p)) if p.isdigit() else (-1 if p=="~" else 1, p) for p in re.findall(r"\d+|~|[A-Za-z]+", v)]
a,op,b=sys.argv[1:4]; sys.exit(0 if (op=="lt" and k(a)<k(b)) else 1)' "$2" "$3" "$4"
PY
    chmod +x "$R/usr/bin/dpkg"; : > "$R/uicache.log"
}
runpost() { (R="$R"; OSMAJ="$1"; . "$W/post.sh") 2> "$R/err"; }
runpre() { (R="$R"; set -- "$1" "${2:-}"; . "$W/pre.sh") 2> "$R/err"; }
A=Applications/MacStatusBarCalculator.app
mkroot a; runpost 15
check "15.x, first install: a copy registered (uicache -p on that path only)" "[ \"\$(cat $W/roota/$A/Calculator)\" = new ] && [ \"\$(cat $W/roota/uicache.log)\" = '-p $W/roota/$A' ]"
OLD=1 mkroot b; runpost 17
check "17.x, update: the old copy replaced by a new one (never written over), registered again" "[ \"\$(cat $W/rootb/$A/Calculator)\" = new ] && [ ! -e $W/rootb/$A.new ] && [ \"\$(cat $W/rootb/uicache.log)\" = '-p $W/rootb/$A' ]"
OLD=1 mkroot c; runpost 18
check "18.x: a copy left from before is unregistered and removed; nothing registered" "[ ! -e $W/rootc/$A ] && [ \"\$(cat $W/rootc/uicache.log)\" = '-u $W/rootc/$A' ]"
mkroot d; runpost 18
check "18.x, nothing there: nothing asked of uicache" "[ ! -e $W/rootd/$A ] && [ ! -s $W/rootd/uicache.log ]"
OLD=1 mkroot e; runpost ''
check "an iPadOS the helper cannot tell: the copy left as it is, nothing asked" "[ \"\$(cat $W/roote/$A/Calculator)\" = old ] && [ ! -s $W/roote/uicache.log ]"
STAGED=0 OLD=1 mkroot f; runpost 16
check "hold 0 (no app in the package) on 16.x: a copy from before unregistered and removed" "[ ! -e $W/rootf/$A ] && [ \"\$(cat $W/rootf/uicache.log)\" = '-u $W/rootf/$A' ]"
UCRC=1 mkroot g; runpost 16
check "uicache refuses on 16.x: said on stderr, the install goes on" "grep -q 'Calculator could not be added to the Home Screen' $W/rootg/err"
OLD=1 mkroot h; runpre remove
check "removal: unregistered first, then deleted (no icon left)" "[ ! -e $W/rooth/$A ] && [ \"\$(cat $W/rooth/uicache.log)\" = '-u $W/rooth/$A' ]"
OLD=1 mkroot i; runpre upgrade 1.8.9.8
check "downgrade to 1.8.9.8 (which does not know it): unregistered and deleted" "[ ! -e $W/rooti/$A ] && [ -s $W/rooti/uicache.log ]"
OLD=1 mkroot j; runpre upgrade 1.8.9.10
check "upgrade to a later version: kept (its postinst replaces it), its settings kept" "[ -e $W/rootj/$A ] && [ ! -s $W/rootj/uicache.log ] && [ -e $W/rootj/mobile/Library/Preferences/com.besiktasliseba.calculator.plist ]"
# 1.8.9.9: after the unregistration the step waits until SpringBoard's layout no longer names it (SpringBoard saves it a moment later), then goes on
OLD=1 mkroot k; IS=$W/rootk/mobile/Library/SpringBoard/IconState.plist; printf 'a com.besiktasliseba.calculator b\n' > "$IS"
( sleep 2; echo layout > "$IS.tmp" && mv "$IS.tmp" "$IS"; echo saved > "$W/rootk/sbsaved" ) & SB=$!
t0=$(date +%s); runpre remove; t1=$(date +%s); wait $SB
check "removal: waits for SpringBoard's layout without our icon (about 2 s here), then goes on; the app's settings file removed" \
  "[ -e $W/rootk/sbsaved ] && [ \$((t1 - t0)) -ge 2 ] && [ \$((t1 - t0)) -le 6 ] && [ ! -e $W/rootk/$A ] && [ ! -e $W/rootk/mobile/Library/Preferences/com.besiktasliseba.calculator.plist ]"
OLD=1 mkroot l; runpost 18
check "18.x leftover: unregistered, its settings file removed" "[ ! -e $W/rootl/$A ] && [ ! -e $W/rootl/mobile/Library/Preferences/com.besiktasliseba.calculator.plist ]"
check "the wait is bounded (15 one-second looks at most) and only reads SpringBoard's layout" \
  "[ \$(grep -c 'while \[ \$n -lt 15 \] && grep -q com.besiktasliseba.calculator \"\$IS\" 2>/dev/null; do sleep 1; n=\$((n+1)); done' $PI $PR | awk -F: '{s+=\$2} END{print s}') = 2 ] && ! grep -n 'IconState' $PI $PR | grep -q -E 'rm |> *\"?\$IS|mv '"
check "app: signed with its bundle id and the no-container entitlement only (no data container; DER for iPadOS 15+)" \
  "grep -qx 'Calculator_CODESIGN_FLAGS = -f -s - -i com.besiktasliseba.calculator --entitlements entitlements.plist --generate-entitlement-der' ../calculatorapp/Makefile \
   && grep -qx 'TARGET_CODESIGN = codesign' ../calculatorapp/Makefile && python3 -I -c \"
import plistlib,sys
e=plistlib.load(open('../calculatorapp/entitlements.plist','rb'))
sys.exit(0 if e=={'com.apple.private.security.no-container': True} else 1)\""
check "uicache only ever with -p or -u on our one path, never -a / --all / -r" \
  "! grep -n 'uicache' $PI $PR | grep -q -- ' -a\b\|--all\| -r\b\|--respring' && [ \$(grep -c '\"\$UC\" -p \"\$CA\"' $PI) = 1 ]"
check "build: the subproject only when the hold says so (read from CalcShip.h), staged next to the parts, arm64, never under /Applications" \
  "grep -qF 'MSBD_CALC := \$(shell sed -n' ../Makefile && grep -qF 'MSBD_CALCULATOR_SHIPPED \\([01]\\).*/\\1/p'\'' calculatorapp/engine/CalcShip.h)' ../Makefile \
   && grep -A1 '^ifeq (\$(MSBD_CALC),1)\$' ../Makefile | grep -q '^SUBPROJECTS += calculatorapp\$' && grep -q 'nothing of ours goes under /Applications in the package' ../Makefile \
   && grep -q '^Calculator_INSTALL_PATH = /usr/lib/MacStatusBarAndDock\$' ../calculatorapp/Makefile && grep -q '^ARCHS = arm64\$' ../calculatorapp/Makefile \
   && grep -q '^#define MSBD_CALCULATOR_SHIPPED 1\$' ../calculatorapp/engine/CalcShip.h"
check "app: its own bundle id, iPadOS 15.0 minimum, iPad, every orientation, a launch screen (iPadOS lets it multitask), dark" \
  "python3 -I -c \"
import plistlib,sys
p=plistlib.load(open('../calculatorapp/Resources/Info.plist','rb'))
o=p.get('UISupportedInterfaceOrientations~ipad',[])
sys.exit(0 if p['CFBundleIdentifier']=='com.besiktasliseba.calculator' and p['MinimumOSVersion']=='15.0' and p['UIDeviceFamily']==[2] and len(o)==4 and 'UILaunchScreen' in p and p['CFBundleExecutable']=='Calculator' and p.get('UIUserInterfaceStyle')=='Dark' else 1)\""
check "app: the lab's test channel only in debug builds, under our own name, in one fixed folder" \
  "awk '/^#if DEBUG\$/{d=1} d&&/com.besiktasliseba.calculator.test/{ok=1} /^#endif/{d=0} END{exit !ok}' ../calculatorapp/app/C9App.m && ! grep -q 'com.kt.' ../calculatorapp/app/*.m ../calculatorapp/app/*.h \
   && grep -q 'return @\"/var/mobile/Library/Caches/com.besiktasliseba.calculator.test\"' ../calculatorapp/app/C9App.m"
[ $fails = 0 ] && echo "ALL PASS" || echo "SOME FAILED"
exit $fails
