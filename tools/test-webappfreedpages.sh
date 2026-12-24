#!/bin/bash
# FEATURE: webapps
# Mac test of 516 (common/WebAppFreedPages.h): the memory a web app's engine has freed really goes back to iPadOS -- run with small images that
# stand in for the engine's and for somebody else's, as a web app, as another program, and switched off; then the wiring; then made-to-fail copies,
# each of which must be caught.
cd "$(dirname "$0")" || exit 1
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
H=../common/WebAppFreedPages.h; L=../loader/Loader.c; S=stage-webapps.py
CC="clang -O1 -Wall -Werror"
fails=0
echo '#include <sys/mman.h>
int engine_madvise(void *p, size_t n, int a) { return madvise(p, n, a); }' > "$W/e.c"
$CC -dynamiclib -install_name @rpath/XUL -o "$W/XUL" "$W/e.c" && $CC -dynamiclib -install_name @rpath/libother.dylib -o "$W/libother.dylib" "$W/e.c" || exit 1
runs() {   # $1 the header; 0: all three ways pass
  $CC -DFP_HEADER="\"$1\"" -o "$W/t" test-webappfreedpages.c && $CC -DFP_HEADER="\"$1\"" -DMSBD_WEBAPP_FREED_PAGES=0 -o "$W/toff" test-webappfreedpages.c || return 1
  "$W/t" "$W" web && "$W/t" "$W" other && "$W/toff" "$W" off
}
runs "$PWD/$H" || fails=1
has() { if grep -qF -- "$2" "$1"; then echo "PASS  $3"; else echo "FAIL  $3"; fails=1; fi; }
has $L 'MSBDWebAppFreedPagesStart(path);' "wiring: the loader starts it with the program's own path"
has $S 'pref("javascript.options.mem.nursery.max_kb", 16384);' "wiring: the script engine's area for new objects has its limit"
has $S 'pref("javascript.options.compact_on_user_inactive_delay", 8000);' "wiring: the engine's thorough clean-up starts soon after the last touch"
if [ "$(grep -nF 'MSBDWebAppFreedPagesStart(path);' $L | cut -d: -f1)" -lt "$(grep -nF 'unsigned kind = 0;' $L | cut -d: -f1)" ]
then echo "PASS  wiring: before any part of ours is loaded"; else echo "FAIL  wiring: before any part of ours is loaded"; fails=1; fi
mtf() {   # $1 name, $2 sed on the header
  sed "$2" < $H > "$W/h.h"
  if cmp -s "$W/h.h" $H; then echo "FAIL  made-to-fail ($1): the copy did not change"; fails=1; return; fi
  if runs "$W/h.h" > /dev/null 2>&1; then echo "FAIL  made-to-fail ($1): not caught"; fails=1; else echo "PASS  made-to-fail ($1): caught"; fi
}
mtf "every image, not only the engine's" 's/if (!strcmp(last, "XUL") || !strcmp(last, "libmozglue.dylib")) //'
mtf "read-only pieces too" 's/info.protection != (VM_PROT_READ | VM_PROT_WRITE) || //'
mtf "shared pieces too" 's/ || info.shared) return 0;/) return 0;/'
mtf "only the first part asked" 's/next = at + size;/next = end;/'
mtf "a hole filled" 's/if (at > next) return 0;//'
mtf "only a stretch inside one piece (544 D1: the gain wears off)" 's/next = at + size;/if ((next = at + size) < end) return 0;/'
mtf "in every program" 's/if (MSBDWebAppBundledProgram(execPath) \&\& /if (/'
mtf "only marked, as before" 's/if (advice == MADV_FREE \&\& /if (0 \&\& /'
[ $fails = 0 ] && echo "test-webappfreedpages: PASS" || echo "test-webappfreedpages: FAILED"
exit $fails
