#!/bin/bash
# FEATURE: webapps
# Mac test of Open Links in Reynard (1.9.3, brief 452): the rules (common/ReynardLinks.h, test-reynardlinks.m) and the root tool's `links` verb
# (webapps/helper built with MSBDWA_MACTEST=1, test-reynardlinks.py): the plist edit for XML and binary, twice in a row, the version guard, an update,
# a removal, a half-written file, a run cut short, the tweak's own removal. Then the package's block and the wiring, and made-to-fail copies.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "${W:?}"' EXIT
CC="clang -O1 -fobjc-arc -Wall -Wextra -Werror -Wno-unused-parameter -Wno-unused-function -DMSBDWA_MACTEST=1 -framework Foundation -framework CoreGraphics -framework CoreText -framework ImageIO -lz"
clang -O1 -fobjc-arc -Wall -Werror -Wno-unused-function -framework Foundation -o "$W/rules" test-reynardlinks.m
"$W/rules"
$CC -o "$W/tool" ../webapps/helper/main.m
$CC -DMSBD_REYNARDLINKS_SHIPPED=0 -o "$W/held" ../webapps/helper/main.m
mkdir -p "$W/run"; python3 -I test-reynardlinks.py "$W/tool" "$W/run" "$W/held"

fails=0
check() { if eval "$2"; then echo "PASS  $1"; else echo "FAIL  $1"; fails=1; fi; }
# ---- the package: the prerm's block on a scratch root
PR=../layout/DEBIAN/prerm; SH=../macsettings/sshtoggled/main.m
awk '/# >>> reynardlinks/{f=1} f{print} /# <<< reynardlinks/{exit}' $PR | sed -e "s#/var/jb#\$R#g" > "$W/pre.sh"
pre() {   # $1 name, $2 dpkg's word, $3 the new version, $4 1: a record
  R="$W/$1"; mkdir -p "$R/usr/libexec" "$R/usr/bin" "$R/var/lib/macstatusbaranddock"; : > "$R/log"
  printf '#!/bin/sh\necho "$@" >> "%s/log"\n' "$R" > "$R/usr/libexec/msbdwebapp"
  printf '#!/bin/sh\ncase "$2" in 1.9.1*|1.9.2*|1.8*) exit 0;; esac; exit 1\n' > "$R/usr/bin/dpkg"
  chmod +x "$R/usr/libexec/msbdwebapp" "$R/usr/bin/dpkg"
  if [ "$4" = 1 ]; then echo x > "$R/var/lib/macstatusbaranddock/reynard-links.plist"; fi
  (set -- "$2" "$3"; . "$W/pre.sh")
  cat "$R/log"
}
check "prerm: one block" "[ -s $W/pre.sh ] && [ \$(grep -c '# >>> reynardlinks' $PR) = 1 ]"
check "prerm remove: links uninstall" "[ \"\$(pre a remove '' 1)\" = 'links uninstall' ]"
check "prerm purge: links uninstall" "[ \"\$(pre b purge '' 1)\" = 'links uninstall' ]"
check "prerm upgrade to a later version: nothing" "[ -z \"\$(pre c upgrade 1.9.4 1)\" ]"
check "prerm downgrade to a version that does not know it: links uninstall" "[ \"\$(pre d upgrade 1.9.2 1)\" = 'links uninstall' ]"
check "prerm remove, never turned on (no record): the tool is not even started" "[ -z \"\$(pre e remove '' 0)\" ]"
check "the root helper watches only while the option is on, and only looks through the tool" "grep -q 'if (!on && !gLinksOn) return;' $SH && grep -q 'MSBDRLWatch(on ? MSBDRLWatchFolders(kLinksAppsFolder) : nil' $SH && grep -q '@\"links\", @\"look\"' $SH"
check "the hold switch is a single 0/1 line" "[ \$(grep -c '^#define MSBD_REYNARDLINKS_SHIPPED [01]' ../common/ReynardLinks.h) = 1 ]"

# ---- made-to-fail copies of the tool's part: each takes one rule out; the flows must fail
L=../common/ReynardLinksTool.h
n=0
mtf() {   # $1 name, $2 a sed filter on ReynardLinksTool.h (each in the background: its line goes to $W/m<n>/out)
  n=$((n + 1)); mkdir -p "$W/m$n/webapps/helper" "$W/m$n/run" "$W/m$n/common"; cp ../common/*.h "$W/m$n/common/"
  cp ../webapps/helper/main.m "$W/m$n/webapps/helper/"; sed "$2" $L > "$W/m$n/common/ReynardLinksTool.h"
  if cmp -s $L "$W/m$n/common/ReynardLinksTool.h"; then echo "FAIL  made-to-fail ($1): the copy did not change" > "$W/m$n/out"; return; fi
  ( if $CC -o "$W/m$n/tool" "$W/m$n/webapps/helper/main.m" > "$W/m$n/err" 2>&1 && ! MSBD_FIRST_FAIL=1 python3 -I test-reynardlinks.py "$W/m$n/tool" "$W/m$n/run" > /dev/null 2>&1
    then echo "PASS  made-to-fail ($1): caught"; else echo "FAIL  made-to-fail ($1): not caught"; fi > "$W/m$n/out" ) &
}
mtf "the older file put on a newer app" 's/if (\[now isEqual:rec\[@"claims"\]\]) back = /if (1) back = /'
mtf "any version turned on" 's/if (!MSBDRLVersionOK(ver)) return/if (0) return/'
mtf "never started: turned on" 's/if (!LinksStarted(b)) return/if (0) return/'
mtf "the record written after the file" 's/if (!LinksRecordWrite(rec)) return/if (0) return/'
mtf "our own file taken for somebody else's" 's/BOOL ours = now && \[now isEqual:was\[@"claims"\]\];/BOOL ours = NO;/'
# (the watch: a folder replaced under its name but not watched anew)
sed 's/ && \[gMSBDRLWatches\[p\]\[1\] isEqual:now\]//' ../common/ReynardLinksWatch.h > "$W/ReynardLinksWatch.h"
sed -e "s#../common/ReynardLinksWatch.h#$W/ReynardLinksWatch.h#" -e "s#../common/ReynardLinks.h#$PWD/../common/ReynardLinks.h#" test-reynardlinks.m > "$W/w.m"
clang -O1 -fobjc-arc -Wno-everything -framework Foundation -o "$W/w" "$W/w.m"
check "made-to-fail (a replaced folder not watched anew): caught" "! cmp -s ../common/ReynardLinksWatch.h $W/ReynardLinksWatch.h && ! $W/w > /dev/null 2>&1"
wait
cat "$W"/m*/out
if grep -q '^FAIL' "$W"/m*/out; then fails=1; fi
[ $fails = 0 ] && echo "test-reynardlinks: all checks pass" || { echo "test-reynardlinks: checks FAILED"; exit 1; }
